class_name CombatFX
extends RefCounted
## Lightweight procedural combat effects: sword-slash crescents, hit sparks
## and impact rings. Every effect frees itself once it has played.

const SLASH_SHADER_PATH := "res://shaders/slash.gdshader"

## QA/capture hook: stretches the handgun muzzle flash and tracer lifetimes so
## screenshots can be read back after a slow rendered frame. 1.0 in gameplay.
static var fx_lifetime_scale := 1.0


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


## A short-lived additive muzzle flash for the handgun: a soft billboard glow,
## a bright forward spike and a brief warm point light so every shot reads in
## the dark graveyard.
static func gun_muzzle_flash(parent: Node, pos: Vector3, dir: Vector3, color: Color) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var root := Node3D.new()
	root.name = "MuzzleFlash"
	parent.add_child(root)
	root.global_position = pos
	var fwd := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow_mat.billboard_keep_scale = true
	glow_mat.albedo_color = color
	glow_mat.albedo_texture = _soft_texture()
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var glow_mesh := QuadMesh.new()
	glow_mesh.size = Vector2(0.75, 0.75)
	var glow := MeshInstance3D.new()
	glow.name = "MuzzleGlow"
	glow.mesh = glow_mesh
	glow.material_override = glow_mat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow)
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	core_mat.billboard_keep_scale = true
	core_mat.albedo_color = Color(1.0, 0.95, 0.82, 1.0)
	core_mat.albedo_texture = _soft_texture()
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var core_mesh := QuadMesh.new()
	core_mesh.size = Vector2(0.30, 0.30)
	var core := MeshInstance3D.new()
	core.name = "MuzzleCore"
	core.mesh = core_mesh
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	var spike_mat := StandardMaterial3D.new()
	spike_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spike_mat.albedo_color = color
	spike_mat.emission_enabled = true
	spike_mat.emission = color
	spike_mat.emission_energy_multiplier = 2.8
	spike_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spike_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spike_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var spike_mesh := BoxMesh.new()
	spike_mesh.size = Vector3(0.07, 0.07, 0.55)
	var spike := MeshInstance3D.new()
	spike.name = "MuzzleSpike"
	spike.mesh = spike_mesh
	spike.material_override = spike_mat
	spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(spike)
	var up := Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT
	spike.global_transform = Transform3D(Basis.looking_at(fwd, up), pos + fwd * 0.22)
	var light := OmniLight3D.new()
	light.name = "MuzzleLight"
	light.light_color = Color(1.0, 0.80, 0.48)
	light.light_energy = 4.2
	light.omni_range = 6.0
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	root.add_child(light)
	var ls := maxf(fx_lifetime_scale, 0.1)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(glow_mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), 0.11 * ls).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(core_mat, "albedo_color", Color(1.0, 0.95, 0.82, 0.0), 0.07 * ls)
	tw.tween_property(spike_mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), 0.09 * ls)
	tw.tween_property(spike, "scale", Vector3(0.35, 0.35, 1.35), 0.09 * ls).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(light, "light_energy", 0.0, 0.09 * ls).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(root.queue_free)


