"""Reusable gothic ornaments for The Black Spiral: rose wheels, ink filigree,
pointed arch ribs, columns, braziers, banners and thorned ink blades."""
import math
from mathutils import Vector
from builder import V, TAU, PI, D2R


# ---------------------------------------------------------------------------
# 2D helpers in a plane (u, v) with origin / normal
# ---------------------------------------------------------------------------
def volute_pts(cx, cy, r0, r1, a0, turns, n=20, ccw=1):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = a0 + ccw * turns * TAU * t
        r = r0 + (r1 - r0) * (t ** 0.82)
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def filigree_curl(b, origin, u, v, normal, cx, cy, r0, r1, a0, turns, ccw, mat, group, n=0.12,
                  tube=0.035, tail=0.0, tail_ang=0.0):
    """A volute spiral plus optional straight tail (local 2D coords), as a tube."""
    pts2 = []
    if tail > 0.01:
        # start outside the spiral, run into the outer radius
        sa = a0 - ccw * 0.0001
        px = cx + math.cos(sa) * r0
        py = cy + math.sin(sa) * r0
        for k in range(4):
            t = 1.0 - k / 3.0
            pts2.append((px + math.cos(a0 + tail_ang) * tail * t, py + math.sin(a0 + tail_ang) * tail * t))
    pts2.extend(volute_pts(cx, cy, r0, r1, a0, turns, n=18, ccw=ccw))
    pts3 = [b.plane_pt(origin, u, v, p[0], p[1], n, normal) for p in pts2]
    b.polyline_tube(pts3, tube, mat, group, seg=5)


