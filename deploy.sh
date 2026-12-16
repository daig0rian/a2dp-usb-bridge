#!/bin/bash
# Put the working tree on a running device over SSH and restart what
# changed, instead of building and writing a new image:
#
#   ./deploy.sh [user@host]          (default: pi@pi-zero-tuner.local)
#   ./deploy.sh --keep [user@host]
#
# Uncommitted changes are included. Sound stops for a moment.
#
# The root file system is read-only (see pi-zero-tuner-data.sh), so what
# this puts there lasts until the next reboot: for trying a change out.
# --keep writes it to the SD card instead and reboots, to keep a change or
# to try one that needs a reboot (boot settings). On a device without a
# read-only root, set up from an older image, both keep the change.
set -eu
cd "$(dirname "$0")"
keep=0
if [ "${1:-}" = --keep ]; then
	keep=1
	shift
fi
host=${1:-pi@pi-zero-tuner.local}
stage=image/stage-tuner/00-install

# The same layout as in the image build: files/ with app, alsa, systemd.
# Line endings are normalized because a Windows checkout may have CRLF.
tar -cf - --exclude=__pycache__ app alsa systemd \
	-C "$stage" 00-packages-nr -C files . |
	ssh "$host" 'rm -rf ~/.tuner-install && mkdir ~/.tuner-install &&
		cd ~/.tuner-install && tar -xf - &&
		find . -type f -exec sed -i "s/\r$//" {} +'

tty=""
[ -t 0 ] && tty="-t"           # lets sudo ask for a password
status='sleep 10 &&
	systemctl --no-pager is-active pi-zero-tuner bluealsa-aplay &&
	journalctl --no-pager -o cat -u pi-zero-tuner -n 15'

if [ $keep = 0 ] || ! ssh "$host" '[ "$(findmnt -no FSTYPE /)" = overlay ]'; then
	ssh $tty "$host" "sudo bash ~/.tuner-install/install.sh &&
		rm -rf ~/.tuner-install && $status"
	exit
fi

# Into the read-only root underneath, made writable for the while, then
# reboot into it. Brought in: /proc, /sys, /run and /dev for the tools
# install.sh runs; the boot partition, made writable; resolv.conf in case
# packages are to come, unless it is a link into /run already. The root is
# not made read-only again before the reboot: the overlay on top can still
# hold files install.sh replaced, which makes that fail.
echo "writing to the SD card, then rebooting"
ssh $tty "$host" 'set -e
	sudo rm -rf /run/tuner-install
	sudo cp -r ~/.tuner-install /run/tuner-install
	rm -rf ~/.tuner-install
	lower=/media/root-ro
	boot=/boot/firmware
	sudo mount -o remount,rw $lower
	sudo mount -o remount,rw $boot
	binds="/proc /sys /run /dev $boot"
	r=/etc/resolv.conf
	if [ -f $lower$r ] && [ ! -L $lower$r ]; then
		binds="$binds $r"
	fi
	for m in $binds; do
		sudo mount --bind $m $lower$m
	done
	ok=0
	sudo chroot $lower bash /run/tuner-install/install.sh && ok=1
	for m in $binds; do
		sudo umount $lower$m || :
	done
	sudo rm -rf /run/tuner-install
	sync
	if [ $ok = 1 ]; then
		sudo systemctl reboot
		exit 0
	fi
	sudo mount -o remount,ro $boot
	sudo mount -o remount,ro $lower 2>/dev/null ||
		echo "the SD card stays writable until the next reboot"
	exit 1' || [ $? = 255 ]    # 255: the reboot closed it

# Back after the reboot (about a minute and a half).
sleep 30
for i in $(seq 60); do
	ssh -o ConnectTimeout=5 -o BatchMode=yes "$host" true 2>/dev/null && break
	sleep 5
done
ssh $tty "$host" "$status"
