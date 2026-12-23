class_name TalentArc
extends Control
## The Talents page's curved constellation of skill medallions. Four large
## circular talent nodes ride a gothic crescent fan beneath the overhead
## hunter, connected by decorative chains of small star-nodes — echoing the
## reference layout: no side panels, just the arc and its emblems.
##
## Clicking a medallion emits `node_clicked(index)`; the character menu then
## expands its detail panel and eases `expand_amount` toward 1 so the arc
## slides left and trades its name captions for compact rank pills. Clicking
## empty space emits `background_clicked`.

signal node_clicked(index: int)
signal background_clicked
signal node_hovered(index: int)

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_SILVER := Color(0.74, 0.72, 0.82)
const C_DARK := Color(0.055, 0.052, 0.125)
const C_INK := Color(0.10, 0.09, 0.16)

const MAIN_ANGLES_DEG: Array[float] = [142.0, 116.0, 64.0, 38.0]
const NODE_RADIUS := 46.0

var talent_data: Array = []
var f_title: Font
var f_caps: Font
var f_caps_small: Font
var f_body_i: Font

## -1 when the overview is showing; otherwise the expanded talent's index.
var selected_index := -1
## 0 = full curve overview, 1 = shifted left to make room for the detail panel.
var expand_amount := 0.0

var _hover_index := -1
var _t := 0.0
var _caption_style: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)
	_caption_style = StyleBoxFlat.new()
	_caption_style.bg_color = Color(0.028, 0.024, 0.062, 0.62)
	_caption_style.set_border_width_all(1)
	_caption_style.set_corner_radius_all(10)


func set_talent_data(data: Array, title_font: Font, caps_font: Font, caps_small_font: Font, body_i_font: Font) -> void:
	talent_data = data
	f_title = title_font
	f_caps = caps_font
	f_caps_small = caps_small_font
	f_body_i = body_i_font
	queue_redraw()


func set_selected(index: int) -> void:
	selected_index = index
	queue_redraw()


func set_expand(amount: float) -> void:
	var next := clampf(amount, 0.0, 1.0)
	if absf(next - expand_amount) > 0.0005:
		expand_amount = next
		queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		if _hover_index != -1:
			_hover_index = -1
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			node_hovered.emit(-1)
			queue_redraw()


# ---------------------------------------------------------------------------
# Layout (also used by the automated tests for click positions)
# ---------------------------------------------------------------------------

func _arc_center() -> Vector2:
	var w := size.x if size.x > 1.0 else 1280.0
	var h := size.y if size.y > 1.0 else 634.0
	var cx := lerpf(w * 0.5, w * 0.36, expand_amount)
	var cy := lerpf(h * 0.10, h * 0.02, expand_amount)
	return Vector2(cx, cy)


func _arc_radius() -> float:
	var w := size.x if size.x > 1.0 else 1280.0
	var h := size.y if size.y > 1.0 else 634.0
	var base_r := minf(w * 0.335, h * 0.64)
	return lerpf(base_r, minf(base_r * 0.90, w * 0.275), expand_amount)


func _node_radius() -> float:
	return NODE_RADIUS * lerpf(1.0, 0.88, expand_amount)


func node_count() -> int:
	return talent_data.size()


func get_node_center(index: int) -> Vector2:
	if index < 0 or index >= MAIN_ANGLES_DEG.size():
		return Vector2.ZERO
	var c := _arc_center()
	var r := _arc_radius()
	var a := deg_to_rad(float(MAIN_ANGLES_DEG[index]))
	return c + Vector2(cos(a), sin(a)) * r


