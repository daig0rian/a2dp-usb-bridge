"""The 240x240 LCD of the WaveShare HAT, through the kernel's framebuffer.

The kernel drives the panel (see config-tuner.txt), so its console is on the
LCD while the system starts and shuts down. The app takes the screen over by
switching the console to graphics mode, in which the kernel draws no text.
systemd switches it back when the app ends, even by a crash (TTYReset= in
pi-zero-tuner.service), and the kernel then redraws the console.

Only moves pixels; what to draw is decided in ui.py. The framebuffer is
mapped into memory because the kernel then sends only the lines that were
touched; after a write() it would send the whole frame, which takes over
20 ms on the SPI bus.

Without that framebuffer (a dev machine) `ok` stays False and the app runs
headless.
"""

import glob
import logging
import mmap
import os

log = logging.getLogger(__name__)

try:
    import fcntl
    import numpy as np
    _LIBS = True
except ImportError as exc:  # pragma: no cover - dev machine path
    log.warning("LCD libs unavailable (%s); running headless", exc)
    _LIBS = False

WIDTH = HEIGHT = 240
DRIVER = "fb_st7789v"
# On or off only, no levels: 0 = on, 4 = off. systemd turns it back on when
# the app ends (ExecStopPost= in pi-zero-tuner.service).
BACKLIGHT = "/sys/class/backlight/%s/bl_power" % DRIVER
CONSOLE = "/dev/tty1"
KDSETMODE, KD_GRAPHICS = 0x4B3A, 1          # linux/kd.h


def _find_framebuffer():
    """The LCD's device; its number depends on what else is there."""
    for path in glob.glob("/sys/class/graphics/fb*/name"):
        with open(path) as fh:
            if fh.read().strip() == DRIVER:
                return "/dev/" + os.path.basename(os.path.dirname(path))
    raise OSError("no %s framebuffer" % DRIVER)


class LCD:
    def __init__(self):
        self.ok = False
        self._backlight = None      # unknown until set the first time
        if not _LIBS:
            return
        try:
            fd = os.open(_find_framebuffer(), os.O_RDWR)
            try:
                memory = mmap.mmap(fd, WIDTH * HEIGHT * 2)
            finally:
                os.close(fd)
            self._pixels = np.frombuffer(memory, np.uint16).reshape(
                HEIGHT, WIDTH)
            self._take_console()
            self.ok = True
        except Exception:
            log.exception("LCD init failed; continuing headless")

    @staticmethod
    def _take_console():
        fd = os.open(CONSOLE, os.O_RDWR | os.O_NOCTTY)
        try:
            fcntl.ioctl(fd, KDSETMODE, KD_GRAPHICS)
        finally:
            os.close(fd)

    def set_backlight(self, on):
        """Turn the backlight on or off; cheap to call when it already is."""
        if not self.ok or on == self._backlight:
            return
        # Not tried again on every call if it fails.
        self._backlight = on
        log.info("screen: %s", "on" if on else "off")
        try:
            with open(BACKLIGHT, "w") as fh:
                fh.write("0" if on else "4")
        except OSError:
            log.exception("cannot turn the backlight %s",
                          "on" if on else "off")

    def blit(self, x, y, pixels):
        """Show a 2-D numpy array of RGB565 pixels at (x, y)."""
        if self.ok:
            h, w = pixels.shape
            self._pixels[y:y + h, x:x + w] = pixels
