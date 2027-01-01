extends Node3D
## Enemy spawner for the testing ground (res://test.tscn).
##
## Owns the roster of every non-unique enemy type in Crimson Vesper, spawns
## them into the arena (hotkeys 1-3 or the on-screen panel), and keeps the
## combat HUD, lock-on targets, combat score and corpse harvest in step with
## the live roster. Every stat comes from editable resources in
## res://resource/enemies/:
##   - ghoul.tres         the one standard ghoul (campaign + Black Spiral)
##   - thorn_warden.tres  the Black Spiral boss
##   - dune_scorpion.tres the Pale Shore ambusher

signal roster_changed
## Emitted when the arena awards banked resources: draining a non-boss husk
## grants blood + Vesper Essence, slaying the boss grants blood only.
signal resources_granted(blood: int, essence: int)
## Emitted after Reset Arena clears the tallies so the host can clear its bank.
signal arena_reset

const SPAWN_GROUND_Y := 0.05
## Vesper Essence granted with each drained non-boss husk (memento Ascension).
const HARVEST_ESSENCE_REWARD := 1
const SCORPION_GROUND_Y := 0.06
const HARVEST_RANGE := 3.8
const HARVEST_HEIGHT := 2.8
const HARVEST_DURATION := 1.35
const LOCK_HINT_RANGE := 14.0
const LOCK_HINT_DURATION := 5.0
const PANEL_WIDTH := 372.0

const GHOUL_STATS_PATH := "res://resource/enemies/ghoul.tres"
const THORN_WARDEN_STATS_PATH := "res://resource/enemies/thorn_warden.tres"
const DUNE_SCORPION_STATS_PATH := "res://resource/enemies/dune_scorpion.tres"

## Every enemy type the player can meet (one ghoul, the boss, one scorpion),
## in hotkey order. Stats are read from each `stats_path` resource.
const ROSTER := [
	{
		"id": "ghoul", "kind": "ghoul", "label": "Ghoul",
		"stats_path": GHOUL_STATS_PATH, "hotkey": KEY_1, "key": "1",
		"blurb": "The one standard ghoul shared by Chaythe's bridge and the Black Spiral. Slay it and hold absorb to drain its husk.",
	},
	{
		"id": "thorn_warden", "kind": "ghoul", "label": "Thorn Warden",
		"stats_path": THORN_WARDEN_STATS_PATH, "hotkey": KEY_2, "key": "2",
		"blurb": "The Black Spiral's boss - guards the crown at the summit. Bosses keep the top-centre bar and cannot be drained.",
	},
	{
		"id": "dune_scorpion", "kind": "scorpion", "label": "Dune Scorpion",
		"stats_path": DUNE_SCORPION_STATS_PATH, "hotkey": KEY_3, "key": "3",
		"blurb": "The Pale Shore's burrowing ambusher. Slay it and hold absorb to drain its husk.",
	},
]

## Where spawned enemies appear (x, z used; y is the arena floor). The first
## free anchor is used, so "Spawn All" spreads the roster around the centre.
@export var spawn_anchors: PackedVector3Array = PackedVector3Array([
	Vector3(0.0, 0.0, -0.5),
	Vector3(-4.6, 0.0, -2.0),
	Vector3(4.6, 0.0, -2.0),
	Vector3(-9.0, 0.0, -3.5),
	Vector3(9.0, 0.0, -3.5),
	Vector3(-12.5, 0.0, 0.0),
	Vector3(12.5, 0.0, 0.0),
	Vector3(0.0, 0.0, -7.5),
	Vector3(-5.0, 0.0, -8.5),
	Vector3(5.0, 0.0, -8.5),
	Vector3(-13.5, 0.0, -7.0),
	Vector3(13.5, 0.0, -7.0),
])

var player: HunterPlayer
var hud: GameHUD
var audio: GameAudio
var fx_parent: Node3D
var enemies_root: Node3D

## Living and dead enemies alike (non-boss husks remain until absorbed; both
## kinds leave this list on `freed` / Clear).
var enemies: Array = []
var enemy_meta: Dictionary = {}

