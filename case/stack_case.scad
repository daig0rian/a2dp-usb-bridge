// pi-zero-tuner case, stacked version
// Raspberry Pi Zero W + Waveshare 1.3inch LCD HAT (240x240, joystick, 3 keys)
//
// For a Pi Zero with the usual straight 2x20 header (a Pi Zero WH, or one
// you soldered a header to): the HAT stays stacked on the Pi, as it plugs
// in, and the case lies flat with the screen on top.
//
//   base    floor and walls: standoffs the Pi is screwed to, openings for
//           the micro-USB ports (and mini-HDMI if wanted) and the microSD
//           card, floor vents; a tongue round its rim. Printed floor down
//   lid     the front panel (LCD window, joystick hole, 3 key holes) and
//           the walls down to the seam, fitting over the base's tongue
//           like a cap; the HAT is screwed to its 4 posts from inside.
//           Printed front panel down
// The boards are held by 8 small self-tapping screws (2.2 x 5.5 mm) through
// their mounting holes, into pilot holes in the posts and the standoffs.
//   keys    3 plungers (flange inside the front panel, press the HAT keys)
//   joycap  cap that presses onto the joystick's 1.83 mm square stem
//
// Closing the lid plugs the HAT, screwed to it, onto the Pi's header, and
// the header holds the lid shut. Opening it pulls the HAT off again. The
// base's tongue goes into the rebate inside the lid's walls, all the way
// round, and the lid sits down on the base's rim: the seam is shut.
//
// Coordinates: the Pi's own (its microSD end at x = 0, the edge with the
// micro-USB ports at y = 0, the header along y = 26.5), z up from the
// bottom of the case. The HAT's frame (hat.scad) is the same turned no
// way: on_hat() only lifts it to its place.
//
// Select what to render with -D 'part="..."':
//   assembly | exploded | section | base | lid | screw_test |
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
// Pi PCB top -> HAT PCB bottom: the lid holds the HAT this far over the
// Pi when it sits down on the base. 9.0 is how far apart the boards were
// measured plugged together (8.9x mm). The HAT's socket is a low-profile
// one that the pins go through, so nothing stops the HAT short of its
// socket sitting on the header's insulator (hdr_insul + hat_socket_h);
// the lid sets how far the pins go in.
stack_gap    = 9.0;
hdr_insul    = 2.5;   // header's insulator on the Pi
hdr_pin_up   = 6.0;   // its pins above the insulator
hdr_tail     = 3.0;   // tails below the insulator (through the Pi)
hat_socket_h = 3.77;  // HAT's socket, under its PCB (measured)
// how far the pins are in the socket with the lid down, which is also how
// far the lid is open when they reach it
hdr_engage   = hdr_insul + hdr_pin_up - (stack_gap - hat_socket_h);

/* ---------- screws ---------- */
// 8 pan-head self-tapping screws, 2.2 mm x 5.5 mm: 4 hold the Pi to the
// base's standoffs from above, 4 the HAT to the lid's posts from under it,
// their heads between the boards. They cut their own thread in a pilot
// hole; screw_test prints pilot holes with screw_test_pilots to find yours.
screw_d     = 2.2;   // nominal (thread) diameter
screw_len   = 5.5;   // under the head
screw_head  = [4.2, 1.8];   // pan head: diameter, height (room left between the boards)
screw_pilot = 2.0;   // pilot hole for screw_d in PLA / PETG
screw_test_pilots = [1.8, 1.9, 2.0, 2.1, 2.2];   // 1..5 notches
screw_engage = 3.0;  // shortest thread length wanted in the plastic
screw_skin  = 0.8;   // plastic left in front of a screw's tip
assert(screw_d <= board_hole_d - 0.2, "screws too thick for the boards' mounting holes");

