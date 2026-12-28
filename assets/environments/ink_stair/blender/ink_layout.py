"""Shared coordinates and geometry helpers for The Black Spiral build.

Blender axes: +X east, +Y north, +Z up.  Godot imports as +X east, +Y up,
-Z north (so Blender +Y is Godot -Z).  All walkable surfaces are colliders at
their nominal height; visuals are nudged down a few millimetres where two
floor pieces overlap in plan, so nothing z-fights at runtime.
"""
import math
from mathutils import Vector
from builder import Accum, TAU, PI, D2R

D2R = math.pi / 180.0

# ---------------------------------------------------------------------------
# Levels
# ---------------------------------------------------------------------------
GROUND_Z = 0.0
GAL_Z = 14.5
SUMMIT_Z = 27.0

# ---------------------------------------------------------------------------
# Layout constants
# ---------------------------------------------------------------------------
# Narthex (start approach, runs south -> north into the hub)
NAR_X = 3.2
NAR_Y0 = -57.6
NAR_Y1 = -48.0
NAR_H = 7.6

# Scribe's Crossroads (octagonal hub)
HUB_C = (0.0, -37.6)
HUB_R = 10.4
HUB_H = 10.6
HUB_WALL = 1.0
HUB_GATE_H = 6.6
HUB_S_HALF = 3.2
HUB_WE_HALF = 2.7
HUB_N_HALF = 2.8

# Rosewheel Atrium
ATR_C = (0.0, -8.0)
ATR_R = 18.0
ATR_H = 21.0
ATR_WALL = 1.4
ATR_GATE_H = 6.8
ATR_GATE_HALF = 2.8          # half width of the ground gateways in metres
ABYSS_R0, ABYSS_R1 = 4.6, 6.4
BRIDGE_HALF = 1.25
# Twin stairs
STAIR_TOP_Z = 14.5
IN_R0, IN_R1 = 10.2, 14.0
IN_A0, IN_A1 = -90.0, 90.0
OUT_R0, OUT_R1 = 14.7, 17.5
OUT_A0, OUT_A1 = -180.0, 0.0
GAL_R0, GAL_R1 = 10.2, 14.7
GAL_A0, GAL_A1 = 90.0, 270.0

# West wing: Thorn Cloister
CLO_C = (-31.0, -37.6)
CLO_R_OUT = 11.0
CLO_R_IN = 5.2
CLO_WALL = 1.0
CLO_H = 7.2
CLO_COURT_WALL = 0.7
CLO_COURT_H = 4.4
CLO_OPEN_A0, CLO_OPEN_A1 = 122.0, 158.0     # opening into the inner court

# East wing: Scriptorium
SCR_X0, SCR_X1 = 22.0, 40.0
SCR_Y0, SCR_Y1 = -46.6, -28.6
SCR_H = 8.4
SCR_WALL = 1.0
SCR_ALCOVE_X1 = 44.8
SCR_ALCOVE_Y0, SCR_ALCOVE_Y1 = -33.6, -29.2
SCR_ALCOVE_H = 4.6

# Loop corridors from the wings up to the Atrium's west / east gates
COR_HALF = 2.7
LOOP_Y_TOP = -5.3
LOOP_Y_BOT = -10.7
LOOP_X_W = -31.0
LOOP_X_E = 31.0

# North landing corridor (gallery level) from the Atrium to the maze
COR_X_IN = 1.9
COR_X_OUT = 2.2
COR_Y0 = 6.0           # meets the inner stair top edge (r 10.2..14.0 at north)
COR_Y1 = 18.3          # maze south boundary wall centre line
COR_H = 5.2

# Hall of the Long Margin (maze), floor at GAL_Z
MZ_XL = [-10.375, -6.225, -2.075, 2.075, 6.225, 10.375]   # wall centre lines (6)
MZ_YL = [18.3, 21.75, 25.2, 28.65, 32.1]                    # wall centre lines (5)
MZ_T = 0.45
MZ_H = 4.0
MZ_XC = [-8.3, -4.15, 0.0, 4.15, 8.3]
MZ_YC = [20.025, 23.475, 26.925, 30.375]
MZ_MOUTH = 1.9          # half width of the south / north openings
MZ_OX0, MZ_OY0, MZ_OX1, MZ_OY1 = -10.6, 18.075, 10.6, 32.325
# west annex of the maze
ANX_X0, ANX_X1 = -16.65, -10.15
ANX_Y0, ANX_Y1 = 18.525, 22.8
ANX_H = 3.5
ANX_DOOR_Y0, ANX_DOOR_Y1 = 19.7, 21.3
# east annex of the maze (a full loop with two doorways)
EANX_XC = 18.0          # east wall centre line
EANX_X_IN = 17.775      # interior east face
EANX_H = 4.0
EANX_DOOR_Y = [(22.9, 24.4), (29.2, 30.7)]   # gaps in the maze east boundary wall
# side chambers flanking the landing corridor (gallery level)
LCH_X_IN = 2.7          # inner face of the corridor side wall / room west edge
LCH_X_OUT = 9.0         # chamber outer wall centre line
LCH_Y_S = 12.0          # chamber south wall centre line
LCH_Y_N = 18.3          # shared with the maze south boundary wall
LCH_H = 4.0
LCH_DOOR_Y = (13.7, 16.1)   # gap in the landing corridor side wall
LCH_MAZE_DOOR_W = (-8.2, -6.7)   # gap in the maze south wall from the west chamber
LCH_MAZE_DOOR_E = (4.2, 5.7)     # gap in the maze south wall from the east chamber
# ground-level vestries off the outer walls of the loop corridors
VES_X_IN = 34.4         # inner face of the loop outer wall
VES_X_OUT = 40.0        # vestry outer wall centre line
VES_Y0, VES_Y1 = -24.0, -15.0
VES_H = 6.2
VES_DOOR = (-20.5, -17.5)    # gap in the loop outer wall