func node_at(local_pos: Vector2) -> int:
	var hit_r := _node_radius() + 18.0
	for i in range(mini(talent_data.size(), MAIN_ANGLES_DEG.size())):
		if local_pos.distance_to(get_node_center(i)) <= hit_r:
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var idx := node_at((event as InputEventMouseMotion).position)
		if idx != _hover_index:
			_hover_index = idx
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if idx >= 0 else Control.CURSOR_ARROW
			node_hovered.emit(idx)
			queue_redraw()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var idx := node_at(mb.position)
			if idx >= 0:
				node_clicked.emit(idx)
				accept_event()
			else:
				background_clicked.emit()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	if talent_data.is_empty():
		return
	var c := _arc_center()
	var r := _arc_radius()
	var nr := _node_radius()
	var a0 := deg_to_rad(158.0)
	var a1 := deg_to_rad(22.0)
	var pulse := 0.5 + 0.5 * sin(_t * 2.6)
	var selected_accent := C_GOLD
	if selected_index >= 0 and selected_index < talent_data.size():
		selected_accent = talent_data[selected_index].get("accent", C_GOLD)
	var ink_line := Color(0.88, 0.84, 0.93, 0.60)
	var gold_line := Color(0.86, 0.74, 0.52, 0.52)
	var deep := Color(0.045, 0.040, 0.105, 0.95)

	# ---- Soft outer aura behind the crescent --------------------------------
	for layer in range(5):
		var rr := r + 108.0 - float(layer) * 16.0
		draw_arc(c, rr, a0 - 0.03, a1 + 0.03, 72, Color(0.36, 0.38, 0.72, 0.030 + 0.012 * float(layer)), 22.0, true)

	# ---- Main crescent plate: dark gothic ink field --------------------------
	draw_colored_polygon(_band_poly(c, r - 98.0, r + 66.0, a0, a1, 64), Color(0.050, 0.048, 0.120, 0.76))
	draw_colored_polygon(_band_poly(c, r - 48.0, r + 54.0, a0, a1, 64), Color(0.078, 0.074, 0.172, 0.56))
	draw_colored_polygon(_band_poly(c, r - 90.0, r - 50.0, a0, a1, 64), Color(0.038, 0.035, 0.095, 0.84))

	# ---- Rose-window fan panes radiating through the band --------------------
	_draw_fan_panes(c, r, a0, a1, r - 46.0, r + 54.0)

	# ---- Gothic arcade along the inner gallery -------------------------------
	_draw_gothic_arcade(c, r, a0, a1)

	# ---- Inner spiked crescent silhouette (thorns facing the hollow) --------
	_draw_inner_thorns(c, r, a0, a1, deep, ink_line)

	# ---- Spiked outer crescent rim (gothic crockets) -------------------------
	_draw_spiked_rim(c, r, a0, a1, deep, ink_line)

	# ---- Filigree scrolls and barbed spurs at both arc ends ------------------
	_draw_end_flourish(c, r, -1, ink_line, gold_line)
	_draw_end_flourish(c, r, 1, ink_line, gold_line)

	# ---- Rosette pendants along the inner gallery ----------------------------
	for ang_deg in [129.0, 90.0, 51.0]:
		var rp := _at(c, deg_to_rad(float(ang_deg)), r - 70.0)
		_draw_rosette(rp, 12.5, 8, ink_line, Color(0.90, 0.86, 0.80, 0.88), gold_line)

	# ---- Constellation chains of small nodes --------------------------------
	_draw_small_chain(c, r, [135.0, 129.5, 124.0], 0.745, 11.0, selected_accent, false)
	_draw_small_chain(c, r, [123.5, 118.5, 113.5], 0.60, 8.5, selected_accent, true)
	_draw_small_chain(c, r, [45.0, 50.5, 56.0], 0.745, 11.0, selected_accent, false)
	_draw_small_chain(c, r, [56.5, 61.5, 66.5], 0.60, 8.5, selected_accent, true)
	_draw_small_chain(c, r, [90.0, 90.0, 90.0], 0.78, 10.5, selected_accent, false, [0.0, -48.0, -96.0])
	# Fine rays from the central chain toward the arc hollow.
	for k in range(9):
		var ra := lerpf(deg_to_rad(108.0), deg_to_rad(72.0), float(k) / 8.0)
		var p0 := _at(c, ra, r * 0.24)
		var p1 := _at(c, ra, r * 0.36)
		draw_line(p0, p1, Color(0.72, 0.72, 0.90, 0.14), 1.0, true)

	# ---- Main talent medallions ---------------------------------------------
	for i in range(mini(talent_data.size(), MAIN_ANGLES_DEG.size())):
		var info: Dictionary = talent_data[i]
		var p := get_node_center(i)
		var accent: Color = info.get("accent", C_GOLD)
		var selected := i == selected_index
		var hovered := i == _hover_index
		_draw_medallion(p, nr, str(info.get("emblem", "blade")), accent, selected, hovered, pulse, info)

	for i in range(mini(talent_data.size(), MAIN_ANGLES_DEG.size())):
		var p2 := get_node_center(i)
		var accent2: Color = talent_data[i].get("accent", C_GOLD)
		_draw_node_caption(i, p2, nr, accent2)


func _at(c: Vector2, ang: float, rad: float) -> Vector2:
	return c + Vector2(cos(ang), sin(ang)) * rad


func _band_poly(c: Vector2, r_in: float, r_out: float, a_start: float, a_end: float, seg: int = 48) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(seg + 1):
		var a := lerpf(a_start, a_end, float(i) / float(seg))
		pts.append(_at(c, a, r_out))
	for i in range(seg + 1):
		var a2 := lerpf(a_end, a_start, float(i) / float(seg))
		pts.append(_at(c, a2, r_in))
	return pts


func _draw_fan_panes(c: Vector2, r: float, a0: float, a1: float, r_in: float, r_out: float) -> void:
	# Alternating stained-glass wedges like the spokes of a rose window.
	var panes := 28
	for k in range(panes):
		var aa := lerpf(a0, a1, float(k) / float(panes))
		var ab := lerpf(a0, a1, float(k + 1) / float(panes))
		if k % 2 == 0:
			draw_colored_polygon(_band_poly(c, r_in, r_out, aa, ab, 3), Color(0.78, 0.74, 0.92, 0.045))
		else:
			draw_colored_polygon(_band_poly(c, r_in, r_out, aa, ab, 3), Color(0.02, 0.018, 0.06, 0.13))
	for k in range(panes + 1):
		var ang := lerpf(a0, a1, float(k) / float(panes))
		var major := k % 4 == 0
		var line_col := Color(0.84, 0.80, 0.94, 0.34) if major else Color(0.74, 0.70, 0.90, 0.16)
		draw_line(_at(c, ang, r_in), _at(c, ang, r_out), line_col, 1.5 if major else 1.0, true)
		if major and k > 0 and k < panes:
			_diamond(_at(c, ang, r_out - 12.0), 3.0, Color(0.94, 0.86, 0.70, 0.55))
			_diamond(_at(c, ang, r_in + 12.0), 2.4, Color(0.82, 0.76, 0.92, 0.38))
	# Concentric tracery rails framing the panes.
	draw_arc(c, r_out, a0, a1, 64, Color(0.86, 0.82, 0.95, 0.42), 1.5, true)
	draw_arc(c, r_out - 1.0, a0, a1, 64, Color(0.30, 0.28, 0.50, 0.55), 1.0, true)
	draw_arc(c, r_in, a0, a1, 64, Color(0.80, 0.76, 0.94, 0.36), 1.2, true)


