class_name HandgunGauge
extends Control
## Bottom-right sidearm meter for the hunter: a gothic silver dial holding a
## procedurally drawn Victorian revolver, a live round count and five cartridge
## pips, with a key-cap badge showing the current `handgun` binding (E by
## default). Drawn entirely in code, styled to sit beside UltimateGauge.

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_ROSE := Color(0.76, 0.58, 0.57)
const C_CRIMSON := Color(0.86, 0.22, 0.22)
const C_STEEL := Color(0.42, 0.40, 0.42, 0.96)
const C_SILVER := Color(0.72, 0.69, 0.66, 0.96)
const C_BRIGHT := Color(0.95, 0.91, 0.84, 0.98)
const C_BRASS := Color(0.90, 0.72, 0.42, 0.98)
const DIAL_RADIUS := 44.0
const KEY_BADGE_RADIUS := 14.0
const DIAL_CENTER_Y := 80.0

var f_title: Font
var f_caps: Font

## State mirrored from the HUD / player whenever bullets change.
var ammo := 5
var max_ammo := 5
var key_text := "E"

## Last captions chosen for the dial (also read by the automated tests).
var title_text := "HANDGUN"
var ammo_text := "5 / 5"
var sub_text := "READY"

var _t := 0.0
var _prev_ammo := 5
var _fire_flash := 0.0
var _regen_flash := 0.0
var _fire_kick := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	set_state(ammo, max_ammo, key_text)


func set_state(ammo_now: int, max_now: int, key: String) -> void:
	max_ammo = maxi(max_now, 1)
	ammo = clampi(ammo_now, 0, max_ammo)
	key_text = key if key != "" else "UNBOUND"
	if ammo < _prev_ammo:
		_fire_flash = 1.0
		_fire_kick = 1.0
	elif ammo > _prev_ammo:
		_regen_flash = 1.0
	_prev_ammo = ammo
	_refresh_texts()
	queue_redraw()


func _refresh_texts() -> void:
	ammo_text = "%d / %d" % [ammo, max_ammo]
	sub_text = "EMPTY" if ammo <= 0 else "READY"


