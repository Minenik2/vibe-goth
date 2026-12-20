class_name GameMenu
extends CanvasLayer
## Title screen, Tab pause menu and the shared options panel (Master / Sound /
## Music volume). Built entirely in code to match the gothic HUD. The menu
## pauses the scene tree and runs itself with PROCESS_MODE_ALWAYS so it stays
## interactive; it emits signals and main.gd performs the game-side changes.

signal start_requested
signal resume_requested(capture_mouse: bool)
signal exit_to_title_requested
signal quit_requested

## Set before reloading the scene when the player wants to jump straight back
## into a new run (R after the ending) instead of landing on the title screen.
static var skip_title_once := false

enum View { HIDDEN, TITLE, PAUSE }

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_ROSE := Color(0.76, 0.58, 0.57)
const C_CRIMSON := Color(0.86, 0.22, 0.22)

var audio: GameAudio
var enabled := true
var gameplay_active := false
var view: int = View.HIDDEN
var options_open := false

var _was_captured := true
var _suppress_focus_sound := false

var f_title: Font
var f_caps: Font
var f_body_i: Font

var _root: Control
var _title_panel: Control
var _pause_panel: Control
var _options_panel: Control
var _title_begin_btn: Button
var _title_options_btn: Button
var _title_quit_btn: Button
var _pause_resume_btn: Button
var _pause_options_btn: Button
var _pause_exit_btn: Button
var _options_back_btn: Button
var _sliders := {}
var _value_labels := {}


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	f_title = load("res://assets/fonts/CinzelDecorative-Bold.ttf")
	f_caps = load("res://assets/fonts/Cinzel-Regular.ttf")
	f_body_i = load("res://assets/fonts/CormorantGaramond-Italic.ttf")
	_build()


# ---------------------------------------------------------------------------
# Public API (driven by main.gd)
# ---------------------------------------------------------------------------

func show_title() -> void:
	if not enabled:
		return
	view = View.TITLE
	options_open = false
	gameplay_active = false
	visible = true
	_refresh_visibility()
	_refresh_sliders()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_grab(_title_begin_btn)


## Called when the player leaves the title screen.
func begin_game() -> void:
	get_tree().paused = false
	view = View.HIDDEN
	options_open = false
	visible = false
	gameplay_active = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func open_pause() -> void:
	if not enabled or view != View.HIDDEN or not gameplay_active:
		return
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	view = View.PAUSE
	options_open = false
	visible = true
	_refresh_visibility()
	_refresh_sliders()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_grab(_pause_resume_btn)


func resume() -> void:
	if view != View.PAUSE:
		return
	get_tree().paused = false
	view = View.HIDDEN
	options_open = false
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _was_captured else Input.MOUSE_MODE_VISIBLE
	resume_requested.emit(_was_captured)


func close() -> void:
	# Used when the ending starts: drop any menu without resuming gameplay.
	view = View.HIDDEN
	options_open = false
	visible = false
	gameplay_active = false


# ---------------------------------------------------------------------------
# Input: Tab toggles the menu, Esc backs out one step
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not enabled or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.keycode == KEY_TAB:
		if view == View.HIDDEN and gameplay_active:
			# Opening the pause menu from gameplay.
			get_viewport().set_input_as_handled()
			_play_hover()
			open_pause()
		elif view == View.PAUSE:
			get_viewport().set_input_as_handled()
			_play_confirm()
			if options_open:
				_close_options()
			else:
				resume()
	elif k.keycode == KEY_ESCAPE and view != View.HIDDEN:
		get_viewport().set_input_as_handled()
		if options_open:
			_play_confirm()
			_close_options()
		elif view == View.PAUSE:
			_play_confirm()
			resume()


# ---------------------------------------------------------------------------
# View switching
# ---------------------------------------------------------------------------

func _refresh_visibility() -> void:
	_title_panel.visible = view == View.TITLE and not options_open
	_pause_panel.visible = view == View.PAUSE and not options_open
	_options_panel.visible = options_open


func _open_options() -> void:
	options_open = true
	_refresh_visibility()
	_refresh_sliders()
	if _sliders.has("Master"):
		_grab(_sliders["Master"] as Control)


func _close_options() -> void:
	options_open = false
	_refresh_visibility()
	if view == View.TITLE:
		_grab(_title_options_btn)
	elif view == View.PAUSE:
		_grab(_pause_options_btn)


func _refresh_sliders() -> void:
	for bus_name in _sliders.keys():
		var slider: HSlider = _sliders[bus_name]
		var v: float = audio.get_volume(bus_name) * 100.0 if audio != null else 100.0
		slider.set_value_no_signal(v)
		var lbl: Label = _value_labels[bus_name]
		lbl.text = "%d%%" % roundi(v)


func _on_slider_changed(value: float, bus_name: String) -> void:
	if audio != null:
		audio.set_volume(bus_name, value / 100.0)
	var lbl: Label = _value_labels[bus_name]
	lbl.text = "%d%%" % roundi(value)


func _begin_pressed() -> void:
	begin_game()
	start_requested.emit()


