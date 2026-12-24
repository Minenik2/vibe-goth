class_name TalentArc
extends Control
## The Talents page's curved constellation of skill medallions. Four large
## circular talent nodes ride a crescent drawn as a pair of black-ink wings -
## layered feather blades sweeping out from a ragged ink splatter and central
## gothic sword at the base - beneath the overhead hunter: no side panels,
## just the winged arc and its emblems.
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

## Expanded rank pills: all read larger than the old compact tag, and the
## clicked / selected talent's pill grows bigger still.
const RANK_PILL_SIZE := Vector2(82.0, 28.0)
const RANK_PILL_SELECTED_SIZE := Vector2(100.0, 36.0)
const RANK_PILL_FONT := 15
const RANK_PILL_SELECTED_FONT := 19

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
	var ink_line := Color(0.88, 0.84, 0.93, 0.62)
	var deep := Color(0.045, 0.040, 0.105, 0.96)

	# ---- Soft outer aura behind the wings -----------------------------------
	for layer in range(3):
		var rr := r + 120.0 - float(layer) * 24.0
		draw_arc(c, rr, a0 - 0.03, a1 + 0.03, 64, Color(0.36, 0.38, 0.72, 0.035 + 0.015 * float(layer)), 24.0, true)

	# ---- Dark ink wing body: a broad crescent sweep --------------------------
	draw_colored_polygon(_band_poly(c, r - 90.0, r + 58.0, a0, a1, 64), Color(0.046, 0.043, 0.112, 0.82))
	draw_colored_polygon(_band_poly(c, r - 86.0, r - 22.0, a0, a1, 64), Color(0.026, 0.024, 0.072, 0.90))
	draw_arc(c, r + 58.0, a0, a1, 64, Color(0.84, 0.80, 0.95, 0.44), 1.8, true)
	draw_arc(c, r - 88.0, a0, a1, 64, Color(0.80, 0.76, 0.94, 0.24), 1.3, true)

	# ---- Layered ink feathers: two wings spreading from the base ------------
	_draw_wing_feathers(c, r, -1, deep, ink_line)
	_draw_wing_feathers(c, r, 1, deep, ink_line)
	_draw_wing_tip_blades(c, r, -1, deep, ink_line)
	_draw_wing_tip_blades(c, r, 1, deep, ink_line)

	# ---- Ink splatter where the wings meet ----------------------------------
	_draw_ink_splatter(c, r, deep, ink_line)

	# ---- Central gothic sword piercing the splatter --------------------------
	_draw_center_sword(c, r, deep, ink_line, Color(0.86, 0.70, 0.48, 0.95))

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


func _draw_blade(root: Vector2, ctrl: Vector2, tip: Vector2, width: float, deep: Color, edge: Color, edge_w: float = 1.3, steps: int = 10) -> void:
	# Tapered, slightly curved feather blade from root to a sharp tip.
	var n := steps
	var left_pts := PackedVector2Array()
	var right_pts := PackedVector2Array()
	var prev := root
	for i in range(n + 1):
		var t := float(i) / float(n)
		var pos := root.lerp(ctrl, t).lerp(ctrl.lerp(tip, t), t)
		var nt := minf(t + 0.03, 1.0)
		var npos := root.lerp(ctrl, nt).lerp(ctrl.lerp(tip, nt), nt)
		var dirv := npos - pos
		if dirv.length() < 0.001:
			dirv = pos - prev
		dirv = dirv.normalized()
		var nrm := Vector2(-dirv.y, dirv.x)
		var w := maxf(width * pow(1.0 - t, 0.72), 0.35)
		left_pts.append(pos + nrm * w)
		right_pts.append(pos - nrm * w)
		prev = pos
	var poly := PackedVector2Array()
	for i in range(n + 1):
		poly.append(left_pts[i])
	for i in range(n, -1, -1):
		poly.append(right_pts[i])
	draw_colored_polygon(poly, deep)
	if edge_w > 0.0:
		draw_polyline(poly, edge, edge_w, true)
		draw_line(poly[0], poly[poly.size() - 1], edge, edge_w, true)


