// pi-zero-tuner case
// Raspberry Pi Zero W + Waveshare 1.3inch LCD HAT (240x240, joystick, 3 keys)
//
// The HAT stands up as the front panel and the Pi lies flat behind it,
// joined by a 2x20 right-angle (L) male pin header soldered to the Pi, so
// the cables (micro-USB to the DAC, power) come out of the back.
//
//   cover   front panel (LCD window, joystick hole, 3 key holes), top and
//           side walls. The HAT is screwed to the front panel's 4 posts
//           from inside, with small wood screws through its mounting
//           holes, so the panel takes the force of the buttons
//   tray    floor and back panel: standoffs the Pi is screwed to (4 more
//           of the HAT's screws), openings for the micro-USB ports (and
//           mini-HDMI if wanted), floor vents. Printed floor down;
//           stick-on rubber feet go under it. With the Pi on it, it slides
//           into the cover from behind, which plugs the Pi onto the HAT,
//           and 4 countersunk screws through the back panel hold it, in
//           columns in the cover's back corners, above the Pi
//   spacers 8 washers, between the HAT's and the Pi's screw heads and the
//           boards
//   keys    3 plungers (flange inside the front panel, press the HAT keys)
//   joycap  cap that presses onto the joystick's 1.83 mm square stem
//
// A tongue along the tray's seam (the inner part of the wall carried on
// past it) fits a rebate inside the cover, as in a box with a lid: along
// the floor and up the back panel's sides, not across its top, which would
// be in the Pi's way going in.
//
// Coordinates, as the case stands: x along the boards (the Pi's own x:
// its microSD end at x = 0, which is on the right seen from the front),
// y from the back to the front (y = 0 is the Pi's back edge, the one with
// the connectors), z up from the bottom of the case.
//
// The HAT's features are drawn in the HAT's own frame (x, v, w): the
// HAT's drawing as if it sat flat on the Pi, its header along v = 26.5
// and its components on top (w > 0). on_hat() stands it up in the case.
// They, the boards' measurements, the keys, the joystick cap and the fit
// test plate are in hat.scad, shared with stack_case.scad (the case for a
// Pi with a straight header, such as a Pi Zero WH).
//
// Select what to render with -D 'part="..."':
//   assembly | exploded | section | tray | cover | keys | joycap |
//   joycap_test | spacers | screw_test | fit_test | plate | check
// "plate" = every printable part laid out together (preview image only).
// "check" = intersection of the printed parts with the board models, and
//           of the cover with the way the HAT goes in (from below, then
//           forward), and of the tray with the Pi on it, sliding in from
//           behind, with the cover and the HAT; it must render empty.

part = "assembly";
include <hat.scad>

/* ---------- the right-angle header ---------- */
// The right-angle header: Akizuki's 2x20 one (Useconn PH-2x20RG, drawing
// PH-2xXXRG), its insulator lying on the Pi's top face, the pins pointing
// out past the Pi's edge. It sets where the HAT goes (hat_reach and
// hat_drop below); check those on the real boards (see case/docs/right-angle.md).
hdr_body      = [2.54, 5.0];  // insulator: along the pins, height off the Pi
hdr_pin_out   = 6.0;   // mating pins past the insulator
hdr_tail_back = 3.9;   // insulator's mating face -> the near row of tails
hdr_tail      = 3.0;   // tails below the insulator (through the Pi)
hat_socket_h  = 6.4;   // HAT's socket: its face -> HAT PCB back face (estimate)

