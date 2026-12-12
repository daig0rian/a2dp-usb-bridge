"""Internet radio: station presets + mpv playback to the USB DAC.

Sources:
  * SomaFM       - plain Icecast MP3 URLs, no auth.
  * NHK らじる★らじる - HLS URLs change occasionally, so resolve the
                   Tokyo area URLs from NHK's config XML at play time.
  * radiko       - streamlink's radiko plugin handles auth1/auth2.
                   The HLS playlist and segments need the
                   X-Radiko-AuthToken header, which only streamlink
                   knows, so streamlink fetches the stream itself and
                   pipes it into mpv's stdin. Area is judged by IP
                   (Tokyo assumed).

Playback is an mpv subprocess pinned to ALSA at 48 kHz (the CM108 in
the target amp only does 16bit/48kHz). Volume/pause go through mpv's
JSON IPC socket so station changes are the only restarts.

Threading: the UI calls select()/stop() synchronously (they are quick)
and runs start() in a worker thread because resolving a station can do
network I/O. Every select()/stop() bumps a generation counter; start()
only launches mpv if its token is still current, so a slow, stale start
can never begin playing after the user switched station or mode.

Reconnect: the UI loop calls poll() a few times per second. If mpv (or
streamlink) exits while we think we are playing, or a start fails (e.g.
network down), a reconnect is scheduled with back-off (RETRY_DELAYS);
poll() hands back a start token once it is due. After the last delay we
give up and report "failed" until the user picks a station again.
Playing steadily for STABLE_SECS resets the back-off.

Running processes do not mean sound: radiko takes tens of seconds to
start, and a stream can stall. While they run, a watcher thread asks mpv
once a second whether audio is really going out; until it is, the state
stays "connecting" and the STABLE_SECS clock does not run.
"""

import json
import logging
import os
import socket
import subprocess
import threading
import time
import urllib.request
import xml.etree.ElementTree as ET

log = logging.getLogger(__name__)

NHK_CONFIG_URL = "https://www.nhk.or.jp/radio/config/config_web.xml"
# mpv's control socket. /run/a2dp-usb-bridge is the service's
# RuntimeDirectory (root-only, 0700), not world-writable /tmp where
# another local user could pre-create or swap the path.
IPC_PATH = os.path.join(
    os.environ.get("RUNTIME_DIRECTORY", "/run/a2dp-usb-bridge"), "mpv.sock")


class Station:
    def __init__(self, name, kind, ref):
        self.name = name      # display name
        self.kind = kind      # 'url' | 'nhk' | 'radiko'
        self.ref = ref        # URL / 'r1hls'... / radiko station id

    def resolve(self):
        """Return a URL to play (may do network I/O). For radiko this is
        the page URL handed to streamlink, not a stream URL."""
        if self.kind == "url":
            return self.ref
        if self.kind == "nhk":
            return _nhk_url(self.ref)
        if self.kind == "radiko":
            return "https://radiko.jp/#!/live/%s" % self.ref
        raise ValueError(self.kind)


STATIONS = [
    Station("Boot Liquor", "url",
            "https://ice1.somafm.com/bootliquor-128-mp3"),
    Station("Illinois Street Lounge", "url",
            "https://ice1.somafm.com/illstreet-128-mp3"),
    Station("Groove Salad", "url",
            "https://ice1.somafm.com/groovesalad-128-mp3"),
    Station("NHK R1 東京", "nhk", "r1hls"),
    Station("NHK R2", "nhk", "r2hls"),
    Station("NHK FM 東京", "nhk", "fmhls"),
    Station("TBSラジオ", "radiko", "TBS"),
    Station("文化放送", "radiko", "QRR"),
    Station("ニッポン放送", "radiko", "LFR"),
    Station("TOKYO FM", "radiko", "FMT"),
    Station("J-WAVE", "radiko", "FMJ"),
]


def _nhk_url(key):
    """Fetch NHK config XML and return the Tokyo HLS URL for key
    (r1hls / r2hls / fmhls)."""
    with urllib.request.urlopen(NHK_CONFIG_URL, timeout=10) as resp:
        root = ET.fromstring(resp.read())
    # Structure: stream_url/data/{area, areajp, r1hls, r2hls, fmhls}
    for data in root.iter("data"):
        area = (data.findtext("area") or "").lower()
        areajp = data.findtext("areajp") or ""
        if area == "tokyo" or "東京" in areajp:
            url = data.findtext(key)
            if url:
                return url.strip()
    raise RuntimeError("NHK Tokyo stream %s not found in config" % key)


