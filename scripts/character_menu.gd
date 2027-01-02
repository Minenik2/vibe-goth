class_name CharacterMenu
extends CanvasLayer
## The hunter's character screen (opened with the `character_menu` binding, C
## by default). A dedicated 3D stage renders the hunter on the right side of
## the screen against a blood-moon apse while the left column carries the
## hunter's record: soul level, banked blood, vitality and the three attributes
## (Strength / Erosion / Constitution), plus mementos, gear and talent pages.
##
## The top tab bar (CHARACTER / MEMENTOS / GEAR / TALENTS) is clickable or driven
## with A / D: switching tabs smoothly orbits and re-frames the stage camera,
## swaps the hunter into a tab-specific stance and fades the new page in.
## Built entirely in code, like the HUD, pause menu and Vigil Flame screen.

signal closed
## Emitted when the Mementos action button is pressed. `id` is the memento to
## equip, or "" to remove the currently equipped one.
signal memento_equip_requested(id: String)
## Emitted when the player confirms Amplify on a memento below its level cap.
## main.gd validates the blood cost, raises its level and refreshes the record.
signal memento_amplify_requested(id: String)
## Emitted when the player confirms Ascend on a max-level memento. main.gd
## validates the blood + material cost, raises its ascension count and
## refreshes the record.
signal memento_ascend_requested(id: String)

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_ROSE := Color(0.86, 0.44, 0.42)
const C_CRIMSON := Color(0.82, 0.24, 0.24)
const C_MUTED := Color(0.72, 0.66, 0.62, 0.88)
const C_DIM := Color(0.52, 0.47, 0.45, 0.82)
const C_SILVER := Color(0.78, 0.80, 0.88)
const C_SECTION_BLUE := Color(0.34, 0.48, 0.72)

const TAB_IDS := ["character", "mementos", "gear", "talents"]
const TABS := [
	{"id": "character", "label": "CHARACTER", "index": "01"},
	{"id": "mementos", "label": "MEMENTOS", "index": "02"},
	{"id": "gear", "label": "GEAR", "index": "03"},
	{"id": "talents", "label": "TALENTS", "index": "04"},
]

## Per-tab pose and camera rig for the 3D stage. `yaw` orbits the camera around
## the hunter (0 = dead ahead), `shift` slides the aim point left so the hunter
## sits on the right side of the frame, and `pose` is the showcase stance.
const TAB_RIGS := [
	{"pose": "character", "yaw": 0.34, "height": 1.30, "dist": 5.30, "fov": 31.0, "shift": 1.06, "focus_y": 1.02, "model_yaw": 0.00},
	{"pose": "weapon", "yaw": -0.62, "height": 1.06, "dist": 5.65, "fov": 33.0, "shift": 0.58, "focus_y": 1.12, "model_yaw": 0.10},
	{"pose": "gear", "yaw": 0.88, "height": 1.22, "dist": 5.05, "fov": 32.0, "shift": 0.90, "focus_y": 1.04, "model_yaw": 0.24},
	{"pose": "talents", "yaw": 0.00, "height": 4.60, "dist": 6.40, "fov": 35.0, "shift": 0.0, "focus_y": 1.00, "focus_z": 1.40, "model_yaw": 0.00},
]

const STATS := [
	{"id": "str", "name": "Strength", "desc": "Increases ATK"},
	{"id": "erosion", "name": "Erosion", "desc": "Increases CRIT Rate and Break Efficiency"},
	{"id": "con", "name": "Constitution", "desc": "Increases HP and DEF"},
]

## Core stats shown in the Character page summary strip and the stat sheet's
## Base Stats section, in display order.
const STAT_SUMMARY := [
	{"id": "hp", "label": "HP", "sheet_label": "HP", "icon": "hp"},
	{"id": "atk", "label": "ATK", "sheet_label": "ATK", "icon": "atk"},
	{"id": "def", "label": "DEF", "sheet_label": "DEF", "icon": "def"},
	{"id": "crit_rate", "label": "CRIT RATE", "sheet_label": "CRIT Rate", "icon": "crit_rate"},
	{"id": "crit_dmg", "label": "CRIT DMG", "sheet_label": "CRIT DMG", "icon": "crit_dmg"},
]

## Explanation revealed by clicking the Break Efficiency info circle in the stat sheet.
const BREAK_EFFICIENCY_HELP := "The higher the character's break efficiency, the faster you build up the enemy's stun bar."


## Small procedural line-art icons for the stat strip and stat sheet rows.
class StatIcon:
	extends Control

	var kind := "hp"
	var tint := Color(0.86, 0.70, 0.48)

	func _init(icon_kind: String = "hp", icon_tint: Color = Color(0.86, 0.70, 0.48)) -> void:
		kind = icon_kind
		tint = icon_tint
		custom_minimum_size = Vector2(26, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		var col := tint
		match kind:
			"hp":
				draw_arc(c, 7.5, 0.0, TAU, 28, col, 1.6, true)
				draw_line(c + Vector2(-4.2, 0.0), c + Vector2(4.2, 0.0), col, 1.8, true)
				draw_line(c + Vector2(0.0, -4.2), c + Vector2(0.0, 4.2), col, 1.8, true)
			"atk":
				draw_line(c + Vector2(-7.5, 7.5), c + Vector2(7.0, -7.0), col, 2.0, true)
				draw_line(c + Vector2(-1.8, 0.5), c + Vector2(3.8, -1.8), col, 1.6, true)
				draw_circle(c + Vector2(-7.5, 7.5), 1.5, col)
			"def":
				var pts := PackedVector2Array([
					c + Vector2(0.0, -8.5), c + Vector2(7.0, -5.8),
					c + Vector2(6.4, 2.4), c + Vector2(0.0, 8.5),
					c + Vector2(-6.4, 2.4), c + Vector2(-7.0, -5.8),
					c + Vector2(0.0, -8.5),
				])
				draw_polyline(pts, col, 1.7, true)
				draw_line(c + Vector2(0.0, -4.6), c + Vector2(0.0, 4.2), col, 1.2, true)
			"crit_rate":
				var star := PackedVector2Array([
					c + Vector2(0.0, -8.5), c + Vector2(2.1, -2.1),
					c + Vector2(8.5, 0.0), c + Vector2(2.1, 2.1),
					c + Vector2(0.0, 8.5), c + Vector2(-2.1, 2.1),
					c + Vector2(-8.5, 0.0), c + Vector2(-2.1, -2.1),
					c + Vector2(0.0, -8.5),
				])
				draw_polyline(star, col, 1.5, true)
			"crit_dmg":
				for i in range(4):
					var ang := float(i) * PI * 0.5 + PI * 0.25
					var dir := Vector2(cos(ang), sin(ang))
					draw_line(c + dir * 2.6, c + dir * 8.2, col, 1.9, true)
				draw_arc(c, 3.8, 0.0, TAU, 20, col, 1.5, true)
			"break":
				draw_arc(c, 7.8, -PI * 0.75, PI * 0.75, 28, col, 1.7, true)
				draw_line(c + Vector2(2.0, -7.5), c + Vector2(-2.4, -2.6), col, 1.5, true)
				draw_line(c + Vector2(-2.4, -2.6), c + Vector2(2.2, 0.0), col, 1.5, true)
				draw_line(c + Vector2(2.2, 0.0), c + Vector2(-2.4, 3.0), col, 1.5, true)
				draw_line(c + Vector2(-2.4, 3.0), c + Vector2(2.0, 7.5), col, 1.5, true)

## Custom-drawn rarity star row (3 blue / 4 purple / 5 yellow stars).
class RarityStars:
	extends Control

	var count := 3
	var color := Color(0.30, 0.58, 0.98)
	## When true the control stretches to its anchor rect and spreads the stars
	## across the available width (used on small switch-grid tiles).
	var fill_width := false

	func _init(p_count: int = 3, p_color: Color = Color(0.30, 0.58, 0.98), p_fill_width: bool = false) -> void:
		fill_width = p_fill_width
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		set_stars(p_count, p_color)

	func set_stars(p_count: int, p_color: Color) -> void:
		count = clampi(p_count, 1, 5)
		color = p_color
		if fill_width:
			custom_minimum_size = Vector2(0, 0)
		else:
			custom_minimum_size = Vector2(24.0 * count + 6.0, 24.0)
		queue_redraw()

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		var slot_w := size.x / float(count)
		var outer := minf(minf(size.y * 0.44, slot_w * 0.42), 10.5)
		var inner := outer * 0.46
		for i in range(count):
			var c := Vector2(slot_w * (float(i) + 0.5), size.y * 0.5)
			var pts := PackedVector2Array()
			for k in range(10):
				var ang := -PI * 0.5 + float(k) * PI / 5.0
				var rad := outer if k % 2 == 0 else inner
				pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			var outline := PackedVector2Array(pts)
			outline.append(pts[0])
			draw_colored_polygon(pts, color)
			draw_polyline(outline, Color(1.0, 1.0, 1.0, 0.72), 1.1, true)


## Small gold check medallion shown in the top-right corner of a Switch-grid
## memento tile to mark the currently equipped memento.
class EquippedBadge:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(18, 18)
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		draw_circle(c, r + 1.4, Color(0.04, 0.035, 0.05, 0.90))
		draw_circle(c, r, Color(0.98, 0.80, 0.42, 0.98))
		draw_arc(c, r, 0.0, TAU, 24, Color(1.0, 0.94, 0.76, 0.96), 1.2, true)
		var check := PackedVector2Array([
			c + Vector2(-r * 0.46, 0.02),
			c + Vector2(-r * 0.12, r * 0.36),
			c + Vector2(r * 0.50, -r * 0.34),
		])
		draw_polyline(check, Color(0.12, 0.09, 0.06, 0.96), maxf(1.6, r * 0.24), true)


## Ascension diamond row shown below a memento title: `count` (max ascensions,
## 0-6) diamonds across, greyed out until earned; each ascension point lights
## one diamond in gold from left to right. When `blink_next` is on (the Ascend
## view at the level cap, whether or not blood / materials are affordable), the
## next unearned diamond blinks gold so the upcoming ascension point stands out.
class AscensionDiamonds:
	extends Control

	const BLINK_SPEED := 3.6
	const BLINK_PEAK := 0.94

	var count := 6
	var current_ascension := 0
	var blink_next := false
	var _blink_t := 0.0

	func _init(p_count: int = 6, p_current: int = 0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		set_process(false)
		set_ascension(p_current, p_count)

	func set_ascension(p_current: int, p_count: int = -1) -> void:
		if p_count > 0:
			count = clampi(p_count, 1, 10)
		current_ascension = clampi(p_current, 0, count)
		custom_minimum_size = Vector2(float(count) * 17.0 + 4.0, 18.0)
		queue_redraw()

	## Turns the next unearned diamond's blink on/off. `blink_next` only
	## affects the diamond at index `current_ascension` (never a lit one or a
	## completed row).
	func set_blink_next(enabled: bool) -> void:
		var next_enabled := enabled and current_ascension < count
		if blink_next == next_enabled:
			return
		blink_next = next_enabled
		if not blink_next:
			_blink_t = 0.0
		set_process(blink_next)
		queue_redraw()

	## Blink phase 0..1 (1 = brightest). Exposed for tests.
	func blink_pulse() -> float:
		if not blink_next:
			return 0.0
		return 0.5 + 0.5 * sin(_blink_t * BLINK_SPEED)

	func _process(delta: float) -> void:
		if not blink_next or not is_visible_in_tree():
			return
		_blink_t += delta
		queue_redraw()

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		for i in range(count):
			var c := Vector2(9.0 + float(i) * 17.0, size.y * 0.5)
			var lit := i < current_ascension
			var blinking := blink_next and i == current_ascension
			var pulse := blink_pulse() if blinking else 0.0
			var r := 6.2 if lit else 5.6
			if blinking:
				r = lerpf(5.6, 6.6, pulse)
			var pts := PackedVector2Array([
				c + Vector2(0.0, -r), c + Vector2(r, 0.0),
				c + Vector2(0.0, r), c + Vector2(-r, 0.0),
			])
			var outline := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
			if lit:
				draw_colored_polygon(pts, Color(0.98, 0.80, 0.42, 0.98))
				draw_polyline(outline, Color(1.0, 0.94, 0.76, 0.96), 1.4, true)
				var glint := 2.2
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0.0, -glint), c + Vector2(glint, 0.0),
					c + Vector2(0.0, glint), c + Vector2(-glint, 0.0),
				]), Color(1.0, 0.97, 0.86, 0.85))
			elif blinking:
				# Soft halo behind the next diamond, breathing with the blink.
				var halo := lerpf(7.4, 11.2, pulse)
				var halo_pts := PackedVector2Array([
					c + Vector2(0.0, -halo), c + Vector2(halo, 0.0),
					c + Vector2(0.0, halo), c + Vector2(-halo, 0.0),
				])
				draw_colored_polygon(halo_pts, Color(0.98, 0.82, 0.46, 0.05 + 0.26 * pulse))
				var fill := Color(0.19, 0.20, 0.27, 0.82).lerp(Color(0.98, 0.80, 0.42, 0.98), pulse * BLINK_PEAK)
				var rim := Color(0.50, 0.53, 0.64, 0.62).lerp(Color(1.0, 0.94, 0.76, 1.0), pulse * BLINK_PEAK)
				draw_colored_polygon(pts, fill)
				draw_polyline(outline, rim, 1.2 + 0.7 * pulse, true)
				if pulse > 0.35:
					var glint := 2.2 * pulse
					draw_colored_polygon(PackedVector2Array([
						c + Vector2(0.0, -glint), c + Vector2(glint, 0.0),
						c + Vector2(0.0, glint), c + Vector2(-glint, 0.0),
					]), Color(1.0, 0.97, 0.86, 0.85 * pulse))
			else:
				draw_colored_polygon(pts, Color(0.19, 0.20, 0.27, 0.82))
				draw_polyline(outline, Color(0.50, 0.53, 0.64, 0.62), 1.2, true)


## Magnifying-glass glyph for the circular Full Art button beside Switch.
class MagnifierIcon:
	extends Control

	var tint := Color(0.90, 0.86, 0.78)

	func _init(p_tint: Color = Color(0.90, 0.86, 0.78)) -> void:
		tint = p_tint
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(22, 22)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var lens := Vector2(size.x * 0.42, size.y * 0.42)
		var radius := minf(size.x, size.y) * 0.25
		draw_arc(lens, radius, 0.0, TAU, 28, tint, 2.0, true)
		draw_line(lens + Vector2(radius * 0.74, radius * 0.74), Vector2(size.x * 0.84, size.y * 0.84), tint, 2.4, true)
		draw_arc(lens, radius * 0.55, PI * 1.05, PI * 1.55, 10, Color(tint.r, tint.g, tint.b, 0.55), 1.1, true)


## Empty memento-card interior shown when no memento is equipped: a dark
## reliquary backdrop with a small silver cross emblem in the centre (as in
## the reference empty slot).
class EmptyMementoArt:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.028, 0.029, 0.040, 0.99), true)
		# Soft vertical silver haze behind the emblem.
		var cx := size.x * 0.5
		for i in range(9):
			var t := float(i) / 8.0
			var w := lerpf(size.x * 0.62, size.x * 0.08, t)
			var a := lerpf(0.010, 0.070, t)
			draw_rect(Rect2(cx - w * 0.5, size.y * 0.05, w, size.y * 0.90), Color(0.40, 0.44, 0.58, a), true)
		var inner := Rect2(Vector2(8, 8), size - Vector2(16, 16))
		draw_rect(inner, Color(0.68, 0.72, 0.84, 0.20), false, 1.0)
		var c := Vector2(cx, size.y * 0.48)
		var silver := Color(0.82, 0.85, 0.94, 0.88)
		var dim := Color(0.64, 0.68, 0.80, 0.52)
		var sc := clampf(size.y / 450.0, 0.65, 1.2)
		# Four-armed silver cross with flared diamond tips.
		draw_line(c + Vector2(-24, 0) * sc, c + Vector2(24, 0) * sc, silver, 2.0 * sc, true)
		draw_line(c + Vector2(0, -34) * sc, c + Vector2(0, 34) * sc, silver, 2.0 * sc, true)
		for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var tip: Vector2 = c + dir * 34.0 * sc
			var side := Vector2(-dir.y, dir.x)
			var d := PackedVector2Array([
				tip + dir * 10.0 * sc, tip + side * 4.2 * sc,
				tip - dir * 2.6 * sc, tip - side * 4.2 * sc,
			])
			draw_colored_polygon(d, silver)
			var notch: Vector2 = c + dir * 21.0 * sc
			draw_line(notch, notch + (dir + side) * 6.0 * sc, dim, 1.5 * sc, true)
			draw_line(notch, notch + (dir - side) * 6.0 * sc, dim, 1.5 * sc, true)
		# Centre diamond cut-out.
		var cd := 7.5 * sc
		var centre_d := PackedVector2Array([c + Vector2(0, -cd), c + Vector2(cd, 0), c + Vector2(0, cd), c + Vector2(-cd, 0)])
		draw_colored_polygon(centre_d, Color(0.10, 0.10, 0.15, 0.96))
		draw_polyline(PackedVector2Array([centre_d[0], centre_d[1], centre_d[2], centre_d[3], centre_d[0]]), silver, 1.5 * sc, true)
		# Faint diagonal glints.
		draw_line(c + Vector2(-64, -18) * sc, c + Vector2(-46, -36) * sc, dim, 1.2 * sc, true)
		draw_line(c + Vector2(46, 36) * sc, c + Vector2(64, 18) * sc, dim, 1.2 * sc, true)


## Faded sunburst-over-altar icon above the "Inactive" caption on the empty
## memento slot (matches the reference's dim inactive state).
class InactiveEmblem:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(176, 146)
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		var ink := Color(0.72, 0.75, 0.84, 0.62)
		var faint := Color(0.62, 0.66, 0.78, 0.38)
		var cx := size.x * 0.5
		var sun := Vector2(cx, size.y * 0.33)
		var r := minf(size.x, size.y) * 0.082
		draw_arc(sun, r, 0.0, TAU, 32, ink, 2.0, true)
		for i in range(16):
			var ang := TAU * float(i) / 16.0
			var dir := Vector2(cos(ang), sin(ang))
			if i % 2 == 0:
				draw_line(sun + dir * (r + 5.0), sun + dir * (r + 17.0), ink, 1.8, true)
			else:
				draw_circle(sun + dir * (r + 11.0), 1.7, ink)
		draw_colored_polygon(PackedVector2Array([
			sun + Vector2(0, -r * 0.62), sun + Vector2(r * 0.42, 0),
			sun + Vector2(0, r * 0.62), sun + Vector2(-r * 0.42, 0),
		]), faint)
		draw_line(sun + Vector2(0, r + 20.0), Vector2(cx, size.y * 0.64), faint, 1.5, true)
		var by := size.y * 0.62
		draw_polyline(PackedVector2Array([
			Vector2(cx - 50, by), Vector2(cx - 44, by + 26),
			Vector2(cx - 4, by + 38), Vector2(cx, by + 32),
		]), ink, 2.0, true)
		draw_polyline(PackedVector2Array([
			Vector2(cx + 50, by), Vector2(cx + 44, by + 26),
			Vector2(cx + 4, by + 38), Vector2(cx, by + 32),
		]), ink, 2.0, true)
		draw_line(Vector2(cx, by + 4), Vector2(cx, by + 38), ink, 1.8, true)
		draw_line(Vector2(cx - 36, by + 12), Vector2(cx - 12, by + 22), faint, 1.3, true)
		draw_line(Vector2(cx + 36, by + 12), Vector2(cx + 12, by + 22), faint, 1.3, true)
		draw_circle(Vector2(cx - 66, by + 8), 2.0, faint)
		draw_circle(Vector2(cx + 66, by + 8), 2.0, faint)


## Small red notification dot on the corner of the empty-slot Use button.
class NotificationDot:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(12, 12)
		resized.connect(queue_redraw)

	func _draw() -> void:
		draw_circle(size * 0.5, 4.5, Color(0.86, 0.28, 0.16, 0.96))
		draw_arc(size * 0.5, 4.5, 0.0, TAU, 20, Color(0.98, 0.78, 0.62, 0.65), 1.0, true)


## Ornate frame overlay drawn on top of a memento's illustration card:
## double border, corner diamonds, sparkle stars and a small script signature.
## The frame tint follows the memento's rarity colour (blue / purple / yellow).
class MementoCardOrnament:
	extends Control

	var script_font: Font
	var frame_color := Color(0.88, 0.90, 0.96)
	var signature_text := "Crimson Vesper"

	func _init(font: Font) -> void:
		script_font = font
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_frame_color(p_color: Color) -> void:
		frame_color = p_color
		queue_redraw()

	func _draw() -> void:
		var bright := frame_color.lightened(0.28)
		var mid := frame_color.lerp(Color(0.55, 0.55, 0.62), 0.35)
		var full := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		draw_rect(full, Color(bright.r, bright.g, bright.b, 0.95), false, 2.0)
		draw_rect(full.grow(-7.0), Color(mid.r, mid.g, mid.b, 0.80), false, 1.0)
		for c in [Vector2(16, 16), Vector2(size.x - 16, 16), Vector2(16, size.y - 16), Vector2(size.x - 16, size.y - 16)]:
			var d := PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0)])
			draw_colored_polygon(d, Color(bright.r, bright.g, bright.b, 0.96))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)]), Color(0.16, 0.14, 0.22, 0.90))
		for i in range(4):
			var p := Vector2(40.0 + i * 17.0, 32.0 - i * 2.0)
			var r := 5.0 if i == 0 else 3.2
			var star := PackedVector2Array([
				p + Vector2(0, -r * 1.7), p + Vector2(r * 0.42, -r * 0.42),
				p + Vector2(r * 1.7, 0), p + Vector2(r * 0.42, r * 0.42),
				p + Vector2(0, r * 1.7), p + Vector2(-r * 0.42, r * 0.42),
				p + Vector2(-r * 1.7, 0), p + Vector2(-r * 0.42, -r * 0.42),
			])
			draw_colored_polygon(star, Color(1, 1, 1, 0.9))
		draw_arc(Vector2(32, size.y - 32), 16.0, PI, PI * 1.5, 12, Color(bright.r, bright.g, bright.b, 0.55), 1.2, true)
		draw_arc(Vector2(size.x - 32, size.y - 32), 16.0, PI * 1.5, TAU, 12, Color(bright.r, bright.g, bright.b, 0.55), 1.2, true)
		draw_arc(Vector2(32, 32), 16.0, PI * 0.5, PI, 12, Color(bright.r, bright.g, bright.b, 0.46), 1.2, true)
		draw_arc(Vector2(size.x - 32, 32), 16.0, PI, PI * 0.5, 12, Color(bright.r, bright.g, bright.b, 0.46), 1.2, true)
		if script_font != null:
			draw_string(script_font, Vector2(size.x - 252.0, size.y - 22.0), signature_text, HORIZONTAL_ALIGNMENT_RIGHT, 220.0, 16, Color(0.92, 0.93, 0.98, 0.78))


## Directory holding the editable memento resources. Each `.tres` is a
## MementoData resource (identity, rarity stars, level, base HP / ATK bonuses, ascension
## tuning, Motive Skill copy and illustration path).
const MEMENTO_DIR := "res://resource/mementos"
static var _memento_resource_cache: Array[MementoData] = []
static var _memento_resources_loaded := false

const GEAR_ITEMS := [
	{"badge": "HAT", "name": "VIGIL WIDE-BRIM", "tier": "SIGNATURE", "desc": "Brim pulled low against the blood moon; its shadow hides the dhampir's eyes."},
	{"badge": "COAT", "name": "CRIMSON-LINED GREATCOAT", "tier": "SIGNATURE", "desc": "Ragged past mending, scarlet within. It remembers every wind off the ravine."},
	{"badge": "SCARF", "name": "SABLE SCARF", "tier": "WORN", "desc": "Torn tails that stream behind a running hunter."},
	{"badge": "GLOVE", "name": "LEATHER GAUNTLETS", "tier": "FINE", "desc": "The grip worn smooth by the greatsword's leather."},
	{"badge": "BOOTS", "name": "SILVER-BUCKLED BOOTS", "tier": "FINE", "desc": "Quiet soles for graveyards; iron toes for what crawls out of them."},
]

