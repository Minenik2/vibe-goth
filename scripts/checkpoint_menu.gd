class_name CheckpointMenu
extends CanvasLayer
## The Vigil Flame's Level Up screen. The hunter banks blood from slain enemies
## and spends it here to raise one of three attributes; every offering also
## raises the hunter's soul level. Laid out in two dark, translucent panels
## like a gothic RPG level-up ledger: the left lists Level / Blood Held / Blood
## Needed and the three attributes, the right lists the resulting Base Stats
## (HP / ATK / DEF / Break Efficiency). Allocate points with A / D, the left / right arrow keys,
## or by clicking the chevrons beside the selected attribute; allocated gains
## and the Base Stats they raise highlight blue, Blood Needed previews the
## next offering's cost at the previewed level, and Confirm spends the total
## blood for every queued point, while Finish leaves the screen. Built entirely
## in code to match the game's type and palette.

signal level_up_requested(stat_id: String)
signal travel_requested(site_id: String)
signal closed

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_CRIMSON := Color(0.82, 0.24, 0.24)
const C_MUTED := Color(0.68, 0.62, 0.58, 0.82)
const C_NEEDED := Color(0.92, 0.34, 0.32, 1.0)
const C_ARROW := Color(0.72, 0.66, 0.58, 0.85)
const C_BLUE := Color(0.46, 0.72, 1.0, 1.0)
const C_BLUE_BORDER := Color(0.46, 0.72, 1.0, 0.72)
const C_BLUE_BG_SELECTED := Color(0.10, 0.20, 0.38, 0.82)
const C_BLUE_BG := Color(0.07, 0.13, 0.25, 0.58)

const STATS := [
	{"id": "str", "abbr": "STR", "name": "STRENGTH", "title": "Strength", "desc": "Raw might. The arm that carries the greatsword."},
	{"id": "erosion", "abbr": "ERO", "name": "EROSION", "title": "Erosion", "desc": "A corroding touch. A keener eye for weak points, raising CRIT Rate and Break Efficiency."},
	{"id": "con", "abbr": "CON", "name": "CONSTITUTION", "title": "Constitution", "desc": "The body's stubbornness. Endure what would break lesser men."},
]

const ROW_VALUE_W := 56
const ROW_ARROW_W := 26
const ROW_CHEVRON_W := 20
const PANEL_LEFT_W := 470
const PANEL_RIGHT_W := 420
const PANEL_MIN_H := 398

var f_title: Font
var f_caps: Font
var f_body: Font

const ACTION_LEVEL_UP := 0
const ACTION_TRAVEL := 1
const ACTION_LEAVE := 2
const ACTION_LABELS := ["Level Up", "Travel", "Leave"]

var _root: Control
var _center: CenterContainer
var _actions_wrap: MarginContainer
var _actions_panel: PanelContainer
var _actions_site_label: Label
var _actions_hint: Label
var _action_btns: Array[Button] = []
var _action_selected := 0
var _travel_wrap: MarginContainer
var _travel_panel: PanelContainer
var _travel_site_label: Label
var _travel_list: VBoxContainer
var _travel_empty: Label
var _travel_back_btn: Button
var _travel_hint: Label
var _travel_rows: Array[Dictionary] = []
var _travel_selected := 0
var _sites: Array = []
var _current_site_id := ""
var _actions_mode := false
var _view := "ledger"
var _panel: PanelContainer
var _left_panel: PanelContainer
var _right_panel: PanelContainer
var _blood_label: Label
var _blood_preview: Label
var _cost_label: Label
var _level_label: Label
var _level_preview: Label
var _level_name_label: Label
var _blood_name_label: Label
var _cost_name_label: Label
var _hint_label: Label
var _rows: Array[Dictionary] = []
var _base_rows: Dictionary = {}
var _hp_label: Label
var _hp_preview: Label
var _atk_label: Label
var _atk_preview: Label
var _def_label: Label
var _def_preview: Label
var _break_label: Label
var _break_preview: Label
var _offer_btn: Button
var _finish_btn: Button

var _open := false
var _selected := 0
var _level := 1
var _blood := 0
var _stats: Dictionary = {}
var _base_stats: Dictionary = {}
var _cost := 45
var _cost_step := 20
## Queued attribute points per stat id; Confirm spends them all at once.
var _pending: Dictionary = {}


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	f_title = load("res://assets/fonts/CinzelDecorative-Bold.ttf")
	f_caps = load("res://assets/fonts/Cinzel-Regular.ttf")
	f_body = load("res://assets/fonts/CormorantGaramond-Regular.ttf")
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


func _label(text: String, font: Font, size: int, color: Color, outline: int = 3, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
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
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.76))
	b.add_theme_color_override("font_pressed_color", C_GOLD)
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.92, 0.76))
	b.add_theme_color_override("font_disabled_color", Color(0.56, 0.50, 0.45, 0.72))
	b.add_theme_stylebox_override("normal", _panel_style(Color(0.055, 0.048, 0.040, 0.92), Color(0.52, 0.45, 0.36, 0.55), 1, 1))
	b.add_theme_stylebox_override("hover", _panel_style(Color(0.12, 0.10, 0.08, 0.96), Color(0.86, 0.68, 0.44, 0.85), 1, 1))
	b.add_theme_stylebox_override("pressed", _panel_style(Color(0.18, 0.10, 0.08, 0.98), Color(0.95, 0.76, 0.50, 1.0), 1, 1))
	b.add_theme_stylebox_override("focus", _panel_style(Color(0.10, 0.08, 0.06, 0.0), Color(0.86, 0.68, 0.44, 0.8), 1, 1))
	b.add_theme_stylebox_override("disabled", _panel_style(Color(0.035, 0.030, 0.025, 0.72), Color(0.30, 0.26, 0.22, 0.40), 1, 1))
	return b