## Bank totals mirrored into the status line by the host (test_arena.gd owns
## the bank so spending in the character menu stays in step with the readout).
var banked_blood := 0
var banked_essence := 0
## Backwards-compatible view of the banked blood total (old probes read/write
## `spawner.blood`); prefer test_arena.add_blood / get_banked_blood.
var blood: int:
	get:
		return banked_blood
	set(value):
		banked_blood = maxi(0, value)
		_update_status()
var slain := 0

var _serial := 0
var _spawn_cursor := 0
var _stats_cache: Dictionary = {}
var _harvest_fx: BloodHarvestFX = null
var _harvest_target: Node3D = null
var _harvest_progress := 0.0
var _combat_music_hold := 0.0
var _lock_hint_seen := false
var _lock_hint_active := false
var _lock_hint_left := 0.0

var _ui_layer: CanvasLayer
var _root_control: Control
var _panel: PanelContainer
var _status_label: Label
var _buttons: Dictionary = {}
var _hotkeys: Dictionary = {}
var _f_title: Font
var _f_caps: Font
var _f_body: Font


func _ready() -> void:
	_f_title = load("res://assets/fonts/CinzelDecorative-Bold.ttf") as Font
	_f_caps = load("res://assets/fonts/Cinzel-Regular.ttf") as Font
	_f_body = load("res://assets/fonts/CormorantGaramond-Regular.ttf") as Font
	for def in ROSTER:
		_hotkeys[int(def["hotkey"])] = String(def["id"])
	_build_ui()
	_update_status()
	if not get_viewport().size_changed.is_connected(_layout_panel):
		get_viewport().size_changed.connect(_layout_panel)


## Called by test_arena.gd once the hunter, HUD, audio and FX are built.
func configure(p_player: HunterPlayer, p_hud: GameHUD, p_audio: GameAudio, p_fx_parent: Node3D, p_enemies_root: Node3D) -> void:
	player = p_player
	hud = p_hud
	audio = p_audio
	fx_parent = p_fx_parent
	enemies_root = p_enemies_root
	if is_instance_valid(fx_parent) and _harvest_fx == null:
		_harvest_fx = BloodHarvestFX.new()
		fx_parent.add_child(_harvest_fx)
	_update_status()


func _configured() -> bool:
	return is_instance_valid(player) and is_instance_valid(enemies_root) and is_inside_tree()


## Updates the banked totals shown in the panel status line.
func set_bank_totals(blood: int, essence: int) -> void:
	banked_blood = maxi(0, blood)
	banked_essence = maxi(0, essence)
	_update_status()


## Public hook so the host can drop any in-progress blood absorption when the
## character menu opens.
func cancel_harvest() -> void:
	_cancel_harvest()


# ---------------------------------------------------------------------------
# Roster lookup and spawning
# ---------------------------------------------------------------------------

func roster_def(id: String) -> Dictionary:
	for def in ROSTER:
		if String(def["id"]) == id:
			return def
	return {}


func roster_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for def in ROSTER:
		ids.append(String(def["id"]))
	return ids


## Loads (and caches) the editable EnemyStats resource for a roster entry.
func stats_for_roster(def: Dictionary) -> EnemyStats:
	var path := String(def.get("stats_path", ""))
	if path == "":
		return null
	if not _stats_cache.has(path):
		_stats_cache[path] = load(path) as EnemyStats
	if _stats_cache[path] == null:
		push_error("[EnemySpawner] could not load enemy stats: %s" % path)
	return _stats_cache[path] as EnemyStats


func alive_count() -> int:
	var n := 0
	for e in enemies:
		if is_instance_valid(e) and e.is_alive():
			n += 1
	return n


## Spawns one enemy of roster type `id` (empty string if the roster has no
## such entry or the spawner is not wired up yet). Returns the new node.
func spawn_enemy(id: String) -> Node3D:
	if not _configured():
		return null
	var def := roster_def(id)
	if def.is_empty():
		push_warning("[EnemySpawner] unknown enemy '%s'" % id)
		return null
	var anchor := _pick_anchor()
	if String(def["kind"]) == "scorpion":
		return _spawn_scorpion_enemy(def, anchor)
	return _spawn_ghoul_enemy(def, anchor)