## The four talents shown around the curved constellation on the TALENTS page,
## left to right: Hunter's Strike, E skill, Q ultimate and the passive. The same
## records feed the medallions and the expanded detail panel.
const TALENTS := [
	{
		"id": "basic", "badge": "LEFT CLICK", "name": "Hunter's Strike", "emblem": "blade",
		"kind": "Basic Attack", "rank": 1, "max_rank": 10, "cost": 250, "requires": 2,
		"desc": "Press Basic Attack to unleash an attack of up to 5 strikes, dealing DMG.\nThe 1st and 3rd strikes grant 1 Ammunition on hit.\nThe 5th strike grants 2 Ammunition on hit.",
		"about_header": "",
		"about_header2": "",
		"about_body": "",
		"details": [
			"1st strike  DMG 12.50%",
			"2nd strike  DMG 15.18%",
			"3rd strike  DMG 18.75%",
			"4th strike  DMG 23.21%",
			"5th strike  DMG 30.36%",
		],
		"flavor": "One cut is a warning. Five is the verdict.",
		"accent": Color(0.86, 0.70, 0.48),
	},
	{
		"id": "skill", "badge": "E", "name": "Tell-Tale Shot", "emblem": "gun",
		"kind": "Skill", "rank": 1, "max_rank": 10, "cost": 400, "requires": 3,
		"desc": "Press skill to expend 1 Ammunition and fire the gun at a locked target, dealing DMG.

Max Ammunition: 5",
		"about_header": "",
		"about_header2": "",
		"about_body": "",
		"details": [
			"Rank 1  ·  +5% handgun damage.",
			"Rank 2  ·  +10% handgun damage.",
			"Rank 3  ·  +15% handgun damage.",
		],
		"flavor": "Five rounds, and one last word.",
		"accent": Color(0.82, 0.78, 0.70),
	},
	{
		"id": "ultimate", "badge": "Q", "name": "Walpurgisnacht", "emblem": "wrath",
		"kind": "Ultimate", "rank": 1, "max_rank": 10, "cost": 600, "requires": 4,
		"desc": "Launch an attack that deals DMG",
		"about_header": "",
		"about_header2": "",
		"about_body": "",
		"details": [
			"Rank 1  ·  +5% ultimate damage.",
			"Rank 2  ·  +10% ultimate damage.",
			"Rank 3  ·  +15% ultimate damage.",
		],
		"flavor": "The night answers when he calls.",
		"accent": Color(0.86, 0.44, 0.42),
	},
	{
		"id": "passive", "badge": "PASSIVE", "name": "Last Shot", "emblem": "last_shot",
		"kind": "Skill Passive", "rank": 1, "max_rank": 10, "cost": 800, "requires": 5,
		"desc": "Hitting an enemy with the last round deals extra damage.",
		"about_header": "",
		"about_header2": "",
		"about_body": "",
		"details": [
			"Final round in the cylinder  ·  +10% damage.",
			"Triggers when one round remains.",
			"Passive  ·  active at rank 1.",
		],
		"flavor": "Make the last one count.",
		"accent": Color(0.82, 0.24, 0.24),
	},
]

const TalentArcScript := preload("res://scripts/talent_arc.gd")

var f_title: Font
var f_caps: Font
var f_body: Font
var f_body_i: Font
var f_caps_wide: FontVariation
var f_caps_med: FontVariation
var f_caps_small: FontVariation

var _root: Control
var _viewport_container: SubViewportContainer
var _viewport: SubViewport
var _hunter: HunterModel
var _stage_cam: Camera3D
var _flash: ColorRect
var _filter_rect: ColorRect
var _filter_material: ShaderMaterial

var _tab_buttons: Array[Button] = []
var _tab_underlines: Array[ColorRect] = []
var _tab_roots: Array[VBoxContainer] = []
var _tab_bar: HBoxContainer
var _content_holder: VBoxContainer
var _scroll: ScrollContainer
var _brand: Control
var _tab_tween: Tween
var _flash_tween: Tween
var _hint_label: Label
var _level_chip_label: Label
var _blood_chip_label: Label

# Dynamic Character page widgets.
var _level_big_label: Label
var _blood_big_label: Label
var _cost_line: Label
var _offering_bar: ProgressBar
var _stat_rows: Array[Dictionary] = []
var _stat_desc_label: Label
var _stat_strip: PanelContainer
var _stat_strip_open_btn: Button
var _stat_strip_labels: Dictionary = {}
var _stat_strip_hovered := false
# Full stat sheet opened by clicking the Character page summary strip.
var _stat_sheet: Control
var _stat_sheet_backdrop: ColorRect
var _stat_sheet_scroll: ScrollContainer
var _stat_sheet_body: VBoxContainer
var _stat_sheet_hint: Label
var _stat_sheet_panel: PanelContainer
var _stat_sheet_close_btn: Button
var _stat_sheet_base_rows: Array[Dictionary] = []
var _stat_sheet_advanced_rows: Array[Dictionary] = []
var _stat_sheet_values: Dictionary = {}
var _stat_sheet_bonus: Dictionary = {}
# Expandable per-stat breakdown rows keyed by stat id: container / chevron / rows.
var _stat_sheet_details: Dictionary = {}
var _stat_sheet_expanded: Dictionary = {}
var _stat_sheet_selected := 0
var _break_efficiency_label: Label
var _break_info_button: Button
var _stat_sheet_tip: PanelContainer
var _stat_sheet_tip_label: Label
var _stat_sheet_open := false

# Talents page: curved medallion arc over the full stage + expandable detail panel.
var _left_shade: TextureRect
var _talent_arc
var _detail_holder: Control
var _detail_panel: PanelContainer
var _detail_title: Label
var _detail_level: Label
var _detail_kind: Label
var _detail_tab_buttons: Array[Button] = []
var _detail_about_box: VBoxContainer
var _detail_details_box: VBoxContainer
var _detail_about_header: Label
var _detail_about_desc: Label
var _detail_about_header2: Label
var _detail_about_body: Label
var _detail_about_rule: ColorRect
var _detail_details_header: Label
var _detail_details_rule: ColorRect
var _detail_lines: Array[Label] = []
var _detail_flavor: Label
var _detail_cost_blood: Label
var _detail_cost_level: Label
var _detail_blood_line: Label
var _detail_require_button: Button

# Mementos page: full-screen illustrated card gallery with views toggled by
# _memento_mode: "detail" (currently equipped memento card + right panel +
# Full Art / Switch / Ascend, or the empty "Silver palette / Inactive / Use"
# slot when nothing is equipped), "switch" (Switch Motive grid + card +
# details; also opened by left-clicking the detail card), "ascend" (Amplify
# preview) and "art" (full-art lightbox opened by the circular Full Art button).
var _mementos: Array[MementoData] = []
var _mementos_overlay: Control
var _memento_detail_root: Control
var _memento_detail_panel: PanelContainer
var _memento_card: Control
var _memento_picture: TextureRect
var _memento_card_ornament: MementoCardOrnament
var _memento_stars: RarityStars
var _memento_title: Label
var _memento_diamonds: AscensionDiamonds
var _memento_level: Label
var _memento_hp_value: Label
var _memento_atk_value: Label
var _memento_base_note: Label
var _memento_skill_desc: Label
var _memento_flavor: Label
var _memento_status_label: Label
var _memento_switch_btn: Button
var _memento_ascend_btn: Button
var _memento_art_btn: Button
var _memento_detail_stage: Control
var _memento_detail_footer: Control

var _memento_empty_root: Control
var _memento_empty_card: Control
var _memento_empty_picture: EmptyMementoArt
var _memento_empty_card_ornament: MementoCardOrnament
var _memento_empty_inactive: Control
var _memento_empty_inactive_label: Label
var _memento_use_btn: Button

var _memento_art_root: Control
var _memento_art_card: PanelContainer
var _memento_art_picture: TextureRect

var _memento_switch_root: Control
var _memento_switch_panel: PanelContainer
var _memento_switch_card: Control
var _memento_switch_picture: TextureRect
var _memento_switch_card_ornament: MementoCardOrnament
var _memento_switch_stars: RarityStars
var _memento_switch_title: Label
var _memento_switch_diamonds: AscensionDiamonds
var _memento_switch_level: Label
var _memento_switch_hp_value: Label
var _memento_switch_atk_value: Label
var _memento_switch_base_note: Label
var _memento_switch_skill_desc: Label
var _memento_switch_flavor: Label
var _memento_switch_status_label: Label
var _memento_switch_action_btn: Button
var _memento_switch_ascend_btn: Button
var _memento_grid_buttons: Array[Button] = []
var _memento_grid_stars: Array[RarityStars] = []
var _memento_grid_equipped_badges: Array[EquippedBadge] = []
var _memento_grid_levels: Array[Label] = []
var _memento_back_switch_btn: Button

var _memento_ascend_root: Control
var _memento_ascend_card: Control
var _memento_ascend_picture: TextureRect
var _memento_ascend_card_ornament: MementoCardOrnament
var _memento_ascend_stars: RarityStars
var _memento_ascend_header_sub: Label
var _memento_ascend_header_title: Label
var _memento_ascend_title: Label
var _memento_ascend_diamonds: AscensionDiamonds
var _memento_ascend_level_now: Label
var _memento_ascend_level_next: Label
var _memento_ascend_hp_now: Label
var _memento_ascend_hp_next: Label
var _memento_ascend_atk_now: Label
var _memento_ascend_atk_next: Label
var _memento_ascend_material_bar: Control
var _memento_ascend_material_panel: Control
var _memento_ascend_material_name: Label
var _memento_ascend_material_count: Label
var _memento_ascend_cost_label: Label
var _memento_ascend_have_label: Label
var _memento_ascend_confirm_btn: Button
var _memento_back_ascend_btn: Button

var _memento_image_cache: Dictionary = {}
var _memento_index := 0
var _equipped_memento := ""
var _memento_ascensions: Dictionary = {}
var _memento_levels: Dictionary = {}
var _vesper_essence := 0
var _memento_mode := "detail"

# Live state.
var _open := false
var _active_tab := -1
var _selected_stat := 0
var _selected_talent := -1
var _hovered_talent := -1
var _detail_open := false
var _detail_clear_selection := false
var _detail_t := 0.0
var _detail_tab := "about"
var _level := 1
var _blood := 0
var _stats: Dictionary = {"str": 10, "erosion": 10, "con": 10}
var _cost := 45
var _hp := 100.0
var _max_hp := 100.0
var _atk := 100.0

# Camera rig state (current values ease toward the active tab's target).
var _cam_target: Dictionary = {}
var _cam_cur: Dictionary = {}
var _model_yaw_cur := 0.0
var _idle_t := 0.0


func _ready() -> void:
	layer = 23
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	f_title = load("res://assets/fonts/CinzelDecorative-Bold.ttf")
	f_caps = load("res://assets/fonts/Cinzel-Regular.ttf")
	f_body = load("res://assets/fonts/CormorantGaramond-Regular.ttf")
	f_body_i = load("res://assets/fonts/CormorantGaramond-Italic.ttf")
	f_caps_wide = _spaced(f_caps, 4)
	f_caps_med = _spaced(f_caps, 2)
	f_caps_small = _spaced(f_caps, 1)
	_mementos = load_mementos()
	_build()


