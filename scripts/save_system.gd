class_name SaveSystem
extends RefCounted
## Progress save/load for Crimson Vesper. Multiple named slots live in one
## plain-text file, user://savegame.cfg: each slot stores the hunter's
## position, health and camera, the ghouls still standing, the state of
## Chaythe's doors, any claimed relics and the play time, plus a timestamp and
## a short summary for the menu list. Volume settings live separately in
## user://audio_settings.cfg (GameAudio).
##
## Slot ids are positive integers assigned in order (1, 2, 3, ...) and shown
## in the UI as "Slot 01", "Slot 02", .... Old single-slot saves written by
## version 1 of the format are read as Slot 01 and upgraded on the next write.

const SAVE_PATH := "user://savegame.cfg"
const SAVE_VERSION := 2
const LEGACY_VERSION := 1
const MAX_SLOTS := 20


# ---------------------------------------------------------------------------
# Public queries
# ---------------------------------------------------------------------------

## True when at least one readable, current-version save slot exists.
static func has_save() -> bool:
	return not _read_slots().is_empty()


## Number of valid save slots.
static func slot_count() -> int:
	return _read_slots().size()


## Every valid slot as {id, saved_at_text, saved_at_unix, summary}, newest
## first. Ties are broken by the higher slot id (the more recent creation).
static func list_slots() -> Array[Dictionary]:
	var slots := _read_slots()
	var out: Array[Dictionary] = []
	for key in slots.keys():
		var id := int(key)
		var entry: Dictionary = slots[key]
		out.append({
			"id": id,
			"saved_at_text": str(entry.get("saved_at_text", "")),
			"saved_at_unix": float(entry.get("saved_at_unix", 0.0)),
			"summary": str(entry.get("summary", "")),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta := float(a.get("saved_at_unix", 0.0))
		var tb := float(b.get("saved_at_unix", 0.0))
		if not is_equal_approx(ta, tb):
			return ta > tb
		return int(a.get("id", 0)) > int(b.get("id", 0))
	)
	return out


## Newest valid slot id, or 0 when there are no saves (the Continue target).
static func latest_slot_id() -> int:
	var slots := list_slots()
	if slots.is_empty():
		return 0
	return int(slots[0].get("id", 0))


## Metadata of one slot, or an empty Dictionary if it is missing/invalid.
static func get_slot_info(slot_id: int) -> Dictionary:
	var slots := _read_slots()
	if not slots.has(slot_id):
		return {}
	var entry: Dictionary = slots[slot_id]
	return {
		"id": slot_id,
		"saved_at_text": str(entry.get("saved_at_text", "")),
		"saved_at_unix": float(entry.get("saved_at_unix", 0.0)),
		"summary": str(entry.get("summary", "")),
	}


## Metadata of the newest slot (kept as a convenient alias for tests/docs).
static func get_save_info() -> Dictionary:
	return get_slot_info(latest_slot_id())


## Returns the saved snapshot in `slot_id`, or an empty Dictionary if that
## slot does not exist or is invalid.
static func load_slot(slot_id: int) -> Dictionary:
	var slots := _read_slots()
	if not slots.has(slot_id):
		return {}
	var entry: Dictionary = slots[slot_id]
	var state = entry.get("state", null)
	if not (state is Dictionary):
		return {}
	return state as Dictionary


## Returns the newest slot's snapshot, or an empty Dictionary if none exist.
static func load_latest() -> Dictionary:
	return load_slot(latest_slot_id())


# ---------------------------------------------------------------------------
# Public writes
# ---------------------------------------------------------------------------

## Creates a fresh slot (next free id) holding `snapshot`. Returns the new slot
## id, or -1 if all slots are full or the file could not be written.
static func create_slot(snapshot: Dictionary, summary: String = "") -> int:
	var slots := _read_slots()
	var next_id := 1
	for key in slots.keys():
		next_id = maxi(next_id, int(key) + 1)
	if next_id > MAX_SLOTS:
		return -1
	slots[next_id] = _make_entry(snapshot, summary)
	if not _write_slots(slots):
		return -1
	return next_id


## Writes `snapshot` into an existing or new `slot_id`. Returns true on success.
static func save_slot(slot_id: int, snapshot: Dictionary, summary: String = "") -> bool:
	if slot_id <= 0 or slot_id > MAX_SLOTS:
		return false
	var slots := _read_slots()
	slots[slot_id] = _make_entry(snapshot, summary)
	return _write_slots(slots)


## Removes one slot. Returns true when the change was written (or the slot did
## not exist).
static func delete_slot(slot_id: int) -> bool:
	var slots := _read_slots()
	if not slots.has(slot_id):
		return true
	slots.erase(slot_id)
	if slots.is_empty():
		delete_all()
		return true
	return _write_slots(slots)


## Removes every save slot (the whole save file).
static func delete_all() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


## Backwards-compatible alias for delete_all().
static func delete_save() -> void:
	delete_all()


# ---------------------------------------------------------------------------
# Internals
# ---------------------------------------------------------------------------

static func _make_entry(snapshot: Dictionary, summary: String) -> Dictionary:
	return {
		"saved_at_text": Time.get_datetime_string_from_system(false, true),
		"saved_at_unix": Time.get_unix_time_from_system(),
		"summary": summary,
		"state": snapshot.duplicate(true),
	}


## Reads and validates every slot on disk. Also reads version-1 single-slot
## saves as slot 1 so existing progress carries over after the upgrade.
static func _read_slots() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return {}
	var version := int(cfg.get_value("meta", "version", 0))
	var slots: Dictionary = {}
	if version == SAVE_VERSION:
		var raw = cfg.get_value("slots", "entries", null)
		if raw is Dictionary:
			for key in (raw as Dictionary).keys():
				var id := int(key)
				var entry = (raw as Dictionary)[key]
				if id <= 0 or id > MAX_SLOTS or not (entry is Dictionary):
					continue
				var d := entry as Dictionary
				var state = d.get("state", null)
				if not (state is Dictionary):
					continue
				slots[id] = {
					"saved_at_text": str(d.get("saved_at_text", "")),
					"saved_at_unix": float(d.get("saved_at_unix", 0.0)),
					"summary": str(d.get("summary", "")),
					"state": state,
				}
	elif version == LEGACY_VERSION:
		var state = cfg.get_value("game", "state", null)
		if state is Dictionary:
			slots[1] = {
				"saved_at_text": str(cfg.get_value("meta", "saved_at_text", "")),
				"saved_at_unix": float(cfg.get_value("meta", "saved_at_unix", 0.0)),
				"summary": str(cfg.get_value("meta", "summary", "")),
				"state": state,
			}
	return slots


static func _write_slots(slots: Dictionary) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	var entries: Dictionary = {}
	for key in slots.keys():
		var id := int(key)
		if id <= 0 or id > MAX_SLOTS:
			continue
		entries[id] = slots[key]
	cfg.set_value("slots", "entries", entries)
	return cfg.save(SAVE_PATH) == OK
