class_name GameMenu
extends CanvasLayer
## Title screen, Tab pause menu, save-slot browser and the shared options
## panel. Options is split into three tabs: Audio (Master / Sound / Music
## volume), Display (PSX filter toggle) and Controls (every control in the
## game, with rebindable actions). Built entirely in code to match the gothic HUD. Title holds Continue / New Game / Load Game / Options / Quit;
## the pause menu holds Resume / Save Game / Load Game / Options / Exit. The
## save-slot panel is shared by both: in load mode a click restores that
## slot, in save mode the player can forge a fresh slot or overwrite an
## existing one; the slot list scrolls when there are many saves. Holding X
## on a focused or hovered slot (DELETE_HOLD_TIME seconds) deletes it; letting
## go early cancels.
##
## The menu pauses the scene tree and runs itself with PROCESS_MODE_ALWAYS so
## it stays interactive; it emits signals and main.gd performs the game-side
## changes and file I/O via SaveSystem.

signal start_requested
signal resume_requested(capture_mouse: bool)
signal exit_to_title_requested
signal quit_requested
signal save_requested(slot_id: int)
signal load_requested(slot_id: int)
signal slot_delete_requested(slot_id: int)
signal psx_filter_changed(enabled: bool)
signal bindings_changed

## Set before reloading the scene when the player wants to jump straight back
## into a new run (R after the ending) instead of landing on the title screen.
static var skip_title_once := false

enum View { HIDDEN, TITLE, PAUSE }
enum SlotMode { LOAD, SAVE }

## How long X must be held over a slot row before it is deleted.
const DELETE_HOLD_TIME := 1.0

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_ROSE := Color(0.76, 0.58, 0.57)
const C_CRIMSON := Color(0.86, 0.22, 0.22)

var audio: GameAudio
var enabled := true
var gameplay_active := false
## Set by main while the opening quote card / arrival cinematic runs so the
## pause key skips that sequence instead of opening the pause menu.
var pause_locked := false
var view: int = View.HIDDEN
var options_open := false
var slots_open := false
var slot_mode: int = SlotMode.LOAD

var _was_captured := true
var _suppress_focus_sound := false

var f_title: Font
var f_caps: Font
var f_body_i: Font

var _root: Control
var _title_panel: Control
var _pause_panel: Control
var _options_panel: Control
var _slots_panel: Control
var _title_continue_btn: Button
var _title_new_btn: Button
var _title_load_btn: Button
var _title_options_btn: Button
var _title_quit_btn: Button
var _pause_resume_btn: Button
var _pause_save_btn: Button
var _pause_load_btn: Button
var _pause_options_btn: Button
var _pause_exit_btn: Button
var _options_back_btn: Button
var _slots_title: Label
var _slots_subtitle: Label
var _slots_new_btn: Button
var _slots_scroll: ScrollContainer
var _slots_list: VBoxContainer
var _slots_status_label: Label
var _slots_hint_label: Label
var _slots_back_btn: Button
var _slots_return_control: Control
var _slot_buttons: Array[Button] = []
var _slot_delete_bars := {}
var _slot_hover_id := 0
var _slot_focus_id := 0
var _delete_target := 0
var _delete_hold := 0.0
var _delete_key_down := false
var _status_base_text := ""
var _status_base_error := false
var _sliders := {}
var _value_labels := {}
var _options_tab := "audio"
var _tab_buttons := {}
var _tab_contents := {}
var _display_toggle_btn: Button
var _display_hint_label: Label
var _controls_scroll: ScrollContainer
var _controls_list: VBoxContainer
var _binding_buttons := {}
var _controls_status_label: Label
var _reset_bindings_btn: Button
var _rebind_action := ""
var _rebind_button: Button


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
	if _rebind_action != "":
		_cancel_rebind()
	view = View.TITLE
	options_open = false
	slots_open = false
	gameplay_active = false
	visible = true
	_refresh_visibility()
	_refresh_sliders()
	refresh_save_state()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _title_continue_btn != null and not _title_continue_btn.disabled:
		_grab(_title_continue_btn)
	else:
		_grab(_title_new_btn)


## Called when the player leaves the title screen.
func begin_game() -> void:
	if _rebind_action != "":
		_cancel_rebind()
	get_tree().paused = false
	view = View.HIDDEN
	options_open = false
	slots_open = false
	visible = false
	gameplay_active = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func open_pause() -> void:
	if not enabled or view != View.HIDDEN or not gameplay_active:
		return
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	view = View.PAUSE
	options_open = false
	slots_open = false
	visible = true
	_refresh_visibility()
	_refresh_sliders()
	refresh_save_state()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_grab(_pause_resume_btn)


func resume() -> void:
	if view != View.PAUSE:
		return
	if _rebind_action != "":
		_cancel_rebind()
	get_tree().paused = false
	view = View.HIDDEN
	options_open = false
	slots_open = false
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _was_captured else Input.MOUSE_MODE_VISIBLE
	resume_requested.emit(_was_captured)


func close() -> void:
	# Used when the ending starts: drop any menu without resuming gameplay.
	if _rebind_action != "":
		_cancel_rebind()
	view = View.HIDDEN
	options_open = false
	slots_open = false
	visible = false
	gameplay_active = false


