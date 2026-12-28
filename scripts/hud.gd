class_name GameHUD
extends CanvasLayer
## Gothic, diegetic-feeling HUD: hunter vitality (top-left), gate banner,
## intro card, opening scripture card, ending overlay, enemy bar, felled note,
## bottom-centre lock-on prompt and combat callouts. The Crimson Relic tracker
## (pips + counter) and relic-claim toast remain built here for future use; the
## tracker is hidden unless `set_relic_tracker_visible(true)` is called. Built
## entirely in code.

## Emitted when `skip_intro()` tears down a live intro overlay, so main can
## abort the opening quote / arrival cinematic and hand control straight back.
signal intro_skipped

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_ROSE := Color(0.76, 0.58, 0.57)
const C_CRIMSON := Color(0.86, 0.22, 0.22)
const C_SHADOW := Color(0.02, 0.01, 0.035, 0.85)

## Timing of the opening scripture card (fade in, hold, fade out).
const QUOTE_FADE_IN := 1.25
const QUOTE_HOLD := 9.85
const QUOTE_FADE_OUT := 0.9

var f_title: Font
var f_caps: Font
var f_body: Font
var f_body_i: Font

var vignette_mat: ShaderMaterial
var objective_root: Control
var pips: RelicPips
var count_label: Label
var toast_panel: PanelContainer
var toast_title: Label
var toast_flavor: Label
var toast_tag: Label
var toast_tween: Tween
var intro_root: Control
var intro_fade: ColorRect
var intro_center: VBoxContainer
var intro_quote: Control
var intro_quote_body: Label
var intro_quote_source: Label
var intro_tween: Tween
## Set by main before adding the HUD to hold the title / quote card back until
## the player leaves the title screen (call play_intro() or play_quote()).
var defer_intro := false
var _chrome_saved: Dictionary = {}
var ending_root: Control
var ending_title: Label
var ending_sub: Label
var ending_dim: ColorRect
var ending_center: VBoxContainer
var ending_tag: Label
var ending_hint: Label
var _card_tween: Tween

# Chapter quest tracker (top right)
var quest_root: Control
var quest_tag: Label
var quest_title: Label
var quest_hint: Label

# Bottom-centre interaction prompt
var interact_panel: PanelContainer
var interact_label: Label
var _interact_show := false
var _interact_text := ""

# Dialogue box (bottom centre)
var dialogue_root: PanelContainer
var dialogue_speaker: Label
var dialogue_text: Label
var dialogue_hint: Label
var _dialogue_tween: Tween

# Lock-on prompt (bottom centre)
var lock_hint_panel: PanelContainer
var lock_hint_label: Label
var _lock_hint_show := false
var _lock_hint_text := ""

# Combat HUD
const VitalityFrameScript := preload("res://scripts/vitality_frame.gd")
var combat_overlay: CombatOverlay
var vitality_root: Control
var vitality_frame
var vitality_value: Label
var progress_label: Label
var _vitality_shown := 100.0
var _vitality_target := 100.0
var _vitality_hp := 100.0
var _vitality_max := 100.0
var harvest_panel: PanelContainer
var harvest_label: Label
var harvest_bar: ProgressBar
var harvest_fill: StyleBoxFlat
var _harvest_show := false
var _harvest_text := ""
var _harvest_progress := 0.0
var enemy_root: Control
var enemy_name: Label
var enemy_bar: ProgressBar
var enemy_break_bar: ProgressBar
var enemy_break_flare: ColorRect
var enemy_fill: StyleBoxFlat
var _enemy_bar_alpha := 0.0
var _enemy_bar_show := false
var _break_bar_flash := 0.0
var _break_flash_tween: Tween
## Instrumentation for the break-impact tests.
var break_flash_count := 0
var last_break_world := Vector3.ZERO
var felled_label: Label
var felled_tween: Tween
var _hurt_tween: Tween

# Bottom-right ultimate gauge
const UltimateGaugeScript := preload("res://scripts/ultimate_gauge.gd")
var ultimate_root: Control
var ultimate_gauge

# Bottom-right sidearm gauge (sits just left of the ultimate dial)
const HandgunGaugeScript := preload("res://scripts/handgun_gauge.gd")
var handgun_root: Control
var handgun_gauge


func _ready() -> void:
	layer = 10
	f_title = load("res://assets/fonts/CinzelDecorative-Bold.ttf")
	f_caps = load("res://assets/fonts/Cinzel-Regular.ttf")
	f_body = load("res://assets/fonts/CormorantGaramond-Regular.ttf")
	f_body_i = load("res://assets/fonts/CormorantGaramond-Italic.ttf")
	_build_vignette()
	_build_objective()
	_build_combat_overlay()
	_build_health()
	_build_enemy_bar()
	_build_felled()
	_build_toast()
	_build_lock_hint()
	_build_ultimate()
	_build_handgun()
	_build_intro()
	if not defer_intro:
		play_intro()
	_build_quest()
	_build_interact()
	_build_harvest()
	_build_dialogue()
	_build_ending()


