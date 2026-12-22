class_name DesertBuilder
extends Node3D
## The Pale Shore: a second, self-contained chapter built at its own offset far
## from Chaythe. Pale wind-combed dunes under a dark teal-to-black sky, a huge
## tilted ark beached with torn white sails, thin poles crowned with crow
## ornaments, half-buried boats and rocks, a dark mounted figure, and a ruined
## sanctuary where a lone wanderer waits. Everything is procedural.

const HALF := 48.0
const SIZE := 97
const SPAWN_LOCAL := Vector3(0.0, 0.0, 30.0)
const ARK_LOCAL := Vector3(-25.0, 0.0, -24.0)
const ARK_YAW := 0.42
const RUIN_POS := Vector3(8.0, 0.0, -39.0)
const RUIN_FLOOR_Y := 0.72
const NPC_LOCAL := Vector3(8.0, 0.72, -42.0)
const HORSE_LOCAL := Vector3(15.5, 0.0, 7.5)
## The Vigil Flame: the Pale Shore's central shrine checkpoint on the pilgrim
## road, where the looping east and west ruin routes part.
const CHECKPOINT_LOCAL := Vector3(-3.0, 0.0, -11.5)
const SCORPION_SPOTS := [
	Vector3(-4.6, 0.0, 13.0),
	Vector3(-5.4, 0.0, -1.5),
	Vector3(8.2, 0.0, -20.5),
	Vector3(-13.0, 0.0, -24.0),
]
const POLE_Z := [25.0, 16.0, 7.0, -2.0, -11.0, -20.0, -28.0, -33.0]
## The two looping branch routes out of the Vigil Flame hub: an eastern loop
## that passes the Skyward Ruin's foot and rejoins the pilgrim road, and a
## western loop that circles behind the ark to the ruin's flank. Flattened into
## the dunes so both read as walkable Dark Souls-style shortcuts.
const BRANCH_EAST := [
	Vector2(-3.0, -11.5), Vector2(4.0, -13.0), Vector2(10.0, -17.0),
	Vector2(15.0, -23.0), Vector2(19.0, -28.6),
]
const BRANCH_EAST_RETURN := [
	Vector2(10.0, -17.0), Vector2(14.0, -10.0), Vector2(10.0, -2.0), Vector2(-4.5, -2.0),
]
const BRANCH_WEST := [
	Vector2(-3.0, -11.5), Vector2(-9.0, -14.0), Vector2(-13.0, -21.0),
	Vector2(-10.0, -29.0), Vector2(-1.0, -33.0), Vector2(4.0, -33.0),
]
const BRANCH_WEST_RETURN := [
	Vector2(-9.0, -14.0), Vector2(-9.0, -7.0), Vector2(-4.5, -4.0),
]
## The Skyward Ruin: alternating landings that zigzag up from the sanctuary's
## east flank into the sky. Each landing is a solid stone slab (`size` square,
## `top` = walking surface height in local space) linked by the ramps below.
const SKY_TIERS := [
	{"pos": Vector2(19.0, -31.5), "top": 0.72, "size": 4.6},
	{"pos": Vector2(19.0, -42.8), "top": 4.72, "size": 4.2},
	{"pos": Vector2(32.0, -42.8), "top": 8.72, "size": 4.2},
	{"pos": Vector2(32.0, -28.8), "top": 12.72, "size": 4.2},
	{"pos": Vector2(19.0, -28.8), "top": 16.72, "size": 4.8},
	{"pos": Vector2(19.0, -15.0), "top": 20.72, "size": 4.4},
	{"pos": Vector2(5.0, -15.0), "top": 24.72, "size": 5.2},
	{"pos": Vector2(9.5, -1.0), "top": 28.72, "size": 4.4},
]
const SUMMIT_LOCAL := Vector2(-3.0, -1.0)
const SUMMIT_TOP_Y := 32.72
const SUMMIT_SIZE := 10.0
const SKY_TIER_THICKNESS := 0.5
const SKY_RAMP_WIDTH := 2.6

var mats: Dictionary = {}
var height_noise := FastNoiseLite.new()
var detail_noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var sand_mat: ShaderMaterial
var root_terrain: Node3D
var root_ark: Node3D
var root_ruin: Node3D
var root_sky: Node3D
var root_hub: Node3D
var root_props: Node3D
var root_fx: Node3D
var npc: Node3D
var npc_body: Node3D
var ruin_brazier_light: OmniLight3D
var ark_lantern_light: OmniLight3D
var checkpoint_light: OmniLight3D
var summit_light: OmniLight3D
var _flicker: Array = []
var _pennants: Array = []
var _env: Environment
var _active := false
var _t := 0.0


func _ready() -> void:
	build()


func build() -> void:
	rng.seed = 9021
	_init_noise()
	_make_materials()
	root_terrain = _group("DuneTerrain")
	root_ark = _group("BeachedArk")
	root_ruin = _group("Ruin")
	root_sky = _group("SkywardRuin")
	root_hub = _group("VigilHub")
	root_props = _group("DesertProps")
	root_fx = _group("DesertAtmosphere")
	_build_environment()
	_build_lighting()
	_build_terrain()
	_build_ark()
	_build_ruin()
	_build_sky_ruin()
	_build_vigil_shrine()
	_build_hub_routes()
	_build_npc()
	_build_horse_and_rider()
	_build_poles()
	_build_boats_and_rocks()
	_build_bounds()
	set_active(false)


func _group(nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	add_child(n)
	return n


func _init_noise() -> void:
	height_noise.seed = 4127
	height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	height_noise.frequency = 0.026
	height_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	height_noise.fractal_octaves = 3
	detail_noise.seed = 7331
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	detail_noise.frequency = 0.075
	detail_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	detail_noise.fractal_octaves = 3


func _shader_mat(path: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _std(albedo: Color, roughness: float = 0.85, metallic: float = 0.0, emission: Color = Color.BLACK, emission_energy: float = 0.0, cull_disabled: bool = false) -> StandardMaterial3D:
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


func _mat(name: String, albedo: Color, roughness: float = 0.85, metallic: float = 0.0, emission: Color = Color.BLACK, emission_energy: float = 0.0, cull_disabled: bool = false) -> StandardMaterial3D:
	var m := _std(albedo, roughness, metallic, emission, emission_energy, cull_disabled)
	mats[name] = m
	return m


func _make_materials() -> void:
	sand_mat = _shader_mat("res://shaders/desert_sand.gdshader", {})
	mats["sand"] = sand_mat
	mats["sand_plain"] = _std(Color(0.74, 0.67, 0.54), 0.96)
	mats["ruin"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.58, 0.54, 0.47), "stone_color_dark": Color(0.24, 0.22, 0.21),
		"moss_color": Color(0.36, 0.35, 0.29), "rim_tint": Color(0.55, 0.60, 0.55),
		"pattern_scale": 0.42, "moss_amount": 0.35, "block_lines": 0.58,
	})
	mats["ruin_pale"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.70, 0.66, 0.58), "stone_color_dark": Color(0.32, 0.30, 0.27),
		"moss_color": Color(0.42, 0.40, 0.33), "rim_tint": Color(0.62, 0.66, 0.60),
		"pattern_scale": 0.55, "moss_amount": 0.22, "block_lines": 0.30,
	})
	mats["rock"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.40, 0.36, 0.31), "stone_color_dark": Color(0.17, 0.15, 0.14),
		"moss_color": Color(0.30, 0.30, 0.27), "rim_tint": Color(0.48, 0.54, 0.52),
		"pattern_scale": 0.7, "moss_amount": 0.12, "block_lines": 0.0, "roughness_base": 0.94,
	})
	mats["wood_dark"] = _mat("wood_dark", Color(0.115, 0.082, 0.062), 0.88)
	mats["wood_mid"] = _mat("wood_mid", Color(0.205, 0.152, 0.105), 0.86)
	mats["wood_black"] = _mat("wood_black", Color(0.048, 0.040, 0.036), 0.9)
	mats["wood_inner"] = _mat("wood_inner", Color(0.032, 0.028, 0.028), 0.92)
	mats["sail"] = _mat("sail", Color(0.84, 0.81, 0.73), 0.96, 0.0, Color(0.10, 0.12, 0.12), 0.12, true)
	mats["sail_dim"] = _mat("sail_dim", Color(0.62, 0.61, 0.56), 0.96, 0.0, Color.BLACK, 0.0, true)
	mats["rope"] = _mat("rope", Color(0.15, 0.125, 0.10), 0.9)
	mats["iron"] = _mat("iron", Color(0.09, 0.09, 0.10), 0.55, 0.65)
	mats["iron_rust"] = _mat("iron_rust", Color(0.20, 0.13, 0.10), 0.72, 0.35)
	mats["window_warm"] = _mat("window_warm", Color(0.9, 0.6, 0.3), 0.5, 0.0, Color(1.0, 0.62, 0.28), 2.4)
	mats["ember"] = _mat("ember", Color(0.9, 0.42, 0.18), 0.5, 0.0, Color(1.0, 0.45, 0.16), 3.6)
	mats["pennant"] = _mat("pennant", Color(0.38, 0.075, 0.07), 0.92, 0.0, Color.BLACK, 0.0, true)
	mats["crow"] = _mat("crow", Color(0.028, 0.030, 0.036), 0.72)
	mats["crow_beak"] = _mat("crow_beak", Color(0.10, 0.095, 0.09), 0.55)
	mats["horse"] = _mat("horse", Color(0.030, 0.028, 0.034), 0.84)
	mats["horse_mane"] = _mat("horse_mane", Color(0.016, 0.016, 0.020), 0.92)
	mats["leather"] = _mat("leather", Color(0.13, 0.085, 0.06), 0.78)
	mats["cloak"] = _mat("cloak", Color(0.060, 0.062, 0.075), 0.95, 0.0, Color.BLACK, 0.0, true)
	mats["cloak_trim"] = _mat("cloak_trim", Color(0.16, 0.105, 0.10), 0.9, 0.0, Color.BLACK, 0.0, true)
	mats["npc_skin"] = _mat("npc_skin", Color(0.56, 0.47, 0.40), 0.8)
	mats["npc_robe"] = _mat("npc_robe", Color(0.20, 0.19, 0.17), 0.95, 0.0, Color.BLACK, 0.0, true)
	mats["npc_robe_l"] = _mat("npc_robe_l", Color(0.31, 0.28, 0.23), 0.95)
	mats["npc_hair"] = _mat("npc_hair", Color(0.12, 0.10, 0.09), 0.9)
	mats["lantern_glass"] = _mat("lantern_glass", Color(0.95, 0.78, 0.45), 0.35, 0.0, Color(1.0, 0.70, 0.34), 2.8)
	mats["ash"] = _mat("ash", Color(0.19, 0.17, 0.17), 0.98)
	mats["flame_crimson"] = _mat("flame_crimson", Color(0.90, 0.16, 0.14), 0.4, 0.0, Color(1.0, 0.16, 0.12), 4.6)
	mats["flame_core"] = _mat("flame_core", Color(1.0, 0.72, 0.36), 0.35, 0.0, Color(1.0, 0.62, 0.28), 5.2)
	mats["sky_stone"] = _shader_mat("res://shaders/stone.gdshader", {
		"stone_color": Color(0.62, 0.61, 0.57), "stone_color_dark": Color(0.25, 0.25, 0.26),
		"moss_color": Color(0.40, 0.42, 0.39), "rim_tint": Color(0.60, 0.68, 0.70),
		"pattern_scale": 0.5, "moss_amount": 0.18, "block_lines": 0.42,
	})


# ---------------------------------------------------------------------------
# Environment, sky & lighting
# ---------------------------------------------------------------------------

func _build_environment() -> void:
	sky_mat = _shader_mat("res://shaders/desert_sky.gdshader", {})
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.44, 0.54, 0.56)
	env.ambient_light_energy = 0.86
	env.ambient_light_sky_contribution = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 1.32

	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.95
	env.glow_bloom = 0.06
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.15
	env.glow_hdr_scale = 2.0
	for i in range(7):
		env.set_glow_level(i, [0.0, 0.2, 0.7, 1.0, 0.7, 0.4, 0.15][i])

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.36, 0.46, 0.46)
	env.fog_light_energy = 0.96
	env.fog_sun_scatter = 0.2
	env.fog_density = 0.0082
	env.fog_aerial_perspective = 0.45
	env.fog_sky_affect = 0.14
	env.fog_height = 6.0
	env.fog_height_density = 0.02

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 0.95

	_env = env
	world_env = WorldEnvironment.new()
	world_env.name = "DesertEnvironment"
	world_env.environment = env
	root_fx.add_child(world_env)


func _build_lighting() -> void:
	# A low, pale, hazy sun behind the hunter's right shoulder.
	var to_sun := Vector3(0.46, 0.50, 0.58).normalized()
	sun = DirectionalLight3D.new()
	sun.name = "PaleSun"
	sun.light_color = Color(1.0, 0.95, 0.84)
	sun.light_energy = 1.72
	sun.light_specular = 0.55
	sun.shadow_enabled = true
	sun.shadow_bias = 0.055
	sun.shadow_normal_bias = 1.8
	sun.shadow_blur = 1.9
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_fade_start = 1.0
	sun.directional_shadow_pancake_size = 46.0
	sun.transform = Transform3D(Basis.looking_at(-to_sun, Vector3.UP), Vector3(0, 28, 0))
	root_fx.add_child(sun)

	# Cool teal sky fill from the opposite side so shadowed dunes stay readable.
	var fill := DirectionalLight3D.new()
	fill.name = "TealSkyFill"
	fill.light_color = Color(0.48, 0.66, 0.72)
	fill.light_energy = 0.46
	fill.light_specular = 0.2
	fill.shadow_enabled = false
	fill.transform = Transform3D(Basis.looking_at(Vector3(-0.46, -0.55, -0.58).normalized(), Vector3.UP), Vector3(0, 22, 0))
	root_fx.add_child(fill)

	# Faint warm horizon kick from the direction of the ark, catching the tents
	# and sail cloth.
	var kick := DirectionalLight3D.new()
	kick.name = "HorizonKick"
	kick.light_color = Color(0.92, 0.86, 0.72)
	kick.light_energy = 0.26
	kick.light_specular = 0.15
	kick.shadow_enabled = false
	kick.transform = Transform3D(Basis.looking_at(Vector3(-0.72, -0.26, 0.42).normalized(), Vector3.UP), Vector3(0, 20, 0))
	root_fx.add_child(kick)