# ---------------------------------------------------------------------------
# Input: Tab toggles the menu, Esc backs out one step
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	# While listening for a new binding, the next key / mouse button is
	# captured here before menu shortcuts or GUI focus handling see it.
	if _rebind_action != "":
		_handle_rebind_event(event)
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	# Holding X on a focused / hovered slot row deletes it (handled in _process).
	if slots_open and view != View.HIDDEN and event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.keycode == KEY_X or key_ev.physical_keycode == KEY_X:
			if key_ev.pressed:
				_delete_key_down = true
			else:
				_delete_key_down = false
				_cancel_delete_hold()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("pause_menu"):
		if view == View.HIDDEN and gameplay_active and not pause_locked:
			# Opening the pause menu from gameplay.
			get_viewport().set_input_as_handled()
			_play_hover()
			open_pause()
		elif view == View.PAUSE or (view == View.TITLE and (options_open or slots_open)):
			get_viewport().set_input_as_handled()
			_play_confirm()
			if options_open:
				_close_options()
			elif slots_open:
				_close_slots()
			elif view == View.PAUSE:
				resume()
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE and view != View.HIDDEN:
		get_viewport().set_input_as_handled()
		if options_open:
			_play_confirm()
			_close_options()
		elif slots_open:
			_play_confirm()
			_close_slots()
		elif view == View.PAUSE:
			_play_confirm()
			resume()


# ---------------------------------------------------------------------------
# View switching
# ---------------------------------------------------------------------------

func _refresh_visibility() -> void:
	_title_panel.visible = view == View.TITLE and not options_open and not slots_open
	_pause_panel.visible = view == View.PAUSE and not options_open and not slots_open
	_options_panel.visible = options_open
	_slots_panel.visible = slots_open


func _open_options() -> void:
	options_open = true
	slots_open = false
	_refresh_visibility()
	_refresh_sliders()
	_select_options_tab(_options_tab)


func _close_options() -> void:
	if _rebind_action != "":
		_cancel_rebind()
	options_open = false
	_refresh_visibility()
	if view == View.TITLE:
		_grab(_title_options_btn)
	elif view == View.PAUSE:
		_grab(_pause_options_btn)


## Advances the hold-to-delete meter while the Save Slots panel is open. Runs
## even while the tree is paused (PROCESS_MODE_ALWAYS).
func _process(delta: float) -> void:
	if not enabled or not slots_open or view == View.HIDDEN or _rebind_action != "":
		if _delete_hold > 0.0 or _delete_key_down or _delete_target != 0 or _slot_hover_id != 0 or _slot_focus_id != 0:
			_reset_delete_tracking()
			_refresh_delete_progress()
		return
	var target := _current_delete_target()
	if target != _delete_target:
		_delete_target = target
		_delete_hold = 0.0
		_refresh_delete_progress()
	if not _delete_key_down or target <= 0:
		if _delete_hold > 0.0:
			_delete_hold = 0.0
			_refresh_delete_progress()
		return
	_delete_hold = minf(_delete_hold + delta, DELETE_HOLD_TIME)
	if _delete_hold >= DELETE_HOLD_TIME:
		var done_id := target
		_delete_hold = 0.0
		_delete_target = 0
		_delete_key_down = false
		_refresh_delete_progress()
		_play_confirm()
		slot_delete_requested.emit(done_id)
		return
	_refresh_delete_progress()


func _notification(what: int) -> void:
	# Losing window focus swallows the key-up; drop any pending hold.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_delete_key_down = false
		if _delete_hold > 0.0:
			_delete_hold = 0.0
			_refresh_delete_progress()


func _current_delete_target() -> int:
	if _slot_hover_id > 0:
		return _slot_hover_id
	return _slot_focus_id


func _reset_delete_tracking() -> void:
	_slot_hover_id = 0
	_slot_focus_id = 0
	_delete_target = 0
	_delete_hold = 0.0
	_delete_key_down = false


func _cancel_delete_hold() -> void:
	if _delete_hold <= 0.0:
		return
	_delete_hold = 0.0
	_refresh_delete_progress()


## Paints the crimson fill along the bottom of the target row and turns the
## status line into a "keep holding" readout while X is held.
func _refresh_delete_progress() -> void:
	var ratio := clampf(_delete_hold / DELETE_HOLD_TIME, 0.0, 1.0)
	for key in _slot_delete_bars.keys():
		var bar: ColorRect = _slot_delete_bars[key]
		if not is_instance_valid(bar):
			continue
		var show := int(key) == _delete_target and ratio > 0.0
		bar.visible = show
		if show:
			var row := bar.get_parent() as Button
			if row != null:
				bar.size.x = maxf(row.size.x, row.custom_minimum_size.x) * ratio
	if _slots_status_label == null:
		return
	if ratio > 0.0 and _delete_target > 0:
		_slots_status_label.text = "Keep holding X to delete Slot %02d  ·  %d%%" % [_delete_target, roundi(ratio * 100.0)]
		_slots_status_label.add_theme_color_override("font_color", C_CRIMSON)
	else:
		_render_status_label()