/* ---------- base ---------- */
floor_t    = 2.0;
standoff_d = 5.5;
standoff_h = 4.6;   // clears the header's solder tails under the Pi
seam_above_pi = 5.0;   // the seam (base | lid) above the Pi PCB top
floor_vents = true;
edge_ch    = 0.6;   // 45 deg chamfer round the bottom and the top

// The tongue: the inner part of the base's wall, carried on past the seam
// all the way round, into a rebate inside the lid's walls (the lid's walls
// are thinner there, outside it). Short, so the lid's walls are not thin
// most of their height, but in before the header's pins reach the HAT's
// socket (see the echo below).
lip_t      = 0.9;   // tongue thickness
lip_clr    = 0.2;   // tongue -> rebate clearance
lip_h      = 4.0;   // above the seam

assert(stack_gap >= hdr_insul + hat_socket_h,
       "stack_gap less than the header's insulator and the HAT's socket");
assert(hdr_engage >= 2, "the header's pins hardly reach into the HAT's socket: lower stack_gap");

/* ---------- derived ---------- */
pi_z    = floor_t + standoff_h;      // Pi PCB bottom
pi_top  = pi_z + pi_t;
hat_z   = pi_top + stack_gap;        // HAT PCB bottom
module on_hat() translate([0, 0, hat_z]) children();
top_z   = hat_z + top_w;             // front panel outer face
under_z = hat_z + under_w;           // its inner face
seam_z  = pi_top + seam_above_pi;    // base top

in0  = [-board_gap, -board_gap];
in1  = [pcb_w + board_gap, pcb_h + board_gap];
out0 = in0 - [wall, wall];
out1 = in1 + [wall, wall];
r_in  = pcb_r + board_gap;
r_out = r_in + wall;

slot_t   = lip_t + lip_clr;          // the rebate
slot_top = seam_z + lip_h + 0.3;     // the tongue never bottoms out
usb_top  = pi_top + usb_rcpt[1] + usb_margin;
sd_c     = pi_top + 0.9;             // microSD card's middle, above the base
sd_scoop = 7;                        // fingernail scoop round the card

assert(wall - slot_t >= 0.8, "lid wall at the rebate too thin: thicken wall or thin the tongue");
assert(slot_top <= under_z - 0.6, "tongue too tall for the lid: lower lip_h or seam_above_pi");
assert(seam_z - usb_top >= 1.2, "base wall over the micro-USB openings too thin: raise seam_above_pi");
assert(seam_z - (sd_c + sd_scoop / 2) >= 0.4, "microSD scoop reaches the seam: raise seam_above_pi");
// thread length in the standoffs and the posts, and room for it
pi_screw   = screw_len - pi_t;
pi_hole    = standoff_h + floor_t - screw_skin;
post_screw = screw_len - hat_t;
post_hole  = top_w - screw_skin - hat_top;
assert(pi_top + screw_head[1] + 1 <= hat_z - screw_head[1], "the screws' heads meet between the boards");
assert(pi_screw >= screw_engage && pi_screw + 0.3 <= pi_hole,
       str("screws wrong length for the standoffs: ", screw_len, " mm; ",
           pi_t + screw_engage, " to ", pi_t + pi_hole - 0.3, " fits"));
assert(post_screw >= screw_engage && post_screw + 0.3 <= post_hole,
       str("screws wrong length for the posts: ", screw_len, " mm; ",
           hat_t + screw_engage, " to ", hat_t + post_hole - 0.3, " fits"));

echo(str("outer size: ", out1[0] - out0[0], " x ", out1[1] - out0[1], " x ", top_z, " mm"));
echo(str("Pi bottom z=", pi_z, "  HAT bottom z=", hat_z, "  seam z=", seam_z,
         "  pins ", hdr_engage, " mm into the socket;  tongue ", lip_h,
         " mm (", lip_h - lip_t, " mm past its chamfer)"));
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

