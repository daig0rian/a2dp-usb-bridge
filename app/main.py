"""pi-zero-tuner main: mode manager + HAT button UI.

Modes (KEY1/KEY2/KEY3, never simultaneous - Zero W shares one antenna
between Wi-Fi and Bluetooth, and both would fight over the USB DAC):
  KEY1  Internet radio (mpv subprocess; phone paused and disconnected)
  KEY2  Bluetooth A2DP sink (audio path: bluealsa-aplay, see systemd);
        connects the phone used last if none is connected. A phone that
        connects by itself also switches to Bluetooth.
  KEY3  Stop (radio off, phone paused and disconnected); held down:
        power off

It starts with the radio, on the station played last: power on, and it
plays. The screen stays on; with screen_off_after set, once stopped that
long, it goes off until a button is pressed.

Joystick: up/down = volume (both modes, repeats while held),
          left/right = station (radio) / prev-next track (BT, AVRCP),
          press = play/pause.
"""

import glob
import logging
import signal
import subprocess
import sys
import threading
import time

import config as config_mod
from bluetooth import Bluetooth
from lcd import LCD
from radio import RadioPlayer
from ui import UI, View

log = logging.getLogger("pi-zero-tuner")

# WaveShare 1.3inch LCD HAT, all active-low with pull-ups.
PINS = {
    "up": 6, "down": 19, "left": 5, "right": 26, "press": 13,
    "key1": 21, "key2": 20, "key3": 16,
}
POWER_OFF_HOLD = 3            # seconds KEY3 is held down to power off

# What the screen says, in the config file's language (config.LANGUAGES).
TEXT = {
    "en": {
        "powering_off": "Powering off",
        "stopped": "Stopped",
        "stop_keys": "KEY1=Radio\nKEY2=BT",
        "connecting": "Connecting",
        "retrying": "Reconnecting",
        "radio_stopped": "Stopped",
        "phone_idle": "%s\nConnected",      # the phone's name
        "unpaired": "Ready to pair",
        "not_connected": "Not connected",
    },
    "ja": {
        "powering_off": "電源を切ります",
        "stopped": "停止中",
        "stop_keys": "KEY1=ラジオ\nKEY2=BT",
        "connecting": "接続中",
        "retrying": "再接続待ち",
        "radio_stopped": "停止",
        "phone_idle": "%s\n待機中",
        "unpaired": "ペアリング待ち",
        "not_connected": "接続待ち",
    },
}

try:
    import RPi.GPIO as GPIO
    _GPIO = True
except ImportError:
    log.warning("RPi.GPIO unavailable; buttons disabled (headless)")
    _GPIO = False


# Names of the volume control, which vary by device. The one that worked
# last is moved to the front: each try takes 80 ms on a Zero W.
_controls = ["PCM", "Speaker", "Speaker Volume", "Master", "Headphone"]