func _render_status_label() -> void:
	if _slots_status_label == null:
		return
	_slots_status_label.text = _status_base_text
	_slots_status_label.add_theme_color_override("font_color", C_CRIMSON if _status_base_error else C_GOLD)


# ---------------------------------------------------------------------------
# Options tabs: Audio, Display (PSX filter), Controls (rebinding)
# ---------------------------------------------------------------------------

func _select_options_tab(tab: String) -> void:
	if not _tab_contents.has(tab):
		return
	_options_tab = tab
	for key in _tab_contents.keys():
		var body: Control = _tab_contents[key]
		if is_instance_valid(body):
			body.visible = key == tab
	for key in _tab_buttons.keys():
		var tab_btn: Button = _tab_buttons[key]
		if is_instance_valid(tab_btn):
			tab_btn.button_pressed = key == tab
	_refresh_display_toggle()
	_refresh_binding_labels()
	var target: Control = null
	if tab == "audio":
		target = _sliders.get("Master") as Control
	elif tab == "display":
		target = _display_toggle_btn
	elif tab == "controls":
		target = _first_binding_button()
	if target == null:
		target = _options_back_btn
	_grab(target)


func _first_binding_button() -> Button:
	for entry in GameSettings.BINDINGS:
		var action: String = entry["id"]
		if _binding_buttons.has(action):
			var b: Button = _binding_buttons[action]
			if is_instance_valid(b):
				return b
	return _reset_bindings_btn


func _toggle_display_pressed() -> void:
	var on := not GameSettings.psx_filter
	GameSettings.set_psx_filter(on)
	_refresh_display_toggle()
	psx_filter_changed.emit(on)


func _refresh_display_toggle() -> void:
	if _display_toggle_btn == null or not is_instance_valid(_display_toggle_btn):
		return
	_display_toggle_btn.text = "ON" if GameSettings.psx_filter else "OFF"


## Lets main.gd refresh the Display toggle after F2 / the bound key toggles the
## filter while Options is open.
func refresh_display_state() -> void:
	_refresh_display_toggle()


func _refresh_binding_labels() -> void:
	for entry in GameSettings.BINDINGS:
		var action: String = entry["id"]
		if not _binding_buttons.has(action):
			continue
		var b: Button = _binding_buttons[action]
		if not is_instance_valid(b):
			continue
		if action == _rebind_action:
			continue
		var text := GameSettings.binding_text(action)
		b.text = text
		b.add_theme_color_override("font_color", C_IVORY if text != "UNBOUND" else Color(0.90, 0.45, 0.42))
	if _display_hint_label != null:
		_display_hint_label.text = "DURING PLAY:  %s  TOGGLES THE FILTER" % GameSettings.binding_text("toggle_filter")


func _start_rebind(action: String, button: Button) -> void:
	if not GameSettings.is_rebindable(action) or button == null:
		return
	_rebind_action = action
	_rebind_button = button
	button.text = "PRESS A KEY..."
	if _controls_status_label != null:
		_controls_status_label.text = "Listening for %s — press a key or mouse button, Esc to cancel." % _label_for_action(action)
		_controls_status_label.add_theme_color_override("font_color", C_GOLD)


func _cancel_rebind() -> void:
	var action := _rebind_action
	var button := _rebind_button
	_rebind_action = ""
	_rebind_button = null
	if button != null and is_instance_valid(button) and action != "":
		_refresh_binding_labels()
	if _controls_status_label != null:
		_controls_status_label.text = "Select a binding, then press the key or mouse button you want."
		_controls_status_label.add_theme_color_override("font_color", Color(0.72, 0.64, 0.62, 0.86))