# Grand Stair to the Crown
GS_X = 3.7
GS_Y0 = 34.2            # top of the flat landing is GS_Y0; ramp starts here
GS_Y1 = 56.65           # ramp tops out flush with the summit disc's south rim
GS_LAND_Y0 = 32.325
GS_Z0 = GAL_Z
GS_Z1 = SUMMIT_Z

# Crown of Thorns (summit arena)
SUM_C = (0.0, 68.25)
SUM_R = 11.6
SUM_OPEN_HALF_DEG = 18.6     # = asin(3.7 / 11.6)
SUM_PARAPET_H = 1.15

# ---------------------------------------------------------------------------
# Methodology layer: shortcut posterns, Scribe's Loft, Margin Seal
# ---------------------------------------------------------------------------
# Narrow service passages linking the Scribe's Crossroads to each wing.  They
# are gated at the wing end; slaying that wing's ghoul raises the portcullis,
# turning the long hub -> corridor -> wing route into a nested micro-loop.
POSTER_Y = -44.6
POSTER_HALF = 1.3
POSTER_H = 3.8
POSTER_WALL_H = 4.4
POSTER_LINTEL_Z = 4.1                     # underside of wall above each postern mouth (arch apex)
POSTER_Y_S = POSTER_Y - POSTER_HALF      # -45.9 (south edge)
POSTER_Y_N = POSTER_Y + POSTER_HALF      # -43.3 (north edge)
POSTER_W_X0, POSTER_W_X1 = -24.2, -6.4   # west postern floor extents
POSTER_E_X0, POSTER_E_X1 = 6.4, 22.4     # east postern floor extents
POSTER_W_GATE_X = -20.9                  # portcullis plane (west, near cloister)
POSTER_E_GATE_X = 20.7                   # portcullis plane (east, near scriptorium)
# straight wall runs (x extents at the wall centre lines y = -42.9 / -46.3)
POSTER_W_NWALL_X = (-21.2, -8.8)
POSTER_W_SWALL_X = (-22.9, -6.9)
POSTER_E_NWALL_X = (8.85, 21.85)
POSTER_E_SWALL_X = (6.85, 21.85)
# angular cuts (deg) where the postern walls meet the hub / cloister circles
POSTER_HUB_W_DEG = (213.2, 232.9)
POSTER_HUB_E_DEG = (307.1, 326.8)
POSTER_CLO_DEG = (311.0, 328.8)

# Scribe's Loft: an open-air skybridge from the gallery's south tip to a
# cantilevered balcony over the north rim of the hub (vantage point).
LOFT_Z = GAL_Z
LOFT_BR_X0, LOFT_BR_X1 = -2.35, 0.0      # bridge deck x span (gallery side)
LOFT_BR_Y_S = -22.1                      # south end, overlapping gallery floor
LOFT_BR_Y_N = -27.2                      # north end, meets the balcony
LOFT_BAL_X0, LOFT_BAL_X1 = -3.6, 3.6
LOFT_BAL_Y_S = -27.2                     # bridge side of the balcony
LOFT_BAL_Y_N = -30.2                     # far (hub-side) edge
LOFT_RAIL_H = 1.15
LOFT_RAIL_GAP_DEG = 260.2                # outer gallery rim rail opens here to the loft

# Margin Seal: thorn-and-veil gate across the grand-stair landing at the
# maze's north exit.  Opens when the Gallery Ghoul (MARKER_Enemy_Maze_ghoul) falls.
SEAL_Y = 32.6
SEAL_HALF = 3.45                         # spans the landing between the stair rails
SEAL_H = 3.8

