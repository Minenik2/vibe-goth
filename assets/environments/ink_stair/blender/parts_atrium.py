"""Rosewheel Atrium: ground ring, abyss, dais, twin spiral stairs, upper
gallery and the north landing corridor."""
import math
from mathutils import Vector
from builder import TAU, PI, D2R
import ornaments as orn
from ink_layout import *
from ink_deco import (wall_rose, rose_xy, wall_vine_on_arc, wall_vine_on_line, arc_pilaster,
                      arc_gate_arch, gate_arch_line, brazier_with_col, lantern_with_col,
                      col_tube)


def _gate_deg(center_deg, half_width, radius):
    return gate_span(center_deg, half_width, radius)


# ===========================================================================
# Ground ring, abyss, dais, bridges, wall
# ===========================================================================
def build_atrium_ground(b, kit):
    G = "ENV_Atrium"
    C = ATR_C
    R = ATR_R
    H = ATR_H
    cx, cy = C
    dg = math.degrees(math.asin(ATR_GATE_HALF / R))
    dn = math.degrees(math.asin(COR_X_OUT / R))

    # ---- circular wall (three ground gates + north gallery mouth) ----
    # The north wall is split around the gallery corridor mouth (90 +- dn);
    # below the gallery floor the rose-window wall stays solid, and the lintel
    # above (z 19.5 .. 21) keeps the tall north archway framed.
    arcs = [(dg, 90.0 - dn), (90.0 + dn, 180.0 - dg),
            (180.0 + dg, 270.0 - dg), (270.0 + dg, 360.0 - dg)]
    for a0, a1 in arcs:
        arc_wall(b, C, R, a0, a1, 0.0, H, ATR_WALL, "StonePale", G,
                 col_name="COL_AtriumWalls", seg_per_deg=0.3)
    # lower wall below the gallery floor across the mouth (carries the north rose)
    arc_wall(b, C, R, 90.0 - dn, 90.0 + dn, 0.0, GAL_Z, ATR_WALL, "StonePale", G,
             col_name="COL_AtriumWalls", seg_per_deg=0.6, trim=False)
    # lintel over the north gallery mouth (z 19.5 .. 21)
    arc_wall(b, C, R, 90.0 - dn, 90.0 + dn, 19.5, H, ATR_WALL, "StonePale", G,
             col_name="COL_AtriumWalls", seg_per_deg=0.8, trim=False)

    # ---- ring floor, dais floor, bridges ----
    floor_annulus(b, C, ABYSS_R1, R + 0.45, -0.012, "StoneAsh", G,
                  col_name="COL_AtriumRing", z_col=0.0, seg=120, col_seg=84)
    col_disc(b, "COL_AtriumDais", C, ABYSS_R0, 0.0, seg=48)
    b.disc((cx, cy, -0.006), ABYSS_R0, "StoneParchment", G, seg=56)
    b.annulus((cx, cy, -0.002), ABYSS_R0 - 0.42, ABYSS_R0 - 0.24, "InkBlack", G, seg=64)
    b.annulus((cx, cy, -0.002), 3.2, 3.3, "PaleGold", G, seg=64)
    for k in range(24):
        a = TAU * k / 24 + TAU / 48.0
        b.plane_strip((cx, cy, -0.006), (1, 0, 0), (0, 1, 0),
                      (math.cos(a) * 0.5, math.sin(a) * 0.5),
                      (math.cos(a) * (ABYSS_R0 - 0.5), math.sin(a) * (ABYSS_R0 - 0.5)),
                      0.08, 0.006, "InkBlack", G, normal=(0, 0, 1))
    orn.ring_scroll_band(b, (cx, cy, -0.004), 1.7, -0.0, 10, 0.9, group=G, mat="InkBlack")
    for k in range(4):
        a = TAU * k / 4 + TAU / 8.0
        b.disc((cx + math.cos(a) * 2.5, cy + math.sin(a) * 2.5, -0.003), 0.42,
               "StoneIvory", G, seg=12)
        b.disc((cx + math.cos(a) * 2.5, cy + math.sin(a) * 2.5, -0.001), 0.2,
               "InkBlack", G, seg=10)
        b.disc((cx + math.cos(a) * 2.5, cy + math.sin(a) * 2.5, 0.0), 0.09,
               "PaleGold", G, seg=8)

    # abyss shaft visuals
    b.disc((cx, cy, -23.0), 8.0, "VoidBlack", G, seg=36)
    b.arc_wall(C, ABYSS_R1 + 0.12, 0.0, TAU, -23.0, -0.03, 0.14, "StoneDark", G,
               seg_per_deg=1.5, bottom=False, top=False)
    b.arc_wall(C, ABYSS_R0 - 0.12, 0.0, TAU, -23.0, -0.03, 0.14, "InkBlack", G,
               seg_per_deg=1.5, bottom=False, top=False)
    for i in range(10):
        zz = -2.5 - i * 2.2
        b.torus((cx, cy, zz), ABYSS_R1 + 0.02, 0.05, "VoidBlack" if i % 2 else "InkBlack", G, seg_major=40, seg_minor=4)

    # decorative ring inlays on the ground annulus
    b.annulus((cx, cy, -0.008), 6.6, 7.05, "StonePale", G, seg=72)
    b.annulus((cx, cy, -0.008), 8.75, 8.93, "InkBlack", G, seg=72)
    b.annulus((cx, cy, -0.008), 9.0, 9.08, "PaleGold", G, seg=72)
    b.annulus((cx, cy, -0.008), 16.6, 17.25, "StoneDark", G, seg=84)
    b.annulus((cx, cy, -0.006), 16.45, 16.55, "InkBlack", G, seg=84)
    orn.ring_scroll_band(b, (cx, cy, -0.006), 8.1, -0.0, 20, 1.1, group=G, mat="InkBlack")
    for k in range(48):
        a = TAU * k / 48
        if k % 4 == 0:
            continue
        r0, r1 = (9.4, 10.0) if k % 2 else (15.2, 16.0)
        b.plane_strip((cx, cy, -0.010), (1, 0, 0), (0, 1, 0),
                      (math.cos(a) * r0, math.sin(a) * r0),
                      (math.cos(a) * r1, math.sin(a) * r1),
                      0.07, 0.006, "InkBlack", G, normal=(0, 0, 1))

    # ---- four cardinal bridges over the abyss ----
    for k in range(4):
        ang = k * 90.0
        if ang == 0.0:
            x0, x1, y0, y1 = ABYSS_R1, 4.6, -8.0 - 1.25, -8.0 + 1.25
            xa, xb, ya, yb = 4.4, 6.65, -8.0 - 1.2, -8.0 + 1.2
        elif ang == 90.0:
            xa, xb, ya, yb = -1.2, 1.2, -8.0 + 4.4, -8.0 + 6.65
        elif ang == 180.0:
            xa, xb, ya, yb = -6.65, -4.4, -8.0 - 1.2, -8.0 + 1.2
        else:
            xa, xb, ya, yb = -1.2, 1.2, -8.0 - 6.65, -8.0 - 4.4
        b.box(((xa + xb) * 0.5, (ya + yb) * 0.5, -0.2), (xb - xa, yb - ya, 0.39),
              "StoneIvory", G)
        col_rect(b, "COL_AtriumBridges", xa, xb, ya, yb, 0.0)
        # thin ink border inlay on the bridge deck
        b.quad((xa, ya, 0.0), (xb, ya, 0.0), (xb, yb, 0.0), (xa, yb, 0.0), "StoneIvory", G)
        if ang in (0.0, 180.0):
            for yy in (ya + 0.18, yb - 0.18):
                b.plane_strip((0, 0, 0.0), (1, 0, 0), (0, 1, 0), (xa + 0.1, yy), (xb - 0.1, yy),
                              0.1, 0.006, "InkBlack", G, normal=(0, 0, 1))
        else:
            for xx in (xa + 0.18, xb - 0.18):
                b.plane_strip((0, 0, 0.0), (1, 0, 0), (0, 1, 0), (xx, ya + 0.1), (xx, yb - 0.1),
                              0.1, 0.006, "InkBlack", G, normal=(0, 0, 1))

    # ---- gate arches ----
    for cdeg, half, rise in ((270.0, ATR_GATE_HALF, 2.3), (180.0, ATR_GATE_HALF, 2.3),
                             (0.0, ATR_GATE_HALF, 2.3)):
        a_lo, a_hi = _gate_deg(cdeg, half, R)
        arc_gate_arch(b, C, R - 0.06, a_lo, a_hi, ATR_GATE_H, rise, jamb_mat="StoneAsh")
    # smaller arch framing the north gallery mouth
    arc_gate_arch(b, C, R - 0.06, 90.0 - dn, 90.0 + dn, 19.5, 1.05, z_jamb0=14.5, jamb=False)

    # ---- pilasters, rose windows, vines ----
    for ad in (22.0, 54.0, 126.0, 158.0, 202.0, 238.0, 302.0, 338.0):
        arc_pilaster(b, C, R, ad, 0.0, H - 0.6, w=0.86, depth=0.4, mat="StonePale")
    # south wall rose (above the gate, facing north into the atrium)
    orn.rose_window(b, (0.0, -26.0 + 0.16, 12.9), (1, 0, 0), (0, 0, 1), (0, 1, 0), 4.0,
                    group="ENV_RoseWheels", spokes=24, scrolls=12, seed=2)
    # east / west roses
    for sgn, face in ((-1, 1), (1, -1)):
        orn.rose_window(b, (sgn * (R - 0.16), -8.0, 15.3), (0, -face, 0), (0, 0, 1), (face, 0, 0), 3.25,
                        group="ENV_RoseWheels", spokes=20, scrolls=10, seed=5 + sgn)
    # north rose window: centre (0, 9.85, 8.2) facing south, R 5.6 (under gallery level)
    orn.rose_window(b, (0.0, 10.0 - 0.16, 8.0), (-1, 0, 0), (0, 0, 1), (0, -1, 0), 5.35,
                    group="ENV_RoseWheels", spokes=32, scrolls=16, seed=7, moon_glass=True,
                    outer_thorns=28)
    # ring of small rose medallions high on the diagonal piers
    for ad in (42.0, 138.0, 222.0, 318.0):
        wall_rose(b, C, R, ad, 17.0, 1.5, spokes=14, scrolls=7, seed=int(ad))

    # ink vines climbing the wall arcs
    vine_arcs = [(30.0, 5.6, 1.3, 2.8, 1.5), (66.0, 5.0, 3.4, 2.4, 1.2), (112.0, 4.6, 1.4, 2.6, 1.4),
                 (142.0, 5.4, 3.8, 2.2, 1.1), (214.0, 5.2, 1.3, 2.7, 1.4), (244.0, 4.8, 3.2, 2.2, 1.1),
                 (296.0, 5.0, 1.3, 2.6, 1.4), (326.0, 5.2, 3.2, 2.4, 1.2), (12.0, 4.4, 5.2, 2.2, 1.0),
                 (168.0, 4.6, 5.4, 2.2, 1.0)]
    for ad, ln, zz, hh, wv in vine_arcs:
        wall_vine_on_arc(b, C, R, ad, zz, ln, hh, flip=1, waves=wv, curls=2, curl_r=0.55)

    # ---- braziers & lanterns on the ring ----
    for ad in (207.0, 243.0, 297.0, 333.0):
        px, py = polar(C, 16.9, ad)
        brazier_with_col(kit, b, (px, py, 0.0), scale=0.95, tag="Atrium")
    for ad in (30.0, 60.0, 120.0, 150.0):
        px, py = polar(C, 17.0, ad)
        lantern_with_col(kit, b, (px, py, 0.0), arm=0.75, arm_dir=(-math.cos(ad * D2R), -math.sin(ad * D2R)),
                         scale=1.05, height=3.0, tag="Atrium")
    b.annulus((cx, cy, -0.004), 16.25, 16.42, "StoneAsh", G, seg=84)

    # ---- the Vigil shrine on the dais (checkpoint) ----
    sx, sy = 0.0, -9.2
    b.cylinder_between((sx, sy, 0.0), (sx, sy, 0.34), 1.55, 1.42, "StoneAsh", G, seg=10)
    b.cylinder_between((sx, sy, 0.34), (sx, sy, 0.62), 1.18, 1.05, "StonePale", G, seg=10)
    b.torus((sx, sy, 0.64), 1.02, 0.07, "PaleGold", G, seg_major=20, seg_minor=5)
    b.cylinder_between((sx, sy, 0.62), (sx, sy, 0.95), 0.72, 0.55, "InkBlack", G, seg=8)
    b.cylinder_between((sx, sy, 0.95), (sx, sy, 2.7), 0.34, 0.22, "StoneIvory", G, seg=10)
    for zz, rr in ((1.25, 0.36), (1.9, 0.3)):
        b.torus((sx, sy, zz), rr, 0.055, "PaleGold", G, seg_major=14, seg_minor=5)
    b.cylinder_between((sx, sy, 2.7), (sx, sy, 2.86), 0.22, 0.55, "InkBlack", G, seg=8)
    b.torus((sx, sy, 2.88), 0.55, 0.06, "PaleGold", G, seg_major=16, seg_minor=5)
    # gothic cage around a pale flame orb
    for k in range(4):
        a = TAU * k / 4 + PI / 4
        b.cone_between((sx + math.cos(a) * 0.46, sy + math.sin(a) * 0.46, 2.9),
                       (sx + math.cos(a) * 0.2, sy + math.sin(a) * 0.2, 4.15), 0.07, "InkBlack", G, seg=4)
    b.sphere((sx, sy, 3.5), 0.36, "RelicGlow", G, u=12, v=8)
    b.torus((sx, sy, 3.5), 0.56, 0.035, "PaleGold", G, normal=(0, 1, 0), seg_major=20, seg_minor=5)
    b.torus((sx, sy, 3.5), 0.56, 0.035, "PaleGold", G, normal=(1, 0, 0), seg_major=20, seg_minor=5)
    # four ink wings / crescents around the plinth
    for k in range(4):
        a = TAU * k / 4
        for sgn in (-1, 1):
            base = Vector((sx + math.cos(a) * 1.2, sy + math.sin(a) * 1.2, 0.62))
            tip = base + Vector((math.cos(a) * 0.9 - math.sin(a) * sgn * 0.9,
                                 math.sin(a) * 0.9 + math.cos(a) * sgn * 0.9, 1.55))
            midp = base.lerp(tip, 0.5) + Vector((math.cos(a) * 0.2, math.sin(a) * 0.2, 0.2))
            orn.ribbon_blade(b, [base, midp, tip], [0.24, 0.3, 0.02], 0.1,
                             normal=(-math.sin(a), math.cos(a), 0.0), mat="InkBlack", group=G, thorns=3,
                             thorn_len=0.36, thorn_radius=0.06, thorn_side=sgn)
    col_tube(b, "COL_VigilShrine", (sx, sy, 0.0), (sx, sy, 3.0), 1.5, seg=12)
    # candles on the east side of the dais
    lp = polar(C, 7.7, 20.0)
    orn.candle_cluster(b, (lp[0] + 0.45, lp[1] + 0.35, 0.0), count=5, spread=0.34, seed=9, scale=0.85)
    kit.checkpoint((0.0, -7.4, 0.06), "Dais")
    kit.light("Moon", (0.0, -8.0, 19.2), tag="Atrium")
    kit.light("Moon", (0.0, 5.5, 8.0), tag="NorthRose")
    kit.light("Relic", (sx, sy, 3.5), tag="Vigil")


