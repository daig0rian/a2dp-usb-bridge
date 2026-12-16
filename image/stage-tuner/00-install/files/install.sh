#!/bin/bash
# Install or update pi-zero-tuner on the system this runs on (as root).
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

# On a read-only root (overlayroot, see pi-zero-tuner-data.sh) this tries
# changes out: they are in memory until the next reboot. The boot partition
# has no such layer, so changes to it are left for deploy.sh --keep.
overlay=0
if [ "$(findmnt -no FSTYPE /)" = overlay ] && mountpoint -q /media/root-ro
then
	overlay=1
fi
later=""
put_boot() {  # put_boot <mode> <source> <target>
	if [ $overlay = 0 ]; then
		put "$@"
	elif ! cmp -s "$2" "$3"; then
		later="$later $3"
	fi
}
# The boot partition is mounted read-only (see fstab below), and writable
# only while this runs.
boot=/boot/firmware
if [ $overlay = 0 ] && findmnt -no OPTIONS $boot | grep -qE '(^|,)ro(,|$)'
then
	mount -o remount,rw $boot
	trap 'sync; mount -o remount,ro $boot' EXIT
fi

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

# --- a device set up as a2dp-usb-bridge (the former name) -------------
# Updated with deploy.sh: take the old service and files away, so the old
# app does not run next to the new one, and keep the state (station, phone,
# whether the password was set: without it SSH would be turned off). The old
# settings file is not read any more; settings go in pi-zero-tuner.conf.
old=a2dp-usb-bridge
if [ -e /etc/systemd/system/$old.service ]; then
	echo "updating from $old"
	systemctl disable --now $old.service || true
	rm /etc/systemd/system/$old.service
	changed="$changed /etc/systemd/system/$old.service"
fi
if [ -d /var/lib/$old ] && [ ! -e /var/lib/pi-zero-tuner ]; then
	mv /var/lib/$old /var/lib/pi-zero-tuner
fi
# Keys-only SSH stays in force until the boot setup writes it again.
sshd=/etc/ssh/sshd_config.d
if [ -e $sshd/00-$old.conf ]; then
	mv $sshd/00-$old.conf $sshd/00-pi-zero-tuner.conf
fi
rm -rf /opt/$old /usr/local/src/$old
rm -f /usr/local/sbin/a2dp-firstboot.sh \
	/etc/systemd/system.conf.d/$old.conf /etc/rpi/swap.conf.d/$old.conf \
	/usr/share/initramfs-tools/modules.d/$old /boot/firmware/config-a2dp.txt
nmcli connection modify a2dp-wifi connection.id tuner-wifi \
	>/dev/null 2>&1 || true

# --- ALSA: the tap plugin for the spectrum analyzer -------------------
# This part and the next one can fail, so they come before the application is
# replaced.
plugin=$(dirname "$(gcc -print-file-name=libasound.so)")
plugin=$(realpath "$plugin")/alsa-lib/libasound_module_pcm_a2dptap.so
source=/usr/local/src/pi-zero-tuner/pcm_a2dptap.c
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
put 644 system.conf /etc/systemd/system.conf.d/pi-zero-tuner.conf

# The LCD's driver goes into the initramfs, to show the boot from early on.
# The image build makes the initramfs after this, as its last step.
modules=/usr/share/initramfs-tools/modules.d/pi-zero-tuner
put 644 initramfs-modules $modules
case "$changed" in
*$modules*)
	if [ $overlay = 1 ]; then
		later="$later initramfs"    # it is written to the boot partition
	elif [ -d /run/systemd/system ]; then
		echo "rebuilding the initramfs (takes about a minute)"
		# Without the file the next run tries again.
		update-initramfs -u -k "$(uname -r)" || { rm $modules; exit 1; }
	fi ;;
esac

# The boot partition is FAT, where every file has mode 755 and other modes
# are refused.
put_boot 755 config-tuner.txt $boot/config-tuner.txt
cp $boot/config.txt config.txt
sed -i '/^include config-a2dp\.txt$/d' config.txt    # the former name
grep -qxF "include config-tuner.txt" config.txt ||
	printf '\n[all]\ninclude config-tuner.txt\n' >> config.txt
