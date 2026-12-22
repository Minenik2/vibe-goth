class_name VitalityFrame
extends Control
## Top-left hunter vitality display: an ornate gothic medallion joined to a
## long framed bar, in the style of an engraved silver reliquary. A circular
## blood orb on the left holds the current vitality number, while the crimson
## bar fills the riveted channel to the right. Drawn entirely in code with
## layered dark metal, silver/bone engraving, feather fronds, scrolls and gems.

const FRAME_SIZE := Vector2(336.0, 102.0)
const CIRCLE_C := Vector2(54.0, 52.0)
const CIRCLE_R := 38.0
const BAR_OUTER := Rect2(70.0, 35.0, 256.0, 33.0)
const BAR_TRACK := Rect2(84.0, 43.0, 232.0, 17.0)

const C_BLACK := Color(0.018, 0.014, 0.024, 0.96)
const C_DARK := Color(0.085, 0.080, 0.100, 0.98)
const C_STEEL := Color(0.42, 0.40, 0.42, 0.96)
const C_SILVER := Color(0.72, 0.69, 0.66, 0.96)
const C_BRIGHT := Color(0.95, 0.91, 0.84, 0.98)
const C_VEIN := Color(0.72, 0.68, 0.60, 0.62)
const C_BLOOD := Color(0.68, 0.11, 0.14, 0.98)
const C_BLOOD_LOW := Color(0.95, 0.24, 0.17, 0.98)

var f_title: Font
var f_caps: Font

## State mirrored from GameHUD.
var ratio := 1.0
var hp_now := 100.0
var max_hp := 100.0
var low := false

var _t := 0.0
var _flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func set_state(p_ratio: float, p_hp: float, p_max_hp: float) -> void:
	var prev := ratio
	ratio = clampf(p_ratio, 0.0, 1.0)
	hp_now = maxf(p_hp, 0.0)
	max_hp = maxf(p_max_hp, 1.0)
	low = ratio <= 0.30
	if ratio < prev - 0.001:
		_flash = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 3.4)
	queue_redraw()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	var c := CIRCLE_C
	var pulse := 0.5 + 0.5 * sin(_t * 6.0)
	var flash := _flash

	# Soft dark backing so the engraving reads against bright scenery.
	for i in range(3):
		var grow := float(2 - i) * 2.5
		draw_circle(c, 43.0 + grow, Color(0.0, 0.0, 0.0, 0.10))
	draw_rect(Rect2(BAR_OUTER.position - Vector2(4.0, 4.0), BAR_OUTER.size + Vector2(8.0, 8.0)), Color(0.0, 0.0, 0.0, 0.28))

	_draw_fronds()
	_draw_crest()
	_draw_bar_frame(flash)
	_draw_bar_fill(pulse, flash)
	_draw_medallion(pulse, flash)


func _draw_fronds() -> void:
	var fill := Color(0.10, 0.095, 0.11, 0.96)
	# Upper feather fan sweeping right above the bar.
	_leaf(Vector2(72.0, 34.0), Vector2(176.0, 19.0), 4.8, fill, C_SILVER, C_VEIN, -6.0)
	_leaf(Vector2(74.0, 29.0), Vector2(156.0, 6.0), 4.4, fill, C_SILVER, C_VEIN, -3.5)
	_leaf(Vector2(76.0, 39.0), Vector2(142.0, 21.0), 4.0, fill, C_SILVER, C_VEIN, -3.0)
	_leaf(Vector2(70.0, 27.0), Vector2(124.0, 9.0), 3.6, fill, C_SILVER, C_VEIN, -2.2)
	_leaf(Vector2(82.0, 42.0), Vector2(186.0, 31.0), 3.8, fill, C_SILVER, C_VEIN, -2.0)
	# Lower feather fan beneath the bar.
	_leaf(Vector2(76.0, 76.0), Vector2(154.0, 94.0), 4.6, fill, C_SILVER, C_VEIN, 3.5)
	_leaf(Vector2(80.0, 74.0), Vector2(136.0, 97.0), 4.2, fill, C_SILVER, C_VEIN, 3.0)
	_leaf(Vector2(72.0, 80.0), Vector2(116.0, 98.0), 3.8, fill, C_SILVER, C_VEIN, 2.0)
	_leaf(Vector2(82.0, 70.0), Vector2(164.0, 80.0), 3.8, fill, C_SILVER, C_VEIN, 2.0)
	# Small scrolls tucked against the rim.
	_scroll(Vector2(73.0, 24.0), 7.5, 1.8, 0.4, 4.4, C_SILVER, 1.4, 18)
	_scroll(Vector2(72.0, 84.0), 7.5, 1.8, -0.4, -4.4, C_SILVER, 1.4, 18)