# ===========================================================================
# Twin spiral stairs + gallery + north landing
# ===========================================================================
def _build_landing_chamber(b, kit, sgn):
    """Gallery-level chamber flanking the north landing corridor.

    `sgn` = +1 east chamber, -1 west chamber.  It opens to the corridor through
    LCH_DOOR_Y and to the maze's south row through LCH_MAZE_DOOR_W/E."""
    G = "ENV_LandingChambers"
    colw = "COL_LandingChamberWalls"
    z0 = GAL_Z
    z1 = GAL_Z + LCH_H
    x_in = LCH_X_IN          # corridor wall outer face
    x_out = LCH_X_OUT        # chamber outer wall centre
    x_face = x_out - 0.25    # outer wall interior face
    y_s = LCH_Y_S
    y_n = LCH_Y_N
    mat = "StoneAsh"
    tag = "ChamberE" if sgn > 0 else "ChamberW"
    # ---- floor (runs from the corridor edge across the threshold) ----
    if sgn > 0:
        fx0, fx1 = COR_X_OUT, x_out
    else:
        fx0, fx1 = -x_out, -COR_X_OUT
    floor_rect(b, fx0, fx1, y_s - 0.25, y_n - 0.225, GAL_Z - 0.004, "StoneDark", G,
               col_name="COL_LandingChambers", z_col=GAL_Z)
    # ink runner from the corridor door toward the maze side
    b.plane_strip((0, 0, GAL_Z - 0.004), (1, 0, 0), (0, 1, 0),
                  (sgn * (x_in + 0.9), 12.9), (sgn * (x_in + 0.9), 17.4), 0.12, 0.006,
                  "InkBlack", G, normal=(0, 0, 1))
    # floor seal at the chamber centre
    ccx, ccy = sgn * (x_in + x_face) * 0.5, 15.1
    b.annulus((ccx, ccy, GAL_Z - 0.002), 1.05, 1.3, "InkBlack", G, seg=32)
    b.annulus((ccx, ccy, GAL_Z - 0.002), 1.36, 1.44, "PaleGold", G, seg=32)
    b.annulus((ccx, ccy, GAL_Z - 0.002), 0.42, 0.52, "InkBlack", G, seg=24)
    # ---- walls: south wall + outer wall (maze south wall closes the north) ----
    sx0, sx1 = sorted((sgn * COR_X_OUT, sgn * (x_out + 0.25)))
    wall_run(b, 'x', y_s, sx0, sx1, [], z0, z1, 0.5, mat, G, colw,
             base_mat="StoneDark", cap_mat="InkBlack", base_h=0.45, cap_h=0.22)
    wall_run(b, 'y', sgn * x_out, y_s - 0.25, y_n, [], z0, z1, 0.5, mat, G, colw,
             base_mat="StoneDark", cap_mat="InkBlack", base_h=0.45, cap_h=0.22)
    # ---- doorway arch from the landing corridor ----
    ddy0, ddy1 = LCH_DOOR_Y
    for yy in (ddy0 - 0.28, ddy1 + 0.28):
        b.box((sgn * (x_in + 0.17), yy, z0 + LCH_H * 0.5), (0.34, 0.56, LCH_H), "StonePale", G)
        b.box((sgn * (x_in + 0.19), yy, z1 - 0.32), (0.42, 0.74, 0.30), "InkBlack", G)
        b.box((sgn * (x_in + 0.21), yy, z1 - 0.55), (0.36, 0.66, 0.07), "PaleGold", G)
    orn.arch_rib(b, (sgn * (x_in + 0.16), ddy0, z0 + 2.95), (sgn * (x_in + 0.16), ddy1, z0 + 2.95),
                 0.8, mat="InkBlack", group="ENV_Arches", thick=0.16, second=True)
    # ---- doorway arch from the maze ----
    mdy0, mdy1 = LCH_MAZE_DOOR_E if sgn > 0 else LCH_MAZE_DOOR_W
    for xx in (mdy0 - 0.26, mdy1 + 0.26):
        b.box((xx, y_n - 0.225 - 0.16, z0 + LCH_H * 0.5), (0.52, 0.32, LCH_H), "StonePale", G)
        b.box((xx, y_n - 0.225 - 0.18, z1 - 0.32), (0.70, 0.40, 0.30), "InkBlack", G)
    orn.arch_rib(b, (mdy0, y_n - 0.225 - 0.14, z0 + 2.95), (mdy1, y_n - 0.225 - 0.14, z0 + 2.95),
                 0.8, mat="InkBlack", group="ENV_Arches", thick=0.16, second=True)
    # overhead ribs across the chamber
    for yy in (13.6, 16.6):
        orn.arch_rib(b, (sgn * (x_in + 0.06), yy, z0 + 3.45), (sgn * (x_face - 0.05), yy, z0 + 3.45),
                     1.1, mat="InkBlack", group="ENV_Arches", thick=0.14, second=True, finial=False)
    # ---- decoration: outer-wall rose, vines, banner ----
    rose_xy(b, (sgn * (x_face - 0.03), 15.0, z0 + 2.45), "W" if sgn > 0 else "E", 1.05,
            spokes=14, scrolls=7, seed=51 + sgn)
    wall_vine_on_line(b, (sgn * 3.15, y_s + 0.27, z0 + 1.15), (sgn, 0, 0), (0, 0, 1), (0, 1, 0),
                      3.7, 2.25, flip=1, waves=1.4, curls=2, curl_r=0.46)
    wall_vine_on_line(b, (sgn * (x_face - 0.02), 12.9, z0 + 1.2), (0, 1, 0), (0, 0, 1),
                      (-sgn, 0, 0), 3.1, 2.15, flip=1, waves=1.3, curls=2, curl_r=0.44)
    orn.banner(b, (sgn * (x_face - 0.04), 17.05, z0 + 3.45), 1.0, 2.0, group="ENV_Props",
               normal=(-sgn, 0, 0), style=0 if sgn > 0 else 1)
    # ---- corner column + lanterns / brazier (kept clear of the walking line) ----
    orn.gothic_column(b, (sgn * 3.25, 12.9, z0), LCH_H, 0.32, group="ENV_LandingChambers",
                      col_name="COL_LandingChamberProps", seg=8, capital=False)
    lantern_with_col(kit, b, (sgn * 7.6, 13.3, z0), scale=0.9, height=2.7,
                     tag=tag, col_name="COL_LandingChamberProps")
    brazier_with_col(kit, b, (7.7 if sgn > 0 else -3.4, 17.25, z0), scale=0.85,
                     tag=tag, col_name="COL_LandingChamberProps")
    kit.light("Moon", (sgn * 5.7, 15.1, z0 + 4.6), tag=tag)