func spawn_by_index(index: int) -> Node3D:
	if index < 0 or index >= ROSTER.size():
		return null
	return spawn_enemy(String(ROSTER[index]["id"]))


## Spawns one of every roster entry.
func spawn_all() -> Array:
	var out: Array = []
	for def in ROSTER:
		var e := spawn_enemy(String(def["id"]))
		if e != null:
			out.append(e)
	return out


func _spawn_ghoul_enemy(def: Dictionary, anchor: Vector3) -> BridgeGhoul:
	var pos := Vector3(anchor.x, SPAWN_GROUND_Y, anchor.z)
	var ghoul := BridgeGhoul.new()
	ghoul.name = "%s_%d" % [String(def["id"]), _serial]
	_serial += 1
	var stats := stats_for_roster(def)
	if stats != null:
		ghoul.apply_stats(stats)
		ghoul.stats = stats
	ghoul.player = player
	ghoul.fx_parent = fx_parent
	ghoul.spawn_point = pos
	ghoul.home_yaw = _yaw_to_player(pos)
	ghoul.damaged.connect(_on_enemy_damaged.bind(ghoul))
	ghoul.broke.connect(_on_enemy_broke)
	ghoul.died.connect(_on_enemy_died)
	ghoul.attack_evaded.connect(_on_enemy_evaded)
	ghoul.swung.connect(_on_enemy_swung)
	ghoul.freed.connect(_on_enemy_freed)
	if stats != null and not is_equal_approx(stats.scale, 1.0):
		ghoul.scale = Vector3.ONE * maxf(stats.scale, 0.05)
	enemies_root.add_child(ghoul)
	enemies.append(ghoul)
	enemy_meta[ghoul] = def
	_refresh_targets()
	_update_status()
	roster_changed.emit()
	return ghoul


func _spawn_scorpion_enemy(def: Dictionary, anchor: Vector3) -> DesertScorpion:
	var pos := Vector3(anchor.x, SCORPION_GROUND_Y, anchor.z)
	var scorpion := DesertScorpion.new()
	scorpion.name = "%s_%d" % [String(def["id"]), _serial]
	_serial += 1
	var stats := stats_for_roster(def)
	if stats != null:
		scorpion.apply_stats(stats)
		scorpion.stats = stats
	scorpion.player = player
	scorpion.fx_parent = fx_parent
	scorpion.spawn_point = pos
	scorpion.home_yaw = _yaw_to_player(pos)
	scorpion.damaged.connect(_on_enemy_damaged.bind(scorpion))
	scorpion.broke.connect(_on_enemy_broke)
	scorpion.died.connect(_on_enemy_died)
	scorpion.attack_evaded.connect(_on_enemy_evaded)
	scorpion.swung.connect(_on_enemy_swung)
	scorpion.freed.connect(_on_enemy_freed)
	if stats != null and not is_equal_approx(stats.scale, 1.0):
		scorpion.scale = Vector3.ONE * maxf(stats.scale, 0.05)
	enemies_root.add_child(scorpion)
	enemies.append(scorpion)
	enemy_meta[scorpion] = def
	# Fresh ambusher behaviour: start buried, then burst out of the sand so
	# the test spawn is immediately visible and ready to fight.
	scorpion.reset_enemy(false)
	scorpion.emerge(false)
	_refresh_targets()
	_update_status()
	roster_changed.emit()
	return scorpion


func _yaw_to_player(pos: Vector3) -> float:
	if not is_instance_valid(player):
		return 0.0
	var to_p := player.global_position - pos
	return atan2(to_p.x, to_p.z)


