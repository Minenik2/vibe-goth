class_name CrimsonRelic
extends Node3D
## A floating blood-crystal reliquary with a rune circle, light column and
## rising motes. Collected simply by walking up to it.

signal collected(relic: CrimsonRelic)

var relic_title := "Tear of Dawn"
var relic_roman := "I"
var relic_flavor := ""
var collected_flag := false
var _visual: Node3D
var _light: OmniLight3D
var _ring: MeshInstance3D
var _column: MeshInstance3D
var _crystal_mat: ShaderMaterial
var _t := 0.0
var _phase := 0.0
var _base_visual_y := 1.15
var _collect_t := 0.0


func setup(data: Dictionary, index: int) -> void:
	relic_title = data.get("name", "Relic")
	relic_roman = data.get("roman", str(index + 1))
	relic_flavor = data.get("flavor", "")
	_phase = float(index) * 1.37
	position = data["pos"]


func _ready() -> void:
	name = "Relic_" + relic_roman
	_build()


func _make_soft_particle_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 48
	tex.height = 48
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.98, 0.5)
	m.albedo_texture = tex
	return m


func _glow_mat(color: Color, energy: float, alpha: float = 1.0, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.roughness = 0.35
	if alpha < 1.0 or additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	else:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
	return m


func _build() -> void:
	# Ground sigil: concentric glowing rings with rune ticks.
	var ring_mat := _glow_mat(Color(1.0, 0.10, 0.16), 3.0)
	_ring = MeshKit.torus(self, 0.48, 0.535, Vector3(0, 0.06, 0), ring_mat, Vector3.ZERO, 36, 6, "RuneRing")
	MeshKit.torus(self, 0.24, 0.265, Vector3(0, 0.062, 0), ring_mat, Vector3.ZERO, 28, 5, "InnerRuneRing")
	for i in range(8):
		var a := TAU * float(i) / 8.0
		var tick := MeshKit.box(self, Vector3(0.045, 0.02, 0.14), Vector3(cos(a) * 0.40, 0.06, sin(a) * 0.40), ring_mat, Vector3(0, -a + PI * 0.5, 0), "RuneTick")
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A handful of broken stones around the sigil to seat it in the world.
	var stone_mat := _glow_mat(Color(0.09, 0.085, 0.115), 0.0)
	for k in range(5):
		var sa := float(k) * 1.26 + _phase
		MeshKit.box(self, Vector3(0.22, 0.12, 0.16), Vector3(cos(sa) * 0.68, 0.035, sin(sa) * 0.68), stone_mat, Vector3(0.1 * k, sa, 0.08), "SigilStone")

	# Floating crystal cluster.
	_visual = Node3D.new()
	_visual.name = "CrystalVisual"
	_visual.position = Vector3(0, _base_visual_y, 0)
	add_child(_visual)
	_crystal_mat = ShaderMaterial.new()
	_crystal_mat.shader = load("res://shaders/crystal.gdshader")
	_crystal_mat.set_shader_parameter("energy", 2.6)

	# Main double-terminated crystal (two cones joined at the widest point).
	MeshKit.cone(_visual, 0.21, 0.62, Vector3(0, 0.31, 0), _crystal_mat, Vector3.ZERO, 6, "CrystalTop")
	MeshKit.cone(_visual, 0.21, 0.36, Vector3(0, -0.18, 0), _crystal_mat, Vector3(PI, 0, 0), 6, "CrystalBottom")
	# Smaller shards orbiting / leaning off the core.
	MeshKit.cone(_visual, 0.10, 0.34, Vector3(0.24, 0.04, 0.06), _crystal_mat, Vector3(0.2, 0, -0.55), 5, "ShardA")
	MeshKit.cone(_visual, 0.10, 0.22, Vector3(0.24, -0.08, 0.06), _crystal_mat, Vector3(0.2 + PI, 0, -0.55), 5, "ShardAB")
	MeshKit.cone(_visual, 0.085, 0.28, Vector3(-0.19, -0.02, -0.08), _crystal_mat, Vector3(-0.15, 0, 0.62), 5, "ShardB")
	MeshKit.cone(_visual, 0.085, 0.18, Vector3(-0.19, -0.11, -0.08), _crystal_mat, Vector3(-0.15 + PI, 0, 0.62), 5, "ShardBB")
	MeshKit.cone(_visual, 0.065, 0.2, Vector3(-0.02, 0.02, -0.22), _crystal_mat, Vector3(0.72, 0, 0.05), 5, "ShardC")
	# Inner incandescent core.
	var core_mat := _glow_mat(Color(1.0, 0.55, 0.4), 5.0)
	MeshKit.sphere(_visual, 0.075, Vector3(0, 0.06, 0), core_mat, Vector3(1, 1.5, 1), Vector3.ZERO, 8, 4, "HotCore")

	# Faint vertical pillar of light.
	var col_mesh := MeshInstance3D.new()
	col_mesh.name = "LightColumn"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.2
	cyl.height = 6.0
	cyl.radial_segments = 12
	cyl.cap_top = false
	cyl.cap_bottom = false
	col_mesh.mesh = cyl
	col_mesh.material_override = _glow_mat(Color(1.0, 0.08, 0.14), 1.0, 0.10, true)
	col_mesh.position = Vector3(0, 3.1, 0)
	col_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(col_mesh)
	_column = col_mesh

	# Rising motes.
	var p := CPUParticles3D.new()
	p.name = "RelicMotes"
	p.position = Vector3(0, 0.3, 0)
	p.amount = 20
	p.lifetime = 2.8
	p.preprocess = 2.8
	p.randomness = 0.7
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.48
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 0.35, 0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.85
	p.damping_min = 0.05
	p.damping_max = 0.2
	p.scale_amount_min = 0.04
	p.scale_amount_max = 0.10
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.4, 0.25, 0.0), Color(1.0, 0.3, 0.2, 0.9), Color(1.0, 0.12, 0.12, 0.65), Color(0.6, 0.02, 0.05, 0.0)])
	p.color_ramp = grad
	p.mesh = QuadMesh.new()
	(p.mesh as QuadMesh).size = Vector2(1, 1)
	p.material_override = _make_soft_particle_mat()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)

	_light = OmniLight3D.new()
	_light.name = "RelicGlow"
	_light.position = Vector3(0, 1.25, 0)
	_light.light_color = Color(1.0, 0.15, 0.2)
	_light.light_energy = 2.1
	_light.omni_range = 6.5
	_light.omni_attenuation = 1.45
	_light.shadow_enabled = false
	add_child(_light)


