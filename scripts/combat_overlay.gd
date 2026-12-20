class_name CombatOverlay
extends Control
## Screen-space combat feedback drawn on top of the world (and above the PS2
## filter, so numbers stay crisp): floating damage numbers, short callouts and
## the lock-on reticle tracking the focused enemy.

const STEP_COLORS := [
	Color(0.97, 0.93, 0.86),
	Color(0.99, 0.88, 0.72),
	Color(1.00, 0.81, 0.56),
	Color(1.00, 0.67, 0.44),
	Color(1.00, 0.52, 0.36),
]

var f_title: Font
var f_caps: Font

var _numbers: Array = []
var _lock_target: Node3D = null
var _t := 0.0
var numbers_spawned := 0
var last_number_step := 0
var last_number_value := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func set_lock_target(target: Node3D) -> void:
	_lock_target = target


func spawn_number(world_pos: Vector3, amount: float, step: int) -> void:
	step = clampi(step, 1, 5)
	var lbl := Label.new()
	lbl.name = "DamageNumber"
	lbl.text = str(int(round(amount)))
	lbl.add_theme_font_override("font", f_title)
	lbl.add_theme_font_size_override("font_size", 26 + step * 4)
	lbl.add_theme_color_override("font_color", STEP_COLORS[step - 1])
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.015, 0.03, 0.95))
	lbl.add_theme_constant_override("outline_size", 5 + step)
	lbl.add_theme_color_override("font_shadow_color", Color(0.35, 0.02, 0.03, 0.55))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 3)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 2
	add_child(lbl)
	lbl.reset_size()
	numbers_spawned += 1
	last_number_step = step
	last_number_value = amount
	_numbers.append({
		"label": lbl,
		"pos": world_pos + Vector3(randf_range(-0.10, 0.10), 0.12, randf_range(-0.06, 0.06)),
		"t": 0.0,
		"life": 1.08 if step >= 5 else 0.92,
		"step": step,
		"drift": randf_range(-30.0, 30.0),
		"tilt": randf_range(-0.16, 0.16),
	})


func spawn_text(world_pos: Vector3, text: String, color: Color, size: int = 22, life: float = 0.85) -> void:
	var lbl := Label.new()
	lbl.name = "Callout"
	lbl.text = text
	lbl.add_theme_font_override("font", f_caps)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.015, 0.04, 0.92))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 2
	add_child(lbl)
	lbl.reset_size()
	_numbers.append({
		"label": lbl,
		"pos": world_pos + Vector3(0.0, 0.2, 0.0),
		"t": 0.0,
		"life": life,
		"step": 0,
		"drift": 0.0,
		"tilt": 0.0,
	})


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var keep: Array = []
	for n in _numbers:
		n["t"] = float(n["t"]) + delta
		var k: float = float(n["t"]) / float(n["life"])
		var lbl: Label = n["label"]
		if k >= 1.0 or cam == null or not is_instance_valid(lbl):
			if is_instance_valid(lbl):
				lbl.queue_free()
			continue
		keep.append(n)
		var wp: Vector3 = n["pos"]
		if cam.is_position_behind(wp):
			lbl.visible = false
			continue
		lbl.visible = true
		var sp := cam.unproject_position(wp)
		var rise: float = 84.0 * (1.0 - pow(1.0 - k, 2.4))
		var step: int = n["step"]
		var drift: float = float(n["drift"]) * k
		var pop_t := clampf(float(n["t"]) / 0.14, 0.0, 1.0)
		var sc := lerpf(1.9, 1.0, pop_t * (2.0 - pop_t))
		if step >= 5:
			sc *= 1.0 + 0.05 * sin(float(n["t"]) * 34.0) * (1.0 - pop_t)
		if lbl.size.x <= 1.0:
			lbl.reset_size()
		lbl.pivot_offset = lbl.size * 0.5
		lbl.scale = Vector2(sc, sc)
		lbl.position = sp + Vector2(drift, -rise) - lbl.size * 0.5
		lbl.rotation = float(n["tilt"]) * sin(k * PI)
		var alpha := 1.0 if k < 0.58 else clampf(1.0 - (k - 0.58) / 0.42, 0.0, 1.0)
		lbl.modulate.a = alpha
	_numbers = keep
	queue_redraw()


func _draw() -> void:
	if _lock_target == null or not is_instance_valid(_lock_target):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var wp: Vector3 = _lock_target.global_position + Vector3(0.0, 1.30, 0.0)
	if _lock_target.has_method("get_lock_point"):
		wp = _lock_target.call("get_lock_point")
	if cam.is_position_behind(wp):
		return
	var sp := cam.unproject_position(wp)
	var dist := cam.global_position.distance_to(wp)
	var r := 19.0 * clampf(1.15 - dist * 0.028, 0.62, 1.15)
	var rot := _t * 1.15
	var gold := Color(0.98, 0.86, 0.62, 0.94)
	var crimson := Color(0.92, 0.26, 0.24, 0.92)
	var dark := Color(0.05, 0.02, 0.04, 0.75)
	# Four rotating bracket arcs.
	for i in range(4):
		var a0 := rot + float(i) * PI * 0.5 + 0.28
		draw_arc(sp, r, a0, a0 + PI * 0.5 - 0.56, 10, dark, 4.6, true)
		draw_arc(sp, r, a0, a0 + PI * 0.5 - 0.56, 10, gold, 2.2, true)
	# Rotating diamond core.
	var spin := -_t * 1.8
	var d := PackedVector2Array()
	for i in range(4):
		var a := spin + float(i) * PI * 0.5
		d.append(sp + Vector2(cos(a), sin(a)) * (r * 0.46))
	d.append(d[0])
	draw_polyline(d, dark, 4.2, true)
	draw_polyline(d, crimson, 2.0, true)
	draw_circle(sp, 3.0, gold)
	draw_circle(sp, 1.4, Color(1.0, 0.95, 0.9, 1.0))