func _handle_rebind_event(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_ESCAPE:
			_cancel_rebind()
			_play_confirm()
			get_viewport().set_input_as_handled()
			return
		_finish_rebind(k)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		_finish_rebind(mb)
		get_viewport().set_input_as_handled()


func _finish_rebind(event: InputEvent) -> void:
	var action := _rebind_action
	var button := _rebind_button
	_rebind_action = ""
	_rebind_button = null
	if action == "" or not GameSettings.set_binding(action, event):
		_rebind_action = action
		_rebind_button = button
		_cancel_rebind()
		return
	_play_confirm()
	_refresh_binding_labels()
	if _controls_status_label != null:
		_controls_status_label.text = "%s  →  %s" % [_label_for_action(action), GameSettings.binding_text(action)]
		_controls_status_label.add_theme_color_override("font_color", C_GOLD)
	if button != null and is_instance_valid(button):
		_grab(button)
	bindings_changed.emit()


func _label_for_action(action: String) -> String:
	for entry in GameSettings.BINDINGS:
		if entry["id"] == action:
			return str(entry["label"])
	return action


func _reset_bindings_pressed() -> void:
	if _rebind_action != "":
		_cancel_rebind()
	GameSettings.reset_bindings()
	_refresh_binding_labels()
	if _controls_status_label != null:
		_controls_status_label.text = "Control bindings restored to their defaults."
		_controls_status_label.add_theme_color_override("font_color", C_GOLD)
	bindings_changed.emit()
	if _reset_bindings_btn != null:
		_grab(_reset_bindings_btn)


# ---------------------------------------------------------------------------
# Save / Load journey (file I/O lives in main.gd via SaveSystem)
# ---------------------------------------------------------------------------

## Updates the Continue / Load controls from the save file: Continue and Load
## are only enabled when at least one valid slot exists.
func refresh_save_state() -> void:
	var has_save := SaveSystem.has_save()
	if _title_continue_btn != null:
		_title_continue_btn.disabled = not has_save
	if _title_load_btn != null:
		_title_load_btn.disabled = not has_save
	if _pause_load_btn != null:
		_pause_load_btn.disabled = not has_save


## Shows a one-line status message under the slot list. The hold-X-to-delete
## hint lives on its own label below it, so confirmations and errors never
## replace the hint.
func set_slot_status(text: String, is_error: bool = false) -> void:
	_status_base_text = text
	_status_base_error = is_error
	if _delete_hold <= 0.0:
		_render_status_label()


## Called by main.gd after a successful save: confirm which slot was written
## and rebuild the list (if the save panel is open) so it shows the new entry.
func notify_saved(slot_id: int, summary: String) -> void:
	if summary != "":
		set_slot_status("Journey saved to Slot %02d  ·  %s" % [slot_id, summary], false)
	else:
		set_slot_status("Journey saved to Slot %02d" % slot_id, false)
	refresh_save_state()
	if slots_open and slot_mode == SlotMode.SAVE:
		_rebuild_slot_list()
		if _slots_new_btn != null and not _slots_new_btn.disabled:
			_grab(_slots_new_btn)
		elif not _slot_buttons.is_empty():
			_grab(_slot_buttons[0])


## Called by main.gd after a slot was deleted: confirm which slot went away,
## refresh the controls and rebuild the list (if the panel is open), keeping
## focus on the row that took the deleted slot's place.
func notify_slot_deleted(slot_id: int) -> void:
	var idx := -1
	for i in range(_slot_buttons.size()):
		if int(_slot_buttons[i].get_meta("slot_id", 0)) == slot_id:
			idx = i
			break
	_reset_delete_tracking()
	set_slot_status("Slot %02d deleted" % slot_id, false)
	refresh_save_state()
	if not slots_open:
		return
	_rebuild_slot_list()
	if _slot_buttons.is_empty():
		if slot_mode == SlotMode.SAVE and _slots_new_btn != null and not _slots_new_btn.disabled:
			_grab(_slots_new_btn)
		else:
			_grab(_slots_back_btn)
	else:
		if idx < 0:
			idx = 0
		_grab(_slot_buttons[clampi(idx, 0, _slot_buttons.size() - 1)])


func _title_continue_pressed() -> void:
	var slot_id := SaveSystem.latest_slot_id()
	if slot_id <= 0:
		refresh_save_state()
		return
	load_requested.emit(slot_id)


func _open_load_slots() -> void:
	_open_slots(SlotMode.LOAD)


func _open_save_slots() -> void:
	_open_slots(SlotMode.SAVE)


func _open_slots(mode: int) -> void:
	if view == View.HIDDEN:
		return
	if mode == SlotMode.LOAD and not SaveSystem.has_save():
		refresh_save_state()
		return
	slot_mode = mode
	slots_open = true
	options_open = false
	_reset_delete_tracking()
	if view == View.TITLE:
		_slots_return_control = _title_load_btn
	elif mode == SlotMode.SAVE:
		_slots_return_control = _pause_save_btn
	else:
		_slots_return_control = _pause_load_btn
	if mode == SlotMode.SAVE:
		_slots_title.text = "SAVE GAME"
		_slots_subtitle.text = "Forge a new save slot, or choose an existing one to overwrite."
	else:
		_slots_title.text = "LOAD GAME"
		_slots_subtitle.text = "Choose a saved journey to take up once more."
	set_slot_status("")
	_refresh_visibility()
	_rebuild_slot_list()
	if mode == SlotMode.SAVE and not _slots_new_btn.disabled:
		_grab(_slots_new_btn)
	elif not _slot_buttons.is_empty():
		_grab(_slot_buttons[0])
	else:
		_grab(_slots_back_btn)


func _close_slots() -> void:
	if not slots_open:
		return
	slots_open = false
	_reset_delete_tracking()
	_refresh_delete_progress()
	_refresh_visibility()
	var target: Control = _slots_return_control
	if target is Button and (target as Button).disabled:
		target = null
	if target != null and is_instance_valid(target):
		_grab(target)
	elif view == View.TITLE:
		_grab(_title_continue_btn if not _title_continue_btn.disabled else _title_new_btn)
	elif view == View.PAUSE:
		_grab(_pause_resume_btn)


## Rebuilds the scrollable slot list for the current mode from SaveSystem.
## LOAD rows load that slot; SAVE rows overwrite it, with a fixed "NEW SAVE
## SLOT" button above the list to create a fresh one.
func _rebuild_slot_list() -> void:
	if _slots_list == null:
		return
	_reset_delete_tracking()
	_slot_delete_bars.clear()
	for child in _slots_list.get_children():
		_slots_list.remove_child(child)
		child.queue_free()
	_slot_buttons.clear()
	var slots := SaveSystem.list_slots()
	_slots_new_btn.visible = slot_mode == SlotMode.SAVE
	_slots_new_btn.disabled = not gameplay_active or slots.size() >= SaveSystem.MAX_SLOTS
	if slots.is_empty():
		var empty_text := "No saved journeys yet"
		if slot_mode == SlotMode.SAVE:
			empty_text = "No save slots yet. Create the first one above."
		var empty_lbl := _label(empty_text, f_body_i, 18, Color(0.72, 0.64, 0.62, 0.86), 3)
		empty_lbl.custom_minimum_size = Vector2(0, 84)
		empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_slots_list.add_child(empty_lbl)
		return
	for slot in slots:
		var sid := int(slot.get("id", 0))
		var summary_text := str(slot.get("summary", ""))
		if summary_text == "":
			summary_text = "The outskirts of Chaythe"
		var time_text := _short_timestamp(str(slot.get("saved_at_text", "")))
		var title_text := "SLOT %02d" % sid
		if slot_mode == SlotMode.SAVE:
			title_text = "OVERWRITE SLOT %02d" % sid
		var b := _make_slot_button(title_text, time_text, summary_text, _slot_chosen.bind(sid))
		b.set_meta("slot_id", sid)
		b.mouse_entered.connect(_on_slot_mouse_entered.bind(sid))
		b.mouse_exited.connect(_on_slot_mouse_exited.bind(sid))
		b.focus_entered.connect(_on_slot_focus_entered.bind(sid))
		b.focus_exited.connect(_on_slot_focus_exited.bind(sid))
		var del_bar := ColorRect.new()
		del_bar.name = "DeleteBar"
		del_bar.color = C_CRIMSON
		del_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		del_bar.anchor_left = 0.0
		del_bar.anchor_right = 0.0
		del_bar.anchor_top = 1.0
		del_bar.anchor_bottom = 1.0
		del_bar.offset_left = 0.0
		del_bar.offset_right = 0.0
		del_bar.offset_top = -4.0
		del_bar.offset_bottom = 0.0
		del_bar.visible = false
		b.add_child(del_bar)
		_slot_delete_bars[sid] = del_bar
		_slots_list.add_child(b)
		_slot_buttons.append(b)


func _on_slot_mouse_entered(slot_id: int) -> void:
	_slot_hover_id = slot_id


func _on_slot_mouse_exited(slot_id: int) -> void:
	if _slot_hover_id == slot_id:
		_slot_hover_id = 0


func _on_slot_focus_entered(slot_id: int) -> void:
	_slot_focus_id = slot_id


func _on_slot_focus_exited(slot_id: int) -> void:
	if _slot_focus_id == slot_id:
		_slot_focus_id = 0


func _short_timestamp(text: String) -> String:
	if text.length() >= 16:
		return text.substr(0, 16)
	return text


func _new_slot_pressed() -> void:
	if not gameplay_active or _slots_new_btn == null or _slots_new_btn.disabled:
		return
	save_requested.emit(0)


func _slot_chosen(slot_id: int) -> void:
	if slot_mode == SlotMode.SAVE:
		if not gameplay_active or slot_id <= 0:
			return
		save_requested.emit(slot_id)
		return
	if SaveSystem.get_slot_info(slot_id).is_empty():
		set_slot_status("No valid saved journey was found", true)
		refresh_save_state()
		_rebuild_slot_list()
		return
	load_requested.emit(slot_id)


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
	if _rebind_action != "":
		_cancel_rebind()
	get_tree().paused = false
	view = View.HIDDEN
	options_open = false
	slots_open = false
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
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.48, 0.46, 0.55))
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
	_build_slots()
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
	gap.custom_minimum_size = Vector2(0, 22)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)

	_title_continue_btn = _make_button("CONTINUE", _title_continue_pressed)
	v.add_child(_title_continue_btn)
	_title_new_btn = _make_button("NEW GAME", _begin_pressed)
	v.add_child(_title_new_btn)
	_title_load_btn = _make_button("LOAD GAME", _open_load_slots)
	v.add_child(_title_load_btn)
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
	gap.custom_minimum_size = Vector2(0, 16)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)

	_pause_resume_btn = _make_button("RESUME", resume)
	v.add_child(_pause_resume_btn)
	_pause_save_btn = _make_button("SAVE GAME", _open_save_slots)
	v.add_child(_pause_save_btn)
	_pause_load_btn = _make_button("LOAD GAME", _open_load_slots)
	v.add_child(_pause_load_btn)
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
	var sb := _style_box(Color(0.045, 0.022, 0.04, 0.93), Color(0.82, 0.54, 0.38, 0.55), 1, 2, 42, 26)
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.border_color = Color(0.78, 0.28, 0.24, 0.75)
	frame.add_theme_stylebox_override("panel", sb)
	center.add_child(frame)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(v)

	v.add_child(_label("SETTINGS", _spaced(f_caps, 5), 13, C_GOLD, 4))
	v.add_child(_label("OPTIONS", f_title, 42, C_IVORY, 8))
	v.add_child(_make_gold_line(500))

	# Tab bar: AUDIO / DISPLAY / CONTROLS.
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tabs)
	var group := ButtonGroup.new()
	for tab in [["audio", "AUDIO"], ["display", "DISPLAY"], ["controls", "CONTROLS"]]:
		var tab_btn := _make_tab_button(tab[1], tab[0], group)
		tabs.add_child(tab_btn)
		_tab_buttons[tab[0]] = tab_btn

	# Fixed-size body so switching tabs never resizes the options frame.
	var body := Control.new()
	body.custom_minimum_size = Vector2(540, 360)
	body.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(body)

	_build_audio_tab(body)
	_build_display_tab(body)
	_build_controls_tab(body)

	_options_back_btn = _make_button("BACK", _back_pressed, 280.0)
	v.add_child(_options_back_btn)
	_select_options_tab(_options_tab)