func _draw_gothic_arcade(c: Vector2, r: float, a0: float, a1: float) -> void:
	# A colonnade of pointed gothic arches along the inner gallery.
	var count := 22
	var r_base := r - 46.0
	var r_top := r - 86.0
	var arch_col := Color(0.86, 0.82, 0.95, 0.42)
	for k in range(count):
		var aa := lerpf(a0 + 0.06, a1 - 0.06, float(k) / float(count))
		var ab := lerpf(a0 + 0.06, a1 - 0.06, float(k + 1) / float(count))
		var am := (aa + ab) * 0.5
		var tip := _at(c, am, r_top - 8.0)
		var pts := PackedVector2Array([
			_at(c, aa, r_base),
			_at(c, lerpf(aa, am, 0.55), r_top + 4.0),
			_at(c, lerpf(aa, am, 0.88), r_top - 2.0),
			tip,
			_at(c, lerpf(am, ab, 0.12), r_top - 2.0),
			_at(c, lerpf(am, ab, 0.45), r_top + 4.0),
			_at(c, ab, r_base),
		])
		draw_polyline(pts, arch_col, 1.4, true)
		if k % 2 == 0:
			_diamond(_at(c, am, r_top + 17.0), 2.6, Color(0.92, 0.84, 0.68, 0.50))


func _draw_inner_thorns(c: Vector2, r: float, a0: float, a1: float, deep: Color, line_col: Color) -> void:
	# Small dark thorn teeth projecting from the inner rim toward the hunter.
	var base_r := r - 96.0
	var count := 17
	for k in range(count):
		var t := (float(k) + 0.5) / float(count)
		var ang := lerpf(a0 + 0.05, a1 - 0.05, t)
		var long_thorn := k % 2 == 0
		var length := 16.0 if long_thorn else 9.0
		var half := deg_to_rad(0.9 if long_thorn else 0.65)
		var p_l := _at(c, ang - half, base_r + 2.0)
		var p_r := _at(c, ang + half, base_r + 2.0)
		var tip := _at(c, ang, base_r - length)
		draw_colored_polygon(PackedVector2Array([p_l, tip, p_r]), deep)
		draw_polyline(PackedVector2Array([p_l, tip, p_r]), Color(line_col.r, line_col.g, line_col.b, 0.34), 1.0, true)


func _draw_spiked_rim(c: Vector2, r: float, a0: float, a1: float, deep: Color, line_col: Color) -> void:
	# Bold dark crescent rim crowned with alternating gothic crockets.
	var base_r := r + 62.0
	draw_colored_polygon(_band_poly(c, base_r - 8.0, base_r + 3.0, a0, a1, 64), deep)
	draw_arc(c, base_r + 3.0, a0, a1, 64, Color(line_col.r, line_col.g, line_col.b, 0.42), 1.3, true)
	draw_arc(c, base_r - 8.0, a0, a1, 64, Color(0.80, 0.76, 0.92, 0.24), 1.0, true)
	var count := 19
	for k in range(count):
		var t := (float(k) + 0.5) / float(count)
		var ang := lerpf(a0 + 0.035, a1 - 0.035, t)
		var long_spike := k % 2 == 0
		var length := 38.0 if long_spike else 21.0
		var half := deg_to_rad(1.30 if long_spike else 1.0)
		var p_l := _at(c, ang - half, base_r + 2.0)
		var p_r := _at(c, ang + half, base_r + 2.0)
		var mid_l := _at(c, ang - half * 1.45, base_r + length * 0.44)
		var mid_r := _at(c, ang + half * 1.45, base_r + length * 0.44)
		var tip := _at(c, ang, base_r + length)
		draw_colored_polygon(PackedVector2Array([p_l, mid_l, tip, mid_r, p_r]), deep)
		draw_polyline(PackedVector2Array([p_l, mid_l, tip, mid_r, p_r]),
			Color(line_col.r, line_col.g, line_col.b, 0.60 if long_spike else 0.42), 1.2, true)
		if long_spike:
			_diamond(_at(c, ang, base_r + 6.0), 3.0, Color(0.90, 0.82, 0.68, 0.50))


