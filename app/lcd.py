"""ST7789V driver for the WaveShare 1.3inch 240x240 LCD HAT.

SPI0: SCLK=GPIO11 MOSI=GPIO10 CS=GPIO8(CE0) DC=GPIO25 RST=GPIO27 BL=GPIO24.
Rendering is done with PIL into a 240x240 RGB image, converted to RGB565
and pushed over SPI in one write. The conversion runs inside PIL (band
lookup tables), not per pixel in Python: on a Pi Zero W a pure-Python
loop over 57,600 pixels takes most of a second and freezes the button
loop that calls show().

If the hardware (spidev / RPi.GPIO) is unavailable the class degrades to
a no-op that just logs, so the app also runs headless on a dev machine.
"""

import logging

log = logging.getLogger(__name__)

WIDTH = HEIGHT = 240
PIN_DC, PIN_RST, PIN_BL = 25, 27, 24

try:
    import spidev
    import RPi.GPIO as GPIO
    from PIL import Image, ImageChops, ImageDraw, ImageFont
    _HW = True
except ImportError as exc:  # pragma: no cover - dev machine path
    log.warning("LCD hardware libs unavailable (%s); running headless", exc)
    _HW = False

_FONT_PATHS = (
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
    "/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
)


_FONTS = {}


def _load_font(size):
    # Cached: Noto Sans CJK is a ~20 MB .ttc; re-opening it for every
    # line of every frame is slow on a Zero W.
    font = _FONTS.get(size)
    if font is None:
        for path in _FONT_PATHS:
            try:
                font = ImageFont.truetype(path, size)
                break
            except OSError:
                continue
        else:
            font = ImageFont.load_default()
        _FONTS[size] = font
    return font


# RGB565 big-endian, split per output byte:
#   hi = RRRRRGGG  (r & 0xF8) | (g >> 5)
#   lo = GGGBBBBB  ((g << 3) & 0xE0) | (b >> 3)
# The two parts of each byte never share bits, so adding them (clipping
# never triggers) is the same as OR-ing them.
_LUT_R_HI = [v & 0xF8 for v in range(256)]
_LUT_G_HI = [v >> 5 for v in range(256)]
_LUT_G_LO = [(v << 3) & 0xE0 for v in range(256)]
_LUT_B_LO = [v >> 3 for v in range(256)]


def rgb565_bytes(img):
    """PIL image -> RGB565 big-endian bytes (2 bytes per pixel)."""
    r, g, b = img.convert("RGB").split()
    hi = ImageChops.add(r.point(_LUT_R_HI), g.point(_LUT_G_HI))
    lo = ImageChops.add(g.point(_LUT_G_LO), b.point(_LUT_B_LO))
    # "LA" is stored interleaved as L,A per pixel -> hi,lo per pixel.
    return Image.merge("LA", (hi, lo)).tobytes()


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
        self._cmd(0x36); self._data(0x00)          # MADCTL: RGB, no mirror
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

    def _push(self, img):
        # Window = full panel. The 240x240 ST7789V variant on this HAT
        # needs no x/y offset.
        self._cmd(0x2A); self._data([0, 0, 0, WIDTH - 1])
        self._cmd(0x2B); self._data([0, 0, 0, HEIGHT - 1])
        self._cmd(0x2C)
        self._data(rgb565_bytes(img))

    # -- UI ------------------------------------------------------------
    def show(self, mode, title, subtitle="", status=""):
        """Render one screen. mode: 'BT' / 'RADIO' / 'STOP'."""
        if not self.ok:
            log.info("[lcd] %s | %s | %s | %s", mode, title, subtitle, status)
            return
        img = Image.new("RGB", (WIDTH, HEIGHT), (10, 12, 20))
        d = ImageDraw.Draw(img)
        accent = {"BT": (60, 140, 255), "RADIO": (255, 160, 60)}.get(
            mode, (120, 120, 120))
        d.rectangle([0, 0, WIDTH, 44], fill=accent)
        d.text((12, 8), mode, font=_load_font(26), fill=(0, 0, 0))
        y = 60
        for line in _wrap(title, 13)[:3]:
            d.text((12, y), line, font=_load_font(24), fill=(240, 240, 240))
            y += 30
        y += 6
        for line in _wrap(subtitle, 17)[:2]:
            d.text((12, y), line, font=_load_font(18), fill=(170, 180, 200))
            y += 24
        d.text((12, HEIGHT - 30), status[:28], font=_load_font(16),
               fill=(140, 200, 140))
        try:
            self._push(img)
        except Exception:
            log.exception("LCD push failed")
            self.ok = False


def _wrap(text, width):
    text = (text or "").strip()
    if not text:
        return []
    lines, cur = [], ""
    for ch in text:
        cur += ch
        if len(cur) >= width:
            lines.append(cur)
            cur = ""
    if cur:
        lines.append(cur)
    return lines
