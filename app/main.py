"""a2dp-usb-bridge main: mode manager + HAT button UI.

Modes (KEY1/KEY2/KEY3, never simultaneous - Zero W shares one antenna
between Wi-Fi and Bluetooth, and both would fight over the USB DAC):
  KEY1  Bluetooth A2DP sink (audio path: bluealsa-aplay, see systemd)
  KEY2  Internet radio (mpv subprocess; phone paused via AVRCP)
  KEY3  Stop (radio off, BT paused via AVRCP)

Joystick: up/down = volume (both modes, repeats while held),
          left/right = station (radio) / prev-next track (BT, AVRCP),
          press = play/pause.
"""

import logging
import subprocess
import threading
import time

import config as config_mod
from bluetooth import Bluetooth
from lcd import LCD
from radio import RadioPlayer
from ui import UI, View

log = logging.getLogger("a2dp-usb-bridge")

# WaveShare 1.3inch LCD HAT, all active-low with pull-ups.
PINS = {
    "up": 6, "down": 19, "left": 5, "right": 26, "press": 13,
    "key1": 21, "key2": 20, "key3": 16,
}

try:
    import RPi.GPIO as GPIO
    _GPIO = True
except ImportError:
    log.warning("RPi.GPIO unavailable; buttons disabled (headless)")
    _GPIO = False


