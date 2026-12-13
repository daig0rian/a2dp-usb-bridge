#!/bin/bash
# Put the working tree on a running device over SSH and restart what
# changed, instead of building and writing a new image:
#
#   ./deploy.sh [user@host]      (default: pi@a2dp-usb-bridge.local)
#
# Uncommitted changes are included. Sound stops for a moment.
set -eu
cd "$(dirname "$0")"
host=${1:-pi@a2dp-usb-bridge.local}
stage=image/stage-a2dp/00-install

# The same layout as in the image build: files/ with app, alsa, systemd.
# Line endings are normalized because a Windows checkout may have CRLF.
tar -cf - --exclude=__pycache__ app alsa systemd \
	-C "$stage" 00-packages-nr -C files . |
	ssh "$host" 'rm -rf ~/.a2dp-install && mkdir ~/.a2dp-install &&
		cd ~/.a2dp-install && tar -xf - &&
		find . -type f -exec sed -i "s/\r$//" {} +'

tty=""
[ -t 0 ] && tty="-t"           # lets sudo ask for a password
ssh $tty "$host" 'sudo bash ~/.a2dp-install/install.sh &&
	rm -rf ~/.a2dp-install && sleep 10 &&
	systemctl --no-pager is-active a2dp-usb-bridge bluealsa-aplay &&
	journalctl --no-pager -o cat -u a2dp-usb-bridge -n 15'
