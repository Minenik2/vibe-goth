"""West wing (Thorn Cloister), east wing (Scriptorium), and the two upper loop
corridors that return from the wings to the Atrium's west / east gates."""
import math
from mathutils import Vector
from builder import TAU, PI, D2R
import ornaments as orn
from ink_layout import *
from ink_deco import (wall_rose, rose_xy, wall_vine_on_arc, wall_vine_on_line, arc_pilaster,
                      gate_arch_line, brazier_with_col, lantern_with_col,
                      prop_collider)

LOOP_H = 6.2
LOOP_WALL = 0.8
LOOP_Y = -8.0
LOOP_HALF = 2.6


# ===========================================================================
# West wing: Thorn Cloister
# ===========================================================================
def build_cloister(b, kit):
    G = "ENV_Cloister"
    C = CLO_C
    cx, cy = C
    R_out = CLO_R_OUT
    R_in = CLO_R_IN
    t_out = CLO_WALL
    cw = CLO_COURT_WALL
    H = CLO_H
    Hc = CLO_COURT_H
    d_hub = math.degrees(math.asin(2.7 / R_out))
    d_n = math.degrees(math.asin(LOOP_HALF / R_out))
    g0, g1 = CLO_OPEN_A0, CLO_OPEN_A1

    # ---- floors ----
    floor_annulus(b, C, R_in + cw - 0.06, R_out + 0.32, -0.014, "StoneAsh", G, seg=96)
    col_annulus(b, "COL_CloisterFloor", C, R_in + cw, R_out + 0.28, 0.0, seg=72)
    col_disc(b, "COL_CloisterCourt", C, R_in + 0.22, 0.0, seg=40)
    col_annulus(b, "COL_CloisterFloor", C, R_in - 0.6, R_in + cw + 0.12, 0.0,
                a0=(g0 - 0.9) * D2R, a1=(g1 + 0.9) * D2R, seg=10)
    b.disc((cx, cy, -0.008), R_in + 0.18, "StoneDark", G, seg=48)
    b.annulus((cx, cy, -0.006), 2.3, 2.55, "InkBlack", G, seg=48)
    b.annulus((cx, cy, -0.006), 2.62, 2.7, "PaleGold", G, seg=48)
    orn.ring_scroll_band(b, (cx, cy, -0.006), 3.9, -0.0, 12, 0.9, group=G, mat="InkBlack")
    # ring corridor inlays
    b.annulus((cx, cy, -0.010), 6.05, 6.35, "StonePale", G, seg=72)
    b.annulus((cx, cy, -0.010), 8.0, 8.14, "InkBlack", G, seg=72)
    b.annulus((cx, cy, -0.010), 8.22, 8.28, "PaleGold", G, seg=72)
    b.annulus((cx, cy, -0.010), 10.25, 10.6, "StoneDark", G, seg=72)
    orn.ring_scroll_band(b, (cx, cy, -0.008), 9.2, -0.0, 28, 1.0, group=G, mat="InkBlack")

    # ---- outer ring wall: east (hub) and north (loop) openings + postern ----
    pg0, pg1 = POSTER_CLO_DEG
    for a0, a1 in ((d_hub, 90.0 - d_n), (90.0 + d_n, pg0), (pg1, 360.0 - d_hub)):
        arc_wall(b, C, R_out, a0, a1, 0.0, H, t_out, "StonePale", G,
                 col_name="COL_CloisterWalls", seg_per_deg=0.4)
    # wall above the postern mouth up to the full cloister height
    arc_wall(b, C, R_out, pg0, pg1, POSTER_LINTEL_Z, H, t_out, "StonePale", G,
             col_name="COL_CloisterWalls", seg_per_deg=0.4, trim=False)
    # pilasters on the outer wall
    for ad in (27.0, 46.0, 63.0, 118.0, 146.0, 174.0, 230.0, 258.0, 286.0, 338.0):
        arc_pilaster(b, C, R_out, ad, 0.0, H - 0.4, w=0.62, depth=0.28, mat="StonePale")
    # inner court wall with the open doorway into the court
    arc_wall(b, C, R_in, g1, g0 + 360.0, 0.0, Hc, cw, "StoneAsh", G,
             col_name="COL_CloisterCourtWall", seg_per_deg=0.5)
    for ad in (10.0, 40.0, 70.0, 100.0, 170.0, 200.0, 230.0, 260.0, 290.0, 320.0, 348.0):
        arc_pilaster(b, C, R_in + cw - 0.04, ad + 2.0, 0.0, Hc - 0.3, w=0.5, depth=0.24,
                     mat="StonePale", cap=True)
    # gate arches at hub + loop mouths
    for cdeg, half in ((0.0, 2.7), (90.0, LOOP_HALF)):
        a_lo, a_hi = gate_span(cdeg, half, R_out)
        p0 = Vector((polar(C, R_out + 0.1, a_lo)[0], polar(C, R_out + 0.1, a_lo)[1], 5.4))
        p1 = Vector((polar(C, R_out + 0.1, a_hi)[0], polar(C, R_out + 0.1, a_hi)[1], 5.4))
        orn.arch_rib(b, p0, p1, 1.5, mat="InkBlack", group="ENV_Arches", thick=0.16, second=True)
    # arch over the doorway in the court wall
    ga0, ga1 = gate_span((g0 + g1) * 0.5, 1.75, R_in)
    p0 = Vector((polar(C, R_in + 0.1, ga0)[0], polar(C, R_in + 0.1, ga0)[1], 3.9))
    p1 = Vector((polar(C, R_in + 0.1, ga1)[0], polar(C, R_in + 0.1, ga1)[1], 3.9))
    orn.arch_rib(b, p0, p1, 0.95, mat="InkBlack", group="ENV_Arches", thick=0.15, second=True)
    # crossing ribs from the court wall to the outer wall
    for ad in (34.0, 58.0, 114.0, 170.0, 206.0, 242.0, 278.0, 340.0):
        po = polar(C, R_out - 0.08, ad)
        pi = polar(C, R_in + cw + 0.06, ad)
        orn.arch_rib(b, (po[0], po[1], 6.5), (pi[0], pi[1], 4.15), 1.35,
                     mat="InkBlack", group="ENV_CloisterRibs", thick=0.14, second=True)

    # ---- decorative roses, vines, banners ----
    for ad, zz, R in ((46.0, 4.3, 1.45), (140.0, 4.1, 1.35), (214.0, 4.3, 1.45),
                      (298.0, 4.3, 1.45), (338.4, 4.3, 1.3)):
        wall_rose(b, C, R_out, ad, zz, R, spokes=14, scrolls=7, seed=int(ad))
    for ad, ln, zz, hh, wv in ((22.0, 4.6, 1.1, 2.2, 1.2), (120.0, 4.2, 1.1, 2.2, 1.3),
                               (186.0, 4.0, 3.0, 2.0, 1.1), (264.0, 4.4, 1.1, 2.2, 1.2),
                               (337.3, 2.4, 1.0, 2.2, 1.2)):
        wall_vine_on_arc(b, C, R_out, ad, zz, ln, hh, flip=1, waves=wv, curls=2, curl_r=0.5)
    for sgn, ad in ((1, 14.0), (-1, 106.0), (1, 196.0), (-1, 300.0)):
        px, py = polar(C, R_out - 0.1, ad)
        orn.banner(b, (px, py, 6.3), 1.25, 2.5, group="ENV_Props",
                   normal=(-math.cos(ad * D2R), -math.sin(ad * D2R), 0.0), style=0 if sgn > 0 else 1)

    # ---- the Thorn Spire in the inner court ----
    b.cylinder_between((cx, cy, 0.0), (cx, cy, 0.7), 1.9, 1.72, "StoneAsh", G, seg=12)
    b.cylinder_between((cx, cy, 0.7), (cx, cy, 1.0), 1.55, 1.4, "InkBlack", G, seg=12)
    b.torus((cx, cy, 1.02), 1.38, 0.09, "PaleGold", G, seg_major=22, seg_minor=5)
    z = 1.0
    r = 1.35
    for i in range(5):
        z2 = z + 2.5
        r2 = r * 0.72
        b.cylinder_between((cx, cy, z), (cx, cy, z2), r, r2, "InkBlack", G, seg=12)
        b.torus((cx, cy, z2), r2 * 1.08, 0.075, "PaleGold", G, seg_major=18, seg_minor=5)
        z, r = z2, r2
    b.cone_between((cx, cy, z), (cx, cy, z + 7.2), r, "InkBlack", G, seg=10)
    b.sphere((cx, cy, z + 7.25), 0.22, "PaleGold", G, u=8, v=5)
    for i in range(46):
        tt = i / 45.0
        ang = tt * TAU * 2.6 + 0.4
        rr = 1.42 * (1.0 - 0.84 * tt)
        zz = 1.35 + tt * 15.8
        base = Vector((cx + math.cos(ang) * rr, cy + math.sin(ang) * rr, zz))
        ln = 0.55 + 0.3 * math.sin(i * 1.3)
        tip = base + Vector((math.cos(ang) * ln, math.sin(ang) * ln, 0.42 * ln))
        b.cone_between(base, tip, 0.11, "InkBlack", G, seg=4)
    col_tube(b, "COL_CloisterSpire", (cx, cy, 0.0), (cx, cy, 3.0), 1.95, seg=14)

    # ---- quiet devotional corner in the open court behind the spire ----
    ra = 140.0
    rb = polar(C, 3.95, ra)
    b.box((rb[0], rb[1], 0.32), (0.62, 0.9, 0.64), "StoneAsh", G, rot_z=ra * D2R)
    b.box((rb[0], rb[1], 0.68), (0.76, 1.04, 0.08), "StonePale", G, rot_z=ra * D2R)
    col_box(b, "COL_Props", (rb[0], rb[1], 0.36), (0.72, 1.0, 0.72), rot_z=ra * D2R)
    orn.candle_cluster(b, (rb[0], rb[1], 0.74), count=5, spread=0.3, seed=41, scale=0.85)

    # ---- props on the ring ----
    for ad in (52.0, 200.0, 300.0):
        px, py = polar(C, 10.25, ad)
        brazier_with_col(kit, b, (px, py, 0.0), scale=0.9, tag="Cloister")
    for ad in (126.0, 178.0, 250.0, 290.0):
        a = ad * D2R
        px, py = polar(C, 10.3, ad)
        lantern_with_col(kit, b, (px, py, 0.0), arm=0.7, arm_dir=(-math.cos(a), -math.sin(a)),
                         scale=0.95, height=2.8, tag="Cloister")
    # eaves lanterns at the hub and loop mouths
    for ad in (14.0, 76.0, 104.0, 346.0):
        a = ad * D2R
        px, py = polar(C, 10.45, ad)
        lantern_with_col(kit, b, (px, py, 0.0), arm=0.55, arm_dir=(-math.cos(a), -math.sin(a)),
                         scale=0.85, height=2.7, tag="Cloister")
    # candles near the hub-side mouth
    lp = polar(C, 9.75, 24.0)
    orn.candle_cluster(b, (lp[0] + 0.5, lp[1] + 0.35, 0.0), count=4, spread=0.3, seed=9, scale=0.8)
    # moonlight from the open top
    kit.light("Moon", (cx, cy, 8.5), tag="Cloister")
    ep = polar(C, 7.8, 234.0)
    kit.enemy("Cloister", "ghoul", (ep[0], ep[1], 0.05))


