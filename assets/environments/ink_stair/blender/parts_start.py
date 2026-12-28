"""Narthex (start), Scribe's Crossroads hub, thresholds and the two ground
corridors that lead from the hub into the west and east wings."""
import math
from mathutils import Vector
from builder import TAU, PI, D2R
import ornaments as orn
from ink_layout import *
from ink_deco import (wall_rose, rose_xy, wall_vine_on_arc, wall_vine_on_line, arc_pilaster,
                      arc_gate_arch, gate_arch_line, prop_collider, brazier_with_col,
                      lantern_with_col)


# ===========================================================================
# Narthex
# ===========================================================================
def build_narthex(b, kit):
    G = "ENV_Narthex"
    X, y0, y1 = NAR_X, NAR_Y0, NAR_Y1
    H = NAR_H
    # ---- floor ----
    floor_rect(b, -X - 0.5, X + 0.5, y0 - 0.5, -47.55, -0.012, "StonePale", G,
               col_name="COL_NarthexFloor", z_col=0.0)
    # ruled "manuscript margin" lines inlaid in the floor
    for xx in (-2.35, 2.35):
        b.plane_strip((0, 0, -0.012), (1, 0, 0), (0, 1, 0), (xx, y0 + 0.4), (xx, -48.1),
                      0.12, 0.006, "InkBlack", G, normal=(0, 0, 1))
    yy = y0 + 1.6
    while yy < -48.3:
        b.plane_strip((0, 0, -0.012), (1, 0, 0), (0, 1, 0), (-2.35, yy), (2.35, yy),
                      0.07, 0.005, "InkBlack", G, normal=(0, 0, 1))
        yy += 1.55
    # start medallion
    b.annulus((0.0, -55.4, -0.005), 1.22, 1.35, "InkBlack", G, seg=36)
    b.annulus((0.0, -55.4, -0.005), 1.52, 1.58, "PaleGold", G, seg=36)
    for k in range(8):
        a = TAU * k / 8
        b.plane_strip((0, -55.4, -0.012), (1, 0, 0), (0, 1, 0),
                      (math.cos(a) * 0.25, math.sin(a) * 0.25),
                      (math.cos(a) * 1.18, math.sin(a) * 1.18),
                      0.07, 0.006, "InkBlack", G, normal=(0, 0, 1))
    # ---- walls ----
    colw = "COL_NarthexWalls"
    wall_run(b, 'x', y0 - 0.45, -X - 0.9, X + 0.9, [], 0, H + 0.3, 0.9, "StonePale", G, colw)
    wall_run(b, 'y', -X - 0.45, y0 - 0.9, -47.9, [], 0, H, 0.9, "StonePale", G, colw)
    wall_run(b, 'y', X + 0.45, y0 - 0.9, -47.9, [], 0, H, 0.9, "StonePale", G, colw)
    # ---- sealed doors at the south (behind the hunter) ----
    for sgn in (-1, 1):
        b.box((sgn * 1.02, y0 + 0.07, 2.95), (1.9, 0.2, 5.7), "InkCloth", G)
        for zz in (1.1, 2.95, 4.8):
            b.box((sgn * 1.02, y0 + 0.19, zz), (1.9, 0.08, 0.18), "InkBlack", G)
            b.box((sgn * 1.02, y0 + 0.23, zz), (1.86, 0.04, 0.05), "PaleGold", G)
        b.torus((sgn * 0.28, y0 + 0.26, 2.8), 0.16, 0.035, "PaleGold", G,
                normal=(0, 1, 0), seg_major=14, seg_minor=5)
        b.cone_between((sgn * 1.02, y0 + 0.2, 1.0), (sgn * 1.02, y0 + 0.2, 4.9), 0.05, "InkBlack", G, seg=4)
    # door surround + pointed tympanum
    gate_arch_line(b, (-2.25, y0 + 0.1), (2.25, y0 + 0.1), 5.9, 2.0, jamb=True, jamb_w=0.7, jamb_d=0.5)
    wall_rose_origin = (0.0, y0 + 0.14, 6.55)
    # small rose in the tympanum
    orn.rose_window(b, wall_rose_origin, (1, 0, 0), (0, 0, 1), (0, 1, 0), 0.62,
                    group="ENV_RoseWheels", spokes=8, scrolls=0)
    # ---- north gate arch into the hub ----
    gate_arch_line(b, (-X, y1 + 0.02), (X, y1 + 0.02), 6.15, 1.85, jamb=False)
    # ---- pilasters, roses, banners, vines on the side walls ----
    for sgn in (-1, 1):
        wface = sgn * (X - 0.0)
        normal = (-sgn, 0.0, 0.0)       # pointing into the corridor
        facing = "W" if sgn > 0 else "E"
        for py in (y0 + 1.3, -55.0, -52.4, -49.8):
            b.box((sgn * (X - 0.15), py, (H - 0.5) * 0.5), (0.3, 0.62, H - 0.9), "StonePale", G)
            b.box((sgn * (X - 0.2), py, 0.42), (0.42, 0.86, 0.84), "StoneAsh", G)
            b.box((sgn * (X - 0.19), py, H - 0.75), (0.4, 0.82, 0.26), "InkBlack", G)
            b.box((sgn * (X - 0.22), py, H - 0.96), (0.36, 0.7, 0.07), "PaleGold", G)
        # roses between pilasters
        for zz, R, ry in ((4.9, 1.05, -53.7), (4.9, 1.05, -50.9)):
            rose_xy(b, (sgn * (X - 0.05), ry, zz), facing, R, spokes=12, scrolls=6)
        # vines
        wall_vine_on_line(b, (sgn * (X - 0.07), y0 + 1.1, 1.35), (0, 1, 0), (0, 0, 1), normal,
                          8.4, 2.6, flip=1, waves=1.7, curls=2, curl_r=0.5)
        wall_vine_on_line(b, (sgn * (X - 0.07), y0 + 3.4, 3.1), (0, 1, 0), (0, 0, 1), normal,
                          5.8, 2.2, flip=1, waves=1.3, curls=1, curl_r=0.42)
    # banners
    orn.banner(b, (-X + 0.08, -52.4, 6.7), 1.5, 3.3, group="ENV_Props", normal=(1, 0, 0), style=0)
    orn.banner(b, (X - 0.08, -52.4, 6.7), 1.5, 3.3, group="ENV_Props", normal=(-1, 0, 0), style=1)
    # ---- braziers, lanterns ----
    for sgn in (-1, 1):
        brazier_with_col(kit, b, (sgn * 2.45, -55.7, 0.0), scale=0.95, tag="Narthex")
        brazier_with_col(kit, b, (sgn * 2.45, -49.35, 0.0), scale=0.95, tag="Narthex")
    orn.candle_cluster(b, (0.0, y0 + 0.55, 0.0), count=7, spread=1.3, seed=3)
    # ---- markers ----
    kit.start((0.0, -55.4, 0.12))
    # roof ribs (visual silhouette above the side walls)
    for ry in (y0 + 2.2, y0 + 5.0, y0 + 7.8):
        orn.arch_rib(b, (-X - 0.3, ry, H + 0.2), (X + 0.3, ry, H + 0.2), 2.4,
                     mat="InkBlack", group="ENV_Arches", thick=0.16, second=True)


