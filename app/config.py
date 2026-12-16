"""Configuration read from the boot partition.

The user edits /boot/firmware/pi-zero-tuner.conf (plain INI) on any PC
after writing the SD image. Everything has a sane default so the device
also works with an untouched config file.
"""

import configparser
import logging
import math
import os
import re
import unicodedata

log = logging.getLogger(__name__)

# Bookworm/Trixie mount the boot partition at /boot/firmware; older
# images used /boot. Check both.
_CANDIDATES = (
    "/boot/firmware/pi-zero-tuner.conf",
    "/boot/pi-zero-tuner.conf",
)

DEFAULTS = {
    "wifi_ssid": "",
    "wifi_psk": "",
    "hostname": "pi-zero-tuner",
    "bt_name": "pi-zero-tuner",
    "volume": "80",          # percent, at start-up
    "alsa_device": "default",  # mpv --audio-device=alsa/<this>
    "screen_off_after": "never",  # once stopped; see _duration
    "language": "en",        # of the screen, one of LANGUAGES
}

LANGUAGES = ("en", "ja")

_UNITS = {"s": 1, "m": 60, "h": 3600}


def _duration(text):
    """Seconds in "30s", "3m" or "1h", or math.inf for "never"; None for
    anything else. A unit is a must: a bare "3" could be meant as seconds
    or as minutes. Full-width characters, as typed with a Japanese input
    method, count too."""
    text = unicodedata.normalize("NFKC", text)
    if text.strip().lower() == "never":
        return math.inf
    match = re.fullmatch(r"\s*(\d+)\s*([smh])\s*", text, re.I)
    if not match:
        return None
    return int(match.group(1)) * _UNITS[match.group(2).lower()]


def load(path=None):
    cfg = dict(DEFAULTS)
    paths = [path] if path else list(_CANDIDATES)
    for p in paths:
        if p and os.path.exists(p):
            # interpolation=None: values are literal. With the default
            # BasicInterpolation a "%" (common in Wi-Fi passwords) raises
            # InterpolationSyntaxError and the app would crash-loop.
            parser = configparser.ConfigParser(interpolation=None)
            # Allow bare "key = value" without a section header by
            # prepending one if the file has none.
            with open(p, encoding="utf-8") as fh:
                text = fh.read()
            if "[" not in text:
                text = "[tuner]\n" + text
            parser.read_string(text)
            section = parser.sections()[0] if parser.sections() else None
            if section:
                for key in cfg:
                    if parser.has_option(section, key):
                        cfg[key] = parser.get(section, key).strip()
            log.info("loaded config from %s", p)
            break
    else:
        log.info("no config file found, using defaults")

    try:
        cfg["volume"] = max(0, min(100, int(cfg["volume"])))
    except ValueError:
        cfg["volume"] = 80
    seconds = _duration(cfg["screen_off_after"])
    if seconds is None:
        log.warning("screen_off_after: %r is not like 30s, 3m, 1h or never; "
                    "using never", cfg["screen_off_after"])
        seconds = _duration(DEFAULTS["screen_off_after"])
    cfg["screen_off_after"] = seconds
    # Full-width, as typed with a Japanese input method, counts too.
    language = unicodedata.normalize("NFKC", cfg["language"]).lower()
    if language not in LANGUAGES:
        log.warning("language: %r is not %s; using en", cfg["language"],
                    " or ".join(LANGUAGES))
        language = DEFAULTS["language"]
    cfg["language"] = language
    return cfg
