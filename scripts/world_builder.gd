class_name WorldBuilder
extends Node3D
## Builds the entire "Chaythe Outskirts" environment procedurally:
## blood-moon sky, ragged valley, fog-choked ravine, stone bridge, ruined
## gothic cathedral, graveyard, dead forest and dozens of hand-placed props.

const TERRAIN_HALF := 96.0
const TERRAIN_SIZE := 193
const PLATFORM_Y := 1.4
const PLATFORM_FRONT_Z := -37.0
const FACADE_Z := -47.0
const BRIDGE_Z_FRONT := -34.65
const BRIDGE_Z_BACK := -21.3
const BRIDGE_TOP := 0.05
const RAVINE_Z := -28.8
const WATER_Y := -2.75
const MOON_DIR := Vector3(0.38, 0.30, -0.87)

var mats: Dictionary = {}
var height_noise := FastNoiseLite.new()
var detail_noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var world_env: WorldEnvironment
var moon_light: DirectionalLight3D
var sky_mat: ShaderMaterial
var rose_mat: ShaderMaterial
var gate_left: Node3D
var gate_right: Node3D
var gate_body_left: StaticBody3D
var gate_body_right: StaticBody3D
var gate_left_closed_x := -1.025
var gate_right_closed_x := 1.025
var gate_unlocked := false
var _gate_tween: Tween
var _gate_open_token := 0
var lantern_lights: Array = []
var flicker_lights: Array = []
var wake_mats: Array = []
var portal_light: OmniLight3D
var courtyard_trigger := Vector3(0.0, PLATFORM_Y, -52.5)
var root_env: Node3D
var root_arch: Node3D
var root_nature: Node3D
var root_props: Node3D
var root_fx: Node3D
var anim_time := 0.0
var _flicker_seed: Array = []


func build() -> void:
	rng.seed = 1147
	_init_noise()
	_make_materials()
	root_env = _group("Environment")
	root_arch = _group("Architecture")
	root_nature = _group("Nature")
	root_props = _group("Props")
	root_fx = _group("Atmosphere")
	_build_environment()
	_build_lighting()
	_build_terrain()
	_build_water_and_mist()
	_build_path()
	_build_bridge()
	_build_cathedral()
	_build_graveyard()
	_build_forest()
	_build_props()
	_build_atmosphere()


func _group(nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	add_child(n)
	return n


func _process(delta: float) -> void:
	anim_time += delta
	# Flickering lanterns and braziers.
	for entry in flicker_lights:
		var light: Light3D = entry["light"]
		var base: float = entry["energy"]
		var ph: float = entry["phase"]
		var sp: float = entry["speed"]
		var f := 0.80 + 0.14 * sin(anim_time * sp + ph) + 0.08 * sin(anim_time * sp * 2.7 + ph * 1.7) + 0.05 * sin(anim_time * sp * 7.1 + ph * 0.3)
		light.light_energy = base * f


## Parts the doors of Chaythe. With `instant` the doors snap open and the
## blocking colliders turn off immediately (used when restoring a save).
func unlock_gate(instant: bool = false) -> void:
	if gate_unlocked:
		return
	gate_unlocked = true
	_gate_open_token += 1
	var token := _gate_open_token
	if _gate_tween and _gate_tween.is_valid():
		_gate_tween.kill()
	_gate_tween = null
	rose_mat.set_shader_parameter("awaken", 1.0)
	for m in wake_mats:
		m.set_shader_parameter("wake", 1.0)
	if instant:
		gate_left.position.x = gate_left_closed_x - 2.15
		gate_right.position.x = gate_right_closed_x + 2.15
		if portal_light:
			portal_light.light_energy = 7.0
		_set_gate_collision(false)
		return
	# Slide the heavy doors apart with a slow, weighty rumble.
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(gate_left, "position:x", gate_left_closed_x - 2.15, 2.6)
	tw.tween_property(gate_right, "position:x", gate_right_closed_x + 2.15, 2.6)
	if portal_light:
		tw.tween_property(portal_light, "light_energy", 7.0, 3.0)
	_gate_tween = tw
	# Let the player pass once the doors have parted enough.
	await get_tree().create_timer(1.1).timeout
	if token == _gate_open_token and gate_unlocked:
		_set_gate_collision(false)


## Seals the doors again (used when loading an earlier save). Restores the
## closed leaves, window glow and blocking colliders.
func lock_gate(instant: bool = true) -> void:
	gate_unlocked = false
	_gate_open_token += 1
	if _gate_tween and _gate_tween.is_valid():
		_gate_tween.kill()
	_gate_tween = null
	rose_mat.set_shader_parameter("awaken", 0.0)
	for m in wake_mats:
		m.set_shader_parameter("wake", 0.0)
	if instant:
		gate_left.position.x = gate_left_closed_x
		gate_right.position.x = gate_right_closed_x
		if portal_light:
			portal_light.light_energy = 0.5
	else:
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(gate_left, "position:x", gate_left_closed_x, 2.6)
		tw.tween_property(gate_right, "position:x", gate_right_closed_x, 2.6)
		if portal_light:
			tw.tween_property(portal_light, "light_energy", 0.5, 2.6)
		_gate_tween = tw
	_set_gate_collision(true)


func _set_gate_collision(blocking: bool) -> void:
	for body in [gate_body_left, gate_body_right]:
		if is_instance_valid(body):
			body.collision_layer = 1 if blocking else 0


# ---------------------------------------------------------------------------
# Noise & materials
# ---------------------------------------------------------------------------

func _init_noise() -> void:
	height_noise.seed = 8675309
	height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	height_noise.frequency = 0.1
	height_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	height_noise.fractal_octaves = 4
	height_noise.fractal_lacunarity = 2.0
	height_noise.fractal_gain = 0.5
	detail_noise.seed = 424242
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	detail_noise.frequency = 0.1
	detail_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	detail_noise.fractal_octaves = 3


func _shader_mat(path: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _std_mat(albedo: Color, roughness: float = 0.8, metallic: float = 0.0, emission: Color = Color.BLACK, emission_energy: float = 0.0, cull_disabled: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	if cull_disabled:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _make_materials() -> void:
	# Weather-beaten masonry variants.
	mats["stone"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.27, 0.25, 0.31), "stone_color_dark": Color(0.085, 0.08, 0.12),
		"moss_color": Color(0.11, 0.13, 0.09), "pattern_scale": 0.35, "moss_amount": 0.55, "block_lines": 0.62,
	})
	mats["stone_dark"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.16, 0.145, 0.20), "stone_color_dark": Color(0.055, 0.05, 0.085),
		"moss_color": Color(0.085, 0.10, 0.085), "pattern_scale": 0.42, "moss_amount": 0.5, "block_lines": 0.4,
	})
	mats["stone_pale"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.40, 0.375, 0.43), "stone_color_dark": Color(0.13, 0.12, 0.17),
		"moss_color": Color(0.13, 0.15, 0.10), "pattern_scale": 0.55, "moss_amount": 0.4, "block_lines": 0.22,
	})
	mats["stone_crypt"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.205, 0.215, 0.245), "stone_color_dark": Color(0.06, 0.07, 0.09),
		"moss_color": Color(0.075, 0.125, 0.085), "pattern_scale": 0.5, "moss_amount": 0.85, "block_lines": 0.35,
	})
	mats["stone_path"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.325, 0.31, 0.345), "stone_color_dark": Color(0.10, 0.095, 0.13),
		"moss_color": Color(0.095, 0.12, 0.085), "pattern_scale": 0.85, "moss_amount": 0.72, "block_lines": 0.0,
	})
	mats["grave_stone"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.34, 0.335, 0.37), "stone_color_dark": Color(0.11, 0.11, 0.145),
		"moss_color": Color(0.095, 0.135, 0.085), "pattern_scale": 0.9, "moss_amount": 0.9, "block_lines": 0.0,
	})
	mats["bark"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.105, 0.085, 0.105), "stone_color_dark": Color(0.032, 0.028, 0.042),
		"moss_color": Color(0.07, 0.085, 0.07), "pattern_scale": 1.25, "moss_amount": 0.35, "block_lines": 0.0,
		"roughness_base": 0.94, "rim_tint": Color(0.32, 0.24, 0.42),
	})
	mats["roof"] = _std_mat(Color(0.055, 0.058, 0.085), 0.62)
	mats["wood"] = _std_mat(Color(0.09, 0.058, 0.045), 0.76)
	mats["wood_light"] = _std_mat(Color(0.16, 0.105, 0.075), 0.8)
	mats["door_wood"] = _std_mat(Color(0.20, 0.105, 0.07), 0.62)
	mats["door_panel"] = _std_mat(Color(0.30, 0.175, 0.11), 0.66)
	mats["iron"] = _std_mat(Color(0.06, 0.062, 0.075), 0.42, 0.78)
	mats["iron_rust"] = _std_mat(Color(0.12, 0.065, 0.05), 0.65, 0.45)
	mats["bronze"] = _std_mat(Color(0.46, 0.32, 0.17), 0.36, 0.82)
	mats["cloth_red"] = _std_mat(Color(0.27, 0.022, 0.045), 0.9, 0.0, Color(0.22, 0.01, 0.02), 0.18, true)
	mats["cloth_dark"] = _std_mat(Color(0.065, 0.06, 0.085), 0.95, 0.0, Color.BLACK, 0.0, true)
	mats["candle_wax"] = _std_mat(Color(0.55, 0.5, 0.4), 0.6)
	mats["bone"] = _std_mat(Color(0.48, 0.44, 0.38), 0.8)
	mats["glow_amber"] = _std_mat(Color(0.9, 0.45, 0.15), 0.4, 0.0, Color(1.0, 0.46, 0.14), 5.0)
	mats["glow_crimson"] = _std_mat(Color(0.8, 0.1, 0.12), 0.4, 0.0, Color(1.0, 0.08, 0.10), 4.5)
	mats["glow_cold"] = _std_mat(Color(0.3, 0.55, 0.85), 0.4, 0.0, Color(0.35, 0.6, 1.0), 3.2)
	mats["glow_ember"] = _std_mat(Color(0.8, 0.25, 0.08), 0.6, 0.0, Color(1.0, 0.25, 0.06), 2.6)
	mats["waterfall"] = _std_mat(Color(0.35, 0.42, 0.6), 0.2, 0.2, Color(0.3, 0.4, 0.65), 0.85, true)

	# Stained glass.
	rose_mat = _shader_mat("res://shaders/rose.gdshader", {"glow_energy": 2.7})
	mats["rose"] = rose_mat
	mats["glass_crimson"] = _shader_mat("res://shaders/lancet.gdshader", {
		"color_a": Color(1.0, 0.28, 0.12), "color_b": Color(0.85, 0.05, 0.10), "color_c": Color(0.42, 0.12, 0.55),
		"energy": 2.0, "panes": 3.0, "bands": 8.0, "dim": 1.0,
	})
	mats["glass_amber"] = _shader_mat("res://shaders/lancet.gdshader", {
		"color_a": Color(1.0, 0.62, 0.20), "color_b": Color(0.9, 0.25, 0.08), "color_c": Color(0.5, 0.18, 0.4),
		"energy": 1.9, "panes": 2.0, "bands": 7.0, "dim": 0.9,
	})
	mats["glass_cold"] = _shader_mat("res://shaders/lancet.gdshader", {
		"color_a": Color(0.25, 0.45, 0.9), "color_b": Color(0.28, 0.16, 0.65), "color_c": Color(0.85, 0.25, 0.35),
		"energy": 1.45, "panes": 2.0, "bands": 8.0, "dim": 0.85,
	})
	mats["glass_dim"] = _shader_mat("res://shaders/lancet.gdshader", {
		"color_a": Color(0.35, 0.20, 0.35), "color_b": Color(0.12, 0.10, 0.22), "color_c": Color(0.22, 0.08, 0.14),
		"energy": 0.75, "panes": 2.0, "bands": 8.0, "dim": 0.65,
	})
	wake_mats = [mats["glass_crimson"], mats["glass_amber"], mats["glass_cold"], mats["glass_dim"]]
	mats["mist"] = _shader_mat("res://shaders/mist.gdshader", {})
	mats["water"] = _shader_mat("res://shaders/water.gdshader", {})


# ---------------------------------------------------------------------------
# Environment, sky & global lighting
# ---------------------------------------------------------------------------

func _build_environment() -> void:
	sky_mat = _shader_mat("res://shaders/sky.gdshader", {"moon_dir": MOON_DIR.normalized()})
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.24, 0.42)
	env.ambient_light_energy = 0.72
	env.ambient_light_sky_contribution = 0.22
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.tonemap_white = 1.35

	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.05
	env.glow_bloom = 0.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.05
	env.glow_hdr_scale = 2.0
	for i in range(7):
		env.set_glow_level(i, [0.0, 0.25, 0.85, 1.0, 0.75, 0.45, 0.2][i])

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.20, 0.13, 0.28)
	env.fog_light_energy = 0.95
	env.fog_sun_scatter = 0.25
	env.fog_density = 0.0072
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.06

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	root_env.add_child(world_env)


func _build_lighting() -> void:
	var mdir := MOON_DIR.normalized()
	moon_light = DirectionalLight3D.new()
	moon_light.name = "Moonlight"
	moon_light.light_color = Color(0.60, 0.66, 1.0)
	moon_light.light_energy = 1.35
	moon_light.light_specular = 0.8
	moon_light.shadow_enabled = true
	moon_light.shadow_bias = 0.045
	moon_light.shadow_normal_bias = 1.4
	moon_light.shadow_blur = 1.6
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon_light.directional_shadow_max_distance = 95.0
	moon_light.directional_shadow_fade_start = 1.0
	moon_light.directional_shadow_pancake_size = 40.0
	moon_light.transform = Transform3D(Basis.looking_at(-mdir, Vector3.UP), Vector3(0, 25, 0))
	root_env.add_child(moon_light)

	# Low blood-orange anti-sun from the horizon behind the viewer.
	var warm := DirectionalLight3D.new()
	warm.name = "HorizonGlow"
	warm.light_color = Color(1.0, 0.38, 0.22)
	warm.light_energy = 0.34
	warm.light_specular = 0.35
	warm.shadow_enabled = false
	warm.transform = Transform3D(Basis.looking_at(Vector3(0.28, -0.30, 1.0).normalized(), Vector3.UP), Vector3(0, 20, 0))
	root_env.add_child(warm)

	# A soft lavender bounce from the opposite side so silhouettes keep depth.
	var bounce := DirectionalLight3D.new()
	bounce.name = "SkyBounce"
	bounce.light_color = Color(0.42, 0.30, 0.82)
	bounce.light_energy = 0.22
	bounce.light_specular = 0.0
	bounce.shadow_enabled = false
	bounce.transform = Transform3D(Basis.looking_at(Vector3(-0.6, -0.45, -0.4).normalized(), Vector3.UP), Vector3(0, 20, 0))
	root_env.add_child(bounce)


# ---------------------------------------------------------------------------
# Terrain
# ---------------------------------------------------------------------------

func terrain_height(x: float, z: float) -> float:
	var n := height_noise.get_noise_2d(x, z) * 0.5 + 0.5
	var dn := detail_noise.get_noise_2d(x * 1.7, z * 1.7) * 0.5 + 0.5
	var h := (n * 0.72 + dn * 0.28 - 0.28) * 0.95

	# Flatten the processional way and the graveyard apron.
	var corridor := (1.0 - smoothstep(3.0, 8.5, absf(x))) * smoothstep(-37.5, -33.0, z)
	h = lerp(h, 0.0, corridor)

	# Graveyard shelves: gentler, nearly level ground on both sides of the path.
	var yard := (1.0 - smoothstep(24.0, 34.0, absf(x))) * smoothstep(-36.0, -28.0, z) * (1.0 - smoothstep(31.0, 39.0, z))
	h = lerp(h, h * 0.32, yard)

	# A winding ravine that splits the graveyard from the cathedral bluff.
	var c := RAVINE_Z + sin(x * 0.075) * 1.15 + sin(x * 0.19 + 1.3) * 0.35
	var d := absf(z - c)
	var trench := 1.0 - smoothstep(2.3, 5.7, d)
	var bed := -4.6 + (n - 0.5) * 0.55 + sin(x * 0.35) * 0.18
	h = lerp(h, bed, trench)

	# Cliff walls and jagged ridges ring the valley, hiding the world edge.
	var side := smoothstep(35.0, 78.0, absf(x))
	var north := smoothstep(38.0, 84.0, z)
	var south := smoothstep(62.0, 95.0, -z)
	var rim := maxf(side, maxf(north, south))
	var ridge := 1.0 - absf(detail_noise.get_noise_2d(x * 3.1 + 300.0, z * 3.1 - 140.0))
	var rim_h := 7.0 + n * 10.0 + ridge * ridge * 7.5
	h += rim * rim * rim_h

	# Slight rise around the far side of the ravine so the cathedral sits on a bluff.
	var bluff := smoothstep(-33.5, -39.0, z) * (1.0 - smoothstep(70.0, 90.0, absf(x)))
	var far_cut := smoothstep(-62.0, -72.0, z)
	h += bluff * (1.0 - far_cut) * 0.6
	return h


func _build_terrain() -> void:
	var n := TERRAIN_SIZE
	var step := (TERRAIN_HALF * 2.0) / float(n - 1)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var inds := PackedInt32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	uvs.resize(n * n)
	var heights := PackedFloat32Array()
	heights.resize(n * n)

	for zi in range(n):
		for xi in range(n):
			var x := -TERRAIN_HALF + xi * step
			var z := -TERRAIN_HALF + zi * step
			var y := terrain_height(x, z)
			var idx := zi * n + xi
			verts[idx] = Vector3(x, y, z)
			uvs[idx] = Vector2(x, z) * 0.1
			heights[idx] = y

	for zi in range(n):
		for xi in range(n):
			var x2 := -TERRAIN_HALF + xi * step
			var z2 := -TERRAIN_HALF + zi * step
			var hl := terrain_height(x2 - 1.0, z2)
			var hr := terrain_height(x2 + 1.0, z2)
			var hd := terrain_height(x2, z2 - 1.0)
			var hu := terrain_height(x2, z2 + 1.0)
			norms[zi * n + xi] = Vector3(hl - hr, 2.0, hd - hu).normalized()

	for zi in range(n - 1):
		for xi in range(n - 1):
			var a := zi * n + xi
			var b := a + 1
			var c := a + n
			var d := c + 1
			inds.append_array([a, b, c, b, d, c, a, c, b, b, c, d])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = inds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var ground_mat := _shader_mat("res://shaders/ground.gdshader", {})
	mats["ground"] = ground_mat
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = ground_mat
	root_env.add_child(mi)

	# Exact same heightfield for physics. HeightMapShape3D uses 1-unit spacing.
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = n
	hm.map_depth = n
	hm.map_data = heights
	shape.shape = hm
	body.add_child(shape)
	root_env.add_child(body)

	# Invisible valley boundary walls so the player stays in the composed area.
	var bounds := Node3D.new()
	bounds.name = "ValleyBounds"
	root_env.add_child(bounds)
	MeshKit.static_box(bounds, Vector3(2, 30, 110), Vector3(-40, 12, -5), Vector3.ZERO, "BoundLeft")
	MeshKit.static_box(bounds, Vector3(2, 30, 110), Vector3(40, 12, -5), Vector3.ZERO, "BoundRight")
	MeshKit.static_box(bounds, Vector3(82, 30, 2), Vector3(0, 12, 36), Vector3.ZERO, "BoundBack")
	MeshKit.static_box(bounds, Vector3(82, 30, 2), Vector3(0, 12, -64), Vector3.ZERO, "BoundFar")


