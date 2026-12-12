// a2dp-usb-bridge case
// Raspberry Pi Zero W + Waveshare 1.3inch LCD HAT (240x240, joystick, 3 keys)
//
// Two shells, made in two versions (`fasten`):
//   "pins"    no screws: pins on the cover's posts go down through the HAT
//             into the spacers, pins on the spacers go through the Pi into
//             the tray's standoffs, and friction in those sockets holds the
//             case shut (it comes apart easily: for trying things out)
//   "screws"  4x M2.5x22 screws (pan or socket head) go up through the
//             tray, the Pi, a spacer, the HAT and self-tap into the posts
//
//   tray    Pi Zero on standoffs, openings for mini-HDMI, micro-USB
//           (data/OTG for the USB DAC + power) and the microSD card; a
//           tongue on its rim fits a rebate inside the cover
//   cover   LCD window, joystick hole, 3 key holes; the HAT sits inside
//           it, so nothing in it is narrower than the HAT; posts onto
//           the HAT's mounting holes
//   keys    3 plungers (flange inside the cover, press the HAT keys)
//   joycap  cap that presses onto the joystick's 1.83 mm square stem
//   spacers 4 tubes between Pi and HAT (header stack height); in the
//           pins version a pin below and a socket on top
//
// Coordinates: board frame of the Pi Zero, origin at its lower-left
// corner seen from the top (microSD on the left, mini-HDMI/USB on the
// bottom edge, GPIO header on the top edge); z = 0 is the tray's bottom.
//
// HAT feature positions were taken from PiSugar's "1.3inch_lcd_cap"
// (https://github.com/PiSugar/pisugar-case-pihat-cap, GPL-3.0) by
// sectioning its STL; the HAT's heights and the joystick's position across
// the board were measured on a real HAT. See case/README.md.
//
// Select what to render with -D 'part="..."' (and -D 'fasten="..."'):
//   assembly | exploded | section | tray | cover | keys | joycap |
//   joycap_test | spacers | pin_test | fit_test | plate | check
// "plate" = every printable part laid out together (preview image only).
// "check" = intersection of the printed parts with the board models, and
//           of the shells with the paths the boards take going in (HAT up
//           into the cover, Pi down into the tray); it must render empty.

part = "assembly";
fasten = "pins";   // "pins" (no screws) or "screws"
assert(fasten == "pins" || fasten == "screws", "fasten must be \"pins\" or \"screws\"");
screws = fasten == "screws";

/* ---------- print fit ---------- */
clr        = 0.3;   // sliding clearance (key holes)
wall       = 2.0;   // shell wall (~4 perimeters with a 0.4 mm nozzle)
board_gap  = 0.5;   // board edge -> wall inner face
$fn        = 64;

/* ---------- boards: measure these on your own boards ---------- */
pi_t         = 1.4;   // Pi Zero PCB thickness
// Pi PCB top -> HAT PCB bottom, i.e. the spacers' height. With the HAT
// pushed all the way onto the Pi's header this measured 8.9x mm.
stack_gap    = 9.0;
// Measured on a Waveshare 1.3inch LCD HAT with calipers (HAT PCB 1.63):
lcd_h        = 1.60;  // HAT PCB top -> LCD glass top (3.23 with the PCB)
key_sw_h     = 2.67;  // HAT PCB top -> top of the key switches, at rest (4.30)
joy_stem_top = 4.94;  // HAT PCB top -> tip of the joystick's stem, at rest (6.57)

pcb_w = 65; pcb_h = 30; pcb_r = 3;
hat_t = 1.63;                      // HAT PCB
hat_h = 30.2;                      // HAT is 65 x 30.2
holes = [[3.5, 3.5], [61.5, 3.5], [3.5, 26.5], [61.5, 26.5]];
board_hole_d = 2.75;               // mounting holes, Pi and HAT

/* ---------- screws (fasten = "screws") ---------- */
cbore_d    = 5.4;   // screw head recess: pan or socket head, up to 5.2
cbore_h    = 2.6;   //   across and 2.6 tall
screw_len  = 22;    // M2.5 (or 2.6 self-tapping) screw length under the head
screw_engage = 3.5; // shortest thread length wanted in the cover's post
screw_d    = 2.9;   // M2.5 clearance
post_hole_d = 2.2;  // M2.5 self-tapping into PLA/PETG
post_skin  = 0.8;   // plastic left above the screw hole

