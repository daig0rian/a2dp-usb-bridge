// pi-zero-tuner case: what both cases share
//   tuner_case.scad  the HAT stood up as the front panel (right-angle header)
//   stack_case.scad  the HAT stacked on the Pi (straight header, as on a Pi Zero WH)
// Include it (include <hat.scad>) after setting `part`.
//
// The boards and the HAT's features, the front panel's features (LCD window,
// joystick hole, key holes, bezel, posts), the keys, the joystick cap, the
// fit test plate and the reference models of the boards.
//
// The HAT is drawn in its own frame (x, v, w): the HAT's drawing as if it
// sat flat on the Pi, the Pi's microSD end at x = 0, its header along
// v = 26.5 and its components on top (w > 0, w = 0 its PCB's back face).
// Each case places it with its own on_hat().
//
// HAT feature positions were taken from PiSugar's "1.3inch_lcd_cap"
// (https://github.com/PiSugar/pisugar-case-pihat-cap, GPL-3.0) by
// sectioning its STL; the HAT's heights were measured on a real HAT. See
// case/docs/adjusting.md.

/* ---------- print fit ---------- */
clr        = 0.3;   // sliding clearance (key holes)
wall       = 2.0;   // shell wall (~4 perimeters with a 0.4 mm nozzle)
board_gap  = 0.5;   // board edge -> wall inner face
layer_h    = 0.2;   // print layer height (0.20mm QUALITY)
$fn        = 64;

/* ---------- boards: measure these on your own boards ---------- */
pi_t         = 1.4;   // Pi Zero PCB thickness
// Measured on a Waveshare 1.3inch LCD HAT with calipers (HAT PCB 1.63):
lcd_h        = 1.60;  // HAT PCB top -> LCD glass top (3.23 with the PCB)
key_sw_h     = 2.67;  // HAT PCB top -> top of the key switches, at rest (4.30)
joy_stem_top = 4.94;  // HAT PCB top -> tip of the joystick's stem, at rest (6.57)

pcb_w = 65; pcb_h = 30; pcb_r = 3;
hat_t = 1.63;                      // HAT PCB
hat_h = 30.2;                      // HAT is 65 x 30.2
holes = [[3.5, 3.5], [61.5, 3.5], [3.5, 26.5], [61.5, 26.5]];
board_hole_d = 2.75;               // mounting holes, Pi and HAT

/* ---------- front panel (from the PiSugar 1.3" LCD cap) ---------- */
top_above_hat = 5.4;   // front panel outer face above the HAT PCB top
plate_t       = 1.6;   // front panel
post_d        = 4.5;
// Fillets round the roots of the posts and the standoffs, so the layers
// there do not split off when the screws go in.
boss_fillet   = 1.5;

// The HAT's features. The cap's drawing (and the first version of the
// case) had them turned 180 degrees round against the header; these are
// turned back, so the keys are at the Pi's microSD end, as on the real
// boards.
win_c     = [65 - 30.9, 30 - 14.65];   // LCD window centre (x set on a real HAT)
win       = [25.5, 24.7];    // window at the plate's inner face
win_ch    = 1.0;             // 45 deg chamfer towards the outside
bezel_w   = 1.6;             // frame around the window, down to the LCD
lcd_clr   = 0.2 + layer_h;   // LCD glass -> bezel, one layer more than 0.2
bezel_gap = lcd_h + lcd_clr; // bezel above HAT PCB top

// Joystick, measured across the HAT: 20.07 from one long edge to the
// unit's near side, 19.29 from the other long edge to the unit's far
// side. So the unit is (20.07 + 19.29) - hat_h wide, centred
// (hat_h - 20.07 + 19.29) / 2 from that other edge, which is the header
// side (turned like the rest, see above).
joy_c      = [65 - 7.26, 30 - (hat_h - 20.07 + 19.29) / 2];
joy_unit   = 20.07 + 19.29 - hat_h;   // square body, ~9.2 mm

key_x    = 65 - 56.75;
key_ys   = [30 - 20.55, 30 - 14.70, 30 - 8.85];   // KEY1 first
key_hole = [6.4, 4.0];

/* ---------- key plungers / joystick cap ---------- */
key_cap      = [5.8, 3.4];
key_flange   = [8.4, 5.4];
key_flange_t = 0.8;
key_protrude = 1.2;     // proud of the front panel at rest
key_len      = top_above_hat + key_protrude - key_sw_h;   // rests on the switch