// the tongue, its outer top edge chamfered to lead it in
module tongue() difference() {
    hull() {
        rrect(in0 - [lip_t, lip_t], in1 + [lip_t, lip_t], r_in + lip_t,
              seam_z - 0.01, seam_z + lip_h - lip_t);
        rrect(in0 - [0.01, 0.01], in1 + [0.01, 0.01], r_in + 0.01, seam_z - 0.01, seam_z + lip_h);
    }
    inside(seam_z - 1, seam_z + lip_h + 1);
}
// the lid's rebate
module rebate()
    rrect(in0 - [slot_t, slot_t], in1 + [slot_t, slot_t], r_in + slot_t, seam_z - 1, slot_top);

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

/* ================= screws ================= */
// pointing up from z = 0, the head below (shank = false: the head only;
// the shank cuts into the pilot hole)
module screw(shank = true) {
    color("silver") translate([0, 0, -screw_head[1] + chk])
        cylinder(d = screw_head[0] - 2 * chk, h = screw_head[1] - 2 * chk);
    if (shank) color("silver") cylinder(d = screw_d, h = screw_len);
}
// in place: the HAT's under it (up into the lid's posts), the Pi's on it
// (down into the base's standoffs)
module hat_screws(shank = true) for (h = holes) translate([h[0], h[1], hat_z]) screw(shank);
module pi_screws(shank = true)  for (h = holes) translate([h[0], h[1], pi_top]) mirror([0, 0, 1]) screw(shank);

/* ================= base ================= */
module base() {
    difference() {
        union() {
            difference() {
                outside(0, seam_z, bot = true);
                inside(floor_t, seam_z + 1);
            }
            for (h = holes) translate([h[0], h[1], floor_t - 0.01]) {
                cylinder(d = standoff_d, h = standoff_h + 0.01);
                root_fillet(standoff_d, boss_fillet);
            }
            tongue();
        }
        // pilot holes for the Pi's screws, in the standoffs
        for (h = holes) translate([h[0], h[1], pi_z - pi_hole])
            cylinder(d = screw_pilot, h = pi_hole + 0.01);
        ports();
        pry_notches();
        if (floor_vents)
            for (x = [17 : 6 : 47]) translate([x - 1, 8, -1]) cube([2, 14, floor_t + 2]);
    }
}

/* ================= lid ================= */
// Inside, the lid is nowhere narrower than the HAT, which goes in from its
// open end, and the rebate for the tongue makes it wider. Printed front
// panel down, the walls go straight up and the rebate is open at the top,
// so nothing overhangs.
module lid() {
    difference() {
        union() {
            difference() {
                outside(seam_z, top_z, top = true);
                inside(seam_z - 1, under_z);
            }
            on_hat() { panel_inside(); post_fillets(); }   // posts the HAT is screwed to, bezel
        }
        on_hat() {
            panel_cuts();
            for (h = holes) translate([h[0], h[1], hat_top - 0.01])
                cylinder(d = screw_pilot, h = post_hole + 0.01);
        }
        rebate();
        ports();   // only the mini-HDMI opening, if it is open, comes up this far
    }
}

/* ================= screw test ================= */
// A bar of pilot holes drawn with screw_test_pilots (1..5 notches on its
// side), printed upright like the posts and the standoffs. Drive a screw
// into each and set screw_pilot to the one it goes into firmly without
// splitting the plastic.
module screw_test() {
    n = len(screw_test_pilots);
    pitch = 8;
    h = post_hole + 1;
    difference() {
        translate([-4, -3.5, 0]) cube([(n - 1) * pitch + 8, 7, h]);
        for (i = [0 : n - 1]) {
            translate([i * pitch, 0, 1]) cylinder(d = screw_test_pilots[i], h = h);
            for (j = [0 : i])
                translate([i * pitch + (j - i / 2) * 1.2 - 0.35, -3.51, h - 1.5])
                    cube([0.7, 0.5, 1.6]);
        }
    }
}