func _draw_wing_feathers(c: Vector2, r: float, side: int, deep: Color, line_col: Color) -> void:
	# Layered ink feather rows sweeping along the wing from the base (bottom
	# centre) out toward the wing tip. Rows overlap: long trailing primaries
	# underneath, medium secondaries, short coverts on top.
	var center_ang := PI * 0.5
	var tip_ang := deg_to_rad(158.0) if side < 0 else deg_to_rad(22.0)
	var dir := 1.0 if side < 0 else -1.0
	# [count, root_radius, start_frac, end_frac, sweep_deg0, sweep_deg1,
	#  drift0, drift1, width, fill_alpha]
	var rows := [
		[10, r + 38.0, 0.08, 0.88, 7.0, 9.0, 6.0, 12.0, 10.0, 0.96],
		[9, r - 2.0, 0.05, 0.84, 13.0, 15.0, -22.0, 4.0, 12.5, 0.97],
		[8, r - 42.0, 0.03, 0.80, 18.0, 21.0, -64.0, -2.0, 14.0, 0.98],
	]
	for row_i in range(rows.size() - 1, -1, -1):
		var row: Array = rows[row_i]
		var count: int = int(row[0])
		var root_r: float = float(row[1])
		var start_f: float = float(row[2])
		var end_f: float = float(row[3])
		var sw0: float = float(row[4])
		var sw1: float = float(row[5])
		var dr0: float = float(row[6])
		var dr1: float = float(row[7])
		var width: float = float(row[8])
		var fill := Color(0.020 + 0.018 * float(rows.size() - 1 - row_i), 0.018 + 0.016 * float(rows.size() - 1 - row_i), 0.065 + 0.030 * float(rows.size() - 1 - row_i), float(row[9]))
		var edge_alpha := 0.42 + 0.06 * float(rows.size() - 1 - row_i)
		for k in range(count):
			var f := float(k) / float(count - 1)
			var root_ang := center_ang + (tip_ang - center_ang) * lerpf(start_f, end_f, f)
			var jagged := 1.0 if k % 2 == 0 else -1.0
			var base_r := root_r + 4.0 * jagged
			var sweep := deg_to_rad(lerpf(sw0, sw1, f)) + 0.018 * jagged
			var drift := lerpf(dr0, dr1, f) + 5.0 * jagged
			var root := _at(c, root_ang, base_r)
			var tip_ang_pt := root_ang + dir * sweep
			var tip := _at(c, tip_ang_pt, base_r + drift)
			var ctrl := _at(c, root_ang + dir * sweep * 0.42, base_r + drift * 0.35 + 7.0)
			var edge := Color(line_col.r, line_col.g, line_col.b, edge_alpha)
			_draw_blade(root, ctrl, tip, width, fill, edge, 1.25, 10)


func _draw_wing_tip_blades(c: Vector2, r: float, side: int, deep: Color, line_col: Color) -> void:
	# Long primary feathers fanning past each wing tip.
	var tip_ang := deg_to_rad(158.0) if side < 0 else deg_to_rad(22.0)
	var dir := 1.0 if side < 0 else -1.0
	var specs := [
		[11.0, r + 48.0, 9.0, 18.0, 12.0],
		[8.0, r + 36.0, 10.5, 28.0, 12.5],
		[5.0, r + 22.0, 11.5, 36.0, 12.5],
		[1.0, r + 6.0, 12.0, 44.0, 11.5],
	]
	for spec in specs:
		var back: float = deg_to_rad(float(spec[0]))
		var root_r: float = float(spec[1])
		var sweep: float = deg_to_rad(float(spec[2]))
		var reach: float = float(spec[3])
		var w: float = float(spec[4])
		var root_ang := tip_ang - dir * back
		var root := _at(c, root_ang, root_r)
		var tip := _at(c, root_ang + dir * sweep, root_r + reach)
		var ctrl := _at(c, root_ang + dir * sweep * 0.45, root_r + reach * 0.25 + 10.0)
		var edge := Color(line_col.r, line_col.g, line_col.b, 0.62)
		_draw_blade(root, ctrl, tip, w, deep, edge, 1.4, 12)