## Small flat chevron button used to add / remove pending points on a row.
func _chevron_button(glyph: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = glyph
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(ROW_CHEVRON_W, 26)
	b.add_theme_font_override("font", f_body)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", C_GOLD)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.76))
	b.add_theme_color_override("font_pressed_color", C_BLUE)
	b.add_theme_color_override("font_focus_color", C_GOLD)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.50, 0.45, 0.55))
	var empty := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", empty)
	b.add_theme_stylebox_override("pressed", empty)
	b.add_theme_stylebox_override("focus", empty)
	b.add_theme_stylebox_override("disabled", empty)
	b.pressed.connect(callback)
	return b


## A ledger line: name on the left, then current value, arrow, and preview
## value in aligned columns. Chevrons frame the preview on the selected
## attribute row, as in the reference level-up screen.
func _value_row(label_text: String, key: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.name = key + "Row"
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := _label(label_text, f_body, 19, C_IVORY, 3, HORIZONTAL_ALIGNMENT_LEFT)
	nm.name = key + "Name"
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(nm)
	var cur := _label("0", f_body, 19, C_IVORY, 3, HORIZONTAL_ALIGNMENT_RIGHT)
	cur.name = key + "Value"
	cur.custom_minimum_size = Vector2(ROW_VALUE_W, 0)
	row.add_child(cur)
	var arrow := _label("→", f_body, 17, C_ARROW, 3, HORIZONTAL_ALIGNMENT_CENTER)
	arrow.name = key + "Arrow"
	arrow.custom_minimum_size = Vector2(ROW_ARROW_W, 0)
	row.add_child(arrow)
	var prev_box := HBoxContainer.new()
	prev_box.name = key + "PreviewBox"
	prev_box.add_theme_constant_override("separation", 0)
	prev_box.custom_minimum_size = Vector2(ROW_CHEVRON_W * 2 + ROW_VALUE_W, 0)
	prev_box.alignment = BoxContainer.ALIGNMENT_CENTER
	prev_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(prev_box)
	var chev_l := _label("<", f_body, 17, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
	chev_l.name = key + "ChevronLeft"
	chev_l.custom_minimum_size = Vector2(ROW_CHEVRON_W, 0)
	chev_l.visible = false
	prev_box.add_child(chev_l)
	var prev := _label("0", f_body, 19, C_IVORY, 3, HORIZONTAL_ALIGNMENT_CENTER)
	prev.name = key + "Preview"
	prev.custom_minimum_size = Vector2(ROW_VALUE_W, 0)
	prev_box.add_child(prev)
	var chev_r := _label(">", f_body, 17, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
	chev_r.name = key + "ChevronRight"
	chev_r.custom_minimum_size = Vector2(ROW_CHEVRON_W, 0)
	chev_r.visible = false
	prev_box.add_child(chev_r)
	return {"row": row, "name": nm, "value": cur, "arrow": arrow, "preview": prev, "chev_l": chev_l, "chev_r": chev_r}


func _needed_row(label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "BloodNeededRow"
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_name_label = _label(label_text, f_body, 19, C_IVORY, 3, HORIZONTAL_ALIGNMENT_LEFT)
	_cost_name_label.name = "BloodNeededName"
	_cost_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_cost_name_label)
	_cost_label = _label("45", f_body, 19, C_NEEDED, 3, HORIZONTAL_ALIGNMENT_RIGHT)
	_cost_label.name = "BloodNeededValue"
	_cost_label.custom_minimum_size = Vector2(ROW_VALUE_W + ROW_ARROW_W + ROW_CHEVRON_W * 2 + ROW_VALUE_W, 0)
	row.add_child(_cost_label)
	return row


func _separator() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = Color(0.58, 0.50, 0.40, 0.38)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _build() -> void:
	_root = Control.new()
	_root.name = "VigilRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.012, 0.010, 0.008, 0.74)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.name = "ScreenMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 28)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)

	var center := CenterContainer.new()
	center.name = "ScreenCenter"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)
	_center = center

	var content := VBoxContainer.new()
	content.name = "LevelUpContent"
	content.add_theme_constant_override("separation", 10)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(content)

	var columns := HBoxContainer.new()
	columns.name = "Columns"
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_theme_constant_override("separation", 26)
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(columns)

	# ---- Left column: Level / Blood ledger + attributes + Confirm ----------
	var left_col := VBoxContainer.new()
	left_col.name = "LeftColumn"
	left_col.add_theme_constant_override("separation", 8)
	left_col.custom_minimum_size = Vector2(PANEL_LEFT_W, 0)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_child(left_col)

	var title := _label("Level Up", f_title, 32, C_IVORY, 5, HORIZONTAL_ALIGNMENT_LEFT)
	title.name = "MenuTitle"
	left_col.add_child(title)

	_left_panel = PanelContainer.new()
	_left_panel.name = "LevelPanel"
	_left_panel.custom_minimum_size = Vector2(PANEL_LEFT_W, PANEL_MIN_H)
	_left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lp := _panel_style(Color(0.040, 0.036, 0.030, 0.88), Color(0.48, 0.42, 0.34, 0.42), 1, 2)
	lp.content_margin_left = 22
	lp.content_margin_right = 22
	lp.content_margin_top = 18
	lp.content_margin_bottom = 18
	_left_panel.add_theme_stylebox_override("panel", lp)
	_left_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	left_col.add_child(_left_panel)
	_panel = _left_panel

	var left_v := VBoxContainer.new()
	left_v.name = "LevelPanelBody"
	left_v.add_theme_constant_override("separation", 7)
	left_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_panel.add_child(left_v)

	var level_row := _value_row("Level", "Level")
	_level_name_label = level_row["name"]
	_level_label = level_row["value"]
	_level_preview = level_row["preview"]
	left_v.add_child(level_row["row"])

	var blood_row := _value_row("Blood Held", "BloodHeld")
	_blood_name_label = blood_row["name"]
	_blood_label = blood_row["value"]
	_blood_preview = blood_row["preview"]
	left_v.add_child(blood_row["row"])

	left_v.add_child(_needed_row("Blood Needed"))

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_v.add_child(gap)
	left_v.add_child(_separator())
	var attr_gap := Control.new()
	attr_gap.custom_minimum_size = Vector2(0, 3)
	attr_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_v.add_child(attr_gap)

	var attr_head := _label("Attribute Points", f_caps, 15, Color(0.92, 0.86, 0.76), 3, HORIZONTAL_ALIGNMENT_LEFT)
	attr_head.name = "AttributePointsHeading"
	left_v.add_child(attr_head)

	for i in range(STATS.size()):
		var row := PanelContainer.new()
		row.name = "Stat_%s" % str(STATS[i]["id"])
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var h := HBoxContainer.new()
		h.name = "StatRowBody"
		h.add_theme_constant_override("separation", 0)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		var nm := _label(str(STATS[i]["title"]), f_body, 19, C_IVORY, 3, HORIZONTAL_ALIGNMENT_LEFT)
		nm.name = "StatName"
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		var val := _label("10", f_body, 19, C_IVORY, 3, HORIZONTAL_ALIGNMENT_RIGHT)
		val.name = "StatValue"
		val.custom_minimum_size = Vector2(ROW_VALUE_W, 0)
		h.add_child(val)
		var arrow := _label("→", f_body, 17, C_ARROW, 3, HORIZONTAL_ALIGNMENT_CENTER)
		arrow.name = "StatArrow"
		arrow.custom_minimum_size = Vector2(ROW_ARROW_W, 0)
		h.add_child(arrow)
		var chev_l := _chevron_button("<", _remove_point.bind(i))
		chev_l.name = "StatChevronLeft"
		chev_l.visible = false
		h.add_child(chev_l)
		var prev := _label("10", f_body, 19, C_IVORY, 3, HORIZONTAL_ALIGNMENT_CENTER)
		prev.name = "StatPreview"
		prev.custom_minimum_size = Vector2(ROW_VALUE_W, 0)
		h.add_child(prev)
		var chev_r := _chevron_button(">", _add_point.bind(i))
		chev_r.name = "StatChevronRight"
		chev_r.visible = false
		h.add_child(chev_r)
		row.gui_input.connect(_on_row_gui_input.bind(i))
		row.mouse_entered.connect(_on_row_hover.bind(i))
		left_v.add_child(row)
		_rows.append({
			"panel": row, "name": nm, "value": val, "arrow": arrow,
			"preview": prev, "chev_l": chev_l, "chev_r": chev_r,
		})

	var action_row := HBoxContainer.new()
	action_row.name = "ActionButtons"
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation", 14)
	action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(action_row)
	_offer_btn = _button("Confirm", f_body, 19)
	_offer_btn.name = "ConfirmButton"
	_offer_btn.custom_minimum_size = Vector2(164, 42)
	_offer_btn.pressed.connect(_request_level_up)
	action_row.add_child(_offer_btn)
	_finish_btn = _button("Finish", f_body, 19)
	_finish_btn.name = "FinishButton"
	_finish_btn.custom_minimum_size = Vector2(164, 42)
	_finish_btn.pressed.connect(_request_close)
	action_row.add_child(_finish_btn)

	# ---- Right column: Base Stats (HP / ATK / DEF / Break Efficiency) ------
	var right_col := VBoxContainer.new()
	right_col.name = "RightColumn"
	right_col.add_theme_constant_override("separation", 8)
	right_col.custom_minimum_size = Vector2(PANEL_RIGHT_W, 0)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_child(right_col)

	var title_spacer := Control.new()
	title_spacer.custom_minimum_size = Vector2(0, 44)
	title_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(title_spacer)

	_right_panel = PanelContainer.new()
	_right_panel.name = "BaseStatsPanel"
	_right_panel.custom_minimum_size = Vector2(PANEL_RIGHT_W, PANEL_MIN_H)
	_right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rp := _panel_style(Color(0.040, 0.036, 0.030, 0.88), Color(0.48, 0.42, 0.34, 0.42), 1, 2)
	rp.content_margin_left = 22
	rp.content_margin_right = 22
	rp.content_margin_top = 18
	rp.content_margin_bottom = 18
	_right_panel.add_theme_stylebox_override("panel", rp)
	_right_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	right_col.add_child(_right_panel)

	var right_v := VBoxContainer.new()
	right_v.name = "BaseStatsPanelBody"
	right_v.add_theme_constant_override("separation", 8)
	right_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_panel.add_child(right_v)

	var base_head := _label("Base Stats", f_caps, 15, Color(0.92, 0.86, 0.76), 3, HORIZONTAL_ALIGNMENT_LEFT)
	base_head.name = "BaseStatsHeading"
	right_v.add_child(base_head)
	right_v.add_child(_separator())
	var base_gap := Control.new()
	base_gap.custom_minimum_size = Vector2(0, 4)
	base_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_v.add_child(base_gap)

	var base_defs := [["hp", "HP"], ["atk", "ATK"], ["def", "DEF"], ["break", "Break Efficiency"]]
	for entry in base_defs:
		var key := str(entry[0])
		var row_info := _value_row(str(entry[1]), key.to_upper())
		right_v.add_child(row_info["row"])
		_base_rows[key] = row_info
	_hp_label = _base_rows["hp"]["value"]
	_hp_preview = _base_rows["hp"]["preview"]
	_atk_label = _base_rows["atk"]["value"]
	_atk_preview = _base_rows["atk"]["preview"]
	_def_label = _base_rows["def"]["value"]
	_def_preview = _base_rows["def"]["preview"]
	_break_label = _base_rows["break"]["value"]
	_break_preview = _base_rows["break"]["preview"]

	var base_fill := Control.new()
	base_fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	base_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_v.add_child(base_fill)

	_hint_label = _label("W / S  ·  CHOOSE        A / D  OR  < / >  ·  POINTS        ENTER / F  ·  CONFIRM        ESC / TAB / FINISH  ·  LEAVE", f_caps, 10, Color(0.72, 0.64, 0.60, 0.9), 3, HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label.name = "HintLabel"
	content.add_child(_hint_label)

	_build_actions_view()
	_build_travel_view()


func _side_column(wrap_name: String) -> Dictionary:
	var wrap := MarginContainer.new()
	wrap.name = wrap_name
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.add_theme_constant_override("margin_left", 56)
	wrap.add_theme_constant_override("margin_right", 64)
	wrap.add_theme_constant_override("margin_top", 48)
	wrap.add_theme_constant_override("margin_bottom", 44)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.visible = false
	_root.add_child(wrap)
	var row := HBoxContainer.new()
	row.name = wrap_name + "Row"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(row)
	var col := VBoxContainer.new()
	col.name = wrap_name + "Column"
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	return {"wrap": wrap, "col": col}


func _side_panel_style() -> StyleBoxFlat:
	var sb := _panel_style(Color(0.038, 0.033, 0.030, 0.93), Color(0.56, 0.40, 0.34, 0.55), 1, 3)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	return sb


func _row_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := _panel_style(bg, border, 1, 2)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb


## The right-side hub opened at a rest site: a short panel with Level Up,
## Travel and Leave. Selecting Level Up opens the ledger view; Travel opens the
## list of crosses the hunter has already touched; Leave closes the menu.
func _build_actions_view() -> void:
	var frame := _side_column("ActionsView")
	_actions_wrap = frame["wrap"]
	var col: VBoxContainer = frame["col"]
	_actions_panel = PanelContainer.new()
	_actions_panel.name = "ActionPanel"
	_actions_panel.custom_minimum_size = Vector2(372, 0)
	_actions_panel.add_theme_stylebox_override("panel", _side_panel_style())
	_actions_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	col.add_child(_actions_panel)
	var v := VBoxContainer.new()
	v.name = "ActionPanelBody"
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actions_panel.add_child(v)
	var eyebrow := _label("REST SITE", f_caps, 13, C_GOLD, 3, HORIZONTAL_ALIGNMENT_LEFT)
	eyebrow.name = "RestSiteHeading"
	v.add_child(eyebrow)
	_actions_site_label = _label("VIGIL CROSS", f_title, 28, C_IVORY, 5, HORIZONTAL_ALIGNMENT_LEFT)
	_actions_site_label.name = "RestSiteName"
	_actions_site_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_actions_site_label)
	v.add_child(_separator())
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	for i in range(ACTION_LABELS.size()):
		var b := _button(str(ACTION_LABELS[i]), f_body, 21)
		b.name = "Action%d" % i
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(_request_action.bind(i))
		b.mouse_entered.connect(_hover_action.bind(i))
		v.add_child(b)
		_action_btns.append(b)
	var hint_gap := Control.new()
	hint_gap.custom_minimum_size = Vector2(0, 2)
	hint_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hint_gap)
	_actions_hint = _label("W / S  \u00b7  CHOOSE      ENTER / F  \u00b7  SELECT      ESC / TAB  \u00b7  LEAVE", f_caps, 10, Color(0.72, 0.64, 0.60, 0.9), 3, HORIZONTAL_ALIGNMENT_CENTER)
	_actions_hint.name = "ActionsHint"
	_actions_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_actions_hint)