func _build_audio_tab(parent: Control) -> void:
	var tab := VBoxContainer.new()
	tab.name = "AudioTab"
	tab.set_anchors_preset(Control.PRESET_FULL_RECT)
	tab.add_theme_constant_override("separation", 6)
	tab.alignment = BoxContainer.ALIGNMENT_CENTER
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tab)
	_tab_contents["audio"] = tab

	tab.add_child(_label("MIX", _spaced(f_caps, 5), 13, C_GOLD, 4))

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
		head.custom_minimum_size = Vector2(480, 0)
		head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_child(head)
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
		slider.custom_minimum_size = Vector2(480, 30)
		slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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
		tab.add_child(slider)
		_sliders[bus_name] = slider
		_value_labels[bus_name] = val_lbl

		var row_gap := Control.new()
		row_gap.custom_minimum_size = Vector2(0, 8)
		row_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_child(row_gap)


func _build_display_tab(parent: Control) -> void:
	var tab := VBoxContainer.new()
	tab.name = "DisplayTab"
	tab.set_anchors_preset(Control.PRESET_FULL_RECT)
	tab.add_theme_constant_override("separation", 16)
	tab.alignment = BoxContainer.ALIGNMENT_CENTER
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tab)
	_tab_contents["display"] = tab

	tab.add_child(_label("PRESENTATION", _spaced(f_caps, 5), 13, C_GOLD, 4))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.add_child(row)
	var name_lbl := _label("PSX FILTER", _spaced(f_caps, 4), 18, C_IVORY, 4, HORIZONTAL_ALIGNMENT_LEFT)
	name_lbl.custom_minimum_size = Vector2(240, 0)
	row.add_child(name_lbl)
	_display_toggle_btn = _make_button("ON", _toggle_display_pressed, 150.0)
	_display_toggle_btn.custom_minimum_size = Vector2(150, 50)
	row.add_child(_display_toggle_btn)

	var desc := _label("Low-resolution pixel grid, posterized colour and ordered dithering for that 2001 console look. Turn it off for a cleaner image.", f_body_i, 19, Color(0.85, 0.77, 0.78, 0.9), 3)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(440, 84)
	desc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tab.add_child(desc)

	_display_hint_label = _label("", _spaced(f_caps, 2), 12, Color(0.78, 0.68, 0.62, 0.8), 3)
	tab.add_child(_display_hint_label)


