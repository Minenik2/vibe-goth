class_name UltimateGauge
extends Control
## Bottom-right circular ultimate meter for the hunter. A gothic brass dial
## with a crimson-to-gold charge arc, a glowing Vesper star when the ultimate
## is ready, a cooldown countdown in the centre, and a key-cap badge showing
## the current `ultimate` binding (Q by default). Drawn entirely in code.

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_ROSE := Color(0.76, 0.58, 0.57)
const C_CRIMSON := Color(0.86, 0.22, 0.22)
const RING_RADIUS := 56.0
const KEY_BADGE_RADIUS := 15.0
const DIAL_CENTER := Vector2(108.0, 92.0)

var f_title: Font
var f_caps: Font

## State mirrored from the HUD / player every frame.
var energy_ratio := 0.0
var charged_ready := false
var cooldown_left := 0.0
var active := false
var key_text := "Q"

## Last captions chosen for the dial (also read by the automated tests).
var center_text := ""
var sub_text := "CHARGE"
var title_text := "VESPER'S WRATH"

var _t := 0.0
var _shown_ratio := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	set_state(energy_ratio, charged_ready, cooldown_left, key_text, active)


func set_state(ratio: float, is_ready: bool, cd_seconds: float, key: String, is_active: bool) -> void:
	energy_ratio = clampf(ratio, 0.0, 1.0)
	charged_ready = is_ready
	cooldown_left = maxf(0.0, cd_seconds)
	key_text = key if key != "" else "UNBOUND"
	active = is_active
	_refresh_texts()
	if not is_inside_tree() or not is_processing():
		_shown_ratio = energy_ratio
	queue_redraw()


func _refresh_texts() -> void:
	if active:
		center_text = ""
		sub_text = "RELEASE"
	elif cooldown_left > 0.0:
		center_text = str(int(ceil(cooldown_left)))
		sub_text = "COOLDOWN"
	elif charged_ready:
		center_text = ""
		sub_text = "READY"
	else:
		center_text = str(int(round(energy_ratio * 100.0)))
		sub_text = "CHARGE"


func _process(delta: float) -> void:
	_t += delta
	_shown_ratio = lerpf(_shown_ratio, energy_ratio, 1.0 - exp(-delta * 8.0))
	if absf(_shown_ratio - energy_ratio) < 0.002:
		_shown_ratio = energy_ratio
	_refresh_texts()
	queue_redraw()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	var c := DIAL_CENTER
	if size.x > 1.0 and size.y > 1.0:
		c = Vector2(size.x * 0.5, 92.0)
	var r := RING_RADIUS
	var pulse := 0.5 + 0.5 * sin(_t * 4.2)
	var hot := charged_ready or active

	# Soft aura around the dial when it is ready or releasing.
	if hot:
		var aura := Color(1.0, 0.62, 0.36, 0.10 + 0.08 * pulse) if charged_ready else Color(1.0, 0.78, 0.54, 0.17)
		for i in range(3):
			draw_circle(c, r + 15.0 + float(i) * 7.0, Color(aura.r, aura.g, aura.b, aura.a * (1.0 - float(i) * 0.28)))

	# Dark layered backing disc.
	draw_circle(c, r + 8.0, Color(0.05, 0.028, 0.06, 0.88))
	draw_circle(c, r - 6.0, Color(0.075, 0.038, 0.06, 0.92))
	draw_circle(c, r - 22.0, Color(0.035, 0.02, 0.045, 0.95))

	# Brass outer rings and cardinal studs.
	var gold := Color(0.86, 0.70, 0.48, 0.95 if hot else 0.62)
	draw_arc(c, r + 5.0, 0.0, TAU, 72, gold, 2.0, true)
	draw_arc(c, r - 11.0, 0.0, TAU, 64, Color(0.72, 0.52, 0.36, 0.80 if hot else 0.42), 1.2, true)
	for k in range(4):
		var ang := -PI * 0.5 + float(k) * PI * 0.5
		_draw_diamond(c + Vector2(cos(ang), sin(ang)) * (r + 5.0), 4.2, Color(0.94, 0.80, 0.58, 0.95 if hot else 0.65))

	# Twelve tick marks inside the dial.
	for k in range(12):
		var ang := -PI * 0.5 + TAU * float(k) / 12.0
		var dir := Vector2(cos(ang), sin(ang))
		var major := k % 3 == 0
		var inner := r - (17.0 if major else 15.0)
		var outer := r - (10.0 if major else 12.0)
		draw_line(c + dir * inner, c + dir * outer, Color(0.80, 0.62, 0.42, 0.70 if major else 0.35), 1.6 if major else 1.0, true)

	# Progress track and glowing fill arc.
	draw_arc(c, r, 0.0, TAU, 64, Color(0.11, 0.06, 0.08, 0.90), 7.5, true)
	var ratio := 1.0 if active else _shown_ratio
	if ratio > 0.001:
		var span := TAU * ratio
		var segs := maxi(2, int(ceil(ratio * 56.0)))
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var a0 := -PI * 0.5 + span * t0
			var a1 := minf(-PI * 0.5 + span * t1 + 0.012, -PI * 0.5 + span)
			draw_arc(c, r, a0, a1, 4, _fill_color(t0 * ratio, pulse), 7.5, true)
		var glow_col := Color(1.0, 0.62, 0.40, 0.16 + 0.10 * pulse) if hot else Color(0.86, 0.22, 0.22, 0.12)
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + span, 64, glow_col, 12.0, true)

	# Inner sigil: a luminous four-point Vesper star when ready, drifting
	# embers while releasing, nothing while charging / cooling down so the
	# centre readout stays legible.
	if active:
		for k in range(4):
			var a := _t * 2.4 + float(k) * PI * 0.5
			draw_circle(c + Vector2(cos(a), sin(a)) * (r - 28.0), 2.4, Color(1.0, 0.78, 0.50, 0.95))
	elif charged_ready:
		_draw_star(c, pulse)

	# Centre readout.
	if f_title != null or f_caps != null:
		if active or charged_ready:
			_draw_centered_text(f_caps, sub_text, c + Vector2(0.0, 29.0), 10, Color(0.96, 0.82, 0.60, 0.95 if active else 0.78 + 0.20 * pulse))
		elif cooldown_left > 0.0 or center_text != "":
			var is_cd := cooldown_left > 0.0
			var size_px := 28 if is_cd else 20
			var col := C_IVORY if is_cd else Color(0.84, 0.68, 0.64, 0.92)
			var font := f_title if is_cd else f_caps
			_draw_centered_text(font, center_text, c + Vector2(0.0, 11.0 if is_cd else 7.0), size_px, col)
			_draw_centered_text(f_caps, sub_text, c + Vector2(0.0, 29.0), 9, Color(0.76, 0.58, 0.57, 0.90))
		_draw_centered_text(f_caps, title_text, Vector2(c.x, c.y + r + 37.0), 11, Color(0.86, 0.70, 0.48, 0.88))

	# Key-cap badge riding the upper-right rim.
	var badge_c := c + Vector2(cos(-PI * 0.25), sin(-PI * 0.25)) * (r + 2.0)
	var badge_fill := Color(0.05, 0.03, 0.06, 0.96)
	if charged_ready:
		badge_fill = Color(0.20, 0.05, 0.06, 0.98)
	elif active:
		badge_fill = Color(0.36, 0.09, 0.07, 0.98)
	draw_circle(badge_c, KEY_BADGE_RADIUS + 2.5, Color(0.035, 0.02, 0.04, 0.95))
	draw_circle(badge_c, KEY_BADGE_RADIUS, badge_fill)
	var border := Color(1.0, 0.80, 0.52, 0.98) if hot else Color(0.62, 0.46, 0.34, 0.72)
	draw_arc(badge_c, KEY_BADGE_RADIUS, 0.0, TAU, 36, border, 2.2 if hot else 1.6, true)
	var key_col := Color(1.0, 0.90, 0.72, 1.0) if hot else Color(0.74, 0.64, 0.56, 0.82)
	var key_size := 14 if key_text.length() <= 2 else (10 if key_text.length() <= 4 else 8)
	_draw_centered_text(f_title if f_title != null else f_caps, key_text, badge_c + Vector2(0.0, 4.8 if key_size >= 12 else 3.2), key_size, key_col)


