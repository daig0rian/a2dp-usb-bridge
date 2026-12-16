// pi-zero-tuner case, stacked version
// Raspberry Pi Zero W + Waveshare 1.3inch LCD HAT (240x240, joystick, 3 keys)
//
// For a Pi Zero with the usual straight 2x20 header (a Pi Zero WH, or one
// you soldered a header to): the HAT stays stacked on the Pi, as it plugs
// in, and the case lies flat with the screen on top. No screws.
//
//   base    floor and walls: standoffs the Pi is clipped to, openings for
//           the micro-USB ports (and mini-HDMI if wanted) and the microSD
//           card, floor vents; tongues along its rim. Printed floor down
//   lid     the front panel (LCD window, joystick hole, 3 key holes) and
//           the top of the walls; the HAT is clipped to its 4 posts.
//           Printed front panel down
//   clips   8 pins with a head: through a board's mounting hole into a
//           socket in a post (lid, HAT) or a standoff (base, Pi), held by
//           friction. The head holds the board
//   keys    3 plungers (flange inside the front panel, press the HAT keys)
//   joycap  cap that presses onto the joystick's 1.83 mm square stem
//
// Closing the lid plugs the HAT, clipped to it, onto the Pi's header, and
// the header holds the lid shut. Opening it pulls the HAT off again. Before
// the header's pins reach the HAT's socket, the base's tongues are already
// in the slots inside the lid's walls, which line the boards up.
//
// Coordinates: the Pi's own (its microSD end at x = 0, the edge with the
// micro-USB ports at y = 0, the header along y = 26.5), z up from the
// bottom of the case. The HAT's frame (hat.scad) is the same turned no
// way: on_hat() only lifts it to its place.
//
// Select what to render with -D 'part="..."':
//   assembly | exploded | section | base | lid | clips | pin_test |
//   keys | joycap | joycap_test | fit_test | plate | check
// keys, joycap, joycap_test and fit_test are the same parts as
// tuner_case.scad's (hat.scad).
// "plate" = every printable part laid out together (preview image only).
// "check" = intersection of the printed parts with the board models, of
//           the lid with the HAT going into it, of the base with the Pi
//           going into it, and of the lid (with the HAT) with the base (with
//           the Pi) on the lid's way shut; it must render empty.

part = "assembly";
include <hat.scad>

/* ---------- the header ---------- */
// Pi PCB top -> HAT PCB bottom with the HAT pushed all the way onto the
// Pi's header (its socket on the header's insulator): measured 8.9x mm.
stack_gap    = 9.0;
hdr_insul    = 2.5;   // header's insulator on the Pi
hdr_pin_up   = 6.0;   // its pins above the insulator: the lid is this far open
                      // when they reach the HAT's socket
hdr_tail     = 3.0;   // tails below the insulator (through the Pi)

/* ---------- clips ---------- */
// The boards are held by friction only: a clip's pin goes through the
// board's mounting hole into a socket drawn pin_fit over it. Small holes
// print a little undersize, so that comes out a press fit; pin_test prints
// sockets with pin_test_fits to find yours. The clips must hold the boards
// harder than the header holds the HAT, or opening the lid pulls a board
// off its clips.
pin_d      = 2.4;   // through the boards' 2.75 mm holes
pin_fit    = 0.15;
pin_test_fits = [0.05, 0.10, 0.15, 0.20, 0.25];   // 1..5 notches
pin_insert = 3.0;   // pin length inside its socket
pin_tip    = 0.4;   // chamfer at the pin's tip and the socket's mouth
clip_d     = 5.0;   // head
clip_h     = 2.0;
clip_pin   = hat_t + pin_insert;   // the same clip for both boards
assert(pin_d <= board_hole_d - 0.3, "pins too thick for the boards' mounting holes");

/* ---------- base ---------- */
floor_t    = 2.0;
standoff_d = 5.5;
standoff_h = 4.6;   // clears the header's solder tails under the Pi
seam_above_pi = 5.0;   // the seam (base | lid) above the Pi PCB top
seam_gap   = 0.2;   // nominal: the header bottoms out before the seam does
floor_vents = true;
edge_ch    = 0.6;   // 45 deg chamfer round the bottom and the top

