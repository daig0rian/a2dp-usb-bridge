"""Bluetooth A2DP sink support via BlueZ D-Bus.

Audio itself is NOT handled here: bluealsa + bluealsa-aplay (systemd)
move SBC-decoded audio to the USB DAC. This module only does:

  * pairing agent (NoInputNoOutput, auto-accept) so a phone can pair
    with no PIN and no UI;
  * adapter setup: alias, discoverable, pairable;
  * AVRCP: read MediaPlayer1 Track metadata (Title/Artist/Status) for
    the LCD and send Play/Pause/Next/Previous back to the phone.

Runs the GLib main loop in a daemon thread. If dbus/BlueZ is missing
(dev machine) everything degrades to no-ops.
"""

import logging
import threading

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
PROPS_IFACE = "org.freedesktop.DBus.Properties"
OM_IFACE = "org.freedesktop.DBus.ObjectManager"
AGENT_PATH = "/a2dp_usb_bridge/agent"


if _DBUS:
    class _Agent(dbus.service.Object):
        """Auto-accept pairing agent (headless speaker behaviour)."""

        @dbus.service.method("org.bluez.Agent1", in_signature="", out_signature="")
        def Release(self):
            pass

        @dbus.service.method("org.bluez.Agent1", in_signature="os",
                             out_signature="")
        def AuthorizeService(self, device, uuid):
            log.info("BT authorize service %s for %s", uuid, device)

        @dbus.service.method("org.bluez.Agent1", in_signature="o",
                             out_signature="s")
        def RequestPinCode(self, device):
            return "0000"

        @dbus.service.method("org.bluez.Agent1", in_signature="o",
                             out_signature="u")
        def RequestPasskey(self, device):
            return dbus.UInt32(0)

        @dbus.service.method("org.bluez.Agent1", in_signature="ouq",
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
        self._bus = None
        self._player_path = None
        if _DBUS:
            threading.Thread(target=self._run, daemon=True,
                             name="bluetooth").start()

    # -- setup ---------------------------------------------------------
    def _run(self):
        try:
            dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
            self._bus = dbus.SystemBus()
            self._setup_adapter()
            self._register_agent()
            # Watch for MediaPlayer1 appearing/disappearing and for
            # Track property changes.
            self._bus.add_signal_receiver(
                self._on_interfaces_added, "InterfacesAdded",
                OM_IFACE, BLUEZ, "/")
            self._bus.add_signal_receiver(
                self._on_props_changed, "PropertiesChanged",
                PROPS_IFACE, BLUEZ, path_keyword="path")
            self._scan_objects()
            GLib.MainLoop().run()
        except Exception:
            log.exception("Bluetooth thread failed")

    def _adapter_path(self):
        om = dbus.Interface(self._bus.get_object(BLUEZ, "/"), OM_IFACE)
        for path, ifaces in om.GetManagedObjects().items():
            if ADAPTER_IFACE in ifaces:
                return path
        return None

    def _setup_adapter(self):
        path = self._adapter_path()
        if not path:
            log.warning("no Bluetooth adapter found")
            return
        props = dbus.Interface(self._bus.get_object(BLUEZ, path), PROPS_IFACE)
        for key, value in (("Alias", self.name),
                           ("Discoverable", True),
                           ("Pairable", True),
                           ("DiscoverableTimeout", dbus.UInt32(0))):
            try:
                props.Set(ADAPTER_IFACE, key, value)
            except dbus.DBusException:
                log.exception("setting adapter %s failed", key)
        log.info("BT adapter %s ready as %r", path, self.name)

    def _register_agent(self):
        agent = _Agent(self._bus, AGENT_PATH)
        self._agent = agent  # keep alive
        manager = dbus.Interface(
            self._bus.get_object(BLUEZ, "/org/bluez"),
            "org.bluez.AgentManager1")
        manager.RegisterAgent(AGENT_PATH, "NoInputNoOutput")
        manager.RequestDefaultAgent(AGENT_PATH)
        log.info("BT pairing agent registered")

    # -- AVRCP metadata --------------------------------------------------
    def _scan_objects(self):
        om = dbus.Interface(self._bus.get_object(BLUEZ, "/"), OM_IFACE)
        for path, ifaces in om.GetManagedObjects().items():
            if PLAYER_IFACE in ifaces:
                self._player_path = path
                self._read_player(path)
            if DEVICE_IFACE in ifaces and ifaces[DEVICE_IFACE].get("Connected"):
                self.device_name = str(ifaces[DEVICE_IFACE].get("Name", ""))

    def _on_interfaces_added(self, path, ifaces):
        if PLAYER_IFACE in ifaces:
            self._player_path = path
            self._read_player(path)
        if DEVICE_IFACE in ifaces and ifaces[DEVICE_IFACE].get("Connected"):
            self.device_name = str(ifaces[DEVICE_IFACE].get("Name", ""))

    def _on_props_changed(self, iface, changed, invalidated, path=None):
        if iface == PLAYER_IFACE:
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
                self.title = self.artist = self.status = ""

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
            self.status = str(props["Status"])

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

    def next_track(self):
        self._control("Next")

    def previous_track(self):
        self._control("Previous")