func _build_travel_view() -> void:
	var frame := _side_column("TravelView")
	_travel_wrap = frame["wrap"]
	var col: VBoxContainer = frame["col"]
	_travel_panel = PanelContainer.new()
	_travel_panel.name = "TravelPanel"
	_travel_panel.custom_minimum_size = Vector2(390, 0)
	_travel_panel.add_theme_stylebox_override("panel", _side_panel_style())
	_travel_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	col.add_child(_travel_panel)
	var v := VBoxContainer.new()
	v.name = "TravelPanelBody"
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_travel_panel.add_child(v)
	var eyebrow := _label("WAYSIDE CROSSES", f_caps, 13, C_GOLD, 3, HORIZONTAL_ALIGNMENT_LEFT)
	eyebrow.name = "TravelHeading"
	v.add_child(eyebrow)
	_travel_site_label = _label("Travel", f_title, 30, C_IVORY, 5, HORIZONTAL_ALIGNMENT_LEFT)
	_travel_site_label.name = "TravelTitle"
	v.add_child(_travel_site_label)
	v.add_child(_separator())
	_travel_list = VBoxContainer.new()
	_travel_list.name = "TravelList"
	_travel_list.add_theme_constant_override("separation", 7)
	_travel_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_travel_list)
	_travel_empty = _label("No other cross has been touched.", f_body, 18, C_MUTED, 3, HORIZONTAL_ALIGNMENT_LEFT)
	_travel_empty.name = "TravelEmptyHint"
	_travel_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_travel_empty)
	_travel_back_btn = _button("Back", f_body, 19)
	_travel_back_btn.name = "TravelBackButton"
	_travel_back_btn.focus_mode = Control.FOCUS_NONE
	_travel_back_btn.custom_minimum_size = Vector2(0, 42)
	_travel_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_travel_back_btn.pressed.connect(_back_to_actions)
	v.add_child(_travel_back_btn)
	var hint_gap := Control.new()
	hint_gap.custom_minimum_size = Vector2(0, 2)
	hint_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hint_gap)
	_travel_hint = _label("W / S  \u00b7  CHOOSE      ENTER / F  \u00b7  TRAVEL      ESC / TAB  \u00b7  BACK", f_caps, 10, Color(0.72, 0.64, 0.60, 0.9), 3, HORIZONTAL_ALIGNMENT_CENTER)
	_travel_hint.name = "TravelHint"
	_travel_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_travel_hint)