// Tongues: 6 short pieces of the base's wall, carried on past the seam on
// its inner side, into slots inside the lid's walls. They are tall enough
// to be in before the header's pins reach the HAT's socket.
lip_t      = 0.8;   // tongue thickness
lip_clr    = 0.25;  // tongue -> slot clearance
lip_h      = hdr_pin_up + lip_t + 1.2;   // above the seam
lip_len    = 14;
// on the long walls (y = 0 and y = 30 sides), centres: off the middle, so
// the lid only goes on the right way round (turned, the HAT's socket would
// come down on the micro-USB ports)
lip_x      = [15, 46];
lip_y      = [15];       // on the short walls, centres

/* ---------- derived ---------- */
pi_z    = floor_t + standoff_h;      // Pi PCB bottom
pi_top  = pi_z + pi_t;
hat_z   = pi_top + stack_gap;        // HAT PCB bottom
module on_hat() translate([0, 0, hat_z]) children();
top_z   = hat_z + top_w;             // front panel outer face
under_z = hat_z + under_w;           // its inner face
seam_z  = pi_top + seam_above_pi;    // base top
lid_z0  = seam_z + seam_gap;         // lid wall bottom

in0  = [-board_gap, -board_gap];
in1  = [pcb_w + board_gap, pcb_h + board_gap];
out0 = in0 - [wall, wall];
out1 = in1 + [wall, wall];
r_in  = pcb_r + board_gap;
r_out = r_in + wall;

slot_t   = lip_t + lip_clr;
slot_top = seam_z + lip_h + 0.3;     // the tongues never bottom out
usb_top  = pi_top + usb_rcpt[1] + usb_margin;
sd_c     = pi_top + 0.9;             // microSD card's middle, above the base
sd_scoop = 7;                        // fingernail scoop round the card

assert(wall - slot_t >= 0.8, "lid wall at the slots too thin: thicken wall or thin the tongues");
assert(slot_top <= under_z - 0.6, "tongues too tall for the lid: lower lip_h or seam_above_pi");
assert(seam_z - usb_top >= 1.2, "base wall over the micro-USB openings too thin: raise seam_above_pi");
assert(seam_z - (sd_c + sd_scoop / 2) >= 0.4, "microSD scoop reaches the seam: raise seam_above_pi");
assert(pi_top + clip_h + 1 <= hat_z - clip_h, "the clips' heads meet between the boards");
assert(pi_z - (clip_pin - pi_t) - 0.3 >= 0.6, "standoffs too short for the clips' pins");
assert(top_w - (hat_top + pin_insert + 0.3) >= 0.8, "posts too short for the clips' pins");

echo(str("outer size: ", out1[0] - out0[0], " x ", out1[1] - out0[1], " x ", top_z, " mm"));
echo(str("Pi bottom z=", pi_z, "  HAT bottom z=", hat_z, "  seam z=", seam_z,
         "  tongues ", lip_h, " mm: in ", lip_h - lip_t - seam_gap - hdr_pin_up,
         " mm (past their chamfer) when the header's pins reach the socket"));
echo(str("keys: ", key_len, " mm long, ", key_protrude, " mm proud;  joystick cap: ",
         joycap_h, " mm tall, ", hat_top + joy_stem_top + joycap_top_t - top_w, " mm proud"));

/* ================= shells ================= */
// the outside, from z0 to z1, chamfered edge_ch at the bottom (bot) and the top (top)
module outside(z0, z1, bot = false, top = false) hull() {
    c = edge_ch;
    rrect(out0 + [c, c], out1 - [c, c], r_out - c, z0, z1);
    rrect(out0, out1, r_out, z0 + (bot ? c : 0), z1 - (top ? c : 0));
}
module inside(z0, z1) rrect(in0, in1, r_in, z0, z1);