func set_active(on: bool) -> void:
	_active = on
	visible = on
	if world_env != null:
		world_env.environment = _env if on else null
	if sun != null:
		sun.visible = on


func is_active() -> bool:
	return _active


# ---------------------------------------------------------------------------
# Dunes
# ---------------------------------------------------------------------------

## Centre-line of the pilgrim route winding from the spawn to the ruin.
func path_x(z: float) -> float:
	return sin((z - 30.0) * 0.06) * 5.0


## Shortest horizontal distance from (x,z) to a polyline of 2D points.
func _polyline_distance(x: float, z: float, pts: Array) -> float:
	var p := Vector2(x, z)
	var best := INF
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab := b - a
		var denom := ab.length_squared()
		var t := 0.0 if denom < 0.0001 else clampf((p - a).dot(ab) / denom, 0.0, 1.0)
		var closest := a + ab * t
		best = minf(best, p.distance_to(closest))
	return best


## Distance to the nearest branch loop route out of the Vigil Flame hub.
func branch_distance(x: float, z: float) -> float:
	var d := _polyline_distance(x, z, BRANCH_EAST)
	d = minf(d, _polyline_distance(x, z, BRANCH_EAST_RETURN))
	d = minf(d, _polyline_distance(x, z, BRANCH_WEST))
	d = minf(d, _polyline_distance(x, z, BRANCH_WEST_RETURN))
	return d


func terrain_height(x: float, z: float) -> float:
	var n := height_noise.get_noise_2d(x, z) * 0.5 + 0.5
	var dn := detail_noise.get_noise_2d(x * 1.6, z * 1.6) * 0.5 + 0.5
	var h := (n * 0.7 + dn * 0.3 - 0.35) * 2.9
	h += sin(x * 0.085 + n * 2.4) * 0.55 + sin(z * 0.07 + 1.3 + dn * 1.5) * 0.45

	# Spawn apron: level, firm sand where the hunter wakes.
	var sp := 1.0 - smoothstep(3.6, 10.0, Vector2(x - SPAWN_LOCAL.x, z - SPAWN_LOCAL.z).length())
	h = lerp(h, 0.28, sp)

	# Press the pilgrim route flat so the walk toward the ruin stays smooth.
	var px := path_x(clampf(z, -40.0, 34.0))
	var corridor := (1.0 - smoothstep(2.8, 7.6, absf(x - px))) * smoothstep(-44.0, -38.5, z) * (1.0 - smoothstep(32.0, 36.5, z))
	h = lerp(h, 0.22 + 0.06 * sin(z * 0.22), corridor * 0.93)

	# Level apron around the ruin.
	var rd := Vector2((x - RUIN_POS.x) * 0.82, z - RUIN_POS.z).length()
	h = lerp(h, 0.30, 1.0 - smoothstep(8.5, 14.5, rd))

	# Wide sandy basin where the ark lies beached.
	var ad := Vector2((x - ARK_LOCAL.x) * 0.70, (z - ARK_LOCAL.z) * 1.10).length()
	var ark_flat := 1.0 - smoothstep(15.0, 27.0, ad)
	h = lerp(h, 0.06, ark_flat * 0.92)

	# Level the hub and the looping east/west branch shortcuts so they read as
	# deliberate routes out of the Vigil Flame rather than open dune scramble.
	var cp_d := Vector2(x - CHECKPOINT_LOCAL.x, z - CHECKPOINT_LOCAL.z).length()
	h = lerp(h, 0.20, 1.0 - smoothstep(2.6, 6.0, cp_d))
	var br := 1.0 - smoothstep(1.5, 4.4, branch_distance(x, z))
	h = lerp(h, 0.24, br * 0.90)

	# Firm footing under the Skyward Ruin's foot and its first ascent.
	var sky_d := Vector2(x - 18.0, z - 31.0).length()
	h = lerp(h, 0.22, 1.0 - smoothstep(4.2, 8.2, sky_d))

	# High dunes ring the playable bowl so the horizon stays dune-shaped.
	var side := smoothstep(31.0, 47.0, absf(x))
	var near_rim := smoothstep(34.0, 46.0, z)
	var far_rim := smoothstep(-40.0, -48.0, z)
	var rim := maxf(side, maxf(near_rim, far_rim))
	var ridge := 1.0 - absf(detail_noise.get_noise_2d(x * 2.6 + 130.0, z * 2.6 - 70.0))
	h += rim * rim * (5.0 + n * 8.0 + ridge * ridge * 5.0)
	return h


func ground_y(x: float, z: float) -> float:
	return terrain_height(x, z)


func _build_terrain() -> void:
	var n := SIZE
	var step := (HALF * 2.0) / float(n - 1)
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
			var x := -HALF + xi * step
			var z := -HALF + zi * step
			var y := terrain_height(x, z)
			var idx := zi * n + xi
			verts[idx] = Vector3(x, y, z)
			uvs[idx] = Vector2(x, z) * 0.1
			heights[idx] = y

	for zi in range(n):
		for xi in range(n):
			var x2 := -HALF + xi * step
			var z2 := -HALF + zi * step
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

	var mi := MeshInstance3D.new()
	mi.name = "Dunes"
	mi.mesh = mesh
	mi.material_override = sand_mat
	root_terrain.add_child(mi)

	# Exact same heightfield for physics (1-unit spacing).
	var body := StaticBody3D.new()
	body.name = "DuneBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = n
	hm.map_depth = n
	hm.map_data = heights
	shape.shape = hm
	body.add_child(shape)
	root_terrain.add_child(body)

	# Soft sand-coloured skirt far below the rim so no sky shows under the mesh.
	var skirt := MeshInstance3D.new()
	skirt.name = "SandSkirt"
	var pm := PlaneMesh.new()
	pm.size = Vector2(420, 420)
	skirt.mesh = pm
	skirt.position = Vector3(0, -1.5, 0)
	skirt.material_override = mats["sand_plain"]
	root_terrain.add_child(skirt)


func _build_bounds() -> void:
	var b := Node3D.new()
	b.name = "DuneBounds"
	root_terrain.add_child(b)
	MeshKit.static_box(b, Vector3(2, 40, 110), Vector3(-36.5, 16, -6), Vector3.ZERO, "BoundLeft")
	MeshKit.static_box(b, Vector3(2, 40, 110), Vector3(36.5, 16, -6), Vector3.ZERO, "BoundRight")
	MeshKit.static_box(b, Vector3(76, 40, 2), Vector3(0, 16, 35.5), Vector3.ZERO, "BoundBack")
	MeshKit.static_box(b, Vector3(76, 40, 2), Vector3(0, 16, -47.0), Vector3.ZERO, "BoundFar")


# ---------------------------------------------------------------------------
# Small geometry helpers
# ---------------------------------------------------------------------------

func _cyl_between(parent: Node, a: Vector3, b: Vector3, radius: float, mat: Material, seg: int = 6, nm: String = "Strut") -> MeshInstance3D:
	var dir := b - a
	var length := dir.length()
	var mi := MeshKit.cyl(parent, radius, radius, length, (a + b) * 0.5, mat, Vector3.ZERO, seg, nm)
	if length > 0.0001:
		var up := dir / length
		var basis := Basis(Quaternion(Vector3.UP, up))
		mi.transform = Transform3D(basis, (a + b) * 0.5)
	return mi


func _taper_between(parent: Node, a: Vector3, b: Vector3, ra: float, rb: float, mat: Material, seg: int = 8, nm: String = "Spar") -> MeshInstance3D:
	# ra at `a`, rb at `b`.
	var dir := b - a
	var length := dir.length()
	var mi := MeshKit.cyl(parent, ra, rb, length, Vector3.ZERO, mat, Vector3.ZERO, seg, nm)
	if length > 0.0001:
		var up := dir / length
		mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), (a + b) * 0.5)
	return mi


func get_spawn_world() -> Vector3:
	return to_global(Vector3(SPAWN_LOCAL.x, terrain_height(SPAWN_LOCAL.x, SPAWN_LOCAL.z) + 0.08, SPAWN_LOCAL.z))


func get_ruin_interior_world() -> Vector3:
	return to_global(Vector3(8.0, RUIN_FLOOR_Y + 0.05, -39.2))


func get_npc_world() -> Vector3:
	return to_global(NPC_LOCAL)


func get_ark_world() -> Vector3:
	return to_global(Vector3(ARK_LOCAL.x, terrain_height(ARK_LOCAL.x, ARK_LOCAL.z), ARK_LOCAL.z))


func get_scorpion_spot_world(i: int) -> Vector3:
	var s: Vector3 = SCORPION_SPOTS[i % SCORPION_SPOTS.size()]
	return to_global(Vector3(s.x, terrain_height(s.x, s.z) + 0.06, s.z))


func get_ruin_front_world() -> Vector3:
	return to_global(Vector3(8.0, terrain_height(8.0, -29.0), -29.0))


## The Vigil Flame shrine on the pilgrim road.
func get_checkpoint_world() -> Vector3:
	return to_global(Vector3(CHECKPOINT_LOCAL.x, terrain_height(CHECKPOINT_LOCAL.x, CHECKPOINT_LOCAL.z) + 0.04, CHECKPOINT_LOCAL.z))


## Walking-surface world position of Skyward Ruin landing `i` (0 = base beside
## the sanctuary; SKY_TIERS.size() - 1 = highest landing below the summit).
func get_sky_tier_world(i: int) -> Vector3:
	var tier: Dictionary = SKY_TIERS[clampi(i, 0, SKY_TIERS.size() - 1)]
	var p: Vector2 = tier["pos"]
	return to_global(Vector3(p.x, float(tier["top"]) + 0.04, p.y))


func get_sky_summit_world() -> Vector3:
	return to_global(Vector3(SUMMIT_LOCAL.x, SUMMIT_TOP_Y + 0.04, SUMMIT_LOCAL.y))


## The bridge slab linking the sanctuary's front-east corner to the base of
## the Skyward Ruin.
func get_sky_bridge_world() -> Vector3:
	return to_global(Vector3(16.4, 0.76, -32.6))


# ---------------------------------------------------------------------------
# The beached ark
# ---------------------------------------------------------------------------