func _pick_anchor() -> Vector3:
	if spawn_anchors.is_empty():
		return Vector3(0.0, 0.0, -0.5)
	var n := spawn_anchors.size()
	for step in range(n):
		var idx := (_spawn_cursor + step) % n
		var a: Vector3 = spawn_anchors[idx]
		var free := true
		for e in enemies:
			if not is_instance_valid(e):
				continue
			var dx: float = e.global_position.x - a.x
			var dz: float = e.global_position.z - a.z
			if dx * dx + dz * dz < 2.0 * 2.0:
				free = false
				break
		if free:
			_spawn_cursor = (idx + 1) % n
			return a
	# All anchors are crowded: cycle through and nudge outward below.
	var base: Vector3 = spawn_anchors[_spawn_cursor % n]
	_spawn_cursor = (_spawn_cursor + 1) % n
	return base + Vector3(-1.3, 0.0, 0.6)


func _refresh_targets() -> void:
	if not is_instance_valid(player):
		return
	var t: Array = []
	for e in enemies:
		if is_instance_valid(e):
			t.append(e)
	player.targets = t


## Clears every spawned enemy (dead husks included). `reset_stats` also zeroes
## the SLAIN / BLOOD readout and re-arms the one-time lock-on hint.
func clear_all(reset_stats: bool = false) -> void:
	_cancel_harvest()
	if is_instance_valid(player):
		player.lock_target = null
	if is_instance_valid(hud):
		hud.set_lock_target(null)
		hud.set_enemy_bar("", 0.0, false)
		hud.set_lock_hint(false)
		hud.set_harvest_prompt(false)
		if reset_stats:
			hud.hide_toast()
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	enemy_meta.clear()
	_serial = 0
	_spawn_cursor = 0
	_combat_music_hold = 0.0
	if reset_stats:
		slain = 0
		_lock_hint_seen = false
		_lock_hint_active = false
		_lock_hint_left = 0.0
	_refresh_targets()
	_update_status()
	roster_changed.emit()
	if reset_stats:
		arena_reset.emit()


## Clear Enemies hotkey/button: empties the arena, keeps the kill tally.
func clear_enemies() -> void:
	clear_all(false)


## Reset Arena hotkey/button: clears enemies, resets the tallies and puts the
## hunter back at the arena spawn with full health, ultimate and handgun.
func reset_arena() -> void:
	clear_all(true)
	if is_instance_valid(player):
		player.teleport(SPAWN_POINT_FALLBACK if not player.spawn_point.is_finite() else player.spawn_point, 0.0, HunterPlayer.CAM_PITCH)
		player.restore_full_health()
		player.reset_ultimate()
		player.reset_gun()
		player.lock_target = null
	if is_instance_valid(audio):
		audio.play_ui_confirm()


const SPAWN_POINT_FALLBACK := Vector3(0.0, 0.08, 10.5)


# ---------------------------------------------------------------------------
# Player respawn / ultimate freeze hooks
# ---------------------------------------------------------------------------

## Restores the hunter's arena state after death: living enemies return to
## their posts at full health, felled ones stay as they are.
func on_player_respawned() -> void:
	_cancel_harvest()
	_combat_music_hold = 0.0
	if is_instance_valid(player):
		player.lock_target = null
	for e in enemies:
		if not is_instance_valid(e):
			continue
		if e is DesertScorpion:
			if e.is_alive():
				e.reset_enemy(true)
		elif e.is_alive():
			e.reset_enemy()
	if is_instance_valid(hud):
		hud.set_lock_target(null)
		hud.set_enemy_bar("", 0.0, false)
		hud.set_lock_hint(false)
	_update_status()


func set_all_frozen(on: bool) -> void:
	for e in enemies:
		if is_instance_valid(e) and e.has_method("set_frozen"):
			e.set_frozen(on)


# ---------------------------------------------------------------------------
# Per-frame HUD / harvest / combat score
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if capture_mode():
		return
	if not is_instance_valid(player) or not is_instance_valid(hud):
		return
	_combat_music_hold = maxf(0.0, _combat_music_hold - delta)
	_sync_enemy_bar(delta)
	_update_harvest(delta)
	if is_instance_valid(audio):
		var in_combat := not player.input_locked and (_engaged_enemy() != null or _combat_music_hold > 0.0)
		audio.set_combat(in_combat)