# ---------------------------------------------------------------------------
# Water, mist planes
# ---------------------------------------------------------------------------

func _build_water_and_mist() -> void:
	# Cursed water at the bottom of the ravine. It is wider than the visible
	# channel; the terrain hides the rest.
	var water := MeshInstance3D.new()
	water.name = "RavineWater"
	var pm := PlaneMesh.new()
	pm.size = Vector2(196, 30)
	pm.subdivide_width = 80
	pm.subdivide_depth = 16
	water.mesh = pm
	water.material_override = mats["water"]
	water.position = Vector3(0, WATER_Y, RAVINE_Z - 0.5)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_env.add_child(water)

	# A few horizontal sheets of animated ground mist.
	var quad := QuadMesh.new()
	quad.size = Vector2(64, 64)
	quad.subdivide_width = 1
	quad.subdivide_depth = 1
	var mist_spots := [
		[Vector3(0, 0.48, 10.0), 1.0],
		[Vector3(-13, 0.55, 1.0), 0.9],
		[Vector3(15, 0.50, -2.0), 0.85],
		[Vector3(0, 0.42, -15.0), 1.0],
		[Vector3(0, -1.4, RAVINE_Z), 1.45],
		[Vector3(-22, -1.6, RAVINE_Z - 1.0), 1.2],
		[Vector3(24, -1.6, RAVINE_Z + 0.5), 1.2],
		[Vector3(0, 0.75, 26.0), 1.15],
	]
	for spot in mist_spots:
		var m := MeshInstance3D.new()
		m.name = "MistSheet"
		m.mesh = quad
		var sm: ShaderMaterial = mats["mist"].duplicate()
		sm.set_shader_parameter("density", 0.17 * float(spot[1]))
		sm.set_shader_parameter("scale", 0.065 + rng.randf_range(-0.01, 0.015))
		sm.set_shader_parameter("speed", 0.03 + rng.randf_range(0.0, 0.025))
		sm.set_shader_parameter("edge_softness", 0.42)
		m.material_override = sm
		m.position = spot[0]
		m.rotation_degrees = Vector3(-90, rng.randf_range(0, 360), 0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_env.add_child(m)


# ---------------------------------------------------------------------------
# Processional flagstone path
# ---------------------------------------------------------------------------

func _build_path() -> void:
	var path := Node3D.new()
	path.name = "ProcessionalWay"
	root_env.add_child(path)
	var z := 33.0
	var row := 0
	while z > -21.0:
		var depth := rng.randf_range(0.95, 1.55)
		var dz := z - depth * 0.5
		# Three lanes of flagstones with uneven edges.
		var lanes := [
			[-1.95, rng.randf_range(1.25, 1.75)],
			[0.0, rng.randf_range(1.55, 2.15)],
			[1.95, rng.randf_range(1.25, 1.75)],
		]
		for lane in lanes:
			if rng.randf() < 0.08:
				continue
			var w: float = lane[1] * rng.randf_range(0.86, 0.98)
			var h := rng.randf_range(0.06, 0.11)
			var xoff: float = lane[0] + rng.randf_range(-0.12, 0.12)
			var slab := MeshKit.box(path, Vector3(w, h, depth * rng.randf_range(0.84, 0.97)), Vector3(xoff, 0.035 + h * 0.5 - 0.05, dz + rng.randf_range(-0.05, 0.05)), mats["stone_path"], Vector3(rng.randf_range(-0.018, 0.018), rng.randf_range(-0.04, 0.04), rng.randf_range(-0.022, 0.022)), "Flagstone")
			slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Worn kerb stones.
		for side in [-1.0, 1.0]:
			if rng.randf() < 0.72:
				MeshKit.box(path, Vector3(0.38, 0.17, depth * 0.82), Vector3(side * rng.randf_range(2.88, 3.05), 0.03, dz), mats["stone_dark"], Vector3(0, rng.randf_range(-0.08, 0.08), rng.randf_range(-0.04, 0.04)), "Kerb")
		z -= depth + rng.randf_range(0.02, 0.10)
		row += 1

	# A single cracked, mossy slab leading from the bridge to the stair foot.
	MeshKit.box(path, Vector3(6.3, 0.16, 2.25), Vector3(0, 0.005, -33.52), mats["stone_path"], Vector3.ZERO, "LandingSlab")

	# Worn side path branching toward the mausoleum on the left.
	var x2 := -3.6
	while x2 > -13.0:
		var d2 := rng.randf_range(0.9, 1.4)
		MeshKit.box(path, Vector3(d2, 0.08, rng.randf_range(1.0, 1.5)), Vector3(x2 - d2 * 0.5, 0.0, -4.0 + rng.randf_range(-0.6, 0.6)), mats["stone_path"], Vector3(0, rng.randf_range(-0.12, 0.12), 0), "SideStep")
		x2 -= d2 + rng.randf_range(0.15, 0.35)


# ---------------------------------------------------------------------------
# Gothic stone bridge over the misty ravine
# ---------------------------------------------------------------------------

func _build_bridge() -> void:
	var bridge := Node3D.new()
	bridge.name = "MoonBridge"
	root_arch.add_child(bridge)
	var length := BRIDGE_Z_BACK - BRIDGE_Z_FRONT
	var cz := (BRIDGE_Z_BACK + BRIDGE_Z_FRONT) * 0.5
	var deck_y := BRIDGE_TOP - 0.275

	MeshKit.box(bridge, Vector3(6.5, 0.55, length), Vector3(0, deck_y, cz), mats["stone"], Vector3.ZERO, "BridgeDeck")
	MeshKit.static_box(bridge, Vector3(6.5, 0.55, length), Vector3(0, deck_y, cz), Vector3.ZERO, "BridgeDeckCollider")

	# A narrow, slightly raised crown strip gives the roadway some shape.
	for side in [-1.0, 1.0]:
		var sx: float = side * 3.08
		# Parapet base and top rail.
		MeshKit.box(bridge, Vector3(0.42, 0.52, length), Vector3(sx, BRIDGE_TOP + 0.24, cz), mats["stone"], Vector3.ZERO, "ParapetBase")
		MeshKit.box(bridge, Vector3(0.52, 0.20, length), Vector3(sx, BRIDGE_TOP + 1.10, cz), mats["stone_pale"], Vector3.ZERO, "ParapetRail")
		MeshKit.static_box(bridge, Vector3(0.42, 1.35, length), Vector3(sx, BRIDGE_TOP + 0.675, cz), Vector3.ZERO, "ParapetCollider")
		# Pillars and balusters.
		var bays := 6
		for i in range(bays + 1):
			var pz := BRIDGE_Z_FRONT + i * (length / float(bays))
			MeshKit.box(bridge, Vector3(0.62, 1.42, 0.62), Vector3(sx, BRIDGE_TOP + 0.71, pz), mats["stone"], Vector3.ZERO, "BridgePillar")
			MeshKit.box(bridge, Vector3(0.76, 0.16, 0.76), Vector3(sx, BRIDGE_TOP + 1.42, pz), mats["stone_pale"], Vector3.ZERO, "PillarCap")
			MeshKit.cone(bridge, 0.28, 0.55, Vector3(sx, BRIDGE_TOP + 1.78, pz), mats["stone"], Vector3.ZERO, 6, "PillarFinial")
			if i < bays:
				for b in range(2):
					var t := (float(b) + 0.5) / 2.0
					var bz := pz - t * (length / float(bays))
					MeshKit.cyl(bridge, 0.075, 0.085, 0.56, Vector3(sx, BRIDGE_TOP + 0.52, bz), mats["stone_pale"], Vector3.ZERO, 6, "Baluster")
					MeshKit.sphere(bridge, 0.11, Vector3(sx, BRIDGE_TOP + 0.63, bz), mats["stone_pale"], Vector3(1, 0.9, 1), Vector3.ZERO, 8, 4, "BalusterBelly")

		# Great arch ribs curving under the deck, half lost in the fog.
		var arch_r := 3.25
		var arch_base := -3.95
		var segs := 12
		for k in range(segs):
			var a0 := PI * float(k) / float(segs)
			var a1 := PI * float(k + 1) / float(segs)
			var am := (a0 + a1) * 0.5
			var z0 := cz + cos(a0) * arch_r
			var z1 := cz + cos(a1) * arch_r
			var y0 := arch_base + sin(a0) * arch_r
			var y1 := arch_base + sin(a1) * arch_r
			var chord := Vector2(z0 - z1, y0 - y1).length()
			MeshKit.box(bridge, Vector3(0.52, 0.55, chord * 1.12), Vector3(sx, (y0 + y1) * 0.5, (z0 + z1) * 0.5), mats["stone_dark"], Vector3(-(am + PI * 0.5), 0, 0), "ArchRib")
		# Bank piers.
		for bz2 in [BRIDGE_Z_FRONT + 0.9, BRIDGE_Z_BACK - 0.9]:
			MeshKit.box(bridge, Vector3(0.9, 5.2, 1.1), Vector3(sx, -2.3, bz2), mats["stone"], Vector3.ZERO, "BridgePier")

	# Four lantern pillars mark the bridge.
	for side in [-1.0, 1.0]:
		for bz3 in [BRIDGE_Z_BACK - 1.0, BRIDGE_Z_FRONT + 1.0]:
			_add_lamp_post(root_props, Vector3(side * 3.08, BRIDGE_TOP, bz3), -signf(side), 2.0, 2.1, 9.0, Color(1.0, 0.52, 0.22))


# ---------------------------------------------------------------------------
# Reusable props: gothic lamp posts, braziers, flames
# ---------------------------------------------------------------------------

func _glow_particle_material(additive: bool = true, soft_texture: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color.WHITE
	if soft_texture:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.width = 64
		tex.height = 64
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.98, 0.5)
		m.albedo_texture = tex
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.no_depth_test = false
	return m


func _particle_mesh(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	return q


func _make_particle_color(colors: Array, offsets: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_LINEAR
	return g


func _add_flame_particles(parent: Node3D, pos: Vector3, scale: float = 1.0, amount: int = 16) -> CPUParticles3D:
	if not mats.has("flame_particle_mat"):
		mats["flame_particle_mat"] = _glow_particle_material(true, true)
	var p := CPUParticles3D.new()
	p.name = "FlameParticles"
	p.position = pos
	p.amount = amount
	p.lifetime = 0.95
	p.preprocess = 1.0
	p.randomness = 0.6
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.13 * scale
	p.direction = Vector3.UP
	p.spread = 16.0
	p.gravity = Vector3(0, 0.9, 0)
	p.initial_velocity_min = 0.55 * scale
	p.initial_velocity_max = 1.25 * scale
	p.damping_min = 0.5
	p.damping_max = 1.0
	p.angular_velocity_min = -60.0
	p.angular_velocity_max = 60.0
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = 0.30 * scale
	p.scale_amount_max = 0.68 * scale
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.55))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.15))
	p.scale_amount_curve = curve
	p.color_ramp = _make_particle_color(
		[Color(1.0, 0.88, 0.55, 1.0), Color(1.0, 0.52, 0.16, 0.95), Color(0.85, 0.14, 0.04, 0.6), Color(0.18, 0.02, 0.02, 0.0)],
		[0.0, 0.28, 0.68, 1.0])
	p.mesh = _particle_mesh(1.0)
	p.material_override = mats["flame_particle_mat"]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func _register_flicker(light: OmniLight3D, energy: float, speed: float = 5.0) -> void:
	flicker_lights.append({
		"light": light, "energy": energy, "phase": rng.randf_range(0.0, TAU), "speed": speed * rng.randf_range(0.85, 1.2),
	})


## A wrought-iron gothic lamp on a stone footing. `arm_side` is the local X
## direction (-1 or +1) in which the lantern arm points. Returns the light.
func _add_lamp_post(parent: Node3D, base: Vector3, arm_side: float, height: float = 3.1, energy: float = 2.4, light_range: float = 9.0, light_color: Color = Color(1.0, 0.55, 0.25), nm: String = "LampPost") -> OmniLight3D:
	var post := Node3D.new()
	post.name = nm
	post.position = base
	parent.add_child(post)

	# Stone footing & fluted shaft.
	MeshKit.box(post, Vector3(0.62, 0.22, 0.62), Vector3(0, 0.11, 0), mats["stone_dark"], Vector3.ZERO, "Footing")
	MeshKit.box(post, Vector3(0.46, 0.30, 0.46), Vector3(0, 0.37, 0), mats["stone"], Vector3.ZERO, "Plinth")
	MeshKit.cyl(post, 0.075, 0.12, height, Vector3(0, 0.5 + height * 0.5, 0), mats["iron"], Vector3.ZERO, 8, "Shaft")
	MeshKit.torus(post, 0.10, 0.16, Vector3(0, 0.72, 0), mats["iron"], Vector3.ZERO, 10, 5, "Collar")
	MeshKit.torus(post, 0.075, 0.125, Vector3(0, 0.5 + height * 0.62, 0), mats["bronze"], Vector3.ZERO, 10, 5, "Collar2")
	MeshKit.cone(post, 0.10, 0.36, Vector3(0, 0.5 + height + 0.18, 0), mats["iron"], Vector3.ZERO, 6, "Finial")
	MeshKit.sphere(post, 0.065, Vector3(0, 0.5 + height + 0.40, 0), mats["bronze"], Vector3.ONE, Vector3.ZERO, 8, 4, "FinialOrb")

	var top_y := 0.5 + height - 0.05
	# Scrolled bracket arm.
	MeshKit.box(post, Vector3(0.95, 0.055, 0.055), Vector3(arm_side * 0.46, top_y, 0), mats["iron"], Vector3.ZERO, "Arm")
	var brace := MeshKit.box(post, Vector3(0.62, 0.045, 0.045), Vector3(arm_side * 0.32, top_y - 0.22, 0), mats["iron"], Vector3(0, 0, arm_side * 0.72), "Brace")
	MeshKit.torus(post, 0.05, 0.10, Vector3(arm_side * 0.14, top_y - 0.34, 0), mats["iron"], Vector3(0, 0, 0), 10, 5, "Scroll")
	MeshKit.torus(post, 0.04, 0.085, Vector3(arm_side * 0.66, top_y - 0.10, 0), mats["iron"], Vector3(0, 0, 0), 10, 5, "Scroll2")

	var lx := arm_side * 0.82
	var ly := top_y - 0.45
	# Hanging lantern.
	MeshKit.cyl(post, 0.012, 0.012, 0.32, Vector3(lx, top_y - 0.17, 0), mats["iron"], Vector3.ZERO, 5, "Chain")
	MeshKit.cyl(post, 0.16, 0.12, 0.09, Vector3(lx, ly + 0.20, 0), mats["iron"], Vector3.ZERO, 6, "LanternCap")
	MeshKit.cone(post, 0.17, 0.18, Vector3(lx, ly + 0.33, 0), mats["iron"], Vector3.ZERO, 6, "LanternRoof")
	MeshKit.box(post, Vector3(0.20, 0.32, 0.20), Vector3(lx, ly, 0), mats["glow_amber"], Vector3.ZERO, "LanternGlass")
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			MeshKit.box(post, Vector3(0.028, 0.40, 0.028), Vector3(lx + cx * 0.115, ly, cz * 0.115), mats["iron"], Vector3.ZERO, "LanternBar")
	MeshKit.box(post, Vector3(0.29, 0.055, 0.29), Vector3(lx, ly - 0.19, 0), mats["iron"], Vector3.ZERO, "LanternBase")
	MeshKit.cone(post, 0.05, 0.14, Vector3(lx, ly - 0.29, 0), mats["iron"], Vector3(180.0 * PI / 180.0, 0, 0), 6, "DropFinial")

	var light := OmniLight3D.new()
	light.name = "LanternLight"
	light.position = Vector3(lx, ly, 0)
	light.light_color = light_color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.35
	light.shadow_enabled = false
	light.light_specular = 0.5
	post.add_child(light)
	_register_flicker(light, energy, 4.6)
	lantern_lights.append(light)
	return light


## Iron fire-bowl on a stone plinth. Returns the generated OmniLight3D.
func _add_brazier(parent: Node3D, base: Vector3, energy: float = 3.6, light_range: float = 12.0, scale: float = 1.0, nm: String = "Brazier") -> OmniLight3D:
	var b := Node3D.new()
	b.name = nm
	b.position = base
	b.scale = Vector3.ONE * scale
	parent.add_child(b)
	MeshKit.box(b, Vector3(0.85, 0.28, 0.85), Vector3(0, 0.14, 0), mats["stone_dark"], Vector3.ZERO, "Plinth")
	MeshKit.box(b, Vector3(0.62, 0.72, 0.62), Vector3(0, 0.62, 0), mats["stone"], Vector3.ZERO, "Pedestal")
	MeshKit.box(b, Vector3(0.82, 0.14, 0.82), Vector3(0, 1.03, 0), mats["stone_pale"], Vector3.ZERO, "Cornice")
	# Tripod legs holding the bowl.
	for i in range(3):
		var ang := TAU * float(i) / 3.0
		MeshKit.box(b, Vector3(0.07, 0.56, 0.07), Vector3(cos(ang) * 0.28, 1.36, sin(ang) * 0.28), mats["iron"], Vector3(sin(ang) * 0.22, 0, -cos(ang) * 0.22), "BrazierLeg")
	MeshKit.cyl(b, 0.52, 0.30, 0.34, Vector3(0, 1.69, 0), mats["iron"], Vector3.ZERO, 12, "FireBowl")
	MeshKit.torus(b, 0.48, 0.56, Vector3(0, 1.86, 0), mats["iron_rust"], Vector3.ZERO, 16, 6, "BowlRim")
	# Glowing coals.
	for i in range(7):
		var a := rng.randf_range(0, TAU)
		var r := rng.randf_range(0.0, 0.34)
		MeshKit.sphere(b, rng.randf_range(0.08, 0.14), Vector3(cos(a) * r, 1.84 + rng.randf_range(0.0, 0.08), sin(a) * r), mats["glow_ember"], Vector3(1.0, 0.7, 1.0), Vector3.ZERO, 6, 3, "Coal")
	_add_flame_particles(b, Vector3(0, 1.92, 0), 1.05, 18)
	_add_flame_particles(b, Vector3(0, 1.92, 0), 0.65, 7)

	var light := OmniLight3D.new()
	light.name = "BrazierLight"
	light.position = Vector3(0, 2.45, 0)
	light.light_color = Color(1.0, 0.43, 0.16)
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.25
	light.shadow_enabled = false
	b.add_child(light)
	_register_flicker(light, energy, 6.5)
	return light


