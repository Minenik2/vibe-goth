class_name MeshKit
extends RefCounted
## Small procedural mesh toolkit. Everything in Crimson Vesper is built from
## code so the project has no external model dependencies.


static func box(parent: Node, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, nm: String = "Box") -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func cyl(parent: Node, rt: float, rb: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, seg: int = 10, nm: String = "Cyl") -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = rt
	mesh.bottom_radius = rb
	mesh.height = h
	mesh.radial_segments = seg
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func cone(parent: Node, radius: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, seg: int = 8, nm: String = "Cone") -> MeshInstance3D:
	return cyl(parent, 0.0, radius, h, pos, mat, rot, seg, nm)


static func sphere(parent: Node, radius: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, seg: int = 12, rings: int = 6, nm: String = "Sphere") -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = seg
	mesh.rings = rings
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func capsule(parent: Node, radius: float, height: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, nm: String = "Capsule") -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 4
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func torus(parent: Node, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, rings: int = 24, ring_seg: int = 8, nm: String = "Torus") -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = rings
	mesh.ring_segments = ring_seg
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func prism(parent: Node, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, left_to_right: float = 0.5, nm: String = "Prism") -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = size
	mesh.left_to_right = left_to_right
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func static_box(parent: Node, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO, nm: String = "Collider") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = nm
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation = rot
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	parent.add_child(body)
	return body


static func static_cylinder(parent: Node, radius: float, height: float, pos: Vector3, nm: String = "CylCollider") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = nm
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var shape := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	shape.shape = c
	body.add_child(shape)
	parent.add_child(body)
	return body


# ---------------------------------------------------------------------------
# 2D curves & extrusions
# ---------------------------------------------------------------------------

## Returns a pointed gothic arch from left springing point to apex to right
## springing point. `half_width` is measured from the centre, `apex_rise` is
## the height from the springing line to the tip.
static func pointed_arch(half_width: float, apex_rise: float, points_per_side: int = 8) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var w := half_width
	var c := (apex_rise * apex_rise - w * w) / (2.0 * w)
	var radius := w + c
	var a_end := acos(clamp(-c / radius, -1.0, 1.0))
	for i in range(points_per_side):
		var t := float(i) / float(points_per_side)
		var ang: float = lerp(PI, a_end, t)
		pts.append(Vector2(c + cos(ang) * radius, sin(ang) * radius))
	# Apex.
	pts.append(Vector2(0.0, apex_rise))
	for i in range(points_per_side - 1, -1, -1):
		var t2 := float(i) / float(points_per_side)
		var ang2: float = lerp(PI, a_end, t2)
		pts.append(Vector2(-(c + cos(ang2) * radius), sin(ang2) * radius))
	return pts


## Full lancet outline including the straight jambs down to y=0 and the pointed top.
static func lancet_outline(half_width: float, spring_y: float, apex_rise: float, points_per_side: int = 6) -> PackedVector2Array:
	var arch := pointed_arch(half_width, apex_rise, points_per_side)
	var pts := PackedVector2Array()
	pts.append(Vector2(-half_width, 0.0))
	for p in arch:
		pts.append(Vector2(p.x, p.y + spring_y))
	pts.append(Vector2(half_width, 0.0))
	return pts


static func _ensure_clockwise(pts: PackedVector2Array) -> PackedVector2Array:
	# Signed area in standard x-right/y-up coordinates. Negative = clockwise.
	var area := 0.0
	for i in range(pts.size()):
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		area += a.x * b.y - b.x * a.y
	if area > 0.0:
		var rev := PackedVector2Array()
		for i in range(pts.size() - 1, -1, -1):
			rev.append(pts[i])
		return rev
	return pts


## Extrude a closed 2D polygon (XY) along Z, centred on z=0.
## Robust against winding conventions because each face adds both windings
## (the renderer culls the back one).
static func extrude_polygon(parent: Node, raw_pts: PackedVector2Array, depth: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, nm: String = "Extrusion") -> MeshInstance3D:
	var pts := _ensure_clockwise(raw_pts)
	var n := pts.size()
	var hz := depth * 0.5
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var inds := PackedInt32Array()

	var minx := INF
	var maxx := -INF
	var miny := INF
	var maxy := -INF
	for p in pts:
		minx = min(minx, p.x); maxx = max(maxx, p.x)
		miny = min(miny, p.y); maxy = max(maxy, p.y)
	var uv_size := Vector2(max(maxx - minx, 0.001), max(maxy - miny, 0.001))

	var tris := Geometry2D.triangulate_polygon(pts)
	var i := 0
	while i + 2 < tris.size():
		var a := pts[tris[i]]
		var b := pts[tris[i + 1]]
		var c := pts[tris[i + 2]]
		var base := verts.size()
		# Front (+Z)
		for p in [a, b, c]:
			verts.append(Vector3(p.x, p.y, hz))
			norms.append(Vector3(0, 0, 1))
			uvs.append((p - Vector2(minx, miny)) / uv_size)
		inds.append_array([base, base + 1, base + 2, base, base + 2, base + 1])
		# Back (-Z)
		base = verts.size()
		for p in [a, b, c]:
			verts.append(Vector3(p.x, p.y, -hz))
			norms.append(Vector3(0, 0, -1))
			uvs.append((p - Vector2(minx, miny)) / uv_size)
		inds.append_array([base, base + 1, base + 2, base, base + 2, base + 1])
		i += 3

	# Side walls, outward normals for a clockwise polygon.
	for e in range(n):
		var p0 := pts[e]
		var p1 := pts[(e + 1) % n]
		var edge := p1 - p0
		if edge.length_squared() < 0.000001:
			continue
		var nrm2 := Vector2(-edge.y, edge.x).normalized()
		var nrm := Vector3(nrm2.x, nrm2.y, 0.0)
		var base2 := verts.size()
		var corners := [Vector3(p0.x, p0.y, hz), Vector3(p1.x, p1.y, hz), Vector3(p1.x, p1.y, -hz), Vector3(p0.x, p0.y, -hz)]
		var corner_uv := [Vector2(0, 0), Vector2(edge.length(), 0), Vector2(edge.length(), depth), Vector2(0, depth)]
		for q in range(4):
			verts.append(corners[q])
			norms.append(nrm)
			uvs.append(corner_uv[q])
		inds.append_array([base2, base2 + 1, base2 + 2, base2, base2 + 2, base2 + 3, base2, base2 + 2, base2 + 1, base2, base2 + 3, base2 + 2])

	return _commit_arrays(parent, verts, norms, uvs, inds, mat, pos, rot, nm)


