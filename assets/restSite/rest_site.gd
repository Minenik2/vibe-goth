class_name RestSite
extends Node3D
## A wayside Orthodox cross rest site on the Pale Shore. The cross stands on a
## stepped stone plinth: an upper titulus bar, a broad main crossbar and a
## slanted footrest, with a crimson crystal hovering above it. Cool red embers
## drift off the plinth and motes circle the cross; touching the cross wakes
## the site (brighter crystal, light and particles) and plays a red burst.
## Each site carries a SpawnPoint marker the hunter wakes at after resting or
## travelling here.

@export var site_id: String = "rest_site"
@export var display_name: String = "VIGIL CROSS"
@export var start_lit := false

const DIM_LIGHT_ENERGY := 1.15
const LIT_LIGHT_ENERGY := 3.7
const PULSE_LIGHT_BOOST := 3.4
const DIM_GLOW := 1.15
const LIT_GLOW := 4.8

@onready var _heart: MeshInstance3D = get_node_or_null("Cross/HeartCrystal")
@onready var _light: OmniLight3D = get_node_or_null("CrimsonLight")
@onready var _embers: CPUParticles3D = get_node_or_null("Embers")
@onready var _motes: CPUParticles3D = get_node_or_null("Motes")
@onready var _burst: CPUParticles3D = get_node_or_null("Burst")
@onready var _spawn_point: Marker3D = get_node_or_null("SpawnPoint")

var lit := false
var _t := 0.0
var _pulse := 0.0
var _glow_mats: Array[StandardMaterial3D] = []
var _heart_base_y := 0.0

const GLOW_PATHS := [
	"Cross/HeartCrystal",
	"Cross/Jewel",
	"Cross/RuneUpper",
	"Cross/RuneLower",
	"Plinth/RuneL",
	"Plinth/RuneR",
]


func _ready() -> void:
	# Offset each site's flicker phase so neighbouring crosses breathe out of step.
	_t = float(site_id.hash() & 0xFFFF) * 0.013
	if _heart != null:
		_heart_base_y = _heart.position.y
	for path in GLOW_PATHS:
		var mi := get_node_or_null(path) as MeshInstance3D
		if mi == null:
			continue
		var mat := mi.material_override as StandardMaterial3D
		if mat == null:
			continue
		var copy: StandardMaterial3D = mat.duplicate()
		mi.material_override = copy
		_glow_mats.append(copy)
	set_lit(start_lit, true)


## Wakes or dims the cross. Touching a new cross calls this with `true` and
## pulses the emission; loading a save restores every visited cross lit.
func set_lit(on: bool, instant: bool = false) -> void:
	lit = on
	if _embers != null:
		_embers.emitting = true
	if _motes != null:
		_motes.emitting = true
	_apply_glow()
	if _light != null:
		var base := LIT_LIGHT_ENERGY if lit else DIM_LIGHT_ENERGY
		if instant:
			_light.light_energy = base
	if instant:
		_pulse = 0.0


func is_lit() -> bool:
	return lit


## A hollow red burst of embers and a flash of crimson light on discovery/rest.
func pulse_burst() -> void:
	_pulse = 1.0
	if _burst != null:
		_burst.restart()
		_burst.emitting = true


func get_spawn_world() -> Vector3:
	if _spawn_point != null:
		return _spawn_point.global_position
	return to_global(Vector3(0.0, 0.06, 1.85))


func get_light() -> OmniLight3D:
	return _light


func _apply_glow() -> void:
	var energy := LIT_GLOW if lit else DIM_GLOW
	for mat in _glow_mats:
		if mat != null:
			mat.emission_energy_multiplier = energy


func _process(delta: float) -> void:
	_t += delta
	var base := LIT_LIGHT_ENERGY if lit else DIM_LIGHT_ENERGY
	var flick := 0.88 + 0.09 * sin(_t * 5.3) + 0.05 * sin(_t * 11.7 + 0.8)
	if _light != null:
		_light.light_energy = base * flick + _pulse * PULSE_LIGHT_BOOST
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 1.9)
	if _heart != null:
		_heart.rotation.y = _t * (1.6 if lit else 0.55)
		_heart.position.y = _heart_base_y + sin(_t * (1.8 if lit else 1.1)) * 0.05
	if not _glow_mats.is_empty():
		var glow_base := LIT_GLOW if lit else DIM_GLOW
		var glow := glow_base * (1.0 + _pulse * 0.85 + 0.07 * sin(_t * 6.1))
		for mat in _glow_mats:
			if mat != null:
				mat.emission_energy_multiplier = glow