# ---------------------------------------------------------------------------
# Hand-placed additions (Blender edit of 2026-12-27)
# ---------------------------------------------------------------------------
# Full-height wall closing the Atrium's east gateway, where the east loop
# corridor meets the atrium (Blender bbox; Godot z = -y).
EGW_X0, EGW_X1 = 17.934383, 18.895073
EGW_Y0, EGW_Y1 = -11.059024, -4.996888
EGW_Z0, EGW_Z1 = -0.440392, 20.938545
# Floor platform bridging the Scriptorium's north doorway (x 28.4..33.6) to the
# east loop corridor; its visual top sits at the usual floor offset (~ -0.027).
SCRN_X0, SCRN_X1 = 28.301373, 33.679585
SCRN_Y0, SCRN_Y1 = -28.621225, -26.621225
SCRN_Z0, SCRN_Z1 = -0.277954, -0.026888

# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------
def polar(center, r, deg):
    a = deg * D2R
    return (center[0] + math.cos(a) * r, center[1] + math.sin(a) * r)


def gate_span(center_deg, half_width, radius):
    """Angular span (deg) cut by a straight opening of half-width `half_width`
    in a circular wall of inner radius `radius`."""
    d = math.degrees(math.asin(max(-1.0, min(1.0, half_width / radius))))
    return (center_deg - d, center_deg + d)


class Kit:
    """Marker + light-name bookkeeping shared by all region builders."""

    def __init__(self, b):
        self.b = b
        self._lights = {}

    def marker(self, kind, name, pos):
        self.b.add_marker("MARKER_%s_%s" % (kind, name), pos)

    def start(self, pos):
        self.marker("Start", "Gate", pos)

    def end(self, pos):
        self.marker("End", "Crown", pos)

    def checkpoint(self, pos, name="Vigil"):
        self.marker("Checkpoint", name, pos)

    def enemy(self, name, kind, pos):
        self.marker("Enemy", "%s_%s" % (name, kind), pos)

    def light(self, kind, pos, tag=""):
        n = self._lights.get(kind, 0) + 1
        self._lights[kind] = n
        if tag:
            name = "MARKER_Light_%s_%s_%02d" % (kind, tag, n)
        else:
            name = "MARKER_Light_%s_%02d" % (kind, n)
        self.b.add_marker(name, pos)


# ---------------------------------------------------------------------------
# Collision-only builders
# ---------------------------------------------------------------------------
def col_add(b, col_name, verts, faces):
    b.collision.setdefault(col_name, Accum()).add(verts, faces)


def col_rect(b, col_name, x0, x1, y0, y1, z):
    """Flat upward-facing rectangle collider."""
    col_add(b, col_name, [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], [(0, 1, 2, 3)])


def col_box(b, col_name, center, size, rot_z=0.0):
    cx, cy, cz = center
    sx, sy, sz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    pts = [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, sy, -sz), (-sx, sy, -sz),
           (-sx, -sy, sz), (sx, -sy, sz), (sx, sy, sz), (-sx, sy, sz)]
    if rot_z:
        c, s = math.cos(rot_z), math.sin(rot_z)
        pts = [(p[0] * c - p[1] * s, p[0] * s + p[1] * c, p[2]) for p in pts]
    verts = [(p[0] + cx, p[1] + cy, p[2] + cz) for p in pts]
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    col_add(b, col_name, verts, faces)


def col_disc(b, col_name, center, r, z, seg=40, a0=0.0, a1=TAU):
    cx, cy = center
    full = abs((a1 - a0) - TAU) < 1e-5
    verts = [(cx, cy, z)]
    cnt = seg if full else seg + 1
    for i in range(cnt):
        a = a0 + (a1 - a0) * i / seg
        verts.append((cx + math.cos(a) * r, cy + math.sin(a) * r, z))
    faces = []
    for i in range(seg):
        i2 = (i + 1) % seg if full else i + 1
        faces.append((0, 1 + i, 1 + i2))
    col_add(b, col_name, verts, faces)


def _disc_clip_y_poly(cx, cy, r, y_min, seg):
    """Boundary of a circle clipped to the half-plane y >= y_min (CCW order)."""
    pts = [(cx + math.cos(TAU * i / seg) * r, cy + math.sin(TAU * i / seg) * r) for i in range(seg)]
    out = []
    for i in range(seg):
        p = pts[i]
        q = pts[(i + 1) % seg]
        p_in = p[1] >= y_min
        q_in = q[1] >= y_min
        if p_in:
            out.append(p)
        if p_in != q_in:
            t = (y_min - p[1]) / (q[1] - p[1])
            out.append((p[0] + (q[0] - p[0]) * t, y_min))
    return out


def col_disc_clip_y(b, col_name, center, r, z, y_min, seg=96):
    """Disc collider (fan of triangles) clipped to the half-plane y >= y_min.

    Used for the summit floor so the disc's southern cap cannot poke above the
    ramp top and form a lip across the entrance.
    """
    cx, cy = center
    out = _disc_clip_y_poly(cx, cy, r, y_min, seg)
    if len(out) < 3:
        return
    # Fan around a point guaranteed to lie inside the clipped polygon.
    cxp, cyp = cx, max(cy, y_min)
    verts = [(cxp, cyp, z)] + [(px, py, z) for (px, py) in out]
    n = len(out)
    faces = [(0, 1 + i, 1 + ((i + 1) % n)) for i in range(n)]
    col_add(b, col_name, verts, faces)


