# pi-zero-tuner

English | [日本語](README.ja.md)

A '90s-style internet radio tuner for your amp, built with a
Raspberry Pi Zero W and a Waveshare LCD HAT. It plays SomaFM with no phone
needed, and takes your phone's music over Bluetooth too.

![pi-zero-tuner on top of an amp, playing internet radio](images/tuner.jpg)

## Features

- **Internet radio, no phone needed.** All of SomaFM's channels (about 50),
  switched with the buttons.
- **A '90s music player screen** with the station, the track and a
  spectrum analyzer.
- **Plugs into your amp over USB**, directly or through a cheap USB audio
  adapter into a line input.
- **Bluetooth input** for your phone's music.
- **A 3D-printable case** that looks like audio gear.
- **Lightweight.** Runs on a single Pi Zero W.

## What you need

- Raspberry Pi Zero W
- Waveshare 1.3inch LCD HAT (240×240)
- A USB audio device: an amp with a USB input, or a USB audio adapter
  (made for a CM108, 16-bit/48 kHz) and a 3.5 mm to RCA cable
- A micro USB OTG cable for it
- A microSD card and a micro USB power supply
- Optional: the [case](#case)

## Set it up

1. Download `*-pi-zero-tuner.img.xz` from
   [Releases](https://github.com/daig0rian/pi-zero-tuner/releases/latest).
2. Write it to the microSD card with Raspberry Pi Imager. Skip Imager's OS
   customisation.
3. On the card's boot partition, open `pi-zero-tuner.conf` and fill in
   `wifi_ssid` and `wifi_psk`.
4. Connect the USB audio device to the Pi's **USB** port (not PWR IN), put
   the card in and power on. The first boot restarts once by itself.
5. The radio plays. To play from your phone, choose `pi-zero-tuner` in its
   Bluetooth settings (no PIN).

In the case, the port labels are hidden: the port nearer the end of the
case is PWR IN, the other is USB.

| The case, from the back | The stacked case |
|---|---|
| ![The back of the case, with a cable in each of its two micro USB ports](images/back.jpg) | ![The stacked case, with a cable in each of the two micro USB ports at its back](images/stack.jpg) |

### Settings

`pi-zero-tuner.conf` on the boot partition:

| Key | Sets |
|---|---|
| `wifi_ssid`, `wifi_psk` | The Wi-Fi network and its password |
| `password` | The password of the user `pi`. Turns on SSH |
| `ssh_authorized_key` | An SSH public key for `pi`. Turns on SSH |
| `hostname` | The host name (default `pi-zero-tuner`) |
| `bt_name` | The name your phone sees (default `pi-zero-tuner`) |
| `volume` | The volume at start-up, 0–100 (default `80`) |
| `alsa_device` | The ALSA device the radio plays to (default `default`) |
| `language` | The screen's language: `en` (default) or `ja` |
| `screen_off_after` | Turn the screen off after this long stopped: `30s`, `3m`, `1h` or `never` (default) |

- `wifi_psk` and `password` are removed from the file once applied.
- SSH is off until `password` or `ssh_authorized_key` is set.
- To change the Wi-Fi network, write `wifi_ssid` and `wifi_psk` again and
  restart.

## Use it

| Key | Action |
|---|---|
| KEY1 | Radio |
| KEY2 | Bluetooth. Connects the phone used last |
| KEY3 | Stop |
| KEY3, held for 3 seconds | Power off |

| Joystick | Radio | Bluetooth |
|---|---|---|
| Up / down | Volume | Volume |
| Left / right | Previous / next station | Previous / next track |
| Press | Pause / resume | Play / pause |

- It's fine to just unplug the power; the SD card is not harmed. At power
  on, the radio plays the station played last.
- The phone stays connected only in Bluetooth mode. Switching to the radio
  or Stop disconnects it, and connecting from the phone switches to
  Bluetooth mode. The radio and Bluetooth never play at the same time.
- As with any Bluetooth speaker, anyone nearby can pair and play.

## Case

| [Right-angle case](case/docs/right-angle.md) | [Stacked case](case/docs/stacked.md) |
|---|---|
| ![The right-angle case, assembled](case/images/assembly.png) | ![The stacked case, assembled](case/images/stack_assembly.png) |
| For a Pi Zero W, which comes without a header: solder on a right-angle header (Akizuki Denshi PH-2x20RG) | For a Pi Zero WH, whose header is already on |
| Screen on the front, cables at the back. 70 × 47.6 × 39.5 mm | Lies flat, screen on top. 70 × 35 × 24 mm |
| About 2 h and 35 g of PLA | About 1 h and 19 g of PLA |

Designed in OpenSCAD, printed without supports. Parts, printing and
assembly: [case/README.md](case/README.md).

## Limitations

- Bluetooth codecs are aptX HD, aptX and SBC; no AAC or LDAC. If aptX HD
  breaks up, choose aptX in Android's developer options.
- Output is 16-bit/48 kHz; other sources are resampled.
- Volume changed on the USB device itself isn't shown on the screen.
- With `alsa_device` other than `default`, the spectrum analyzer doesn't
  move for the radio.
- The image is set up for Japan: Wi-Fi country, locale and time zone.

## Development

```
Phone
  └─A2DP──► BlueZ ──► BlueALSA ──► bluealsa-aplay ──┐
                                                    ├──► ALSA ──► USB DAC ──► amp
  ┌──► mpv (48kHz) ─────────────────────────────────┘     │
  │                                                       └──► spectrum analyzer
Internet radio
```

| Path | What it does |
|---|---|
| `app/main.py` | Modes and buttons |
| `app/ui.py`, `app/spectrum.py`, `app/lcd.py` | The screen |
| `app/bluetooth.py` | Pairing agent and AVRCP |
| `app/radio.py` | SomaFM station list and mpv |
| `alsa/pcm_a2dptap.c` | ALSA plugin that copies the sound for the spectrum analyzer |
| `image/stage-tuner/00-install/files/install.sh` | Installs everything, for both the image and `deploy.sh` |
| `case/` | The case |

The root file system is read-only (overlayroot). The last station, the
pairings and the Wi-Fi settings are kept on a data partition (`tunerdata`).

### Try a change on the device

```sh
./deploy.sh                    # to pi@pi-zero-tuner.local
./deploy.sh pi@192.168.1.20    # to another address
./deploy.sh --keep             # also write to the SD card and restart
```

`deploy.sh` sends your working tree over SSH and restarts what changed.
Playback stops for a moment. Changes last until the next restart; use
`--keep` to keep them, and for boot configuration. On Windows, use Git Bash.

To skip the password prompt on a development device, run this once and
restart:

```sh
echo 'pi ALL=(ALL) NOPASSWD: ALL' | sudo overlayroot-chroot tee /etc/sudoers.d/tuner-dev
```

### Build the image

Push a `v*` tag, and GitHub Actions builds the image with pi-gen and
attaches it to the release. A tag with a `-`, such as `v1.1.0-rc.1`, makes
a pre-release. Build an image only for a release, or for the first boot,
the data partition and `01-run.sh`; use `deploy.sh` for everything else.

## License

MIT
