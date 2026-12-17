# Adjusting the fit

English | [日本語](adjusting.ja.md) · [Case](../README.md)

The case was measured from one set of boards, and every printer prints a
little differently. Print the test pieces first, and change only what
doesn't fit.

## Test pieces

| File | Check |
|---|---|
| `fit_test.stl` | Hold it on the HAT's face, the notched edge at the socket. Do the window, joystick, keys and mounting holes line up? |
| `screw_test.stl` (right-angle), `stack_screw_test.stl` (stacked) | Pilot holes in 5 sizes. Drive your screws in and pick the one that turns by hand and holds firmly |
| `joycap_test.stl` | Joystick caps with holes in 5 sizes. Use the one that holds on the stick as it is |

The number of notches tells the size. Bold is the default, the size the
case's STLs have.

| Notches | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| `screw_test`: `screw_pilot` | 1.4 | 1.5 | **1.6** | 1.7 | 1.8 |
| `stack_screw_test`: `screw_pilot` | 1.6 | 1.7 | **1.8** | 1.9 | 2.0 |
| `joycap_test`: `joycap_fit` | −0.05 | 0 | **0.05** | 0.10 | 0.15 |

If another size fits better, set it and rebuild the parts with the holes:
the tray and the cover, or the base and the lid, for `screw_pilot`; the
joystick cap for `joycap_fit`.

## What to change

| Problem | Change |
|---|---|
| Right-angle: the tray doesn't close all the way | Measure `hat_reach` and `hat_drop` ([how](right-angle.md#measure-before-printing)) |
| Stacked: the HAT plugs in only a little, or loses contact | Lower `stack_gap` (default 9.0) |
| Screws are too tight, or spin | `screw_pilot`, from the screw test |
| A gap between the screen and the frame, or they touch | Measure `lcd_h` |
| Keys stay pressed, or barely reach the switch | Measure `key_sw_h` |
| Keys are tight in their holes | Raise `clr` to 0.35–0.4 (default 0.3) |
| The joystick cap sits too high or too low | Measure `joy_stem_top` |
| The joystick doesn't click when pressed | Lower `joycap_sock_h` one layer (0.2 mm) at a time |
| The tilted cap hits the hole in the front | On one side: move the hole that way with `joy_hole_off`. All round: widen `joy_hole_d` |
| The tilted cap hits the joystick's body | Measure `joy_body_h` |
| The cap falls off, or won't go on | `joycap_fit`, from the cap test |
| Tray and cover (or base and lid) too tight or loose | Raise or lower `lip_clr` (default 0.25 right-angle, 0.2 stacked) |
| The window or holes are in the wrong place | `win_c`, `joy_hole_off`, `key_x`, `key_ys` |
| A USB plug doesn't fit | Raise `usb_margin` (default 0.6) |
| You want HDMI | `hdmi_opening = true` |
| Other screw lengths | `screw_len` (right-angle: also `hat_spacer`) |

The HAT's heights are in `hat.scad` and apply to both cases. They were
measured with calipers from the top of the HAT's board, at rest:

| Value | Up to | Default |
|---|---|---|
| `lcd_h` | The screen's surface | 1.60 |
| `key_sw_h` | The top of the key switches | 2.67 |
| `joy_stem_top` | The tip of the joystick's stem | 4.94 |
| `joy_body_h` | The top of the joystick's body, not the stem | 1.90 |

If a value doesn't work with the rest, OpenSCAD stops with an error that
says what to change.

## Rebuild the STLs

In OpenSCAD, open `tuner_case.scad` or `stack_case.scad`, change the value,
pick the part with `part`, render (F6) and export the STL. Or from the
command line:

```sh
openscad -o stl/tray.stl -D 'part="tray"' -D 'hat_reach=7.8' tuner_case.scad
```

| Case | Parts |
|---|---|
| Right-angle (`tuner_case.scad`) | `tray`, `cover`, `keys`, `joycap`, `joycap_test`, `spacers`, `screw_test`, `fit_test` |
| Stacked (`stack_case.scad`) | `base`, `lid`, `screw_test` (saved as `stack_*.stl`) |

`./build.sh` rebuilds every STL and image of both cases. It first checks
that no part runs into the boards or blocks the way they go in, and stops
if one does. It needs OpenSCAD 2021.01 or later, and `xvfb-run` for the
images on a machine without a display.

## Where the dimensions come from

- The window, holes and posts: measured from PiSugar's
  [1.3inch LCD cover](https://github.com/PiSugar/pisugar-case-pihat-cap)
  (GPL-3.0), then adjusted on a real HAT. The shapes are drawn anew.
- The HAT's heights, its socket and the gap between the stacked boards:
  measured on a real Waveshare HAT and Pi Zero.
- Where the HAT sits on the right-angle header: calculated from the
  PH-2x20RG drawing, with the HAT's socket height estimated.
- The stacked Pi's header: typical values, estimated.
- The Pi Zero's mounting holes and ports: the official mechanical drawing.