# ===========================================================================
# Scribe's Crossroads (octagonal hub)
# ===========================================================================
def build_hub(b, kit):
    G = "ENV_Hub"
    cx, cy = HUB_C
    R = HUB_R
    H = HUB_H
    d_s = math.degrees(math.asin(HUB_S_HALF / R))
    d_we = math.degrees(math.asin(HUB_WE_HALF / R))
    d_n = math.degrees(math.asin(HUB_N_HALF / R))
    # ---- floor ----
    floor_annulus(b, HUB_C, 8.4, R + 0.55, -0.008, "StoneAsh", G, col_name="COL_HubFloor", z_col=0.0,
                  seg=72, col_seg=44)
    # inner medallion floor collider (the annulus above only covers the outer ring)
    col_disc(b, "COL_HubFloor", HUB_C, 8.5, 0.0, seg=44)
    b.annulus((cx, cy, -0.006), 4.4, 8.4, "StonePale", G, normal=(0, 0, 1), seg=48)
    b.disc((cx, cy, -0.004), 4.4, "StoneParchment", G, normal=(0, 0, 1), seg=36)
    # radial + concentric inlay
    for k in range(24):
        a = TAU * k / 24
        b.plane_strip((cx, cy, -0.010), (1, 0, 0), (0, 1, 0),
                      (math.cos(a) * 4.45, math.sin(a) * 4.45),
                      (math.cos(a) * (R + 0.2), math.sin(a) * (R + 0.2)),
                      0.10, 0.006, "InkBlack", G, normal=(0, 0, 1))
    for rr, w in ((5.2, 0.12), (7.6, 0.16), (9.6, 0.12)):
        b.annulus((cx, cy, -0.0025), rr - w * 0.5, rr + w * 0.5, "InkBlack", G, normal=(0, 0, 1), seg=64)
    b.annulus((cx, cy, -0.0025), 7.74, 7.86, "PaleGold", G, normal=(0, 0, 1), seg=64)
    orn.ring_scroll_band(b, HUB_C, 6.3, -0.002, 16, 1.15, group="ENV_HubFloor", mat="InkBlack")
    # ---- circular wall (gated with the two postern shortcuts) ----
    pw0, pw1 = POSTER_HUB_W_DEG
    pe0, pe1 = POSTER_HUB_E_DEG
    arcs = [(d_we, 90 - d_n), (90 + d_n, 180 - d_we),
            (180 + d_we, pw0), (pw1, 270 - d_s),
            (270 + d_s, pe0), (pe1, 360 - d_we)]
    for a0, a1 in arcs:
        arc_wall(b, HUB_C, R, a0, a1, 0.0, H, HUB_WALL, "StonePale", G,
                 col_name="COL_HubWalls", seg_per_deg=0.45)
    # wall carried above the two postern mouths up to the full hub height
    for a0, a1 in ((pw0, pw1), (pe0, pe1)):
        arc_wall(b, HUB_C, R, a0, a1, POSTER_LINTEL_Z, H, HUB_WALL, "StonePale", G,
                 col_name="COL_HubWalls", seg_per_deg=0.45, trim=False)
    # pilasters along each arc
    for a0, a1 in arcs:
        span = a1 - a0
        n = max(1, int(round(span / 22.0)))
        for i in range(n):
            ad = a0 + span * (i + 0.5) / n
            arc_pilaster(b, HUB_C, R, ad, 0.0, H - 0.4, w=0.6, depth=0.26, mat="StoneAsh")
    # gate arches
    for cdeg, half, rise in ((-90.0, HUB_S_HALF, 1.75), (180.0, HUB_WE_HALF, 1.65),
                             (0.0, HUB_WE_HALF, 1.65), (90.0, HUB_N_HALF, 1.7)):
        a_lo, a_hi = gate_span(cdeg, half, R)
        arc_gate_arch(b, HUB_C, R, a_lo, a_hi, HUB_GATE_H, rise, jamb_mat="StoneAsh")
    # ---- wall decoration ----
    # roses on three diagonal piers, banner on the fourth (NW).  The two rose
    # piers stay clear of the postern cuts (213.2-232.9 and 307.1-326.8 deg).
    for ad in (45.0, 242.5, 336.5):
        wall_rose(b, HUB_C, R, ad, 5.4, 1.3, spokes=14, scrolls=7)
    orn.banner(b, (cx + math.cos(135.2 * D2R) * (R - 0.08), cy + math.sin(135.2 * D2R) * (R - 0.08), 8.6),
               2.1, 4.2, group="ENV_Props",
               normal=(-math.cos(135.2 * D2R), -math.sin(135.2 * D2R), 0.0), style=1)
    # vines (kept inside wall arcs, clear of the gateways and postern mouths)
    for ad, ln, zz, hh, wv in ((57.0, 4.0, 1.15, 2.5, 1.6), (190.0, 6.4, 1.1, 2.6, 1.7),
                               (297.5, 2.6, 1.2, 2.4, 1.5), (150.0, 5.0, 3.6, 2.0, 1.2)):
        wall_vine_on_arc(b, HUB_C, R, ad, zz, ln, hh, flip=1, waves=wv, curls=2, curl_r=0.55)
    # ---- the Scribe's Needle (central monument) ----
    b.cylinder_between((cx, cy, 0.0), (cx, cy, 0.30), 2.05, 2.0, "StoneAsh", G, seg=8)
    b.cylinder_between((cx, cy, 0.30), (cx, cy, 0.58), 1.66, 1.6, "StonePale", G, seg=8)
    b.torus((cx, cy, 0.6), 1.58, 0.075, "PaleGold", G, seg_major=24, seg_minor=5)
    b.cylinder_between((cx, cy, 0.58), (cx, cy, 1.12), 1.18, 0.92, "InkBlack", G, seg=10)
    b.cylinder_between((cx, cy, 1.12), (cx, cy, 3.4), 0.64, 0.45, "StoneIvory", G, seg=10)
    for zz, rr in ((1.55, 0.64), (2.3, 0.57), (3.1, 0.50)):
        b.torus((cx, cy, zz), rr, 0.075, "PaleGold", G, seg_major=14, seg_minor=5)
    for k in range(8):
        a = TAU * k / 8 + PI / 8
        b.cylinder_between((cx + math.cos(a) * 0.6, cy + math.sin(a) * 0.6, 1.12),
                           (cx + math.cos(a) * 0.43, cy + math.sin(a) * 0.43, 3.4),
                           0.05, 0.035, "InkBlack", G, seg=5)
    b.cylinder_between((cx, cy, 3.4), (cx, cy, 7.4), 0.48, 0.14, "InkBlack", G, seg=8)
    b.cone_between((cx, cy, 7.4), (cx, cy, 8.75), 0.14, "InkBlack", G, seg=8)
    b.sphere((cx, cy, 8.85), 0.27, "PaleGold", G, u=10, v=6)
    pts = []
    for i in range(44):
        t = i / 43.0
        a = t * TAU * 2.25
        rr = 0.98 * (1.0 - 0.62 * t)
        zz = 1.35 + t * 6.5
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr, zz))
    b.polyline_tube(pts, 0.10, "InkBlack", G, seg=6, taper=0.5)
    col_tube(b, "COL_HubNeedle", (cx, cy, 0.0), (cx, cy, 3.0), 1.95, seg=12)
    # gold compass spikes around the needle collar
    for k in range(8):
        a = TAU * k / 8
        b.cone_between((cx + math.cos(a) * 0.9, cy + math.sin(a) * 0.9, 1.3),
                       (cx + math.cos(a) * 1.55, cy + math.sin(a) * 1.55, 1.62), 0.07, "PaleGold", G, seg=4)
    # braziers around the needle
    for k in range(4):
        a = (45.0 + 90.0 * k) * D2R
        brazier_with_col(kit, b, (cx + math.cos(a) * 3.45, cy + math.sin(a) * 3.45, 0.0),
                         scale=1.0, tag="Hub")
    # ---- ring of columns ----
    for k in range(8):
        ad = 22.5 + 45.0 * k
        px, py = polar(HUB_C, 8.2, ad)
        orn.gothic_column(b, (px, py, 0.0), 9.9, 0.5, group="ENV_HubColumns",
                          col_name="COL_HubColumns")
        b.sphere((px, py, 10.35), 0.3, "InkBlack", "ENV_HubColumns", u=8, v=5)
        b.cone_between((px, py, 10.5), (px, py, 11.35), 0.16, "PaleGold", "ENV_HubColumns", seg=5)
    # candle cluster in the north-west bay of the hub
    lp = polar(HUB_C, 6.35, 157.0)
    orn.candle_cluster(b, (lp[0] + 0.55, lp[1] + 0.15, 0.0), count=5, spread=0.34, seed=7, scale=0.85)
    # a "Moon" light high above the hub
    kit.light("Moon", (cx, cy, 9.8), tag="Hub")