func _site_display_name() -> String:
	for entry in _sites:
		if entry is Dictionary and str((entry as Dictionary).get("id", "")) == _current_site_id:
			return str((entry as Dictionary).get("name", _current_site_id))
	if _current_site_id == "":
		return "REST SITE"
	return _current_site_id.replace("_", " ").to_upper()


func _rebuild_travel_list() -> void:
	if _travel_list == null:
		return
	for child in _travel_list.get_children():
		_travel_list.remove_child(child)
		child.queue_free()
	_travel_rows.clear()
	var first_other := -1
	for entry in _sites:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry
		var sid := str(d.get("id", ""))
		var nm := str(d.get("name", sid.to_upper()))
		var is_current := sid == _current_site_id
		var b := _button(nm + ("  \u00b7  CURRENT" if is_current else ""), f_body, 20)
		b.name = "TravelRow_%s" % sid
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 48)
		b.disabled = is_current
		b.pressed.connect(_on_travel_row_pressed.bind(sid))
		if not is_current:
			b.mouse_entered.connect(_select_travel_by_id.bind(sid))
		_travel_list.add_child(b)
		_travel_rows.append({"id": sid, "name": nm, "button": b, "current": is_current})
		if not is_current and first_other < 0:
			first_other = _travel_rows.size() - 1
	_travel_selected = first_other if first_other >= 0 else 0
	if _travel_empty != null:
		_travel_empty.visible = first_other < 0
	_paint_travel_rows()


