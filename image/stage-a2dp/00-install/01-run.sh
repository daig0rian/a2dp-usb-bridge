#!/bin/bash -e
# Install a2dp-usb-bridge into the rootfs.
# files/app, files/alsa and files/systemd are copied in from the repo root
# by the build workflow (see .github/workflows/build-image.yml) so there
# is a single source of truth.

# --- everything that can also be updated on a running device ----------
WORK="${ROOTFS_DIR}/tmp/a2dp-install"
rm -rf "${WORK}"
cp -r files "${WORK}"
cp 00-packages-nr "${WORK}/"
on_chroot <<EOF
bash /tmp/a2dp-install/install.sh
EOF
rm -rf "${WORK}"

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

# --- groups, wifi country ---------------------------------------------
on_chroot <<EOF
usermod -aG gpio,spi,audio,bluetooth pi || true
raspi-config nonint do_wifi_country JP || true
EOF
