class_name HandgunGauge
extends Control
## Bottom-right sidearm meter for the hunter: a gothic thorn-crown arc where
## every long silver spike stands for one round in the cylinder. Loaded rounds
## are tall bright needles; spent chambers are short dim stubs. A small key-cap
## badge in the hollow of the crown shows the current `handgun` binding.
## No icons or captions are drawn; `ammo_text` / `sub_text` stay in sync purely
## as state for the automated tests. Drawn entirely in code.

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_ROSE := Color(0.76, 0.58, 0.57)
const C_CRIMSON := Color(0.86, 0.22, 0.22)
const C_STEEL := Color(0.42, 0.40, 0.42, 0.96)
const C_SILVER := Color(0.72, 0.69, 0.66, 0.96)
const C_BRIGHT := Color(0.95, 0.91, 0.84, 0.98)
const C_BRASS := Color(0.90, 0.72, 0.42, 0.98)
const DIAL_RADIUS := 38.0
const KEY_BADGE_RADIUS := 13.5
const DIAL_CENTER_Y := 129.0
const SPIKE_HALF_SPAN := 1.02
const SPIKE_MIN_LEN := 62.0

var f_title: Font
var f_caps: Font

## State mirrored from the HUD / player whenever bullets change.
var ammo := 5
var max_ammo := 5
var key_text := "E"