// The tongues, each as a box against the inside of the wall: d thick (out
// from the wall's inner face), e longer at each end, from z0 to z1.
module tongue_boxes(d, e, z0, z1) {
    for (x = lip_x) {
        translate([x - lip_len / 2 - e, in0[1] - d, z0]) cube([lip_len + 2 * e, d, z1 - z0]);
        translate([x - lip_len / 2 - e, in1[1], z0]) cube([lip_len + 2 * e, d, z1 - z0]);
    }
    for (y = lip_y) {
        translate([in0[0] - d, y - lip_len / 2 - e, z0]) cube([d, lip_len + 2 * e, z1 - z0]);
        translate([in1[0], y - lip_len / 2 - e, z0]) cube([d, lip_len + 2 * e, z1 - z0]);
    }
}
// the tongues themselves, their outer top edge chamfered to lead them in
module tongues() {
    for (x = lip_x, s = [0, 1]) hull() {
        y0 = s == 0 ? in0[1] - lip_t : in1[1];
        yi = s == 0 ? in0[1] - 0.01 : in1[1];
        translate([x - lip_len / 2, y0, seam_z - 0.01]) cube([lip_len, lip_t, lip_h - lip_t + 0.01]);
        translate([x - lip_len / 2, yi, seam_z - 0.01]) cube([lip_len, 0.01, lip_h + 0.01]);
    }
    for (y = lip_y, s = [0, 1]) hull() {
        x0 = s == 0 ? in0[0] - lip_t : in1[0];
        xi = s == 0 ? in0[0] - 0.01 : in1[0];
        translate([x0, y - lip_len / 2, seam_z - 0.01]) cube([lip_t, lip_len, lip_h - lip_t + 0.01]);
        translate([xi, y - lip_len / 2, seam_z - 0.01]) cube([0.01, lip_len, lip_h + 0.01]);
    }
}

/* ================= openings ================= */
module y_port(xc, zc, w, h) {
    // through the wall at y = 0
    translate([xc - w / 2, out0[1] - 1, zc - h / 2])
        cube([w, -out0[1] + 1 + 1.5, h]);
}
module ports() {
    if (hdmi_opening) y_port(hdmi_x, pi_top + 1.6, hdmi_open[0], hdmi_open[1]);
    // USB (OTG, to the DAC) and PWR IN, each just round its receptacle
    for (x = [usb_x, pwr_x])
        y_port(x, pi_top + usb_rcpt[1] / 2,
               usb_rcpt[0] + 2 * usb_margin, usb_rcpt[1] + 2 * usb_margin);
    // microSD, through the wall at x = 0
    translate([out0[0] - 1, sd_y - sd_open[0] / 2, sd_c - sd_open[1] / 2])
        cube([wall + board_gap + 1.2, sd_open[0], sd_open[1]]);
    // scoop in the outer face so a fingernail reaches the card
    translate([out0[0] - (sd_scoop / 2 - 0.8), sd_y, sd_c])
        sphere(d = sd_scoop);
}
// Notches in the base's rim, under the lid's edge, to get a fingernail
// under it: in the middle of the y = 30 side and of the x = 65 end.
module pry_notches() {
    w = 12; h = 1.5; d = 1.0;
    translate([pcb_w / 2 - w / 2, out1[1] - d, seam_z - h]) cube([w, d + 1, h + 1]);
    translate([out1[0] - d, pcb_h / 2 - w / 2, seam_z - h]) cube([d + 1, w, h + 1]);
}

/* ================= pins and sockets ================= */
// Pins point up from z = 0; sockets go up from z = 0 (their mouth).
module pin(len) {
    cylinder(d = pin_d, h = len - pin_tip + 0.01);
    translate([0, 0, len - pin_tip]) cylinder(d1 = pin_d, d2 = pin_d - 2 * pin_tip, h = pin_tip);
}
module pin_socket(depth, fit = pin_fit) {
    d = pin_d + fit;
    translate([0, 0, -0.01]) cylinder(d = d, h = depth + 0.01);
    translate([0, 0, -0.01]) cylinder(d1 = d + 2 * pin_tip, d2 = d, h = pin_tip + 0.01);
}
module clip() {
    cylinder(d = clip_d, h = clip_h);
    translate([0, 0, clip_h - 0.01]) pin(clip_pin + 0.01);
}
// in place: the HAT's under it (pins up into the lid's posts), the Pi's on
// it (pins down into the base's standoffs)
module hat_clips() for (h = holes) translate([h[0], h[1], hat_z - clip_h]) clip();
module pi_clips()  for (h = holes) translate([h[0], h[1], pi_top + clip_h]) mirror([0, 0, 1]) clip();

