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
        self._dirty = True
        self._last_screen = None

    # -- actions -------------------------------------------------------
    def to_bt(self):
        self.radio.stop()
        self.mode = "BT"
        self._dirty = True
        log.info("mode: BT")

    def to_radio(self):
        # Modes are exclusive: the phone would otherwise keep streaming
        # into bluealsa-aplay, which holds the USB DAC mpv needs.
        self._pause_bt()
        self.mode = "RADIO"
        self._dirty = True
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
        self._dirty = True

    def _pause_bt(self):
        if self.bt.status == "playing":
            self.bt.play_pause()

    def stop_all(self):
        self.radio.stop()
        self._pause_bt()
        self.mode = "STOP"
        self._dirty = True
        log.info("mode: STOP")

    def change_volume(self, delta):
        self.volume = max(0, min(100, self.volume + delta))
        set_alsa_volume(self.volume)
        self.radio.set_volume(self.volume)
        self._dirty = True

    def on_button(self, name):
        log.info("button: %s (mode %s)", name, self.mode)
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
        self._dirty = True

    # -- display ---------------------------------------------------------
    def screen(self):
        if self.mode == "RADIO":
            st = self.radio.station
            state = {"connecting": "接続中", "playing": "再生中",
                     "paused": "一時停止",
                     "retrying": "再接続待ち", "failed": "接続失敗"}.get(
                         self.radio.state, "停止")
            return ("RADIO", st.name, "局 %d" % (self.radio.index + 1),
                    "%s  vol %d" % (state, self.volume))
        if self.mode == "BT":
            title = self.bt.title or self.cfg["bt_name"]
            sub = self.bt.artist or (
                self.bt.device_name or "ペアリング待ち")
            state = {"playing": "再生中", "paused": "一時停止"}.get(
                self.bt.status, "待機中")
            return ("BT", title, sub, "%s  vol %d" % (state, self.volume))
        return ("STOP", "停止中", "KEY1=BT KEY2=ラジオ", "")

    def poll_radio(self):
        # Reconnects a dead/failed stream (see RadioPlayer.poll).
        if self.mode == "RADIO":
            token = self.radio.poll()
            if token is not None:
                self._start_radio(token)

    def refresh(self):
        scr = self.screen()
        if scr != self._last_screen:
            self._last_screen = scr
            self.lcd.show(*scr)

    # -- main loop -------------------------------------------------------
    def run(self):
        set_alsa_volume(self.volume)
        self.refresh()
        if not _GPIO:
            while True:            # headless: just keep LCD/log updated
                self.poll_radio()
                self.refresh()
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
            self.refresh()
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
