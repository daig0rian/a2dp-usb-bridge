#!/bin/sh
# First boot: apply Wi-Fi + hostname from the boot-partition config
# (/boot/firmware/a2dp-usb-bridge.conf), then mark done so this runs
# only once. Editing the conf later + deleting the marker re-applies.
set -eu

CONF=/boot/firmware/a2dp-usb-bridge.conf
[ -f "$CONF" ] || CONF=/boot/a2dp-usb-bridge.conf

get() {  # get key -> value (INI, tolerant of spaces)
    [ -f "$CONF" ] || return 0
    sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" "$CONF" | head -n1
}

SSID=$(get wifi_ssid)
PSK=$(get wifi_psk)
HOSTNAME_NEW=$(get hostname)

if [ -n "$HOSTNAME_NEW" ]; then
    hostnamectl set-hostname "$HOSTNAME_NEW" || true
    sed -i "s/127.0.1.1.*/127.0.1.1\t$HOSTNAME_NEW/" /etc/hosts || true
fi

if [ -n "$SSID" ]; then
    # NetworkManager is the default on current Raspberry Pi OS.
    nmcli connection delete a2dp-wifi >/dev/null 2>&1 || true
    if [ -n "$PSK" ]; then
        nmcli connection add type wifi con-name a2dp-wifi \
            ssid "$SSID" wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$PSK"
    else
        nmcli connection add type wifi con-name a2dp-wifi ssid "$SSID"
    fi
    nmcli connection modify a2dp-wifi connection.autoconnect yes
    nmcli connection up a2dp-wifi || true
fi

mkdir -p /var/lib/a2dp-usb-bridge
touch /var/lib/a2dp-usb-bridge/firstboot-done
