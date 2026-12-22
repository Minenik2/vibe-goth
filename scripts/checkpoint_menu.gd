class_name CheckpointMenu
extends CanvasLayer
## The Vigil Flame's offering screen. The hunter banks blood from slain enemies
## and spends it here to raise one D&D-style attribute; every offering also
## raises the hunter's soul level. Built entirely in code so it matches the
## HUD / pause menu's gothic type and parchment-dark panels.

signal level_up_requested(stat_id: String)
signal closed

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_CRIMSON := Color(0.82, 0.24, 0.24)
const C_MUTED := Color(0.68, 0.62, 0.58, 0.82)

const STATS := [
	{"id": "str", "abbr": "STR", "name": "STRENGTH", "desc": "Raw might. The arm that carries the greatsword."},
	{"id": "dex", "abbr": "DEX", "name": "DEXTERITY", "desc": "Grace under the blade. A steadier hand, a quicker step."},
	{"id": "con", "abbr": "CON", "name": "CONSTITUTION", "desc": "The body's stubbornness. Endure what would break lesser men."},
	{"id": "int", "abbr": "INT", "name": "INTELLIGENCE", "desc": "Cold reason. Read the signs the dead left behind."},
	{"id": "wis", "abbr": "WIS", "name": "WISDOM", "desc": "The hunter's instinct. Know when the night is lying."},
	{"id": "cha", "abbr": "CHA", "name": "CHARISMA", "desc": "A voice in the dark. Some doors open for words, not steel."},
]

var f_title: Font
var f_caps: Font
var f_body: Font

var _root: Control
var _panel: PanelContainer
var _blood_label: Label
var _cost_label: Label
var _level_label: Label
var _hint_label: Label
var _rows: Array[Dictionary] = []
var _offer_btn: Button
var _leave_btn: Button

var _open := false
var _selected := 0
var _level := 1
var _blood := 0
var _stats: Dictionary = {}
var _cost := 45


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	f_title = load("res://assets/fonts/CinzelDecorative-Bold.ttf")
	f_caps = load("res://assets/fonts/Cinzel-Regular.ttf")
	f_body = load("res://assets/fonts/CormorantGaramond-Italic.ttf")
	_build()
	visible = false


func _panel_style(bg: Color, border: Color, width: int = 1, radius: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


func _label(text: String, font: Font, size: int, color: Color, outline: int = 4, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.015, 0.008, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, font: Font, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", C_IVORY)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.72))
	b.add_theme_color_override("font_pressed_color", C_GOLD)
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.90, 0.72))
	b.add_theme_color_override("font_disabled_color", Color(0.52, 0.46, 0.42, 0.7))
	b.add_theme_stylebox_override("normal", _panel_style(Color(0.055, 0.040, 0.048, 0.94), Color(0.62, 0.44, 0.32, 0.65), 1, 2))
	b.add_theme_stylebox_override("hover", _panel_style(Color(0.10, 0.045, 0.050, 0.98), Color(0.90, 0.60, 0.40, 0.9), 1, 2))
	b.add_theme_stylebox_override("pressed", _panel_style(Color(0.16, 0.04, 0.05, 0.98), Color(0.95, 0.72, 0.48, 1.0), 1, 2))
	b.add_theme_stylebox_override("focus", _panel_style(Color(0.10, 0.045, 0.050, 0.0), Color(0.92, 0.66, 0.42, 0.9), 1, 2))
	b.add_theme_stylebox_override("disabled", _panel_style(Color(0.035, 0.028, 0.034, 0.8), Color(0.30, 0.24, 0.24, 0.5), 1, 2))
	return b


