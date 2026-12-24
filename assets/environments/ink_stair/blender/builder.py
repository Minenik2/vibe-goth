"""Procedural Blender geometry helpers for The Black Spiral.

Everything is accumulated into a handful of meshes grouped by material and
region, then written into the .blend / .glb.  Coordinates are Blender's:
+Z up, +Y north (Godot -Z), +X east.

Name conventions the Godot level script relies on:
  ENV_* / SPIN_*   visible geometry
  COL_*            collision geometry (hidden at runtime, becomes trimesh bodies)
  MARKER_*         empties with gameplay metadata (exported as glTF extras)
"""
import math
import bpy
from mathutils import Vector, Matrix, Euler

TAU = math.tau
PI = math.pi
D2R = math.pi / 180.0


def V(x, y, z):
    return Vector((x, y, z))


def rot_z(p, ang):
    c, s = math.cos(ang), math.sin(ang)
    return Vector((p.x * c - p.y * s, p.x * s + p.y * c, p.z))


# ---------------------------------------------------------------------------
# Mesh accumulator
# ---------------------------------------------------------------------------
class Accum:
    def __init__(self):
        self.verts = []
        self.faces = []
        self.mats = []          # material name per face (for mixed objects)

    def add(self, verts, faces, mat=None):
        off = len(self.verts)
        self.verts.extend((float(v[0]), float(v[1]), float(v[2])) for v in verts)
        for f in faces:
            self.faces.append(tuple(i + off for i in f))
            self.mats.append(mat)


