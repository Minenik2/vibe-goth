"""Methodology layer for The Black Spiral (Souls-like level design pass).

Three interlocking additions on top of the original layout, each one a
nested shortcut / vantage / convergence beat that feeds back into the route:

  * Posterns (shortcut micro-loops) - narrow service passages linking the
    Scribe's Crossroads (hub) to the Cloister (west) and the Scriptorium
    (east).  Each is sealed at the wing end by an iron portcullis; felling
    that wing's ghoul raises it, turning the long hub -> corridor -> wing
    detour into a one-way-feeling but two-way shortcut loop.
  * Scribe's Loft (vantage point) - an open-air skybridge from the gallery's
    south tip to a cantilevered balcony hanging over the hub's north rim.
    A safe balcony with railings, lanterns and a clear read of the hub below.
  * Margin Seal (mini-boss convergence gate) - a thorn-and-veil gate across
    the grand-stair landing at the maze's north exit.  Opened only when the
    Gallery Ghoul (MARKER_Enemy_Maze_ghoul) falls: the last barrier before
    the Grand Stair and the Crown.

Visual groups are deliberately separate from the shared ENV_Props / ENV_Arches
so ink_stair.gd can hide exactly one gate when it opens (ENV_PosternWGate,
ENV_PosternEGate, ENV_MarginSeal) and switch off exactly one collider
(COL_PosternWGate, COL_PosternEGate, COL_MarginSeal).
"""
import math
from mathutils import Vector
from builder import TAU, PI, D2R
import ornaments as orn
from ink_layout import *
from ink_deco import lantern_with_col, prop_collider


# ---------------------------------------------------------------------------
# Small line rails for the Loft (straight segments with controlled newels)
# ---------------------------------------------------------------------------
def _rail_run(b, p0, p1, z, group, col_name, thickness=0.24, col_height=None,
              band_lo=0.36, band_hi=0.98):
    """Straight railing band + top tube + collider between two (x, y) points."""
    x0, y0 = p0
    x1, y1 = p1
    dx, dy = x1 - x0, y1 - y0
    L = math.hypot(dx, dy)
    if L < 1e-4:
        return
    ang = math.atan2(dy, dx)
    mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
    # black band
    b.box((mx, my, z + (band_lo + band_hi) * 0.5), (L, thickness, band_hi - band_lo),
          "InkBlack", group, rot_z=ang)
    # pale foot curb
    hc = band_lo * 0.62 + 0.04
    b.box((mx, my, z + (band_lo * 0.62 - 0.04) * 0.5), (L, thickness + 0.06, hc),
          "StonePale", group, rot_z=ang)
    # thin gold accent along the band
    b.box((mx, my, z + band_lo + 0.08), (L - 0.12, thickness + 0.05, 0.035),
          "PaleGold", group, rot_z=ang)
    # top tube
    b.polyline_tube([(x0, y0, z + band_hi), (x1, y1, z + band_hi)], 0.06, "InkBlack", group, seg=6)
    ch = col_height if col_height is not None else LOFT_RAIL_H
    col_box(b, col_name, (mx, my, z + (ch - 0.6) * 0.5), (L + thickness, thickness, ch + 0.6),
            rot_z=ang)


def _rail_post(b, x, y, z, group, band_hi=0.98):
    b.cylinder_between((x, y, z - 0.05), (x, y, z + band_hi + 0.44), 0.11, 0.09, "InkBlack", group, seg=6)
    b.sphere((x, y, z + band_hi + 0.52), 0.15, "PaleGold", group, u=7, v=5)
    b.cone_between((x, y, z + band_hi + 0.60), (x, y, z + band_hi + 1.04), 0.09, "InkBlack", group, seg=5)


