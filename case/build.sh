#!/bin/bash
# Export the printable STLs and preview images of both cases:
#   tuner_case.scad  the HAT stood up as the front panel (right-angle header)
#   stack_case.scad  the HAT stacked on the Pi (straight header, Pi Zero WH)
#   ./build.sh            STL + PNG
#   ./build.sh stl        STL only
# Needs OpenSCAD (2021.01 or later); PNG export without a display needs xvfb-run.
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p stl images

# Interference check: the printed parts must not overlap the board models
# or block the way the boards go in, i.e. part="check" must come out empty
# (then OpenSCAD writes no file).
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
check() {   # scad
    openscad -o "$tmp/check.stl" -D 'part="check"' "$1" >"$tmp/check.log" 2>&1 || true
    if [ -s "$tmp/check.stl" ] || ! grep -q "top level object is empty" "$tmp/check.log"; then
        cp "$tmp/check.stl" ./check-overlap.stl 2>/dev/null || true
        echo "check $1: FAILED - parts overlap the boards (see check-overlap.stl)" >&2
        tail -5 "$tmp/check.log" >&2
        exit 1
    fi
    echo "check $1: OK (no overlap with the boards or the paths they go in by)"
}
check tuner_case.scad
check stack_case.scad

stl() {   # scad file part
    echo "== $2"
    openscad -o "stl/$2.stl" -D "part=\"$3\"" "$1"
}
for p in tray cover keys joycap joycap_test spacers screw_test fit_test; do
    stl tuner_case.scad "$p" "$p"
done
# the stacked case's own parts (its keys, joystick cap and fit test plate
# are the ones above)
for p in base lid clips pin_test; do
    stl stack_case.scad "stack_$p" "$p"
done

[ "${1:-}" = stl ] && exit 0

run() { if [ -n "${DISPLAY:-}" ]; then "$@"; else xvfb-run -a -s "-screen 0 1600x1200x24" "$@"; fi; }
png() {   # name part camera [extra openscad args]
    run openscad -o "images/$1.png" -D "part=\"$2\"" --camera="$3" "${@:4}" \
        --imgsize=1600,1200 --colorscheme=Tomorrow "$SCAD"
}
# camera: eye x,y,z, centre x,y,z
view() { png "$1" "$2" "$3" --viewall --autocenter --projection=p; }

SCAD=tuner_case.scad
# the front faces +y; x = 0 is on the right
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

SCAD=stack_case.scad
# the screen faces up, the cables go out at y = 0 (the back); x = 0 is on
# the right seen from the front
view stack_assembly assembly "-30,150,120,32,15,12"     # from the front
view stack_back     assembly "110,-110,90,32,15,12"     # from the back
view stack_exploded exploded "-30,160,130,32,15,20"
# cut along y-z, seen from the x = 0 end (front on the left): through the
# keys, and through the clips
png stack_section section "33,15,12,90,0,-90,85" --projection=o
png stack_joint   section "33,15,12,90,0,-90,85" --projection=o -D section_x=3.5
view stack_lid      lid      "-40,-60,90,32,15,5"
view stack_base     base     "-30,150,120,32,15,5"
view stack_plate    plate    "-60,-140,160,60,45,10"
