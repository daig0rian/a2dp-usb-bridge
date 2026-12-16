# pi-zero-tuner

English | [日本語](README.ja.md)

A '90s-style internet radio tuner for your amp, built with a
Raspberry Pi Zero W + Waveshare LCD HAT. It plays SomaFM with no phone
needed, and takes your phone's music over Bluetooth too.

![pi-zero-tuner on top of an amp, playing internet radio](images/tuner.jpg)

Write the image to an SD card, put your Wi-Fi details in a text file on it,
connect it to your amp and power on, and the radio plays. To play from your
phone instead, choose `pi-zero-tuner` in its Bluetooth settings.

## Features

- **Internet radio, no phone needed.** All of SomaFM's channels (about 50),
  switched with the buttons.
- **A '90s music player screen** that shows the station, the track and a
  spectrum analyzer. Nice to leave on and look at.
- **Plugs into your amp over USB.** Into an amp with a USB input, or through
  an inexpensive USB audio adapter and a 3.5 mm to RCA cable into an amp's
  line input.
- **Bluetooth input.** Now and then, play your phone's music through the
  same amp.
- **A case that looks like audio gear.** Print it on a 3D printer: screen
  and buttons on the front, cables at the back. For a Pi Zero WH, whose
  header is already on, there is a flat case too.
- **Lightweight.** Runs on a single Raspberry Pi Zero W.

## What you need

