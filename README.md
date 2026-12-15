# a2dp-usb-bridge

English | [日本語](README.ja.md)

Turns a Raspberry Pi Zero W into a Bluetooth receiver that plays your
phone's music through a USB audio device, such as an amp with a USB input.
A small screen shows the track and a spectrum analyzer, and it can play
internet radio too.

<!-- Photo of the device in use goes here. -->

Write the image to an SD card, put your Wi-Fi details in a text file on it,
and power on. Then choose `a2dp-usb-bridge` in your phone's Bluetooth settings,
and that's it.

## What it does

- **Bluetooth receiver.** Supports aptX HD, aptX and SBC. Shows the track
  on the screen, and the buttons control playback on the phone. At
  power-on, it connects to the phone used last.
- **A '90s music player screen.** Its spectrum analyzer is corrected to move
  with what you hear, not slightly ahead of it.
- **Keeps the music going.** A problem in the screen doesn't stop the sound.
  If Bluetooth drops, it reconnects and the track resumes where it was; a
  radio stream reconnects through another server. A USB audio device
  plugged in later is picked up.
- **One Pi Zero W does it all.** Sound goes straight to ALSA, with no
  PulseAudio or PipeWire in between, and comes before the screen, so it
  rarely breaks up even on a Zero W.
- **Safe by default.** SSH is off. Passwords are removed from the SD card
  once applied, and Bluetooth accepts audio connections only.
- **A case you can print,** with the screen and buttons on the front and the
  cables at the back.
- **Internet radio.** All SomaFM channels (ad-free internet radio, about 50
  stations), switched with the joystick.

## What you need

- Raspberry Pi Zero W
- Waveshare 1.3inch LCD HAT (240×240, a joystick and three keys)
- A USB audio device, such as an amp with a USB input. It was made for one
  with a CM108 (16-bit, 48 kHz).
