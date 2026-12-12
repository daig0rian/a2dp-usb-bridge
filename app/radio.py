"""Internet radio: station presets + mpv playback to the USB DAC.

Sources:
  * SomaFM       - plain Icecast MP3 URLs, no auth.
  * NHK らじる★らじる - HLS URLs change occasionally, so resolve the
                   Tokyo area URLs from NHK's config XML at play time.
  * radiko       - streamlink's radiko plugin handles auth1/auth2;
                   we ask it for the stream URL and hand that to mpv.
                   Area is judged by IP (Tokyo assumed).

Playback is an mpv subprocess pinned to ALSA at 48 kHz (the CM108 in
the target amp only does 16bit/48kHz). Volume/pause go through mpv's
JSON IPC socket so station changes are the only restarts.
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
        """Return a playable stream URL (may do network I/O)."""
        if self.kind == "url":
            return self.ref
        if self.kind == "nhk":
            return _nhk_url(self.ref)
        if self.kind == "radiko":
            return _radiko_url(self.ref)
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


def _radiko_url(station_id):
    page = "https://radiko.jp/#!/live/%s" % station_id
    out = subprocess.run(
        ["streamlink", "--stream-url", page, "best"],
        capture_output=True, text=True, timeout=60, check=True)
    url = out.stdout.strip().splitlines()[-1].strip()
    if not url.startswith("http"):
        raise RuntimeError("streamlink returned no URL: %r" % out.stdout)
    return url


class RadioPlayer:
    def __init__(self, alsa_device="default", volume=80):
        self.alsa_device = alsa_device
        self.volume = volume
        self.index = 0
        self.proc = None
        self.playing = False
        self._lock = threading.Lock()

    @property
    def station(self):
        return STATIONS[self.index]

    def play(self, index=None):
        with self._lock:
            if index is not None:
                self.index = index % len(STATIONS)
            self._stop_locked()
            station = self.station
            log.info("radio: resolving %s", station.name)
            url = station.resolve()
            log.info("radio: playing %s -> %s", station.name, url)
            try:
                os.unlink(IPC_PATH)
            except OSError:
                pass
            self.proc = subprocess.Popen(
                ["mpv", "--no-video", "--really-quiet",
                 "--ao=alsa",
                 "--audio-device=alsa/%s" % self.alsa_device,
                 "--audio-samplerate=48000",
                 "--audio-format=s16",
                 "--volume=%d" % self.volume,
                 "--cache=yes", "--cache-secs=10",
                 "--input-ipc-server=%s" % IPC_PATH,
                 url],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.playing = True

    def stop(self):
        with self._lock:
            self._stop_locked()

    def _stop_locked(self):
        if self.proc is not None:
            self.proc.terminate()
            try:
                self.proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                self.proc.kill()
                self.proc.wait()
            self.proc = None
        self.playing = False

    def next_station(self, delta=1):
        self.play(self.index + delta)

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
