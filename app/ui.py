"""The screen, in the style of a late-90s desktop music player.

  title bar
  +------------------------------+   state icon, elapsed time, stream
  | >  12:34            128 kbps |   info or status text
  |                       44 kHz |
  | ||| | spectrum analyzer | || |
  +------------------------------+
  | song / station, scrolling    |
  +------------------------------+
  volume ----[]---     (RADIO) (BT)   which source is on
  [|<] [>] [||] [#] [>|]              light up with the joystick / keys

All artwork is drawn here in code, on a 120x120 grid that is doubled to
the panel's 240x240 pixels so it looks like the low-resolution skins of
the time. Coordinates below are grid units unless they say "px".

A thread of its own redraws the screen, so a slow frame never delays the
buttons. Only the spectrum and the scrolling line move all the time; every
other part is redrawn just when its content changes. On the Zero W's
single core the audio comes first: the thread runs at low priority and
never uses more than half of the CPU.
"""

import logging
import os
import threading
import time
from typing import NamedTuple, Optional

log = logging.getLogger(__name__)

try:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont
    from spectrum import BANDS, Spectrum
    _GFX = True
except ImportError as exc:  # pragma: no cover - dev machine path
    log.warning("graphics libs unavailable (%s); no screen", exc)
    _GFX = False


class View(NamedTuple):
    """What to show; built by the app for every frame."""
    mode: str = "STOP"              # BT | RADIO | STOP | OFF
    state: str = "stopped"          # playing | paused | stopped | busy
    title: str = ""                 # large line, scrolls if too long
    info: str = ""                  # small text, up to two lines
    elapsed: Optional[int] = None   # seconds, None = no clock
    volume: int = 0                 # percent


FRAME = 0.05                  # seconds per frame while something moves
IDLE_FRAME = 0.1
SCROLL_SPEED = 60             # px per second
SCROLL_HOLD = 1.5             # seconds a new text stands still first
SEPARATOR = "  ***  "         # between the end of the text and its repeat
VOLUME_SECS = 1.5             # how long a volume change is spelled out
PRESS_SECS = 0.18             # how long an on-screen button stays down

# Bitmap font with full Japanese coverage; 16 px is its native size.
FONT_PATHS = (
    "/usr/share/fonts/opentype/unifont/unifont_jp.otf",
    "/usr/share/fonts/opentype/unifont/unifont.otf",
)

BLACK = (0, 0, 0)
BODY = (52, 54, 78)
LIGHT = (116, 120, 152)
DARK = (22, 23, 36)
GRID = (26, 30, 44)
GREEN = (0, 226, 40)
DIM = (0, 70, 22)
GOLD = (206, 178, 96)
GOLD_DARK = (104, 84, 36)
WHITE = (226, 228, 238)
METAL = (176, 180, 196)
METAL_LIGHT = (232, 234, 242)
METAL_DARK = (96, 100, 120)
INK = (40, 42, 58)
PEAK = (176, 180, 190)
# bottom to top of a spectrum bar, and left to right of the volume bar
RAMP = ((20, 150, 24), (50, 206, 30), (216, 206, 44), (226, 120, 20),
        (232, 40, 24))

# x, y, width, height
TITLE = (2, 2, 116, 8)
DISPLAY = (3, 12, 114, 54)
CLOCK = (4, 13, 112, 18)
BARS = (4, 33, 112, 32)
MARQUEE = (3, 69, 114, 20)
TEXT = (4, 71, 112, 16)
VOLUME = (3, 91, 63, 9)
LAMPS = (69, 91, 48, 9)
BUTTONS = (3, 102, 114, 16)