var _capture_mode := false


func capture_mode() -> bool:
	return _capture_mode


func set_capture_mode(on: bool) -> void:
	_capture_mode = on


func _is_boss_enemy(e: Node) -> bool:
	return is_instance_valid(e) and e.has_method("is_boss") and e.is_boss()


## The enemy that should own the top-centre vitality bar: only bosses do.
## Non-boss enemies use their floating world-space bar above the model.
func _engaged_enemy() -> Node3D:
	if not is_instance_valid(player):
		return null
	if player._lock_active() and _is_boss_enemy(player.lock_target):
		return player.lock_target
	var best: Node3D = null
	var best_d := 17.0
	for e in enemies:
		if not is_instance_valid(e) or not e.is_alive() or not _is_boss_enemy(e):
			continue
		var d: float = player.global_position.distance_to(e.global_position)
		var engaged: bool = e.bar_timer > 0.0 or e.state == BridgeGhoul.State.ATTACK \
			or e.state == BridgeGhoul.State.STAGGER \
			or (e.state == BridgeGhoul.State.CHASE and d < 13.5)
		if engaged and d < best_d:
			best_d = d
			best = e
	return best


func _sync_enemy_bar(delta: float) -> void:
	var bar_enemy := _engaged_enemy()
	if bar_enemy != null:
		hud.set_enemy_bar(bar_enemy.get_enemy_name(), bar_enemy.get_bar_ratio(), true, bar_enemy.get_break_ratio())
	else:
		hud.set_enemy_bar("", 0.0, false)
	_sync_lock_hint(delta)


func _sync_lock_hint(delta: float) -> void:
	var can_show := not player.input_locked and not player._lock_active() and not player.is_ultimate_active()
	var near_enemy := false
	if can_show:
		for e in enemies:
			if not is_instance_valid(e) or not e.is_alive():
				continue
			if player.global_position.distance_to(e.global_position) <= LOCK_HINT_RANGE:
				near_enemy = true
				break
	if not _lock_hint_seen:
		if near_enemy:
			_lock_hint_seen = true
			_lock_hint_active = true
			_lock_hint_left = LOCK_HINT_DURATION
	elif _lock_hint_active:
		_lock_hint_left -= maxf(delta, 0.0)
		if not can_show or not near_enemy or _lock_hint_left <= 0.0:
			_lock_hint_active = false
	var show_hint := _lock_hint_active and can_show and near_enemy
	hud.set_lock_hint(show_hint, "%s to lock onto target" % GameSettings.binding_hint_text("lock_on"))


# ---------------------------------------------------------------------------
# Corpse blood absorption (scorpion husks)
# ---------------------------------------------------------------------------

func _cancel_harvest() -> void:
	_harvest_target = null
	_harvest_progress = 0.0
	if _harvest_fx != null and is_instance_valid(_harvest_fx):
		_harvest_fx.stop()
	if is_instance_valid(hud):
		hud.set_harvest_prompt(false)


