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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)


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
	var hit_r := _node_radius() + 12.0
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
	var a0 := deg_to_rad(156.0)
	var a1 := deg_to_rad(24.0)
	var pulse := 0.5 + 0.5 * sin(_t * 2.6)
	var selected_accent := C_GOLD
	if selected_index >= 0 and selected_index < talent_data.size():
		selected_accent = talent_data[selected_index].get("accent", C_GOLD)

	# ---- Soft outer aura behind the crescent --------------------------------
	for layer in range(4):
		var rr := r + 76.0 - float(layer) * 20.0
		draw_arc(c, rr, a0, a1, 64, Color(0.36, 0.38, 0.72, 0.045 + 0.015 * float(layer)), 34.0, true)

	# ---- Ornate fan band with a scalloped inner edge -------------------------
	var band := PackedVector2Array()
	var seg := 56
	for i in range(seg + 1):
		var t := float(i) / float(seg)
		var a := lerpf(a0, a1, t)
		band.append(c + Vector2(cos(a), sin(a)) * (r + 60.0))
	for i in range(seg + 1):
		var t2 := 1.0 - float(i) / float(seg)
		var a2 := lerpf(a0, a1, t2)
		var wave := 0.5 + 0.5 * sin(t2 * PI * 14.0)
		var rad := r - 66.0 - 22.0 * wave
		band.append(c + Vector2(cos(a2), sin(a2)) * rad)
	draw_colored_polygon(band, Color(0.050, 0.050, 0.125, 0.74))

	# Inner darker fan core.
	var core := PackedVector2Array()
	for i in range(seg + 1):
		var t3 := float(i) / float(seg)
		var a3 := lerpf(deg_to_rad(148.0), deg_to_rad(32.0), t3)
		core.append(c + Vector2(cos(a3), sin(a3)) * (r + 38.0))
	for i in range(seg + 1):
		var t4 := 1.0 - float(i) / float(seg)
		var a4 := lerpf(deg_to_rad(148.0), deg_to_rad(32.0), t4)
		core.append(c + Vector2(cos(a4), sin(a4)) * (r - 44.0))
	draw_colored_polygon(core, Color(0.075, 0.072, 0.165, 0.55))

	# Celestial rails and ticks.
	draw_arc(c, r + 60.0, a0, a1, 64, Color(0.68, 0.68, 0.88, 0.34), 1.6, true)
	draw_arc(c, r + 50.0, a0, a1, 64, Color(0.88, 0.80, 0.62, 0.28), 1.2, true)
	draw_arc(c, r + 5.0, a0, a1, 64, Color(0.62, 0.62, 0.84, 0.18), 1.2, true)
	draw_arc(c, r - 44.0, deg_to_rad(148.0), deg_to_rad(32.0), 64, Color(0.70, 0.68, 0.88, 0.26), 1.3, true)
	draw_arc(c, r - 74.0, deg_to_rad(140.0), deg_to_rad(40.0), 64, Color(0.60, 0.58, 0.78, 0.18), 1.0, true)
	for k in range(38):
		var ta := lerpf(a0 + 0.06, a1 - 0.06, float(k) / 37.0)
		var dirv := Vector2(cos(ta), sin(ta))
		var r_in := r + 50.0
		var r_out := r + (60.0 if k % 3 == 0 else 55.0)
		draw_line(c + dirv * r_in, c + dirv * r_out, Color(0.80, 0.78, 0.95, 0.30), 1.0, true)
		if k % 4 == 2:
			var dp := c + dirv * (r - 55.0)
			_diamond(dp, 2.6, Color(0.78, 0.74, 0.90, 0.40))

	# ---- Constellation chains of small nodes --------------------------------
	_draw_small_chain(c, r, [135.0, 129.5, 124.0], 0.745, 12.0, selected_accent, false)
	_draw_small_chain(c, r, [123.5, 118.5, 113.5], 0.60, 9.0, selected_accent, true)
	_draw_small_chain(c, r, [45.0, 50.5, 56.0], 0.745, 12.0, selected_accent, false)
	_draw_small_chain(c, r, [56.5, 61.5, 66.5], 0.60, 9.0, selected_accent, true)
	_draw_small_chain(c, r, [90.0, 90.0, 90.0], 0.78, 11.0, selected_accent, false, [0.0, -48.0, -96.0])
	# Fine rays from the central chain toward the arc hollow.
	for k in range(9):
		var ra := lerpf(deg_to_rad(108.0), deg_to_rad(72.0), float(k) / 8.0)
		var p0 := c + Vector2(cos(ra), sin(ra)) * (r * 0.24)
		var p1 := c + Vector2(cos(ra), sin(ra)) * (r * 0.36)
		draw_line(p0, p1, Color(0.72, 0.72, 0.90, 0.14), 1.0, true)

	# ---- Main talent medallions ---------------------------------------------
	for i in range(mini(talent_data.size(), MAIN_ANGLES_DEG.size())):
		var info: Dictionary = talent_data[i]
		var p := get_node_center(i)
		var accent: Color = info.get("accent", C_GOLD)
		var selected := i == selected_index
		var hovered := i == _hover_index
		_draw_medallion(p, nr, str(info.get("emblem", "blade")), accent, selected, hovered, pulse, info)

	# Subtle lower vignette keeps labels legible over the 3D stage.
	for i in range(mini(talent_data.size(), MAIN_ANGLES_DEG.size())):
		var p2 := get_node_center(i)
		var accent2: Color = talent_data[i].get("accent", C_GOLD)
		_draw_node_caption(i, p2, nr, accent2)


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


func _draw_medallion(p: Vector2, r: float, kind: String, accent: Color, selected: bool, hovered: bool, pulse: float, info: Dictionary) -> void:
	var lit := 1.0 if selected else (0.55 if hovered else 0.0)
	# Halo and selection ring.
	if selected or hovered:
		draw_circle(p, r + 18.0 + 4.0 * pulse * lit, Color(accent.r, accent.g, accent.b, 0.10 + 0.13 * lit + 0.05 * pulse))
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
		if index == 0:
			# Left outer node: label to its left, right-aligned.
			var rx := p.x - r - 30.0
			_draw_text_right(f_caps_small, line1, Vector2(rx, p.y - 4.0), name_size, col_name)
			_draw_text_right(f_title, line2, Vector2(rx, p.y + 27.0), rank_size, col_rank)
		elif index == 3:
			# Right outer node: label to its right, left-aligned.
			var lx := p.x + r + 30.0
			_draw_text_left(f_caps_small, line1, Vector2(lx, p.y - 4.0), name_size, col_name)
			_draw_text_left(f_title, line2, Vector2(lx, p.y + 27.0), rank_size, col_rank)
		else:
			# Inner nodes: centered beneath the medallion.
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
