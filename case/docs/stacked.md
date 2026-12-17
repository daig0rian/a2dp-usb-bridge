# Stacked case

English | [日本語](stacked.ja.md) · [Case](../README.md)

For a Pi Zero WH, whose header is already on. The HAT stays stacked on the
Pi, and the case lies flat with the screen on top and the cables at the
back. The Pi is screwed into the base and the HAT into the lid. Closing
the lid plugs the HAT onto the Pi, and the header holds the lid shut.

![The stacked case, from the front](../images/stack_assembly.png)

| From the back | Exploded |
|---|---|
| ![The back, with the two micro USB ports](../images/stack_back.png) | ![The parts, taken apart](../images/stack_exploded.png) |

## What you need

- The printed parts below
- 8 pointed self-tapping pan head screws, 2.2 mm × 5.5 mm, the head no
  more than 4.2 mm across and 1.8 mm high
- Optional: 4 stick-on rubber feet

In Akihabara (December 2026):

| Part | Shop | Item | Price |
|---|---|---|---|
| Screws | Akizuki Denshi | Tapping screw 2.2×5.5, code 110223, 50 in a pack | ¥100 incl. tax |
| Rubber feet | Sengoku Densho | Stick-on rubber feet B8-4 (8 mm across, 3.5 mm high, 10 in a pack) | ¥150 incl. tax |

## Print

![All the printed parts](../images/stack_plate.png)

| Part | File | Time | Weight |
|---|---|---|---|
| Base | `stl/stack_base.stl` | 31 min | 11.5 g |
| Lid | `stl/stack_lid.stl` | 20 min | 6.9 g |
| Keys ×3 | `stl/keys.stl` | 4 min | 0.5 g |
| Joystick cap | `stl/joycap.stl` | 2 min | 0.2 g |
| Test: screw holes | `stl/stack_screw_test.stl` | 8 min | 1.6 g |
| Test: fit | `stl/fit_test.stl` | 8 min | 2.5 g |
| Test: joystick cap ×5 | `stl/joycap_test.stl` | 6 min | 1.1 g |

Print the tests first ([Adjusting the fit](adjusting.md)). Settings are in
[Printing](printing.md).

## Put it together

1. Lay the lid top down. Put the 3 keys into their holes, flange inside.
2. Put the HAT into the lid, components down: the screen in the window and
   the joystick in the round hole.
3. Screw the HAT to the 4 posts. Stop when the screw stops, or the hole
   strips.
4. Take out the microSD card. Put the Pi into the base, component side up,
   its micro USB ports toward the holes at the back. The ports stick out
   past the board, so lower the Pi against the front wall first, then
   slide it back into the holes.
5. Screw the Pi to the base.
6. Turn the lid over and put it on the base: seen from the front (the long
   side with the notch), the joystick on the left and the keys on the
   right. Push it straight down until it stops.
7. Push the joystick cap onto the stick through its hole. It holds by
   friction, so it should take a little force.
8. Put the microSD card into the slot on the right side (seen from the
   front).

To open it, put a fingernail into the notch on the front or the left side,
lift the lid a little, then pull it straight up. The HAT comes off the Pi
with the lid.
