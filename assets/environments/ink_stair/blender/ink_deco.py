"""Higher-level decoration helpers shared by the region builders."""
import math
from mathutils import Vector
from builder import TAU, PI, D2R
import ornaments as orn
from ink_layout import polar, gate_span, col_tube, col_box, col_add


def wall_rose(b, center, radius, ang_deg, z, R, group="ENV_RoseWheels", **kw):
    """Rose medallion on a circular wall's inner face, looking toward the axis."""
    a = ang_deg * D2R
    c, s = math.cos(a), math.sin(a)
    pos = (center[0] + c * (radius - 0.04), center[1] + s * (radius - 0.04), z)
    normal = (-c, -s, 0.0)
    u = (-s, c, 0.0)
    v = (0.0, 0.0, 1.0)
    orn.rose_window(b, pos, u, v, normal, R, group=group, **kw)


def rose_xy(b, pos, facing, R, group="ENV_RoseWheels", **kw):
    """Rose medallion on a straight wall. `facing` is the inward normal
    direction: 'N' = +Y, 'S' = -Y, 'E' = +X, 'W' = -X."""
    table = {
        "N": ((1, 0, 0), (0, 0, 1), (0, 1, 0)),
        "S": ((-1, 0, 0), (0, 0, 1), (0, -1, 0)),
        "E": ((0, 1, 0), (0, 0, 1), (1, 0, 0)),
        "W": ((0, -1, 0), (0, 0, 1), (-1, 0, 0)),
    }
    u, v, n = table[facing]
    orn.rose_window(b, pos, u, v, n, R, group=group, **kw)


def wall_vine_on_arc(b, center, radius, ang_deg, z, length, height, flip=1, group="ENV_Filigree",
                     mat="InkBlack", waves=1.5, curls=2, curl_r=0.5, tube=0.04, facing_in=True):
    """Ink vine running tangentially along a circular wall face."""
    a = ang_deg * D2R
    c, s = math.cos(a), math.sin(a)
    # pull the straight tangent vine inward so both ends stay clear of the wall
    off = (length * length) / (2.0 * radius) + 0.16
    origin = (center[0] + c * (radius - off), center[1] + s * (radius - off), z)
    u = (-s, c, 0.0) if facing_in else (s, -c, 0.0)
    v = (0.0, 0.0, 1.0)
    normal = (-c, -s, 0.0) if facing_in else (c, s, 0.0)
    orn.wall_vine(b, origin, u, v, normal, length, height, mat=mat, group=group, flip=flip,
                  waves=waves, curls=curls, curl_r=curl_r, tube=tube)


def wall_vine_on_line(b, origin, u, z_up, normal, length, height, flip=1, group="ENV_Filigree",
                      mat="InkBlack", waves=1.5, curls=2, curl_r=0.5, tube=0.04):
    orn.wall_vine(b, origin, u, z_up, normal, length, height, mat=mat, group=group, flip=flip,
                  waves=waves, curls=curls, curl_r=curl_r, tube=tube)


def arc_pilaster(b, center, radius, ang_deg, z0, z1, w=0.55, depth=0.28, mat="StonePale",
                 group="ENV_Pilasters", gold="PaleGold", cap=True, base=True,
                 tex_ok=True):
    """Flat pilaster strip on the inner face of a circular wall."""
    a = ang_deg * D2R
    H = z1 - z0
    r_c = radius - depth * 0.5 + 0.02
    px, py = center[0] + math.cos(a) * r_c, center[1] + math.sin(a) * r_c
    b.box((px, py, (z0 + z1) * 0.5), (depth, w, H), mat, group, rot_z=a)
    if base:
        b.box((center[0] + math.cos(a) * (r_c + 0.03), center[1] + math.sin(a) * (r_c + 0.03), z0 + 0.35),
              (depth + 0.12, w + 0.22, 0.7), "StoneAsh", group, rot_z=a)
    if cap:
        b.box((center[0] + math.cos(a) * (r_c + 0.03), center[1] + math.sin(a) * (r_c + 0.03), z1 - 0.3),
              (depth + 0.14, w + 0.24, 0.36), "InkBlack", group, rot_z=a)
        b.box((center[0] + math.cos(a) * (r_c + 0.04), center[1] + math.sin(a) * (r_c + 0.04), z1 - 0.52),
              (depth + 0.08, w + 0.12, 0.09), gold, group, rot_z=a)