## Logical captions kept for the automated tests (not drawn on screen).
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
	max_ammo = mini(maxi(max_now, 1), 5)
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
	_regen_flash = maxf(0.0, _regen_flash - delta * 2.0)
	_fire_kick = maxf(0.0, _fire_kick - delta * 7.0)
	_refresh_texts()
	queue_redraw()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	var w := size.x if size.x > 1.0 else 206.0
	var c := Vector2(w * 0.5, DIAL_CENTER_Y)
	var r := DIAL_RADIUS
	var pulse := 0.5 + 0.5 * sin(_t * 4.2)
	var loaded := ammo > 0
	var flash := _fire_flash
	var kick := _fire_kick
	var spent := not loaded

	var band_hi := Color(0.82, 0.78, 0.72, 0.92).lerp(C_BRIGHT, 0.7 * flash)
	var band_lo := Color(0.52, 0.48, 0.47, 0.80)
	var accent := C_GOLD if loaded else Color(0.62, 0.26, 0.23, 0.82)
	if loaded and _regen_flash > 0.0:
		accent = C_GOLD.lerp(Color(1.0, 0.93, 0.74, 1.0), _regen_flash)
	if spent:
		band_hi = Color(0.66, 0.42, 0.40, 0.72 + 0.2 * pulse)
		band_lo = Color(0.40, 0.20, 0.20, 0.72)

	var a0 := -PI * 0.5 - 1.26
	var a1 := -PI * 0.5 + 1.26

	# Soft aura behind the arc: warm while loaded, urgent crimson when spent.
	if loaded:
		draw_arc(c + Vector2(0.0, -6.0), r + 4.0, a0, a1, 48, Color(1.0, 0.64, 0.34, 0.06 + 0.05 * _regen_flash + 0.20 * flash), 30.0, true)
	else:
		draw_arc(c + Vector2(0.0, -6.0), r + 4.0, a0, a1, 48, Color(0.92, 0.18, 0.12, 0.05 + 0.06 * pulse), 28.0, true)

	# ---- Thorn ticks along the outer rail -----------------------------------
	for i in range(15):
		var tt := float(i) / 14.0
		var ang := lerpf(a0, a1, tt)
		var radial := Vector2(cos(ang), sin(ang))
		var base := c + radial * (r + 4.0)
		var thorn_len := 7.5 if i % 2 == 0 else 4.5
		if i == 0 or i == 14:
			thorn_len = 9.5
		draw_line(base + Vector2(0.8, 1.2), base + Vector2(0.8, 1.2) + radial * thorn_len, Color(0.0, 0.0, 0.0, 0.45), 1.6, true)
		draw_line(base, base + radial * thorn_len, Color(band_lo.r, band_lo.g, band_lo.b, 0.85), 1.3, true)

	# ---- Layered dark backing and silver crescent rails ---------------------
	draw_arc(c + Vector2(1.0, 1.6), r + 1.0, a0, a1, 48, Color(0.0, 0.0, 0.0, 0.55), 9.0, true)
	draw_arc(c, r, a0, a1, 48, Color(0.045, 0.032, 0.050, 0.92), 8.4, true)
	draw_arc(c, r + 4.0, a0, a1, 48, band_hi, 1.8, true)
	draw_arc(c, r, a0, a1, 48, Color(0.78, 0.74, 0.70, 0.94 if loaded else 0.55).lerp(C_BRIGHT, 0.6 * flash), 2.4, true)
	draw_arc(c, r - 4.0, a0, a1, 48, Color(band_lo.r, band_lo.g, band_lo.b, 0.92), 1.3, true)

	# Gothic fleur ornaments hanging inside the arc at every chamber, plus
	# diamond studs between them.
	var chamber_ang: Array[float] = []
	for i in range(max_ammo):
		var off := 0.0
		if max_ammo > 1:
			off = lerpf(-SPIKE_HALF_SPAN, SPIKE_HALF_SPAN, float(i) / float(max_ammo - 1))
		chamber_ang.append(-PI * 0.5 + off)
	for i in range(max_ammo):
		var ang := chamber_ang[i]
		var fleur_col := Color(0.74, 0.68, 0.62, 0.90).lerp(C_GOLD, 0.35)
		var fleur_accent := accent
		if i < ammo and _regen_flash > 0.0 and i == ammo - 1:
			fleur_col = C_BRIGHT
			fleur_accent = Color(1.0, 0.94, 0.78, 1.0)
		_draw_fleur(c, ang, r - 4.0, 14.0, fleur_col, fleur_accent)
		if i < max_ammo - 1:
			var mid := (chamber_ang[i] + chamber_ang[i + 1]) * 0.5
			var m_rad := Vector2(cos(mid), sin(mid))
			var m_pos := c + m_rad * r
			_draw_diamond(m_pos + Vector2(1.0, 1.4), 3.2, Color(0.0, 0.0, 0.0, 0.45))
			_draw_diamond(m_pos, 2.6, accent)
			_draw_diamond(c + m_rad * (r - 8.0), 1.5, Color(fleur_col.r, fleur_col.g, fleur_col.b, 0.62))

	# ---- Bullet spikes: one long needle per loaded round --------------------
	for i in range(max_ammo):
		var ang := chamber_ang[i]
		var off_norm := 0.0
		if max_ammo > 1:
			off_norm = absf(float(i) / float(max_ammo - 1) * 2.0 - 1.0)
		var full_len := SPIKE_MIN_LEN + 17.0 * (1.0 - off_norm)
		var is_loaded := i < ammo
		var hot := 0.0
		if is_loaded:
			hot = maxf(0.42 * flash, _regen_flash if i == ammo - 1 else 0.0)
		else:
			hot = flash if i == ammo else 0.0
		_draw_spike(c, ang, r + 5.0, full_len, is_loaded, hot, pulse, kick, accent)

	# ---- Key-cap badge in the hollow of the crown ---------------------------
	var badge_c := c + Vector2(0.0, 12.0)
	var badge_fill := Color(0.05, 0.035, 0.055, 0.94)
	if flash > 0.0:
		badge_fill = Color(0.34, 0.09, 0.06, 0.96)
	elif spent:
		badge_fill = Color(0.14, 0.03, 0.04, 0.94)
	draw_circle(badge_c + Vector2(1.0, 1.6), KEY_BADGE_RADIUS + 3.0, Color(0.0, 0.0, 0.0, 0.45))
	draw_circle(badge_c, KEY_BADGE_RADIUS + 2.5, Color(0.035, 0.022, 0.04, 0.95))
	draw_circle(badge_c, KEY_BADGE_RADIUS, badge_fill)
	var border := Color(0.64, 0.56, 0.48, 0.80)
	if loaded:
		border = Color(1.0, 0.84, 0.58, 0.80 + 0.18 * _regen_flash)
	else:
		border = Color(0.86, 0.30, 0.24, 0.74 + 0.22 * pulse)
	draw_arc(badge_c, KEY_BADGE_RADIUS, 0.0, TAU, 36, border, 2.0, true)
	# Tiny cardinal ticks around the badge like a compass rose.
	for k in range(4):
		var ka := PI * 0.25 + float(k) * PI * 0.5
		_draw_diamond(badge_c + Vector2(cos(ka), sin(ka)) * (KEY_BADGE_RADIUS + 0.5), 2.0, accent)
	var key_col := Color(1.0, 0.90, 0.72, 1.0) if loaded else Color(0.86, 0.64, 0.56, 0.86)
	var key_size := 13 if key_text.length() <= 2 else (10 if key_text.length() <= 4 else 8)
	_draw_centered_text(f_title if f_title != null else f_caps, key_text, badge_c + Vector2(0.0, 4.6 if key_size >= 12 else 3.2), key_size, key_col)


## A little gothic fleur-de-lis pointing inward from the crescent rail: one
## spearhead leaf with a bright vein, two flanking buds and a collar bead.
func _draw_fleur(c: Vector2, ang: float, r_base: float, sz: float, col: Color, accent: Color) -> void:
	var radial := Vector2(cos(ang), sin(ang))
	var tangent := Vector2(-sin(ang), cos(ang))
	var base := c + radial * r_base
	var tip := base - radial * sz
	var leaf := PackedVector2Array([
		base,
		base - radial * sz * 0.40 + tangent * sz * 0.26,
		tip,
		base - radial * sz * 0.40 - tangent * sz * 0.26,
	])
	var shadow := PackedVector2Array()
	for p in leaf:
		shadow.append(p + Vector2(0.8, 1.2))
	draw_colored_polygon(shadow, Color(0.0, 0.0, 0.0, 0.45))
	draw_colored_polygon(leaf, col)
	draw_line(base - radial * sz * 0.16, tip + radial * sz * 0.16, accent, 1.1, true)
	# Side buds curling toward the tip.
	for s in range(2):
		var side := -1.0 if s == 0 else 1.0
		var bud := base - radial * sz * 0.26 + tangent * side * sz * 0.46
		var bud_r := sz * 0.17
		draw_circle(bud + Vector2(0.6, 1.0), bud_r, Color(0.0, 0.0, 0.0, 0.42))
		draw_circle(bud, bud_r, col)
		var cc := base - radial * sz * 0.50 + tangent * side * sz * 0.30
		draw_arc(cc, sz * 0.15, 0.0, TAU, 10, Color(col.r, col.g, col.b, 0.72), 1.0, true)
	# Collar bead sitting on the rail.
	draw_circle(base + Vector2(0.9, 1.3), sz * 0.19, Color(0.0, 0.0, 0.0, 0.45))
	draw_circle(base, sz * 0.19, accent)