func _build_controls_tab(parent: Control) -> void:
	var tab := VBoxContainer.new()
	tab.name = "ControlsTab"
	tab.set_anchors_preset(Control.PRESET_FULL_RECT)
	tab.add_theme_constant_override("separation", 6)
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tab)
	_tab_contents["controls"] = tab

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.add_child(head)
	var act_lbl := _label("ACTION", _spaced(f_caps, 3), 11, C_GOLD, 3, HORIZONTAL_ALIGNMENT_LEFT)
	act_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(act_lbl)
	var bind_lbl := _label("BINDING", _spaced(f_caps, 3), 11, C_GOLD, 3, HORIZONTAL_ALIGNMENT_RIGHT)
	bind_lbl.custom_minimum_size = Vector2(150, 0)
	head.add_child(bind_lbl)

	_controls_scroll = ScrollContainer.new()
	_controls_scroll.name = "ControlsScroll"
	_controls_scroll.custom_minimum_size = Vector2(510, 250)
	_controls_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_controls_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_controls_scroll.follow_focus = true
	_controls_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_controls_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bar := _controls_scroll.get_v_scroll_bar()
	bar.custom_minimum_size = Vector2(10, 0)
	bar.add_theme_stylebox_override("scroll", _style_track(Color(0.12, 0.08, 0.11, 0.90)))
	bar.add_theme_stylebox_override("grabber", _style_track(Color(0.62, 0.22, 0.24, 0.95)))
	bar.add_theme_stylebox_override("grabber_highlight", _style_track(Color(0.86, 0.34, 0.32, 0.98)))
	bar.add_theme_stylebox_override("grabber_pressed", _style_track(Color(0.92, 0.42, 0.38, 0.98)))
	tab.add_child(_controls_scroll)

	_controls_list = VBoxContainer.new()
	_controls_list.name = "ControlList"
	_controls_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_list.add_theme_constant_override("separation", 6)
	_controls_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_scroll.add_child(_controls_list)
	for entry in GameSettings.BINDINGS:
		_controls_list.add_child(_make_control_row(entry["id"], entry["label"], true, ""))
	for fixed in GameSettings.FIXED_CONTROLS:
		_controls_list.add_child(_make_control_row("", fixed["label"], false, fixed["binding"]))

	_controls_status_label = _label("Select a binding, then press the key or mouse button you want.", f_body_i, 16, Color(0.72, 0.64, 0.62, 0.86), 3, HORIZONTAL_ALIGNMENT_LEFT)
	_controls_status_label.custom_minimum_size = Vector2(510, 22)
	_controls_status_label.clip_text = true
	_controls_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tab.add_child(_controls_status_label)

	_reset_bindings_btn = _make_button("RESET DEFAULTS", _reset_bindings_pressed, 280.0)
	_reset_bindings_btn.custom_minimum_size = Vector2(280, 44)
	_reset_bindings_btn.add_theme_font_size_override("font_size", 16)
	tab.add_child(_reset_bindings_btn)


