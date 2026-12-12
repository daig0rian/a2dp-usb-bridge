"""ST7789V driver for the WaveShare 1.3inch 240x240 LCD HAT.

SPI0: SCLK=GPIO11 MOSI=GPIO10 CS=GPIO8(CE0) DC=GPIO25 RST=GPIO27 BL=GPIO24.
Only moves pixels; what to draw is decided in ui.py. Any rectangle can be
updated on its own: a full frame takes over 20 ms on the SPI bus, too long
for the moving parts of the screen to redraw everything each time.

If the hardware (spidev / RPi.GPIO) is unavailable, `ok` stays False and
the app runs headless on a dev machine.
"""

import logging

log = logging.getLogger(__name__)

PIN_DC, PIN_RST, PIN_BL = 25, 27, 24

try:
    import spidev
    import RPi.GPIO as GPIO
    _HW = True
except ImportError as exc:  # pragma: no cover - dev machine path
    log.warning("LCD hardware libs unavailable (%s); running headless", exc)
    _HW = False


class LCD:
    def __init__(self):
        self.ok = False
        if not _HW:
            return
        try:
            GPIO.setmode(GPIO.BCM)
            GPIO.setwarnings(False)
            for pin in (PIN_DC, PIN_RST, PIN_BL):
                GPIO.setup(pin, GPIO.OUT)
            self.spi = spidev.SpiDev()
            self.spi.open(0, 0)
            self.spi.max_speed_hz = 40_000_000
            self.spi.mode = 0b00
            self._init_panel()
            GPIO.output(PIN_BL, GPIO.HIGH)
            self.ok = True
        except Exception:
            log.exception("LCD init failed; continuing headless")

    # -- low level -----------------------------------------------------
    def _cmd(self, byte):
        GPIO.output(PIN_DC, GPIO.LOW)
        self.spi.writebytes([byte])

    def _data(self, data):
        GPIO.output(PIN_DC, GPIO.HIGH)
        if isinstance(data, int):
            data = [data]
        # spidev writebytes has a size limit; writebytes2 handles lists
        # of any length via chunking internally.
        self.spi.writebytes2(data)

    def _init_panel(self):
        import time
        GPIO.output(PIN_RST, GPIO.HIGH); time.sleep(0.05)
        GPIO.output(PIN_RST, GPIO.LOW);  time.sleep(0.05)
        GPIO.output(PIN_RST, GPIO.HIGH); time.sleep(0.12)
        self._cmd(0x11); time.sleep(0.12)          # sleep out
        # MADCTL: RGB, upright with the joystick on the left
        self._cmd(0x36); self._data(0x70)
        self._cmd(0x3A); self._data(0x05)          # COLMOD: 16bpp RGB565
        self._cmd(0xB2); self._data([0x0C, 0x0C, 0x00, 0x33, 0x33])  # porch
        self._cmd(0xB7); self._data(0x35)          # gate control
        self._cmd(0xBB); self._data(0x19)          # VCOM
        self._cmd(0xC0); self._data(0x2C)          # LCM control
        self._cmd(0xC2); self._data(0x01)          # VDV/VRH enable
        self._cmd(0xC3); self._data(0x12)          # VRH
        self._cmd(0xC4); self._data(0x20)          # VDV
        self._cmd(0xC6); self._data(0x0F)          # frame rate
        self._cmd(0xD0); self._data([0xA4, 0xA1])  # power control
        self._cmd(0xE0); self._data([0xD0, 0x04, 0x0D, 0x11, 0x13, 0x2B,
                                     0x3F, 0x54, 0x4C, 0x18, 0x0D, 0x0B,
                                     0x1F, 0x23])  # positive gamma
        self._cmd(0xE1); self._data([0xD0, 0x04, 0x0C, 0x11, 0x13, 0x2C,
                                     0x3F, 0x44, 0x51, 0x2F, 0x1F, 0x1F,
                                     0x20, 0x23])  # negative gamma
        self._cmd(0x21)                            # inversion on (IPS)
        self._cmd(0x29); time.sleep(0.05)          # display on

    def blit(self, x, y, pixels):
        """Show a 2-D numpy array of RGB565 pixels at (x, y)."""
        if not self.ok:
            return
        h, w = pixels.shape
        try:
            # The 240x240 ST7789V variant on this HAT needs no x/y offset.
            self._cmd(0x2A); self._data([0, x, 0, x + w - 1])
            self._cmd(0x2B); self._data([0, y, 0, y + h - 1])
            self._cmd(0x2C)
            self._data(pixels.astype(">u2").tobytes())  # panel byte order
        except Exception:
            log.exception("LCD push failed")
            self.ok = False
