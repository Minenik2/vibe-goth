class_name CombatOverlay
extends Control
## Screen-space combat feedback drawn on top of the world (and above the PS2
## filter, so numbers stay crisp): floating damage numbers, short callouts,
## the lock-on reticle tracking the focused enemy, the gothic aim sight shown
## while holding the absorb binding and the crimson hitmarker flash.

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
var _aiming := false
var _aim_on_blood := false
var _hit_flash := 0.0
var _break_flash := 0.0
var _break_world := Vector3.ZERO
## Instrumentation read by the automated combat / harvest tests.
var hitmarker_flashes := 0
var aim_blood_flashes := 0
var break_flashes := 0
var callouts_spawned := 0
var last_break_callout := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func set_lock_target(target: Node3D) -> void:
	_lock_target = target


## Shows / hides the gothic aim sight at screen centre. `on_blood_point` is
## true when that sight rests on a harvestable husk's blood-suck location; the
## sight turns crimson-gold and flashes a hitmarker on the rising edge.
func set_aim_state(aiming: bool, on_blood_point: bool) -> void:
	var was_on := _aim_on_blood
	_aiming = aiming
	_aim_on_blood = aiming and on_blood_point
	if _aim_on_blood and not was_on:
		aim_blood_flashes += 1
		_hit_flash = maxf(_hit_flash, 0.85)


## Flashes the gothic hitmarker at screen centre (landed blows, harvest lock).
func flash_hitmarker(strength: float = 1.0) -> void:
	_hit_flash = maxf(_hit_flash, clampf(strength, 0.0, 1.0))
	hitmarker_flashes += 1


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
	callouts_spawned += 1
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


## Break impact: a big BREAK! callout over the enemy plus a screen-space
## shockwave / shard burst and brief golden full-screen wash.
func trigger_break_flash(world_pos: Vector3) -> void:
	break_flashes += 1
	_break_flash = 1.0
	_break_world = world_pos
	last_break_callout = "BREAK!"
	spawn_text(world_pos + Vector3(0.0, 0.28, 0.0), last_break_callout, Color(1.0, 0.94, 0.74, 1.0), 34, 1.05)


func _process(delta: float) -> void:
	_t += delta
	_hit_flash = maxf(0.0, _hit_flash - delta / 0.26)
	_break_flash = maxf(0.0, _break_flash - delta / 0.58)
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
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _lock_target != null and is_instance_valid(_lock_target):
		_draw_lock_reticle(cam)
	_draw_gothic_sight()
	_draw_hitmarker()
	_draw_break_flash(cam)


func _draw_lock_reticle(cam: Camera3D) -> void:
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


## Gothic iron-halo sight drawn at screen centre while the absorb binding is
## held. Muted ivory while searching; crimson-gold and pulsing over blood.
func _draw_gothic_sight() -> void:
	if not _aiming:
		return
	var c := get_viewport_rect().size * 0.5
	var dark := Color(0.04, 0.015, 0.03, 0.85)
	var pulse := 0.5 + 0.5 * sin(_t * (8.0 if _aim_on_blood else 4.2))
	var r := 12.0 + (1.6 * pulse if _aim_on_blood else 0.0)
	var main_col := Color(0.98, 0.30, 0.26, 0.98) if _aim_on_blood else Color(0.94, 0.85, 0.72, 0.86)
	var trim_col := Color(1.0, 0.80, 0.42, 0.98) if _aim_on_blood else Color(0.80, 0.64, 0.42, 0.78)
	# Broken outer ring: a gothic iron halo.
	for i in range(4):
		var a0 := float(i) * PI * 0.5 + 0.30
		draw_arc(c, r, a0, a0 + PI * 0.5 - 0.60, 10, dark, 4.2, true)
		draw_arc(c, r, a0, a0 + PI * 0.5 - 0.60, 10, trim_col, 1.7, true)
	if _aim_on_blood:
		var ar := r + 7.0 + 1.5 * sin(_t * 9.0)
		draw_arc(c, ar, 0.0, TAU, 28, Color(0.96, 0.30, 0.24, 0.32 + 0.26 * pulse), 1.4, true)
	# Four cardinal lance-points with fleur barbs.
	for i in range(4):
		var d := Vector2(cos(float(i) * PI * 0.5), sin(float(i) * PI * 0.5))
		var side := Vector2(-d.y, d.x)
		var p0 := c + d * (r + 2.0)
		var p1 := c + d * (r + 9.5)
		draw_line(p0, p1, dark, 3.8, true)
		draw_line(p0, p1, main_col, 1.8, true)
		draw_line(p1, p1 - d * 3.0 + side * 3.3, trim_col, 1.5, true)
		draw_line(p1, p1 - d * 3.0 - side * 3.3, trim_col, 1.5, true)
	# Tall gothic diamond core.
	var inner := PackedVector2Array()
	var r_in := 5.6 if _aim_on_blood else 4.6
	for i in range(4):
		var a := float(i) * PI * 0.5 - PI * 0.5
		inner.append(c + Vector2(cos(a), sin(a)) * (r_in if i % 2 == 0 else r_in * 0.55))
	inner.append(inner[0])
	draw_polyline(inner, dark, 3.6, true)
	draw_polyline(inner, main_col, 1.6, true)
	draw_circle(c, 1.5, trim_col)