class Builder:
    def __init__(self, materials):
        self.materials = materials
        self.visual = {}        # (group, mat) -> Accum
        self.special = {}       # raw group name -> Accum (local coords)
        self.collision = {}     # collider object name -> Accum
        self.markers = []
        self.spinners = {}      # name -> (pivot, radius, speed)
        self._col_counter = {}

    # -- emission ----------------------------------------------------------
    def emit(self, verts, faces, mat, group, col=None, col_name=None, force_col_name=None):
        if group.startswith("SPIN:"):
            spin_name = group.split(":", 1)[1]
            acc = self.special.setdefault(("SPIN_" + spin_name, mat), Accum())
        else:
            acc = self.visual.setdefault((group, mat), Accum())
        acc.add(verts, faces, mat)
        if col or col_name:
            cn = force_col_name or col_name
            if cn is None:
                cn = "COL_" + group
            car = self.collision.setdefault(cn, Accum())
            car.add(verts, faces)

    def add_marker(self, name, pos, **extras):
        self.markers.append((name, Vector(pos), extras))

    def set_spinner(self, name, pivot, speed=0.08, radius=0.0):
        self.spinners[name] = (Vector(pivot), speed, radius)

    # -- basic solids ------------------------------------------------------
    def box(self, center, size, mat, group, rot_z=0.0, rot=None, col=False, col_name=None, force_col=None):
        cx, cy, cz = center
        sx, sy, sz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        pts = [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, sy, -sz), (-sx, sy, -sz),
               (-sx, -sy, sz), (sx, -sy, sz), (sx, sy, sz), (-sx, sy, sz)]
        if rot is not None:
            m = Euler(rot, 'XYZ').to_matrix()
            pts = [m @ Vector(p) for p in pts]
        elif rot_z:
            _c, _s = math.cos(rot_z), math.sin(rot_z)
            pts = [Vector((p[0] * _c - p[1] * _s, p[0] * _s + p[1] * _c, p[2])) for p in pts]
        verts = [(p[0] + cx, p[1] + cy, p[2] + cz) for p in pts]
        faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        self.emit(verts, faces, mat, group, col, col_name, force_col)

    def quad(self, a, b, c, d, mat, group, col=False, col_name=None, force_col=None):
        self.emit([a, b, c, d], [(0, 1, 2, 3)], mat, group, col, col_name, force_col)

    def tri(self, a, b, c, mat, group, col=False, col_name=None, force_col=None):
        self.emit([a, b, c], [(0, 1, 2)], mat, group, col, col_name, force_col)

    def poly(self, pts, mat, group, col=False, col_name=None):
        self.emit(pts, [tuple(range(len(pts)))], mat, group, col, col_name)

    def cylinder_between(self, p0, p1, r0, r1, mat, group, seg=10, caps=True, col=False, col_name=None):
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
        for i in range(seg):
            a = TAU * i / seg
            d = u * math.cos(a) + v * math.sin(a)
            verts.append(p0 + d * r0)
        for i in range(seg):
            a = TAU * i / seg
            d = u * math.cos(a) + v * math.sin(a)
            verts.append(p1 + d * r1)
        faces = []
        for i in range(seg):
            j = (i + 1) % seg
            faces.append((i, j, seg + j, seg + i))
        if caps:
            faces.append(tuple(reversed(range(seg))))
            faces.append(tuple(range(seg, 2 * seg)))
        self.emit(verts, faces, mat, group, col, col_name)

    def polyline_tube(self, points, radius, mat, group, seg=5, col=False, col_name=None, taper=1.0):
        pts = [Vector(p) for p in points]
        n = len(pts)
        for i in range(n - 1):
            r0 = radius * (1.0 + (taper - 1.0) * i / max(1, n - 1))
            r1 = radius * (1.0 + (taper - 1.0) * (i + 1) / max(1, n - 1))
            self.cylinder_between(pts[i], pts[i + 1], r0, r1, mat, group, seg=seg, caps=True, col=col, col_name=col_name)

    def cone_between(self, base, tip, radius, mat, group, seg=4, col=False, col_name=None):
        self.cylinder_between(base, tip, radius, 0.002, mat, group, seg=seg, caps=True, col=col, col_name=col_name)

    def sphere(self, center, radius, mat, group, u=12, v=6, scale=(1, 1, 1), col=False, col_name=None, rot=None):
        cx, cy, cz = center
        verts = []
        for j in range(v + 1):
            phi = PI * j / v
            z = math.cos(phi)
            rr = math.sin(phi)
            for i in range(u):
                a = TAU * i / u
                p = Vector((rr * math.cos(a) * scale[0], rr * math.sin(a) * scale[1], z * scale[2])) * radius
                if rot is not None:
                    p = Euler(rot, 'XYZ').to_matrix() @ p
                verts.append((p.x + cx, p.y + cy, p.z + cz))
        faces = []
        for j in range(v):
            for i in range(u):
                i2 = (i + 1) % u
                a = j * u + i
                b = j * u + i2
                c = (j + 1) * u + i2
                d = (j + 1) * u + i
                if j == 0:
                    faces.append((a, c, d))
                elif j == v - 1:
                    faces.append((a, b, d))
                else:
                    faces.append((a, b, c, d))
        self.emit(verts, faces, mat, group, col, col_name)

    def torus(self, center, major_r, minor_r, mat, group, normal=(0, 0, 1), arc0=0.0, arc1=TAU,
              seg_major=32, seg_minor=6, col=False, col_name=None):
        center = Vector(center)
        w = Vector(normal).normalized()
        if abs(w.z) < 0.95:
            u = w.cross(Vector((0, 0, 1))).normalized()
        else:
            u = w.cross(Vector((1, 0, 0))).normalized()
        v = w.cross(u).normalized()
        full = abs((arc1 - arc0) - TAU) < 1e-5
        n_major = seg_major
        verts = []
        for i in range(n_major + (0 if full else 1)):
            a = arc0 + (arc1 - arc0) * i / n_major
            radial = u * math.cos(a) + v * math.sin(a)
            for j in range(seg_minor):
                b = TAU * j / seg_minor
                verts.append(center + radial * (major_r + minor_r * math.cos(b)) + w * (minor_r * math.sin(b)))
        faces = []
        for i in range(n_major):
            i2 = (i + 1) % n_major if full else i + 1
            for j in range(seg_minor):
                j2 = (j + 1) % seg_minor
                faces.append((i * seg_minor + j, i2 * seg_minor + j, i2 * seg_minor + j2, i * seg_minor + j2))
        if not full:
            # close end caps with fans
            for e in (0, n_major):
                cidx = len(verts)
                a = arc0 + (arc1 - arc0) * e / n_major
                radial = u * math.cos(a) + v * math.sin(a)
                verts.append(center + radial * major_r)
                for j in range(seg_minor):
                    j2 = (j + 1) % seg_minor
                    if e == 0:
                        faces.append((cidx, e * seg_minor + j2, e * seg_minor + j))
                    else:
                        faces.append((cidx, e * seg_minor + j, e * seg_minor + j2))
        self.emit(verts, faces, mat, group, col, col_name)

    # -- planar builders ---------------------------------------------------
    def disc(self, center, radius, mat, group, normal=(0, 0, 1), seg=24, col=False, col_name=None):
        center = Vector(center)
        w = Vector(normal).normalized()
        if abs(w.z) < 0.95:
            u = w.cross(Vector((0, 0, 1))).normalized()
        else:
            u = w.cross(Vector((1, 0, 0))).normalized()
        v = w.cross(u).normalized()
        verts = [center + (u * math.cos(TAU * i / seg) + v * math.sin(TAU * i / seg)) * radius for i in range(seg)]
        faces = [tuple(range(seg))]
        self.emit(verts, faces, mat, group, col, col_name)

    def annulus(self, center, r_in, r_out, mat, group, normal=(0, 0, 1), a0=0.0, a1=TAU, seg=32, col=False, col_name=None):
        center = Vector(center)
        w = Vector(normal).normalized()
        if abs(w.z) < 0.95:
            u = w.cross(Vector((0, 0, 1))).normalized()
        else:
            u = w.cross(Vector((1, 0, 0))).normalized()
        v = w.cross(u).normalized()
        full = abs((a1 - a0) - TAU) < 1e-5
        n = seg
        verts = []
        for i in range(n if full else n + 1):
            a = a0 + (a1 - a0) * i / n
            d = u * math.cos(a) + v * math.sin(a)
            verts.append(center + d * r_in)
            verts.append(center + d * r_out)
        faces = []
        for i in range(n):
            i2 = (i + 1) % n if full else i + 1
            faces.append((i * 2, i2 * 2, i2 * 2 + 1, i * 2 + 1))
        self.emit(verts, faces, mat, group, col, col_name)

    def sector_solid(self, center, r_in, r_out, z_top, thickness, mat, group, a0=0.0, a1=TAU,
                     seg=32, col=False, col_name=None, bottom=True, top=True):
        """Extruded annular sector between angles a0..a1 (radians), top at z_top."""
        center = Vector(center)
        full = abs((a1 - a0) - TAU) < 1e-5
        n = seg
        z_bot = z_top - thickness
        count = n if full else n + 1
        verts = []
        # order per angular sample: inner top, outer top, inner bottom, outer bottom
        for i in range(count):
            a = a0 + (a1 - a0) * i / n
            cx, cy = math.cos(a), math.sin(a)
            verts.append((center.x + cx * r_in, center.y + cy * r_in, z_top))
            verts.append((center.x + cx * r_out, center.y + cy * r_out, z_top))
            verts.append((center.x + cx * r_in, center.y + cy * r_in, z_bot))
            verts.append((center.x + cx * r_out, center.y + cy * r_out, z_bot))
        faces = []
        for i in range(n):
            i2 = (i + 1) % n if full else i + 1
            a = i * 4
            b = i2 * 4
            if top:
                faces.append((a, a + 1, b + 1, b))                 # top
            if bottom:
                faces.append((a + 2, b + 2, b + 3, a + 3))         # bottom
            faces.append((a + 1, a + 3, b + 3, b + 1))             # outer
            faces.append((a, b, b + 2, a + 2))                     # inner
        if not full:
            a = 0
            b = n * 4
            faces.append((a, a + 2, a + 3, a + 1))
            faces.append((b, b + 1, b + 3, b + 2))
        self.emit(verts, faces, mat, group, col, col_name)

    def arc_wall(self, center, radius, a0, a1, z0, z1, thickness, mat, group, col=False, col_name=None,
                 seg_per_deg=0.25, bottom=True, top=True):
        """Curved wall with inner face at `radius`, outer at `radius + thickness`."""
        cx, cy = center[0], center[1]
        span = abs(a1 - a0)
        n = max(1, int(math.ceil(span / D2R * seg_per_deg)))
        verts = []
        for i in range(n + 1):
            a = a0 + (a1 - a0) * i / n
            c, s = math.cos(a), math.sin(a)
            ri = radius
            ro = radius + thickness
            verts.append((cx + c * ri, cy + s * ri, z0))
            verts.append((cx + c * ri, cy + s * ri, z1))
            verts.append((cx + c * ro, cy + s * ro, z1))
            verts.append((cx + c * ro, cy + s * ro, z0))
        faces = []
        for i in range(n):
            a = i * 4
            b = (i + 1) * 4
            faces.append((a, b, b + 1, a + 1))          # inner
            faces.append((a + 2, b + 2, b + 3, a + 3))  # outer
            if top:
                faces.append((a + 1, b + 1, b + 2, a + 2))
            if bottom:
                faces.append((a + 3, b + 3, b, a))
        a = 0
        b = n * 4
        faces.append((a, a + 1, a + 2, a + 3))
        faces.append((b, b + 3, b + 2, b + 1))
        self.emit(verts, faces, mat, group, col, col_name)

    def poly_prism(self, pts2d, z0, z1, mat, group, col=False, col_name=None, col_only=False, offset=(0, 0)):
        """Extrude a 2D polygon (x,y) between z0 and z1."""
        n = len(pts2d)
        ox, oy = offset
        verts = [(p[0] + ox, p[1] + oy, z0) for p in pts2d] + [(p[0] + ox, p[1] + oy, z1) for p in pts2d]
        faces = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
        for i in range(n):
            j = (i + 1) % n
            faces.append((i, j, n + j, n + i))
        if col_only:
            self.emit(verts, faces, mat, group, True, col_name)
        else:
            self.emit(verts, faces, mat, group, col, col_name)

    # -- oriented slabs / ramps -------------------------------------------
    def oriented_slab(self, a_top, b_top, width, thickness, mat, group, col=False, col_name=None,
                      x_axis=None, col_only=False, taper_end=1.0):
        """Slab whose top face runs from a_top to b_top (both centreline points of
        the top surface).  `x_axis` is the width direction."""
        a_top = Vector(a_top)
        b_top = Vector(b_top)
        axis = b_top - a_top
        L = axis.length
        if L < 1e-6:
            return
        zax = axis / L
        if x_axis is None:
            xax = zax.cross(Vector((0, 0, 1)))
            if xax.length < 1e-5:
                xax = Vector((1, 0, 0))
            xax.normalize()
        else:
            xax = Vector(x_axis).normalized()
        yax = zax.cross(xax).normalized()
        if yax.z < 0:
            yax = -yax
            xax = yax.cross(zax).normalized()
        mid = (a_top + b_top) * 0.5 - yax * (thickness * 0.5)
        hw0 = width * 0.5
        hw1 = width * 0.5 * taper_end
        hl = L * 0.5
        ht = thickness * 0.5
        verts = []
        for sx, hw in ((-1, hw0), (1, hw0), (-1, hw1), (1, hw1)):
            pass
        # 8 corners: bottom(-y) and top(+y) four corners each
        corners = [
            (-hw0, -ht, -hl), (hw0, -ht, -hl), (hw0, -ht, hl), (-hw0, -ht, hl),
            (-hw0, ht, -hl), (hw0, ht, -hl), (hw1, ht, hl), (-hw1, ht, hl),
        ]
        verts = [mid + xax * c[0] + yax * c[1] + zax * c[2] for c in corners]
        faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        if col_only:
            self.emit(verts, faces, mat, group, True, col_name)
        else:
            self.emit(verts, faces, mat, group, col, col_name)

    def rail_slab(self, x, y0, z0, y1, z1, thickness, h_lo, h_hi, mat, group,
                  col=False, col_name=None, col_only=False):
        """A box-like slab parallel to the ramp/line in the YZ plane at lateral x.
        Heights h_lo..h_hi are measured perpendicular (up) from the line."""
        P0 = Vector((x, y0, z0))
        P1 = Vector((x, y1, z1))
        t = P1 - P0
        L = t.length
        if L < 1e-6:
            return
        t.normalize()
        n = Vector((0, -t.z, t.y))  # up-ish normal
        bx = Vector((1, 0, 0)) * (thickness * 0.5)
        mid = (P0 + P1) * 0.5
        c = [
            mid - t * (L * 0.5) + n * h_lo - bx, mid + t * (L * 0.5) + n * h_lo - bx,
            mid + t * (L * 0.5) + n * h_lo + bx, mid - t * (L * 0.5) + n * h_lo + bx,
            mid - t * (L * 0.5) + n * h_hi - bx, mid + t * (L * 0.5) + n * h_hi - bx,
            mid + t * (L * 0.5) + n * h_hi + bx, mid - t * (L * 0.5) + n * h_hi + bx,
        ]
        faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        if col_only:
            self.emit(c, faces, mat, group, True, col_name)
        else:
            self.emit(c, faces, mat, group, col, col_name)

    def helix_ramp(self, center, r_in, r_out, a_start, a_end, z_start, z_end, thickness, mat, group,
                   seg=40, col=False, col_name=None, visual=True, col_solid=True, col_top_only=False):
        """Helical ramp, top surface z(a) linear from z_start@a_start to z_end@a_end."""
        cx, cy = center[0], center[1]

        def z_at(t):
            return z_start + (z_end - z_start) * t

        if visual:
            verts = []
            for i in range(seg + 1):
                t = i / seg
                a = a_start + (a_end - a_start) * t
                c, s = math.cos(a), math.sin(a)
                zt = z_at(t)
                zb = zt - thickness
                verts.append((cx + c * r_in, cy + s * r_in, zt))    # 0 inner top
                verts.append((cx + c * r_out, cy + s * r_out, zt))  # 1 outer top
                verts.append((cx + c * r_in, cy + s * r_in, zb))    # 2 inner bottom
                verts.append((cx + c * r_out, cy + s * r_out, zb))  # 3 outer bottom
            faces = []
            for i in range(seg):
                a = i * 4
                b = (i + 1) * 4
                faces.append((a, a + 1, b + 1, b))              # top
                faces.append((a + 2, b + 2, b + 3, a + 3))      # bottom
                faces.append((a + 1, a + 3, b + 3, b + 1))      # outer fascia
                faces.append((a, b, b + 2, a + 2))              # inner fascia
            faces.append((0, 1, 3, 2))
            faces.append((seg * 4, seg * 4 + 2, seg * 4 + 3, seg * 4 + 1))
            self.emit(verts, faces, mat, group, False, None)
        if col or col_name:
            cn = col_name or ("COL_" + group)
            cseg = max(8, seg // 2)
            verts = []
            for i in range(cseg + 1):
                t = i / cseg
                a = a_start + (a_end - a_start) * t
                c, s = math.cos(a), math.sin(a)
                zt = z_at(t)
                zb = zt - (0.45 if col_solid else 0.0)
                if col_top_only:
                    verts.append((cx + c * r_in, cy + s * r_in, zt))
                    verts.append((cx + c * r_out, cy + s * r_out, zt))
                else:
                    verts.append((cx + c * r_in, cy + s * r_in, zt))
                    verts.append((cx + c * r_out, cy + s * r_out, zt))
                    verts.append((cx + c * r_in, cy + s * r_in, zb))
                    verts.append((cx + c * r_out, cy + s * r_out, zb))
            faces = []
            for i in range(cseg):
                if col_top_only:
                    a = i * 2
                    b = (i + 1) * 2
                    faces.append((a, a + 1, b + 1, b))
                else:
                    a = i * 4
                    b = (i + 1) * 4
                    faces.append((a, a + 1, b + 1, b))
                    faces.append((a + 2, b + 2, b + 3, a + 3))
                    faces.append((a + 1, a + 3, b + 3, b + 1))
                    faces.append((a, b, b + 2, a + 2))
            if not col_top_only:
                faces.append((0, 1, 3, 2))
                faces.append((cseg * 4, cseg * 4 + 2, cseg * 4 + 3, cseg * 4 + 1))
            car = self.collision.setdefault(cn, Accum())
            car.add(verts, faces)

    def helix_rail(self, center, radius, a_start, a_end, z_start, z_end, thickness, height, h_lo,
                   mat, group, col_name, seg=48, col_height=None, visual=True, top_rail=True,
                   band_lo=0.42, band_hi=0.98, spike_every=2, spike_len=0.42, spike_side=-1):
        """Helical railing along angle a_start..a_end; base z follows z_start..z_end.
        Visual: a black band at z+band_lo..z+band_hi, a top tube, and inward thorns.
        Collision: solid arc wall from z to z+col_height."""
        cx, cy = center[0], center[1]

        def z_at(t):
            return z_start + (z_end - z_start) * t

        ri = radius - thickness * 0.5
        ro = radius + thickness * 0.5
        if visual:
            # black band as thin solid strip
            verts = []
            for i in range(seg + 1):
                t = i / seg
                a = a_start + (a_end - a_start) * t
                c, s = math.cos(a), math.sin(a)
                zb = z_at(t)
                for rr in (ri, ro):
                    pass
                verts.append((cx + c * ri, cy + s * ri, zb + band_lo))
                verts.append((cx + c * ri, cy + s * ri, zb + band_hi))
                verts.append((cx + c * ro, cy + s * ro, zb + band_lo))
                verts.append((cx + c * ro, cy + s * ro, zb + band_hi))
            faces = []
            for i in range(seg):
                a = i * 4
                b = (i + 1) * 4
                faces.append((a, b, b + 1, a + 1))
                faces.append((a + 2, a + 3, b + 3, b + 2))
                faces.append((a + 1, b + 1, b + 3, a + 3))
                faces.append((a, a + 2, b + 2, b))
            faces.append((0, 1, 3, 2))
            faces.append((seg * 4, seg * 4 + 2, seg * 4 + 3, seg * 4 + 1))
            self.emit(verts, faces, mat, group, False, None)
            if top_rail:
                pts = []
                for i in range(seg + 1):
                    t = i / seg
                    a = a_start + (a_end - a_start) * t
                    pts.append((cx + math.cos(a) * radius, cy + math.sin(a) * radius, z_at(t) + band_hi))
                self.polyline_tube(pts, 0.07, mat, group, seg=6)
            if spike_len > 0.01:
                nsp = max(1, int(abs(a_end - a_start) / (spike_every * D2R)))
                for k in range(nsp + 1):
                    t = (k + 0.5) / (nsp + 1)
                    a = a_start + (a_end - a_start) * t
                    c, s = math.cos(a), math.sin(a)
                    zt = z_at(t) + band_hi - 0.08
                    ln = spike_len * (0.82 + 0.30 * math.sin(k * 2.3))
                    base = Vector((cx + c * (radius + spike_side * thickness * 0.35), cy + s * (radius + spike_side * thickness * 0.35), zt))
                    tip = Vector((cx + c * (radius + spike_side * (thickness * 0.35 + ln)), cy + s * (radius + spike_side * (thickness * 0.35 + ln)), zt + 0.12))
                    # triangular blade: 3-sided cone
                    self.cone_between(base, tip, 0.11, mat, group, seg=3)
            # bottom curb (pale stone strip)
            cverts = []
            for i in range(seg + 1):
                t = i / seg
                a = a_start + (a_end - a_start) * t
                c, s = math.cos(a), math.sin(a)
                zt = z_at(t)
                zt0 = zt - 0.05
                zt1 = zt + band_lo * 0.55
                for rr in (ri, ro):
                    cverts.append((cx + c * rr, cy + s * rr, zt0))
                    cverts.append((cx + c * rr, cy + s * rr, zt1))
            cfaces = []
            for i in range(seg):
                a = i * 4
                b = (i + 1) * 4
                cfaces.append((a, a + 2, b + 2, b))
                cfaces.append((a + 1, b + 1, b + 3, a + 3))
                cfaces.append((a, b, b + 1, a + 1))
                cfaces.append((a + 2, a + 3, b + 3, b + 2))
            self.emit(cverts, cfaces, "StonePale", group, False, None)
        if col_name:
            # solid collision wall
            verts = []
            cseg = max(8, seg // 2)
            ch = col_height if col_height is not None else band_hi + 0.28
            for i in range(cseg + 1):
                t = i / cseg
                a = a_start + (a_end - a_start) * t
                c, s = math.cos(a), math.sin(a)
                zt = z_at(t)
                zbot = zt - 0.6
                ztop = zt + ch
                verts.append((cx + c * ri, cy + s * ri, zbot))
                verts.append((cx + c * ri, cy + s * ri, ztop))
                verts.append((cx + c * ro, cy + s * ro, ztop))
                verts.append((cx + c * ro, cy + s * ro, zbot))
            faces = []
            for i in range(cseg):
                a = i * 4
                b = (i + 1) * 4
                faces.append((a, b, b + 1, a + 1))
                faces.append((a + 2, b + 2, b + 3, a + 3))
                faces.append((a + 1, b + 1, b + 2, a + 2))
                faces.append((a + 3, b + 3, b, a))
            faces.append((0, 1, 2, 3))
            faces.append((cseg * 4, cseg * 4 + 3, cseg * 4 + 2, cseg * 4 + 1))
            self.collision.setdefault(col_name, Accum()).add(verts, faces)

    # -- decorative 2D-in-plane helpers -----------------------------------
    def plane_pt(self, origin, u, v, x, y, n=0.0, normal=None):
        p = Vector(origin) + Vector(u) * x + Vector(v) * y
        if normal is not None and n:
            p = p + Vector(normal) * n
        return p

    def plane_disc(self, origin, u, v, radius, mat, group, n=0.0, normal=None, seg=24, a0=0.0, a1=TAU,
                   r_in=0.0):
        u = Vector(u).normalized()
        v = Vector(v).normalized()
        full = abs((a1 - a0) - TAU) < 1e-5
        cnt = seg if full else seg + 1
        verts = []
        if r_in <= 1e-6:
            c = self.plane_pt(origin, u, v, 0, 0, n, normal)
            for i in range(seg):
                a = TAU * i / seg
                verts.append(self.plane_pt(origin, u, v, math.cos(a) * radius, math.sin(a) * radius, n, normal))
            faces = [(0, 1 + i, 1 + (i + 1) % seg) for i in range(seg)] if False else []
            # fan need centre vertex first
            verts = [c] + verts
            faces = [(0, 1 + i, 1 + (i + 1) % seg) for i in range(seg)]
            self.emit(verts, faces, mat, group)
        else:
            verts = []
            for i in range(cnt):
                a = a0 + (a1 - a0) * i / seg
                ca, sa = math.cos(a), math.sin(a)
                verts.append(self.plane_pt(origin, u, v, ca * r_in, sa * r_in, n, normal))
                verts.append(self.plane_pt(origin, u, v, ca * radius, sa * radius, n, normal))
            faces = []
            for i in range(seg):
                i2 = (i + 1) % cnt if full else i + 1
                faces.append((i * 2, i * 2 + 1, i2 * 2 + 1, i2 * 2))
            self.emit(verts, faces, mat, group)

    def plane_ring_tube(self, origin, u, v, radius, thickness, mat, group, n=0.0, normal=None,
                        arc0=0.0, arc1=TAU, seg=36, tube_seg=5, radial_n=False):
        """A tube lying in the u,v plane along a circle of `radius`."""
        u = Vector(u).normalized()
        v = Vector(v).normalized()
        nn = Vector(normal).normalized() if normal is not None else u.cross(v).normalized()
        pts = []
        full = abs((arc1 - arc0) - TAU) < 1e-5
        cnt = seg if full else seg + 1
        for i in range(cnt):
            a = arc0 + (arc1 - arc0) * i / seg
            pts.append(self.plane_pt(origin, u, v, math.cos(a) * radius, math.sin(a) * radius, n, nn))
        # closed loop: append first point again
        if full:
            pts.append(pts[0])
        self.polyline_tube(pts, thickness, mat, group, seg=tube_seg)

    def plane_strip(self, origin, u, v, p0, p1, width, thickness, mat, group, n=0.0, normal=None):
        """Flat bar in the plane from p0 to p1 (2D coords), width across."""
        u = Vector(u).normalized()
        v = Vector(v).normalized()
        d = Vector((p1[0] - p0[0], p1[1] - p0[1]))
        if d.length < 1e-6:
            return
        d.normalize()
        perp = Vector((-d.y, d.x)) * (width * 0.5)
        corners_local = [(p0[0] - perp.x, p0[1] - perp.y), (p0[0] + perp.x, p0[1] + perp.y),
                         (p1[0] + perp.x, p1[1] + perp.y), (p1[0] - perp.x, p1[1] - perp.y)]
        nn = Vector(normal).normalized() if normal is not None else u.cross(v).normalized()
        top = [self.plane_pt(origin, u, v, c[0], c[1], n + thickness, nn) for c in corners_local]
        bot = [self.plane_pt(origin, u, v, c[0], c[1], n, nn) for c in corners_local]
        verts = bot + top
        faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        self.emit(verts, faces, mat, group)

    # -- markers -----------------------------------------------------------
    def add_light(self, name, pos, color, energy=2.0, rng=12.0, flicker=0.0):
        self.add_marker(name, pos, marker="light", color=color, energy=energy, range=rng, flicker=flicker)
