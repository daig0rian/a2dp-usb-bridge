"""Bluetooth A2DP sink support via BlueZ D-Bus.

Audio itself is NOT handled here: bluealsa + bluealsa-aplay (systemd)
move SBC-decoded audio to the USB DAC. This module only does:

  * pairing agent (NoInputNoOutput, auto-accept) so a phone can pair
    with no PIN and no UI;
  * adapter setup: alias, discoverable, pairable;
  * AVRCP: read MediaPlayer1 Track metadata (Title/Artist/Status) for
    the LCD and send Play/Pause/Next/Previous back to the phone;
  * reconnect the phone when BlueALSA has lost its audio (see
    _check_audio_path).

Runs the GLib main loop in a daemon thread. If dbus/BlueZ is missing
(dev machine) everything degrades to no-ops.

Setup is not a one-shot at start-up: on a Zero W the UART Bluetooth
chip (hciuart) can appear after this service starts, and bluetoothd
may restart. So we watch the org.bluez name owner (re-register the
agent and rescan whenever bluetoothd (re)appears), InterfacesAdded for
adapters, and adapter Powered changes (Discoverable resets on power
cycle), and re-apply the adapter settings each time.
"""

import logging
import threading
import time

log = logging.getLogger(__name__)

try:
    import dbus
    import dbus.mainloop.glib
    import dbus.service
    from gi.repository import GLib
    _DBUS = True
except ImportError as exc:  # pragma: no cover
    log.warning("dbus unavailable (%s); Bluetooth control disabled", exc)
    _DBUS = False

BLUEZ = "org.bluez"
ADAPTER_IFACE = "org.bluez.Adapter1"
DEVICE_IFACE = "org.bluez.Device1"
PLAYER_IFACE = "org.bluez.MediaPlayer1"
TRANSPORT_IFACE = "org.bluez.MediaTransport1"
PROPS_IFACE = "org.freedesktop.DBus.Properties"
OM_IFACE = "org.freedesktop.DBus.ObjectManager"
AGENT_PATH = "/a2dp_usb_bridge/agent"
BLUEALSA = "org.bluealsa"
BLUEALSA_PATH = "/org/bluealsa"
BLUEALSA_PCM_IFACE = "org.bluealsa.PCM1"

# Timing of the audio path check, in seconds. A phone may change codec
# once more right after connecting, so a missing PCM only counts when it
# is still missing at the second look.
CHECK_DELAY = 2
CONFIRM_DELAY = 2
RECONNECT_DELAY = 4
RECONNECT_LIMIT = 3     # attempts in a row before giving up

# Profiles a speaker needs. Pairing is auto-accepted (no UI), but any
# other service a paired device asks for (serial port, networking,
# file transfer, ...) is refused.
_BT_BASE_UUID = "-0000-1000-8000-00805f9b34fb"
AUDIO_SERVICE_UUIDS = frozenset("0000%s%s" % (short, _BT_BASE_UUID) for short in (
    "110a",   # Audio Source
    "110b",   # Audio Sink (A2DP)
    "110c",   # A/V Remote Control Target (AVRCP)
    "110d",   # Advanced Audio Distribution (A2DP)
    "110e",   # A/V Remote Control (AVRCP)
    "110f",   # A/V Remote Control Controller (AVRCP)
))


