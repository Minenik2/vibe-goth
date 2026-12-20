class_name GameHUD
extends CanvasLayer
## Gothic, diegetic-feeling HUD: title block, control hints, gate banner,
## intro card, ending overlay, hunter vitality, enemy bar, felled note and
## combat callouts. The Crimson Relic tracker (pips + counter) and relic-claim
## toast remain built here for future use; the tracker is hidden unless
## `set_relic_tracker_visible(true)` is called. Built entirely in code.

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_ROSE := Color(0.76, 0.58, 0.57)
const C_CRIMSON := Color(0.86, 0.22, 0.22)
const C_SHADOW := Color(0.02, 0.01, 0.035, 0.85)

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
var intro_tween: Tween
## Set by main before adding the HUD to hold the title card back until the
## player leaves the title screen (call play_intro() to run it).
var defer_intro := false
var ending_root: Control
var ending_title: Label
var ending_sub: Label
var controls_panel: PanelContainer
var _hints_alpha_target := 1.0

# Combat HUD
var combat_overlay: CombatOverlay
var vitality_root: Control
var vitality_bar: ProgressBar
var vitality_value: Label
var vitality_fill: StyleBoxFlat
var _vitality_shown := 100.0
var _vitality_target := 100.0
var enemy_root: Control
var enemy_name: Label
var enemy_bar: ProgressBar
var enemy_fill: StyleBoxFlat
var _enemy_bar_alpha := 0.0
var _enemy_bar_show := false
var felled_label: Label
var felled_tween: Tween
var _hurt_tween: Tween


func _ready() -> void:
	layer = 10
	f_title = load("res://assets/fonts/CinzelDecorative-Bold.ttf")
	f_caps = load("res://assets/fonts/Cinzel-Regular.ttf")
	f_body = load("res://assets/fonts/CormorantGaramond-Regular.ttf")
	f_body_i = load("res://assets/fonts/CormorantGaramond-Italic.ttf")
	_build_vignette()
	_build_title_block()
	_build_objective()
	_build_controls()
	_build_combat_overlay()
	_build_health()
	_build_enemy_bar()
	_build_felled()
	_build_toast()
	_build_intro()
	if not defer_intro:
		play_intro()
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


func _build_title_block() -> void:
	var root := Control.new()
	root.name = "TitleBlock"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.anchor_left = 0.0
	root.anchor_top = 0.0
	root.offset_left = 46
	root.offset_top = 34
	root.offset_right = 480
	root.offset_bottom = 150
	add_child(root)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(v)
	var title := _label("CRIMSON VESPER", f_title, 35, C_IVORY, 6)
	title.add_theme_color_override("font_shadow_color", Color(0.45, 0.05, 0.06, 0.55))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 3)
	v.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(0.86, 0.62, 0.40, 0.55)
	rule.custom_minimum_size = Vector2(214, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rule)
	var sub := _label("THE OUTSKIRTS OF CHAYTHE  ·  BLOOD MOON", _spaced(f_caps, 2), 11, C_GOLD, 4)
	v.add_child(sub)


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