## Crimson gothic hitmarker: four barbed diagonal points around a small
## diamond core, flaring out and fading over a quarter second.
func _draw_hitmarker() -> void:
	if _hit_flash <= 0.001:
		return
	var c := get_viewport_rect().size * 0.5
	var k := clampf(_hit_flash, 0.0, 1.0)
	var dark := Color(0.04, 0.015, 0.03, 0.80 * k)
	var hot := Color(1.0, 0.90, 0.80, k)
	var crim := Color(0.96, 0.24, 0.22, k)
	var spread := 8.0 + (1.0 - k) * 12.0
	var length := 8.0 + 5.0 * k
	for i in range(4):
		var a := float(i) * PI * 0.5 + PI * 0.25
		var d := Vector2(cos(a), sin(a))
		var side := Vector2(-d.y, d.x)
		var p0 := c + d * spread
		var p1 := c + d * (spread + length)
		draw_line(p0, p1, dark, 5.0, true)
		draw_line(p0, p1, crim, 2.6, true)
		draw_line(p1, p0 + d * (length * 0.35) + side * 3.2, hot, 1.3, true)
		draw_line(p1, p0 + d * (length * 0.35) - side * 3.2, hot, 1.3, true)
	var core := PackedVector2Array([
		c + Vector2(0.0, -4.5 * k), c + Vector2(4.0 * k, 0.0),
		c + Vector2(0.0, 4.5 * k), c + Vector2(-4.0 * k, 0.0), c + Vector2(0.0, -4.5 * k),
	])
	draw_polyline(core, hot, 1.6, true)


## Screen-space weight for a break: golden wash, two expanding shock rings and
## a burst of ragged shard rays radiating from the broken enemy.
func _draw_break_flash(cam: Camera3D) -> void:
	if _break_flash <= 0.001:
		return
	var k := clampf(_break_flash, 0.0, 1.0)
	var u := 1.0 - k
	var vs := get_viewport_rect().size
	# Brief full-screen golden wash, strongest on the trigger frame.
	draw_rect(Rect2(Vector2.ZERO, vs), Color(1.0, 0.92, 0.74, 0.18 * k * k))
	var sp := vs * 0.5
	if not cam.is_position_behind(_break_world):
		sp = cam.unproject_position(_break_world)
	var gold := Color(1.0, 0.93, 0.72, 1.0)
	var dark := Color(0.06, 0.02, 0.03, 1.0)
	# Two expanding shock rings.
	for i in range(2):
		var rr := 28.0 + (210.0 + 96.0 * float(i)) * u
		var alpha := k * (0.92 - 0.34 * float(i))
		draw_arc(sp, rr, 0.0, TAU, 44, Color(dark.r, dark.g, dark.b, alpha * 0.55), 8.0 * k + 1.5, true)
		draw_arc(sp, rr, 0.0, TAU, 44, Color(gold.r, gold.g, gold.b, alpha), 4.2 * k + 0.8, true)
	# Ragged rays: 16 alternating long / short shards thrown outward.
	for i in range(16):
		var a := float(i) * TAU / 16.0 + 0.17
		var dir := Vector2(cos(a), sin(a))
		var reach := 1.0 if i % 2 == 0 else 0.58
		var r0 := 22.0 + 60.0 * u * reach
		var r1 := r0 + (20.0 + 58.0 * k) * reach
		var p0 := sp + dir * r0
		var p1 := sp + dir * r1
		draw_line(p0, p1, Color(dark.r, dark.g, dark.b, 0.55 * k), 6.2 * k + 1.0, true)
		draw_line(p0, p1, Color(1.0, 0.95, 0.80, 0.95 * k), 2.8 * k + 0.5, true)
	# Hot white core at the broken enemy, snapping away as the flash fades.
	if k > 0.15:
		var cr := 12.0 + 30.0 * k
		draw_circle(sp, cr, Color(1.0, 0.9, 0.68, 0.22 * k))
		draw_circle(sp, cr * 0.45, Color(1.0, 0.98, 0.92, 0.85 * k))