# ===========================================================================
# Threshold between hub and atrium
# ===========================================================================
def build_threshold(b, kit):
    G = "ENV_Threshold"
    X = HUB_N_HALF
    floor_rect(b, -X - 0.1, X + 0.1, -28.4, -25.2, -0.016, "StoneAsh", G,
               col_name="COL_ThresholdFloor", z_col=0.0)
    b.plane_strip((0, 0, -0.016), (1, 0, 0), (0, 1, 0), (-0.7, -28.3), (-0.7, -25.3),
                  0.1, 0.006, "InkBlack", G, normal=(0, 0, 1))
    b.plane_strip((0, 0, -0.016), (1, 0, 0), (0, 1, 0), (0.7, -28.3), (0.7, -25.3),
                  0.1, 0.006, "InkBlack", G, normal=(0, 0, 1))
    colw = "COL_ThresholdWalls"
    for sgn in (-1, 1):
        wall_run(b, 'y', sgn * (X + 0.42), -28.3, -25.4, [], 0.0, 6.9, 0.84, "StonePale", G, colw)
        brazier_with_col(kit, b, (sgn * 2.15, -27.15, 0.0), scale=0.85, tag="Threshold")
        # shoulder torches on the short walls
    # arch at the atrium gate side
    gate_arch_line(b, (-X, -25.82), (X, -25.82), 6.5, 1.75, jamb=False)