# ---------------------------------------------------------------------------
# Shortcut posterns (hub <-> Cloister / Scriptorium)
# ---------------------------------------------------------------------------
def _postern(b, kit, side):
    """side = -1: west postern (hub <-> Cloister); +1: east (hub <-> Scriptorium)."""
    if side < 0:
        G = "ENV_PosternW"
        floor_mat = "StoneAsh"
        wall_mat = "StoneAsh"
        x0, x1 = POSTER_W_X0, POSTER_W_X1
        nx0, nx1 = POSTER_W_NWALL_X
        sx0, sx1 = POSTER_W_SWALL_X
        gate_x = POSTER_W_GATE_X
        gate_group = "ENV_PosternWGate"
        col_floor, col_walls, col_gate = "COL_PosternWFloor", "COL_PosternWWalls", "COL_PosternWGate"
        gate_name = "PosternW"
        rib_xs = (-10.9, -13.6, -16.3, -19.0)
        lantern_xs = (-11.9, -17.4)
    else:
        G = "ENV_PosternE"
        floor_mat = "StonePale"
        wall_mat = "StonePale"
        x0, x1 = POSTER_E_X0, POSTER_E_X1
        nx0, nx1 = POSTER_E_NWALL_X
        sx0, sx1 = POSTER_E_SWALL_X
        gate_x = POSTER_E_GATE_X
        gate_group = "ENV_PosternEGate"
        col_floor, col_walls, col_gate = "COL_PosternEFloor", "COL_PosternEWalls", "COL_PosternEGate"
        gate_name = "PosternE"
        rib_xs = (10.9, 13.6, 16.3, 19.0)
        lantern_xs = (11.9, 17.4)

    yc = POSTER_Y
    y_s, y_n = POSTER_Y_S, POSTER_Y_N      # interior faces of the side walls
    yn_c = y_n + 0.4                        # north side wall centre line (-42.9)
    ys_c = y_s - 0.4                        # south side wall centre line (-46.3)

    # ---- floor + inlaid runner ----
    floor_rect(b, x0, x1, y_s - 0.02, y_n + 0.02, -0.013, floor_mat, G,
               col_name=col_floor, z_col=0.0)
    b.plane_strip((0, 0, -0.008), (1, 0, 0), (0, 1, 0), (x0 + 0.35, yc), (x1 - 0.35, yc),
                  0.18, 0.006, "InkBlack", G, normal=(0, 0, 1))
    for dy in (-0.26, 0.26):
        b.plane_strip((0, 0, -0.008), (1, 0, 0), (0, 1, 0), (x0 + 0.35, yc + dy), (x1 - 0.35, yc + dy),
                      0.05, 0.006, "PaleGold", G, normal=(0, 0, 1))

    # ---- side walls + roof slab ----
    wall_run(b, 'x', yn_c, nx0, nx1, [], 0.0, POSTER_WALL_H, 0.8, wall_mat, G, col_walls,
             base_mat="StoneAsh", cap_mat="InkBlack")
    wall_run(b, 'x', ys_c, sx0, sx1, [], 0.0, POSTER_WALL_H, 0.8, wall_mat, G, col_walls,
             base_mat="StoneAsh", cap_mat="InkBlack")
    b.box(((x0 + x1) * 0.5, yc, POSTER_WALL_H + 0.17),
          (x1 - x0 + 0.4, POSTER_HALF * 2.0 + 1.5, 0.34), "StoneDark", G)
    b.box(((x0 + x1) * 0.5, yc, POSTER_WALL_H + 0.36),
          (x1 - x0 + 0.2, 0.32, 0.10), "InkBlack", G)

    # ---- transverse pointed ribs under the roof ----
    for rx in rib_xs:
        orn.arch_rib(b, (rx, y_s + 0.06, 3.15), (rx, y_n - 0.06, 3.15), 0.95,
                     mat="InkBlack", group="ENV_Arches", thick=0.15, second=True)

    # ---- wall lanterns (flush against the south wall, out of the walk line) ----
    for lx in lantern_xs:
        lp = orn.lantern_post(b, (lx, y_s + 0.10, 0.0), height=2.65, scale=0.78, group=G)
        kit.light("Lantern", lp, "Postern")

    # ---- gate frame (persistent) + iron portcullis (own group) ----
    for sgn in (-1, 1):
        jy = yc + sgn * (POSTER_HALF - 0.16)
        b.box((gate_x, jy, POSTER_WALL_H * 0.5), (0.44, 0.36, POSTER_WALL_H), "StonePale", "ENV_Arches")
        b.box((gate_x, jy, 0.36), (0.58, 0.5, 0.72), "StoneAsh", "ENV_Arches")
        b.box((gate_x, jy, 3.34), (0.52, 0.44, 0.24), "InkBlack", "ENV_Arches")
        b.box((gate_x, jy, 3.16), (0.46, 0.4, 0.06), "PaleGold", "ENV_Arches")
    orn.arch_rib(b, (gate_x, y_s + 0.05, 3.15), (gate_x, y_n - 0.05, 3.15), 0.95,
                 mat="InkBlack", group="ENV_Arches", thick=0.16, second=True)

    # portcullis leaves -- everything here vanishes when the gate opens
    bar_ys = [yc + off for off in (-1.04, -0.52, 0.0, 0.52, 1.04)]
    for by in bar_ys:
        b.cylinder_between((gate_x, by, 0.08), (gate_x, by, 3.56), 0.058, 0.050, "InkBlack", gate_group, seg=6)
        b.cone_between((gate_x, by, 0.46), (gate_x, by, 0.0), 0.10, "InkBlack", gate_group, seg=5)
        b.cone_between((gate_x, by, 3.56), (gate_x, by, 3.88), 0.085, "InkBlack", gate_group, seg=5)
    for zz, trim in ((0.72, False), (1.9, True), (3.08, False)):
        b.box((gate_x, yc, zz), (0.14, 2.44, 0.11), "InkBlack", gate_group)
        if trim:
            for sx in (-1, 1):
                b.box((gate_x + sx * 0.075, yc, zz), (0.03, 2.38, 0.035), "PaleGold", gate_group)
    # gold seal medallion on both faces of the bars
    cz = 1.9
    for sx in (-1, 1):
        b.torus((gate_x + sx * 0.085, yc, cz), 0.34, 0.05, "PaleGold", gate_group,
                normal=(1, 0, 0), seg_major=20, seg_minor=5)
        for k in range(6):
            a = TAU * k / 6 + PI / 6
            b.cone_between((gate_x + sx * 0.09, yc, cz),
                           (gate_x + sx * 0.09, yc + math.cos(a) * 0.30, cz + math.sin(a) * 0.30),
                           0.045, "PaleGold", gate_group, seg=4)
        b.sphere((gate_x + sx * 0.10, yc, cz), 0.11, "PaleGold", gate_group, u=8, v=5)

    # -- colliders: portcullis body (runtime-toggled) + marker --
    col_box(b, col_gate, (gate_x, yc, POSTER_H * 0.5), (0.42, POSTER_HALF * 2.0, POSTER_H))
    kit.marker("Gate", gate_name, (gate_x, yc, POSTER_H * 0.5))


