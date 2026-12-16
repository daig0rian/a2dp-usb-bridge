"""Internet radio: SomaFM channels + mpv playback to the USB DAC.

Stations: every SomaFM channel. The list below is what SomaFM had when
it was written; at start-up it is replaced by SomaFM's current list
(channels.json), so new and seasonal channels show up without a code
change. Streams are plain Icecast MP3 at 128 kbps on several mirror
servers; a reconnect moves on to the next mirror. A station is saved once
it is heard, so the next start, also after the power was cut, plays the
one played last.

Playback is an mpv subprocess pinned to ALSA at 48 kHz (the CM108 in
the target amp only does 16bit/48kHz). Launching mpv takes the Zero W
several seconds of CPU time, so one mpv is launched at start-up and
stays: stations, volume and pause all go through its JSON IPC socket.
With nothing to play it idles with the sound card closed, which leaves
the USB DAC to bluealsa-aplay. An mpv that died or does not answer is
replaced.

Threading: the UI calls select()/stop() synchronously (they are quick)
and runs start() in a worker thread because mpv may still be launching.
Every select()/stop() bumps a generation counter; start() only plays if
its token is still current, so a slow, stale start can never begin
playing after the user switched station or mode.

Reconnect: if a stream ends or does not open (mpv goes idle), or mpv
dies, a reconnect is scheduled with back-off (RETRY_DELAYS). The UI loop
calls poll() a few times per second, which hands back a start token once
it is due. After the last delay it goes on trying at that interval, for
as long as it takes: nobody may be there to pick the station again.
Playing steadily for STABLE_SECS resets the back-off. While there is no
route to the internet (at boot, before the Wi-Fi is up, or after it
dropped), a start waits for one and stays "connecting", so it plays as
soon as the network is back.

A loaded stream does not mean sound: it can take a while to start, and
it can stall. While one is loaded, a watcher thread asks mpv once a
second whether audio is really going out; until it is, the state stays
"connecting" and the STABLE_SECS clock does not run.
"""

import json
import logging
import os
import re
import socket
import subprocess
import threading
import time
import urllib.request

log = logging.getLogger(__name__)

CHANNELS_URL = "https://api.somafm.com/channels.json"
# The servers SomaFM's own .pls playlists point to, in their order.
MIRRORS = ("ice6", "ice4", "ice2", "ice5")
LIST_RETRY_DELAYS = (10, 30, 60, 300)   # seconds; then every 300 s
SETTLE_SECS = 0.3   # wait before starting: skipping through stations
                    # does not connect to each one passed
MPV_READY_SECS = 30  # longest wait for a new mpv to answer
# mpv's control socket. /run/pi-zero-tuner is the service's
# RuntimeDirectory (root-only, 0700), not world-writable /tmp where
# another local user could pre-create or swap the path.
IPC_PATH = os.path.join(
    os.environ.get("RUNTIME_DIRECTORY", "/run/pi-zero-tuner"), "mpv.sock")
STATION_PATH = "/var/lib/pi-zero-tuner/station"   # id and name


class Station:
    def __init__(self, ident, name):
        self.id = ident       # SomaFM channel id, e.g. "groovesalad"
        self.name = name      # display name

    def url(self, attempt=0):
        """Stream URL; each further attempt uses the next mirror."""
        host = MIRRORS[attempt % len(MIRRORS)]
        return "https://%s.somafm.com/%s-128-mp3" % (host, self.id)


STATIONS = [Station(i, n) for i, n in (
    ('beatblender', 'Beat Blender'),
    ('brfm', 'Black Rock FM'),
    ('bootliquor', 'Boot Liquor'),
    ('bossa', 'Bossa Beyond'),
    ('chillits', 'Chillits Radio'),
    ('christmas', 'Christmas Lounge'),
    ('xmasrocks', 'Christmas Rocks!'),
    ('cliqhop', 'cliqhop idm'),
    ('covers', 'Covers'),
    ('darkzone', 'The Dark Zone'),
    ('deepspaceone', 'Deep Space One'),
    ('defcon', 'DEF CON Radio'),
    ('deptstore', 'Department Store Christmas'),
    ('digitalis', 'Digitalis'),
    ('doomed', 'Doomed'),
    ('dronezone', 'Drone Zone'),
    ('dz2', 'Drone Zone 2'),
    ('dubstep', 'Dub Step Beyond'),
    ('fluid', 'Fluid'),
    ('folkfwd', 'Folk Forward'),
    ('groovesalad', 'Groove Salad'),
    ('groovesalad2', 'Groove Salad 2'),
    ('gsclassic', 'Groove Salad Classic'),
    ('reggae', 'Heavyweight Reggae'),
    ('illstreet', 'Illinois Street Lounge'),
    ('insound', 'The In-Sound'),
    ('indiepop', 'Indie Pop Rocks!'),
    ('jollysoul', "Jolly Ol' Soul"),
    ('seventies', 'Left Coast 70s'),
    ('lush', 'Lush'),
    ('metal', 'Metal Detector'),
    ('missioncontrol', 'Mission Control'),
    ('n5md', 'n5MD Radio'),
    ('poptron', 'PopTron'),
    ('secretagent', 'Secret Agent'),
    ('7soul', 'Seven Inch Soul'),
    ('sf1033', 'SF 10-33'),
    ('sfinsf', 'SF in SF'),
    ('scanner', 'SF Police Scanner'),
    ('live', 'SomaFM Live'),
    ('specials', 'SomaFM Specials'),
    ('sonicuniverse', 'Sonic Universe'),
    ('spacestation', 'Space Station Soma'),
    ('suburbsofgoa', 'Suburbs of Goa'),
    ('synphaera', 'Synphaera Radio'),
    ('thistle', 'ThistleRadio'),
    ('tikitime', 'Tiki Time'),
    ('thetrip', 'The Trip'),
    ('u80s', 'Underground 80s'),
    ('vaporwaves', 'Vaporwaves'),
    ('xmasinfrisko', 'Xmas in Frisko'),
)]