/* ---------- pins (fasten = "pins") ---------- */
// The case is held shut by friction only, in the sockets the spacers' pins
// go into (tray) and the cover's pins go into (spacers). Small holes print
// a little undersize, so a socket drawn pin_fit over the pin comes out a
// press fit; pin_test prints sockets with pin_test_fits to find yours.
pin_d      = 2.4;   // through the boards' 2.75 mm holes
pin_fit    = 0.15;
pin_test_fits = [0.05, 0.10, 0.15, 0.20, 0.25];   // 1..5 notches
pin_insert = 2.0;   // pin length inside its socket
pin_tip    = 0.4;   // chamfer at the pin's tip and the socket's mouth

/* ---------- tray ---------- */
floor_t    = screws ? 4.0 : 2.0;   // the screw version's floor holds the heads
standoff_d = 5.5;
standoff_h = 4.6;   // clears the header's solder tails under the Pi
seam_below_hat = 1.5;  // tray top (the seam) this far below the HAT PCB
seam_gap   = 0.2;   // nominal gap so the cover clamps the HAT, not the tray
// The seam: the inner part of the tray wall carries on above the seam as a
// tongue and fits a rebate in the cover's wall. The tongue's inner face is
// the wall's, so the boards pass it; the cover is the part that gets the
// thinner wall, outside the HAT.
lip_h      = 2.5;   // tongue height above the seam
lip_t      = 0.85;  // tongue thickness
lip_clr    = 0.25;  // tongue -> rebate clearance
floor_vents = true;

/* ---------- cover (from the PiSugar 1.3" LCD cap) ---------- */
top_above_hat = 5.4;   // cover top surface above the HAT PCB top
plate_t       = 1.6;
post_d        = 4.5;

win_c     = [30.6, 14.65];   // LCD window centre
win       = [25.5, 24.7];    // window at the plate's inner face
win_ch    = 1.0;             // 45 deg chamfer towards the outside
bezel_w   = 1.6;             // frame around the window, down to the LCD
bezel_gap = lcd_h + 0.2;     // bezel bottom above HAT PCB top

// Joystick, measured across the HAT: 20.07 from the header-side edge to the
// unit's lower side, 19.29 from the lower edge to the unit's upper side. So
// the unit is (20.07 + 19.29) - hat_h wide, centred (hat_h - 20.07 + 19.29) / 2
// above the lower edge.
joy_c      = [7.26, (hat_h - 20.07 + 19.29) / 2];
joy_unit   = 20.07 + 19.29 - hat_h;   // square body, ~9.2 mm
joy_hole_d = 8.0;

key_x    = 56.75;
key_ys   = [20.55, 14.70, 8.85];   // header side first
key_hole = [6.4, 4.0];

/* ---------- key plungers / joystick cap ---------- */
key_cap      = [5.8, 3.4];
key_flange   = [8.4, 5.4];
key_flange_t = 0.8;
key_protrude = 1.2;     // above the cover at rest
key_len      = top_above_hat + key_protrude - key_sw_h;   // rests on the switch

joycap_d      = 6.0;
joycap_above  = 1.4;        // cap top above the cover
joy_stem      = 1.83;       // joystick's square stem (measured)
// The cap is held on the stem by friction only. Small holes print a little
// undersize, so a socket drawn 0.05 mm over the stem comes out a press fit.
// joycap_test prints caps with joycap_test_fits to find yours.
joycap_fit    = 0.05;
joycap_test_fits = [-0.05, 0, 0.05, 0.10, 0.15];   // 1..5 notches
joycap_sock_h = 2.0;
joy_body_h    = 1.90;       // HAT PCB top -> top of the joystick body (3.53)

spacer_od = 5.0;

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

/* ---------- derived heights ---------- */
pi_z    = floor_t + standoff_h;      // Pi PCB bottom
pi_top  = pi_z + pi_t;
hat_z   = pi_top + stack_gap;        // HAT PCB bottom
hat_top = hat_z + hat_t;
top_z   = hat_top + top_above_hat;   // cover top surface
under_z = top_z - plate_t;           // cover plate inner face
bezel_z = hat_top + bezel_gap;
seam_z  = hat_z - seam_below_hat;    // tray top
cover_z0 = seam_z + seam_gap;        // cover wall bottom
key_bottom_z = hat_top + key_sw_h;
joycap_z     = hat_top + joy_stem_top - joycap_sock_h;   // cap bottom
joycap_h     = top_z + joycap_above - joycap_z;