func _spaced(base: Font, spacing: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	return fv


# ---------------------------------------------------------------------------
# Public API (driven by main.gd)
# ---------------------------------------------------------------------------

## Loads every MementoData resource from resource/mementos/*.tres (sorted by
## `order`, then id) and caches the list. Edit those .tres files to retune a
## memento's copy, stats, ascension or illustration without touching code.
static func load_mementos() -> Array[MementoData]:
	if _memento_resources_loaded:
		return _memento_resource_cache
	_memento_resources_loaded = true
	_memento_resource_cache.clear()
	var dir := DirAccess.open(MEMENTO_DIR)
	if dir != null:
		var files: Array[String] = []
		for file_name in dir.get_files():
			if file_name.ends_with(".tres"):
				files.append(file_name)
		files.sort()
		for file_name in files:
			var res := ResourceLoader.load(MEMENTO_DIR + "/" + file_name) as MementoData
			if res != null and res.id != "":
				_memento_resource_cache.append(res)
	_memento_resource_cache.sort_custom(func(a: MementoData, b: MementoData) -> bool:
		if a.order == b.order:
			return a.id < b.id
		return a.order < b.order)
	return _memento_resource_cache


## Returns the memento resource with `id`, or null when unknown.
static func find_memento(id: String) -> MementoData:
	if id == "":
		return null
	for entry in load_mementos():
		if entry.id == id:
			return entry
	return null


func set_equipped_memento(id: String) -> void:
	var next_id := id
	if next_id != "" and find_memento(next_id) == null:
		next_id = ""
	var changed := next_id != _equipped_memento
	_equipped_memento = next_id
	# Only jump the selection when the equipped memento actually changes. The
	# host re-syncs mementos after Amplify / Ascend, which must keep the card
	# currently open in the progression view even if it is not the equipped one.
	if changed and next_id != "":
		var equipped_idx := _equipped_memento_index()
		if equipped_idx >= 0:
			_memento_index = equipped_idx
	_refresh_memento_views()
	_refresh_hint()


func get_equipped_memento_id() -> String:
	return _equipped_memento


## Stores the per-memento ascension counts (id -> int) supplied by main.gd.
func set_memento_ascensions(ascensions: Dictionary) -> void:
	_memento_ascensions.clear()
	for key in ascensions:
		var entry := find_memento(str(key))
		if entry == null:
			continue
		var count := clampi(int(ascensions[key]), 0, entry.max_ascensions)
		if count > 0:
			_memento_ascensions[str(key)] = count
	_refresh_memento_views()


func get_memento_ascensions() -> Dictionary:
	return _memento_ascensions.duplicate()


func get_memento_ascension(id: String) -> int:
	var entry := find_memento(id)
	if entry == null:
		return 0
	var fallback := clampi(entry.ascension, 0, entry.max_ascensions)
	return clampi(int(_memento_ascensions.get(id, fallback)), 0, entry.max_ascensions)


## Stores the per-memento levels (id -> int) supplied by main.gd.
func set_memento_levels(levels: Dictionary) -> void:
	_memento_levels.clear()
	for key in levels:
		var entry := find_memento(str(key))
		if entry == null:
			continue
		var ascensions := get_memento_ascension(entry.id)
		var lvl := clampi(int(levels[key]), 1, entry.effective_max_level(ascensions))
		if lvl != entry.level:
			_memento_levels[str(key)] = lvl
	_refresh_memento_views()


func get_memento_levels() -> Dictionary:
	return _memento_levels.duplicate()


func get_memento_level(id: String) -> int:
	var entry := find_memento(id)
	if entry == null:
		return 1
	var ascensions := get_memento_ascension(id)
	var fallback := clampi(entry.level, 1, entry.effective_max_level(ascensions))
	return clampi(int(_memento_levels.get(id, fallback)), 1, entry.effective_max_level(ascensions))


## Stores the banked Vesper Essence shown in the Amplify / Ascend material panel.
func set_vesper_essence(count: int) -> void:
	_vesper_essence = maxi(0, count)
	_refresh_memento_views()


func get_vesper_essence() -> int:
	return _vesper_essence


func get_memento_mode() -> String:
	return _memento_mode


func get_selected_memento_id() -> String:
	if _memento_index < 0 or _memento_index >= _mementos.size():
		return ""
	return _mementos[_memento_index].id


func open(level: int, blood: int, stats: Dictionary, cost: int, hp: float = -1.0, max_hp: float = -1.0, atk: float = -1.0, def_value: float = -1.0, crit_rate_value: float = -1.0, crit_dmg_value: float = -1.0, break_value: float = -1.0, overworld_bonus_atk: float = -1.0) -> void:
	_open = true
	visible = true
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_filter_enabled(GameSettings.psx_filter)
	var equipped_idx := _equipped_memento_index()
	_memento_index = equipped_idx if equipped_idx >= 0 else 0
	_memento_mode = "detail"
	refresh(level, blood, stats, cost, hp, max_hp, atk, def_value, crit_rate_value, crit_dmg_value, break_value, overworld_bonus_atk)
	_selected_stat = 0
	_paint_stat_rows()
	_close_stat_sheet(true)
	_selected_talent = -1
	_hovered_talent = -1
	_close_talent_detail(true)
	_active_tab = -1
	select_tab(0, true)
	# Ease in from a wider, off-axis establishing angle.
	_cam_cur["yaw"] = float(_cam_target["yaw"]) + 0.24
	_cam_cur["dist"] = float(_cam_target["dist"]) + 0.85
	_cam_cur["fov"] = float(_cam_target["fov"]) + 3.0
	_apply_camera()
	_play_ui("play_character_menu_music")
	_play_ui("play_ui_confirm")


func close(silent: bool = false) -> void:
	if not _open:
		return
	_open = false
	visible = false
	_close_stat_sheet(true)
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _tab_tween and _tab_tween.is_valid():
		_tab_tween.kill()
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_play_ui("stop_character_menu_music")
	if not silent:
		_play_ui("play_ui_confirm")
		closed.emit()


func is_open() -> bool:
	return _open


## Mirrors the world's PSX presentation filter onto the 3D showcase stage. The
## menu text, tabs and panels stay crisp above it, exactly like the gameplay
## HUD over the filtered world.
func set_filter_enabled(on: bool) -> void:
	if _filter_rect != null:
		_filter_rect.visible = on


func get_active_tab_id() -> String:
	if _active_tab < 0 or _active_tab >= TAB_IDS.size():
		return ""
	return str(TAB_IDS[_active_tab])


## Refreshes the live record shown across the pages. Optional stat overrides
## let callers pass the hunter's live PlayerStats totals; when omitted they are
## derived from resource/player.tres plus the D&D attributes.
func refresh(level: int, blood: int, stats: Dictionary, cost: int, hp: float = -1.0, max_hp: float = -1.0, atk: float = -1.0, def_value: float = -1.0, crit_rate_value: float = -1.0, crit_dmg_value: float = -1.0, break_value: float = -1.0, overworld_bonus_atk: float = -1.0) -> void:
	_level = maxi(1, level)
	_blood = maxi(0, blood)
	_stats = stats.duplicate()
	_cost = maxi(1, cost)
	var ps := PlayerStats.load_base()
	ps.apply_attributes(_stats)
	_hp = hp if hp >= 0.0 else ps.hp
	_max_hp = maxf(1.0, max_hp if max_hp >= 0.0 else ps.hp)
	_atk = maxf(1.0, atk if atk >= 0.0 else ps.atk)

	_level_chip_label.text = "Lv. %d" % _level
	_blood_chip_label.text = "BLOOD  %d" % _blood

	_level_big_label.text = str(_level)
	_blood_big_label.text = str(_blood)
	_cost_line.text = "Next offering  ·  %d blood" % _cost
	_offering_bar.max_value = float(_cost)
	_offering_bar.value = float(mini(_blood, _cost))

	for i in range(_stat_rows.size()):
		var stat_id := str(STATS[i]["id"])
		var score := int(_stats.get(stat_id, 10))
		var val_label: Label = _stat_rows[i]["value"]
		val_label.text = str(score)
	var stat_def := def_value if def_value >= 0.0 else ps.def
	var stat_crit_rate := crit_rate_value if crit_rate_value >= 0.0 else ps.crit_rate
	var stat_crit_dmg := crit_dmg_value if crit_dmg_value >= 0.0 else ps.crit_dmg
	var stat_break := break_value if break_value >= 0.0 else ps.break_efficiency
	var summary_values := {
		"hp": str(roundi(_max_hp)),
		"atk": str(roundi(_atk)),
		"def": str(roundi(stat_def)),
		"crit_rate": "%.1f%%" % (stat_crit_rate * 100.0),
		"crit_dmg": "%.1f%%" % (stat_crit_dmg * 100.0),
	}
	for key in summary_values:
		if _stat_strip_labels.has(key):
			(_stat_strip_labels[key] as Label).text = str(summary_values[key])
	# Equipped memento bonus folded into BASE ATK / HP (separate from the level
	# base from resource/player.tres) and the field-only Overworld Bonus ATK
	# (e.g. memento passives) that stacks on top of the STR attribute bonus.
	var memento_bonus := _equipped_memento_bonus()
	var base_level_atk := ps.base_atk
	var base_level_hp := ps.base_hp
	var memento_atk := memento_bonus.x
	var memento_hp := memento_bonus.y
	var overworld_atk := overworld_bonus_atk
	if overworld_atk < 0.0:
		overworld_atk = maxf(0.0, _atk - base_level_atk - memento_atk - ps.bonus_atk)
	var base_hp_value := base_level_hp + memento_hp
	var base_atk_value := base_level_atk + memento_atk
	var bonus_hp_value := ps.bonus_hp
	var bonus_atk_total := ps.bonus_atk + overworld_atk
	var bonus_def_value := ps.bonus_def
	var bonus_crit_rate_value := ps.bonus_crit_rate
	# Reference-style stat rows show the base value large and the bonus beside it:
	# ATK = Base ATK (Base Level ATK + Base Memento ATK) + Bonus ATK
	# (attribute bonus + Overworld Bonus ATK).
	var sheet_values := {
		"hp": str(roundi(base_hp_value)),
		"atk": str(roundi(base_atk_value)),
		"def": str(roundi(ps.base_def)),
		"crit_rate": "%.1f%%" % (ps.base_crit_rate * 100.0),
		"crit_dmg": "%.1f%%" % (ps.crit_dmg * 100.0),
		"break": str(roundi(stat_break)),
	}
	for key in sheet_values:
		if _stat_sheet_values.has(key):
			(_stat_sheet_values[key] as Label).text = str(sheet_values[key])
	var sheet_bonus := {
		"hp": bonus_hp_value,
		"atk": bonus_atk_total,
		"def": bonus_def_value,
		"crit_rate": bonus_crit_rate_value,
	}
	for key in sheet_bonus:
		if _stat_sheet_bonus.has(key):
			var bonus_value := float(sheet_bonus[key])
			var bonus_label: Label = _stat_sheet_bonus[key]
			if key == "crit_rate":
				bonus_label.text = "+%.1f%%" % (bonus_value * 100.0)
			else:
				bonus_label.text = "+%d" % roundi(bonus_value)
			bonus_label.visible = bonus_value > 0.0001
	_refresh_stat_sheet_breakdowns({
		"hp": {
			"base": base_hp_value,
			"base_level_hp": base_level_hp,
			"base_memento_hp": memento_hp,
			"bonus": bonus_hp_value,
		},
		"atk": {
			"base": base_atk_value,
			"base_level_atk": base_level_atk,
			"base_memento_atk": memento_atk,
			"bonus": bonus_atk_total,
			# The bonus the hunter actually gets on the field: attribute + field.
			"overworld_bonus_atk": bonus_atk_total,
		},
		"def": {
			"base": ps.base_def,
			"bonus": bonus_def_value,
		},
		"crit_rate": {
			"base": ps.base_crit_rate,
			"bonus": bonus_crit_rate_value,
		},
		"crit_dmg": {
			"base": ps.crit_dmg,
		},
	})
	_paint_stat_rows()
	_refresh_memento_views()
	_refresh_talent_detail_costs()
	_refresh_hint()


## Effective HP / ATK bonus supplied by the currently equipped memento at its
## menu level / ascension. Item may be empty or unknown, yielding (0, 0).
func _equipped_memento_bonus() -> Vector2:
	var memento := find_memento(_equipped_memento)
	if memento == null:
		return Vector2.ZERO
	var ascensions := get_memento_ascension(memento.id)
	var memento_level := get_memento_level(memento.id)
	return Vector2(memento.effective_atk(ascensions, memento_level), memento.effective_hp(ascensions, memento_level))


func _refresh_hint() -> void:
	if _hint_label == null:
		return
	if _stat_sheet_open:
		_hint_label.visible = true
		_hint_label.text = "W / S  ·  SELECT STAT        →  ·  EXPAND        ←  ·  COLLAPSE        ESC  ·  CLOSE"
		if _stat_sheet_hint != null:
			_stat_sheet_hint.text = _hint_label.text
		return
	var close_key := GameSettings.binding_text_short("character_menu")
	if close_key == "UNBOUND" or close_key == "":
		close_key = "C"
	if _active_tab == 3:
		# The Talents page is a clean full-screen constellation: no left-column
		# text or footer chrome, only the arc and the click-to-open detail panel.
		_hint_label.visible = false
		_hint_label.text = ""
	elif _active_tab == 1:
		_hint_label.visible = true
		if _memento_mode == "art":
			_hint_label.text = "CLICK / ESC  ·  CLOSE FULL ART"
		elif _memento_mode == "switch":
			_hint_label.text = "W / S  ·  SELECT MEMENTO        ENTER  ·  EQUIP / SWITCH / UNEQUIP        ESC  ·  BACK"
		elif _memento_mode == "ascend":
			var hint_action := "AMPLIFY"
			if _memento_index >= 0 and _memento_index < _mementos.size():
				var hint_info: MementoData = _mementos[_memento_index]
				if hint_info.is_max_level(get_memento_level(hint_info.id), get_memento_ascension(hint_info.id)):
					hint_action = "ASCEND"
			_hint_label.text = "ENTER  ·  %s        ESC  ·  BACK" % hint_action
		elif _equipped_memento == "":
			_hint_label.text = "A / D  ·  SWITCH TAB        ENTER  ·  USE        ESC / %s  ·  CLOSE" % close_key
		else:
			_hint_label.text = "A / D  ·  SWITCH TAB        ENTER  ·  EQUIP        ESC / %s  ·  CLOSE" % close_key
	else:
		_hint_label.visible = true
		_hint_label.text = "A / D  ·  SWITCH TAB        W / S  ·  SELECT        ESC / %s  ·  CLOSE" % close_key


## Switches the active page. With `immediate` the camera and styles snap instead
## of easing (used when the menu first opens).
func select_tab(index: int, immediate: bool = false) -> void:
	if index < 0 or index >= TABS.size():
		return
	if index == _active_tab and not immediate:
		return
	var previous_tab := _active_tab
	_active_tab = index
	if index == 1 and previous_tab != 1:
		_memento_mode = "detail"
		_sync_memento_selection_to_equipped()
	_close_stat_sheet(true)
	if _level_chip_label != null:
		_level_chip_label.text = "Lv. %d" % _level
	_style_tabs()
	for i in range(_tab_roots.size()):
		_tab_roots[i].visible = i == index
	# Mementos and Talents are full-screen overlays: the stage and their own
	# layouts fill the screen. Character and Gear restore the left record column.
	var full_overlay := index == 1 or index == 3
	if _scroll != null:
		_scroll.visible = not full_overlay
	if _left_shade != null:
		_left_shade.visible = not full_overlay
	if _brand != null:
		_brand.visible = not full_overlay
	if _mementos_overlay != null:
		_mementos_overlay.visible = index == 1
		_mementos_overlay.modulate.a = 1.0
	if _talent_arc != null:
		_talent_arc.visible = index == 3
	if index == 1:
		_apply_memento_mode_visibility()
		_refresh_memento_views()
	if index == 3:
		_hovered_talent = -1
		if _talent_arc != null:
			_talent_arc.set_selected(-1)
	# Collapsing any open detail (and resetting the arc) on every tab switch also
	# keeps the right-hand panel from lingering over other pages.
	_close_talent_detail(true)
	_refresh_hint()
	var rig: Dictionary = TAB_RIGS[index]
	_cam_target = rig.duplicate()
	if is_instance_valid(_hunter):
		_hunter.set_showcase(str(rig["pose"]))
	if immediate:
		_cam_cur = _cam_target.duplicate()
		_model_yaw_cur = float(rig["model_yaw"])
		_idle_t = 0.0
		if is_instance_valid(_hunter):
			_hunter.rotation.y = _model_yaw_cur
		_apply_camera()
		if index < _tab_roots.size():
			_tab_roots[index].modulate.a = 1.0
		if _talent_arc != null:
			_talent_arc.modulate.a = 1.0
		if _flash != null:
			_flash.color.a = 0.0
		return
	# Content fade-in + a brief gold flash across the stage, ZZZ style.
	if _tab_tween and _tab_tween.is_valid():
		_tab_tween.kill()
	var root := _tab_roots[index]
	root.modulate.a = 0.0
	_tab_tween = create_tween()
	_tab_tween.tween_property(root, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _talent_arc != null and index == 3:
		_talent_arc.modulate.a = 0.0
		_tab_tween.parallel().tween_property(_talent_arc, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _flash != null and _flash_tween != null:
		if _flash_tween.is_valid():
			_flash_tween.kill()
		_flash.color = Color(0.95, 0.80, 0.62, 0.0)
		_flash_tween = create_tween()
		_flash_tween.tween_property(_flash, "color:a", 0.12, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_flash_tween.tween_property(_flash, "color:a", 0.0, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_play_ui("play_ui_confirm")


# ---------------------------------------------------------------------------
# Per-frame showcase animation (runs even while the scene tree is paused)
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _open:
		return
	_idle_t += delta
	if is_instance_valid(_hunter):
		_hunter.animate(delta, 0.0, true, 0.0, false)
	_update_camera(delta)
	_update_talent_detail_anim(delta)


func _update_camera(delta: float) -> void:
	if _cam_target.is_empty():
		return
	var k := 1.0 - exp(-5.2 * delta)
	var drift_yaw := sin(_idle_t * 0.33) * 0.045
	var drift_h := sin(_idle_t * 0.27 + 1.0) * 0.022
	for key in ["yaw", "height", "dist", "fov", "shift", "focus_y", "focus_z"]:
		var target := float(_cam_target.get(key, 0.0))
		if key == "yaw":
			target += drift_yaw
		elif key == "height":
			target += drift_h
		_cam_cur[key] = lerpf(float(_cam_cur.get(key, target)), target, k)
	_model_yaw_cur = lerp_angle(_model_yaw_cur, float(_cam_target.get("model_yaw", 0.0)), k)
	if is_instance_valid(_hunter):
		_hunter.rotation.y = _model_yaw_cur
	_apply_camera()


func _apply_camera() -> void:
	if not is_instance_valid(_stage_cam) or _cam_cur.is_empty():
		return
	var yaw := float(_cam_cur["yaw"])
	var height := float(_cam_cur["height"])
	var dist := float(_cam_cur["dist"])
	var focus := Vector3(0.0, float(_cam_cur["focus_y"]), float(_cam_cur.get("focus_z", 0.0)))
	var pos := Vector3(sin(yaw) * dist, height, cos(yaw) * dist)
	var fwd := (focus - pos).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	# On the Talents page the hunter is dead-centre; opening the detail panel
	# eases him left together with the constellation to make room on the right.
	var shift_val := float(_cam_cur["shift"])
	if _active_tab == 3:
		var de := _detail_t * _detail_t * (3.0 - 2.0 * _detail_t)
		shift_val -= de * 0.92
	# Aim left of the hunter so he stands on the right-hand side of the frame.
	var look := focus - right * shift_val
	_stage_cam.look_at_from_position(pos, look, Vector3.UP)
	_stage_cam.fov = float(_cam_cur["fov"])


# ---------------------------------------------------------------------------
# Building: 3D stage
# ---------------------------------------------------------------------------

func _stage_mat(albedo: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.5
	return m


func _build_stage() -> void:
	_viewport_container = SubViewportContainer.new()
	_viewport_container.name = "StageViewport"
	_viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewport_container.stretch = true
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_viewport_container)

	_viewport = SubViewport.new()
	_viewport.name = "StageWorld"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.audio_listener_enable_3d = false
	_viewport_container.add_child(_viewport)

	# --- Dusk sky + dim ambient ------------------------------------------------
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.016, 0.011, 0.042)
	sky_mat.sky_horizon_color = Color(0.22, 0.045, 0.058)
	sky_mat.sky_curve = 0.11
	sky_mat.ground_bottom_color = Color(0.008, 0.006, 0.012)
	sky_mat.ground_horizon_color = Color(0.11, 0.028, 0.042)
	sky_mat.ground_curve = 0.07
	sky_mat.sun_angle_max = 0.0
	sky_mat.sun_curve = 0.01
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.38, 0.58)
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.name = "StageEnvironment"
	world_env.environment = env
	_viewport.add_child(world_env)

	# --- Pedestal + floor ------------------------------------------------------
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "StageFloor"
	var floor_cyl := CylinderMesh.new()
	floor_cyl.top_radius = 8.0
	floor_cyl.bottom_radius = 8.0
	floor_cyl.height = 0.08
	floor_cyl.radial_segments = 48
	floor_cyl.rings = 1
	floor_mesh.mesh = floor_cyl
	floor_mesh.position = Vector3(0.0, -0.44, 0.0)
	var floor_mat := _stage_mat(Color(0.040, 0.032, 0.052), 0.62, 0.15)
	floor_mesh.material_override = floor_mat
	_viewport.add_child(floor_mesh)

	var pedestal := MeshInstance3D.new()
	pedestal.name = "Pedestal"
	var ped_cyl := CylinderMesh.new()
	ped_cyl.top_radius = 1.55
	ped_cyl.bottom_radius = 1.90
	ped_cyl.height = 0.40
	ped_cyl.radial_segments = 56
	ped_cyl.rings = 4
	pedestal.mesh = ped_cyl
	pedestal.position = Vector3(0.0, -0.20, 0.0)
	var ped_mat := _stage_mat(Color(0.072, 0.062, 0.092), 0.46, 0.28)
	pedestal.material_override = ped_mat
	_viewport.add_child(pedestal)

	var ring := MeshInstance3D.new()
	ring.name = "PedestalRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.50
	torus.outer_radius = 1.60
	torus.rings = 72
	torus.ring_segments = 10
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.012, 0.0)
	var ring_mat := _stage_mat(Color(0.88, 0.64, 0.36), 0.30, 0.55)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.96, 0.54, 0.26)
	ring_mat.emission_energy_multiplier = 1.15
	ring.material_override = ring_mat
	_viewport.add_child(ring)

	var inner_ring := MeshInstance3D.new()
	inner_ring.name = "PedestalInnerRing"
	var torus2 := TorusMesh.new()
	torus2.inner_radius = 0.90
	torus2.outer_radius = 0.945
	torus2.rings = 56
	torus2.ring_segments = 8
	inner_ring.mesh = torus2
	inner_ring.position = Vector3(0.0, 0.006, 0.0)
	var ring2_mat := _stage_mat(Color(0.55, 0.12, 0.16), 0.35, 0.3)
	ring2_mat.emission_enabled = true
	ring2_mat.emission = Color(0.78, 0.14, 0.18)
	ring2_mat.emission_energy_multiplier = 0.75
	inner_ring.material_override = ring2_mat
	_viewport.add_child(inner_ring)

	# --- Ruined apse pillars in the background ---------------------------------
	var stone := _stage_mat(Color(0.070, 0.058, 0.086), 0.72, 0.10)
	var pillar_plan := [
		Vector3(-4.1, 1.7, -4.4), Vector3(-2.3, 1.7, -5.4), Vector3(2.1, 1.7, -5.3), Vector3(4.0, 1.7, -4.2),
	]
	for i in range(pillar_plan.size()):
		var p := MeshInstance3D.new()
		p.name = "Pillar%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(0.78, 4.6 if i % 2 == 0 else 3.7, 0.78)
		p.mesh = box
		p.position = pillar_plan[i]
		p.material_override = stone
		_viewport.add_child(p)
		var cap := MeshInstance3D.new()
		var cap_box := BoxMesh.new()
		cap_box.size = Vector3(1.02, 0.24, 1.02)
		cap.mesh = cap_box
		cap.position = pillar_plan[i] + Vector3(0.0, (2.3 if i % 2 == 0 else 1.85) + 0.02, 0.0)
		cap.material_override = stone
		_viewport.add_child(cap)

	# Broken architrave linking the two central pillars.
	var lintel := MeshInstance3D.new()
	lintel.name = "Lintel"
	var lintel_box := BoxMesh.new()
	lintel_box.size = Vector3(5.3, 0.44, 0.82)
	lintel.mesh = lintel_box
	lintel.position = Vector3(-0.1, 4.05, -5.35)
	lintel.rotation.z = -0.035
	lintel.material_override = stone
	_viewport.add_child(lintel)

	# --- Blood moon -------------------------------------------------------------
	var moon := MeshInstance3D.new()
	moon.name = "BloodMoon"
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 1.55
	moon_mesh.height = 3.1
	moon_mesh.radial_segments = 40
	moon_mesh.rings = 20
	moon.mesh = moon_mesh
	moon.position = Vector3(-2.6, 4.3, -13.0)
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color(1.0, 0.52, 0.30)
	moon_mat.emission_enabled = true
	moon_mat.emission = Color(1.0, 0.42, 0.22)
	moon_mat.emission_energy_multiplier = 1.25
	moon.material_override = moon_mat
	_viewport.add_child(moon)

	# --- Stage lighting ---------------------------------------------------------
	var key := SpotLight3D.new()
	key.name = "KeyLight"
	key.position = Vector3(2.7, 3.2, 3.9)
	key.light_color = Color(1.0, 0.90, 0.78)
	key.light_energy = 7.2
	key.spot_range = 16.0
	key.spot_angle = 30.0
	key.spot_angle_attenuation = 1.4
	key.spot_attenuation = 0.75
	key.shadow_enabled = true
	key.light_specular = 0.6
	_viewport.add_child(key)
	key.look_at_from_position(key.position, Vector3(0.0, 1.05, 0.0), Vector3.UP)

	var fill := SpotLight3D.new()
	fill.name = "CoolFill"
	fill.position = Vector3(-2.9, 2.5, 3.2)
	fill.light_color = Color(0.58, 0.64, 1.0)
	fill.light_energy = 3.0
	fill.spot_range = 14.0
	fill.spot_angle = 38.0
	fill.spot_attenuation = 0.8
	fill.shadow_enabled = false
	_viewport.add_child(fill)
	fill.look_at_from_position(fill.position, Vector3(0.0, 1.05, 0.0), Vector3.UP)

	var rim := OmniLight3D.new()
	rim.name = "CrimsonRim"
	rim.position = Vector3(0.9, 2.4, -2.5)
	rim.light_color = Color(0.98, 0.24, 0.20)
	rim.light_energy = 4.6
	rim.omni_range = 8.0
	rim.omni_attenuation = 1.25
	rim.shadow_enabled = false
	_viewport.add_child(rim)

	var rim_cool := OmniLight3D.new()
	rim_cool.name = "MoonRim"
	rim_cool.position = Vector3(-2.4, 1.5, -1.2)
	rim_cool.light_color = Color(0.48, 0.54, 1.0)
	rim_cool.light_energy = 2.6
	rim_cool.omni_range = 7.0
	rim_cool.omni_attenuation = 1.1
	_viewport.add_child(rim_cool)

	var bounce := OmniLight3D.new()
	bounce.name = "WarmBounce"
	bounce.position = Vector3(0.0, 0.25, 1.8)
	bounce.light_color = Color(1.0, 0.60, 0.42)
	bounce.light_energy = 1.1
	bounce.omni_range = 4.5
	bounce.omni_attenuation = 1.2
	_viewport.add_child(bounce)

	# --- The hunter on show -----------------------------------------------------
	_hunter = HunterModel.new()
	_hunter.name = "ShowcaseHunter"
	_viewport.add_child(_hunter)
	_hunter.position = Vector3(0.0, 0.0, 0.0)
	_hunter.rotation.y = 0.0

	_stage_cam = Camera3D.new()
	_stage_cam.name = "StageCamera"
	_stage_cam.near = 0.05
	_stage_cam.far = 80.0
	_stage_cam.fov = 31.0
	_viewport.add_child(_stage_cam)
	_stage_cam.current = true

	# --- PSX presentation pass over the stage only ----------------------------
	# The same shader and tuning constants as the world's PS2Post, drawn on a
	# CanvasLayer inside the stage's SubViewport so the hunter, pedestal and
	# blood moon pick up the low-resolution pixel grid, posterization and
	# ordered dithering while the menu's own UI stays crisp above it.
	var post_layer := CanvasLayer.new()
	post_layer.name = "StagePostLayer"
	post_layer.layer = 5
	_viewport.add_child(post_layer)
	_filter_rect = ColorRect.new()
	_filter_rect.name = "StagePost"
	_filter_rect.color = Color.WHITE
	_filter_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filter_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter_material = ShaderMaterial.new()
	_filter_material.shader = load("res://shaders/ps2.gdshader")
	_filter_material.set_shader_parameter("virtual_height", PS2Post.VIRTUAL_HEIGHT)
	_filter_material.set_shader_parameter("color_levels", PS2Post.COLOR_LEVELS)
	_filter_material.set_shader_parameter("dither_strength", PS2Post.DITHER_STRENGTH)
	_filter_material.set_shader_parameter("contrast", PS2Post.CONTRAST)
	_filter_material.set_shader_parameter("saturation", PS2Post.SATURATION)
	_filter_rect.material = _filter_material
	_filter_rect.visible = GameSettings.psx_filter
	post_layer.add_child(_filter_rect)


# ---------------------------------------------------------------------------
# Building: UI
# ---------------------------------------------------------------------------

func _flat(bg: Color, border: Color, width: int = 1, radius: int = 2, pad_h: int = 14, pad_v: int = 8, left_bar: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if left_bar > 0:
		sb.border_width_left = left_bar
		sb.border_color = border
	return sb


func _label(text: String, font: Font, size_px: int, color: Color, outline: int = 4, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.015, 0.008, 0.02, 0.88))
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(fill_color: Color, height: float = 8.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.035, 0.024, 0.042, 0.88)
	bg.border_color = Color(0.62, 0.46, 0.34, 0.45)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.border_color = Color(1.0, 0.72, 0.56, 0.35)
	fill.border_width_top = 1
	fill.set_corner_radius_all(1)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _gradient_tex(colors: Array, offsets: Array, horizontal: bool) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 256 if horizontal else 4
	tex.height = 4 if horizontal else 256
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(1, 0) if horizontal else Vector2(0, 1)
	return tex


func _shade(colors: Array, offsets: Array, horizontal: bool, rect_anchors: Array) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = _gradient_tex(colors, offsets, horizontal)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.anchor_left = float(rect_anchors[0])
	tr.anchor_top = float(rect_anchors[1])
	tr.anchor_right = float(rect_anchors[2])
	tr.anchor_bottom = float(rect_anchors[3])
	tr.offset_left = float(rect_anchors[4])
	tr.offset_top = float(rect_anchors[5])
	tr.offset_right = float(rect_anchors[6])
	tr.offset_bottom = float(rect_anchors[7])
	_root.add_child(tr)
	return tr


func _section(title: String, right_text: String = "") -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_l := _label(title, f_caps_med, 13, C_GOLD, 4)
	h.add_child(title_l)
	var rule := ColorRect.new()
	rule.color = Color(0.80, 0.58, 0.38, 0.30)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(rule)
	if right_text != "":
		var right_l := _label(right_text, f_caps_small, 10, C_MUTED, 3)
		h.add_child(right_l)
	return h


func _build() -> void:
	_root = Control.new()
	_root.name = "CharacterRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_build_stage()

	# Left readability shade, top bar shade, bottom hint shade.
	_left_shade = _shade([Color(0.012, 0.007, 0.018, 0.97), Color(0.014, 0.008, 0.020, 0.90), Color(0.014, 0.008, 0.020, 0.0)],
		[0.0, 0.56, 1.0], true, [0.0, 0.0, 0.74, 1.0, 0.0, 0.0, 0.0, 0.0])
	_shade([Color(0.012, 0.007, 0.018, 0.88), Color(0.012, 0.007, 0.018, 0.42), Color(0.012, 0.007, 0.018, 0.0)],
		[0.0, 0.55, 1.0], false, [0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 160.0])
	_shade([Color(0.012, 0.007, 0.018, 0.0), Color(0.012, 0.007, 0.018, 0.72)],
		[0.0, 1.0], false, [0.0, 1.0, 1.0, 1.0, 0.0, -96.0, 0.0, 0.0])

	# Brief gold flash over the stage when a tab is chosen.
	_flash = ColorRect.new()
	_flash.name = "TabFlash"
	_flash.color = Color(0.95, 0.80, 0.62, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_flash)

	# --- Header: brand, tab bar, soul chips -----------------------------------
	var brand := VBoxContainer.new()
	brand.name = "Brand"
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.add_theme_constant_override("separation", -2)
	brand.position = Vector2(56, 18)
	_root.add_child(brand)
	_brand = brand
	var brand_title := _label("CRIMSON VESPER", f_title, 26, C_IVORY, 5)
	brand_title.add_theme_color_override("font_shadow_color", Color(0.50, 0.04, 0.07, 0.6))
	brand_title.add_theme_constant_override("shadow_offset_x", 2)
	brand_title.add_theme_constant_override("shadow_offset_y", 3)
	brand.add_child(brand_title)
	brand.add_child(_label("THE HUNTER'S RECORD", f_caps_wide, 10, C_GOLD, 3))

	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "TabBar"
	_tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_tab_bar.add_theme_constant_override("separation", 6)
	_tab_bar.anchor_left = 0.5
	_tab_bar.anchor_right = 0.5
	_tab_bar.offset_left = -356.0
	_tab_bar.offset_right = 356.0
	_tab_bar.offset_top = 12.0
	_tab_bar.offset_bottom = 74.0
	_root.add_child(_tab_bar)
	for i in range(TABS.size()):
		var slot := VBoxContainer.new()
		slot.name = "TabSlot_%s" % str(TABS[i]["id"])
		slot.custom_minimum_size = Vector2(172, 58)
		slot.add_theme_constant_override("separation", 0)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var btn := Button.new()
		btn.name = "Tab_%s" % str(TABS[i]["id"])
		btn.text = str(TABS[i]["label"])
		btn.custom_minimum_size = Vector2(172, 46)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", f_caps_med)
		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_color_override("font_color", Color(0.74, 0.68, 0.64, 0.86))
		btn.add_theme_color_override("font_hover_color", Color(0.98, 0.90, 0.76))
		btn.add_theme_color_override("font_pressed_color", C_GOLD)
		btn.add_theme_stylebox_override("normal", _flat(Color(0.06, 0.04, 0.055, 0.0), Color(0, 0, 0, 0), 0, 2, 8, 4))
		btn.add_theme_stylebox_override("hover", _flat(Color(0.14, 0.07, 0.07, 0.72), Color(0.80, 0.58, 0.38, 0.35), 1, 2, 8, 4))
		btn.add_theme_stylebox_override("pressed", _flat(Color(0.18, 0.07, 0.07, 0.85), Color(0.92, 0.68, 0.42, 0.85), 1, 2, 8, 4))
		btn.pressed.connect(_on_tab_pressed.bind(i))
		btn.mouse_entered.connect(_on_tab_hover.bind(i))
		slot.add_child(btn)
		var line := ColorRect.new()
		line.name = "TabLine"
		line.custom_minimum_size = Vector2(100, 2)
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		line.color = Color(0, 0, 0, 0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(line)
		_tab_bar.add_child(slot)
		_tab_buttons.append(btn)
		_tab_underlines.append(line)

	var header_rule := ColorRect.new()
	header_rule.name = "HeaderRule"
	header_rule.color = Color(0.80, 0.58, 0.38, 0.16)
	header_rule.anchor_left = 0.0
	header_rule.anchor_right = 1.0
	header_rule.anchor_top = 0.0
	header_rule.offset_left = 0.0
	header_rule.offset_right = 0.0
	header_rule.offset_top = 78.0
	header_rule.offset_bottom = 79.0
	header_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(header_rule)

	var chips := HBoxContainer.new()
	chips.name = "SoulChips"
	chips.alignment = BoxContainer.ALIGNMENT_END
	chips.add_theme_constant_override("separation", 10)
	chips.anchor_left = 1.0
	chips.anchor_right = 1.0
	chips.offset_left = -420.0
	chips.offset_right = -56.0
	chips.offset_top = 26.0
	chips.offset_bottom = 58.0
	_root.add_child(chips)
	var level_chip := PanelContainer.new()
	level_chip.add_theme_stylebox_override("panel", _flat(Color(0.055, 0.036, 0.045, 0.86), Color(0.86, 0.70, 0.48, 0.45), 1, 2, 14, 5))
	chips.add_child(level_chip)
	_level_chip_label = _label("Lv. 1", f_caps_med, 11, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
	level_chip.add_child(_level_chip_label)
	var blood_chip := PanelContainer.new()
	blood_chip.add_theme_stylebox_override("panel", _flat(Color(0.070, 0.032, 0.038, 0.86), Color(0.86, 0.40, 0.38, 0.45), 1, 2, 14, 5))
	chips.add_child(blood_chip)
	_blood_chip_label = _label("BLOOD  0", f_caps_med, 11, C_ROSE, 3, HORIZONTAL_ALIGNMENT_CENTER)
	blood_chip.add_child(_blood_chip_label)

	# --- Left column: scrollable record pages ---------------------------------
	_scroll = ScrollContainer.new()
	_scroll.name = "MenuScroll"
	_scroll.anchor_left = 0.0
	_scroll.anchor_top = 0.0
	_scroll.anchor_right = 0.0
	_scroll.anchor_bottom = 1.0
	_scroll.offset_left = 56.0
	_scroll.offset_top = 104.0
	_scroll.offset_right = 602.0
	_scroll.offset_bottom = -44.0
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_root.add_child(_scroll)
	var scroll_bar := _scroll.get_v_scroll_bar()
	scroll_bar.custom_minimum_size = Vector2(5, 0)
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.10, 0.07, 0.09, 0.55)
	sb_bg.set_corner_radius_all(2)
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.80, 0.58, 0.38, 0.65)
	sb_grab.set_corner_radius_all(2)
	scroll_bar.add_theme_stylebox_override("scroll", sb_bg)
	scroll_bar.add_theme_stylebox_override("grabber", sb_grab)
	scroll_bar.add_theme_stylebox_override("grabber_highlight", sb_grab)
	scroll_bar.add_theme_stylebox_override("grabber_pressed", sb_grab)

	_content_holder = VBoxContainer.new()
	_content_holder.name = "Pages"
	_content_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_holder.add_theme_constant_override("separation", 0)
	_content_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_content_holder)

	_add_page(_build_character_page())
	_add_page(_build_mementos_page())
	_add_page(_build_gear_page())
	_add_page(_build_talents_page())

	# --- Mementos overlay: illustrated card gallery + right-side details -----
	# A full-screen overlay above the stage (not inside the left record column),
	# shown only while the Mementos tab is active.
	_build_mementos_overlay()

	# --- Talents overlay: curved medallion constellation + expandable detail --
	# These live above the full-screen stage, not inside the left record column,
	# and show only while the Talents tab is active.
	_build_talent_arc()
	_build_talent_detail()

	# --- Footer hint ------------------------------------------------------------
	_hint_label = _label("A / D  ·  SWITCH TAB        W / S  ·  SELECT        ESC / C  ·  CLOSE",
		f_caps_small, 11, Color(0.72, 0.64, 0.60, 0.9), 3)
	_hint_label.name = "QuickHint"
	_hint_label.anchor_left = 0.0
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_left = 56.0
	_hint_label.offset_right = 820.0
	_hint_label.offset_top = -34.0
	_hint_label.offset_bottom = -14.0
	_root.add_child(_hint_label)

	# --- Stat sheet overlay (opened by clicking the Character page stat strip)
	_build_stat_sheet()

	_style_tabs()
	refresh(_level, _blood, _stats, _cost, _hp, _max_hp, _atk)


