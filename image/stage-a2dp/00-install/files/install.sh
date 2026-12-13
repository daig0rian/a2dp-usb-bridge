#!/bin/bash
# Install or update a2dp-usb-bridge on the system this runs on (as root).
#
# Used by the image build (01-run.sh, inside the image) and by deploy.sh
# (on a running device, over SSH), so what was tried out on a device is
# what ends up in the image. Files that are already up to date are left
# alone, and only the services affected by a change are restarted.
set -eu
cd "$(dirname "$0")"

changed=""
put() {  # put <mode> <source> <target>
	if ! cmp -s "$2" "$3"; then
		install -D -m "$1" "$2" "$3"
		changed="$changed $3"
		echo "updated $3"
	fi
}

# --- packages (the image build has installed them already) ------------
# Without recommended packages, as pi-gen does for a *-packages-nr list:
# mpv would bring in GPU drivers and desktop parts that are never used.
missing=""
for pkg in $(tr -d '\r' < 00-packages-nr); do
	dpkg-query -W -f='${db:Status-Abbrev}\n' "$pkg" 2>/dev/null |
		grep -q '^ii' || missing="$missing $pkg"
done
if [ -n "$missing" ]; then
	echo "installing packages:$missing"
	apt-get update -q
	DEBIAN_FRONTEND=noninteractive apt-get install -y -q \
		--no-install-recommends $missing
fi

# --- ALSA: the tap plugin for the spectrum analyzer -------------------
# This part and the next one can fail, so they come before the application is
# replaced.
plugin=$(dirname "$(gcc -print-file-name=libasound.so)")
plugin=$(realpath "$plugin")/alsa-lib/libasound_module_pcm_a2dptap.so
source=/usr/local/src/a2dp-usb-bridge/pcm_a2dptap.c
if [ ! -e "$plugin" ] || ! cmp -s alsa/pcm_a2dptap.c "$source"; then
	gcc -O2 -Wall -shared -fPIC -DPIC -o tap.so alsa/pcm_a2dptap.c -lasound
	# With a plugin that does not load there would be no sound at all, so
	# try it before putting it in place: play a second of silence through
	# it into a null device.
	cat > tap-test.conf <<-CONF
		pcm_type.a2dptap.lib "$PWD/tap.so"
		pcm.taptest {
		    type a2dptap
		    slave.pcm "null"
		    file "$PWD/tap-test"
		}
	CONF
	rm -f tap-test
	ALSA_CONFIG_PATH="/usr/share/alsa/alsa.conf:$PWD/tap-test.conf" \
		aplay -q -D taptest -t raw -f S16_LE -r 48000 -c 2 -d 1 /dev/zero
	test -s tap-test
	put 644 tap.so "$plugin"
	put 644 alsa/pcm_a2dptap.c "$source"
fi

# --- boot: the kernel's console on the LCD ----------------------------
# In effect from the next boot on.
# 40x20 characters; units by name, which is short enough for that.
sed -e 's/^CODESET=.*/CODESET="Uni2"/' \
	-e 's/^FONTFACE=.*/FONTFACE="Terminus"/' \
	-e 's/^FONTSIZE=.*/FONTSIZE="6x12"/' \
	/etc/default/console-setup > console-setup
put 644 console-setup /etc/default/console-setup
case "$changed" in
*/etc/default/console-setup*) setupcon --force --save-only ;;
esac
put 644 system.conf /etc/systemd/system.conf.d/a2dp-usb-bridge.conf

# The LCD's driver goes into the initramfs, to show the boot from early on.
# The image build makes the initramfs after this, as its last step.
modules=/usr/share/initramfs-tools/modules.d/a2dp-usb-bridge
put 644 initramfs-modules $modules
case "$changed" in
*$modules*)
	if [ -d /run/systemd/system ]; then
		echo "rebuilding the initramfs (takes about a minute)"
		# Without the file the next run tries again.
		update-initramfs -u -k "$(uname -r)" || { rm $modules; exit 1; }
	fi ;;
esac

# The boot partition is FAT, where every file has mode 755 and other modes
# are refused.
boot=/boot/firmware
put 755 config-a2dp.txt $boot/config-a2dp.txt
cp $boot/config.txt config.txt
grep -qxF "include config-a2dp.txt" config.txt ||
	printf '\n[all]\ninclude config-a2dp.txt\n' >> config.txt
put 755 config.txt $boot/config.txt
# The LCD is fb1: fb0 is a placeholder for HDMI, set up by the firmware.
sed '1{/fbcon=/!s/$/ fbcon=map:1/}' $boot/cmdline.txt > cmdline.txt
put 755 cmdline.txt $boot/cmdline.txt