/* ---------- screws ---------- */
// 12 small wood (or self-tapping) screws, all 8 mm long: 8 pan-head ones
// hold the HAT to the front panel's posts and the Pi to the tray's
// standoffs (with a spacer under each head, or they would come out
// through the panel / the floor), 4 countersunk ones the tray's back
// panel to the cover. They cut their own thread in a pilot
// hole; screw_test prints pilot holes with screw_test_pilots to find yours.
screw_d     = 2.0;   // nominal (thread) diameter
screw_len   = 8;     // under the head (countersunk: overall)
screw_head  = [4.0, 1.6];   // pan head: diameter, height (room left behind the HAT)
screw_csk   = [3.8, 1.2];   // countersunk (90 deg) head: diameter, height
screw_pilot = 1.6;   // pilot hole for screw_d in PLA / PETG
screw_test_pilots = [1.4, 1.5, 1.6, 1.7, 1.8];   // 1..5 notches
screw_clear = 2.4;   // clearance hole (spacers, back panel)
screw_engage = 3.0;  // shortest thread length wanted in the plastic
screw_skin  = 0.8;   // plastic left in front of a screw's tip
hat_spacer  = 2.0;   // spacer under the HAT's screw heads: its thickness
spacer_d    = 5.0;   //   and diameter
assert(screw_d <= board_hole_d - 0.2, "screws too thick for the HAT's mounting holes");

/* ---------- tray ---------- */
floor_t    = 2.0;
standoff_d = 5.5;
standoff_h = 4.6;   // clears the header's solder tails under the Pi
seam_gap   = 0.2;   // tray <-> cover, at the seams
lip_h      = 2.5;   // tongue height past the seam
lip_t      = 0.85;  // tongue thickness
lip_clr    = 0.25;  // tongue -> rebate clearance
floor_vents = true;

/* ---------- cover ---------- */
top_vents  = true;

/* ---------- derived: the Pi ---------- */
pi_z    = floor_t + standoff_h;      // Pi PCB bottom
pi_top  = pi_z + pi_t;

/* ---------- derived: the HAT ---------- */
// The header's rows on the Pi (and the HAT) are 3.5 mm in from the edge.
hdr_rows = [pcb_h - 3.5 - 1.27, pcb_h - 3.5 + 1.27];
hdr_face = hdr_rows[1] + hdr_tail_back;           // insulator's mating face
hdr_pin_z = (hdr_body[1] - 2.54) / 2;             // lower row of pins, above the Pi
// The HAT pushed all the way onto the header, its socket against the
// insulator; the pins' lower row goes into the HAT's outer row.
hat_reach = hdr_face + hat_socket_h - pcb_h;      // Pi PCB front edge -> HAT PCB back face
hat_drop  = (hat_h - hdr_rows[1]) - hdr_pin_z;    // Pi PCB top face -> HAT lower edge, down
assert(hdr_pin_out <= hat_socket_h, "header pins longer than the HAT's socket is deep");
hat_y0 = pcb_h + hat_reach;          // HAT PCB back face
hat_zb = pi_top - hat_drop;          // HAT PCB lower edge
// HAT frame -> case: (x, v, w) -> (x, hat_y0 + w, hat_zb + hat_h - v)
module on_hat() translate([0, hat_y0, hat_zb + hat_h]) rotate([-90, 0, 0]) children();
function hat_z(v) = hat_zb + hat_h - v;   // case z of a HAT v

assert(hat_zb >= floor_t + 0.5, "HAT too low over the floor: raise standoff_h");

/* ---------- derived: the box ---------- */
in0  = [-board_gap, -board_gap];
in1  = [pcb_w + board_gap, hat_y0 + under_w];   // front: the panel's inner face
out0 = in0 - [wall, wall];
out1 = in1 + [wall, plate_t];
// The box is a tube along y (the way the cover slides), rounded on its
// four edges that run front to back: r_top outside along the top, r_bot
// along the bottom (small, so the seam just above the floor stays clear of
// it). Inside, the top edges are rounded r_top - wall, the bottom ones not.
r_top = 4.0;
r_bot = 1.0;
in_z0 = floor_t;                          // floor
in_z1 = hat_z(0) + board_gap;             // ceiling, over the HAT's top edge
top_z = in_z1 + wall;
seam_z = in_z0;                           // tray floor | cover walls
seam_y = in0[1];                          // tray back panel | cover walls