func _update_harvest(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(hud):
		return
	if player.input_locked or player.is_ultimate_active():
		_cancel_harvest()
		hud.set_aim_state(false, false)
		return
	var best: Node3D = null
	var best_d := HARVEST_RANGE
	for e in enemies:
		if not is_instance_valid(e) or not e.has_method("can_harvest") or not e.can_harvest():
			continue
		if not (e is Node3D):
			continue
		var enemy := e as Node3D
		var to_enemy := enemy.global_position - player.global_position
		if absf(to_enemy.y) > HARVEST_HEIGHT:
			continue
		var flat := Vector2(to_enemy.x, to_enemy.z).length()
		if flat <= best_d:
			best = enemy
			best_d = flat
	var aimed: bool = best != null and player.is_aiming_at(best.get_harvest_point())
	hud.set_aim_state(player.is_aiming(), aimed)
	var key_text := GameSettings.binding_hint_text("harvest").to_upper()
	if best == null:
		if _harvest_target != null or _harvest_progress > 0.0 or (_harvest_fx != null and _harvest_fx.is_active()):
			_cancel_harvest()
		else:
			hud.set_harvest_prompt(false)
		return
	if _harvest_target != best:
		_harvest_target = best
		_harvest_progress = 0.0
		if _harvest_fx != null:
			_harvest_fx.stop()
	if aimed:
		_harvest_progress = minf(1.0, _harvest_progress + delta / HARVEST_DURATION)
		var hand_pos := player.global_position + Vector3(0.0, 1.15, 0.0)
		if is_instance_valid(player.model) and player.model.hand_l != null:
			hand_pos = player.model.hand_l.global_position
		if _harvest_fx != null and is_instance_valid(_harvest_fx):
			if not _harvest_fx.is_active():
				_harvest_fx.start()
			_harvest_fx.set_endpoints(best.get_harvest_point(), hand_pos)
			_harvest_fx.advance(delta)
		hud.set_harvest_prompt(true, "HOLD %s  -  ABSORB BLOOD" % key_text, _harvest_progress)
		if _harvest_progress >= 1.0:
			_finish_harvest(best)
	else:
		_harvest_progress = 0.0
		if _harvest_fx != null and is_instance_valid(_harvest_fx):
			_harvest_fx.stop()
		var prompt := "AIM AT THE BLOOD" if player.is_aiming() \
			else "HOLD %s  -  AIM AT THE BLOOD" % key_text
		hud.set_harvest_prompt(true, prompt, 0.0)


func _finish_harvest(target: Node3D) -> void:
	var was_target := target
	_harvest_target = null
	_harvest_progress = 0.0
	if _harvest_fx != null and is_instance_valid(_harvest_fx):
		_harvest_fx.stop()
	if is_instance_valid(hud):
		hud.set_harvest_prompt(false)
	if not is_instance_valid(was_target) or not was_target.has_method("can_harvest") \
			or not was_target.can_harvest():
		return
	var reward := 0
	if was_target.has_method("get_blood_reward"):
		reward = int(was_target.get_blood_reward())
	was_target.mark_harvested()
	resources_granted.emit(reward, HARVEST_ESSENCE_REWARD)
	if is_instance_valid(hud):
		hud.show_felled_note("BLOOD ABSORBED  ·  +%d   ·   VESPER ESSENCE +%d" % [reward, HARVEST_ESSENCE_REWARD])
	if is_instance_valid(audio):
		audio.play_ui_confirm()
	_update_status()


# ---------------------------------------------------------------------------
# Enemy signal handlers
# ---------------------------------------------------------------------------

func _on_enemy_damaged(amount: float, world_pos: Vector3, step: int, _enemy: Node3D) -> void:
	if is_instance_valid(hud):
		hud.spawn_damage_number(world_pos, amount, step)
	if is_instance_valid(audio):
		audio.play_enemy_hit(world_pos)


## Break impact: camera kick, golden screen surge + BREAK! callout + HUD
## break-bar flare, and the layered break stinger.
func _on_enemy_broke(world_pos: Vector3) -> void:
	if is_instance_valid(player):
		player.add_shake(0.86, 1.8)
	if is_instance_valid(hud):
		hud.flash_enemy_break(world_pos)
	if is_instance_valid(audio):
		audio.play_break(world_pos)


func _on_enemy_swung(world_pos: Vector3, variant: int) -> void:
	if is_instance_valid(audio):
		audio.play_enemy_swing(world_pos, variant)


func _on_enemy_evaded(world_pos: Vector3) -> void:
	if is_instance_valid(hud):
		hud.spawn_evade(world_pos)


func _on_enemy_died(enemy: Node3D) -> void:
	if not is_instance_valid(enemy):
		return
	slain += 1
	var was_boss: bool = enemy.has_method("is_boss") and enemy.is_boss()
	if was_boss:
		# Bosses keep the old auto-reward + banner behaviour and never become
		# harvestable husks.
		var award: int = int(enemy.get_blood_reward()) if enemy.has_method("get_blood_reward") else 0
		var felled := String(enemy.get_felled_text()) if enemy.has_method("get_felled_text") else "BOSS SLAIN"
		resources_granted.emit(award, 0)
		if is_instance_valid(hud):
			hud.show_banner("BOSS SLAIN", felled,
				"The Warden's strength is spent. Spawn another to test again.")
		if is_instance_valid(audio):
			audio.play_ghoul_death(enemy.global_position)
		_combat_music_hold = 3.6
	else:
		# Every non-boss husk stays whole until its blood is absorbed.
		if is_instance_valid(audio):
			audio.play_ghoul_death(enemy.global_position)
		_combat_music_hold = maxf(_combat_music_hold, 2.4)
	_update_status()


func _on_enemy_freed(enemy: Node3D) -> void:
	enemies.erase(enemy)
	enemy_meta.erase(enemy)
	if is_instance_valid(player):
		if player.lock_target == enemy:
			player.lock_target = null
	if _harvest_target == enemy:
		_cancel_harvest()
	_refresh_targets()
	_update_status()
	roster_changed.emit()


# ---------------------------------------------------------------------------
# Hotkeys
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if ke.ctrl_pressed or ke.alt_pressed or ke.meta_pressed:
		return
	# Leave keys typed into the arena's amount field (or any text input) alone.
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return
	var code := int(ke.physical_keycode) if ke.physical_keycode != 0 else int(ke.keycode)
	if _hotkeys.has(code):
		get_viewport().set_input_as_handled()
		_spawn_from_input(String(_hotkeys[code]))
	elif code == KEY_B:
		get_viewport().set_input_as_handled()
		_spawn_all_from_input()
	elif code == KEY_0:
		get_viewport().set_input_as_handled()
		clear_enemies()
		_ui_confirm()
	elif code == KEY_R:
		get_viewport().set_input_as_handled()
		reset_arena()


func _spawn_from_input(id: String) -> void:
	if not _configured():
		return
	if spawn_enemy(id) != null:
		_ui_confirm()


func _spawn_all_from_input() -> void:
	if not _configured():
		return
	if not spawn_all().is_empty():
		_ui_confirm()


func _ui_confirm() -> void:
	if is_instance_valid(audio):
		audio.play_ui_confirm()


# ---------------------------------------------------------------------------
# On-screen roster panel (CanvasLayer 20, above the HUD)
# ---------------------------------------------------------------------------

func _panel_style(bg: Color, border: Color, border_w: int = 1, radius: int = 3, margin_h: int = 14, margin_v: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	return sb


func _make_label(text: String, font: Font, size: int, color: Color, outline: int = 3) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.035, 0.8))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_button(text: String, tooltip: String, accent: bool = false, height: float = 38.0) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tooltip
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0.0, height)
	b.add_theme_font_override("font", _f_caps)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color(0.94, 0.88, 0.80, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.84, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.80, 0.72, 1.0))
	var border := Color(0.66, 0.22, 0.19, 0.9) if accent else Color(0.38, 0.31, 0.24, 0.9)
	b.add_theme_stylebox_override("normal", _panel_style(Color(0.062, 0.048, 0.088, 0.92), border, 1, 3, 12, 6))
	b.add_theme_stylebox_override("hover", _panel_style(Color(0.17, 0.06, 0.075, 0.96), Color(0.86, 0.42, 0.34, 0.95), 1, 3, 12, 6))
	b.add_theme_stylebox_override("pressed", _panel_style(Color(0.27, 0.085, 0.085, 0.98), Color(1.0, 0.62, 0.46, 1.0), 1, 3, 12, 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_entered.connect(func() -> void:
		if is_instance_valid(audio):
			audio.play_ui_hover())
	return b


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "SpawnerUI"
	_ui_layer.layer = 20
	add_child(_ui_layer)

	_root_control = Control.new()
	_root_control.name = "Root"
	_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_root_control)
	_root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel",
		_panel_style(Color(0.028, 0.022, 0.045, 0.92), Color(0.48, 0.38, 0.27, 0.9), 1, 4, 16, 13))
	_root_control.add_child(_panel)

	var col := VBoxContainer.new()
	col.name = "Roster"
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)

	var tag := _make_label("THE TESTING GROUND", _f_caps, 11, Color(0.86, 0.70, 0.48, 0.95))
	col.add_child(tag)
	var title := _make_label("ENEMY SPAWNER", _f_title, 24, Color(0.94, 0.88, 0.80, 1.0), 4)
	col.add_child(title)
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = Color(0.62, 0.48, 0.32, 0.65)
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule)

	var roster_head := _make_label("SPAWN  -  PRESS 1-3 OR CLICK", _f_caps, 10, Color(0.72, 0.64, 0.58, 0.9))
	col.add_child(roster_head)

	for def in ROSTER:
		var st := stats_for_roster(def)
		var hp := int(st.max_hp) if st != null else 0
		var is_boss := st.boss if st != null else false
		var suffix := "  -  BOSS" if is_boss else ""
		var label := "[%s]  %s  -  %d HP%s" % [
			String(def["key"]), String(def["label"]).to_upper(), hp, suffix]
		var btn := _make_button(label, String(def["blurb"]), is_boss, 36.0)
		btn.name = "Spawn_%s" % String(def["id"])
		btn.pressed.connect(_on_spawn_button.bind(String(def["id"])))
		col.add_child(btn)
		_buttons[String(def["id"])] = btn

	var rule2 := ColorRect.new()
	rule2.name = "Rule2"
	rule2.color = Color(0.62, 0.48, 0.32, 0.35)
	rule2.custom_minimum_size = Vector2(0.0, 1.0)
	rule2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule2)

	var spawn_all_btn := _make_button("SPAWN ALL  [B]", "Spawn one of every enemy in the roster at once.", true, 34.0)
	spawn_all_btn.name = "SpawnAll"
	spawn_all_btn.pressed.connect(_on_spawn_all_button)
	col.add_child(spawn_all_btn)
	var clear_btn := _make_button("CLEAR ENEMIES  [0]", "Remove every spawned enemy from the arena. Keeps the SLAIN / BLOOD tally.", false, 34.0)
	clear_btn.name = "ClearAll"
	clear_btn.pressed.connect(_on_clear_button)
	col.add_child(clear_btn)
	var reset_btn := _make_button("RESET ARENA  [R]", "Clear every enemy, reset the tally and return the hunter to the spawn at full health.", false, 34.0)
	reset_btn.name = "ResetArena"
	reset_btn.pressed.connect(_on_reset_button)
	col.add_child(reset_btn)

	_status_label = _make_label("", _f_caps, 12, Color(0.95, 0.84, 0.68, 0.98))
	_status_label.name = "Status"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status_label)

	var hint1 := _make_label("1-3 spawn   B spawn all   0 clear   R reset arena", _f_body, 15, Color(0.80, 0.74, 0.68, 0.9), 2)
	hint1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint1)
	var hint2 := _make_label("ESC / F1 frees the cursor to click buttons  -  F2 toggles the PS2 filter", _f_body, 15, Color(0.72, 0.66, 0.62, 0.82), 2)
	hint2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint2)

	call_deferred("_layout_panel")


func _layout_panel() -> void:
	if _panel == null or _root_control == null:
		return
	var area := _root_control.size
	if area.x <= 0.0 or area.y <= 0.0:
		area = get_viewport().get_visible_rect().size
	var min_size := _panel.get_combined_minimum_size()
	_panel.size = Vector2(maxf(PANEL_WIDTH, min_size.x), min_size.y)
	_panel.position = Vector2(maxf(12.0, area.x - _panel.size.x - 24.0), 24.0)


func _update_status() -> void:
	if _status_label == null:
		return
	_status_label.text = "ALIVE %d   SLAIN %d   BLOOD %d   ESSENCE %d" % [
		alive_count(), slain, banked_blood, banked_essence]


func _on_spawn_button(id: String) -> void:
	_spawn_from_input(id)


func _on_spawn_all_button() -> void:
	_spawn_all_from_input()


func _on_clear_button() -> void:
	clear_enemies()
	_ui_confirm()


func _on_reset_button() -> void:
	reset_arena()