func _add_page(page: VBoxContainer) -> void:
	var idx := _tab_roots.size()
	page.name = "Page_%s" % str(TAB_IDS[idx])
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.visible = false
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_holder.add_child(page)
	_tab_roots.append(page)


func _panel_box(pad_h: int = 16, pad_v: int = 12, bar: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(Color(0.040, 0.028, 0.038, 0.80), Color(0.62, 0.44, 0.32, 0.45), 1, 2, pad_h, pad_v, bar))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# ---- CHARACTER page ---------------------------------------------------------

func _build_character_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 9)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Soul level + banked blood card.
	var card := _panel_box(18, 12, 3)
	var card_sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	if card_sb != null:
		card_sb.border_color = Color(0.72, 0.34, 0.30, 0.80)
	page.add_child(card)
	var card_h := HBoxContainer.new()
	card_h.add_theme_constant_override("separation", 18)
	card_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(card_h)
	var lvl_v := VBoxContainer.new()
	lvl_v.add_theme_constant_override("separation", -6)
	lvl_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_h.add_child(lvl_v)
	lvl_v.add_child(_label("Lv.", f_caps_med, 11, C_GOLD, 3))
	_level_big_label = _label("1", f_title, 58, C_IVORY, 6)
	_level_big_label.name = "LevelValue"
	_level_big_label.add_theme_color_override("font_shadow_color", Color(0.45, 0.05, 0.08, 0.55))
	_level_big_label.add_theme_constant_override("shadow_offset_y", 3)
	lvl_v.add_child(_level_big_label)
	var card_spacer := Control.new()
	card_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_h.add_child(card_spacer)
	var blood_v := VBoxContainer.new()
	blood_v.alignment = BoxContainer.ALIGNMENT_CENTER
	blood_v.add_theme_constant_override("separation", 0)
	blood_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_h.add_child(blood_v)
	blood_v.add_child(_label("BANKED BLOOD", f_caps_med, 11, C_MUTED, 3, HORIZONTAL_ALIGNMENT_RIGHT))
	_blood_big_label = _label("0", f_title, 36, C_ROSE, 5, HORIZONTAL_ALIGNMENT_RIGHT)
	_blood_big_label.name = "BloodValue"
	blood_v.add_child(_blood_big_label)
	_cost_line = _label("Next offering  ·  45 blood", f_body_i, 16, Color(0.84, 0.76, 0.70, 0.92), 3, HORIZONTAL_ALIGNMENT_RIGHT)
	blood_v.add_child(_cost_line)
	_offering_bar = _bar(Color(0.70, 0.16, 0.19, 0.95), 7.0)
	_offering_bar.name = "OfferingBar"
	_offering_bar.custom_minimum_size = Vector2(190, 7)
	_offering_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	blood_v.add_child(_offering_bar)

	# Core stat strip (HP / ATK / DEF / CRIT RATE / CRIT DMG). Clicking it or
	# its trailing "..." button opens the full stat sheet overlay.
	_stat_strip = PanelContainer.new()
	_stat_strip.name = "StatStrip"
	_stat_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	_stat_strip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_stat_strip.tooltip_text = "View full stats"
	_stat_strip.gui_input.connect(_on_stat_strip_gui_input)
	_stat_strip.mouse_entered.connect(_on_stat_strip_hover.bind(true))
	_stat_strip.mouse_exited.connect(_on_stat_strip_hover.bind(false))
	page.add_child(_stat_strip)
	var strip_h := HBoxContainer.new()
	strip_h.name = "StatStripRow"
	strip_h.add_theme_constant_override("separation", 4)
	strip_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_strip.add_child(strip_h)
	for info in STAT_SUMMARY:
		var sid := str(info["id"])
		var cell := VBoxContainer.new()
		cell.name = "StatCell_%s" % sid
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", -1)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip_h.add_child(cell)
		var icon := StatIcon.new(str(info["icon"]), C_GOLD)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(icon)
		var val := _label("0", f_caps_med, 15, C_IVORY, 3, HORIZONTAL_ALIGNMENT_CENTER)
		val.name = "StatStripValue_%s" % sid
		cell.add_child(val)
		_stat_strip_labels[sid] = val
		var cap := _label(str(info["label"]), f_caps_small, 9, C_MUTED, 2, HORIZONTAL_ALIGNMENT_CENTER)
		cell.add_child(cap)
	_stat_strip_open_btn = Button.new()
	_stat_strip_open_btn.name = "StatStripMoreButton"
	_stat_strip_open_btn.text = "..."
	_stat_strip_open_btn.focus_mode = Control.FOCUS_NONE
	_stat_strip_open_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_stat_strip_open_btn.custom_minimum_size = Vector2(34, 48)
	_stat_strip_open_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stat_strip_open_btn.add_theme_font_override("font", f_caps_med)
	_stat_strip_open_btn.add_theme_font_size_override("font_size", 16)
	_stat_strip_open_btn.add_theme_color_override("font_color", C_GOLD)
	_stat_strip_open_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.76))
	_stat_strip_open_btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.92, 0.76))
	_stat_strip_open_btn.add_theme_stylebox_override("normal", _flat(Color(0.07, 0.05, 0.06, 0.0), Color(0, 0, 0, 0), 0, 3, 4, 2))
	_stat_strip_open_btn.add_theme_stylebox_override("hover", _flat(Color(0.16, 0.08, 0.08, 0.85), Color(0.86, 0.70, 0.48, 0.55), 1, 3, 4, 2))
	_stat_strip_open_btn.add_theme_stylebox_override("pressed", _flat(Color(0.22, 0.09, 0.09, 0.95), Color(0.95, 0.76, 0.50, 0.90), 1, 3, 4, 2))
	_stat_strip_open_btn.pressed.connect(_open_stat_sheet)
	strip_h.add_child(_stat_strip_open_btn)
	_paint_stat_strip()

	# Attributes.
	page.add_child(_section("ATTRIBUTES"))
	for i in range(STATS.size()):
		var row := PanelContainer.new()
		row.name = "StatRow_%s" % str(STATS[i]["id"])
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		var nm := _label(str(STATS[i]["name"]), f_caps_med, 15, C_IVORY, 3)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		var val := _label("10", f_title, 21, C_IVORY, 4, HORIZONTAL_ALIGNMENT_RIGHT)
		val.custom_minimum_size = Vector2(44, 0)
		h.add_child(val)
		row.gui_input.connect(_on_stat_gui_input.bind(i))
		row.mouse_entered.connect(_on_stat_hover.bind(i))
		page.add_child(row)
		_stat_rows.append({"panel": row, "value": val})

	var desc_panel := _panel_box(16, 9)
	page.add_child(desc_panel)
	_stat_desc_label = _label("", f_body_i, 17, Color(0.86, 0.80, 0.76, 0.94), 3, HORIZONTAL_ALIGNMENT_CENTER)
	_stat_desc_label.name = "StatDescription"
	_stat_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stat_desc_label.custom_minimum_size = Vector2(0, 34)
	desc_panel.add_child(_stat_desc_label)

	return page


func _paint_stat_rows() -> void:
	for i in range(_stat_rows.size()):
		var row: PanelContainer = _stat_rows[i]["panel"]
		var selected := i == _selected_stat
		var bg := Color(0.045, 0.032, 0.042, 0.72)
		var border := Color(0.42, 0.34, 0.30, 0.45)
		if selected:
			bg = Color(0.14, 0.050, 0.058, 0.95)
			border = Color(0.95, 0.66, 0.42, 0.92)
		var sb := _flat(bg, border, 1, 2, 14, 4, 3 if selected else 0)
		row.add_theme_stylebox_override("panel", sb)
		var name_label := row.get_child(0).get_child(0) as Label
		if name_label != null:
			name_label.add_theme_color_override("font_color", C_GOLD if selected else C_IVORY)
	if _stat_desc_label != null and _selected_stat >= 0 and _selected_stat < STATS.size():
		var info: Dictionary = STATS[_selected_stat]
		_stat_desc_label.text = str(info["desc"])


func _select_stat(index: int, silent: bool = false) -> void:
	if STATS.is_empty():
		return
	var count := STATS.size()
	var next := ((index % count) + count) % count
	if next == _selected_stat:
		return
	_selected_stat = next
	_paint_stat_rows()
	if not silent:
		_play_ui("play_ui_hover")


func _on_stat_gui_input(event: InputEvent, i: int) -> void:
	if not _open or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		_selected_stat = i
		_paint_stat_rows()


func _on_stat_hover(i: int) -> void:
	if _open and i != _selected_stat:
		_selected_stat = i
		_paint_stat_rows()


func _paint_stat_strip() -> void:
	if _stat_strip == null:
		return
	var bg := Color(0.045, 0.032, 0.042, 0.82)
	var border := Color(0.62, 0.44, 0.32, 0.45)
	if _stat_strip_hovered or _stat_sheet_open:
		bg = Color(0.10, 0.050, 0.056, 0.94)
		border = Color(0.95, 0.68, 0.42, 0.88)
	_stat_strip.add_theme_stylebox_override("panel", _flat(bg, border, 1, 2, 14, 9))


func _on_stat_strip_hover(inside: bool) -> void:
	if _stat_strip_hovered == inside:
		return
	_stat_strip_hovered = inside
	_paint_stat_strip()
	if inside and _open and not _stat_sheet_open:
		_play_ui("play_ui_hover")


func _on_stat_strip_gui_input(event: InputEvent) -> void:
	if not _open or _stat_sheet_open or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		if _stat_strip != null:
			_stat_strip.accept_event()
		_open_stat_sheet()


func _open_stat_sheet() -> void:
	if not _open or _stat_sheet == null or _stat_sheet_open:
		return
	_stat_sheet_open = true
	_stat_sheet_selected = 0
	_collapse_all_stat_sheet_rows()
	_set_break_tip_visible(false)
	_stat_sheet.visible = true
	_paint_stat_sheet_selection()
	_paint_stat_strip()
	_refresh_hint()
	_play_ui("play_ui_confirm")


func _close_stat_sheet(silent: bool = false) -> void:
	if _stat_sheet == null:
		_stat_sheet_open = false
		return
	var was_open := _stat_sheet_open
	_stat_sheet_open = false
	_stat_sheet.visible = false
	_set_break_tip_visible(false)
	_paint_stat_sheet_selection()
	_paint_stat_strip()
	if was_open:
		_refresh_hint()
		if not silent:
			_play_ui("play_ui_hover")


## Highlights the stat row selected with W / S or the arrow keys; Right / Left
## expands or collapses its breakdown (mouse users can click the chevron too).
func _paint_stat_sheet_selection() -> void:
	for i in range(_stat_sheet_base_rows.size()):
		var row: Dictionary = _stat_sheet_base_rows[i]
		if not row.has("panel"):
			continue
		var panel := row["panel"] as PanelContainer
		if panel == null:
			continue
		var selected := _stat_sheet_open and i == _stat_sheet_selected
		var bg := Color(0.060, 0.044, 0.058, 0.86)
		var border := Color(0.45, 0.35, 0.30, 0.35)
		if selected:
			bg = Color(0.11, 0.062, 0.070, 0.94)
			border = Color(0.95, 0.72, 0.46, 0.82)
		panel.add_theme_stylebox_override("panel", _flat(bg, border, 1, 2, 14, 9))


func _select_stat_sheet_row(index: int, silent: bool = false) -> void:
	if _stat_sheet_base_rows.is_empty():
		return
	var count := _stat_sheet_base_rows.size()
	var next := ((index % count) + count) % count
	if next == _stat_sheet_selected:
		return
	_stat_sheet_selected = next
	_paint_stat_sheet_selection()
	_ensure_stat_sheet_row_visible(str(_stat_sheet_base_rows[next].get("id", "")))
	if not silent:
		_play_ui("play_ui_hover")


func _stat_sheet_selected_key() -> String:
	if _stat_sheet_selected < 0 or _stat_sheet_selected >= _stat_sheet_base_rows.size():
		return ""
	return str(_stat_sheet_base_rows[_stat_sheet_selected]["id"])


## Clicking anywhere on a Base Stats row selects it and toggles its
## breakdown, just like the trailing chevron button.
func _on_stat_sheet_row_gui_input(event: InputEvent, key: String) -> void:
	if not _stat_sheet_open or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	for i in range(_stat_sheet_base_rows.size()):
		if str(_stat_sheet_base_rows[i]["id"]) == key:
			_select_stat_sheet_row(i)
			break
	_toggle_stat_sheet_row(key)


func _on_stat_sheet_close_pressed() -> void:
	_close_stat_sheet(false)


func _on_stat_sheet_scrim_input(event: InputEvent) -> void:
	if not _stat_sheet_open or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		if _stat_sheet != null:
			_stat_sheet.accept_event()
		_close_stat_sheet(false)


func _set_break_tip_visible(on: bool) -> void:
	if _stat_sheet_tip == null:
		return
	_stat_sheet_tip.visible = on and _stat_sheet_open


func _on_break_info_pressed() -> void:
	if _stat_sheet_open and _stat_sheet_tip != null:
		_set_break_tip_visible(not _stat_sheet_tip.visible)
		_play_ui("play_ui_hover")


## Builds the stat sheet overlay: a full-screen frosted-glass menu (blurred
## translucent backdrop) showing Base Stats (HP / ATK / DEF / CRIT Rate / CRIT
## DMG) and Advanced Stats (Break Efficiency only, with a circled info button
## that toggles the break-meter explanation on click). The stats body scrolls
## vertically whenever the rows/breakdowns exceed the panel height.
func _build_stat_sheet() -> void:
	_stat_sheet = Control.new()
	_stat_sheet.name = "StatSheet"
	_stat_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stat_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_stat_sheet.visible = false
	_stat_sheet.gui_input.connect(_on_stat_sheet_scrim_input)
	_root.add_child(_stat_sheet)

	# Full-screen frosted-glass backdrop: subtly blurs the stage and menu UI
	# behind the stat sheet rather than covering them with a flat dark scrim.
	_stat_sheet_backdrop = ColorRect.new()
	_stat_sheet_backdrop.name = "StatSheetBackdrop"
	_stat_sheet_backdrop.color = Color.WHITE
	_stat_sheet_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stat_sheet_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blur_mat := ShaderMaterial.new()
	blur_mat.shader = load("res://shaders/ui_blur.gdshader")
	blur_mat.set_shader_parameter("blur_radius", 5.0)
	blur_mat.set_shader_parameter("tint_strength", 0.44)
	blur_mat.set_shader_parameter("tint", Color(0.024, 0.016, 0.036, 1.0))
	blur_mat.set_shader_parameter("brightness", 0.70)
	_stat_sheet_backdrop.material = blur_mat
	_stat_sheet.add_child(_stat_sheet_backdrop)

	# Full-menu glass panel filling the screen with slim margins so a rim of
	# the blurred menu stays visible around it (and clicking it closes).
	_stat_sheet_panel = PanelContainer.new()
	_stat_sheet_panel.name = "StatSheetPanel"
	_stat_sheet_panel.anchor_left = 0.0
	_stat_sheet_panel.anchor_top = 0.0
	_stat_sheet_panel.anchor_right = 1.0
	_stat_sheet_panel.anchor_bottom = 1.0
	_stat_sheet_panel.offset_left = 56.0
	_stat_sheet_panel.offset_top = 20.0
	_stat_sheet_panel.offset_right = -56.0
	_stat_sheet_panel.offset_bottom = -20.0
	_stat_sheet_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sheet_sb := _flat(Color(0.034, 0.024, 0.040, 0.62), Color(0.80, 0.58, 0.38, 0.62), 1, 6, 34, 22, 4)
	sheet_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sheet_sb.shadow_size = 22
	_stat_sheet_panel.add_theme_stylebox_override("panel", sheet_sb)
	_stat_sheet.add_child(_stat_sheet_panel)

	var v := VBoxContainer.new()
	v.name = "StatSheetBody"
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_sheet_panel.add_child(v)

	# Header: title + close button.
	var head := HBoxContainer.new()
	head.name = "StatSheetHeader"
	head.add_theme_constant_override("separation", 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var title_v := VBoxContainer.new()
	title_v.add_theme_constant_override("separation", -4)
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(title_v)
	var title := _label("STATS", f_title, 28, C_IVORY, 5)
	title.name = "StatSheetTitle"
	title_v.add_child(title)
	title_v.add_child(_label("THE HUNTER'S MEASURE", f_caps_small, 10, C_GOLD, 3))
	_stat_sheet_close_btn = Button.new()
	_stat_sheet_close_btn.name = "StatSheetCloseButton"
	_stat_sheet_close_btn.text = "×"
	_stat_sheet_close_btn.focus_mode = Control.FOCUS_NONE
	_stat_sheet_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_stat_sheet_close_btn.custom_minimum_size = Vector2(34, 34)
	_stat_sheet_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stat_sheet_close_btn.add_theme_font_override("font", f_body)
	_stat_sheet_close_btn.add_theme_font_size_override("font_size", 24)
	_stat_sheet_close_btn.add_theme_color_override("font_color", C_MUTED)
	_stat_sheet_close_btn.add_theme_color_override("font_hover_color", C_IVORY)
	_stat_sheet_close_btn.add_theme_color_override("font_pressed_color", C_GOLD)
	_stat_sheet_close_btn.add_theme_stylebox_override("normal", _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 3, 4, 0))
	_stat_sheet_close_btn.add_theme_stylebox_override("hover", _flat(Color(0.14, 0.07, 0.08, 0.85), Color(0.86, 0.70, 0.48, 0.55), 1, 3, 4, 0))
	_stat_sheet_close_btn.add_theme_stylebox_override("pressed", _flat(Color(0.22, 0.09, 0.09, 0.95), Color(0.95, 0.76, 0.50, 0.90), 1, 3, 4, 0))
	_stat_sheet_close_btn.pressed.connect(_on_stat_sheet_close_pressed)
	head.add_child(_stat_sheet_close_btn)

	var top_rule := ColorRect.new()
	top_rule.color = Color(0.80, 0.58, 0.38, 0.32)
	top_rule.custom_minimum_size = Vector2(0, 1)
	top_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top_rule)

	# Scrollable stats body: rows live inside a vertical ScrollContainer whose
	# bar stays hidden until the list (or an expanded breakdown) outgrows the
	# available height.
	_stat_sheet_scroll = ScrollContainer.new()
	_stat_sheet_scroll.name = "StatSheetScroll"
	_stat_sheet_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stat_sheet_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stat_sheet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_stat_sheet_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_stat_sheet_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(_stat_sheet_scroll)
	var stat_scroll_bar := _stat_sheet_scroll.get_v_scroll_bar()
	stat_scroll_bar.custom_minimum_size = Vector2(6, 0)
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.10, 0.07, 0.09, 0.45)
	sb_bg.set_corner_radius_all(3)
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.80, 0.58, 0.38, 0.68)
	sb_grab.set_corner_radius_all(3)
	stat_scroll_bar.add_theme_stylebox_override("scroll", sb_bg)
	stat_scroll_bar.add_theme_stylebox_override("grabber", sb_grab)
	stat_scroll_bar.add_theme_stylebox_override("grabber_highlight", sb_grab)
	stat_scroll_bar.add_theme_stylebox_override("grabber_pressed", sb_grab)

	_stat_sheet_body = VBoxContainer.new()
	_stat_sheet_body.name = "StatSheetContent"
	_stat_sheet_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stat_sheet_body.add_theme_constant_override("separation", 8)
	_stat_sheet_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_sheet_scroll.add_child(_stat_sheet_body)

	# Base Stats.
	var base_head := HBoxContainer.new()
	base_head.name = "BaseStatsHeader"
	base_head.add_theme_constant_override("separation", 12)
	base_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_sheet_body.add_child(base_head)
	var base_title := _label("Base Stats", f_caps_med, 16, C_GOLD, 3)
	base_title.name = "BaseStatsTitle"
	base_head.add_child(base_title)
	var base_rule := ColorRect.new()
	base_rule.color = Color(0.80, 0.58, 0.38, 0.22)
	base_rule.custom_minimum_size = Vector2(0, 1)
	base_rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	base_rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	base_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_head.add_child(base_rule)

	_stat_sheet_base_rows.clear()
	_stat_sheet_values.clear()
	_stat_sheet_bonus.clear()
	_stat_sheet_details.clear()
	_stat_sheet_expanded.clear()
	for info in STAT_SUMMARY:
		var sid := str(info["id"])
		var row := _build_stat_sheet_row(sid, str(info["sheet_label"]), str(info["icon"]), true, "")
		_stat_sheet_body.add_child(row["panel"])
		var base_row := {"id": sid, "label": row["label"], "value": row["value"], "icon": row["icon"], "panel": row["panel"]}
		if row.has("bonus"):
			base_row["bonus"] = row["bonus"]
		_stat_sheet_base_rows.append(base_row)
		_stat_sheet_values[sid] = row["value"]
		if row.has("bonus"):
			_stat_sheet_bonus[sid] = row["bonus"]
		if row.has("details"):
			_stat_sheet_details[sid] = {
				"container": row["details"],
				"chev": row["chev"],
				"rows": row["detail_rows"],
			}
			_stat_sheet_expanded[sid] = false

	# Advanced Stats: Break Efficiency only, with circled info button + tooltip.
	var adv_head := HBoxContainer.new()
	adv_head.name = "AdvancedStatsHeader"
	adv_head.add_theme_constant_override("separation", 12)
	adv_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_sheet_body.add_child(adv_head)
	var adv_title := _label("Advanced Stats", f_caps_med, 16, C_GOLD, 3)
	adv_title.name = "AdvancedStatsTitle"
	adv_head.add_child(adv_title)
	var adv_rule := ColorRect.new()
	adv_rule.color = Color(0.80, 0.58, 0.38, 0.22)
	adv_rule.custom_minimum_size = Vector2(0, 1)
	adv_rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	adv_rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	adv_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	adv_head.add_child(adv_rule)

	# Explanation shown above the Break Efficiency row when its info button is clicked.
	_stat_sheet_tip = PanelContainer.new()
	_stat_sheet_tip.name = "BreakEfficiencyTip"
	_stat_sheet_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip_sb := _flat(Color(0.085, 0.060, 0.072, 0.98), Color(0.95, 0.70, 0.46, 0.86), 1, 3, 14, 9)
	tip_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	tip_sb.shadow_size = 10
	_stat_sheet_tip.add_theme_stylebox_override("panel", tip_sb)
	_stat_sheet_tip.visible = false
	_stat_sheet_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stat_sheet_body.add_child(_stat_sheet_tip)
	_stat_sheet_tip_label = _label(BREAK_EFFICIENCY_HELP, f_body_i, 16, C_IVORY, 3)
	_stat_sheet_tip_label.name = "BreakEfficiencyTipLabel"
	_stat_sheet_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stat_sheet_tip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stat_sheet_tip_label.custom_minimum_size = Vector2(0, 0)
	_stat_sheet_tip.add_child(_stat_sheet_tip_label)

	_stat_sheet_advanced_rows.clear()
	var break_row := _build_stat_sheet_row("break", "Break Efficiency", "break", false, "info")
	_stat_sheet_body.add_child(break_row["panel"])
	_break_efficiency_label = break_row["value"] as Label
	_break_efficiency_label.name = "BreakEfficiencyValue"
	_break_efficiency_label.text = "10"
	_break_info_button = break_row["info"] as Button
	_break_info_button.name = "BreakInfoButton"
	_break_info_button.pressed.connect(_on_break_info_pressed)
	_stat_sheet_values["break"] = _break_efficiency_label
	_stat_sheet_advanced_rows.append({"id": "break", "label": break_row["label"], "value": _break_efficiency_label, "icon": break_row["icon"], "panel": break_row["panel"], "info": _break_info_button})

	var foot_rule := ColorRect.new()
	foot_rule.name = "StatSheetFooterRule"
	foot_rule.color = Color(0.80, 0.58, 0.38, 0.22)
	foot_rule.custom_minimum_size = Vector2(0, 1)
	foot_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(foot_rule)
	_stat_sheet_hint = _label("W / S  ·  SELECT STAT        →  ·  EXPAND        ←  ·  COLLAPSE        ESC  ·  CLOSE",
		f_caps_small, 11, Color(0.72, 0.64, 0.60, 0.9), 3)
	_stat_sheet_hint.name = "StatSheetHint"
	v.add_child(_stat_sheet_hint)