func _build_controls() -> void:
	controls_panel = PanelContainer.new()
	controls_panel.name = "Controls"
	controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_panel.anchor_left = 0.0
	controls_panel.anchor_top = 1.0
	controls_panel.offset_left = 42
	controls_panel.offset_top = -112
	controls_panel.offset_right = 748
	controls_panel.offset_bottom = -34
	controls_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.025, 0.055, 0.58), Color(0.60, 0.46, 0.36, 0.30), 1, 2))
	add_child(controls_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_panel.add_child(v)
	var l1 := _label("W A S D   MOVE     ·     SHIFT   DODGE / HOLD SPRINT     ·     SPACE   JUMP", _spaced(f_caps, 1), 12, Color(0.87, 0.80, 0.74, 0.92), 3)
	v.add_child(l1)
	var l2 := _label("LMB   ATTACK (5-HIT CHAIN)     ·     MMB   LOCK-ON     ·     MOUSE   LOOK     ·     WHEEL   ZOOM", _spaced(f_caps, 1), 11, Color(0.80, 0.70, 0.66, 0.9), 3)
	v.add_child(l2)
	var l3 := _label("ESC   RELEASE CURSOR     ·     F2   PS2 FILTER     ·     H   HIDE HINTS", _spaced(f_caps, 1), 11, Color(0.66, 0.57, 0.56, 0.82), 3)
	v.add_child(l3)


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
	vitality_root = Control.new()
	vitality_root.name = "Vitality"
	vitality_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitality_root.anchor_left = 0.0
	vitality_root.anchor_top = 1.0
	vitality_root.offset_left = 46
	vitality_root.offset_top = -152
	vitality_root.offset_right = 400
	vitality_root.offset_bottom = -122
	add_child(vitality_root)
	var tag := _label("VITALITY", _spaced(f_caps, 2), 11, C_GOLD, 3)
	tag.position = Vector2(0, 2)
	tag.size = Vector2(90, 18)
	vitality_root.add_child(tag)
	vitality_bar = ProgressBar.new()
	vitality_bar.name = "VitalityBar"
	vitality_bar.position = Vector2(86, 4)
	vitality_bar.size = Vector2(196, 12)
	vitality_bar.min_value = 0.0
	vitality_bar.max_value = 100.0
	vitality_bar.value = 100.0
	vitality_bar.show_percentage = false
	vitality_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitality_bar.add_theme_stylebox_override("background", _bar_style(Color(0.04, 0.025, 0.05, 0.82), Color(0.62, 0.46, 0.34, 0.55)))
	vitality_fill = StyleBoxFlat.new()
	vitality_fill.bg_color = Color(0.72, 0.15, 0.17, 0.96)
	vitality_fill.border_color = Color(1.0, 0.56, 0.46, 0.40)
	vitality_fill.border_width_top = 1
	vitality_fill.border_width_left = 1
	vitality_fill.border_width_right = 1
	vitality_fill.set_corner_radius_all(1)
	vitality_bar.add_theme_stylebox_override("fill", vitality_fill)
	vitality_root.add_child(vitality_bar)
	vitality_value = _label("100", f_caps, 13, C_IVORY, 3, HORIZONTAL_ALIGNMENT_RIGHT)
	vitality_value.position = Vector2(292, 1)
	vitality_value.size = Vector2(52, 18)
	vitality_root.add_child(vitality_value)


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


func _build_felled() -> void:
	felled_label = _label("BRIDGE GHOUL SLAIN", _spaced(f_caps, 6), 26, Color(0.96, 0.82, 0.58, 1.0), 6, HORIZONTAL_ALIGNMENT_CENTER)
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


## Runs the opening title card: hold briefly, then dissolve the black and the
## title. Deferred while the title screen is up; called when the player begins.
func play_intro() -> void:
	if not is_instance_valid(intro_root) or intro_tween != null:
		return
	intro_tween = create_tween()
	intro_tween.tween_interval(0.9)
	intro_tween.tween_property(intro_fade, "color:a", 0.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	intro_tween.parallel().tween_property(intro_center, "modulate:a", 0.0, 1.9).set_delay(0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	intro_tween.tween_callback(func() -> void:
		if is_instance_valid(intro_root):
			intro_root.queue_free()
		intro_root = null
	)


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
	ending_sub = _label("Behind the opened doors, the blood moon keeps its vigil.\nThe night is yours, hunter.", f_body_i, 27, Color(0.90, 0.82, 0.80, 0.95), 5, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(ending_sub)
	var hint := _label("PRESS  R  TO  BEGIN  AGAIN", _spaced(f_caps, 3), 12, Color(0.78, 0.68, 0.62, 0.85), 4, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(hint)


func skip_intro() -> void:
	if intro_tween and intro_tween.is_valid():
		intro_tween.kill()
	intro_tween = null
	if is_instance_valid(intro_root):
		intro_root.queue_free()
	intro_root = null


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_H:
			_hints_alpha_target = 0.0 if _hints_alpha_target > 0.5 else 1.0


func _process(delta: float) -> void:
	if is_instance_valid(controls_panel):
		controls_panel.modulate.a = move_toward(controls_panel.modulate.a, _hints_alpha_target, delta * 1.6)
	if is_instance_valid(enemy_root):
		_enemy_bar_alpha = move_toward(_enemy_bar_alpha, 1.0 if _enemy_bar_show else 0.0, delta * 3.2)
		enemy_root.modulate.a = _enemy_bar_alpha
	if vitality_bar != null:
		_vitality_shown = lerpf(_vitality_shown, _vitality_target, 1.0 - exp(-delta * 9.0))
		if absf(_vitality_shown - _vitality_target) < 0.05:
			_vitality_shown = _vitality_target
		vitality_bar.value = _vitality_shown


func set_relic_tracker_visible(shown: bool) -> void:
	if objective_root != null:
		objective_root.visible = shown


func set_relic_count(collected: int, total: int) -> void:
	pips.total = total
	pips.set_progress(collected)
	count_label.text = "%d / %d" % [collected, total]


func set_hunter_vitality(hp_now: float, max_hp: float) -> void:
	_vitality_target = clampf(hp_now / maxf(max_hp, 1.0), 0.0, 1.0) * 100.0
	if vitality_value != null:
		vitality_value.text = str(int(ceil(maxf(hp_now, 0.0))))
	if vitality_fill != null:
		var low := _vitality_target <= 30.0
		vitality_fill.bg_color = Color(0.92, 0.24, 0.18, 0.98) if low else Color(0.72, 0.15, 0.17, 0.96)


func set_enemy_bar(title: String, ratio: float, show_bar: bool) -> void:
	if show_bar and enemy_name != null:
		if enemy_name.text != title:
			enemy_name.text = title
		enemy_bar.value = clampf(ratio, 0.0, 1.0) * 100.0
	_enemy_bar_show = show_bar


func set_lock_target(target: Node3D) -> void:
	if combat_overlay != null:
		combat_overlay.set_lock_target(target)


func spawn_damage_number(world_pos: Vector3, amount: float, step: int) -> void:
	if combat_overlay != null:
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