func _paint_action_buttons() -> void:
	for i in range(_action_btns.size()):
		var b := _action_btns[i]
		if b == null or not is_instance_valid(b):
			continue
		var selected := i == _action_selected
		var bg := Color(0.20, 0.08, 0.08, 0.96) if selected else Color(0.055, 0.048, 0.040, 0.92)
		var border := Color(0.92, 0.34, 0.30, 0.9) if selected else Color(0.52, 0.45, 0.36, 0.55)
		b.add_theme_stylebox_override("normal", _row_style(bg, border))
		b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.76) if selected else C_IVORY)


func _paint_travel_rows() -> void:
	for i in range(_travel_rows.size()):
		var info: Dictionary = _travel_rows[i]
		var b: Button = info["button"] as Button
		if b == null or not is_instance_valid(b):
			continue
		var is_current := bool(info["current"])
		var selected := i == _travel_selected and not is_current
		var bg := Color(0.055, 0.048, 0.040, 0.92)
		var border := Color(0.52, 0.45, 0.36, 0.55)
		var fg := C_IVORY
		if is_current:
			bg = Color(0.03, 0.028, 0.025, 0.8)
			border = Color(0.32, 0.28, 0.24, 0.35)
			fg = Color(0.62, 0.56, 0.50, 0.8)
		elif selected:
			bg = Color(0.20, 0.08, 0.08, 0.96)
			border = Color(0.92, 0.34, 0.30, 0.9)
			fg = Color(1.0, 0.92, 0.76)
		var sb := _row_style(bg, border)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("disabled", sb)
		b.add_theme_color_override("font_color", fg)
		b.add_theme_color_override("font_disabled_color", fg)


