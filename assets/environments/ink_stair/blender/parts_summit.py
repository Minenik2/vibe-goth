"""Grand Stair and the summit arena: the Crown of Thorns."""
import math
from mathutils import Vector
from builder import TAU, PI, D2R
import ornaments as orn
from ink_layout import *
from ink_deco import brazier_with_col, lantern_with_col, rose_xy, col_tube


def _z_ramp(y):
    return GS_Z0 + (GS_Z1 - GS_Z0) * (y - GS_Y0) / (GS_Y1 - GS_Y0)


def _thorn_rib(b, p0, p1, rise, mat, group, thick=0.26, thorns=7, thorn_len=0.95):
    """Pointed arch rib with black thorns sprouting from its extrados."""
    p0 = Vector(p0)
    p1 = Vector(p1)
    orn.arch_rib(b, p0, p1, rise, mat=mat, group=group, thick=thick, seg=12, second=True, finial=True)
    mid = (p0 + p1) * 0.5
    half = p1 - p0
    hl = half.length * 0.5
    hdir = half.normalized()
    for k in range(thorns):
        s = 0.12 + 0.76 * (k + 0.5) / thorns
        x = -math.cos(s * PI * 0.5) * hl
        z = (math.sin(s * PI * 0.5) ** 0.72) * rise
        c = mid + hdir * x + Vector((0, 0, z))
        out = (hdir * (-math.cos(s * PI * 0.5)) * 0.5 + Vector((0, 0, 1)) * (s * 0.9 + 0.2)).normalized()
        tip = c + out * thorn_len * (0.7 + 0.4 * math.sin(k * 1.7 + 0.5))
        b.cone_between(c + Vector((0, 0, 0.05)), tip, thick * 0.62, mat, group, seg=4)