func _process(delta: float) -> void:
	_t += delta
	if collected_flag:
		_collect_t += delta
		var k := clampf(_collect_t / 0.55, 0.0, 1.0)
		_visual.position.y = _base_visual_y + k * 1.1
		_visual.rotation.y += delta * 9.0
		_visual.scale = Vector3.ONE * (1.0 + 0.5 * sin(k * PI)) * (1.0 - k * k)
		_light.light_energy = 2.1 + 8.0 * (1.0 - k) * k
		_light.omni_range = 6.5 + 5.0 * k
		_ring.scale = Vector3.ONE * (1.0 + k * 1.6)
		_ring.transparency = k
		_column.scale = Vector3(1.0 + k * 2.0, 1.0, 1.0 + k * 2.0)
		_crystal_mat.set_shader_parameter("collected", k)
		if _collect_t >= 0.6:
			queue_free()
		return
	var bob := sin(_t * 1.9 + _phase) * 0.11
	_visual.position.y = _base_visual_y + bob
	_visual.rotation.y += delta * 0.75
	_visual.rotation.z = sin(_t * 0.9 + _phase) * 0.06
	_light.light_energy = 1.9 + 0.3 * sin(_t * 2.7 + _phase)
	_ring.rotation.y += delta * 0.25


func collect() -> void:
	if collected_flag:
		return
	collected_flag = true
	collected.emit(self)