rebate_t = lip_t + lip_clr;
// the back panel's tongue stops below the ceiling's rounded edges, where
// it would be in the Pi's way going in
back_lip_top = in_z1 - (r_top - wall) - 1;
// The tray's screws go forward through the back panel into columns in the
// cover's back corners, against the side walls, from just above the Pi's
// microSD socket to the ceiling. The Pi slides in under them from behind,
// but the HAT, as wide as the box, cannot pass them: it goes in from
// below, in front of them, hat_back behind its place, and then forward
// onto the posts.
col_y   = [seam_y + seam_gap, seam_y + seam_gap + (screw_len - wall - seam_gap + 0.5) + screw_skin];
// over the microSD socket and the Pi's screw heads
col_z   = [pi_top + max(1.4, hat_spacer + screw_head[1]) + 0.5, in_z1];
col_w   = 5.0;                                   // from the side wall
col_ax  = 2.5;                                   // screw axis from the side wall
back_x  = [in0[0] + col_ax, in1[0] - col_ax];    // screw axes
back_z  = [col_z[0] + 1.6, in_z1 - 2.5];
hat_back = key_sw_h + 0.3;
assert(col_w - col_ax >= screw_pilot / 2 + 0.6, "columns too thin");
assert(screw_len - wall - seam_gap >= screw_engage, "back screws too short for the columns");
// The Pi is screwed to the tray's standoffs (a spacer under each head,
// as on the HAT), before the tray goes in: sliding the tray in plugs the
// Pi's header onto the HAT.
pi_screw = screw_len - hat_spacer - pi_t;          // into the standoff and floor
pi_hole  = pi_screw + 0.5;
assert(pi_screw >= screw_engage && pi_hole <= standoff_h + floor_t - screw_skin,
       "screws wrong length for the Pi's standoffs");
// thread length in the posts, and room for it
post_screw = screw_len - hat_spacer - hat_t;
post_hole  = top_w - screw_skin - hat_top;
assert(post_screw >= screw_engage && post_screw <= post_hole,
       str("screw too ", post_screw < screw_engage ? "short" : "long", " for the posts: ",
           screw_len, " mm; ", hat_spacer + hat_t + screw_engage, " to ",
           hat_spacer + hat_t + post_hole, " fits"));
assert(wall - rebate_t >= 0.8, "cover wall at the rebate too thin: thicken wall or thin the tongue");

echo(str("outer size: ", out1[0] - out0[0], " (w) x ", out1[1] - out0[1], " (d) x ",
         top_z, " (h) mm"));
echo(str("hat_reach=", hat_reach, " hat_drop=", hat_drop, "  Pi bottom z=", pi_z, "  HAT back face y=", hat_y0, "  HAT lower edge z=", hat_zb,
         "  screws: ", screw_d, " x ", screw_len, " (", hat_spacer + hat_t + screw_engage, " to ",
         hat_spacer + hat_t + post_hole, " fits the posts)"));
echo(str("keys: ", key_len, " mm long, ", key_protrude, " mm proud;  joystick cap: ",
         joycap_h, " mm tall, ", hat_top + joy_stem_top + joycap_top_t - top_w, " mm proud"));

/* ================= shells ================= */
// a 2-D section in x-z (2-D y = z) made a prism from y0 to y1
module y_prism(y0, y1) translate([0, y1, 0]) rotate([90, 0, 0]) linear_extrude(y1 - y0) children();
module outer_section() hull() {
    for (x = [out0[0] + r_top, out1[0] - r_top]) translate([x, top_z - r_top]) circle(r = r_top);
    for (x = [out0[0] + r_bot, out1[0] - r_bot]) translate([x, r_bot]) circle(r = r_bot);
}
module inner_section() hull() {
    r = r_top - wall;
    for (x = [in0[0] + r, in1[0] - r]) translate([x, in_z1 - r]) circle(r = r);
    translate([in0[0], in_z0]) square([in1[0] - in0[0], 1]);
}
module cavity() y_prism(in0[1], in1[1]) inner_section();
module shell() difference() { y_prism(out0[1], out1[1]) outer_section(); cavity(); }
// the innermost d of the walls, floor, ceiling, front and back
module skin(d) difference() {
    y_prism(in0[1] - d, in1[1] + d) offset(r = d) inner_section();
    cavity();
}
// The tray's share of space: below the seam (up to yf, short of the front
// panel) and behind the back seam (below zt); gz / gy move those seams up /
// forward.
module tray_space(gz, gy, yf, zt = 200) {
    translate([-50, -50, -50]) cube([200, 50 + yf, 50 + seam_z + gz]);
    translate([-50, -50, -50]) cube([200, 50 + seam_y + gy, 50 + zt]);
}