def stair_treads(b, center, r_in, r_out, a_start_deg, a_end_deg, z_start, z_end, step_deg, mat, group,
                 width=0.075, thickness=0.006):
    total = abs(a_end_deg - a_start_deg)
    n = max(2, int(round(total / step_deg)))
    for k in range(n + 1):
        t = k / n
        a = (a_start_deg + (a_end_deg - a_start_deg) * t) * D2R
        z = z_start + (z_end - z_start) * t
        c, s = math.cos(a), math.sin(a)
        b.plane_strip((center[0], center[1], z + 0.0015), (1, 0, 0), (0, 1, 0),
                      (c * r_in, s * r_in), (c * r_out, s * r_out), width, thickness,
                      mat, group, normal=(0, 0, 1))


def build_atrium_stairs(b, kit):
    C = ATR_C
    G = "ENV_AtriumStairs"

    # ---------------- inner "white" spiral: south -> east -> north ----------------
    b.helix_ramp(C, IN_R0, IN_R1, IN_A0 * D2R, IN_A1 * D2R, 0.0, STAIR_TOP_Z, 0.55,
               "StoneIvory", G, seg=60, col=True, col_name="COL_InnerStair", col_solid=True)
    stair_treads(b, C, IN_R0 + 0.16, IN_R1 - 0.16, IN_A0, IN_A1, 0.0, STAIR_TOP_Z, 2.0,
                 "StoneAsh", G, width=0.07)
    # central gold/ink tread accents every 10 degrees
    for ad in range(-80, 81, 10):
        a = ad * D2R
        t = (ad - IN_A0) / (IN_A1 - IN_A0)
        z = STAIR_TOP_Z * t + 0.004
        c, s = math.cos(a), math.sin(a)
        b.plane_strip((C[0], C[1], z), (1, 0, 0), (0, 1, 0),
                      (c * (IN_R0 + 0.5), s * (IN_R0 + 0.5)),
                      (c * (IN_R1 - 0.5), s * (IN_R1 - 0.5)), 0.05, 0.004,
                      "PaleGold", G, normal=(0, 0, 1))
    # inner stair rails: inner rim (thorns point into the abyss side) & outer rim
    b.helix_rail(C, IN_R0 + 0.11, IN_A0 * D2R, IN_A1 * D2R, 0.0, STAIR_TOP_Z, 0.24, 1.0, 0.0,
                 "InkBlack", "ENV_StairRails", "COL_InnerStairRail", seg=56, band_hi=1.0,
                 spike_every=4.0, spike_len=0.42, spike_side=-1)
    # outer rim rail stops at 81 deg so the mouth into the north landing is clear
    IN_RAIL_END = 81.0
    b.helix_rail(C, IN_R1 - 0.11, IN_A0 * D2R, IN_RAIL_END * D2R, 0.0,
                 STAIR_TOP_Z * (IN_RAIL_END - IN_A0) / (IN_A1 - IN_A0), 0.24, 1.0, 0.0,
                 "InkBlack", "ENV_StairRails", "COL_InnerStairRail", seg=56, band_hi=1.0,
                 spike_every=4.0, spike_len=0.42, spike_side=1)

    # ---------------- outer "black" spiral: NE -> east -> south -> west ----------------
    OUT_A_START = 15.0
    OUT_A_END = -170.0          # = 190 deg; the last 10 deg (180..190) are a flat landing
    b.helix_ramp(C, OUT_R0, OUT_R1, OUT_A_START * D2R, OUT_A_END * D2R, 0.0, STAIR_TOP_Z, 0.62,
               "StoneDark", G, seg=72, col=True, col_name="COL_OuterStair", col_solid=True)
    stair_treads(b, C, OUT_R0 + 0.16, OUT_R1 - 0.16, OUT_A_START, OUT_A_END, 0.0, STAIR_TOP_Z, 1.6,
                 "InkBlack", G, width=0.075)
    for k in range(18):
        ad = OUT_A_START - 10.8 - k * 10.0
        if ad < OUT_A_END:
            break
        t = (OUT_A_START - ad) / (OUT_A_START - OUT_A_END)
        z = STAIR_TOP_Z * t + 0.004
        a = ad * D2R
        c, s = math.cos(a), math.sin(a)
        b.plane_strip((C[0], C[1], z), (1, 0, 0), (0, 1, 0),
                      (c * (OUT_R0 + 0.55), s * (OUT_R0 + 0.55)),
                      (c * (OUT_R1 - 0.55), s * (OUT_R1 - 0.55)), 0.05, 0.004,
                      "PaleGold", G, normal=(0, 0, 1))
    # flat landing (angles 180..190) that hands over to the gallery edge at r = OUT_R0
    sector_floor(b, C, OUT_R0, OUT_R1, STAIR_TOP_Z, 180.0, 190.0, "StoneDark", G,
                 col_name="COL_OuterStairLanding", seg=8)
    stair_treads(b, C, OUT_R0 + 0.16, OUT_R1 - 0.16, 182.0, 188.0, STAIR_TOP_Z, STAIR_TOP_Z, 2.0,
                 "InkBlack", G, width=0.075)
    # rims: both helix rails follow the ramp; the landing gets its own outer rail and a closing spoke
    b.helix_rail(C, OUT_R1 - 0.12, OUT_A_START * D2R, OUT_A_END * D2R, 0.0, STAIR_TOP_Z, 0.26, 1.0, 0.0,
                 "InkBlack", "ENV_StairRails", "COL_OuterStairRail", seg=64, band_hi=1.0,
                 spike_every=4.5, spike_len=0.46, spike_side=1)
    b.helix_rail(C, OUT_R0 + 0.12, OUT_A_START * D2R, OUT_A_END * D2R, 0.0, STAIR_TOP_Z, 0.26, 1.0, 0.0,
                 "InkBlack", "ENV_StairRails", "COL_OuterStairRail", seg=64, band_hi=1.0,
                 spike_every=4.5, spike_len=0.46, spike_side=-1)
    rail_arc(b, C, OUT_R1 - 0.12, 180.0, 190.0, STAIR_TOP_Z, STAIR_TOP_Z, "ENV_StairRails", "InkBlack",
             "COL_OuterStairRail", spike_every=5.0, spike_len=0.42, spike_side=1, col_height=1.2,
             seg_per_deg=1.2)
    sp0 = polar(C, OUT_R0, 180.0)
    sp1 = polar(C, OUT_R1, 180.0)
    rail_spoke(b, (sp0[0], sp0[1], STAIR_TOP_Z), (sp1[0], sp1[1], STAIR_TOP_Z), "ENV_StairRails",
               "InkBlack", "COL_OuterStairRail", col_height=1.2)
    # entry newels at the outer stair's low end
    for rr in (OUT_R0 + 0.14, OUT_R1 - 0.14):
        px, py = polar(C, rr, OUT_A_START)
        b.sphere((px, py, 1.62), 0.2, "PaleGold", "ENV_StairRails", u=8, v=5)
        b.cone_between((px, py, 1.72), (px, py, 2.45), 0.12, "InkBlack", "ENV_StairRails", seg=5)

    # ---------------- upper gallery (90..270 deg) ----------------
    sector_floor(b, C, GAL_R0, GAL_R1, GAL_Z, GAL_A0, GAL_A1, "StonePale", "ENV_Gallery",
                 col_name="COL_GalleryFloor", seg=100)
    # fascia bands
    b.arc_wall(C, GAL_R1 - 0.02, GAL_A0 * D2R, GAL_A1 * D2R, GAL_Z - 0.78, GAL_Z - 0.03, 0.16,
               "InkBlack", "ENV_Gallery", seg_per_deg=0.6, bottom=True, top=False)
    b.arc_wall(C, GAL_R0 - 0.12, GAL_A0 * D2R, GAL_A1 * D2R, GAL_Z - 0.78, GAL_Z - 0.03, 0.16,
               "InkBlack", "ENV_Gallery", seg_per_deg=0.6, bottom=True, top=False)
    # inlaid runner ring on the gallery floor
    b.annulus((C[0], C[1], GAL_Z + 0.004), 12.3, 12.42, "InkBlack", "ENV_Gallery",
              a0=GAL_A0 * D2R, a1=GAL_A1 * D2R, seg=100)
    b.annulus((C[0], C[1], GAL_Z + 0.004), 12.5, 12.56, "PaleGold", "ENV_Gallery",
              a0=GAL_A0 * D2R, a1=GAL_A1 * D2R, seg=100)
    # inner rim rail (full arc)
    rail_arc(b, C, GAL_R0 + 0.02, GAL_A0, GAL_A1, GAL_Z, GAL_Z, "ENV_GalleryRail", "InkBlack",
             "COL_GalleryRail", spike_every=5.0, spike_len=0.42, spike_side=-1, col_height=1.22,
             seg_per_deg=0.8)
    # outer rim rail starts at 99 deg (clear of the landing mouth) and has the
    # gap (180..190 deg) where the black stair's landing meets the gallery
    rail_arc(b, C, GAL_R1 - 0.02, 99.0, 179.1, GAL_Z, GAL_Z, "ENV_GalleryRail",
             "InkBlack", "COL_GalleryRail", spike_every=5.0, spike_len=0.42, spike_side=1,
             col_height=1.22, seg_per_deg=0.8)
    rail_arc(b, C, GAL_R1 - 0.02, 190.9, LOFT_RAIL_GAP_DEG, GAL_Z, GAL_Z, "ENV_GalleryRail",
             "InkBlack", "COL_GalleryRail", spike_every=5.0, spike_len=0.42, spike_side=1,
             col_height=1.22, seg_per_deg=0.8)
    # closing spoke rail at the south end of the gallery
    p0 = polar(C, GAL_R0, GAL_A1)
    p1 = polar(C, GAL_R1, GAL_A1)
    rail_spoke(b, (p0[0], p0[1], GAL_Z), (p1[0], p1[1], GAL_Z), "ENV_GalleryRail", "InkBlack",
               "COL_GalleryRail", col_height=1.22)
    # gallery columns / lantern posts
    for ad in (108.0, 140.0, 205.0, 236.0, 258.0):
        px, py = polar(C, 13.5, ad)
        orn.gothic_column(b, (px, py, GAL_Z), 5.0, 0.28, group="ENV_GalleryColumns",
                          col_name="COL_GalleryColumns", seg=8)
        b.sphere((px, py, GAL_Z + 5.25), 0.18, "PaleGold", "ENV_GalleryColumns", u=7, v=4)
        b.cone_between((px, py, GAL_Z + 5.32), (px, py, GAL_Z + 5.95), 0.11, "InkBlack", "ENV_GalleryColumns", seg=5)
    for ad in (116.0, 152.0, 208.0, 244.0):
        px, py = polar(C, 14.05, ad)
        lantern_with_col(kit, b, (px, py, GAL_Z), scale=0.9, height=2.75, tag="Gallery",
                         col_name="COL_Props")
    # rising gallery arch ribs along the inner rim (close the bay toward the atrium)
    for ad in (100.0, 124.0, 148.0, 164.0, 196.0, 212.0, 228.0):
        a = ad * D2R
        p0 = polar(C, GAL_R0 + 0.1, ad)
        p1 = polar(C, GAL_R1 - 0.05, ad)
        orn.arch_rib(b, (p0[0], p0[1], GAL_Z + 0.1), (p1[0], p1[1], GAL_Z + 0.1), 2.15,
                     mat="InkBlack", group="ENV_GalleryArches", thick=0.12, second=True)

    # ---------------- north landing corridor ----------------
    LG = "ENV_Landing"
    floor_rect(b, -COR_X_OUT, COR_X_OUT, COR_Y0, COR_Y1, GAL_Z - 0.005, "StonePale", LG)
    col_rect(b, "COL_Landing", -COR_X_OUT, COR_X_OUT, COR_Y0, COR_Y1 + 0.4, GAL_Z)
    # ink runner down the landing
    for xx in (-1.45, 1.45):
        b.plane_strip((0, 0, GAL_Z - 0.005), (1, 0, 0), (0, 1, 0), (xx, COR_Y0 + 0.3), (xx, COR_Y1 - 0.1),
                      0.1, 0.006, "InkBlack", LG, normal=(0, 0, 1))
    # side parapets / rails on the stretch inside the atrium (start at the stair
    # mouth so the trimmed stair / gallery rails overlap them cleanly)
    rail_spoke(b, (-COR_X_OUT + 0.04, 6.05, GAL_Z), (-COR_X_OUT + 0.04, 10.05, GAL_Z), "ENV_GalleryRail",
               "InkBlack", "COL_LandingRail", col_height=1.2)
    rail_spoke(b, (COR_X_OUT - 0.04, 6.05, GAL_Z), (COR_X_OUT - 0.04, 10.05, GAL_Z), "ENV_GalleryRail",
               "InkBlack", "COL_LandingRail", col_height=1.2)
    # corridor walls beyond the atrium wall (from y 11.6 to the maze), opened
    # by a doorway on each side into the flanking landing chambers
    dy0, dy1 = LCH_DOOR_Y
    for sgn in (-1, 1):
        wall_run(b, 'y', sgn * (COR_X_OUT + 0.25), 11.0, COR_Y1, [LCH_DOOR_Y], GAL_Z, GAL_Z + COR_H, 0.5,
                 "StoneAsh", LG, "COL_LandingWalls")
        # lintel strip above the doorway up to the corridor's full height
        b.box((sgn * (COR_X_OUT + 0.25), (dy0 + dy1) * 0.5,
               GAL_Z + LCH_H + (COR_H - LCH_H) * 0.5),
              (0.5, dy1 - dy0, COR_H - LCH_H), "StoneAsh", LG, col=True, col_name="COL_LandingWalls")
        lantern_with_col(kit, b, (sgn * (COR_X_OUT - 0.42), 12.3, GAL_Z), scale=0.85, height=2.7,
                         tag="Landing", col_name="COL_Props")
        _build_landing_chamber(b, kit, sgn)
    # repeated pointed ribs over the landing
    for yy in (9.2, 12.0, 14.8, 17.6):
        orn.arch_rib(b, (-COR_X_OUT - 0.2, yy, GAL_Z + 3.6), (COR_X_OUT + 0.2, yy, GAL_Z + 3.6), 1.35,
                     mat="InkBlack", group="ENV_Arches", thick=0.13, second=True)
    # small rose at the far (maze) end of the landing, high above the mouth
    orn.rose_window(b, (0.0, COR_Y1 - 0.3, GAL_Z + 2.75), (-1, 0, 0), (0, 0, 1), (0, -1, 0), 0.78,
                    group="ENV_RoseWheels", spokes=12, scrolls=6)
    kit.light("Lantern", (0.0, 9.0, GAL_Z + 2.6), tag="Landing")
