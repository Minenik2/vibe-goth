class_name GameSettings
extends RefCounted
## Player-facing gameplay settings beyond the audio mix: rebindable controls
## and the PSX presentation filter toggle. Values persist in
## user://game_settings.cfg; missing entries fall back to the defaults below.
##
## Every rebindable action maps to a keyboard key or a mouse button. Rebinding
## an action replaces its single binding; if the new input was already used by
## another action, the other action is left unbound (shown as UNBOUND) until
## the player gives it a new one or presses Reset Defaults.

const SETTINGS_PATH := "user://game_settings.cfg"
const VERSION := 1

## Every action that can be rebound, in the order the Controls tab lists them.
## "keys" are physical keyboard keys, "mouse" are mouse buttons.
const BINDINGS := [
	{"id": "move_forward", "label": "MOVE FORWARD", "keys": [KEY_W, KEY_UP], "mouse": []},
	{"id": "move_back", "label": "MOVE BACK", "keys": [KEY_S, KEY_DOWN], "mouse": []},
	{"id": "move_left", "label": "MOVE LEFT", "keys": [KEY_A, KEY_LEFT], "mouse": []},
	{"id": "move_right", "label": "MOVE RIGHT", "keys": [KEY_D, KEY_RIGHT], "mouse": []},
	{"id": "sprint", "label": "SPRINT (HOLD)", "keys": [KEY_SHIFT], "mouse": []},
	{"id": "dodge", "label": "DODGE ROLL", "keys": [KEY_SHIFT], "mouse": []},
	{"id": "jump", "label": "JUMP", "keys": [KEY_SPACE], "mouse": []},
	{"id": "attack", "label": "ATTACK", "keys": [], "mouse": [MOUSE_BUTTON_LEFT]},
	{"id": "harvest", "label": "ABSORB BLOOD (HOLD)", "keys": [], "mouse": [MOUSE_BUTTON_RIGHT]},
	{"id": "lock_on", "label": "LOCK ON", "keys": [], "mouse": [MOUSE_BUTTON_MIDDLE]},
	{"id": "ultimate", "label": "VESPER'S WRATH (ULTIMATE)", "keys": [KEY_Q], "mouse": []},
	{"id": "handgun", "label": "HANDGUN", "keys": [KEY_E], "mouse": []},
	{"id": "interact", "label": "INTERACT", "keys": [KEY_F], "mouse": []},
	{"id": "pause_menu", "label": "PAUSE MENU", "keys": [KEY_TAB], "mouse": []},
	{"id": "character_menu", "label": "CHARACTER MENU", "keys": [KEY_C], "mouse": []},
	{"id": "toggle_filter", "label": "TOGGLE PSX FILTER", "keys": [KEY_F2], "mouse": []},
	{"id": "release_cursor", "label": "RELEASE CURSOR", "keys": [KEY_ESCAPE, KEY_F1], "mouse": []},
	{"id": "restart", "label": "BEGIN AGAIN (AFTER ENDING)", "keys": [KEY_R], "mouse": []},
]

## Controls that are shown for reference but stay on their fixed input.
const FIXED_CONTROLS := [
	{"label": "CAMERA", "binding": "MOUSE"},
	{"label": "ZOOM", "binding": "WHEEL"},
	{"label": "BACK / CANCEL", "binding": "ESC"},
]

static var psx_filter := true
## Plain data only (action -> Array of {"type":"key","code":N} /
## {"type":"mouse","button":N}); InputEvents are built on demand so no engine
## resources are held in static storage.
static var _bindings: Dictionary = {}
static var _loaded := false


# ---------------------------------------------------------------------------
# Setup / persistence
# ---------------------------------------------------------------------------

## Ensures every action exists in the InputMap, loads the saved settings once
## per run, and applies the bindings to the live InputMap.
static func setup() -> void:
	_ensure_actions()
	if not _loaded:
		_bindings = _default_bindings()
		_read_config()
		_loaded = true
	_apply_bindings()