# ---------------------------------------------------------------------------
# Cathedral of Chaythe
# ---------------------------------------------------------------------------

func _build_cathedral() -> void:
	var c := Node3D.new()
	c.name = "Cathedral"
	root_arch.add_child(c)
	var base_y := PLATFORM_Y

	# --- Bluff-top platform -------------------------------------------------
	MeshKit.box(c, Vector3(34, base_y, 24.0), Vector3(0, base_y * 0.5, -49.0), mats["stone_dark"], Vector3.ZERO, "PlatformBody")
	MeshKit.static_box(c, Vector3(34, base_y, 24.0), Vector3(0, base_y * 0.5, -49.0), Vector3.ZERO, "PlatformCollider")
	# Paving slabs on top of the platform.
	MeshKit.box(c, Vector3(34.3, 0.16, 22.2), Vector3(0, base_y - 0.06, -48.4), mats["stone"], Vector3.ZERO, "PlatformPaving")
	MeshKit.box(c, Vector3(34.8, 0.28, 0.55), Vector3(0, base_y - 0.02, -37.02), mats["stone_pale"], Vector3.ZERO, "PlatformLip")

	# --- Grand stair (visual steps + a smooth ramp collider) ---------------
	var steps := Node3D.new()
	steps.name = "GrandStair"
	c.add_child(steps)
	var step_count := 7
	var step_rise := base_y / float(step_count)
	var step_run := 0.34
	var stair_top_z := PLATFORM_FRONT_Z
	var stair_bottom_z := stair_top_z + step_count * step_run
	var stair_w := 7.6
	for i in range(step_count):
		var top := step_rise * float(i + 1)
		var z_front := stair_bottom_z - step_run * float(i)
		var depth := stair_top_z - z_front
		MeshKit.box(steps, Vector3(stair_w, top, depth), Vector3(0, top * 0.5, (z_front + stair_top_z) * 0.5), mats["stone"], Vector3.ZERO, "Step")
		# Worn pale nosing strip.
		MeshKit.box(steps, Vector3(stair_w + 0.06, 0.07, 0.16), Vector3(0, top - 0.02, z_front + 0.06), mats["stone_pale"], Vector3.ZERO, "StepNosing")
	# Cheek walls either side of the stair.
	for side in [-1.0, 1.0]:
		var wall := MeshKit.box(steps, Vector3(0.62, 1.1, 2.3), Vector3(side * 4.05, 0.62, -35.1), mats["stone_dark"], Vector3(-0.50, 0, 0), "StairCheek")
		MeshKit.box(steps, Vector3(0.84, 1.5, 0.84), Vector3(side * 4.05, 0.75, -33.95), mats["stone"], Vector3.ZERO, "StairPost")
		MeshKit.box(steps, Vector3(0.98, 0.16, 0.98), Vector3(side * 4.05, 1.55, -33.95), mats["stone_pale"], Vector3.ZERO, "StairPostCap")
		MeshKit.cone(steps, 0.36, 1.25, Vector3(side * 4.05, 2.25, -33.95), mats["stone"], Vector3.ZERO, 6, "StairPostFinial")
		MeshKit.sphere(steps, 0.16, Vector3(side * 4.05, 2.94, -33.95), mats["stone_pale"], Vector3.ONE, Vector3.ZERO, 8, 4, "StairOrb")
		# Tall gothic newel at the top of the stair.
		MeshKit.box(steps, Vector3(0.95, 1.7, 0.95), Vector3(side * 4.12, base_y + 0.85, -37.2), mats["stone"], Vector3.ZERO, "StairTopNewel")
		MeshKit.box(steps, Vector3(1.12, 0.18, 1.12), Vector3(side * 4.12, base_y + 1.78, -37.2), mats["stone_pale"], Vector3.ZERO, "NewelCap")
		MeshKit.cone(steps, 0.42, 1.5, Vector3(side * 4.12, base_y + 2.6, -37.2), mats["stone"], Vector3.ZERO, 6, "NewelSpire")
	# Ramp collider: invisible, follows the stair nosing line.
	var dz := step_count * step_run
	var ramp_len := sqrt(base_y * base_y + dz * dz)
	var slope := atan2(base_y, dz)
	var mid_z := (stair_top_z + stair_bottom_z) * 0.5
	var ny := cos(slope)
	var nz := sin(slope)
	MeshKit.static_box(c, Vector3(stair_w, 0.3, ramp_len), Vector3(0, base_y * 0.5 - 0.15 * ny, mid_z - 0.15 * nz), Vector3(slope, 0, 0), "StairRampCollider")

	# --- Facade wall with a real pointed-arch doorway ------------------------
	var wall_z := FACADE_Z - 1.3
	var face := Node3D.new()
	face.name = "Facade"
	c.add_child(face)
	var wing_w := 10.5 - 2.05
	for side in [-1.0, 1.0]:
		var cx: float = side * (2.05 + wing_w * 0.5)
		MeshKit.box(face, Vector3(wing_w, 16.0, 2.6), Vector3(cx, base_y + 8.0, wall_z), mats["stone"], Vector3.ZERO, "FacadeWing")
		MeshKit.static_box(face, Vector3(wing_w, 16.0, 2.6), Vector3(cx, base_y + 8.0, wall_z), Vector3.ZERO, "FacadeWingCollider")
	# Upper wall above the doorway.
	MeshKit.box(face, Vector3(4.1, 16.0 - 7.1, 2.6), Vector3(0, base_y + 7.1 + (16.0 - 7.1) * 0.5, wall_z), mats["stone"], Vector3.ZERO, "FacadeUpper")
	MeshKit.static_box(face, Vector3(4.1, 16.0 - 7.1, 2.6), Vector3(0, base_y + 7.1 + (16.0 - 7.1) * 0.5, wall_z), Vector3.ZERO, "FacadeUpperCollider")

	# Spandrels that turn the rectangular structural gap into a pointed arch.
	var arch := MeshKit.pointed_arch(2.05, 2.55, 9)
	for side in [-1.0, 1.0]:
		var poly := PackedVector2Array()
		poly.append(Vector2(side * 2.05, 4.35))
		if side < 0.0:
			for p in arch:
				poly.append(Vector2(p.x, p.y + 4.35))
		else:
			for i in range(arch.size() - 1, -1, -1):
				poly.append(Vector2(-arch[i].x, arch[i].y + 4.35))
		poly.append(Vector2(0.0, 7.1))
		poly.append(Vector2(side * 2.05, 7.1))
		MeshKit.extrude_polygon(face, poly, 2.6, Vector3(0, base_y, wall_z), mats["stone"], Vector3.ZERO, "ArchSpandrel")

	# Pale archivolt band tracing the pointed doorway.
	var outer_arch := MeshKit.pointed_arch(2.48, 2.86, 9)
	var band := MeshKit.arch_band_polygon(arch, outer_arch)
	MeshKit.extrude_polygon(face, band, 3.05, Vector3(0, base_y + 4.35, wall_z + 0.02), mats["stone_pale"], Vector3.ZERO, "Archivolt")
	for side in [-1.0, 1.0]:
		MeshKit.box(face, Vector3(0.46, 4.45, 3.05), Vector3(side * 2.27, base_y + 2.2, wall_z + 0.02), mats["stone_pale"], Vector3.ZERO, "ArchJamb")
		MeshKit.box(face, Vector3(0.68, 0.42, 3.2), Vector3(side * 2.3, base_y + 4.38, wall_z + 0.02), mats["stone_pale"], Vector3.ZERO, "ArchImpost")
		MeshKit.box(face, Vector3(0.72, 0.5, 3.2), Vector3(side * 2.3, base_y + 0.25, wall_z + 0.02), mats["stone_pale"], Vector3.ZERO, "ArchPlinth")

	# String courses and pilasters.
	for side in [-1.0, 1.0]:
		MeshKit.box(face, Vector3(7.2, 0.32, 2.95), Vector3(side * (2.75 + 3.6), base_y + 4.15, wall_z), mats["stone_pale"], Vector3.ZERO, "LowerCornice")
	MeshKit.box(face, Vector3(5.4, 0.28, 3.0), Vector3(0, base_y + 8.55, wall_z), mats["stone_pale"], Vector3.ZERO, "DoorCornice")
	MeshKit.box(face, Vector3(22.6, 0.36, 3.1), Vector3(0, base_y + 15.82, wall_z), mats["stone_pale"], Vector3.ZERO, "CrownCornice")
	MeshKit.box(face, Vector3(22.0, 0.42, 3.25), Vector3(0, base_y + 16.18, wall_z), mats["stone_dark"], Vector3.ZERO, "Parapet")
	for px in [-9.95, -4.25, 4.25, 9.95]:
		MeshKit.box(face, Vector3(0.52, 11.4, 0.3), Vector3(px, base_y + 9.9, FACADE_Z + 0.04), mats["stone_pale"], Vector3.ZERO, "FacadePilaster")
		MeshKit.box(face, Vector3(0.78, 0.38, 0.45), Vector3(px, base_y + 15.45, FACADE_Z + 0.08), mats["stone_pale"], Vector3.ZERO, "PilasterCapital")
		MeshKit.box(face, Vector3(0.78, 0.34, 0.45), Vector3(px, base_y + 4.45, FACADE_Z + 0.08), mats["stone_pale"], Vector3.ZERO, "PilasterBase")

	# --- Gable & rooftop ornaments ------------------------------------------
	var gable := MeshKit.gable_polygon(8.8, 5.7)
	MeshKit.extrude_polygon(face, gable, 2.9, Vector3(0, base_y + 16.0, wall_z), mats["stone_dark"], Vector3.ZERO, "FrontGable")
	# Pale raking cornice along both slopes.
	var slope_len := Vector2(8.8, 5.7).length()
	var slope_ang := atan2(5.7, 8.8)
	for side in [-1.0, 1.0]:
		MeshKit.box(face, Vector3(slope_len + 0.5, 0.36, 3.25), Vector3(side * 4.4, base_y + 18.85, wall_z), mats["stone_pale"], Vector3(0, 0, -side * slope_ang), "RakingCornice")
	# Apex pinnacle and cross finial.
	MeshKit.cyl(face, 0.42, 0.56, 1.5, Vector3(0, base_y + 22.2, wall_z), mats["stone"], Vector3.ZERO, 8, "GablePinnacle")
	MeshKit.cone(face, 0.40, 2.9, Vector3(0, base_y + 24.4, wall_z), mats["stone_dark"], Vector3.ZERO, 8, "GableSpire")
	MeshKit.box(face, Vector3(0.14, 1.6, 0.14), Vector3(0, base_y + 26.55, wall_z), mats["bronze"], Vector3.ZERO, "CrossVert")
	MeshKit.box(face, Vector3(0.82, 0.14, 0.14), Vector3(0, base_y + 26.75, wall_z), mats["bronze"], Vector3.ZERO, "CrossBar")

	# --- Nave body, gabled roof and flying buttresses ------------------------
	var nave_z := -61.0
	var nave_len := 24.0
	var nave_h := 13.0
	# The nave is hollow where the walk-in sanctuary lives (z from -47 to -58.1).
	# Build it as: a solid rear mass behind the apse wall + an upper slab that
	# closes the roof space above the sanctuary ceiling. The exterior side
	# walls of this bay are the sanctuary's own walls.
	MeshKit.box(c, Vector3(15.0, nave_h, 15.0), Vector3(0, base_y + nave_h * 0.5, -65.6), mats["stone_dark"], Vector3.ZERO, "NaveRear")
	MeshKit.box(c, Vector3(15.0, 0.85, 12.15), Vector3(0, base_y + 12.625, -52.6), mats["stone_dark"], Vector3.ZERO, "NaveAttic")
	# Roof planes.
	var roof_ang := 0.56
	for side in [-1.0, 1.0]:
		MeshKit.box(c, Vector3(9.9, 0.4, nave_len + 0.8), Vector3(side * 4.2, base_y + nave_h + 2.65, nave_z), mats["stone_dark"], Vector3(0, 0, -side * roof_ang), "NaveRoof")
		MeshKit.box(c, Vector3(0.3, 0.34, nave_len + 1.0), Vector3(0, base_y + nave_h + 5.35, nave_z), mats["stone_pale"], Vector3.ZERO, "RoofRidge")
	# Buttress piers, pinnacles and flyers.
	for bz in [-52.5, -57.5, -62.5, -67.5, -72.5]:
		for side in [-1.0, 1.0]:
			MeshKit.box(c, Vector3(1.35, 11.2, 1.55), Vector3(side * 8.35, base_y + 5.6, bz), mats["stone"], Vector3.ZERO, "ButtressPier")
			MeshKit.box(c, Vector3(1.65, 0.42, 1.85), Vector3(side * 8.35, base_y + 4.4, bz), mats["stone_pale"], Vector3.ZERO, "ButtressSetback")
			MeshKit.box(c, Vector3(1.2, 1.1, 1.35), Vector3(side * 8.35, base_y + 11.65, bz), mats["stone"], Vector3.ZERO, "ButtressCap")
			MeshKit.cone(c, 0.62, 2.8, Vector3(side * 8.35, base_y + 13.6, bz), mats["stone_pale"], Vector3.ZERO, 6, "ButtressPinnacle")
			MeshKit.box(c, Vector3(2.7, 0.42, 0.62), Vector3(side * 7.75, base_y + 10.4, bz), mats["stone_pale"], Vector3(0, 0, side * 0.55), "FlyingButtress")
	# Outer side aisles / cloister walls peeking out from the fog.
	for side in [-1.0, 1.0]:
		MeshKit.box(c, Vector3(3.2, 6.5, 18.0), Vector3(side * 10.6, base_y + 3.25, -61.0), mats["stone_dark"], Vector3.ZERO, "SideAisle")
		MeshKit.box(c, Vector3(3.6, 0.35, 18.4), Vector3(side * 10.6, base_y + 6.65, -61.0), mats["stone_pale"], Vector3.ZERO, "AisleEave")

	# --- Twin west towers ----------------------------------------------------
	_build_tower(c, Vector3(-10.9, base_y, -49.1), true)
	_build_tower(c, Vector3(10.9, base_y, -49.1), false)

	# --- Narthex interior shell (walk-in reveal) -----------------------------
	_build_sanctuary(c)

	# --- Facade decoration, glass & doors ------------------------------------
	_build_facade_details(face, c)

	# Braziers on the platform corners.
	_add_brazier(root_props, Vector3(-5.2, base_y, -37.75), 4.2, 13.0, 1.08, "StairBrazierL")
	_add_brazier(root_props, Vector3(5.2, base_y, -37.75), 4.2, 13.0, 1.08, "StairBrazierR")


func _build_tower(c: Node3D, base: Vector3, intact: bool) -> void:
	var t := Node3D.new()
	t.name = "WestTower" if base.x < 0.0 else "BrokenEastTower"
	t.position = base
	c.add_child(t)
	var h := 19.2 if intact else 14.8
	var w := 4.5
	MeshKit.box(t, Vector3(w, h, w), Vector3(0, h * 0.5, 0), mats["stone"], Vector3.ZERO, "TowerShaft")
	MeshKit.static_box(t, Vector3(w, h, w), Vector3(0, h * 0.5, 0), Vector3.ZERO, "TowerCollider")
	# Corner buttresses & pale quoins.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshKit.box(t, Vector3(0.62, h, 0.62), Vector3(sx * (w * 0.5 - 0.02), h * 0.5, sz * (w * 0.5 - 0.02)), mats["stone_pale"], Vector3.ZERO, "Quoin")
	# Waist bands.
	for by in [h * 0.34, h * 0.67]:
		MeshKit.box(t, Vector3(w + 0.45, 0.3, w + 0.45), Vector3(0, by, 0), mats["stone_pale"], Vector3.ZERO, "TowerBand")
	MeshKit.box(t, Vector3(w + 0.65, 0.55, w + 0.65), Vector3(0, h - 0.2, 0), mats["stone_pale"], Vector3.ZERO, "TowerCrown")

	# Tall lancet window on the tower front (front face sits at local z=+2.25).
	var glass: Material = mats["glass_cold"] if intact else mats["glass_dim"]
	var back := MeshKit.lancet_outline(1.02, 4.9, 1.65, 6)
	MeshKit.extrude_polygon(t, back, 0.16, Vector3(0, 7.2, w * 0.5 + 0.07), mats["stone_pale"], Vector3.ZERO, "TowerLancetFrame")
	var glass_poly := MeshKit.lancet_outline(0.78, 4.9, 1.42, 6)
	MeshKit.extrude_polygon(t, glass_poly, 0.07, Vector3(0, 7.2, w * 0.5 + 0.19), glass, Vector3.ZERO, "TowerLancet")
	MeshKit.box(t, Vector3(0.09, 5.9, 0.12), Vector3(0, 11.2, w * 0.5 + 0.25), mats["stone_dark"], Vector3.ZERO, "TowerMullion")
	MeshKit.box(t, Vector3(1.6, 0.12, 0.12), Vector3(0, 10.2, w * 0.5 + 0.25), mats["stone_dark"], Vector3.ZERO, "TowerTransom")
	# Small belfry slits.
	for sx in [-1.0, 1.0]:
		MeshKit.box(t, Vector3(0.10, 1.8, 0.38), Vector3(sx * 0.9, h - 2.6, w * 0.5 + 0.025), mats["stone_dark"], Vector3.ZERO, "BelfrySlit")

	if intact:
		# Octagonal spire with corner pinnacles.
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				MeshKit.cone(t, 0.36, 2.5, Vector3(sx * 2.15, h + 1.25, sz * 2.15), mats["stone_pale"], Vector3.ZERO, 6, "CornerPinnacle")
		MeshKit.cyl(t, 3.05, 3.15, 0.45, Vector3(0, h + 0.3, 0), mats["stone_dark"], Vector3.ZERO, 8, "SpireBase")
		MeshKit.cone(t, 2.95, 10.2, Vector3(0, h + 0.5 + 5.1, 0), mats["stone_dark"], Vector3(0, PI * 0.125, 0), 8, "Spire")
		# Spire ribs.
		for i in range(4):
			var a := TAU * float(i) / 4.0
			MeshKit.box(t, Vector3(0.16, 10.0, 0.22), Vector3(cos(a) * 1.42, h + 0.5 + 4.8, sin(a) * 1.42), mats["stone_pale"], Vector3(sin(a) * 0.26, 0, -cos(a) * 0.26), "SpireRib")
		MeshKit.cyl(t, 0.09, 0.15, 2.2, Vector3(0, h + 10.8 + 1.1, 0), mats["bronze"], Vector3.ZERO, 6, "SpireFinial")
		MeshKit.sphere(t, 0.22, Vector3(0, h + 11.1, 0), mats["bronze"], Vector3.ONE, Vector3.ZERO, 8, 4, "SpireOrb")
	else:
		# Ruined stump: jagged broken crown and surviving pinnacle.
		MeshKit.cone(t, 3.35, 3.2, Vector3(0.35, h + 1.05, -0.2), mats["stone_dark"], Vector3(0.12, 0, -0.16), 8, "BrokenSpire")
		MeshKit.box(t, Vector3(1.5, 2.1, 1.25), Vector3(-1.65, h + 0.75, 1.35), mats["stone"], Vector3(0.18, 0.4, 0.28), "RuinChunkA")
		MeshKit.box(t, Vector3(1.1, 1.5, 1.0), Vector3(1.8, h + 0.35, 1.6), mats["stone_dark"], Vector3(-0.2, -0.3, 0.4), "RuinChunkB")
		MeshKit.cone(t, 0.48, 4.2, Vector3(-2.05, h + 1.9, 1.95), mats["stone_pale"], Vector3(0.04, 0, 0.06), 6, "SurvivingPinnacle")
		# A few tattered beams jutting from the ruin.
		MeshKit.box(t, Vector3(0.18, 4.6, 0.22), Vector3(0.9, h + 1.7, 0.6), mats["wood"], Vector3(0.25, 0.4, -0.5), "RuinBeamA")
		MeshKit.box(t, Vector3(0.16, 3.2, 0.2), Vector3(-0.6, h + 1.2, -1.1), mats["wood"], Vector3(-0.2, 0.7, 0.65), "RuinBeamB")