def arc_gate_arch(b, center, radius, a_lo_deg, a_hi_deg, z_spring, rise, group="ENV_Arches",
                  mat="InkBlack", thick=0.17, second=True, z_jamb0=0.0, jamb=True, jamb_mat="StonePale"):
    """Pointed arch spanning a circular gate opening, with jamb pilasters."""
    p0 = Vector((polar(center, radius - 0.12, a_lo_deg)[0], polar(center, radius - 0.12, a_lo_deg)[1], z_spring))
    p1 = Vector((polar(center, radius - 0.12, a_hi_deg)[0], polar(center, radius - 0.12, a_hi_deg)[1], z_spring))
    orn.arch_rib(b, p0, p1, rise, mat=mat, group=group, thick=thick, second=second)
    if jamb:
        for ad in (a_lo_deg, a_hi_deg):
            arc_pilaster(b, center, radius - 0.12, ad, z_jamb0, z_spring, w=0.62, depth=0.42,
                         mat=jamb_mat, group="ENV_Arches", cap=True, base=False)


def gate_arch_line(b, p0, p1, z_spring, rise, group="ENV_Arches", mat="InkBlack", thick=0.17,
                   second=True, jamb=True, jamb_mat="StonePale", jamb_w=0.55, jamb_d=0.4,
                   jamb_z0=0.0):
    """Pointed arch between two straight-line jamb points (x, y) at z_spring."""
    a = Vector((p0[0], p0[1], z_spring))
    c = Vector((p1[0], p1[1], z_spring))
    orn.arch_rib(b, a, c, rise, mat=mat, group=group, thick=thick, second=second)
    if jamb:
        d = c - a
        yaw = math.atan2(d.y, d.x)
        for p in (a, c):
            out = Vector((math.cos(yaw), math.sin(yaw), 0.0)) * 0.0
            H = z_spring - jamb_z0
            b.box((p.x, p.y, (jamb_z0 + z_spring) * 0.5), (jamb_d, jamb_w, H), jamb_mat, group, rot_z=yaw)
            b.box((p.x, p.y, z_spring - 0.22), (jamb_d + 0.14, jamb_w + 0.2, 0.34), "InkBlack", group, rot_z=yaw)
            b.box((p.x, p.y, jamb_z0 + 0.35), (jamb_d + 0.12, jamb_w + 0.2, 0.7), "StoneAsh", group, rot_z=yaw)


def prop_collider(b, col_name, pos, r, h, seg=8):
    col_tube(b, col_name, (pos[0], pos[1], pos[2]), (pos[0], pos[1], pos[2] + h), r, seg=seg)


def brazier_with_col(kit, b, pos, scale=1.0, tag="", col_name="COL_Props"):
    top = orn.brazier(b, pos, scale=scale)
    kit.light("Ember", top, tag)
    prop_collider(b, col_name, pos, 0.34 * scale, 1.05 * scale, seg=6)
    return top


def lantern_with_col(kit, b, pos, tag="", arm=0.0, arm_dir=(1, 0), scale=1.0, height=2.9,
                     col_name="COL_Props"):
    p = orn.lantern_post(b, pos, height=height, arm=arm, scale=scale, arm_dir=arm_dir)
    kit.light("Lantern", (p[0], p[1], p[2]), tag)
    prop_collider(b, col_name, pos, 0.2 * scale, height * scale * 0.9, seg=6)
    return p
