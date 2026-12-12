#!/bin/bash
# Export the printable STLs and preview images from a2dp_case.scad.
#   ./build.sh            STL + PNG
#   ./build.sh stl        STL only
# Needs OpenSCAD (2021.01 or later); PNG export without a display needs xvfb-run.
set -euo pipefail
cd "$(dirname "$0")"

SCAD=a2dp_case.scad
mkdir -p stl images

# Interference check, for both versions: the printed parts must not overlap
# the board models or block the way the boards go in, i.e. part="check"
# must come out empty (then OpenSCAD writes no file).
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
for f in pins screws; do
    openscad -o "$tmp/check.stl" -D 'part="check"' -D "fasten=\"$f\"" "$SCAD" \
        >"$tmp/check.log" 2>&1 || true
    if [ -s "$tmp/check.stl" ] || ! grep -q "top level object is empty" "$tmp/check.log"; then
        cp "$tmp/check.stl" ./check-overlap.stl 2>/dev/null || true
        echo "check ($f): FAILED - parts overlap the boards (see check-overlap.stl)" >&2
        tail -5 "$tmp/check.log" >&2
        exit 1
    fi
    echo "check ($f): OK (no overlap with the boards or the paths they go in by)"
done

# parts both versions share
for p in keys joycap joycap_test fit_test pin_test; do
    echo "== $p"
    openscad -o "stl/$p.stl" -D "part=\"$p\"" "$SCAD"
done
# parts that differ: stl/tray_pins.stl, stl/tray_screws.stl, ...
for f in pins screws; do
    for p in tray cover spacers; do
        echo "== ${p}_$f"
        openscad -o "stl/${p}_$f.stl" -D "part=\"$p\"" -D "fasten=\"$f\"" "$SCAD"
    done
done

[ "${1:-}" = stl ] && exit 0

run() { if [ -n "${DISPLAY:-}" ]; then "$@"; else xvfb-run -a -s "-screen 0 1600x1200x24" "$@"; fi; }
png() {   # name part camera [extra openscad args]
    run openscad -o "images/$1.png" -D "part=\"$2\"" --camera="$3" "${@:4}" \
        --imgsize=1600,1200 --colorscheme=Tomorrow "$SCAD"
}
fit() { png "$1" "$2" "0,0,0,$3,0" --viewall --autocenter --projection=p; }   # rot_x,rot_y,rot_z
fit assembly  assembly  "62,0,32"
fit exploded  exploded  "68,0,32"
png section   section   "32.5,15,15,90,0,180,150" --projection=o   # cut at KEY2, from inside
# through a mounting hole: the pins / the screw's way (left half)
for f in pins screws; do
    png "joint_$f" section "18,3.5,13,90,0,180,100" --projection=o \
        -D "fasten=\"$f\"" -D section_y=3.5
done
fit cover     cover     "55,0,25"
fit tray      tray      "55,0,25"
fit plate     plate     "45,0,15"