assert(key_bottom_z + key_flange_t <= under_z - 0.2,
       "key switches too tall for the cover: raise top_above_hat");
assert(bezel_z <= under_z - 0.4, "LCD too tall for the cover: raise top_above_hat");
// 0.8 mm lets the 6 mm cap tilt about 15 degrees without touching the body.
assert(joycap_z >= hat_top + joy_body_h + 0.8,
       "joystick cap too close to the joystick body: shorten joycap_sock_h");
assert(joycap_h >= joycap_sock_h + 0.8,
       "joystick stem too long for the cover: raise top_above_hat or lower joycap_above");
assert(!hdmi_opening || seam_z - (pi_top + 1.6 + hdmi_open[1] / 2) >= 0.8,
       "tray wall above the mini-HDMI opening too thin: lower seam_below_hat or shrink hdmi_open");

/* ---------- outline ---------- */
in0  = [-board_gap, -board_gap];
in1  = [pcb_w + board_gap, pcb_h + board_gap];
out0 = in0 - [wall, wall];
out1 = in1 + [wall, wall];
r_in  = pcb_r + board_gap;
r_out = r_in + wall;

// The screw goes in from under the tray: its head sits at the top of the
// counterbore and its tip must stay inside the cover's post.
screw_len_min = (hat_top + screw_engage) - cbore_h;
screw_len_max = (top_z - post_skin) - cbore_h;
assert(!screws || (screw_len >= screw_len_min && screw_len <= screw_len_max),
       str("M2.5 x ", screw_len, " does not fit: it must be ", screw_len_min, " to ",
           screw_len_max, " mm long; change cbore_h (or floor_t)"));
assert(pin_d <= board_hole_d - 0.3, "pins too thick for the boards' mounting holes");
echo(str(fasten, " version, outer size: ", out1[0] - out0[0], " x ", out1[1] - out0[1],
         " x ", top_z, " mm"));
echo(str("Pi bottom z=", pi_z, "  HAT top z=", hat_top, "  ",
         screws ? str("screw: M2.5 x ", screw_len, " (fits ", screw_len_min, " to ",
                      screw_len_max, " mm)")
                : str("pins: ", pin_d, " mm in ", pin_d + pin_fit, " mm sockets")));
echo(str("keys: ", key_len, " mm long, ", key_protrude, " mm proud;  joystick cap: ",
         joycap_h, " mm tall, ", joycap_above, " mm proud"));

module rrect(p0, p1, r, z0, z1) {
    translate([0, 0, z0]) linear_extrude(z1 - z0)
        offset(r = r) offset(delta = -r)
            translate(p0) square(p1 - p0);
}

/* ================= port openings ================= */
module y_port(xc, zc, w, h) {
    // through the y-min wall
    translate([xc - w / 2, out0[1] - 1, zc - h / 2])
        cube([w, -out0[1] + 1 + 1.5, h]);
}
module ports() {
    if (hdmi_opening) y_port(hdmi_x, pi_top + 1.6, hdmi_open[0], hdmi_open[1]);
    // USB (OTG, to the DAC) and PWR IN, each just round its receptacle
    for (x = [usb_x, pwr_x])
        y_port(x, pi_top + usb_rcpt[1] / 2,
               usb_rcpt[0] + 2 * usb_margin, usb_rcpt[1] + 2 * usb_margin);
    // microSD, left wall
    translate([out0[0] - 1, sd_y - sd_open[0] / 2, pi_top + 0.9 - sd_open[1] / 2])
        cube([wall + board_gap + 1.2, sd_open[0], sd_open[1]]);
}

/* ================= tray ================= */
module tray() {
    difference() {
        union() {
            difference() {
                rrect(out0, out1, r_out, 0, seam_z);
                rrect(in0, in1, r_in, floor_t, seam_z + 1);
            }
            for (h = holes) translate([h[0], h[1], floor_t - 0.01])
                cylinder(d = standoff_d, h = standoff_h + 0.01);
            // tongue: inner part of the wall, carried on above the seam
            difference() {
                rrect(in0 - [lip_t, lip_t], in1 + [lip_t, lip_t], r_in + lip_t,
                      seam_z - 0.01, seam_z + lip_h);
                rrect(in0, in1, r_in, seam_z - 1, seam_z + lip_h + 1);
            }
        }
        for (h = holes)
            if (screws) {
                translate([h[0], h[1], -1]) cylinder(d = screw_d, h = pi_z + 2);
                translate([h[0], h[1], -0.01]) cylinder(d = cbore_d, h = cbore_h);
            } else
                translate([h[0], h[1], pi_z]) pin_socket();   // the spacers' pins
        ports();
        // scoop in the outer face so a fingernail reaches the card
        translate([out0[0] - 4.2, sd_y, pi_top + 0.9])
            rotate([0, 90, 0]) cylinder(d = 11, h = 5);
        if (floor_vents)
            for (x = [17 : 6 : 47]) translate([x - 1, 8, -1]) cube([2, 14, floor_t + 2]);
    }
}