static func _ensure_actions() -> void:
	for entry in BINDINGS:
		var action: String = entry["id"]
		if not InputMap.has_action(action):
			InputMap.add_action(action)


static func _read_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	psx_filter = bool(cfg.get_value("display", "psx_filter", true))
	for entry in BINDINGS:
		var action: String = entry["id"]
		var data = cfg.get_value("bindings", action, null)
		if data is Array:
			var items: Array = []
			for item in data:
				var clean := _sanitize_data(item)
				if not clean.is_empty():
					items.append(clean)
			_bindings[action] = items


## Writes the filter toggle and every binding to user://game_settings.cfg.
static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("display", "psx_filter", psx_filter)
	for entry in BINDINGS:
		var action: String = entry["id"]
		cfg.set_value("bindings", action, (_bindings.get(action, []) as Array).duplicate(true))
	cfg.save(SETTINGS_PATH)


static func _default_bindings() -> Dictionary:
	var result := {}
	for entry in BINDINGS:
		var items: Array = []
		for key in entry.get("keys", []):
			items.append({"type": "key", "code": int(key)})
		for button in entry.get("mouse", []):
			items.append({"type": "mouse", "button": int(button)})
		result[entry["id"]] = items
	return result


static func _apply_bindings() -> void:
	for entry in BINDINGS:
		var action: String = entry["id"]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for item in _bindings.get(action, []):
			var ev := _data_to_event(item)
			if ev != null:
				InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------------------
# Data <-> InputEvent helpers
# ---------------------------------------------------------------------------