if _DBUS:
    class _Rejected(dbus.DBusException):
        _dbus_error_name = "org.bluez.Error.Rejected"

    class _Agent(dbus.service.Object):
        """Auto-accept pairing agent (headless speaker behaviour),
        authorizing audio services only."""

        @dbus.service.method("org.bluez.Agent1", in_signature="", out_signature="")
        def Release(self):
            pass

        @dbus.service.method("org.bluez.Agent1", in_signature="os",
                             out_signature="")
        def AuthorizeService(self, device, uuid):
            if str(uuid).lower() not in AUDIO_SERVICE_UUIDS:
                log.warning("BT reject non-audio service %s for %s",
                            uuid, device)
                raise _Rejected("only audio services are accepted")
            log.info("BT authorize service %s for %s", uuid, device)

        @dbus.service.method("org.bluez.Agent1", in_signature="o",
                             out_signature="s")
        def RequestPinCode(self, device):
            return "0000"

        @dbus.service.method("org.bluez.Agent1", in_signature="o",
                             out_signature="u")
        def RequestPasskey(self, device):
            return dbus.UInt32(0)

        @dbus.service.method("org.bluez.Agent1", in_signature="ou",
                             out_signature="")
        def RequestConfirmation(self, device, passkey):
            log.info("BT auto-confirm pairing with %s", device)

        @dbus.service.method("org.bluez.Agent1", in_signature="o",
                             out_signature="")
        def RequestAuthorization(self, device):
            log.info("BT auto-authorize %s", device)

        @dbus.service.method("org.bluez.Agent1", in_signature="",
                             out_signature="")
        def Cancel(self):
            pass