func _build_ark() -> void:
	var base_y := terrain_height(ARK_LOCAL.x, ARK_LOCAL.z) + 2.1
	var ark := Node3D.new()
	ark.name = "Ark"
	ark.position = Vector3(ARK_LOCAL.x, base_y, ARK_LOCAL.z)
	# Heavy list to port (the buried side) and a slight bow-down pitch.
	ark.rotation = Vector3(-0.075, ARK_YAW, 0.255)
	root_ark.add_child(ark)

	var wd: Material = mats["wood_dark"]
	var wm: Material = mats["wood_mid"]
	var wb: Material = mats["wood_black"]
	var wi: Material = mats["wood_inner"]
	var rope: Material = mats["rope"]
	var L := 64.0
	var half_l := L * 0.5

	# --- Hull: keel, strakes, wales, ribs, deck --------------------------------
	MeshKit.box(ark, Vector3(4.2, 1.6, L - 3.0), Vector3(0, 0.8, 0), wb, Vector3.ZERO, "Keel")
	for side in [-1.0, 1.0]:
		var sgn: float = side
		# Lower belly strakes, leaning outward toward the top.
		MeshKit.box(ark, Vector3(0.85, 5.6, L - 2.0), Vector3(sgn * 4.6, 3.6, 0), wd, Vector3(0, 0, -sgn * 0.34), "BellyStrakes")
		MeshKit.box(ark, Vector3(0.7, 4.8, L), Vector3(sgn * 5.95, 7.9, 0), wd, Vector3(0, 0, -sgn * 0.07), "SideStrakes")
		MeshKit.box(ark, Vector3(0.55, 4.8, L + 2.0), Vector3(sgn * 6.55, 11.6, 0), wb, Vector3(0, 0, -sgn * 0.02), "Bulwark")
		MeshKit.box(ark, Vector3(0.95, 0.55, L + 2.6), Vector3(sgn * 6.75, 12.7, 0), wm, Vector3.ZERO, "CapRail")
		# Inner dark shadow planking just inside the gunwale.
		MeshKit.box(ark, Vector3(0.3, 9.4, L - 4.0), Vector3(sgn * 6.15, 8.0, 0), wi, Vector3(0, 0, -sgn * 0.04), "InnerPlanking")
		# Heavy outer wales running the length of the hull.
		for wy in [4.4, 8.6, 12.1]:
			MeshKit.box(ark, Vector3(0.45, 0.6, L + 1.6), Vector3(sgn * (6.95 if wy > 8.0 else 6.35), float(wy), 0), wb, Vector3.ZERO, "Wale")
		# Ribs / frames every few metres, catching the pale light.
		var rz := -28.0
		while rz <= 27.0:
			MeshKit.box(ark, Vector3(0.5, 9.6, 0.55), Vector3(sgn * 6.92, 7.6, rz), wm, Vector3(0, 0, -sgn * 0.12), "Rib")
			MeshKit.box(ark, Vector3(0.42, 0.42, 1.8), Vector3(sgn * 5.6, 2.5, rz), wb, Vector3(0, 0, -sgn * 0.5), "RibFoot")
			rz += 4.6
		# A row of shuttered gun ports.
		for pz in [-20.0, -10.0, 2.0, 12.0, 21.0]:
			MeshKit.box(ark, Vector3(0.35, 1.35, 1.55), Vector3(sgn * 6.86, 7.45, float(pz)), wb, Vector3.ZERO, "GunPortFrame")
			MeshKit.box(ark, Vector3(0.4, 1.0, 1.2), Vector3(sgn * 6.93, 7.45, float(pz)), wi, Vector3.ZERO, "GunPortHole")

	# Main deck (dark planks) with a few gaps suggested by lighter cover boards.
	MeshKit.box(ark, Vector3(12.3, 0.45, L - 4.0), Vector3(0, 10.05, 0), wd, Vector3.ZERO, "MainDeck")
	for dz in range(-26, 28, 6):
		MeshKit.box(ark, Vector3(12.0, 0.10, 0.24), Vector3(0, 10.30, float(dz)), wb, Vector3.ZERO, "DeckSeam")
	MeshKit.box(ark, Vector3(13.4, 0.8, 0.8), Vector3(0, 10.55, half_l - 5.5), wm, Vector3.ZERO, "ForeRail")
	for rx in range(-4, 5, 2):
		MeshKit.box(ark, Vector3(0.28, 1.1, 0.28), Vector3(float(rx), 11.1, half_l - 2.5), wb, Vector3.ZERO, "RailPost")

	# --- Bow: converging cheeks and a tall raked stem --------------------------
	for side in [-1.0, 1.0]:
		var s2: float = side
		MeshKit.box(ark, Vector3(0.85, 11.0, 11.5), Vector3(s2 * 3.9, 7.2, 29.0), wd, Vector3(-0.05, -s2 * 0.24, -s2 * 0.10), "BowCheek")
		MeshKit.box(ark, Vector3(0.6, 8.0, 8.0), Vector3(s2 * 5.4, 9.6, 27.6), wb, Vector3(-0.05, -s2 * 0.42, -s2 * 0.06), "BowBulwark")
	MeshKit.box(ark, Vector3(1.7, 16.5, 1.7), Vector3(0, 7.4, 32.4), wb, Vector3(-0.46, 0, 0), "StemPost")
	MeshKit.box(ark, Vector3(2.4, 2.0, 2.4), Vector3(0, 14.6, 36.0), wm, Vector3(-0.46, 0, 0), "StemCap")
	MeshKit.sphere(ark, 0.95, Vector3(0, 15.9, 36.6), wm, Vector3(1.0, 1.0, 1.4), Vector3.ZERO, 8, 5, "ProwFigureKnot")
	# Bowsprit lunging into the sky.
	_taper_between(ark, Vector3(0, 14.2, 35.0), Vector3(0, 25.4, 53.0), 0.42, 0.2, wd, 8, "Bowsprit")
	_cyl_between(ark, Vector3(0, 17.5, 41.0), Vector3(0, 10.6, 34.2), 0.09, rope, 5, "Bobstay")
	_cyl_between(ark, Vector3(0, 17.5, 41.0), Vector3(5.6, 13.2, 27.0), 0.075, rope, 5, "BowHarpinA")
	_cyl_between(ark, Vector3(0, 17.5, 41.0), Vector3(-5.6, 13.2, 27.0), 0.075, rope, 5, "BowHarpinB")

	# --- Stern castle: tall aftercastle with warm-lit windows ------------------
	MeshKit.box(ark, Vector3(13.6, 9.0, 13.0), Vector3(0, 14.4, -27.0), wd, Vector3.ZERO, "Aftercastle")
	MeshKit.box(ark, Vector3(14.4, 0.7, 13.8), Vector3(0, 19.1, -27.0), wb, Vector3.ZERO, "AftercastleRail")
	MeshKit.box(ark, Vector3(9.8, 5.0, 8.2), Vector3(0, 21.7, -28.4), wb, Vector3.ZERO, "PoopDeckHouse")
	MeshKit.box(ark, Vector3(10.8, 0.6, 9.2), Vector3(0, 24.5, -28.4), wm, Vector3.ZERO, "PoopRoof")
	MeshKit.box(ark, Vector3(11.6, 0.5, 0.5), Vector3(0, 19.7, -20.5), wm, Vector3.ZERO, "SternGalleryRail")
	for gx in range(-5, 6):
		MeshKit.box(ark, Vector3(0.22, 0.9, 0.22), Vector3(float(gx), 20.2, -20.5), wb, Vector3.ZERO, "GalleryPost")
	# Stern windows (side facing camera) + upper lantern windows.
	for wz in [-30.0, -26.5]:
		for wx in [-3.6, 0.0, 3.6]:
			if wz < -28.0 and absf(wx) > 1.0:
				continue
			var facing_pos := Vector3(float(wx), 15.0 if wz > -28.0 else 21.0, wz)
			if wz > -28.0:
				MeshKit.box(ark, Vector3(1.5, 2.3, 0.3), facing_pos + Vector3(0, 0, 6.65), mats["window_warm"], Vector3.ZERO, "SternWindow")
				MeshKit.box(ark, Vector3(1.9, 2.8, 0.28), facing_pos + Vector3(0, 0, 6.62), wb, Vector3.ZERO, "SternWindowFrame")
			else:
				MeshKit.box(ark, Vector3(1.4, 1.8, 0.3), facing_pos + Vector3(0, 0, 4.25), mats["window_warm"], Vector3.ZERO, "PoopWindow")
				MeshKit.box(ark, Vector3(1.8, 2.2, 0.28), facing_pos + Vector3(0, 0, 4.22), wb, Vector3.ZERO, "PoopWindowFrame")
	# A carved stern crest board.
	MeshKit.box(ark, Vector3(12.4, 3.0, 0.6), Vector3(0, 17.8, -33.4), wb, Vector3.ZERO, "SternCrest")
	MeshKit.torus(ark, 0.9, 1.25, Vector3(0, 18.4, -33.85), wm, Vector3(PI * 0.5, 0, 0), 14, 6, "SternMedallion")

	# --- Deck cabins, hatches, capstan ---------------------------------------
	MeshKit.box(ark, Vector3(7.0, 2.8, 9.5), Vector3(0, 11.6, -5.0), wd, Vector3.ZERO, "DeckCabinA")
	MeshKit.box(ark, Vector3(7.8, 0.45, 10.3), Vector3(0, 13.2, -5.0), wb, Vector3.ZERO, "DeckCabinRoofA")
	MeshKit.box(ark, Vector3(5.4, 2.3, 6.4), Vector3(0, 11.35, 9.0), wm, Vector3.ZERO, "DeckCabinB")
	MeshKit.box(ark, Vector3(6.2, 0.4, 7.2), Vector3(0, 12.7, 9.0), wb, Vector3.ZERO, "DeckCabinRoofB")
	for cx in [-1.9, 1.9]:
		MeshKit.box(ark, Vector3(0.9, 0.85, 0.2), Vector3(float(cx), 11.7, 12.25), mats["window_warm"], Vector3.ZERO, "CabinWindow")
		MeshKit.box(ark, Vector3(1.2, 1.1, 0.18), Vector3(float(cx), 11.7, 12.22), wb, Vector3.ZERO, "CabinWindowFrame")
	MeshKit.box(ark, Vector3(2.6, 0.7, 2.6), Vector3(0, 10.65, 21.0), wb, Vector3.ZERO, "ForeHatch")
	# Broken skiff lashed upside-down on the deck.
	var skiff := Node3D.new()
	skiff.name = "DeckSkiff"
	skiff.position = Vector3(2.6, 10.55, 16.0)
	skiff.rotation = Vector3(0.0, 0.35, PI)
	ark.add_child(skiff)
	MeshKit.box(skiff, Vector3(1.6, 0.2, 4.4), Vector3(0, 0.0, 0), wm, Vector3.ZERO, "SkiffKeel")
	for ss in [-1.0, 1.0]:
		MeshKit.box(skiff, Vector3(0.16, 0.75, 4.2), Vector3(float(ss) * 0.78, 0.36, 0), wd, Vector3(0, 0, -float(ss) * 0.32), "SkiffGunwale")

	# --- Masts, yards, torn sails, pennants --------------------------------
	_add_mast(ark, 17.0, 23.0, 0.46, 0.075, 1, wd, wm, rope)
	_add_mast(ark, -2.0, 28.0, 0.52, 0.055, 2, wd, wm, rope)
	_add_mast(ark, -20.0, 19.0, 0.4, -0.04, 1, wd, wm, rope)

	# Shrouds and stays: a cat's cradle of dark rigging against the vet sky.
	var main_top := Vector3(0, 10.0 + 27.0, -2.0)
	var fore_top := Vector3(0, 10.0 + 22.0, 17.0)
	var mizzen_top := Vector3(0, 10.0 + 18.2, -20.0)
	for i in range(4):
		var zz := -9.0 + float(i) * 3.4
		_cyl_between(ark, main_top + Vector3(0, -2.5, 0), Vector3(6.6, 12.6, zz), 0.055, rope, 4, "ShroudR")
		_cyl_between(ark, main_top + Vector3(0, -2.5, 0), Vector3(-6.6, 12.6, zz), 0.055, rope, 4, "ShroudL")
		MeshKit.box(ark, Vector3(1.7, 0.18, 0.24), Vector3(6.55, 12.15, zz), wb, Vector3.ZERO, "Channel")
		MeshKit.box(ark, Vector3(1.7, 0.18, 0.24), Vector3(-6.55, 12.15, zz), wb, Vector3.ZERO, "Channel")
	_cyl_between(ark, main_top, fore_top, 0.06, rope, 4, "MainStayFore")
	_cyl_between(ark, main_top, mizzen_top, 0.06, rope, 4, "MainStayAft")
	_cyl_between(ark, fore_top, Vector3(0, 14.6, 36.0), 0.06, rope, 4, "ForeStay")
	_cyl_between(ark, fore_top, Vector3(0, 24.0, 46.0), 0.05, rope, 4, "JibStay")
	_cyl_between(ark, mizzen_top, Vector3(0, 23.2, -29.0), 0.055, rope, 4, "MizzenStay")

	# Anchor half-swallowed by the sand beside the hull.
	var anchor := Node3D.new()
	anchor.name = "HalfBuriedAnchor"
	anchor.position = Vector3(11.5, -0.3, 12.0)
	anchor.rotation = Vector3(0.35, 0.2, -0.62)
	ark.add_child(anchor)
	MeshKit.cyl(anchor, 0.16, 0.16, 3.4, Vector3(0, 1.3, 0), mats["iron_rust"], Vector3.ZERO, 8, "Shank")
	MeshKit.torus(anchor, 0.28, 0.42, Vector3(0, 3.05, 0), mats["iron_rust"], Vector3(PI * 0.5, 0, 0), 12, 6, "AnchorRing")
	MeshKit.box(anchor, Vector3(2.6, 0.3, 0.3), Vector3(0, 0.45, 0), mats["iron_rust"], Vector3.ZERO, "Stock")
	MeshKit.box(anchor, Vector3(2.0, 0.34, 0.5), Vector3(0, -0.15, 0), mats["iron_rust"], Vector3(0, 0, 0.45), "FlukeA")
	MeshKit.box(anchor, Vector3(2.0, 0.34, 0.5), Vector3(0, -0.15, 0), mats["iron_rust"], Vector3(0, 0, -0.45), "FlukeB")

	# Sand drifts piled against the buried side of the hull.
	for d in [
		[Vector3(2.6, 0.35, 28.0), Vector3(9.0, 1.6, 10.0)],
		[Vector3(4.2, 0.25, 12.0), Vector3(11.0, 1.7, 14.0)],
		[Vector3(5.2, 0.25, -6.0), Vector3(12.0, 1.8, 15.0)],
		[Vector3(3.4, 0.25, -22.0), Vector3(10.0, 1.6, 12.0)],
		[Vector3(6.6, 0.2, 0.0), Vector3(7.0, 1.2, 12.0)],
	]:
		var mound := MeshKit.sphere(root_ark, 1.0, ARK_LOCAL + (d[0] as Vector3) + Vector3(0, 0, 0), sand_mat, d[1], Vector3(0, 0.25, 0), 12, 6, "SandDrift")
		mound.position.y = terrain_height(ARK_LOCAL.x + (d[0] as Vector3).x, ARK_LOCAL.z + (d[0] as Vector3).z) + 0.1

	# Warm lantern glowing at the stern gallery, plus a few loose crates.
	ark_lantern_light = OmniLight3D.new()
	ark_lantern_light.name = "SternLantern"
	ark_lantern_light.position = Vector3(0, 16.0, -18.0)
	ark_lantern_light.light_color = Color(1.0, 0.68, 0.36)
	ark_lantern_light.light_energy = 3.0
	ark_lantern_light.omni_range = 22.0
	ark_lantern_light.omni_attenuation = 1.4
	ark.add_child(ark_lantern_light)
	_flicker.append({"light": ark_lantern_light, "energy": 3.0, "phase": 1.3, "speed": 5.0})

	# Coarse collider matching the hull footprint so the hunter cannot walk
	# through the wreck.
	var col := MeshKit.static_box(root_ark, Vector3(13.0, 14.0, L - 4.0), Vector3(ARK_LOCAL.x, base_y + 6.5, ARK_LOCAL.z), Vector3(0, ARK_YAW, 0), "ArkCollider")
	col.name = "ArkCollider"