# ===========================================================================
# Ground corridors hub -> wings
# ===========================================================================
def _corridor_common(b, kit, G, x0, x1, colw, arch_xs, braziers, lanterns, vine_specs,
                     door_x, door_side, z_top=6.0):
    yc = HUB_C[1]
    wall_run(b, 'x', yc - 3.1, x0, x1, [], 0.0, z_top, 0.8, "StonePale", G, colw)
    wall_run(b, 'x', yc + 3.1, x0, x1, [], 0.0, z_top, 0.8, "StonePale", G, colw)
    # pilasters on both walls
    for xx in arch_xs:
        for sgn in (-1, 1):
            yy = yc + sgn * (2.7 - 0.0)
            b.box((xx, yy, (z_top - 0.3) * 0.5), (0.62, 0.3, z_top - 0.6), "StoneAsh", G)
            b.box((xx, yy + sgn * 0.05, 0.42), (0.86, 0.42, 0.84), "StoneAsh", G)
            b.box((xx, yy + sgn * 0.04, z_top - 0.6), (0.8, 0.4, 0.26), "InkBlack", G)
            b.box((xx, yy + sgn * 0.06, z_top - 0.8), (0.7, 0.36, 0.07), "PaleGold", G)
    # transverse pointed arch ribs
    for ax in arch_xs:
        orn.arch_rib(b, (ax, yc - 2.7, z_top - 0.75), (ax, yc + 2.7, z_top - 0.75), 1.45,
                     mat="InkBlack", group="ENV_Arches", thick=0.17, second=True)
    for (bx, by, sc) in braziers:
        brazier_with_col(kit, b, (bx, by, 0.0), scale=sc, tag="Corridor")
    for (lx, ly, arm, adir) in lanterns:
        lantern_with_col(kit, b, (lx, ly, 0.0), arm=arm, arm_dir=adir, tag="Corridor")
    for (sgn, x_start, length, zz, hh, flip) in vine_specs:
        yy = yc + sgn * 2.66
        wall_vine_on_line(b, (x_start, yy, zz), (0, 1, 0), (0, 0, 1), (0, -sgn, 0),
                          length, hh, flip=flip, waves=1.5, curls=2, curl_r=0.48) if door_side == 'x' else None