# ===========================================================================
# East wing: Scriptorium
# ===========================================================================
def _desk(b, G, x, y, yaw=0.0, col_name="COL_ScriptoriumDesks"):
    c, s = math.cos(yaw), math.sin(yaw)
    b.box((x, y, 0.86), (1.9, 0.78, 0.1), "InkBlack", G, rot_z=yaw)
    # sloped top
    b.box((x, y, 0.97), (1.86, 0.62, 0.08), "StoneParchment", G, rot_z=yaw, rot=(0.0, 0.0, 0.0))
    b.box((x, y, 0.99), (1.7, 0.44, 0.05), "InkCloth", G, rot_z=yaw)
    for sx in (-0.82, 0.82):
        b.box((x + c * sx, y + s * sx, 0.42), (0.14, 0.62, 0.84), "InkBlack", G, rot_z=yaw)
    b.box((x, y, 0.42), (1.6, 0.12, 0.22), "InkBlack", G, rot_z=yaw)
    b.box((x, y, 0.91), (1.94, 0.82, 0.05), "PaleGold", G, rot_z=yaw)
    col_box(b, col_name, (x, y, 0.55), (1.95, 0.82, 1.1), rot_z=yaw)
    # an open book / scroll on top
    b.box((x - 0.3, y, 1.035), (0.5, 0.34, 0.03), "StoneIvory", G, rot_z=yaw)
    b.box((x + 0.22, y, 1.035), (0.42, 0.3, 0.03), "StoneIvory", G, rot_z=yaw)