def valid_id(ident):
    """The id goes into a URL: accept only what SomaFM uses."""
    return isinstance(ident, str) and re.fullmatch(r"[a-z0-9]+", ident)


def online():
    """Whether there is a default route (IPv4), that is, a way out to the
    internet. True if that cannot be told."""
    try:
        with open("/proc/net/route", encoding="ascii") as fh:
            return any(line.split()[1] == "00000000"
                       for line in fh.readlines()[1:] if line.strip())
    except (OSError, IndexError):
        return True


def fetch_stations():
    """SomaFM's current channel list (network I/O)."""
    with urllib.request.urlopen(CHANNELS_URL, timeout=10) as resp:
        channels = json.load(resp)["channels"]
    stations = []
    for ch in channels:
        ident, name = ch.get("id"), (ch.get("title") or "").strip()
        if valid_id(ident) and name:
            stations.append(Station(ident, name))
    if not stations:
        raise ValueError("no channels in %s" % CHANNELS_URL)
    return stations


class RadioPlayer:
    RETRY_DELAYS = (2, 5, 10, 30, 60)   # seconds, then every 60 s
    STABLE_SECS = 30                    # playing this long resets back-off

    def __init__(self, alsa_device="default", volume=80):
        self.alsa_device = alsa_device
        self.volume = volume     # in mpv, on top of the USB device's own
        self.index = 0
        self._mpv = None         # the mpv process, playing or idle
        self.playing = False     # a stream is loaded
        self.connecting = False  # between select() and loading a stream
        self.retry_at = None     # monotonic time a reconnect is due
        self._retries = 0
        self._audio = None       # None (no sound) | "playing" | "paused"
        self._audio_since = None  # monotonic time sound started
        self._played = 0         # seconds played before _play_since
        self._play_since = None  # monotonic time, None while paused
        self.stream_info = (None, None)  # bits/s, Hz; None = unknown
        self._gen = 0
        self._lock = threading.Lock()
        self.stations = list(STATIONS)
        self._saved = None       # the station in STATION_PATH, as text
        self._load_station()
        threading.Thread(target=self._refresh_stations, daemon=True,
                         name="stations").start()
        try:
            self._launch_locked()   # ready before the radio is wanted
        except OSError as exc:
            log.warning("radio: cannot launch mpv: %s", exc)

    @property
    def station(self):
        return self.stations[self.index]

    def _load_station(self):
        """Select the station saved last. One that is not in the built-in
        list is added, so it can be played before SomaFM's list is there."""
        try:
            with open(STATION_PATH, encoding="utf-8") as fh:
                text = fh.read().strip()
        except (OSError, ValueError):
            return                 # none saved yet
        ident, _, name = text.partition(" ")
        if not (valid_id(ident) and name):
            return
        self._saved = text
        ids = [st.id for st in self.stations]
        if ident not in ids:
            ids.append(ident)
            self.stations.append(Station(ident, name))
        self.index = ids.index(ident)

    def save_station(self, station=None):
        """Keep a station, by default the selected one, for the next start.
        Writes to the SD card only if it is another one than last time, and
        so that a power cut leaves the old file or the new one."""
        if station is None:
            with self._lock:
                station = self.station
        text = "%s %s" % (station.id, station.name)
        if text == self._saved:
            return
        temp = STATION_PATH + ".new"
        try:
            with open(temp, "w", encoding="utf-8") as fh:
                fh.write(text + "\n")
                fh.flush()
                os.fsync(fh.fileno())
            os.replace(temp, STATION_PATH)
            self._saved = text
        except OSError as exc:
            log.warning("radio: cannot save the station: %s", exc)

    def _refresh_stations(self):
        """Thread: replace the built-in list with SomaFM's current one,
        retrying until the network is up."""
        attempt = 0
        while True:
            try:
                stations = fetch_stations()
                break
            except Exception as exc:
                delay = LIST_RETRY_DELAYS[
                    min(attempt, len(LIST_RETRY_DELAYS) - 1)]
                attempt += 1
                log.info("radio: station list not updated (%s); "
                         "retry in %ss", exc, delay)
                time.sleep(delay)
        with self._lock:
            # Stay on the same station; if it is gone, on the same place.
            current = self.station.id
            ids = [st.id for st in stations]
            self.index = (ids.index(current) if current in ids
                          else min(self.index, len(stations) - 1))
            self.stations = stations
        log.info("radio: %d stations from SomaFM", len(stations))

    @property
    def state(self):
        """connecting | playing | paused | retrying | stopped"""
        if self.connecting:
            return "connecting"
        if self.playing:
            return self._audio or "connecting"
        if self.retry_at is not None:
            return "retrying"
        return "stopped"

    @property
    def elapsed(self):
        """Seconds of sound since this playback started."""
        since = self._play_since
        return self._played + (time.monotonic() - since if since else 0)

    def _reset_retry_locked(self):
        self._retries = 0
        self.retry_at = None

    # -- control (call from the UI thread) -----------------------------
    def select(self, index=None, delta=0):
        """Choose a station, stop current playback and invalidate any
        pending start(). Returns the token to pass to start()."""
        with self._lock:
            if index is not None:
                self.index = index % len(self.stations)
            self.index = (self.index + delta) % len(self.stations)
            self._gen += 1
            self._stop_locked()
            self._reset_retry_locked()
            self.connecting = True
            return self._gen

    def stop(self):
        with self._lock:
            self._gen += 1
            self._stop_locked()
            self._reset_retry_locked()
            self.connecting = False

    def poll(self):
        """Call periodically from the UI thread. Detects an mpv that
        died and returns a start() token when a reconnect is due, else
        None. Never blocks: skips the check if the lock is busy."""
        if not self._lock.acquire(blocking=False):
            return None
        try:
            now = time.monotonic()
            if self.playing:
                code = self._mpv.poll()
                if code is not None:
                    self._stop_locked()
                    self._schedule_retry_locked(
                        "mpv exited (exit code %s)" % code)
                elif (self._retries and self._audio_since is not None
                      and now - self._audio_since > self.STABLE_SECS):
                    self._retries = 0
            if self.retry_at is not None and now >= self.retry_at:
                self.retry_at = None
                self._gen += 1
                self.connecting = True
                log.info("radio: reconnecting %s", self.station.name)
                return self._gen
            return None
        finally:
            self._lock.release()

    def _schedule_retry_locked(self, reason):
        self.connecting = False
        delay = self.RETRY_DELAYS[
            min(self._retries, len(self.RETRY_DELAYS) - 1)]
        self._retries += 1
        self.retry_at = time.monotonic() + delay
        log.warning("radio: %s: %s; retry %d in %ss", self.station.name,
                    reason, self._retries, delay)

    # -- worker --------------------------------------------------------
    def start(self, token):
        """Play the station chosen by select(), after a short pause in
        case another button press supersedes it; then does nothing."""
        asked = time.monotonic()
        time.sleep(SETTLE_SECS)
        if not self._wait_for_network(token):
            return False
        ready = self._wait_for_mpv(token)
        with self._lock:
            if token != self._gen:
                return False
            station = self.station
            url = station.url(self._retries)
            log.info("radio: playing %s -> %s", station.name, url)
            # Pause and volume outlive a stream, so set them each time.
            if not (ready
                    and self._command("set_property", "pause", False)
                    and self._command("set_property", "volume", self.volume)
                    and self._command("loadfile", url)):
                self._kill_locked()
                self._stop_locked()
                self._schedule_retry_locked("mpv does not answer")
                return False
            self.connecting = False
            self.playing = True
            threading.Thread(target=self._watch_audio, args=(token, asked),
                             daemon=True).start()
            return True

    def _wait_for_network(self, token):
        """Wait until there is a way out to the internet. Returns False if
        the start was superseded meanwhile."""
        while not online():
            if token != self._gen:
                return False
            time.sleep(1)
        return True

    def _wait_for_mpv(self, token):
        """Launch mpv if there is none and wait until it answers. The
        lock is not held while waiting, so buttons keep working. Returns
        False if it does not answer or the start was superseded."""
        deadline = time.monotonic() + MPV_READY_SECS
        while time.monotonic() < deadline:
            with self._lock:
                if token != self._gen:
                    return False
                try:
                    if self._mpv is None or self._mpv.poll() is not None:
                        self._launch_locked()
                except OSError as exc:
                    log.error("radio: cannot launch mpv: %s", exc)
                    return False
            if self._get_property("idle-active") is not None:
                return True
            time.sleep(0.1)
        return False

    def _watch_audio(self, token, asked):
        """Thread: track whether sound is coming out, until this playback
        stops or is superseded. Polls often until the first sound, so the
        screen says "playing" as soon as it can be heard."""
        heard = False
        while True:
            heard_now = None     # the station, when its sound has started
            # Idle although a stream was loaded: it ended or never opened.
            ended = self._get_property("idle-active") is True
            audio = self._query_audio()
            info = self._query_stream_info() if audio == "playing" else None
            with self._lock:
                if token != self._gen or not self.playing:
                    return
                if ended:
                    self._stop_locked()
                    self._schedule_retry_locked("stream ended" if heard
                                                else "stream did not open")
                    return
                if audio != self._audio:
                    self._played = self.elapsed
                    self._play_since = (time.monotonic()
                                        if audio == "playing" else None)
                self._audio = audio
                if info:
                    self.stream_info = info
                if audio == "playing" and not heard:
                    heard = True
                    heard_now = self.station
                    log.info("radio: sound after %.1fs",
                             time.monotonic() - asked)
                if audio is None:
                    self._audio_since = None
                elif self._audio_since is None:
                    self._audio_since = time.monotonic()
            if heard_now:
                self.save_station(heard_now)
            time.sleep(1 if heard else 0.2)

    def play(self, index=None):
        """Convenience: select + start in the calling thread."""
        return self.start(self.select(index))

    def next_station(self, delta=1):
        return self.start(self.select(delta=delta))

    # -- the mpv process -----------------------------------------------
    def _mpv_cmd(self):
        return ["mpv", "--idle=yes", "--no-video", "--really-quiet",
                "--ao=alsa",
                "--audio-device=alsa/%s" % self.alsa_device,
                "--audio-samplerate=48000",
                "--audio-format=s16",
                # The spectrum analyzer looks ahead in this buffer (LEAD in
                # spectrum.py); mpv's own 0.1 s is too short for that.
                "--alsa-buffer-time=200000",
                # No Lua scripts: nothing here uses them, and the ytdl
                # hook would run yt-dlp (seconds on a Zero W) whenever a
                # stream fails to open, delaying the reconnect.
                "--load-scripts=no", "--ytdl=no",
                "--volume=%d" % self.volume,
                "--cache=yes", "--cache-secs=10",
                "--input-ipc-server=%s" % IPC_PATH]

    def _launch_locked(self):
        try:
            os.unlink(IPC_PATH)
        except OSError:
            pass
        self._mpv = subprocess.Popen(
            self._mpv_cmd(), stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def _kill_locked(self):
        if self._mpv is None:
            return
        self._mpv.terminate()
        try:
            self._mpv.wait(timeout=3)
        except subprocess.TimeoutExpired:
            self._mpv.kill()
            self._mpv.wait()
        self._mpv = None

    def _stop_locked(self):
        # Must end in silence: an mpv that does not obey is killed.
        if self.playing and not self._command("stop"):
            self._kill_locked()
        self.playing = False
        self._audio = None
        self._audio_since = None
        self._played = 0
        self._play_since = None
        self.stream_info = (None, None)

    # -- mpv IPC -------------------------------------------------------
    def _ipc(self, command):
        """Send a command; return mpv's reply as a dict, or None."""
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.settimeout(2)
                s.connect(IPC_PATH)
                s.sendall((json.dumps({"command": command}) + "\n").encode())
                # mpv also sends events to every client; skip those.
                with s.makefile(encoding="utf-8", errors="replace") as lines:
                    for line in lines:
                        msg = json.loads(line)
                        if "event" not in msg:
                            return msg
        except (OSError, ValueError) as exc:
            log.debug("mpv IPC failed: %s", exc)
        return None

    def _command(self, *command):
        """Send a command; return whether mpv carried it out."""
        return (self._ipc(command) or {}).get("error") == "success"

    def _get_property(self, name):
        return (self._ipc(["get_property", name]) or {}).get("data")

    def _query_audio(self):
        if self._get_property("pause"):
            return "paused"
        # core-idle is false only while audio is actually playing: it is
        # true while opening, buffering or stalled.
        if self._get_property("core-idle") is False:
            return "playing"
        return None

    def _query_stream_info(self):
        return (self._get_property("audio-bitrate"),
                self._get_property("audio-params/samplerate"))

    def set_volume(self, volume):
        if volume == self.volume:
            return
        self.volume = volume
        if self.playing:
            self._ipc(["set_property", "volume", self.volume])

    def toggle_pause(self):
        if self.playing:
            self._ipc(["cycle", "pause"])