# ---------------------------------------------------------------------------
# Rose wheels / stained-glass medallions
# ---------------------------------------------------------------------------
def rose_window(b, origin, u, v, normal, R, group="ENV_RoseWheels", style="wall",
                glass_mat="GlassPale", pale_mat="StonePale", dark_mat="InkBlack",
                gold_mat="PaleGold", spokes=16, scrolls=8, seed=0, moon_glass=False,
                outer_thorns=0):
    u = Vector(u).normalized()
    v = Vector(v).normalized()
    normal = Vector(normal).normalized()
    P = Vector(origin)

    # dark backing disc
    b.plane_disc(P, u, v, R * 1.08, dark_mat, group, n=-0.06, normal=normal, seg=40)
    # outer ivory ring + gold hairline
    b.plane_disc(P, u, v, R * 1.10, pale_mat, group, n=-0.02, normal=normal, seg=40, r_in=R * 0.94)
    b.plane_disc(P, u, v, R * 0.96, dark_mat, group, n=0.0, normal=normal, seg=40, r_in=R * 0.90)
    b.plane_ring_tube(P, u, v, R * 1.07, R * 0.022, pale_mat, group, n=0.015, normal=normal, seg=40)
    b.plane_ring_tube(P, u, v, R * 0.92, R * 0.016, gold_mat, group, n=0.05, normal=normal, seg=40)

    # luminous wedges (gaps left as dark tracery)
    wedges = spokes // 2
    glass_dark = "GlassDeep" if style != "summit" else "GlassPale"
    for k in range(wedges):
        a0 = TAU * k / wedges
        a1 = a0 + TAU / wedges
        gap = TAU / wedges * (0.20 if style != "summit" else 0.14)
        gmat = glass_mat
        if style == "summit" and k % 2 == 1:
            gmat = "StoneIvory"
        b.plane_disc(P, u, v, R * 0.86, gmat, group, n=0.03, normal=normal,
                     r_in=R * 0.46, seg=5, a0=a0 + gap * 0.5, a1=a1 - gap * 0.5)
        # a narrower dark slit in the centre of the pane
        b.plane_disc(P, u, v, R * 0.75, glass_dark, group, n=0.045, normal=normal,
                     r_in=R * 0.60, seg=3, a0=a0 + TAU / wedges * 0.42, a1=a0 + TAU / wedges * 0.58)
    # central glow rose
    b.plane_disc(P, u, v, R * 0.30, glass_mat, group, n=0.06, normal=normal, seg=20)
    b.plane_disc(P, u, v, R * 0.34, pale_mat, group, n=0.08, normal=normal, seg=24, r_in=R * 0.30)
    b.plane_disc(P, u, v, R * 0.44, dark_mat, group, n=0.07, normal=normal, seg=28, r_in=R * 0.36)
    b.plane_ring_tube(P, u, v, R * 0.44, R * 0.020, gold_mat, group, n=0.10, normal=normal, seg=28)

    # radial tracery spokes
    for k in range(spokes):
        a = TAU * k / spokes
        ca, sa = math.cos(a), math.sin(a)
        b.plane_strip(P, u, v, (ca * R * 0.35, sa * R * 0.35), (ca * R * 0.94, sa * R * 0.94),
                      R * 0.055, 0.05, dark_mat, group, n=0.10, normal=normal)
        if spokes % 2 == 0 and k % 2 == 1:
            a2 = a + PI / spokes
            b.plane_strip(P, u, v, (math.cos(a2) * R * 0.44, math.sin(a2) * R * 0.44),
                          (math.cos(a2) * R * 0.86, math.sin(a2) * R * 0.86),
                          R * 0.035, 0.04, dark_mat, group, n=0.095, normal=normal)
    # hub star
    star_n = 8
    for k in range(star_n):
        a = TAU * k / star_n + 0.2
        b.plane_strip(P, u, v, (math.cos(a) * R * 0.06, math.sin(a) * R * 0.06),
                      (math.cos(a) * R * 0.26, math.sin(a) * R * 0.26),
                      R * 0.065, 0.035, dark_mat, group, n=0.12, normal=normal)
    b.plane_disc(P, u, v, R * 0.10, gold_mat, group, n=0.14, normal=normal, seg=12)

    # ink filigree scrollwork in the mid band
    if scrolls > 0:
        for k in range(scrolls):
            a = TAU * k / scrolls + (0.25 if scrolls % 2 else 0.0)
            cr = R * 0.64
            cx, cy = math.cos(a) * cr, math.sin(a) * cr
            sz = R * 0.155
            ccw = 1 if k % 2 == 0 else -1
            filigree_curl(b, P, u, v, normal, cx, cy, sz, sz * 0.16,
                          a + 1.2 * ccw, 1.35, ccw, gold_mat, group, n=0.135, tube=R * 0.015)
            # a small leaf / teardrop beside it
            la = a + 0.52 * ccw
            b.plane_strip(P, u, v,
                          (math.cos(la) * cr, math.sin(la) * cr),
                          (math.cos(la + 0.34 * ccw) * (cr + R * 0.14), math.sin(la + 0.34 * ccw) * (cr + R * 0.14)),
                          R * 0.075, 0.02, gold_mat, group, n=0.13, normal=normal)
            # tiny ink dot
            b.plane_disc(P, u, v, R * 0.028, dark_mat, group, n=0.15, normal=normal, seg=8)
            ox, oy = math.cos(a + PI / scrolls) * R * 0.66, math.sin(a + PI / scrolls) * R * 0.66
            b.plane_disc(P, u, v, R * 0.035, dark_mat, group, n=0.15, normal=normal, seg=8)

    # little pale studs around the dark outer band
    studs = max(16, spokes)
    for k in range(studs):
        a = TAU * k / studs
        px, py = math.cos(a) * R * 0.975, math.sin(a) * R * 0.975
        b.plane_disc(P, u, v, R * 0.024, gold_mat, group, n=0.04, normal=normal, seg=6)

    # optional ring of outward thorns (summit wheels)
    if outer_thorns > 0:
        for k in range(outer_thorns):
            a = TAU * k / outer_thorns
            ca, sa = math.cos(a), math.sin(a)
            base = P + u * ca * R * 1.09 + v * sa * R * 1.09 + normal * (-0.02)
            tip = P + u * ca * R * (1.09 + 0.22) + v * sa * R * (1.09 + 0.22) + normal * (-0.02)
            b.cone_between(base, tip, R * 0.06, dark_mat, group, seg=3)