put_boot 755 config.txt $boot/config.txt
# The LCD is fb1: fb0 is a placeholder for HDMI, set up by the firmware.
# "resize" would grow the root file system over the whole card on the first
# boot; the data partition goes after it instead (pi-zero-tuner-data.sh).
sed -e 's/ resize\b//' -e '1{/fbcon=/!s/$/ fbcon=map:1/}' \
	$boot/cmdline.txt > cmdline.txt
put_boot 755 cmdline.txt $boot/cmdline.txt
# Read-only, as raspi-config does it, so that pulling the plug never finds
# it half-written; also not marked as in use while mounted.
sed -E '/^[^#]\S*\s+\/boot\/firmware\s/{/\s(\S+,)?ro(,\S+)?\s/!s/^(\S+\s+\S+\s+\S+\s+)(\S+)/\1\2,ro/}' \
	/etc/fstab > fstab
put 644 fstab /etc/fstab

# --- application, helper scripts, systemd units -----------------------
for f in app/*.py; do
	put 644 "$f" "/opt/pi-zero-tuner/${f##*/}"
done
for f in /opt/pi-zero-tuner/*.py; do
	if [ ! -e "app/${f##*/}" ]; then
		rm "$f"
		changed="$changed $f"
		echo "removed $f"
	fi
done
put 755 bluealsa-aplay-usb.sh /usr/local/sbin/bluealsa-aplay-usb.sh
put 755 pi-zero-tuner-firstboot.sh /usr/local/sbin/pi-zero-tuner-firstboot.sh
put 755 pi-zero-tuner-data.sh /usr/local/sbin/pi-zero-tuner-data.sh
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
# pi-zero-tuner-firstboot.sh does that job.
echo "pi-zero-tuner-firstboot.sh sets this device up" > cloud-init.disabled
put 644 cloud-init.disabled /etc/cloud/cloud-init.disabled
# Swap compressed in memory, without a file on the SD card behind it.
put 644 swap.conf /etc/rpi/swap.conf.d/pi-zero-tuner.conf
# "systemctl list-unit-files --state=masked" lists these, "systemctl unmask"
# brings one back:
#   getty@tty1                  login prompt; would clear the boot messages
#   sshswitch                   SSH by a file on the boot partition;
#                               pi-zero-tuner-firstboot.sh decides about SSH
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
for unit in bluetooth bluealsa bluealsa-aplay pi-zero-tuner firstboot \
	pi-zero-tuner-data; do
	case "$changed " in
	*" /etc/systemd/system/$unit.service "*)
		systemctl reenable $unit.service ;;     # [Install] may differ
	*)
		systemctl --quiet is-enabled $unit.service ||
			systemctl enable $unit.service ;;
	esac
done

[ -d /run/systemd/system ] || exit 0    # image build: nothing is running
if [ -n "$later" ]; then
	echo "not applied, as it goes on the boot partition:$later"
	echo "./deploy.sh --keep applies it"
fi
if [ -z "$changed" ]; then
	echo "already up to date"
	exit 0
fi
case "$changed" in
*bluetooth/main.conf*)
	restart="bluetooth bluealsa bluealsa-aplay pi-zero-tuner" ;;
*bluealsa.service.d*)
	restart="bluealsa bluealsa-aplay pi-zero-tuner" ;;
*alsa*|*asound*)
	restart="bluealsa-aplay pi-zero-tuner" ;;
*)
	restart="pi-zero-tuner" ;;
esac
echo "restarting: $restart"
case "$changed" in
*/etc/systemd/system/*) systemctl daemon-reload ;;
esac
systemctl restart $restart
if [ $overlay = 1 ]; then
	echo "these changes last until the next reboot; ./deploy.sh --keep keeps them"
	exit 0
fi
case "$changed" in
*$boot/*|*$modules*|*/etc/cloud/*|*/etc/rpi/*|*/etc/fstab*|*masked:*|*/system/*.service*)
	sync
	echo "reboot to apply the changed boot settings: sudo reboot" ;;
esac