func _draw_crest() -> void:
	var c := CIRCLE_C
	var fill := Color(0.10, 0.095, 0.11, 0.96)
	# Crown of leaves above the medallion.
	_leaf(Vector2(c.x, c.y - 34.0), Vector2(c.x, 2.0), 5.5, fill, C_BRIGHT, C_VEIN, 0.0)
	_leaf(Vector2(c.x - 9.0, c.y - 33.0), Vector2(c.x - 24.0, 7.0), 4.2, fill, C_SILVER, C_VEIN, 0.0)
	_leaf(Vector2(c.x + 9.0, c.y - 33.0), Vector2(c.x + 24.0, 7.0), 4.2, fill, C_SILVER, C_VEIN, 0.0)
	_scroll(Vector2(c.x - 13.0, c.y - 33.0), 8.0, 2.0, 0.6, 4.6, C_SILVER, 1.5, 20)
	_scroll(Vector2(c.x + 13.0, c.y - 33.0), 8.0, 2.0, PI - 0.6, PI - 4.6, C_SILVER, 1.5, 20)
	_gem(Vector2(c.x - 8.0, c.y - 26.0), 2.8, Color(0.10, 0.03, 0.035, 0.98), C_BRIGHT)
	_gem(Vector2(c.x + 8.0, c.y - 26.0), 2.8, Color(0.10, 0.03, 0.035, 0.98), C_BRIGHT)

	# Left horn, leaves and scrolls.
	_gem(Vector2(7.0, c.y), 5.5, Color(0.10, 0.03, 0.035, 0.98), C_BRIGHT)
	_stud(Vector2(7.0, c.y), 1.8, Color(1.0, 0.74, 0.58, 0.95))
	_metal_line(Vector2(12.0, c.y), Vector2(c.x - 32.0, c.y), C_SILVER, 2.2)
	_leaf(Vector2(c.x - 25.0, c.y - 22.0), Vector2(15.0, 21.0), 4.2, fill, C_SILVER, C_VEIN, -1.4)
	_leaf(Vector2(c.x - 29.0, c.y - 14.0), Vector2(9.0, 34.0), 3.6, fill, C_SILVER, C_VEIN, -1.0)
	_leaf(Vector2(c.x - 25.0, c.y + 24.0), Vector2(14.0, 85.0), 4.2, fill, C_SILVER, C_VEIN, 1.4)
	_leaf(Vector2(c.x - 28.0, c.y + 14.0), Vector2(8.0, 72.0), 3.6, fill, C_SILVER, C_VEIN, 1.0)
	_scroll(Vector2(c.x - 26.0, c.y - 25.0), 7.5, 1.8, 2.4, 5.2, C_SILVER, 1.4, 16)
	_scroll(Vector2(c.x - 26.0, c.y + 25.0), 7.5, 1.8, -2.4, -5.2, C_SILVER, 1.4, 16)

	# Pendant drop beneath the medallion.
	_leaf(Vector2(c.x, c.y + 34.0), Vector2(c.x, FRAME_SIZE.y - 2.0), 5.6, fill, C_BRIGHT, C_VEIN, 0.0)
	_leaf(Vector2(c.x - 7.0, c.y + 33.0), Vector2(c.x - 20.0, FRAME_SIZE.y - 6.0), 4.0, fill, C_SILVER, C_VEIN, 0.0)
	_leaf(Vector2(c.x + 7.0, c.y + 33.0), Vector2(c.x + 20.0, FRAME_SIZE.y - 6.0), 4.0, fill, C_SILVER, C_VEIN, 0.0)
	_scroll(Vector2(c.x - 14.0, c.y + 33.0), 7.5, 1.8, -0.6, -4.4, C_SILVER, 1.4, 18)
	_scroll(Vector2(c.x + 14.0, c.y + 33.0), 7.5, 1.8, PI + 0.6, PI + 4.4, C_SILVER, 1.4, 18)
	_gem(Vector2(c.x - 8.0, c.y + 28.0), 2.6, Color(0.10, 0.03, 0.035, 0.98), C_BRIGHT)
	_gem(Vector2(c.x + 8.0, c.y + 28.0), 2.6, Color(0.10, 0.03, 0.035, 0.98), C_BRIGHT)