# ---------------------------------------------------------------------------
# Ink vines and scrollwork on walls
# ---------------------------------------------------------------------------
def wall_vine(b, origin, u, v, normal, length, height, mat="InkBlack", group="ENV_Filigree",
              flip=1, tube=0.045, waves=1.5, curls=2, curl_r=0.55):
    u = Vector(u).normalized()
    v = Vector(v).normalized()
    normal = Vector(normal).normalized()
    nrm = 0.07
    pts = []
    N = 34
    for i in range(N + 1):
        t = i / N
        x = t * length
        y = flip * height * 0.42 * (1.0 - math.cos(t * TAU * waves))
        pts.append(b.plane_pt(origin, u, v, x, y, nrm, normal))
    b.polyline_tube(pts, tube, mat, group, seg=5, taper=0.7)
    for k in range(curls):
        t = (k + 0.5) / curls
        x = t * length
        y = flip * height * 0.42 * (1.0 - math.cos(t * TAU * waves))
        sz = curl_r * (0.75 + 0.35 * math.sin(k * 1.7 + 0.3))
        ccw = 1 if flip > 0 else -1
        # alternate curl orientation
        if k % 2 == 1:
            ccw = -ccw
        filigree_curl(b, origin, u, v, normal, x, y + flip * (sz + 0.12), sz, sz * 0.16,
                      0.4 if ccw > 0 else PI - 0.4, 1.3, ccw, mat, group, n=nrm + 0.015, tube=tube * 0.8,
                      tail=sz * 0.4, tail_ang=-1.2 if flip > 0 else 1.2)
        # leaf blades
        for j in range(3):
            lx = x + (j - 1) * length * 0.055
            ly = y + flip * (0.16 + j * 0.13)
            tang = Vector((1.0, flip * 0.35 * (j - 1)))
            tang.normalize()
            perp = Vector((-tang.y, tang.x)) * (0.055 + 0.015 * j)
            p0 = (lx - tang.x * 0.22, ly - tang.y * 0.22)
            p1 = (lx + tang.x * 0.22, ly + tang.y * 0.22)
            quad = [b.plane_pt(origin, u, v, p0[0] - perp.x, p0[1] - perp.y, nrm, normal),
                    b.plane_pt(origin, u, v, lx - perp.x * 0.2, ly - perp.y * 0.2, nrm, normal),
                    b.plane_pt(origin, u, v, p1[0] + perp.x, p1[1] + perp.y, nrm, normal),
                    b.plane_pt(origin, u, v, lx + perp.x * 0.2, ly + perp.y * 0.2, nrm, normal)]
            b.emit(quad, [(0, 1, 2, 3)], mat, group)


def ring_scroll_band(b, center, radius, z, count, height, group="ENV_Filigree", mat="InkBlack",
                     inward=False, arc0=0.0, arc1=TAU, center_xy=None):
    """Small repeating S-scrolls around a circular floor/ceiling band lying in XY."""
    cxy = center_xy if center_xy is not None else (center[0], center[1])
    for k in range(count):
        a = arc0 + (arc1 - arc0) * (k + 0.5) / count
        c, s = math.cos(a), math.sin(a)
        # radial/tangential frame on floor
        origin = (cxy[0] + c * radius, cxy[1] + s * radius, z)
        u = (-s, c, 0.0)       # tangent
        v = (c, s, 0.0)        # radial (outward)
        normal = (0.0, 0.0, 1.0)
        sz = height * 0.5
        filigree_curl(b, origin, u, v, normal, 0.0, 0.0, sz, sz * 0.14, 0.3, 1.15, 1,
                      mat, group, n=0.03, tube=0.032)
        filigree_curl(b, origin, u, v, normal, sz * 1.5, 0.0, sz, sz * 0.14, PI - 0.3, 1.15, -1,
                      mat, group, n=0.03, tube=0.032)