func _draw_scroll(origin: Vector2, scale: float, start_ang: float, turn_dir: float, line_col: Color, accent: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 36
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var ang := start_ang + turn_dir * t * TAU * 1.45
		var rad := scale * (0.16 + 2.4 * pow(1.0 - t, 1.25))
		pts.append(origin + Vector2(cos(ang), sin(ang)) * rad)
	draw_polyline(pts, Color(0.02, 0.015, 0.045, 0.80), 5.4, true)
	draw_polyline(pts, line_col, 2.1, true)
	draw_polyline(pts, Color(accent.r, accent.g, accent.b, 0.40), 0.9, true)


func _draw_end_flourish(c: Vector2, r: float, side: int, line_col: Color, accent: Color) -> void:
	# Wrought-iron curls, a barbed spur and a spear-leaf at an arc end.
	var base_ang := deg_to_rad(158.0) if side < 0 else deg_to_rad(22.0)
	var dir_in := float(side)
	var start := _at(c, base_ang + dir_in * 0.06, r + 52.0)
	var end := _at(c, base_ang - dir_in * 0.12, r + 94.0)
	var ctrl := _at(c, base_ang - dir_in * 0.02, r + 88.0)
	var stem := PackedVector2Array()
	for i in range(15):
		var t := float(i) / 14.0
		stem.append(start.lerp(ctrl, t).lerp(ctrl.lerp(end, t), t))
	draw_polyline(stem, Color(0.02, 0.015, 0.045, 0.80), 5.0, true)
	draw_polyline(stem, line_col, 2.0, true)
	# Little barbs / leaves curling off the spur.
	for k in range(3):
		var idx := 4 + k * 3
		var bpos := stem[idx]
		var bdir := (stem[idx + 1] - stem[idx - 1]).normalized()
		var nrm := Vector2(-bdir.y, bdir.x) * dir_in
		var leaf_tip := bpos + bdir * 10.0 + nrm * 13.0
		var leaf := PackedVector2Array([bpos - bdir * 5.0, leaf_tip, bpos + bdir * 5.0])
		draw_colored_polygon(leaf, Color(0.05, 0.045, 0.11, 0.92))
		draw_polyline(PackedVector2Array([leaf[0], leaf[1], leaf[2]]), Color(line_col.r, line_col.g, line_col.b, 0.58), 1.2, true)
	# Spiral filigree curls at the root of the rim.
	var curl_a := _at(c, base_ang + dir_in * 0.05, r + 24.0)
	_draw_scroll(curl_a, 10.5, base_ang + dir_in * PI * 0.5, dir_in * 1.0, line_col, accent)
	var curl_b := _at(c, base_ang - dir_in * 0.08, r - 30.0)
	_draw_scroll(curl_b, 7.5, base_ang - dir_in * PI * 0.5, -dir_in * 1.0, line_col, accent)
	# Long spear-leaf tucked into the outer rim.
	var leaf_a := _at(c, base_ang + dir_in * 0.06, r + 68.0)
	var leaf_tip2 := _at(c, base_ang - dir_in * 0.24, r + 96.0)
	var leaf_b := _at(c, base_ang - dir_in * 0.04, r + 66.0)
	draw_colored_polygon(PackedVector2Array([leaf_a, leaf_tip2, leaf_b]), Color(0.045, 0.04, 0.105, 0.95))
	draw_polyline(PackedVector2Array([leaf_a, leaf_tip2, leaf_b]), Color(line_col.r, line_col.g, line_col.b, 0.62), 1.3, true)


func _draw_rosette(p: Vector2, rad: float, petals: int, line_col: Color, fill_col: Color, accent: Color) -> void:
	draw_circle(p + Vector2(1.0, 1.5), rad + 2.4, Color(0.0, 0.0, 0.0, 0.50))
	draw_circle(p, rad + 1.6, Color(0.045, 0.040, 0.105, 0.96))
	draw_arc(p, rad + 1.2, 0.0, TAU, 28, line_col, 1.3, true)
	for k in range(petals):
		var a := float(k) * TAU / float(petals) + 0.2
		var dirv := Vector2(cos(a), sin(a))
		var pp := p + dirv * (rad * 0.58)
		draw_circle(pp, rad * 0.25, fill_col)
		draw_arc(pp, rad * 0.25, 0.0, TAU, 12, Color(line_col.r, line_col.g, line_col.b, 0.70), 1.0, true)
	draw_circle(p, rad * 0.28, fill_col)
	draw_circle(p, rad * 0.13, accent)


func _draw_small_chain(c: Vector2, r: float, angles_deg: Array, radius_frac: float, node_r: float, accent: Color, dark_set: bool, radii_offsets: Array = [0.0, 0.0, 0.0]) -> void:
	var pts: Array[Vector2] = []
	for k in range(angles_deg.size()):
		var a := deg_to_rad(float(angles_deg[k]))
		var rad := r * radius_frac + float(radii_offsets[k % radii_offsets.size()])
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	for k in range(pts.size() - 1):
		draw_line(pts[k] + Vector2(0.6, 1.0), pts[k + 1] + Vector2(0.6, 1.0), Color(0.0, 0.0, 0.0, 0.35), 2.0, true)
		draw_line(pts[k], pts[k + 1], Color(0.72, 0.70, 0.86, 0.50), 1.3, true)
	for k in range(pts.size()):
		var p := pts[k]
		draw_circle(p + Vector2(0.8, 1.2), node_r + 2.4, Color(0.0, 0.0, 0.0, 0.45))
		draw_circle(p, node_r + 2.0, Color(0.055, 0.052, 0.12, 0.95))
		draw_arc(p, node_r, 0.0, TAU, 24, Color(0.76, 0.73, 0.86, 0.72), 1.4, true)
		if dark_set:
			draw_circle(p, node_r - 3.4, Color(0.075, 0.070, 0.15, 0.95))
			draw_circle(p, maxf(node_r - 6.4, 1.6), Color(0.42, 0.40, 0.56, 0.85))
		else:
			draw_circle(p, node_r - 3.0, Color(0.90, 0.88, 0.84, 0.96))
			draw_circle(p + Vector2(-1.6, -1.8), maxf(node_r - 7.0, 1.2), Color(1.0, 0.98, 0.94, 0.96))
			draw_circle(p, maxf(node_r * 0.24, 1.4), Color(accent.r, accent.g, accent.b, 0.85))


func _draw_medallion_gear(p: Vector2, r: float, lit: float, accent: Color) -> void:
	# Dark gear-wheel ring with alternating teeth, echoing the rose-window
	# wheels in the ornament reference.
	draw_circle(p, r + 8.0, Color(0.035, 0.030, 0.085, 0.96))
	var teeth := 24
	for k in range(teeth):
		var a := float(k) * TAU / float(teeth)
		var w := TAU / float(teeth) * 0.30
		var r0 := r + 7.0
		var r1 := r + (15.5 if k % 2 == 0 else 12.0)
		var d0 := Vector2(cos(a - w), sin(a - w))
		var d1 := Vector2(cos(a - w * 0.72), sin(a - w * 0.72))
		var d2 := Vector2(cos(a + w * 0.72), sin(a + w * 0.72))
		var d3 := Vector2(cos(a + w), sin(a + w))
		var poly := PackedVector2Array([p + d0 * r0, p + d1 * r1, p + d2 * r1, p + d3 * r0])
		draw_colored_polygon(poly, Color(0.045, 0.040, 0.10, 0.96).lerp(Color(0.10, 0.085, 0.16, 0.97), 0.55 * lit))
		var edge := Color(0.82, 0.78, 0.92, 0.48).lerp(Color(1.0, 0.90, 0.68, 0.78), 0.6 * lit)
		draw_line(poly[0], poly[1], edge, 1.0, true)
		draw_line(poly[2], poly[3], edge, 1.0, true)


func _draw_medallion(p: Vector2, r: float, kind: String, accent: Color, selected: bool, hovered: bool, pulse: float, info: Dictionary) -> void:
	var lit := 1.0 if selected else (0.55 if hovered else 0.0)
	# Halo and selection ring.
	if selected or hovered:
		draw_circle(p, r + 22.0 + 4.0 * pulse * lit, Color(accent.r, accent.g, accent.b, 0.10 + 0.13 * lit + 0.05 * pulse))
	_draw_medallion_gear(p, r, lit, accent)
	draw_circle(p + Vector2(1.5, 2.5), r + 5.0, Color(0.0, 0.0, 0.0, 0.52))
	# Dark outer bezel.
	draw_circle(p, r + 2.5, Color(0.045, 0.040, 0.10, 0.98))
	# Ornamental diamond studs at the cardinal points and diagonals.
	for k in range(8):
		var ang := float(k) * TAU / 8.0 + PI / 8.0 * 0.0
		var dirv := Vector2(cos(ang), sin(ang))
		if k % 4 == 0:
			var dp := p + dirv * (r + 5.5)
			_diamond(dp + Vector2(0.8, 1.2), 6.4, Color(0.0, 0.0, 0.0, 0.45))
			_diamond(dp, 5.4, Color(0.95, 0.92, 0.86, 0.96).lerp(Color(1.0, 0.94, 0.78, 1.0), 0.4 * lit))
			_diamond(dp, 2.4, Color(0.12, 0.11, 0.19, 0.95))
		else:
			var tp := p + dirv * (r + 3.5)
			draw_line(tp - dirv * 2.0, tp + dirv * 2.5, Color(0.86, 0.84, 0.92, 0.72), 1.3, true)
	# Double silver rim.
	draw_arc(p, r + 1.5, 0.0, TAU, 64, Color(0.82, 0.80, 0.90, 0.86).lerp(Color(1.0, 0.96, 0.84), 0.5 * lit), 2.4, true)
	draw_arc(p, r - 2.4, 0.0, TAU, 64, Color(0.42, 0.40, 0.56, 0.92), 1.6, true)
	draw_arc(p, r - 5.4, 0.0, TAU, 64, Color(0.20, 0.18, 0.30, 0.55), 1.0, true)
	# Ivory medallion face with a soft top-left sheen.
	var face_r := r - 7.2
	draw_circle(p, face_r, Color(0.86, 0.85, 0.88, 0.98))
	draw_circle(p + Vector2(-2.0, -2.5), face_r - 2.2, Color(0.93, 0.92, 0.90, 0.98))
	draw_circle(p + Vector2(-4.0, -5.0), face_r * 0.52, Color(1.0, 0.99, 0.96, 0.34))
	draw_arc(p, face_r, 0.0, TAU, 48, Color(0.58, 0.56, 0.68, 0.65), 1.2, true)
	# Rose-window tracery ticks around the face rim.
	for k in range(12):
		var ta := float(k) * TAU / 12.0
		var tv := Vector2(cos(ta), sin(ta))
		draw_line(p + tv * (face_r - 9.0), p + tv * (face_r - 2.5), Color(0.42, 0.40, 0.56, 0.42), 1.1, true)
	# Ink emblem.
	_draw_emblem(kind, p, lerpf(1.28, 1.12, expand_amount), accent, lit)
	# Selected / hovered bright ring.
	if selected:
		draw_arc(p, r + 8.0, 0.0, TAU, 64, Color(1.0, 0.86, 0.56, 0.92), 2.6, true)
		draw_arc(p, r + 12.0 + 2.0 * pulse, 0.0, TAU, 64, Color(1.0, 0.84, 0.52, 0.22 + 0.22 * pulse), 1.6, true)
	elif hovered:
		draw_arc(p, r + 7.0, 0.0, TAU, 64, Color(0.88, 0.84, 0.96, 0.70), 1.8, true)
	# Small active marker dot like a notification bead.
	if selected:
		var bead := p + Vector2(r * 0.70, -r * 0.70)
		draw_circle(bead, 6.4, Color(0.05, 0.05, 0.11, 0.95))
		draw_circle(bead, 4.6, Color(0.95, 0.93, 0.86, 1.0))
		draw_circle(bead, 1.8, Color(accent.r, accent.g, accent.b, 1.0))


func _draw_node_caption(index: int, p: Vector2, r: float, accent: Color) -> void:
	if index >= talent_data.size():
		return
	var info: Dictionary = talent_data[index]
	var display_name := str(info.get("name", ""))
	var rank := int(info.get("rank", 1))
	var max_rank := int(info.get("max_rank", 1))
	var selected := index == selected_index
	if expand_amount < 0.5:
		var line1 := display_name
		var line2 := "%d/%d" % [rank, max_rank]
		var name_size := 15
		var rank_size := 24
		var col_name := C_IVORY.lerp(Color(1.0, 0.95, 0.84), 0.45 if selected else 0.0)
		var col_rank := Color(0.96, 0.94, 0.88, 0.96).lerp(Color(1.0, 0.88, 0.56), 0.5 if selected else 0.0)
		var name_w := f_caps_small.get_string_size(line1, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x if f_caps_small != null else 0.0
		var rank_w := f_title.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, rank_size).x if f_title != null else 0.0
		var block_w := maxf(maxf(name_w, rank_w), 74.0) + 20.0
		var block_h := 74.0
		if index == 0:
			# Left outer node: label to its left, right-aligned.
			var rx := p.x - r - 30.0
			_draw_caption_backing(Rect2(rx + 10.0 - block_w, p.y - 28.0, block_w, block_h), accent)
			_draw_text_right(f_caps_small, line1, Vector2(rx, p.y - 4.0), name_size, col_name)
			_draw_text_right(f_title, line2, Vector2(rx, p.y + 27.0), rank_size, col_rank)
		elif index == 3:
			# Right outer node: label to its right, left-aligned.
			var lx := p.x + r + 30.0
			_draw_caption_backing(Rect2(lx - 10.0, p.y - 28.0, block_w, block_h), accent)
			_draw_text_left(f_caps_small, line1, Vector2(lx, p.y - 4.0), name_size, col_name)
			_draw_text_left(f_title, line2, Vector2(lx, p.y + 27.0), rank_size, col_rank)
		else:
			# Inner nodes: centered beneath the medallion.
			_draw_caption_backing(Rect2(p.x - block_w * 0.5, p.y + r + 9.0, block_w, block_h), accent)
			_draw_text_center(f_caps_small, line1, Vector2(p.x, p.y + r + 30.0), name_size, col_name)
			_draw_text_center(f_title, line2, Vector2(p.x, p.y + r + 60.0), rank_size, col_rank)
		# Thin accent rule under the rank, echoing the reference labels.
		var rule_w := 74.0
		if index == 0:
			var rx2 := p.x - r - 30.0
			draw_line(Vector2(rx2 - rule_w, p.y + 36.0), Vector2(rx2, p.y + 36.0), Color(accent.r, accent.g, accent.b, 0.55), 1.2, true)
		elif index == 3:
			var lx2 := p.x + r + 30.0
			draw_line(Vector2(lx2, p.y + 36.0), Vector2(lx2 + rule_w, p.y + 36.0), Color(accent.r, accent.g, accent.b, 0.55), 1.2, true)
		else:
			draw_line(Vector2(p.x - rule_w * 0.5, p.y + r + 69.0), Vector2(p.x + rule_w * 0.5, p.y + r + 69.0), Color(accent.r, accent.g, accent.b, 0.55), 1.2, true)
	else:
		# Expanded: compact white rank pill tucked under each medallion.
		var pill_text := "%d/%d" % [rank, max_rank]
		var pill_size := Vector2(66.0, 23.0)
		var pill_pos := Vector2(p.x - pill_size.x * 0.5, p.y + r + 16.0)
		if index == 0:
			pill_pos = Vector2(p.x - r - 26.0 - pill_size.x * 0.5, p.y + r + 12.0)
		elif index == 3:
			pill_pos = Vector2(p.x + r + 26.0 - pill_size.x * 0.5, p.y + r + 12.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.96, 0.95, 0.91, 0.97) if selected else Color(0.90, 0.89, 0.90, 0.94)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.90) if selected else Color(0.50, 0.48, 0.62, 0.72)
		sb.set_border_width_all(2 if selected else 1)
		sb.set_corner_radius_all(12)
		draw_style_box(sb, Rect2(pill_pos, pill_size))
		_draw_text_center(f_caps, pill_text, Vector2(p.x if index == 1 or index == 2 else (pill_pos.x + pill_size.x * 0.5), pill_pos.y + 16.0), 12, Color(0.10, 0.09, 0.17, 0.95))