_CAPS = {                     # 5 rows, most significant bit left
    "A": (4, 0x6, 0x9, 0xF, 0x9, 0x9), "B": (4, 0xE, 0x9, 0xE, 0x9, 0xE),
    "D": (4, 0xE, 0x9, 0x9, 0x9, 0xE), "E": (4, 0xF, 0x8, 0xE, 0x8, 0xF),
    "G": (4, 0x7, 0x8, 0xB, 0x9, 0x7), "I": (1, 1, 1, 1, 1, 1),
    "O": (4, 0x6, 0x9, 0x9, 0x9, 0x6), "P": (4, 0xE, 0x9, 0xE, 0x8, 0x8),
    "R": (4, 0xE, 0x9, 0xE, 0xA, 0x9), "S": (4, 0x7, 0x8, 0x6, 0x1, 0xE),
    "T": (5, 0x1F, 0x4, 0x4, 0x4, 0x4), "U": (4, 0x9, 0x9, 0x9, 0x9, 0x6),
    "N": (4, 0x9, 0xD, 0xB, 0x9, 0x9), "Z": (4, 0xF, 0x1, 0x2, 0x4, 0xF),
    "2": (4, 0xE, 0x1, 0x6, 0x8, 0xF), "-": (3, 0, 0, 7, 0, 0),
}

#    a      segments lit per digit
#  f   b
#    g
#  e   c
#    d
_DIGITS = ("abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgedc",
           "abc", "abcdefg", "abcdfg")
_SEGMENTS = {"a": (1, 0, 5, 1), "b": (6, 1, 1, 5), "c": (6, 7, 1, 5),
             "d": (1, 12, 5, 1), "e": (0, 7, 1, 5), "f": (0, 1, 1, 5),
             "g": (1, 6, 5, 1)}


def rgb565(img):
    """PIL image -> 2-D array of RGB565 pixels."""
    c = np.asarray(img.convert("RGB")).astype(np.uint16)
    return ((c[..., 0] & 0xF8) << 8 | (c[..., 1] & 0xFC) << 3
            | c[..., 2] >> 3)


def _color565(rgb):
    return rgb565(Image.new("RGB", (1, 1), rgb))[0, 0]


def _double(pixels):
    return pixels.repeat(2, axis=0).repeat(2, axis=1)


def _ramp(pos):
    """Colour at pos (0..1) along RAMP."""
    pos = min(max(pos, 0), 1) * (len(RAMP) - 1)
    i = min(int(pos), len(RAMP) - 2)
    return tuple(round(a + (b - a) * (pos - i))
                 for a, b in zip(RAMP[i], RAMP[i + 1]))


def _box(d, x, y, w, h, fill):
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill)


def _bevel(d, x, y, w, h, top, bottom):
    """One-unit 3-D edge: `top` on the top/left, `bottom` opposite."""
    _box(d, x, y, w, 1, top)
    _box(d, x, y, 1, h, top)
    _box(d, x, y + h - 1, w, 1, bottom)
    _box(d, x + w - 1, y, 1, h, bottom)


def _caps_width(text):
    return sum(_CAPS[ch][0] + 1 for ch in text) - 1


def _caps(d, x, y, text, fill):
    for ch in text:
        width, *rows = _CAPS[ch]
        for dy, row in enumerate(rows):
            for dx in range(width):
                if row >> (width - 1 - dx) & 1:
                    d.point((x + dx, y + dy), fill=fill)
        x += width + 1


def _icon(d, x, y, name, fill):
    """Transport symbols, 7 high."""
    if name == "play":
        for i, inset in enumerate((0, 0, 1, 1, 2, 3)):
            _box(d, x + i, y + inset, 1, 7 - inset * 2, fill)
    elif name == "paused":
        _box(d, x, y, 2, 7, fill)
        _box(d, x + 4, y, 2, 7, fill)
    elif name == "stopped":
        _box(d, x, y, 7, 7, fill)
    elif name == "busy":
        for i in range(3):
            _box(d, x + i * 3, y + 5, 2, 2, fill)
    elif name in ("previous", "next"):
        # Two triangles and a bar, mirrored for "previous".
        for i, inset in enumerate((0, 1, 2, 3, 0, 1, 2, 3, 0)):
            dx = i if name == "next" else 8 - i
            _box(d, x + dx, y + inset, 1, 7 - inset * 2, fill)