/* ================= cover ================= */
module window_cut() {
    hull() {
        translate([win_c[0] - win[0] / 2, win_c[1] - win[1] / 2, bezel_z - 1])
            cube([win[0], win[1], top_z - win_ch - bezel_z + 1]);
        translate([win_c[0] - win[0] / 2 - win_ch, win_c[1] - win[1] / 2 - win_ch, top_z - 0.01])
            cube([win[0] + 2 * win_ch, win[1] + 2 * win_ch, 1]);
    }
}

// Inside: the boards' room (never narrower than the HAT, which goes in
// from the open end), plus the rebate for the tray's tongue. Printed
// top-down, the wall only gets thinner at the rebate's step, so nothing
// overhangs.
rebate_t   = lip_t + lip_clr;
rebate_top = seam_z + lip_h + 0.3;        // the tongue never bottoms out
assert(wall - rebate_t >= 0.8, "cover wall below the rebate too thin: thicken wall or thin the tongue");
assert(rebate_top < hat_top, "rebate reaches the screw posts: lower lip_h");

module cover_cavity() {
    rrect(in0, in1, r_in, cover_z0 - 1, under_z);
    rrect(in0 - [rebate_t, rebate_t], in1 + [rebate_t, rebate_t], r_in + rebate_t,
          cover_z0 - 1, rebate_top);
}

module cover() {
    difference() {
        union() {
            difference() {
                rrect(out0, out1, r_out, cover_z0, top_z);
                cover_cavity();
            }
            // posts down onto the HAT; in the pins version with a pin that
            // goes through the HAT into the spacer
            for (h = holes) translate([h[0], h[1], hat_top]) {
                cylinder(d = post_d, h = under_z - hat_top + 0.01);
                if (!screws) pin(hat_t + pin_insert);
            }
            // bezel around the LCD
            translate([win_c[0] - win[0] / 2 - bezel_w, win_c[1] - win[1] / 2 - bezel_w, bezel_z])
                cube([win[0] + 2 * bezel_w, win[1] + 2 * bezel_w, under_z - bezel_z + 0.01]);
        }
        window_cut();
        translate([joy_c[0], joy_c[1], under_z - 1])
            cylinder(d = joy_hole_d, h = plate_t + 2);
        for (y = key_ys)
            translate([key_x - key_hole[0] / 2, y - key_hole[1] / 2, under_z - 1])
                cube([key_hole[0], key_hole[1], plate_t + 2]);
        if (screws) for (h = holes) translate([h[0], h[1], hat_top - 1])
            cylinder(d = post_hole_d, h = top_z - post_skin - hat_top + 1);
    }
}

/* ================= small parts (modelled in place) ================= */
module key_plunger() {
    translate([-key_flange[0] / 2, -key_flange[1] / 2, 0])
        cube([key_flange[0], key_flange[1], key_flange_t]);
    linear_extrude(key_len)
        offset(r = 0.6) offset(delta = -0.6)
            square(key_cap, center = true);
}
module keys() { for (y = key_ys) translate([key_x, y, key_bottom_z]) key_plunger(); }

// notches: that many small notches at the bottom edge (hidden under the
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

// Pins point down from z = 0; sockets go down from z = 0 (their mouth).
module pin(len) translate([0, 0, -len]) {
    cylinder(d1 = pin_d - 2 * pin_tip, d2 = pin_d, h = pin_tip);
    translate([0, 0, pin_tip - 0.01]) cylinder(d = pin_d, h = len - pin_tip + 0.02);
}
module pin_socket(fit = pin_fit) {
    d = pin_d + fit;
    translate([0, 0, -(pin_insert + 0.3)]) cylinder(d = d, h = pin_insert + 0.3 + 0.01);
    translate([0, 0, -pin_tip]) cylinder(d1 = d, d2 = d + 2 * pin_tip, h = pin_tip + 0.01);
}