func _build() -> void:
	_root = Control.new()
	_root.name = "VigilRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.012, 0.006, 0.014, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	_panel = PanelContainer.new()
	_panel.name = "VigilPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -400
	_panel.offset_right = 400
	_panel.offset_top = -320
	_panel.offset_bottom = 320
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var ps := _panel_style(Color(0.030, 0.022, 0.030, 0.97), Color(0.72, 0.46, 0.32, 0.8), 1, 3)
	ps.border_width_left = 4
	ps.border_width_right = 4
	ps.border_color = Color(0.66, 0.28, 0.26, 0.86)
	ps.content_margin_left = 36
	ps.content_margin_right = 36
	ps.content_margin_top = 24
	ps.content_margin_bottom = 20
	_panel.add_theme_stylebox_override("panel", ps)
	_root.add_child(_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	_panel.add_child(v)

	var tag := _label("THE VIGIL FLAME", f_caps, 13, C_GOLD, 4, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(tag)
	var title := _label("OFFER BLOOD", f_title, 38, C_IVORY, 7, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(0.78, 0.48, 0.32, 0.6)
	rule.custom_minimum_size = Vector2(300, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rule)

	var ledger := HBoxContainer.new()
	ledger.alignment = BoxContainer.ALIGNMENT_CENTER
	ledger.add_theme_constant_override("separation", 38)
	v.add_child(ledger)
	_level_label = _label("SOUL LEVEL  1", f_caps, 14, C_IVORY, 4, HORIZONTAL_ALIGNMENT_CENTER)
	ledger.add_child(_level_label)
	_blood_label = _label("BLOOD  0", f_caps, 14, Color(0.94, 0.54, 0.50), 4, HORIZONTAL_ALIGNMENT_CENTER)
	ledger.add_child(_blood_label)
	_cost_label = _label("OFFERING  45", f_caps, 14, C_GOLD, 4, HORIZONTAL_ALIGNMENT_CENTER)
	ledger.add_child(_cost_label)

	var intro := _label("Raise one attribute. The flame remembers every offering.", f_body, 20, Color(0.86, 0.78, 0.72, 0.92), 3, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(intro)

	for i in range(STATS.size()):
		var row := PanelContainer.new()
		row.name = "Stat_%s" % str(STATS[i]["id"])
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.custom_minimum_size = Vector2(700, 54)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		var abbr := _label(str(STATS[i]["abbr"]), f_caps, 16, C_GOLD, 4, HORIZONTAL_ALIGNMENT_LEFT)
		abbr.custom_minimum_size = Vector2(56, 0)
		h.add_child(abbr)
		var nm := _label(str(STATS[i]["name"]), f_caps, 15, C_IVORY, 4, HORIZONTAL_ALIGNMENT_LEFT)
		nm.custom_minimum_size = Vector2(230, 0)
		h.add_child(nm)
		var val := _label("10", f_title, 24, C_IVORY, 5, HORIZONTAL_ALIGNMENT_CENTER)
		val.custom_minimum_size = Vector2(80, 0)
		h.add_child(val)
		var desc := _label(str(STATS[i]["desc"]), f_body, 16, C_MUTED, 3, HORIZONTAL_ALIGNMENT_LEFT)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(desc)
		row.gui_input.connect(_on_row_gui_input.bind(i))
		row.mouse_entered.connect(_on_row_hover.bind(i))
		v.add_child(row)
		_rows.append({"panel": row, "value": val})

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	v.add_child(buttons)
	_offer_btn = _button("OFFER BLOOD", f_caps, 15)
	_offer_btn.custom_minimum_size = Vector2(240, 44)
	_offer_btn.pressed.connect(_request_level_up)
	buttons.add_child(_offer_btn)
	_leave_btn = _button("RISE", f_caps, 15)
	_leave_btn.custom_minimum_size = Vector2(180, 44)
	_leave_btn.pressed.connect(_request_close)
	buttons.add_child(_leave_btn)

	_hint_label = _label("W / S  ·  CHOOSE        ENTER / F  ·  OFFER        ESC / TAB  ·  RISE", f_caps, 10, Color(0.72, 0.64, 0.60, 0.9), 3, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_hint_label)


func open(level: int, blood: int, stats: Dictionary, cost: int) -> void:
	_open = true
	_selected = 0
	visible = true
	refresh(level, blood, stats, cost)


func close(silent: bool = false) -> void:
	_open = false
	visible = false
	if not silent:
		closed.emit()


func is_open() -> bool:
	return _open


func refresh(level: int, blood: int, stats: Dictionary, cost: int) -> void:
	_level = level
	_blood = blood
	_stats = stats.duplicate()
	_cost = cost
	if _level_label != null:
		_level_label.text = "SOUL LEVEL  %d" % _level
	if _blood_label != null:
		_blood_label.text = "BLOOD  %d" % _blood
	if _cost_label != null:
		_cost_label.text = "OFFERING  %d" % _cost
	for i in range(_rows.size()):
		var stat_id := str(STATS[i]["id"])
		var val: Label = _rows[i]["value"]
		val.text = str(int(_stats.get(stat_id, 10)))
		_paint_row(i)
	if _offer_btn != null:
		_offer_btn.disabled = _blood < _cost
		_offer_btn.text = "OFFER BLOOD  ·  %d" % _cost


func _paint_row(i: int) -> void:
	if i < 0 or i >= _rows.size():
		return
	var row: PanelContainer = _rows[i]["panel"]
	var affordable := _blood >= _cost
	var bg := Color(0.052, 0.036, 0.042, 0.92)
	var border := Color(0.40, 0.32, 0.29, 0.55)
	if i == _selected:
		bg = Color(0.13, 0.045, 0.050, 0.98) if affordable else Color(0.075, 0.048, 0.050, 0.96)
		border = Color(0.94, 0.64, 0.40, 0.95) if affordable else Color(0.62, 0.30, 0.28, 0.8)
	var sb := _panel_style(bg, border, 1, 2)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	if i == _selected:
		sb.border_width_left = 4
	row.add_theme_stylebox_override("panel", sb)


func _select(i: int) -> void:
	if not _open or i < 0 or i >= _rows.size() or i == _selected:
		return
	_selected = i
	for r in range(_rows.size()):
		_paint_row(r)
	if is_instance_valid(Engine.get_main_loop()):
		var audio := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Audio")
		if audio != null and audio.has_method("play_ui_hover"):
			audio.call("play_ui_hover")


func _request_level_up() -> void:
	if not _open:
		return
	if _blood < _cost:
		_shake_cost()
		return
	level_up_requested.emit(str(STATS[_selected]["id"]))


func _request_close() -> void:
	if _open:
		close(false)


func _shake_cost() -> void:
	if _cost_label == null:
		return
	_cost_label.modulate = Color(1.0, 0.42, 0.38, 1.0)
	var tw := create_tween()
	tw.tween_property(_cost_label, "modulate", Color.WHITE, 0.3)


func _on_row_gui_input(event: InputEvent, i: int) -> void:
	if not _open:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_selected = i
			for r in range(_rows.size()):
				_paint_row(r)
			_request_level_up()


func _on_row_hover(i: int) -> void:
	_select(i)


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		match key.keycode:
			KEY_ESCAPE, KEY_TAB:
				get_viewport().set_input_as_handled()
				_request_close()
			KEY_UP, KEY_W:
				get_viewport().set_input_as_handled()
				_select((_selected - 1 + _rows.size()) % _rows.size())
			KEY_DOWN, KEY_S:
				get_viewport().set_input_as_handled()
				_select((_selected + 1) % _rows.size())
			KEY_ENTER, KEY_KP_ENTER, KEY_F, KEY_SPACE:
				get_viewport().set_input_as_handled()
				_request_level_up()