## A brief additive tracer streak from the handgun muzzle to the impact point.
static func gun_tracer(parent: Node, from: Vector3, to: Vector3, color: Color, duration: float = 0.16) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var delta := to - from
	var length := delta.length()
	if length < 0.05:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.048, 0.048, length)
	var mi := MeshInstance3D.new()
	mi.name = "GunTracer"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = from + delta * 0.5
	var up := Vector3.UP if absf(delta.normalized().dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	mi.look_at(to, up)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), duration)
	tw.tween_property(mi, "scale", Vector3(0.25, 0.25, 1.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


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


static func _flash_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = color
	m.albedo_texture = _soft_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_fog = true
	return m


## Dramatic break detonation when an enemy's stun meter fills: twin ground
## shockwaves, a white-gold core flash, an eight-blade star of shards, a
## bright radial ember spray and a brief warm point light. Frees itself once
## the burst has faded.
static func break_burst(parent: Node, ground_pos: Vector3, color: Color = Color(1.0, 0.90, 0.68, 1.0), strength: float = 1.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var ls := maxf(fx_lifetime_scale, 0.1)
	var s := maxf(strength, 0.1)
	var root := Node3D.new()
	root.name = "BreakBurstFX"
	parent.add_child(root)
	root.global_position = ground_pos
	# Twin expanding rings hugging the floor: bright gold outside, crimson inside.
	impact_ring(parent, ground_pos, color, 4.4 * s, 0.52 * ls)
	impact_ring(parent, ground_pos, Color(1.0, 0.42, 0.28, 0.95), 2.8 * s, 0.42 * ls)
	var center := Vector3(0.0, 1.02, 0.0)
	# Additive billboard flash + white-hot core.
	var flash_mat := _flash_mat(color)
	var flash_mesh := QuadMesh.new()
	flash_mesh.size = Vector2(1.0, 1.0)
	var flash := MeshInstance3D.new()
	flash.name = "BreakFlash"
	flash.mesh = flash_mesh
	flash.material_override = flash_mat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.position = center
	flash.scale = Vector3.ONE * 0.6
	root.add_child(flash)
	var core_mat := _flash_mat(Color(1.0, 0.98, 0.92, 1.0))
	var core_mesh := QuadMesh.new()
	core_mesh.size = Vector2(0.55, 0.55)
	var core := MeshInstance3D.new()
	core.name = "BreakCore"
	core.mesh = core_mesh
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.position = center
	core.scale = Vector3.ONE * 0.5
	root.add_child(core)
	# Eight-blade star burst radiating outward at chest height.
	var ray_mat := StandardMaterial3D.new()
	ray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ray_mat.albedo_color = color
	ray_mat.emission_enabled = true
	ray_mat.emission = color
	ray_mat.emission_energy_multiplier = 3.0
	ray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ray_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ray_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ray_mat.disable_fog = true
	var ray_box := BoxMesh.new()
	ray_box.size = Vector3(0.09, 0.035, 1.0)
	var rays: Array = []
	for i in range(8):
		var arm := Node3D.new()
		arm.name = "BreakRay%d" % i
		arm.position = center
		arm.rotation.y = float(i) * TAU / 8.0 + 0.18
		root.add_child(arm)
		var ray := MeshInstance3D.new()
		ray.mesh = ray_box
		ray.material_override = ray_mat
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.position = Vector3(0.0, 0.0, 0.60)
		arm.add_child(ray)
		arm.scale = Vector3(1.0, 1.0, 0.12)
		rays.append(arm)
	# Radial shard spray + bright point light.
	var shards := CPUParticles3D.new()
	shards.name = "BreakShards"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.26)
	shards.mesh = quad
	shards.material_override = _particle_material()
	shards.color = color
	shards.one_shot = true
	shards.emitting = true
	shards.amount = 46
	shards.lifetime = 0.68 * ls
	shards.explosiveness = 1.0
	shards.randomness = 0.5
	shards.local_coords = false
	shards.direction = Vector3.UP
	shards.spread = 180.0
	shards.gravity = Vector3(0.0, -9.5, 0.0)
	shards.initial_velocity_min = 3.4 * s
	shards.initial_velocity_max = 12.0 * s
	shards.damping_min = 1.4
	shards.damping_max = 3.2
	shards.scale_amount_min = 0.14
	shards.scale_amount_max = 0.46
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.45, 0.72))
	curve.add_point(Vector2(1.0, 0.04))
	shards.scale_amount_curve = curve
	root.add_child(shards)
	shards.global_position = ground_pos + Vector3(0.0, 1.05, 0.0)
	var light := OmniLight3D.new()
	light.name = "BreakLight"
	light.position = center
	light.light_color = Color(1.0, 0.86, 0.58)
	light.light_energy = 8.0 * s
	light.omni_range = 8.0
	light.omni_attenuation = 1.35
	light.shadow_enabled = false
	root.add_child(light)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * 6.2 * s, 0.34 * ls).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(core, "scale", Vector3.ONE * 3.1 * s, 0.22 * ls).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash_mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), 0.36 * ls).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(core_mat, "albedo_color", Color(1.0, 0.98, 0.92, 0.0), 0.24 * ls).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ray_mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), 0.42 * ls).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(light, "light_energy", 0.0, 0.40 * ls).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for arm in rays:
		tw.tween_property(arm, "scale", Vector3(1.0, 1.0, 2.6 * s), 0.42 * ls).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.95 * ls)
	tw.chain().tween_callback(root.queue_free)