func _spaced(base: Font, spacing: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	return fv


func _label(text: String, font: Font, size: int, color: Color, outline: int = 4, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.035, 0.8))
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _panel_style(bg: Color, border: Color, border_w: int = 1, radius: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


func _build_vignette() -> void:
	var rect := ColorRect.new()
	rect.name = "Vignette"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = Color.WHITE
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = load("res://shaders/vignette.gdshader")
	vignette_mat.set_shader_parameter("strength", 0.66)
	rect.material = vignette_mat
	add_child(rect)


func _build_objective() -> void:
	var root := Control.new()
	root.name = "Objective"
	root.visible = false
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_root = root
	root.anchor_left = 1.0
	root.anchor_right = 1.0
	root.offset_left = -330
	root.offset_right = -46
	root.offset_top = 34
	root.offset_bottom = 160
	add_child(root)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	v.add_theme_constant_override("separation", 3)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(v)
	var tag := _label("RELICS OF THE NIGHT", _spaced(f_caps, 2), 12, C_GOLD, 4, HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_child(tag)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	count_label = _label("0 / 5", f_title, 30, C_IVORY, 5, HORIZONTAL_ALIGNMENT_RIGHT)
	row.add_child(count_label)
	pips = RelicPips.new()
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pips)
	var hint := _label("Walk close to a crimson crystal to claim it.", _spaced(f_body_i, 0), 18, Color(0.82, 0.74, 0.72, 0.85), 4, HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_child(hint)


func _bar_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(1)
	return sb


func _build_combat_overlay() -> void:
	combat_overlay = CombatOverlay.new()
	combat_overlay.name = "CombatOverlay"
	combat_overlay.f_title = f_title
	combat_overlay.f_caps = f_caps
	add_child(combat_overlay)


func _build_health() -> void:
	# Top-left ornate reliquary frame: a circular blood orb holding the
	# vitality number on the left, joined to a long filigree-framed health bar.
	vitality_root = Control.new()
	vitality_root.name = "Vitality"
	vitality_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitality_root.anchor_left = 0.0
	vitality_root.anchor_top = 0.0
	vitality_root.offset_left = 30
	vitality_root.offset_top = 18
	vitality_root.offset_right = 30 + int(VitalityFrameScript.FRAME_SIZE.x)
	vitality_root.offset_bottom = 18 + int(VitalityFrameScript.FRAME_SIZE.y)
	add_child(vitality_root)
	vitality_frame = VitalityFrameScript.new()
	vitality_frame.name = "VitalityFrame"
	vitality_frame.f_title = f_title
	vitality_frame.f_caps = _spaced(f_caps, 2)
	vitality_frame.position = Vector2.ZERO
	vitality_frame.size = VitalityFrameScript.FRAME_SIZE
	vitality_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitality_root.add_child(vitality_frame)
	var tag := _label("VITALITY", _spaced(f_caps, 2), 10, C_GOLD, 3, HORIZONTAL_ALIGNMENT_RIGHT)
	tag.position = Vector2(196, 17)
	tag.size = Vector2(132, 15)
	vitality_root.add_child(tag)
	vitality_value = _label("100", f_title, 17, C_IVORY, 5, HORIZONTAL_ALIGNMENT_CENTER)
	vitality_value.position = Vector2(16, 40)
	vitality_value.size = Vector2(76, 24)
	vitality_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vitality_root.add_child(vitality_value)
	# The Pale Shore's hunter progression: soul level and banked blood.
	progress_label = _label("LEVEL 1   ·   BLOOD 0", _spaced(f_caps, 1), 11, Color(0.95, 0.84, 0.68, 0.98), 4, HORIZONTAL_ALIGNMENT_RIGHT)
	progress_label.name = "Progress"
	progress_label.position = Vector2(158, 79)
	progress_label.size = Vector2(170, 16)
	progress_label.visible = false
	vitality_root.add_child(progress_label)


func _build_enemy_bar() -> void:
	enemy_root = Control.new()
	enemy_root.name = "EnemyBar"
	enemy_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_root.anchor_left = 0.5
	enemy_root.anchor_right = 0.5
	enemy_root.anchor_top = 0.0
	enemy_root.offset_left = -270
	enemy_root.offset_right = 270
	enemy_root.offset_top = 66
	enemy_root.offset_bottom = 118
	enemy_root.modulate.a = 0.0
	add_child(enemy_root)
	enemy_name = _label("BRIDGE GHOUL", _spaced(f_caps, 4), 15, C_IVORY, 4, HORIZONTAL_ALIGNMENT_CENTER)
	enemy_name.position = Vector2(0, 0)
	enemy_name.size = Vector2(540, 22)
	enemy_root.add_child(enemy_name)
	enemy_bar = ProgressBar.new()
	enemy_bar.name = "EnemyVitality"
	enemy_bar.position = Vector2(10, 30)
	enemy_bar.size = Vector2(520, 13)
	enemy_bar.min_value = 0.0
	enemy_bar.max_value = 100.0
	enemy_bar.value = 100.0
	enemy_bar.show_percentage = false
	enemy_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_bar.add_theme_stylebox_override("background", _bar_style(Color(0.035, 0.02, 0.045, 0.86), Color(0.72, 0.56, 0.40, 0.6)))
	enemy_fill = StyleBoxFlat.new()
	enemy_fill.bg_color = Color(0.68, 0.13, 0.15, 0.96)
	enemy_fill.border_color = Color(1.0, 0.62, 0.42, 0.35)
	enemy_fill.border_width_top = 1
	enemy_fill.set_corner_radius_all(1)
	enemy_bar.add_theme_stylebox_override("fill", enemy_fill)
	enemy_root.add_child(enemy_bar)
	enemy_break_bar = ProgressBar.new()
	enemy_break_bar.name = "EnemyBreak"
	enemy_break_bar.position = Vector2(10, 46)
	enemy_break_bar.size = Vector2(520, 6)
	enemy_break_bar.min_value = 0.0
	enemy_break_bar.max_value = 100.0
	enemy_break_bar.value = 0.0
	enemy_break_bar.show_percentage = false
	enemy_break_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_break_bar.add_theme_stylebox_override("background", _bar_style(Color(0.025, 0.018, 0.03, 0.9), Color(0.72, 0.56, 0.40, 0.45)))
	var enemy_break_fill := StyleBoxFlat.new()
	enemy_break_fill.bg_color = Color(0.96, 0.95, 0.91, 0.98)
	enemy_break_fill.border_color = Color(1.0, 1.0, 1.0, 0.45)
	enemy_break_fill.border_width_top = 1
	enemy_break_fill.set_corner_radius_all(1)
	enemy_break_bar.add_theme_stylebox_override("fill", enemy_break_fill)
	enemy_root.add_child(enemy_break_bar)
	# Full-bar impact flare drawn over the white break meter when an enemy
	# breaks: a hot golden slash that snaps tall and collapses to nothing.
	enemy_break_flare = ColorRect.new()
	enemy_break_flare.name = "EnemyBreakFlare"
	enemy_break_flare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_break_flare.position = Vector2(4, 40)
	enemy_break_flare.size = Vector2(532, 18)
	enemy_break_flare.pivot_offset = enemy_break_flare.size * 0.5
	enemy_break_flare.color = Color(1.0, 0.92, 0.68, 0.0)
	enemy_break_flare.visible = false
	enemy_root.add_child(enemy_break_flare)


func _build_felled() -> void:
	felled_label = _label("", _spaced(f_caps, 6), 26, Color(0.96, 0.82, 0.58, 1.0), 6, HORIZONTAL_ALIGNMENT_CENTER)
	felled_label.name = "Felled"
	felled_label.anchor_left = 0.5
	felled_label.anchor_right = 0.5
	felled_label.anchor_top = 0.5
	felled_label.anchor_bottom = 0.5
	felled_label.offset_left = -380
	felled_label.offset_right = 380
	felled_label.offset_top = 58
	felled_label.offset_bottom = 100
	felled_label.modulate.a = 0.0
	add_child(felled_label)


func _build_toast() -> void:
	toast_panel = PanelContainer.new()
	toast_panel.name = "RelicToast"
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.anchor_left = 0.5
	toast_panel.anchor_right = 0.5
	toast_panel.anchor_top = 1.0
	toast_panel.anchor_bottom = 1.0
	toast_panel.offset_left = -300
	toast_panel.offset_right = 300
	toast_panel.offset_top = -190
	toast_panel.offset_bottom = -112
	toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sb := _panel_style(Color(0.045, 0.022, 0.04, 0.86), Color(0.82, 0.54, 0.38, 0.5), 1, 2)
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.border_color = Color(0.78, 0.28, 0.24, 0.75)
	toast_panel.add_theme_stylebox_override("panel", sb)
	toast_panel.modulate.a = 0.0
	add_child(toast_panel)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_child(v)
	toast_tag = _label("RELIC CLAIMED", _spaced(f_caps, 4), 11, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(toast_tag)
	toast_title = _label("I  ·  TEAR OF DAWN", _spaced(f_caps, 2), 24, C_IVORY, 4, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(toast_title)
	toast_flavor = _label("", f_body_i, 21, Color(0.88, 0.78, 0.74, 0.95), 3, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(toast_flavor)


func _build_lock_hint() -> void:
	lock_hint_panel = PanelContainer.new()
	lock_hint_panel.name = "LockHint"
	lock_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_hint_panel.anchor_left = 0.5
	lock_hint_panel.anchor_right = 0.5
	lock_hint_panel.anchor_top = 1.0
	lock_hint_panel.anchor_bottom = 1.0
	lock_hint_panel.offset_left = -280
	lock_hint_panel.offset_right = 280
	lock_hint_panel.offset_top = -98
	lock_hint_panel.offset_bottom = -50
	lock_hint_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lock_hint_panel.grow_vertical = Control.GROW_DIRECTION_END
	var sb := _panel_style(Color(0.035, 0.025, 0.055, 0.72), Color(0.72, 0.56, 0.40, 0.40), 1, 2)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	lock_hint_panel.add_theme_stylebox_override("panel", sb)
	lock_hint_panel.modulate.a = 0.0
	add_child(lock_hint_panel)
	lock_hint_label = _label("", _spaced(f_caps, 1), 14, C_IVORY, 3, HORIZONTAL_ALIGNMENT_CENTER)
	lock_hint_label.name = "LockHintLabel"
	lock_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lock_hint_panel.add_child(lock_hint_label)


## Bottom-right circular ultimate gauge: fills as the hunter lands hits, glows
## when ready for the `ultimate` binding, counts down its cooldown in seconds.
func _build_ultimate() -> void:
	ultimate_root = Control.new()
	ultimate_root.name = "Ultimate"
	ultimate_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ultimate_root.anchor_left = 1.0
	ultimate_root.anchor_right = 1.0
	ultimate_root.anchor_top = 1.0
	ultimate_root.anchor_bottom = 1.0
	ultimate_root.offset_left = -246
	ultimate_root.offset_right = -30
	ultimate_root.offset_top = -224
	ultimate_root.offset_bottom = -22
	add_child(ultimate_root)
	ultimate_gauge = UltimateGaugeScript.new()
	ultimate_gauge.name = "UltimateGauge"
	ultimate_gauge.f_title = f_title
	ultimate_gauge.f_caps = _spaced(f_caps, 2)
	ultimate_gauge.set_anchors_preset(Control.PRESET_FULL_RECT)
	ultimate_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ultimate_root.add_child(ultimate_gauge)
	ultimate_gauge.set_state(0.0, false, 0.0, "Q", false)


## Bottom-right sidearm indicator: a gothic thorn-crown arc whose long spikes
## are the loaded rounds and whose key badge shows the `handgun` binding.
func _build_handgun() -> void:
	handgun_root = Control.new()
	handgun_root.name = "Handgun"
	handgun_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	handgun_root.anchor_left = 1.0
	handgun_root.anchor_right = 1.0
	handgun_root.anchor_top = 1.0
	handgun_root.anchor_bottom = 1.0
	handgun_root.offset_left = -456
	handgun_root.offset_right = -250
	handgun_root.offset_top = -226
	handgun_root.offset_bottom = -22
	add_child(handgun_root)
	handgun_gauge = HandgunGaugeScript.new()
	handgun_gauge.name = "HandgunGauge"
	handgun_gauge.f_title = f_title
	handgun_gauge.f_caps = _spaced(f_caps, 2)
	handgun_gauge.set_anchors_preset(Control.PRESET_FULL_RECT)
	handgun_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	handgun_root.add_child(handgun_gauge)
	handgun_gauge.set_state(5, 5, "E")


func _build_intro() -> void:
	intro_root = Control.new()
	intro_root.name = "Intro"
	intro_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(intro_root)

	var fade := ColorRect.new()
	fade.name = "BlackFade"
	fade.color = Color(0.008, 0.006, 0.018, 1.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_root.add_child(fade)

	# --- Opening scripture card (fresh journey) --------------------------------
	var quote := Control.new()
	quote.name = "IntroQuote"
	quote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quote.set_anchors_preset(Control.PRESET_FULL_RECT)
	quote.visible = false
	quote.modulate.a = 0.0
	intro_root.add_child(quote)

	var qcenter := VBoxContainer.new()
	qcenter.name = "QuoteText"
	qcenter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qcenter.alignment = BoxContainer.ALIGNMENT_CENTER
	qcenter.add_theme_constant_override("separation", 24)
	qcenter.anchor_left = 0.0
	qcenter.anchor_right = 1.0
	qcenter.anchor_top = 0.0
	qcenter.anchor_bottom = 1.0
	qcenter.offset_top = -26
	quote.add_child(qcenter)
	var qrule_top := ColorRect.new()
	qrule_top.color = Color(0.80, 0.58, 0.38, 0.55)
	qrule_top.custom_minimum_size = Vector2(180, 1)
	qrule_top.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	qrule_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qcenter.add_child(qrule_top)
	var qbody := _label("", f_body_i, 35, Color(0.94, 0.88, 0.80, 0.97), 2, HORIZONTAL_ALIGNMENT_CENTER)
	qbody.name = "QuoteBody"
	qbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qbody.custom_minimum_size = Vector2(960, 0)
	qbody.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	qbody.add_theme_constant_override("line_spacing", 12)
	qcenter.add_child(qbody)
	var qrule_bottom := ColorRect.new()
	qrule_bottom.color = Color(0.80, 0.58, 0.38, 0.55)
	qrule_bottom.custom_minimum_size = Vector2(180, 1)
	qrule_bottom.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	qrule_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qcenter.add_child(qrule_bottom)
	var qsource := _label("", _spaced(f_caps, 5), 17, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
	qsource.name = "QuoteSource"
	qcenter.add_child(qsource)
	var qhint := _label("PRESS ENTER OR SPACE TO CONTINUE", _spaced(f_caps, 3), 12, Color(0.80, 0.70, 0.62, 0.85), 2, HORIZONTAL_ALIGNMENT_CENTER)
	qhint.name = "QuoteHint"
	qhint.anchor_left = 0.0
	qhint.anchor_right = 1.0
	qhint.anchor_top = 1.0
	qhint.anchor_bottom = 1.0
	qhint.offset_top = -58
	qhint.offset_bottom = -30
	quote.add_child(qhint)

	var center := VBoxContainer.new()
	center.name = "IntroTitle"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 10)
	center.anchor_left = 0.0
	center.anchor_right = 1.0
	center.anchor_top = 0.0
	center.anchor_bottom = 1.0
	center.offset_top = -40
	intro_root.add_child(center)
	var title := _label("CRIMSON VESPER", f_title, 74, C_IVORY, 10, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_shadow_color", Color(0.55, 0.04, 0.07, 0.65))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 5)
	center.add_child(title)
	var line := ColorRect.new()
	line.color = Color(0.80, 0.58, 0.38, 0.65)
	line.custom_minimum_size = Vector2(420, 1)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(line)
	var sub := _label("BLOOD MOON OVER CHAYTHE", _spaced(f_caps, 6), 18, C_GOLD, 6, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(sub)
	var tag := _label("A gothic hunter's tale", f_body_i, 25, Color(0.85, 0.77, 0.78, 0.88), 4, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(tag)
	intro_fade = fade
	intro_center = center
	intro_quote = quote
	intro_quote_body = qbody
	intro_quote_source = qsource


## Rebuilds the intro overlay when an earlier one was skipped or finished.
func _ensure_intro() -> void:
	if is_instance_valid(intro_root):
		return
	if intro_tween and intro_tween.is_valid():
		intro_tween.kill()
	intro_tween = null
	_build_intro()


## Runs the opening title card: hold briefly, then dissolve the black and the
## title. Deferred while the title screen is up; used by QA startup and as the
## fallback title reveal.
func play_intro() -> void:
	_ensure_intro()
	if intro_tween != null and intro_tween.is_valid() and intro_tween.is_running():
		return
	if is_instance_valid(intro_quote):
		intro_quote.visible = false
		intro_quote.modulate.a = 0.0
	if is_instance_valid(intro_center):
		intro_center.visible = true
		intro_center.modulate.a = 1.0
	if is_instance_valid(intro_fade):
		intro_fade.color = Color(0.008, 0.006, 0.018, 1.0)
	intro_tween = create_tween()
	intro_tween.tween_interval(0.9)
	intro_tween.tween_property(intro_fade, "color:a", 0.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	intro_tween.parallel().tween_property(intro_center, "modulate:a", 0.0, 1.9).set_delay(0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	intro_tween.tween_callback(func() -> void:
		if is_instance_valid(intro_root):
			intro_root.queue_free()
		intro_root = null
	)


## Shows the opening scripture card on black (fade in, hold, fade out). The
## caller waits GameHUD.QUOTE_FADE_IN + QUOTE_HOLD + QUOTE_FADE_OUT, then
## reveals the arrival cinematic underneath with fade_intro_black().
func play_quote(body: String, source: String) -> void:
	_ensure_intro()
	if intro_tween and intro_tween.is_valid():
		intro_tween.kill()
	intro_tween = null
	intro_fade.color = Color(0.008, 0.006, 0.018, 1.0)
	if is_instance_valid(intro_center):
		intro_center.visible = false
		intro_center.modulate.a = 0.0
	intro_quote_body.text = body
	intro_quote_source.text = source
	intro_quote.visible = true
	intro_quote.modulate.a = 0.0
	intro_tween = create_tween()
	intro_tween.tween_property(intro_quote, "modulate:a", 1.0, QUOTE_FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro_tween.tween_interval(QUOTE_HOLD)
	intro_tween.tween_property(intro_quote, "modulate:a", 0.0, QUOTE_FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## Cuts the scripture card short, leaving the black fade up for the arrival.
func skip_quote() -> void:
	if intro_tween and intro_tween.is_valid():
		intro_tween.kill()
	intro_tween = null
	if is_instance_valid(intro_quote):
		intro_quote.visible = false
		intro_quote.modulate.a = 0.0


## Fades the intro black layer to `alpha` (used to reveal the arrival
## cinematic from black, and to return to black between cards).
func fade_intro_black(alpha: float, duration: float) -> void:
	if not is_instance_valid(intro_root):
		return
	if intro_tween and intro_tween.is_valid():
		intro_tween.kill()
	intro_tween = null
	if is_instance_valid(intro_quote):
		intro_quote.visible = false
	if duration <= 0.0:
		intro_fade.color.a = alpha
		return
	intro_tween = create_tween()
	intro_tween.tween_property(intro_fade, "color:a", alpha, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Tears down the intro overlay once gameplay is handed back to the player.
func finish_intro() -> void:
	if intro_tween and intro_tween.is_valid():
		intro_tween.kill()
	intro_tween = null
	if is_instance_valid(intro_root):
		intro_root.queue_free()
	intro_root = null


## Hides every gameplay HUD layer except the intro / ending overlays while the
## quote card and arrival cinematic play, then restores each layer's previous
## visibility.
func set_gameplay_chrome_visible(on: bool) -> void:
	if on:
		for node in _chrome_saved.keys():
			if is_instance_valid(node):
				node.visible = bool(_chrome_saved[node])
		_chrome_saved.clear()
		return
	if not _chrome_saved.is_empty():
		return
	for child in get_children():
		if child == intro_root or child == ending_root or child.name == "Intro" or child.name == "Ending":
			continue
		if child is CanvasItem or child is CanvasLayer:
			_chrome_saved[child] = child.visible
			child.visible = false


func _build_quest() -> void:
	quest_root = Control.new()
	quest_root.name = "Quest"
	quest_root.visible = false
	quest_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_root.anchor_left = 1.0
	quest_root.anchor_right = 1.0
	quest_root.offset_left = -420
	quest_root.offset_right = -46
	quest_root.offset_top = 34
	quest_root.offset_bottom = 150
	add_child(quest_root)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	v.add_theme_constant_override("separation", 3)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_root.add_child(v)
	quest_tag = _label("CHAPTER II  ·  THE PALE SHORE", _spaced(f_caps, 2), 12, C_GOLD, 4, HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_child(quest_tag)
	quest_title = _label("FIND THE RUIN", f_title, 25, C_IVORY, 5, HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_child(quest_title)
	var line := ColorRect.new()
	line.color = Color(0.80, 0.62, 0.42, 0.55)
	line.custom_minimum_size = Vector2(160, 1)
	line.size_flags_horizontal = Control.SIZE_SHRINK_END
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(line)
	quest_hint = _label("", f_body_i, 18, Color(0.90, 0.84, 0.76, 0.9), 4, HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_child(quest_hint)


func _build_interact() -> void:
	interact_panel = PanelContainer.new()
	interact_panel.name = "InteractPrompt"
	interact_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interact_panel.anchor_left = 0.5
	interact_panel.anchor_right = 0.5
	interact_panel.anchor_top = 1.0
	interact_panel.anchor_bottom = 1.0
	interact_panel.offset_left = -320
	interact_panel.offset_right = 320
	interact_panel.offset_top = -152
	interact_panel.offset_bottom = -102
	interact_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	interact_panel.grow_vertical = Control.GROW_DIRECTION_END
	var sb := _panel_style(Color(0.05, 0.04, 0.05, 0.80), Color(0.86, 0.70, 0.46, 0.65), 1, 2)
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	interact_panel.add_theme_stylebox_override("panel", sb)
	interact_panel.modulate.a = 0.0
	add_child(interact_panel)
	interact_label = _label("", _spaced(f_caps, 2), 15, C_IVORY, 4, HORIZONTAL_ALIGNMENT_CENTER)
	interact_label.name = "InteractLabel"
	interact_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	interact_panel.add_child(interact_label)


func _build_harvest() -> void:
	harvest_panel = PanelContainer.new()
	harvest_panel.name = "HarvestPrompt"
	harvest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	harvest_panel.anchor_left = 0.5
	harvest_panel.anchor_right = 0.5
	harvest_panel.anchor_top = 1.0
	harvest_panel.anchor_bottom = 1.0
	harvest_panel.offset_left = -250
	harvest_panel.offset_right = 250
	harvest_panel.offset_top = -218
	harvest_panel.offset_bottom = -158
	harvest_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	harvest_panel.grow_vertical = Control.GROW_DIRECTION_END
	var sb := _panel_style(Color(0.055, 0.022, 0.030, 0.86), Color(0.72, 0.24, 0.24, 0.68), 1, 2)
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 7
	sb.content_margin_bottom = 8
	harvest_panel.add_theme_stylebox_override("panel", sb)
	harvest_panel.modulate.a = 0.0
	add_child(harvest_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	harvest_panel.add_child(v)
	harvest_label = _label("", _spaced(f_caps, 2), 12, Color(0.95, 0.82, 0.70, 0.98), 3, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(harvest_label)
	harvest_bar = ProgressBar.new()
	harvest_bar.name = "HarvestBar"
	harvest_bar.custom_minimum_size = Vector2(440, 9)
	harvest_bar.min_value = 0.0
	harvest_bar.max_value = 100.0
	harvest_bar.value = 0.0
	harvest_bar.show_percentage = false
	harvest_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	harvest_bar.add_theme_stylebox_override("background", _bar_style(Color(0.03, 0.012, 0.018, 0.9), Color(0.62, 0.18, 0.20, 0.62)))
	harvest_fill = StyleBoxFlat.new()
	harvest_fill.bg_color = Color(0.66, 0.045, 0.10, 0.98)
	harvest_fill.border_color = Color(1.0, 0.42, 0.38, 0.55)
	harvest_fill.border_width_top = 1
	harvest_fill.set_corner_radius_all(1)
	harvest_bar.add_theme_stylebox_override("fill", harvest_fill)
	v.add_child(harvest_bar)


func _build_dialogue() -> void:
	dialogue_root = PanelContainer.new()
	dialogue_root.name = "Dialogue"
	dialogue_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_root.anchor_left = 0.5
	dialogue_root.anchor_right = 0.5
	dialogue_root.anchor_top = 1.0
	dialogue_root.anchor_bottom = 1.0
	dialogue_root.offset_left = -430
	dialogue_root.offset_right = 430
	dialogue_root.offset_top = -252
	dialogue_root.offset_bottom = -62
	dialogue_root.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dialogue_root.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sb := _panel_style(Color(0.040, 0.032, 0.045, 0.90), Color(0.74, 0.56, 0.38, 0.60), 1, 3)
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.border_color = Color(0.78, 0.34, 0.30, 0.72)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 16
	sb.content_margin_bottom = 12
	dialogue_root.add_theme_stylebox_override("panel", sb)
	dialogue_root.visible = false
	add_child(dialogue_root)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_root.add_child(v)
	dialogue_speaker = _label("", _spaced(f_caps, 4), 13, C_GOLD, 4, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(dialogue_speaker)
	dialogue_text = _label("", f_body_i, 25, Color(0.94, 0.88, 0.82, 0.98), 4, HORIZONTAL_ALIGNMENT_LEFT)
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.custom_minimum_size = Vector2(800, 0)
	v.add_child(dialogue_text)
	dialogue_hint = _label("", _spaced(f_caps, 2), 11, Color(0.78, 0.68, 0.62, 0.85), 3, HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_child(dialogue_hint)


func _build_ending() -> void:
	ending_root = Control.new()
	ending_root.name = "Ending"
	ending_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ending_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ending_root.visible = false
	add_child(ending_root)

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.008, 0.025, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ending_root.add_child(dim)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.anchor_left = 0.0
	center.anchor_right = 1.0
	center.anchor_top = 0.0
	center.anchor_bottom = 1.0
	ending_root.add_child(center)
	var tag := _label("THE BRIDGE GHOUL IS SLAIN", _spaced(f_caps, 5), 14, C_GOLD, 4, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(tag)
	ending_title = _label("CHAYTHE AWAKENS", f_title, 64, C_IVORY, 10, HORIZONTAL_ALIGNMENT_CENTER)
	ending_title.add_theme_color_override("font_shadow_color", Color(0.55, 0.04, 0.07, 0.65))
	ending_title.add_theme_constant_override("shadow_offset_x", 3)
	ending_title.add_theme_constant_override("shadow_offset_y", 5)
	center.add_child(ending_title)
	var line := ColorRect.new()
	line.color = Color(0.80, 0.58, 0.38, 0.65)
	line.custom_minimum_size = Vector2(360, 1)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(line)
	ending_dim = dim
	ending_center = center
	ending_tag = tag
	ending_sub = _label("Behind the opened doors, the blood moon keeps its vigil.\nThe night is yours, hunter.", f_body_i, 27, Color(0.90, 0.82, 0.80, 0.95), 5, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(ending_sub)
	ending_hint = _label("PRESS  R  TO  BEGIN  AGAIN", _spaced(f_caps, 3), 12, Color(0.78, 0.68, 0.62, 0.85), 4, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(ending_hint)


func skip_intro() -> void:
	var had_intro := is_instance_valid(intro_root)
	finish_intro()
	if had_intro:
		intro_skipped.emit()


func _process(delta: float) -> void:
	if is_instance_valid(lock_hint_panel):
		lock_hint_panel.modulate.a = move_toward(lock_hint_panel.modulate.a, 1.0 if _lock_hint_show else 0.0, delta * 4.5)
	if is_instance_valid(interact_panel):
		interact_panel.modulate.a = move_toward(interact_panel.modulate.a, 1.0 if _interact_show else 0.0, delta * 5.0)
	if is_instance_valid(harvest_panel):
		harvest_panel.modulate.a = move_toward(harvest_panel.modulate.a, 1.0 if _harvest_show else 0.0, delta * 6.0)
	if is_instance_valid(enemy_root):
		_enemy_bar_alpha = move_toward(_enemy_bar_alpha, 1.0 if _enemy_bar_show else 0.0, delta * 3.2)
		enemy_root.modulate.a = _enemy_bar_alpha
	if _break_bar_flash > 0.0:
		_break_bar_flash = maxf(0.0, _break_bar_flash - delta * 2.6)
		if is_instance_valid(enemy_break_flare):
			var k := clampf(_break_bar_flash, 0.0, 1.0)
			enemy_break_flare.visible = k > 0.001
			enemy_break_flare.color = Color(1.0, 0.92, 0.68, 0.88 * k * k)
			enemy_break_flare.scale = Vector2(1.0 + 0.06 * (1.0 - k), 1.0 + 2.2 * k)
	if vitality_frame != null:
		_vitality_shown = lerpf(_vitality_shown, _vitality_target, 1.0 - exp(-delta * 9.0))
		if absf(_vitality_shown - _vitality_target) < 0.05:
			_vitality_shown = _vitality_target
		vitality_frame.set_state(_vitality_shown / 100.0, _vitality_hp, _vitality_max)


func set_relic_tracker_visible(shown: bool) -> void:
	if objective_root != null:
		objective_root.visible = shown


func set_relic_count(collected: int, total: int) -> void:
	pips.total = total
	pips.set_progress(collected)
	count_label.text = "%d / %d" % [collected, total]


func set_hunter_vitality(hp_now: float, max_hp: float) -> void:
	_vitality_hp = maxf(hp_now, 0.0)
	_vitality_max = maxf(max_hp, 1.0)
	_vitality_target = clampf(_vitality_hp / _vitality_max, 0.0, 1.0) * 100.0
	if vitality_value != null:
		vitality_value.text = str(int(ceil(_vitality_hp)))
	if vitality_frame != null:
		vitality_frame.set_state(_vitality_shown / 100.0, _vitality_hp, _vitality_max)


func set_enemy_bar(title: String, ratio: float, show_bar: bool, break_ratio: float = 0.0) -> void:
	if show_bar and enemy_name != null:
		if enemy_name.text != title:
			enemy_name.text = title
		enemy_bar.value = clampf(ratio, 0.0, 1.0) * 100.0
		if enemy_break_bar != null:
			enemy_break_bar.value = clampf(break_ratio, 0.0, 1.0) * 100.0
	_enemy_bar_show = show_bar


## Mirrors the hunter's ultimate state onto the bottom-right dial.
func set_ultimate(energy_ratio: float, ready: bool, cooldown_seconds: float, key_text: String, active: bool = false) -> void:
	if ultimate_gauge != null:
		ultimate_gauge.set_state(energy_ratio, ready, cooldown_seconds, key_text, active)


## Mirrors the hunter's sidearm rounds onto the bottom-right handgun dial.
func set_handgun(ammo: int, max_ammo: int, key_text: String) -> void:
	if handgun_gauge != null:
		handgun_gauge.set_state(ammo, max_ammo, key_text)


## Bottom-centre lock-on prompt. Main only raises it on the first enemy
## encounter of a run (a one-time tutorial hint) while no lock-on is active.
func set_lock_hint(shown: bool, text: String = "") -> void:
	if text != "":
		_lock_hint_text = text
		if lock_hint_label != null and lock_hint_label.text != text:
			lock_hint_label.text = text
	_lock_hint_show = shown


func set_lock_target(target: Node3D) -> void:
	if combat_overlay != null:
		combat_overlay.set_lock_target(target)


## Drives the centre-screen gothic aim sight / blood hitmarker.
func set_aim_state(aiming: bool, on_blood_point: bool = false) -> void:
	if combat_overlay != null:
		combat_overlay.set_aim_state(aiming, on_blood_point)


func spawn_damage_number(world_pos: Vector3, amount: float, step: int) -> void:
	if combat_overlay != null:
		combat_overlay.flash_hitmarker()
		combat_overlay.spawn_number(world_pos, amount, step)


func spawn_evade(world_pos: Vector3) -> void:
	if combat_overlay != null:
		combat_overlay.spawn_text(world_pos, "EVADED", Color(0.72, 0.84, 1.0, 0.96), 22, 0.8)


func flash_hurt() -> void:
	if _hurt_tween and _hurt_tween.is_valid():
		_hurt_tween.kill()
	vignette_mat.set_shader_parameter("damage_flash", 1.0)
	_hurt_tween = create_tween()
	_hurt_tween.tween_method(func(v: float) -> void: vignette_mat.set_shader_parameter("damage_flash", v), 1.0, 0.0, 0.55)


## Break impact: golden screen-edge surge, a BREAK! callout with a shard
## shockwave over the enemy, and a flare across the break meter.
func flash_enemy_break(world_pos: Vector3) -> void:
	break_flash_count += 1
	last_break_world = world_pos
	_break_bar_flash = 1.0
	if is_instance_valid(enemy_break_flare):
		enemy_break_flare.visible = true
		enemy_break_flare.color = Color(1.0, 0.92, 0.68, 0.88)
		enemy_break_flare.scale = Vector2(1.0, 3.2)
	if combat_overlay != null:
		combat_overlay.trigger_break_flash(world_pos)
	if vignette_mat != null:
		if _break_flash_tween and _break_flash_tween.is_valid():
			_break_flash_tween.kill()
		vignette_mat.set_shader_parameter("break_flash", 1.0)
		_break_flash_tween = create_tween()
		_break_flash_tween.tween_method(func(v: float) -> void: vignette_mat.set_shader_parameter("break_flash", v), 1.0, 0.0, 0.52)


func is_break_bar_flashing() -> bool:
	return _break_bar_flash > 0.0


func show_felled_note(text: String) -> void:
	if felled_label == null:
		return
	if felled_tween and felled_tween.is_valid():
		felled_tween.kill()
	felled_label.text = text
	felled_label.modulate.a = 0.0
	felled_tween = create_tween()
	felled_tween.tween_property(felled_label, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	felled_tween.tween_interval(1.8)
	felled_tween.tween_property(felled_label, "modulate:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)


func show_toast(roman: String, title: String, flavor: String) -> void:
	show_banner("RELIC CLAIMED  ·  " + roman, title.to_upper(), flavor)


## Bottom-centre banner used for relic claims and for the gate opening.
func show_banner(tag_text: String, title: String, flavor: String) -> void:
	if toast_tween and toast_tween.is_valid():
		toast_tween.kill()
	toast_tag.text = tag_text
	toast_title.text = title.to_upper()
	toast_flavor.text = "\"%s\"" % flavor
	toast_panel.modulate.a = 0.0
	toast_tween = create_tween()
	toast_tween.tween_property(toast_panel, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	toast_tween.tween_interval(3.0)
	toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE)


func hide_toast() -> void:
	if toast_tween and toast_tween.is_valid():
		toast_tween.kill()
	toast_panel.modulate.a = 0.0


func flash_respawn() -> void:
	vignette_mat.set_shader_parameter("damage_flash", 1.0)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: vignette_mat.set_shader_parameter("damage_flash", v), 1.0, 0.0, 0.8)


func show_gate_opened_note() -> void:
	show_banner("THE WAY IS OPEN", "The Gate Stirs", "The doors of Chaythe part. Enter the crimson light.")


func show_ending() -> void:
	if ending_root.visible:
		return
	ending_root.visible = true
	ending_root.modulate.a = 0.0
	ending_title.scale = Vector2(0.96, 0.96)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ending_root, "modulate:a", 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(ending_title, "scale", Vector2.ONE, 2.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------------------
# Story overlay (cutscene fade, chapter cards, final ending), quest tracker,
# interaction prompt and dialogue box.
# ---------------------------------------------------------------------------

func set_quest(tag_text: String, title: String, hint_text: String) -> void:
	if quest_tag != null:
		quest_tag.text = tag_text
	if quest_title != null:
		quest_title.text = title
	if quest_hint != null:
		quest_hint.text = hint_text


func set_quest_visible(shown: bool) -> void:
	if quest_root != null:
		quest_root.visible = shown


func set_interact_prompt(shown: bool, text: String = "") -> void:
	if text != "":
		_interact_text = text
		if interact_label != null and interact_label.text != text:
			interact_label.text = text
	_interact_show = shown


## Soul level and blood banked from absorbed corpses.
func set_progress(level: int, blood: int) -> void:
	if progress_label != null:
		progress_label.text = "LEVEL %d   ·   BLOOD %d" % [level, blood]


func set_progress_visible(shown: bool) -> void:
	if progress_label != null:
		progress_label.visible = shown


## Bottom-centre channel prompt while the hunter holds the absorb binding over
## a slain enemy. `progress` runs 0..1.
func set_harvest_prompt(shown: bool, text: String = "", progress: float = 0.0) -> void:
	if text != "":
		_harvest_text = text
	if harvest_label != null and harvest_label.text != _harvest_text:
		harvest_label.text = _harvest_text
	_harvest_progress = clampf(progress, 0.0, 1.0)
	if harvest_bar != null:
		harvest_bar.value = _harvest_progress * 100.0
	_harvest_show = shown


func show_dialogue(speaker: String, text: String, hint_text: String = "") -> void:
	if dialogue_root == null:
		return
	if _dialogue_tween and _dialogue_tween.is_valid():
		_dialogue_tween.kill()
	dialogue_speaker.text = speaker
	dialogue_text.text = text
	dialogue_hint.text = hint_text
	dialogue_root.visible = true
	dialogue_root.modulate.a = 0.0
	_dialogue_tween = create_tween()
	_dialogue_tween.tween_property(dialogue_root, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)


func hide_dialogue() -> void:
	if _dialogue_tween and _dialogue_tween.is_valid():
		_dialogue_tween.kill()
	_dialogue_tween = null
	if dialogue_root != null:
		dialogue_root.visible = false
		dialogue_root.modulate.a = 1.0


## Clears the fullscreen story overlay back to black-transparent for a cutscene.
func begin_story_overlay() -> void:
	if _card_tween and _card_tween.is_valid():
		_card_tween.kill()
	_card_tween = null
	ending_root.visible = true
	ending_root.modulate.a = 1.0
	ending_center.visible = false
	ending_center.modulate.a = 1.0
	ending_dim.color = Color(0.012, 0.010, 0.018, 0.0)


## Drives the story overlay's black dim: 0.0 reveals the scene, 1.0 is full
## black. Keeps the overlay root visible so selftest / cutscene checks hold.
func set_story_dim(alpha: float) -> void:
	if ending_root == null:
		return
	ending_root.visible = true
	ending_root.modulate.a = 1.0
	var c: Color = ending_dim.color
	c.a = clampf(alpha, 0.0, 1.0)
	ending_dim.color = c


## Fades the dim to `alpha` over `duration` seconds (awaited by the cutscene).
func fade_story_dim(alpha: float, duration: float) -> void:
	if ending_root == null:
		return
	ending_root.visible = true
	ending_root.modulate.a = 1.0
	var c: Color = ending_dim.color
	c.a = clampf(alpha, 0.0, 1.0)
	var tw := create_tween()
	tw.tween_property(ending_dim, "color", c, maxf(duration, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


## Centred chapter card over whatever dim level is set. The dim is untouched;
## callers fade it in/out alongside this.
func show_chapter_card(tag_text: String, title: String, sub: String, hold: float = 2.4) -> void:
	if ending_root == null:
		return
	if _card_tween and _card_tween.is_valid():
		_card_tween.kill()
	ending_root.visible = true
	ending_root.modulate.a = 1.0
	ending_tag.text = tag_text
	ending_title.text = title
	ending_sub.text = sub
	ending_hint.visible = false
	ending_center.visible = true
	ending_center.modulate.a = 0.0
	ending_title.scale = Vector2(0.96, 0.96)
	_card_tween = create_tween()
	_card_tween.set_parallel(true)
	_card_tween.tween_property(ending_center, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	_card_tween.tween_property(ending_title, "scale", Vector2.ONE, 2.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_card_tween.set_parallel(false)
	_card_tween.tween_interval(hold)
	_card_tween.tween_property(ending_center, "modulate:a", 0.0, 0.95).set_trans(Tween.TRANS_SINE)
	_card_tween.tween_callback(func() -> void:
		if is_instance_valid(ending_center):
			ending_center.visible = false
	)


## Final ending card shown after the wanderer's warning. Reuses show_ending().
func show_final_ending(tag_text: String, title: String, sub: String) -> void:
	if ending_root == null:
		return
	if _card_tween and _card_tween.is_valid():
		_card_tween.kill()
	_card_tween = null
	ending_root.visible = false
	ending_tag.text = tag_text
	ending_title.text = title
	ending_sub.text = sub
	ending_hint.visible = true
	ending_center.visible = true
	ending_center.modulate.a = 1.0
	ending_dim.color = Color(0.012, 0.010, 0.018, 0.84)
	show_ending()


func hide_story_overlay() -> void:
	if _card_tween and _card_tween.is_valid():
		_card_tween.kill()
	_card_tween = null
	if ending_root == null:
		return
	ending_root.visible = false
	ending_root.modulate.a = 1.0
	ending_center.visible = false
	ending_center.modulate.a = 1.0
	ending_dim.color.a = 0.0
