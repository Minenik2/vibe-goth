class_name CharacterMenu
extends CanvasLayer
## The hunter's character screen (opened with the `character_menu` binding, C
## by default). A dedicated 3D stage renders the hunter on the right side of
## the screen against a blood-moon apse while the left column carries the
## hunter's record: soul level, banked blood, vitality and the three D&D-style
## attributes (STR / ERO / CON), plus weapon, gear and talent pages.
##
## The top tab bar (CHARACTER / WEAPON / GEAR / TALENTS) is clickable or driven
## with A / D: switching tabs smoothly orbits and re-frames the stage camera,
## swaps the hunter into a tab-specific stance and fades the new page in.
## Built entirely in code, like the HUD, pause menu and Vigil Flame screen.

signal closed

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_ROSE := Color(0.86, 0.44, 0.42)
const C_CRIMSON := Color(0.82, 0.24, 0.24)
const C_MUTED := Color(0.72, 0.66, 0.62, 0.88)
const C_DIM := Color(0.52, 0.47, 0.45, 0.82)

const TAB_IDS := ["character", "weapon", "gear", "talents"]
const TABS := [
	{"id": "character", "label": "CHARACTER", "index": "01"},
	{"id": "weapon", "label": "WEAPON", "index": "02"},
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
	{"id": "str", "abbr": "STR", "name": "STRENGTH", "desc": "Raw might. The arm that carries the greatsword."},
	{"id": "erosion", "abbr": "ERO", "name": "EROSION", "desc": "A corroding touch. A keener eye for weak points, raising CRIT Rate and Break Efficiency."},
	{"id": "con", "abbr": "CON", "name": "CONSTITUTION", "desc": "The body's stubbornness. Endure what would break lesser men."},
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

## Hover text for the Break Efficiency info circle in the stat sheet.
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

const ATTACK_NOTES := [
	"A falling diagonal cut from the upper right.",
	"A backhand sweep rising from the low left.",
	"A two-handed overhead cleave.",
	"A full turn that carves everything around you.",
	"A coiled leap into an executioner's smash.",
]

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
		"id": "skill", "badge": "E", "name": "Skill Upgrade", "emblem": "gun",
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
		"id": "ultimate", "badge": "Q", "name": "Ultimate Upgrade", "emblem": "wrath",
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
var _stat_sheet_panel: PanelContainer
var _stat_sheet_close_btn: Button
var _stat_sheet_base_rows: Array[Dictionary] = []
var _stat_sheet_advanced_rows: Array[Dictionary] = []
var _stat_sheet_values: Dictionary = {}
var _stat_sheet_bonus: Dictionary = {}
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
var _weapon_dmg_chip: Label
var _weapon_dmg_labels: Array[Label] = []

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
	_build()


func _spaced(base: Font, spacing: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	return fv


# ---------------------------------------------------------------------------
# Public API (driven by main.gd)
# ---------------------------------------------------------------------------

func open(level: int, blood: int, stats: Dictionary, cost: int, hp: float = 100.0, max_hp: float = 100.0, atk: float = 100.0, def_value: float = -1.0, crit_rate_value: float = -1.0, crit_dmg_value: float = -1.0, break_value: float = -1.0) -> void:
	_open = true
	visible = true
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_filter_enabled(GameSettings.psx_filter)
	refresh(level, blood, stats, cost, hp, max_hp, atk, def_value, crit_rate_value, crit_dmg_value, break_value)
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
## derived from the D&D attributes.
func refresh(level: int, blood: int, stats: Dictionary, cost: int, hp: float = 100.0, max_hp: float = 100.0, atk: float = 100.0, def_value: float = -1.0, crit_rate_value: float = -1.0, crit_dmg_value: float = -1.0, break_value: float = -1.0) -> void:
	_level = maxi(1, level)
	_blood = maxi(0, blood)
	_stats = stats.duplicate()
	_cost = maxi(1, cost)
	_hp = hp
	_max_hp = maxf(1.0, max_hp)
	_atk = maxf(1.0, atk)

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
		var mod_label: Label = _stat_rows[i]["mod"]
		val_label.text = str(score)
		var mod := _modifier(score)
		mod_label.text = "%+d" % mod
		mod_label.add_theme_color_override("font_color", C_GOLD if mod > 0 else Color(0.78, 0.68, 0.62, 0.9))
	var ps := PlayerStats.new()
	ps.apply_attributes(_stats)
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
	var sheet_values := {
		"hp": str(roundi(_max_hp)),
		"atk": str(roundi(_atk)),
		"def": str(roundi(stat_def)),
		"crit_rate": "%.1f%%" % (stat_crit_rate * 100.0),
		"crit_dmg": "%.1f%%" % (stat_crit_dmg * 100.0),
		"break": str(roundi(stat_break)),
	}
	for key in sheet_values:
		if _stat_sheet_values.has(key):
			(_stat_sheet_values[key] as Label).text = str(sheet_values[key])
	var sheet_bonus := {
		"hp": [ps.bonus_hp, roundi(ps.bonus_hp)],
		"atk": [ps.bonus_atk, roundi(ps.bonus_atk)],
		"def": [ps.bonus_def, roundi(ps.bonus_def)],
	}
	for key in sheet_bonus:
		if _stat_sheet_bonus.has(key):
			var entry: Array = sheet_bonus[key]
			var bonus_label: Label = _stat_sheet_bonus[key]
			var bonus_val := int(entry[1])
			bonus_label.text = "+%d" % bonus_val
			bonus_label.visible = float(entry[0]) > 0.0001
	_paint_stat_rows()
	_refresh_weapon_page()
	_refresh_talent_detail_costs()
	_refresh_hint()


func _refresh_hint() -> void:
	if _hint_label == null:
		return
	if _stat_sheet_open:
		_hint_label.visible = true
		_hint_label.text = "ESC / CLICK OUTSIDE  ·  CLOSE STAT SHEET"
		return
	var close_key := GameSettings.binding_text_short("character_menu")
	if close_key == "UNBOUND" or close_key == "":
		close_key = "C"
	if _active_tab == 3:
		# The Talents page is a clean full-screen constellation: no left-column
		# text or footer chrome, only the arc and the click-to-open detail panel.
		_hint_label.visible = false
		_hint_label.text = ""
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
	_active_tab = index
	_close_stat_sheet(true)
	if _level_chip_label != null:
		_level_chip_label.text = "Lv. %d" % _level
	_style_tabs()
	for i in range(_tab_roots.size()):
		_tab_roots[i].visible = i == index
	# The Talents page has no left record column: the stage and the curved
	# constellation fill the screen. Every other page restores the left column.
	if _scroll != null:
		_scroll.visible = index != 3
	if _left_shade != null:
		_left_shade.visible = index != 3
	if _brand != null:
		_brand.visible = index != 3
	if _talent_arc != null:
		_talent_arc.visible = index == 3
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
	_add_page(_build_weapon_page())
	_add_page(_build_gear_page())
	_add_page(_build_talents_page())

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
	page.add_child(_section("ATTRIBUTES", "D&D ABILITY SCORES"))
	for i in range(STATS.size()):
		var row := PanelContainer.new()
		row.name = "StatRow_%s" % str(STATS[i]["id"])
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		var abbr := _label(str(STATS[i]["abbr"]), f_caps_med, 13, C_GOLD, 3)
		abbr.custom_minimum_size = Vector2(46, 0)
		h.add_child(abbr)
		var nm := _label(str(STATS[i]["name"]), f_caps_med, 13, C_IVORY, 3)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		var val := _label("10", f_title, 21, C_IVORY, 4, HORIZONTAL_ALIGNMENT_RIGHT)
		val.custom_minimum_size = Vector2(44, 0)
		h.add_child(val)
		var mod := _label("+0", f_caps_med, 12, Color(0.78, 0.68, 0.62, 0.9), 3, HORIZONTAL_ALIGNMENT_CENTER)
		mod.custom_minimum_size = Vector2(52, 0)
		h.add_child(mod)
		row.gui_input.connect(_on_stat_gui_input.bind(i))
		row.mouse_entered.connect(_on_stat_hover.bind(i))
		page.add_child(row)
		_stat_rows.append({"panel": row, "value": val, "mod": mod})

	var desc_panel := _panel_box(16, 9)
	page.add_child(desc_panel)
	_stat_desc_label = _label("", f_body_i, 17, Color(0.86, 0.80, 0.76, 0.94), 3)
	_stat_desc_label.name = "StatDescription"
	_stat_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stat_desc_label.custom_minimum_size = Vector2(0, 44)
	desc_panel.add_child(_stat_desc_label)

	return page


func _modifier(score: int) -> int:
	return floori((score - 10) / 2.0)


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
		var abbr_label := row.get_child(0).get_child(0) as Label
		if abbr_label != null:
			abbr_label.add_theme_color_override("font_color", C_GOLD if selected else Color(0.76, 0.62, 0.44, 0.9))
	if _stat_desc_label != null and _selected_stat >= 0 and _selected_stat < STATS.size():
		var info: Dictionary = STATS[_selected_stat]
		var stat_id := str(info["id"])
		var score := int(_stats.get(stat_id, 10))
		_stat_desc_label.text = "%s  (%s)  —  modifier %+d\n%s" % [str(info["name"]), str(info["abbr"]), _modifier(score), str(info["desc"])]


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
		_play_ui("play_ui_confirm")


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
	_set_break_tip_visible(false)
	_stat_sheet.visible = true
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
	_paint_stat_strip()
	if was_open:
		_refresh_hint()
		if not silent:
			_play_ui("play_ui_hover")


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


func _on_break_info_hover(inside: bool) -> void:
	if not _stat_sheet_open:
		return
	_set_break_tip_visible(inside)


func _on_break_info_pressed() -> void:
	if _stat_sheet_open and _stat_sheet_tip != null:
		_set_break_tip_visible(not _stat_sheet_tip.visible)


## Builds the stat sheet overlay: a dark centered panel showing Base Stats
## (HP / ATK / DEF / CRIT Rate / CRIT DMG) and Advanced Stats (Break Efficiency
## only, with a circled info button explaining the break meter on hover).
func _build_stat_sheet() -> void:
	_stat_sheet = Control.new()
	_stat_sheet.name = "StatSheet"
	_stat_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stat_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_stat_sheet.visible = false
	_stat_sheet.gui_input.connect(_on_stat_sheet_scrim_input)
	_root.add_child(_stat_sheet)

	var scrim := ColorRect.new()
	scrim.name = "StatSheetScrim"
	scrim.color = Color(0.010, 0.006, 0.014, 0.66)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_sheet.add_child(scrim)

	var center := CenterContainer.new()
	center.name = "StatSheetCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_sheet.add_child(center)

	_stat_sheet_panel = PanelContainer.new()
	_stat_sheet_panel.name = "StatSheetPanel"
	_stat_sheet_panel.custom_minimum_size = Vector2(648, 0)
	_stat_sheet_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sheet_sb := _flat(Color(0.030, 0.022, 0.034, 0.97), Color(0.80, 0.58, 0.38, 0.72), 1, 4, 28, 22, 4)
	sheet_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	sheet_sb.shadow_size = 24
	_stat_sheet_panel.add_theme_stylebox_override("panel", sheet_sb)
	center.add_child(_stat_sheet_panel)

	var v := VBoxContainer.new()
	v.name = "StatSheetBody"
	v.add_theme_constant_override("separation", 8)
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

	# Base Stats.
	var base_head := HBoxContainer.new()
	base_head.name = "BaseStatsHeader"
	base_head.add_theme_constant_override("separation", 12)
	base_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(base_head)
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
	for info in STAT_SUMMARY:
		var sid := str(info["id"])
		var row := _build_stat_sheet_row(sid, str(info["sheet_label"]), str(info["icon"]), true, "")
		v.add_child(row["panel"])
		_stat_sheet_base_rows.append({"id": sid, "label": row["label"], "value": row["value"], "icon": row["icon"], "panel": row["panel"]})
		_stat_sheet_values[sid] = row["value"]
		if row.has("bonus"):
			_stat_sheet_bonus[sid] = row["bonus"]

	# Advanced Stats: Break Efficiency only, with circled info button + tooltip.
	var adv_head := HBoxContainer.new()
	adv_head.name = "AdvancedStatsHeader"
	adv_head.add_theme_constant_override("separation", 12)
	adv_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(adv_head)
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

	# Tooltip shown above the Break Efficiency row on info-button hover.
	_stat_sheet_tip = PanelContainer.new()
	_stat_sheet_tip.name = "BreakEfficiencyTip"
	_stat_sheet_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip_sb := _flat(Color(0.085, 0.060, 0.072, 0.98), Color(0.95, 0.70, 0.46, 0.86), 1, 3, 14, 9)
	tip_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	tip_sb.shadow_size = 10
	_stat_sheet_tip.add_theme_stylebox_override("panel", tip_sb)
	_stat_sheet_tip.visible = false
	v.add_child(_stat_sheet_tip)
	_stat_sheet_tip_label = _label(BREAK_EFFICIENCY_HELP, f_body_i, 16, C_IVORY, 3)
	_stat_sheet_tip_label.name = "BreakEfficiencyTipLabel"
	_stat_sheet_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stat_sheet_tip_label.custom_minimum_size = Vector2(560, 0)
	_stat_sheet_tip.add_child(_stat_sheet_tip_label)

	_stat_sheet_advanced_rows.clear()
	var break_row := _build_stat_sheet_row("break", "Break Efficiency", "break", false, "info")
	v.add_child(break_row["panel"])
	_break_efficiency_label = break_row["value"] as Label
	_break_efficiency_label.name = "BreakEfficiencyValue"
	_break_efficiency_label.text = "10"
	_break_info_button = break_row["info"] as Button
	_break_info_button.name = "BreakInfoButton"
	_break_info_button.tooltip_text = BREAK_EFFICIENCY_HELP
	_break_info_button.mouse_entered.connect(_on_break_info_hover.bind(true))
	_break_info_button.mouse_exited.connect(_on_break_info_hover.bind(false))
	_break_info_button.pressed.connect(_on_break_info_pressed)
	_stat_sheet_values["break"] = _break_efficiency_label
	_stat_sheet_advanced_rows.append({"id": "break", "label": break_row["label"], "value": _break_efficiency_label, "icon": break_row["icon"], "panel": break_row["panel"], "info": _break_info_button})


func _build_stat_sheet_row(key: String, row_label: String, icon_kind: String, has_bonus: bool, trailing: String) -> Dictionary:
	var panel := PanelContainer.new()
	panel.name = "StatSheetRow_%s" % key
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _flat(Color(0.060, 0.044, 0.058, 0.86), Color(0.45, 0.35, 0.30, 0.35), 1, 2, 14, 9))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(h)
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
	if trailing != "info":
		var chev := _label("›", f_body, 20, C_MUTED, 3, HORIZONTAL_ALIGNMENT_CENTER)
		chev.custom_minimum_size = Vector2(18, 0)
		chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(chev)
	var out := {"panel": panel, "label": nm, "value": val, "icon": icon}
	if bonus != null:
		out["bonus"] = bonus
	if info_btn != null:
		out["info"] = info_btn
	return out


# ---- WEAPON page ------------------------------------------------------------

func _build_weapon_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 9)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var head := _label("VESPER", f_title, 44, C_IVORY, 6)
	head.add_theme_color_override("font_shadow_color", Color(0.45, 0.05, 0.08, 0.55))
	head.add_theme_constant_override("shadow_offset_y", 3)
	page.add_child(head)
	page.add_child(_label("GREATSWORD  ·  THE EVENING BLADE", f_caps_med, 12, C_GOLD, 3))
	var flavor := _label("A dhampir's greatsword, heavy as a verdict. Its fuller drinks the moonlight and gives it back as a cold blue edge.", f_body_i, 19, Color(0.86, 0.79, 0.74, 0.92), 3)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(flavor)

	# Summary chips built from the live ATK-scaled attack table.
	var dmg_min := 9999.0
	var dmg_max := 0.0
	var reach := 0.0
	for i in range(HunterPlayer.ATTACKS.size()):
		var a: Dictionary = HunterPlayer.ATTACKS[i]
		var scaled := HunterPlayer.strike_damage_at(_atk, i + 1)
		dmg_min = minf(dmg_min, scaled)
		dmg_max = maxf(dmg_max, scaled)
		reach = maxf(reach, float(a["range"]))
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(chips)
	var dmg_chip := _weapon_chip("DAMAGE", "%d – %d" % [roundi(dmg_min), roundi(dmg_max)])
	_weapon_dmg_chip = dmg_chip.get_child(0).get_child(1) as Label
	chips.add_child(dmg_chip)
	chips.add_child(_weapon_chip("HITS", "%d" % HunterPlayer.ATTACKS.size()))
	chips.add_child(_weapon_chip("REACH", "%.1f m" % reach))

	page.add_child(_section("FIVE-HIT CHAIN", "TAP ATTACK TO CONTINUE"))
	var romans := ["I", "II", "III", "IV", "V"]
	for i in range(HunterPlayer.ATTACKS.size()):
		var attack: Dictionary = HunterPlayer.ATTACKS[i]
		var panel := _panel_box(14, 8)
		page.add_child(panel)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(h)
		var num := _label(str(romans[i]), f_caps_med, 13, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
		num.custom_minimum_size = Vector2(28, 0)
		num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(num)
		var txt := VBoxContainer.new()
		txt.add_theme_constant_override("separation", -2)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(txt)
		txt.add_child(_label(str(attack["name"]).to_upper(), f_caps_med, 14, C_IVORY, 3))
		var note := _label(str(ATTACK_NOTES[mini(i, ATTACK_NOTES.size() - 1)]), f_body_i, 17, C_MUTED, 3)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.add_child(note)
		var dmg := _label("%d" % roundi(HunterPlayer.strike_damage_at(_atk, i + 1)), f_title, 22, C_ROSE, 4, HORIZONTAL_ALIGNMENT_RIGHT)
		dmg.custom_minimum_size = Vector2(52, 0)
		dmg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dmg)
		_weapon_dmg_labels.append(dmg)

	var foot := _label("Each swing steps the hunter forward. The fifth — Vesper's Verdict — ends anything still standing.", f_body_i, 17, Color(0.78, 0.70, 0.66, 0.88), 3)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(foot)
	return page


