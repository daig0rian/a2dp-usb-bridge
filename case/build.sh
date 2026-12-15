#!/bin/bash
# Export the printable STLs and preview images from tuner_case.scad.
#   ./build.sh            STL + PNG
#   ./build.sh stl        STL only
# Needs OpenSCAD (2021.01 or later); PNG export without a display needs xvfb-run.
set -euo pipefail
cd "$(dirname "$0")"

SCAD=tuner_case.scad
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

for p in tray cover keys joycap joycap_test spacers screw_test fit_test; do
    echo "== $p"
    openscad -o "stl/$p.stl" -D "part=\"$p\"" "$SCAD"
done

[ "${1:-}" = stl ] && exit 0

run() { if [ -n "${DISPLAY:-}" ]; then "$@"; else xvfb-run -a -s "-screen 0 1600x1200x24" "$@"; fi; }
png() {   # name part camera [extra openscad args]
    run openscad -o "images/$1.png" -D "part=\"$2\"" --camera="$3" "${@:4}" \
        --imgsize=1600,1200 --colorscheme=Tomorrow "$SCAD"
}
# camera: eye x,y,z, centre x,y,z (the front faces +y; x = 0 is on the right)
view() { png "$1" "$2" "$3" --viewall --autocenter --projection=p; }
view assembly  assembly  "-40,170,110,32,22,18"     # from the front
view back      assembly  "120,-110,90,32,22,18"     # from the back
view exploded  exploded  "-40,190,110,32,30,18"
# cut along y-z, seen from the side: through the keys, and through the
# back screws into a column (front on the left)
png section section "-150,21,20,30,21,20" --viewall --projection=o
png joint   section "-150,21,20,30,21,20" --viewall --projection=o -D section_x=-1.9
view cover     cover     "-60,-90,110,32,20,18"
view tray      tray      "-40,130,110,32,22,10"
view plate     plate     "-60,-140,160,60,50,10"