/* ================= openings ================= */
module y_port(xc, zc, w, h) {
    // through the back wall
    translate([xc - w / 2, out0[1] - 1, zc - h / 2])
        cube([w, -out0[1] + 1 + 1.5, h]);
}
module ports() {
    if (hdmi_opening) y_port(hdmi_x, pi_top + 1.6, hdmi_open[0], hdmi_open[1]);
    // USB (OTG, to the DAC) and PWR IN, each just round its receptacle
    for (x = [usb_x, pwr_x])
        y_port(x, pi_top + usb_rcpt[1] / 2,
               usb_rcpt[0] + 2 * usb_margin, usb_rcpt[1] + 2 * usb_margin);
    // microSD, through the side wall at x = 0
    translate([out0[0] - 1, sd_y - sd_open[0] / 2, pi_top + 0.9 - sd_open[1] / 2])
        cube([wall + board_gap + 1.2, sd_open[0], sd_open[1]]);
    // scoop in the outer face so a fingernail reaches the card
    translate([out0[0] - 4.2, sd_y, pi_top + 0.9])
        rotate([0, 90, 0]) cylinder(d = 11, h = 5);
}

/* ================= tray ================= */
module tray() {
    difference() {
        union() {
            intersection() { shell(); tray_space(0, 0, in1[1] - seam_gap); }
            // tongue: inner part of the wall, carried on past the seam
            intersection() {
                skin(lip_t);
                tray_space(lip_h, lip_h, in1[1] - seam_gap, back_lip_top);
            }
            // standoffs under the Pi
            for (h = holes) translate([h[0], h[1], floor_t - 0.01])
                cylinder(d = standoff_d, h = standoff_h + 0.01);
        }
        // pilot holes for the Pi's screws, in the standoffs
        for (h = holes) translate([h[0], h[1], pi_z - pi_hole])
            cylinder(d = screw_pilot, h = pi_hole + 0.01);
        // the back screws: clearance holes, countersunk from behind
        for (x = back_x, z = back_z) translate([x, out0[1], z]) rotate([-90, 0, 0]) {
            translate([0, 0, -1]) cylinder(d = screw_clear, h = wall + 2);
            translate([0, 0, -0.01]) cylinder(d1 = screw_csk[0] + 0.4, d2 = 0, h = (screw_csk[0] + 0.4) / 2);
            translate([0, 0, -1]) cylinder(d = screw_csk[0] + 0.4, h = 1);
        }
        ports();
        if (floor_vents)
            for (x = [17 : 6 : 47]) translate([x - 1, 6, -1]) cube([2, 16, floor_t + 2]);
    }
}

/* ================= cover ================= */
// Columns for the back screws, against the side walls (printed front
// panel down, their front ends are sloped 45 degrees into the wall).
// Beside the back panel's tongue they keep 0.2 mm off it.
module columns() difference() {
    for (i = [0, 1]) {
        xw = i == 0 ? in0[0] : in1[0];                 // side wall
        xb = i == 0 ? in0[0] + col_w : in1[0] - col_w; // inner face
        w = abs(xb - xw);
        hull() {
            translate([min(xw, xb) - 0.5, col_y[0], col_z[0]])
                cube([w + 1, col_y[1] - col_y[0], col_z[1] - col_z[0]]);
            translate([(i == 0 ? xw - 0.5 : xw), col_y[0], col_z[0]])
                cube([0.5, col_y[1] - col_y[0] + w, col_z[1] - col_z[0]]);
        }
    }
    intersection() {
        tray_space(lip_h + 0.3, lip_h + 0.3, in1[1], back_lip_top + 0.3);
        difference() {
            y_prism(in0[1] - 5, in1[1] + 5) offset(r = rebate_t) inner_section();
            y_prism(in0[1] - 6, in1[1] + 6) offset(delta = -0.2) inner_section();
        }
    }
}