class UI:
    def __init__(self, lcd, get_view):
        self.lcd = lcd
        self._get_view = get_view
        self._pressed = {}          # on-screen button -> time it comes up
        self._drawn = {}            # part -> the content it now shows
        self._volume = None
        self._volume_until = 0
        self._logged = None

    def start(self):
        threading.Thread(
            target=self._run if _GFX and self.lcd.ok else self._run_headless,
            daemon=True, name="ui").start()

    def press(self, button):
        """Show an on-screen button as pushed for a moment. `button`:
        previous | play | paused | stopped | next."""
        self._pressed[button] = time.monotonic() + PRESS_SECS

    # -- thread --------------------------------------------------------
    def _run(self):
        try:
            # On Linux this applies to the calling thread only.
            os.setpriority(os.PRIO_PROCESS, threading.get_native_id(), 10)
        except (AttributeError, OSError):
            log.debug("cannot lower UI priority", exc_info=True)
        self._setup()
        last = time.monotonic()
        while self.lcd.ok:
            start, cpu = time.monotonic(), time.thread_time()
            dt, last = start - last, start
            try:
                moving = self.draw(self._get_view(), start, dt)
            except Exception:
                # Keep the screen alive: try again from a clean slate.
                log.exception("drawing failed")
                self._drawn.clear()
                time.sleep(2)
                continue
            rest = start + (FRAME if moving else IDLE_FRAME) - time.monotonic()
            time.sleep(max(rest, time.thread_time() - cpu))
        self._run_headless()

    def _run_headless(self):
        while True:
            view = self._get_view()
            shown = view._replace(elapsed=None)
            if shown != self._logged:
                self._logged = shown
                log.info("[screen] %s", " | ".join(
                    str(v) for v in shown if v is not None))
            time.sleep(1)

    # -- drawing -------------------------------------------------------
    def _setup(self):
        for path in FONT_PATHS:
            try:
                self._font = ImageFont.truetype(path, 16)
                break
            except OSError:
                continue
        else:
            log.error("font not found: %s", ", ".join(FONT_PATHS))
            self._font = ImageFont.load_default()
        self.spectrum = Spectrum()
        self._colors = {c: _color565(c) for c in (BLACK, GREEN, PEAK)}

        _, _, w, h = BARS
        self._bar_colors = np.array([_color565(_ramp(i / (h - 1)))
                                     for i in reversed(range(h))])[:, None]
        # Width of a bar with its gap, spread evenly over the panel.
        edges = np.rint(np.linspace(0, w + 1, BANDS + 1)).astype(int)
        self._bar_of = np.full(w, BANDS)        # BANDS = gap
        for i in range(BANDS):
            self._bar_of[edges[i]:edges[i + 1] - 1] = i
        self._from_top = np.arange(h)[:, None]
        grid = Image.new("RGB", (w, h), BLACK)
        for y in range(1, h, 2):
            for x in range(0, w, 2):
                grid.putpixel((x, y), GRID)
        self._grid = rgb565(grid)

        self._base = self._draw_base()
        self.lcd.blit(0, 0, _double(rgb565(self._base)))

    def _draw_base(self):
        img = Image.new("RGB", (120, 120), BODY)
        d = ImageDraw.Draw(img)
        _bevel(d, 0, 0, 120, 120, LIGHT, DARK)
        x, y, w, h = TITLE
        name = "PI-ZERO-TUNER"
        tw = _caps_width(name)
        tx = x + (w - tw) // 2
        for x0, x1 in ((x + 1, tx - 4), (tx + tw + 3, x + w - 1)):
            for dy in (2, 5):
                _box(d, x0, y + dy, x1 - x0, 1, GOLD)
                _box(d, x0, y + dy + 1, x1 - x0, 1, GOLD_DARK)
        _caps(d, tx, y + 2, name, WHITE)
        for x, y, w, h in (DISPLAY, MARQUEE):
            _box(d, x, y, w, h, BLACK)
            _bevel(d, x - 1, y - 1, w + 2, h + 2, DARK, LIGHT)
        return img

    def _part(self, name, rect, content, paint):
        """Repaint a rarely changing part if its content changed. paint
        draws in grid units and may return text to put on top, in px."""
        if self._drawn.get(name) == content:
            return
        self._drawn[name] = content
        x, y, w, h = rect
        img = self._base.crop((x, y, x + w, y + h))
        texts = paint(ImageDraw.Draw(img)) or ()      # x, y, text, scale
        img = img.resize((w * 2, h * 2), Image.NEAREST)
        for tx, ty, text, scale in texts:
            mask = self._text_mask(text, scale)
            img.paste(GREEN, (tx, ty), mask)
        self.lcd.blit(x * 2, y * 2, rgb565(img))

    def _text_mask(self, text, scale):
        """One line of text, 16 px high times scale, as a 1-bit image."""
        mask = Image.new("1", (max(1, int(self._font.getlength(text))), 16))
        d = ImageDraw.Draw(mask)
        d.fontmode = "1"
        d.text((0, 0), text, font=self._font, fill=1)
        return mask.resize((mask.width * scale, 16 * scale), Image.NEAREST)

    def draw(self, view, now, dt):
        """Bring the screen up to date. Returns whether anything moves."""
        if view.volume != self._volume:
            if self._volume is not None:
                self._volume_until = now + VOLUME_SECS
            self._volume = view.volume
        title = view.title
        if now < self._volume_until:
            title = "Volume: %d%%" % view.volume

        blink = now % 1 < 0.5
        clock = None
        if view.elapsed is not None and (view.state != "paused" or blink):
            clock = self._clock(view.elapsed, blink)
        icon = view.state if view.state != "busy" or blink else None
        self._part("clock", CLOCK, (icon, clock, view.info),
                   lambda d: self._paint_clock(d, icon, clock, view))
        self._part("volume", VOLUME, view.volume,
                   lambda d: self._paint_volume(d, view.volume))
        self._part("lamps", LAMPS, view.mode,
                   lambda d: self._paint_lamps(d, view.mode))
        down = tuple(b for b, until in tuple(self._pressed.items())
                     if now < until)
        self._part("buttons", BUTTONS, down,
                   lambda d: self._paint_buttons(d, down))
        scrolling = self._draw_marquee(title, now)
        self.spectrum.update(dt)
        self._draw_bars()
        return scrolling or bool(down) or not self.spectrum.idle

    @staticmethod
    def _clock(seconds, blink):
        minutes, seconds = divmod(int(seconds), 60)
        if minutes < 100:
            return "%02d:%02d" % (minutes, seconds)
        # Long radio sessions: hours and minutes, with a ticking colon.
        return "%02d%s%02d" % (minutes // 60 % 100, ":" if blink else " ",
                               minutes % 60)

    def _paint_clock(self, d, icon, clock, view):
        if icon:
            _icon(d, 3, 5, "play" if icon == "playing" else icon, GREEN)
        if clock:
            x = 15
            for ch in clock:
                if ch.isdigit():
                    for seg, (sx, sy, sw, sh) in _SEGMENTS.items():
                        lit = seg in _DIGITS[int(ch)]
                        _box(d, x + sx, 3 + sy, sw, sh, GREEN if lit else GRID)
                    x += 10
                else:
                    if ch == ":":
                        _box(d, x + 1, 6, 2, 2, GREEN)
                        _box(d, x + 1, 11, 2, 2, GREEN)
                    x += 5
        # Without a clock the text gets its place, large if it fits.
        if view.elapsed is None:
            tx, width = 32, CLOCK[2] * 2 - 32
            if ("\n" not in view.info
                    and self._font.getlength(view.info) * 2 <= width):
                return [(tx, 2, view.info, 2)]
        else:
            tx, width = 136, CLOCK[2] * 2 - 136
        lines = self._fit(view.info, width, 2)
        ty = (36 - 16 * len(lines)) // 2
        return [(tx, ty + 16 * i, line, 1) for i, line in enumerate(lines)]

    def _fit(self, text, width, count):
        """Split text into at most `count` lines of `width` px."""
        lines = []
        for line in text.split("\n"):
            while line and len(lines) < count:
                n = len(line)
                while self._font.getlength(line[:n]) > width:
                    n -= 1
                lines.append(line[:n].strip())
                line = line[n:]
        return lines[:count]

    @staticmethod
    def _paint_volume(d, volume):
        w = VOLUME[2]
        _box(d, 0, 2, w, 5, DARK)
        _box(d, 1, 3, w - 2, 3, _ramp(0.15 + volume / 100 * 0.85))
        _box(d, 0, 7, w, 1, LIGHT)
        x = round((w - 10) * volume / 100)
        _box(d, x, 0, 10, 9, METAL)
        _bevel(d, x, 0, 10, 9, METAL_LIGHT, METAL_DARK)
        for i in (3, 5):
            _box(d, x + i, 2, 1, 5, METAL_DARK)

    @staticmethod
    def _paint_lamps(d, mode):
        for x, w, name, label in ((0, 29, "RADIO", "RADIO"),
                                  (30, 18, "BT", "BT")):
            on = mode == name
            _box(d, x, 0, w, 9, DARK if on else BODY)
            _bevel(d, x, 0, w, 9, *((DARK, LIGHT) if on else (LIGHT, DARK)))
            _caps(d, x + w - 2 - _caps_width(label), 2, label,
                  GREEN if on else LIGHT)
            _box(d, x + 2, 3, 2, 3, GREEN if on else DIM)

    @staticmethod
    def _paint_buttons(d, down):
        names = ("previous", "play", "paused", "stopped", "next")
        pitch, h = BUTTONS[2] / len(names), BUTTONS[3]
        for i, name in enumerate(names):
            x, on = round(i * pitch), name in down
            w = round((i + 1) * pitch) - x
            _box(d, x, 0, w, h, METAL_DARK if on else METAL)
            _bevel(d, x, 0, w, h, *((INK, METAL) if on
                                    else (METAL_LIGHT, METAL_DARK)))
            _icon(d, x + (7 if name in ("previous", "next") else 8) + on,
                  4 + on, name, INK)

    # -- moving parts ----------------------------------------------------
    def _draw_marquee(self, text, now):
        x, y, w, h = TEXT
        width = w * 2
        if self._drawn.get("text") != text:
            self._drawn["text"] = text
            self._drawn["offset"] = None
            self._text_since = now
            self._loop = int(self._font.getlength(text)) * 2
            if self._loop > width:
                text += SEPARATOR
                self._loop = int(self._font.getlength(text)) * 2
            else:
                self._loop = 0              # fits: does not move
            # The beginning (or blank space) again after the end, so every
            # position is one plain slice.
            lit = np.asarray(self._text_mask(text, 2))
            tail = lit if self._loop else np.zeros((h * 2, width), bool)
            lit = np.concatenate((lit, tail[:, :width]), axis=1)
            self._strip = np.where(lit, self._colors[GREEN],
                                   self._colors[BLACK])
        offset = 0
        if self._loop:
            moved = max(0, now - self._text_since - SCROLL_HOLD)
            offset = int(moved * SCROLL_SPEED) % self._loop
        if offset != self._drawn["offset"]:
            self._drawn["offset"] = offset
            self.lcd.blit(x * 2, y * 2, self._strip[:, offset:offset + width])
        return bool(self._loop)

    def _draw_bars(self):
        x, y, w, h = BARS
        heights = np.rint(self.spectrum.bars * h).astype(int)
        peaks = np.rint(self.spectrum.peaks * h).astype(int)
        content = (heights.tobytes(), peaks.tobytes())
        if self._drawn.get("bars") == content:
            return
        self._drawn["bars"] = content
        # First row that is lit, and the peak's row, per column; gap
        # columns get a row below the panel.
        tops = np.append(h - heights, h)[self._bar_of]
        marks = np.append(np.where(peaks > 0, h - peaks, h), h)[self._bar_of]
        img = np.where(self._from_top >= tops, self._bar_colors,
                       self._grid)
        img = np.where(self._from_top == marks, self._colors[PEAK], img)
        self.lcd.blit(x * 2, y * 2, _double(img))