## A raised band that follows a pointed arch (used for window and door trim).
## `inner` and `outer` are arches returned by pointed_arch with springing at y=0.
static func arch_band_polygon(inner: PackedVector2Array, outer: PackedVector2Array) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for p in outer:
		poly.append(p)
	# Close along the bottom outer -> inner on the right, then traverse inner backwards.
	for i in range(inner.size() - 1, -1, -1):
		poly.append(inner[i])
	return poly


## Solid triangular gable with a pointed top, hanging downward from the base.
static func gable_polygon(half_width: float, height: float, shoulder: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(Vector2(-half_width, 0.0))
	pts.append(Vector2(half_width, 0.0))
	if shoulder > 0.0:
		pts.append(Vector2(half_width, shoulder))
		pts.append(Vector2(0.0, height))
		pts.append(Vector2(-half_width, shoulder))
	else:
		pts.append(Vector2(0.0, height))
	return pts


## Build a lathe / surface of revolution around Y from a profile of
## Vector2(radius, y) points ordered top -> outside -> underside.
## Normals are computed from the profile, so the material should be
## double-sided for open shells (hat brim, skirts).
static func lathe(parent: Node, profile: Array, segments: int, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, nm: String = "Lathe") -> MeshInstance3D:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var inds := PackedInt32Array()
	var pc := profile.size()
	# Accumulate profile normals (-dy, dr) per point.
	var pn: Array = []
	for i in range(pc):
		var prev: Vector2 = profile[max(i - 1, 0)]
		var next: Vector2 = profile[min(i + 1, pc - 1)]
		var t := next - prev
		var n2 := Vector2(-t.y, t.x)
		if n2.length_squared() < 0.00001:
			n2 = Vector2(0, 1)
		pn.append(n2.normalized())
	for i in range(pc):
		var p: Vector2 = profile[i]
		var n2v: Vector2 = pn[i]
		for s in range(segments + 1):
			var ang := TAU * float(s) / float(segments)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			verts.append(Vector3(p.x * dir.x, p.y, p.x * dir.z))
			norms.append(Vector3(n2v.x * dir.x, n2v.y, n2v.x * dir.z).normalized())
			uvs.append(Vector2(float(s) / float(segments), float(i) / float(max(pc - 1, 1))))
	for i in range(pc - 1):
		for s in range(segments):
			var a := i * (segments + 1) + s
			var b := a + 1
			var c := a + (segments + 1)
			var d := c + 1
			inds.append_array([a, c, b, b, c, d])
	return _commit_arrays(parent, verts, norms, uvs, inds, mat, pos, rot, nm)


static func _commit_arrays(parent: Node, verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, inds: PackedInt32Array, mat: Material, pos: Vector3, rot: Vector3, nm: String) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = inds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------------------
# Branch / tube helper for dead trees, chains and tendrils
# ---------------------------------------------------------------------------

static func append_tube(verts: PackedVector3Array, norms: PackedVector3Array, inds: PackedInt32Array, a: Vector3, b: Vector3, ra: float, rb: float, sides: int = 6) -> void:
	var axis := b - a
	if axis.length_squared() < 0.00001:
		return
	axis = axis.normalized()
	var ref := Vector3.UP if absf(axis.y) < 0.92 else Vector3.RIGHT
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	var base := verts.size()
	for ring in range(2):
		var ctr := a if ring == 0 else b
		var rad := ra if ring == 0 else rb
		for s in range(sides):
			var ang := TAU * float(s) / float(sides)
			var dir := u * cos(ang) + v * sin(ang)
			verts.append(ctr + dir * rad)
			norms.append(dir)
	for s in range(sides):
		var i0 := base + s
		var i1 := base + (s + 1) % sides
		var i2 := i0 + sides
		var i3 := i1 + sides
		inds.append_array([i0, i2, i1, i1, i2, i3, i0, i1, i2, i1, i3, i2])


static func mesh_from_arrays(verts: PackedVector3Array, norms: PackedVector3Array, inds: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = inds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