def _stack(b, G, x, y, w=2.4, d=0.55, h=3.8, yaw=0.0, col_name="COL_ScriptoriumStacks"):
    """Tall bookcase / shelving stack with scroll rolls."""
    b.box((x, y, h * 0.5), (w, d, h), "InkCloth", G, rot_z=yaw)
    b.box((x, y, h + 0.09), (w + 0.18, d + 0.16, 0.18), "InkBlack", G, rot_z=yaw)
    b.box((x, y, 0.22), (w + 0.1, d + 0.1, 0.44), "StoneAsh", G, rot_z=yaw)
    c, s = math.cos(yaw), math.sin(yaw)
    n = 5
    for row in range(n):
        zz = 0.62 + row * 0.62
        b.box((x, y, zz + 0.28), (w - 0.16, d + 0.05, 0.06), "InkBlack", G, rot_z=yaw)
        for k in range(7):
            u = -w * 0.5 + 0.24 + k * (w - 0.48) / 6.0
            pw = 0.1 + 0.07 * ((k * 7 + row * 3) % 3)
            ph = 0.32 + 0.12 * ((k * 5 + row) % 3)
            px = x + c * u - s * (d * 0.5 + 0.05)
            py = y + s * u + c * (d * 0.5 + 0.05)
            b.box((px, py, zz + 0.03 + ph * 0.5), (pw, 0.1, ph), "StoneParchment" if (k + row) % 3 else "StoneIvory",
                  G, rot_z=yaw)
    col_box(b, col_name, (x, y, h * 0.5), (w, d + 0.1, h), rot_z=yaw)