/* ================= base ================= */
module base() {
    difference() {
        union() {
            difference() {
                outside(0, seam_z, bot = true);
                inside(floor_t, seam_z + 1);
            }
            for (h = holes) translate([h[0], h[1], floor_t - 0.01])
                cylinder(d = standoff_d, h = standoff_h + 0.01);
            tongues();
        }
        // the Pi's clips' sockets, in the standoffs (the Pi is thinner
        // than the HAT, so its clips' pins go in further)
        for (h = holes) translate([h[0], h[1], pi_z]) mirror([0, 0, 1])
            pin_socket(clip_pin - pi_t + 0.3);
        ports();
        pry_notches();
        if (floor_vents)
            for (x = [17 : 6 : 47]) translate([x - 1, 8, -1]) cube([2, 14, floor_t + 2]);
    }
}

/* ================= lid ================= */
// Inside, the lid is nowhere narrower than the HAT, which goes in from its
// open end, and the slots for the tongues make it wider. Printed front
// panel down, the walls go straight up and the slots are open at the top,
// so nothing overhangs.
module lid() {
    difference() {
        union() {
            difference() {
                outside(lid_z0, top_z, top = true);
                inside(lid_z0 - 1, under_z);
            }
            on_hat() panel_inside();   // posts the HAT is clipped to, bezel
        }
        on_hat() {
            panel_cuts();
            for (h = holes) translate([h[0], h[1], hat_top]) pin_socket(pin_insert + 0.3);
        }
        tongue_boxes(slot_t, lip_clr, lid_z0 - 1, slot_top);
        ports();   // only the mini-HDMI opening, if it is open, comes up this far
    }
}

/* ================= pin test ================= */
// A bar of sockets drawn with pin_test_fits (1..5 notches on the front
// edge). Push a clip's pin into each and set pin_fit to the one that holds
// firmly but still goes in by hand.
module pin_test() {
    n = len(pin_test_fits);
    pitch = 8;
    h = pin_insert + 0.3 + 1.0;
    difference() {
        rrect([-4, -3.25], [(n - 1) * pitch + 4, 3.25], 1.5, 0, h);
        for (i = [0 : n - 1]) {
            translate([i * pitch, 0, h]) mirror([0, 0, 1]) pin_socket(pin_insert + 0.3, pin_test_fits[i]);
            for (j = [0 : i])
                translate([i * pitch + (j - i / 2) * 1.2 - 0.35, -3.26, h - 0.8])
                    cube([0.7, 0.5, 1]);
        }
    }
}

/* ================= reference models (see hat.scad) ================= */
module pi_zero() {
    pi_board();
    color("dimgray") {
        ref_box([hdr_x[0], hdr_y0, pi_top - hdr_tail], [hdr_x[1] - hdr_x[0], 5.08, hdr_tail - pi_t]);   // solder tails
        ref_box([hdr_x[0], hdr_y0, pi_top], [hdr_x[1] - hdr_x[0], 5.08, hdr_insul]);   // header
    }
}
module hat_socket() color("dimgray")   // on the HAT, down to the header's insulator
    ref_box([hdr_x[0], hdr_y0, pi_top + hdr_insul], [hdr_x[1] - hdr_x[0], 5.08, stack_gap - hdr_insul]);
module hat() { on_hat() lcd_hat(); hat_socket(); }
module small_parts() on_hat() small_parts_hat();