func _draw_bar_frame(flash: float) -> void:
	var outer := BAR_OUTER
	var mid_y := outer.position.y + outer.size.y * 0.5
	# Outer dark metal frame with silver bevels.
	_box(outer, C_DARK, C_STEEL, 2, 3)
	_box(Rect2(outer.position + Vector2(2.5, 2.5), outer.size - Vector2(5.0, 5.0)), Color(0.04, 0.035, 0.05, 0.96), C_SILVER, 1, 2)
	# Deep channel bezel around the recessed track.
	_box(Rect2(BAR_TRACK.position - Vector2(2.5, 2.5), BAR_TRACK.size + Vector2(5.0, 5.0)), C_BLACK, C_STEEL, 1, 1)

	# Engraved bead rail along the top and bottom of the frame.
	var x0 := 98.0
	var x1 := outer.position.x + outer.size.x - 12.0
	var step := 8.0
	var n := int((x1 - x0) / step)
	for i in range(n + 1):
		var x := x0 + float(i) * step
		var bright := i % 2 == 0
		var col := C_BRIGHT if bright else Color(0.72, 0.68, 0.64, 0.62)
		_gem(Vector2(x, outer.position.y + 2.6), 1.5, Color(0.14, 0.12, 0.14, 0.92), col)
		_gem(Vector2(x, outer.position.y + outer.size.y - 2.6), 1.5, Color(0.14, 0.12, 0.14, 0.92), col)

	# Right end ornament: scroll curls, a spear leaf and a gem cap.
	var cap_x := outer.position.x + outer.size.x - 1.0
	_scroll(Vector2(cap_x - 8.0, mid_y - 13.5), 5.8, 1.4, -2.4, 1.2, C_SILVER, 1.4, 16)
	_scroll(Vector2(cap_x - 8.0, mid_y + 13.5), 5.8, 1.4, 2.4, -1.2, C_SILVER, 1.4, 16)
	_leaf(Vector2(cap_x - 1.0, mid_y), Vector2(cap_x + 9.0, mid_y), 4.6, C_DARK, C_SILVER, C_STEEL, 0.0)
	_gem(Vector2(cap_x - 1.0, mid_y), 7.2, Color(0.10, 0.03, 0.035, 0.98), C_BRIGHT)
	_stud(Vector2(cap_x - 1.0, mid_y), 2.2, Color(1.0, 0.72, 0.56, 0.95))

	# Damage flash along the frame.
	if flash > 0.0:
		_box(outer, Color(1.0, 0.4, 0.32, 0.10 * flash), Color(1.0, 0.5, 0.4, 0.7 * flash), 2, 3)