// Modelled standing on the Pi. Pins version: its pin goes down through the
// Pi into the tray's standoff, and the cover's pin comes down into its top.
module spacer() {
    difference() {
        union() {
            cylinder(d = spacer_od, h = stack_gap);
            if (!screws) pin(pi_t + pin_insert);
        }
        if (screws) translate([0, 0, -1]) cylinder(d = screw_d, h = stack_gap + 2);
        else translate([0, 0, stack_gap]) pin_socket();
    }
}

// A bar of sockets drawn with pin_test_fits (1..5 notches on the front
// edge). Push a spacer's pin into each and set pin_fit to the one that
// holds firmly but still goes in by hand.
module pin_test() {
    n = len(pin_test_fits);
    pitch = 8;
    h = pin_insert + 0.3 + 1.0;
    difference() {
        rrect([-4, -3.25], [(n - 1) * pitch + 4, 3.25], 1.5, 0, h);
        for (i = [0 : n - 1]) {
            translate([i * pitch, 0, h]) pin_socket(pin_test_fits[i]);
            for (j = [0 : i])
                translate([i * pitch + (j - i / 2) * 1.2 - 0.35, -3.26, h - 0.8])
                    cube([0.7, 0.5, 1]);
        }
    }
}

/* ================= fit test ================= */
// Just the cover plate (1.2 mm): lay it on the HAT, with the keys and the
// joystick cap in place, to check the window, joystick, key and screw
// positions before printing the full cover. ~10 minutes to print.
module fit_test() {
    t = 1.2;
    difference() {
        rrect(out0, out1, r_out, 0, t);
        translate([win_c[0] - win[0] / 2, win_c[1] - win[1] / 2, -1]) cube([win[0], win[1], t + 2]);
        translate([joy_c[0], joy_c[1], -1]) cylinder(d = joy_hole_d, h = t + 2);
        for (y = key_ys)
            translate([key_x - key_hole[0] / 2, y - key_hole[1] / 2, -1])
                cube([key_hole[0], key_hole[1], t + 2]);
        for (h = holes) translate([h[0], h[1], -1]) cylinder(d = 2.7, h = t + 2);
    }
}

/* ================= reference models (preview / interference check) ======= */
// Rough envelopes, not exact parts. For the "check" part they shrink by
// `chk` on every side so that parts that only touch (standoff/Pi, post/HAT,
// key/switch...) do not count: the check must then come out empty.
chk = part == "check" ? 0.05 : 0;
module ref_box(p, s) translate(p + [chk, chk, chk]) cube(s - 2 * [chk, chk, chk]);
module ref_pcb(h, z0, z1) difference() {
    rrect([chk, chk], [pcb_w - chk, h - chk], pcb_r, z0 + chk, z1 - chk);
    for (p = holes) translate([p[0], p[1], z0 - 1])
        cylinder(d = board_hole_d + 2 * chk, h = z1 - z0 + 2);
}

module pi_zero() {
    color("green") ref_pcb(pcb_h, pi_z, pi_top);
    color("silver") {
        ref_box([hdmi_x - 5.6, -0.5, pi_top], [11.2, 7.5, 3.2]);            // mini-HDMI
        for (x = [usb_x, pwr_x])                                             // micro-USB
            ref_box([x - usb_rcpt[0] / 2, -1.0, pi_top], [usb_rcpt[0], 5.5, usb_rcpt[1]]);
        ref_box([0.5, sd_y - 6, pi_top], [12, 12, 1.4]);                     // SD socket
    }
    color("black") ref_box([-2.4, sd_y - 5.5, pi_top + 0.4], [15, 11, 1.0]); // card
    color("dimgray") {
        ref_box([7.1, 23.96, pi_z - 2.5], [50.8, 5.08, 2.5]);    // solder tails
        ref_box([7.1, 23.96, pi_top], [50.8, 5.08, stack_gap]);  // header stack
    }
}
module lcd_hat() {
    color("royalblue") ref_pcb(hat_h, hat_z, hat_top);
    color("black") ref_box([win_c[0] - 13.5, win_c[1] - 14, hat_top], [27, 28, lcd_h]); // LCD
    color("white") for (y = key_ys) ref_box([key_x - 3, y - 1.75, hat_top], [6, 3.5, key_sw_h]);
    color("gray") {
        ref_box([joy_c[0] - joy_unit / 2, joy_c[1] - joy_unit / 2, hat_top], // joystick
                [joy_unit, joy_unit, joy_body_h]);
        ref_box([joy_c[0] - joy_stem / 2, joy_c[1] - joy_stem / 2, hat_top],
                [joy_stem, joy_stem, joycap_z + joycap_sock_h - hat_top]); // its stem
    }
    color("dimgray") ref_box([7.1, 23.96, hat_top], [50.8, 5.08, 1.5]);  // solder tails
}
module boards() { pi_zero(); lcd_hat(); }