func _draw_caption_backing(rect: Rect2, accent: Color) -> void:
	if _caption_style == null:
		return
	_caption_style.border_color = Color(accent.r, accent.g, accent.b, 0.28)
	draw_style_box(_caption_style, rect)


# ---------------------------------------------------------------------------
# Procedural ink emblems for the four medallions (scaled around a center)
# ---------------------------------------------------------------------------

func _draw_emblem(kind: String, c: Vector2, s: float, accent: Color, lit: float) -> void:
	var ink := C_INK
	match kind:
		"gun":
			_draw_emblem_gun(c, s, accent, ink, lit)
		"wrath":
			_draw_emblem_wrath(c, s, accent, ink, lit)
		"last_shot":
			_draw_emblem_last_shot(c, s, accent, ink, lit)
		_:
			_draw_emblem_blade(c, s, accent, ink, lit)


func _draw_emblem_blade(c: Vector2, s: float, accent: Color, ink: Color, lit: float) -> void:
	var tip := c + Vector2(0.0, -20.0) * s
	var blade := PackedVector2Array([
		tip,
		c + Vector2(4.4, -12.0) * s,
		c + Vector2(4.0, 5.0) * s,
		c + Vector2(-4.0, 5.0) * s,
		c + Vector2(-4.4, -12.0) * s,
	])
	draw_colored_polygon(blade, ink)
	var inner := PackedVector2Array([
		c + Vector2(0.0, -17.0) * s,
		c + Vector2(2.0, -11.5) * s,
		c + Vector2(1.9, 3.0) * s,
		c + Vector2(-1.9, 3.0) * s,
		c + Vector2(-2.0, -11.5) * s,
	])
	draw_colored_polygon(inner, Color(0.52, 0.50, 0.64, 0.95))
	draw_line(c + Vector2(0.0, -15.0) * s, c + Vector2(0.0, 2.5) * s, accent.lerp(Color(1.0, 0.92, 0.76), 0.35 * lit), 1.5 * s, true)
	for i in range(5):
		var ny := (-11.5 + float(i) * 3.2) * s
		draw_line(c + Vector2(-3.0 * s, ny), c + Vector2(3.0 * s, ny), Color(0.12, 0.10, 0.18, 0.85), 1.2 * s, true)
	# Crossguard, grip and pommel.
	draw_line(c + Vector2(-13.0, 6.0) * s, c + Vector2(13.0, 6.0) * s, ink, 4.4 * s, true)
	draw_line(c + Vector2(-12.0, 6.0) * s, c + Vector2(12.0, 6.0) * s, accent.lerp(Color(1.0, 0.94, 0.80), 0.3 * lit), 2.2 * s, true)
	_diamond(c + Vector2(-13.0, 6.0) * s, 2.8 * s, ink)
	_diamond(c + Vector2(13.0, 6.0) * s, 2.8 * s, ink)
	draw_line(c + Vector2(0.0, 8.0) * s, c + Vector2(0.0, 15.5) * s, ink, 3.6 * s, true)
	draw_circle(c + Vector2(0.0, 17.0) * s, 3.0 * s, accent)