func _set_view(view: String) -> void:
	_view = view
	if _center != null:
		_center.visible = view == "ledger"
	if _actions_wrap != null:
		_actions_wrap.visible = view == "actions"
	if _travel_wrap != null:
		_travel_wrap.visible = view == "travel"
	if _hint_label != null:
		if _actions_mode:
			_hint_label.text = "W / S  \u00b7  CHOOSE        A / D  OR  < / >  \u00b7  POINTS        ENTER / F  \u00b7  CONFIRM        ESC / TAB / FINISH  \u00b7  BACK"
		else:
			_hint_label.text = "W / S  \u00b7  CHOOSE        A / D  OR  < / >  \u00b7  POINTS        ENTER / F  \u00b7  CONFIRM        ESC / TAB / FINISH  \u00b7  LEAVE"
	if view == "actions":
		_paint_action_buttons()
	elif view == "travel":
		_paint_travel_rows()
	elif view == "ledger":
		_redraw()


func open(level: int, blood: int, stats: Dictionary, cost: int, base_stats: Dictionary = {}, cost_step: int = 20, actions_mode: bool = false, sites: Array = [], current_site_id: String = "") -> void:
	_open = true
	_selected = 0
	_actions_mode = actions_mode
	_sites = sites.duplicate(true)
	_current_site_id = current_site_id
	_action_selected = 0
	visible = true
	refresh(level, blood, stats, cost, base_stats, cost_step)
	if _actions_site_label != null:
		_actions_site_label.text = _site_display_name()
	_rebuild_travel_list()
	if _actions_mode:
		_set_view("actions")
	else:
		_set_view("ledger")


func close(silent: bool = false) -> void:
	_open = false
	visible = false
	_view = "ledger"
	_actions_mode = false
	_reset_pending()
	if not silent:
		closed.emit()


func is_open() -> bool:
	return _open


func refresh(level: int, blood: int, stats: Dictionary, cost: int, base_stats: Dictionary = {}, cost_step: int = 20) -> void:
	_level = maxi(1, level)
	_blood = maxi(0, blood)
	_stats = stats.duplicate()
	_cost = maxi(1, cost)
	_cost_step = maxi(0, cost_step)
	_reset_pending()
	if base_stats.is_empty():
		_base_stats = _derive_base_stats()
	else:
		_base_stats = base_stats.duplicate()
	_redraw()


func _derive_base_stats() -> Dictionary:
	var ps := PlayerStats.load_base()
	ps.apply_attributes(_stats)
	return {"hp": ps.hp, "atk": ps.atk, "def": ps.def, "break": ps.break_efficiency}


func _reset_pending() -> void:
	_pending = {}
	for entry in STATS:
		_pending[str(entry["id"])] = 0


func _pending_of(stat_id: String) -> int:
	return int(_pending.get(stat_id, 0))


func _pending_total() -> int:
	var total := 0
	for entry in STATS:
		total += _pending_of(str(entry["id"]))
	return total


## Blood needed for `points` queued offerings from the current level; every
## offering raises the level and therefore the price of the next one.
func _cost_for_points(points: int) -> int:
	if points <= 0:
		return 0
	return points * _cost + _cost_step * points * (points - 1) / 2


func _fmt_stat(value: float) -> String:
	if absf(value - roundf(value)) < 0.05:
		return "%d" % roundi(value)
	return "%.1f" % value


func _redraw() -> void:
	var total_points := _pending_total()
	var total_cost := _cost_for_points(total_points)
	var affordable := total_points > 0 and _blood >= total_cost
	var level_next := _level + total_points if total_points > 0 else _level
	var blood_next := maxi(0, _blood - total_cost) if total_points > 0 else _blood
	if _level_label != null:
		_level_label.text = str(_level)
	if _level_preview != null:
		_level_preview.text = str(level_next)
	if _blood_label != null:
		_blood_label.text = str(_blood)
	if _blood_preview != null:
		_blood_preview.text = str(blood_next)
	if _cost_label != null:
		# Blood Needed previews the next offering's price at the previewed
		# level, so queueing a point (before Confirm) raises it by cost_step
		# per queued level: 45 -> 65 -> 85 ...
		_cost_label.text = str(_cost + _cost_step * total_points)

	for i in range(_rows.size()):
		var stat_id := str(STATS[i]["id"])
		var score := int(_stats.get(stat_id, 10))
		var next_score := score + _pending_of(stat_id)
		var val: Label = _rows[i]["value"]
		val.text = str(score)
		var prev: Label = _rows[i]["preview"]
		prev.text = str(next_score)
		_paint_row(i)

	var fallback_ps := PlayerStats.load_base()
	var hp_cur := float(_base_stats.get("hp", fallback_ps.hp))
	var atk_cur := float(_base_stats.get("atk", fallback_ps.atk))
	var def_cur := float(_base_stats.get("def", 0.0))
	var break_cur := float(_base_stats.get("break", PlayerStats.BASE_BREAK_EFFICIENCY))
	var hp_next := hp_cur + PlayerStats.HP_PER_CON * _pending_of("con")
	var atk_next := atk_cur + PlayerStats.ATK_PER_STR * _pending_of("str")
	var def_next := def_cur + PlayerStats.DEF_PER_CON * _pending_of("con")
	var break_next := break_cur + PlayerStats.BREAK_EFFICIENCY_PER_EROSION * _pending_of("erosion")
	_set_base_row("hp", hp_cur, hp_next)
	_set_base_row("atk", atk_cur, atk_next)
	_set_base_row("def", def_cur, def_next)
	_set_base_row("break", break_cur, break_next)

	if _offer_btn != null:
		_offer_btn.disabled = not affordable
		_offer_btn.text = "Confirm"