def build_scriptorium(b, kit):
    G = "ENV_Scriptorium"
    x0, x1, y0, y1 = SCR_X0, SCR_X1, SCR_Y0, SCR_Y1
    H = SCR_H
    yc = HUB_C[1]
    alc_y0, alc_y1 = -33.2, y1
    alc_x1 = SCR_ALCOVE_X1
    cw = 0.5

    # ---- floors ----
    floor_rect(b, x0 - 0.25, x1 + 0.25, y0 - 0.25, y1 + 0.25, -0.014, "StonePale", G,
               col_name="COL_ScriptoriumFloor", z_col=0.0)
    floor_rect(b, x1 - 0.1, alc_x1 + 0.4, alc_y0 - 0.4, alc_y1 + 0.3, -0.012, "StoneAsh", G,
               col_name="COL_ScriptoriumAlcove", z_col=0.0)
    # great floor seal in the middle of the hall
    b.annulus((x1 - 9.0, yc, -0.010), 2.45, 2.85, "InkBlack", G, seg=56)
    b.annulus((x1 - 9.0, yc, -0.010), 2.92, 3.02, "PaleGold", G, seg=56)
    b.annulus((x1 - 9.0, yc, -0.010), 1.2, 1.34, "InkBlack", G, seg=40)
    for k in range(16):
        a = TAU * k / 16
        b.plane_strip((x1 - 9.0, yc, -0.012), (1, 0, 0), (0, 1, 0),
                      (math.cos(a) * 1.36, math.sin(a) * 1.36),
                      (math.cos(a) * 2.42, math.sin(a) * 2.42), 0.07, 0.005, "InkBlack", G, normal=(0, 0, 1))
        if k % 2 == 0:
            b.disc((x1 - 9.0 + math.cos(a) * 1.85, yc + math.sin(a) * 1.85, -0.008), 0.3, "StoneAsh", G, seg=12)
    # long runner from the hub door to the floor seal and from seal to the alcove
    for (xa, xb, yy, mat, w) in ((x0 + 0.1, x1 - 12.0, yc, "InkBlack", 0.9), (x1 - 12.0, x1 - 0.4, yc, "InkBlack", 0.7)):
        b.plane_strip((0, 0, -0.014), (1, 0, 0), (0, 1, 0), (xa, yy), (xb, yy), w, 0.005, mat, G, normal=(0, 0, 1))
    for xx in (x0 + 0.5, x1 - 0.5):
        b.plane_strip((0, 0, -0.014), (1, 0, 0), (0, 1, 0), (xx, y0 + 0.5), (xx, y1 - 0.5), 0.14, 0.005,
                      "StoneAsh", G, normal=(0, 0, 1))
    b.plane_strip((0, 0, -0.014), (1, 0, 0), (0, 1, 0), (x0 + 0.5, y0 + 0.5), (x1 - 0.5, y0 + 0.5),
                  0.14, 0.005, "StoneAsh", G, normal=(0, 0, 1))
    b.plane_strip((0, 0, -0.014), (1, 0, 0), (0, 1, 0), (x0 + 0.5, y1 - 0.5), (x1 - 0.5, y1 - 0.5),
                  0.14, 0.005, "StoneAsh", G, normal=(0, 0, 1))

    # ---- walls ----
    colw = "COL_ScriptoriumWalls"
    wx = x0 - cw            # 21.5 west wall centre
    ex = x1 + cw            # 40.5 east wall centre
    sy = y0 - cw            # -47.1 south wall centre
    ny = y1 + cw            # -28.1 north wall centre
    wall_run(b, 'y', wx, y0 - 1.0, y1 + 0.3,
             [(yc - 2.7, yc + 2.7), (POSTER_Y_S, POSTER_Y_N)], 0.0, H, 1.0, "StonePale", G, colw)
    # lintel above the postern doorway (from the arch apex up to the hall wall head)
    b.box((wx, (POSTER_Y_S + POSTER_Y_N) * 0.5, (POSTER_LINTEL_Z + H) * 0.5),
          (1.0, POSTER_Y_N - POSTER_Y_S, H - POSTER_LINTEL_Z), "StonePale", G,
          col=True, col_name=colw)
    # postern doorway arch inside the hall (on the west wall, south of the hub door)
    orn.arch_rib(b, (x0 + 0.06, POSTER_Y_S, 3.15), (x0 + 0.06, POSTER_Y_N, 3.15), 0.85,
                 mat="InkBlack", group="ENV_Arches", thick=0.15, second=True)
    wall_run(b, 'x', sy, x0 - 1.0, x1 + 1.0, [], 0.0, H, 1.0, "StonePale", G, colw)
    wall_run(b, 'x', ny, x0 - 1.0, alc_x1 + 0.8, [(28.4, 33.6)], 0.0, H, 1.0, "StonePale", G, colw)
    wall_run(b, 'y', ex, y0 - 1.0, y1 + 0.5, [(alc_y0 - 0.05, y1 + 0.6)], 0.0, H, 1.0, "StonePale", G, colw)
    # wall above the alcove mouth
    b.box((ex, (alc_y0 + y1) * 0.5 - 0.1, (4.6 + H) * 0.5), (1.0, y1 - alc_y0 + 0.5, H - 4.6), "StonePale", G)
    # alcove walls + vault + floor joints
    wall_run(b, 'x', alc_y0 - 0.4, x1 - 0.4, alc_x1 + 1.0, [], 0.0, 4.9, 0.8, "StoneAsh", G, colw)
    wall_run(b, 'y', alc_x1 + 0.4, alc_y0 - 0.8, y1 + 0.7, [], 0.0, 4.9, 0.8, "StoneAsh", G, colw)
    b.box(((x1 + alc_x1) * 0.5 + 0.2, (alc_y0 - 0.8 + y1 + 0.6) * 0.5, 4.9), (alc_x1 - x1 + 1.4, y1 - alc_y0 + 1.7, 0.6),
          "StoneDark", G)
    # alcove mouth arch
    orn.arch_rib(b, (ex - 0.2, alc_y0 - 0.05, 4.25), (ex - 0.2, y1 + 0.2, 4.25), 0.75,
                 mat="InkBlack", group="ENV_Arches", thick=0.15, second=True)
    # arch at the hub door inside the hall
    orn.arch_rib(b, (x0 + 0.08, yc - 2.7, 5.7), (x0 + 0.08, yc + 2.7, 5.7), 1.7,
                 mat="InkBlack", group="ENV_Arches", thick=0.16, second=True)
    orn.arch_rib(b, (28.4, ny + 0.08, 5.7), (33.6, ny + 0.08, 5.7), 1.7,
                 mat="InkBlack", group="ENV_Arches", thick=0.16, second=True)

    # ---- pilasters + windows ----
    for xx in (24.2, 27.0, 30.0, 33.0, 36.2, 38.6):
        for yy, sg in ((y0 + 0.02, 1), (y1 - 0.02, -1)):
            b.box((xx, yy + sg * 0.18, (H - 1.0) * 0.5), (0.62, 0.36, H - 1.0), "StonePale", G)
            b.box((xx, yy + sg * 0.22, 0.45), (0.82, 0.5, 0.9), "StoneAsh", G)
            b.box((xx, yy + sg * 0.22, H - 0.95), (0.78, 0.46, 0.28), "InkBlack", G)
            b.box((xx, yy + sg * 0.25, H - 1.18), (0.68, 0.42, 0.07), "PaleGold", G)
    # south wall roses (facing north into the hall)
    rose_xy(b, (25.6, y0 + 0.22, 5.5), "N", 2.05, spokes=20, scrolls=10, seed=11)
    rose_xy(b, (34.5, y0 + 0.22, 5.5), "N", 2.05, spokes=20, scrolls=10, seed=13)
    # north wall roses (facing south)
    rose_xy(b, (25.5, y1 - 0.22, 5.6), "S", 1.9, spokes=18, scrolls=9, seed=17)
    rose_xy(b, (37.4, y1 - 0.22, 5.6), "S", 1.9, spokes=18, scrolls=9, seed=19)
    # east wall rose above the alcove approach
    rose_xy(b, (x1 - 0.22, yc, 5.9), "W", 1.85, spokes=18, scrolls=9, seed=23)
    # west wall roses flanking the hub door (higher up)
    rose_xy(b, (x0 + 0.22, yc - 3.9, 6.1), "E", 1.35, spokes=14, scrolls=7, seed=29)
    rose_xy(b, (x0 + 0.22, yc + 5.4, 6.1), "E", 1.35, spokes=14, scrolls=7, seed=31)
    # vines on the south / north walls
    for xs, yy, nrm, ln, zz, hh, wv in ((22.6, y0 + 0.2, 1, 3.4, 1.2, 2.4, 1.3), (29.4, y0 + 0.2, 1, 3.6, 3.3, 2.2, 1.1),
                                        (36.2, y0 + 0.2, 1, 2.8, 1.2, 2.2, 1.2), (23.0, y1 - 0.2, -1, 2.6, 1.2, 2.2, 1.2),
                                        (35.2, y1 - 0.2, -1, 3.0, 3.2, 2.0, 1.1), (37.6, y1 - 0.2, -1, 2.2, 1.2, 2.2, 1.2)):
        wall_vine_on_line(b, (xs, yy, zz), (1, 0, 0), (0, 0, 1), (0, nrm, 0), ln, hh, flip=1, waves=wv,
                          curls=2, curl_r=0.48)

    # ---- pillars (one collapsed by ruin) ----
    pillars = [(26.5, y0 + 3.8), (31.0, y0 + 3.8), (35.5, y0 + 3.8),
               (26.5, y1 - 3.8), (31.0, y1 - 3.8), (35.5, y1 - 3.8)]
    for i, (px, py) in enumerate(pillars):
        if i == 2:
            # broken stump + rubble
            orn.gothic_column(b, (px, py, 0.0), 2.3, 0.58, group="ENV_ScriptoriumColumns",
                              col_name="COL_ScriptoriumColumns", seg=10, capital=False)
            b.cone_between((px, py, 2.25), (px + 0.12, py - 0.1, 3.0), 0.5, "StonePale", "ENV_ScriptoriumColumns", seg=7)
            for (dx, dy, r, mat) in ((0.95, 0.4, 0.42, "StonePale"), (-0.7, -0.75, 0.36, "StoneAsh"),
                                     (0.2, -1.1, 0.3, "StonePale"), (1.3, -0.5, 0.28, "StoneAsh"),
                                     (-0.9, 0.5, 0.25, "StoneAsh")):
                b.sphere((px + dx, py + dy, r * 0.55), r, mat, "ENV_Rubble", u=8, v=5, scale=(1.15, 0.9, 0.72))
                col_tube(b, "COL_ScriptoriumRubble", (px + dx, py + dy, 0.0), (px + dx, py + dy, r), r * 0.8, seg=6)
        else:
            orn.gothic_column(b, (px, py, 0.0), H, 0.58, group="ENV_ScriptoriumColumns",
                              col_name="COL_ScriptoriumColumns", seg=10)
            b.torus((px, py, H - 0.15), 0.95, 0.11, "InkBlack", "ENV_ScriptoriumColumns", seg_major=8, seg_minor=5)
            # springing ribs toward the long walls
            for sgn_y in (-1, 1):
                y_wall = y0 if sgn_y < 0 else y1
                p1 = Vector((px, y_wall + (-sgn_y) * 0.05, 6.7))
                orn.arch_rib(b, (px, py, 7.2), p1, 0.95, mat="InkBlack", group="ENV_ScriptoriumRibs",
                             thick=0.13, second=True)
    # crossing ribs between pillar pairs (nave-like vault silhouette)
    for xx in (26.5, 31.0, 35.5):
        orn.arch_rib(b, (xx, y0 + 3.8, 6.6), (xx, y1 - 3.8, 6.6), 2.1,
                     mat="InkBlack", group="ENV_ScriptoriumRibs", thick=0.15, second=True, finial=True)

    # ---- desks, stacks, props ----
    for (dx, dy, yw) in ((25.2, -45.3, 0.0), (28.9, -45.3, 0.0), (36.6, -45.3, 0.0),
                         (24.2, -30.0, PI), (27.0, -30.0, PI), (36.2, -30.0, PI), (39.0, -30.4, PI)):
        _desk(b, G, dx, dy, yw)
    _stack(b, G, 24.9, -46.25, w=2.3, d=0.55, h=3.7)
    _stack(b, G, 36.0, -46.25, w=2.3, d=0.55, h=3.4)
    _stack(b, G, 37.6, -29.35, w=1.9, d=0.55, h=3.3)
    _stack(b, G, 23.0, -35.0 + 1.6, w=2.0, d=0.5, h=3.2, yaw=PI * 0.5)
    for (bx, by, sc, tag) in ((38.6, -36.2, 0.95, "Script"), (38.6, -39.0, 0.95, "Script")):
        brazier_with_col(kit, b, (bx, by, 0.0), scale=sc, tag=tag)
    for (lx, ly) in ((23.9, -43.4), (23.9, -31.9), (38.9, -43.5), (34.2, -29.9)):
        lantern_with_col(kit, b, (lx, ly, 0.0), scale=0.95, height=2.75, tag="Script")
    for (bx, by, yw, st) in ((30.2, y0 + 0.24, 1.0, 2), (34.2, y1 - 0.24, -1.0, 0), (38.2, y1 - 0.24, -1.0, 1)):
        orn.banner(b, (bx, by, 7.2), 1.15, 2.4, group="ENV_Props", normal=(0, yw, 0), style=st)
    # candles near the entrance
    orn.candle_cluster(b, (23.0, -32.7, 0.0), count=5, spread=0.32, seed=4, scale=0.85)
    # reading alcove off the north-east corner: a writing desk, bench and candles
    _desk(b, G, alc_x1 - 0.95, -30.75, yaw=PI * 0.5)
    b.box((42.5, -29.0, 0.30), (1.8, 0.62, 0.60), "StoneAsh", G)
    b.box((42.5, -29.0, 0.64), (1.94, 0.74, 0.08), "StonePale", G)
    col_box(b, "COL_ScriptoriumDesks", (42.5, -29.0, 0.34), (1.86, 0.68, 0.68))
    orn.candle_cluster(b, (alc_x1 - 0.35, -32.7, 0.0), count=5, spread=0.32, seed=23, scale=0.85)
    orn.candle_cluster(b, (41.45, -32.8, 0.0), count=4, spread=0.3, seed=29, scale=0.8)
    rose_xy(b, (alc_x1 - 0.05, -30.6, 3.3), "W", 0.9, spokes=12, scrolls=6, seed=43)
    lantern_with_col(kit, b, (43.7, -32.5, 0.0), scale=0.85, height=2.6, tag="ScriptAlcove")
    # enemy + ambient light
    kit.enemy("Scriptorium", "ghoul", (33.2, -40.4, 0.05))
    kit.light("Moon", (31.0, yc, 7.7), tag="Scriptorium")