func _build_stat_sheet_row(key: String, row_label: String, icon_kind: String, has_bonus: bool, trailing: String) -> Dictionary:
	var panel := PanelContainer.new()
	panel.name = "StatSheetRow_%s" % key
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if trailing != "info":
		panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.add_theme_stylebox_override("panel", _flat(Color(0.060, 0.044, 0.058, 0.86), Color(0.45, 0.35, 0.30, 0.35), 1, 2, 14, 9))
	panel.gui_input.connect(_on_stat_sheet_row_gui_input.bind(key))
	var stack := VBoxContainer.new()
	stack.name = "RowStack"
	stack.add_theme_constant_override("separation", 6)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(stack)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(h)
	var icon := StatIcon.new(icon_kind, C_GOLD)
	icon.custom_minimum_size = Vector2(28, 28)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)
	var nm := _label(row_label, f_caps_med, 14, C_IVORY, 3)
	nm.name = "StatSheetLabel_%s" % key
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(nm)
	var info_btn: Button = null
	if trailing == "info":
		info_btn = Button.new()
		info_btn.name = "StatSheetInfo_%s" % key
		info_btn.text = "i"
		info_btn.focus_mode = Control.FOCUS_NONE
		info_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		info_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		info_btn.custom_minimum_size = Vector2(22, 22)
		info_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info_btn.add_theme_font_override("font", f_body_i)
		info_btn.add_theme_font_size_override("font_size", 15)
		info_btn.add_theme_color_override("font_color", C_GOLD)
		info_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.80))
		info_btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.94, 0.80))
		info_btn.add_theme_stylebox_override("normal", _flat(Color(0.08, 0.060, 0.070, 0.90), Color(0.86, 0.70, 0.48, 0.80), 1, 11, 0, 0))
		info_btn.add_theme_stylebox_override("hover", _flat(Color(0.16, 0.10, 0.09, 0.96), Color(1.0, 0.86, 0.60, 1.0), 1, 11, 0, 0))
		info_btn.add_theme_stylebox_override("pressed", _flat(Color(0.22, 0.12, 0.10, 0.98), Color(1.0, 0.90, 0.68, 1.0), 1, 11, 0, 0))
		h.add_child(info_btn)
	var bonus: Label = null
	if has_bonus:
		bonus = _label("", f_caps_med, 12, C_GOLD, 3, HORIZONTAL_ALIGNMENT_RIGHT)
		bonus.name = "StatSheetBonus_%s" % key
		bonus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bonus.visible = false
		h.add_child(bonus)
	var val := _label("0", f_caps_med, 15, C_IVORY, 3, HORIZONTAL_ALIGNMENT_RIGHT)
	val.name = "StatSheetValue_%s" % key
	val.custom_minimum_size = Vector2(88, 0)
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(val)
	var chev_btn: Button = null
	if trailing != "info":
		chev_btn = Button.new()
		chev_btn.name = "StatSheetExpand_%s" % key
		chev_btn.text = "▼"
		chev_btn.focus_mode = Control.FOCUS_NONE
		chev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chev_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		chev_btn.custom_minimum_size = Vector2(24, 26)
		chev_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chev_btn.tooltip_text = "Expand breakdown"
		chev_btn.add_theme_font_override("font", f_body)
		chev_btn.add_theme_font_size_override("font_size", 13)
		chev_btn.add_theme_color_override("font_color", C_MUTED)
		chev_btn.add_theme_color_override("font_hover_color", C_GOLD)
		chev_btn.add_theme_color_override("font_pressed_color", C_IVORY)
		chev_btn.add_theme_stylebox_override("normal", _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2, 2, 2))
		chev_btn.add_theme_stylebox_override("hover", _flat(Color(0.14, 0.08, 0.08, 0.70), Color(0.86, 0.70, 0.48, 0.40), 1, 2, 2, 2))
		chev_btn.add_theme_stylebox_override("pressed", _flat(Color(0.22, 0.09, 0.09, 0.90), Color(0.95, 0.76, 0.50, 0.80), 1, 2, 2, 2))
		chev_btn.pressed.connect(_toggle_stat_sheet_row.bind(key))
		h.add_child(chev_btn)
	var out := {"panel": panel, "label": nm, "value": val, "icon": icon}
	if bonus != null:
		out["bonus"] = bonus
	if info_btn != null:
		out["info"] = info_btn
	if chev_btn != null:
		out["chev"] = chev_btn
		var details := PanelContainer.new()
		details.name = "StatSheetDetails_%s" % key
		details.visible = false
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.add_theme_stylebox_override("panel", _flat(Color(0.028, 0.020, 0.032, 0.80), Color(0.45, 0.35, 0.30, 0.16), 1, 2, 10, 7))
		var rows_v := VBoxContainer.new()
		rows_v.name = "DetailsRows"
		rows_v.add_theme_constant_override("separation", 1)
		rows_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.add_child(rows_v)
		var detail_rows: Dictionary = {}
		for spec in _stat_sheet_detail_specs(key):
			var drow := _build_stat_sheet_detail_row(key, spec)
			rows_v.add_child(drow["row"])
			detail_rows[str(spec["id"])] = {"label": drow["label"], "value": drow["value"]}
		stack.add_child(details)
		out["details"] = details
		out["detail_rows"] = detail_rows
	return out


func _stat_sheet_detail_specs(key: String) -> Array:
	match key:
		"hp":
			return [
				{"id": "base", "label": "Base HP", "kind": "major"},
				{"id": "base_level_hp", "label": "Base Level HP", "kind": "sub"},
				{"id": "base_memento_hp", "label": "Base Memento HP", "kind": "sub"},
				{"id": "bonus", "label": "Bonus HP", "kind": "bonus"},
			]
		"atk":
			return [
				{"id": "base", "label": "Base ATK", "kind": "major"},
				{"id": "base_level_atk", "label": "Base Level ATK", "kind": "sub"},
				{"id": "base_memento_atk", "label": "Base Memento ATK", "kind": "sub"},
				{"id": "bonus", "label": "Bonus ATK", "kind": "bonus"},
				{"id": "overworld_bonus_atk", "label": "Overworld Bonus ATK", "kind": "sub"},
			]
		"def":
			return [
				{"id": "base", "label": "Base DEF", "kind": "major"},
				{"id": "bonus", "label": "Bonus DEF", "kind": "bonus"},
			]
		"crit_rate":
			return [
				{"id": "base", "label": "Base CRIT Rate", "kind": "major"},
				{"id": "bonus", "label": "Bonus CRIT Rate", "kind": "bonus"},
			]
		"crit_dmg":
			return [
				{"id": "base", "label": "Base CRIT DMG", "kind": "major"},
			]
	return []


func _build_stat_sheet_detail_row(stat_id: String, spec: Dictionary) -> Dictionary:
	var row_id := str(spec["id"])
	var kind := str(spec["kind"])
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder: Control = line
	if kind == "sub":
		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 14)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(line)
		holder = margin
		var bullet := _label("•", f_body, 15, Color(0.72, 0.68, 0.70, 0.86), 3)
		bullet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(bullet)
	var name_label := _label(str(spec["label"]), f_body, 15 if kind == "sub" else 17, C_IVORY if kind != "sub" else Color(0.80, 0.78, 0.80, 0.92), 3)
	name_label.name = "StatDetailLabel_%s_%s" % [stat_id, row_id]
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(name_label)
	var value_label := _label("0", f_body, 15 if kind == "sub" else 17, C_GOLD if kind == "bonus" else C_IVORY, 3, HORIZONTAL_ALIGNMENT_RIGHT)
	value_label.name = "StatDetailValue_%s_%s" % [stat_id, row_id]
	value_label.custom_minimum_size = Vector2(88, 0)
	value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(value_label)
	return {"row": holder, "label": name_label, "value": value_label}


func _toggle_stat_sheet_row(key: String) -> void:
	if not _stat_sheet_details.has(key):
		return
	_set_stat_sheet_row_expanded(key, not bool(_stat_sheet_expanded.get(key, false)))


func _set_stat_sheet_row_expanded(key: String, expanded: bool, silent: bool = false) -> void:
	if not _stat_sheet_details.has(key):
		return
	# Accordion: opening one stat's breakdown collapses the other rows so the
	# panel always stays within the screen.
	if expanded:
		for other in _stat_sheet_details:
			if str(other) != key and bool(_stat_sheet_expanded.get(other, false)):
				_set_stat_sheet_row_expanded(str(other), false, true)
	_stat_sheet_expanded[key] = expanded
	var detail: Dictionary = _stat_sheet_details[key]
	if detail.has("container"):
		(detail["container"] as Control).visible = expanded
	if detail.has("chev"):
		var chev := detail["chev"] as Button
		chev.text = "▲" if expanded else "▼"
		chev.tooltip_text = "Collapse breakdown" if expanded else "Expand breakdown"
	if expanded:
		call_deferred("_ensure_stat_sheet_row_visible", key)
	if not silent:
		_play_ui("play_ui_hover")


## Keeps keyboard selection / an opened breakdown inside the stat sheet's
## scroll viewport. Deferred so the new layout height is applied first.
func _ensure_stat_sheet_row_visible(key: String) -> void:
	if _stat_sheet_scroll == null or key == "":
		return
	for row in _stat_sheet_base_rows:
		if str(row.get("id", "")) == key and row.has("panel"):
			_stat_sheet_scroll.ensure_control_visible(row["panel"] as Control)
			return


func _collapse_all_stat_sheet_rows() -> void:
	for key in _stat_sheet_details:
		_set_stat_sheet_row_expanded(str(key), false, true)


func _refresh_stat_sheet_breakdowns(breakdown: Dictionary) -> void:
	for key in _stat_sheet_details:
		if not breakdown.has(key):
			continue
		var values: Dictionary = breakdown[key]
		var rows: Dictionary = _stat_sheet_details[key]["rows"]
		for row_id in rows:
			if not values.has(row_id):
				continue
			var value_label: Label = rows[row_id]["value"]
			value_label.text = _format_stat_sheet_detail_value(str(key), float(values[row_id]))


func _format_stat_sheet_detail_value(stat_id: String, value: float) -> String:
	if stat_id == "crit_rate" or stat_id == "crit_dmg":
		return "%.1f%%" % (value * 100.0)
	return str(roundi(value))


# ---- MEMENTOS page ----------------------------------------------------------
# The MEMENTOS tab uses a full-screen overlay (built by
# `_build_mementos_overlay`) instead of the left scroll column. Its content is
# loaded from resource/mementos/*.tres (MementoData). Three reference-style views
# share the overlay:
#   - "detail": large silver-framed illustrated card centre-left with its
#     rarity star row above it (no arrows or thumbnail strip), dark details
#     panel right and two bottom-right buttons (Switch, Ascend). Memento
#     selection happens only through the Switch button's Switch Motive view:
#     left-clicking the card opens that view, and the circular magnifying-glass
#     button left of Switch opens the "art" full-art lightbox.
#   - "switch": Switch Motive screen with a scrollable 3-column card grid on the
#     left, the framed card in the centre and the details panel on the right,
#     plus Equip/Switch/Unequip and Ascend at the bottom right.
#   - "ascend": Amplify screen with left Amplify/Attune nav, framed card, rarity
#     stars, level cap and HP / ATK preview arrows, Material Cost and the
#     Ascend action (blood cost).
#   - "art": full-overlay lightbox showing the complete, uncropped memento
#     illustration; left-click anywhere or Esc closes it back to "detail".
# The tab-root page stays empty so the tab state machine keeps its
# one-page-per-tab layout.

func _build_mementos_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return page


func _memento_root_control(node_name: String) -> Control:
	var root := Control.new()
	root.name = node_name
	root.visible = false
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.anchor_left = 0.0
	root.anchor_top = 0.0
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	_mementos_overlay.add_child(root)
	return root


func _build_memento_framed_card(prefix: String, clickable: bool) -> Dictionary:
	var ratio := AspectRatioContainer.new()
	ratio.name = prefix + "CardRatio"
	ratio.ratio = 1.75
	ratio.stretch_mode = AspectRatioContainer.STRETCH_FIT
	ratio.alignment_horizontal = AspectRatioContainer.ALIGNMENT_BEGIN
	ratio.alignment_vertical = AspectRatioContainer.ALIGNMENT_BEGIN
	ratio.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var card := PanelContainer.new()
	card.name = prefix + "Card"
	var frame_sb := _flat(Color(0.055, 0.058, 0.080, 0.98), Color(0.86, 0.88, 0.94, 0.96), 4, 2, 7, 7)
	frame_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	frame_sb.shadow_size = 22
	frame_sb.shadow_offset = Vector2(0, 8)
	card.add_theme_stylebox_override("panel", frame_sb)
	if clickable:
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.tooltip_text = "Switch Motive"
		card.gui_input.connect(_on_memento_card_input)
	else:
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ratio.add_child(card)

	var picture := TextureRect.new()
	picture.name = prefix + "Picture"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(picture)
	var ornament := MementoCardOrnament.new(f_body_i)
	ornament.name = prefix + "Ornament"
	card.add_child(ornament)
	return {"holder": ratio, "card": card, "picture": picture, "ornament": ornament}


func _build_memento_details_body(panel: PanelContainer, eyebrow_text: String) -> Dictionary:
	var v := VBoxContainer.new()
	v.name = "MementoDetailsBody"
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)

	var eyebrow := _label(eyebrow_text, f_caps_med, 11, C_GOLD, 3)
	v.add_child(eyebrow)
	var title := _label("", f_title, 31, C_IVORY, 5)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_color_override("font_shadow_color", Color(0.35, 0.05, 0.08, 0.55))
	title.add_theme_constant_override("shadow_offset_y", 2)
	v.add_child(title)
	var diamonds := AscensionDiamonds.new(6, 0)
	diamonds.name = "MementoDiamonds"
	v.add_child(diamonds)
	var level := _label("", f_caps_med, 12, Color(0.74, 0.76, 0.86, 0.9), 3)
	v.add_child(level)

	var rule1 := ColorRect.new()
	rule1.color = Color(0.80, 0.82, 0.92, 0.22)
	rule1.custom_minimum_size = Vector2(0, 1)
	rule1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rule1)

	v.add_child(_memento_section_bar("ATTRIBUTES", C_SECTION_BLUE))
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 12)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hp_row)
	var hp_icon := StatIcon.new("hp", Color(0.94, 0.48, 0.46))
	hp_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(hp_icon)
	var hp_name := _label("HP", f_body, 21, C_IVORY, 3)
	hp_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(hp_name)
	var hp_sp := Control.new()
	hp_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(hp_sp)
	var hp_value := _label("+0", f_title, 21, C_IVORY, 4, HORIZONTAL_ALIGNMENT_RIGHT)
	hp_row.add_child(hp_value)

	var atk_row := HBoxContainer.new()
	atk_row.add_theme_constant_override("separation", 12)
	atk_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(atk_row)
	var atk_icon := StatIcon.new("atk", C_GOLD)
	atk_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	atk_row.add_child(atk_icon)
	var atk_name := _label("ATK", f_body, 21, C_IVORY, 3)
	atk_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	atk_row.add_child(atk_name)
	var atk_sp := Control.new()
	atk_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atk_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atk_row.add_child(atk_sp)
	var atk_value := _label("+0", f_title, 21, C_IVORY, 4, HORIZONTAL_ALIGNMENT_RIGHT)
	atk_row.add_child(atk_value)

	var base_note := _label("", f_body_i, 15, Color(0.70, 0.72, 0.82, 0.92), 3)
	base_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	base_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(base_note)

	var gap1 := Control.new()
	gap1.custom_minimum_size = Vector2(0, 3)
	gap1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap1)

	v.add_child(_memento_section_bar("MOTIVE SKILL", C_SECTION_BLUE))
	var skill_desc := _label("", f_body, 18, Color(0.90, 0.88, 0.84, 0.96), 3)
	skill_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(skill_desc)
	var flavor := _label("", f_body_i, 15, Color(0.88, 0.64, 0.62, 0.94), 3)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(flavor)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(spacer)

	var foot_rule := ColorRect.new()
	foot_rule.color = Color(0.80, 0.82, 0.92, 0.22)
	foot_rule.custom_minimum_size = Vector2(0, 1)
	foot_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(foot_rule)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 10)
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(status_row)
	var status_label := _label("Not in Use", f_caps_med, 12, Color(0.62, 0.64, 0.74, 0.9), 3)
	status_row.add_child(status_label)

	return {
		"title": title, "diamonds": diamonds, "level": level,
		"hp_value": hp_value, "atk_value": atk_value, "base_note": base_note,
		"skill_desc": skill_desc, "flavor": flavor,
		"status_label": status_label,
	}


func _build_memento_panel(node_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_sb := _flat(Color(0.022, 0.020, 0.032, 0.95), Color(0.56, 0.58, 0.70, 0.42), 1, 2, 26, 22, 3)
	panel_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	panel_sb.shadow_size = 20
	panel.add_theme_stylebox_override("panel", panel_sb)
	return panel


## Re-tints a framed memento card (border, glow and ornament lines) to the
## memento's rarity colour.
func _style_memento_card_frame(card: Control, ornament: Variant, color: Color) -> void:
	if card != null:
		var bright := color.lightened(0.18)
		var sb := _flat(Color(0.050, 0.054, 0.075, 0.98), bright, 4, 2, 7, 7)
		sb.shadow_color = Color(color.r, color.g, color.b, 0.36)
		sb.shadow_size = 18
		sb.shadow_offset = Vector2(0, 6)
		card.add_theme_stylebox_override("panel", sb)
	if ornament is MementoCardOrnament:
		(ornament as MementoCardOrnament).set_frame_color(color)


func _memento_footer_button(label_text: String, gold: bool = false) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(196, 48)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", f_caps_med)
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", C_IVORY)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92))
	btn.add_theme_color_override("font_pressed_color", C_GOLD)
	var border := Color(0.86, 0.70, 0.48, 0.80) if gold else Color(0.74, 0.76, 0.88, 0.72)
	btn.add_theme_stylebox_override("normal", _flat(Color(0.026, 0.025, 0.040, 0.96), border, 1, 4, 20, 10))
	btn.add_theme_stylebox_override("hover", _flat(Color(0.11, 0.10, 0.15, 0.98), Color(0.96, 0.88, 0.74, 0.95), 1, 4, 20, 10))
	btn.add_theme_stylebox_override("pressed", _flat(Color(0.17, 0.14, 0.20, 1.0), Color(1, 1, 1, 1.0), 1, 4, 20, 10))
	return btn


func _memento_art_button() -> Button:
	var btn := Button.new()
	btn.name = "MementoFullArtButton"
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(48, 48)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.tooltip_text = "Full Art"
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", _flat(Color(0.026, 0.025, 0.040, 0.96), Color(0.86, 0.70, 0.48, 0.72), 1, 24, 0, 0))
	btn.add_theme_stylebox_override("hover", _flat(Color(0.11, 0.10, 0.15, 0.98), Color(0.96, 0.88, 0.74, 0.95), 1, 24, 0, 0))
	btn.add_theme_stylebox_override("pressed", _flat(Color(0.17, 0.14, 0.20, 1.0), Color(1, 1, 1, 1.0), 1, 24, 0, 0))
	var icon := MagnifierIcon.new()
	icon.name = "MagnifierIcon"
	icon.anchor_left = 0.5
	icon.anchor_top = 0.5
	icon.anchor_right = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_left = -11.0
	icon.offset_top = -11.0
	icon.offset_right = 11.0
	icon.offset_bottom = 11.0
	btn.add_child(icon)
	return btn


func _build_memento_footer(root: Control, labels: Array, leading: Control = null) -> Array[Button]:
	var bar := HBoxContainer.new()
	bar.name = "MementoFooterButtons"
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 12)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.56
	bar.anchor_top = 0.885
	bar.anchor_right = 0.966
	bar.anchor_bottom = 0.975
	root.add_child(bar)
	if leading != null:
		bar.add_child(leading)
	var buttons: Array[Button] = []
	for i in range(labels.size()):
		var entry: Array = labels[i]
		var btn := _memento_footer_button(str(entry[0]), bool(entry[2]) if entry.size() > 2 else false)
		bar.add_child(btn)
		buttons.append(btn)
	return buttons


