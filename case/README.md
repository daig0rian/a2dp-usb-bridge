# Case

English | [日本語](README.ja.md)

3D-printed cases for pi-zero-tuner. Pick the one that matches your Pi's
header.

| [Right-angle case](docs/right-angle.md) | [Stacked case](docs/stacked.md) |
|---|---|
| ![The right-angle case, assembled](images/assembly.png) | ![The stacked case, assembled](images/stack_assembly.png) |
| For a **Pi Zero W**, which comes without a header. You solder on a right-angle header | For a **Pi Zero WH**, whose header is already on |
| Screen and buttons on the front, cables at the back, like audio gear | Lies flat, screen on top, cables at the back |
| 70 × 47.6 × 39.5 mm | 70 × 35 × 24 mm |
| About 2 h and 35 g of PLA | About 1 h and 19 g of PLA |

Both print without supports, and were made on a Prusa MINI with PLA and
PETG. A Pi Zero 2 W has the same size and ports, so it should fit too.

## Make one

1. Print the test pieces and check them against your HAT and screws:
   [Adjusting the fit](docs/adjusting.md).
2. Print the case: [Printing](docs/printing.md).
3. Put it together: [right-angle case](docs/right-angle.md) or
   [stacked case](docs/stacked.md).

The STLs in `stl/` are ready to print. Change values and rebuild them only
when something doesn't fit.

## Files

| File | Contents |
|---|---|
| `stl/` | The STLs, already in print orientation. `stack_*` are the stacked case's own; `keys`, `joycap`, `joycap_test` and `fit_test` are for both |
| `tuner_case.scad` | The right-angle case (OpenSCAD) |
| `stack_case.scad` | The stacked case |
| `hat.scad` | What both share: the HAT's dimensions, the front panel, keys and joystick cap |
| `build.sh` | Rebuilds every STL and image |