# ---------------------------------------------------------------------------
# Pointed gothic arch ribs
# ---------------------------------------------------------------------------
def arch_rib(b, p0, p1, rise, mat="InkBlack", group="ENV_Arches", thick=0.14, seg=12,
             finial=True, second=False):
    p0 = Vector(p0)
    p1 = Vector(p1)
    mid = (p0 + p1) * 0.5
    half = (p1 - p0)
    half_len = half.length * 0.5
    if half_len < 1e-4:
        return
    hdir = half.normalized()
    pts = []
    for i in range(seg + 1):
        s = i / seg
        x = -math.cos(s * PI * 0.5) * half_len
        z = (math.sin(s * PI * 0.5) ** 0.72) * rise
        pts.append(mid + hdir * x + Vector((0, 0, z)))
    for i in range(1, seg + 1):
        s = 1.0 - i / seg
        x = math.cos(s * PI * 0.5) * half_len
        z = (math.sin(s * PI * 0.5) ** 0.72) * rise
        pts.append(mid + hdir * x + Vector((0, 0, z)))
    b.polyline_tube(pts, thick, mat, group, seg=6)
    if second:
        pts2 = []
        for i in range(seg + 1):
            s = i / seg
            x = -math.cos(s * PI * 0.5) * half_len * 0.86
            z = (math.sin(s * PI * 0.5) ** 0.72) * rise * 0.84
            pts2.append(mid + hdir * x + Vector((0, 0, z)))
        for i in range(1, seg + 1):
            s = 1.0 - i / seg
            x = math.cos(s * PI * 0.5) * half_len * 0.86
            z = (math.sin(s * PI * 0.5) ** 0.72) * rise * 0.84
            pts2.append(mid + hdir * x + Vector((0, 0, z)))
        b.polyline_tube(pts2, thick * 0.5, mat, group, seg=5)
    if finial:
        apex = mid + Vector((0, 0, rise))
        b.sphere(apex + Vector((0, 0, 0.06)), thick * 1.7, mat, group, u=8, v=5)
        b.cone_between(apex + Vector((0, 0, 0.12)), apex + Vector((0, 0, 0.12 + rise * 0.22)), thick * 0.7, mat, group, seg=5)


# ---------------------------------------------------------------------------
# Columns
# ---------------------------------------------------------------------------
def gothic_column(b, base, height, radius, group="ENV_Columns", col_name=None,
                  shaft="StonePale", trim="InkBlack", gold="PaleGold", seg=10, capital=True,
                  col=True, bands=True):
    x, y, z = base
    # plinth
    b.cylinder_between((x, y, z), (x, y, z + 0.28 * radius + 0.22), radius * 1.55, radius * 1.45, trim, group, seg=seg)
    b.torus((x, y, z + 0.30 * radius + 0.22), radius * 1.28, radius * 0.22, gold, group, normal=(0, 0, 1), seg_major=12, seg_minor=5)
    # shaft
    b.cylinder_between((x, y, z + 0.3 * radius + 0.22), (x, y, z + height - 0.6 * radius), radius, radius * 0.86, shaft, group, seg=seg)
    # flutes: thin dark strips down the shaft
    for k in range(6):
        a = TAU * k / 6 + 0.3
        dx, dy = math.cos(a) * radius * 0.96, math.sin(a) * radius * 0.96
        b.cylinder_between((x + dx, y + dy, z + 0.7), (x + dx * 0.88, y + dy * 0.88, z + height - 0.9),
                           radius * 0.075, radius * 0.065, trim, group, seg=5)
    if bands:
        for frac in (0.34, 0.68):
            zz = z + 0.3 * radius + 0.22 + (height - 0.9 * radius - 0.22) * frac
            rr = radius * (1.0 - 0.12 * frac)
            b.torus((x, y, zz), rr * 1.02, radius * 0.11, trim, group, normal=(0, 0, 1), seg_major=12, seg_minor=5)
            b.torus((x, y, zz + radius * 0.14), rr * 1.0, radius * 0.045, gold, group, normal=(0, 0, 1), seg_major=12, seg_minor=4)
    if capital:
        b.cylinder_between((x, y, z + height - 0.62 * radius), (x, y, z + height - 0.28 * radius), radius * 0.9, radius * 1.5, trim, group, seg=seg)
        b.torus((x, y, z + height - 0.62 * radius), radius * 0.95, radius * 0.14, gold, group, normal=(0, 0, 1), seg_major=12, seg_minor=5)
        b.cylinder_between((x, y, z + height - 0.28 * radius), (x, y, z + height), radius * 1.62, radius * 1.55, trim, group, seg=4)
    if col:
        cn = col_name or ("COL_" + group)
        oct_pts = [(x + math.cos(TAU * k / 8 + PI / 8) * radius * 1.25, y + math.sin(TAU * k / 8 + PI / 8) * radius * 1.25) for k in range(8)]
        # add collision geometry without visual
        pts = [(p[0], p[1], z) for p in oct_pts] + [(p[0], p[1], z + height) for p in oct_pts]
        faces = [tuple(reversed(range(8))), tuple(range(8, 16))]
        for i in range(8):
            j = (i + 1) % 8
            faces.append((i, j, 8 + j, 8 + i))
        b.collision.setdefault(cn, type(b.collision.get(cn))()) if False else None
        from builder import Accum
        b.collision.setdefault(cn, Accum()).add(pts, faces)


