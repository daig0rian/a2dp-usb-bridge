#!/bin/bash
# Export the printable STLs and preview images from a2dp_case.scad.
#   ./build.sh            STL + PNG
#   ./build.sh stl        STL only
# Needs OpenSCAD (2021.01 or later); PNG export without a display needs xvfb-run.
set -euo pipefail
cd "$(dirname "$0")"

SCAD=a2dp_case.scad
mkdir -p stl images

# Interference check: the printed parts must not overlap the board models
# or block the way the boards go in, i.e. part="check" must come out empty
# (then OpenSCAD writes no file).
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
openscad -o "$tmp/check.stl" -D 'part="check"' "$SCAD" >"$tmp/check.log" 2>&1 || true
if [ -s "$tmp/check.stl" ] || ! grep -q "top level object is empty" "$tmp/check.log"; then
    cp "$tmp/check.stl" ./check-overlap.stl 2>/dev/null || true
    echo "check: FAILED - parts overlap the boards (see check-overlap.stl)" >&2
    tail -5 "$tmp/check.log" >&2
    exit 1
fi
echo "check: OK (no overlap with the boards or the paths they go in by)"

for p in tray cover keys joycap joycap_test spacers fit_test; do
    echo "== $p"
    openscad -o "stl/$p.stl" -D "part=\"$p\"" "$SCAD"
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
fit cover     cover     "55,0,25"
fit tray      tray      "55,0,25"
fit plate     plate     "45,0,15"