func _draw_emblem_gun(c: Vector2, s: float, accent: Color, ink: Color, lit: float) -> void:
	# Rosewood grip angled down-left.
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-13.0, 1.5) * s, c + Vector2(-5.0, 2.0) * s,
		c + Vector2(-2.5, 16.0) * s, c + Vector2(-11.0, 16.0) * s,
	]), ink)
	draw_line(c + Vector2(-10.0, 4.0) * s, c + Vector2(-7.0, 14.0) * s, Color(0.72, 0.52, 0.46, 0.75), 1.2 * s, true)
	# Barrel and frame.
	draw_line(c + Vector2(-9.0, -5.5) * s, c + Vector2(17.0, -5.5) * s, ink, 6.4 * s, true)
	draw_line(c + Vector2(-9.0, -5.5) * s, c + Vector2(17.0, -5.5) * s, Color(0.24, 0.22, 0.34, 0.95), 3.0 * s, true)
	draw_line(c + Vector2(2.0, -7.0) * s, c + Vector2(16.5, -7.0) * s, Color(0.90, 0.88, 0.86, 0.72), 1.1 * s, true)
	draw_circle(c + Vector2(17.5, -5.5) * s, 2.2 * s, ink)
	draw_circle(c + Vector2(17.5, -5.5) * s, 1.2 * s, accent)
	# Cylinder with chambers.
	draw_circle(c + Vector2(-3.0, -4.0) * s, 8.0 * s, ink)
	draw_circle(c + Vector2(-3.0, -4.0) * s, 6.4 * s, Color(0.30, 0.28, 0.42, 0.98))
	draw_arc(c + Vector2(-3.0, -4.0) * s, 6.4 * s, 0.0, TAU, 32, accent.lerp(Color(1.0, 0.94, 0.80), 0.35 * lit), 1.6 * s, true)
	for k in range(3):
		var ka := float(k) * TAU / 3.0 - 0.4
		draw_circle(c + Vector2(-3.0 + cos(ka) * 3.0, -4.0 + sin(ka) * 3.0) * s, 1.3 * s, Color(0.85, 0.83, 0.86, 0.90))
	# Hammer and trigger guard.
	draw_line(c + Vector2(-11.5, -6.0) * s, c + Vector2(-14.5, -9.5) * s, ink, 2.4 * s, true)
	draw_arc(c + Vector2(-3.4, 2.2) * s, 3.8 * s, 0.2, 2.5, 14, ink, 1.5 * s, true)
	draw_line(c + Vector2(-0.8, 3.4) * s, c + Vector2(-1.5, 6.4) * s, ink, 1.4 * s, true)