# ---------------------------------------------------------------------------
# Props: braziers, lanterns, candles, banners
# ---------------------------------------------------------------------------
def brazier(b, base, group="ENV_Props", height=1.25, scale=1.0, iron="InkBlack", trim="PaleGold",
            ember="EmberGlow"):
    x, y, z = base
    s = scale
    # three splayed legs
    for k in range(3):
        a = TAU * k / 3 + 0.4
        dx, dy = math.cos(a) * 0.32 * s, math.sin(a) * 0.32 * s
        b.cylinder_between((x + dx, y + dy, z), (x + dx * 0.35, y + dy * 0.35, z + height * s * 0.62), 0.045 * s, 0.035 * s, iron, group, seg=5)
        b.sphere((x + dx, y + dy, z + 0.06 * s), 0.075 * s, trim, group, u=6, v=4)
    # stem + ornamental knop
    b.cylinder_between((x, y, z + height * s * 0.55), (x, y, z + height * s * 0.95), 0.055 * s, 0.075 * s, iron, group, seg=6)
    b.sphere((x, y, z + height * s * 0.70), 0.12 * s, trim, group, u=8, v=5)
    b.torus((x, y, z + height * s * 0.86), 0.16 * s, 0.035 * s, trim, group, normal=(0, 0, 1), seg_major=12, seg_minor=4)
    # bowl
    b.cylinder_between((x, y, z + height * s * 0.94), (x, y, z + height * s * 1.12), 0.14 * s, 0.44 * s, iron, group, seg=10)
    b.torus((x, y, z + height * s * 1.12), 0.42 * s, 0.055 * s, trim, group, normal=(0, 0, 1), seg_major=14, seg_minor=5)
    # coals and flames
    b.sphere((x, y, z + height * s * 1.12 + 0.03 * s), 0.34 * s, ember, group, u=10, v=4, scale=(1, 1, 0.45))
    b.sphere((x + 0.08 * s, y, z + height * s * 1.25), 0.17 * s, ember, group, u=7, v=4, scale=(0.8, 0.8, 1.8))
    b.cone_between((x + 0.08 * s, y, z + height * s * 1.34), (x + 0.12 * s, y + 0.03 * s, z + height * s * 1.72), 0.13 * s, ember, group, seg=6)
    b.cone_between((x - 0.12 * s, y + 0.05 * s, z + height * s * 1.26), (x - 0.16 * s, y + 0.06 * s, z + height * s * 1.55), 0.09 * s, ember, group, seg=5)
    return (x, y, z + height * s * 1.55)