def build_posterns(b, kit):
    _postern(b, kit, -1)
    _postern(b, kit, +1)


# ---------------------------------------------------------------------------
# Scribe's Loft (skybridge + cantilevered vantage balcony over the hub)
# ---------------------------------------------------------------------------
def build_loft(b, kit):
    G = "ENV_Loft"
    z = LOFT_Z
    bx0, bx1 = LOFT_BR_X0, LOFT_BR_X1
    bys, byn = LOFT_BR_Y_S, LOFT_BR_Y_N
    ax0, ax1 = LOFT_BAL_X0, LOFT_BAL_X1
    ays, ayn = LOFT_BAL_Y_S, LOFT_BAL_Y_N

    # ---- decks (underside slab + pale walking surface) ----
    b.box(((bx0 + bx1) * 0.5, (bys + byn) * 0.5, z - 0.23),
          (bx1 - bx0, bys - byn, 0.42), "StoneDark", G)
    floor_rect(b, bx0, bx1, byn, bys, z - 0.012, "StonePale", G,
               col_name="COL_LoftBridge", z_col=z)
    # small apron sealing the corner where the deck meets the gallery's round rim
    b.box((bx0 - 0.16, bys - 0.25, z - 0.23), (0.34, 0.52, 0.42), "StoneDark", G)
    floor_rect(b, bx0 - 0.34, bx0, bys - 0.52, bys, z - 0.012, "StonePale", G,
               col_name="COL_LoftBridge", z_col=z)
    b.box(((ax0 + ax1) * 0.5, (ays + ayn) * 0.5, z - 0.23),
          (ax1 - ax0, ays - ayn, 0.42), "StoneDark", G)
    floor_rect(b, ax0, ax1, ayn, ays, z - 0.012, "StonePale", G,
               col_name="COL_LoftBalcony", z_col=z)

    # fascia bands along the deck edges
    cx_b = (bx0 + bx1) * 0.5
    for xx in (bx0, bx1):
        b.box((xx, (bys + byn) * 0.5, z - 0.20), (0.12, bys - byn, 0.44), "InkBlack", G)
    for yy in (bys,):
        b.box((cx_b, yy, z - 0.20), (bx1 - bx0, 0.12, 0.44), "InkBlack", G)
    cx_a = (ax0 + ax1) * 0.5
    for xx in (ax0, ax1):
        b.box((xx, (ays + ayn) * 0.5, z - 0.20), (0.12, ays - ayn, 0.44), "InkBlack", G)
    for yy in (ays, ayn):
        b.box((cx_a, yy, z - 0.20), (ax1 - ax0, 0.12, 0.44), "InkBlack", G)

    # ---- inlays ----
    # bridge centre runner + gold edges
    mx = (bx0 + bx1) * 0.5
    b.plane_strip((0, 0, z - 0.006), (1, 0, 0), (0, 1, 0), (mx, byn + 0.25), (mx, bys - 0.1),
                  0.16, 0.006, "InkBlack", G, normal=(0, 0, 1))
    for dx in (-0.17, 0.17):
        b.plane_strip((0, 0, z - 0.006), (1, 0, 0), (0, 1, 0), (mx + dx, byn + 0.25), (mx + dx, bys - 0.1),
                      0.035, 0.006, "PaleGold", G, normal=(0, 0, 1))
    # balcony compass rose
    bcx, bcy = 0.0, (ays + ayn) * 0.5
    b.annulus((bcx, bcy, z - 0.006), 0.92, 1.02, "InkBlack", G, seg=40)
    b.annulus((bcx, bcy, z - 0.006), 1.08, 1.14, "PaleGold", G, seg=40)
    b.annulus((bcx, bcy, z - 0.006), 0.40, 0.48, "InkBlack", G, seg=28)
    for k in range(8):
        a = TAU * k / 8
        r0, r1 = (0.52, 0.90) if k % 2 == 0 else (0.60, 0.82)
        b.plane_strip((0, 0, z - 0.005), (1, 0, 0), (0, 1, 0),
                      (bcx + math.cos(a) * r0, bcy + math.sin(a) * r0),
                      (bcx + math.cos(a) * r1, bcy + math.sin(a) * r1),
                      0.06, 0.006, "InkBlack", G, normal=(0, 0, 1))

    # ---- supports: hub-wall piers carrying the bridge nose, corbels for the balcony ----
    hub_outer_r = HUB_R + HUB_WALL
    for xx in (bx0 + 0.28, bx1 - 0.28):
        yy_wall_face = HUB_C[1] + math.sqrt(max(0.01, hub_outer_r ** 2 - (xx - HUB_C[0]) ** 2))
        # stone pier standing on the hub wall top
        b.box((xx, yy_wall_face - 0.5, 12.45), (0.36, 0.95, 3.7), "StoneDark", G)
        b.box((xx, yy_wall_face - 0.5, 10.82), (0.52, 1.12, 0.44), "StoneAsh", G)
        b.box((xx, yy_wall_face - 0.5, 14.18), (0.5, 1.08, 0.16), "InkBlack", G)
    b.box(((bx0 + bx1) * 0.5, -26.75, 14.06), (bx1 - bx0 + 0.1, 0.5, 0.34), "StoneDark", G)
    # corbels under the balcony: diagonal struts springing from the hub wall top
    for xx in (-3.0, -1.0, 1.0, 3.0):
        yy0 = HUB_C[1] + math.sqrt(max(0.01, hub_outer_r ** 2 - xx ** 2))
        b.box((xx, yy0, 10.78), (0.5, 0.6, 0.5), "StoneAsh", G)
        b.cylinder_between((xx, yy0 - 0.1, 10.95), (xx, -29.25, 14.06), 0.17, 0.12, "StoneDark", G, seg=6)
        b.box((xx, (yy0 + ayn) * 0.5, 14.06),
              (0.22, yy0 - ayn + 0.12, 0.22), "StoneDark", G)
    # pendant keystones under the balcony rim (far / north edge at y = ayn)
    for xx in (-2.9, 0.0, 2.9):
        b.sphere((xx, ayn + 0.16, z - 0.58), 0.18, "PaleGold", G, u=7, v=5)
        b.cone_between((xx, ayn + 0.16, z - 0.68), (xx, ayn + 0.16, z - 1.25), 0.08, "InkBlack", G, seg=5)

    # ---- railings (bridge mouth at the gallery side, y = bys, stays open) ----
    RG = "ENV_LoftRail"
    CR = "COL_LoftRails"
    segs = [
        ((bx0, bys - 0.36), (bx0, ays)),        # bridge west (meets gallery rail newel)
        ((bx1, bys - 0.60), (bx1, ays)),        # bridge east (meets the gallery closing spoke)
        ((ax0, ays), (bx0, ays)),               # balcony atrium-side, west of the bridge mouth
        ((bx1, ays), (ax1, ays)),               # balcony atrium-side, east of the bridge mouth
        ((ax0, ays), (ax0, ayn)),               # balcony west
        ((ax0, ayn), (ax1, ayn)),               # balcony far (north) edge
        ((ax1, ayn), (ax1, ays)),               # balcony east
    ]
    for p0, p1 in segs:
        _rail_run(b, p0, p1, z, RG, CR)
    posts = [(bx0, ays), (bx1, ays), (ax0, ays), (ax1, ays), (ax0, ayn), (ax1, ayn)]
    for px, py in posts:
        _rail_post(b, px, py, z, RG)

    # ---- lanterns + vantage reading light ----
    for lx in (-3.22, 3.22):
        lantern_with_col(kit, b, (lx, ayn + 0.5, z), scale=0.88, height=2.8, tag="Loft",
                         col_name="COL_LoftProps")
    kit.light("Moon", (0.0, bcy, z + 5.8), tag="Loft")
    kit.marker("Vantage", "Loft", (0.0, bcy - 0.05, z + 0.06))


