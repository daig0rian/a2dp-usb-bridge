# Right-angle case

English | [日本語](right-angle.ja.md) · [Case](../README.md)

For a Pi Zero W, which comes without a header. With a right-angle header
soldered on, the HAT stands up as the front panel and the Pi lies behind
it: screen and buttons on the front, cables at the back. The buttons work
the same as with the HAT stacked on the Pi.

![The right-angle case, from the front](../images/assembly.png)

| From the back | Exploded |
|---|---|
| ![The back, with the two micro USB ports](../images/back.png) | ![The parts, taken apart](../images/exploded.png) |

## What you need

- The printed parts below
- A 2×20 male right-angle header: Useconn PH-2x20RG. The case is
  designed around it. A longer one cut down to 20 columns also works
- 8 pointed self-tapping pan head screws, 2.2 mm × 5.5 mm, the head no
  more than 4.2 mm across and 1.8 mm high
- 4 pointed self-tapping countersunk screws, 2 mm × 8 mm, the head about
  3.8 mm across
- 4 stick-on rubber feet, about 8–10 mm across

In Akihabara (December 2026):

| Part | Shop | Item | Price |
|---|---|---|---|
| Right-angle header | Akizuki Denshi | Pin header (male, right-angle) 2×40 (80P), code 100148 | ¥100 incl. tax |
| Pan head screws | Akizuki Denshi | Tapping screw 2.2×5.5, code 110223, 50 in a pack | ¥100 incl. tax |
| Countersunk screws | Sengoku Densho | Iron tapping screw A1, countersunk, 2×8 | ¥30 each incl. tax, in the shop |
| Rubber feet | Sengoku Densho | Stick-on rubber feet B8-4 (8 mm across, 3.5 mm high, 10 in a pack) | ¥150 incl. tax |

## Print

![All the printed parts](../images/plate.png)

| Part | File | Time | Weight |
|---|---|---|---|
| Tray | `stl/tray.stl` | 52 min | 14.3 g |
| Cover | `stl/cover.stl` | 1 h 3 min | 19.8 g |
| Keys ×3 | `stl/keys.stl` | 4 min | 0.5 g |
| Joystick cap | `stl/joycap.stl` | 2 min | 0.2 g |
| Test: screw holes | `stl/screw_test.stl` | 8 min | 1.6 g |
| Test: fit | `stl/fit_test.stl` | 8 min | 2.5 g |
| Test: joystick cap ×5 | `stl/joycap_test.stl` | 6 min | 1.1 g |

Print the tests first ([Adjusting the fit](adjusting.md)). Settings are in
[Printing](printing.md).

## Solder the header

Put the header in from the Pi's component side (the side with the chip),
its plastic flat on the board and its pins pointing out past the board's
edge. Then plug the HAT onto the pins all the way, screen facing away from
the Pi. It stands at a right angle to the Pi.

## Measure before printing

Where the HAT ends up is calculated from the header's drawing, not
measured. With the HAT plugged in, measure these with calipers. If they
differ, set them in `tuner_case.scad` and rebuild the tray and the cover.
If they are off, the tray won't close.

| Value | Measure | Default |
|---|---|---|
| `hat_reach` | From the Pi's edge at the header to the back of the HAT's board | 8.07 mm |
| `hat_drop` | How far the HAT's lower edge is below the top of the Pi's board (negative if above) | 1.20 mm |

## Put it together

1. Lay the cover front down. Put the 3 keys into the front panel, flange
   inside.
2. Screen down, slide the HAT in through the cover's open bottom, the edge
   without the socket first, about 3 mm above the front panel. Once it is
   in, lower it onto the posts. It doesn't go in from the back.
3. Screw the HAT to the posts with 4 pan head screws. Stop when the
   screw stops, or the hole strips.
4. Take out the microSD card. Screw the Pi onto the tray, component side
   up, the same way. Its micro USB ports line up with the holes in the
   back.
5. Slide the tray in from the back, pins lined up with the HAT's socket,
   and push straight in until the back meets the cover.
6. Screw the back on with the 4 countersunk screws.
7. Push the joystick cap onto the stick through the front. It holds by
   friction, so it should take a little force.
8. Put the microSD card into the slot on the right side (seen from the
   front), and stick the
   rubber feet on the bottom.

To open it, take out the 4 screws at the back and pull the tray straight
out. The Pi comes off the HAT with it.