def lantern_post(b, base, group="ENV_Props", height=2.9, arm=0.0, scale=1.0, iron="InkBlack",
                 trim="PaleGold", glow="LanternGlow", arm_dir=(1, 0)):
    """Wrought-iron post with a lantern; `arm` extends the lantern sideways."""
    x, y, z = base
    s = scale
    b.cylinder_between((x, y, z), (x, y, z + 0.22 * s), 0.24 * s, 0.18 * s, "StonePale", group, seg=8)
    b.cylinder_between((x, y, z + 0.22 * s), (x, y, z + height * s * 0.88), 0.055 * s, 0.045 * s, iron, group, seg=6)
    b.torus((x, y, z + height * s * 0.6), 0.11 * s, 0.03 * s, trim, group, normal=(0, 0, 1), seg_major=10, seg_minor=4)
    # scroll brackets
    for k in range(2):
        ang = (0.4 + k * PI * 0.9)
        cx, cy = x + math.cos(ang) * 0.17 * s, y + math.sin(ang) * 0.17 * s
        pts = volute_pts(cx, cy, 0.20 * s, 0.04 * s, ang + 1.0, 1.2, n=14, ccw=1 if k == 0 else -1)
        b.polyline_tube([(p[0], p[1], z + height * s * 0.72) for p in pts], 0.03 * s, iron, group, seg=5)
    lx, ly = x, y
    lz = z + height * s * 0.88
    if arm > 0.01:
        ax, ay = Vector(arm_dir).normalized()
        ex, ey = x + ax * arm, y + ay * arm
        b.polyline_tube([(x, y, lz), (x + ax * arm * 0.5, y + ay * arm * 0.5, lz + 0.35 * s),
                         (ex, ey, lz + 0.18 * s), (ex, ey, lz + 0.02 * s)], 0.04 * s, iron, group, seg=5)
        # curl under the arm
        pts = volute_pts(x + ax * arm * 0.45, y + ay * arm * 0.45, 0.3 * s, 0.04 * s, 2.4, 1.1, n=14, ccw=1)
        b.polyline_tube([(p[0], p[1], lz + 0.02 * s) for p in pts], 0.028 * s, trim, group, seg=5)
        lx, ly, lz = ex, ey, lz
        b.cylinder_between((lx, ly, lz + 0.02 * s), (lx, ly, lz - 0.22 * s), 0.02 * s, 0.02 * s, iron, group, seg=4)
        lz -= 0.22 * s
    # lantern body: glowing core in a black cage with a pointed roof
    b.sphere((lx, ly, lz - 0.26 * s), 0.24 * s, glow, group, u=6, v=4, scale=(0.82, 0.82, 1.15))
    for k in range(4):
        a = TAU * k / 4 + PI / 4
        dx, dy = math.cos(a) * 0.22 * s, math.sin(a) * 0.22 * s
        b.cylinder_between((lx + dx, ly + dy, lz - 0.52 * s), (lx + dx, ly + dy, lz - 0.02 * s), 0.025 * s, 0.025 * s, iron, group, seg=4)
    b.cylinder_between((lx, ly, lz - 0.56 * s), (lx, ly, lz - 0.50 * s), 0.22 * s, 0.30 * s, iron, group, seg=4)
    b.cylinder_between((lx, ly, lz - 0.04 * s), (lx, ly, lz + 0.22 * s), 0.34 * s, 0.02 * s, iron, group, seg=4)
    b.sphere((lx, ly, lz + 0.26 * s), 0.055 * s, trim, group, u=6, v=4)
    return (lx, ly, lz - 0.26 * s)