func _add_mast(ark: Node3D, z: float, height: float, base_r: float, rake: float, sail_count: int, wd: Material, wm: Material, rope: Material) -> void:
	var mast := Node3D.new()
	mast.name = "Mast"
	mast.position = Vector3(0, 10.2, z)
	mast.rotation = Vector3(rake, 0.0, 0.0)
	ark.add_child(mast)
	_taper_between(mast, Vector3(0, 0, 0), Vector3(0, height, 0), base_r, base_r * 0.55, wd, 10, "MastPole")
	# Mast collar and top platform.
	MeshKit.box(mast, Vector3(base_r * 2.8, 0.5, base_r * 2.8), Vector3(0, 0.3, 0), wm, Vector3.ZERO, "MastPartner")
	MeshKit.box(mast, Vector3(2.6, 0.22, 2.2), Vector3(0, height * 0.70, 0.2), wm, Vector3.ZERO, "TopPlatform")
	MeshKit.sphere(mast, 0.36, Vector3(0, height + 0.28, 0), wm, Vector3.ONE, Vector3.ZERO, 8, 5, "TruckBall")

	# Yards: horizontal spars, slightly canted, some snapped short.
	var yard_fracs := []
	if sail_count >= 2:
		yard_fracs = [0.42, 0.70]
	else:
		yard_fracs = [0.52]
	var width_mul := 1.0
	for yi in range(yard_fracs.size()):
		var frac: float = yard_fracs[yi]
		var half_w := (8.4 - 1.8 * float(yi)) * width_mul
		var y := height * frac
		var cant := 0.06 * (1.0 if yi == 0 else -1.0)
		var yard := Node3D.new()
		yard.name = "Yard%d" % yi
		yard.position = Vector3(0, y, 0.95)
		yard.rotation = Vector3(0, 0, cant)
		mast.add_child(yard)
		_taper_between(yard, Vector3(-half_w, 0, 0), Vector3(half_w, 0, 0), 0.16, 0.16, wd, 8, "YardSpar")
		_taper_between(yard, Vector3(-half_w - 1.2, 0.05, 0), Vector3(-half_w, 0, 0), 0.08, 0.15, wd, 6, "YardArmL")
		_taper_between(yard, Vector3(half_w, 0, 0), Vector3(half_w + 1.6, -0.25, 0), 0.15, 0.07, wd, 6, "YardArmR")
		# Sail hangs from the yard: vertical torn strips of off-white canvas.
		_sail_strips(yard, half_w * 0.86, y, 0.86 + 0.12 * float(yi), z, height, yard_fracs, yi, wm)

	# Pennant streaming from the truck (animated in _process).
	var pen := Node3D.new()
	pen.name = "Pennant"
	pen.position = Vector3(0, height - 0.35, 0.0)
	mast.add_child(pen)
	MeshKit.box(pen, Vector3(2.6, 0.42, 0.07), Vector3(1.4, 0, 0), mats["pennant"], Vector3.ZERO, "PennantCloth")
	MeshKit.prism(pen, Vector3(0.9, 0.42, 0.07), Vector3(2.95, 0, 0), mats["pennant"], Vector3(0, 0, -PI * 0.5), 0.5, "PennantTail")
	_pennants.append({"node": pen, "phase": float(_pennants.size()) * 1.7})


func _sail_strips(yard: Node3D, half_w: float, yard_y: float, drop_mul: float, mast_z: float, mast_h: float, fracs: Array, yard_idx: int, wm: Material) -> void:
	# Torn cloth strips hanging beneath a yard, billowed toward the bow (+z).
	var strips := 7
	var strip_w := (half_w * 2.0) / float(strips)
	var base_drop := 5.8 * drop_mul
	var lower_limit := 1.8
	if yard_idx + 1 < fracs.size():
		lower_limit = mast_h * (float(fracs[yard_idx + 1]) - float(fracs[yard_idx])) - 1.0
	var used_drop := clampf(base_drop, 2.4, lower_limit)
	for i in range(strips):
		var u := (float(i) + 0.5) / float(strips)
		var x := -half_w + strip_w * (float(i) + 0.5)
		# The outer third of the main sail is shredded: leave ragged gaps.
		var torn := false
		if yard_idx == 1 and (i == 4 or i == 6):
			torn = true
		if yard_idx == 0 and i == 5:
			torn = true
		var drop := used_drop * (0.72 + 0.28 * sin(float(i) * 1.7 + float(yard_idx) * 2.0))
		if torn:
			drop *= 0.32
		var mat: Material = mats["sail"] if (i + yard_idx) % 3 != 1 else mats["sail_dim"]
		var seg_count := 3
		for s in range(seg_count):
			var su := (float(s) + 0.5) / float(seg_count)
			var seg_h := drop / float(seg_count)
			var z_billow := 0.35 + 0.85 * sin(su * PI) * (0.75 + 0.25 * sin(u * PI))
			var cx := x - 0.40 * su * (1.0 - 0.5 * absf(u - 0.5)) * 0.5
			if torn:
				cx += 0.22 * sin(u * 7.0 + float(s))
			var piece := MeshKit.box(yard, Vector3(strip_w * 0.93, seg_h * 1.04, 0.09), Vector3(cx, -su * drop, z_billow + (0.35 if s == 1 else 0.0)), mat, Vector3(0.16 + 0.08 * sin(u * 4.0), 0.07 * (u - 0.5), 0.06 * sin(u * 6.0 + float(s) * 1.3)), "SailStrip")
			if torn and s == seg_count - 1:
				piece.scale = Vector3(0.55, 1.0, 1.0)
		# Short tattered tongue hanging from the foot of some strips.
		if not torn and i % 2 == 0:
			MeshKit.box(yard, Vector3(strip_w * 0.5, 1.1, 0.08), Vector3(x + 0.3, -drop - 0.45, 0.55), mats["sail_dim"], Vector3(0.3, 0.2, -0.15), "SailTatter")
	# Clew lines from the yard ends back to the mast.
	_cyl_between(yard, Vector3(-half_w, 0, 0), Vector3(0, -1.2, -0.6), 0.05, mats["rope"], 4, "ClewL")
	_cyl_between(yard, Vector3(half_w, 0, 0), Vector3(0, -1.2, -0.6), 0.05, mats["rope"], 4, "ClewR")


# ---------------------------------------------------------------------------
# The ruin & the wanderer
# ---------------------------------------------------------------------------

func _build_ruin() -> void:
	var ruin := Node3D.new()
	ruin.name = "SanctuaryRuin"
	ruin.position = Vector3(RUIN_POS.x, 0.0, RUIN_POS.z)
	root_ruin.add_child(ruin)
	var st: Material = mats["ruin"]
	var sp: Material = mats["ruin_pale"]
	var fy := RUIN_FLOOR_Y
	# All coordinates below are relative to RUIN_POS (world x 8, z -39), so the
	# chamber sits at the far end of the platform and the gate faces the route.

	# --- Platform, approach steps & ramp collider ----------------------------
	var plat_w := 15.2
	var plat_d := 11.4
	var plat_z := -0.8  # spans rel z +4.9 (front, world -34.1) .. -6.5 (world -45.5)
	MeshKit.box(ruin, Vector3(plat_w, 0.65, plat_d), Vector3(0, fy - 0.325, plat_z), st, Vector3.ZERO, "Platform")
	MeshKit.box(ruin, Vector3(plat_w + 0.3, 0.16, plat_d + 0.3), Vector3(0, fy - 0.09, plat_z), sp, Vector3.ZERO, "PlatformSlab")
	MeshKit.static_box(ruin, Vector3(plat_w + 0.3, 0.8, plat_d + 0.3), Vector3(0, fy - 0.4, plat_z), Vector3.ZERO, "PlatformCollider")
	# Two worn steps lead up from the dune to the platform's front edge.
	MeshKit.box(ruin, Vector3(5.6, 0.36, 1.1), Vector3(0, 0.24, 5.55), st, Vector3.ZERO, "ApproachStepA")
	MeshKit.box(ruin, Vector3(5.6, 0.5, 0.9), Vector3(0, 0.38, 4.95), sp, Vector3.ZERO, "ApproachStepB")
	# Smooth ramp collider from the dune up onto the platform (bottom at +z).
	var rise := fy - 0.30
	var run := 2.7
	var slope := atan2(rise, run)
	var ramp_len := sqrt(rise * rise + run * run)
	MeshKit.static_box(ruin, Vector3(5.6, 0.3, ramp_len), Vector3(0, 0.30 + rise * 0.5 - 0.15 * cos(slope), 6.25 - 0.15 * sin(slope)), Vector3(slope, 0, 0), "ApproachRamp")

	# --- Gate piers, side walls and the arch across the front ----------------
	var wall_h := 4.3
	for side in [-1.0, 1.0]:
		var s: float = side
		# Front gate pier.
		MeshKit.box(ruin, Vector3(2.0, 5.4, 1.7), Vector3(s * 4.1, fy + 2.7, 1.9), st, Vector3.ZERO, "GatePier")
		MeshKit.box(ruin, Vector3(2.3, 0.45, 2.0), Vector3(s * 4.1, fy + 0.22, 1.9), sp, Vector3.ZERO, "GatePierPlinth")
		MeshKit.box(ruin, Vector3(2.25, 0.4, 1.95), Vector3(s * 4.1, fy + 5.45, 1.9), sp, Vector3.ZERO, "GatePierCap")
		MeshKit.static_box(ruin, Vector3(2.0, 5.4, 1.7), Vector3(s * 4.1, fy + 2.7, 1.9), Vector3.ZERO, "GatePierCollider")
		# Broken side wall running back from the pier, with a ragged top profile.
		for seg_i in range(5):
			var seg_z := 0.45 - float(seg_i) * 1.2
			var seg_h := wall_h - 0.35 * absf(sin(float(seg_i) * 1.9 + s)) - (1.1 if seg_i == 2 else 0.0)
			if seg_i == 4:
				seg_h *= 0.55
			MeshKit.box(ruin, Vector3(0.85, seg_h, 1.16), Vector3(s * 5.7, fy + seg_h * 0.5, seg_z), st, Vector3.ZERO, "SideWallBlock")
			if seg_i % 2 == 0:
				MeshKit.box(ruin, Vector3(0.98, 0.22, 1.18), Vector3(s * 5.7, fy + seg_h + 0.05, seg_z), sp, Vector3.ZERO, "WallCap")
		MeshKit.static_box(ruin, Vector3(0.9, wall_h + 0.8, 6.1), Vector3(s * 5.7, fy + wall_h * 0.5, -1.95), Vector3.ZERO, "SideWallCollider")
		# Half columns engaged with the inner wall.
		_ruin_column(ruin, Vector3(s * 5.05, fy, 0.2), 3.6, 0.42, s * 0.5, st, sp)
		_ruin_column(ruin, Vector3(s * 5.05, fy, -2.6), 2.3, 0.42, s * 1.3, st, sp, true)

	# Back wall with a broken arched niche.
	var back_z := -5.35
	MeshKit.box(ruin, Vector3(12.2, 4.8, 0.95), Vector3(0, fy + 2.4, back_z), st, Vector3.ZERO, "BackWall")
	MeshKit.box(ruin, Vector3(7.6, 1.3, 1.05), Vector3(0, fy + 5.25, back_z), st, Vector3.ZERO, "BackWallGable")
	MeshKit.box(ruin, Vector3(12.5, 0.26, 1.1), Vector3(0, fy + 4.8, back_z), sp, Vector3.ZERO, "BackWallCap")
	MeshKit.static_box(ruin, Vector3(12.4, 5.6, 1.0), Vector3(0, fy + 2.8, back_z), Vector3.ZERO, "BackWallCollider")
	# Blind arched niche: a recessed dark panel with pale trim and a carved sun.
	var niche_z := back_z + 0.52
	MeshKit.box(ruin, Vector3(2.6, 3.6, 0.16), Vector3(0, fy + 2.05, niche_z), mats["wood_inner"], Vector3.ZERO, "NicheRecess")
	MeshKit.box(ruin, Vector3(0.26, 3.8, 0.3), Vector3(-1.45, fy + 2.05, niche_z + 0.07), sp, Vector3.ZERO, "NicheJambL")
	MeshKit.box(ruin, Vector3(0.26, 3.8, 0.3), Vector3(1.45, fy + 2.05, niche_z + 0.07), sp, Vector3.ZERO, "NicheJambR")
	MeshKit.box(ruin, Vector3(3.16, 0.28, 0.34), Vector3(0, fy + 3.95, niche_z + 0.07), sp, Vector3.ZERO, "NicheLintel")
	MeshKit.torus(ruin, 0.46, 0.62, Vector3(0, fy + 2.65, niche_z + 0.17), sp, Vector3(PI * 0.5, 0, 0), 18, 6, "NicheSunRing")
	MeshKit.cyl(ruin, 0.34, 0.34, 0.14, Vector3(0, fy + 2.65, niche_z + 0.15), mats["lantern_glass"], Vector3(PI * 0.5, 0, 0), 12, "NicheSunDisc")

	# Lintel and crest spanning the gate piers.
	MeshKit.box(ruin, Vector3(6.3, 1.15, 1.9), Vector3(0, fy + 6.2, 1.9), st, Vector3.ZERO, "GateLintel")
	MeshKit.box(ruin, Vector3(6.7, 0.36, 2.15), Vector3(0, fy + 6.92, 1.9), sp, Vector3.ZERO, "GateLintelCornice")
	MeshKit.box(ruin, Vector3(1.5, 1.8, 1.9), Vector3(0, fy + 7.65, 1.9), st, Vector3(0, 0, 0.04), "GateCrest")
	MeshKit.torus(ruin, 0.52, 0.7, Vector3(0, fy + 7.5, 0.92), sp, Vector3(PI * 0.5, 0, 0), 18, 6, "GateSunRing")
	MeshKit.box(ruin, Vector3(0.55, 0.85, 0.2), Vector3(0, fy + 6.2, 0.92), mats["ember"], Vector3.ZERO, "GateKeystoneSigil")

	# --- Columns: flanking the approach, fallen drums, chamber pillars -------
	for side in [-1.0, 1.0]:
		var s3: float = side
		_ruin_column(ruin, Vector3(s3 * 2.25, 0.30, 6.3), 4.9, 0.5, s3 * 0.3, st, sp)
	for d in [
		[Vector3(-4.7, 0.78, 5.4), Vector3(0.8, 1.25, 0.8), Vector3(0.0, 0.4, PI * 0.5)],
		[Vector3(4.9, 0.78, 6.0), Vector3(0.76, 1.1, 0.76), Vector3(0.2, 0.9, PI * 0.5)],
		[Vector3(-5.3, fy + 0.36, 3.4), Vector3(0.74, 1.3, 0.74), Vector3(0.0, 0.35, PI * 0.5)],
		[Vector3(5.4, fy + 0.36, 3.9), Vector3(0.68, 1.05, 0.68), Vector3(0.1, 1.3, PI * 0.5)],
	]:
		MeshKit.cyl(ruin, float(d[1].x), float(d[1].x), float(d[1].y), d[0], st, d[2], 12, "FallenColumnDrum")
	# A pair of standing pillars inside the chamber.
	_ruin_column(ruin, Vector3(-3.5, fy, -0.9), 3.4, 0.38, 0.2, st, sp)
	_ruin_column(ruin, Vector3(3.5, fy, -0.9), 2.1, 0.38, 0.8, st, sp, true)

	# Rubble scattered around the walls and threshold.
	for i in range(18):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(5.2, 8.6)
		var rx := cos(ang) * rad
		var rz := sin(ang) * rad * 0.8 - 1.5
		if rz > 3.8 and absf(rx) < 3.4:
			continue
		var sz := rng.randf_range(0.28, 0.7)
		MeshKit.box(ruin, Vector3(sz, sz * rng.randf_range(0.5, 0.8), sz * rng.randf_range(0.7, 1.2)), Vector3(rx, (fy if rz < 4.6 and absf(rx) < 7.4 else 0.32) + sz * 0.25, rz), st if i % 2 == 0 else sp, Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0, TAU), rng.randf_range(-0.3, 0.3)), "Rubble")

	# Braziers just inside the gate, with one warm flickering light.
	for side in [-1.0, 1.0]:
		var s4: float = side
		var bpos := Vector3(s4 * 3.6, fy, 0.95)
		MeshKit.cyl(ruin, 0.09, 0.14, 1.1, bpos + Vector3(0, 0.55, 0), mats["iron"], Vector3.ZERO, 8, "BrazierStem")
		MeshKit.cyl(ruin, 0.34, 0.2, 0.26, bpos + Vector3(0, 1.18, 0), mats["iron_rust"], Vector3.ZERO, 10, "BrazierBowl")
		MeshKit.sphere(ruin, 0.2, bpos + Vector3(0, 1.36, 0), mats["ember"], Vector3(1.0, 1.3, 1.0), Vector3.ZERO, 8, 5, "BrazierFlame")
	ruin_brazier_light = OmniLight3D.new()
	ruin_brazier_light.name = "RuinBrazierLight"
	ruin_brazier_light.position = Vector3(0, fy + 2.6, 0.4)
	ruin_brazier_light.light_color = Color(1.0, 0.76, 0.50)
	ruin_brazier_light.light_energy = 2.9
	ruin_brazier_light.omni_range = 13.0
	ruin_brazier_light.omni_attenuation = 1.35
	ruin.add_child(ruin_brazier_light)
	_flicker.append({"light": ruin_brazier_light, "energy": 2.9, "phase": 0.4, "speed": 6.2})

	# Low offering plinth before the niche (behind the wanderer).
	MeshKit.box(ruin, Vector3(1.4, 0.7, 0.9), Vector3(0, fy + 0.35, -4.15), st, Vector3.ZERO, "OfferingPlinth")
	MeshKit.box(ruin, Vector3(1.6, 0.14, 1.05), Vector3(0, fy + 0.72, -4.15), sp, Vector3.ZERO, "OfferingSlab")