def set_alsa_volume(percent):
    """Best-effort volume on the (only) USB card. Control names vary
    by device; try the usual ones and ignore failures."""
    for control in ("PCM", "Speaker", "Speaker Volume", "Master",
                    "Headphone"):
        rc = subprocess.run(
            ["amixer", "-q", "sset", control, "%d%%" % percent],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode
        if rc == 0:
            return


class App:
    def __init__(self, cfg):
        self.cfg = cfg
        self.mode = "BT"            # BT | RADIO | STOP
        self.volume = cfg["volume"]
        self.lcd = LCD()
        self.bt = Bluetooth(cfg["bt_name"])
        self.radio = RadioPlayer(cfg["alsa_device"], self.volume)
        self.ui = UI(self.lcd, self.view)

    # -- actions -------------------------------------------------------
    def to_bt(self):
        self.radio.stop()
        self.mode = "BT"
        log.info("mode: BT")

    def to_radio(self):
        # Modes are exclusive: the phone would otherwise keep streaming
        # into bluealsa-aplay, which holds the USB DAC mpv needs.
        self.bt.pause()
        self.mode = "RADIO"
        log.info("mode: RADIO")
        self._start_radio(self.radio.select())

    def _start_radio(self, token):
        # select() ran synchronously above, in button order; only the
        # (possibly slow, network) start runs in a worker. A start that
        # was superseded by a later button press does nothing.
        threading.Thread(target=self._radio_worker, args=(token,),
                         daemon=True).start()

    def _radio_worker(self, token):
        try:
            self.radio.start(token)
        except Exception:
            log.exception("radio start failed")

    def stop_all(self):
        self.radio.stop()
        self.bt.pause()
        self.mode = "STOP"
        log.info("mode: STOP")

    def change_volume(self, delta):
        self.volume = max(0, min(100, self.volume + delta))
        set_alsa_volume(self.volume)
        self.radio.set_volume(self.volume)

    def on_button(self, name):
        log.info("button: %s (mode %s)", name, self.mode)
        self._show_press(name)
        if name == "key1":
            self.to_bt()
        elif name == "key2":
            self.to_radio()
        elif name == "key3":
            self.stop_all()
        elif self.mode == "RADIO":
            if name == "up":
                self.change_volume(+5)
            elif name == "down":
                self.change_volume(-5)
            elif name == "left":
                self._start_radio(self.radio.select(delta=-1))
            elif name == "right":
                self._start_radio(self.radio.select(delta=+1))
            elif name == "press":
                self.radio.toggle_pause()
        elif self.mode == "BT":
            if name == "up":
                self.change_volume(+5)
            elif name == "down":
                self.change_volume(-5)
            elif name == "left":
                self.bt.previous_track()
            elif name == "right":
                self.bt.next_track()
            elif name == "press":
                self.bt.play_pause()

    def _show_press(self, name):
        """Push the matching button on the screen, before the action: that
        can take a moment."""
        if name == "key3":
            self.ui.press("stopped")
        elif self.mode != "STOP":
            if name == "press":
                playing = self.view().state == "playing"
                self.ui.press("paused" if playing else "play")
            elif name in ("left", "right"):
                self.ui.press("previous" if name == "left" else "next")

    # -- display ---------------------------------------------------------
    def view(self):
        """What the screen shows now (called from the UI thread)."""
        if self.mode == "RADIO":
            return self._radio_view()
        if self.mode == "BT":
            return self._bt_view()
        return View("STOP", "stopped", "停止中", "KEY1=BT\nKEY2=ラジオ",
                    volume=self.volume)

    def _radio_view(self):
        radio = self.radio
        title = "%d. %s" % (radio.index + 1, radio.station.name)
        state = radio.state
        if state in ("playing", "paused"):
            bitrate, rate = radio.stream_info
            info = "\n".join((
                "%d kbps" % round(bitrate / 1000) if bitrate else "",
                "%g kHz" % round(rate / 1000, 1) if rate else ""))
            return View("RADIO", state, title, info, int(radio.elapsed),
                        self.volume)
        info = {"connecting": "接続中", "retrying": "再接続待ち",
                "failed": "接続失敗"}.get(state, "停止")
        return View("RADIO",
                    "busy" if state in ("connecting", "retrying")
                    else "stopped", title, info, volume=self.volume)

    def _bt_view(self):
        bt = self.bt
        if bt.status in ("playing", "paused"):
            title = " - ".join(filter(None, (bt.artist, bt.title)))
            elapsed = bt.elapsed
            return View("BT", bt.status, title or self.cfg["bt_name"],
                        bt.device_name,
                        None if elapsed is None else int(elapsed),
                        self.volume)
        return View("BT", "stopped", self.cfg["bt_name"],
                    "%s\n待機中" % bt.device_name if bt.device_name
                    else "ペアリング待ち", volume=self.volume)

    def poll_radio(self):
        # Reconnects a dead/failed stream (see RadioPlayer.poll).
        if self.mode == "RADIO":
            token = self.radio.poll()
            if token is not None:
                self._start_radio(token)

    # -- main loop -------------------------------------------------------
    def run(self):
        set_alsa_volume(self.volume)
        self.ui.start()
        if not _GPIO:
            while True:            # headless: no buttons to watch
                self.poll_radio()
                time.sleep(1)
        GPIO.setmode(GPIO.BCM)
        GPIO.setwarnings(False)
        for pin in PINS.values():
            GPIO.setup(pin, GPIO.IN, pull_up_down=GPIO.PUD_UP)
        state = {name: 1 for name in PINS}
        held_since = {}
        while True:
            now = time.monotonic()
            for name, pin in PINS.items():
                level = GPIO.input(pin)
                if level == 0 and state[name] == 1:
                    time.sleep(0.02)               # debounce
                    if GPIO.input(pin) == 0:
                        state[name] = 0
                        held_since[name] = now
                        self.on_button(name)
                elif level == 1:
                    state[name] = 1
                    held_since.pop(name, None)
                elif name in ("up", "down") and self.mode in ("BT", "RADIO"):
                    # volume key repeat while held
                    if now - held_since.get(name, now) > 0.5:
                        held_since[name] = now - 0.35
                        self.on_button(name)
            self.poll_radio()
            time.sleep(0.03)


def main():
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(name)s %(levelname)s %(message)s")
    cfg = config_mod.load()
    log.info("starting a2dp-usb-bridge: %s",
             {k: ("***" if k == "wifi_psk" and v else v)
              for k, v in cfg.items()})
    App(cfg).run()


if __name__ == "__main__":
    main()
