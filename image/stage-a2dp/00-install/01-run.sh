#!/bin/bash -e
# Install a2dp-usb-bridge into the rootfs.
# files/app and files/systemd are copied in from the repo root by the
# build workflow (see .github/workflows/build-image.yml) so there is a
# single source of truth.

# --- application ------------------------------------------------------
install -d "${ROOTFS_DIR}/opt/a2dp-usb-bridge"
install -m 644 files/app/*.py "${ROOTFS_DIR}/opt/a2dp-usb-bridge/"

# --- helper scripts ---------------------------------------------------
install -m 755 files/bluealsa-aplay-usb.sh \
	"${ROOTFS_DIR}/usr/local/sbin/bluealsa-aplay-usb.sh"
install -m 755 files/a2dp-firstboot.sh \
	"${ROOTFS_DIR}/usr/local/sbin/a2dp-firstboot.sh"

# --- systemd units ----------------------------------------------------
for unit in files/systemd/*.service; do
	install -m 644 "$unit" "${ROOTFS_DIR}/etc/systemd/system/"
done

# --- boot-partition config template -----------------------------------
# Trixie/Bookworm mount the boot partition at /boot/firmware.
install -d "${ROOTFS_DIR}/boot/firmware"
install -m 644 files/a2dp-usb-bridge.conf \
	"${ROOTFS_DIR}/boot/firmware/a2dp-usb-bridge.conf"

# --- config.txt: SPI on (LCD), onboard audio off (USB DAC only) -------
CONFIG_TXT="${ROOTFS_DIR}/boot/firmware/config.txt"
{
	echo ""
	echo "# a2dp-usb-bridge"
	echo "dtparam=spi=on"
	echo "dtparam=audio=off"
} >> "${CONFIG_TXT}"

# --- ALSA default = USB card (card 0 once onboard audio is off) -------
cat > "${ROOTFS_DIR}/etc/asound.conf" <<'EOF'
pcm.!default {
    type plug
    slave.pcm "hw:0,0"
}
ctl.!default {
    type hw
    card 0
}
EOF

# --- BlueALSA: enable aptX / aptX HD ----------------------------------
# Debian's bluez-alsa is built with libfreeaptx (aptX/aptX HD encoder and
# decoder) but only SBC is enabled by default. With these advertised,
# Android phones pick aptX HD (24bit/48kHz, 576 kbps) over SBC; phones
# without aptX (e.g. iPhone) still fall back to SBC. Same command line as
# the packaged unit, plus the two codecs.
install -d "${ROOTFS_DIR}/etc/systemd/system/bluealsa.service.d"
cat > "${ROOTFS_DIR}/etc/systemd/system/bluealsa.service.d/codecs.conf" <<'EOF'
[Service]
ExecStart=
ExecStart=/usr/bin/bluealsa -S -p a2dp-source -p a2dp-sink -c aptX -c aptX-HD
EOF

# --- streamlink: radiko live streams ----------------------------------
# Debian's streamlink 7.3.0 asks a radiko server that no longer answers.
# Same change as upstream (streamlink PR #6962); does nothing once Debian
# ships a fixed version.
RADIKO_PY="${ROOTFS_DIR}/usr/lib/python3/dist-packages/streamlink/plugins/radiko.py"
sed -i 's#live_url = "http://f-radiko\..*#live_url = "https://alliance-stream-radiko.smartstream.ne.jp/so/playlist.m3u8"#' \
	"${RADIKO_PY}"
if grep -q 'f-radiko\.smartstream' "${RADIKO_PY}"; then
	echo "radiko plugin still uses the old server: ${RADIKO_PY}" >&2
	exit 1
fi

# --- BlueZ: headless speaker behaviour --------------------------------
# Discoverable forever, auto-enable adapter at boot, audio class.
sed -i 's/^#DiscoverableTimeout.*/DiscoverableTimeout = 0/' \
	"${ROOTFS_DIR}/etc/bluetooth/main.conf" || true
sed -i 's/^#AutoEnable.*/AutoEnable=true/' \
	"${ROOTFS_DIR}/etc/bluetooth/main.conf" || true
if ! grep -q '^Class' "${ROOTFS_DIR}/etc/bluetooth/main.conf"; then
	sed -i '/^\[General\]/a Class = 0x200414' \
		"${ROOTFS_DIR}/etc/bluetooth/main.conf"
fi

# --- enable services, groups, wifi country ----------------------------
on_chroot <<EOF
systemctl enable bluetooth.service
systemctl enable bluealsa.service
systemctl enable bluealsa-aplay.service
systemctl enable a2dp-usb-bridge.service
systemctl enable firstboot.service
usermod -aG gpio,spi,audio,bluetooth pi || true
raspi-config nonint do_wifi_country JP || true
EOF