func _draw_ink_splatter(c: Vector2, r: float, deep: Color, line_col: Color) -> void:
	# Ragged black ink splatter hanging from the bottom centre of the wings.
	var base := c + Vector2(0.0, r + 56.0)
	var blob := PackedVector2Array()
	var n := 20
	for i in range(n):
		var a := float(i) * TAU / float(n)
		var rad := 34.0 if i % 2 == 0 else 44.0
		blob.append(base + Vector2(cos(a) * rad * 1.35, sin(a) * rad * 0.72))
	draw_colored_polygon(blob, deep)
	# Long ragged ink spikes dripping downward.
	var spikes := [
		[-74.0, 34.0, 15.0], [-58.0, 60.0, 17.0], [-44.0, 42.0, 14.0],
		[-30.0, 74.0, 18.0], [-18.0, 50.0, 14.0], [-7.0, 84.0, 19.0],
		[4.0, 60.0, 15.0], [15.0, 78.0, 18.0], [27.0, 46.0, 14.0],
		[40.0, 68.0, 17.0], [55.0, 46.0, 14.0], [72.0, 32.0, 13.0],
	]
	for sp in spikes:
		var deg: float = float(sp[0])
		var length: float = float(sp[1])
		var w: float = float(sp[2])
		var dirv := Vector2(sin(deg_to_rad(deg)), cos(deg_to_rad(deg)))
		var perp := Vector2(dirv.y, -dirv.x)
		var root := base + dirv * 22.0
		var tip := base + dirv * length
		var p_l := root - perp * w * 0.5
		var p_r := root + perp * w * 0.5
		draw_colored_polygon(PackedVector2Array([p_l, tip, p_r]), deep)
		draw_line(p_l, tip, Color(line_col.r, line_col.g, line_col.b, 0.42), 1.0, true)
		draw_line(p_r, tip, Color(line_col.r, line_col.g, line_col.b, 0.42), 1.0, true)
	# Flying ink droplets.
	var drops := [
		[-118.0, 8.0, 5.4], [-100.0, 28.0, 3.8], [-84.0, 56.0, 4.6], [-64.0, 80.0, 3.2],
		[-42.0, 88.0, 4.0], [-14.0, 94.0, 3.0], [24.0, 90.0, 3.6], [52.0, 80.0, 3.2],
		[76.0, 60.0, 4.8], [96.0, 34.0, 3.8], [114.0, 10.0, 5.0], [-70.0, -8.0, 3.2],
		[68.0, -10.0, 3.0], [-134.0, 26.0, 2.6], [130.0, 28.0, 2.4],
	]
	for dr in drops:
		var dp := base + Vector2(float(dr[0]), float(dr[1]))
		var rr: float = float(dr[2])
		draw_circle(dp, rr, deep)
		draw_arc(dp, rr, 0.0, TAU, 12, Color(line_col.r, line_col.g, line_col.b, 0.46), 1.1, true)
	# A few tiny splatter streaks.
	for st in [[-88.0, 42.0, -68.0, 50.0], [82.0, 44.0, 102.0, 34.0], [-24.0, 68.0, -40.0, 58.0], [30.0, 64.0, 46.0, 54.0]]:
		draw_line(base + Vector2(float(st[0]), float(st[1])), base + Vector2(float(st[2]), float(st[3])), Color(deep.r, deep.g, deep.b, 0.95), 2.0, true)