# ===========================================================================
# Vestries: ground-level chambers off the loop corridors' outer walls
# ===========================================================================
def _build_vestry(b, kit, side):
    """side=-1 west loop (room extends west), +1 east loop (room extends east)."""
    G = "ENV_VestryWest" if side < 0 else "ENV_VestryEast"
    colw = "COL_VestryWalls"
    x_face = VES_X_OUT - 0.25          # inner face of the vestry outer wall
    y0, y1 = VES_Y0, VES_Y1
    H = VES_H
    tag = "VestryW" if side < 0 else "VestryE"
    mat = "StonePale" if side > 0 else "StoneAsh"
    # ---- floor: bridges the loop wall threshold from the corridor floor ----
    fx0, fx1 = sorted((side * 33.6, side * (VES_X_OUT + 0.15)))
    floor_rect(b, fx0, fx1, y0 - 0.25, y1 + 0.25, -0.016, mat, G,
               col_name="COL_VestryFloors", z_col=0.0)
    # ---- walls ----
    wall_run(b, 'y', side * VES_X_OUT, y0 - 0.25, y1 + 0.25, [], 0.0, H, 0.5, mat, G, colw,
             base_mat="StoneDark", cap_mat="InkBlack", base_h=0.5, cap_h=0.24)
    sx0, sx1 = sorted((side * 34.0, side * (VES_X_OUT + 0.25)))
    for yy in (y0, y1):
        wall_run(b, 'x', yy, sx0, sx1, [], 0.0, H, 0.5, mat, G, colw,
                 base_mat="StoneDark", cap_mat="InkBlack", base_h=0.5, cap_h=0.24)
    # ---- doorway from the loop corridor (gap cut in the loop outer wall) ----
    dy0, dy1 = VES_DOOR
    dx = side * (VES_X_IN + 0.17)
    for yy in (dy0 - 0.28, dy1 + 0.28):
        b.box((dx, yy, 2.2), (0.34, 0.56, 4.4), "StonePale", G)
        b.box((dx + side * 0.02, yy, 4.4 - 0.32), (0.42, 0.74, 0.30), "InkBlack", G)
        b.box((dx + side * 0.04, yy, 4.4 - 0.55), (0.36, 0.66, 0.07), "PaleGold", G)
    orn.arch_rib(b, (dx - side * 0.01, dy0, 3.35), (dx - side * 0.01, dy1, 3.35), 0.95,
                 mat="InkBlack", group="ENV_Arches", thick=0.16, second=True)
    # ---- floor seal + outer-wall rose ----
    cy = (y0 + y1) * 0.5
    cx = side * 37.1
    b.annulus((cx, cy, -0.012), 1.15, 1.4, "InkBlack", G, seg=32)
    b.annulus((cx, cy, -0.012), 1.47, 1.55, "PaleGold", G, seg=32)
    b.annulus((cx, cy, -0.012), 0.48, 0.6, "InkBlack", G, seg=24)
    rose_xy(b, (side * (x_face - 0.03), -19.3, 4.15), "W" if side > 0 else "E", 1.35,
            spokes=16, scrolls=8, seed=61 + side)
    # ---- wall vines + banners ----
    wall_vine_on_line(b, (side * 35.1, y0 + 0.27, 1.2), (side, 0, 0), (0, 0, 1), (0, 1, 0),
                      3.4, 2.3, flip=1, waves=1.3, curls=2, curl_r=0.44)
    wall_vine_on_line(b, (side * 36.1, y1 - 0.27, 1.2), (side, 0, 0), (0, 0, 1), (0, -1, 0),
                      3.0, 2.3, flip=1, waves=1.2, curls=2, curl_r=0.44)
    wall_vine_on_line(b, (side * (x_face - 0.02), -23.1, 1.2), (0, 1, 0), (0, 0, 1),
                      (-side, 0, 0), 2.0, 2.2, flip=1, waves=1.1, curls=2, curl_r=0.4)
    wall_vine_on_line(b, (side * (x_face - 0.02), -17.6, 1.2), (0, 1, 0), (0, 0, 1),
                      (-side, 0, 0), 1.9, 2.2, flip=1, waves=1.1, curls=1, curl_r=0.4)
    orn.banner(b, (side * 38.1, y1 - 0.29, 5.2), 1.05, 2.2, group="ENV_Props",
               normal=(0, -1, 0), style=0 if side > 0 else 1)
    orn.banner(b, (side * 38.2, y0 + 0.29, 5.2), 1.05, 2.2, group="ENV_Props",
               normal=(0, 1, 0), style=1 if side > 0 else 0)
    # ---- overhead ribs ----
    for yy in (-21.8, -19.0, -16.2):
        orn.arch_rib(b, (side * 34.55, yy, 5.0), (side * (x_face - 0.07), yy, 5.0), 1.3,
                     mat="InkBlack", group="ENV_Arches", thick=0.14, second=True, finial=False)
    # ---- credence table against the outer wall ----
    tx = side * 38.95
    b.box((tx, -19.3, 0.06), (1.02, 2.9, 0.12), "StoneAsh", G)
    b.box((tx, -19.3, 0.52), (0.86, 2.62, 0.86), "StoneDark", G)
    b.box((tx, -19.3, 1.03), (1.08, 2.98, 0.14), "StonePale", G)
    b.box((tx, -19.3, 0.97), (1.12, 3.04, 0.05), "PaleGold", G)
    col_box(b, "COL_VestryProps", (tx, -19.3, 0.56), (1.05, 2.95, 1.12))
    orn.candle_cluster(b, (tx, -20.0, 1.11), count=5, spread=0.32, seed=31 + side, scale=0.9)
    orn.candle_cluster(b, (tx, -18.55, 1.11), count=5, spread=0.32, seed=37 - side, scale=0.9)
    b.cylinder_between((tx, -19.3, 1.10), (tx, -19.3, 1.34), 0.16, 0.24, "PaleGold", G, seg=8)
    b.cylinder_between((tx, -19.3, 1.34), (tx, -19.3, 1.46), 0.24, 0.28, "InkBlack", G, seg=8)
    # ---- bench / chest / props ----
    b.box((side * 35.35, -23.25, 0.4), (1.6, 0.62, 0.8), "StoneAsh", G)
    b.box((side * 35.35, -23.25, 0.84), (1.7, 0.72, 0.08), "StonePale", G)
    col_box(b, "COL_VestryProps", (side * 35.35, -23.25, 0.44), (1.66, 0.68, 0.88))
    b.box((side * 36.75, -15.75, 0.28), (1.9, 0.58, 0.56), "StoneAsh", G)
    b.box((side * 36.75, -15.75, 0.6), (2.02, 0.7, 0.08), "StonePale", G)
    col_box(b, "COL_VestryProps", (side * 36.75, -15.75, 0.32), (1.96, 0.64, 0.64))
    lantern_with_col(kit, b, (side * 35.3, -16.0, 0.0), scale=0.9, height=2.8, tag=tag,
                     col_name="COL_VestryProps")
    brazier_with_col(kit, b, (side * 38.6, -22.75, 0.0), scale=0.9, tag=tag,
                     col_name="COL_VestryProps")
    kit.light("Moon", (side * 37.0, -19.5, 4.9), tag=tag)