def candle_cluster(b, base, group="ENV_Props", count=5, spread=0.5, seed=1, wax="StoneIvory",
                   flame="EmberGlow", scale=1.0):
    x, y, z = base
    for i in range(count):
        a = seed * 1.37 + i * 2.39996
        rr = 0.10 if i == 0 else spread * (0.35 + 0.55 * ((i * 37 + seed * 11) % 10) / 10.0)
        cx, cy = x + math.cos(a) * rr, y + math.sin(a) * rr
        h = (0.28 + 0.32 * ((i * 53 + seed * 7) % 10) / 10.0) * scale
        b.cylinder_between((cx, cy, z), (cx, cy, z + h), 0.06 * scale, 0.05 * scale, wax, group, seg=6)
        b.cone_between((cx, cy, z + h + 0.01), (cx, cy, z + h + 0.17 * scale), 0.045 * scale, flame, group, seg=5)


def banner(b, top_center, width, height, mat="InkCloth", emblem="StonePale", group="ENV_Props",
           normal=(0, -1, 0), style=0):
    """Hanging cloth banner facing `normal` (vertical plane)."""
    tc = Vector(top_center)
    n = Vector(normal).normalized()
    u = Vector((0, 0, 1)).cross(n).normalized()  # horizontal along the wall
    if u.length < 1e-4:
        u = Vector((1, 0, 0))
    v = Vector((0, 0, -1))  # downward
    hw = width * 0.5
    # cloth: 3 vertical strips, bottom swallowtail
    cols = 6
    rows = 5
    verts = []
    for j in range(rows + 1):
        tv = j / rows
        for i in range(cols + 1):
            tu = i / cols
            x = -hw + width * tu
            y = -height * tv
            if j == rows:
                # swallowtail cut-out at the centre
                y += height * 0.14 * (1.0 - abs(tu - 0.5) * 2.0) * 1.4
            # slight hanging billow
            off = math.sin(tv * PI * 1.4 + tu * 4.2) * 0.05
            verts.append(tc + u * x + v * (tv * height + (-y - tv * height)) + n * (0.0 + off) - v * (y * 0.0))
    # rebuild properly (above got convoluted): positions
    verts = []
    for j in range(rows + 1):
        tv = j / rows
        for i in range(cols + 1):
            tu = i / cols
            x = -hw + width * tu
            down = height * tv
            if j == rows:
                down -= height * 0.16 * (1.0 - abs(tu - 0.5) * 2.0) * 1.5
            off = math.sin(tv * PI * 1.3 + tu * 4.5) * 0.045 * tv
            verts.append(tc + u * x - v * down + n * off)
    faces = []
    for j in range(rows):
        for i in range(cols):
            a = j * (cols + 1) + i
            b_ = a + 1
            c = a + cols + 2
            d = a + cols + 1
            faces.append((a, b_, c, d))
    b.emit(verts, faces, mat, group)
    # rod + finials
    b.cylinder_between(tc - u * (hw + 0.18) + n * 0.03, tc + u * (hw + 0.18) + n * 0.03, 0.055, 0.055, "InkBlack", group, seg=6)
    for sgn in (-1, 1):
        b.sphere(tc + u * sgn * (hw + 0.22) + n * 0.03, 0.085, "PaleGold", group, u=6, v=4)
    # emblem: ring with a vertical stroke / crescent
    e0 = tc - v * (height * 0.40) + n * 0.085
    R = width * 0.24
    if style == 0:
        b.plane_ring_tube(e0, u, -v, R, 0.035, emblem, group, normal=n, seg=20)
        b.plane_strip(e0, u, -v, (0, -R * 1.25), (0, R * 1.25), 0.07, 0.03, emblem, group, normal=n)
        b.plane_disc(e0, u, -v, R * 0.28, emblem, group, n=0.01, normal=n, seg=10)
    elif style == 1:
        # crescent + spike
        b.plane_disc(e0, u, -v, R, emblem, group, n=0.0, normal=n, seg=22)
        b.plane_disc(e0 + u * R * 0.36, u, -v, R * 0.82, mat, group, n=0.02, normal=n, seg=22)
        b.plane_strip(e0, u, -v, (-R * 0.1, -R * 1.45), (-R * 0.1, R * 1.35), 0.08, 0.03, emblem, group, normal=n)
    else:
        # diamond eye
        for k in range(4):
            a = TAU * k / 4 + PI / 4
            pa = (math.cos(a) * R * 1.25, math.sin(a) * R * 1.25)
            pb = (math.cos(a + PI / 2) * R * 1.25, math.sin(a + PI / 2) * R * 1.25)
            b.plane_strip(e0, u, -v, pa, pb, 0.06, 0.03, emblem, group, normal=n)
        b.plane_disc(e0, u, -v, R * 0.36, emblem, group, n=0.01, normal=n, seg=12)


