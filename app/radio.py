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
"""

import json
import logging
import os
import socket
import subprocess
import threading
import urllib.request
import xml.etree.ElementTree as ET

log = logging.getLogger(__name__)

NHK_CONFIG_URL = "https://www.nhk.or.jp/radio/config/config_web.xml"
IPC_PATH = "/tmp/a2dp-usb-bridge-mpv.sock"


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
    def __init__(self, alsa_device="default", volume=80):
        self.alsa_device = alsa_device
        self.volume = volume
        self.index = 0
        self.procs = []          # [mpv] or [streamlink, mpv]
        self.playing = False
        self.connecting = False  # between select() and mpv start
        self._gen = 0
        self._lock = threading.Lock()

    @property
    def station(self):
        return STATIONS[self.index]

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
            self.connecting = True
            return self._gen

    def stop(self):
        with self._lock:
            self._gen += 1
            self._stop_locked()
            self.connecting = False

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
        except Exception:
            with self._lock:
                if token == self._gen:
                    self.connecting = False
            raise
        with self._lock:
            if token != self._gen:
                log.info("radio: %s superseded, not starting", station.name)
                return False
            log.info("radio: playing %s -> %s", station.name, url)
            self._spawn_locked(station, url)
            self.connecting = False
            self.playing = True
            return True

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

    # -- mpv IPC -------------------------------------------------------
    def _ipc(self, command):
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.settimeout(2)
                s.connect(IPC_PATH)
                s.sendall((json.dumps({"command": command}) + "\n").encode())
                return s.recv(4096)
        except OSError as exc:
            log.debug("mpv IPC failed: %s", exc)
            return None

    def set_volume(self, volume):
        self.volume = max(0, min(100, volume))
        if self.playing:
            self._ipc(["set_property", "volume", self.volume])

    def toggle_pause(self):
        if self.playing:
            self._ipc(["cycle", "pause"])
