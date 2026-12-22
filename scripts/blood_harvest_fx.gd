class_name BloodHarvestFX
extends Node3D
## Crimson droplets streaming from a slain enemy's husk into the hunter's
## left hand while the absorb binding is held. Driven by CombatDirector-style
## calls to `start()` / `set_endpoints()` / `advance()` / `stop()` so it stays
## in step with the harvest channel.

const DROP_COUNT := 14

var _drops: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _active := false
var _t := 0.0


func _ready() -> void:
	name = "BloodHarvestFX"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.10, 0.12)
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.10, 0.12)
	mat.emission_energy_multiplier = 5.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := SphereMesh.new()
	mesh.radius = 0.055
	mesh.height = 0.11
	mesh.radial_segments = 8
	mesh.rings = 4
	for i in range(DROP_COUNT):
		var mi := MeshInstance3D.new()
		mi.name = "Drop%d" % i
		mi.mesh = mesh
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_drops.append(mi)
	# A faint dark-crimson glow travels with the stream so it reads in the
	# Pale Shore's overcast light.
	_light = OmniLight3D.new()
	_light.name = "BloodGlow"
	_light.light_color = Color(1.0, 0.16, 0.16)
	_light.light_energy = 0.0
	_light.omni_range = 4.0
	_light.omni_attenuation = 1.6
	add_child(_light)
	visible = false


func start() -> void:
	_active = true
	_t = 0.0
	visible = true
	for d in _drops:
		d.visible = true


func stop() -> void:
	_active = false
	visible = false
	if _light != null:
		_light.light_energy = 0.0
	for d in _drops:
		if is_instance_valid(d):
			d.visible = false


func is_active() -> bool:
	return _active


func set_endpoints(from: Vector3, to: Vector3) -> void:
	_from = from
	_to = to


func advance(delta: float) -> void:
	if not _active:
		return
	_t += delta
	var span := _from.distance_to(_to)
	var arc := clampf(0.28 + span * 0.10, 0.28, 0.85)
	var swirl_amp := clampf(span * 0.12, 0.06, 0.24)
	for i in range(_drops.size()):
		var d := _drops[i]
		var u := fmod(_t * 1.05 + float(i) / float(DROP_COUNT), 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		var pos := _from.lerp(_to, e)
		pos.y += sin(e * PI) * arc
		var ang := _t * 7.0 + float(i) * 1.7
		pos.x += cos(ang) * swirl_amp * sin(e * PI)
		pos.z += sin(ang) * swirl_amp * sin(e * PI)
		d.global_position = pos
		var pulse := 0.55 + 0.7 * sin(e * PI) + 0.12 * sin(ang * 2.0)
		d.scale = Vector3.ONE * maxf(0.25, pulse)
		d.visible = true
	if _light != null:
		_light.global_position = _to
		_light.light_energy = 1.6 + 0.45 * sin(_t * 15.0)
