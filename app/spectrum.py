"""Spectrum analyzer data: what is audible right now, as bar heights.

Both audio paths (mpv and bluealsa-aplay) play through the "a2dptap" ALSA
plugin (alsa/pcm_a2dptap.c), which keeps the last second or so of audio in
a ring buffer in shared memory. Audio is written there when it enters the
sound card's buffer, up to half a second before it is heard, so the kernel
is asked how far playback is behind. Calculating the bars and sending them
to the LCD takes time too, so the window is taken where playback will be
when they are on the screen. That keeps the bars in step with the sound.

Reading never affects playback. With no ring or nothing playing the bars
just fall to zero.
"""

import glob
import mmap
import os
import time

import numpy as np

TAP_PATH = "/run/a2dp-tap"     # same as in /etc/asound.conf
_MAGIC = 0x50415431
_HEADER = 4                    # uint32: magic, rate, frames, pos

BANDS = 19
FFT_SIZE = 2048                # 43 ms at 48 kHz; separates the bass bars
F_LOW, F_HIGH = 50, 16000      # Hz

# Seconds from reading the audio to the middle of the time its bars are
# seen, measured on the Zero W: 20 ms to calculate and draw, 30 ms until the
# LCD shows them (the kernel waits up to 20 ms, see fps in config-tuner.txt)
# and half of a 50 ms frame. The players' ALSA buffers must be longer than
# this plus half an FFT window, or there is no audio to look ahead to.
LEAD = 0.075

RANGE_DB = 28                  # level difference from empty to full bar
TILT_DB = 1.5                  # per octave; music is weaker towards treble
FLOOR_DB = -62                 # auto gain never amplifies beyond this
GAIN_RISE, GAIN_FALL = 30, 3   # dB per second

FALL = 2.6                     # bar, full heights per second
PEAK_HOLD = 0.45               # seconds a peak marker stays
PEAK_GRAVITY = 1.6             # full heights per second^2


class Tap:
    """Reads the audio around the one being heard from the plugin's ring
    buffer."""

    def __init__(self, path=TAP_PATH, proc="/proc/asound"):
        self.path = path
        self.proc = proc
        self.rate = 48000
        self._head = self._pcm = None
        self._status_paths = []
        self._rescan_at = 0

    def _open(self):
        try:
            with open(self.path, "rb") as fh:
                size = os.fstat(fh.fileno()).st_size
                mm = mmap.mmap(fh.fileno(), size, access=mmap.ACCESS_READ)
        except (OSError, ValueError):
            return False           # nothing has been played yet
        head = np.frombuffer(mm, np.uint32, _HEADER)
        frames = int(head[2])
        if head[0] != _MAGIC or size < _HEADER * 4 + frames * 4:
            return False
        self._head = head
        self._pcm = np.frombuffer(
            mm, np.int16, frames * 2, _HEADER * 4).reshape(frames, 2)
        return True

    def _delay(self):
        """Frames between the last one written and the one being heard,
        or None if no sound card is playing."""
        now = time.monotonic()
        if now >= self._rescan_at:     # USB cards come and go
            self._rescan_at = now + 5
            self._status_paths = glob.glob(
                self.proc + "/card*/pcm*p/sub*/status")
        for path in self._status_paths:
            try:
                with open(path) as fh:
                    text = fh.read()
            except OSError:
                continue
            if "state: RUNNING" not in text:
                continue
            for line in text.splitlines():
                if line.startswith("delay"):
                    return max(0, int(line.split(":")[1]))
        return None

    def read(self, count, ahead=0):
        """`count` frames, mono, -1..1, with the one heard `ahead` seconds
        from now in the middle, or the latest there are if it is not written
        yet; None if silent."""
        delay = self._delay()
        if delay is None or (self._head is None and not self._open()):
            return None
        self.rate = int(self._head[1]) or 48000
        frames = len(self._pcm)
        behind = delay - round(ahead * self.rate) - count // 2
        end = int(self._head[3]) - min(max(behind, 0), frames - count)
        start = (end - count) % frames
        part = self._pcm[start:start + count]
        if len(part) < count:
            part = np.concatenate((part, self._pcm[:count - len(part)]))
        return part.sum(axis=1, dtype=np.float32) / 65536


class Spectrum:
    """Bar heights and peak markers (0..1), updated once per frame."""

    def __init__(self, tap=None):
        self.tap = tap or Tap()
        self.bars = np.zeros(BANDS, np.float32)
        self.peaks = np.zeros(BANDS, np.float32)
        self._peak_age = np.zeros(BANDS, np.float32)
        self._window = np.hanning(FFT_SIZE).astype(np.float32)
        self._scale = (2 / self._window.sum()) ** 2
        self._gain_ref = -20.0
        self._rate = None

    @property
    def idle(self):
        return not self.peaks.any()

    def _set_rate(self, rate):
        self._rate = rate
        hz = np.geomspace(F_LOW, F_HIGH, BANDS + 1)
        bins = np.rint(hz * FFT_SIZE / rate).astype(int)
        for i in range(1, len(bins)):      # at least one bin per bar
            bins[i] = max(bins[i], bins[i - 1] + 1)
        self._bins = np.minimum(bins, FFT_SIZE // 2)
        self._tilt = (TILT_DB * np.log2(hz[:-1] / 1000)).astype(np.float32)

    def _measure(self, samples, dt):
        if self.tap.rate != self._rate:
            self._set_rate(self.tap.rate)
        spec = np.fft.rfft(samples * self._window)
        power = (spec.real ** 2 + spec.imag ** 2) * self._scale
        band = np.add.reduceat(power[:self._bins[-1]], self._bins[:-1])
        db = 10 * np.log10(band + 1e-12) + self._tilt
        # Auto gain: the bars show the music, not the volume setting.
        top = float(db.max())
        step = min(max(top - self._gain_ref, -GAIN_FALL * dt),
                   GAIN_RISE * dt)
        self._gain_ref = max(self._gain_ref + step, FLOOR_DB + RANGE_DB)
        return np.clip((db - self._gain_ref) / RANGE_DB + 1, 0, 1)

    def update(self, dt):
        samples = self.tap.read(FFT_SIZE, LEAD)
        if samples is None:
            target = 0
        else:
            target = self._measure(samples, dt)
        # Bars jump up and fall at a constant speed; peak markers hang,
        # then drop faster and faster.
        self.bars = np.maximum(self.bars - FALL * dt, target)
        np.maximum(self.bars, 0, out=self.bars)
        self._peak_age += dt
        falling = np.maximum(self._peak_age - PEAK_HOLD, 0)
        self.peaks -= PEAK_GRAVITY * falling * dt
        hit = self.bars >= self.peaks
        self.peaks = np.where(hit, self.bars, self.peaks)
        self._peak_age[hit] = 0