// Inside, the cover is nowhere narrower than the boards' room behind the
// front panel but at the back screws' columns, which the Pi passes under
// and the HAT in front of (see col_z); the rebate for the tray's tongue
// makes it wider. Printed front panel down, the walls go
// straight up and the rebates are open at the top, so nothing overhangs.
module cover() {
    difference() {
        union() {
            difference() {
                shell();
                tray_space(seam_gap, seam_gap, in1[1]);
                intersection() {
                    skin(rebate_t);
                    tray_space(lip_h + 0.3, lip_h + 0.3, in1[1], back_lip_top + 0.3);   // the tongue never bottoms out
                }
            }
            on_hat() panel_inside();   // posts the HAT is screwed to, bezel
            intersection() { columns(); y_prism(out0[1], out1[1]) outer_section(); }
        }
        on_hat() for (h = holes) translate([h[0], h[1], hat_top - 0.01])
            cylinder(d = screw_pilot, h = post_hole + 0.01);
        for (x = back_x, z = back_z) translate([x, col_y[0] - 0.01, z]) rotate([-90, 0, 0])
            cylinder(d = screw_pilot, h = screw_len - wall - seam_gap + 0.5);
        on_hat() panel_cuts();
        ports();
        if (top_vents)
            for (x = [17 : 6 : 47]) translate([x - 1, 6, in_z1 - 1]) cube([2, 16, wall + 2]);
    }
}

// A bar of pilot holes drawn with screw_test_pilots (1..5 notches on its
// side), printed upright like the cover's posts and columns. Drive a screw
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
        // right-angle header and the HAT's socket on it, up to the HAT
        ref_box([hdr_x[0], hdr_y0, pi_top],
                [hdr_x[1] - hdr_x[0], hat_y0 - hdr_y0, hat_z(hdr_y0) - pi_top]);
    }
}
// the HAT's screws and their spacers, behind it (HAT frame)
// (shank = false: the heads and spacers only; the shanks cut into the posts)
module hat_screws(shank = true) for (h = holes) translate([h[0], h[1], 0]) {
    color("silver") translate([0, 0, -hat_spacer - screw_head[1] + chk])
        cylinder(d = screw_head[0] - 2 * chk, h = screw_head[1] - 2 * chk);
    color(part_col) translate([0, 0, -hat_spacer + chk])
        cylinder(d = spacer_d - 2 * chk, h = hat_spacer - 2 * chk);
    if (shank) color("silver") translate([0, 0, -hat_spacer]) cylinder(d = screw_d, h = screw_len);
}
// the Pi's screws and spacers, on top of it (case coordinates)
module pi_screws(shank = true) for (h = holes) translate([h[0], h[1], pi_top]) {
    color("silver") translate([0, 0, hat_spacer + chk])
        cylinder(d = screw_head[0] - 2 * chk, h = screw_head[1] - 2 * chk);
    color(part_col) translate([0, 0, chk]) cylinder(d = spacer_d - 2 * chk, h = hat_spacer - 2 * chk);
    if (shank) color("silver") translate([0, 0, hat_spacer - screw_len]) cylinder(d = screw_d, h = screw_len);
}
// the back screws (case coordinates)
module back_screws() color("silver") for (x = back_x, z = back_z)
    translate([x, out0[1], z]) rotate([-90, 0, 0]) {
        cylinder(d1 = screw_csk[0], d2 = screw_d, h = screw_csk[1]);
        cylinder(d = screw_d, h = screw_len);
    }
// sw: the way the boards move, in case coordinates
function hat_sw(sw) = [sw[0], -sw[2], sw[1]];   // case (X, Y, Z) -> HAT (X, -Z, Y)
module boards(sw = [0, 0, 0], card = true) {
    pi_zero($sw = sw, $card = card);
    on_hat() lcd_hat($sw = hat_sw(sw));
}
module small_parts() on_hat() small_parts_hat();