func _exit_to_title_pressed() -> void:
	get_tree().paused = false
	view = View.HIDDEN
	options_open = false
	visible = false
	gameplay_active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	exit_to_title_requested.emit()


func _quit_pressed() -> void:
	quit_requested.emit()


# ---------------------------------------------------------------------------
# Sounds and focus
# ---------------------------------------------------------------------------

func _play_hover() -> void:
	if audio != null:
		audio.play_ui_hover()


func _play_confirm() -> void:
	if audio != null:
		audio.play_ui_confirm()


func _on_mouse_hover() -> void:
	_play_hover()


func _on_focus() -> void:
	if _suppress_focus_sound:
		return
	_play_hover()


func _on_button_pressed(callback: Callable) -> void:
	_play_confirm()
	callback.call()


func _grab(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	_suppress_focus_sound = true
	control.grab_focus()
	_suppress_focus_sound = false


# ---------------------------------------------------------------------------
# Building the UI
# ---------------------------------------------------------------------------

func _spaced(base: Font, spacing: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	return fv


func _label(text: String, font: Font, size_px: int, color: Color, outline: int = 4, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.035, 0.85))
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _style_box(bg: Color, border: Color, border_w: int = 1, radius: int = 2, pad_h: int = 22, pad_v: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _diamond_texture(edge: Color, core: Color, size_px: int = 18) -> ImageTexture:
	var img := Image.create_empty(size_px, size_px, false, Image.FORMAT_RGBA8)
	var c := float(size_px - 1) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var d := absf(float(x) - c) + absf(float(y) - c)
			if d <= c:
				img.set_pixel(x, y, core if d <= c * 0.42 else edge)
	return ImageTexture.create_from_image(img)


func _make_button(text: String, callback: Callable, width: float = 340.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 52)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _spaced(f_caps, 4))
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", C_IVORY)
	b.add_theme_color_override("font_hover_color", C_GOLD)
	b.add_theme_color_override("font_focus_color", C_GOLD)
	b.add_theme_color_override("font_pressed_color", C_IVORY)
	b.add_theme_stylebox_override("normal", _style_box(Color(0.035, 0.018, 0.035, 0.55), Color(0.86, 0.70, 0.48, 0.22)))
	b.add_theme_stylebox_override("hover", _style_box(Color(0.36, 0.07, 0.10, 0.62), Color(0.86, 0.70, 0.48, 0.80)))
	b.add_theme_stylebox_override("focus", _style_box(Color(0.36, 0.07, 0.10, 0.62), Color(0.86, 0.70, 0.48, 0.80)))
	b.add_theme_stylebox_override("pressed", _style_box(Color(0.52, 0.12, 0.14, 0.80), Color(0.94, 0.80, 0.58, 0.95)))
	b.add_theme_stylebox_override("disabled", _style_box(Color(0.035, 0.018, 0.035, 0.35), Color(0.86, 0.70, 0.48, 0.10)))
	b.mouse_entered.connect(_on_mouse_hover)
	b.focus_entered.connect(_on_focus)
	b.pressed.connect(_on_button_pressed.bind(callback))
	return b


func _make_gold_line(width: float) -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(0.80, 0.58, 0.38, 0.65)
	line.custom_minimum_size = Vector2(width, 1)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _make_panel() -> VBoxContainer:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(holder)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(center)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(v)
	# Keep the panel reference on the holder through metadata-free pairing.
	v.set_meta("holder", holder)
	return v


func _holder_of(vbox: VBoxContainer) -> Control:
	return vbox.get_meta("holder") as Control


func _build() -> void:
	_root = Control.new()
	_root.name = "MenuRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.012, 0.007, 0.022, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	_build_title()
	_build_pause()
	_build_options()
	_refresh_visibility()


func _build_title() -> void:
	var v := _make_panel()
	_title_panel = _holder_of(v)

	v.add_child(_label("THE OUTSKIRTS OF CHAYTHE", _spaced(f_caps, 6), 15, C_GOLD, 5))
	var title := _label("CRIMSON VESPER", f_title, 86, C_IVORY, 12)
	title.add_theme_color_override("font_shadow_color", Color(0.55, 0.04, 0.07, 0.70))
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 6)
	v.add_child(title)
	v.add_child(_make_gold_line(440))
	v.add_child(_label("BLOOD MOON OVER CHAYTHE", _spaced(f_caps, 7), 19, C_GOLD, 6))
	v.add_child(_label("A gothic hunter's tale", f_body_i, 24, Color(0.85, 0.77, 0.78, 0.88), 4))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 30)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)

	_title_begin_btn = _make_button("ENTER THE OUTSKIRTS", _begin_pressed)
	v.add_child(_title_begin_btn)
	_title_options_btn = _make_button("OPTIONS", _open_options)
	v.add_child(_title_options_btn)
	_title_quit_btn = _make_button("QUIT TO DESKTOP", _quit_pressed)
	v.add_child(_title_quit_btn)

	var foot := _label("W A S D  MOVE   ·   LMB ATTACK   ·   MMB LOCK ON   ·   SHIFT DODGE / SPRINT   ·   TAB MENU", _spaced(f_caps, 2), 11, Color(0.78, 0.68, 0.62, 0.75), 4)
	foot.anchor_left = 0.0
	foot.anchor_right = 1.0
	foot.anchor_top = 1.0
	foot.anchor_bottom = 1.0
	foot.offset_top = -46
	foot.offset_bottom = -22
	_title_panel.add_child(foot)