class RadioPlayer:
    RETRY_DELAYS = (2, 5, 10, 30, 60)   # seconds, then give up
    STABLE_SECS = 30                    # playing this long resets back-off

    def __init__(self, alsa_device="default", volume=80):
        self.alsa_device = alsa_device
        self.volume = volume
        self.index = 0
        self.procs = []          # [mpv] or [streamlink, mpv]
        self.playing = False
        self.connecting = False  # between select() and mpv start
        self.retry_at = None     # monotonic time a reconnect is due
        self.failed = False      # gave up reconnecting
        self._retries = 0
        self._audio = None       # None (no sound) | "playing" | "paused"
        self._audio_since = None  # monotonic time sound started
        self._played = 0         # seconds played before _play_since
        self._play_since = None  # monotonic time, None while paused
        self.stream_info = (None, None)  # bits/s, Hz; None = unknown
        self._gen = 0
        self._lock = threading.Lock()

    @property
    def station(self):
        return STATIONS[self.index]

    @property
    def state(self):
        """connecting | playing | paused | retrying | failed | stopped"""
        if self.connecting:
            return "connecting"
        if self.playing:
            return self._audio or "connecting"
        if self.retry_at is not None:
            return "retrying"
        if self.failed:
            return "failed"
        return "stopped"

    @property
    def elapsed(self):
        """Seconds of sound since this playback started."""
        since = self._play_since
        return self._played + (time.monotonic() - since if since else 0)

    def _reset_retry_locked(self):
        self._retries = 0
        self.retry_at = None
        self.failed = False

    # -- control (call from the UI thread) -----------------------------
    def select(self, index=None, delta=0):
        """Choose a station, stop current playback and invalidate any
        pending start(). Returns the token to pass to start()."""
        with self._lock:
            if index is not None:
                self.index = index % len(STATIONS)
            self.index = (self.index + delta) % len(STATIONS)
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
        """Call periodically from the UI thread. Detects a player that
        died and returns a start() token when a reconnect is due, else
        None. Never blocks: skips the check if the lock is busy."""
        if not self._lock.acquire(blocking=False):
            return None
        try:
            now = time.monotonic()
            if self.playing:
                codes = [p.poll() for p in self.procs]
                if any(c is not None for c in codes):
                    self._stop_locked()
                    self._schedule_retry_locked(
                        "player exited (exit codes %s)" % codes)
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
        if self._retries >= len(self.RETRY_DELAYS):
            log.error("radio: %s: %s; giving up", self.station.name, reason)
            self.retry_at = None
            self.failed = True
            return
        delay = self.RETRY_DELAYS[self._retries]
        self._retries += 1
        self.retry_at = time.monotonic() + delay
        log.warning("radio: %s: %s; retry %d in %ss", self.station.name,
                    reason, self._retries, delay)

    # -- worker --------------------------------------------------------
    def start(self, token):
        """Resolve and play the station chosen by select(). Does network
        I/O without holding the lock; does nothing if superseded."""
        with self._lock:
            if token != self._gen:
                return False
            station = self.station
        try:
            log.info("radio: resolving %s", station.name)
            url = station.resolve()
        except Exception as exc:
            log.exception("radio: resolving %s failed", station.name)
            with self._lock:
                if token == self._gen:
                    self._schedule_retry_locked("resolve failed: %s" % exc)
            return False
        with self._lock:
            if token != self._gen:
                log.info("radio: %s superseded, not starting", station.name)
                return False
            log.info("radio: playing %s -> %s", station.name, url)
            try:
                self._spawn_locked(station, url)
            except OSError as exc:
                log.exception("radio: starting player failed")
                self._stop_locked()
                self._schedule_retry_locked("spawn failed: %s" % exc)
                return False
            self.connecting = False
            self.playing = True
            threading.Thread(target=self._watch_audio, args=(token,),
                             daemon=True).start()
            return True

    def _watch_audio(self, token):
        """Thread: track whether sound is coming out, until this playback
        stops or is superseded."""
        while True:
            audio = self._query_audio()
            info = self._query_stream_info() if audio == "playing" else None
            with self._lock:
                if token != self._gen or not self.playing:
                    return
                if audio != self._audio:
                    self._played = self.elapsed
                    self._play_since = (time.monotonic()
                                        if audio == "playing" else None)
                self._audio = audio
                if info:
                    self.stream_info = info
                if audio is None:
                    self._audio_since = None
                elif self._audio_since is None:
                    self._audio_since = time.monotonic()
            time.sleep(1)

    def play(self, index=None):
        """Convenience: select + start in the calling thread."""
        return self.start(self.select(index))

    def next_station(self, delta=1):
        return self.start(self.select(delta=delta))

    # -- processes -----------------------------------------------------
    def _mpv_cmd(self, source):
        return ["mpv", "--no-video", "--really-quiet",
                "--ao=alsa",
                "--audio-device=alsa/%s" % self.alsa_device,
                "--audio-samplerate=48000",
                "--audio-format=s16",
                "--volume=%d" % self.volume,
                "--cache=yes", "--cache-secs=10",
                "--input-ipc-server=%s" % IPC_PATH,
                source]

    def _spawn_locked(self, station, url):
        try:
            os.unlink(IPC_PATH)
        except OSError:
            pass
        if station.kind == "radiko":
            # streamlink adds the auth token header to every HLS request
            # and writes the raw stream to stdout. Its stderr goes to the
            # service journal for debugging.
            sl = subprocess.Popen(
                ["streamlink", "--stdout", "--loglevel", "warning",
                 url, "best"],
                stdin=subprocess.DEVNULL, stdout=subprocess.PIPE)
            mpv = subprocess.Popen(
                self._mpv_cmd("-"), stdin=sl.stdout,
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            # Drop our copy so streamlink gets SIGPIPE if mpv exits.
            sl.stdout.close()
            self.procs = [sl, mpv]
        else:
            mpv = subprocess.Popen(
                self._mpv_cmd(url), stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.procs = [mpv]

    def _stop_locked(self):
        for proc in self.procs:
            proc.terminate()
        for proc in self.procs:
            try:
                proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()
        self.procs = []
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
        self.volume = max(0, min(100, volume))
        if self.playing:
            self._ipc(["set_property", "volume", self.volume])

    def toggle_pause(self):
        if self.playing:
            self._ipc(["cycle", "pause"])