func _process(delta: float) -> void:
	_t += delta
	_fire_flash = maxf(0.0, _fire_flash - delta * 3.6)
	_regen_flash = maxf(0.0, _regen_flash - delta * 2.4)
	_fire_kick = maxf(0.0, _fire_kick - delta * 7.0)
	_refresh_texts()
	queue_redraw()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	var c := Vector2(size.x * 0.5 if size.x > 1.0 else 103.0, DIAL_CENTER_Y)
	var r := DIAL_RADIUS
	var pulse := 0.5 + 0.5 * sin(_t * 4.2)
	var loaded := ammo > 0
	var flash := _fire_flash

	# Soft aura: warm while loaded, an urgent crimson pulse when empty.
	if loaded or flash > 0.0:
		var aura := Color(1.0, 0.72, 0.42, 0.07 + 0.05 * _regen_flash + 0.22 * flash)
		for i in range(3):
			draw_circle(c, r + 13.0 + float(i) * 6.0, Color(aura.r, aura.g, aura.b, aura.a * (1.0 - float(i) * 0.30)))
	elif _fire_flash <= 0.0:
		draw_circle(c, r + 14.0, Color(0.95, 0.18, 0.12, 0.05 + 0.05 * pulse))

	# Dark layered backing disc.
	draw_circle(c, r + 8.0, Color(0.05, 0.035, 0.055, 0.90))
	draw_circle(c, r - 5.0, Color(0.085, 0.065, 0.075, 0.94))
	draw_circle(c, r - 18.0, Color(0.030, 0.026, 0.038, 0.96))

	# Silver outer rings and cardinal studs.
	var rim := C_SILVER.lerp(C_BRIGHT, 0.5 + 0.4 * flash if loaded else 0.2)
	draw_arc(c, r + 5.0, 0.0, TAU, 72, Color(rim.r, rim.g, rim.b, 0.90 if loaded else 0.58), 2.2, true)
	draw_arc(c, r + 1.0, 0.0, TAU, 72, Color(0.0, 0.0, 0.0, 0.65), 1.6, true)
	draw_arc(c, r - 1.6, 0.0, TAU, 72, Color(0.74, 0.70, 0.66, 0.75 if loaded else 0.45), 1.1, true)
	draw_arc(c, r - 9.5, 0.0, TAU, 64, Color(0.66, 0.62, 0.60, 0.55 if loaded else 0.32), 1.4, true)
	draw_arc(c, r - 14.0, 0.0, TAU, 64, Color(0.0, 0.0, 0.0, 0.72), 2.0, true)
	draw_arc(c, r - 16.0, 0.0, TAU, 64, Color(0.52, 0.49, 0.50, 0.62), 1.0, true)
	for k in range(4):
		var ang := -PI * 0.5 + float(k) * PI * 0.5
		var sp := c + Vector2(cos(ang), sin(ang)) * (r + 5.0)
		_draw_diamond(sp, 4.0, C_BRIGHT if loaded else Color(0.62, 0.58, 0.56, 0.62))
	# Engraved rivets between the cardinal studs.
	for k in range(8):
		var ang2 := -PI * 0.25 + float(k) * PI * 0.25
		var rp := c + Vector2(cos(ang2), sin(ang2)) * (r + 5.0)
		draw_circle(rp, 1.35 if k % 2 == 0 else 0.9, Color(0.78, 0.74, 0.70, 0.68 if loaded else 0.36))

	# Revolver emblem in the heart of the dial.
	var icon_c := c + Vector2(0.0, -6.0 + 2.5 * _fire_kick)
	_draw_revolver(icon_c, 0.80, loaded, flash)

	# Live round count inside the dial.
	if f_title != null:
		_draw_centered_text(f_title, ammo_text, c + Vector2(0.0, 27.0), 14,
			Color(0.96, 0.86, 0.70, 0.98) if loaded else Color(0.95, 0.42, 0.34, 0.94))

	# Title, status line and five cartridge pips below the dial.
	if f_caps != null:
		_draw_centered_text(f_caps, title_text, Vector2(c.x, c.y + r + 28.0), 11, Color(0.86, 0.70, 0.48, 0.90))
		var status_col := Color(0.76, 0.58, 0.57, 0.88)
		if not loaded:
			status_col = Color(0.95, 0.34, 0.26, 0.86 + 0.14 * pulse)
		elif _regen_flash > 0.0:
			status_col = Color(1.0, 0.86, 0.58, 0.95)
		_draw_centered_text(f_caps, sub_text, Vector2(c.x, c.y + r + 42.0), 9, status_col)

	var pip_y := c.y + r + 64.0
	for i in range(max_ammo):
		var px := c.x + (float(i) - float(max_ammo - 1) * 0.5) * 21.0
		_draw_cartridge(Vector2(px, pip_y), i < ammo, loaded, pulse)

	# Key-cap badge riding the upper-right rim.
	var badge_c := c + Vector2(cos(-PI * 0.25), sin(-PI * 0.25)) * (r + 2.0)
	var badge_fill := Color(0.05, 0.035, 0.055, 0.96)
	if flash > 0.0:
		badge_fill = Color(0.34, 0.09, 0.06, 0.98)
	elif not loaded:
		badge_fill = Color(0.14, 0.03, 0.04, 0.96)
	draw_circle(badge_c, KEY_BADGE_RADIUS + 2.5, Color(0.035, 0.022, 0.04, 0.95))
	draw_circle(badge_c, KEY_BADGE_RADIUS, badge_fill)
	var border := Color(0.64, 0.56, 0.48, 0.80)
	if loaded:
		border = Color(1.0, 0.84, 0.58, 0.80 + 0.18 * _regen_flash)
	else:
		border = Color(0.86, 0.30, 0.24, 0.78)
	draw_arc(badge_c, KEY_BADGE_RADIUS, 0.0, TAU, 36, border, 2.0, true)
	var key_col := Color(1.0, 0.90, 0.72, 1.0) if loaded else Color(0.86, 0.64, 0.56, 0.86)
	var key_size := 14 if key_text.length() <= 2 else (10 if key_text.length() <= 4 else 8)
	_draw_centered_text(f_title if f_title != null else f_caps, key_text, badge_c + Vector2(0.0, 4.8 if key_size >= 12 else 3.2), key_size, key_col)