// what goes with the lid, and with the base
module lid_side(alpha = 1) {
    color(cover_col, alpha) render() lid();
    hat(); color(part_col) hat_clips(); color(part_col) small_parts();
}
module base_side() { color(tray_col) render() base(); pi_zero(); color(part_col) pi_clips(); }

module assembly(explode = 0, lid_alpha = 0.55) {
    base_side();
    translate([0, 0, explode]) lid_side(lid_alpha);
}

// Cut along y-z at section_x (by default through the keys; at holes[0][0]
// through the clips), keeping the part beyond it (x > section_x).
section_x = key_x;
module section() {
    module half() intersection() {
        children();
        translate([section_x, -50, -50]) cube([200, 200, 200]);
    }
    color(tray_col)    render() half() base();
    color("#9ca3af")   render() half() lid();
    color(part_col)    render() half() { small_parts(); hat_clips(); pi_clips(); }
    color("green")     render() half() pi_zero();
    color("royalblue") render() half() hat();
}

/* ================= print layouts ================= */
// color()/render() only affect previews; STL export ignores them.
module base_print()  { color(tray_col) render() base(); }                   // floor down
module lid_print()   { color(cover_col) render()
                           translate([0, 0, top_z]) mirror([0, 0, 1]) lid(); } // front panel down
module clips_print() color(part_col) for (i = [0 : 7])                     // head down
    translate([(i % 4) * (clip_d + 3), floor(i / 4) * (clip_d + 3), 0]) clip();

module plate() {
    base_print();
    translate([0, 45, 0]) lid_print();
    translate([85, 5, 0]) keys_print();
    translate([85, 20, 0]) joycap_print();
    translate([85, 35, 0]) clips_print();
    translate([85, 60, 0]) color(part_col) pin_test();
}

if (part == "assembly")      assembly();
else if (part == "exploded") assembly(explode = 25, lid_alpha = 1);
else if (part == "section")  section();
else if (part == "base")     base_print();
else if (part == "lid")      lid_print();
else if (part == "clips")    clips_print();
else if (part == "pin_test") color(part_col) pin_test();
else if (part == "keys")     keys_print();
else if (part == "joycap")   joycap_print();
else if (part == "joycap_test") joycap_test_print();
else if (part == "fit_test") fit_test();
else if (part == "plate")    plate();
else if (part == "check")    {
                                 // the shells against everything inside them
                                 intersection() {
                                     union() { base(); lid(); }
                                     union() { pi_zero(); hat(); small_parts(); hat_clips(); pi_clips(); }
                                 }
                                 // the loose parts against the boards
                                 intersection() {
                                     union() { small_parts(); hat_clips(); pi_clips(); }
                                     union() { pi_zero(); hat(); }
                                 }
                                 // the HAT goes into the lid from its open end (the keys
                                 // already in)
                                 intersection() {
                                     union() { lid(); small_parts(); }
                                     on_hat() lcd_hat($sw = [0, 0, -40]);
                                 }
                                 // the Pi goes into the base from above, 0.5 mm towards
                                 // the y = 30 side so its micro-USB ports clear the wall,
                                 // then back into the openings (the card goes in last)
                                 intersection() {
                                     base();
                                     union() {
                                         translate([0, board_gap, 0]) pi_zero($sw = [0, 0, 40], $card = false);
                                         translate([0, board_gap, 0]) pi_zero($sw = [0, -board_gap, 0], $card = false);
                                     }
                                 }
                                 // the lid, with the HAT on it, shut and on its way shut
                                 intersection() {
                                     union() for (t = [0 : 2 : lip_h + 2]) translate([0, 0, t]) {
                                         lid(); on_hat() lcd_hat(); hat_clips();
                                     }
                                     union() { base(); pi_zero(); pi_clips(); }
                                 }
                                 // a micro-USB plug goes straight in through the wall
                                 intersection() {
                                     base();
                                     for (x = [usb_x, pwr_x])
                                         ref_box([x - usb_rcpt[0] / 2, out0[1] - 5, pi_top],
                                                 [usb_rcpt[0], 5 - out0[1], usb_rcpt[1]]);
                                 }
                             }
