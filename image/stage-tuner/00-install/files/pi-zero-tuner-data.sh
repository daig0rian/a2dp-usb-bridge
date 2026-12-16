#!/bin/sh
# Mount the data partition, which holds what has to outlive a reboot: the
# last station, the paired phones, the Wi-Fi connection, and the time last
# known, which the clock starts from until it is set over the network (an
# older one could fail HTTPS for certificates not valid yet). From the second
# boot on the root file system is read-only (overlayroot=tmpfs, turned on
# by pi-zero-tuner-firstboot.sh): changes to it stay in memory, so pulling
# the plug never leaves it half-written.
#
# On the first boot the partition is made in the free space after the root
# file system, which the image does not grow over the card (see install.sh).
# A device without that space, set up from an older image, keeps all this
# on the root file system as before, and its root stays writable.
#
# A damaged partition is repaired, or made anew if that fails: the device
# then starts over from the defaults, but still plays.
set -u

STATE=/var/lib/pi-zero-tuner
LABEL=tunerdata
SIZE=256M
# <directory on the partition>:<where it is used>
BINDS="bluetooth:/var/lib/bluetooth nm:/etc/NetworkManager/system-connections
	timesync:/var/lib/systemd/timesync"

log() { echo "pi-zero-tuner-data: $*"; }

# The root partition; under overlayroot its read-only copy is at
# /media/root-ro.
root=$(findmnt -no SOURCE /media/root-ro 2>/dev/null) ||
	root=$(findmnt -no SOURCE /)
root=${root##*/}
[ -e "/sys/class/block/$root/partition" ] || exit 0
disk=$(lsblk -no PKNAME "/dev/$root") || exit 0
num=$(($(cat "/sys/class/block/$root/partition") + 1))
case $disk in
*[0-9]) part=/dev/${disk}p$num ;;
*) part=/dev/$disk$num ;;
esac

# Start a new file system from what the root file system has: the image's
# defaults.
make_fs() {
	mkfs.ext4 -q -F -L $LABEL "$dev" || return 1
	mnt=/run/pi-zero-tuner-data
	mkdir -p $mnt && mount "$dev" $mnt || return 1
	[ -d "$STATE" ] && cp -a "$STATE/." $mnt/
	umount $mnt
}

dev=$(blkid -L $LABEL 2>/dev/null)
if [ -z "$dev" ] && [ -b "$part" ]; then
	# Ours if it has no file system, or an ext4 one that lost its label.
	case $(blkid -p -s TYPE -o value "$part" 2>/dev/null) in
	"" | ext4) dev=$part ;;
	*)
		log "$part is not a data partition; leaving it alone"
		exit 0
		;;
	esac
fi

if [ -z "$dev" ]; then
	# Room after the root partition, in 512-byte sectors: 256 MiB and
	# some for the alignment.
	end=$(($(cat "/sys/class/block/$root/start") + $(cat "/sys/class/block/$root/size")))
	free=$(($(cat "/sys/class/block/$disk/size") - end))
	[ $free -ge $((300 * 2048)) ] || exit 0
	# --no-reread: the disk is in use, by the root file system.
	echo ",$SIZE,L" | sfdisk --quiet --append --no-reread "/dev/$disk"
	partx --add --nr $num "/dev/$disk" 2>/dev/null
	udevadm settle
	if [ ! -b "$part" ]; then
		log "making the data partition failed"
		exit 0
	fi
	dev=$part
	make_fs || {
		log "making the data partition failed"
		exit 0
	}
	log "made the data partition on $part"
else
	e2fsck -p "$dev"
	rc=$?
	if [ $rc -ge 4 ]; then
		e2fsck -y "$dev"
		rc=$?
	fi
	if [ $rc -ge 4 ]; then
		log "the data partition could not be repaired; made a new one" \
			"(station, pairing and Wi-Fi start over)"
		make_fs
	fi
fi

mkdir -p "$STATE"
if ! mount -o noatime "$dev" "$STATE"; then
	log "the data partition could not be repaired; made a new one" \
		"(station, pairing and Wi-Fi start over)"
	if ! { make_fs && mount -o noatime "$dev" "$STATE"; }; then
		log "cannot use the data partition; starting from the defaults"
		exit 0
	fi
fi
# A directory new on the partition starts as a copy of the one on the root
# file system, owner and mode included.
for b in $BINDS; do
	dir=$STATE/${b%%:*}
	[ -d "$dir" ] || cp -a "${b#*:}" "$dir" 2>/dev/null || mkdir -m 700 "$dir"
	mkdir -p "${b#*:}"
	mount --bind "$dir" "${b#*:}"
done
