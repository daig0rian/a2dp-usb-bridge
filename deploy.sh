#!/bin/bash
# Put the working tree on a running device over SSH and restart what
# changed, instead of building and writing a new image:
#
#   ./deploy.sh [user@host]      (default: pi@pi-zero-tuner.local)
#
# Uncommitted changes are included. Sound stops for a moment.
set -eu
cd "$(dirname "$0")"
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
ssh $tty "$host" 'sudo bash ~/.tuner-install/install.sh &&
	rm -rf ~/.tuner-install && sleep 10 &&
	systemctl --no-pager is-active pi-zero-tuner bluealsa-aplay &&
	journalctl --no-pager -o cat -u pi-zero-tuner -n 15'