def build_west_corridor(b, kit):
    G = "ENV_WestCorridor"
    yc = HUB_C[1]
    floor_rect(b, -20.65, -9.6, yc - 3.0, yc + 3.0, -0.014, "StonePale", G,
               col_name="COL_WestCorridorFloor", z_col=0.0)
    # inlaid centre runner
    b.plane_strip((0, 0, -0.014), (1, 0, 0), (0, 1, 0), (-20.4, yc), (-9.9, yc), 0.16, 0.006,
                  "InkBlack", G, normal=(0, 0, 1))
    _corridor_common(b, kit, G, -20.1, -9.9, "COL_WestCorridorWalls", [-13.2, -16.8], [], [], [], 0, 'x')
    # vines along the walls (growing in -X / +X from chosen starts)
    sgn_s = -1
    for xs in (-13.0, -16.4, -19.0):
        # south wall (y = yc - 2.7): u = +X
        wall_vine_on_line(b, (xs, yc - 2.66, 1.15), (1, 0, 0), (0, 0, 1), (0, 1, 0),
                          2.8, 2.3, flip=1, waves=1.2, curls=1, curl_r=0.42)
        wall_vine_on_line(b, (xs + 2.6, yc + 2.66, 3.3), (-1, 0, 0), (0, 0, 1), (0, -1, 0),
                          2.8, 2.3, flip=1, waves=1.2, curls=1, curl_r=0.42)
    # braziers + lanterns (kept clear of the 5.4 m passage)
    brazier_with_col(kit, b, (-12.1, yc + 2.25, 0.0), scale=0.9, tag="WestCorr")
    brazier_with_col(kit, b, (-17.9, yc - 2.25, 0.0), scale=0.9, tag="WestCorr")
    lantern_with_col(kit, b, (-15.0, yc - 2.45, 0.0), scale=0.95, height=2.7)
    # banners
    orn.banner(b, (-14.9, yc + 2.62, 5.3), 1.3, 2.6, group="ENV_Props", normal=(0, -1, 0), style=2)
    orn.banner(b, (-14.9, yc - 2.62, 5.3), 1.3, 2.6, group="ENV_Props", normal=(0, 1, 0), style=0)
    # arches at both ends (hub gate arch is on the hub wall; add the cloister side)
    gate_arch_line(b, (-20.02, yc - 2.7), (-20.02, yc + 2.7), 5.35, 1.5, jamb=False)