func _make_tab_button(text: String, tab: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.custom_minimum_size = Vector2(156, 38)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _spaced(f_caps, 4))
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.76, 0.68, 0.64))
	b.add_theme_color_override("font_hover_color", C_GOLD)
	b.add_theme_color_override("font_focus_color", C_GOLD)
	b.add_theme_color_override("font_pressed_color", C_IVORY)
	b.add_theme_color_override("font_hover_pressed_color", C_GOLD)
	b.add_theme_stylebox_override("normal", _style_box(Color(0.035, 0.018, 0.035, 0.55), Color(0.86, 0.70, 0.48, 0.22), 1, 2, 14, 6))
	b.add_theme_stylebox_override("hover", _style_box(Color(0.30, 0.07, 0.09, 0.62), Color(0.86, 0.70, 0.48, 0.80), 1, 2, 14, 6))
	b.add_theme_stylebox_override("focus", _style_box(Color(0.30, 0.07, 0.09, 0.62), Color(0.86, 0.70, 0.48, 0.80), 1, 2, 14, 6))
	b.add_theme_stylebox_override("pressed", _style_box(Color(0.52, 0.12, 0.14, 0.85), Color(0.94, 0.80, 0.58, 0.95), 1, 2, 14, 6))
	b.add_theme_stylebox_override("hover_pressed", _style_box(Color(0.62, 0.15, 0.16, 0.90), Color(0.98, 0.86, 0.62, 0.98), 1, 2, 14, 6))
	b.mouse_entered.connect(_on_mouse_hover)
	b.focus_entered.connect(_on_focus)
	b.pressed.connect(_on_button_pressed.bind(_select_options_tab.bind(tab)))
	return b


func _make_control_row(action: String, label_text: String, rebindable: bool, fixed_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_lbl := _label(label_text, _spaced(f_caps, 2), 13, C_GOLD if rebindable else Color(0.80, 0.70, 0.64, 0.90), 3, HORIZONTAL_ALIGNMENT_LEFT)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_lbl)
	if rebindable:
		var b := _make_binding_button(action)
		row.add_child(b)
		_binding_buttons[action] = b
	else:
		var val := _label(fixed_text, _spaced(f_caps, 2), 13, Color(0.72, 0.64, 0.62, 0.90), 3, HORIZONTAL_ALIGNMENT_CENTER)
		val.custom_minimum_size = Vector2(150, 36)
		val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(val)
	return row


func _make_binding_button(action: String) -> Button:
	var b := Button.new()
	b.text = GameSettings.binding_text(action)
	b.custom_minimum_size = Vector2(150, 36)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _spaced(f_caps, 2))
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", C_IVORY)
	b.add_theme_color_override("font_hover_color", C_GOLD)
	b.add_theme_color_override("font_focus_color", C_GOLD)
	b.add_theme_color_override("font_pressed_color", C_IVORY)
	b.add_theme_stylebox_override("normal", _style_box(Color(0.035, 0.018, 0.035, 0.62), Color(0.86, 0.70, 0.48, 0.30), 1, 2, 10, 4))
	b.add_theme_stylebox_override("hover", _style_box(Color(0.36, 0.07, 0.10, 0.72), Color(0.86, 0.70, 0.48, 0.85), 1, 2, 10, 4))
	b.add_theme_stylebox_override("focus", _style_box(Color(0.36, 0.07, 0.10, 0.72), Color(0.86, 0.70, 0.48, 0.85), 1, 2, 10, 4))
	b.add_theme_stylebox_override("pressed", _style_box(Color(0.52, 0.12, 0.14, 0.86), Color(0.94, 0.80, 0.58, 0.95), 1, 2, 10, 4))
	b.mouse_entered.connect(_on_mouse_hover)
	b.focus_entered.connect(_on_focus)
	b.pressed.connect(_on_button_pressed.bind(_start_rebind.bind(action, b)))
	return b