func _set_base_row(key: String, current: float, next_value: float) -> void:
	if not _base_rows.has(key):
		return
	var info: Dictionary = _base_rows[key]
	var cur_label: Label = info["value"]
	var prev_label: Label = info["preview"]
	cur_label.text = _fmt_stat(current)
	prev_label.text = _fmt_stat(next_value)
	var increased := next_value > current + 0.0001
	var tint := C_BLUE if increased else C_IVORY
	var nm: Label = info["name"]
	if nm != null:
		nm.add_theme_color_override("font_color", tint)
	cur_label.add_theme_color_override("font_color", tint)
	prev_label.add_theme_color_override("font_color", tint)
	var arrow: Label = info["arrow"]
	if arrow != null:
		arrow.add_theme_color_override("font_color", C_BLUE if increased else C_ARROW)


func _paint_row(i: int) -> void:
	if i < 0 or i >= _rows.size():
		return
	var row: PanelContainer = _rows[i]["panel"]
	var selected := i == _selected
	var stat_id := str(STATS[i]["id"])
	var boosted := _pending_of(stat_id) > 0
	var bg := Color(0.055, 0.048, 0.040, 0.30)
	var border := Color(0.42, 0.36, 0.29, 0.14)
	if boosted:
		bg = C_BLUE_BG_SELECTED if selected else C_BLUE_BG
		border = C_BLUE_BORDER if selected else Color(0.46, 0.72, 1.0, 0.45)
	elif selected:
		bg = Color(0.30, 0.26, 0.21, 0.72)
		border = Color(0.72, 0.62, 0.46, 0.48)
	var sb := _panel_style(bg, border, 1, 1)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	row.add_theme_stylebox_override("panel", sb)
	var text_color := C_BLUE if boosted else (Color(1.0, 0.92, 0.78) if selected else C_IVORY)
	var nm: Label = _rows[i]["name"]
	if nm != null:
		nm.add_theme_color_override("font_color", text_color)
	var val: Label = _rows[i]["value"]
	if val != null:
		val.add_theme_color_override("font_color", text_color)
	var prev: Label = _rows[i]["preview"]
	if prev != null:
		prev.add_theme_color_override("font_color", C_BLUE if boosted else C_IVORY)
	var arrow: Label = _rows[i]["arrow"]
	if arrow != null:
		arrow.add_theme_color_override("font_color", C_BLUE if boosted else C_ARROW)
	var chev_l = _rows[i]["chev_l"]
	var chev_r = _rows[i]["chev_r"]
	for chev in [chev_l, chev_r]:
		if chev != null:
			chev.visible = selected
			chev.add_theme_color_override("font_color", C_BLUE if boosted else C_GOLD)
			chev.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.76) if not boosted else Color(0.72, 0.86, 1.0))


func _play_ui_sound(method_name: String) -> void:
	if not is_instance_valid(Engine.get_main_loop()):
		return
	var tree := Engine.get_main_loop() as SceneTree
	# The audio director can sit under the main scene or under a standalone
	# level (Ink Stair), so find it by group rather than by a fixed path.
	var audio: Node = tree.get_first_node_in_group("game_audio")
	if audio == null:
		audio = tree.root.get_node_or_null("Audio")
	if audio != null and audio.has_method(method_name):
		audio.call(method_name)


func _select(i: int) -> void:
	if not _open or i < 0 or i >= _rows.size() or i == _selected:
		return
	_selected = i
	_redraw()
	_play_ui_sound("play_ui_hover")


## Queue one more point into attribute row `i`, capped by the total blood
## the hunter can currently afford across every queued offering.
func _add_point(i: int) -> void:
	if not _open or i < 0 or i >= _rows.size():
		return
	_selected = i
	var total := _pending_total()
	if _blood < _cost_for_points(total + 1):
		_shake_cost()
		_redraw()
		return
	var stat_id := str(STATS[i]["id"])
	_pending[stat_id] = _pending_of(stat_id) + 1
	_redraw()
	_play_ui_sound("play_clock_tick")


## Remove one queued point from attribute row `i` (never below zero).
func _remove_point(i: int) -> void:
	if not _open or i < 0 or i >= _rows.size():
		return
	_selected = i
	var stat_id := str(STATS[i]["id"])
	var queued := _pending_of(stat_id)
	if queued <= 0:
		_redraw()
		return
	_pending[stat_id] = queued - 1
	_redraw()
	_play_ui_sound("play_clock_tick")


