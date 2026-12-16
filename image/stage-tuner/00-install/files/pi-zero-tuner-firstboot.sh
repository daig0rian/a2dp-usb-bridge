#!/bin/sh
# Boot-time setup from the boot-partition config
# (/boot/firmware/pi-zero-tuner.conf). Runs on every boot, before
# sshd, and only acts on what the file asks for:
#
#   wifi_ssid / wifi_psk  create the Wi-Fi connection on first boot, and
#                         again whenever a wifi_psk is written into the
#                         file; wifi_psk is then blanked in the file
#   hostname              applied on first boot
#   password              sets the login user's password, then is
#                         blanked in the file
#   ssh_authorized_key    added to the login user's authorized_keys
#
# SSH stays off unless a password was set this way or a public key is
# installed; with only a key, password logins are refused. So an
# untouched image never exposes the default pi/raspberry login on the
# network, and secrets don't stay readable on the FAT boot partition.
#
# Paths can be overridden through the environment (used by tests).
set -u

CONF=${TUNER_CONF:-/boot/firmware/pi-zero-tuner.conf}
if [ -z "${TUNER_CONF:-}" ] && [ ! -f "$CONF" ]; then
    CONF=/boot/pi-zero-tuner.conf
fi
STATE=${TUNER_STATE_DIR:-/var/lib/pi-zero-tuner}
HOSTS=${TUNER_HOSTS:-/etc/hosts}
# 00- so it is read before any other drop-in: for sshd the first value
# obtained for an option wins.
SSHD_DROPIN=${TUNER_SSHD_DROPIN:-/etc/ssh/sshd_config.d/00-pi-zero-tuner.conf}

log() { echo "pi-zero-tuner-firstboot: $*"; }

get() {  # get key -> value (INI; tolerant of spaces and CRLF line ends)
    [ -f "$CONF" ] || return 0
    tr -d '\r' < "$CONF" |
        sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" |
        head -n1 | sed 's/[[:space:]]*$//'
}

blank() {  # blank key: keep the "key =" line, drop its value
    sed -i "s/^\([[:space:]]*$1[[:space:]]*=\).*/\1/" "$CONF" && sync
}

mkdir -p "$STATE"
first_boot=0
[ -f "$STATE/firstboot-done" ] || first_boot=1

# Login user = the image's first user (uid 1000, "pi").
LOGIN_USER=$(getent passwd 1000 | cut -d: -f1)
LOGIN_HOME=$(getent passwd 1000 | cut -d: -f6)

# --- hostname (first boot) ---------------------------------------------
HOSTNAME_NEW=$(get hostname)
if [ "$first_boot" = 1 ] && [ -n "$HOSTNAME_NEW" ]; then
    hostnamectl set-hostname "$HOSTNAME_NEW" || true
    sed -i "s/127.0.1.1.*/127.0.1.1\t$HOSTNAME_NEW/" "$HOSTS" || true
fi

# --- Wi-Fi ---------------------------------------------------------------
SSID=$(get wifi_ssid)
PSK=$(get wifi_psk)
if [ -n "$SSID" ] && { [ -n "$PSK" ] || [ "$first_boot" = 1 ]; }; then
    log "configuring Wi-Fi '$SSID'"
    # NetworkManager is the default on current Raspberry Pi OS.
    nmcli connection delete tuner-wifi >/dev/null 2>&1 || true
    if [ -n "$PSK" ]; then
        nmcli connection add type wifi con-name tuner-wifi \
            ssid "$SSID" wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$PSK"
    else
        nmcli connection add type wifi con-name tuner-wifi ssid "$SSID"
    fi
    if [ $? -eq 0 ]; then
        nmcli connection modify tuner-wifi connection.autoconnect yes
        nmcli --wait 30 connection up tuner-wifi || true
        # NetworkManager keeps the key (root-only); drop the plain-text
        # copy from the boot partition.
        if [ -n "$PSK" ]; then
            blank wifi_psk
        fi
    else
        log "creating the Wi-Fi connection failed; keeping wifi_psk"
    fi
fi

# --- login password ------------------------------------------------------
PASSWORD=$(get password)
if [ -n "$PASSWORD" ] && [ -n "$LOGIN_USER" ]; then
    if printf '%s:%s\n' "$LOGIN_USER" "$PASSWORD" | chpasswd; then
        touch "$STATE/password-set"
        blank password
        log "password for $LOGIN_USER updated"
    else
        log "setting the password failed"
    fi
fi

# --- SSH public key ------------------------------------------------------
KEY=$(get ssh_authorized_key)
if [ -n "$KEY" ] && [ -n "$LOGIN_HOME" ]; then
    mkdir -p "$LOGIN_HOME/.ssh"
    touch "$LOGIN_HOME/.ssh/authorized_keys"
    if ! grep -qxF "$KEY" "$LOGIN_HOME/.ssh/authorized_keys"; then
        printf '%s\n' "$KEY" >> "$LOGIN_HOME/.ssh/authorized_keys"
        log "SSH key added for $LOGIN_USER"
    fi
    chmod 700 "$LOGIN_HOME/.ssh"
    chmod 600 "$LOGIN_HOME/.ssh/authorized_keys"
    chown -R "$LOGIN_USER:" "$LOGIN_HOME/.ssh"
fi

# --- SSH policy ----------------------------------------------------------
if [ -f "$STATE/password-set" ]; then
    rm -f "$SSHD_DROPIN"
    ssh_on=1
    log "SSH on (password changed)"
elif [ -n "$LOGIN_HOME" ] && [ -s "$LOGIN_HOME/.ssh/authorized_keys" ]; then
    mkdir -p "$(dirname "$SSHD_DROPIN")"
    printf '%s\n' \
        "# pi-zero-tuner: default password unchanged, keys only" \
        "PasswordAuthentication no" \
        "KbdInteractiveAuthentication no" > "$SSHD_DROPIN"
    ssh_on=1
    log "SSH on (public key only; default password not accepted)"
else
    rm -f "$SSHD_DROPIN"
    ssh_on=0
    log "SSH off (set password or ssh_authorized_key to enable)"
fi
# Only enabled or disabled when that changes anything: systemd then reloads
# everything, which on a Zero W held up the boot for 40 s.
# --no-block: this unit is ordered before ssh.service.
if [ "$ssh_on" = 1 ]; then
    systemctl --quiet is-enabled ssh.service ||
        systemctl enable ssh.service || true
    systemctl reload-or-restart --no-block ssh.service || true
else
    for unit in ssh.service ssh.socket; do
        systemctl --quiet is-enabled $unit 2>/dev/null &&
            systemctl disable $unit >/dev/null 2>&1
    done
    systemctl stop --no-block ssh.service ssh.socket >/dev/null 2>&1 || true
fi

touch "$STATE/firstboot-done"