def visual_disc_clip_y(b, center, r, z, y_min, mat, group, seg=144):
    """Visible upward-facing disc clipped to y >= y_min (matches col_disc_clip_y
    so the floor visual cannot overhang the top of the grand stair ramp)."""
    cx, cy = center
    out = _disc_clip_y_poly(cx, cy, r, y_min, seg)
    if len(out) < 3:
        return
    cxp, cyp = cx, max(cy, y_min)
    verts = [(cxp, cyp, z)] + [(px, py, z) for (px, py) in out]
    n = len(out)
    faces = [(0, 1 + i, 1 + ((i + 1) % n)) for i in range(n)]
    b.emit(verts, faces, mat, group)


def col_annulus(b, col_name, center, r_in, r_out, z, a0=0.0, a1=TAU, seg=48):
    cx, cy = center
    full = abs((a1 - a0) - TAU) < 1e-5
    cnt = seg if full else seg + 1
    verts = []
    for i in range(cnt):
        a = a0 + (a1 - a0) * i / seg
        c, s = math.cos(a), math.sin(a)
        verts.append((cx + c * r_in, cy + s * r_in, z))
        verts.append((cx + c * r_out, cy + s * r_out, z))
    faces = []
    for i in range(seg):
        i2 = (i + 1) % seg if full else i + 1
        faces.append((i * 2, i * 2 + 1, i2 * 2 + 1, i2 * 2))
    col_add(b, col_name, verts, faces)


def ramp_collider(b, col_name, x0, x1, y0, z0, y1, z1, thickness=0.5):
    """Closed sloped box collider (axis-aligned in X, sloping in +Y)."""
    cx = (x0 + x1) * 0.5
    b.oriented_slab((cx, y0, z0), (cx, y1, z1), x1 - x0, thickness, "StoneAsh", "COL_ONLY",
                    col_name=col_name, x_axis=(1.0, 0.0, 0.0), col_only=True)


def col_tube(b, col_name, p0, p1, radius, seg=8):
    """Simple prismatic collider between two points (used for spokes / posts)."""
    p0 = Vector(p0)
    p1 = Vector(p1)
    axis = p1 - p0
    length = axis.length
    if length < 1e-6:
        return
    w = axis / length
    if abs(w.z) < 0.95:
        u = w.cross(Vector((0, 0, 1))).normalized()
    else:
        u = w.cross(Vector((1, 0, 0))).normalized()
    v = w.cross(u).normalized()
    verts = []
    for p in (p0, p1):
        for i in range(seg):
            a = TAU * i / seg
            verts.append(p + (u * math.cos(a) + v * math.sin(a)) * radius)
    faces = []
    for i in range(seg):
        j = (i + 1) % seg
        faces.append((i, j, seg + j, seg + i))
    faces.append(tuple(reversed(range(seg))))
    faces.append(tuple(range(seg, 2 * seg)))
    col_add(b, col_name, verts, faces)


# ---------------------------------------------------------------------------
# Visual + collision builders
# ---------------------------------------------------------------------------
def wall_run(b, axis, fixed, a0, a1, gaps, z0, z1, thick, mat, group, col_name=None,
             trim=True, base_mat="StoneAsh", cap_mat="InkBlack", base_h=0.55, cap_h=0.26,
             plinth=0.12, cap_out=0.10):
    """Straight axis-aligned wall with openings.

    axis='x': wall runs along X at y=fixed from a0..a1 in X.
    axis='y': wall runs along Y at x=fixed from a0..a1 in Y.
    gaps: list of (g0, g1) intervals left open.
    """
    cuts = []
    cur = min(a0, a1)
    hi = max(a0, a1)
    for g0, g1 in sorted(gaps):
        if g0 > cur:
            cuts.append((cur, min(g0, hi)))
        cur = max(cur, g1)
    if cur < hi:
        cuts.append((cur, hi))
    H = z1 - z0
    zc = (z0 + z1) * 0.5
    for s0, s1 in cuts:
        if s1 - s0 < 0.04:
            continue
        mid = (s0 + s1) * 0.5
        L = s1 - s0
        if axis == 'x':
            center = (mid, fixed, zc)
            size = (L, thick, H)
        else:
            center = (fixed, mid, zc)
            size = (thick, L, H)
        b.box(center, size, mat, group, col=bool(col_name), col_name=col_name)
        if trim:
            # plinth at the foot
            if axis == 'x':
                b.box((mid, fixed, z0 + base_h * 0.5), (L, thick + plinth * 2.0, base_h), base_mat, group)
                b.box((mid, fixed, z1 + cap_h * 0.5 - 0.02), (L, thick + cap_out * 2.0, cap_h), cap_mat, group)
            else:
                b.box((fixed, mid, z0 + base_h * 0.5), (thick + plinth * 2.0, L, base_h), base_mat, group)
                b.box((fixed, mid, z1 + cap_h * 0.5 - 0.02), (thick + cap_out * 2.0, L, cap_h), cap_mat, group)


