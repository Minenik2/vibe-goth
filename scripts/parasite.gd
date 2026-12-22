class_name HandParasite
extends Node3D
## Gooey black parasite from the cathedral. It latches onto the hunter's left
## hand during the story cutscene: a glistening tar-black blob that swells from
## a drip into a pulsing mass with curling tendrils and one sickly pale eye.
## Everything is procedural and animated in `_process`.

var _mat: StandardMaterial3D
var _mat_eye: StandardMaterial3D
var _body: Node3D
var _blobs: Array = []
var _tendrils: Array = []
var _drips: Array = []
var _t := 0.0
var _growth := 0.0
var _target_growth := 1.0
var _frenzy := 0.0
var _active := false


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.012, 0.010, 0.018)
	_mat.roughness = 0.08
	_mat.metallic = 0.25
	_mat.metallic_specular = 0.85
	_mat.rim_enabled = true
	_mat.rim = 0.9
	_mat.rim_tint = 0.25
	_mat.emission_enabled = true
	_mat.emission = Color(0.06, 0.03, 0.10)
	_mat.emission_energy_multiplier = 0.35

	_mat_eye = StandardMaterial3D.new()
	_mat_eye.albedo_color = Color(0.90, 0.88, 0.72)
	_mat_eye.roughness = 0.25
	_mat_eye.emission_enabled = true
	_mat_eye.emission = Color(0.95, 0.86, 0.55)
	_mat_eye.emission_energy_multiplier = 2.4

	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)

	# Main glossy mass wrapped around the glove.
	MeshKit.sphere(_body, 0.082, Vector3(0.0, 0.0, 0.02), _mat, Vector3(1.08, 0.92, 1.0), Vector3.ZERO, 14, 9, "Core")
	_blobs.append(_body.get_node("Core"))
	# Lumpy satellite blobs that swallow the fingers and wrist.
	var lump_specs := [
		[0.052, Vector3(0.045, -0.055, 0.035)],
		[0.046, Vector3(-0.05, -0.04, 0.015)],
		[0.040, Vector3(0.015, -0.085, 0.06)],
		[0.034, Vector3(-0.03, 0.06, -0.02)],
		[0.030, Vector3(0.06, 0.045, -0.03)],
	]
	for i in range(lump_specs.size()):
		var spec: Array = lump_specs[i]
		var lump := MeshKit.sphere(_body, float(spec[0]), spec[1], _mat, Vector3(1.0, 0.9, 1.0), Vector3.ZERO, 10, 6, "Lump%d" % i)
		_blobs.append(lump)

	# Tar tendrils creeping up the forearm (local +Y runs back up the arm).
	for i in range(4):
		var ang := float(i) * TAU / 4.0 + 0.4
		var root := Node3D.new()
		root.name = "Tendril%d" % i
		root.position = Vector3(cos(ang) * 0.035, 0.05, sin(ang) * 0.035)
		root.rotation = Vector3(sin(ang) * 0.35, 0.0, -cos(ang) * 0.35)
		_body.add_child(root)
		var prev := root
		for seg in range(4):
			var nxt := Node3D.new()
			nxt.position = Vector3(0.0, 0.062 - 0.006 * float(seg), 0.0)
			prev.add_child(nxt)
			MeshKit.capsule(nxt, 0.020 - 0.0035 * float(seg), 0.075, Vector3(0.0, 0.02, 0.0), _mat, Vector3.ZERO, Vector3(1.0, 1.0, 0.75), "Seg")
			prev = nxt
		_tendrils.append({"root": root, "phase": float(i) * 1.7, "dir": ang})

	# Dripping strands hanging off the hand.
	for i in range(3):
		var d := Node3D.new()
		d.name = "Drip%d" % i
		d.position = Vector3(-0.035 + 0.035 * float(i), -0.07, 0.03 + 0.015 * float(i))
		_body.add_child(d)
		MeshKit.capsule(d, 0.011, 0.075 + 0.02 * float(i), Vector3(0.0, -0.055, 0.0), _mat, Vector3.ZERO, Vector3.ONE, "Strand")
		MeshKit.sphere(d, 0.017, Vector3(0.0, -0.105 - 0.02 * float(i), 0.0), _mat, Vector3(1.0, 1.25, 1.0), Vector3.ZERO, 8, 5, "Bead")
		_drips.append({"node": d, "phase": float(i) * 2.1})

	# One pale, sickly eye peering out of the goo.
	var eye_socket := MeshKit.sphere(_body, 0.026, Vector3(0.02, 0.022, 0.085), _mat, Vector3(1.1, 0.9, 0.6), Vector3.ZERO, 10, 6, "EyeSocket")
	var eye := MeshKit.sphere(eye_socket, 0.014, Vector3(0.0, 0.0, 0.018), _mat_eye, Vector3(1.0, 0.82, 0.6), Vector3.ZERO, 10, 6, "Eye")
	var pupil := MeshKit.sphere(eye, 0.006, Vector3(0.0, 0.0, 0.011), _mat, Vector3(0.45, 1.0, 0.5), Vector3.ZERO, 8, 4, "Pupil")
	pupil.name = "Pupil"
	_body.set_meta("eye", eye)
	grow(0.0)
	visible = false