## One chamber: a long tapered needle when loaded, a short sullen stub when
## spent (with a fading ember on the chamber that was just fired).
func _draw_spike(c: Vector2, ang: float, r0: float, length: float, loaded: bool, hot: float, pulse: float, kick: float, accent: Color) -> void:
	var radial := Vector2(cos(ang), sin(ang))
	var tangent := Vector2(-sin(ang), cos(ang))
	var start := c + radial * (r0 + 3.0 * kick)

	# Base collar: a small diamond riding the outer rail.
	var collar_col := accent
	if loaded:
		collar_col = accent.lerp(Color(1.0, 0.95, 0.82, 1.0), clampf(0.35 + hot * 0.6, 0.0, 1.0))
	else:
		collar_col = Color(0.52, 0.20, 0.18, 0.70 + 0.25 * pulse)
	_draw_diamond(start + Vector2(0.9, 1.3), 4.2, Color(0.0, 0.0, 0.0, 0.5))
	_draw_diamond(start, 3.7, collar_col)

	if not loaded:
		# Short spent stub with a faint crimson ember.
		var stub_len := 11.0 + 4.0 * hot
		var stub_tip := start + radial * stub_len
		var stub := PackedVector2Array([start + tangent * 1.8, stub_tip, start - tangent * 1.8])
		draw_colored_polygon(stub, Color(0.15, 0.12, 0.14, 0.82))
		draw_line(start, stub_tip, Color(0.66, 0.30, 0.27, 0.60 + 0.25 * pulse), 1.2, true)
		if hot > 0.01:
			draw_circle(stub_tip, 6.0 * hot, Color(1.0, 0.46, 0.22, 0.30 * hot))
			draw_circle(stub_tip, 1.8 + 1.6 * hot, Color(1.0, 0.78, 0.46, 0.95))
		else:
			draw_circle(stub_tip, 1.5, Color(0.88, 0.30, 0.24, 0.45 + 0.35 * pulse))
		return

	var tip := start + radial * length * (1.0 - 0.08 * kick)
	# Warm halo behind the needle.
	var halo_a := 0.10 + 0.16 * hot + 0.06 * pulse
	draw_line(start + radial * 5.0, tip - radial * 7.0, Color(1.0, 0.70, 0.40, halo_a), 8.0, true)
	draw_line(start + radial * 5.0, tip - radial * 7.0, Color(1.0, 0.80, 0.52, halo_a * 1.25), 4.0, true)
	# Drop shadow.
	var start_sh := start + Vector2(1.1, 1.7)
	var tip_sh := tip + Vector2(1.1, 1.7)
	draw_colored_polygon(PackedVector2Array([start_sh + tangent * 2.6, tip_sh, start_sh - tangent * 2.6]), Color(0.0, 0.0, 0.0, 0.55))
	# Tapered silver-gold needle.
	var body_col := Color(0.80, 0.66, 0.46, 0.97).lerp(Color(1.0, 0.94, 0.82, 1.0), 0.30 + 0.55 * hot)
	draw_colored_polygon(PackedVector2Array([start + tangent * 2.6, tip, start - tangent * 2.6]), body_col)
	# Bright ivory core running nearly to the point.
	var core_tip := start + radial * length * 0.90 * (1.0 - 0.08 * kick)
	draw_colored_polygon(PackedVector2Array([start + tangent * 1.1, core_tip, start - tangent * 1.1]), Color(1.0, 0.97, 0.88, 0.90))
	# Dark edge lines keep the needle crisp over bright scenery.
	var edge := Color(0.14, 0.10, 0.08, 0.72)
	draw_line(start + tangent * 2.6, tip, edge, 0.9, true)
	draw_line(start - tangent * 2.6, tip, edge, 0.9, true)
	# Glinting tip.
	if hot > 0.01:
		draw_circle(tip, 5.5 + 6.0 * hot, Color(1.0, 0.82, 0.48, 0.22 * hot))
		draw_circle(tip, 2.2 + 1.2 * hot, Color(1.0, 0.98, 0.88, 0.98))
	else:
		draw_circle(tip, 2.0, Color(1.0, 0.97, 0.88, 0.92))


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