func _draw_center_sword(c: Vector2, r: float, deep: Color, line_col: Color, accent: Color) -> void:
	# Ornate gothic sword pointing down through the centre of the wings.
	var x := c.x
	var inner_y := c.y + r - 96.0
	var outer_y := c.y + r + 58.0
	var guard_y := inner_y + 8.0
	var tip_y := outer_y + 24.0
	var edge := Color(line_col.r, line_col.g, line_col.b, 0.72)
	var blade := PackedVector2Array([
		Vector2(x - 8.5, guard_y),
		Vector2(x + 8.5, guard_y),
		Vector2(x + 5.5, outer_y - 14.0),
		Vector2(x, tip_y),
		Vector2(x - 5.5, outer_y - 14.0),
	])
	draw_colored_polygon(blade, deep)
	draw_polyline(PackedVector2Array([blade[0], blade[4], blade[3], blade[2], blade[1]]), edge, 1.5, true)
	draw_line(Vector2(x, guard_y + 10.0), Vector2(x, outer_y - 24.0), Color(0.78, 0.74, 0.90, 0.35), 1.2, true)
	# Swept quillons curling up at the tips.
	var guard := PackedVector2Array([
		Vector2(x - 32.0, guard_y - 13.0),
		Vector2(x - 22.0, guard_y - 5.0),
		Vector2(x - 9.0, guard_y + 1.0),
		Vector2(x, guard_y + 3.0),
		Vector2(x + 9.0, guard_y + 1.0),
		Vector2(x + 22.0, guard_y - 5.0),
		Vector2(x + 32.0, guard_y - 13.0),
	])
	draw_polyline(guard, deep, 7.0, true)
	draw_polyline(guard, edge, 1.6, true)
	draw_line(guard[0], guard[1], edge, 1.4, true)
	draw_line(guard[5], guard[6], edge, 1.4, true)
	# Grip and diamond pommel.
	var grip_top := guard_y - 30.0
	draw_line(Vector2(x, guard_y), Vector2(x, grip_top), deep, 8.0, true)
	draw_line(Vector2(x - 3.4, guard_y - 4.0), Vector2(x - 3.4, grip_top + 4.0), Color(line_col.r, line_col.g, line_col.b, 0.55), 1.2, true)
	draw_line(Vector2(x + 3.4, guard_y - 4.0), Vector2(x + 3.4, grip_top + 4.0), Color(line_col.r, line_col.g, line_col.b, 0.55), 1.2, true)
	_diamond(Vector2(x, guard_y + 1.0), 5.2, edge)
	_diamond(Vector2(x, guard_y + 1.0), 2.8, accent)
	_diamond(Vector2(x, grip_top - 3.0), 9.0, edge)
	_diamond(Vector2(x, grip_top - 3.0), 6.4, deep)
	_diamond(Vector2(x, grip_top - 3.0), 2.6, accent)


func _draw_medallion_spikes(p: Vector2, r: float, lit: float, accent: Color) -> void:
	# Dark ring of sharp alternating spikes around the medallion.
	draw_circle(p, r + 7.0, Color(0.035, 0.030, 0.085, 0.96))
	var spikes := 16
	for k in range(spikes):
		var a := float(k) * TAU / float(spikes) + PI / float(spikes)
		var long_spike := k % 2 == 0
		var length := 21.0 if long_spike else 13.0
		var half := TAU / float(spikes) * 0.28
		var p_l := p + Vector2(cos(a - half), sin(a - half)) * (r + 4.0)
		var p_r := p + Vector2(cos(a + half), sin(a + half)) * (r + 4.0)
		var tip := p + Vector2(cos(a), sin(a)) * (r + length)
		var poly := PackedVector2Array([p_l, tip, p_r])
		draw_colored_polygon(poly, Color(0.045, 0.040, 0.10, 0.96).lerp(Color(0.10, 0.085, 0.16, 0.97), 0.55 * lit))
		var edge := Color(0.82, 0.78, 0.92, 0.54).lerp(Color(1.0, 0.90, 0.68, 0.82), 0.6 * lit)
		draw_polyline(poly, edge, 1.2, true)


