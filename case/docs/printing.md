# Printing

English | [日本語](printing.ja.md) · [Case](../README.md)

Made on a Prusa MINI with a 0.4 mm nozzle and sliced in PrusaSlicer 2.7.
The times and weights on each case's page come from these settings with
Prusament PLA.

| Setting | Value |
|---|---|
| Printer | Original Prusa MINI & MINI+ Input Shaper |
| Print settings | 0.20mm SPEED @MINIIS 0.4 |
| Filament | Prusament PLA @MINIIS or Prusament PETG @MINIIS (other brands: their Generic profile) |
| Perimeters | **3**, for strong 2 mm walls |
| Infill | 15% (default) |
| Supports | None |
| Brim | About 3 mm for the keys, the joystick caps and the spacers, which stand on a small area. None for the rest |

- The STLs are already in print orientation. Don't turn them.
- On a MINI without input shaper, use Original Prusa MINI & MINI+ and
  0.20mm QUALITY @MINI. It is slower: the right-angle case takes about
  3.5 h. With input shaper on, the MINI refuses G-code sliced without it.
- If the first layer doesn't stick, clean the sheet (wipe it with IPA, or
  wash a smooth sheet with dish soap), then try a first layer speed of
  10 mm/s and a bed at 65 °C.
- The face printed on the sheet (the front of the right-angle case, the
  top of the stacked case) takes on the sheet's texture.

## PLA or PETG

- **Start with PLA.** It keeps its size and strings less, so it suits the
  test pieces. Indoors, it's fine for the case too.
- **Use PETG somewhere hot**, such as a car or a sunny window. PLA softens
  at about 55–60 °C.
- PETG can stick too hard to a smooth PEI sheet and damage it. Use glue
  stick as a release agent, or a satin or textured sheet.
- PETG holes tend to come out a little small. See
  [Adjusting the fit](adjusting.md).
