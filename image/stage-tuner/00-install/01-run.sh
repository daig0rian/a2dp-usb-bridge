#!/bin/bash -e
# Install pi-zero-tuner into the rootfs.
# files/app, files/alsa and files/systemd are copied in from the repo root
# by the build workflow (see .github/workflows/build-image.yml) so there
# is a single source of truth.

# --- everything that can also be updated on a running device ----------
WORK="${ROOTFS_DIR}/tmp/tuner-install"
rm -rf "${WORK}"
cp -r files "${WORK}"
cp 00-packages-nr "${WORK}/"
on_chroot <<EOF
bash /tmp/tuner-install/install.sh
EOF
rm -rf "${WORK}"

# --- boot-partition config template -----------------------------------
# Trixie/Bookworm mount the boot partition at /boot/firmware.
install -d "${ROOTFS_DIR}/boot/firmware"
install -m 644 files/pi-zero-tuner.conf \
	"${ROOTFS_DIR}/boot/firmware/pi-zero-tuner.conf"

# --- groups, wifi country ---------------------------------------------
on_chroot <<EOF
usermod -aG gpio,spi,audio,bluetooth pi || true
raspi-config nonint do_wifi_country JP || true
EOF
