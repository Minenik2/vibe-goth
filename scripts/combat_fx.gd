class_name CombatFX
extends RefCounted
## Lightweight procedural combat effects: sword-slash crescents, hit sparks
## and impact rings. Every effect frees itself once it has played.

const SLASH_SHADER_PATH := "res://shaders/slash.gdshader"


static func _slash_material(tint: Color, energy: float = 1.9) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(SLASH_SHADER_PATH)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("fade", 1.0)
	mat.set_shader_parameter("energy", energy)
	return mat


## Builds a crescent strip mesh from a 2D arc mapping `point(radius, angle)`.
static func _crescent(point: Callable, a_start: float, a_end: float, r_outer: float, width_max: float, taper_pow: float = 0.55, segments: int = 22) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var inds := PackedInt32Array()
	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var ang: float = lerpf(a_start, a_end, t)
		var w: float = pow(maxf(sin(t * PI), 0.0), taper_pow) * width_max
		var p_out: Vector3 = point.call(r_outer, ang)
		var p_in: Vector3 = point.call(r_outer - w, ang)
		verts.append(p_out)
		verts.append(p_in)
		norms.append(Vector3.UP)
		norms.append(Vector3.UP)
		uvs.append(Vector2(t, 1.0))
		uvs.append(Vector2(t, 0.0))
		if i < segments:
			var b := i * 2
			inds.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = inds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Spawns a glowing sword-slash crescent at `origin`, facing `dir_yaw`.
## `kind` selects one of the five chain silhouettes:
##   "diag_r"  - step I   opening diagonal cut (upper right -> lower left)
##   "diag_l"  - step II  rising backhand cut (lower left -> upper right)
##   "vertical"- step III overhead cleave
##   "spin"    - step IV  full 360-degree wheel sweep
##   "verdict" - step V   huge executioner arc
static func slash(parent: Node, origin: Vector3, dir_yaw: float, kind: String, radius: float, color: Color, duration: float = 0.28) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var root := Node3D.new()
	root.name = "SlashFX"
	parent.add_child(root)
	root.global_position = origin
	root.rotation.y = dir_yaw

	var holder := Node3D.new()
	holder.name = "Arc"
	root.add_child(holder)
	var mesh: ArrayMesh
	var energy := 1.9

	match kind:
		"diag_r":
			var horiz := func(r: float, a: float) -> Vector3:
				return Vector3(sin(a) * r, 0.0, cos(a) * r)
			# Leading edge low-left, trail sweeping back up to the right.
			mesh = _crescent(horiz, -0.95, 1.55, radius, 0.82, 0.55, 20)
			holder.rotation = Vector3(0.22, 0.0, 0.72)
		"diag_l":
			var horiz2 := func(r: float, a: float) -> Vector3:
				return Vector3(sin(a) * r, 0.0, cos(a) * r)
			mesh = _crescent(horiz2, 0.95, -1.45, radius, 0.86, 0.55, 20)
			holder.rotation = Vector3(-0.16, 0.0, 0.80)
		"vertical":
			var vert := func(r: float, a: float) -> Vector3:
				return Vector3(0.0, cos(a) * r, sin(a) * r)
			mesh = _crescent(vert, 2.50, -0.55, radius * 1.12, 0.95, 0.5, 22)
			# Angled so the overhead arc reads clearly from the chase camera.
			holder.rotation = Vector3(0.0, 0.62, 0.14)
			energy = 2.1
		"spin":
			var horiz3 := func(r: float, a: float) -> Vector3:
				return Vector3(sin(a) * r, 0.0, cos(a) * r)
			mesh = _crescent(horiz3, 0.0, TAU * 0.86, radius * 1.08, 0.95, 0.42, 36)
			holder.rotation = Vector3(0.10, 0.0, 0.15)
			energy = 2.1
		_:
			var vert2 := func(r: float, a: float) -> Vector3:
				return Vector3(0.0, cos(a) * r, sin(a) * r)
			mesh = _crescent(vert2, 2.62, -0.70, radius * 1.42, 1.40, 0.45, 28)
			holder.rotation = Vector3(0.0, 0.60, 0.10)
			energy = 2.6

	var mi := MeshInstance3D.new()
	mi.name = "Crescent"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _slash_material(color, energy)
	mi.material_override = mat
	holder.add_child(mi)

	holder.scale = Vector3.ONE * 0.92
	var tw := root.create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("fade", v), 1.0, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(holder, "scale", Vector3.ONE * 1.10, duration).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(root.queue_free)


static func _soft_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 48
	tex.height = 48
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.98, 0.5)
	return tex


static func _particle_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_texture()
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


## A one-shot spray of embers at the point of impact.
static func hit_burst(parent: Node, pos: Vector3, color: Color, strength: float = 1.0) -> CPUParticles3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var p := CPUParticles3D.new()
	p.name = "HitBurst"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.32)
	p.mesh = quad
	p.material_override = _particle_material()
	p.color = color
	p.one_shot = true
	p.emitting = true
	p.amount = 18
	p.lifetime = 0.42
	p.explosiveness = 0.95
	p.randomness = 0.45
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0.0, -7.5, 0.0)
	p.initial_velocity_min = 2.2 * strength
	p.initial_velocity_max = 6.4 * strength
	p.damping_min = 1.8
	p.damping_max = 3.6
	p.scale_amount_min = 0.16
	p.scale_amount_max = 0.46
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.5, 0.7))
	curve.add_point(Vector2(1.0, 0.05))
	p.scale_amount_curve = curve
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(1.0)
	tw.tween_callback(p.queue_free)
	return p


## Expanding shockwave ring on the ground (finisher / heavy slam impact).
static func impact_ring(parent: Node, pos: Vector3, color: Color, end_radius: float, duration: float = 0.4) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var root := Node3D.new()
	root.name = "ImpactRing"
	parent.add_child(root)
	root.global_position = pos + Vector3(0.0, 0.06, 0.0)
	var segs := 36
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var inds := PackedInt32Array()
	for i in range(segs + 1):
		var a := TAU * float(i) / float(segs)
		var dir := Vector3(sin(a), 0.0, cos(a))
		verts.append(dir * 1.0)
		verts.append(dir * 0.80)
		norms.append(Vector3.UP)
		norms.append(Vector3.UP)
		uvs.append(Vector2(0.30, 1.0))
		uvs.append(Vector2(0.30, 0.0))
		if i < segs:
			var b := i * 2
			inds.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = inds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _slash_material(color, 2.2)
	mi.material_override = mat
	root.add_child(mi)
	root.scale = Vector3(0.25, 1.0, 0.25)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("fade", v), 1.0, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "scale", Vector3(end_radius, 1.0, end_radius), duration).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(root.queue_free)


## Slow, drifting ash/ember puff used by the ghoul's death dissolve.
static func ash_puff(parent: Node, pos: Vector3, color: Color, amount: int = 26) -> CPUParticles3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var p := CPUParticles3D.new()
	p.name = "AshPuff"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.30, 0.30)
	p.mesh = quad
	p.material_override = _particle_material()
	p.color = color
	p.one_shot = false
	p.amount = amount
	p.lifetime = 1.5
	p.randomness = 0.6
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45
	p.direction = Vector3.UP
	p.spread = 38.0
	p.gravity = Vector3(0.0, 1.1, 0.0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 1.15
	p.damping_min = 0.3
	p.damping_max = 0.8
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.85
	p.color_ramp = _fade_ramp()
	parent.add_child(p)
	p.global_position = pos
	return p


static func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
	return g