def build_east_corridor(b, kit):
    G = "ENV_EastCorridor"
    yc = HUB_C[1]
    floor_rect(b, 9.6, 22.45, yc - 3.0, yc + 3.0, -0.014, "StoneAsh", G,
               col_name="COL_EastCorridorFloor", z_col=0.0)
    b.plane_strip((0, 0, -0.014), (1, 0, 0), (0, 1, 0), (9.9, yc), (22.3, yc), 0.16, 0.006,
                  "InkBlack", G, normal=(0, 0, 1))
    _corridor_common(b, kit, G, 9.9, 22.05, "COL_EastCorridorWalls", [13.2, 16.8, 19.6], [], [], [], 0, 'x')
    for xs in (11.2, 14.6, 18.0):
        wall_vine_on_line(b, (xs, yc + 2.66, 1.2), (1, 0, 0), (0, 0, 1), (0, -1, 0),
                          2.8, 2.3, flip=1, waves=1.2, curls=1, curl_r=0.42)
        wall_vine_on_line(b, (xs + 2.4, yc - 2.66, 3.4), (-1, 0, 0), (0, 0, 1), (0, 1, 0),
                          2.8, 2.3, flip=1, waves=1.2, curls=1, curl_r=0.42)
    brazier_with_col(kit, b, (12.0, yc - 2.25, 0.0), scale=0.9, tag="EastCorr")
    brazier_with_col(kit, b, (18.0, yc + 2.25, 0.0), scale=0.9, tag="EastCorr")
    lantern_with_col(kit, b, (15.0, yc + 2.45, 0.0), scale=0.95, height=2.7)
    orn.banner(b, (15.4, yc - 2.62, 5.3), 1.3, 2.6, group="ENV_Props", normal=(0, 1, 0), style=0)
    orn.banner(b, (15.4, yc + 2.62, 5.3), 1.3, 2.6, group="ENV_Props", normal=(0, -1, 0), style=1)
    # gate arch at the scriptorium's west wall
    gate_arch_line(b, (21.93, yc - 2.7), (21.93, yc + 2.7), 5.35, 1.5, jamb=False)