func _request_level_up() -> void:
	if not _open:
		return
	var total_points := _pending_total()
	if total_points <= 0:
		return
	var total_cost := _cost_for_points(total_points)
	if _blood < total_cost:
		_shake_cost()
		return
	var queue: Array[String] = []
	for entry in STATS:
		var stat_id := str(entry["id"])
		for _k in range(_pending_of(stat_id)):
			queue.append(stat_id)
	for stat_id in queue:
		level_up_requested.emit(stat_id)
	if _open and _pending_total() > 0:
		_reset_pending()
		_redraw()
	_play_ui_sound("play_clock_tick")


func _request_close() -> void:
	if not _open:
		return
	if _view == "ledger" and _actions_mode:
		_back_to_actions()
		return
	close(false)


func _back_to_actions() -> void:
	if not _open:
		return
	_reset_pending()
	_set_view("actions")


func _select_action(i: int) -> void:
	if not _open or _view != "actions":
		return
	i = clampi(i, 0, ACTION_LABELS.size() - 1)
	if i == _action_selected:
		return
	_action_selected = i
	_paint_action_buttons()
	_play_ui_sound("play_ui_hover")


func _hover_action(i: int) -> void:
	if _view == "actions":
		_select_action(i)


func _request_action(i: int) -> void:
	if not _open or _view != "actions":
		return
	_action_selected = clampi(i, 0, ACTION_LABELS.size() - 1)
	_paint_action_buttons()
	_play_ui_sound("play_ui_confirm")
	if _action_selected == ACTION_LEVEL_UP:
		_selected = 0
		_reset_pending()
		_set_view("ledger")
	elif _action_selected == ACTION_TRAVEL:
		_set_view("travel")
	elif _action_selected == ACTION_LEAVE:
		close(false)


func _select_travel_by_id(site_id: String) -> void:
	if not _open or _view != "travel":
		return
	for i in range(_travel_rows.size()):
		if str(_travel_rows[i]["id"]) == site_id and not bool(_travel_rows[i]["current"]):
			if i != _travel_selected:
				_travel_selected = i
				_paint_travel_rows()
				_play_ui_sound("play_ui_hover")
			return


func _on_travel_row_pressed(site_id: String) -> void:
	if not _open or _view != "travel" or site_id == _current_site_id:
		return
	for i in range(_travel_rows.size()):
		if str(_travel_rows[i]["id"]) == site_id:
			_travel_selected = i
			break
	_paint_travel_rows()
	_request_travel()


func _move_travel(step: int) -> void:
	var n := _travel_rows.size()
	if n == 0:
		return
	var idx := clampi(_travel_selected, 0, n - 1)
	for _k in range(n):
		idx = (idx + step + n) % n
		if not bool(_travel_rows[idx]["current"]):
			break
	if idx != _travel_selected:
		_travel_selected = idx
		_paint_travel_rows()
		_play_ui_sound("play_ui_hover")


func _request_travel() -> void:
	if not _open or _view != "travel" or _travel_rows.is_empty():
		return
	var info: Dictionary = _travel_rows[clampi(_travel_selected, 0, _travel_rows.size() - 1)]
	if bool(info["current"]):
		return
	_play_ui_sound("play_ui_confirm")
	travel_requested.emit(str(info["id"]))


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
			_redraw()


func _on_row_hover(i: int) -> void:
	_select(i)


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed:
			return
		if _view == "actions":
			if key.echo:
				return
			match key.keycode:
				KEY_ESCAPE, KEY_TAB:
					get_viewport().set_input_as_handled()
					_request_close()
				KEY_UP, KEY_W:
					get_viewport().set_input_as_handled()
					_select_action((_action_selected - 1 + ACTION_LABELS.size()) % ACTION_LABELS.size())
				KEY_DOWN, KEY_S:
					get_viewport().set_input_as_handled()
					_select_action((_action_selected + 1) % ACTION_LABELS.size())
				KEY_ENTER, KEY_KP_ENTER, KEY_F, KEY_SPACE:
					get_viewport().set_input_as_handled()
					_request_action(_action_selected)
			return
		if _view == "travel":
			if key.echo:
				return
			match key.keycode:
				KEY_ESCAPE, KEY_TAB:
					get_viewport().set_input_as_handled()
					_back_to_actions()
				KEY_LEFT, KEY_A, KEY_UP, KEY_W:
					get_viewport().set_input_as_handled()
					_move_travel(-1)
				KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S:
					get_viewport().set_input_as_handled()
					_move_travel(1)
				KEY_ENTER, KEY_KP_ENTER, KEY_F, KEY_SPACE:
					get_viewport().set_input_as_handled()
					_request_travel()
			return
		# A / D (and Left / Right) allocate or remove queued attribute points;
		# key repeat is allowed so holding the key keeps adding points.
		match key.keycode:
			KEY_A, KEY_LEFT:
				get_viewport().set_input_as_handled()
				_remove_point(_selected)
				return
			KEY_D, KEY_RIGHT:
				get_viewport().set_input_as_handled()
				_add_point(_selected)
				return
		if key.echo:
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