joycap_d      = 8.0;
joycap_above  = 1.4;        // cap top proud of the front panel (to the nearest layer)
joy_stem      = 1.83;       // joystick's square stem (measured)
joy_stem_len  = 1.8;        // the square part's length, down from its tip (measured)
joy_travel    = 0.1;        // how far the stem goes down in a click (measured)
// The cap is held on the stem by friction only. Small holes print a little
// undersize, so a socket drawn 0.05 mm over the stem comes out a press fit.
// joycap_test prints caps with joycap_test_fits to find yours.
joycap_fit    = 0.05;
joycap_test_fits = [-0.05, 0, 0.05, 0.10, 0.15];   // 1..5 notches
// Whole layers, or the slicer rounds the depth. Deeper than the stem's square
// part less the click, the cap lands on the joystick and it no longer clicks.
joycap_sock_h = 7 * layer_h;
joy_body_h    = 1.90;       // HAT PCB top -> top of the joystick body (3.53)
// The cap's hole in the panel: a cone, wider at the front, as the cap moves
// further there when the stick is tilted. Its diameter at the panel's inner
// and outer face, and its centre's offset from joy_c (x, v): to the left and
// up, seen from the front of the standing case, where the stick sits on a
// real HAT. That varies from board to board.
joy_hole_d    = [joycap_d + 2.0, joycap_d + 3.6];
joy_hole_off  = [0.3, -0.3];

/* ---------- Pi Zero connectors (board frame, official drawing) ---------- */
hdmi_x = 12.4;  hdmi_open = [15.0, 9.0];   // mini-HDMI plug overmould
usb_x  = 41.4;  pwr_x = 54.0;              // micro-USB "USB" (OTG) / "PWR IN"
usb_rcpt = [8.0, 2.7];   // micro-USB receptacle: width, height above the PCB
// Each micro-USB port gets an opening only this much bigger than the
// receptacle all round: the 2 mm wall is thin enough for the plug to seat
// with its overmould against the outside of the wall.
usb_margin = 0.6;
sd_y   = 16.9;  sd_open = [14.0, 4.0];
hdmi_opening = false;  // true opens the mini-HDMI port
hdr_x  = [7.1, 57.9];  // 2x20 header, along x
hdr_y0 = 23.96;        // its inner row's edge on the Pi

/* ---------- derived: heights in the HAT frame (w, from the PCB's back face) ---------- */
hat_top  = hat_t;
top_w    = hat_top + top_above_hat;   // front panel outer face
under_w  = top_w - plate_t;           // front panel inner face
bezel_w0 = hat_top + bezel_gap;
key_bottom_w = hat_top + key_sw_h;
joycap_w = hat_top + joy_stem_top - joycap_sock_h;   // cap bottom
// the solid part, over the stem's tip: printed first, so whole layers too
joycap_top_t = layer_h * round((top_above_hat + joycap_above - joy_stem_top) / layer_h);
joycap_h = joycap_sock_h + joycap_top_t;

assert(key_bottom_w + key_flange_t <= under_w - 0.2,
       "key switches too tall for the cover: raise top_above_hat");
assert(bezel_w0 <= under_w - 0.4, "LCD too tall for the cover: raise top_above_hat");
assert(joycap_sock_h <= joy_stem_len - joy_travel - 0.1,
       "joystick cap would land on the joystick before it clicks: shorten joycap_sock_h");
// room for the cap to tilt 15 degrees without touching the body
assert(joycap_w >= hat_top + joy_body_h + joycap_d / 2 * sin(15),
       "joystick cap too close to the joystick body: shorten joycap_sock_h");
assert(joycap_top_t >= 0.8,
       "joystick stem too long for the cover: raise top_above_hat or lower joycap_above");

// a rounded rectangle in x-y, from z0 to z1
module rrect(p0, p1, r, z0, z1) {
    translate([0, 0, z0]) linear_extrude(z1 - z0)
        offset(r = r) offset(delta = -r)
            translate(p0) square(p1 - p0);
}

/* ================= front panel (HAT frame) ================= */
module window_cut() {
    hull() {
        translate([win_c[0] - win[0] / 2, win_c[1] - win[1] / 2, bezel_w0 - 1])
            cube([win[0], win[1], top_w - win_ch - bezel_w0 + 1]);
        translate([win_c[0] - win[0] / 2 - win_ch, win_c[1] - win[1] / 2 - win_ch, top_w - 0.01])
            cube([win[0] + 2 * win_ch, win[1] + 2 * win_ch, 1]);
    }
}