tray_col  = "#4b5563";
cover_col = "#e5e7eb";
part_col  = "#f59e0b";

module assembly(explode = 0, cover_alpha = 0.55) {
    color(tray_col) render() tray();
    pi_zero();
    for (h = holes) translate([h[0], h[1], pi_top]) color(part_col) spacer();
    lcd_hat();
    translate([0, 0, explode]) {
        color(part_col) keys();
        color(part_col) translate([joy_c[0], joy_c[1], joycap_z]) render() joycap();
        color(cover_col, cover_alpha) render() cover();
    }
}

// Cut along the KEY2 / joystick / LCD-centre line (or at section_y, e.g.
// through the lower mounting holes), keeping the y-min half.
section_y = key_ys[1];
module section() {
    module half() intersection() {
        children();
        translate([-50, -50, -1]) cube([200, 50 + section_y, 100]);
    }
    color(tray_col)    render() half() tray();
    color("#9ca3af")   render() half() cover();
    color(part_col)    render() half() small_parts();
    color("green")     render() half() pi_zero();
    color("royalblue") render() half() lcd_hat();
}

/* ================= print layouts ================= */
// color()/render() only affect previews; STL export ignores them.
module tray_print()    { color(tray_col) render() tray(); }                     // floor down
module cover_print()   { color(cover_col) render()
                             translate([0, 0, top_z]) mirror([0, 0, 1]) cover(); } // top down
module keys_print()    { color(part_col) for (i = [0 : 2]) translate([i * 10, 0, 0]) key_plunger(); } // flange down
module joycap_print(fit = joycap_fit, notches = 0) { color(part_col) render()
    translate([0, 0, joycap_h]) mirror([0, 0, 1]) joycap(fit, notches); }   // top down
module joycap_test_print()
    for (i = [0 : len(joycap_test_fits) - 1])
        translate([i * 10, 0, 0]) joycap_print(joycap_test_fits[i], i + 1);
module spacers_print() { color(part_col) render() for (i = [0 : 3]) translate([i * 8, 0, 0])
    if (screws) spacer();
    else translate([0, 0, stack_gap]) mirror([0, 0, 1]) spacer(); }   // socket down, pin up

module plate() {
    tray_print();
    translate([0, 40, 0]) cover_print();
    translate([85, 5, 0]) keys_print();
    translate([85, 20, 0]) joycap_print();
    translate([85, 32, 0]) spacers_print();
}

if (part == "assembly")      assembly();
else if (part == "exploded") assembly(explode = 22, cover_alpha = 1);
else if (part == "section")  section();
else if (part == "tray")     tray_print();
else if (part == "cover")    cover_print();
else if (part == "keys")     keys_print();
else if (part == "joycap")   joycap_print();
else if (part == "joycap_test") joycap_test_print();
else if (part == "spacers")  spacers_print();
else if (part == "pin_test") color(part_col) pin_test();
else if (part == "fit_test") fit_test();
else if (part == "plate")    plate();
else if (part == "check")    {
                                 // shells against everything inside them
                                 intersection() {
                                     union() { tray(); cover(); }
                                     union() { boards(); small_parts(); }
                                 }
                                 // loose parts against the boards
                                 intersection() { small_parts(); boards(); }
                                 // the HAT goes into the cover from its open end
                                 intersection() { cover(); ref_pcb(hat_h, cover_z0 - 5, hat_top); }
                                 // the Pi goes into the tray from the top
                                 intersection() { tray(); ref_pcb(pcb_h, pi_z, seam_z + lip_h + 5); }
                                 // a micro-USB plug goes straight in through the wall
                                 intersection() {
                                     tray();
                                     for (x = [usb_x, pwr_x])
                                         ref_box([x - usb_rcpt[0] / 2, out0[1] - 5, pi_top],
                                                 [usb_rcpt[0], 5 - out0[1], usb_rcpt[1]]);
                                 }
                             }

module small_parts() {
    keys();
    translate([joy_c[0], joy_c[1], joycap_z]) joycap();
    for (h = holes) translate([h[0], h[1], pi_top]) spacer();
}