# --- application, helper scripts, systemd units -----------------------
for f in app/*.py; do
	put 644 "$f" "/opt/a2dp-usb-bridge/${f##*/}"
done
for f in /opt/a2dp-usb-bridge/*.py; do
	if [ ! -e "app/${f##*/}" ]; then
		rm "$f"
		changed="$changed $f"
		echo "removed $f"
	fi
done
put 755 bluealsa-aplay-usb.sh /usr/local/sbin/bluealsa-aplay-usb.sh
put 755 a2dp-firstboot.sh /usr/local/sbin/a2dp-firstboot.sh
for f in systemd/*.service; do
	put 644 "$f" "/etc/systemd/system/${f##*/}"
done
put 644 bluealsa-codecs.conf \
	/etc/systemd/system/bluealsa.service.d/codecs.conf
put 644 asound.conf /etc/asound.conf

# --- BlueZ: headless speaker behaviour --------------------------------
# Discoverable forever, auto-enable adapter at boot, audio class.
sed -e 's/^#DiscoverableTimeout.*/DiscoverableTimeout = 0/' \
	-e 's/^#AutoEnable.*/AutoEnable=true/' \
	/etc/bluetooth/main.conf > main.conf
grep -q '^Class' main.conf ||
	sed -i '/^\[General\]/a Class = 0x200414' main.conf
put 644 main.conf /etc/bluetooth/main.conf

# --- leave out what this device has no use for ------------------------
# To shorten the boot and to not disturb the sound.
# cloud-init looks for setup instructions on every boot, for 30 s; here
# a2dp-firstboot.sh does that job.
echo "a2dp-firstboot.sh sets this device up" > cloud-init.disabled
put 644 cloud-init.disabled /etc/cloud/cloud-init.disabled
# Swap compressed in memory, without a file on the SD card behind it.
put 644 swap.conf /etc/rpi/swap.conf.d/a2dp-usb-bridge.conf
# "systemctl list-unit-files --state=masked" lists these, "systemctl unmask"
# brings one back:
#   getty@tty1                  login prompt; would clear the boot messages
#   sshswitch                   SSH by a file on the boot partition;
#                               a2dp-firstboot.sh decides about SSH
#   udisks2                     USB sticks and the like on desktops
#   rpi-eeprom-update           Pi 4 and later
#   e2scrub_*                   file systems on LVM
#   apt-daily*, man-db, cron    jobs that could run during playback; cron has
#                               none of its own
mask=""
for unit in getty@tty1.service sshswitch.service udisks2.service \
	rpi-eeprom-update.service e2scrub_reap.service e2scrub_all.timer \
	apt-daily.timer apt-daily-upgrade.timer man-db.timer cron.service; do
	[ "$(systemctl is-enabled $unit 2>/dev/null)" = masked ] ||
		mask="$mask $unit"
done
if [ -n "$mask" ]; then
	systemctl mask $mask
	changed="$changed masked:$mask"
fi

# --- services ---------------------------------------------------------
# Enabling a unit and daemon-reload take about 15 s each on a Zero W, so
# both only happen when needed.
for unit in bluetooth bluealsa bluealsa-aplay a2dp-usb-bridge firstboot; do
	case "$changed " in
	*" /etc/systemd/system/$unit.service "*)
		systemctl reenable $unit.service ;;     # [Install] may differ
	*)
		systemctl --quiet is-enabled $unit.service ||
			systemctl enable $unit.service ;;
	esac
done

[ -d /run/systemd/system ] || exit 0    # image build: nothing is running
if [ -z "$changed" ]; then
	echo "already up to date"
	exit 0
fi
case "$changed" in
*bluetooth/main.conf*)
	restart="bluetooth bluealsa bluealsa-aplay a2dp-usb-bridge" ;;
*bluealsa.service.d*)
	restart="bluealsa bluealsa-aplay a2dp-usb-bridge" ;;
*alsa*|*asound*)
	restart="bluealsa-aplay a2dp-usb-bridge" ;;
*)
	restart="a2dp-usb-bridge" ;;
esac
echo "restarting: $restart"
case "$changed" in
*/etc/systemd/system/*) systemctl daemon-reload ;;
esac
systemctl restart $restart
case "$changed" in
*$boot/*|*$modules*|*/etc/cloud/*|*/etc/rpi/*|*masked:*|*/system/*.service*)
	sync
	echo "reboot to apply the changed boot settings: sudo reboot" ;;
esac