func _weapon_chip(caption: String, value: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(Color(0.052, 0.036, 0.046, 0.82), Color(0.62, 0.44, 0.32, 0.45), 1, 2, 14, 7))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(_label(caption, f_caps_small, 10, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(_label(value, f_title, 20, C_IVORY, 4, HORIZONTAL_ALIGNMENT_CENTER))
	return p


## Refreshes the Weapon page damage readouts from the hunter's live ATK: every
## strike's base damage scales by ATK / PlayerStats.REFERENCE_ATK.
func _refresh_weapon_page() -> void:
	if HunterPlayer.ATTACKS.is_empty():
		return
	var dmg_min := 9999.0
	var dmg_max := 0.0
	for i in range(HunterPlayer.ATTACKS.size()):
		var dmg_value := HunterPlayer.strike_damage_at(_atk, i + 1)
		dmg_min = minf(dmg_min, dmg_value)
		dmg_max = maxf(dmg_max, dmg_value)
		if i < _weapon_dmg_labels.size() and _weapon_dmg_labels[i] != null:
			_weapon_dmg_labels[i].text = "%d" % roundi(dmg_value)
	if _weapon_dmg_chip != null:
		_weapon_dmg_chip.text = "%d – %d" % [roundi(dmg_min), roundi(dmg_max)]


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
		_play_ui("play_ui_hover")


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
	_play_ui("play_ui_confirm")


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
			_play_ui("play_ui_hover")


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
# Input: A/D or arrows switch tabs, W/S selects an attribute, Esc/Tab/C closes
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
		# and every other key press is swallowed so the page underneath stays put.
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("character_menu") or code == KEY_ESCAPE or code == KEY_TAB:
			_close_stat_sheet(false)
		return
	if event.is_action_pressed("character_menu") or code == KEY_ESCAPE or code == KEY_TAB:
		get_viewport().set_input_as_handled()
		close(false)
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
			elif _active_tab == 3:
				_cycle_talent(-1)
			else:
				select_tab((_active_tab - 1 + TABS.size()) % TABS.size())
		KEY_DOWN, KEY_S:
			get_viewport().set_input_as_handled()
			if _active_tab == 0:
				_select_stat(_selected_stat + 1)
			elif _active_tab == 3:
				_cycle_talent(1)
			else:
				select_tab((_active_tab + 1) % TABS.size())


func _play_ui(method: String) -> void:
	if not is_inside_tree():
		return
	var audio := get_tree().root.get_node_or_null("Audio")
	if audio != null and audio.has_method(method):
		audio.call(method)