# ---------------------------------------------------------------------------
# The Skyward Ruin: tiered landings / ramps climbing from the sanctuary into
# the sky, plus the summit beacon overlooking the whole Pale Shore.
# ---------------------------------------------------------------------------

func _add_sky_slab(parent: Node, center_top: Vector3, size_xz: Vector2, thickness: float, mat: Material, nm: String) -> void:
	var pos := Vector3(center_top.x, center_top.y - thickness * 0.5, center_top.z)
	var sz := Vector3(size_xz.x, thickness, size_xz.y)
	MeshKit.box(parent, sz, pos, mat, Vector3.ZERO, nm)
	MeshKit.static_box(parent, sz, pos, Vector3.ZERO, nm + "Col")


## Oriented stone ramp slab whose upper face runs exactly from `a_top` to
## `b_top` (local desert coordinates), so ramps meet landing surfaces flush.
func _add_sky_ramp(parent: Node, a_top: Vector3, b_top: Vector3, width: float, mat: Material, nm: String) -> void:
	var dir := b_top - a_top
	var length := dir.length()
	if length < 0.01:
		return
	var z_axis := dir / length
	var x_axis := Vector3.UP.cross(z_axis).normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	var basis := Basis(x_axis, y_axis, z_axis)
	var thickness := 0.42
	var center := (a_top + b_top) * 0.5 - y_axis * (thickness * 0.5)
	var xf := Transform3D(basis, center)
	var size := Vector3(width, thickness, length)
	var mi := MeshKit.box(parent, size, Vector3.ZERO, mat, Vector3.ZERO, nm)
	mi.transform = xf
	var body := MeshKit.static_box(parent, size, Vector3.ZERO, Vector3.ZERO, nm + "Col")
	body.transform = xf


func _sky_edge(i: int, dir: Vector2) -> Vector3:
	var tier: Dictionary = SKY_TIERS[i]
	var p: Vector2 = tier["pos"]
	var half := float(tier["size"]) * 0.5
	return Vector3(p.x + dir.x * half, float(tier["top"]), p.y + dir.y * half)


func _build_sky_ruin() -> void:
	var sky := Node3D.new()
	sky.name = "SkywardRuin"
	root_sky.add_child(sky)
	var stone: Material = mats["sky_stone"]
	var pale: Material = mats["ruin_pale"]
	var dark: Material = mats["ruin"]
	var ember: Material = mats["ember"]

	# --- Tiered landings: slabs, pale overhanging lip, corner posts, supports.
	for i in range(SKY_TIERS.size()):
		var tier: Dictionary = SKY_TIERS[i]
		var p: Vector2 = tier["pos"]
		var top_y := float(tier["top"])
		var sz := float(tier["size"])
		_add_sky_slab(sky, Vector3(p.x, top_y, p.y), Vector2(sz, sz), SKY_TIER_THICKNESS, stone, "SkyLanding%d" % i)
		MeshKit.box(sky, Vector3(sz + 0.28, 0.13, sz + 0.28), Vector3(p.x, top_y - 0.065, p.y), pale, Vector3.ZERO, "SkyLandingTrim")
		# Broken corner posts (visual only; the walkway edges stay clear).
		var inset := sz * 0.5 - 0.34
		for sx in [-1.0, 1.0]:
			for sz_s in [-1.0, 1.0]:
				var post_h := 0.9 if (i + (1 if sx > 0.0 else 0) + (1 if sz_s > 0.0 else 0)) % 3 != 0 else 1.45
				var pp := Vector3(p.x + float(sx) * inset, top_y + post_h * 0.5, p.y + float(sz_s) * inset)
				MeshKit.box(sky, Vector3(0.36, post_h, 0.36), pp, stone, Vector3.ZERO, "SkyPost")
				MeshKit.box(sky, Vector3(0.48, 0.14, 0.48), pp + Vector3(0, post_h * 0.5 + 0.04, 0), pale, Vector3.ZERO, "SkyPostCap")
		# Two heavy support piers running down into the dunes under each slab.
		if top_y > 1.5:
			for side in [-1.0, 1.0]:
				var sp_x := p.x + float(side) * (sz * 0.5 - 1.0)
				var sp_z := p.y + float(side) * (sz * 0.5 - 1.0)
				var ground := terrain_height(sp_x, sp_z) - 0.5
				var pier_top := top_y - SKY_TIER_THICKNESS
				var h := pier_top - ground
				if h > 0.6:
					MeshKit.cyl(sky, 0.46, 0.72, h, Vector3(sp_x, ground + h * 0.5, sp_z), dark, Vector3.ZERO, 8, "SkySupportPier")
					MeshKit.box(sky, Vector3(1.25, 0.34, 1.25), Vector3(sp_x, pier_top - 0.17, sp_z), pale, Vector3.ZERO, "SkyPierCapital")
					MeshKit.box(sky, Vector3(1.25, 0.34, 1.25), Vector3(sp_x, ground + 0.4, sp_z), stone, Vector3.ZERO, "SkyPierPlinth")
		# Ember bowls on select landings make the zigzag readable at night.
		if i == 2 or i == 4 or i == 6:
			var bp := Vector3(p.x - sz * 0.5 + 0.45, top_y, p.y - sz * 0.5 + 0.45)
			MeshKit.cyl(sky, 0.2, 0.12, 0.5, bp + Vector3(0, 0.25, 0), mats["iron"], Vector3.ZERO, 8, "SkyBrazierStem")
			MeshKit.cyl(sky, 0.3, 0.18, 0.22, bp + Vector3(0, 0.58, 0), mats["iron_rust"], Vector3.ZERO, 10, "SkyBrazierBowl")
			MeshKit.sphere(sky, 0.18, bp + Vector3(0, 0.74, 0), ember, Vector3(1.0, 1.35, 1.0), Vector3.ZERO, 8, 5, "SkyBrazierFlame")
			var bl := OmniLight3D.new()
			bl.name = "SkyBrazierLight%d" % i
			bl.position = bp + Vector3(0, 1.0, 0)
			bl.light_color = Color(1.0, 0.66, 0.40)
			bl.light_energy = 2.2
			bl.omni_range = 9.0
			bl.omni_attenuation = 1.5
			sky.add_child(bl)
			_flicker.append({"light": bl, "energy": 2.2, "phase": float(i) * 0.9, "speed": 5.4})

	# --- The zigzag ascending ramps between consecutive landings. ------------
	_add_sky_ramp(sky, _sky_edge(0, Vector2(0, -1)), _sky_edge(1, Vector2(0, 1)), SKY_RAMP_WIDTH, pale, "SkyRamp0")
	_add_sky_ramp(sky, _sky_edge(1, Vector2(1, 0)), _sky_edge(2, Vector2(-1, 0)), SKY_RAMP_WIDTH, pale, "SkyRamp1")
	_add_sky_ramp(sky, _sky_edge(2, Vector2(0, 1)), _sky_edge(3, Vector2(0, -1)), SKY_RAMP_WIDTH, pale, "SkyRamp2")
	_add_sky_ramp(sky, _sky_edge(3, Vector2(-1, 0)), _sky_edge(4, Vector2(1, 0)), SKY_RAMP_WIDTH, pale, "SkyRamp3")
	_add_sky_ramp(sky, _sky_edge(4, Vector2(0, 1)), _sky_edge(5, Vector2(0, -1)), SKY_RAMP_WIDTH, pale, "SkyRamp4")
	_add_sky_ramp(sky, _sky_edge(5, Vector2(-1, 0)), _sky_edge(6, Vector2(1, 0)), SKY_RAMP_WIDTH, pale, "SkyRamp5")
	# Diagonal ramp from landing 6 up to landing 7.
	_add_sky_ramp(sky, Vector3(6.0, 24.72, -12.4), Vector3(9.5, 28.72, -3.2), SKY_RAMP_WIDTH, pale, "SkyRamp6")
	# Final span from landing 7 across to the summit.
	_add_sky_ramp(sky, _sky_edge(7, Vector2(-1, 0)), Vector3(SUMMIT_LOCAL.x + SUMMIT_SIZE * 0.5, SUMMIT_TOP_Y, SUMMIT_LOCAL.y), SKY_RAMP_WIDTH, pale, "SkyRamp7")

	# --- Bridge from the sanctuary platform to landing 0, with a ground ramp.
	_add_sky_slab(sky, Vector3(16.4, 0.72, -32.6), Vector2(3.6, 4.4), 0.5, stone, "SkyBridge")
	MeshKit.box(sky, Vector3(3.9, 0.12, 4.7), Vector3(16.4, 0.66, -32.6), pale, Vector3.ZERO, "SkyBridgeTrim")
	_add_sky_ramp(sky, Vector3(16.4, 0.23, -28.5), Vector3(16.4, 0.72, -30.4), 2.4, pale, "SkyBridgeApproach")
	# Broken balustrade posts along the bridge's outer edges.
	for bz in [-33.9, -32.6, -31.3]:
		for bsx in [-1.0, 1.0]:
			MeshKit.box(sky, Vector3(0.22, 0.72, 0.22), Vector3(16.4 + float(bsx) * 1.62, 1.08, float(bz)), pale, Vector3.ZERO, "SkyBridgePost")

	# --- Summit: broad sky altar crowned by a crimson beacon. ----------------
	var cx := SUMMIT_LOCAL.x
	var cz := SUMMIT_LOCAL.y
	var cy := SUMMIT_TOP_Y
	_add_sky_slab(sky, Vector3(cx, cy, cz), Vector2(SUMMIT_SIZE, SUMMIT_SIZE), 0.56, stone, "SkySummit")
	MeshKit.box(sky, Vector3(SUMMIT_SIZE + 0.34, 0.15, SUMMIT_SIZE + 0.34), Vector3(cx, cy - 0.075, cz), pale, Vector3.ZERO, "SkySummitTrim")
	# Stepped gothic corbel under the platform.
	MeshKit.box(sky, Vector3(8.0, 1.0, 8.0), Vector3(cx, cy - 1.06, cz), dark, Vector3.ZERO, "SkySummitCorbelA")
	MeshKit.box(sky, Vector3(5.4, 1.4, 5.4), Vector3(cx, cy - 2.24, cz), stone, Vector3.ZERO, "SkySummitCorbelB")
	MeshKit.box(sky, Vector3(3.0, 1.8, 3.0), Vector3(cx, cy - 3.82, cz), dark, Vector3.ZERO, "SkySummitCorbelC")
	# The great shaft of the sky ruin dropping all the way to the shore.
	var tower_base := terrain_height(cx, cz) - 0.6
	var tower_top := cy - 4.7
	if tower_top > tower_base + 1.0:
		var tower_h := tower_top - tower_base
		MeshKit.cyl(sky, 1.05, 2.0, tower_h, Vector3(cx, tower_base + tower_h * 0.5, cz), dark, Vector3.ZERO, 12, "SkySummitShaft")
		var bands := 6
		for bi in range(1, bands):
			var by := lerpf(tower_base + 2.0, tower_top - 1.0, float(bi) / float(bands))
			MeshKit.cyl(sky, 1.42 - 0.4 * float(bi) / float(bands), 1.52 - 0.4 * float(bi) / float(bands), 0.38, Vector3(cx, by, cz), pale, Vector3.ZERO, 12, "SkySummitBand")
	# Four columns framing the open-air altar.
	for cdx in [-3.6, 3.6]:
		for cdz in [-3.6, 3.6]:
			_ruin_column(sky, Vector3(cx + float(cdx), cy, cz + float(cdz)), 4.5, 0.42, 0.35 * float(cdx + cdz), stone, pale, false)
	# Connecting lintel beams over the columns.
	for bz2 in [-3.6, 3.6]:
		MeshKit.box(sky, Vector3(8.6, 0.46, 0.52), Vector3(cx, cy + 4.62, cz + float(bz2)), pale, Vector3.ZERO, "SkySummitLintel")
	for bx2 in [-3.6, 3.6]:
		MeshKit.box(sky, Vector3(0.52, 0.46, 8.6), Vector3(cx + float(bx2), cy + 4.62, cz), pale, Vector3.ZERO, "SkySummitLintel")
	# Central dais, ash and the crimson-gold beacon.
	MeshKit.cyl(sky, 1.5, 1.7, 0.26, Vector3(cx, cy + 0.13, cz), pale, Vector3.ZERO, 16, "SkyAltarStepA")
	MeshKit.cyl(sky, 1.1, 1.35, 0.26, Vector3(cx, cy + 0.38, cz), stone, Vector3.ZERO, 16, "SkyAltarStepB")
	MeshKit.sphere(sky, 0.78, Vector3(cx, cy + 0.58, cz), mats["ash"], Vector3(1.0, 0.34, 1.0), Vector3.ZERO, 12, 6, "SkyAltarAsh")
	# Tall jagged beacon: layered emissive shards and a floating halo.
	MeshKit.sphere(sky, 0.62, Vector3(cx, cy + 1.75, cz), mats["flame_crimson"], Vector3(0.72, 2.1, 0.72), Vector3(0.0, 0.4, 0.0), 7, 4, "SkyBeaconBody")
	MeshKit.sphere(sky, 0.38, Vector3(cx, cy + 2.05, cz), mats["flame_core"], Vector3(0.7, 2.0, 0.7), Vector3(0.0, 0.2, 0.0), 7, 4, "SkyBeaconCore")
	MeshKit.cone(sky, 0.34, 1.5, Vector3(cx, cy + 3.2, cz), mats["flame_crimson"], Vector3(0.0, 0.6, 0.0), 7, "SkyBeaconTip")
	MeshKit.torus(sky, 0.09, 0.86, Vector3(cx, cy + 2.55, cz), mats["lantern_glass"], Vector3(PI * 0.5, 0, 0), 20, 6, "SkyBeaconHalo")
	summit_light = OmniLight3D.new()
	summit_light.name = "SkySummitBeaconLight"
	summit_light.position = Vector3(cx, cy + 3.2, cz)
	summit_light.light_color = Color(1.0, 0.52, 0.34)
	summit_light.light_energy = 5.2
	summit_light.omni_range = 30.0
	summit_light.omni_attenuation = 1.25
	sky.add_child(summit_light)
	_flicker.append({"light": summit_light, "energy": 5.2, "phase": 2.1, "speed": 4.4})


