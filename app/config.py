"""Configuration read from the boot partition.

The user edits /boot/firmware/a2dp-usb-bridge.conf (plain INI) on any PC
after writing the SD image. Everything has a sane default so the device
also works with an untouched config file.
"""

import configparser
import logging
import os

log = logging.getLogger(__name__)

# Bookworm/Trixie mount the boot partition at /boot/firmware; older
# images used /boot. Check both.
_CANDIDATES = (
    "/boot/firmware/a2dp-usb-bridge.conf",
    "/boot/a2dp-usb-bridge.conf",
)

DEFAULTS = {
    "wifi_ssid": "",
    "wifi_psk": "",
    "hostname": "a2dp-usb-bridge",
    "bt_name": "a2dp-usb-bridge",
    "volume": "80",          # percent, applied to mpv and ALSA mixer
    "alsa_device": "default",  # mpv --audio-device=alsa/<this>
}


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
                text = "[a2dp]\n" + text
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
    return cfg