# ---------------------------------------------------------------------------
# Thorned ink blades / wings
# ---------------------------------------------------------------------------
def ribbon_blade(b, pts, half_widths, thickness, normal, mat, group, thorns=0, thorn_len=1.0,
                 thorn_side=1, thorn_radius=0.16, thorn_start=0.15, thorn_end=0.95, edge_trim=None):
    """A tapered blade/ribbon along 3D polyline `pts` with solid thickness along
    `normal`; optional thorns on the +side of the in-plane perpendicular."""
    pts = [Vector(p) for p in pts]
    n = Vector(normal).normalized()
    N = len(pts)
    if N < 2:
        return
    # in-plane perpendiculars
    perps = []
    for i in range(N):
        if i == 0:
            t = pts[1] - pts[0]
        elif i == N - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[i + 1] - pts[i - 1]
        t.normalize()
        p = n.cross(t)
        if p.length < 1e-4:
            p = Vector((0, 0, 1))
        p.normalize()
        # keep perpendicular orientation consistent: dot with first
        if i == 0:
            perps.append(p)
        else:
            if p.dot(perps[-1]) < 0:
                p = -p
            perps.append(p)
    verts = []
    for i in range(N):
        hw = half_widths[i] if isinstance(half_widths, (list, tuple)) else half_widths
        p = perps[i]
        c = pts[i]
        for su in (-1, 1):
            for sn in (-1, 1):
                verts.append(c + p * (hw * su) + n * (thickness * 0.5 * sn))
    # index: i*4 + (su==-1?0:2) + (sn==-1?0:1)
    def idx(i, su, sn):
        return i * 4 + (0 if su < 0 else 2) + (0 if sn < 0 else 1)
    faces = []
    for i in range(N - 1):
        for sn in (-1, 1):
            faces.append((idx(i, -1, sn), idx(i, 1, sn), idx(i + 1, 1, sn), idx(i + 1, -1, sn)))
        for su in (-1, 1):
            faces.append((idx(i, su, -1), idx(i + 1, su, -1), idx(i + 1, su, 1), idx(i, su, 1)))
    for i, ii in ((0, 0), (N - 1, N - 1)):
        faces.append((idx(ii, -1, -1), idx(ii, -1, 1), idx(ii, 1, 1), idx(ii, 1, -1)))
    b.emit(verts, faces, mat, group)
    if edge_trim is not None:
        edge_pts = [pts[i] + perps[i] * ((half_widths[i] if isinstance(half_widths, (list, tuple)) else half_widths) * -0.9) for i in range(N)]
        b.polyline_tube(edge_pts, 0.06, edge_trim, group, seg=5)
    if thorns > 0:
        for k in range(thorns):
            t = thorn_start + (thorn_end - thorn_start) * (k + 0.5) / thorns
            fi = t * (N - 1)
            i = min(N - 2, max(0, int(fi)))
            frac = fi - i
            c = pts[i].lerp(pts[i + 1], frac)
            p = perps[i].lerp(perps[i + 1], frac).normalized()
            hw = (half_widths[i] if isinstance(half_widths, (list, tuple)) else half_widths)
            ln = thorn_len * (0.65 + 0.45 * math.sin((k + 1) * 1.9 + 0.4))
            base = c + p * (hw * 0.72 * thorn_side)
            tip = base + p * (thorn_side * ln) - (pts[i + 1] - pts[i]).normalized() * (ln * 0.28)
            b.cone_between(base, tip, thorn_radius * (0.8 + 0.25 * math.sin(k * 1.3)), mat, group, seg=4)