# ---------------------------------------------------------------------------
# The Vigil Flame hub shrine
# ---------------------------------------------------------------------------

func _build_vigil_shrine() -> void:
	var cp_y := terrain_height(CHECKPOINT_LOCAL.x, CHECKPOINT_LOCAL.z)
	var shrine := Node3D.new()
	shrine.name = "VigilFlame"
	shrine.position = Vector3(CHECKPOINT_LOCAL.x, cp_y, CHECKPOINT_LOCAL.z)
	root_hub.add_child(shrine)
	var stone: Material = mats["sky_stone"]
	var pale: Material = mats["ruin_pale"]

	# Stepped circular plinth worn into the pilgrim road.
	MeshKit.cyl(shrine, 1.62, 1.82, 0.16, Vector3(0, 0.04, 0), stone, Vector3.ZERO, 16, "VigilStepA")
	MeshKit.cyl(shrine, 1.24, 1.42, 0.15, Vector3(0, 0.19, 0), pale, Vector3.ZERO, 16, "VigilStepB")
	MeshKit.cyl(shrine, 0.88, 1.02, 0.16, Vector3(0, 0.34, 0), stone, Vector3.ZERO, 16, "VigilStepC")
	MeshKit.sphere(shrine, 0.66, Vector3(0, 0.47, 0), mats["ash"], Vector3(1.05, 0.36, 1.05), Vector3.ZERO, 12, 6, "VigilAsh")
	# The coiled sword driven point-down into the ash.
	var sword := Node3D.new()
	sword.name = "VigilSword"
	sword.position = Vector3(0.0, 0.48, 0.0)
	sword.rotation = Vector3(0.07, 0.35, 0.10)
	shrine.add_child(sword)
	MeshKit.box(sword, Vector3(0.13, 1.62, 0.055), Vector3(0, 0.81, 0), mats["iron"], Vector3.ZERO, "VigilBlade")
	MeshKit.box(sword, Vector3(0.055, 1.62, 0.075), Vector3(0, 0.81, 0), mats["iron_rust"], Vector3.ZERO, "VigilFuller")
	MeshKit.box(sword, Vector3(0.68, 0.095, 0.13), Vector3(0, 1.64, 0), mats["iron_rust"], Vector3.ZERO, "VigilGuard")
	MeshKit.cyl(sword, 0.05, 0.055, 0.34, Vector3(0, 1.86, 0), mats["leather"], Vector3.ZERO, 8, "VigilGrip")
	MeshKit.sphere(sword, 0.09, Vector3(0, 2.08, 0), mats["iron_rust"], Vector3.ONE, Vector3.ZERO, 8, 5, "VigilPommel")
	# Crimson-gold flame licking up around the blade.
	MeshKit.sphere(shrine, 0.24, Vector3(0.0, 1.02, 0.0), mats["flame_crimson"], Vector3(1.0, 1.5, 1.0), Vector3.ZERO, 8, 5, "VigilFlameBody")
	MeshKit.sphere(shrine, 0.15, Vector3(0.06, 1.34, 0.04), mats["flame_core"], Vector3(0.9, 1.7, 0.9), Vector3.ZERO, 8, 5, "VigilFlameCore")
	MeshKit.cone(shrine, 0.17, 0.95, Vector3(0.0, 1.95, 0.0), mats["flame_crimson"], Vector3(0.0, 0.5, 0.0), 7, "VigilFlameTongue")
	MeshKit.sphere(shrine, 0.11, Vector3(-0.34, 0.98, 0.16), mats["flame_crimson"], Vector3(1.0, 1.3, 1.0), Vector3.ZERO, 7, 4, "VigilFlameWispA")
	MeshKit.sphere(shrine, 0.09, Vector3(0.3, 0.9, -0.24), mats["flame_core"], Vector3(1.0, 1.4, 1.0), Vector3.ZERO, 7, 4, "VigilFlameWispB")
	checkpoint_light = OmniLight3D.new()
	checkpoint_light.name = "VigilFlameLight"
	checkpoint_light.position = Vector3(0, 1.55, 0)
	checkpoint_light.light_color = Color(1.0, 0.58, 0.36)
	checkpoint_light.light_energy = 3.4
	checkpoint_light.omni_range = 13.0
	checkpoint_light.omni_attenuation = 1.35
	shrine.add_child(checkpoint_light)
	_flicker.append({"light": checkpoint_light, "energy": 3.4, "phase": 0.7, "speed": 6.0})

	# Two low waystones flank the shrine's road-side approach.
	for side in [-1.0, 1.0]:
		var sx := float(side) * 2.35
		var stone_h := 1.45 if side < 0.0 else 1.2
		MeshKit.box(shrine, Vector3(0.46, stone_h, 0.36), Vector3(sx, stone_h * 0.5, 0.7), stone, Vector3(0, 0.2 * float(side), 0.04 * float(side)), "VigilWaystone")
		MeshKit.box(shrine, Vector3(0.56, 0.12, 0.46), Vector3(sx, stone_h + 0.05, 0.7), pale, Vector3.ZERO, "VigilWaystoneCap")
		MeshKit.box(shrine, Vector3(0.12, 0.32, 0.04), Vector3(sx, 0.82, 0.88), mats["ember"], Vector3.ZERO, "VigilWaystoneRune")
		MeshKit.static_box(shrine, Vector3(0.5, stone_h, 0.4), Vector3(sx, stone_h * 0.5, 0.7), Vector3.ZERO, "VigilWaystoneCol")


# ---------------------------------------------------------------------------
# Hub gateways & waystones marking the two looping routes
# ---------------------------------------------------------------------------

func _build_hub_routes() -> void:
	var stone: Material = mats["ruin"]
	var pale: Material = mats["ruin_pale"]
	# Two broken gateway arches at the east and west exits of the hub.
	_route_arch(Vector3(0.6, 0.0, -12.25), Vector3(7.0, 0.0, -1.5), stone, pale, "EastGatewayArch")
	_route_arch(Vector3(-7.2, 0.0, -13.27), Vector3(-6.0, 0.0, -2.5), stone, pale, "WestGatewayArch")

	# Flanking waystones at the interior bends of each loop.
	var chains := [BRANCH_EAST, BRANCH_EAST_RETURN, BRANCH_WEST, BRANCH_WEST_RETURN]
	for chain in chains:
		var pts: Array = chain
		for i in range(1, pts.size() - 1):
			var cur: Vector2 = pts[i]
			var prev: Vector2 = pts[i - 1]
			var nxt: Vector2 = pts[i + 1]
			var dir_a := (cur - prev).normalized()
			var dir_b := (nxt - cur).normalized()
			var along := (dir_a + dir_b)
			if along.length() < 0.01:
				along = dir_b
			along = along.normalized()
			var perp := Vector2(-along.y, along.x)
			for side in [-1.0, 1.0]:
				var wp := cur + perp * (2.85 * float(side))
				var gy := terrain_height(wp.x, wp.y)
				var node := Node3D.new()
				node.name = "LoopWaystone"
				node.position = Vector3(wp.x, gy, wp.y)
				node.rotation.y = atan2(along.x, along.y)
				root_hub.add_child(node)
				var h := 1.25 + 0.22 * absf(sin(float(i) * 1.7 + float(side)))
				MeshKit.box(node, Vector3(0.42, h, 0.32), Vector3(0, h * 0.5, 0), pale, Vector3(0.0, 0.0, 0.05 * float(side)), "Waystone")
				MeshKit.box(node, Vector3(0.5, 0.11, 0.4), Vector3(0, h + 0.04, 0), stone, Vector3.ZERO, "WaystoneCap")
				MeshKit.box(node, Vector3(0.12, 0.3, 0.04), Vector3(0, 0.72, 0.19), mats["ember"], Vector3.ZERO, "WaystoneRune")
				MeshKit.static_box(node, Vector3(0.46, h, 0.36), Vector3(0, h * 0.5, 0), Vector3.ZERO, "WaystoneCol")


func _route_arch(pos: Vector3, dir: Vector3, stone: Material, pale: Material, nm: String) -> void:
	var gy := terrain_height(pos.x, pos.z)
	var node := Node3D.new()
	node.name = nm
	node.position = Vector3(pos.x, gy, pos.z)
	node.rotation.y = atan2(dir.x, dir.z)
	root_hub.add_child(node)
	for side in [-1.0, 1.0]:
		var sx := float(side) * 1.95
		MeshKit.box(node, Vector3(0.95, 3.5, 0.95), Vector3(sx, 1.75, 0), stone, Vector3.ZERO, "ArchPier")
		MeshKit.box(node, Vector3(1.14, 0.3, 1.14), Vector3(sx, 0.15, 0), pale, Vector3.ZERO, "ArchPlinth")
		MeshKit.box(node, Vector3(1.16, 0.28, 1.16), Vector3(sx, 3.56, 0), pale, Vector3.ZERO, "ArchCapital")
		MeshKit.static_box(node, Vector3(0.98, 3.5, 0.98), Vector3(sx, 1.75, 0), Vector3.ZERO, "ArchPierCol")
	MeshKit.box(node, Vector3(5.1, 0.62, 1.06), Vector3(0, 3.95, 0), stone, Vector3.ZERO, "ArchLintel")
	MeshKit.box(node, Vector3(3.2, 0.34, 0.9), Vector3(0, 4.42, 0), pale, Vector3.ZERO, "ArchCrown")
	MeshKit.box(node, Vector3(0.26, 0.42, 0.14), Vector3(0, 3.94, 0.52), mats["ember"], Vector3.ZERO, "ArchKeystoneRune")


func _ruin_column(parent: Node, base: Vector3, height: float, radius: float, yaw: float, st: Material, sp: Material, broken: bool = false) -> void:
	var col := Node3D.new()
	col.name = "Column"
	col.position = base
	col.rotation.y = yaw
	parent.add_child(col)
	MeshKit.box(col, Vector3(radius * 2.7, 0.34, radius * 2.7), Vector3(0, 0.17, 0), sp, Vector3.ZERO, "ColumnPlinth")
	MeshKit.cyl(col, radius * 1.25, radius * 1.45, 0.24, Vector3(0, 0.46, 0), st, Vector3.ZERO, 14, "ColumnBase")
	var shaft_h := height - 1.1 if not broken else height
	MeshKit.cyl(col, radius * 0.88, radius, shaft_h, Vector3(0, 0.58 + shaft_h * 0.5, 0), st, Vector3.ZERO, 14, "ColumnShaft")
	if broken:
		MeshKit.cyl(col, radius * 0.6, radius * 0.86, 0.3, Vector3(0.03, 0.58 + shaft_h + 0.08, 0.0), sp, Vector3(0.12, 0, 0.15), 12, "ColumnBreak")
	else:
		MeshKit.cyl(col, radius * 1.35, radius * 0.92, 0.34, Vector3(0, height - 0.36, 0), sp, Vector3.ZERO, 14, "ColumnCapital")
		MeshKit.box(col, Vector3(radius * 2.9, 0.26, radius * 2.9), Vector3(0, height - 0.06, 0), sp, Vector3.ZERO, "ColumnAbacus")
	# A small collider so the hunter and scorpions cannot walk through it.
	var body := MeshKit.static_box(col, Vector3(radius * 2.1, maxf(shaft_h, 1.0), radius * 2.1), Vector3(0, shaft_h * 0.5 + 0.3, 0), Vector3.ZERO, "ColumnCollider")
	body.collision_layer = 1