- Raspberry Pi Zero W
- Waveshare 1.3inch LCD HAT (240×240, a joystick and three keys)
- A USB audio device: an amp with a USB input, or a USB audio adapter with
  a 3.5 mm output (and a 3.5 mm to RCA cable for an amp's line input). It
  was made for one with a CM108 (16-bit, 48 kHz).
- A micro USB OTG cable for it. It goes in the Pi's USB port, not PWR IN.
- A microSD card and a micro USB power supply
- Optional: the case (see [Case](#case))

## Set it up

1. Download `*-pi-zero-tuner.img.xz` from
   [Releases](https://github.com/daig0rian/pi-zero-tuner/releases/latest).
2. Write it to the microSD card with Raspberry Pi Imager or a similar tool.
   Imager's OS customisation is not used; the next step takes its place.
3. On the card's boot partition, open `pi-zero-tuner.conf` and fill in
   `wifi_ssid` and `wifi_psk`. Wi-Fi is used for the radio and for SSH.
   To use SSH, also fill in `password` or `ssh_authorized_key`.
4. Connect the USB audio device to your amp, put the card in the Pi and
   power it on. In the case, see
   [The ports at the back](#the-ports-at-the-back) for which port is which.
   The first boot sets up the Wi-Fi and the host name, then restarts once
   by itself.
5. Once it has started up, the radio plays. To play from your phone, choose
   `pi-zero-tuner` in its Bluetooth settings; no PIN is needed.

### The ports at the back

| The case, from the back | The stacked case, from the front |
|---|---|
| ![The back of the case, with a cable in each of its two micro USB ports](images/back.jpg) | ![The stacked case, with a cable in each of the two micro USB ports at its back](images/stack.jpg) |

In the case, the board's USB and PWR IN labels are hidden. Of the two
ports, the one nearer the end of the case is PWR IN, for the power, and the
other is USB, for the USB audio device. Seen from the back, USB is on the
left and PWR IN on the right.

### Settings

`pi-zero-tuner.conf` on the boot partition has these keys:

| Key | Sets |
|---|---|
| `wifi_ssid`, `wifi_psk` | The Wi-Fi network and its password. Applied on the first boot |
| `password` | The password of the login user `pi`. Also turns on SSH with password login |
| `ssh_authorized_key` | An SSH public key for `pi`. Also turns on SSH |
| `hostname` | The host name (default `pi-zero-tuner`). Applied on the first boot |
| `bt_name` | The name your phone sees (default `pi-zero-tuner`) |
| `volume` | The volume at start-up, 0–100 (default `80`) |
| `alsa_device` | The ALSA device the radio plays to (default `default`) |
| `language` | The screen's language: `en` for English (default) or `ja` for Japanese |
| `screen_off_after` | How long the screen stays on once stopped (default `never`). Write it in seconds, minutes or hours, as `30s`, `3m` or `1h`, or `never` to keep it on |

- `wifi_psk` and `password` are removed from the file once applied, so they
  don't stay on the SD card as plain text. The Wi-Fi password is kept where
  only root can read it.
- SSH stays off until `password` or `ssh_authorized_key` is set. With only a
  key, SSH accepts the key and no passwords, so the default password
  `raspberry` can't be used over SSH.
- To change the Wi-Fi network, write `wifi_ssid` and `wifi_psk` again and
  restart. For a network without a password, write `wifi_ssid`, delete
  `/var/lib/pi-zero-tuner/firstboot-done` on the device, and restart.
- Line endings from Windows Notepad (CRLF) are fine.

## Use it

### Buttons

| Key | Action |
|---|---|
| KEY1 | Radio mode |
| KEY2 | Bluetooth mode. Connects the phone used last, if none is connected |
| KEY3 | Stop |
| KEY3, held for 3 seconds | Power off |

| Joystick | Radio mode | Bluetooth mode |
|---|---|---|
| Up / down | Volume (hold to repeat) | Volume (hold to repeat) |
| Left / right | Previous / next station | Previous / next track |
| Press | Pause / resume | Play / pause |

Unplugging the power to turn it off doesn't harm the SD card. The last
station, the pairings and the Wi-Fi settings are kept. In the rare case that
the area keeping them is damaged, they go back to the defaults: write
`wifi_psk` in the config file again, and pair the phone again.

You can also power off by holding KEY3. When the screen goes dark, wait a
few seconds and unplug the power. To turn it on again, plug the power back in. While it
starts up and shuts down, the screen shows the Linux console, so you can see
how far along it is.

### Radio

All channels of [SomaFM](https://somafm.com/), ad-free internet radio from
San Francisco (51 in December 2026). The list is fetched from SomaFM at
start-up, so new and seasonal channels appear by themselves; if it can't be
fetched, the list in `app/radio.py` is used. Streams are 128 kbps MP3, and
a stream that drops is reconnected through the next server. If the network
goes down, it keeps trying, and plays again once the network is back.

When it is powered on, the radio plays the station played last, also when
the power was cut without KEY3.

### Bluetooth

The phone is connected only in Bluetooth mode. Switching to the radio or
Stop pauses the phone and disconnects it, so its sound comes out of the
phone again; KEY2 connects it again. Connecting from the phone while on the
radio or Stop switches to Bluetooth mode.

When it is powered on, the radio plays and no phone is connected. To play
from the phone, press KEY2, which connects the phone used last, or connect
from the phone.

Only audio (A2DP and AVRCP) is accepted; other connection requests are
refused. As with any Bluetooth speaker, anyone nearby can pair and play.

The Zero W shares one antenna between Wi-Fi and Bluetooth, and both would
need the USB audio device, so Bluetooth and the radio never play at the
same time.

### Screen

- Top: play state and time. On the right, the bitrate and sample rate for
  the radio, or the phone's name for Bluetooth. States such as connecting
  and waiting to reconnect show here too.
- Middle: the spectrum analyzer. It follows the sound whatever the volume.
- Lower: the station, or "artist - title", scrolling when long. Right after
  a volume change, the volume.
- Bottom: the volume, the mode (RADIO / BT) and the buttons, which press on
  screen as you press the joystick or KEY3.

The screen stays on, also when stopped. To have it go off after a while
stopped, set `screen_off_after` in the config file; any button turns it on
again.

## Case

![The case, assembled](case/images/assembly.png)

A 3D-printable case for the Pi Zero W and the LCD HAT is in [`case/`](case/).
It is designed in OpenSCAD, and its dimensions are parameters.

- Shaped like audio gear: screen and buttons on the front, cables at the
  back. 70 × 47.6 × 39.5 mm (W × D × H).
- A right-angle 2×20 pin header (Akizuki Denshi PH-2x20RG) on the Pi lets
  the HAT stand up as the front panel, with the Pi lying behind it. The HAT
  faces the same way as when stacked, so the screen and buttons work as
  usual.
- Printed parts: tray, cover, three keys, a joystick cap and eight spacers,
  with no supports. About 2 h 5 min and 35 g of PLA on a Prusa MINI with
  input shaper. Use PETG for hot places such as a car.
- Also needed: 2 mm × 8 mm self-tapping screws (8 pan head, 4 flat head)
  and four stick-on rubber feet.
- Where the HAT ends up on the header is calculated from drawings and
  estimates. After fitting the header and the HAT, measure two values with
  calipers, and print the fit test plate before the case.

Print settings, assembly and adjustments are in
[case/README.md](case/README.md) (in Japanese).

### Stacked case, for a Pi Zero WH

![The stacked case, assembled](case/images/stack_assembly.png)

The case above needs the Pi's header replaced with a right-angle one. A
Pi Zero WH comes with a straight header soldered on, and taking it off is
hard: even with a desoldering iron, it is easy to lift a pad and ruin the
board. For a Pi Zero WH there is a case that keeps the HAT stacked on the
Pi, as it plugs in.

- Lies flat, screen on top, cables at the back. 70 × 35 × 24.0 mm.
- A base and a lid that fits over it like a cap, all the way round. The Pi
  is screwed to the base and the HAT to the lid (eight 2.2 × 5.5 mm
  self-tapping screws). Closing the lid plugs the HAT onto the Pi's header,
  and the header holds the lid shut.
- Printed parts: base, lid, three keys and a joystick cap, with no
  supports. About 57 min and 19 g of PLA on a Prusa MINI with input
  shaper. The keys, the joystick cap and the fit test plate are the same as
  the other case's.

See [case/README.stack.md](case/README.stack.md) (in Japanese).

## Limitations

- Bluetooth codecs are aptX HD, aptX and SBC. The phone chooses: Android
  phones with aptX usually use aptX HD, and iPhones and others without aptX
  use SBC. When the bridge connects, it uses aptX HD or aptX if the phone
  has them. On Android, "Bluetooth audio codec" in the developer options
  shows the codec in use.
  - No AAC: Debian's BlueALSA is built without the fdk-aac library. AAC
    would need BlueALSA built from source.
  - No LDAC, LHDC or aptX Adaptive: there is no decoder for them.
  - aptX HD's 24 bits are reduced to 16, since the USB audio device is
    16-bit/48 kHz.
  - If aptX HD breaks up, the Zero W's Bluetooth (4.1, sharing its antenna
    with Wi-Fi) may not have the bandwidth. Try aptX from the Android
    developer options.
  - Switching codecs while connected can stop the sound for about 20
    seconds. It reconnects, and the track resumes where it was.
- Output is fixed at 48 kHz, to suit the CM108. 44.1 kHz sources are
  resampled.
- Volume changed on the USB device, such as with a headset's remote, isn't
  shown on the screen. The next volume change from the joystick returns to
  the volume on screen.
- The screen font is GNU Unifont, which has no emoji.
- With `alsa_device` other than `default`, the spectrum analyzer doesn't
  move for the radio (the sound still plays).
- The image is set up for Japan: Wi-Fi country JP, Japanese locale and time
  zone.

## Development

### How it works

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
| `app/main.py` | Modes and buttons (GPIO pins in `PINS`) |
| `app/ui.py` | Draws the screen |
| `app/spectrum.py` | Computes the spectrum analyzer |
| `app/lcd.py` | Puts the screen on the LCD through the kernel framebuffer |
| `app/bluetooth.py` | Pairing agent; AVRCP for track info and playback control |
| `app/radio.py` | Station list from SomaFM; controls mpv |
| `alsa/pcm_a2dptap.c` | ALSA plugin that copies the playing sound for the screen and passes it on unchanged |
| `image/stage-tuner/00-install/files/install.sh` | Installs everything. Both the image build and `deploy.sh` run it |
| `image/stage-tuner/00-install/files/pi-zero-tuner-data.sh` | Makes, checks and mounts the data partition |
| `case/` | The case |

- Sound goes straight to ALSA, without PulseAudio or PipeWire, which keeps
  the Zero W light. Onboard audio is disabled, so the USB audio device is
  ALSA card 0.
- The LCD is driven by the kernel's fbtft driver. The Linux console is shown
  on it too (not on HDMI), and the app uses the screen while it runs.
- Services with no use here are masked, for a shorter boot and to keep them
  out of the way of playback. `systemctl list-unit-files --state=masked`
  lists them, and `sudo systemctl unmask <name>` brings one back from the
  next boot.
- From the second boot on, the root file system is read-only (Raspberry Pi
  OS's overlayroot). Writes go to RAM and are gone after a restart. The
  boot partition is mounted read-only, and made writable only to write to
  it. The last station, the pairings, the Wi-Fi settings and the time last
  known are kept on a data partition (label `tunerdata`, 256 MiB), which
  the first boot makes right after the root partition. After a boot, the
  clock runs from that time until it is set over the network.

### Try a change on the device

`deploy.sh` sends your working tree, uncommitted changes included, to a
running device over SSH. It replaces only what changed and restarts the
affected services, so there is no need to rebuild the image. Turn on SSH
first (see [Settings](#settings)).

```sh
./deploy.sh                    # to pi@pi-zero-tuner.local
./deploy.sh pi@192.168.1.20    # to another address
./deploy.sh --keep             # write to the SD card and restart
```

Changes sent with `deploy.sh` last until the next restart. To keep them,
use `./deploy.sh --keep`, which writes them to the SD card and restarts.
Changes to the boot configuration (such as `config-tuner.txt`) go in only
with `--keep`, and take effect after that restart. On a device from an older image,
whose root isn't read-only, both write to the SD card.

Playback stops for a moment when it runs. On Windows, run it in Git Bash.

It asks for `pi`'s password each time. To skip that, run the following once
on the device, then restart. It writes through `overlayroot-chroot` so that
it stays on the read-only root. Anyone who can log in as `pi` then has full
admin rights, so do this only on a device used for development.

```sh
echo 'pi ALL=(ALL) NOPASSWD: ALL' | sudo overlayroot-chroot tee /etc/sudoers.d/tuner-dev
```

To undo it, run `sudo overlayroot-chroot rm /etc/sudoers.d/tuner-dev`.

To try things without the read-only root, open `cmdline.txt` on the boot
partition on a PC, remove `overlayroot=tmpfs ` at its start, and boot. Add
it back to undo.

### Build the image

`deploy.sh` is enough for most changes. Build an image for a release, or
for what only an image can test: the first boot, the data partition and
`01-run.sh`.

Push a `v*` tag, and GitHub Actions (`.github/workflows/build-image.yml`)
builds the image with pi-gen (`master` branch, 32-bit) in Docker and
attaches the `.img.xz` to the release. A tag with a `-`, such as
`v1.1.0-rc.1`, makes a pre-release for testing.

To build locally, follow the steps in the workflow: put `image/config` and
`image/stage-tuner` in a pi-gen clone, copy `app/`, `alsa/` and `systemd/`
into the stage, and run `./build-docker.sh`.

## License

MIT
