#!/bin/sh
# Wait for a USB ALSA playback card, then run bluealsa-aplay into it.
# Onboard audio is disabled in config.txt, so the USB DAC is normally
# card 0; still, detect it explicitly in case something else shows up.
set -u

card=""
while [ -z "$card" ]; do
    # /proc/asound/cards lines look like:
    #  0 [Device         ]: USB-Audio - USB Audio Device
    card=$(awk '/USB-Audio/ {print $1; exit}' /proc/asound/cards 2>/dev/null)
    [ -n "$card" ] || sleep 2
done

echo "bluealsa-aplay: using USB card $card"
# -D: ALSA device from /etc/asound.conf: rate/format conversion to 48kHz
#     s16, plus the copy for the spectrum analyzer
# --pcm-buffer-time/period: modest buffers, Zero W friendly.
exec bluealsa-aplay -D "tap:CARD=${card}" \
    --pcm-buffer-time=500000 --pcm-period-time=100000 00:00:00:00:00:00