func _build_mementos_overlay() -> void:
	_mementos_overlay = Control.new()
	_mementos_overlay.name = "MementoOverlay"
	_mementos_overlay.visible = false
	_mementos_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mementos_overlay.anchor_left = 0.0
	_mementos_overlay.anchor_top = 0.0
	_mementos_overlay.anchor_right = 1.0
	_mementos_overlay.anchor_bottom = 1.0
	_mementos_overlay.offset_top = 82.0
	_root.add_child(_mementos_overlay)

	var wash := ColorRect.new()
	wash.name = "MementoWash"
	wash.color = Color(0.012, 0.008, 0.020, 0.46)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mementos_overlay.add_child(wash)

	_build_memento_detail_view()
	_build_memento_switch_view()
	_build_memento_ascend_view()
	_build_memento_art_view()
	_apply_memento_mode_visibility()
	_refresh_memento_views()


func _build_memento_detail_view() -> void:
	_memento_detail_root = _memento_root_control("MementoDetailView")

	var star_row := HBoxContainer.new()
	star_row.name = "MementoStarRow"
	star_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	star_row.add_theme_constant_override("separation", 10)
	star_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Left-aligned directly above the framed picture (card top sits at ~0.172).
	var stage := VBoxContainer.new()
	stage.name = "MementoStage"
	stage.add_theme_constant_override("separation", 4)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.anchor_left = 0.065
	stage.anchor_top = 0.128
	stage.anchor_right = 0.578
	stage.anchor_bottom = 0.820
	_memento_detail_root.add_child(stage)
	_memento_detail_stage = stage
	stage.add_child(star_row)
	_memento_stars = RarityStars.new(3, MementoData.color_for_rarity(3))
	_memento_stars.name = "MementoStars"
	_memento_stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star_row.add_child(_memento_stars)

	var card := _build_memento_framed_card("Memento", true)
	_memento_card = card["card"]
	_memento_picture = card["picture"]
	_memento_card_ornament = card["ornament"] as MementoCardOrnament
	var holder: AspectRatioContainer = card["holder"]
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_child(holder)

	_memento_detail_panel = _build_memento_panel("MementoDetailsPanel")
	_memento_detail_panel.anchor_left = 0.635
	_memento_detail_panel.anchor_top = 0.035
	_memento_detail_panel.anchor_right = 0.962
	_memento_detail_panel.anchor_bottom = 0.865
	_memento_detail_root.add_child(_memento_detail_panel)
	var body := _build_memento_details_body(_memento_detail_panel, "MEMENTO")
	_memento_title = body["title"]
	_memento_title.name = "MementoTitle"
	_memento_diamonds = body["diamonds"]
	_memento_level = body["level"]
	_memento_level.name = "MementoLevel"
	_memento_hp_value = body["hp_value"]
	_memento_hp_value.name = "MementoHP"
	_memento_atk_value = body["atk_value"]
	_memento_atk_value.name = "MementoATK"
	_memento_base_note = body["base_note"]
	_memento_base_note.name = "MementoBaseNote"
	_memento_skill_desc = body["skill_desc"]
	_memento_skill_desc.name = "MementoSkillDesc"
	_memento_flavor = body["flavor"]
	_memento_flavor.name = "MementoFlavor"
	_memento_status_label = body["status_label"]
	_memento_status_label.name = "MementoStatus"

	_memento_art_btn = _memento_art_button()
	_memento_art_btn.pressed.connect(_on_memento_fullart_pressed)
	var detail_buttons := _build_memento_footer(_memento_detail_root, [["Switch", "switch", false], ["Ascend", "ascend", true]], _memento_art_btn)
	_memento_switch_btn = detail_buttons[0]
	_memento_switch_btn.name = "MementoSwitchButton"
	_memento_switch_btn.pressed.connect(_on_memento_switch_pressed)
	_memento_ascend_btn = detail_buttons[1]
	_memento_ascend_btn.name = "MementoAscendButton"
	_memento_ascend_btn.pressed.connect(_on_memento_ascend_pressed)
	_memento_detail_footer = _memento_switch_btn.get_parent() as Control
	_build_memento_empty_view()


## Empty-slot state shown on the Mementos detail view when no memento is
## equipped: a silver-framed blank card with a central cross and "Silver
## palette" script, a faded Inactive emblem on the right and a Use button at
## the bottom right that opens the Switch Motive picker.
func _build_memento_empty_view() -> void:
	_memento_empty_root = Control.new()
	_memento_empty_root.name = "MementoEmptyState"
	_memento_empty_root.visible = false
	_memento_empty_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_memento_empty_root.anchor_left = 0.0
	_memento_empty_root.anchor_top = 0.0
	_memento_empty_root.anchor_right = 1.0
	_memento_empty_root.anchor_bottom = 1.0
	_memento_detail_root.add_child(_memento_empty_root)

	var ratio := AspectRatioContainer.new()
	ratio.name = "MementoEmptyCardRatio"
	ratio.ratio = 1.75
	ratio.stretch_mode = AspectRatioContainer.STRETCH_FIT
	ratio.alignment_horizontal = AspectRatioContainer.ALIGNMENT_BEGIN
	ratio.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	ratio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ratio.anchor_left = 0.065
	ratio.anchor_top = 0.128
	ratio.anchor_right = 0.578
	ratio.anchor_bottom = 0.820
	_memento_empty_root.add_child(ratio)

	var card := PanelContainer.new()
	card.name = "MementoEmptyCard"
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.tooltip_text = "Switch Motive"
	card.gui_input.connect(_on_memento_card_input)
	ratio.add_child(card)
	_memento_empty_card = card

	var art := EmptyMementoArt.new()
	art.name = "EmptyMementoArt"
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(art)
	_memento_empty_picture = art

	var ornament := MementoCardOrnament.new(f_body_i)
	ornament.name = "MementoEmptyOrnament"
	ornament.signature_text = "Silver palette"
	card.add_child(ornament)
	_memento_empty_card_ornament = ornament
	_style_memento_card_frame(card, ornament, Color(0.82, 0.85, 0.94))

	var inactive := VBoxContainer.new()
	inactive.name = "MementoEmptyInactive"
	inactive.alignment = BoxContainer.ALIGNMENT_CENTER
	inactive.add_theme_constant_override("separation", 10)
	inactive.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inactive.anchor_left = 0.635
	inactive.anchor_top = 0.20
	inactive.anchor_right = 0.962
	inactive.anchor_bottom = 0.64
	_memento_empty_root.add_child(inactive)
	_memento_empty_inactive = inactive
	var emblem := InactiveEmblem.new()
	emblem.name = "InactiveEmblem"
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inactive.add_child(emblem)
	var inactive_lbl := _label("Inactive", f_body_i, 22, Color(0.66, 0.69, 0.78, 0.62), 0, HORIZONTAL_ALIGNMENT_CENTER)
	inactive_lbl.name = "InactiveLabel"
	inactive.add_child(inactive_lbl)
	_memento_empty_inactive_label = inactive_lbl

	_memento_use_btn = _memento_footer_button("Use", true)
	_memento_use_btn.name = "MementoUseButton"
	_memento_use_btn.pressed.connect(_on_memento_use_pressed)
	var dot := NotificationDot.new()
	dot.name = "UseBadge"
	dot.anchor_left = 1.0
	dot.anchor_top = 0.0
	dot.anchor_right = 1.0
	dot.anchor_bottom = 0.0
	dot.offset_left = -7.0
	dot.offset_top = -7.0
	dot.offset_right = 7.0
	dot.offset_bottom = 7.0
	_memento_use_btn.add_child(dot)
	var bar := HBoxContainer.new()
	bar.name = "MementoEmptyFooter"
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.56
	bar.anchor_top = 0.885
	bar.anchor_right = 0.966
	bar.anchor_bottom = 0.975
	_memento_empty_root.add_child(bar)
	bar.add_child(_memento_use_btn)


func _build_memento_switch_view() -> void:
	_memento_switch_root = _memento_root_control("MementoSwitchView")

	var header := HBoxContainer.new()
	header.name = "SwitchHeader"
	header.add_theme_constant_override("separation", 12)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.anchor_left = 0.015
	header.anchor_top = 0.018
	header.anchor_right = 0.32
	header.anchor_bottom = 0.075
	_memento_switch_root.add_child(header)
	_memento_back_switch_btn = _memento_footer_button("‹ Back", false)
	_memento_back_switch_btn.name = "MementoSwitchBackButton"
	_memento_back_switch_btn.custom_minimum_size = Vector2(112, 38)
	_memento_back_switch_btn.add_theme_font_size_override("font_size", 12)
	_memento_back_switch_btn.pressed.connect(_on_memento_back_pressed)
	header.add_child(_memento_back_switch_btn)
	var header_title := _label("Switch Motive", f_title, 27, C_IVORY, 5)
	header_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_title.add_theme_color_override("font_shadow_color", Color(0.35, 0.05, 0.08, 0.55))
	header_title.add_theme_constant_override("shadow_offset_y", 2)
	header.add_child(header_title)

	# Left: scrollable 3-column grid of memento tiles.
	var scroll := ScrollContainer.new()
	scroll.name = "MementoSwitchScroll"
	scroll.anchor_left = 0.015
	scroll.anchor_top = 0.085
	scroll.anchor_right = 0.305
	scroll.anchor_bottom = 0.94
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_memento_switch_root.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "MementoSwitchGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(grid)
	for i in range(_mementos.size()):
		var info: MementoData = _mementos[i]
		var tile := Button.new()
		tile.name = "MementoGrid_%s" % info.id
		tile.focus_mode = Control.FOCUS_NONE
		tile.clip_contents = true
		tile.custom_minimum_size = Vector2(104, 122)
		tile.tooltip_text = info.display_name
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tile.pressed.connect(_on_memento_grid_pressed.bind(i))
		grid.add_child(tile)
		var pic := TextureRect.new()
		pic.name = "Picture"
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.texture = _load_memento_texture(info.image)
		pic.anchor_left = 0.0
		pic.anchor_top = 0.165
		pic.anchor_right = 1.0
		pic.anchor_bottom = 0.79
		pic.offset_left = 4.0
		pic.offset_top = 2.0
		pic.offset_right = -4.0
		pic.offset_bottom = -2.0
		tile.add_child(pic)
		var stars := RarityStars.new(info.rarity, info.rarity_color(), true)
		stars.name = "RarityStars"
		stars.anchor_left = 0.0
		stars.anchor_top = 0.0
		stars.anchor_right = 0.62
		stars.anchor_bottom = 0.165
		stars.offset_left = 7.0
		stars.offset_top = 3.0
		stars.offset_right = -2.0
		stars.offset_bottom = -1.0
		tile.add_child(stars)
		_memento_grid_stars.append(stars)
		var equipped_badge := EquippedBadge.new()
		equipped_badge.name = "EquippedBadge"
		equipped_badge.visible = false
		equipped_badge.anchor_left = 1.0
		equipped_badge.anchor_top = 0.0
		equipped_badge.anchor_right = 1.0
		equipped_badge.anchor_bottom = 0.0
		equipped_badge.offset_left = -22.0
		equipped_badge.offset_top = 3.0
		equipped_badge.offset_right = -4.0
		equipped_badge.offset_bottom = 21.0
		tile.add_child(equipped_badge)
		_memento_grid_equipped_badges.append(equipped_badge)
		var lvl := _label("Lv. %d" % info.level, f_caps_med, 11, C_IVORY, 3, HORIZONTAL_ALIGNMENT_CENTER)
		lvl.name = "LevelLabel"
		lvl.anchor_left = 0.0
		lvl.anchor_top = 0.80
		lvl.anchor_right = 1.0
		lvl.anchor_bottom = 1.0
		lvl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(lvl)
		_memento_grid_levels.append(lvl)
		_memento_grid_buttons.append(tile)

	var switch_stage := VBoxContainer.new()
	switch_stage.name = "MementoSwitchStage"
	switch_stage.add_theme_constant_override("separation", 4)
	switch_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	switch_stage.anchor_left = 0.325
	switch_stage.anchor_top = 0.280
	switch_stage.anchor_right = 0.615
	switch_stage.anchor_bottom = 0.825
	_memento_switch_root.add_child(switch_stage)
	var switch_stars_row := HBoxContainer.new()
	switch_stars_row.name = "MementoSwitchStarsRow"
	switch_stars_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	switch_stars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	switch_stage.add_child(switch_stars_row)
	_memento_switch_stars = RarityStars.new(3, MementoData.color_for_rarity(3))
	_memento_switch_stars.name = "MementoSwitchStars"
	_memento_switch_stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	switch_stars_row.add_child(_memento_switch_stars)

	var card := _build_memento_framed_card("MementoSwitch", false)
	_memento_switch_card = card["card"]
	_memento_switch_picture = card["picture"]
	_memento_switch_card_ornament = card["ornament"] as MementoCardOrnament
	var holder: AspectRatioContainer = card["holder"]
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	switch_stage.add_child(holder)

	_memento_switch_panel = _build_memento_panel("MementoSwitchDetailsPanel")
	_memento_switch_panel.anchor_left = 0.635
	_memento_switch_panel.anchor_top = 0.035
	_memento_switch_panel.anchor_right = 0.962
	_memento_switch_panel.anchor_bottom = 0.865
	_memento_switch_root.add_child(_memento_switch_panel)
	var body := _build_memento_details_body(_memento_switch_panel, "SWITCH MOTIVE")
	_memento_switch_title = body["title"]
	_memento_switch_diamonds = body["diamonds"]
	_memento_switch_diamonds.name = "MementoSwitchDiamonds"
	_memento_switch_level = body["level"]
	_memento_switch_hp_value = body["hp_value"]
	_memento_switch_atk_value = body["atk_value"]
	_memento_switch_base_note = body["base_note"]
	_memento_switch_skill_desc = body["skill_desc"]
	_memento_switch_flavor = body["flavor"]
	_memento_switch_status_label = body["status_label"]

	var switch_buttons := _build_memento_footer(_memento_switch_root, [["Equip", "action", false], ["Ascend", "ascend", true]])
	_memento_switch_action_btn = switch_buttons[0]
	_memento_switch_action_btn.name = "MementoActionButton"
	_memento_switch_action_btn.pressed.connect(_on_memento_action_pressed)
	_memento_switch_ascend_btn = switch_buttons[1]
	_memento_switch_ascend_btn.name = "MementoSwitchAscendButton"
	_memento_switch_ascend_btn.pressed.connect(_on_memento_ascend_pressed)