# ===========================================================================
# Grand Stair
# ===========================================================================
def build_grand_stair(b, kit):
    G = "ENV_GrandStair"
    X = GS_X
    # ---- top landing at the maze exit ----
    floor_rect(b, -X, X, 32.3, GS_Y0, GS_Z0 - 0.005, "StonePale", G,
               col_name="COL_GrandStairLanding", z_col=GS_Z0)
    for xx in (-1.5, 1.5):
        b.plane_strip((0, 0, GS_Z0 - 0.005), (1, 0, 0), (0, 1, 0), (xx, 32.5), (xx, GS_Y0 - 0.1),
                      0.1, 0.006, "InkBlack", G, normal=(0, 0, 1))
    for sgn in (-1, 1):
        rail_spoke(b, (sgn * (X - 0.12), 32.55, GS_Z0), (sgn * (X - 0.12), GS_Y0, GS_Z0),
                   "ENV_StairRails", "InkBlack", "COL_GrandStairRails", col_height=1.2)
    # ---- ramp ----
    b.oriented_slab((0.0, GS_Y0, GS_Z0), (0.0, GS_Y1, GS_Z1), X * 2.0, 0.62, "StoneAsh", G, col=False)
    ramp_collider(b, "COL_GrandStairRamp", -X, X, GS_Y0, GS_Z0, GS_Y1, GS_Z1, thickness=0.7)
    # tread bands every 0.55 m of run
    n_tr = int((GS_Y1 - GS_Y0) / 0.55)
    for k in range(n_tr):
        y = GS_Y0 + (GS_Y1 - GS_Y0) * (k + 0.5) / n_tr
        z = _z_ramp(y)
        b.plane_strip((0.0, y, z + 0.002), (0, 1, 0), (0, 0, 1), (-X + 0.2, 0.0), (X - 0.2, 0.0),
                      0.09, 0.006, "InkBlack", G, normal=(0.0, -0.47, 0.88))
    # two pale guide inlays running up the slope beside the centre line
    dy, dz = GS_Y1 - GS_Y0, GS_Z1 - GS_Z0
    LL = math.hypot(dy, dz)
    cu, su = dy / LL, dz / LL
    for xx in (-1.15, 1.15):
        b.plane_strip((0.0, GS_Y0, GS_Z0), (1, 0, 0), (0, cu, su), (xx, 0.25), (xx, LL - 0.3), 0.11, 0.004,
                      "StoneIvory", G, n=0.001, normal=(0.0, -su, cu))
    # ---- balustrades ----
    for sgn in (-1, 1):
        rail_slope(b, sgn * (X - 0.15), GS_Y0, GS_Z0, GS_Y1, GS_Z1, "ENV_StairRails", "InkBlack",
                   "COL_GrandStairRails", spike_side=sgn, spike_every=2.2, spike_len=0.34, newel_step=5.2)
    # ---- rib arches over the stair ----
    arch_ys = [38.2, 43.4, 48.6, 53.8]
    for i, y in enumerate(arch_ys):
        zr = _z_ramp(y)
        _thorn_rib(b, (-X - 0.75, y, zr + 4.3), (X + 0.75, y, zr + 4.3), 3.5 - 0.2 * i, "InkBlack",
                   "ENV_GrandStairArches", thick=0.27, thorns=9, thorn_len=0.95)
        # flanking buttress pinnacles
        for sgn in (-1, 1):
            px = sgn * (X + 0.72)
            b.box((px, y, zr + 2.3), (0.6, 0.9, 4.6), "StoneDark", G)
            b.box((px, y, zr + 4.75), (0.8, 1.1, 0.3), "InkBlack", G)
            b.sphere((px, y, zr + 4.98), 0.22, "PaleGold", G, u=8, v=5)
            b.cone_between((px, y, zr + 5.1), (px, y, zr + 6.5 - 0.25 * i), 0.22, "InkBlack", G, seg=6)
    # base plinth under the first arch (gateway posts at the foot of the stair)
    for sgn in (-1, 1):
        b.box((sgn * (X + 0.15), GS_Y0 + 0.2, GS_Z0 + 1.4), (0.9, 1.0, 2.8), "StoneDark", G)
        b.sphere((sgn * (X + 0.15), GS_Y0 + 0.2, GS_Z0 + 2.95), 0.26, "PaleGold", G, u=8, v=5)
        b.cone_between((sgn * (X + 0.15), GS_Y0 + 0.2, GS_Z0 + 3.05),
                       (sgn * (X + 0.15), GS_Y0 + 0.2, GS_Z0 + 4.4), 0.2, "InkBlack", G, seg=5)

    # ---- lantern posts on pedestals along the ramp ----
    for y in (37.4, 45.8, 52.8):
        zr = _z_ramp(y)
        for sgn in (-1, 1):
            px = sgn * (X - 0.72)
            b.box((px, y, zr + 0.12), (0.78, 0.95, 1.3), "StoneAsh", G)
            b.box((px, y, zr + 0.8), (0.88, 1.05, 0.16), "InkBlack", G)
            col_box(b, "COL_GrandStairProps", (px, y, zr + 0.6), (0.85, 1.0, 1.2))
            base = (px, y, zr + 0.86)
            lp = orn.lantern_post(b, base, height=2.9, scale=0.95)
            kit.light("Lantern", lp, "GrandStair")
    # candles clustered at the landing gate
    for sgn in (-1, 1):
        orn.candle_cluster(b, (sgn * 2.6, GS_Y0 - 0.25, GS_Z0), count=5, spread=0.3, seed=3 + sgn, scale=0.9)
    # ---- threshold apron at the summit rim ----
    floor_rect(b, -X, X, GS_Y1, GS_Y1 + 1.05, GS_Z1 - 0.006, "StoneAsh", G,
               col_name="COL_SummitApron", z_col=GS_Z1)
    kit.light("Moon", (0.0, 44.0, 24.0), tag="GrandStair")


# ===========================================================================
# Summit: Crown of Thorns
# ===========================================================================
def _crown_rib(b, G, ang_deg, base_r, z0, height=11.8, lean=4.7, thick=0.62, scale=1.0):
    a = ang_deg * D2R
    c, s = math.cos(a), math.sin(a)
    pts = []
    hw = []
    N = 10
    for i in range(N):
        t = i / (N - 1)
        rr = base_r - lean * (t ** 1.55)
        zz = z0 + height * (t ** 0.88)
        pts.append(Vector((SUM_C[0] + c * rr, SUM_C[1] + s * rr, zz)))
        hw.append(thick * (1.0 - 0.86 * (t ** 1.1)) * scale)
    orn.ribbon_blade(b, pts, hw, 0.34 * scale, normal=(-s, c, 0.0), mat="InkBlack", group=G,
                     thorns=10, thorn_len=1.05 * scale, thorn_side=1, thorn_radius=0.15 * scale,
                     thorn_start=0.12, thorn_end=0.93, edge_trim="PaleGold")