func _build_sanctuary(c: Node3D) -> void:
	var s := Node3D.new()
	s.name = "Sanctuary"
	c.add_child(s)
	var base_y := PLATFORM_Y
	var inner_h := 11.6
	# Side walls (flush with the inner face of the facade and the apse wall).
	for side in [-1.0, 1.0]:
		MeshKit.box(s, Vector3(0.9, inner_h + 0.4, 11.0), Vector3(side * 7.0, base_y + inner_h * 0.5, -53.1), mats["stone_dark"], Vector3.ZERO, "SanctuaryWall")
		MeshKit.static_box(s, Vector3(0.9, inner_h + 0.4, 11.0), Vector3(side * 7.0, base_y + inner_h * 0.5, -53.1), Vector3.ZERO, "SanctuaryWallCollider")
	# Ceiling and back wall.
	MeshKit.box(s, Vector3(15.2, 0.6, 11.25), Vector3(0, base_y + inner_h + 0.3, -52.6), mats["stone_dark"], Vector3.ZERO, "SanctuaryCeiling")
	MeshKit.box(s, Vector3(15.2, inner_h + 0.6, 0.9), Vector3(0, base_y + inner_h * 0.5, -58.55), mats["stone_dark"], Vector3.ZERO, "SanctuaryBackWall")
	MeshKit.static_box(s, Vector3(15.2, inner_h + 0.6, 0.9), Vector3(0, base_y + inner_h * 0.5, -58.55), Vector3.ZERO, "SanctuaryBackCollider")
	MeshKit.box(s, Vector3(15.2, 0.06, 12.0), Vector3(0, base_y + 0.01, -52.6), mats["stone_path"], Vector3.ZERO, "SanctuaryFloor")
	# Crimson runner leading to the altar.
	MeshKit.box(s, Vector3(2.0, 0.02, 6.2), Vector3(0, base_y + 0.058, -51.4), mats["cloth_red"], Vector3.ZERO, "SanctuaryRunner")
	for side in [-1.0, 1.0]:
		MeshKit.box(s, Vector3(0.07, 0.03, 6.2), Vector3(side * 1.04, base_y + 0.062, -51.4), mats["bronze"], Vector3.ZERO, "RunnerTrim")
	# Warm sconces on the nave columns so the interior reads once the doors part.
	for cz2 in [-50.8, -54.2]:
		for side in [-1.0, 1.0]:
			MeshKit.sphere(s, 0.07, Vector3(side * 4.55, base_y + 3.3, cz2), mats["glow_amber"], Vector3(1, 1.5, 1), Vector3.ZERO, 8, 4, "ColumnSconce")
			MeshKit.box(s, Vector3(0.22, 0.05, 0.22), Vector3(side * 4.6, base_y + 3.18, cz2), mats["iron"], Vector3.ZERO, "ColumnSconceBracket")
	var sconce_a := OmniLight3D.new()
	sconce_a.position = Vector3(0, base_y + 4.2, -51.2)
	sconce_a.light_color = Color(1.0, 0.55, 0.28)
	sconce_a.light_energy = 0.9
	sconce_a.omni_range = 8.0
	sconce_a.omni_attenuation = 1.3
	sconce_a.shadow_enabled = false
	s.add_child(sconce_a)
	var sconce_b := OmniLight3D.new()
	sconce_b.position = Vector3(0, base_y + 4.2, -54.6)
	sconce_b.light_color = Color(1.0, 0.50, 0.26)
	sconce_b.light_energy = 0.9
	sconce_b.omni_range = 8.0
	sconce_b.omni_attenuation = 1.3
	sconce_b.shadow_enabled = false
	s.add_child(sconce_b)
	_register_flicker(sconce_a, 0.9, 3.1)
	_register_flicker(sconce_b, 0.9, 3.7)

	# Internal columns & vault ribs.
	for cz in [-50.8, -54.2, -57.1]:
		for side in [-1.0, 1.0]:
			MeshKit.cyl(s, 0.36, 0.42, 8.2, Vector3(side * 5.0, base_y + 4.1, cz), mats["stone"], Vector3.ZERO, 10, "NaveColumn")
			MeshKit.box(s, Vector3(1.05, 0.35, 1.05), Vector3(side * 5.0, base_y + 0.18, cz), mats["stone_pale"], Vector3.ZERO, "ColumnPlinth")
			MeshKit.box(s, Vector3(1.1, 0.38, 1.1), Vector3(side * 5.0, base_y + 8.25, cz), mats["stone_pale"], Vector3.ZERO, "ColumnCapital")
			MeshKit.static_cylinder(s, 0.5, 8.2, Vector3(side * 5.0, base_y + 4.1, cz), "ColumnCollider")
	var rib_inner := MeshKit.pointed_arch(6.05, 3.25, 8)
	var rib_outer := MeshKit.pointed_arch(6.55, 3.52, 8)
	for rz in [-50.8, -54.2, -57.1]:
		MeshKit.extrude_polygon(s, MeshKit.arch_band_polygon(rib_inner, rib_outer), 0.46, Vector3(0, base_y + 8.25, rz), mats["stone"], Vector3.ZERO, "VaultRib")

	# Glowing lancet on the back wall.
	var frame := MeshKit.lancet_outline(1.95, 4.25, 2.15, 7)
	MeshKit.extrude_polygon(s, frame, 0.18, Vector3(0, base_y + 3.25, -58.0), mats["stone_pale"], Vector3.ZERO, "SanctuaryLancetFrame")
	var glass := MeshKit.lancet_outline(1.62, 4.25, 1.86, 7)
	MeshKit.extrude_polygon(s, glass, 0.08, Vector3(0, base_y + 3.25, -57.88), mats["glass_crimson"], Vector3.ZERO, "SanctuaryLancet")
	for mx in [-0.82, 0.0, 0.82]:
		MeshKit.box(s, Vector3(0.11, 5.5 + (0.8 if mx == 0.0 else 0.0), 0.14), Vector3(mx, base_y + 3.25 + 2.75 + (0.4 if mx == 0.0 else 0.0), -57.79), mats["stone_dark"], Vector3.ZERO, "SanctuaryMullion")
	for ty in [6.4, 8.2]:
		MeshKit.box(s, Vector3(3.1, 0.11, 0.14), Vector3(0, base_y + ty, -57.79), mats["stone_dark"], Vector3.ZERO, "SanctuaryTransom")
	# Stone rosette crowning the lancet.
	MeshKit.torus(s, 0.42, 0.68, Vector3(0, base_y + 9.4, -57.78), mats["stone_pale"], Vector3(PI * 0.5, 0, 0), 18, 6, "SanctuaryOculus")

	# Altar dais, table, golden sunburst and candles.
	MeshKit.static_box(s, Vector3(5.4, 1.6, 3.0), Vector3(0, base_y + 0.8, -56.4), Vector3.ZERO, "AltarCollider")
	MeshKit.box(s, Vector3(5.4, 0.22, 2.9), Vector3(0, base_y + 0.11, -56.3), mats["stone"], Vector3.ZERO, "AltarStep1")
	MeshKit.box(s, Vector3(4.2, 0.22, 2.0), Vector3(0, base_y + 0.33, -56.6), mats["stone_pale"], Vector3.ZERO, "AltarStep2")
	MeshKit.box(s, Vector3(2.7, 1.05, 0.95), Vector3(0, base_y + 0.52 + 0.52, -57.1), mats["stone_pale"], Vector3.ZERO, "AltarTable")
	MeshKit.box(s, Vector3(3.0, 0.14, 1.2), Vector3(0, base_y + 1.62, -57.1), mats["stone"], Vector3.ZERO, "AltarMensa")
	MeshKit.box(s, Vector3(2.3, 0.72, 0.08), Vector3(0, base_y + 1.1, -56.6), mats["cloth_red"], Vector3.ZERO, "AltarFrontal")
	MeshKit.box(s, Vector3(0.07, 0.52, 0.05), Vector3(0, base_y + 1.1, -56.54), mats["bronze"], Vector3.ZERO, "AltarSigilV")
	MeshKit.box(s, Vector3(0.36, 0.07, 0.05), Vector3(0, base_y + 1.18, -56.54), mats["bronze"], Vector3.ZERO, "AltarSigilH")
	# Golden sunburst monstrance.
	MeshKit.torus(s, 0.52, 0.64, Vector3(0, base_y + 2.55, -57.3), mats["bronze"], Vector3(PI * 0.5, 0, 0), 24, 6, "SunburstRing")
	for i in range(12):
		var a := TAU * float(i) / 12.0
		MeshKit.box(s, Vector3(0.055, 0.42, 0.055), Vector3(cos(a) * 0.82, base_y + 2.55 + sin(a) * 0.82, -57.3), mats["bronze"], Vector3(0, 0, a - PI * 0.5), "SunRay")
	MeshKit.sphere(s, 0.32, Vector3(0, base_y + 2.55, -57.25), mats["glow_crimson"], Vector3(1, 1, 0.55), Vector3.ZERO, 12, 6, "HeartRelic")
	MeshKit.cyl(s, 0.08, 0.16, 0.9, Vector3(0, base_y + 1.9, -57.3), mats["bronze"], Vector3.ZERO, 8, "MonstranceStem")
	MeshKit.box(s, Vector3(0.7, 0.12, 0.4), Vector3(0, base_y + 1.74, -57.3), mats["bronze"], Vector3.ZERO, "MonstranceFoot")
	# Candlesticks on the altar.
	for cx in [-1.08, -0.6, 0.6, 1.08]:
		var ch := 0.42 + (0.16 if absf(cx) > 0.9 else 0.0)
		MeshKit.cyl(s, 0.045, 0.12, 0.28, Vector3(cx, base_y + 1.78, -57.0), mats["bronze"], Vector3.ZERO, 8, "CandleStick")
		MeshKit.cyl(s, 0.045, 0.05, ch, Vector3(cx, base_y + 1.95 + ch * 0.5, -57.0), mats["candle_wax"], Vector3.ZERO, 8, "Candle")
		MeshKit.sphere(s, 0.055, Vector3(cx, base_y + 1.97 + ch + 0.04, -57.0), mats["glow_amber"], Vector3(1, 1.5, 1), Vector3.ZERO, 8, 4, "CandleFlame")
	# Two tall standing candelabra beside the chancel.
	for side in [-1.0, 1.0]:
		MeshKit.cyl(s, 0.07, 0.2, 2.2, Vector3(side * 3.2, base_y + 1.4, -56.2), mats["iron"], Vector3.ZERO, 8, "CandelabrumStem")
		MeshKit.box(s, Vector3(1.3, 0.09, 0.16), Vector3(side * 3.2, base_y + 2.5, -56.2), mats["iron"], Vector3.ZERO, "CandelabrumBar")
		for k in [-1.0, 0.0, 1.0]:
			MeshKit.cyl(s, 0.045, 0.05, 0.34, Vector3(side * 3.2 + k * 0.52, base_y + 2.72, -56.2), mats["candle_wax"], Vector3.ZERO, 7, "TallCandle")
			MeshKit.sphere(s, 0.055, Vector3(side * 3.2 + k * 0.52, base_y + 2.94, -56.2), mats["glow_amber"], Vector3(1, 1.5, 1), Vector3.ZERO, 8, 4, "CandleFlame")

	portal_light = OmniLight3D.new()
	portal_light.name = "SanctuaryLight"
	portal_light.position = Vector3(0, base_y + 4.6, -54.2)
	portal_light.light_color = Color(1.0, 0.22, 0.18)
	portal_light.light_energy = 0.5
	portal_light.omni_range = 17.0
	portal_light.omni_attenuation = 1.15
	portal_light.shadow_enabled = false
	s.add_child(portal_light)
	var altar_fill := OmniLight3D.new()
	altar_fill.name = "AltarWarmth"
	altar_fill.position = Vector3(0, base_y + 3.4, -56.2)
	altar_fill.light_color = Color(1.0, 0.48, 0.22)
	altar_fill.light_energy = 1.1
	altar_fill.omni_range = 7.0
	altar_fill.shadow_enabled = false
	s.add_child(altar_fill)
	_register_flicker(altar_fill, 1.1, 3.6)