## Shared Load / Save journey panel reachable from the title screen and the
## pause menu. Its list sits in a fixed-height ScrollContainer so it scrolls
## as soon as the player owns more slots than fit on screen.
func _build_slots() -> void:
	var holder := Control.new()
	holder.name = "SaveSlots"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(holder)
	_slots_panel = holder

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(center)

	var frame := PanelContainer.new()
	var sb := _style_box(Color(0.045, 0.022, 0.04, 0.95), Color(0.82, 0.54, 0.38, 0.55), 1, 2, 38, 24)
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.border_color = Color(0.78, 0.28, 0.24, 0.75)
	frame.add_theme_stylebox_override("panel", sb)
	center.add_child(frame)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(v)

	v.add_child(_label("JOURNEY", _spaced(f_caps, 5), 13, C_GOLD, 4))
	_slots_title = _label("LOAD GAME", f_title, 44, C_IVORY, 8)
	v.add_child(_slots_title)
	v.add_child(_make_gold_line(440))
	_slots_subtitle = _label("", f_body_i, 18, Color(0.85, 0.77, 0.78, 0.88), 3)
	v.add_child(_slots_subtitle)

	_slots_new_btn = _make_button("NEW SAVE SLOT", _new_slot_pressed, 440.0)
	v.add_child(_slots_new_btn)

	_slots_scroll = ScrollContainer.new()
	_slots_scroll.name = "SlotScroll"
	_slots_scroll.custom_minimum_size = Vector2(452, 276)
	_slots_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_slots_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_slots_scroll.follow_focus = true
	_slots_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_slots_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bar := _slots_scroll.get_v_scroll_bar()
	bar.custom_minimum_size = Vector2(10, 0)
	bar.add_theme_stylebox_override("scroll", _style_track(Color(0.12, 0.08, 0.11, 0.90)))
	bar.add_theme_stylebox_override("grabber", _style_track(Color(0.62, 0.22, 0.24, 0.95)))
	bar.add_theme_stylebox_override("grabber_highlight", _style_track(Color(0.86, 0.34, 0.32, 0.98)))
	bar.add_theme_stylebox_override("grabber_pressed", _style_track(Color(0.92, 0.42, 0.38, 0.98)))
	v.add_child(_slots_scroll)

	_slots_list = VBoxContainer.new()
	_slots_list.name = "SlotList"
	_slots_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_list.add_theme_constant_override("separation", 8)
	_slots_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slots_scroll.add_child(_slots_list)

	_slots_status_label = _label("", f_body_i, 16, C_GOLD, 3)
	_slots_status_label.custom_minimum_size = Vector2(440, 22)
	v.add_child(_slots_status_label)

	_slots_hint_label = _label("Hold X on a slot to delete it.", f_body_i, 16, Color(0.72, 0.64, 0.62, 0.86), 3)
	_slots_hint_label.custom_minimum_size = Vector2(440, 22)
	v.add_child(_slots_hint_label)

	_slots_back_btn = _make_button("BACK", _back_from_slots, 280.0)
	v.add_child(_slots_back_btn)


## Two-line slot row: "SLOT 01" / timestamp on top, summary below.
func _make_slot_button(title_text: String, time_text: String, summary_text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(430, 62)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _style_box(Color(0.035, 0.018, 0.035, 0.62), Color(0.86, 0.70, 0.48, 0.26), 1, 2, 16, 6))
	b.add_theme_stylebox_override("hover", _style_box(Color(0.36, 0.07, 0.10, 0.68), Color(0.86, 0.70, 0.48, 0.85), 1, 2, 16, 6))
	b.add_theme_stylebox_override("focus", _style_box(Color(0.36, 0.07, 0.10, 0.68), Color(0.86, 0.70, 0.48, 0.85), 1, 2, 16, 6))
	b.add_theme_stylebox_override("pressed", _style_box(Color(0.52, 0.12, 0.14, 0.84), Color(0.94, 0.80, 0.58, 0.95), 1, 2, 16, 6))
	b.add_theme_stylebox_override("disabled", _style_box(Color(0.035, 0.018, 0.035, 0.35), Color(0.86, 0.70, 0.48, 0.10), 1, 2, 16, 6))
	b.mouse_entered.connect(_on_mouse_hover)
	b.focus_entered.connect(_on_focus)
	b.pressed.connect(_on_button_pressed.bind(callback))

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 14
	box.offset_right = -14
	box.offset_top = 6
	box.offset_bottom = -6
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var slot_lbl := _label(title_text, _spaced(f_caps, 3), 15, C_GOLD, 3, HORIZONTAL_ALIGNMENT_LEFT)
	slot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(slot_lbl)
	var time_lbl := _label(time_text, _spaced(f_caps, 1), 11, Color(0.74, 0.64, 0.58, 0.80), 3, HORIZONTAL_ALIGNMENT_RIGHT)
	top.add_child(time_lbl)

	var summary_lbl := _label(summary_text, f_body_i, 18, C_IVORY, 3, HORIZONTAL_ALIGNMENT_LEFT)
	summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_lbl.clip_text = true
	summary_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(summary_lbl)
	return b


func _style_track(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(2)
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _back_pressed() -> void:
	_close_options()


func _back_from_slots() -> void:
	_close_slots()