def arc_wall(b, center, radius, a0_deg, a1_deg, z0, z1, thick, mat, group, col_name=None,
             trim=True, base_mat="StoneAsh", cap_mat="InkBlack", seg_per_deg=0.25,
             base_h=0.55, cap_h=0.26):
    """Curved circular wall (inner face at `radius`), angles in degrees."""
    a0 = a0_deg * D2R
    a1 = a1_deg * D2R
    b.arc_wall(center, radius, a0, a1, z0, z1, thick, mat, group,
               col=bool(col_name), col_name=col_name, seg_per_deg=seg_per_deg, bottom=False, top=True)
    if trim:
        b.arc_wall(center, radius - 0.14, a0, a1, z0, z0 + base_h, thick + 0.28, base_mat, group,
                   seg_per_deg=seg_per_deg, bottom=False, top=True)
        b.arc_wall(center, radius - 0.12, a0, a1, z1 - 0.02, z1 + cap_h, thick + 0.24, cap_mat, group,
                   seg_per_deg=seg_per_deg, bottom=False, top=True)


def floor_rect(b, x0, x1, y0, y1, z_vis, mat, group, col_name=None, z_col=None, skirt=0.0,
               skirt_mat="StoneDark"):
    """Flat visual top quad; optional collider at z_col and a dark skirt beneath."""
    b.quad((x0, y0, z_vis), (x1, y0, z_vis), (x1, y1, z_vis), (x0, y1, z_vis), mat, group)
    if col_name:
        col_rect(b, col_name, x0, x1, y0, y1, z_col if z_col is not None else z_vis)
    if skirt > 0.01:
        zc = z_vis - skirt * 0.5
        b.box(((x0 + x1) * 0.5, y0 + 0.15, zc), (x1 - x0, 0.3, skirt), skirt_mat, group)
        b.box(((x0 + x1) * 0.5, y1 - 0.15, zc), (x1 - x0, 0.3, skirt), skirt_mat, group)
        b.box((x0 + 0.15, (y0 + y1) * 0.5, zc), (0.3, y1 - y0, skirt), skirt_mat, group)
        b.box((x1 - 0.15, (y0 + y1) * 0.5, zc), (0.3, y1 - y0, skirt), skirt_mat, group)


def floor_annulus(b, center, r_in, r_out, z_vis, mat, group, col_name=None, z_col=None,
                  a0_deg=0.0, a1_deg=360.0, seg=64, col_seg=48):
    """Flat visual annulus sector (normal up); optional collider."""
    a0 = a0_deg * D2R
    a1 = a1_deg * D2R
    full = abs((a1 - a0) - TAU) < 1e-4
    b.annulus((center[0], center[1], z_vis), r_in, r_out, mat, group, normal=(0, 0, 1),
              a0=a0, a1=a1, seg=seg if full else max(2, int(seg * abs(a1 - a0) / TAU) + 1))
    if col_name:
        col_annulus(b, col_name, center, r_in, r_out, z_col if z_col is not None else z_vis,
                    a0=a0, a1=a1, seg=col_seg if full else max(4, int(col_seg * abs(a1 - a0) / TAU) + 1))


def sector_floor(b, center, r_in, r_out, z, a0_deg, a1_deg, mat, group, col_name=None, seg=None):
    """Solid sector slab (top at z, 0.5 thick) visual + collider."""
    span = abs(a1_deg - a0_deg)
    n = seg if seg is not None else max(2, int(span / 4.0) + 1)
    b.sector_solid((center[0], center[1], 0.0), r_in, r_out, z, 0.55, mat, group,
                   a0=a0_deg * D2R, a1=a1_deg * D2R, seg=n, col=False)
    if col_name:
        col_annulus(b, col_name, center, r_in, r_out, z, a0=a0_deg * D2R, a1=a1_deg * D2R, seg=max(4, n))


def col_arc_wall(b, col_name, center, radius, thick, a0_deg, a1_deg, z0, z1, seg_per_deg=0.5):
    """Collision-only curved wall from radius..radius+thick."""
    a0 = a0_deg * D2R
    a1 = a1_deg * D2R
    span = abs(a1 - a0)
    n = max(2, int(math.ceil(span / D2R * seg_per_deg)))
    cx, cy = center
    verts = []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        c, s = math.cos(a), math.sin(a)
        ri, ro = radius, radius + thick
        verts.append((cx + c * ri, cy + s * ri, z0))
        verts.append((cx + c * ri, cy + s * ri, z1))
        verts.append((cx + c * ro, cy + s * ro, z1))
        verts.append((cx + c * ro, cy + s * ro, z0))
    faces = []
    for i in range(n):
        a = i * 4
        bb = (i + 1) * 4
        faces.append((a, bb, bb + 1, a + 1))
        faces.append((a + 2, bb + 2, bb + 3, a + 3))
        faces.append((a + 1, bb + 1, bb + 2, a + 2))
        faces.append((a + 3, bb + 3, bb, a))
    a = 0
    bb = n * 4
    faces.append((a, a + 1, a + 2, a + 3))
    faces.append((bb, bb + 3, bb + 2, bb + 1))
    col_add(b, col_name, verts, faces)