// the joystick's hole, through a panel from w0 to w0 + t
module joy_hole(w0, t)
    translate([joy_c[0] + joy_hole_off[0], joy_c[1] + joy_hole_off[1], w0]) {
        translate([0, 0, -1]) cylinder(d = joy_hole_d[0], h = 1.01);
        cylinder(d1 = joy_hole_d[0], d2 = joy_hole_d[1], h = t);
        translate([0, 0, t - 0.01]) cylinder(d = joy_hole_d[1], h = 1);
    }

// what the front panel carries inside: posts down onto the HAT's mounting
// holes and the bezel round the LCD
module panel_inside() {
    for (h = holes) translate([h[0], h[1], hat_top])
        cylinder(d = post_d, h = under_w - hat_top + 0.01);
    translate([win_c[0] - win[0] / 2 - bezel_w, win_c[1] - win[1] / 2 - bezel_w, bezel_w0])
        cube([win[0] + 2 * bezel_w, win[1] + 2 * bezel_w, under_w - bezel_w0 + 0.01]);
}
// fillets round the posts' roots, at the panel's inner face, cut back
// round the keys' flanges
module post_fillets() difference() {
    for (h = holes) translate([h[0], h[1], under_w + 0.01])
        mirror([0, 0, 1]) root_fillet(post_d, boss_fillet);
    for (y = key_ys)
        translate([key_x - key_flange[0] / 2 - clr, y - key_flange[1] / 2 - clr, hat_top])
            cube([key_flange[0] + 2 * clr, key_flange[1] + 2 * clr, under_w]);
}
// a fillet of radius r round the root of a boss of diameter d standing up
// from z = 0
module root_fillet(d, r) rotate_extrude() difference() {
    translate([d / 2 - 0.01, -0.01]) square([r + 0.01, r + 0.01]);
    translate([d / 2 + r, r]) circle(r = r);
}

// and the openings through it: LCD window, joystick, keys
module panel_cuts() {
    window_cut();
    joy_hole(under_w, plate_t);
    for (y = key_ys)
        translate([key_x - key_hole[0] / 2, y - key_hole[1] / 2, under_w - 1])
            cube([key_hole[0], key_hole[1], plate_t + 2]);
}

/* ================= small parts (modelled in place, HAT frame) ================= */
module key_plunger() {
    translate([-key_flange[0] / 2, -key_flange[1] / 2, 0])
        cube([key_flange[0], key_flange[1], key_flange_t]);
    linear_extrude(key_len)
        offset(r = 0.6) offset(delta = -0.6)
            square(key_cap, center = true);
}
module keys() { for (y = key_ys) translate([key_x, y, key_bottom_w]) key_plunger(); }

// notches: that many small notches at the bottom edge (hidden inside the
// cover), to tell the joycap_test caps apart.
module joycap(fit = joycap_fit, notches = 0) {
    sock = joy_stem + fit;
    difference() {
        hull() {
            cylinder(d = joycap_d, h = joycap_h - 0.3);
            cylinder(d = joycap_d - 0.6, h = joycap_h);
        }
        translate([-sock / 2, -sock / 2, -0.01])
            cube([sock, sock, joycap_sock_h + 0.01]);
        // entry chamfer
        translate([0, 0, -0.01]) rotate([0, 0, 45])
            cylinder(d1 = (sock + 0.8) * sqrt(2), d2 = sock * sqrt(2),
                     h = 0.4, $fn = 4);
        for (i = [0 : 1 : notches - 1])
            rotate([0, 0, 90 + (i - (notches - 1) / 2) * 30])
                translate([joycap_d / 2 - 0.5, -0.35, -0.01]) cube([1, 0.7, 0.8]);
    }
}
module joycap_in_place() translate([joy_c[0], joy_c[1], joycap_w]) joycap();
module small_parts_hat() { keys(); joycap_in_place(); }

/* ================= fit test ================= */
// Just the front panel (1.2 mm), drawn as seen from the front: hold it
// against the HAT, with the keys and the joystick cap in place, to check
// the window, joystick, key and post positions before printing the cover.
// The HAT's header goes along the notched edge. ~15 minutes to print.
module fit_test() {
    t = 1.2;
    difference() {
        rrect([-2.5, -2.5], [pcb_w + 2.5, hat_h + 2.5], 3, 0, t);
        translate([win_c[0] - win[0] / 2, win_c[1] - win[1] / 2, -1]) cube([win[0], win[1], t + 2]);
        joy_hole(0, t);
        for (y = key_ys)
            translate([key_x - key_hole[0] / 2, y - key_hole[1] / 2, -1])
                cube([key_hole[0], key_hole[1], t + 2]);
        for (h = holes) translate([h[0], h[1], -1]) cylinder(d = 2.7, h = t + 2);
        // a notch on the header's edge
        translate([pcb_w / 2 - 3, hat_h + 1.2, -1]) cube([6, 2, t + 2]);
    }
}