func _build_facade_details(face: Node3D, _c: Node3D) -> void:
	var base_y := PLATFORM_Y
	var fz := FACADE_Z

	# --- Rose window ---------------------------------------------------------
	var rose_center := Vector3(0, base_y + 12.15, fz + 0.16)
	var rose_q := MeshInstance3D.new()
	rose_q.name = "RoseWindow"
	var qm := QuadMesh.new()
	qm.size = Vector2(3.9, 3.9)
	rose_q.mesh = qm
	rose_q.material_override = mats["rose"]
	rose_q.position = rose_center
	face.add_child(rose_q)
	MeshKit.torus(face, 1.95, 2.33, rose_center + Vector3(0, 0, -0.04), mats["stone_pale"], Vector3(PI * 0.5, 0, 0), 40, 10, "RoseOuterRing")
	MeshKit.torus(face, 2.33, 2.47, rose_center + Vector3(0, 0, -0.08), mats["bronze"], Vector3(PI * 0.5, 0, 0), 40, 6, "RoseBronzeRing")
	for i in range(12):
		var a := TAU * float(i) / 12.0
		MeshKit.sphere(face, 0.13, rose_center + Vector3(cos(a) * 2.14, sin(a) * 2.14, 0.05), mats["stone_pale"], Vector3(1, 1, 0.7), Vector3.ZERO, 8, 4, "RoseBoss")
	# Carved corner spandrels framing the rose.
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			MeshKit.box(face, Vector3(0.34, 0.34, 0.22), rose_center + Vector3(sx * 2.5, sy * 2.5, -0.05), mats["stone_pale"], Vector3(0, 0, PI * 0.25), "RoseCorner")

	# --- Tall lancet windows on the facade ------------------------------------
	var win_specs := [
		[-6.35, mats["glass_amber"], "GlassAmber"],
		[6.35, mats["glass_crimson"], "GlassCrimson"],
	]
	for spec in win_specs:
		var wx: float = spec[0]
		var wmat: Material = spec[1]
		var y0 := base_y + 4.7
		var back := MeshKit.lancet_outline(1.28, 4.9, 1.78, 7)
		MeshKit.extrude_polygon(face, back, 0.18, Vector3(wx, y0, fz + 0.09), mats["stone_pale"], Vector3.ZERO, "LancetFrame")
		var glass := MeshKit.lancet_outline(1.0, 4.86, 1.52, 7)
		MeshKit.extrude_polygon(face, glass, 0.07, Vector3(wx, y0, fz + 0.19), wmat, Vector3.ZERO, spec[2])
		# Mullions and transoms.
		MeshKit.box(face, Vector3(0.11, 5.3, 0.12), Vector3(wx, y0 + 3.1, fz + 0.25), mats["stone_dark"], Vector3.ZERO, "LancetMullion")
		for ty in [2.1, 4.0]:
			MeshKit.box(face, Vector3(2.0, 0.11, 0.12), Vector3(wx, y0 + ty, fz + 0.25), mats["stone_dark"], Vector3.ZERO, "LancetTransom")
		# Sill.
		MeshKit.box(face, Vector3(2.95, 0.26, 0.52), Vector3(wx, y0 - 0.14, fz + 0.24), mats["stone_pale"], Vector3.ZERO, "WindowSill")
		MeshKit.box(face, Vector3(2.95, 0.3, 0.36), Vector3(wx, y0 + 6.9, fz + 0.12), mats["stone_pale"], Vector3.ZERO, "WindowHood")

	# --- Stained-glass tympanum above the doors -------------------------------
	var tymp_pts := MeshKit.pointed_arch(2.02, 2.5, 10)
	var tymp := PackedVector2Array()
	for p in tymp_pts:
		tymp.append(Vector2(p.x, p.y + 4.36))
	MeshKit.extrude_polygon(face, tymp, 0.12, Vector3(0, base_y, fz - 0.68), mats["stone_pale"], Vector3.ZERO, "TympanumBack")
	var tymp_glass := MeshKit.pointed_arch(1.88, 2.34, 10)
	var tymp_g := PackedVector2Array()
	for p in tymp_glass:
		tymp_g.append(Vector2(p.x, p.y + 4.4))
	MeshKit.extrude_polygon(face, tymp_g, 0.08, Vector3(0, base_y, fz - 0.58), mats["glass_crimson"], Vector3.ZERO, "TympanumGlass")
	# Tracery over the glass.
	for mx in [-0.7, 0.0, 0.7]:
		var mh := 1.2 + (0.7 if mx == 0.0 else 0.0)
		MeshKit.box(face, Vector3(0.11, mh + 0.8, 0.16), Vector3(mx, base_y + 4.5 + (mh + 0.8) * 0.5, fz - 0.5), mats["stone_dark"], Vector3.ZERO, "TympanumMullion")
	MeshKit.box(face, Vector3(3.85, 0.12, 0.16), Vector3(0, base_y + 5.25, fz - 0.5), mats["stone_dark"], Vector3.ZERO, "TympanumBar")

	# --- Lanterns flanking the great doors ------------------------------------
	for side in [-1.0, 1.0]:
		var lx: float = side * 3.42
		var ly := 5.65
		var lz := fz + 0.66
		MeshKit.box(face, Vector3(0.86, 0.075, 0.075), Vector3(side * 3.0, base_y + ly + 0.66, lz), mats["iron"], Vector3.ZERO, "DoorLanternArm")
		MeshKit.box(face, Vector3(0.07, 0.8, 0.07), Vector3(side * 2.68, base_y + ly + 0.28, lz), mats["iron"], Vector3(0, 0, side * -0.72), "DoorLanternBrace")
		MeshKit.cyl(face, 0.06, 0.06, 0.16, Vector3(lx, base_y + ly + 0.55, lz), mats["iron"], Vector3.ZERO, 6, "DoorLanternCollar")
		MeshKit.box(face, Vector3(0.3, 0.46, 0.3), Vector3(lx, base_y + ly, lz), mats["glow_amber"], Vector3.ZERO, "DoorLanternGlass")
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				MeshKit.box(face, Vector3(0.035, 0.56, 0.035), Vector3(lx + cx * 0.17, base_y + ly, lz + cz * 0.17), mats["iron"], Vector3.ZERO, "DoorLanternBar")
		MeshKit.box(face, Vector3(0.42, 0.06, 0.42), Vector3(lx, base_y + ly - 0.27, lz), mats["iron"], Vector3.ZERO, "DoorLanternBase")
		MeshKit.cone(face, 0.36, 0.36, Vector3(lx, base_y + ly + 0.44, lz), mats["iron"], Vector3.ZERO, 6, "DoorLanternRoof")
		var dl := OmniLight3D.new()
		dl.position = Vector3(lx * 0.94, base_y + ly, lz + 0.42)
		dl.light_color = Color(1.0, 0.56, 0.27)
		dl.light_energy = 3.1
		dl.omni_range = 10.5
		dl.omni_attenuation = 1.2
		dl.shadow_enabled = false
		face.add_child(dl)
		_register_flicker(dl, 3.1, 4.6)

	# --- Sliding doors ---------------------------------------------------------
	gate_left = Node3D.new()
	gate_left.name = "GateLeft"
	gate_left.position = Vector3(-1.025, base_y + 2.18, fz - 0.62)
	face.add_child(gate_left)
	gate_right = Node3D.new()
	gate_right.name = "GateRight"
	gate_right.position = Vector3(1.025, base_y + 2.18, fz - 0.62)
	face.add_child(gate_right)
	for side_i in range(2):
		var gate: Node3D = gate_left if side_i == 0 else gate_right
		var sgn := 1.0 if side_i == 0 else -1.0
		MeshKit.box(gate, Vector3(2.03, 4.36, 0.26), Vector3.ZERO, mats["door_wood"], Vector3.ZERO, "DoorLeaf")
		# Recessed gothic panels.
		for pz in [-0.8, 0.95]:
			var panel_pts := MeshKit.lancet_outline(0.62, 1.05, 0.55, 5)
			MeshKit.extrude_polygon(gate, panel_pts, 0.1, Vector3(0, pz - 0.85, 0.14), mats["door_panel"], Vector3.ZERO, "DoorPanelRelief")
		for iy in [-1.72, -0.55, 0.66, 1.8]:
			MeshKit.box(gate, Vector3(2.05, 0.15, 0.33), Vector3(0, iy, 0.01), mats["iron"], Vector3.ZERO, "DoorStrap")
			for bx in [-0.72, -0.24, 0.24, 0.72]:
				MeshKit.sphere(gate, 0.045, Vector3(bx, iy, 0.185), mats["bronze"], Vector3(1, 1, 0.6), Vector3.ZERO, 6, 3, "DoorStud")
		MeshKit.box(gate, Vector3(0.14, 4.36, 0.32), Vector3(sgn * 0.88, 0, 0.01), mats["iron"], Vector3.ZERO, "DoorEdgeBand")
		# Heavy ring handle.
		MeshKit.torus(gate, 0.085, 0.15, Vector3(sgn * 0.58, -0.2, 0.19), mats["bronze"], Vector3(PI * 0.5, 0, 0), 16, 6, "DoorRing")
		MeshKit.sphere(gate, 0.075, Vector3(sgn * 0.58, -0.04, 0.17), mats["bronze"], Vector3.ONE, Vector3.ZERO, 8, 4, "DoorRingMount")
	gate_body_left = MeshKit.static_box(face, Vector3(2.04, 4.4, 0.36), Vector3(-1.025, base_y + 2.2, fz - 0.62), Vector3.ZERO, "GateColliderLeft")
	gate_body_right = MeshKit.static_box(face, Vector3(2.04, 4.4, 0.36), Vector3(1.025, base_y + 2.2, fz - 0.62), Vector3.ZERO, "GateColliderRight")
	gate_left_closed_x = gate_left.position.x
	gate_right_closed_x = gate_right.position.x

	# --- Crimson banners with gilded sigils -----------------------------------
	for side in [-1.0, 1.0]:
		var bx2: float = side * 9.28
		var top_local := 14.85
		var bh := 6.5
		MeshKit.cyl(face, 0.055, 0.055, 1.45, Vector3(bx2, base_y + top_local, fz + 0.33), mats["iron"], Vector3(0, 0, PI * 0.5), 8, "BannerRod")
		MeshKit.sphere(face, 0.09, Vector3(bx2 - 0.74, base_y + top_local, fz + 0.33), mats["bronze"], Vector3.ONE, Vector3.ZERO, 8, 4, "BannerRodFinial")
		MeshKit.sphere(face, 0.09, Vector3(bx2 + 0.74, base_y + top_local, fz + 0.33), mats["bronze"], Vector3.ONE, Vector3.ZERO, 8, 4, "BannerRodFinial")
		MeshKit.box(face, Vector3(1.12, bh, 0.05), Vector3(bx2, base_y + top_local - 0.2 - bh * 0.5, fz + 0.28), mats["cloth_red"], Vector3.ZERO, "Banner")
		# Swallow-tail point.
		MeshKit.prism(face, Vector3(1.12, 0.95, 0.05), Vector3(bx2, base_y + top_local - 0.2 - bh - 0.42, fz + 0.28), mats["cloth_red"], Vector3(0, 0, PI), 0.5, "BannerTail")
		# Gold border stripes and sigil.
		for edge in [-1.0, 1.0]:
			MeshKit.box(face, Vector3(0.055, bh - 0.1, 0.06), Vector3(bx2 + edge * 0.47, base_y + top_local - 0.2 - bh * 0.5, fz + 0.31), mats["bronze"], Vector3.ZERO, "BannerTrim")
		MeshKit.box(face, Vector3(0.065, 2.1, 0.06), Vector3(bx2, base_y + top_local - 2.8, fz + 0.32), mats["bronze"], Vector3.ZERO, "BannerSigilV")
		MeshKit.box(face, Vector3(0.72, 0.065, 0.06), Vector3(bx2, base_y + top_local - 2.25, fz + 0.32), mats["bronze"], Vector3.ZERO, "BannerSigilH")
		MeshKit.torus(face, 0.30, 0.38, Vector3(bx2, base_y + top_local - 3.5, fz + 0.32), mats["bronze"], Vector3(PI * 0.5, 0, 0), 20, 5, "BannerSigilRing")
		MeshKit.sphere(face, 0.11, Vector3(bx2, base_y + top_local - 3.5, fz + 0.34), mats["glow_crimson"], Vector3(1, 1, 0.5), Vector3.ZERO, 8, 4, "BannerGem")


# ---------------------------------------------------------------------------
# Graveyard
# ---------------------------------------------------------------------------

func _build_graveyard() -> void:
	var gy := Node3D.new()
	gy.name = "Graveyard"
	root_props.add_child(gy)
	var font: Font = load("res://assets/fonts/Cinzel-Regular.ttf")
	var epitaphs := ["REQUIEM", "MEMENTO MORI", "HIC IACET", "ELENA", "MARCUS", "1837", "NOCTURNE", "AVE MARIA", "LUX PERPETUA", "CHAYTHE", "SILENTIUM", "VESPER"]

	# --- Wrought iron fences along the processional way ----------------------
	_add_path_fences(gy)

	# --- Mausoleum & ruined arch --------------------------------------------
	_build_mausoleum(gy, Vector3(-17.3, terrain_height(-17.3, -4.5) - 0.05, -4.5))
	_build_ruined_arch(gy, Vector3(17.6, terrain_height(17.6, 0.8) - 0.08, 0.8))

	# --- Scattered headstones, crosses and obelisks --------------------------
	var lanes := [6.8, 9.8, 12.9, 16.0, 19.1]
	var z_start := 27.0
	var rows := 19
	var placed := 0
	for side_i in range(2):
		var side := -1.0 if side_i == 0 else 1.0
		for li in range(lanes.size()):
			for ri in range(rows):
				if rng.randf() < 0.40:
					continue
				var x: float = side * (lanes[li] + rng.randf_range(-0.55, 0.55))
				var z: float = z_start - ri * 2.52 + rng.randf_range(-0.55, 0.55)
				# Keep clear of the side path, mausoleum, ruined arch and ravine bank.
				if z < -20.2 or z > 31.0:
					continue
				if side < 0.0 and x > -13.2 and x < -3.6 and z > -7.2 and z < -0.8:
					continue
				if side < 0.0 and Vector2(x + 17.3, z + 4.5).length() < 5.1:
					continue
				if side > 0.0 and Vector2(x - 17.6, z - 0.8).length() < 4.2:
					continue
				if side < 0.0 and Vector2(x + 8.8, z - 5.8).length() < 3.7:
					continue
				if absf(x) < 5.7:
					continue
				# Don't stack gravestones too close.
				var gypos := terrain_height(x, z)
				_spawn_gravestone(gy, Vector3(x, gypos, z), side, font, epitaphs)
				placed += 1

	# A handful of larger monuments at deliberate spots.
	_add_angel_statue(gy, Vector3(-9.6, terrain_height(-9.6, 12.2), 12.2), 1.15)
	_add_angel_statue(gy, Vector3(11.3, terrain_height(11.3, -12.8), -12.8), 1.05)
	_add_obelisk_monument(gy, Vector3(-12.6, terrain_height(-12.6, -15.8), -15.8), 2.2)
	_add_obelisk_monument(gy, Vector3(14.0, terrain_height(14.0, 22.2), 22.2), 1.8)

	# Candle clusters and cold ghost-lights among the graves.
	var candle_spots := [
		Vector3(-7.2, 0, 16.6), Vector3(8.6, 0, 9.4), Vector3(-9.2, 0, -9.6),
		Vector3(9.4, 0, -16.2), Vector3(-8.2, 0, 23.2), Vector3(12.4, 0, 17.0),
	]
	for cs in candle_spots:
		_add_candle_cluster(gy, Vector3(cs.x, terrain_height(cs.x, cs.z), cs.z), 3, 1.15, 4.2)
	# A few tall grave-lanterns glowing cold blue.
	for gl in [Vector3(-10.8, 0, 3.6), Vector3(10.4, 0, -7.4), Vector3(8.2, 0, 25.0)]:
		_add_grave_lantern(gy, Vector3(gl.x, terrain_height(gl.x, gl.z), gl.z))


func _add_fence_run(parent: Node3D, x: float, z_from: float, z_to: float) -> void:
	# Iron fence running along Z at a fixed X. Adds a physical collider too.
	var length := absf(z_to - z_from)
	var cz := (z_from + z_to) * 0.5
	var y0 := terrain_height(x, cz)
	var fence := Node3D.new()
	fence.name = "IronFence"
	fence.position = Vector3(x, y0, cz)
	parent.add_child(fence)
	for ry in [0.52, 1.18]:
		MeshKit.box(fence, Vector3(0.045, 0.055, length), Vector3(0, ry, 0), mats["iron"], Vector3.ZERO, "FenceRail")
	var bars := int(length / 0.29)
	for i in range(bars + 1):
		var bz := -length * 0.5 + float(i) * (length / float(max(bars, 1)))
		MeshKit.box(fence, Vector3(0.036, 1.22, 0.036), Vector3(0, 0.78, bz), mats["iron"], Vector3.ZERO, "FenceBar")
		MeshKit.cone(fence, 0.048, 0.2, Vector3(0, 1.49, bz), mats["iron"], Vector3.ZERO, 4, "FenceSpear")
	# Stone posts at both ends.
	for pz in [-length * 0.5, length * 0.5]:
		MeshKit.box(fence, Vector3(0.52, 1.72, 0.52), Vector3(0, 0.84, pz), mats["stone"], Vector3.ZERO, "FencePost")
		MeshKit.box(fence, Vector3(0.66, 0.16, 0.66), Vector3(0, 1.76, pz), mats["stone_pale"], Vector3.ZERO, "FencePostCap")
		MeshKit.sphere(fence, 0.19, Vector3(0, 1.98, pz), mats["stone_pale"], Vector3.ONE, Vector3.ZERO, 8, 4, "FencePostOrb")
	MeshKit.static_box(fence, Vector3(0.22, 1.55, length), Vector3(0, 0.78, 0), Vector3.ZERO, "FenceCollider")


func _add_path_fences(gy: Node3D) -> void:
	# Runs are broken by wide openings so the graveyard stays fully walkable.
	var runs_left := [
		[27.2, 22.4], [18.6, 13.6], [11.0, 6.6], [-2.0, -3.0],
		[-8.4, -12.8], [-15.2, -20.0],
	]
	var runs_right := [
		[26.8, 21.8], [18.2, 11.8], [5.6, 0.8], [-4.8, -9.6], [-12.2, -19.8],
	]
	for r in runs_left:
		_add_fence_run(gy, -4.62, r[0], r[1])
	for r in runs_right:
		_add_fence_run(gy, 4.62, r[0], r[1])


func _spawn_gravestone(parent: Node3D, pos: Vector3, side: float, font: Font, epitaphs: Array) -> void:
	var stone := Node3D.new()
	stone.name = "Gravestone"
	stone.position = pos + Vector3(0, -0.08, 0)
	var facing := (PI * 0.5) * side  # Front (+Z) looks toward the path.
	stone.rotation.y = facing + rng.randf_range(-0.34, 0.34)
	parent.add_child(stone)

	var roll := rng.randf()
	var mat: Material = mats["grave_stone"]
	var w := rng.randf_range(0.58, 0.88)
	var h := rng.randf_range(0.8, 1.5)
	var thick := rng.randf_range(0.15, 0.23)
	var tilt_x := rng.randf_range(-0.13, 0.13)
	var tilt_z := rng.randf_range(-0.17, 0.17)
	var body := Node3D.new()
	body.name = "StoneBody"
	body.rotation = Vector3(tilt_x, 0, tilt_z)
	stone.add_child(body)

	# Weathered base slab.
	MeshKit.box(stone, Vector3(w + 0.28, 0.16, thick + 0.34), Vector3(0, 0.08, 0.02), mats["stone"], Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.03, 0.03)), "GravePlinth")

	var label_y := h * 0.55
	if roll < 0.38:
		# Round-topped headstone.
		MeshKit.box(body, Vector3(w, h, thick), Vector3(0, h * 0.5, 0), mat, Vector3.ZERO, "Slab")
		MeshKit.cyl(body, w * 0.5, w * 0.5, thick, Vector3(0, h, 0), mat, Vector3(PI * 0.5, 0, 0), 16, "RoundedTop")
		# Engraved cross.
		MeshKit.box(body, Vector3(0.055, h * 0.42, 0.025), Vector3(0, h * 0.58, thick * 0.5 + 0.006), mats["stone_dark"], Vector3.ZERO, "GraveCrossV")
		MeshKit.box(body, Vector3(w * 0.42, 0.055, 0.025), Vector3(0, h * 0.65, thick * 0.5 + 0.006), mats["stone_dark"], Vector3.ZERO, "GraveCrossH")
		label_y = h * 0.86
		MeshKit.static_box(body, Vector3(w, h, thick), Vector3(0, h * 0.5, 0), Vector3.ZERO, "GraveCollider")
	elif roll < 0.60:
		# Pointed gothic tablet.
		var gh := rng.randf_range(1.25, 1.8)
		var pts := PackedVector2Array([
			Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), Vector2(w * 0.5, gh * 0.66),
			Vector2(w * 0.32, gh * 0.88), Vector2(0, gh), Vector2(-w * 0.32, gh * 0.88), Vector2(-w * 0.5, gh * 0.66),
		])
		MeshKit.extrude_polygon(body, pts, thick, Vector3.ZERO, mat, Vector3.ZERO, "GothicTablet")
		# Recessed panel outline.
		var inset := PackedVector2Array([
			Vector2(-w * 0.31, 0.18), Vector2(w * 0.31, 0.18), Vector2(w * 0.31, gh * 0.62),
			Vector2(w * 0.18, gh * 0.8), Vector2(0, gh * 0.9), Vector2(-w * 0.18, gh * 0.8), Vector2(-w * 0.31, gh * 0.62),
		])
		MeshKit.extrude_polygon(body, inset, 0.035, Vector3(0, 0, thick * 0.5 - 0.012), mats["stone_pale"], Vector3.ZERO, "TabletInset")
		inset.resize(inset.size())
		var inset_dark := PackedVector2Array([
			Vector2(-w * 0.25, 0.24), Vector2(w * 0.25, 0.24), Vector2(w * 0.25, gh * 0.60),
			Vector2(w * 0.14, gh * 0.75), Vector2(0, gh * 0.84), Vector2(-w * 0.14, gh * 0.75), Vector2(-w * 0.25, gh * 0.60),
		])
		MeshKit.extrude_polygon(body, inset_dark, 0.025, Vector3(0, 0, thick * 0.5 + 0.014), mats["stone_dark"], Vector3.ZERO, "TabletRecess")
		label_y = gh * 0.44
		MeshKit.static_box(body, Vector3(w, gh, thick), Vector3(0, gh * 0.5, 0), Vector3.ZERO, "GraveCollider")
	elif roll < 0.80:
		# Stone cross, sometimes with a celtic ring.
		var ch := rng.randf_range(1.35, 2.05)
		MeshKit.box(body, Vector3(0.26, ch, thick), Vector3(0, ch * 0.5, 0), mat, Vector3.ZERO, "CrossShaft")
		MeshKit.box(body, Vector3(0.32, 0.24, thick + 0.02), Vector3(0, ch * 0.36, 0), mat, Vector3.ZERO, "CrossBase")
		MeshKit.box(body, Vector3(w * 1.22, 0.26, thick), Vector3(0, ch * 0.7, 0), mat, Vector3.ZERO, "CrossArm")
		if rng.randf() < 0.55:
			MeshKit.torus(body, 0.24, 0.31, Vector3(0, ch * 0.7, 0), mat, Vector3(PI * 0.5, 0, 0), 20, 6, "CelticRing")
		# Carved rosette at the crossing.
		MeshKit.sphere(body, 0.12, Vector3(0, ch * 0.7, thick * 0.5), mats["stone_pale"], Vector3(1, 1, 0.45), Vector3.ZERO, 8, 4, "CrossBoss")
		label_y = -999.0
		MeshKit.static_box(body, Vector3(0.65, ch, thick + 0.06), Vector3(0, ch * 0.5, 0), Vector3.ZERO, "GraveCollider")
	else:
		# Weathered obelisk on a plinth.
		var oh := rng.randf_range(1.5, 2.4)
		MeshKit.box(body, Vector3(w + 0.18, 0.42, thick + 0.22), Vector3(0, 0.21, 0), mats["stone"], Vector3.ZERO, "ObeliskPlinth")
		MeshKit.box(body, Vector3(w + 0.04, 0.22, thick + 0.08), Vector3(0, 0.53, 0), mats["stone_pale"], Vector3.ZERO, "ObeliskBand")
		MeshKit.cone(body, w * 0.46, oh, Vector3(0, 0.64 + oh * 0.5, 0), mat, Vector3(0, PI * 0.25, 0), 4, "ObeliskShaft")
		label_y = -999.0
		MeshKit.static_box(body, Vector3(w + 0.1, 0.84 + oh * 0.7, thick + 0.12), Vector3(0, (0.84 + oh * 0.7) * 0.5, 0), Vector3.ZERO, "GraveCollider")

	if label_y > 0.0 and rng.randf() < 0.45:
		var txt: String = epitaphs[rng.randi_range(0, epitaphs.size() - 1)]
		var lbl := Label3D.new()
		lbl.name = "Epitaph"
		lbl.text = txt
		lbl.font = font
		lbl.font_size = 72 if txt.length() <= 8 else 46
		lbl.pixel_size = 0.0032 if txt.length() <= 8 else 0.0030
		lbl.modulate = Color(0.045, 0.045, 0.06)
		lbl.outline_size = 0
		lbl.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		lbl.position = Vector3(0, label_y, thick * 0.5 + 0.012)
		body.add_child(lbl)