def build_summit(b, kit):
    G = "ENV_Summit"
    C = SUM_C
    cx, cy = C
    R = SUM_R
    z = SUMMIT_Z
    zt = z + SUM_PARAPET_H
    a_open = SUM_OPEN_HALF_DEG
    # ---- arena floor ----
    # Clipped at y = GS_Y1 so the disc's southern cap stays flush with the ramp
    # top edge (the wide threshold apron bridges the mouth beside the clipping
    # chord); the old south cap poked 8 cm above the ramp and blocked the entry.
    col_disc_clip_y(b, "COL_SummitFloor", C, R + 0.15, z, GS_Y1, seg=128)
    visual_disc_clip_y(b, C, R + 0.4, z - 0.01, GS_Y1, "StoneDark", G, seg=144)
    # rim inlays
    b.annulus((cx, cy, z - 0.004), R - 0.75, R - 0.45, "InkBlack", G, seg=72)
    b.annulus((cx, cy, z - 0.004), R - 0.42, R - 0.34, "PaleGold", G, seg=72)
    b.annulus((cx, cy, z - 0.005), 8.3, 8.42, "InkBlack", G, seg=64)
    b.annulus((cx, cy, z - 0.005), 8.46, 8.52, "PaleGold", G, seg=64)
    b.annulus((cx, cy, z - 0.005), 3.3, 3.52, "InkBlack", G, seg=56)
    b.annulus((cx, cy, z - 0.005), 3.58, 3.66, "PaleGold", G, seg=56)
    orn.ring_scroll_band(b, (cx, cy, z - 0.005), 9.75, -0.0, 24, 1.15, group=G, mat="InkBlack")
    orn.ring_scroll_band(b, (cx, cy, z - 0.005), 5.85, -0.0, 16, 1.1, group=G, mat="InkBlack")
    # central crown-seal: a 12-pointed star of ink blades + pale petals
    for k in range(12):
        a = TAU * k / 12
        ca, sa = math.cos(a), math.sin(a)
        b.plane_strip((cx, cy, z - 0.006), (1, 0, 0), (0, 1, 0), (ca * 0.7, sa * 0.7), (ca * 3.2, sa * 3.2),
                      0.14 if k % 2 else 0.24, 0.006, "InkBlack" if k % 2 else "StoneAsh", G, normal=(0, 0, 1))
        b.disc((cx + math.cos(a + TAU / 24) * 2.25, cy + math.sin(a + TAU / 24) * 2.25, z - 0.004), 0.3,
               "StoneIvory", G, seg=12)
    b.annulus((cx, cy, z - 0.003), 0.62, 0.9, "PaleGold", G, seg=32)
    b.disc((cx, cy, z - 0.002), 0.62, "InkBlack", G, seg=28)
    for k in range(6):
        a = TAU * k / 6
        b.box((cx + math.cos(a) * 0.3, cy + math.sin(a) * 0.3, z + 0.02), (0.5, 0.05, 0.05), "PaleGold", G, rot_z=a)
    # radial ink ticks
    for k in range(36):
        a = TAU * k / 36 + TAU / 72
        r0, r1 = (9.0, 9.6) if k % 2 else (6.5, 7.9)
        b.plane_strip((cx, cy, z - 0.006), (1, 0, 0), (0, 1, 0),
                      (math.cos(a) * r0, math.sin(a) * r0), (math.cos(a) * r1, math.sin(a) * r1),
                      0.07, 0.005, "InkBlack", G, normal=(0, 0, 1))

    # ---- parapet (open at the south ramp mouth) ----
    p_a0 = 270.0 + a_open
    p_a1 = 270.0 - a_open + 360.0
    arc_wall(b, C, R, p_a0, p_a1, z, zt, 0.65, "StoneAsh", G, col_name="COL_SummitParapet",
             base_mat="StoneDark", cap_mat="InkBlack", seg_per_deg=0.45, base_h=0.32, cap_h=0.2)
    # posts along the parapet at the rib footings
    rib_angles = [270.0 + a_open + 12.0 + k * (p_a1 - p_a0 - 24.0) / 11.0 for k in range(12)]
    for ad in rib_angles:
        a = ad * D2R
        px, py = polar(C, R + 0.1, ad)
        b.box((px, py, z + 0.78), (0.9, 0.95, 1.56), "StoneDark", G, rot_z=a)
        b.box((px, py, zt + 0.12), (1.06, 1.1, 0.24), "InkBlack", G, rot_z=a)
        b.sphere((px, py, zt + 0.36), 0.2, "PaleGold", G, u=8, v=5)
        b.cone_between((px, py, zt + 0.46), (px, py, zt + 1.65), 0.17, "InkBlack", G, seg=5)
    # black thorn briars winding along the parapet's inner face
    for sgn_i, ad in enumerate((300.0, 345.0, 30.0, 75.0, 120.0, 165.0, 210.0)):
        wall_vine_pts = []
        a0 = ad * D2R
        for i in range(26):
            t = i / 25.0
            aa = a0 + t * 0.55
            wall_vine_pts.append((cx + math.cos(aa) * (R - 0.13), cy + math.sin(aa) * (R - 0.13),
                                  zt - 0.32 + 0.3 * math.sin(t * TAU * 1.6 + sgn_i)))
        b.polyline_tube(wall_vine_pts, 0.075, "InkBlack", "ENV_SummitThorns", seg=5, taper=0.6)
        for i in range(4):
            t = (i + 0.5) / 4.0
            aa = a0 + t * 0.55
            b.cone_between((cx + math.cos(aa) * (R - 0.18), cy + math.sin(aa) * (R - 0.18), zt - 0.3),
                           (cx + math.cos(aa) * (R - 0.8), cy + math.sin(aa) * (R - 0.8), zt - 0.05 + 0.12 * i),
                           0.09, "InkBlack", "ENV_SummitThorns", seg=4)

    # ---- ring of giant thorned crown ribs ----
    for i, ad in enumerate(rib_angles):
        _crown_rib(b, "ENV_SummitCrownRibs", ad, R - 0.28, z + 0.4, height=11.4 + 0.8 * math.sin(i * 1.3),
                   lean=4.9, thick=0.62)
        px, py = polar(C, R - 0.45, ad)
        col_tube(b, "COL_SummitRibs", (px, py, z), (px, py, z + 1.7), 0.66, seg=8)

    # ---- altar + throne + rose backdrop at the north ----
    ax, ay = 0.0, 77.25
    # stepped plinth (visual only, 0.14 m lip is above floor but collider box blocks walking into it)
    b.box((ax, ay, z + 0.09), (5.2, 2.3, 0.18), "StoneAsh", G)
    b.box((ax, ay, z + 0.36), (4.2, 1.5, 0.36), "StonePale", G)
    b.box((ax, ay + 0.05, z + 0.86), (3.0, 1.0, 0.72), "InkCloth", G)
    b.box((ax, ay + 0.05, z + 1.24), (3.16, 1.12, 0.09), "PaleGold", G)
    b.box((ax, ay + 0.05, z + 0.5), (3.1, 1.08, 0.07), "InkBlack", G)
    b.box((ax, ay + 0.05, z + 0.72), (3.06, 1.04, 0.05), "PaleGold", G)
    col_box(b, "COL_SummitAltar", (ax, ay, z + 0.8), (4.4, 1.6, 1.6))
    # candles + chalice-like gold vessels
    orn.candle_cluster(b, (ax - 1.15, ay + 0.1, z + 0.92), count=6, spread=0.35, seed=21, scale=1.0)
    orn.candle_cluster(b, (ax + 1.15, ay + 0.1, z + 0.92), count=6, spread=0.35, seed=23, scale=1.0)
    b.cylinder_between((ax, ay + 0.05, z + 1.28), (ax, ay + 0.05, z + 1.42), 0.12, 0.2, "PaleGold", G, seg=8)
    b.cylinder_between((ax, ay + 0.05, z + 1.42), (ax, ay + 0.05, z + 1.56), 0.2, 0.24, "InkBlack", G, seg=8)
    b.sphere((ax, ay + 0.05, z + 1.7), 0.13, "RelicGlow", G, u=10, v=6)
    kit.light("Relic", (ax, ay + 0.05, z + 1.7), tag="Altar")
    # tall throne backrest of thorns rising behind the altar
    back_pts = []
    for i in range(11):
        t = i / 10.0
        back_pts.append(Vector((0.0, ay + 0.72 + 0.5 * t, z + 1.4 + 7.4 * t)))
    orn.ribbon_blade(b, back_pts, [1.55 * (1 - 0.9 * (i / 10.0)) for i in range(11)], 0.32,
                     normal=(1.0, 0.0, 0.0), mat="InkBlack", group="ENV_SummitAltar", thorns=8, thorn_len=0.75,
                     thorn_side=1, thorn_radius=0.13, edge_trim="PaleGold")
    for sgn in (-1, 1):
        side = []
        for i in range(9):
            t = i / 8.0
            side.append(Vector((sgn * (1.3 - 0.75 * t * t), ay + 0.72 + 0.35 * t, z + 1.4 + 6.3 * t)))
        orn.ribbon_blade(b, side, [0.52 * (1 - 0.86 * (i / 8.0)) for i in range(9)], 0.24,
                         normal=(0.0, 1.0, 0.0), mat="InkBlack", group="ENV_SummitAltar", thorns=7, thorn_len=0.6,
                         thorn_side=sgn, thorn_radius=0.1, edge_trim="PaleGold")
    b.cylinder_between((ax, ay + 1.45, z + 0.0), (ax, ay + 1.45, z + 2.5), 0.34, 0.24, "InkBlack", G, seg=8)
    b.torus((ax, ay + 1.45, z + 2.5), 0.34, 0.07, "PaleGold", G, seg_major=14, seg_minor=5)
    col_tube(b, "COL_SummitAltar", (ax, ay + 1.45, z), (ax, ay + 1.45, z + 2.6), 0.5, seg=8)
    # giant rose-wheel backdrop on the north side, facing south
    orn.rose_window(b, (0.0, cy + 14.6, z + 7.2), (-1, 0, 0), (0, 0, 1), (0, -1, 0), 4.7,
                    group="ENV_RoseWheels", style="summit", spokes=28, scrolls=14, seed=37,
                    moon_glass=True, outer_thorns=32)
    # two supporting spires flanking the rose
    for sgn in (-1, 1):
        px, py = sgn * 5.6, cy + 14.3
        b.box((px, py, z + 6.0), (1.5, 1.5, 12.0), "StoneDark", G)
        b.box((px, py, z + 12.15), (1.9, 1.9, 0.35), "InkBlack", G)
        b.sphere((px, py, z + 12.5), 0.3, "PaleGold", G, u=8, v=5)
        b.cone_between((px, py, z + 12.6), (px, py, z + 17.4), 0.86, "InkBlack", G, seg=6)
        for yy in (cy + 13.3,):
            b.torus((px, py, z + 4.2), 0.82, 0.08, "PaleGold", G, seg_major=10, seg_minor=4)

    # ---- arena braziers ----
    for ad in (305.0, 55.0, 125.0, 235.0):
        px, py = polar(C, 9.6, ad)
        brazier_with_col(kit, b, (px, py, z), scale=1.05, tag="Summit")
    # lanterns flanking the ramp mouth inside the arena
    for sgn in (-1, 1):
        lantern_with_col(kit, b, (sgn * 3.15, GS_Y1 + 1.5, z), scale=1.0, height=3.0, tag="Summit")
        # short closing rails bridge the gap between the ramp balustrades and
        # the parapet jambs so the mouth corners cannot be walked off
        rail_spoke(b, (sgn * (GS_X - 0.15), GS_Y1 - 0.05, z), (sgn * 3.72, GS_Y1 + 0.72, z),
                   "ENV_StairRails", "InkBlack", "COL_SummitParapet", col_height=1.1,
                   band_lo=0.3, band_hi=0.9)
    # candles beside the altar
    orn.candle_cluster(b, (4.05, 74.85, z), count=5, spread=0.34, seed=19, scale=0.9)
    kit.light("Moon", (0.0, cy, z + 13.5), tag="Summit")
    kit.light("Moon", (0.0, cy + 12.4, z + 7.2), tag="CrownRose")

    # ---- markers ----
    kit.enemy("Summit", "boss", (0.0, cy, z + 0.06))
    kit.end((0.0, 74.4, z + 0.06))