func _build_pause() -> void:
	var v := _make_panel()
	_pause_panel = _holder_of(v)

	v.add_child(_label("THE NIGHT HOLDS ITS BREATH", _spaced(f_caps, 5), 14, C_GOLD, 5))
	var title := _label("PAUSED", f_title, 64, C_IVORY, 10)
	title.add_theme_color_override("font_shadow_color", Color(0.55, 0.04, 0.07, 0.70))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 5)
	v.add_child(title)
	v.add_child(_make_gold_line(340))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 22)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)

	_pause_resume_btn = _make_button("RESUME", resume)
	v.add_child(_pause_resume_btn)
	_pause_options_btn = _make_button("OPTIONS", _open_options)
	v.add_child(_pause_options_btn)
	_pause_exit_btn = _make_button("EXIT TO MENU", _exit_to_title_pressed)
	v.add_child(_pause_exit_btn)

	var hint := _label("TAB  RESUME   ·   ESC  BACK", _spaced(f_caps, 3), 11, Color(0.78, 0.68, 0.62, 0.75), 4)
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -46
	hint.offset_bottom = -22
	_pause_panel.add_child(hint)


func _build_options() -> void:
	var holder := Control.new()
	holder.name = "Options"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(holder)
	_options_panel = holder

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(center)

	var frame := PanelContainer.new()
	var sb := _style_box(Color(0.045, 0.022, 0.04, 0.93), Color(0.82, 0.54, 0.38, 0.55), 1, 2, 42, 30)
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.border_color = Color(0.78, 0.28, 0.24, 0.75)
	frame.add_theme_stylebox_override("panel", sb)
	center.add_child(frame)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(v)

	v.add_child(_label("SETTINGS", _spaced(f_caps, 5), 13, C_GOLD, 4))
	v.add_child(_label("OPTIONS", f_title, 46, C_IVORY, 8))
	v.add_child(_make_gold_line(380))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)

	var rows := [
		["Master", "MASTER VOLUME"],
		["Sound", "SOUND VOLUME"],
		["Music", "MUSIC VOLUME"],
	]
	var track := _style_track(Color(0.16, 0.12, 0.15, 0.95))
	var fill := _style_track(Color(0.74, 0.20, 0.22, 0.95))
	var fill_hi := _style_track(Color(0.92, 0.36, 0.34, 0.98))
	var grabber := _diamond_texture(Color(0.86, 0.70, 0.48), Color(0.98, 0.90, 0.78))
	var grabber_hi := _diamond_texture(Color(0.92, 0.30, 0.28), Color(1.0, 0.90, 0.80))
	var grabber_off := _diamond_texture(Color(0.35, 0.30, 0.30), Color(0.45, 0.40, 0.40))

	for row in rows:
		var bus_name: String = row[0]
		var caption: String = row[1]
		var head := HBoxContainer.new()
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(head)
		var name_lbl := _label(caption, _spaced(f_caps, 3), 15, C_GOLD, 4, HORIZONTAL_ALIGNMENT_LEFT)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name_lbl)
		var val_lbl := _label("100%", _spaced(f_caps, 2), 15, C_IVORY, 4, HORIZONTAL_ALIGNMENT_RIGHT)
		val_lbl.custom_minimum_size = Vector2(64, 0)
		head.add_child(val_lbl)

		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 1.0
		slider.value = 100.0
		slider.custom_minimum_size = Vector2(440, 30)
		slider.focus_mode = Control.FOCUS_ALL
		slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slider.add_theme_stylebox_override("slider", track)
		slider.add_theme_stylebox_override("grabber_area", fill)
		slider.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
		slider.add_theme_icon_override("grabber", grabber)
		slider.add_theme_icon_override("grabber_highlight", grabber_hi)
		slider.add_theme_icon_override("grabber_disabled", grabber_off)
		slider.mouse_entered.connect(_on_mouse_hover)
		slider.focus_entered.connect(_on_focus)
		slider.value_changed.connect(_on_slider_changed.bind(bus_name))
		v.add_child(slider)
		_sliders[bus_name] = slider
		_value_labels[bus_name] = val_lbl

		var row_gap := Control.new()
		row_gap.custom_minimum_size = Vector2(0, 8)
		row_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row_gap)

	var back_gap := Control.new()
	back_gap.custom_minimum_size = Vector2(0, 10)
	back_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(back_gap)
	_options_back_btn = _make_button("BACK", _back_pressed, 280.0)
	v.add_child(_options_back_btn)


func _style_track(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(2)
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _back_pressed() -> void:
	_close_options()