class Bluetooth:
    def __init__(self, name="a2dp-usb-bridge"):
        self.name = name
        self.title = ""
        self.artist = ""
        self.status = ""        # playing / paused / stopped
        self.device_name = ""
        self._position = None   # (ms into the track, monotonic time)
        self._bus = None
        self._player_path = None
        self._check_timer = None
        self._reconnects = 0    # attempts since audio was last fine
        self._resume = False    # start playback again after reconnecting
        if _DBUS:
            threading.Thread(target=self._run, daemon=True,
                             name="bluetooth").start()

    # -- setup ---------------------------------------------------------
    def _run(self):
        try:
            dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
            self._bus = dbus.SystemBus()
            # Export the agent object once; it is (re-)registered with
            # BlueZ every time bluetoothd appears.
            self._agent = _Agent(self._bus, AGENT_PATH)
            # Signal receivers on a well-known name follow its owner,
            # so these survive a bluetoothd restart.
            self._bus.add_signal_receiver(
                self._on_interfaces_added, "InterfacesAdded",
                OM_IFACE, BLUEZ, "/")
            self._bus.add_signal_receiver(
                self._on_interfaces_removed, "InterfacesRemoved",
                OM_IFACE, BLUEZ, "/")
            self._bus.add_signal_receiver(
                self._on_props_changed, "PropertiesChanged",
                PROPS_IFACE, BLUEZ, path_keyword="path")
            # Called now with the current owner ("" if bluetoothd is not
            # running yet) and again on every change.
            self._bus.watch_name_owner(BLUEZ, self._on_bluez_owner)
            GLib.MainLoop().run()
        except Exception:
            log.exception("Bluetooth thread failed")

    def _on_bluez_owner(self, owner):
        if not owner:
            log.warning("bluetoothd not running; waiting for it")
            self._player_path = None
            self.device_name = ""
            self._clear_player()
            self._reconnects = 0
            self._resume = False
            return
        log.info("bluetoothd is up (%s)", owner)
        try:
            self._register_agent()
        except dbus.DBusException:
            log.exception("registering pairing agent failed")
        try:
            self._scan_objects()
        except dbus.DBusException:
            log.exception("reading BlueZ objects failed")

    def _setup_adapter(self, path):
        props = dbus.Interface(self._bus.get_object(BLUEZ, path), PROPS_IFACE)
        # Powered first: Discoverable cannot be set on a powered-off
        # adapter (main.conf AutoEnable normally powers it anyway).
        for key, value in (("Powered", True),
                           ("Alias", self.name),
                           ("Pairable", True),
                           ("DiscoverableTimeout", dbus.UInt32(0)),
                           ("Discoverable", True)):
            try:
                props.Set(ADAPTER_IFACE, key, value)
            except dbus.DBusException:
                log.exception("setting adapter %s failed", key)
        log.info("BT adapter %s ready as %r", path, self.name)

    def _register_agent(self):
        manager = dbus.Interface(
            self._bus.get_object(BLUEZ, "/org/bluez"),
            "org.bluez.AgentManager1")
        try:
            manager.RegisterAgent(AGENT_PATH, "NoInputNoOutput")
        except dbus.DBusException as exc:
            if exc.get_dbus_name() != "org.bluez.Error.AlreadyExists":
                raise
        manager.RequestDefaultAgent(AGENT_PATH)
        log.info("BT pairing agent registered")

    # -- AVRCP metadata --------------------------------------------------
    def _scan_objects(self):
        om = dbus.Interface(self._bus.get_object(BLUEZ, "/"), OM_IFACE)
        objects = om.GetManagedObjects()
        adapters = [p for p, i in objects.items() if ADAPTER_IFACE in i]
        if not adapters:
            log.warning("no Bluetooth adapter yet; will set it up when "
                        "it appears")
        for path in adapters:
            self._setup_adapter(path)
        for path, ifaces in objects.items():
            if PLAYER_IFACE in ifaces:
                self._player_path = path
                self._read_player(path)
            if DEVICE_IFACE in ifaces and ifaces[DEVICE_IFACE].get("Connected"):
                self.device_name = str(ifaces[DEVICE_IFACE].get("Name", ""))
            if TRANSPORT_IFACE in ifaces:
                self._schedule_check()

    def _on_interfaces_added(self, path, ifaces):
        if TRANSPORT_IFACE in ifaces:
            self._schedule_check()
        if ADAPTER_IFACE in ifaces:
            log.info("BT adapter %s appeared", path)
            self._setup_adapter(path)
        if PLAYER_IFACE in ifaces:
            self._player_path = path
            self._read_player(path)
        if DEVICE_IFACE in ifaces and ifaces[DEVICE_IFACE].get("Connected"):
            self.device_name = str(ifaces[DEVICE_IFACE].get("Name", ""))

    def _on_interfaces_removed(self, path, ifaces):
        if PLAYER_IFACE in ifaces and path == self._player_path:
            self._player_path = None
            self._clear_player()

    def _on_props_changed(self, iface, changed, invalidated, path=None):
        if iface == ADAPTER_IFACE:
            # Discoverable/Pairable reset when the adapter is power
            # cycled (rfkill, hciuart reset); re-apply on power-on.
            if changed.get("Powered"):
                log.info("BT adapter %s powered on", path)
                self._setup_adapter(path)
        elif iface == PLAYER_IFACE:
            self._player_path = path
            self._apply_player_props(changed)
        elif iface == DEVICE_IFACE and "Connected" in changed:
            if changed["Connected"]:
                props = dbus.Interface(
                    self._bus.get_object(BLUEZ, path), PROPS_IFACE)
                try:
                    self.device_name = str(
                        props.Get(DEVICE_IFACE, "Name"))
                except dbus.DBusException:
                    pass
            else:
                self.device_name = ""
                self._clear_player()

    def _clear_player(self):
        self.title = self.artist = self.status = ""
        self._position = None

    def _read_player(self, path):
        props = dbus.Interface(self._bus.get_object(BLUEZ, path), PROPS_IFACE)
        try:
            self._apply_player_props(props.GetAll(PLAYER_IFACE))
        except dbus.DBusException:
            log.debug("reading MediaPlayer1 failed", exc_info=True)

    def _apply_player_props(self, props):
        if "Track" in props:
            track = props["Track"]
            self.title = str(track.get("Title", ""))
            self.artist = str(track.get("Artist", ""))
        if "Status" in props:
            elapsed = self.elapsed      # as of the status so far
            self.status = str(props["Status"])
            if elapsed is not None:
                self._position = (elapsed * 1000, time.monotonic())
        if "Position" in props:
            # Sent on track change, seek and play/pause, not continuously.
            # All ones = the phone does not report a position.
            ms = int(props["Position"])
            self._position = (None if ms == 0xFFFFFFFF
                              else (ms, time.monotonic()))

    @property
    def elapsed(self):
        """Seconds into the current track, None if unknown."""
        position = self._position
        if position is None:
            return None
        ms, since = position
        if self.status == "playing":
            return ms / 1000 + time.monotonic() - since
        return ms / 1000

    # -- lost audio path -------------------------------------------------
    def _schedule_check(self, delay=CHECK_DELAY, suspect=None):
        if self._check_timer is not None:
            GLib.source_remove(self._check_timer)
        self._check_timer = GLib.timeout_add_seconds(
            delay, self._check_audio_path, suspect)

    def _check_audio_path(self, suspect):
        """Reconnect the phone if BlueALSA has no PCM for it.

        When a phone changes codec while connected, BlueZ can set up the
        new transport before it clears the old one. BlueALSA 4.3.1 gives
        both PCMs the same D-Bus path, so clearing the old one removes
        the new one too: the phone keeps playing, but nothing comes out
        until it connects again.
        """
        self._check_timer = None
        try:
            transports = {
                path: ifaces[TRANSPORT_IFACE]["Device"]
                for path, ifaces in self._objects(BLUEZ, "/").items()
                if TRANSPORT_IFACE in ifaces}
            if not transports:
                return False            # disconnected meanwhile
            with_pcm = {
                ifaces[BLUEALSA_PCM_IFACE]["Device"]
                for ifaces in self._objects(BLUEALSA, BLUEALSA_PATH).values()
                if BLUEALSA_PCM_IFACE in ifaces}
        except dbus.DBusException as exc:
            log.warning("checking the BT audio path failed: %s", exc)
            return False
        lost = [(path, device) for path, device in transports.items()
                if device not in with_pcm]
        if not lost:
            self._reconnects = 0
            self._resume_playback()
        elif suspect in lost:
            self._reconnect(suspect[1])
        else:
            self._schedule_check(CONFIRM_DELAY, lost[0])
        return False                    # one-shot timer

    def _objects(self, service, path):
        om = dbus.Interface(
            self._bus.get_object(service, path, introspect=False), OM_IFACE)
        return om.GetManagedObjects(timeout=10)

    def _reconnect(self, device):
        if not self._may_reconnect():
            return
        # The phone pauses when it is disconnected.
        self._resume = self._resume or self.status == "playing"
        log.warning("BT audio lost (codec changed?); reconnecting %s", device)

        def connect_later(*_error):
            GLib.timeout_add_seconds(RECONNECT_DELAY, self._connect, device)

        # Asynchronous: these take seconds, and this thread also has to
        # answer the pairing agent meanwhile.
        self._device(device).Disconnect(
            reply_handler=connect_later, error_handler=connect_later)

    def _connect(self, device):
        def failed(exc):
            log.warning("BT reconnect failed: %s", exc)
            if self._may_reconnect():
                GLib.timeout_add_seconds(
                    RECONNECT_DELAY, self._connect, device)

        # The new transport triggers the next check.
        self._device(device).Connect(
            reply_handler=lambda: log.info("BT reconnected %s", device),
            error_handler=failed, timeout=60)
        return False                    # one-shot timer

    def _may_reconnect(self):
        if self._reconnects >= RECONNECT_LIMIT:
            log.error("BT audio not restored after %d attempts; giving up",
                      self._reconnects)
            self._reconnects = 0
            self._resume = False
            return False
        self._reconnects += 1
        return True

    def _device(self, path):
        return dbus.Interface(
            self._bus.get_object(BLUEZ, path, introspect=False), DEVICE_IFACE)

    def _resume_playback(self):
        if self._resume:
            self._resume = False
            if self.status != "playing":
                self._control("Play")

    # -- AVRCP control ---------------------------------------------------
    def _control(self, method):
        if not _DBUS or not self._bus or not self._player_path:
            return
        try:
            player = dbus.Interface(
                self._bus.get_object(BLUEZ, self._player_path), PLAYER_IFACE)
            getattr(player, method)()
        except dbus.DBusException:
            log.exception("AVRCP %s failed", method)

    def play_pause(self):
        self._control("Pause" if self.status == "playing" else "Play")

    def pause(self):
        """Pause if playing, and stay paused after a reconnect."""
        self._resume = False
        if self.status == "playing":
            self._control("Pause")

    def next_track(self):
        self._control("Next")

    def previous_track(self):
        self._control("Previous")