func _build_memento_ascend_view() -> void:
	_memento_ascend_root = _memento_root_control("MementoAscendView")

	var header := HBoxContainer.new()
	header.name = "AscendHeader"
	header.add_theme_constant_override("separation", 12)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.anchor_left = 0.015
	header.anchor_top = 0.018
	header.anchor_right = 0.32
	header.anchor_bottom = 0.095
	_memento_ascend_root.add_child(header)
	_memento_back_ascend_btn = _memento_footer_button("‹ Back", false)
	_memento_back_ascend_btn.name = "MementoAscendBackButton"
	_memento_back_ascend_btn.custom_minimum_size = Vector2(112, 38)
	_memento_back_ascend_btn.add_theme_font_size_override("font_size", 12)
	_memento_back_ascend_btn.pressed.connect(_on_memento_back_pressed)
	header.add_child(_memento_back_ascend_btn)
	var header_v := VBoxContainer.new()
	header_v.add_theme_constant_override("separation", -3)
	header_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(header_v)
	_memento_ascend_header_sub = _label("AMPLIFY MOTIVE", f_caps_small, 10, C_MUTED, 3)
	header_v.add_child(_memento_ascend_header_sub)
	_memento_ascend_header_title = _label("Amplify", f_title, 27, C_IVORY, 5)
	header_v.add_child(_memento_ascend_header_title)

	# Left nav: Amplify active, Attune dimmed (reference layout).
	var nav := VBoxContainer.new()
	nav.name = "MementoAscendNav"
	nav.add_theme_constant_override("separation", 14)
	nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.anchor_left = 0.02
	nav.anchor_top = 0.19
	nav.anchor_right = 0.16
	nav.anchor_bottom = 0.55
	_memento_ascend_root.add_child(nav)
	var nav_active := PanelContainer.new()
	nav_active.add_theme_stylebox_override("panel", _flat(Color(0.16, 0.13, 0.08, 0.72), Color(0.86, 0.70, 0.48, 0.72), 1, 3, 12, 10, 3))
	nav_active.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_child(nav_active)
	nav_active.add_child(_label("✦  Amplify", f_caps_med, 14, C_GOLD, 3))
	var nav_idle := PanelContainer.new()
	nav_idle.add_theme_stylebox_override("panel", _flat(Color(0.03, 0.03, 0.05, 0.65), Color(0.48, 0.50, 0.62, 0.34), 1, 3, 12, 10))
	nav_idle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_child(nav_idle)
	nav_idle.add_child(_label("◈  Attune", f_caps_med, 14, Color(0.56, 0.58, 0.68, 0.75), 3))

	var ascend_stage := VBoxContainer.new()
	ascend_stage.name = "MementoAscendStage"
	ascend_stage.add_theme_constant_override("separation", 4)
	ascend_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ascend_stage.anchor_left = 0.175
	ascend_stage.anchor_top = 0.214
	ascend_stage.anchor_right = 0.585
	ascend_stage.anchor_bottom = 0.820
	_memento_ascend_root.add_child(ascend_stage)
	var ascend_stars_row := HBoxContainer.new()
	ascend_stars_row.name = "MementoAscendStarsRow"
	ascend_stars_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	ascend_stars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ascend_stage.add_child(ascend_stars_row)
	_memento_ascend_stars = RarityStars.new(3, MementoData.color_for_rarity(3))
	_memento_ascend_stars.name = "MementoAscendStars"
	_memento_ascend_stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ascend_stars_row.add_child(_memento_ascend_stars)

	var card := _build_memento_framed_card("MementoAscend", false)
	_memento_ascend_card = card["card"]
	_memento_ascend_picture = card["picture"]
	_memento_ascend_card_ornament = card["ornament"] as MementoCardOrnament
	var holder: AspectRatioContainer = card["holder"]
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ascend_stage.add_child(holder)

	var panel := _build_memento_panel("MementoAscendPanel")
	panel.anchor_left = 0.63
	panel.anchor_top = 0.04
	panel.anchor_right = 0.962
	panel.anchor_bottom = 0.95
	_memento_ascend_root.add_child(panel)
	var v := VBoxContainer.new()
	v.name = "MementoAscendBody"
	v.add_theme_constant_override("separation", 9)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)

	_memento_ascend_title = _label("", f_title, 30, C_IVORY, 5)
	_memento_ascend_title.name = "MementoAscendTitle"
	_memento_ascend_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_memento_ascend_title.add_theme_color_override("font_shadow_color", Color(0.35, 0.05, 0.08, 0.55))
	_memento_ascend_title.add_theme_constant_override("shadow_offset_y", 2)
	v.add_child(_memento_ascend_title)
	_memento_ascend_diamonds = AscensionDiamonds.new(6, 0)
	_memento_ascend_diamonds.name = "MementoAscendDiamonds"
	v.add_child(_memento_ascend_diamonds)
	var rule := ColorRect.new()
	rule.color = Color(0.80, 0.82, 0.92, 0.22)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rule)

	var lvl_row := HBoxContainer.new()
	lvl_row.name = "MementoAscendLevelRow"
	lvl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lvl_row.add_theme_constant_override("separation", 18)
	lvl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(lvl_row)
	_memento_ascend_level_now = _label("", f_title, 25, C_IVORY, 4)
	lvl_row.add_child(_memento_ascend_level_now)
	lvl_row.add_child(_label("›", f_title, 25, C_GOLD, 4))
	_memento_ascend_level_next = _label("", f_title, 25, C_GOLD, 4)
	lvl_row.add_child(_memento_ascend_level_next)

	var stat_head := HBoxContainer.new()
	stat_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_head.add_theme_constant_override("separation", 8)
	v.add_child(stat_head)
	stat_head.add_child(_label("STAT", f_caps_small, 10, C_MUTED, 3))
	var stat_sp := Control.new()
	stat_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_head.add_child(stat_sp)
	stat_head.add_child(_label("NOW", f_caps_small, 10, C_MUTED, 3))
	stat_head.add_child(_label("", f_caps_small, 10, C_MUTED, 0))
	stat_head.add_child(_label("NEXT", f_caps_small, 10, C_GOLD, 3))

	var hp_row := _memento_ascend_stat_row("hp", "HP")
	v.add_child(hp_row)
	_memento_ascend_hp_now = hp_row.get_meta("now") as Label
	_memento_ascend_hp_next = hp_row.get_meta("next") as Label

	var atk_row := _memento_ascend_stat_row("atk", "ATK")
	v.add_child(atk_row)
	_memento_ascend_atk_now = atk_row.get_meta("now") as Label
	_memento_ascend_atk_next = atk_row.get_meta("next") as Label

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)

	_memento_ascend_material_bar = _memento_section_bar("MATERIAL COST", C_SECTION_BLUE)
	_memento_ascend_material_bar.name = "MementoAscendMaterialHeader"
	v.add_child(_memento_ascend_material_bar)
	var mat_panel := PanelContainer.new()
	mat_panel.name = "MementoAscendMaterial"
	mat_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_memento_ascend_material_panel = mat_panel
	var mat_sb := _flat(Color(0.085, 0.065, 0.040, 0.92), Color(0.86, 0.70, 0.48, 0.62), 1, 3, 10, 8)
	mat_panel.add_theme_stylebox_override("panel", mat_sb)
	v.add_child(mat_panel)
	var mat_row := HBoxContainer.new()
	mat_row.add_theme_constant_override("separation", 14)
	mat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat_panel.add_child(mat_row)
	var shard_box := PanelContainer.new()
	shard_box.custom_minimum_size = Vector2(58, 58)
	shard_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shard_box.add_theme_stylebox_override("panel", _flat(Color(0.20, 0.16, 0.09, 0.95), Color(0.92, 0.78, 0.46, 0.78), 1, 3, 4, 4))
	mat_row.add_child(shard_box)
	var shard_icon := StatIcon.new("crit_rate", Color(0.98, 0.86, 0.54))
	shard_icon.custom_minimum_size = Vector2(40, 40)
	shard_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	shard_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shard_box.add_child(shard_icon)
	var mat_info := VBoxContainer.new()
	mat_info.add_theme_constant_override("separation", -2)
	mat_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mat_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mat_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat_row.add_child(mat_info)
	_memento_ascend_material_name = _label("Vesper Essence", f_body, 19, C_IVORY, 3)
	mat_info.add_child(_memento_ascend_material_name)
	_memento_ascend_material_count = _label("x1", f_caps_med, 11, Color(0.90, 0.84, 0.72, 0.9), 3)
	mat_info.add_child(_memento_ascend_material_count)

	var cost_row := HBoxContainer.new()
	cost_row.add_theme_constant_override("separation", 10)
	cost_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cost_row)
	var cost_lbl := _label("Cost", f_body, 20, C_IVORY, 3)
	cost_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_row.add_child(cost_lbl)
	var cost_sp := Control.new()
	cost_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_row.add_child(cost_sp)
	var blood_icon := StatIcon.new("hp", Color(0.94, 0.42, 0.42))
	blood_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_row.add_child(blood_icon)
	_memento_ascend_cost_label = _label("0", f_title, 22, C_IVORY, 4, HORIZONTAL_ALIGNMENT_RIGHT)
	cost_row.add_child(_memento_ascend_cost_label)
	_memento_ascend_have_label = _label("", f_body_i, 15, Color(0.70, 0.72, 0.82, 0.9), 3, HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_child(_memento_ascend_have_label)

	var btn_gap := Control.new()
	btn_gap.custom_minimum_size = Vector2(0, 2)
	btn_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(btn_gap)
	_memento_ascend_confirm_btn = Button.new()
	_memento_ascend_confirm_btn.name = "MementoAscendConfirmButton"
	_memento_ascend_confirm_btn.text = "Ascend"
	_memento_ascend_confirm_btn.focus_mode = Control.FOCUS_NONE
	_memento_ascend_confirm_btn.custom_minimum_size = Vector2(0, 52)
	_memento_ascend_confirm_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_memento_ascend_confirm_btn.add_theme_font_override("font", f_caps_med)
	_memento_ascend_confirm_btn.add_theme_font_size_override("font_size", 14)
	_memento_ascend_confirm_btn.pressed.connect(_on_memento_ascend_confirm_pressed)
	v.add_child(_memento_ascend_confirm_btn)


func _build_memento_art_view() -> void:
	_memento_art_root = _memento_root_control("MementoArtView")
	_memento_art_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_memento_art_root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_memento_art_root.gui_input.connect(_on_memento_art_input)

	var backdrop := ColorRect.new()
	backdrop.name = "MementoArtBackdrop"
	backdrop.color = Color(0.008, 0.006, 0.014, 0.97)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_memento_art_root.add_child(backdrop)

	# The illustrations are 2.4:1; fit the whole uncropped picture inside the
	# overlay above the dimmed backdrop.
	var ratio := AspectRatioContainer.new()
	ratio.name = "MementoArtRatio"
	ratio.ratio = 2.4
	ratio.stretch_mode = AspectRatioContainer.STRETCH_FIT
	ratio.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	ratio.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	ratio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ratio.anchor_left = 0.025
	ratio.anchor_top = 0.03
	ratio.anchor_right = 0.975
	ratio.anchor_bottom = 0.94
	_memento_art_root.add_child(ratio)

	var card := PanelContainer.new()
	card.name = "MementoArtCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _flat(Color(0.030, 0.030, 0.045, 0.99), Color(0.86, 0.88, 0.94, 0.96), 4, 2, 6, 6))
	ratio.add_child(card)
	_memento_art_card = card

	var picture := TextureRect.new()
	picture.name = "MementoArtPicture"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(picture)
	_memento_art_picture = picture


func _memento_ascend_stat_row(icon_kind: String, stat_name: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := StatIcon.new(icon_kind, Color(0.94, 0.48, 0.46) if icon_kind == "hp" else C_GOLD)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var name_lbl := _label(stat_name, f_body, 21, C_IVORY, 3)
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_lbl)
	var now_lbl := _label("+0", f_title, 21, C_IVORY, 4, HORIZONTAL_ALIGNMENT_RIGHT)
	now_lbl.custom_minimum_size = Vector2(68, 0)
	row.add_child(now_lbl)
	var arrow := _label("›", f_title, 21, C_GOLD, 4, HORIZONTAL_ALIGNMENT_CENTER)
	arrow.custom_minimum_size = Vector2(22, 0)
	row.add_child(arrow)
	var next_lbl := _label("", f_title, 21, C_GOLD, 4, HORIZONTAL_ALIGNMENT_RIGHT)
	next_lbl.custom_minimum_size = Vector2(96, 0)
	row.add_child(next_lbl)
	row.set_meta("now", now_lbl)
	row.set_meta("next", next_lbl)
	return row


func _memento_section_bar(title: String, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _flat(Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.34, 0.94),
		Color(accent.r, accent.g, accent.b, 0.65), 0, 1, 12, 5, 3)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := _label(title, f_caps_med, 12, Color(0.95, 0.95, 0.99), 3)
	p.add_child(head)
	return p


func _load_memento_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if _memento_image_cache.has(path):
		return _memento_image_cache[path] as Texture2D
	var tex: Texture2D = null
	if path.begins_with("res://") and FileAccess.file_exists(path):
		var abs_path := ProjectSettings.globalize_path(path)
		var img := Image.load_from_file(abs_path)
		if img != null:
			tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_memento_image_cache[path] = tex
	return tex


func _apply_memento_mode_visibility() -> void:
	if _memento_detail_root != null:
		_memento_detail_root.visible = _memento_mode == "detail"
	if _memento_switch_root != null:
		_memento_switch_root.visible = _memento_mode == "switch"
	if _memento_ascend_root != null:
		_memento_ascend_root.visible = _memento_mode == "ascend"
	if _memento_art_root != null:
		_memento_art_root.visible = _memento_mode == "art"


func _set_memento_mode(mode: String) -> void:
	if mode != "detail" and mode != "switch" and mode != "ascend" and mode != "art":
		mode = "detail"
	if mode == "detail":
		# The detail view always reflects the currently equipped memento (or
		# the empty slot), not a card merely browsed in the Switch view.
		_sync_memento_selection_to_equipped()
	_memento_mode = mode
	_apply_memento_mode_visibility()
	_refresh_memento_views()
	_refresh_hint()


func _equipped_memento_index() -> int:
	if _equipped_memento == "":
		return -1
	for i in range(_mementos.size()):
		if _mementos[i].id == _equipped_memento:
			return i
	return -1


func _sync_memento_selection_to_equipped() -> void:
	if _mementos.is_empty():
		return
	var equipped_idx := _equipped_memento_index()
	_memento_index = equipped_idx if equipped_idx >= 0 else 0


func _memento_status_color(equipped: bool) -> Color:
	return C_GOLD if equipped else Color(0.62, 0.64, 0.74, 0.9)


func _refresh_memento_views() -> void:
	if _mementos_overlay == null or _memento_title == null or _mementos.is_empty():
		return
	_memento_index = clampi(_memento_index, 0, _mementos.size() - 1)
	var slot_empty := _equipped_memento == ""
	if _memento_empty_root != null:
		_memento_empty_root.visible = slot_empty
	if _memento_detail_stage != null:
		_memento_detail_stage.visible = not slot_empty
	if _memento_detail_panel != null:
		_memento_detail_panel.visible = not slot_empty
	if _memento_detail_footer != null:
		_memento_detail_footer.visible = not slot_empty
	var info: MementoData = _mementos[_memento_index]
	var id := info.id
	var ascensions := get_memento_ascension(id)
	var memento_level := get_memento_level(id)
	var max_level_now := info.effective_max_level(ascensions)
	var at_max_level := info.is_max_level(memento_level, ascensions)
	var action_label := "Ascend" if at_max_level else "Amplify"
	var hp_bonus := info.effective_hp(ascensions, memento_level)
	var atk_bonus := info.effective_atk(ascensions, memento_level)
	var rarity_color: Color = info.rarity_color()
	var tex := _load_memento_texture(info.image)
	var is_equipped := id == _equipped_memento
	var status_text := "In Use" if is_equipped else "Not in Use"
	var base_ps := PlayerStats.load_base()
	var base_note := "Base HP %d → %d   ·   Base ATK %d → %d" % [
		roundi(base_ps.base_hp), roundi(base_ps.base_hp + hp_bonus),
		roundi(base_ps.base_atk), roundi(base_ps.base_atk + atk_bonus),
	]
	var level_text := "Lv. %d / Lv. %d" % [memento_level, max_level_now]

	# --- Full-art lightbox ---
	if _memento_art_picture != null:
		_memento_art_picture.texture = tex
	_style_memento_card_frame(_memento_art_card, null, rarity_color)
	# --- Detail view ---
	if _memento_picture != null:
		_memento_picture.texture = tex
	_style_memento_card_frame(_memento_card, _memento_card_ornament, rarity_color)
	if _memento_stars != null:
		_memento_stars.set_stars(info.rarity, rarity_color)
	if _memento_title != null:
		_memento_title.text = info.display_name
	if _memento_diamonds != null:
		_memento_diamonds.set_ascension(ascensions, info.max_ascensions)
	if _memento_level != null:
		_memento_level.text = level_text
	if _memento_hp_value != null:
		_memento_hp_value.text = "+%d" % roundi(hp_bonus)
	if _memento_atk_value != null:
		_memento_atk_value.text = "+%d" % roundi(atk_bonus)
	if _memento_base_note != null:
		_memento_base_note.text = base_note
	if _memento_skill_desc != null:
		_memento_skill_desc.text = info.skill_desc
	if _memento_flavor != null:
		_memento_flavor.text = "“%s”" % info.flavor
	if _memento_status_label != null:
		_memento_status_label.text = status_text
		_memento_status_label.add_theme_color_override("font_color", _memento_status_color(is_equipped))
	if _memento_ascend_btn != null:
		_memento_ascend_btn.text = action_label
	# --- Switch view ---
	if _memento_switch_picture != null:
		_memento_switch_picture.texture = tex
	_style_memento_card_frame(_memento_switch_card, _memento_switch_card_ornament, rarity_color)
	if _memento_switch_stars != null:
		_memento_switch_stars.set_stars(info.rarity, rarity_color)
	if _memento_switch_title != null:
		_memento_switch_title.text = info.display_name
	if _memento_switch_diamonds != null:
		_memento_switch_diamonds.set_ascension(ascensions, info.max_ascensions)
	if _memento_switch_level != null:
		_memento_switch_level.text = level_text
	if _memento_switch_hp_value != null:
		_memento_switch_hp_value.text = "+%d" % roundi(hp_bonus)
	if _memento_switch_atk_value != null:
		_memento_switch_atk_value.text = "+%d" % roundi(atk_bonus)
	if _memento_switch_base_note != null:
		_memento_switch_base_note.text = base_note
	if _memento_switch_skill_desc != null:
		_memento_switch_skill_desc.text = info.skill_desc
	if _memento_switch_flavor != null:
		_memento_switch_flavor.text = "“%s”" % info.flavor
	if _memento_switch_status_label != null:
		_memento_switch_status_label.text = status_text
		_memento_switch_status_label.add_theme_color_override("font_color", _memento_status_color(is_equipped))
	if _memento_switch_action_btn != null:
		if is_equipped:
			_memento_switch_action_btn.text = "Unequip"
		elif _equipped_memento != "":
			_memento_switch_action_btn.text = "Switch"
		else:
			_memento_switch_action_btn.text = "Equip"
	if _memento_switch_ascend_btn != null:
		_memento_switch_ascend_btn.text = action_label
	for i in range(_memento_grid_buttons.size()):
		var tile := _memento_grid_buttons[i]
		var tile_id := _mementos[i].id
		var selected := i == _memento_index
		var equipped := tile_id == _equipped_memento
		var tile_color := _mementos[i].rarity_color()
		var border := tile_color.lightened(0.25) if selected else Color(tile_color.r, tile_color.g, tile_color.b, 0.78)
		var bg := Color(0.11, 0.12, 0.18, 0.96) if selected else Color(0.045, 0.045, 0.070, 0.88)
		var tile_sb := _flat(bg, border, 2 if (selected or equipped) else 1, 3, 4, 4)
		tile.add_theme_stylebox_override("normal", tile_sb)
		tile.add_theme_stylebox_override("hover", _flat(Color(0.14, 0.13, 0.19, 0.98), tile_color.lightened(0.40), 2 if selected else 1, 3, 4, 4))
		tile.add_theme_stylebox_override("pressed", _flat(Color(0.18, 0.16, 0.22, 1.0), Color(1, 1, 1, 1.0), 2, 3, 4, 4))
		tile.modulate = Color(1, 1, 1, 1) if selected else Color(0.90, 0.90, 0.95, 0.94)
		if i < _memento_grid_stars.size():
			_memento_grid_stars[i].set_stars(_mementos[i].rarity, tile_color)
		if i < _memento_grid_equipped_badges.size():
			_memento_grid_equipped_badges[i].visible = equipped
		if i < _memento_grid_levels.size():
			_memento_grid_levels[i].text = "Lv. %d" % get_memento_level(tile_id)

	# --- Ascend (Amplify) view ---
	if _memento_ascend_header_sub != null:
		_memento_ascend_header_sub.text = "ASCEND MOTIVE" if at_max_level else "AMPLIFY MOTIVE"
	if _memento_ascend_header_title != null:
		_memento_ascend_header_title.text = action_label
	if _memento_ascend_picture != null:
		_memento_ascend_picture.texture = tex
	_style_memento_card_frame(_memento_ascend_card, _memento_ascend_card_ornament, rarity_color)
	if _memento_ascend_stars != null:
		_memento_ascend_stars.set_stars(info.rarity, rarity_color)
	if _memento_ascend_title != null:
		_memento_ascend_title.text = info.display_name
	var can_ascend := info.can_ascend(ascensions, memento_level)
	# The next diamond blinks whenever the view is at the level cap with an
	# ascension still available, even if blood or materials are insufficient.
	if _memento_ascend_diamonds != null:
		_memento_ascend_diamonds.set_ascension(ascensions, info.max_ascensions)
		_memento_ascend_diamonds.set_blink_next(at_max_level and can_ascend)
	var next_asc := mini(ascensions + 1, info.max_ascensions)
	var next_level := mini(memento_level + 1, max_level_now)
	var next_hp := hp_bonus
	var next_atk := atk_bonus
	var next_has_upgrade := false
	if at_max_level:
		if can_ascend:
			next_hp = info.effective_hp(next_asc, memento_level)
			next_atk = info.effective_atk(next_asc, memento_level)
			next_has_upgrade = true
	else:
		next_hp = info.effective_hp(ascensions, next_level)
		next_atk = info.effective_atk(ascensions, next_level)
		next_has_upgrade = true
	if _memento_ascend_level_now != null:
		_memento_ascend_level_now.text = "Lv. %d/%d" % [memento_level, max_level_now]
	if _memento_ascend_level_next != null:
		if not at_max_level:
			_memento_ascend_level_next.text = "Lv. %d/%d" % [next_level, max_level_now]
		elif can_ascend:
			_memento_ascend_level_next.text = "Lv. %d/%d" % [memento_level, info.effective_max_level(next_asc)]
		else:
			_memento_ascend_level_next.text = "MAX"
	if _memento_ascend_hp_now != null:
		_memento_ascend_hp_now.text = "+%d" % roundi(hp_bonus)
	if _memento_ascend_hp_next != null:
		_memento_ascend_hp_next.text = ("+%d ▲" % roundi(next_hp)) if next_has_upgrade else "+%d" % roundi(hp_bonus)
	if _memento_ascend_atk_now != null:
		_memento_ascend_atk_now.text = "+%d" % roundi(atk_bonus)
	if _memento_ascend_atk_next != null:
		_memento_ascend_atk_next.text = ("+%d ▲" % roundi(next_atk)) if next_has_upgrade else "+%d" % roundi(atk_bonus)
	var next_cost := info.ascend_cost_at(ascensions) if at_max_level else info.amplify_cost_at(memento_level, ascensions)
	var material_cost := info.ascend_material_cost_at(ascensions)
	if _memento_ascend_material_bar != null:
		_memento_ascend_material_bar.visible = at_max_level
	if _memento_ascend_material_panel != null:
		_memento_ascend_material_panel.visible = at_max_level
	if _memento_ascend_material_name != null:
		_memento_ascend_material_name.text = info.ascend_material_name
	if _memento_ascend_material_count != null:
		_memento_ascend_material_count.text = "x%d   ·   Owned %d" % [material_cost, _vesper_essence]
	if _memento_ascend_cost_label != null:
		_memento_ascend_cost_label.text = "%d" % next_cost
	if _memento_ascend_have_label != null:
		_memento_ascend_have_label.text = "Banked blood  ·  %d" % _blood
	if _memento_ascend_confirm_btn != null:
		var blood_ok := _blood >= next_cost
		var material_ok := _vesper_essence >= material_cost
		if at_max_level and not can_ascend:
			_memento_ascend_confirm_btn.disabled = true
			_memento_ascend_confirm_btn.text = "Ascension Complete"
			_style_memento_ascend_button(false, false)
		elif at_max_level and not material_ok:
			_memento_ascend_confirm_btn.disabled = true
			_memento_ascend_confirm_btn.text = "Insufficient materials."
			_style_memento_ascend_button(true, false)
		elif not blood_ok:
			_memento_ascend_confirm_btn.disabled = true
			_memento_ascend_confirm_btn.text = "Insufficient blood."
			_style_memento_ascend_button(true, false)
		else:
			_memento_ascend_confirm_btn.disabled = false
			_memento_ascend_confirm_btn.text = "Ascend" if at_max_level else "Amplify"
			_style_memento_ascend_button(false, true)


func _style_memento_ascend_button(locked_red: bool, active: bool) -> void:
	if _memento_ascend_confirm_btn == null:
		return
	if locked_red:
		_memento_ascend_confirm_btn.add_theme_color_override("font_disabled_color", Color(0.98, 0.90, 0.88, 0.92))
		var red_sb := _flat(Color(0.52, 0.23, 0.23, 0.96), Color(0.86, 0.52, 0.50, 0.72), 1, 3, 16, 10)
		_memento_ascend_confirm_btn.add_theme_stylebox_override("disabled", red_sb)
	elif active:
		_memento_ascend_confirm_btn.add_theme_color_override("font_color", C_IVORY)
		_memento_ascend_confirm_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92))
		_memento_ascend_confirm_btn.add_theme_color_override("font_pressed_color", C_GOLD)
		_memento_ascend_confirm_btn.add_theme_stylebox_override("normal", _flat(Color(0.10, 0.14, 0.25, 0.96), Color(0.62, 0.74, 0.96, 0.80), 1, 3, 16, 10))
		_memento_ascend_confirm_btn.add_theme_stylebox_override("hover", _flat(Color(0.15, 0.21, 0.36, 0.98), Color(0.84, 0.90, 1.0, 0.95), 1, 3, 16, 10))
		_memento_ascend_confirm_btn.add_theme_stylebox_override("pressed", _flat(Color(0.19, 0.27, 0.44, 1.0), Color(1, 1, 1, 1.0), 1, 3, 16, 10))
	else:
		_memento_ascend_confirm_btn.add_theme_color_override("font_disabled_color", Color(0.70, 0.72, 0.80, 0.85))
		_memento_ascend_confirm_btn.add_theme_stylebox_override("disabled", _flat(Color(0.07, 0.07, 0.10, 0.92), Color(0.42, 0.44, 0.54, 0.45), 1, 3, 16, 10))


func _select_memento(index: int, silent: bool = false) -> void:
	if _mementos.is_empty():
		return
	var count := _mementos.size()
	var next := ((index % count) + count) % count
	if next == _memento_index:
		return
	_memento_index = next
	_refresh_memento_views()
	if not silent:
		_play_ui("play_ui_hover")


func _cycle_memento(step: int) -> void:
	if _mementos.is_empty():
		return
	_select_memento(_memento_index + step)


func _on_memento_grid_pressed(index: int) -> void:
	if not _open or _active_tab != 1 or _memento_mode != "switch":
		return
	_select_memento(index)


func _on_memento_switch_pressed() -> void:
	if not _open or _active_tab != 1:
		return
	_play_ui("play_ui_confirm")
	_set_memento_mode("switch")


## Empty-slot Use button: opens the Switch Motive picker to choose a memento.
func _on_memento_use_pressed() -> void:
	if not _open or _active_tab != 1 or _memento_mode != "detail" or _equipped_memento != "":
		return
	_on_memento_switch_pressed()


func _on_memento_ascend_pressed() -> void:
	if not _open or _active_tab != 1:
		return
	_play_ui("play_ui_confirm")
	_set_memento_mode("ascend")


func _on_memento_back_pressed() -> void:
	if not _open or _active_tab != 1:
		return
	_play_ui("play_ui_hover")
	_set_memento_mode("detail")


func _on_memento_card_input(event: InputEvent) -> void:
	if not _open or _active_tab != 1 or _memento_mode != "detail":
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		# Left-clicking the memento card opens the Switch Motive view.
		_on_memento_switch_pressed()


## Full Art button (circular magnifying-glass icon left of Switch): opens the
## complete, uncropped illustration lightbox.
func _on_memento_fullart_pressed() -> void:
	if not _open or _active_tab != 1 or _memento_mode != "detail" or _equipped_memento == "":
		return
	_open_memento_fullart()


func _open_memento_fullart() -> void:
	if not _open or _active_tab != 1 or _memento_mode != "detail" or _mementos.is_empty() or _equipped_memento == "":
		return
	_play_ui("play_ui_confirm")
	_set_memento_mode("art")


## Clicking anywhere in the full-art lightbox closes it back to the detail view.
func _on_memento_art_input(event: InputEvent) -> void:
	if not _open or _active_tab != 1 or _memento_mode != "art":
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_play_ui("play_ui_hover")
		_set_memento_mode("detail")


## Signals main.gd to equip the selected memento (or clear the equip slot when
## the selected card is already in use).
func _on_memento_action_pressed() -> void:
	if not _open or _active_tab != 1 or _mementos.is_empty() or _memento_mode == "ascend" or _memento_mode == "art":
		return
	if _memento_mode == "detail" and _equipped_memento == "":
		# ENTER / Space on the empty slot uses the slot, opening the picker.
		_on_memento_use_pressed()
		return
	var id := get_selected_memento_id()
	if id == "":
		return
	_play_ui("play_ui_confirm")
	if id == _equipped_memento:
		memento_equip_requested.emit("")
	else:
		memento_equip_requested.emit(id)
	if _memento_mode == "switch":
		# Equip / Switch / Unequip from the Switch Motive picker takes the
		# player back to the Mementos detail view, which now shows the newly
		# equipped memento (or the empty slot after unequipping).
		_set_memento_mode("detail")


## Signals main.gd to spend banked blood on Amplify (below the level cap) or
## banked blood + materials on Ascend (at the level cap).
func _on_memento_ascend_confirm_pressed() -> void:
	if not _open or _active_tab != 1 or _memento_mode != "ascend" or _mementos.is_empty():
		return
	var info: MementoData = _mementos[_memento_index]
	var ascensions := get_memento_ascension(info.id)
	var memento_level := get_memento_level(info.id)
	if not info.is_max_level(memento_level, ascensions):
		if _blood < info.amplify_cost_at(memento_level, ascensions):
			return
		_play_ui("play_ui_confirm")
		memento_amplify_requested.emit(info.id)
		return
	if not info.can_ascend(ascensions, memento_level):
		return
	if _blood < info.ascend_cost_at(ascensions):
		return
	if _vesper_essence < info.ascend_material_cost_at(ascensions):
		return
	_play_ui("play_ui_confirm")
	memento_ascend_requested.emit(info.id)


# ---- GEAR page --------------------------------------------------------------

func _build_gear_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 9)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var head := _label("PANOPLY", f_title, 44, C_IVORY, 6)
	head.add_theme_color_override("font_shadow_color", Color(0.45, 0.05, 0.08, 0.55))
	head.add_theme_constant_override("shadow_offset_y", 3)
	page.add_child(head)
	page.add_child(_label("WORN ON THE ROAD TO CHAYTHE", f_caps_med, 12, C_GOLD, 3))
	var flavor := _label("Scavenged, mended and worn thin by the road - every piece has outlived a night that should have killed him.", f_body_i, 19, Color(0.86, 0.79, 0.74, 0.92), 3)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(flavor)

	page.add_child(_section("ATTIRE", "EQUIPPED"))
	for i in range(GEAR_ITEMS.size()):
		var item: Dictionary = GEAR_ITEMS[i]
		var panel := _panel_box(14, 8)
		page.add_child(panel)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(h)
		var badge := _label(str(item["badge"]), f_caps_small, 10, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
		badge.custom_minimum_size = Vector2(56, 22)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(badge)
		var txt := VBoxContainer.new()
		txt.add_theme_constant_override("separation", -2)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(txt)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt.add_child(top)
		var nm := _label(str(item["name"]), f_caps_med, 13, C_IVORY, 3)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nm)
		top.add_child(_label(str(item["tier"]), f_caps_small, 9, C_GOLD, 3, HORIZONTAL_ALIGNMENT_RIGHT))
		var desc := _label(str(item["desc"]), f_body_i, 17, C_MUTED, 3)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.add_child(desc)

	var foot := _label("No enchantments, no relics — only what the hunter carries.", f_body_i, 17, Color(0.78, 0.70, 0.66, 0.88), 3)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(foot)
	return page


# ---- TALENTS page -----------------------------------------------------------