# ===========================================================================
# Spinners (geometry is built around the local origin, pivot set separately)
# ===========================================================================
def build_spinners(b):
    # ---- Atrium Halo: a slowly turning ring of hanging lanterns over the abyss ----
    S = "SPIN:AtriumHalo"
    b.torus((0, 0, 0), 6.8, 0.11, "PaleGold", S, seg_major=56, seg_minor=6)
    for k in range(12):
        a = TAU * k / 12
        c, s = math.cos(a), math.sin(a)
        b.cone_between((c * 6.8, s * 6.8, 0.0), (c * 7.45, s * 7.45, 0.32), 0.11, "InkBlack", S, seg=4)
        b.cone_between((c * 6.8, s * 6.8, 0.0), (c * 8.15, s * 8.15, 0.62), 0.085, "InkBlack", S, seg=4)
        if k % 2 == 0:
            # hanging lantern chain
            b.cylinder_between((c * 6.8, s * 6.8, -0.08), (c * 6.8, s * 6.8, -0.72), 0.03, 0.03, "InkBlack", S, seg=4)
            b.sphere((c * 6.8, s * 6.8, -0.98), 0.27, "LanternGlow", S, u=8, v=5)
            b.cylinder_between((c * 6.8, s * 6.8, -1.28), (c * 6.8, s * 6.8, -0.74), 0.04, 0.25, "InkBlack", S, seg=5)
            b.cylinder_between((c * 6.8, s * 6.8, -0.74), (c * 6.8, s * 6.8, -0.52), 0.25, 0.03, "InkBlack", S, seg=5)
    b.set_spinner("AtriumHalo", (ATR_C[0], ATR_C[1], 21.7), speed=0.085)

    # ---- Summit Crown: a ring of thorns circling the arena overhead ----
    S = "SPIN:SummitCrown"
    b.torus((0, 0, 0), 7.2, 0.13, "PaleGold", S, seg_major=64, seg_minor=6)
    b.torus((0, 0.0, -0.25), 6.4, 0.09, "InkBlack", S, seg_major=64, seg_minor=5)
    for k in range(16):
        a = TAU * k / 16
        c, s = math.cos(a), math.sin(a)
        b.cone_between((c * 7.2, s * 7.2, 0.0), (c * 8.3, s * 8.3, 0.5), 0.17, "InkBlack", S, seg=4)
        b.cone_between((c * 7.2, s * 7.2, 0.0), (c * 9.4, s * 9.4, 0.95), 0.12, "InkBlack", S, seg=4)
        # inward-drooping scythe blade
        base = Vector((c * 7.2, s * 7.2, -0.05))
        mid = Vector((c * 6.55, s * 6.55, -0.85))
        tip = Vector((c * 5.35, s * 5.35, -1.15))
        orn.ribbon_blade(b, [base, mid, tip], [0.22, 0.3, 0.02], 0.12, normal=(-s, c, 0.0),
                         mat="InkBlack", group=S, thorns=3, thorn_len=0.36, thorn_radius=0.08, thorn_side=1,
                         edge_trim="PaleGold")
        if k % 2 == 0:
            b.sphere((c * 7.2, s * 7.2, 0.12), 0.2, "EmberGlow", S, u=8, v=5)
    b.set_spinner("SummitCrown", (SUM_C[0], SUM_C[1], SUMMIT_Z + 8.6), speed=-0.11)