func set_active(on: bool) -> void:
	_active = on
	if on:
		visible = true
	else:
		visible = false
		_frenzy = 0.0


func is_active() -> bool:
	return _active


func grow(amount: float) -> void:
	_target_growth = clampf(amount, 0.0, 1.0)
	_growth = _target_growth
	_apply_scale()


func set_frenzy(amount: float) -> void:
	_frenzy = clampf(amount, 0.0, 1.0)


func _apply_scale() -> void:
	var g := clampf(_growth, 0.0, 1.0)
	# Slight elastic overshoot as the blob latches on.
	var over := 1.0 + 0.22 * sin(g * PI) * (1.0 - g)
	var s := maxf(g, 0.0001) * over
	_body.scale = Vector3(s, s, s)
	if _body.get_meta("eye") != null:
		(_body.get_meta("eye") as Node3D).scale = Vector3.ONE * (1.0 + 0.35 * _frenzy)


func _process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	_growth = move_toward(_growth, _target_growth, delta * 0.9)
	var g := clampf(_growth, 0.0, 1.0)
	var over := 1.0 + 0.22 * sin(g * PI) * (1.0 - g)
	var beat := 5.2 + 3.5 * _frenzy
	var pulse := 1.0 + (0.045 + 0.05 * _frenzy) * sin(_t * beat) + 0.02 * sin(_t * beat * 2.3 + 0.8)
	var s := maxf(g, 0.0001) * over * pulse * (1.0 + 0.10 * _frenzy)
	_body.scale = Vector3(s, s, s)
	for i in range(_blobs.size()):
		var b: Node3D = _blobs[i]
		if not is_instance_valid(b):
			continue
		var base_pos: Vector3 = _base_pos(b, i)
		var jitter := 0.006 + 0.01 * _frenzy
		b.position = base_pos + Vector3(sin(_t * 3.1 + float(i) * 1.9), sin(_t * 4.3 + float(i) * 2.7), cos(_t * 2.7 + float(i))) * jitter
		var wob := 1.0 + (0.06 + 0.08 * _frenzy) * sin(_t * 4.6 + float(i) * 1.3)
		if i == 0:
			b.scale = Vector3(1.08, 0.92, 1.0) * wob
		else:
			b.scale = Vector3(1.0, 0.9, 1.0) * wob
	for entry in _tendrils:
		var root: Node3D = entry["root"]
		var ph: float = entry["phase"]
		var ang: float = entry["dir"]
		root.rotation.x = sin(ang) * (0.35 + 0.22 * sin(_t * 2.6 + ph) * (1.0 + _frenzy))
		root.rotation.z = -cos(ang) * (0.35 + 0.22 * sin(_t * 2.6 + ph + 1.1) * (1.0 + _frenzy))
		var n := root.get_child(0)
		if n is Node3D and n.get_child_count() > 0:
			(n as Node3D).rotation.x = 0.25 * sin(_t * 3.4 + ph + float(root.get_index()))
	for entry in _drips:
		var d: Node3D = entry["node"]
		var ph2: float = entry["phase"]
		d.position.y = -0.07 + 0.012 * sin(_t * 2.8 + ph2) - 0.01 * _frenzy
		d.scale.y = 1.0 + 0.22 * sin(_t * 3.3 + ph2) * (1.0 + _frenzy)
	var eye_node = _body.get_meta("eye")
	if eye_node is Node3D:
		(eye_node as Node3D).rotation.y = 0.35 * sin(_t * 1.7)
		(eye_node as Node3D).rotation.x = 0.2 * sin(_t * 2.3 + 0.5)
	var eye_pulse := 2.4 + 1.4 * sin(_t * (3.0 + 4.0 * _frenzy)) + 1.8 * _frenzy
	_mat_eye.emission_energy_multiplier = eye_pulse


func _base_pos(b: Node3D, idx: int) -> Vector3:
	if _defaults.is_empty():
		for n in _blobs:
			_defaults.append((n as Node3D).position)
	return _defaults[idx]


var _defaults: Array[Vector3] = []