func _add_angel_statue(parent: Node3D, pos: Vector3, scl: float) -> void:
	var st := Node3D.new()
	st.name = "WeepingAngel"
	st.position = pos
	st.rotation.y = rng.randf_range(-0.7, 0.7)
	st.scale = Vector3.ONE * scl
	parent.add_child(st)
	# Pedestal.
	MeshKit.box(st, Vector3(1.6, 0.26, 1.6), Vector3(0, 0.13, 0), mats["stone"], Vector3.ZERO, "PedestalBase")
	MeshKit.box(st, Vector3(1.25, 1.1, 1.25), Vector3(0, 0.81, 0), mats["stone_crypt"], Vector3.ZERO, "Pedestal")
	MeshKit.box(st, Vector3(1.48, 0.2, 1.48), Vector3(0, 1.46, 0), mats["stone_pale"], Vector3.ZERO, "PedestalCap")
	MeshKit.static_box(st, Vector3(1.5, 2.6, 1.5), Vector3(0, 1.3, 0), Vector3.ZERO, "StatueCollider")
	# Flowing robe and torso.
	MeshKit.cone(st, 0.56, 1.8, Vector3(0, 2.35, 0), mats["grave_stone"], Vector3.ZERO, 10, "Robe")
	MeshKit.cyl(st, 0.27, 0.44, 1.05, Vector3(0, 3.55, 0), mats["grave_stone"], Vector3.ZERO, 10, "Torso")
	MeshKit.sphere(st, 0.3, Vector3(-0.1, 4.2, 0.12), mats["stone_pale"], Vector3(0.92, 1.1, 0.98), Vector3(0.1, 0.2, 0.24), 10, 6, "Head")
	# Bowed hood / veil.
	MeshKit.cone(st, 0.34, 0.72, Vector3(-0.08, 4.38, -0.02), mats["grave_stone"], Vector3(0.32, 0, 0.28), 9, "Veil")
	# Arms folded across the chest.
	MeshKit.capsule(st, 0.105, 0.95, Vector3(0.2, 3.65, 0.22), mats["grave_stone"], Vector3(0.25, 0, 0.75), Vector3.ONE, "ArmL")
	MeshKit.capsule(st, 0.105, 0.95, Vector3(-0.32, 3.6, 0.26), mats["grave_stone"], Vector3(0.25, 0, -0.45), Vector3.ONE, "ArmR")
	# Spread wings.
	for side in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.16, 1.55, 0.95), Vector3(side * 0.52, 3.7, -0.34), mats["grave_stone"], Vector3(0.22, side * -0.42, side * 0.5), "WingUpper")
		MeshKit.box(st, Vector3(0.14, 1.85, 0.62), Vector3(side * 0.84, 2.95, -0.48), mats["grave_stone"], Vector3(0.28, side * -0.46, side * 0.78), "WingLower")
		MeshKit.box(st, Vector3(0.12, 1.5, 0.5), Vector3(side * 1.1, 2.25, -0.6), mats["grave_stone"], Vector3(0.3, side * -0.5, side * 0.98), "WingTip")
	# A sword planted point-down at her feet.
	MeshKit.box(st, Vector3(0.1, 1.5, 0.045), Vector3(0.48, 2.15, 0.42), mats["stone_pale"], Vector3(0.06, 0, -0.14), "SwordBlade")
	MeshKit.box(st, Vector3(0.62, 0.1, 0.1), Vector3(0.4, 2.88, 0.42), mats["stone_pale"], Vector3(0, 0, -0.14), "SwordGuard")


func _add_obelisk_monument(parent: Node3D, pos: Vector3, height: float) -> void:
	var ob := Node3D.new()
	ob.name = "ObeliskMonument"
	ob.position = pos
	parent.add_child(ob)
	MeshKit.box(ob, Vector3(2.2, 0.35, 2.2), Vector3(0, 0.17, 0), mats["stone"], Vector3.ZERO, "Step1")
	MeshKit.box(ob, Vector3(1.7, 0.35, 1.7), Vector3(0, 0.52, 0), mats["stone_pale"], Vector3.ZERO, "Step2")
	MeshKit.box(ob, Vector3(1.35, 0.9, 1.35), Vector3(0, 1.15, 0), mats["grave_stone"], Vector3.ZERO, "Pedestal")
	MeshKit.box(ob, Vector3(1.55, 0.2, 1.55), Vector3(0, 1.7, 0), mats["stone_pale"], Vector3.ZERO, "PedestalCap")
	MeshKit.cone(ob, 0.68, height, Vector3(0, 1.8 + height * 0.5, 0), mats["grave_stone"], Vector3(0, PI * 0.25, 0), 4, "Obelisk")
	MeshKit.sphere(ob, 0.22, Vector3(0, 1.8 + height + 0.1, 0), mats["stone_pale"], Vector3.ONE, Vector3.ZERO, 8, 4, "Orb")
	MeshKit.static_box(ob, Vector3(1.5, 3.2, 1.5), Vector3(0, 1.6, 0), Vector3.ZERO, "ObeliskCollider")


func _add_candle_cluster(parent: Node3D, pos: Vector3, count: int, energy: float, light_range: float) -> void:
	var cl := Node3D.new()
	cl.name = "CandleCluster"
	cl.position = pos
	parent.add_child(cl)
	var n: int = max(count, 1)
	for i in range(n):
		var a := TAU * float(i) / float(n) + rng.randf_range(-0.4, 0.4)
		var rad := 0.17 if i > 0 else 0.0
		var cx := cos(a) * rad
		var cz := sin(a) * rad
		var ch := rng.randf_range(0.16, 0.36)
		MeshKit.cyl(cl, 0.045, 0.055, ch, Vector3(cx, ch * 0.5, cz), mats["candle_wax"], Vector3.ZERO, 7, "GraveCandle")
		MeshKit.sphere(cl, 0.04, Vector3(cx, ch + 0.055, cz), mats["glow_amber"], Vector3(1.0, 1.65, 1.0), Vector3.ZERO, 7, 4, "GraveFlame")
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.55, 0)
	light.light_color = Color(1.0, 0.52, 0.24)
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.4
	cl.add_child(light)
	_register_flicker(light, energy, 5.5)


func _add_grave_lantern(parent: Node3D, pos: Vector3) -> void:
	var gl := Node3D.new()
	gl.name = "GraveLantern"
	gl.position = pos
	parent.add_child(gl)
	MeshKit.box(gl, Vector3(0.56, 0.18, 0.56), Vector3(0, 0.09, 0), mats["stone_dark"], Vector3.ZERO, "Base")
	MeshKit.cyl(gl, 0.065, 0.1, 2.3, Vector3(0, 1.33, 0), mats["iron"], Vector3.ZERO, 7, "Post")
	MeshKit.box(gl, Vector3(0.3, 0.38, 0.3), Vector3(0, 2.65, 0), mats["glow_cold"], Vector3.ZERO, "ColdGlass")
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			MeshKit.box(gl, Vector3(0.03, 0.48, 0.03), Vector3(cx * 0.17, 2.65, cz * 0.17), mats["iron"], Vector3.ZERO, "CageBar")
	MeshKit.cone(gl, 0.26, 0.34, Vector3(0, 3.03, 0), mats["iron"], Vector3.ZERO, 6, "LanternRoof")
	MeshKit.box(gl, Vector3(0.38, 0.05, 0.38), Vector3(0, 2.43, 0), mats["iron"], Vector3.ZERO, "LanternBase")
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.65, 0)
	l.light_color = Color(0.38, 0.58, 1.0)
	l.light_energy = 1.35
	l.omni_range = 5.5
	l.omni_attenuation = 1.6
	gl.add_child(l)
	_register_flicker(l, 1.35, 2.4)


func _build_mausoleum(parent: Node3D, pos: Vector3) -> void:
	var m := Node3D.new()
	m.name = "Mausoleum"
	m.position = pos
	m.rotation.y = PI * 0.5 + 0.08
	parent.add_child(m)
	var floor_y := 0.78
	# Stepped stylobate.
	MeshKit.box(m, Vector3(7.4, 0.26, 6.0), Vector3(0, 0.13, 0.35), mats["stone"], Vector3.ZERO, "Step0")
	MeshKit.box(m, Vector3(6.9, 0.26, 5.5), Vector3(0, 0.39, 0.18), mats["stone_pale"], Vector3.ZERO, "Step1")
	MeshKit.box(m, Vector3(6.4, 0.26, 5.0), Vector3(0, 0.65, 0.0), mats["stone"], Vector3.ZERO, "Step2")
	MeshKit.static_box(m, Vector3(7.2, 0.75, 5.8), Vector3(0, 0.375, 0.3), Vector3.ZERO, "MausoleumStepsCollider")

	# Main cella.
	var wall_h := 3.9
	for side in [-1.0, 1.0]:
		MeshKit.box(m, Vector3(0.72, wall_h, 4.5), Vector3(side * 2.75, floor_y + wall_h * 0.5, -0.25), mats["stone_crypt"], Vector3.ZERO, "SideWall")
		MeshKit.static_box(m, Vector3(0.72, wall_h + 1.0, 4.5), Vector3(side * 2.75, floor_y + wall_h * 0.5, -0.25), Vector3.ZERO, "SideWallCollider")
	MeshKit.box(m, Vector3(6.2, wall_h, 0.72), Vector3(0, floor_y + wall_h * 0.5, -2.15), mats["stone_crypt"], Vector3.ZERO, "BackWall")
	MeshKit.box(m, Vector3(6.2, 0.12, 4.5), Vector3(0, floor_y + 0.02, -0.25), mats["stone_path"], Vector3.ZERO, "CryptFloor")

	# Front wall with a pointed-arch portal.
	var hw := 1.68
	var spring := 1.9
	var rise := 1.32
	var hole_top := 3.25
	for side in [-1.0, 1.0]:
		MeshKit.box(m, Vector3(1.42, wall_h, 0.72), Vector3(side * 2.39, floor_y + wall_h * 0.5, 1.82), mats["stone_crypt"], Vector3.ZERO, "FrontPier")
	MeshKit.box(m, Vector3(hw * 2.0, wall_h - hole_top, 0.72), Vector3(0, floor_y + hole_top + (wall_h - hole_top) * 0.5, 1.82), mats["stone_crypt"], Vector3.ZERO, "FrontLintel")
	var arch := MeshKit.pointed_arch(hw, rise, 8)
	for side in [-1.0, 1.0]:
		var poly := PackedVector2Array()
		poly.append(Vector2(side * hw, spring))
		if side < 0.0:
			for p in arch:
				poly.append(Vector2(p.x, p.y + spring))
		else:
			for i in range(arch.size() - 1, -1, -1):
				poly.append(Vector2(-arch[i].x, arch[i].y + spring))
		poly.append(Vector2(0.0, hole_top))
		poly.append(Vector2(side * hw, hole_top))
		MeshKit.extrude_polygon(m, poly, 0.72, Vector3(0, floor_y, 1.82), mats["stone_crypt"], Vector3.ZERO, "CryptSpandrel")
	var outer := MeshKit.pointed_arch(hw + 0.3, rise + 0.28, 8)
	MeshKit.extrude_polygon(m, MeshKit.arch_band_polygon(arch, outer), 0.92, Vector3(0, floor_y + spring, 1.86), mats["stone_pale"], Vector3.ZERO, "CryptArchivolt")
	for side in [-1.0, 1.0]:
		MeshKit.box(m, Vector3(0.34, 2.0, 0.92), Vector3(side * (hw + 0.16), floor_y + spring * 0.5, 1.86), mats["stone_pale"], Vector3.ZERO, "CryptJamb")
		MeshKit.box(m, Vector3(0.52, 0.3, 1.0), Vector3(side * (hw + 0.16), floor_y + spring + 0.04, 1.86), mats["stone_pale"], Vector3.ZERO, "CryptImpost")
	MeshKit.static_box(m, Vector3(6.3, wall_h + 0.5, 0.85), Vector3(0, floor_y + wall_h * 0.5, 1.82), Vector3.ZERO, "CryptFrontCollider")

	# Roof slab and pediment.
	MeshKit.box(m, Vector3(6.8, 0.44, 5.25), Vector3(0, floor_y + wall_h + 0.22, -0.2), mats["stone_pale"], Vector3.ZERO, "Entablature")
	MeshKit.box(m, Vector3(7.05, 0.16, 5.5), Vector3(0, floor_y + wall_h + 0.5, -0.2), mats["stone"], Vector3.ZERO, "Cornice")
	var ped := MeshKit.gable_polygon(3.42, 1.6)
	MeshKit.extrude_polygon(m, ped, 5.0, Vector3(0, floor_y + wall_h + 0.58, -0.35), mats["stone_crypt"], Vector3.ZERO, "Pediment")
	var rake_len := Vector2(3.42, 1.6).length()
	var rake_ang := atan2(1.6, 3.42)
	for side in [-1.0, 1.0]:
		MeshKit.box(m, Vector3(rake_len + 0.35, 0.22, 5.2), Vector3(side * 1.71, floor_y + wall_h + 0.58 + 0.82, -0.35), mats["stone_pale"], Vector3(0, 0, -side * rake_ang), "PedimentRake")
	# Circular bronze wreath in the pediment.
	MeshKit.torus(m, 0.38, 0.5, Vector3(0, floor_y + wall_h + 1.2, 2.2), mats["bronze"], Vector3(PI * 0.5, 0, 0), 20, 6, "PedimentWreath")
	MeshKit.box(m, Vector3(0.11, 0.9, 0.06), Vector3(0, floor_y + wall_h + 1.2, 2.2), mats["bronze"], Vector3.ZERO, "WreathCrossV")
	MeshKit.box(m, Vector3(0.52, 0.11, 0.06), Vector3(0, floor_y + wall_h + 1.28, 2.2), mats["bronze"], Vector3.ZERO, "WreathCrossH")
	# Corner columns.
	for side in [-1.0, 1.0]:
		MeshKit.cyl(m, 0.26, 0.32, 4.1, Vector3(side * 3.15, 0.6 + 2.05, 2.15), mats["stone_pale"], Vector3.ZERO, 12, "PorchColumn")
		MeshKit.box(m, Vector3(0.76, 0.24, 0.76), Vector3(side * 3.15, 0.68 + 0.0, 2.15), mats["stone"], Vector3.ZERO, "ColumnBase")
		MeshKit.box(m, Vector3(0.86, 0.28, 0.86), Vector3(side * 3.15, 4.78, 2.15), mats["stone_pale"], Vector3.ZERO, "ColumnCapital")
		MeshKit.cone(m, 0.28, 1.15, Vector3(side * 3.15, 5.85, 2.15), mats["stone"], Vector3.ZERO, 6, "ColumnPinnacle")
	MeshKit.sphere(m, 0.3, Vector3(0, floor_y + wall_h + 0.58 + 1.6 + 0.35, -0.2), mats["stone_pale"], Vector3(1, 1.3, 1), Vector3.ZERO, 10, 5, "PedimentFinialA")
	MeshKit.cone(m, 0.26, 1.25, Vector3(0, floor_y + wall_h + 0.58 + 1.6 + 1.15, -0.2), mats["stone"], Vector3.ZERO, 8, "PedimentFinial")

	# Interior: sarcophagus, effigy and an iron grille.
	MeshKit.box(m, Vector3(2.2, 0.8, 1.05), Vector3(0, floor_y + 0.42, -0.9), mats["stone_pale"], Vector3.ZERO, "Sarcophagus")
	MeshKit.box(m, Vector3(2.45, 0.16, 1.25), Vector3(0, floor_y + 0.9, -0.9), mats["grave_stone"], Vector3.ZERO, "SarcophagusLid")
	MeshKit.capsule(m, 0.24, 1.6, Vector3(-0.15, floor_y + 1.2, -0.9), mats["stone_pale"], Vector3(0, 0, PI * 0.5), Vector3(1, 0.8, 0.8), "EffigyBody")
	MeshKit.sphere(m, 0.2, Vector3(0.88, floor_y + 1.24, -0.9), mats["stone_pale"], Vector3(1, 1.1, 0.9), Vector3.ZERO, 10, 5, "EffigyHead")
	# Gate bars across the portal.
	for i in range(11):
		var bx := -1.55 + float(i) * 0.31
		var bar_h := 3.3
		MeshKit.cyl(m, 0.026, 0.026, bar_h, Vector3(bx, floor_y + 1.65, 1.82), mats["iron"], Vector3.ZERO, 6, "GateBar")
		MeshKit.cone(m, 0.055, 0.22, Vector3(bx, floor_y + 3.42, 1.82), mats["iron"], Vector3.ZERO, 4, "GateSpear")
	for gy2 in [0.55, 1.75, 2.95]:
		MeshKit.box(m, Vector3(3.5, 0.07, 0.07), Vector3(0, floor_y + gy2, 1.9), mats["iron"], Vector3.ZERO, "GateRail")

	# Cold ghost-fire inside the tomb.
	var cold := OmniLight3D.new()
	cold.position = Vector3(0, floor_y + 2.2, 0.3)
	cold.light_color = Color(0.35, 0.52, 1.0)
	cold.light_energy = 1.55
	cold.omni_range = 6.5
	cold.omni_attenuation = 1.4
	m.add_child(cold)
	_register_flicker(cold, 1.55, 2.0)
	for cxp in [-1.35, 1.35]:
		MeshKit.sphere(m, 0.11, Vector3(cxp, floor_y + 0.2, 1.5), mats["glow_cold"], Vector3(1, 1.4, 1), Vector3.ZERO, 8, 4, "GhostCandle")
		MeshKit.cyl(m, 0.055, 0.07, 0.2, Vector3(cxp, floor_y + 0.1, 1.5), mats["candle_wax"], Vector3.ZERO, 7, "GhostCandleWax")


