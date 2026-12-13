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
# This part and the next can fail, so they come before anything else is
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

# --- streamlink: radiko live streams ----------------------------------
# Debian's streamlink 7.3.0 asks a radiko server that no longer answers.
# Same change as upstream (streamlink PR #6962); does nothing once Debian
# ships a fixed version.
radiko=/usr/lib/python3/dist-packages/streamlink/plugins/radiko.py
sed -i 's#live_url = "http://f-radiko\..*#live_url = "https://alliance-stream-radiko.smartstream.ne.jp/so/playlist.m3u8"#' \
	"$radiko"
if grep -q 'f-radiko\.smartstream' "$radiko"; then
	echo "radiko plugin still uses the old server: $radiko" >&2
	exit 1
fi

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

# --- services ---------------------------------------------------------
# Enabling a unit and daemon-reload take about 15 s each on a Zero W, so
# both only happen when needed.
for unit in bluetooth bluealsa bluealsa-aplay a2dp-usb-bridge firstboot; do
	systemctl --quiet is-enabled $unit.service ||
		systemctl enable $unit.service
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