func _draw_medallion(p: Vector2, r: float, kind: String, accent: Color, selected: bool, hovered: bool, pulse: float, info: Dictionary) -> void:
	var lit := 1.0 if selected else (0.55 if hovered else 0.0)
	# Halo and selection ring.
	if selected or hovered:
		draw_circle(p, r + 26.0 + 4.0 * pulse * lit, Color(accent.r, accent.g, accent.b, 0.10 + 0.13 * lit + 0.05 * pulse))
	draw_circle(p + Vector2(1.5, 2.5), r + 9.0, Color(0.0, 0.0, 0.0, 0.52))
	_draw_medallion_spikes(p, r, lit, accent)
	# Dark outer bezel.
	draw_circle(p, r + 2.5, Color(0.045, 0.040, 0.10, 0.98))
	# Ornamental diamond studs at the cardinal points.
	for k in range(4):
		var ang := float(k) * TAU / 4.0
		var dp := p + Vector2(cos(ang), sin(ang)) * (r + 5.5)
		_diamond(dp + Vector2(0.8, 1.2), 6.4, Color(0.0, 0.0, 0.0, 0.45))
		_diamond(dp, 5.4, Color(0.95, 0.92, 0.86, 0.96).lerp(Color(1.0, 0.94, 0.78, 1.0), 0.4 * lit))
		_diamond(dp, 2.4, Color(0.12, 0.11, 0.19, 0.95))
	# Clean silver rim.
	draw_arc(p, r + 1.5, 0.0, TAU, 64, Color(0.82, 0.80, 0.90, 0.86).lerp(Color(1.0, 0.96, 0.84), 0.5 * lit), 2.4, true)
	draw_arc(p, r - 2.4, 0.0, TAU, 64, Color(0.42, 0.40, 0.56, 0.92), 1.6, true)
	# Ivory medallion face with a soft top-left sheen.
	var face_r := r - 7.2
	draw_circle(p, face_r, Color(0.86, 0.85, 0.88, 0.98))
	draw_circle(p + Vector2(-2.0, -2.5), face_r - 2.2, Color(0.93, 0.92, 0.90, 0.98))
	draw_circle(p + Vector2(-4.0, -5.0), face_r * 0.52, Color(1.0, 0.99, 0.96, 0.34))
	draw_arc(p, face_r, 0.0, TAU, 48, Color(0.58, 0.56, 0.68, 0.65), 1.2, true)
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
		# Expanded: rank pill tucked under each medallion, enlarged when the
		# player clicks the talent so its current rank reads at a glance.
		var pill_text := "%d/%d" % [rank, max_rank]
		var pill_size: Vector2 = RANK_PILL_SELECTED_SIZE if selected else RANK_PILL_SIZE
		var pill_font_size: int = RANK_PILL_SELECTED_FONT if selected else RANK_PILL_FONT
		var pill_pos := Vector2(p.x - pill_size.x * 0.5, p.y + r + 14.0)
		if index == 0:
			pill_pos = Vector2(p.x - r - 24.0 - pill_size.x * 0.5, p.y + r + 12.0)
		elif index == 3:
			pill_pos = Vector2(p.x + r + 24.0 - pill_size.x * 0.5, p.y + r + 12.0)
		var radius := int(pill_size.y * 0.5)
		if selected:
			var glow := StyleBoxFlat.new()
			glow.bg_color = Color(accent.r, accent.g, accent.b, 0.20)
			glow.set_corner_radius_all(radius + 5)
			draw_style_box(glow, Rect2(pill_pos - Vector2(5.0, 5.0), pill_size + Vector2(10.0, 10.0)))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.97, 0.96, 0.92, 0.98) if selected else Color(0.90, 0.89, 0.90, 0.94)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.95) if selected else Color(0.50, 0.48, 0.62, 0.72)
		sb.set_border_width_all(2 if selected else 1)
		sb.set_corner_radius_all(radius)
		draw_style_box(sb, Rect2(pill_pos, pill_size))
		var baseline_y := pill_pos.y + pill_size.y * 0.5 + float(pill_font_size) * 0.36
		_draw_text_center(f_caps, pill_text, Vector2(pill_pos.x + pill_size.x * 0.5, baseline_y), pill_font_size, Color(0.10, 0.09, 0.17, 0.95))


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