func _fill_color(t: float, pulse: float) -> Color:
	if active:
		return Color(1.0, 0.86, 0.62, 0.95)
	if charged_ready:
		return C_GOLD.lerp(Color(1.0, 0.86, 0.62, 1.0), 0.35 + 0.35 * pulse)
	if cooldown_left > 0.0:
		return Color(0.50, 0.34, 0.28, 0.62).lerp(Color(0.78, 0.52, 0.38, 0.78), clampf(t, 0.0, 1.0))
	var col := C_CRIMSON.lerp(C_GOLD, clampf(t, 0.0, 1.0))
	col.a = 0.95
	return col


func _draw_star(c: Vector2, pulse: float) -> void:
	var bright := C_GOLD.lerp(Color(1.0, 0.86, 0.62, 1.0), 0.30 + 0.45 * pulse)
	draw_circle(c, 19.0 + 3.0 * pulse, Color(1.0, 0.60, 0.36, 0.10))
	var long_r := 18.0
	var short_r := 6.5
	var v_pts := PackedVector2Array([
		c + Vector2(0.0, -long_r), c + Vector2(short_r, 0.0),
		c + Vector2(0.0, long_r), c + Vector2(-short_r, 0.0),
	])
	draw_colored_polygon(v_pts, Color(bright.r, bright.g, bright.b, 0.20))
	draw_polyline(PackedVector2Array([v_pts[0], v_pts[1], v_pts[2], v_pts[3], v_pts[0]]), bright, 1.7, true)
	var h_pts := PackedVector2Array([
		c + Vector2(-long_r * 0.62, 0.0), c + Vector2(0.0, -short_r * 0.62),
		c + Vector2(long_r * 0.62, 0.0), c + Vector2(0.0, short_r * 0.62),
	])
	draw_polyline(PackedVector2Array([h_pts[0], h_pts[1], h_pts[2], h_pts[3], h_pts[0]]), Color(bright.r, bright.g, bright.b, 0.75), 1.2, true)


func _draw_diamond(pos: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array([
		pos + Vector2(0.0, -r), pos + Vector2(r, 0.0),
		pos + Vector2(0.0, r), pos + Vector2(-r, 0.0),
	])
	draw_colored_polygon(pts, color)


func _draw_centered_text(font: Font, text: String, baseline: Vector2, font_size: int, color: Color) -> void:
	if font == null or text == "":
		return
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(baseline.x - w * 0.5, baseline.y)
	draw_string(font, pos + Vector2(1.0, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.02, 0.01, 0.03, 0.65))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