## The Talents tab deliberately leaves the left record column empty: the stage
## becomes full-screen, the hunter is framed at top centre, and the curved
## talent constellation — plus its detail panel once a medallion is clicked —
## are drawn as overlays above the stage. An empty page is kept in `_tab_roots`
## so the four-tab visibility contract stays intact.
func _build_talents_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return page


## Builds the full-screen curved talent constellation beneath the hunter.
func _build_talent_arc() -> void:
	_talent_arc = TalentArcScript.new()
	_talent_arc.name = "TalentArc"
	_talent_arc.anchor_left = 0.0
	_talent_arc.anchor_top = 0.0
	_talent_arc.anchor_right = 1.0
	_talent_arc.anchor_bottom = 1.0
	_talent_arc.offset_left = 0.0
	_talent_arc.offset_top = 82.0
	_talent_arc.offset_right = 0.0
	_talent_arc.offset_bottom = 0.0
	_talent_arc.visible = false
	_talent_arc.modulate.a = 0.0
	_root.add_child(_talent_arc)
	_talent_arc.set_talent_data(TALENTS, f_title, f_caps_med, f_caps_small, f_body_i)
	_talent_arc.node_clicked.connect(_on_talent_node_clicked)
	_talent_arc.background_clicked.connect(_on_talent_background_clicked)
	_talent_arc.node_hovered.connect(_on_talent_node_hovered)


## Builds the right-hand detail panel that slides in when a medallion is clicked.
func _build_talent_detail() -> void:
	_detail_holder = Control.new()
	_detail_holder.name = "TalentDetailHolder"
	_detail_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail_holder.anchor_left = 1.0
	_detail_holder.anchor_top = 0.0
	_detail_holder.anchor_right = 1.0
	_detail_holder.anchor_bottom = 1.0
	_detail_holder.offset_left = -462.0
	_detail_holder.offset_right = -34.0
	_detail_holder.offset_top = 102.0
	_detail_holder.offset_bottom = -30.0
	_detail_holder.visible = false
	_detail_holder.modulate.a = 0.0
	_root.add_child(_detail_holder)

	_detail_panel = PanelContainer.new()
	_detail_panel.name = "TalentDetailPanel"
	_detail_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_detail_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_sb := _flat(Color(0.038, 0.027, 0.040, 0.94), Color(0.80, 0.58, 0.38, 0.58), 1, 2, 24, 18, 3)
	panel_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	panel_sb.shadow_size = 18
	_detail_panel.add_theme_stylebox_override("panel", panel_sb)
	_detail_holder.add_child(_detail_panel)

	var v := VBoxContainer.new()
	v.name = "DetailBody"
	v.add_theme_constant_override("separation", 9)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_panel.add_child(v)

	var top_rule := ColorRect.new()
	top_rule.color = Color(0.86, 0.66, 0.42, 0.55)
	top_rule.custom_minimum_size = Vector2(0, 2)
	top_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top_rule)

	# Header: talent name, category and soul level.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var title_v := VBoxContainer.new()
	title_v.add_theme_constant_override("separation", -2)
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(title_v)
	_detail_title = _label("", f_title, 30, C_IVORY, 5)
	_detail_title.name = "TalentDetailTitle"
	_detail_title.add_theme_color_override("font_shadow_color", Color(0.45, 0.05, 0.08, 0.55))
	_detail_title.add_theme_constant_override("shadow_offset_y", 2)
	title_v.add_child(_detail_title)
	_detail_kind = _label("", f_caps_med, 11, C_GOLD, 3)
	_detail_kind.name = "TalentDetailKind"
	title_v.add_child(_detail_kind)
	var level_v := VBoxContainer.new()
	level_v.alignment = BoxContainer.ALIGNMENT_CENTER
	level_v.add_theme_constant_override("separation", -2)
	level_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(level_v)
	level_v.add_child(_label("Lv.", f_caps_med, 11, C_MUTED, 3, HORIZONTAL_ALIGNMENT_RIGHT))
	_detail_level = _label("1", f_title, 26, C_GOLD, 4, HORIZONTAL_ALIGNMENT_RIGHT)
	_detail_level.name = "TalentDetailLevel"
	level_v.add_child(_detail_level)

	var rule1 := ColorRect.new()
	rule1.color = Color(0.80, 0.58, 0.38, 0.26)
	rule1.custom_minimum_size = Vector2(0, 1)
	rule1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rule1)

	# ABOUT / DETAILS tab buttons.
	var tab_row := HBoxContainer.new()
	tab_row.name = "DetailTabs"
	tab_row.add_theme_constant_override("separation", 6)
	tab_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tab_row)
	for tid in ["about", "details"]:
		var b := Button.new()
		b.name = "DetailTab_%s" % str(tid)
		b.text = str(tid).to_upper()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(104, 32)
		b.add_theme_font_override("font", f_caps_med)
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(_set_detail_tab.bind(str(tid)))
		tab_row.add_child(b)
		_detail_tab_buttons.append(b)

	# ABOUT box: short promise, flavor line and a paragraph of lore.
	_detail_about_box = VBoxContainer.new()
	_detail_about_box.name = "DetailAbout"
	_detail_about_box.add_theme_constant_override("separation", 6)
	_detail_about_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_detail_about_box)
	_detail_about_header = _label("", f_caps_med, 12, C_GOLD, 3)
	_detail_about_header.name = "AboutHeader"
	_detail_about_box.add_child(_detail_about_header)
	_detail_about_desc = _label("", f_body, 20, C_IVORY, 3)
	_detail_about_desc.name = "AboutDesc"
	_detail_about_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_about_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_about_box.add_child(_detail_about_desc)
	_detail_flavor = _label("", f_body_i, 18, Color(0.92, 0.66, 0.60, 0.96), 3)
	_detail_flavor.name = "AboutFlavor"
	_detail_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_flavor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_about_box.add_child(_detail_flavor)
	_detail_about_rule = ColorRect.new()
	_detail_about_rule.color = Color(0.80, 0.58, 0.38, 0.24)
	_detail_about_rule.custom_minimum_size = Vector2(0, 1)
	_detail_about_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_about_box.add_child(_detail_about_rule)
	_detail_about_header2 = _label("", f_caps_med, 12, C_GOLD, 3)
	_detail_about_header2.name = "AboutHeader2"
	_detail_about_box.add_child(_detail_about_header2)
	_detail_about_body = _label("", f_body, 18, Color(0.84, 0.78, 0.74, 0.96), 3)
	_detail_about_body.name = "AboutBody"
	_detail_about_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_about_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_about_box.add_child(_detail_about_body)

	# DETAILS box: per-rank effects and the current rank.
	_detail_details_box = VBoxContainer.new()
	_detail_details_box.name = "DetailDetails"
	_detail_details_box.add_theme_constant_override("separation", 6)
	_detail_details_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_details_box.visible = false
	v.add_child(_detail_details_box)
	_detail_details_header = _label("RANK EFFECTS", f_caps_med, 12, C_GOLD, 3)
	_detail_details_header.name = "DetailsHeader"
	_detail_details_box.add_child(_detail_details_header)
	for i in range(5):
		var line := _label("", f_body, 18, C_IVORY, 3)
		line.name = "DetailLine_%d" % i
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_detail_details_box.add_child(line)
		_detail_lines.append(line)
	_detail_details_rule = ColorRect.new()
	_detail_details_rule.color = Color(0.80, 0.58, 0.38, 0.24)
	_detail_details_rule.custom_minimum_size = Vector2(0, 1)
	_detail_details_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_details_box.add_child(_detail_details_rule)
	_detail_blood_line = _label("", f_caps_small, 10, C_MUTED, 3)
	_detail_blood_line.name = "DetailRankLine"
	_detail_details_box.add_child(_detail_blood_line)

	# Footer: spacing, cost + requirement row, and the upgrade status button.
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(spacer)
	var foot_rule := ColorRect.new()
	foot_rule.color = Color(0.80, 0.58, 0.38, 0.30)
	foot_rule.custom_minimum_size = Vector2(0, 1)
	foot_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(foot_rule)
	var cost_row := HBoxContainer.new()
	cost_row.add_theme_constant_override("separation", 10)
	cost_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cost_row)
	_detail_cost_blood = _label("", f_caps_med, 12, C_ROSE, 3)
	_detail_cost_blood.name = "TalentCostBlood"
	cost_row.add_child(_detail_cost_blood)
	var cost_sp := Control.new()
	cost_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_row.add_child(cost_sp)
	_detail_cost_level = _label("", f_caps_small, 10, C_MUTED, 3, HORIZONTAL_ALIGNMENT_RIGHT)
	_detail_cost_level.name = "TalentCostLevel"
	_detail_cost_level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_row.add_child(_detail_cost_level)

	_detail_require_button = Button.new()
	_detail_require_button.name = "TalentUpgradeButton"
	_detail_require_button.focus_mode = Control.FOCUS_NONE
	_detail_require_button.disabled = true
	_detail_require_button.custom_minimum_size = Vector2(0, 40)
	_detail_require_button.add_theme_font_override("font", f_caps_med)
	_detail_require_button.add_theme_font_size_override("font_size", 12)
	_detail_require_button.add_theme_color_override("font_color", C_IVORY)
	_detail_require_button.add_theme_color_override("font_disabled_color", Color(0.90, 0.74, 0.54, 0.92))
	_detail_require_button.add_theme_stylebox_override("normal", _flat(Color(0.16, 0.052, 0.058, 0.92), Color(0.94, 0.68, 0.42, 0.80), 1, 2, 14, 8))
	_detail_require_button.add_theme_stylebox_override("hover", _flat(Color(0.22, 0.07, 0.075, 0.95), Color(0.98, 0.78, 0.50, 0.95), 1, 2, 14, 8))
	_detail_require_button.add_theme_stylebox_override("pressed", _flat(Color(0.26, 0.08, 0.085, 0.96), Color(1.0, 0.86, 0.60, 1.0), 1, 2, 14, 8))
	_detail_require_button.add_theme_stylebox_override("disabled", _flat(Color(0.10, 0.050, 0.058, 0.86), Color(0.70, 0.52, 0.36, 0.52), 1, 2, 14, 8))
	_detail_require_button.mouse_filter = Control.MOUSE_FILTER_STOP
	v.add_child(_detail_require_button)

	_style_detail_tabs()
	_refresh_talent_detail_costs()


func _set_detail_tab(tab_id: String) -> void:
	if _detail_tab == tab_id:
		return
	_detail_tab = tab_id
	_style_detail_tabs()
	_play_ui("play_ui_hover")


func _style_detail_tabs() -> void:
	for i in range(_detail_tab_buttons.size()):
		var tab_id := "about" if i == 0 else "details"
		var active := tab_id == _detail_tab
		var b := _detail_tab_buttons[i]
		b.add_theme_color_override("font_color", C_GOLD if active else Color(0.74, 0.67, 0.62, 0.86))
		b.add_theme_color_override("font_hover_color", Color(0.98, 0.90, 0.76))
		b.add_theme_color_override("font_pressed_color", C_GOLD)
		var norm := _flat(Color(0.14, 0.055, 0.062, 0.90) if active else Color(0.052, 0.036, 0.046, 0.55),
			Color(0.90, 0.66, 0.42, 0.75) if active else Color(0.42, 0.34, 0.30, 0.45), 1, 2, 14, 5)
		norm.border_width_bottom = 2 if active else 1
		b.add_theme_stylebox_override("normal", norm)
		var hov := _flat(Color(0.18, 0.070, 0.075, 0.92), Color(0.86, 0.64, 0.42, 0.70), 1, 2, 14, 5)
		hov.border_width_bottom = 2
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", hov)
	if _detail_about_box != null:
		_detail_about_box.visible = _detail_tab == "about"
	if _detail_details_box != null:
		_detail_details_box.visible = _detail_tab == "details"


## Fills the detail panel from the selected talent and the live soul level / blood.
func _refresh_talent_detail_costs() -> void:
	if _detail_level != null:
		_detail_level.text = str(_level)
	if _selected_talent < 0 or _selected_talent >= TALENTS.size():
		return
	var info: Dictionary = TALENTS[_selected_talent]
	var cost := int(info["cost"])
	var requires := int(info["requires"])
	if _detail_title != null:
		_detail_title.text = str(info["name"])
	if _detail_kind != null:
		_detail_kind.text = str(info["kind"]).to_upper()
	var about_header := str(info["about_header"])
	var about_header2 := str(info["about_header2"])
	var about_body := str(info["about_body"])
	var flavor := str(info["flavor"])
	if _detail_about_header != null:
		_detail_about_header.text = about_header.to_upper()
		_detail_about_header.visible = about_header != ""
	if _detail_about_desc != null:
		_detail_about_desc.text = str(info["desc"])
	if _detail_flavor != null:
		_detail_flavor.text = "“%s”" % flavor
		_detail_flavor.visible = flavor != ""
	if _detail_about_header2 != null:
		_detail_about_header2.text = about_header2.to_upper()
		_detail_about_header2.visible = about_header2 != ""
	if _detail_about_body != null:
		_detail_about_body.text = about_body
		_detail_about_body.visible = about_body != ""
	if _detail_about_rule != null:
		_detail_about_rule.visible = about_header2 != "" or about_body != ""
	var is_basic := str(info["id"]) == "basic"
	if _detail_details_header != null:
		_detail_details_header.text = "RANK EFFECTS  ·  %d / %d" % [int(info["rank"]), int(info["max_rank"])]
		# Hunter's Strike's DETAILS tab lists only the five strike damage
		# percentages, so the rank-effects heading and footer are hidden.
		_detail_details_header.visible = not is_basic
	var lines: Array = info["details"]
	if is_basic:
		lines = _hunter_strike_detail_lines()
	for i in range(_detail_lines.size()):
		var line := _detail_lines[i]
		if i < lines.size():
			line.text = ("" if is_basic else "◆   ") + str(lines[i])
			line.visible = true
		else:
			line.text = ""
			line.visible = false
	if _detail_details_rule != null:
		_detail_details_rule.visible = not is_basic
	if _detail_cost_blood != null:
		_detail_cost_blood.text = "◆  %d BLOOD" % cost
	if _detail_cost_level != null:
		_detail_cost_level.text = "REQUIRES LEVEL %d" % requires
	if _detail_blood_line != null:
		_detail_blood_line.text = "CURRENT RANK  %d / %d" % [int(info["rank"]), int(info["max_rank"])]
		_detail_blood_line.visible = not is_basic
	if _detail_require_button != null:
		if _level < requires:
			_detail_require_button.text = "LOCKED  ·  REQUIRES LEVEL %d" % requires
		elif _blood < cost:
			_detail_require_button.text = "COST  ·  %d BLOOD" % cost
		else:
			_detail_require_button.text = "UPGRADE  ·  %d BLOOD" % cost


## Builds Hunter's Strike's DETAILS lines from the live five-hit attack table:
## each strike's share of the full chain shown as a damage percentage.
func _hunter_strike_detail_lines() -> Array:
	var total := 0.0
	for i in range(HunterPlayer.ATTACKS.size()):
		total += HunterPlayer.strike_damage_at(PlayerStats.REFERENCE_ATK, i + 1)
	if total <= 0.0:
		return []
	var suffixes := ["1st", "2nd", "3rd", "4th", "5th"]
	var out: Array = []
	for i in range(HunterPlayer.ATTACKS.size()):
		var pct := HunterPlayer.strike_damage_at(PlayerStats.REFERENCE_ATK, i + 1) / total * 100.0
		out.append("%s strike  DMG %.2f%%" % [suffixes[mini(i, suffixes.size() - 1)], pct])
	return out


func _select_talent(index: int, silent: bool = false) -> void:
	if TALENTS.is_empty():
		return
	var count := TALENTS.size()
	var next := ((index % count) + count) % count
	if next == _selected_talent:
		return
	_selected_talent = next
	_detail_clear_selection = false
	if _talent_arc != null:
		_talent_arc.set_selected(next)
	if _detail_open:
		_refresh_talent_detail_costs()
	if not silent:
		_play_ui("play_talent_hover")


func _cycle_talent(step: int) -> void:
	if TALENTS.is_empty():
		return
	if _selected_talent < 0:
		_select_talent(0 if step > 0 else TALENTS.size() - 1)
	else:
		_select_talent(_selected_talent + step)


func _on_talent_node_clicked(index: int) -> void:
	if not _open or _active_tab != 3:
		return
	if index < 0 or index >= TALENTS.size():
		return
	_play_ui("play_talent_hit")
	if _detail_open and _selected_talent == index:
		_close_talent_detail()
		return
	_selected_talent = index
	_detail_tab = "about"
	_style_detail_tabs()
	_refresh_talent_detail_costs()
	_detail_open = true
	_detail_clear_selection = false
	if _detail_holder != null:
		_detail_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	if _talent_arc != null:
		_talent_arc.set_selected(index)


func _on_talent_background_clicked() -> void:
	if not _open or _active_tab != 3:
		return
	if _detail_open:
		_close_talent_detail()


func _on_talent_node_hovered(index: int) -> void:
	if not _open or _active_tab != 3:
		return
	if index != _hovered_talent:
		_hovered_talent = index
		if index >= 0:
			_play_ui("play_talent_hover")


func _close_talent_detail(immediate: bool = false) -> void:
	_detail_open = false
	if _detail_holder != null:
		_detail_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if immediate:
		_detail_clear_selection = false
		_detail_t = 0.0
		if _detail_holder != null:
			_detail_holder.visible = false
			_detail_holder.modulate.a = 0.0
			_detail_holder.offset_left = -462.0
			_detail_holder.offset_right = -34.0
		if _talent_arc != null:
			_talent_arc.set_expand(0.0)
		_selected_talent = -1
		if _talent_arc != null:
			_talent_arc.set_selected(-1)
	else:
		# The medallion stays highlighted while the panel slides out; the
		# selection clears once the collapse animation settles.
		_detail_clear_selection = true


func _update_talent_detail_anim(delta: float) -> void:
	if _detail_holder == null:
		return
	var target := 1.0 if _detail_open else 0.0
	if absf(_detail_t - target) > 0.0005:
		var k := 1.0 - exp(-13.0 * delta)
		_detail_t = lerpf(_detail_t, target, k)
		if absf(_detail_t - target) < 0.004:
			_detail_t = target
	var e := _detail_t * _detail_t * (3.0 - 2.0 * _detail_t)
	if _detail_t > 0.002:
		_detail_holder.visible = true
		_detail_holder.modulate.a = e
		var slide := (1.0 - e) * 442.0
		_detail_holder.offset_left = -462.0 + slide
		_detail_holder.offset_right = -34.0 + slide
	else:
		if _detail_holder.visible or _detail_holder.modulate.a > 0.0:
			_detail_holder.visible = false
			_detail_holder.modulate.a = 0.0
			_detail_holder.offset_left = -462.0
			_detail_holder.offset_right = -34.0
		if not _detail_open and _detail_clear_selection and _selected_talent != -1:
			_selected_talent = -1
			_detail_clear_selection = false
			if _talent_arc != null:
				_talent_arc.set_selected(-1)
	if _talent_arc != null:
		_talent_arc.set_expand(e)


func _style_tabs() -> void:
	for i in range(_tab_buttons.size()):
		var active := i == _active_tab
		var btn := _tab_buttons[i]
		btn.add_theme_color_override("font_color", C_IVORY if active else Color(0.72, 0.66, 0.62, 0.82))
		btn.add_theme_stylebox_override("normal", _flat(Color(0.10, 0.048, 0.055, 0.78) if active else Color(0.06, 0.04, 0.055, 0.0),
			Color(0.82, 0.58, 0.38, 0.42) if active else Color(0, 0, 0, 0), 1 if active else 0, 2, 8, 4))
		var line := _tab_underlines[i]
		line.color = C_GOLD if active else Color(0, 0, 0, 0)


func _on_tab_pressed(i: int) -> void:
	if _open:
		select_tab(i)


func _on_tab_hover(i: int) -> void:
	if _open and i != _active_tab:
		_play_ui("play_ui_hover")


# ---------------------------------------------------------------------------
# Input: A/D or arrows switch tabs, W/S selects an attribute (or a memento inside the Switch view only), Esc/Tab/C closes
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _open:
		return
	# F2 (or the bound toggle_filter input) still flips the PSX filter while
	# the menu is open, so both the frozen world and the stage update live.
	if event.is_action_pressed("toggle_filter") and not event.is_echo():
		get_viewport().set_input_as_handled()
		var scene := get_tree().current_scene
		if scene != null and scene.has_method("_toggle_psx_filter"):
			scene.call("_toggle_psx_filter")
		set_filter_enabled(GameSettings.psx_filter)
		return
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var code := key.keycode if key.keycode != 0 else key.physical_keycode
	if _stat_sheet_open:
		# The stat sheet is modal: Esc / Tab / the character key close it first,
		# W / S (or Up / Down) select a stat row and Right / Left (or D / A)
		# expand / collapse its breakdown; Enter / Space toggles it too. Every
		# other key is swallowed so the page underneath stays put.
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("character_menu") or code == KEY_ESCAPE or code == KEY_TAB:
			_close_stat_sheet(false)
		else:
			match code:
				KEY_UP, KEY_W:
					_select_stat_sheet_row(_stat_sheet_selected - 1)
				KEY_DOWN, KEY_S:
					_select_stat_sheet_row(_stat_sheet_selected + 1)
				KEY_RIGHT, KEY_D:
					_set_stat_sheet_row_expanded(_stat_sheet_selected_key(), true)
				KEY_LEFT, KEY_A:
					_set_stat_sheet_row_expanded(_stat_sheet_selected_key(), false)
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					var selected_key := _stat_sheet_selected_key()
					if selected_key != "":
						_toggle_stat_sheet_row(selected_key)
		return
	if code == KEY_ESCAPE and _active_tab == 1 and _memento_mode != "detail":
		get_viewport().set_input_as_handled()
		_set_memento_mode("detail")
		return
	if event.is_action_pressed("character_menu") or code == KEY_ESCAPE or code == KEY_TAB:
		get_viewport().set_input_as_handled()
		close(false)
		return
	if _active_tab == 1 and _memento_mode == "art":
		# The full-art lightbox is modal: other keys are swallowed so the
		# memento cannot be equipped or switched while viewing the artwork.
		get_viewport().set_input_as_handled()
		return
	match code:
		KEY_LEFT, KEY_A:
			get_viewport().set_input_as_handled()
			select_tab((_active_tab - 1 + TABS.size()) % TABS.size())
		KEY_RIGHT, KEY_D:
			get_viewport().set_input_as_handled()
			select_tab((_active_tab + 1) % TABS.size())
		KEY_1, KEY_2, KEY_3, KEY_4:
			get_viewport().set_input_as_handled()
			select_tab(int(code - KEY_1))
		KEY_UP, KEY_W:
			get_viewport().set_input_as_handled()
			if _active_tab == 0:
				_select_stat(_selected_stat - 1)
			elif _active_tab == 1 and _memento_mode == "switch":
				_cycle_memento(-1)
			elif _active_tab == 3:
				_cycle_talent(-1)
			else:
				select_tab((_active_tab - 1 + TABS.size()) % TABS.size())
		KEY_DOWN, KEY_S:
			get_viewport().set_input_as_handled()
			if _active_tab == 0:
				_select_stat(_selected_stat + 1)
			elif _active_tab == 1 and _memento_mode == "switch":
				_cycle_memento(1)
			elif _active_tab == 3:
				_cycle_talent(1)
			else:
				select_tab((_active_tab + 1) % TABS.size())
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _active_tab == 1:
				get_viewport().set_input_as_handled()
				if _memento_mode == "ascend":
					_on_memento_ascend_confirm_pressed()
				else:
					_on_memento_action_pressed()
			elif _active_tab == 3:
				get_viewport().set_input_as_handled()
				if _selected_talent >= 0:
					_on_talent_node_clicked(_selected_talent)


func _play_ui(method: String) -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	var audio: Node = tree.get_first_node_in_group("game_audio")
	if audio == null:
		audio = tree.root.get_node_or_null("Audio")
	if audio != null and audio.has_method(method):
		audio.call(method)