def rail_arc(b, center, radius, a0_deg, a1_deg, z0, z1, group="ENV_Rails", mat="InkBlack",
             col_name=None, thickness=0.24, col_height=1.2, top_rail=True, band_lo=0.34,
             band_hi=0.98, spike_every=0.0, spike_len=0.34, spike_side=1, spokes=False,
             spoke_r0=0.0, spoke_r1=0.0, spoke_at=None, curb=True, seg_per_deg=0.9):
    """Railing along a circular edge whose base height runs z0 @ a0 -> z1 @ a1.

    Visual: black band + top tube + optional thorns + pale curb.
    Collision: solid arc wall (radius +- thickness/2) from base - 0.6 to base + col_height.
    """
    cx, cy = center
    a0 = a0_deg * D2R
    a1 = a1_deg * D2R
    span = abs(a1 - a0)
    seg = max(2, int(math.ceil(span / D2R * seg_per_deg)))

    def base_z(t):
        return z0 + (z1 - z0) * t

    ri = radius - thickness * 0.5
    ro = radius + thickness * 0.5
    if abs(a1 - a0) > 1e-4:
        # ---- visual band ----
        verts = []
        for i in range(seg + 1):
            t = i / seg
            a = a0 + (a1 - a0) * t
            c, s = math.cos(a), math.sin(a)
            zb = base_z(t)
            verts.append((cx + c * ri, cy + s * ri, zb + band_lo))
            verts.append((cx + c * ri, cy + s * ri, zb + band_hi))
            verts.append((cx + c * ro, cy + s * ro, zb + band_lo))
            verts.append((cx + c * ro, cy + s * ro, zb + band_hi))
        faces = []
        for i in range(seg):
            a = i * 4
            bb = (i + 1) * 4
            faces.append((a, bb, bb + 1, a + 1))
            faces.append((a + 2, a + 3, bb + 3, bb + 2))
            faces.append((a + 1, bb + 1, bb + 3, a + 3))
            faces.append((a, a + 2, bb + 2, bb))
        faces.append((0, 1, 3, 2))
        faces.append((seg * 4, seg * 4 + 2, seg * 4 + 3, seg * 4 + 1))
        b.emit(verts, faces, mat, group)
        if curb:
            zlo, zhi = -0.04, band_lo * 0.62
            cverts = []
            for i in range(seg + 1):
                t = i / seg
                a = a0 + (a1 - a0) * t
                c, s = math.cos(a), math.sin(a)
                zb = base_z(t)
                cverts.append((cx + c * ri, cy + s * ri, zb + zlo))
                cverts.append((cx + c * ri, cy + s * ri, zb + zhi))
                cverts.append((cx + c * ro, cy + s * ro, zb + zlo))
                cverts.append((cx + c * ro, cy + s * ro, zb + zhi))
            cfaces = []
            for i in range(seg):
                a = i * 4
                bb = (i + 1) * 4
                cfaces.append((a, a + 1, bb + 1, bb))
                cfaces.append((a + 2, bb + 2, bb + 3, a + 3))
                cfaces.append((a + 1, bb + 1, bb + 3, a + 3))
                cfaces.append((a, a + 2, bb + 2, bb))
            cfaces.append((0, 3, 1, 2))
            cfaces.append((seg * 4, seg * 4 + 1, seg * 4 + 3, seg * 4 + 2))
            b.emit(cverts, cfaces, "StonePale", group)
        if top_rail:
            pts = []
            for i in range(seg + 1):
                t = i / seg
                a = a0 + (a1 - a0) * t
                pts.append((cx + math.cos(a) * radius, cy + math.sin(a) * radius, base_z(t) + band_hi))
            b.polyline_tube(pts, 0.065, mat, group, seg=6)
        # newel posts at both ends
        for e in (0.0, 1.0):
            a = a0 + (a1 - a0) * e
            px, py = cx + math.cos(a) * radius, cy + math.sin(a) * radius
            pz = base_z(e)
            b.cylinder_between((px, py, pz - 0.05), (px, py, pz + band_hi + 0.42), 0.11, 0.09, mat, group, seg=6)
            b.sphere((px, py, pz + band_hi + 0.5), 0.15, "PaleGold", group, u=7, v=5)
            b.cone_between((px, py, pz + band_hi + 0.58), (px, py, pz + band_hi + 1.02), 0.09, mat, group, seg=5)
        if spike_every > 0.01:
            nsp = max(1, int(abs(a1 - a0) / D2R / spike_every))
            for k in range(nsp):
                t = (k + 0.5) / nsp
                a = a0 + (a1 - a0) * t
                c, s = math.cos(a), math.sin(a)
                zt = base_z(t) + band_hi - 0.10
                ln = spike_len * (0.8 + 0.3 * abs(math.sin(k * 2.1 + 0.6)))
                base = Vector((cx + c * (radius + spike_side * thickness * 0.3), cy + s * (radius + spike_side * thickness * 0.3), zt))
                tip = Vector((cx + c * (radius + spike_side * (thickness * 0.3 + ln)), cy + s * (radius + spike_side * (thickness * 0.3 + ln)), zt + 0.14))
                b.cone_between(base, tip, 0.085, mat, group, seg=3)
    if col_name:
        cseg = max(2, seg // 1)
        ch = col_height
        verts = []
        for i in range(cseg + 1):
            t = i / cseg
            a = a0 + (a1 - a0) * t
            c, s = math.cos(a), math.sin(a)
            zb = base_z(t)
            verts.append((cx + c * ri, cy + s * ri, zb - 0.6))
            verts.append((cx + c * ri, cy + s * ri, zb + ch))
            verts.append((cx + c * ro, cy + s * ro, zb + ch))
            verts.append((cx + c * ro, cy + s * ro, zb - 0.6))
        faces = []
        for i in range(cseg):
            a = i * 4
            bb = (i + 1) * 4
            faces.append((a, bb, bb + 1, a + 1))
            faces.append((a + 2, bb + 2, bb + 3, a + 3))
            faces.append((a + 1, bb + 1, bb + 2, a + 2))
            faces.append((a + 3, bb + 3, bb, a))
        faces.append((0, 1, 2, 3))
        faces.append((cseg * 4, cseg * 4 + 3, cseg * 4 + 2, cseg * 4 + 1))
        col_add(b, col_name, verts, faces)
    if spokes and spoke_at is not None:
        # radial (spoke) rail closing an angular end of a gallery at angle `spoke_at`
        a = spoke_at * D2R
        c, s = math.cos(a), math.sin(a)
        p0 = (cx + c * spoke_r0, cy + s * spoke_r0, z0)
        p1 = (cx + c * spoke_r1, cy + s * spoke_r1, z0)
        _rail_spoke(b, p0, p1, group, mat, col_name, col_height=col_height, band_lo=band_lo, band_hi=band_hi)


def _rail_spoke(b, p0, p1, group, mat, col_name, col_height=1.2, band_lo=0.34, band_hi=0.98,
                thickness=0.24):
    """Straight horizontal rail between two points at the same base height."""
    p0 = Vector(p0)
    p1 = Vector(p1)
    d = p1 - p0
    L = d.length
    if L < 1e-4:
        return
    L2 = Vector((d.x, d.y, 0.0)).normalized()
    side = Vector((-L2.y, L2.x, 0.0)) * (thickness * 0.5)

    def quad_prism(zlo_fn, zhi_fn, mt):
        verts = []
        for p in (p0, p1):
            for zlo, zhi in ((zlo_fn(p), zhi_fn(p)),):
                verts.append(p - side + Vector((0, 0, zlo)))
                verts.append(p - side + Vector((0, 0, zhi)))
                verts.append(p + side + Vector((0, 0, zlo)))
                verts.append(p + side + Vector((0, 0, zhi)))
        faces = [(0, 4, 5, 1), (2, 3, 7, 6), (1, 5, 7, 3), (0, 2, 6, 4), (0, 1, 3, 2), (4, 6, 7, 5)]
        b.emit(verts, faces, mt, group)

    quad_prism(lambda p: p.z + band_lo, lambda p: p.z + band_hi, mat)
    quad_prism(lambda p: p.z - 0.04, lambda p: p.z + band_lo * 0.62, "StonePale")
    b.polyline_tube([p0 + Vector((0, 0, band_hi)), p1 + Vector((0, 0, band_hi))], 0.065, mat, group, seg=6)
    for p in (p0, p1):
        b.cylinder_between((p.x, p.y, p.z - 0.05), (p.x, p.y, p.z + band_hi + 0.42), 0.11, 0.09, mat, group, seg=6)
        b.sphere((p.x, p.y, p.z + band_hi + 0.5), 0.15, "PaleGold", group, u=7, v=5)
    if col_name:
        verts = []
        for p in (p0, p1):
            verts.append(tuple(p - side + Vector((0, 0, -0.6))))
            verts.append(tuple(p - side + Vector((0, 0, col_height))))
            verts.append(tuple(p + side + Vector((0, 0, col_height))))
            verts.append(tuple(p + side + Vector((0, 0, -0.6))))
        faces = [(0, 4, 5, 1), (2, 3, 7, 6), (1, 5, 7, 3), (0, 2, 6, 4), (0, 1, 3, 2), (4, 6, 7, 5)]
        col_add(b, col_name, verts, faces)


def rail_spoke(b, p0, p1, group="ENV_Rails", mat="InkBlack", col_name=None, col_height=1.2,
               band_lo=0.34, band_hi=0.98, thickness=0.24):
    _rail_spoke(b, p0, p1, group, mat, col_name, col_height=col_height, band_lo=band_lo,
                band_hi=band_hi, thickness=thickness)


def rail_slope(b, x, y0, z0, y1, z1, group="ENV_Rails", mat="InkBlack", col_name=None,
               col_height=1.2, band_lo=0.34, band_hi=0.98, thickness=0.26, spike_side=1,
               spike_every=1.8, spike_len=0.3, newel_step=5.0):
    """Straight railing sloping along +Y at lateral position x."""
    # visual band (perpendicular offset from the slope line)
    b.rail_slab(x, y0 + 0.0, z0, y1, z1, thickness, band_lo - 0.0, band_hi, mat, group)
    b.rail_slab(x, y0, z0, y1, z1, thickness + 0.06, -0.04, band_lo * 0.62, "StonePale", group)
    P0 = Vector((x, y0 + 0.15, z0))
    P1 = Vector((x, y1 - 0.15, z1))
    t = P1 - P0
    L = t.length
    t.normalize()
    n = Vector((0.0, -t.z, t.y))          # up-ish normal of the slope
    b.polyline_tube([P0 + n * (band_hi + 0.02), P1 + n * (band_hi + 0.02)], 0.07, mat, group, seg=6)
    # newel posts planted on the slope
    count = max(2, int(L / newel_step) + 1)
    for k in range(count):
        f = k / (count - 1)
        p = P0.lerp(P1, f) - Vector((0, 0, t.z * 0.0))
        # vertical post from the slope surface up above the band
        px, py, pz = P0.x, p.y, p.z
        top = pz + band_hi + 0.72
        b.cylinder_between((px, py, pz - 0.05), (px, py, pz + band_hi + 0.38), 0.12, 0.09, mat, group, seg=6)
        b.sphere((px, py, pz + band_hi + 0.47), 0.16, "PaleGold", group, u=7, v=5)
        b.cone_between((px, py, pz + band_hi + 0.56), (px, py, top + 0.42), 0.10, mat, group, seg=5)
    if spike_every > 0.01:
        nsp = max(1, int(L / spike_every))
        for k in range(nsp):
            f = (k + 0.5) / nsp
            p = P0.lerp(P1, f) + n * (band_hi - 0.12)
            # thorns project sideways, away from the walkway (spike_side = +1 -> +X for left rail)
            ln = spike_len * (0.8 + 0.3 * abs(math.sin(k * 1.7 + 0.4)))
            base = Vector((x, p.y, p.z))
            tip = Vector((x + spike_side * ln, p.y - t.z * ln * 0.25, p.z + t.y * ln * 0.25 + 0.10))
            b.cone_between(base, tip, 0.085, mat, group, seg=3)
    if col_name:
        b.rail_slab(x, y0, z0, y1, z1, thickness, -0.6, col_height, mat, "COL_ONLY",
                    col_only=True, col_name=col_name) if False else None
        # collision-only slab (direct)
        P0c = Vector((x, y0, z0))
        P1c = Vector((x, y1, z1))
        tc = P1c - P0c
        Lc = tc.length
        tc.normalize()
        nc = Vector((0.0, -tc.z, tc.y))
        bx = Vector((thickness * 0.5, 0, 0))
        mid = (P0c + P1c) * 0.5
        c = [
            mid - tc * (Lc * 0.5) + nc * (-0.6) - bx, mid + tc * (Lc * 0.5) + nc * (-0.6) - bx,
            mid + tc * (Lc * 0.5) + nc * (-0.6) + bx, mid - tc * (Lc * 0.5) + nc * (-0.6) + bx,
            mid - tc * (Lc * 0.5) + nc * col_height - bx, mid + tc * (Lc * 0.5) + nc * col_height - bx,
            mid + tc * (Lc * 0.5) + nc * col_height + bx, mid - tc * (Lc * 0.5) + nc * col_height + bx,
        ]
        faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        col_add(b, col_name, c, faces)


def light_brazier(kit, b, pos, scale=1.0, tag=""):
    """Ornamental brazier + matching light marker; returns flame position."""
    import ornaments as orn
    top = orn.brazier(b, pos, scale=scale)
    kit.light("Ember", top, tag)
    return top


def light_lantern(kit, b, pos, tag="", arm=0.0, arm_dir=(1, 0), scale=1.0, height=2.9):
    import ornaments as orn
    p = orn.lantern_post(b, pos, height=height, arm=arm, scale=scale, arm_dir=arm_dir)
    kit.light("Lantern", (p[0], p[1], p[2]), tag)
    return p