# ===========================================================================
# Loop corridors: wing north wall -> Atrium west / east gates
# ===========================================================================
def _loop_walls_and_floor(b, G, xc, side, tag, kit):
    """side=-1 west loop, +1 east loop. xc = vertical corridor centre x."""
    colf = "COL_LoopWalls"
    zt = LOOP_H
    x_w_in = xc - LOOP_HALF
    x_e_in = xc + LOOP_HALF
    # floors (collision + visual)
    if side < 0:
        floor_rect(b, x_w_in - 0.3, x_e_in + 0.3, -27.3, -5.2, -0.014, "StoneAsh", G,
                   col_name="COL_LoopWestFloor", z_col=0.0)
        floor_rect(b, x_w_in - 0.3, -18.35, -10.8, -5.2, -0.014, "StoneAsh", G,
                   col_name="COL_LoopWestFloor", z_col=0.0)
        # walls (the outer west wall has the vestry doorway)
        wall_run(b, 'y', xc - LOOP_HALF - 0.4, -27.5, LOOP_Y - LOOP_HALF, [VES_DOOR], 0.0, zt, 0.8, "StoneAsh", G, colf)
        wall_run(b, 'y', xc + LOOP_HALF + 0.4, -27.5, LOOP_Y + LOOP_HALF + 0.4, [], 0.0, zt, 0.8, "StoneAsh", G, colf)
        wall_run(b, 'x', LOOP_Y + LOOP_HALF + 0.4, x_w_in - 0.8, -19.15, [], 0.0, zt, 0.8, "StoneAsh", G, colf)
        wall_run(b, 'x', LOOP_Y - LOOP_HALF - 0.4, x_w_in - 0.8, x_e_in + 0.8, [], 0.0, zt, 0.8, "StoneAsh", G, colf)
    else:
        floor_rect(b, x_w_in - 0.3, x_e_in + 0.3, -27.3, -5.2, -0.014, "StonePale", G,
                   col_name="COL_LoopEastFloor", z_col=0.0)
        floor_rect(b, 18.35, x_e_in + 0.3, -10.8, -5.2, -0.014, "StonePale", G,
                   col_name="COL_LoopEastFloor", z_col=0.0)
        # walls (the outer east wall has the vestry doorway)
        wall_run(b, 'y', xc - LOOP_HALF - 0.4, -27.5, LOOP_Y - LOOP_HALF, [], 0.0, zt, 0.8, "StonePale", G, colf)
        wall_run(b, 'y', xc + LOOP_HALF + 0.4, -27.5, LOOP_Y + LOOP_HALF + 0.4, [VES_DOOR], 0.0, zt, 0.8, "StonePale", G, colf)
        wall_run(b, 'x', LOOP_Y + LOOP_HALF + 0.4, 19.15, x_e_in + 0.8, [], 0.0, zt, 0.8, "StonePale", G, colf)
        wall_run(b, 'x', LOOP_Y - LOOP_HALF - 0.4, x_w_in - 0.8, x_e_in + 0.8, [], 0.0, zt, 0.8, "StonePale", G, colf)
    # lintel + cap over each vestry doorway (keeps the loop wall's height/line)
    vx = xc + (LOOP_HALF + 0.4) * side
    vym = (VES_DOOR[0] + VES_DOOR[1]) * 0.5
    b.box((vx, vym, 4.4 + (zt - 4.4) * 0.5), (0.8, VES_DOOR[1] - VES_DOOR[0], zt - 4.4),
          "StonePale" if side > 0 else "StoneAsh", G, col=True, col_name=colf)
    b.box((vx, vym, zt + 0.11), (0.96, VES_DOOR[1] - VES_DOOR[0] + 0.2, 0.26),
          "InkBlack", G)
    # ink runner inlays
    b.plane_strip((0, 0, -0.014), (1, 0, 0), (0, 1, 0), (xc - 0.1, -26.4), (xc - 0.1, -11.0), 0.14, 0.006,
                  "InkBlack", G, normal=(0, 0, 1))
    b.plane_strip((0, 0, -0.014), (1, 0, 0), (0, 1, 0), (xc - 0.1, -8.1), (xc + 0.1, -8.1), 0.14, 0.006,
                  "InkBlack", G, normal=(0, 0, 1))
    # transverse arch ribs
    hx0 = min(xc, -19.6) if side < 0 else 19.6
    hx1 = max(xc, -19.6) if side < 0 else xc
    for xx in (-29.4, -25.8, -22.2) if side < 0 else (29.4, 25.8, 22.2):
        orn.arch_rib(b, (xx, LOOP_Y - LOOP_HALF - 0.3, zt - 0.75), (xx, LOOP_Y + LOOP_HALF + 0.3, zt - 0.75),
                     1.35, mat="InkBlack", group="ENV_Arches", thick=0.15, second=True)
    for yy in (-24.6, -20.8, -17.0, -13.4):
        orn.arch_rib(b, (xc - LOOP_HALF - 0.3, yy, zt - 0.75), (xc + LOOP_HALF + 0.3, yy, zt - 0.75),
                     1.35, mat="InkBlack", group="ENV_Arches", thick=0.15, second=True)
    # gate arch where the corridor meets the atrium wall
    gx = -19.0 if side < 0 else 19.0
    orn.arch_rib(b, (gx, LOOP_Y - LOOP_HALF - 0.15, 5.4), (gx, LOOP_Y + LOOP_HALF + 0.15, 5.4), 1.6,
                 mat="InkBlack", group="ENV_Arches", thick=0.17, second=True)
    # vines: horizontal corridor walls (north wall face at y = LOOP_Y+LOOP_HALF, south wall face at LOOP_Y-LOOP_HALF)
    ys_n = LOOP_Y + LOOP_HALF + 0.02
    ys_s = LOOP_Y - LOOP_HALF - 0.02
    for xs, yy, nrm, ln, zz, hh, wv in ((20.6, ys_n, -1, 3.6, 1.15, 2.3, 1.3), (26.6, ys_s, 1, 3.4, 1.1, 2.2, 1.2),
                                        (23.2, ys_s, 1, 3.0, 3.4, 2.0, 1.1)):
        wall_vine_on_line(b, (xs, yy, zz), (1, 0, 0), (0, 0, 1), (0, nrm, 0), ln, hh, flip=1, waves=wv,
                          curls=2, curl_r=0.46)
    # vertical corridor walls
    for yv, sg in ((-25.4, 1), (-14.6, -1)):
        wall_vine_on_line(b, (x_w_in - 0.02, yv, 1.15), (0, 1, 0), (0, 0, 1), (1, 0, 0), 2.8, 2.2,
                          flip=1, waves=1.2, curls=1, curl_r=0.42)
        wall_vine_on_line(b, (x_e_in + 0.02, yv + 2.6 * sg, 3.3), (0, -sg, 0), (0, 0, 1), (-1, 0, 0), 2.8, 2.2,
                          flip=1, waves=1.2, curls=1, curl_r=0.42)
    # banners
    for xx, yy, nrm in ((-24.6, ys_n, -1), (-21.4, ys_s, 1), (24.2, ys_n, -1), (27.0, ys_s, 1)):
        orn.banner(b, (xx, yy + nrm * 0.05, 5.2), 1.2, 2.4, group="ENV_Props", normal=(0, nrm, 0), style=2)
    # props (small, kept within 0.7 m of walls)
    brazier_with_col(kit, b, (-29.6, LOOP_Y + LOOP_HALF + 0.05 - 0.62, 0.0), scale=0.85, tag=tag)
    brazier_with_col(kit, b, (-22.4, LOOP_Y - LOOP_HALF - 0.05 + 0.62, 0.0), scale=0.85, tag=tag)
    brazier_with_col(kit, b, (29.6, LOOP_Y - LOOP_HALF - 0.05 + 0.62, 0.0), scale=0.85, tag=tag)
    brazier_with_col(kit, b, (22.4, LOOP_Y + LOOP_HALF + 0.05 - 0.62, 0.0), scale=0.85, tag=tag)
    lantern_with_col(kit, b, (xc - LOOP_HALF - 0.05 + 0.55, -23.0, 0.0), scale=0.9, height=2.7, tag=tag,
                     col_name="COL_Props")
    lantern_with_col(kit, b, (xc + LOOP_HALF + 0.05 - 0.55, -15.8, 0.0), scale=0.9, height=2.7, tag=tag,
                     col_name="COL_Props")
    lantern_with_col(kit, b, (-25.4 if side < 0 else 25.4, LOOP_Y + LOOP_HALF + 0.05 - 0.55, 0.0), scale=0.9,
                     height=2.7, tag=tag, col_name="COL_Props")
    # a hanging moon light in the corridor
    kit.light("Moon", (xc, LOOP_Y, 5.4), tag=tag)
    # the vestry chamber off this loop's outer wall
    _build_vestry(b, kit, side)


def build_loops(b, kit):
    _loop_walls_and_floor(b, "ENV_LoopWest", -31.0, -1, "LoopW", kit)
    _loop_walls_and_floor(b, "ENV_LoopEast", 31.0, 1, "LoopE", kit)