static func _key_event(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code as Key
	return ev


static func _mouse_event(button: int) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button as MouseButton
	return ev


static func _key_code(event: InputEventKey) -> int:
	if event.physical_keycode != 0:
		return int(event.physical_keycode)
	return int(event.keycode)


static func event_to_data(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var code := _key_code(event as InputEventKey)
		if code != 0:
			return {"type": "key", "code": code}
	elif event is InputEventMouseButton:
		var button := int((event as InputEventMouseButton).button_index)
		if button != 0:
			return {"type": "mouse", "button": button}
	return {}


static func _sanitize_data(item) -> Dictionary:
	if not (item is Dictionary):
		return {}
	var d := item as Dictionary
	var type := str(d.get("type", ""))
	if type == "key":
		var code := int(d.get("code", 0))
		return {"type": "key", "code": code} if code != 0 else {}
	if type == "mouse":
		var button := int(d.get("button", 0))
		return {"type": "mouse", "button": button} if button != 0 else {}
	return {}


static func _data_to_event(item) -> InputEvent:
	var d := _sanitize_data(item)
	if d.is_empty():
		return null
	if d["type"] == "key":
		return _key_event(int(d["code"]))
	return _mouse_event(int(d["button"]))


static func _same_data(a, b) -> bool:
	var da := _sanitize_data(a)
	var db := _sanitize_data(b)
	if da.is_empty() or db.is_empty() or da["type"] != db["type"]:
		return false
	if da["type"] == "key":
		return int(da["code"]) == int(db["code"])
	return int(da["button"]) == int(db["button"])


static func _key_text(code: int) -> String:
	match code:
		KEY_SHIFT: return "SHIFT"
		KEY_CTRL: return "CTRL"
		KEY_ALT: return "ALT"
		KEY_ESCAPE: return "ESC"
		KEY_SPACE: return "SPACE"
		KEY_TAB: return "TAB"
		KEY_ENTER: return "ENTER"
		KEY_BACKSPACE: return "BACKSPACE"
		KEY_UP: return "UP"
		KEY_DOWN: return "DOWN"
		KEY_LEFT: return "LEFT"
		KEY_RIGHT: return "RIGHT"
		_: return OS.get_keycode_string(code)


static func _mouse_text(button: int) -> String:
	match button:
		MOUSE_BUTTON_LEFT: return "LMB"
		MOUSE_BUTTON_RIGHT: return "RMB"
		MOUSE_BUTTON_MIDDLE: return "MMB"
		MOUSE_BUTTON_WHEEL_UP: return "WHEEL UP"
		MOUSE_BUTTON_WHEEL_DOWN: return "WHEEL DOWN"
		_: return "MOUSE %d" % button


static func _data_text(item) -> String:
	var d := _sanitize_data(item)
	if d.is_empty():
		return "UNBOUND"
	if d["type"] == "key":
		return _key_text(int(d["code"]))
	return _mouse_text(int(d["button"]))


# ---------------------------------------------------------------------------
# Public binding API (used by the Controls tab and gameplay code)
# ---------------------------------------------------------------------------

static func is_rebindable(action: String) -> bool:
	for entry in BINDINGS:
		if entry["id"] == action:
			return true
	return false


## The current binding(s) of an action as display text, e.g. "W / UP".
static func binding_text(action: String) -> String:
	var parts := PackedStringArray()
	for item in _bindings.get(action, []):
		parts.append(_data_text(item))
	if parts.is_empty():
		return "UNBOUND"
	return " / ".join(parts)


## Compact binding text, e.g. "W/UP".
static func binding_text_short(action: String) -> String:
	var parts := PackedStringArray()
	for item in _bindings.get(action, []):
		parts.append(_data_text(item))
	if parts.is_empty():
		return "UNBOUND"
	return "/".join(parts)


## Friendly lowercase phrase for the first binding of an action, used in
## in-game prompt text (e.g. "middle mouse button" for MOUSE_BUTTON_MIDDLE).
static func binding_hint_text(action: String) -> String:
	var items: Array = _bindings.get(action, [])
	if items.is_empty():
		return "unbound"
	var d := _sanitize_data(items[0])
	if d.is_empty():
		return "unbound"
	if d["type"] == "mouse":
		match int(d["button"]):
			MOUSE_BUTTON_LEFT: return "left mouse button"
			MOUSE_BUTTON_RIGHT: return "right mouse button"
			MOUSE_BUTTON_MIDDLE: return "middle mouse button"
			MOUSE_BUTTON_WHEEL_UP: return "mouse wheel up"
			MOUSE_BUTTON_WHEEL_DOWN: return "mouse wheel down"
			_: return "mouse button %d" % int(d["button"])
	return _key_text(int(d["code"])).to_lower()


## Returns fresh events currently bound to an action (for tests).
static func get_binding_events(action: String) -> Array:
	var events: Array = []
	for item in _bindings.get(action, []):
		var ev := _data_to_event(item)
		if ev != null:
			events.append(ev)
	return events


## Rebinds an action to a single key or mouse event. The same input is removed
## from every other action so two actions never share a binding by accident.
## Saves immediately and returns true on success.
static func set_binding(action: String, event: InputEvent) -> bool:
	if not is_rebindable(action):
		return false
	var data := _sanitize_data(event_to_data(event))
	if data.is_empty():
		return false
	for entry in BINDINGS:
		var other: String = entry["id"]
		if other == action:
			continue
		var kept: Array = []
		for item in _bindings.get(other, []):
			if not _same_data(item, data):
				kept.append(item)
		_bindings[other] = kept
	_bindings[action] = [data]
	_apply_bindings()
	save_settings()
	return true


## Restores every action to its built-in default binding and saves.
static func reset_bindings() -> void:
	_bindings = _default_bindings()
	_apply_bindings()
	save_settings()


## Stores and applies the PSX filter toggle, then saves.
static func set_psx_filter(on: bool) -> void:
	psx_filter = on
	save_settings()


## Re-reads the saved file into memory (used by tests to restore the player's
## own settings after a temporary check).
static func reload_from_disk() -> void:
	_bindings = _default_bindings()
	psx_filter = true
	_read_config()
	_apply_bindings()