func _build_ruined_arch(parent: Node3D, pos: Vector3) -> void:
	var r := Node3D.new()
	r.name = "RuinedArch"
	r.position = pos
	r.rotation.y = -0.78
	parent.add_child(r)
	# Two massive piers.
	for side in [-1.0, 1.0]:
		MeshKit.box(r, Vector3(1.05, 4.1, 1.15), Vector3(side * 2.18, 2.05, 0), mats["stone"], Vector3.ZERO, "RuinPier")
		MeshKit.box(r, Vector3(1.32, 0.35, 1.42), Vector3(side * 2.18, 0.18, 0), mats["stone_pale"], Vector3.ZERO, "RuinPierBase")
		MeshKit.box(r, Vector3(1.3, 0.3, 1.4), Vector3(side * 2.18, 4.12, 0), mats["stone_pale"], Vector3.ZERO, "RuinPierCap")
		MeshKit.static_box(r, Vector3(1.1, 4.2, 1.2), Vector3(side * 2.18, 2.1, 0), Vector3.ZERO, "RuinPierCollider")
	var inner := MeshKit.pointed_arch(1.62, 2.3, 9)
	var outer := MeshKit.pointed_arch(2.12, 2.72, 9)
	MeshKit.extrude_polygon(r, MeshKit.arch_band_polygon(inner, outer), 1.15, Vector3(0, 4.24, 0), mats["stone"], Vector3.ZERO, "RuinArch")
	# Broken upper masonry clinging to the arch.
	MeshKit.box(r, Vector3(2.3, 1.45, 1.0), Vector3(-1.35, 6.05, 0), mats["stone_dark"], Vector3(0.04, 0, 0.12), "RuinWallChunkA")
	MeshKit.box(r, Vector3(1.1, 0.9, 0.95), Vector3(0.95, 5.55, 0), mats["stone"], Vector3(-0.06, 0.05, -0.2), "RuinWallChunkB")
	MeshKit.box(r, Vector3(0.85, 0.5, 0.8), Vector3(1.9, 5.05, 0.12), mats["stone_dark"], Vector3(0.2, 0.3, -0.4), "RuinWallChunkC")
	# Keystone crest.
	MeshKit.box(r, Vector3(0.45, 0.78, 1.35), Vector3(0, 6.65, 0), mats["stone_pale"], Vector3.ZERO, "RuinKeystone")
	# Fallen rubble and a broken sarcophagus lid.
	for i in range(7):
		var ang := rng.randf_range(0, TAU)
		var rad := rng.randf_range(1.2, 3.6)
		MeshKit.box(r, Vector3(rng.randf_range(0.35, 0.85), rng.randf_range(0.25, 0.55), rng.randf_range(0.35, 0.75)), Vector3(cos(ang) * rad, rng.randf_range(0.05, 0.22), absf(sin(ang)) * rad + 0.5), mats["stone"] if i % 2 == 0 else mats["stone_dark"], Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0, TAU), rng.randf_range(-0.3, 0.3)), "Rubble")
	MeshKit.box(r, Vector3(2.0, 0.22, 0.95), Vector3(0.4, 0.42, 0.9), mats["stone_pale"], Vector3(0.14, 0.35, -0.22), "FallenLid")
	# A shrine candle beneath the arch.
	_add_candle_cluster(r, Vector3(0.0, 0.0, 0.25), 3, 1.0, 4.5)


# ---------------------------------------------------------------------------
# Dead forest
# ---------------------------------------------------------------------------

func _grow_branch(trng: RandomNumberGenerator, start: Vector3, dir: Vector3, length: float, radius: float, depth: int, verts: PackedVector3Array, norms: PackedVector3Array, inds: PackedInt32Array) -> void:
	var segs: int = 4 if depth >= 3 else (3 if depth >= 1 else 2)
	var sides: int = 7 if depth >= 3 else (5 if depth >= 2 else 4)
	var p := start
	var d := dir.normalized()
	var r := radius
	var total_len := length
	for i in range(segs):
		# Gnarl: bend around a random perpendicular axis, with a slight reach for the sky.
		var rv := Vector3(trng.randf_range(-1.0, 1.0), trng.randf_range(-0.35, 0.35), trng.randf_range(-1.0, 1.0))
		var perp := d.cross(rv)
		if perp.length_squared() < 0.0001:
			perp = Vector3.RIGHT
		perp = perp.normalized()
		var bend := trng.randf_range(0.14, 0.42) * (0.8 if depth > 0 else 1.15)
		# Alternate bend direction a little so branches curl like claws.
		if i % 2 == 0 and depth <= 2:
			perp = -perp
		d = d.rotated(perp, bend)
		d = (d + Vector3(trng.randf_range(-0.06, 0.06), 0.10 + depth * 0.015, trng.randf_range(-0.06, 0.06))).normalized()
		var seg_len := total_len / float(segs) * trng.randf_range(0.86, 1.12)
		var q := p + d * seg_len
		var nr := r * (0.82 if depth > 0 else 0.76)
		MeshKit.append_tube(verts, norms, inds, p, q, r, nr, sides)
		# Occasional knot / burl.
		if depth >= 2 and trng.randf() < 0.26:
			var kdir := d.cross(Vector3(trng.randf_range(-1, 1), trng.randf_range(-0.2, 0.4), trng.randf_range(-1, 1))).normalized()
			MeshKit.append_tube(verts, norms, inds, p.lerp(q, 0.5), p.lerp(q, 0.5) + kdir * (0.28 + 0.26 * trng.randf()), r * 0.5, r * 0.12, 5)
		p = q
		r = nr

	if depth > 0:
		var child_count := 2
		if depth >= 2 and trng.randf() < 0.55:
			child_count = 3
		if depth == 1 and trng.randf() < 0.35:
			child_count = 3
		for c in range(child_count):
			var cd: Vector3
			var clen: float
			var crad: float
			if c == 0:
				# Leader continues roughly along the current direction.
				cd = d.rotated(d.cross(Vector3(trng.randf_range(-1, 1), trng.randf_range(-0.3, 0.3), trng.randf_range(-1, 1))).normalized(), trng.randf_range(0.18, 0.5))
				cd = (cd + Vector3(0, 0.10, 0)).normalized()
				clen = total_len * trng.randf_range(0.72, 0.86)
				crad = r * trng.randf_range(0.80, 0.90)
			else:
				var axis := d.cross(Vector3(trng.randf_range(-1, 1), trng.randf_range(-0.2, 0.5), trng.randf_range(-1, 1)))
				if axis.length_squared() < 0.001:
					axis = Vector3.RIGHT
				axis = axis.normalized()
				# Fork to alternating sides; angle opens wider near the tips.
				var ang := trng.randf_range(0.55, 1.02) + (0.15 if depth <= 2 else 0.0)
				if c % 2 == 0:
					ang = -ang
				cd = d.rotated(axis, ang)
				cd = (cd + Vector3(trng.randf_range(-0.12, 0.12), 0.16, trng.randf_range(-0.12, 0.12))).normalized()
				clen = total_len * trng.randf_range(0.60, 0.78) * (0.86 if c == 2 else 1.0)
				crad = r * trng.randf_range(0.54, 0.68)
			# Child branches spring from just below the parent tip.
			var back := maxf(clen * 0.06, 0.05)
			_grow_branch(trng, p - d * back, cd, clen, crad, depth - 1, verts, norms, inds)
	else:
		# Bare winter twigs at the tips.
		for t in range(2):
			var axis2 := d.cross(Vector3(trng.randf_range(-1, 1), trng.randf_range(-0.5, 0.5), trng.randf_range(-1, 1)))
			if axis2.length_squared() < 0.001:
				axis2 = Vector3.RIGHT
			var td := d.rotated(axis2.normalized(), trng.randf_range(0.45, 0.95) * (1.0 if t == 0 else -1.0))
			td = (td + Vector3(0, 0.12, 0)).normalized()
			var tl := total_len * trng.randf_range(0.45, 0.72)
			MeshKit.append_tube(verts, norms, inds, p, p + td * (tl * 0.55), r * 0.72, r * 0.36, 4)
			MeshKit.append_tube(verts, norms, inds, p + td * (tl * 0.55), p + td * tl + Vector3(0, tl * 0.1, 0), r * 0.36, 0.012, 4)


func _make_dead_tree(seed_val: int, base_len: float = 3.6, base_rad: float = 0.46, depth: int = 4, roots: bool = true) -> ArrayMesh:
	var trng := RandomNumberGenerator.new()
	trng.seed = seed_val
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var inds := PackedInt32Array()
	# Gnarled root buttresses.
	if roots:
		var root_n := trng.randi_range(4, 6)
		for i in range(root_n):
			var a := TAU * float(i) / float(root_n) + trng.randf_range(-0.3, 0.3)
			var out := Vector3(cos(a), 0, sin(a))
			var s := Vector3(0, 0.18, 0) + out * base_rad * 0.5
			var m := out * (base_rad * 2.4) + Vector3(0, -0.04, 0)
			var e := out * (base_rad * 4.2 + trng.randf_range(0.0, 0.8)) + Vector3(0, -0.36, 0)
			MeshKit.append_tube(verts, norms, inds, s, m, base_rad * 0.78, base_rad * 0.46, 6)
			MeshKit.append_tube(verts, norms, inds, m, e, base_rad * 0.46, 0.04, 5)
	# Leaning, twisted trunk.
	var lean := Vector3(trng.randf_range(-0.28, 0.28), 1.0, trng.randf_range(-0.28, 0.28)).normalized()
	_grow_branch(trng, Vector3(0, -0.35, 0), lean, base_len, base_rad, depth, verts, norms, inds)
	return MeshKit.mesh_from_arrays(verts, norms, inds)


func _build_forest() -> void:
	var forest := Node3D.new()
	forest.name = "DeadForest"
	root_nature.add_child(forest)
	var spots := [
		# x, z, scale
		[-14.6, 14.6, 1.00], [14.8, -8.6, 1.05], [-21.2, 5.2, 1.15], [21.6, -13.5, 1.12],
		[-24.6, 23.0, 1.22], [25.0, 14.2, 1.05], [-26.2, -16.2, 1.05], [25.8, -19.4, 1.00],
		[-11.8, 29.8, 1.08], [12.4, 30.6, 1.14], [-28.8, 1.4, 1.25], [30.4, 1.2, 1.26],
		[-31.5, -20.2, 1.15], [33.4, -12.6, 1.20], [-30.8, 29.4, 1.25], [31.8, 26.8, 1.30],
		[-9.0, -20.2, 0.82], [9.2, -20.0, 0.86], [-33.6, 12.0, 1.28], [34.2, 16.5, 1.22],
		[-21.5, 34.5, 1.15], [21.0, 35.2, 1.20], [4.2, 34.0, 0.95], [-4.6, 36.2, 1.05],
		[-29.5, -41.0, 1.22], [30.0, -43.0, 1.30], [-37.5, -31.0, 1.15], [38.0, -33.0, 1.18],
		[-24.0, -50.0, 1.15], [24.5, -52.0, 1.25],
	]
	var idx := 0
	for sp in spots:
		var x: float = sp[0] + rng.randf_range(-0.5, 0.5)
		var z: float = sp[1] + rng.randf_range(-0.5, 0.5)
		var sc: float = sp[2]
		var y := terrain_height(x, z)
		var depth := 4 if sc < 1.15 else 5
		var mesh := _make_dead_tree(9001 + idx * 37, rng.randf_range(3.2, 4.3) * sc, rng.randf_range(0.40, 0.53) * sc, depth, true)
		var mi := MeshInstance3D.new()
		mi.name = "DeadTree"
		mi.mesh = mesh
		mi.material_override = mats["bark"]
		mi.position = Vector3(x, y - 0.05, z)
		mi.rotation.y = rng.randf_range(0, TAU)
		forest.add_child(mi)
		# Collide with trees inside the playable valley.
		if absf(x) < 34.0 and z > -23.0 and z < 35.0:
			MeshKit.static_cylinder(forest, 0.62 * sc, 4.0, Vector3(x, y + 2.0, z), "TreeCollider")
		idx += 1

	# Low, leafless shrubs and brambles scattered through the graves.
	var shrub_spots := [
		[-7.6, 9.8, 0.42], [8.3, 3.8, 0.48], [-11.2, -12.8, 0.5], [7.2, -13.6, 0.4],
		[-9.0, 19.6, 0.44], [13.8, 19.0, 0.55], [-19.6, 11.4, 0.56], [20.8, 6.2, 0.52],
		[6.4, 17.0, 0.36], [-5.6, 1.2, 0.34],
	]
	var si := 0
	for sp2 in shrub_spots:
		var x2: float = sp2[0]
		var z2: float = sp2[1]
		var s2: float = sp2[2]
		var sm := _make_dead_tree(4400 + si * 13, 1.6 * s2, 0.10 * s2 + 0.04, 2, false)
		var smi := MeshInstance3D.new()
		smi.name = "DeadShrub"
		smi.mesh = sm
		smi.material_override = mats["bark"]
		smi.position = Vector3(x2, terrain_height(x2, z2), z2)
		smi.rotation.y = rng.randf_range(0, TAU)
		forest.add_child(smi)
		si += 1

	# A few mossy boulders around the clearing and ravine banks.
	var rock_spots := [
		[-5.6, 20.5, 0.7], [6.2, 21.8, 0.55], [-7.2, -17.2, 0.65], [6.6, -18.4, 0.6],
		[-8.6, -23.4, 0.95], [8.8, -23.0, 0.9], [-12.2, 6.0, 0.5], [12.8, 6.8, 0.45],
		[5.8, -34.4, 0.55], [-5.8, -34.2, 0.6], [-26.0, 16.2, 1.1], [27.8, -4.0, 1.0],
	]
	for rs in rock_spots:
		var rx: float = rs[0]
		var rz: float = rs[1]
		var rscale: float = rs[2]
		MeshKit.sphere(forest, 1.0 * rscale, Vector3(rx, terrain_height(rx, rz) + 0.15 * rscale, rz), mats["stone_dark"], Vector3(1.25, 0.7, 1.0) * rng.randf_range(0.85, 1.1), Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0, TAU), rng.randf_range(-0.2, 0.2)), 7, 4, "Boulder")


# ---------------------------------------------------------------------------
# Set-piece props: entrance gate, abandoned carriage, gargoyles
# ---------------------------------------------------------------------------

func _build_props() -> void:
	var p := Node3D.new()
	p.name = "SetPieces"
	root_props.add_child(p)
	_add_entrance_gate(p, 29.0)
	_add_carriage(p, Vector3(-8.8, terrain_height(-8.8, 5.8), 5.8))

	# Gargoyles perched on the cathedral parapet and stair newels.
	var base_y := PLATFORM_Y
	_add_gargoyle(root_arch, Vector3(-8.7, base_y + 16.4, FACADE_Z - 0.15), 0.95, false)
	_add_gargoyle(root_arch, Vector3(8.7, base_y + 16.4, FACADE_Z - 0.15), 0.95, true)
	_add_gargoyle(root_arch, Vector3(-5.2, base_y + 16.4, FACADE_Z - 0.15), 0.8, false)
	_add_gargoyle(root_arch, Vector3(5.2, base_y + 16.4, FACADE_Z - 0.15), 0.8, true)
	_add_gargoyle(root_props, Vector3(-4.05, 3.02, -33.95), 0.62, false)
	_add_gargoyle(root_props, Vector3(4.05, 3.02, -33.95), 0.62, true)

	# A red-glass votive stand near the beginning of the path.
	_add_brazier(root_props, Vector3(-4.1, terrain_height(-4.1, 22.8), 22.8), 2.6, 8.5, 0.9, "SpawnBrazierL")
	_add_brazier(root_props, Vector3(4.1, terrain_height(4.1, 22.8), 22.8), 2.6, 8.5, 0.9, "SpawnBrazierR")

	# Broken colonnettes on the ravine banks, half-swallowed by fog.
	for side in [-1.0, 1.0]:
		for cz in [-23.4, -34.2]:
			var bx: float = side * 6.3
			var by := terrain_height(bx, cz)
			MeshKit.box(p, Vector3(0.95, 0.35, 0.95), Vector3(bx, by + 0.15, cz), mats["stone_pale"], Vector3.ZERO, "RuinColumnBase")
			MeshKit.cyl(p, 0.28, 0.36, rng.randf_range(1.3, 2.4), Vector3(bx, by + 0.3 + 1.0, cz), mats["stone"], Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08)), 10, "RuinColumn")
			MeshKit.box(p, Vector3(0.86, 0.24, 0.86), Vector3(bx, by + 2.4, cz), mats["stone_pale"], Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0, 1), rng.randf_range(-0.12, 0.12)), "RuinColumnCap")