def _amixer_set(control, value):
    """Set a control and return its new state as amixer prints it, such as
    "[80%] [-10.00dB] [on]"; empty if there is no such control."""
    result = subprocess.run(
        ["amixer", "sset", control, value],
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    return result.stdout if result.returncode == 0 else b""


def set_alsa_volume(percent):
    """Set the volume of the (only) USB card, and mute it at 0 %: the lowest
    volume can still be heard. Returns False if the card cannot do that, or
    if there is no card."""
    for control in list(_controls):
        state = _amixer_set(control, "%d%%" % percent)
        if b"%]" not in state:      # maybe just a mute switch
            continue
        # Without a switch there is neither [on] nor [off].
        if percent == 0 and b"[on]" in state:
            state = _amixer_set(control, "mute")
        elif percent > 0 and b"[off]" in state:
            _amixer_set(control, "unmute")
        _controls.remove(control)
        _controls.insert(0, control)
        return percent > 0 or b"[off]" in state
    return False


def wait_for_sound_card():
    """Return once there is a sound card and systemd has restored the volume
    the card had before. At boot the app can be earlier than both."""
    while not glob.glob("/dev/snd/controlC*"):
        time.sleep(1)
    while subprocess.run(["systemctl", "is-active", "--quiet",
                          "sound.target"]).returncode != 0:
        time.sleep(1)


class App:
    def __init__(self, cfg):
        self.cfg = cfg
        self.text = TEXT[cfg["language"]]
        self.mode = "RADIO"         # BT | RADIO | STOP | OFF
        self.volume = cfg["volume"]
        self._volume_lock = threading.Lock()
        self._sound_ready = threading.Event()   # see _init_volume
        self._pressed_at = time.monotonic()     # last button, see poll_screen
        self.lcd = LCD()
        self.bt = Bluetooth(cfg["bt_name"])
        self.radio = RadioPlayer(cfg["alsa_device"], self.volume)
        self.ui = UI(self.lcd, self.view)

    # -- actions -------------------------------------------------------
    def to_bt(self):
        self.radio.stop()
        self.mode = "BT"
        log.info("mode: BT")
        self.bt.connect()

    def to_radio(self):
        # Modes are exclusive: the phone would otherwise keep streaming
        # into bluealsa-aplay, which holds the USB DAC mpv needs.
        self.bt.disconnect()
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
            self._sound_ready.wait()
            self.apply_volume()     # the USB device may be another one now
            self.radio.start(token)
        except Exception:
            log.exception("radio start failed")

    def stop_all(self):
        self.radio.stop()
        self.bt.disconnect()
        self.mode = "STOP"
        log.info("mode: STOP")

    def power_off(self):
        """Shut the system down. systemd then ends this app, which puts the
        console with the progress on the screen (see lcd.py)."""
        log.info("powering off")
        self.mode = "OFF"
        if subprocess.run(["systemctl", "poweroff"]).returncode != 0:
            log.error("powering off failed")
            self.mode = "STOP"

    def _init_volume(self):
        # The radio starts at boot, too: it waits for this, or systemd's
        # restore of the card's volume could come after ours.
        wait_for_sound_card()
        self.apply_volume()
        self._sound_ready.set()

    def apply_volume(self):
        """Set the volume in one place only, or the radio would be turned
        down twice: on the USB device, or in mpv if the device cannot."""
        with self._volume_lock:
            on_device = set_alsa_volume(self.volume)
            self.radio.set_volume(100 if on_device else self.volume)

    def change_volume(self, delta):
        self.volume = max(0, min(100, self.volume + delta))
        self.apply_volume()

    def on_button(self, name):
        log.info("button: %s (mode %s)", name, self.mode)
        # Any button turns the screen on, before the action: that can take
        # a moment. The button then does what it always does.
        self._pressed_at = time.monotonic()
        self.poll_screen()
        if self.mode == "OFF":
            return
        self._show_press(name)
        if name == "key1":
            self.to_radio()
        elif name == "key2":
            self.to_bt()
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
        text = self.text
        if self.mode == "OFF":
            return View("OFF", "stopped", text["powering_off"],
                        volume=self.volume)
        return View("STOP", "stopped", text["stopped"], text["stop_keys"],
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
        text = self.text
        info = {"connecting": text["connecting"],
                "retrying": text["retrying"]}.get(state,
                                                  text["radio_stopped"])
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
        text = self.text
        state = "stopped"
        if bt.device_name:
            info = text["phone_idle"] % bt.device_name
        elif not bt.paired:
            info = text["unpaired"]
        elif bt.connecting:
            state, info = "busy", text["connecting"]
        else:
            info = text["not_connected"]
        return View("BT", state, self.cfg["bt_name"], info,
                    volume=self.volume)

    def poll_radio(self):
        # Reconnects a dead/failed stream (see RadioPlayer.poll).
        if self.mode == "RADIO":
            token = self.radio.poll()
            if token is not None:
                self._start_radio(token)

    def poll_bt(self):
        # In this thread, in turn with the buttons.
        if self.bt.chosen_on_phone:
            self.bt.chosen_on_phone = False
            if self.mode in ("RADIO", "STOP"):
                self.to_bt()

    def poll_screen(self):
        # While playing, the screen is there to be looked at; stopped, it
        # goes off after screen_off_after (math.inf for "never": it doesn't).
        idle = time.monotonic() - self._pressed_at
        self.lcd.set_backlight(self.mode != "STOP"
                               or idle < self.cfg["screen_off_after"])

    # -- main loop -------------------------------------------------------
    def run(self):
        threading.Thread(target=self._init_volume, daemon=True).start()
        self.ui.start()
        log.info("mode: RADIO")
        self._start_radio(self.radio.select())
        if not _GPIO:
            while True:            # headless: no buttons to watch
                self.poll_radio()
                self.poll_bt()
                self.poll_screen()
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
                        self.on_button(name)
                        # Not from the press on: stopping can take seconds
                        # if the phone does not answer.
                        held_since[name] = time.monotonic()
                elif level == 1:
                    state[name] = 1
                    held_since.pop(name, None)
                elif name in ("up", "down") and self.mode in ("BT", "RADIO"):
                    # volume key repeat while held
                    if now - held_since.get(name, now) > 0.5:
                        held_since[name] = now - 0.35
                        self.on_button(name)
                elif name == "key3" and self.mode != "OFF":
                    if now - held_since.get(name, now) > POWER_OFF_HOLD:
                        self.power_off()
            self.poll_radio()
            self.poll_bt()
            self.poll_screen()
            time.sleep(0.03)


def main():
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(name)s %(levelname)s %(message)s")
    cfg = config_mod.load()
    log.info("starting pi-zero-tuner: %s",
             {k: ("***" if k == "wifi_psk" and v else v)
              for k, v in cfg.items()})
    app = App(cfg)
    # systemd ends the app with SIGTERM, also when the power goes off.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit())
    try:
        app.run()
    finally:
        app.radio.save_station()


if __name__ == "__main__":
    main()