func _draw_bar_fill(pulse: float, flash: float) -> void:
	var tr := BAR_TRACK
	# Recessed dark glass.
	draw_rect(tr, Color(0.018, 0.012, 0.022, 0.98), true)
	draw_line(tr.position + Vector2(1.0, 1.0), tr.position + Vector2(tr.size.x - 1.0, 1.0), Color(0.0, 0.0, 0.0, 0.75), 2.0)
	draw_line(tr.position + Vector2(1.0, tr.size.y - 1.0), tr.position + Vector2(tr.size.x - 1.0, tr.size.y - 1.0), Color(0.45, 0.40, 0.38, 0.22), 1.0)

	var inner := Rect2(tr.position + Vector2(1.5, 1.5), tr.size - Vector2(3.0, 3.0))
	var w := inner.size.x * ratio
	if ratio > 0.0005 and w > 0.5:
		var base := C_BLOOD
		if low:
			base = C_BLOOD_LOW.lerp(Color(1.0, 0.42, 0.28, 0.98), 0.18 + 0.28 * pulse)
		var fill_r := Rect2(inner.position, Vector2(w, inner.size.y))
		# Warm glow beneath the fill.
		draw_rect(Rect2(inner.position - Vector2(2.0, 2.0), Vector2(w + 4.0, inner.size.y + 4.0)), Color(base.r, 0.18, 0.14, 0.16 + (0.14 * pulse if low else 0.0)))
		draw_rect(fill_r, base)
		# Top gloss, bottom shade and a slow travelling sheen.
		draw_rect(Rect2(inner.position, Vector2(w, inner.size.y * 0.42)), Color(1.0, 0.58, 0.48, 0.26))
		draw_rect(Rect2(inner.position + Vector2(0.0, inner.size.y * 0.68), Vector2(w, inner.size.y * 0.32)), Color(0.16, 0.01, 0.02, 0.42))
		if not low:
			var sheen_t := fmod(_t * 0.33, 1.0)
			var sheen_x := inner.position.x - 28.0 + (inner.size.x + 56.0) * sheen_t
			var sheen_l := maxf(inner.position.x, sheen_x)
			var sheen_r := minf(inner.position.x + w, sheen_x + 22.0)
			if sheen_r > sheen_l:
				draw_rect(Rect2(Vector2(sheen_l, inner.position.y), Vector2(sheen_r - sheen_l, inner.size.y)), Color(1.0, 0.86, 0.74, 0.10))
		if flash > 0.0:
			draw_rect(fill_r, Color(1.0, 0.72, 0.62, 0.34 * flash))
		# Bright leading edge while the bar is not full.
		if ratio < 0.999:
			var lx := inner.position.x + w
			draw_line(Vector2(lx, inner.position.y), Vector2(lx, inner.position.y + inner.size.y), Color(1.0, 0.78, 0.64, 0.85), 1.6, true)

	# Quarter tick marks etched over the channel.
	for k in range(1, 4):
		var tx := tr.position.x + tr.size.x * float(k) / 4.0
		draw_line(Vector2(tx, tr.position.y + 1.0), Vector2(tx, tr.position.y + tr.size.y - 1.0), Color(0.0, 0.0, 0.0, 0.38), 1.2, true)
		draw_line(Vector2(tx + 1.0, tr.position.y + 2.0), Vector2(tx + 1.0, tr.position.y + tr.size.y - 2.0), Color(0.86, 0.80, 0.72, 0.10), 1.0, true)


func _draw_medallion(pulse: float, flash: float) -> void:
	var c := CIRCLE_C
	var r := CIRCLE_R
	# Low-health crimson halo.
	if low:
		for i in range(3):
			draw_circle(c, r + 1.5 + float(i) * 2.5, Color(0.95, 0.18, 0.12, 0.07 + 0.05 * pulse))
	# Outer metal body and rings.
	draw_circle(c, r + 1.5, Color(0.0, 0.0, 0.0, 0.45))
	draw_circle(c, r, C_DARK)
	draw_arc(c, r, 0.0, TAU, 72, C_STEEL, 2.8, true)
	draw_arc(c, r - 1.8, 0.0, TAU, 72, C_BRIGHT, 1.3, true)
	draw_arc(c, r - 4.8, 0.0, TAU, 72, Color(0.0, 0.0, 0.0, 0.65), 2.2, true)
	draw_arc(c, r - 6.6, 0.0, TAU, 72, C_SILVER, 1.1, true)
	# Engraved bead ring.
	for k in range(24):
		var a := TAU * float(k) / 24.0 + 0.13
		var p := c + Vector2(cos(a), sin(a)) * (r - 4.0)
		var major := k % 3 == 0
		draw_circle(p, 1.6 if major else 0.95, C_BRIGHT if major else Color(0.72, 0.68, 0.64, 0.72))
	# Cardinal gems around the bezel.
	for k in range(8):
		var a2 := -PI * 0.5 + TAU * float(k) / 8.0
		var p2 := c + Vector2(cos(a2), sin(a2)) * (r - 0.8)
		_gem(p2, 4.0 if k % 2 == 0 else 2.8, Color(0.12, 0.10, 0.12, 0.98), C_SILVER)
	# Dark inner bezel and the blood orb.
	draw_circle(c, 29.5, Color(0.0, 0.0, 0.0, 0.85))
	draw_circle(c, 28.0, Color(0.05, 0.01, 0.02, 0.98))
	draw_circle(c, 25.5, Color(0.20, 0.02, 0.045, 0.98))
	draw_circle(c, 21.5, Color(0.34, 0.03, 0.06, 0.92))
	var glow := 0.22 + (0.22 * pulse if low else 0.0) + 0.15 * flash
	draw_circle(c + Vector2(-7.0, -8.0), 9.5, Color(0.95, 0.26, 0.22, glow))
	draw_circle(c + Vector2(-7.0, -8.0), 4.4, Color(1.0, 0.58, 0.48, 0.20 + (0.25 * pulse if low else 0.0)))
	draw_arc(c, 27.0, 0.0, TAU, 56, C_STEEL, 2.0, true)
	draw_arc(c, 25.5, 0.0, TAU, 56, C_BRIGHT, 1.0, true)
	if flash > 0.0:
		draw_circle(c, r, Color(1.0, 0.42, 0.34, 0.12 * flash))