func _add_entrance_gate(parent: Node3D, z: float) -> void:
	var gate := Node3D.new()
	gate.name = "ProcessionalGate"
	gate.position = Vector3(0, 0, z)
	parent.add_child(gate)
	var pier_x := 4.95
	for side in [-1.0, 1.0]:
		var px: float = side * pier_x
		MeshKit.box(gate, Vector3(1.35, 0.45, 1.5), Vector3(px, 0.22, 0), mats["stone_dark"], Vector3.ZERO, "GatePlinth")
		MeshKit.box(gate, Vector3(1.12, 4.8, 1.16), Vector3(px, 2.62, 0), mats["stone"], Vector3.ZERO, "GatePier")
		MeshKit.box(gate, Vector3(1.32, 0.26, 1.36), Vector3(px, 3.4, 0), mats["stone_pale"], Vector3.ZERO, "GateBand")
		MeshKit.box(gate, Vector3(1.42, 0.34, 1.46), Vector3(px, 5.1, 0), mats["stone_pale"], Vector3.ZERO, "GateCap")
		MeshKit.box(gate, Vector3(1.62, 0.2, 1.66), Vector3(px, 5.36, 0), mats["stone_dark"], Vector3.ZERO, "GateCap2")
		MeshKit.cyl(gate, 0.46, 0.55, 0.8, Vector3(px, 5.86, 0), mats["stone"], Vector3.ZERO, 8, "GateTurret")
		MeshKit.cone(gate, 0.55, 1.9, Vector3(px, 7.2, 0), mats["stone_dark"], Vector3(0, PI * 0.25, 0), 4, "GateSpire")
		MeshKit.sphere(gate, 0.16, Vector3(px, 8.2, 0), mats["bronze"], Vector3(1, 1.25, 1), Vector3.ZERO, 8, 4, "GateFinial")
		MeshKit.static_box(gate, Vector3(1.3, 6.0, 1.4), Vector3(px, 3.0, 0), Vector3.ZERO, "GatePierCollider")
		# Broken straps and hinges where the gate leaves once hung.
		for hy in [1.2, 2.3, 3.4]:
			MeshKit.box(gate, Vector3(0.16, 0.12, 0.36), Vector3(side * (pier_x - 0.58), hy, 0.25), mats["iron"], Vector3.ZERO, "GateHinge")
		# Half-open iron leaf swinging outward.
		var leaf := Node3D.new()
		leaf.name = "GateLeaf"
		leaf.position = Vector3(side * (pier_x - 0.6), 0.0, 0.28)
		leaf.rotation.y = side * 1.86
		gate.add_child(leaf)
		var leaf_len := 3.7
		for ry in [0.55, 1.85, 3.25]:
			MeshKit.box(leaf, Vector3(leaf_len, 0.075, 0.075), Vector3(side * leaf_len * 0.5, ry, 0), mats["iron"], Vector3.ZERO, "LeafRail")
		var bars := 11
		for i in range(bars):
			var bx: float = side * (0.18 + float(i) * (leaf_len - 0.25) / float(bars - 1))
			MeshKit.box(leaf, Vector3(0.05, 3.55, 0.05), Vector3(bx, 1.86, 0), mats["iron"], Vector3.ZERO, "LeafBar")
			MeshKit.cone(leaf, 0.07, 0.34, Vector3(bx, 3.84, 0), mats["iron"], Vector3.ZERO, 4, "LeafSpear")
			MeshKit.sphere(leaf, 0.09, Vector3(bx, 1.85, 0), mats["bronze"], Vector3(1, 0.9, 0.65), Vector3.ZERO, 6, 3, "LeafBoss")

	# Pointed wrought-iron arch spanning the piers.
	var inner := MeshKit.pointed_arch(4.75, 2.1, 9)
	var outer := MeshKit.pointed_arch(5.15, 2.38, 9)
	MeshKit.extrude_polygon(gate, MeshKit.arch_band_polygon(inner, outer), 0.42, Vector3(0, 5.45, 0), mats["iron"], Vector3.ZERO, "GateOverheadArch")
	# Decorative scrollwork inside the arch.
	for side in [-1.0, 1.0]:
		MeshKit.torus(gate, 0.34, 0.44, Vector3(side * 2.25, 6.2, 0.0), mats["iron"], Vector3(PI * 0.5, 0, 0), 20, 6, "GateScrollA")
		MeshKit.torus(gate, 0.22, 0.31, Vector3(side * 3.25, 5.95, 0.0), mats["iron"], Vector3(PI * 0.5, 0, 0), 16, 6, "GateScrollB")
		MeshKit.box(gate, Vector3(0.09, 2.4, 0.09), Vector3(side * 1.15, 6.05, 0), mats["iron"], Vector3(0, 0, side * 0.22), "GateScrollStem")
	MeshKit.torus(gate, 0.52, 0.66, Vector3(0, 7.62, 0), mats["bronze"], Vector3(PI * 0.5, 0, 0), 24, 6, "GateCrestRing")
	MeshKit.box(gate, Vector3(0.11, 0.86, 0.1), Vector3(0, 7.62, 0), mats["bronze"], Vector3.ZERO, "GateCrestV")
	MeshKit.box(gate, Vector3(0.55, 0.11, 0.1), Vector3(0, 7.72, 0), mats["bronze"], Vector3.ZERO, "GateCrestH")
	# Lantern hanging from the apex.
	MeshKit.cyl(gate, 0.018, 0.018, 0.95, Vector3(0, 7.05, 0), mats["iron"], Vector3.ZERO, 5, "GateChain")
	MeshKit.box(gate, Vector3(0.27, 0.42, 0.27), Vector3(0, 6.45, 0), mats["glow_amber"], Vector3.ZERO, "GateLanternGlass")
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			MeshKit.box(gate, Vector3(0.035, 0.52, 0.035), Vector3(cx * 0.155, 6.45, cz * 0.155), mats["iron"], Vector3.ZERO, "GateLanternBar")
	MeshKit.box(gate, Vector3(0.38, 0.07, 0.38), Vector3(0, 6.2, 0), mats["iron"], Vector3.ZERO, "GateLanternBase")
	MeshKit.cone(gate, 0.34, 0.36, Vector3(0, 6.82, 0), mats["iron"], Vector3.ZERO, 6, "GateLanternRoof")
	var gl := OmniLight3D.new()
	gl.position = Vector3(0, 6.2, 0.25)
	gl.light_color = Color(1.0, 0.55, 0.25)
	gl.light_energy = 2.3
	gl.omni_range = 11.0
	gl.omni_attenuation = 1.3
	gate.add_child(gl)
	_register_flicker(gl, 2.3, 4.4)


func _add_carriage(parent: Node3D, pos: Vector3) -> void:
	var car := Node3D.new()
	car.name = "AbandonedCarriage"
	car.position = pos
	car.rotation = Vector3(0.03, 0.56, -0.045)
	parent.add_child(car)
	# Body and roof.
	MeshKit.box(car, Vector3(1.72, 1.55, 2.2), Vector3(0, 1.62, -0.1), mats["wood"], Vector3.ZERO, "Cabin")
	MeshKit.box(car, Vector3(1.84, 0.16, 2.34), Vector3(0, 0.87, -0.1), mats["iron"], Vector3.ZERO, "Chassis")
	MeshKit.cyl(car, 0.92, 0.92, 2.3, Vector3(0, 2.4, -0.1), mats["stone_dark"], Vector3(PI * 0.5, 0, 0), 14, "CarriageRoof")
	MeshKit.box(car, Vector3(1.88, 0.12, 2.38), Vector3(0, 2.36, -0.1), mats["roof"], Vector3.ZERO, "RoofBand")
	# Gilded trim and corner posts.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshKit.box(car, Vector3(0.09, 1.6, 0.09), Vector3(sx * 0.86, 1.64, -0.1 + sz * 1.1), mats["bronze"], Vector3.ZERO, "CabinPost")
		MeshKit.box(car, Vector3(0.04, 0.06, 2.2), Vector3(sx * 0.875, 2.34, -0.1), mats["bronze"], Vector3.ZERO, "CabinTrimTop")
		MeshKit.box(car, Vector3(0.04, 0.06, 2.2), Vector3(sx * 0.875, 0.94, -0.1), mats["bronze"], Vector3.ZERO, "CabinTrimBottom")
	# Side windows glowing dimly through dirty glass.
	for sx in [-1.0, 1.0]:
		MeshKit.box(car, Vector3(0.035, 0.62, 0.72), Vector3(sx * 0.87, 1.82, -0.42), mats["glass_amber"], Vector3.ZERO, "CarriageWindowRear")
		MeshKit.box(car, Vector3(0.035, 0.62, 0.56), Vector3(sx * 0.87, 1.82, 0.48), mats["glass_dim"], Vector3.ZERO, "CarriageWindowFront")
	# Front driving bench, footboard and shafts for two (absent) horses.
	MeshKit.box(car, Vector3(1.6, 0.22, 0.72), Vector3(0, 1.52, 1.38), mats["wood"], Vector3.ZERO, "DriverBench")
	MeshKit.box(car, Vector3(1.72, 0.62, 0.16), Vector3(0, 1.86, 1.04), mats["wood_light"], Vector3.ZERO, "BenchBack")
	MeshKit.box(car, Vector3(1.48, 0.34, 1.1), Vector3(0, 0.98, 1.64), mats["wood"], Vector3(0.12, 0, 0), "Footboard")
	for sx in [-1.0, 1.0]:
		MeshKit.box(car, Vector3(0.085, 0.095, 2.35), Vector3(sx * 0.48, 1.08, 2.74), mats["wood_light"], Vector3(-0.07, 0, 0), "CarriageShaft")
	MeshKit.box(car, Vector3(1.06, 0.085, 0.085), Vector3(0, 1.15, 3.72), mats["iron"], Vector3.ZERO, "ShaftCrossbar")
	# Whip and lantern hooks.
	MeshKit.cyl(car, 0.035, 0.045, 1.3, Vector3(-0.62, 2.2, 1.35), mats["wood_light"], Vector3(0.35, 0, 0.2), 6, "WhipHandle")
	# Luggage trunk strapped to the back.
	MeshKit.box(car, Vector3(1.2, 0.55, 0.52), Vector3(0.05, 1.2, -1.45), mats["wood_light"], Vector3(0.05, 0.08, 0.04), "LuggageTrunk")
	MeshKit.box(car, Vector3(0.1, 0.58, 0.55), Vector3(-0.28, 1.2, -1.45), mats["iron"], Vector3(0.05, 0.08, 0.04), "TrunkStrapA")
	MeshKit.box(car, Vector3(0.1, 0.58, 0.55), Vector3(0.38, 1.2, -1.45), mats["iron"], Vector3(0.05, 0.08, 0.04), "TrunkStrapB")

	# Wheels: two tall rear wheels, two smaller front wheels.
	var wheels := [[-0.98, 0.74, -0.86, 0.74], [0.98, 0.74, -0.86, 0.74], [-0.93, 0.58, 1.16, 0.58], [0.93, 0.58, 1.16, 0.58]]
	for w in wheels:
		var wx: float = w[0]
		var wy: float = w[1]
		var wz: float = w[2]
		var wr: float = w[3]
		var wheel := Node3D.new()
		wheel.name = "CarriageWheel"
		wheel.position = Vector3(wx, wy, wz)
		car.add_child(wheel)
		# Torus wheel rim with axis along X.
		MeshKit.torus(wheel, wr - 0.075, wr + 0.015, Vector3.ZERO, mats["wood_light"], Vector3(0, 0, PI * 0.5), 24, 8, "WheelRim")
		MeshKit.torus(wheel, wr - 0.17, wr - 0.07, Vector3(0, 0, 0), mats["iron"], Vector3(0, 0, PI * 0.5), 24, 6, "WheelTyre")
		for k in range(10):
			var a := TAU * float(k) / 10.0
			MeshKit.box(wheel, Vector3(0.055, wr * 1.82, 0.065), Vector3.ZERO, mats["wood_light"], Vector3(a, 0, 0), "WheelSpoke")
		MeshKit.cyl(wheel, 0.15, 0.15, 0.24, Vector3.ZERO, mats["iron"], Vector3(0, 0, PI * 0.5), 10, "WheelHub")
		MeshKit.sphere(wheel, 0.11, Vector3(signf(wx) * 0.14, 0, 0), mats["bronze"], Vector3(0.65, 1, 1), Vector3.ZERO, 8, 4, "WheelHubCap")

	# Faded lanterns still burning at the front corners.
	for sx in [-1.0, 1.0]:
		var lx: float = sx * 0.94
		var lz := 1.22
		var ly := 2.15
		MeshKit.box(car, Vector3(0.045, 0.04, 1.0), Vector3(lx, 2.56, lz - 0.34), mats["iron"], Vector3.ZERO, "LanternBracket")
		MeshKit.cyl(car, 0.012, 0.012, 0.24, Vector3(lx, 2.44, lz), mats["iron"], Vector3.ZERO, 5, "CarriageLanternChain")
		MeshKit.box(car, Vector3(0.18, 0.27, 0.18), Vector3(lx, ly, lz), mats["glow_amber"], Vector3.ZERO, "CarriageLanternGlass")
		MeshKit.cone(car, 0.16, 0.17, Vector3(lx, ly + 0.22, lz), mats["iron"], Vector3.ZERO, 6, "CarriageLanternCap")
		MeshKit.box(car, Vector3(0.23, 0.045, 0.23), Vector3(lx, ly - 0.16, lz), mats["iron"], Vector3.ZERO, "CarriageLanternBase")
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				MeshKit.box(car, Vector3(0.025, 0.3, 0.025), Vector3(lx + cx * 0.1, ly, lz + cz * 0.1), mats["iron"], Vector3.ZERO, "CarriageLanternBar")
		var cl := OmniLight3D.new()
		cl.position = Vector3(lx, ly, lz + 0.08)
		cl.light_color = Color(1.0, 0.52, 0.24)
		cl.light_energy = 1.65
		cl.omni_range = 6.0
		cl.omni_attenuation = 1.6
		car.add_child(cl)
		_register_flicker(cl, 1.65, 5.2)
	MeshKit.static_box(car, Vector3(2.15, 2.4, 3.2), Vector3(0, 1.4, 0.25), Vector3.ZERO, "CarriageCollider")


func _add_gargoyle(parent: Node3D, pos: Vector3, scl: float, flip: bool) -> void:
	var g := Node3D.new()
	g.name = "Gargoyle"
	g.position = pos
	g.scale = Vector3(-scl if flip else scl, scl, scl)
	parent.add_child(g)
	# Crouching body, haunches and chest.
	MeshKit.sphere(g, 0.30, Vector3(0, 0.38, -0.12), mats["stone_dark"], Vector3(1.0, 1.1, 1.35), Vector3(0.25, 0, 0), 9, 5, "Haunches")
	MeshKit.capsule(g, 0.2, 0.72, Vector3(0, 0.62, 0.12), mats["stone_dark"], Vector3(-0.55, 0, 0), Vector3(1.1, 1.0, 0.9), "Torso")
	MeshKit.sphere(g, 0.2, Vector3(0, 0.82, 0.34), mats["stone_dark"], Vector3(1.0, 0.95, 1.1), Vector3.ZERO, 8, 5, "Head")
	# Snout, brow ridge, horns and pointed ears.
	MeshKit.box(g, Vector3(0.2, 0.13, 0.24), Vector3(0, 0.76, 0.52), mats["stone_dark"], Vector3(0.15, 0, 0), "Snout")
	MeshKit.box(g, Vector3(0.34, 0.07, 0.14), Vector3(0, 0.9, 0.42), mats["stone_dark"], Vector3(0.25, 0, 0), "Brow")
	for sx in [-1.0, 1.0]:
		MeshKit.cone(g, 0.06, 0.34, Vector3(sx * 0.14, 1.03, 0.25), mats["stone_dark"], Vector3(-0.55, 0, sx * -0.45), 6, "Horn")
		MeshKit.cone(g, 0.055, 0.24, Vector3(sx * 0.21, 0.92, 0.27), mats["stone_dark"], Vector3(-0.1, 0, sx * -1.0), 5, "Ear")
		MeshKit.sphere(g, 0.035, Vector3(sx * 0.09, 0.85, 0.5), mats["glow_crimson"], Vector3.ONE, Vector3.ZERO, 6, 3, "GargoyleEye")
		# Forelegs gripping the ledge.
		MeshKit.capsule(g, 0.085, 0.55, Vector3(sx * 0.22, 0.42, 0.38), mats["stone_dark"], Vector3(-0.25, 0, sx * 0.1), Vector3.ONE, "Foreleg")
		MeshKit.box(g, Vector3(0.18, 0.09, 0.3), Vector3(sx * 0.23, 0.2, 0.53), mats["stone_dark"], Vector3.ZERO, "Paw")
		# Bat-like wings.
		MeshKit.box(g, Vector3(0.06, 0.72, 0.95), Vector3(sx * 0.3, 0.82, -0.38), mats["stone_dark"], Vector3(0.35, sx * -0.55, sx * 0.42), "WingUpper")
		MeshKit.box(g, Vector3(0.055, 0.62, 0.58), Vector3(sx * 0.48, 0.5, -0.55), mats["stone_dark"], Vector3(0.42, sx * -0.58, sx * 0.82), "WingLower")
		MeshKit.cone(g, 0.05, 0.55, Vector3(sx * 0.2, 1.25, -0.14), mats["stone_dark"], Vector3(-0.2, 0, sx * 0.28), 5, "WingClaw")
	# Curled tail.
	var tv := PackedVector3Array()
	var tn := PackedVector3Array()
	var ti := PackedInt32Array()
	MeshKit.append_tube(tv, tn, ti, Vector3(0, 0.35, -0.48), Vector3(0.16, 0.22, -0.8), 0.085, 0.06, 5)
	MeshKit.append_tube(tv, tn, ti, Vector3(0.16, 0.22, -0.8), Vector3(0.34, 0.42, -0.92), 0.06, 0.035, 5)
	MeshKit.append_tube(tv, tn, ti, Vector3(0.34, 0.42, -0.92), Vector3(0.44, 0.7, -0.82), 0.035, 0.012, 4)
	var tail := MeshInstance3D.new()
	tail.name = "Tail"
	tail.mesh = MeshKit.mesh_from_arrays(tv, tn, ti)
	tail.material_override = mats["stone_dark"]
	g.add_child(tail)


# ---------------------------------------------------------------------------
# Drifting ash, embers and fireflies
# ---------------------------------------------------------------------------

func _make_drift_particles(parent: Node3D, pos: Vector3, extents: Vector3, amount: int, lifetime: float, scale_min: float, scale_max: float, colors: Array, offsets: Array, additive: bool, vel_min: float, vel_max: float, gravity: Vector3, nm: String = "Drift") -> CPUParticles3D:
	if additive:
		if not mats.has("additive_particle_mat"):
			mats["additive_particle_mat"] = _glow_particle_material(true, true)
	else:
		if not mats.has("ash_particle_mat"):
			mats["ash_particle_mat"] = _glow_particle_material(false, true)
	var p := CPUParticles3D.new()
	p.name = nm
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.randomness = 0.85
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(0.25, -0.2, 0.35)
	p.spread = 160.0
	p.gravity = gravity
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	p.damping_min = 0.05
	p.damping_max = 0.2
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = scale_min
	p.scale_amount_max = scale_max
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.25))
	curve.add_point(Vector2(0.15, 1.0))
	curve.add_point(Vector2(0.85, 1.0))
	curve.add_point(Vector2(1.0, 0.15))
	p.scale_amount_curve = curve
	p.color_ramp = _make_particle_color(colors, offsets)
	p.mesh = _particle_mesh(1.0)
	p.material_override = mats["additive_particle_mat"] if additive else mats["ash_particle_mat"]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func _build_atmosphere() -> void:
	var fx := Node3D.new()
	fx.name = "ParticleFX"
	root_fx.add_child(fx)
	# Drifting pale ash across the graveyard.
	_make_drift_particles(fx, Vector3(0, 4.5, 4.0), Vector3(24, 4.5, 24), 170, 16.0, 0.025, 0.085,
		[Color(0.78, 0.74, 0.92, 0.0), Color(0.85, 0.80, 0.95, 0.55), Color(0.9, 0.8, 0.9, 0.45), Color(0.7, 0.6, 0.85, 0.0)],
		[0.0, 0.18, 0.8, 1.0], false, 0.08, 0.42, Vector3(0.10, -0.11, 0.14), "DriftingAsh")
	# Glowing embers / corpse-fire wisps rising around the graves.
	_make_drift_particles(fx, Vector3(0, 1.8, 2.0), Vector3(18, 1.5, 20), 52, 9.0, 0.045, 0.13,
		[Color(1.0, 0.65, 0.25, 0.0), Color(1.0, 0.55, 0.20, 0.9), Color(1.0, 0.32, 0.10, 0.7), Color(0.8, 0.12, 0.05, 0.0)],
		[0.0, 0.18, 0.65, 1.0], true, 0.18, 0.65, Vector3(0.02, 0.16, 0.04), "RisingEmbers")
	# Cold motes hovering above the ravine.
	_make_drift_particles(fx, Vector3(0, -0.6, RAVINE_Z), Vector3(18, 1.8, 5.0), 46, 11.0, 0.04, 0.11,
		[Color(0.45, 0.62, 1.0, 0.0), Color(0.55, 0.72, 1.0, 0.8), Color(0.5, 0.45, 1.0, 0.55), Color(0.4, 0.3, 0.8, 0.0)],
		[0.0, 0.2, 0.7, 1.0], true, 0.12, 0.4, Vector3(0.0, -0.08, 0.02), "RavineMotes")
	# Embers drifting up from the cathedral braziers and rose window.
	_make_drift_particles(fx, Vector3(0, 6.5, -42.5), Vector3(8, 4.0, 4.0), 56, 12.0, 0.04, 0.12,
		[Color(1.0, 0.4, 0.15, 0.0), Color(1.0, 0.35, 0.12, 0.8), Color(0.95, 0.15, 0.08, 0.55), Color(0.6, 0.05, 0.05, 0.0)],
		[0.0, 0.2, 0.75, 1.0], true, 0.15, 0.55, Vector3(0.03, 0.3, 0.06), "CathedralEmbers")