- A micro USB OTG cable for it. It goes in the Pi's USB port, not PWR IN.
- A microSD card and a micro USB power supply
- Optional: the case (see [Case](#case))

## Set it up

1. Download `*-a2dp-usb-bridge.img.xz` from
   [Releases](https://github.com/daig0rian/a2dp-usb-bridge/releases/latest).
2. Write it to the microSD card with Raspberry Pi Imager or a similar tool.
   Imager's OS customisation is not used; the next step takes its place.
3. On the card's boot partition, open `a2dp-usb-bridge.conf` and fill in
   `wifi_ssid` and `wifi_psk`. Wi-Fi is used for the radio and for SSH.
   To use SSH, also fill in `password` or `ssh_authorized_key`.
4. Put the card in the Pi and power it on. The first boot sets up the Wi-Fi
   and the host name.
5. On your phone, choose `a2dp-usb-bridge` in the Bluetooth settings. No PIN
   is needed.

### Settings

`a2dp-usb-bridge.conf` on the boot partition has these keys:

| Key | Sets |
|---|---|
| `wifi_ssid`, `wifi_psk` | The Wi-Fi network and its password. Applied on the first boot |
| `password` | The password of the login user `pi`. Also turns on SSH with password login |
| `ssh_authorized_key` | An SSH public key for `pi`. Also turns on SSH |
| `hostname` | The host name (default `a2dp-usb-bridge`). Applied on the first boot |
| `bt_name` | The name your phone sees (default `a2dp-usb-bridge`) |
| `volume` | The volume at start-up, 0–100 (default `80`) |
| `alsa_device` | The ALSA device the radio plays to (default `default`) |

- `wifi_psk` and `password` are removed from the file once applied, so they
  don't stay on the SD card as plain text. The Wi-Fi password is kept where
  only root can read it.
- SSH stays off until `password` or `ssh_authorized_key` is set. With only a
  key, SSH accepts the key and no passwords, so the default password
  `raspberry` can't be used over SSH.
- To change the Wi-Fi network, write `wifi_ssid` and `wifi_psk` again and
  restart. For a network without a password, write `wifi_ssid`, delete
  `/var/lib/a2dp-usb-bridge/firstboot-done` on the device, and restart.
- Line endings from Windows Notepad (CRLF) are fine.

## Use it

### Buttons

| Key | Action |
|---|---|
| KEY1 | Bluetooth mode. Connects the phone used last, if none is connected |
| KEY2 | Radio mode |
| KEY3 | Stop |
| KEY3, held for 3 seconds | Power off |

| Joystick | Bluetooth mode | Radio mode |
|---|---|---|
| Up / down | Volume (hold to repeat) | Volume (hold to repeat) |
| Left / right | Previous / next track | Previous / next station |
| Press | Play / pause | Pause / resume |

To power off, hold KEY3. When the screen goes dark, wait a few seconds and
unplug the power. To turn it on again, plug the power back in. While it
starts up and shuts down, the screen shows the Linux console, so you can see
how far along it is.

### Bluetooth

The phone is connected only in Bluetooth mode. Switching to the radio or
Stop pauses the phone and disconnects it, so its sound comes out of the
phone again; KEY1 connects it again. Connecting from the phone while on the
radio or Stop switches to Bluetooth mode.

From the second time on, the bridge connects to the phone used last when it
is powered on. If the phone wasn't nearby, press KEY1 or connect from the
phone.

Only audio (A2DP and AVRCP) is accepted; other connection requests are
refused. As with any Bluetooth speaker, anyone nearby can pair and play.

The Zero W shares one antenna between Wi-Fi and Bluetooth, and both would
need the USB audio device, so Bluetooth and the radio never play at the
same time.

### Radio

All channels of [SomaFM](https://somafm.com/), ad-free internet radio from
San Francisco (51 in December 2026). The list is fetched from SomaFM at
start-up, so new and seasonal channels appear by themselves; if it can't be
fetched, the list in `app/radio.py` is used. Streams are 128 kbps MP3, and
a stream that drops is reconnected through the next server.

The radio starts with the station that was selected when the device was
last powered off with KEY3.

### Screen

- Top: play state and time. On the right, the bitrate and sample rate for
  the radio, or the phone's name for Bluetooth. States such as connecting
  and waiting to reconnect show here too.
- Middle: the spectrum analyzer. It follows the sound whatever the volume.
- Lower: the station, or "artist - title", scrolling when long. Right after
  a volume change, the volume.
- Bottom: the volume, the mode (BT / RADIO) and the buttons, which press on
  screen as you press the joystick or KEY3.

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
  zone. Status messages on the screen are in Japanese.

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
| `image/stage-a2dp/00-install/files/install.sh` | Installs everything. Both the image build and `deploy.sh` run it |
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

### Try a change on the device

`deploy.sh` sends your working tree, uncommitted changes included, to a
running device over SSH. It replaces only what changed and restarts the
affected services, so there is no need to rebuild the image. Turn on SSH
first (see [Settings](#settings)).

```sh
./deploy.sh                    # to pi@a2dp-usb-bridge.local
./deploy.sh pi@192.168.1.20    # to another address
```

Playback stops when it runs. After a change to the boot configuration (such
as `config-a2dp.txt`), restart the device. On Windows, run it in Git Bash.

It asks for `pi`'s password each time. To skip that, run the following once
on the device. Anyone who can log in as `pi` then has full admin rights, so
do this only on a device used for development.

```sh
echo 'pi ALL=(ALL) NOPASSWD: ALL' | sudo tee /etc/sudoers.d/a2dp-dev
```

To undo it, run `sudo rm /etc/sudoers.d/a2dp-dev`.

### Build the image

`deploy.sh` is enough for most changes. Build an image for a release, or
for what only an image can test: the first boot and `01-run.sh`.

Push a `v*` tag, and GitHub Actions (`.github/workflows/build-image.yml`)
builds the image with pi-gen (`master` branch, 32-bit) in Docker and
attaches the `.img.xz` to the release.

To build locally, follow the steps in the workflow: put `image/config` and
`image/stage-a2dp` in a pi-gen clone, copy `app/`, `alsa/` and `systemd/`
into the stage, and run `./build-docker.sh`.

## License

MIT