module assembly(explode = 0, cover_alpha = 0.55) {
    translate([0, -explode, 0]) { color(tray_col) render() tray(); back_screws(); pi_zero(); pi_screws(); }
    on_hat() { lcd_hat(); hat_screws(); }
    color(part_col) on_hat() keys();
    color(part_col) on_hat() render() joycap_in_place();
    color(cover_col, cover_alpha) render() cover();
}

// Cut along y-z at section_x (by default through the keys; at back_x[0]
// through a column and the back screws), keeping the part beyond it (x > section_x).
section_x = key_x;
module section() {
    module half() intersection() {
        children();
        translate([section_x, -50, -50]) cube([200, 200, 200]);
    }
    color(tray_col)    render() half() tray();
    color("#9ca3af")   render() half() cover();
    color(part_col)    render() half() small_parts();
    color("green")     render() half() pi_zero();
    color("royalblue") render() half() on_hat() lcd_hat();
    render() half() on_hat() hat_screws();
    render() half() back_screws();
    render() half() pi_screws();
}

/* ================= print layouts ================= */
// color()/render() only affect previews; STL export ignores them.
module tray_print()    { color(tray_col) render() tray(); }                     // floor down
module cover_print()   { color(cover_col) render()
                             translate([0, 0, out1[1]]) rotate([-90, 0, 0]) cover(); } // front panel down
module spacers_print() color(part_col) for (i = [0 : 7]) translate([(i % 4) * (spacer_d + 3), floor(i / 4) * (spacer_d + 3), 0])
    difference() { cylinder(d = spacer_d, h = hat_spacer); translate([0, 0, -1]) cylinder(d = screw_clear, h = hat_spacer + 2); }
module plate() {
    tray_print();
    translate([0, 55, 0]) cover_print();
    translate([85, 5, 0]) keys_print();
    translate([85, 20, 0]) joycap_print();
    translate([85, 40, 0]) color(part_col) screw_test();
    translate([85, 55, 0]) spacers_print();
}

if (part == "assembly")      assembly();
else if (part == "exploded") assembly(explode = 30, cover_alpha = 1);
else if (part == "section")  section();
else if (part == "tray")     tray_print();
else if (part == "cover")    cover_print();
else if (part == "keys")     keys_print();
else if (part == "joycap")   joycap_print();
else if (part == "joycap_test") joycap_test_print();
else if (part == "spacers")  spacers_print();
else if (part == "screw_test") color(part_col) screw_test();
else if (part == "fit_test") fit_test();
else if (part == "plate")    plate();
else if (part == "check")    {
                                 // shells against everything inside them
                                 intersection() {
                                     union() { tray(); cover(); }
                                     union() { boards(); small_parts(); on_hat() hat_screws(false); pi_screws(false); }
                                 }
                                 // loose parts against the boards
                                 intersection() { small_parts(); on_hat() lcd_hat(); }
                                 // the HAT comes up into the cover from below, hat_back
                                 // behind its place, and forward onto the posts (the keys
                                 // already in)
                                 intersection() {
                                     union() { cover(); on_hat() keys(); }
                                     union() {
                                         on_hat() lcd_hat($sw = hat_sw([0, -hat_back, 0]));
                                         translate([0, -hat_back, 0]) on_hat() lcd_hat($sw = hat_sw([0, 0, -80]));
                                     }
                                 }
                                 // the tray, with the Pi screwed on, slides in from behind,
                                 // at each 2 mm of the way (the card goes in last)
                                 intersection() {
                                     union() for (t = [2 : 2 : in1[1] + 2]) translate([0, -t, 0]) {
                                         tray(); pi_zero($card = false); pi_screws();
                                     }
                                     union() { cover(); on_hat() { lcd_hat(); hat_screws(false); } }
                                 }
                                 // a micro-USB plug goes straight in through the back wall
                                 intersection() {
                                     tray();
                                     for (x = [usb_x, pwr_x])
                                         ref_box([x - usb_rcpt[0] / 2, out0[1] - 5, pi_top],
                                                 [usb_rcpt[0], 5 - out0[1], usb_rcpt[1]]);
                                 }
                             }