func _draw_revolver(origin: Vector2, s: float, loaded: bool, flash: float) -> void:
	var metal := Color(0.25, 0.25, 0.30, 0.98) if loaded else Color(0.17, 0.16, 0.19, 0.95)
	var dark := Color(0.10, 0.095, 0.12, 0.98)
	var edge := Color(0.86, 0.82, 0.76, 0.92 if loaded else 0.55)
	var bright := Color(1.0, 0.95, 0.85, 0.95 if loaded else 0.55)
	var wood := Color(0.42, 0.19, 0.11, 0.98) if loaded else Color(0.24, 0.15, 0.12, 0.95)
	# Barrel with a pale top rib and front sight.
	var barrel := _xform([Vector2(-2, -12), Vector2(33, -11), Vector2(33, -5), Vector2(-2, -6)], origin, s)
	_fill_poly(barrel, dark, edge, 1.3)
	var rib := _xform([Vector2(-2, -14), Vector2(33, -13), Vector2(33, -11), Vector2(-2, -12)], origin, s)
	_fill_poly(rib, metal, bright, 0.9)
	var sight := _xform([Vector2(29, -17), Vector2(33.5, -17), Vector2(33.5, -13), Vector2(30, -13)], origin, s)
	_fill_poly(sight, bright, bright, 0.8)
	# Muzzle opening glint.
	var muzzle := origin + Vector2(33.0, -8.0) * s
	draw_circle(muzzle, 1.9 * s, bright if flash > 0.0 else Color(0.06, 0.05, 0.07, 0.95))
	if flash > 0.0:
		draw_circle(muzzle, (5.0 + 9.0 * flash) * s, Color(1.0, 0.82, 0.48, 0.30 * flash))
	# Frame / body.
	var frame := _xform([Vector2(-14, -10), Vector2(4, -10), Vector2(4, -3), Vector2(-1, 3), Vector2(-14, 3), Vector2(-18, 0), Vector2(-18, -6)], origin, s)
	_fill_poly(frame, dark, edge, 1.3)
	# Trigger guard and trigger.
	draw_arc(origin + Vector2(-0.5, 3.0) * s, 5.6 * s, 0.12, PI - 0.12, 14, edge, 1.5 * s, true)
	draw_line(origin + Vector2(-1.0, 1.5) * s, origin + Vector2(-1.8, 6.0) * s, bright, 1.3 * s, true)
	# Six-shot cylinder.
	var cyl_c := origin + Vector2(-4.5, -2.0) * s
	draw_circle(cyl_c, 7.2 * s, dark)
	draw_circle(cyl_c, 5.6 * s, metal)
	draw_arc(cyl_c, 7.2 * s, 0.0, TAU, 28, edge, 1.3 * s, true)
	for k in range(6):
		var a := TAU * float(k) / 6.0 + _t * 0.25
		draw_circle(cyl_c + Vector2(cos(a), sin(a)) * 3.4 * s, 1.25 * s, bright if loaded else Color(0.38, 0.35, 0.36, 0.7))
	# Hammer.
	var hammer := _xform([Vector2(-15, -8), Vector2(-21, -10), Vector2(-23.5, -15), Vector2(-19.5, -15.5), Vector2(-16.5, -11.5), Vector2(-12, -9)], origin, s)
	_fill_poly(hammer, metal, bright, 0.9)
	# Rosewood grip with a silver butt cap and checkering.
	var grip := _xform([Vector2(-17, 2), Vector2(-8, 3), Vector2(-12, 19), Vector2(-22, 17), Vector2(-25, 10), Vector2(-22, 3)], origin, s)
	_fill_poly(grip, wood, edge, 1.3)
	draw_line(origin + Vector2(-21.0, 16.5) * s, origin + Vector2(-13.0, 18.0) * s, bright, 1.7 * s, true)
	for k in range(3):
		var gx := -20.5 + float(k) * 3.2
		draw_line(origin + Vector2(gx, 7.0) * s, origin + Vector2(gx - 2.4, 13.5) * s, Color(0.76, 0.56, 0.36, 0.42 if loaded else 0.24), 0.9 * s, true)
	# Engraved scroll line along the frame.
	draw_line(origin + Vector2(-14.0, -8.5) * s, origin + Vector2(2.0, -8.5) * s, Color(0.82, 0.78, 0.72, 0.45 if loaded else 0.25), 0.9 * s, true)


func _draw_cartridge(pos: Vector2, full: bool, loaded_dial: bool, pulse: float) -> void:
	var body := PackedVector2Array([
		pos + Vector2(0.0, -7.5), pos + Vector2(3.8, -4.0), pos + Vector2(3.8, 4.2),
		pos + Vector2(2.4, 6.8), pos + Vector2(-2.4, 6.8), pos + Vector2(-3.8, 4.2),
		pos + Vector2(-3.8, -4.0),
	])
	var shadow := PackedVector2Array()
	for p in body:
		shadow.append(p + Vector2(0.9, 1.4))
	draw_colored_polygon(shadow, Color(0.0, 0.0, 0.0, 0.5))
	if full:
		var glow := 0.10 + 0.18 * _regen_flash + 0.06 * pulse * (1.0 if loaded_dial else 0.0)
		draw_circle(pos, 9.0, Color(0.95, 0.62, 0.34, glow))
		draw_colored_polygon(body, C_BRASS)
		# Polished highlight down the casing.
		draw_line(pos + Vector2(-1.6, -3.6), pos + Vector2(-1.6, 4.0), Color(1.0, 0.94, 0.76, 0.72), 1.2, true)
		var closed := PackedVector2Array(body)
		closed.append(body[0])
		draw_polyline(closed, Color(1.0, 0.92, 0.72, 0.94), 1.1, true)
	else:
		draw_colored_polygon(body, Color(0.045, 0.038, 0.055, 0.92))
		var closed2 := PackedVector2Array(body)
		closed2.append(body[0])
		draw_polyline(closed2, Color(0.52, 0.48, 0.48, 0.55), 1.1, true)


func _xform(pts: Array, origin: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(origin + (p as Vector2) * s)
	return out


func _fill_poly(poly: PackedVector2Array, fill: Color, edge: Color, width: float) -> void:
	if poly.size() < 3:
		return
	var sh := PackedVector2Array()
	for p in poly:
		sh.append(p + Vector2(0.9, 1.3))
	draw_colored_polygon(sh, Color(0.0, 0.0, 0.0, 0.45))
	draw_colored_polygon(poly, fill)
	var closed := PackedVector2Array(poly)
	closed.append(poly[0])
	draw_polyline(closed, edge, width, true)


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