/* ================= reference models (see hat.scad) ================= */
module pi_zero() {
    pi_board();
    color("dimgray") {
        ref_box([hdr_x[0], hdr_y0, pi_top - hdr_tail], [hdr_x[1] - hdr_x[0], 5.08, hdr_tail - pi_t]);   // solder tails
        ref_box([hdr_x[0], hdr_y0, pi_top], [hdr_x[1] - hdr_x[0], 5.08, hdr_insul]);   // header
        ref_box([hdr_x[0] + 0.6, hdr_y0 + 0.6, pi_top + hdr_insul],                     // its pins
                [hdr_x[1] - hdr_x[0] - 1.2, 5.08 - 1.2, hdr_pin_up]);
    }
}
module hat_socket() color("dimgray")   // under the HAT
    ref_box([hdr_x[0], hdr_y0, hat_z - hat_socket_h], [hdr_x[1] - hdr_x[0], 5.08, hat_socket_h]);
module hat() { on_hat() lcd_hat(); hat_socket(); }
module small_parts() on_hat() small_parts_hat();

// what goes with the lid, and with the base
module lid_side(alpha = 1) {
    color(cover_col, alpha) render() lid();
    hat(); hat_screws(); color(part_col) small_parts();
}
module base_side() { color(tray_col) render() base(); pi_zero(); pi_screws(); }

module assembly(explode = 0, lid_alpha = 0.55) {
    base_side();
    translate([0, 0, explode]) lid_side(lid_alpha);
}

// Cut along y-z at section_x (by default through the keys; at holes[0][0]
// through the screws), keeping the part beyond it (x > section_x).
section_x = key_x;
module section() {
    module half() intersection() {
        children();
        translate([section_x, -50, -50]) cube([200, 200, 200]);
    }
    color(tray_col)    render() half() base();
    color("#9ca3af")   render() half() lid();
    color(part_col)    render() half() small_parts();
    render() half() { hat_screws(); pi_screws(); }
    color("green")     render() half() pi_zero();
    color("royalblue") render() half() hat();
}

/* ================= print layouts ================= */
// color()/render() only affect previews; STL export ignores them.
module base_print()  { color(tray_col) render() base(); }                   // floor down
module lid_print()   { color(cover_col) render()
                           translate([0, 0, top_z]) mirror([0, 0, 1]) lid(); } // front panel down

module plate() {
    base_print();
    translate([0, 45, 0]) lid_print();
    translate([85, 5, 0]) keys_print();
    translate([85, 20, 0]) joycap_print();
    translate([85, 40, 0]) color(part_col) screw_test();
}

if (part == "assembly")      assembly();
else if (part == "exploded") assembly(explode = 25, lid_alpha = 1);
else if (part == "section")  section();
else if (part == "base")     base_print();
else if (part == "lid")      lid_print();
else if (part == "screw_test") color(part_col) screw_test();
else if (part == "keys")     keys_print();
else if (part == "joycap")   joycap_print();
else if (part == "joycap_test") joycap_test_print();
else if (part == "fit_test") fit_test();
else if (part == "plate")    plate();
else if (part == "check")    {
                                 // the shells against everything inside them
                                 intersection() {
                                     union() { base(); lid(); }
                                     union() { pi_zero(); hat(); small_parts(); hat_screws(false); pi_screws(false); }
                                 }
                                 // the loose parts against the boards
                                 intersection() {
                                     union() { small_parts(); hat_screws(); pi_screws(); }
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
                                     union() for (t = [0.02 : 2 : max(lip_h, hdr_engage) + 2]) translate([0, 0, t]) {
                                         lid(); on_hat() lcd_hat(); hat_screws(false);
                                     }
                                     union() { base(); pi_zero(); pi_screws(false); }
                                 }
                                 // a micro-USB plug goes straight in through the wall
                                 intersection() {
                                     base();
                                     for (x = [usb_x, pwr_x])
                                         ref_box([x - usb_rcpt[0] / 2, out0[1] - 5, pi_top],
                                                 [usb_rcpt[0], 5 - out0[1], usb_rcpt[1]]);
                                 }
                             }