func _draw_emblem_wrath(c: Vector2, s: float, accent: Color, ink: Color, lit: float) -> void:
	var star := PackedVector2Array()
	for i in range(16):
		var ang := -PI * 0.5 + float(i) * TAU / 16.0
		var rad := (22.0 if i == 0 else (16.0 if i % 4 == 0 else (11.0 if i % 2 == 0 else 5.2))) * s
		star.append(c + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(star, ink)
	var inner := PackedVector2Array()
	for i in range(16):
		var ang2 := -PI * 0.5 + float(i) * TAU / 16.0
		var rad2 := (17.0 if i == 0 else (12.0 if i % 4 == 0 else (8.4 if i % 2 == 0 else 3.4))) * s
		inner.append(c + Vector2(cos(ang2), sin(ang2)) * rad2)
	draw_colored_polygon(inner, Color(0.30, 0.28, 0.44, 0.92))
	_diamond(c, 6.2 * s, accent.lerp(Color(1.0, 0.92, 0.76), 0.35 * lit))
	_diamond(c, 3.1 * s, ink)
	draw_arc(c, 15.5 * s, 0.45, 2.70, 18, Color(0.16, 0.14, 0.26, 0.85), 1.4 * s, true)
	draw_arc(c, 15.5 * s, 3.60, 5.85, 18, Color(0.16, 0.14, 0.26, 0.85), 1.4 * s, true)


func _draw_emblem_last_shot(c: Vector2, s: float, accent: Color, ink: Color, lit: float) -> void:
	for k in range(8):
		var ang := float(k) * TAU / 8.0 + PI / 8.0
		var dirv := Vector2(cos(ang), sin(ang))
		draw_line(c + Vector2(0.0, -8.0) * s + dirv * 14.5 * s, c + Vector2(0.0, -8.0) * s + dirv * 20.5 * s, ink, 1.5 * s, true)
	var bullet := PackedVector2Array([
		c + Vector2(0.0, -21.0) * s,
		c + Vector2(4.8, -14.0) * s,
		c + Vector2(5.6, -9.4) * s,
		c + Vector2(5.6, 13.0) * s,
		c + Vector2(-5.6, 13.0) * s,
		c + Vector2(-5.6, -9.4) * s,
		c + Vector2(-4.8, -14.0) * s,
	])
	draw_colored_polygon(bullet, ink)
	var inner := PackedVector2Array([
		c + Vector2(0.0, -17.5) * s,
		c + Vector2(3.0, -12.4) * s,
		c + Vector2(3.4, -9.0) * s,
		c + Vector2(3.4, 10.5) * s,
		c + Vector2(-3.4, 10.5) * s,
		c + Vector2(-3.4, -9.0) * s,
		c + Vector2(-3.0, -12.4) * s,
	])
	draw_colored_polygon(inner, Color(0.34, 0.32, 0.48, 0.95))
	draw_line(c + Vector2(-5.6, 2.0) * s, c + Vector2(5.6, 2.0) * s, accent.lerp(Color(1.0, 0.92, 0.76), 0.4 * lit), 2.4 * s, true)
	draw_line(c + Vector2(-5.6, 10.0) * s, c + Vector2(5.6, 10.0) * s, ink, 1.8 * s, true)
	draw_circle(c + Vector2(-1.8, -12.4) * s, 1.4 * s, Color(0.95, 0.94, 0.90, 0.86))


# ---------------------------------------------------------------------------
# Text helpers
# ---------------------------------------------------------------------------

func _draw_text_left(font: Font, text: String, pos: Vector2, px: int, color: Color) -> void:
	if font == null or text == "":
		return
	draw_string(font, pos + Vector2(1.4, 1.8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.015, 0.010, 0.030, 0.80))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw_text_right(font: Font, text: String, pos: Vector2, px: int, color: Color) -> void:
	if font == null or text == "":
		return
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_draw_text_left(font, text, Vector2(pos.x - tw, pos.y), px, color)


func _draw_text_center(font: Font, text: String, baseline: Vector2, px: int, color: Color) -> void:
	if font == null or text == "":
		return
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_draw_text_left(font, text, Vector2(baseline.x - tw * 0.5, baseline.y), px, color)


func _diamond(p: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(0.0, -r), p + Vector2(r, 0.0), p + Vector2(0.0, r), p + Vector2(-r, 0.0),
	]), col)