func _build_npc() -> void:
	npc = Node3D.new()
	npc.name = "Wanderer"
	npc.position = NPC_LOCAL
	root_ruin.add_child(npc)
	npc.rotation.y = 0.0  # built facing +Z, toward the gate

	var robe: Material = mats["npc_robe"]
	var robe_l: Material = mats["npc_robe_l"]
	var skin: Material = mats["npc_skin"]
	var hair: Material = mats["npc_hair"]
	var leather: Material = mats["leather"]
	var wood: Material = mats["wood_mid"]

	var rig := Node3D.new()
	rig.name = "Rig"
	npc.add_child(rig)
	npc_body = rig

	# Boots, legs, tunic skirt, torso.
	for s in [-1.0, 1.0]:
		MeshKit.box(rig, Vector3(0.19, 0.16, 0.36), Vector3(float(s) * 0.14, 0.08, 0.05), leather, Vector3.ZERO, "Boot")
		MeshKit.cyl(rig, 0.10, 0.09, 0.78, Vector3(float(s) * 0.14, 0.54, 0.0), mats["npc_robe"], Vector3.ZERO, 8, "Leg")
	MeshKit.cyl(rig, 0.31, 0.42, 0.95, Vector3(0, 1.04, 0.0), robe, Vector3.ZERO, 12, "RobeSkirt")
	MeshKit.cyl(rig, 0.35, 0.31, 0.62, Vector3(0, 1.66, 0.0), robe_l, Vector3.ZERO, 12, "Tunic")
	MeshKit.cyl(rig, 0.36, 0.36, 0.09, Vector3(0, 1.36, 0.0), leather, Vector3.ZERO, 12, "Belt")
	MeshKit.box(rig, Vector3(0.5, 1.25, 0.14), Vector3(0, 1.24, -0.28), robe, Vector3(-0.08, 0, 0), "CloakBack")
	MeshKit.box(rig, Vector3(0.2, 1.18, 0.42), Vector3(-0.36, 1.26, -0.06), robe, Vector3(0, 0.25, 0.12), "CloakSideL")
	MeshKit.box(rig, Vector3(0.2, 1.18, 0.42), Vector3(0.36, 1.26, -0.06), robe, Vector3(0, -0.25, -0.12), "CloakSideR")
	# Hood, head, weathered face, grey beard.
	MeshKit.sphere(rig, 0.31, Vector3(0, 2.16, -0.05), robe, Vector3(1.0, 1.06, 1.08), Vector3.ZERO, 12, 7, "Hood")
	MeshKit.sphere(rig, 0.165, Vector3(0, 2.14, 0.13), skin, Vector3(0.95, 1.1, 0.95), Vector3.ZERO, 12, 7, "Head")
	MeshKit.cone(rig, 0.13, 0.34, Vector3(0, 1.9, 0.17), hair, Vector3(PI, 0, 0), 8, "Beard")
	MeshKit.box(rig, Vector3(0.24, 0.035, 0.05), Vector3(0, 2.20, 0.27), hair, Vector3.ZERO, "Brow")
	MeshKit.sphere(rig, 0.022, Vector3(-0.062, 2.155, 0.272), mats["wood_black"], Vector3.ONE, Vector3.ZERO, 6, 3, "EyeL")
	MeshKit.sphere(rig, 0.022, Vector3(0.062, 2.155, 0.272), mats["wood_black"], Vector3.ONE, Vector3.ZERO, 6, 3, "EyeR")
	# Sleeves & hands, right arm holding a tall lantern staff.
	MeshKit.capsule(rig, 0.085, 0.72, Vector3(-0.42, 1.62, 0.08), robe_l, Vector3(0.18, 0, -0.2), Vector3.ONE, "SleeveL")
	MeshKit.capsule(rig, 0.085, 0.7, Vector3(0.44, 1.62, 0.16), robe_l, Vector3(-0.55, 0, 0.16), Vector3.ONE, "SleeveR")
	MeshKit.sphere(rig, 0.075, Vector3(-0.46, 1.27, 0.18), skin, Vector3.ONE, Vector3.ZERO, 8, 5, "HandL")
	MeshKit.sphere(rig, 0.078, Vector3(0.52, 1.45, 0.42), skin, Vector3.ONE, Vector3.ZERO, 8, 5, "HandR")
	# Staff with a hanging lantern.
	_taper_between(rig, Vector3(0.58, 0.0, 0.46), Vector3(0.54, 2.35, 0.5), 0.045, 0.035, wood, 8, "Staff")
	MeshKit.box(rig, Vector3(0.5, 0.06, 0.06), Vector3(0.34, 2.3, 0.5), wood, Vector3.ZERO, "StaffHook")
	_cyl_between(rig, Vector3(0.12, 2.28, 0.5), Vector3(0.12, 2.04, 0.5), 0.015, mats["iron"], 4, "LanternChain")
	MeshKit.cyl(rig, 0.09, 0.11, 0.08, Vector3(0.12, 2.02, 0.5), mats["iron"], Vector3.ZERO, 8, "LanternCap")
	MeshKit.box(rig, Vector3(0.16, 0.24, 0.16), Vector3(0.12, 1.87, 0.5), mats["lantern_glass"], Vector3.ZERO, "LanternGlass")
	MeshKit.box(rig, Vector3(0.02, 0.26, 0.02), Vector3(0.03, 1.87, 0.5), mats["iron"], Vector3.ZERO, "LanternBar1")
	MeshKit.box(rig, Vector3(0.02, 0.26, 0.02), Vector3(0.21, 1.87, 0.5), mats["iron"], Vector3.ZERO, "LanternBar2")
	MeshKit.box(rig, Vector3(0.2, 0.05, 0.2), Vector3(0.12, 1.72, 0.5), mats["iron"], Vector3.ZERO, "LanternBase")
	# Warm personal lantern light so the wanderer reads in the shadowed chamber.
	var ll := OmniLight3D.new()
	ll.name = "WandererLantern"
	ll.position = Vector3(0.12, 1.9, 0.62)
	ll.light_color = Color(1.0, 0.76, 0.45)
	ll.light_energy = 1.8
	ll.omni_range = 6.5
	ll.omni_attenuation = 1.5
	rig.add_child(ll)


# ---------------------------------------------------------------------------
# Dark horse & cloaked rider
# ---------------------------------------------------------------------------

func _build_horse_and_rider() -> void:
	var node := Node3D.new()
	node.name = "DarkRider"
	var hy := terrain_height(HORSE_LOCAL.x, HORSE_LOCAL.z)
	node.position = Vector3(HORSE_LOCAL.x, hy, HORSE_LOCAL.z)
	node.rotation.y = -1.05  # angled across the route, watching the hunter
	root_props.add_child(node)
	var horse: Material = mats["horse"]
	var mane: Material = mats["horse_mane"]
	var cloak: Material = mats["cloak"]
	var trim: Material = mats["cloak_trim"]
	var leather: Material = mats["leather"]

	# Horse body, oriented with its head toward local +Z.
	MeshKit.capsule(node, 0.44, 2.0, Vector3(0, 1.46, 0.0), horse, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 1.08), "Body")
	MeshKit.sphere(node, 0.46, Vector3(0, 1.48, 0.72), horse, Vector3(0.92, 1.0, 1.0), Vector3.ZERO, 12, 7, "Chest")
	MeshKit.sphere(node, 0.47, Vector3(0, 1.52, -0.72), horse, Vector3(0.95, 1.02, 1.0), Vector3.ZERO, 12, 7, "Rump")
	MeshKit.capsule(node, 0.25, 1.25, Vector3(0, 2.08, 0.86), horse, Vector3(0.62, 0, 0), Vector3(1.0, 1.0, 1.0), "Neck")
	MeshKit.sphere(node, 0.26, Vector3(0, 2.46, 1.14), horse, Vector3(0.82, 0.9, 1.1), Vector3(0.3, 0, 0), 12, 7, "Head")
	MeshKit.box(node, Vector3(0.24, 0.26, 0.46), Vector3(0, 2.32, 1.44), horse, Vector3(0.42, 0, 0), "Muzzle")
	MeshKit.sphere(node, 0.055, Vector3(0.105, 2.52, 1.24), mats["wood_black"], Vector3.ONE, Vector3.ZERO, 6, 3, "EyeR")
	MeshKit.sphere(node, 0.055, Vector3(-0.105, 2.52, 1.24), mats["wood_black"], Vector3.ONE, Vector3.ZERO, 6, 3, "EyeL")
	for s in [-1.0, 1.0]:
		MeshKit.cone(node, 0.055, 0.22, Vector3(float(s) * 0.13, 2.72, 1.04), horse, Vector3(-0.12, 0, -float(s) * 0.16), 6, "Ear")
	# Mane: ridge of short dark tufts down the neck.
	for mi in range(6):
		var mu := float(mi) / 5.0
		MeshKit.box(node, Vector3(0.1, 0.26, 0.2), Vector3(0, lerpf(2.22, 2.68, mu) + 0.1, lerpf(0.64, 1.08, mu)), mane, Vector3(0.62, 0, 0.12 * (1.0 if mi % 2 == 0 else -1.0)), "ManeTuft")
	# Tail.
	MeshKit.capsule(node, 0.11, 1.35, Vector3(0, 1.22, -1.06), mane, Vector3(0.34, 0, 0.06), Vector3.ONE, "Tail")
	MeshKit.sphere(node, 0.2, Vector3(0, 0.64, -1.26), mane, Vector3(0.8, 1.4, 0.8), Vector3.ZERO, 8, 5, "TailTuft")
	# Legs.
	for fx in [-1.0, 1.0]:
		for fz in [-1.0, 1.0]:
			var lx: float = fx * 0.27
			var lz: float = fz * 0.66
			MeshKit.capsule(node, 0.115, 0.95, Vector3(lx, 0.98, lz), horse, Vector3(float(fz) * 0.05, 0, 0), Vector3.ONE, "UpperLeg")
			MeshKit.capsule(node, 0.075, 0.86, Vector3(lx, 0.42, lz + float(fz) * 0.03), horse, Vector3.ZERO, Vector3.ONE, "LowerLeg")
			MeshKit.box(node, Vector3(0.18, 0.16, 0.24), Vector3(lx, 0.06, lz + float(fz) * 0.04), mats["wood_black"], Vector3.ZERO, "Hoof")
	# Saddle blanket and girth.
	MeshKit.box(node, Vector3(0.86, 0.12, 0.88), Vector3(0, 1.95, -0.06), trim, Vector3.ZERO, "SaddleBlanket")
	MeshKit.box(node, Vector3(0.94, 0.62, 0.5), Vector3(0.0, 1.66, -0.06), trim, Vector3(0, 0, PI * 0.5), "SaddleCloth")
	MeshKit.box(node, Vector3(0.5, 0.24, 0.6), Vector3(0, 2.06, -0.06), leather, Vector3.ZERO, "Saddle")
	MeshKit.box(node, Vector3(0.08, 0.74, 0.2), Vector3(0, 2.16, 0.32), leather, Vector3(-0.25, 0, 0), "SaddleHorn")

	# Cloaked rider.
	MeshKit.capsule(node, 0.24, 1.05, Vector3(0, 2.62, -0.14), cloak, Vector3(0.1, 0, 0), Vector3.ONE, "RiderTorso")
	MeshKit.cone(node, 0.5, 1.35, Vector3(0, 2.2, -0.36), cloak, Vector3(0.16, 0, 0), 9, "RiderCloak")
	MeshKit.sphere(node, 0.28, Vector3(0, 3.24, -0.08), cloak, Vector3(1.0, 1.12, 1.08), Vector3.ZERO, 12, 7, "RiderHood")
	MeshKit.sphere(node, 0.13, Vector3(0, 3.2, 0.1), mats["wood_inner"], Vector3(0.9, 1.1, 0.8), Vector3.ZERO, 8, 5, "HoodVoid")
	for s in [-1.0, 1.0]:
		var sx: float = s
		# Legs gripping the barrel, boots in stirrups.
		MeshKit.capsule(node, 0.115, 0.9, Vector3(sx * 0.56, 1.72, 0.06), cloak, Vector3(0.0, 0, sx * 0.34), Vector3.ONE, "RiderThigh")
		MeshKit.capsule(node, 0.09, 0.78, Vector3(sx * 0.66, 1.16, 0.16), mats["leather"], Vector3(0.12, 0, sx * 0.05), Vector3.ONE, "RiderBoot")
		MeshKit.box(node, Vector3(0.2, 0.12, 0.34), Vector3(sx * 0.68, 0.82, 0.24), mats["wood_black"], Vector3.ZERO, "RiderFoot")
		# Arms out to the reins.
		MeshKit.capsule(node, 0.085, 0.78, Vector3(sx * 0.3, 2.72, 0.2), cloak, Vector3(-1.02, 0.0, sx * 0.38), Vector3.ONE, "RiderArm")
		MeshKit.sphere(node, 0.085, Vector3(sx * 0.22, 2.5, 0.58), mats["wood_inner"], Vector3.ONE, Vector3.ZERO, 8, 5, "RiderGlove")
		# Tattered cloak tails falling past the horse's flank.
		MeshKit.box(node, Vector3(0.34, 1.3, 0.1), Vector3(sx * 0.58, 1.92, -0.32), cloak, Vector3(0.22, 0, sx * 0.18), "CloakTail")
	# Reins from the gloves to the muzzle.
	_cyl_between(node, Vector3(0.22, 2.5, 0.58), Vector3(0.1, 2.36, 1.42), 0.02, leather, 4, "ReinR")
	_cyl_between(node, Vector3(-0.22, 2.5, 0.58), Vector3(-0.1, 2.36, 1.42), 0.02, leather, 4, "ReinL")
	# A tall lance-like banner planted in the sand beside the rider.
	_taper_between(node, Vector3(1.25, -hy + 0.0, -0.4), Vector3(1.08, 4.9, -0.7), 0.055, 0.035, mats["wood_dark"], 8, "BannerPole")
	var ban := Node3D.new()
	ban.name = "Banner"
	ban.position = Vector3(1.08, 4.65, -0.7)
	node.add_child(ban)
	MeshKit.box(ban, Vector3(0.06, 1.15, 0.62), Vector3(-0.02, -0.5, 0.36), mats["pennant"], Vector3.ZERO, "BannerCloth")
	MeshKit.prism(ban, Vector3(0.06, 0.96, 0.4), Vector3(-0.02, -0.5, 0.86), mats["pennant"], Vector3.ZERO, 0.5, "BannerTail")
	_pennants.append({"node": ban, "phase": 2.1})
	# Small collider so the hunter bumps into the horse rather than clipping.
	MeshKit.static_box(node, Vector3(1.1, 2.2, 2.4), Vector3(0, 1.2, 0), Vector3.ZERO, "HorseCollider")