/* ================= reference models (preview / interference check) ======= */
// Rough envelopes, not exact parts. For the "check" part they shrink by
// `chk` on every side so that parts that only touch (standoff/Pi, post/HAT,
// key/switch...) do not count: the check must then come out empty.
// $sw sweeps them (in their own frame) along the way they go in, for the
// check; $card = false leaves the microSD card out (it goes in last).
chk = part == "check" ? 0.05 : 0;
$sw = [0, 0, 0];
$card = true;
module ref_box(p, s) hull() for (t = [[0, 0, 0], $sw])
    translate(p + [chk, chk, chk] + t) cube(s - 2 * [chk, chk, chk]);
module ref_pcb(h, z0, z1) {
    module outline() offset(r = pcb_r) offset(delta = -pcb_r)
        translate([chk, chk]) square([pcb_w - 2 * chk, h - 2 * chk]);
    if ($sw[0] == 0 && $sw[1] == 0) {
        // along its holes (or not moving): keep them
        za = min(z0, z0 + $sw[2]) + chk;  zb = max(z1, z1 + $sw[2]) - chk;
        translate([0, 0, za]) linear_extrude(zb - za) difference() {
            outline();
            for (p = holes) translate(p) circle(d = board_hole_d + 2 * chk);
        }
    } else hull() for (t = [[0, 0, 0], $sw])
        translate(t + [0, 0, z0 + chk]) linear_extrude(z1 - z0 - 2 * chk) outline();
}

// The Pi Zero, PCB bottom at z = pi_z, without its GPIO header (each case
// has its own). pi_z and pi_top come from the case.
module pi_board() {
    color("green") ref_pcb(pcb_h, pi_z, pi_top);
    color("silver") {
        ref_box([hdmi_x - 5.6, -0.5, pi_top], [11.2, 7.5, 3.2]);            // mini-HDMI
        for (x = [usb_x, pwr_x])                                             // micro-USB
            ref_box([x - usb_rcpt[0] / 2, -1.0, pi_top], [usb_rcpt[0], 5.5, usb_rcpt[1]]);
        ref_box([0.5, sd_y - 6, pi_top], [12, 12, 1.4]);                     // SD socket
    }
    if ($card) color("black") ref_box([-2.4, sd_y - 5.5, pi_top + 0.4], [15, 11, 1.0]); // card
}
module lcd_hat() {   // HAT frame
    color("royalblue") ref_pcb(hat_h, 0, hat_t);
    color("black") ref_box([win_c[0] - 13.5, win_c[1] - 14, hat_top], [27, 28, lcd_h]); // LCD
    color("white") for (y = key_ys) ref_box([key_x - 3, y - 1.75, hat_top], [6, 3.5, key_sw_h]);
    color("gray") {
        ref_box([joy_c[0] - joy_unit / 2, joy_c[1] - joy_unit / 2, hat_top], // joystick
                [joy_unit, joy_unit, joy_body_h]);
        ref_box([joy_c[0] - joy_stem / 2, joy_c[1] - joy_stem / 2, hat_top],
                [joy_stem, joy_stem, joy_stem_top]); // its stem
    }
    color("dimgray") ref_box([hdr_x[0], hdr_y0, hat_top], [hdr_x[1] - hdr_x[0], 5.08, 1.5]);  // socket's solder tails
}

tray_col  = "#4b5563";
cover_col = "#e5e7eb";
part_col  = "#f59e0b";

/* ================= print layouts of the small parts ================= */
// color()/render() only affect previews; STL export ignores them.
module keys_print()    { color(part_col) for (i = [0 : 2]) translate([i * 10, 0, 0]) key_plunger(); } // flange down
module joycap_print(fit = joycap_fit, notches = 0) { color(part_col) render()
    translate([0, 0, joycap_h]) mirror([0, 0, 1]) joycap(fit, notches); }   // top down
module joycap_test_print()
    for (i = [0 : len(joycap_test_fits) - 1])
        translate([i * (joycap_d + 4), 0, 0]) joycap_print(joycap_test_fits[i], i + 1);