# ---------------------------------------------------------------------------
# Margin Seal (maze-exit convergence gate before the Grand Stair)
# ---------------------------------------------------------------------------
def build_margin_seal(b, kit):
    G = "ENV_MarginSeal"          # gate leaves + veil (hidden when opened)
    FG = "ENV_MarginSealFrame"    # piers, arch, crown (stay)
    y = SEAL_Y
    z0 = GAL_Z
    H = SEAL_H
    half = SEAL_HALF

    # ---- gate piers (persistent) ----
    for sgn in (-1, 1):
        px = sgn * (half - 0.17)
        b.box((px, y, z0 + 1.8), (0.38, 0.55, 3.6), "StonePale", FG)
        b.box((px, y, z0 + 0.36), (0.62, 0.72, 0.72), "StoneAsh", FG)
        b.box((px, y, z0 + 3.42), (0.54, 0.7, 0.32), "InkBlack", FG)
        b.box((px, y, z0 + 3.20), (0.46, 0.63, 0.07), "PaleGold", FG)
        b.box((px, y, z0 + 1.55), (0.44, 0.61, 0.06), "InkBlack", FG)
        b.box((px, y, z0 + 1.66), (0.42, 0.59, 0.035), "PaleGold", FG)
        col_box(b, "COL_MarginSealFrame", (px, y, z0 + 1.8), (0.42, 0.6, 3.6))

    # ---- thorn arch + crown emblem on top (persistent) ----
    arch_z = z0 + 3.6
    span = half + 0.07
    rise = 1.45
    orn.arch_rib(b, (-span, y, arch_z), (span, y, arch_z), rise,
                 mat="InkBlack", group=FG, thick=0.20, second=True, finial=False)
    for k in range(7):
        s = 0.10 + 0.80 * k / 6.0
        tx = -span * math.cos(s * PI * 0.5)
        tz = arch_z + rise * (math.sin(s * PI * 0.5) ** 0.72)
        b.cone_between((tx, y, tz + 0.06), (tx * 1.05, y, tz + 0.48 + 0.16 * math.sin(k * 1.7)),
                       0.075, "InkBlack", FG, seg=4)
    crown_c = (0.0, y, arch_z + rise + 0.52)
    b.cylinder_between((0.0, y, arch_z + rise + 0.02), (0.0, y, crown_c[2] - 0.32), 0.10, 0.07, "InkBlack", FG, seg=6)
    b.torus(crown_c, 0.40, 0.075, "PaleGold", FG, normal=(0, 1, 0), seg_major=22, seg_minor=5)
    b.sphere(crown_c, 0.14, "PaleGold", FG, u=8, v=5)
    for k in range(8):
        a = TAU * k / 8 + PI / 8
        b.cone_between((0.0 + math.cos(a) * 0.38, y, crown_c[2] + math.sin(a) * 0.38),
                       (0.0 + math.cos(a) * (0.92 + 0.16 * (k % 2)), y,
                        crown_c[2] + math.sin(a) * (0.92 + 0.16 * (k % 2))),
                       0.075, "InkBlack", FG, seg=4)

    # ---- gate leaves: ink thorn portcullis + dark veil cloth (own group) ----
    gx_inner = half - 0.35          # clear visual span inside the piers
    bars_x = [(-gx_inner + 0.24) + i * ((gx_inner - 0.24) * 2.0) / 8.0 for i in range(9)]
    for i, bx in enumerate(bars_x):
        b.cylinder_between((bx, y, z0 + 0.08), (bx, y, z0 + 3.52), 0.058, 0.050, "InkBlack", G, seg=6)
        b.cone_between((bx, y, z0 + 0.46), (bx, y, z0 + 0.0), 0.10, "InkBlack", G, seg=5)
        b.cone_between((bx, y, z0 + 3.52), (bx, y, z0 + 3.88 if i % 2 else z0 + 3.72),
                       0.085, "InkBlack", G, seg=5)
    for zz, trim in ((z0 + 0.78, False), (z0 + 1.62, True), (z0 + 2.96, False)):
        b.box((0.0, y, zz), (gx_inner * 2.0 + 0.08, 0.12, 0.11), "InkBlack", G)
        if trim:
            b.box((0.0, y - 0.075, zz), (gx_inner * 2.0, 0.03, 0.035), "PaleGold", G)
    # dark veil cloth hanging behind the bars, with ink folds
    b.box((0.0, y + 0.095, z0 + 1.78), (gx_inner * 2.0 - 0.06, 0.05, 3.45), "InkCloth", G)
    for fx in (-2.42, -1.58, -0.80, 0.80, 1.58, 2.42):
        b.cylinder_between((fx, y + 0.062, z0 + 0.12), (fx, y + 0.062, z0 + 3.46), 0.036, 0.030,
                           "InkBlack", G, seg=5)
    for fx, top in ((-1.2, 0.32), (0.25, 0.44), (1.65, 0.30)):
        b.cone_between((fx, y + 0.07, z0 + 0.10), (fx + 0.06, y + 0.07, z0 - top), 0.09, "InkCloth", G, seg=5)
    # central thorn-crown emblem on the veil, south face
    ey = y - 0.14
    ez = z0 + 2.15
    b.torus((0.0, ey, ez), 0.44, 0.07, "PaleGold", G, normal=(0, 1, 0), seg_major=24, seg_minor=5)
    b.sphere((0.0, ey, ez), 0.15, "PaleGold", G, u=8, v=5)
    for k in range(8):
        a = TAU * k / 8
        r_tip = 0.88 + 0.12 * (k % 2)
        b.cone_between((math.cos(a) * 0.42, ey, ez + math.sin(a) * 0.42),
                       (math.cos(a) * r_tip, ey, ez + math.sin(a) * r_tip), 0.07, "InkBlack", G, seg=4)

    # ---- gate collider (runtime-toggled) ----
    col_box(b, "COL_MarginSeal", (0.0, y, z0 + H * 0.5), ((half - 0.35) * 2.0 + 0.08, 0.42, H))
    kit.marker("Gate", "MarginSeal", (0.0, y, z0 + 0.1))

    # ---- landing dressing: lantern posts, candles, moon shaft ----
    for sgn in (-1, 1):
        lantern_with_col(kit, b, (sgn * 2.95, y + 0.95, z0), scale=0.88, height=2.8, tag="Seal",
                         col_name="COL_MarginSealFrame")
        orn.candle_cluster(b, (sgn * 2.55, y - 0.42, z0), count=4, spread=0.26, seed=17 + sgn, scale=0.85)
    kit.light("Moon", (0.0, y + 0.6, z0 + 6.4), tag="Seal")