# ---------------------------------------------------------------------------
# Crow poles, boats, rocks
# ---------------------------------------------------------------------------

func _build_poles() -> void:
	var pole_mat: Material = mats["wood_dark"]
	var crow_mat: Material = mats["crow"]
	var beak_mat: Material = mats["crow_beak"]
	for i in range(POLE_Z.size()):
		var z: float = float(POLE_Z[i])
		var side := 1.0 if i % 2 == 0 else -1.0
		var x := path_x(z) + side * (3.6 + 0.7 * absf(sin(float(i) * 2.3)))
		if i >= 6:
			# Final two approach a little closer in on either side of the ruin.
			x = path_x(z) + side * (5.2 + float(i - 6) * 0.8)
		var gy := terrain_height(x, z)
		var h := 5.0 + 1.3 * absf(sin(float(i) * 1.37))
		var pole := Node3D.new()
		pole.name = "CrowPole%d" % i
		pole.position = Vector3(x, gy, z)
		pole.rotation = Vector3(sin(float(i) * 2.1) * 0.10, float(i) * 1.2, -side * (0.07 + 0.07 * absf(sin(float(i) * 0.9))))
		root_props.add_child(pole)
		_taper_between(pole, Vector3(0, -0.5, 0), Vector3(0, h, 0), 0.095, 0.05, pole_mat, 7, "Pole")
		# Ragged binding cord and a crooked crossbar.
		MeshKit.torus(pole, 0.085, 0.115, Vector3(0, h * 0.86, 0), pole_mat, Vector3.ZERO, 10, 5, "Binding")
		MeshKit.box(pole, Vector3(1.15, 0.075, 0.075), Vector3(0.14, h * 0.72, 0.02), pole_mat, Vector3(0, 0.12, 0.10), "Crossbar")
		MeshKit.box(pole, Vector3(0.07, 0.55, 0.07), Vector3(0.68, h * 0.72 - 0.3, 0.08), pole_mat, Vector3(0.0, 0.12, 0.18), "CrossbarDrop")
		# Rag strips hanging from the crossbar.
		for r in range(2):
			MeshKit.box(pole, Vector3(0.14, 0.6 + 0.25 * float(r), 0.03), Vector3(-0.38 + 0.32 * float(r), h * 0.72 - 0.38, 0.04), mats["pennant"] if r == 0 else mats["sail_dim"], Vector3(0.1 * float(r), 0.1, 0.12 * float(r - 1)), "Rag")
		# Crow-like ornament perched on the tip, facing along the path.
		var crow := Node3D.new()
		crow.name = "CrowOrnament"
		crow.position = Vector3(0, h + 0.06, 0)
		crow.rotation = Vector3(0.0, 0.5 if side > 0.0 else -0.6, 0.1 * sin(float(i)))
		crow.scale = Vector3.ONE * (1.0 + 0.12 * sin(float(i) * 1.9))
		pole.add_child(crow)
		MeshKit.sphere(crow, 0.15, Vector3(0, 0.24, 0.0), crow_mat, Vector3(0.86, 0.95, 1.55), Vector3(-0.25, 0, 0), 10, 6, "CrowBody")
		MeshKit.sphere(crow, 0.095, Vector3(0, 0.36, 0.2), crow_mat, Vector3(0.92, 0.95, 1.0), Vector3.ZERO, 10, 6, "CrowHead")
		MeshKit.cone(crow, 0.048, 0.24, Vector3(0, 0.345, 0.36), beak_mat, Vector3(PI * 0.5 + 0.12, 0, 0), 6, "CrowBeak")
		MeshKit.box(crow, Vector3(0.20, 0.035, 0.44), Vector3(0, 0.24, -0.34), crow_mat, Vector3(0.38, 0, 0), "CrowTail")
		for cs in [-1.0, 1.0]:
			MeshKit.box(crow, Vector3(0.06, 0.22, 0.46), Vector3(float(cs) * 0.15, 0.22, -0.03), crow_mat, Vector3(0.1, 0.0, float(cs) * 0.34), "CrowWing")
			MeshKit.cyl(crow, 0.014, 0.014, 0.14, Vector3(float(cs) * 0.055, 0.07, 0.05), beak_mat, Vector3.ZERO, 5, "CrowLeg")
			MeshKit.box(crow, Vector3(0.07, 0.015, 0.11), Vector3(float(cs) * 0.055, 0.0, 0.07), beak_mat, Vector3.ZERO, "CrowClaw")


func _build_boats_and_rocks() -> void:
	# Half-buried boat hulls. (The eastern sky-ruin footprint stays clear.)
	_add_small_boat(Vector3(12.4, 0.0, 17.6), 0.7, 1.0, 0.16, -0.22)
	_add_small_boat(Vector3(-14.8, 0.0, -11.5), -0.55, 0.9, -0.2, 0.28)
	_add_small_boat(Vector3(26.5, 0.0, 5.0), 0.35, 1.15, 0.3, -0.12)
	_add_small_boat(Vector3(-10.5, 0.0, 21.0), -1.1, 0.8, -0.14, 0.2)

	# Scattered rocks. Keep the route, the hub, the branch loops, the ruin
	# apron and the skyward ruin's footprint clear.
	var placed := 0
	var tries := 0
	while placed < 26 and tries < 300:
		tries += 1
		var x := rng.randf_range(-32.0, 32.0)
		var z := rng.randf_range(-34.0, 33.0)
		if absf(x - path_x(clampf(z, -40.0, 34.0))) < 3.6:
			continue
		if Vector2(x - RUIN_POS.x, z - RUIN_POS.z).length() < 10.0:
			continue
		if Vector2(x - ARK_LOCAL.x, z - ARK_LOCAL.z).length() < 12.0:
			continue
		if Vector2(x - SPAWN_LOCAL.x, z - SPAWN_LOCAL.z).length() < 4.5:
			continue
		if Vector2(x - HORSE_LOCAL.x, z - HORSE_LOCAL.z).length() < 3.0:
			continue
		if not _prop_clear(x, z):
			continue
		_add_rock(Vector3(x, terrain_height(x, z), z), rng.randf_range(0.55, 1.9) * (1.35 if placed % 5 == 0 else 1.0), rng.randf_range(0.0, TAU))
		placed += 1
	# A few deliberate hero boulders flanking the route.
	for b in [
		[Vector3(-11.0, 0.0, 6.0), 2.5], [Vector3(9.5, 0.0, -6.0), 2.1],
		[Vector3(-9.0, 0.0, -22.0), 2.7], [Vector3(17.0, 0.0, 26.0), 2.3],
		[Vector3(-19.0, 0.0, 9.0), 3.0], [Vector3(22.0, 0.0, -4.0), 2.6],
	]:
		var bp: Vector3 = b[0]
		_add_rock(Vector3(bp.x, terrain_height(bp.x, bp.z), bp.z), float(b[1]), rng.randf_range(0.0, TAU))


## Clearance test for prop scatter: keeps the Vigil Flame hub, the loop routes
## and the eastern Skyward Ruin footprint free of random boulders.
func _prop_clear(x: float, z: float) -> bool:
	if x > 14.0 and z < -9.5:
		return false
	if Vector2(x - CHECKPOINT_LOCAL.x, z - CHECKPOINT_LOCAL.z).length() < 5.6:
		return false
	if branch_distance(x, z) < 3.1:
		return false
	if Vector2(x - 16.4, z + 31.0).length() < 6.2:
		return false
	if Vector2(x - 10.0, z + 2.0).length() < 3.8:
		return false
	if Vector2(x + 4.5, z + 4.0).length() < 3.2:
		return false
	return true


func _add_small_boat(pos: Vector3, yaw: float, scl: float, tilt_z: float, tilt_x: float) -> void:
	var gy := terrain_height(pos.x, pos.z)
	var boat := Node3D.new()
	boat.name = "BoatHull"
	boat.position = Vector3(pos.x, gy - 0.22, pos.z)
	boat.rotation = Vector3(tilt_x, yaw, tilt_z)
	boat.scale = Vector3.ONE * scl
	root_props.add_child(boat)
	var wd: Material = mats["wood_dark"]
	var wm: Material = mats["wood_mid"]
	var wb: Material = mats["wood_black"]
	# Keel and V-shaped strakes.
	MeshKit.box(boat, Vector3(1.12, 0.14, 4.6), Vector3(0, 0.06, 0), wb, Vector3.ZERO, "BoatKeel")
	for s in [-1.0, 1.0]:
		MeshKit.box(boat, Vector3(0.15, 0.92, 4.3), Vector3(float(s) * 0.62, 0.44, 0.0), wd, Vector3(0, 0, -float(s) * 0.42), "BoatStrakeLow")
		MeshKit.box(boat, Vector3(0.14, 0.72, 4.5), Vector3(float(s) * 1.02, 0.96, 0.0), wm, Vector3(0, 0, -float(s) * 0.16), "BoatStrakeHigh")
		MeshKit.box(boat, Vector3(0.18, 0.16, 4.6), Vector3(float(s) * 1.10, 1.32, 0.0), wb, Vector3.ZERO, "BoatGunwale")
		# Ribs.
		for rz in [-1.8, -0.6, 0.6, 1.8]:
			MeshKit.box(boat, Vector3(0.1, 0.86, 0.12), Vector3(float(s) * 0.74, 0.62, float(rz)), wb, Vector3(0, 0, -float(s) * 0.34), "BoatRib")
	# Transom and raised bow/stern wedges.
	MeshKit.box(boat, Vector3(1.5, 0.95, 0.2), Vector3(0, 0.76, -2.12), wd, Vector3.ZERO, "BoatStern")
	MeshKit.prism(boat, Vector3(1.7, 0.85, 2.4), Vector3(0, 0.9, 2.55), wd, Vector3(PI * 0.5, 0, 0), 0.5, "BoatBow")
	MeshKit.box(boat, Vector3(1.5, 0.12, 0.3), Vector3(0, 1.22, 2.1), wm, Vector3.ZERO, "BoatBowCap")
	# Thwart benches, broken oar and a stub mast with a scrap of sail.
	MeshKit.box(boat, Vector3(1.95, 0.1, 0.42), Vector3(0, 1.12, -0.7), wm, Vector3.ZERO, "ThwartA")
	MeshKit.box(boat, Vector3(1.75, 0.1, 0.38), Vector3(0, 1.08, 0.85), wm, Vector3(0, 0, 0.08), "ThwartB")
	MeshKit.cyl(boat, 0.07, 0.09, 2.9, Vector3(0.95, 0.42, 0.5), wd, Vector3(0.2, 0.3, 1.12), 7, "BrokenOar")
	_taper_between(boat, Vector3(0, 0.5, -1.1), Vector3(0.08, 3.5, -1.25), 0.085, 0.055, wd, 7, "BoatMast")
	MeshKit.box(boat, Vector3(0.05, 1.15, 1.15), Vector3(0.09, 2.75, -0.62), mats["sail_dim"], Vector3(0.15, 0.2, 0.08), "BoatSailsScrap")
	MeshKit.cyl(boat, 0.03, 0.03, 2.0, Vector3(0.06, 2.4, -1.0), wd, Vector3(0.0, 0, PI * 0.5), 6, "BoatYard")


func _add_rock(pos: Vector3, size: float, yaw: float) -> void:
	var rock := Node3D.new()
	rock.name = "Rock"
	rock.position = pos
	rock.rotation = Vector3(0, yaw, 0)
	root_props.add_child(rock)
	var rm: Material = mats["rock"]
	MeshKit.sphere(rock, size, Vector3(0, size * 0.32, 0), rm, Vector3(1.25, 0.72, 0.95), Vector3(0.12, 0, 0.1), 9, 5, "RockMain")
	MeshKit.sphere(rock, size * 0.55, Vector3(size * 0.88, size * 0.1, size * 0.3), rm, Vector3(1.0, 0.68, 1.15), Vector3(0, 0.6, -0.2), 7, 4, "RockSide")
	MeshKit.sphere(rock, size * 0.42, Vector3(-size * 0.7, size * 0.16, -size * 0.42), rm, Vector3(1.1, 0.82, 0.9), Vector3(0.2, 0.3, 0.25), 7, 4, "RockChip")
	# Sand drift tucked against the base.
	MeshKit.sphere(rock, size * 1.15, Vector3(0, -size * 0.12, 0), sand_mat, Vector3(1.3, 0.24, 1.1), Vector3.ZERO, 10, 5, "RockDrift")


# ---------------------------------------------------------------------------
# Idle animation
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	for entry in _flicker:
		var light: Light3D = entry["light"]
		if not is_instance_valid(light):
			continue
		var base: float = float(entry["energy"])
		var ph: float = float(entry["phase"])
		var sp: float = float(entry["speed"])
		light.light_energy = base * (0.84 + 0.11 * sin(_t * sp + ph) + 0.06 * sin(_t * sp * 2.7 + ph * 1.9))
	for entry in _pennants:
		var node: Node3D = entry["node"]
		if not is_instance_valid(node):
			continue
		var ph2: float = float(entry["phase"])
		node.rotation.y = 0.24 * sin(_t * 1.7 + ph2) + 0.10 * sin(_t * 3.9 + ph2 * 0.7)
		node.rotation.z = 0.06 * sin(_t * 2.3 + ph2 + 0.8)
	if is_instance_valid(npc_body):
		npc_body.rotation.x = 0.015 * sin(_t * 1.2)
		npc_body.position.y = 0.008 * sin(_t * 1.5)