# ---------------------------------------------------------------------------
# Ornament helpers
# ---------------------------------------------------------------------------

func _box(rect: Rect2, bg: Color, border: Color, bw: int = 1, radius: int = 2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	draw_style_box(sb, rect)


func _metal_line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	draw_line(a + Vector2(0.0, 1.2), b + Vector2(0.0, 1.2), Color(0.0, 0.0, 0.0, 0.55), w + 1.4, true)
	draw_line(a, b, col, w, true)


func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var u := 1.0 - t
		pts.append(p0 * (u * u) + p1 * (2.0 * u * t) + p2 * (t * t))
	return pts


func _leaf(base: Vector2, tip: Vector2, half_w: float, fill: Color, edge: Color, vein: Color, curve: float = 0.0) -> void:
	var d := tip - base
	var length := d.length()
	if length < 0.01:
		return
	var dir := d / length
	var n := Vector2(-dir.y, dir.x)
	var bow := n * curve
	var c1 := base + dir * (length * 0.42) + n * half_w + bow
	var c2 := base + dir * (length * 0.58) - n * half_w * 0.85 + bow
	var upper := _bezier(base, c1, tip, 10)
	var lower := _bezier(tip, c2, base, 10)
	var poly := PackedVector2Array()
	for p in upper:
		poly.append(p)
	for i in range(1, lower.size()):
		poly.append(lower[i])
	var shadow := PackedVector2Array()
	for p in poly:
		shadow.append(p + Vector2(1.2, 1.8))
	draw_colored_polygon(shadow, Color(0.0, 0.0, 0.0, 0.45))
	draw_colored_polygon(poly, fill)
	var outline := poly.duplicate()
	outline.append(poly[0])
	draw_polyline(outline, edge, 1.3, true)
	# Central vein following the curve of the leaf.
	var vein_pts := _bezier(base, base + dir * (length * 0.5) + bow, tip, 8)
	draw_polyline(vein_pts, vein, 1.0, true)


func _scroll(center: Vector2, r_start: float, r_end: float, a0: float, a1: float, col: Color, w: float = 1.5, steps: int = 20) -> void:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var a := lerpf(a0, a1, t)
		var r := lerpf(r_start, r_end, t)
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.55), w + 1.5, true)
	draw_polyline(pts, col, w, true)


func _gem(pos: Vector2, r: float, fill: Color, edge: Color) -> void:
	var pts := PackedVector2Array([
		pos + Vector2(0.0, -r), pos + Vector2(r * 0.72, 0.0),
		pos + Vector2(0.0, r), pos + Vector2(-r * 0.72, 0.0),
	])
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(0.9, 1.4))
	draw_colored_polygon(sh, Color(0.0, 0.0, 0.0, 0.5))
	draw_colored_polygon(pts, fill)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), edge, 1.1, true)


func _stud(pos: Vector2, r: float, col: Color) -> void:
	draw_circle(pos + Vector2(0.0, 1.0), r + 0.9, Color(0.0, 0.0, 0.0, 0.55))
	draw_circle(pos, r, col)
	draw_circle(pos + Vector2(-r * 0.3, -r * 0.35), r * 0.4, Color(1.0, 1.0, 1.0, 0.45))
