extends Node3D
## Crimson Vesper — entry point. Builds the world, spawns the hunter and the
## bridge ghoul whose defeat parts Chaythe's doors, and watches for the final
## walk into the sanctuary. Also hosts a small automated screenshot director
## and self-tests (pass `-- --shots=<dir>` etc.).

const SPAWN_POINT := Vector3(0.0, 0.12, 22.6)
const ENDING_POINT := Vector3(0.0, 2.3, -52.2)

## The Crimson Relic hunt is parked for a future update: the relics, pips and
## pickup/toast code all remain in the project (collectible.gd, relic_pips.gd,
## crystal.gdshader, the block below and the _spawn/_check/_claim functions).
## Flip this to true to scatter the relics across the outskirts again. The gate
## currently opens only when the bridge ghoul is defeated.
const RELICS_ENABLED := false
## Pause between felling the ghoul and the cathedral doors parting.
const GATE_UNLOCK_DELAY := 2.0
const RELIC_PICKUP_RADIUS := 1.75

const RELIC_DATA := [
	{
		"name": "Tear of Dawn", "roman": "I",
		"flavor": "Shed by the last sunrise this land remembers.",
		"spot": Vector2(-11.9, -4.0), "use_platform": false,
	},
	{
		"name": "Ashen Reliquary", "roman": "II",
		"flavor": "Its glass still hums with a prayer half-spoken.",
		"spot": Vector2(17.3, 1.0), "use_platform": false,
	},
	{
		"name": "Vesper Bell", "roman": "III",
		"flavor": "Silent a hundred years, waiting for a hand to wake it.",
		"spot": Vector2(-11.2, 5.4), "use_platform": false,
	},
	{
		"name": "Shard of the Moon", "roman": "IV",
		"flavor": "A splinter of the blood moon, cold as the grave.",
		"spot": Vector2(6.7, -32.1), "use_platform": false,
	},
	{
		"name": "Heart of Chaythe", "roman": "V",
		"flavor": "The old cathedral's pulse, locked behind its doors.",
		"spot": Vector2(-11.4, -41.6), "use_platform": true,
	},
]

var world: WorldBuilder
var player: HunterPlayer
var hud: GameHUD
var menu: GameMenu
var audio: GameAudio
var ps2: PS2Post
var fx_root: Node3D
var enemies_root: Node3D
var ghouls: Array[BridgeGhoul] = []
var relics: Array[CrimsonRelic] = []
var collected_count := 0
var _unlock_delay := -1.0
var _combat_music_hold := 0.0
var _ending_started := false
var _ghoul_slain := false
var _play_time := 0.0
var _capture_mode := false

const GHOUL_SPAWN := Vector3(0.0, 0.07, -27.3)
## How near a living ghoul the hunter must be for the bottom-centre lock-on
## prompt to appear (the ghoul itself notices the hunter at 12.5 m).
const LOCK_HINT_RANGE := 14.0


func _ready() -> void:
	# Window closes go through _quit_clean so audio streams are released first.
	get_tree().auto_accept_quit = false
	_setup_input()

	# Parse the QA flags up front: capture mode and the automated tests skip
	# the title screen and start straight in the world.
	var user_args := OS.get_cmdline_user_args()
	var shots_dir := ""
	var menu_shots_dir := ""
	var only := PackedStringArray()
	for arg in user_args:
		if arg.begins_with("--shots="):
			shots_dir = arg.substr(8)
		elif arg.begins_with("--menushots="):
			menu_shots_dir = arg.substr(12)
		elif arg.begins_with("--only="):
			only = arg.substr(7).split(",")
	var is_qa := shots_dir != "" or menu_shots_dir != "" or user_args.has("--selftest") \
		or user_args.has("--walktest") or user_args.has("--combattest") or user_args.has("--menutest") \
		or user_args.has("--savetest")
	var show_title := not is_qa and not GameMenu.skip_title_once
	if not is_qa:
		GameMenu.skip_title_once = false

	world = WorldBuilder.new()
	world.name = "World"
	add_child(world)
	world.build()

	# PS2-style presentation pass over the 3D world, below the HUD layer.
	ps2 = PS2Post.new()
	ps2.name = "PS2Post"
	ps2.set_effect_enabled(GameSettings.psx_filter)
	add_child(ps2)

	hud = GameHUD.new()
	hud.name = "HUD"
	hud.defer_intro = show_title
	hud.visible = not show_title
	add_child(hud)

	fx_root = Node3D.new()
	fx_root.name = "CombatFX"
	add_child(fx_root)

	audio = GameAudio.new()
	audio.name = "Audio"
	add_child(audio)

	player = HunterPlayer.new()
	player.name = "Hunter"
	player.spawn_point = SPAWN_POINT
	player.safe_position = SPAWN_POINT
	player.yaw = 0.0
	player.pitch = HunterPlayer.CAM_PITCH
	player.fx_parent = fx_root
	player.respawned.connect(_on_player_respawned)
	player.health_changed.connect(_on_player_health_changed)
	player.hurt.connect(_on_player_hurt)
	player.attack_swung.connect(_on_player_attack_swung)
	player.dodged.connect(_on_player_dodged)
	player.footstep.connect(_on_player_footstep)
	add_child(player)

	_spawn_ghouls()
	if RELICS_ENABLED:
		_spawn_relics()
	hud.set_relic_tracker_visible(RELICS_ENABLED)
	hud.set_relic_count(0, RELIC_DATA.size())

	menu = GameMenu.new()
	menu.name = "Menu"
	menu.audio = audio
	menu.enabled = not is_qa
	add_child(menu)
	menu.start_requested.connect(_on_menu_start)
	menu.resume_requested.connect(_on_menu_resume)
	menu.exit_to_title_requested.connect(_on_menu_exit_to_title)
	menu.quit_requested.connect(_on_menu_quit)
	menu.save_requested.connect(_on_menu_save_requested)
	menu.load_requested.connect(_on_menu_load_requested)
	menu.psx_filter_changed.connect(_on_psx_filter_changed)
	menu.bindings_changed.connect(_on_bindings_changed)

	if menu_shots_dir != "":
		_capture_mode = true
		call_deferred("_run_menushots", menu_shots_dir)
	elif shots_dir != "":
		_capture_mode = true
		call_deferred("_run_capture", shots_dir, only)
	elif user_args.has("--selftest"):
		call_deferred("_run_selftest")
	elif user_args.has("--walktest"):
		call_deferred("_run_walktest")
	elif user_args.has("--combattest"):
		call_deferred("_run_combattest")
	elif user_args.has("--menutest"):
		call_deferred("_run_menutest")
	elif user_args.has("--savetest"):
		call_deferred("_run_savetest")

	if show_title:
		menu.show_title()
		audio.play_title_music()
	elif is_qa:
		audio.set_combat(false)
	else:
		# Restart after the ending: straight back into a fresh run.
		menu.gameplay_active = true
		audio.play_explore_music()


func _setup_input() -> void:
	# Registers the default actions/bindings in the InputMap and loads the
	# player's saved keybinds and PSX filter preference.
	GameSettings.setup()


func _on_psx_filter_changed(on: bool) -> void:
	if is_instance_valid(ps2):
		ps2.set_effect_enabled(on)


func _on_bindings_changed() -> void:
	# Keeps the lock-on prompt text in step with the current lock_on binding.
	_sync_combat_hud()


func _toggle_psx_filter() -> void:
	var on := not GameSettings.psx_filter
	GameSettings.set_psx_filter(on)
	_on_psx_filter_changed(on)
	if is_instance_valid(menu):
		menu.refresh_display_state()


func _spawn_ghouls() -> void:
	enemies_root = Node3D.new()
	enemies_root.name = "Enemies"
	add_child(enemies_root)
	_spawn_ghoul()


## Builds one BridgeGhoul, wires its signals and registers it with the hunter.
func _spawn_ghoul() -> BridgeGhoul:
	var ghoul := BridgeGhoul.new()
	ghoul.name = "BridgeGhoul"
	ghoul.player = player
	ghoul.fx_parent = fx_root
	ghoul.spawn_point = GHOUL_SPAWN
	ghoul.home_yaw = 0.0
	ghoul.damaged.connect(_on_ghoul_damaged.bind(ghoul))
	ghoul.died.connect(_on_ghoul_died)
	ghoul.attack_evaded.connect(_on_ghoul_evaded)
	ghoul.swung.connect(_on_ghoul_swung)
	ghoul.freed.connect(_on_ghoul_freed)
	enemies_root.add_child(ghoul)
	ghouls.append(ghoul)
	if is_instance_valid(player):
		player.targets = ghouls
	return ghoul


func _spawn_relics() -> void:
	for i in range(RELIC_DATA.size()):
		var data: Dictionary = RELIC_DATA[i]
		var spot: Vector2 = data["spot"]
		var y: float = (world.PLATFORM_Y + 0.02) if data["use_platform"] else (world.terrain_height(spot.x, spot.y) + 0.02)
		var relic := CrimsonRelic.new()
		relic.setup({
			"name": data["name"], "roman": data["roman"], "flavor": data["flavor"],
			"pos": Vector3(spot.x, y, spot.y),
		}, i)
		world.root_props.add_child(relic)
		relics.append(relic)


func _process(delta: float) -> void:
	if _capture_mode or not is_instance_valid(player) or not is_instance_valid(world):
		return
	if not _ending_started:
		_play_time += delta

	_sync_combat_hud()
	# The score swells into the combat theme while the ghoul is engaging and
	# sinks back into the exploration theme once the bridge is quiet again.
	# The combat score is held through the ghoul's death throes.
	_combat_music_hold = maxf(0.0, _combat_music_hold - delta)
	audio.set_combat((_engaged_ghoul_for_bar() != null or _combat_music_hold > 0.0) and not _ending_started)

	if RELICS_ENABLED and not _ending_started:
		_check_relics()

	if _unlock_delay >= 0.0:
		_unlock_delay -= delta
		if _unlock_delay < 0.0:
			world.unlock_gate()
			hud.show_gate_opened_note()

	if world.gate_unlocked and not _ending_started:
		if player.global_position.distance_to(ENDING_POINT) < 3.3:
			_start_ending()


func _check_relics() -> void:
	var ppos := player.global_position
	for relic in relics:
		if not is_instance_valid(relic) or relic.collected_flag:
			continue
		var center := relic.global_position
		var flat := Vector2(ppos.x - center.x, ppos.z - center.z).length()
		if flat < RELIC_PICKUP_RADIUS and absf(ppos.y - center.y) < 2.4:
			_claim_relic(relic)


func _claim_relic(relic: CrimsonRelic) -> void:
	relic.collect()
	collected_count += 1
	hud.set_relic_count(collected_count, relics.size())
	hud.show_toast(relic.relic_roman, relic.relic_title, relic.relic_flavor)
	# When the relic hunt is switched back on, the gate is no longer tied to it:
	# only the bridge ghoul's defeat parts the doors of Chaythe.


func _on_player_health_changed(hp_now: float, max_hp: float) -> void:
	if is_instance_valid(hud):
		hud.set_hunter_vitality(hp_now, max_hp)


func _on_player_hurt(_amount: float) -> void:
	if is_instance_valid(hud):
		hud.flash_hurt()
	if is_instance_valid(audio):
		audio.play_hurt(player.global_position)


func _on_player_attack_swung(step: int, world_pos: Vector3) -> void:
	if is_instance_valid(audio):
		audio.play_attack(step, world_pos)


func _on_player_dodged(_world_pos: Vector3) -> void:
	if is_instance_valid(audio):
		audio.play_dodge()


func _on_player_footstep(world_pos: Vector3, sprinting: bool) -> void:
	if is_instance_valid(audio):
		audio.play_footstep(world_pos, sprinting)


# ---------------------------------------------------------------------------
# Title screen and pause menu (GameMenu)
# ---------------------------------------------------------------------------

func _on_menu_start() -> void:
	# Leaving the title screen: show the HUD, play the opening title card, bring
	# in the exploration score and capture the mouse for play.
	if is_instance_valid(hud):
		hud.visible = true
		hud.play_intro()
	if is_instance_valid(audio):
		audio.play_explore_music()
	if is_instance_valid(player):
		player.set_mouse_captured(true)
	if is_instance_valid(menu):
		menu.gameplay_active = true


func _on_menu_resume(capture_mouse: bool) -> void:
	if is_instance_valid(player):
		player.set_mouse_captured(capture_mouse)
	_sync_combat_hud()


func _on_menu_exit_to_title() -> void:
	# Exit to Menu reloads the scene and lands on the title screen.
	GameMenu.skip_title_once = false
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_menu_quit() -> void:
	_quit_clean(0)


# ---------------------------------------------------------------------------
# Save / Load journey (Save Slots panel off the title & pause menus; files
# handled by SaveSystem). A slot id of 0 means "create a fresh slot".
# ---------------------------------------------------------------------------

func _format_play_time(seconds: float) -> String:
	var total := maxi(0, int(seconds))
	var mins := int(total / 60.0)
	return "%02d:%02d" % [mins, total % 60]


## One-line description of the run stored beside each save slot.
func _save_summary() -> String:
	var state_text := "The bridge ghoul bars the way"
	if world.gate_unlocked:
		state_text = "The doors of Chaythe stand open"
	elif _ghoul_slain:
		state_text = "The ghoul is felled, the doors stir"
	return "%s · %s" % [state_text, _format_play_time(_play_time)]


## Captures the whole run: hunter pose/health, living ghouls, the gate state,
## relic progress and play time.
func _build_save_snapshot() -> Dictionary:
	var saved_ghouls: Array = []
	for g in ghouls:
		if is_instance_valid(g) and g.is_alive():
			saved_ghouls.append({
				"hp": g.hp,
				"pos": g.global_position,
				"yaw": g.model.rotation.y,
			})
	var saved_relics: Array = []
	for r in relics:
		saved_relics.append(is_instance_valid(r) and r.collected_flag)
	return {
		"player_pos": player.global_position,
		"player_safe": player.safe_position,
		"player_yaw": player.yaw,
		"player_pitch": player.pitch,
		"player_hp": player.hp,
		"ghouls": saved_ghouls,
		"ghoul_slain": _ghoul_slain,
		"gate_unlocked": world.gate_unlocked,
		"unlock_delay": _unlock_delay,
		"relics": saved_relics,
		"collected_count": collected_count,
		"play_time": _play_time,
	}


func _on_menu_save_requested(slot_id: int) -> void:
	if is_instance_valid(menu) and not menu.gameplay_active:
		return
	if _ending_started:
		if is_instance_valid(menu):
			menu.set_slot_status("The journey cannot be saved during the ending", true)
		return
	var summary := _save_summary()
	var snapshot := _build_save_snapshot()
	var saved_id := slot_id
	if slot_id <= 0:
		saved_id = SaveSystem.create_slot(snapshot, summary)
		if saved_id <= 0:
			if is_instance_valid(menu):
				menu.set_slot_status("All %d save slots are full" % SaveSystem.MAX_SLOTS, true)
				menu.refresh_save_state()
			return
		if is_instance_valid(menu):
			menu.notify_saved(saved_id, summary)
		return
	if SaveSystem.save_slot(slot_id, snapshot, summary):
		if is_instance_valid(menu):
			menu.notify_saved(slot_id, summary)
	elif is_instance_valid(menu):
		menu.set_slot_status("Could not write the save file", true)
		menu.refresh_save_state()


func _on_menu_load_requested(slot_id: int) -> void:
	var snapshot := SaveSystem.load_slot(slot_id)
	if snapshot.is_empty():
		if is_instance_valid(menu):
			menu.set_slot_status("No valid saved journey was found", true)
			menu.refresh_save_state()
		return
	_apply_save_snapshot(snapshot)


## Replaces the current world state with `snapshot`: closes the menu / title
## screen, restores the gate, ghouls, relics and hunter, and resumes play.
func _apply_save_snapshot(snapshot: Dictionary) -> void:
	# Leave the title screen / pause menu and hand control back to the hunter.
	get_tree().paused = false
	if is_instance_valid(menu):
		menu.begin_game()
	if is_instance_valid(hud):
		hud.skip_intro()
		hud.visible = true
		if hud.ending_root != null:
			hud.ending_root.visible = false
		hud.hide_toast()
		hud.set_lock_target(null)
		hud.set_enemy_bar("", 0.0, false)
		if hud.felled_label != null:
			hud.felled_label.modulate.a = 0.0

	_ending_started = false
	_combat_music_hold = 0.0
	_play_time = maxf(0.0, float(snapshot.get("play_time", 0.0)))

	# --- Chaythe's doors ------------------------------------------------------
	var gate_open := bool(snapshot.get("gate_unlocked", false))
	_ghoul_slain = bool(snapshot.get("ghoul_slain", false))
	_unlock_delay = float(snapshot.get("unlock_delay", -1.0))
	if gate_open:
		_unlock_delay = -1.0
		world.unlock_gate(true)
	elif world.gate_unlocked:
		world.lock_gate(true)
	if not _ghoul_slain:
		_unlock_delay = -1.0
	elif not gate_open and _unlock_delay < 0.0:
		_unlock_delay = 0.0

	# --- Ghouls: rebuild every living one at its saved health and post --------
	_restore_ghouls(snapshot.get("ghouls", []))

	# --- Parked relic hunt ----------------------------------------------------
	collected_count = 0
	var relic_flags: Array = snapshot.get("relics", [])
	for i in range(relics.size()):
		var relic: CrimsonRelic = relics[i]
		if not is_instance_valid(relic):
			continue
		var was_collected := i < relic_flags.size() and bool(relic_flags[i])
		if was_collected and not relic.collected_flag:
			relic.collect()
		if relic.collected_flag:
			collected_count += 1
	if is_instance_valid(hud):
		hud.set_relic_count(collected_count, RELIC_DATA.size())

	# --- Hunter ---------------------------------------------------------------
	if is_instance_valid(player):
		var pos: Vector3 = snapshot.get("player_pos", SPAWN_POINT)
		var look_yaw := float(snapshot.get("player_yaw", 0.0))
		var look_pitch := float(snapshot.get("player_pitch", HunterPlayer.CAM_PITCH))
		player.set_control_enabled(true)
		player.teleport(pos, look_yaw, look_pitch)
		var safe: Vector3 = snapshot.get("player_safe", pos)
		player.safe_position = safe
		player.hp = clampf(float(snapshot.get("player_hp", HunterPlayer.MAX_HP)), 1.0, HunterPlayer.MAX_HP)
		player.health_changed.emit(player.hp, HunterPlayer.MAX_HP)
		player.input_locked = false
		player.set_mouse_captured(true)

	if is_instance_valid(audio):
		audio.play_explore_music()
	_sync_combat_hud()


## Removes the current ghouls and respawns each living entry from `saved`.
func _restore_ghouls(saved: Array) -> void:
	for g in ghouls.duplicate():
		if is_instance_valid(g):
			if is_instance_valid(player):
				player.targets.erase(g)
			g.queue_free()
	ghouls.clear()
	if is_instance_valid(player):
		player.targets = ghouls
		player.lock_target = null
	for entry in saved:
		if not (entry is Dictionary):
			continue
		var g := _spawn_ghoul()
		g.reset_enemy()
		g.global_position = entry.get("pos", GHOUL_SPAWN)
		g.velocity = Vector3.ZERO
		g.model.rotation.y = float(entry.get("yaw", 0.0))
		g.hp = clampf(float(entry.get("hp", BridgeGhoul.MAX_HP)), 1.0, BridgeGhoul.MAX_HP)
		g.state = BridgeGhoul.State.IDLE
		g.state_time = 0.0
		g.attack_cooldown = 1.0
		g.bar_timer = 0.0
		g.passive = false


func _on_ghoul_swung(world_pos: Vector3, variant: int) -> void:
	if is_instance_valid(audio):
		audio.play_enemy_swing(world_pos, variant)


func _on_player_respawned() -> void:
	for g in ghouls:
		if is_instance_valid(g):
			g.reset_enemy()
	if is_instance_valid(hud):
		hud.flash_respawn()
		hud.set_lock_target(null)
	_sync_combat_hud()


func _on_ghoul_damaged(amount: float, world_pos: Vector3, step: int, _ghoul: BridgeGhoul) -> void:
	if is_instance_valid(hud):
		hud.spawn_damage_number(world_pos, amount, step)
	if is_instance_valid(audio):
		audio.play_enemy_hit(world_pos)


func _on_ghoul_died(_ghoul: BridgeGhoul) -> void:
	_ghoul_slain = true
	if is_instance_valid(hud):
		hud.show_felled_note("BRIDGE GHOUL SLAIN")
	if is_instance_valid(audio):
		audio.play_ghoul_death(_ghoul.global_position)
	# Let the combat score carry the death animation before easing back.
	_combat_music_hold = 3.6
	# Felling the ghoul is what parts the doors of Chaythe.
	if _unlock_delay < 0.0 and not world.gate_unlocked:
		_unlock_delay = GATE_UNLOCK_DELAY


func _on_ghoul_evaded(world_pos: Vector3) -> void:
	if is_instance_valid(hud):
		hud.spawn_evade(world_pos)


func _on_ghoul_freed(ghoul: BridgeGhoul) -> void:
	ghouls.erase(ghoul)
	if is_instance_valid(player):
		player.targets.erase(ghoul)
		if player.lock_target == ghoul:
			player.lock_target = null
	if is_instance_valid(hud):
		hud.set_lock_target(null)


## Enemy that should own the top-centre vitality bar: the lock target if there
## is one, otherwise whichever living ghoul is currently engaging the hunter.
func _engaged_ghoul_for_bar() -> BridgeGhoul:
	if player._lock_active():
		return player.lock_target
	var best: BridgeGhoul = null
	var best_d := 17.0
	for g in ghouls:
		if not is_instance_valid(g) or not g.is_alive():
			continue
		var d := player.global_position.distance_to(g.global_position)
		var engaged := g.bar_timer > 0.0 or g.state == BridgeGhoul.State.ATTACK or g.state == BridgeGhoul.State.STAGGER \
			or (g.state == BridgeGhoul.State.CHASE and d < 13.5)
		if engaged and d < best_d:
			best_d = d
			best = g
	return best


func _sync_combat_hud() -> void:
	if not is_instance_valid(hud) or not is_instance_valid(player):
		return
	hud.set_hunter_vitality(player.hp, HunterPlayer.MAX_HP)
	var locked: BridgeGhoul = player.lock_target if player._lock_active() else null
	hud.set_lock_target(locked)
	var bar_ghoul := _engaged_ghoul_for_bar()
	if bar_ghoul != null:
		hud.set_enemy_bar("BRIDGE GHOUL", bar_ghoul.get_bar_ratio(), true)
	else:
		hud.set_enemy_bar("BRIDGE GHOUL", 0.0, false)
	_sync_lock_hint()


## Bottom-centre lock-on prompt: shown while a living ghoul is within
## LOCK_HINT_RANGE, the hunter is in control and no lock-on is active. The
## prompt names whatever input is currently bound to `lock_on`.
func _sync_lock_hint() -> void:
	if not is_instance_valid(hud) or not is_instance_valid(player):
		return
	var show_hint := false
	if not _ending_started and not player.input_locked and not player._lock_active():
		for g in ghouls:
			if not is_instance_valid(g) or not g.is_alive():
				continue
			if player.global_position.distance_to(g.global_position) <= LOCK_HINT_RANGE:
				show_hint = true
				break
	hud.set_lock_hint(show_hint, "%s to lock onto target" % GameSettings.binding_hint_text("lock_on"))


func _start_ending() -> void:
	if _ending_started:
		return
	_ending_started = true
	if is_instance_valid(menu):
		menu.close()
	player.set_control_enabled(false)
	player.velocity = Vector3.ZERO
	player.set_mouse_captured(false)
	if is_instance_valid(hud):
		hud.set_lock_target(null)
		hud.set_enemy_bar("", 0.0, false)
		hud.set_lock_hint(false)
		hud.show_ending()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_filter"):
		_toggle_psx_filter()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("restart") and _ending_started and not _capture_mode:
		get_viewport().set_input_as_handled()
		restart()


func restart() -> void:
	# "Begin again" after the ending goes straight into a fresh run.
	GameMenu.skip_title_once = true
	get_tree().paused = false
	get_tree().reload_current_scene()


# ---------------------------------------------------------------------------
# Automated screenshot director (visual QA). Not used during normal play.
# ---------------------------------------------------------------------------

## Stops audio, lets the audio server release the playbacks over a couple of
## frames, then quits with `code`. Keeps shutdown free of leaked audio streams.
func _quit_clean(code: int = 0) -> void:
	if is_instance_valid(audio):
		audio.shutdown()
	await _wait_frames(3)
	get_tree().quit(code)


func _notification(what: int) -> void:
	# Route the window close button through the same clean audio shutdown.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_clean(0)


func _wait_frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _save_shot(dir: String, shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := dir.path_join(shot_name + ".png")
	var err := img.save_png(path)
	print("[shot] ", path, " -> ", error_string(err))


func _place(pos: Vector3, yaw_v: float, pitch_v: float, spring: float) -> void:
	player.teleport(pos, yaw_v, pitch_v)
	player._target_spring = spring
	player.spring_dist = spring
	player._update_camera_transform(0.0)


func _run_capture(dir: String, only: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	player.set_mouse_captured(false)
	player.input_locked = true
	var want := func(n: String) -> bool:
		return only.is_empty() or only.has(n)

	# 0. Intro card over the establishing shot (captured before the fade).
	if want.call("intro"):
		await get_tree().create_timer(0.55).timeout
		await _save_shot(dir, "00_intro")
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(10)

	var shot_plan := [
		["spawn", SPAWN_POINT, 0.0, -0.10, 5.2],
		["graveyard_carriage", Vector3(-5.2, 0.1, 11.8), 1.05, -0.12, 5.6],
		["mausoleum", Vector3(-8.6, 0.1, -1.6), 1.05, -0.06, 5.4],
		["ruined_arch", Vector3(12.6, 0.1, 6.6), 0.82, -0.08, 5.4],
		["bridge", Vector3(0.0, 0.12, -22.6), 0.0, -0.06, 5.4],
		["cathedral_wide", Vector3(0.0, 0.12, -25.4), 0.0, -0.02, 5.6],
		["cathedral_front", Vector3(0.0, 1.5, -39.4), 0.0, 0.16, 5.2],
		["hero_closeup", Vector3(-2.4, 0.12, 2.5), 0.72, -0.04, 2.7],
		["hero_front", Vector3(0.0, 0.12, 13.4), 3.30, -0.03, 2.9],
		["graveyard_wide", Vector3(0.5, 0.12, 14.0), -0.62, -0.14, 6.4],
	]
	for s in shot_plan:
		if not want.call(s[0]):
			continue
		_place(s[1], s[2], s[3], s[4])
		await _wait_frames(32)
		await _save_shot(dir, "%02d_%s" % [shot_plan.find(s) + 1, s[0]])

	# Gate open + sanctuary.
	if want.call("gate_open") or want.call("sanctuary") or want.call("ending"):
		world.unlock_gate()
		if want.call("gate_open"):
			_place(Vector3(0.0, 1.5, -40.6), 0.0, 0.13, 5.4)
			await get_tree().create_timer(4.0).timeout
			await _save_shot(dir, "20_gate_open")
		if want.call("sanctuary"):
			_place(Vector3(0.0, 1.5, -51.6), 0.0, 0.02, 4.3)
			await get_tree().create_timer(1.2).timeout
			await _save_shot(dir, "21_sanctuary")
		if want.call("ending"):
			_place(Vector3(0.0, 1.5, -52.4), 0.0, 0.0, 4.6)
			await _wait_frames(20)
			_start_ending()
			await get_tree().create_timer(2.4).timeout
			await _save_shot(dir, "22_ending")
			_ending_started = false
			hud.ending_root.visible = false

	# Gate-opening banner over the cathedral approach. (The relic-claim toast
	# still exists for the parked relic hunt; see RELICS_ENABLED in main.gd.)
	if want.call("gate_note"):
		_place(Vector3(0.0, 0.12, -37.2), 0.0, 0.02, 5.4)
		hud.show_gate_opened_note()
		await get_tree().create_timer(0.9).timeout
		await _save_shot(dir, "30_gate_note")

	# Lock-on prompt over the approach to the bridge ghoul (not yet locked on).
	if only.has("lock_hint"):
		var hint_ghoul: BridgeGhoul = ghouls[0] if not ghouls.is_empty() else null
		if hint_ghoul != null and is_instance_valid(hint_ghoul):
			hud.hide_toast()
			hint_ghoul.player = player
			hint_ghoul.passive = true
			hint_ghoul.reset_enemy()
			player.input_locked = false
			player.lock_target = null
			player.teleport(Vector3(-0.95, 0.14, -24.4), 0.0, -0.06)
			player.safe_position = player.global_position
			player._target_spring = 5.0
			player.spring_dist = 5.0
			player._update_camera_transform(0.0)
			await _wait_frames(4)
			_sync_combat_hud()
			await get_tree().create_timer(0.5).timeout
			_sync_combat_hud()
			await _save_shot(dir, "14_lock_hint")

	# ---- Combat showcase. The ghoul's AI is held passive and the hunter is
	# driven through the same public hooks the combat test uses.
	if want.call("combat_ghoul") or want.call("combat_finisher") or want.call("combat_slain"):
		var ghoul: BridgeGhoul = ghouls[0] if not ghouls.is_empty() else null
		if ghoul != null and is_instance_valid(ghoul):
			hud.hide_toast()
			ghoul.player = player
			ghoul.passive = true
			ghoul.reset_enemy()
			ghoul.global_position = GHOUL_SPAWN
			ghoul.model.rotation.y = 0.0
			player.input_locked = false
			player.teleport(Vector3(0.0, 0.14, -24.55), 0.0, -0.06)
			player.safe_position = player.global_position
			player._target_spring = 5.0
			player.spring_dist = 5.0
			player._update_camera_transform(0.0)
			await _wait_frames(10)
			player.request_lock_toggle()
			if player.lock_target != ghoul:
				player.lock_target = ghoul
			for i in range(46):
				await get_tree().physics_frame
			await get_tree().process_frame
			_sync_combat_hud()
			await _save_shot(dir, "11_combat_ghoul")

			if want.call("combat_finisher"):
				# Back off so the finisher's lunge lands at a comfortable range
				# and the camera stays clear of the bridge lanterns.
				player.teleport(Vector3(0.0, 0.14, -23.1), 0.0, -0.06)
				player.safe_position = player.global_position
				player._target_spring = 5.0
				player.spring_dist = 5.0
				player._update_camera_transform(0.0)
				await _wait_frames(8)
				player.request_lock_toggle()
				if player.lock_target != ghoul:
					player.lock_target = ghoul
				for i in range(40):
					await get_tree().physics_frame
				player.force_attack(5)
				var waited := 0.0
				while waited < 1.2 and player.model.attack_time < 0.405:
					await get_tree().physics_frame
					waited += get_physics_process_delta_time()
				_sync_combat_hud()
				await _save_shot(dir, "12_combat_finisher")

			if want.call("combat_slain"):
				if is_instance_valid(ghoul) and ghoul.is_alive():
					ghoul.take_damage(maxf(ghoul.hp, 1.0), Vector3(0.0, 0.0, -1.0), 5)
				# Frame the fallen ghoul beside the hunter, lock-on released.
				player.teleport(Vector3(0.5, 0.14, -25.6), -0.226, -0.20)
				player.safe_position = player.global_position
				player._target_spring = 4.6
				player.spring_dist = 4.6
				player._update_camera_transform(0.0)
				await get_tree().create_timer(1.55).timeout
				_sync_combat_hud()
				# Let the reticle clear, the enemy bar fade and the felled note settle.
				await get_tree().create_timer(0.5).timeout
				await _wait_frames(3)
				await _save_shot(dir, "13_combat_slain")

	# ---- Optional animation contact sheet (only with `--only=anim`). --------
	if only.has("anim"):
		var g2: BridgeGhoul = ghouls[0] if not ghouls.is_empty() else null
		if g2 != null and is_instance_valid(g2) and g2.is_alive():
			g2.player = player
			g2.passive = true
			player.input_locked = false
			for step in range(1, 6):
				g2.reset_enemy()
				g2.global_position = GHOUL_SPAWN
				g2.model.rotation.y = 0.0
				player.teleport(Vector3(0.0, 0.14, GHOUL_SPAWN.z + 2.45), 0.0, -0.06)
				player.safe_position = player.global_position
				player._target_spring = 4.9
				player.spring_dist = 4.9
				player._update_camera_transform(0.0)
				await _wait_frames(6)
				player.request_lock_toggle()
				if player.lock_target != g2:
					player.lock_target = g2
				for i in range(40):
					await get_tree().physics_frame
				player.force_attack(step)
				var hit_t: float = float(HunterPlayer.ATTACKS[step - 1]["hit"])
				var waited := 0.0
				while waited < 1.2 and player.model.attack_time < hit_t + 0.03:
					await get_tree().physics_frame
					waited += get_physics_process_delta_time()
				_sync_combat_hud()
				await _save_shot(dir, "40_anim_light_%d" % step)
				player.stop_combat()
				await _wait_frames(4)
			# Ghoul attacks: Rake (variant 0) then Slam (variant 1).
			for variant in range(2):
				g2.reset_enemy()
				g2.global_position = GHOUL_SPAWN
				g2.model.rotation.y = 0.0
				g2.passive = true
				g2.attack_cooldown = 0.0
				g2._next_variant = variant
				player.restore_full_health()
				player.teleport(Vector3(0.0, 0.14, GHOUL_SPAWN.z + 2.3), 0.0, -0.06)
				player.safe_position = player.global_position
				player._target_spring = 4.9
				player.spring_dist = 4.9
				player._update_camera_transform(0.0)
				await _wait_frames(6)
				player.request_lock_toggle()
				if player.lock_target != g2:
					player.lock_target = g2
				g2.passive = false
				var cfg: Dictionary = BridgeGhoul.ATTACKS[variant]
				var wup: float = cfg["windup"]
				var tag := "rake" if variant == 0 else "slam"
				var w_wait := 0.0
				while w_wait < 4.0 and not (g2.state == BridgeGhoul.State.ATTACK and g2.attack_variant == variant and g2.state_time >= wup - 0.07):
					await get_tree().physics_frame
					w_wait += get_physics_process_delta_time()
				await _save_shot(dir, "41_anim_ghoul_%s_windup" % tag)
				var s_wait := 0.0
				while s_wait < 2.0 and not (g2.state == BridgeGhoul.State.ATTACK and g2.state_time >= wup + 0.075):
					await get_tree().physics_frame
					s_wait += get_physics_process_delta_time()
					if g2.state != BridgeGhoul.State.ATTACK:
						break
				_sync_combat_hud()
				await _save_shot(dir, "42_anim_ghoul_%s_strike" % tag)
				player.lock_target = null
				player.stop_combat()
				await _wait_frames(4)

			# Roll -> sprint strip: holding Shift through a roll cancels the
			# stand-up tail and snaps straight into a full sprint stride.
			g2.reset_enemy()
			g2.global_position = Vector3(1.65, 0.07, -32.4)
			g2.passive = true
			player.lock_target = null
			player.stop_combat()
			player.restore_full_health()
			player.teleport(Vector3(0.0, 0.14, -22.7), 0.0, -0.10)
			player.safe_position = player.global_position
			player._target_spring = 5.2
			player.spring_dist = 5.2
			player._update_camera_transform(0.0)
			await _wait_frames(6)
			Input.action_press("move_forward")
			Input.action_press("sprint")
			player.request_dodge(Vector3(0.0, 0.0, -1.0))
			var r_wait := 0.0
			while r_wait < 1.0 and player.model.dodge_time < 0.30:
				await get_tree().physics_frame
				r_wait += get_physics_process_delta_time()
			_sync_combat_hud()
			await _save_shot(dir, "43_anim_roll_sprint_a")
			var r_wait2 := 0.0
			while r_wait2 < 1.0 and player.model.dodge_time >= 0.0:
				await get_tree().physics_frame
				r_wait2 += get_physics_process_delta_time()
			_sync_combat_hud()
			await _save_shot(dir, "43_anim_roll_sprint_b")
			await _wait_frames(10)
			_sync_combat_hud()
			await _save_shot(dir, "43_anim_roll_sprint_c")
			Input.action_release("move_forward")
			Input.action_release("sprint")
			player.velocity = Vector3.ZERO
			player.stop_combat()

	await _wait_frames(3)
	print("[capture] done")
	await _quit_clean(0)


# ---------------------------------------------------------------------------
# Automated gameplay self-test (`-- --selftest`). Checks the relic hunt stays
# parked, that only felling the bridge ghoul parts the gate (after a delay),
# ravine respawn and the ending trigger; exits non-zero on failure.
# ---------------------------------------------------------------------------

func _run_selftest() -> void:
	var failures: Array[String] = []
	player.set_mouse_captured(false)
	player.input_locked = true
	await _wait_frames(8)

	# The relic hunt is parked: no pickups spawn and the gate starts sealed.
	if not relics.is_empty():
		failures.append("relics spawned even though the relic hunt is disabled (%d)" % relics.size())
	if world.gate_unlocked:
		failures.append("gate started unlocked")
	if ghouls.is_empty() or not is_instance_valid(ghouls[0]):
		failures.append("no bridge ghoul was spawned")
	else:
		var ghoul: BridgeGhoul = ghouls[0]
		ghoul.player = player
		ghoul.passive = true
		# Wounding the ghoul must not move the gate.
		ghoul.take_damage(ghoul.hp * 0.5, Vector3(0.0, 0.0, -1.0), 1)
		await get_tree().create_timer(0.7).timeout
		if world.gate_unlocked or _unlock_delay >= 0.0:
			failures.append("gate began unlocking while the ghoul was still alive")
		# The killing blow starts the unlock delay...
		ghoul.take_damage(ghoul.hp, Vector3(0.0, 0.0, -1.0), 5)
		await get_tree().create_timer(0.6).timeout
		if world.gate_unlocked:
			failures.append("gate unlocked before the delay elapsed")
		# ...and once it elapses the doors of Chaythe part.
		await get_tree().create_timer(2.2).timeout
		if not world.gate_unlocked:
			failures.append("gate did not unlock after the bridge ghoul was defeated")
	if _ending_started:
		failures.append("ending started before reaching the sanctuary")

	# Falling into the cursed ravine must return the hunter to safe ground.
	var respawns := [0]
	var count_respawn := func() -> void: respawns[0] += 1
	player.respawned.connect(count_respawn)
	player.teleport(Vector3(6.0, 0.8, -28.1), 0.0, -0.1)
	player.safe_position = SPAWN_POINT
	await get_tree().create_timer(1.8).timeout
	player.respawned.disconnect(count_respawn)
	if respawns[0] != 1:
		failures.append("ravine fall did not respawn the hunter (respawns=%d)" % respawns[0])
	if _ending_started:
		failures.append("ending started while respawning from the ravine")

	player.teleport(ENDING_POINT + Vector3(0.0, -0.85, 1.1), 0.0, 0.0)
	await _wait_frames(4)
	if not _ending_started:
		failures.append("ending did not trigger inside the sanctuary")
	if not player.input_locked:
		failures.append("player input was not locked at the ending")
	if not hud.ending_root.visible:
		failures.append("ending overlay is not visible")

	if failures.is_empty():
		print("[selftest] PASS - relics parked, ghoul felled, gate unlocked after delay, ravine respawn ok, ending triggered (ending=%s)" % str(_ending_started))
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[selftest] FAIL - ", f)
		await _quit_clean(1)


# ---------------------------------------------------------------------------
# Automated traversal test (`-- --walktest`). Opens the gate, then holds
# forward + sprint from the spawn point and checks that the hunter can walk
# the whole approach: graveyard -> bridge -> stairs -> sanctuary ending.
# ---------------------------------------------------------------------------

func _run_walktest() -> void:
	player.set_mouse_captured(false)
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	# The traversal test measures geometry, not combat: clear the bridge ghoul.
	for g in ghouls:
		if is_instance_valid(g):
			g.queue_free()
	ghouls.clear()
	await _wait_frames(4)
	# Footfalls are emitted by the hunter's stride and routed through the audio
	# director; count how many footstep samples play while traversing.
	var sfx_before: int = audio.play_log.size()
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var t := 0.0
	var unlock_at := 13.0
	var gate_was_open := false
	var last_z := player.global_position.z
	var stuck_time := 0.0
	var max_stuck := 0.0
	var min_y := 99.0
	var blocked_z := 0.0
	var max_z_blocked := 0.0
	var respawns := [0]
	player.respawned.connect(func() -> void: respawns[0] += 1)
	var samples: Array[String] = []
	while t < 28.0 and not _ending_started:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		var p := player.global_position
		min_y = minf(min_y, p.y)
		if absf(p.z - last_z) < 0.01:
			stuck_time += dt
			max_stuck = maxf(max_stuck, stuck_time)
		else:
			stuck_time = 0.0
		last_z = p.z
		if not gate_was_open:
			blocked_z = p.z
			max_z_blocked = maxf(max_z_blocked, stuck_time)
		if not gate_was_open and t >= unlock_at:
			gate_was_open = true
			world.unlock_gate()
			samples.append("gate@t=%.1f z=%.1f" % [t, p.z])
		if int(t * 2.0) != int((t - dt) * 2.0):
			samples.append("t=%.1f z=%.1f y=%.2f" % [t, p.z, p.y])
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var steps_heard := 0
	for i in range(sfx_before, audio.play_log.size()):
		if audio.play_log[i] == "res://assets/sfx/footstep.ogg":
			steps_heard += 1
	print("[walktest] samples: ", ", ".join(samples))
	print("[walktest] footstep samples heard: ", steps_heard)
	var ok: bool = _ending_started and int(respawns[0]) == 0 and min_y > -3.0 and blocked_z > -47.4 and blocked_z < -46.2 and steps_heard >= 10
	if ok:
		print("[walktest] PASS - closed gate held the hunter at z=%.2f (stall %.2fs); after unlock, sanctuary reached at t=%.1fs (ending=%s, min_y=%.2f, max_stall=%.2fs, %d footstep sfx)" % [blocked_z, max_z_blocked, t, _ending_started, min_y, max_stuck, steps_heard])
		await _quit_clean(0)
	else:
		printerr("[walktest] FAIL - ending=%s respawns=%d min_y=%.2f blocked_z=%.2f final=%s max_stall=%.2fs footsteps=%d" % [_ending_started, respawns[0], min_y, blocked_z, player.global_position, max_stuck, steps_heard])
		await _quit_clean(1)


# ---------------------------------------------------------------------------
# Automated combat test (`-- --combattest`). Drives the real lock-on, ghoul
# AI, dodge i-frames and five-hit chain and exits non-zero on failure.
# ---------------------------------------------------------------------------

func _run_combattest() -> void:
	var failures: Array[String] = []
	player.set_mouse_captured(false)
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(4)

	if ghouls.is_empty() or not is_instance_valid(ghouls[0]):
		printerr("[combattest] FAIL - no bridge ghoul was spawned")
		await _quit_clean(1)
		return
	var ghoul: BridgeGhoul = ghouls[0]
	var bridge_y := world.BRIDGE_TOP + 0.10
	var yaw_err := 0.0
	var hp_lost := 0.0
	var damages: Array = []

	# ---- 0. HUD layout: no logo/title block or hint panel, vitality top-left,
	# and the lock-on prompt exists at the bottom centre. ----------------------
	if hud.get_node_or_null("TitleBlock") != null or hud.get_node_or_null("Controls") != null:
		failures.append("HUD still contains the old title block or controls hint panel")
	if hud.vitality_root == null or hud.vitality_root.anchor_top != 0.0 or hud.vitality_root.offset_top > 80.0:
		failures.append("hunter vitality bar is not in the top-left corner")
	if hud.lock_hint_panel == null or hud.lock_hint_label == null or hud.lock_hint_panel.anchor_top != 1.0 or hud.lock_hint_panel.anchor_left != 0.5:
		failures.append("lock-on prompt panel is missing from the bottom centre")

	# ---- 1. Lock-on acquires the ghoul and swings the camera onto it --------
	ghoul.player = player
	ghoul.passive = true  # keep the ghoul still while we frame it
	player.restore_full_health()
	player.input_locked = false
	ghoul.reset_enemy()
	player.teleport(Vector3(0.0, bridge_y, -23.3), 0.0, -0.10)
	player.safe_position = Vector3(0.0, bridge_y, -23.3)
	await _wait_frames(6)
	await get_tree().process_frame
	await get_tree().process_frame
	if not hud._lock_hint_show or hud.lock_hint_label.text != "middle mouse button to lock onto target":
		failures.append("lock-on prompt did not pop up near the ghoul (show=%s text='%s')" % [str(hud._lock_hint_show), hud.lock_hint_label.text])
	player.yaw = 0.9  # deliberately off-target
	player.pitch = 0.0
	player.request_lock_toggle()
	if player.lock_target != ghoul:
		failures.append("MMB lock-on did not acquire the bridge ghoul")
	for i in range(80):
		await get_tree().physics_frame
	if hud._lock_hint_show:
		failures.append("lock-on prompt stayed visible after locking on")
	# The camera should now be aimed straight at the ghoul from its (offset)
	# spring-arm position, with the hunter shifted left of the reticle.
	var cam_pos: Vector3 = player.camera.global_position
	var cam_fwd: Vector3 = -player.camera.global_transform.basis.z
	var flat_fwd := Vector3(cam_fwd.x, 0.0, cam_fwd.z).normalized()
	var flat_to := Vector3(ghoul.global_position.x - cam_pos.x, 0.0, ghoul.global_position.z - cam_pos.z).normalized()
	yaw_err = flat_fwd.angle_to(flat_to)
	if yaw_err > 0.12:
		failures.append("lock-on camera did not converge on the ghoul (aim err %.3f rad)" % yaw_err)
	if player._shoulder_x < HunterPlayer.LOCK_SHOULDER * 0.8:
		failures.append("lock-on shoulder offset did not engage (%.2f)" % player._shoulder_x)
	await get_tree().process_frame
	await get_tree().process_frame
	if hud.combat_overlay == null or hud.combat_overlay._lock_target != ghoul:
		failures.append("HUD lock reticle was not attached to the locked ghoul")
	if not is_instance_valid(hud.enemy_root) or not hud._enemy_bar_show:
		failures.append("enemy vitality bar did not appear while locked on")

	# ---- 2. Ghoul walks up and attacks, lowering the hunter's vitality ------
	if player._lock_active():
		player.request_lock_toggle()
	if player.lock_target != null:
		player.lock_target = null
	player.stop_combat()
	player.restore_full_health()
	ghoul.reset_enemy()
	player.teleport(Vector3(0.0, bridge_y, -24.6), 0.0, -0.10)
	player.safe_position = Vector3(0.0, bridge_y, -24.6)
	ghoul.player = player
	ghoul.passive = false
	var evaded_count: Array = [0]
	var on_evaded := func(_p: Vector3) -> void: evaded_count[0] += 1
	ghoul.attack_evaded.connect(on_evaded)
	var hp_before := player.hp
	var wait_t := 0.0
	var saw_windup := false
	while wait_t < 6.0 and player.hp >= hp_before:
		await get_tree().physics_frame
		wait_t += get_physics_process_delta_time()
		if ghoul.state == BridgeGhoul.State.ATTACK:
			saw_windup = true
	ghoul.attack_evaded.disconnect(on_evaded)
	hp_lost = hp_before - player.hp
	if not saw_windup:
		failures.append("ghoul never entered its attack state near the hunter")
	if hp_lost < 15.0:
		failures.append("ghoul attack did not lower the hunter's vitality (lost %.1f)" % hp_lost)
	if evaded_count[0] != 0:
		failures.append("a standing hunter should not evade ghoul attacks")

	# ---- 2b. The ghoul can walk off the bridge to reach the hunter ----------
	ghoul.passive = true
	player.stop_combat()
	player.restore_full_health()
	ghoul.reset_enemy()
	player.input_locked = false
	player.teleport(Vector3(4.6, 0.2, -19.6), 0.0, -0.10)
	player.safe_position = player.global_position
	await _wait_frames(4)
	ghoul.player = player
	ghoul.passive = false
	var left_bridge := false
	var leave_t := 0.0
	while leave_t < 8.0:
		await get_tree().physics_frame
		leave_t += get_physics_process_delta_time()
		# Old bridge clamp was x <= 2.12 and z <= -22.45.
		if ghoul.global_position.x > 2.6 or ghoul.global_position.z > -21.2:
			left_bridge = true
			break
	ghoul.passive = true
	if not left_bridge:
		failures.append("ghoul did not leave the bridge toward the hunter (pos %s)" % str(ghoul.global_position))
	player.restore_full_health()

	# ---- 3. Shift dodge: i-frames negate an incoming blow --------------------
	ghoul.passive = true
	player.stop_combat()
	player.restore_full_health()
	for i in range(60):
		await get_tree().physics_frame
		if player._hurt_time <= 0.0:
			break
	var hp_dodge := player.hp
	player.request_dodge(Vector3(0.0, 0.0, -1.0))
	var inv_ok := false
	var blocked_ok := false
	for i in range(40):
		await get_tree().physics_frame
		if player.is_invulnerable():
			inv_ok = true
			var connected := player.take_damage(20.0, player.global_position + Vector3(0.0, 0.0, -2.0))
			if not connected and is_equal_approx(player.hp, hp_dodge):
				blocked_ok = true
			break
	if not inv_ok:
		failures.append("dodge roll never granted invulnerability frames")
	elif not blocked_ok:
		failures.append("take_damage was not negated during dodge i-frames")
	if not is_equal_approx(player.hp, hp_dodge):
		failures.append("hunter lost vitality despite dodging through the blow")
	player.stop_combat()

	# ---- 3b. Holding Shift out of a roll snaps straight into full sprint -----
	ghoul.passive = true
	ghoul.reset_enemy()
	player.stop_combat()
	player.restore_full_health()
	player.teleport(Vector3(0.0, bridge_y, -25.2), 0.0, -0.10)
	player.safe_position = player.global_position
	await _wait_frames(6)
	Input.action_press("move_back")
	Input.action_press("sprint")
	player.request_dodge(Vector3(0.0, 0.0, 1.0))
	var roll_t := 0.0
	while roll_t < 1.5 and player.model.dodge_time >= 0.0:
		await get_tree().physics_frame
		roll_t += get_physics_process_delta_time()
	var exit_speed := Vector2(player.velocity.x, player.velocity.z).length()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sprint_speed := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_back")
	Input.action_release("sprint")
	player.stop_combat()
	player.velocity = Vector3.ZERO
	var roll_budget: float = HunterPlayer.DODGE_DURATION * HunterPlayer.DODGE_SPRINT_CANCEL + 0.08
	if roll_t > roll_budget:
		failures.append("roll did not cancel into the sprint promptly (%.2fs, budget %.2fs)" % [roll_t, roll_budget])
	if exit_speed < HunterPlayer.RUN_SPEED - 0.3 or sprint_speed < HunterPlayer.RUN_SPEED - 0.3:
		failures.append("sprint did not engage instantly after the roll (exit %.2f, later %.2f m/s)" % [exit_speed, sprint_speed])

	# ---- 4. Five-hit light chain: escalating damage, numbers, ghoul death ---
	ghoul.passive = true
	ghoul.reset_enemy()
	player.restore_full_health()
	player.teleport(Vector3(0.0, bridge_y, -24.4), 0.0, -0.10)
	player.safe_position = Vector3(0.0, bridge_y, -24.4)
	await _wait_frames(6)
	player.request_lock_toggle()
	if player.lock_target != ghoul:
		failures.append("could not acquire lock-on for the attack-chain test")
	var nums_before: int = hud.combat_overlay.numbers_spawned
	var died_count: Array = [0]
	var on_died := func(g: BridgeGhoul) -> void:
		died_count[0] += 1
	ghoul.died.connect(on_died)
	player.attack_log.clear()
	player.hit_log.clear()
	var sfx_before: int = audio.play_log.size()
	# Mash light attack every frame, exactly like a player buffering the chain.
	var guard_t := 0.0
	player.request_attack()
	while guard_t < 6.0 and died_count[0] == 0:
		await get_tree().physics_frame
		guard_t += get_physics_process_delta_time()
		player.request_attack()
	await _wait_frames(2)
	if is_instance_valid(ghoul) and ghoul.died.is_connected(on_died):
		ghoul.died.disconnect(on_died)
	var nums_after: int = hud.combat_overlay.numbers_spawned
	var expected_log: Array = [1, 2, 3, 4, 5]
	if player.attack_log != expected_log:
		failures.append("attack chain logged %s instead of %s" % [str(player.attack_log), str(expected_log)])
	if player.hit_log.size() != 5:
		failures.append("expected 5 chain hits, got %d (%s)" % [player.hit_log.size(), str(player.hit_log)])
	else:
		for i in range(player.hit_log.size()):
			var entry: Dictionary = player.hit_log[i]
			damages.append(float(entry["damage"]))
			if int(entry["step"]) != i + 1:
				failures.append("hit %d registered as chain step %d" % [i + 1, int(entry["step"])])
			if i > 0 and float(entry["damage"]) <= float(player.hit_log[i - 1]["damage"]):
				failures.append("chain damage did not escalate: %s" % str(damages))
	if nums_after - nums_before < 5:
		failures.append("only %d damage numbers spawned for 5 hits" % (nums_after - nums_before))
	if died_count[0] != 1:
		failures.append("ghoul did not die to the full chain (deaths=%d, hp=%.1f)" % [died_count[0], ghoul.hp])
	# Audio: every swing and every impact must have fired its sample, and the
	# score must be sitting on the combat theme while locked on to the ghoul.
	var swings_heard := 0
	var impacts_heard := 0
	for i in range(sfx_before, audio.play_log.size()):
		var path: String = audio.play_log[i]
		if path.begins_with("res://assets/sfx/attack"):
			swings_heard += 1
		elif path == "res://assets/sfx/enemyHit.ogg":
			impacts_heard += 1
	if swings_heard < 5:
		failures.append("expected a sword sample for each of the 5 swings, heard %d" % swings_heard)
	if impacts_heard < 5:
		failures.append("expected an impact sample for each of the 5 hits, heard %d" % impacts_heard)
	if audio._music_mode != "combat":
		failures.append("score did not switch to the combat theme while fighting (mode=%s)" % audio._music_mode)

	# ---- 5. Lock drops and the death animation plays out ---------------------
	await get_tree().create_timer(1.45).timeout
	if player.lock_target != null:
		failures.append("lock-on was not released when the ghoul died")
	if not is_instance_valid(ghoul):
		failures.append("ghoul was freed before its death animation finished")
	else:
		if ghoul.state != BridgeGhoul.State.DEAD or ghoul.death_time < 1.05:
			failures.append("ghoul death animation did not progress (death_time=%.2f)" % ghoul.death_time)
		if absf(ghoul.rig.rotation.x) < 1.35:
			failures.append("ghoul did not topple onto its back (rig.x=%.2f)" % ghoul.rig.rotation.x)
	await get_tree().process_frame
	await get_tree().process_frame
	if hud.combat_overlay._lock_target != null:
		failures.append("HUD lock reticle stayed attached after the ghoul died")
	if hud._enemy_bar_show:
		failures.append("enemy vitality bar stayed up after the ghoul died")

	if failures.is_empty():
		print("[combattest] PASS - HUD layout ok (no title/hint panel, vitality top-left, lock-on prompt near ghoul hides on lock); lock-on acquired (yaw err %.3f rad); ghoul hit hunter for %.0f; ghoul left the bridge to chase; dodge i-frames negated a blow; roll->sprint instant (%.2fs at %.1f m/s); chain %s dealt %s, spawned %d numbers, %d swing + %d impact sfx, combat score active, felled the ghoul and reached its death pose" % [yaw_err, hp_lost, roll_t, exit_speed, str(player.attack_log), str(damages), nums_after - nums_before, swings_heard, impacts_heard])
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[combattest] FAIL - ", f)
		await _quit_clean(1)


# ---------------------------------------------------------------------------
# Automated menu + audio-routing test (`-- --menutest`). Walks the real title
# screen -> options -> begin -> Tab pause -> options -> resume -> exit flow
# with key events, checks that the Master / Sound / Music sliders drive the
# audio buses in dB and persist, and that UI blips and footsteps fire.
# ---------------------------------------------------------------------------

func _send_key(keycode: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame


func _check_volume_slider(bus_name: String, percent: float, failures: Array[String]) -> void:
	var slider: HSlider = menu._sliders[bus_name]
	slider.value = percent
	var linear := percent / 100.0
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx < 0:
		return
	if not is_equal_approx(audio.get_volume(bus_name), linear):
		failures.append("%s slider did not set the stored volume (%.2f vs %.2f)" % [bus_name, audio.get_volume(bus_name), linear])
	if linear <= 0.001:
		if not AudioServer.is_bus_mute(bus_idx):
			failures.append("%s bus was not muted at 0%%" % bus_name)
	else:
		if AudioServer.is_bus_mute(bus_idx):
			failures.append("%s bus stayed muted at %d%%" % [bus_name, int(percent)])
		var expect_db := linear_to_db(maxf(linear, 0.0001))
		if absf(AudioServer.get_bus_volume_db(bus_idx) - expect_db) > 0.05:
			failures.append("%s bus volume is %.2f dB, expected %.2f dB" % [bus_name, AudioServer.get_bus_volume_db(bus_idx), expect_db])
	var lbl: Label = menu._value_labels[bus_name]
	if lbl.text != "%d%%" % int(round(percent)):
		failures.append("%s slider label reads '%s' instead of '%d%%'" % [bus_name, lbl.text, int(round(percent))])


func _backup_file_bytes(path: String) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var rf := FileAccess.open(path, FileAccess.READ)
	if rf == null:
		return PackedByteArray()
	var data := rf.get_buffer(rf.get_length())
	rf.close()
	return data


func _restore_file_bytes(path: String, backup: PackedByteArray) -> void:
	if backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return
	var wf := FileAccess.open(path, FileAccess.WRITE)
	if wf != null:
		wf.store_buffer(backup)
		wf.close()


func _run_menutest() -> void:
	var failures: Array[String] = []
	menu.enabled = true
	player.set_mouse_captured(false)
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(6)
	# Preserve the player's own control bindings / display settings.
	var settings_backup := _backup_file_bytes(GameSettings.SETTINGS_PATH)
	var orig_psx := GameSettings.psx_filter

	# ---- 1. Audio buses exist (from default_bus_layout.tres) ---------------
	var orig_vol := {}
	for bus_name in ["Master", "Sound", "Music"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			failures.append("audio bus '%s' is missing (default_bus_layout.tres not loaded)" % bus_name)
		else:
			orig_vol[bus_name] = audio.get_volume(bus_name)
	for bus_name in ["Music", "Sound"]:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx >= 0 and AudioServer.get_bus_send(idx) != "Master":
			failures.append("%s bus is not routed into Master" % bus_name)

	# ---- 2. Title screen comes up paused with the title theme ---------------
	# Mirrors the real startup path in _ready(): HUD hidden, title music on.
	menu.show_title()
	hud.visible = false
	audio.play_title_music()
	await get_tree().process_frame
	await get_tree().process_frame
	if menu.view != GameMenu.View.TITLE or not menu.visible or not menu._title_panel.visible:
		failures.append("title screen did not appear")
	if not get_tree().paused:
		failures.append("title screen did not pause the world")
	if audio._music_mode != "title":
		failures.append("title theme did not start (mode=%s)" % audio._music_mode)
	if hud.visible:
		failures.append("HUD stayed visible behind the title screen")
	if menu._title_new_btn == null or menu._title_new_btn.text != "NEW GAME":
		failures.append("title menu 'enter the outskirts' button was not renamed to NEW GAME")
	if menu._title_continue_btn == null:
		failures.append("title menu has no Continue button")
	else:
		var has_slot := SaveSystem.has_save()
		if menu._title_continue_btn.disabled == has_slot:
			failures.append("Continue enabled/disabled state does not match whether a save exists")
		if menu._title_load_btn == null or menu._title_load_btn.disabled == has_slot:
			failures.append("Load Game enabled/disabled state does not match whether a save exists")

	# ---- 3. Title options: sliders drive the buses in dB --------------------
	var ui_before: int = audio.ui_play_log.size()
	menu._title_options_btn.pressed.emit()
	# Opening Options played the confirm chime; a hover must not cut it off:
	# hover and confirm live on separate non-positional voices.
	menu._title_options_btn.mouse_entered.emit()
	if audio._ui_confirm_voice == null or not audio._ui_confirm_voice.playing \
			or audio._ui_confirm_voice.stream != GameAudio.SFX_UI_CONFIRM:
		failures.append("hovering another button cut off the menu confirm sound")
	if audio._ui_hover_voice == null or not audio._ui_hover_voice.playing \
			or audio._ui_hover_voice.stream != GameAudio.SFX_UI_HOVER:
		failures.append("menu hover sound did not play on its own voice")
	await get_tree().process_frame
	if not menu.options_open or not menu._options_panel.visible or menu._title_panel.visible:
		failures.append("title Options did not open the options panel")
	for bus_name in ["Master", "Sound", "Music"]:
		if not menu._sliders.has(bus_name):
			failures.append("options has no %s volume slider" % bus_name)
	if _panel_has_button_text(menu._options_panel, "SAVE") or _panel_has_button_text(menu._options_panel, "LOAD"):
		failures.append("Options still contains Save / Load controls (they belong in the main and pause menus)")
	if menu._sliders.size() == 3:
		_check_volume_slider("Master", 50.0, failures)
		_check_volume_slider("Sound", 0.0, failures)
		_check_volume_slider("Music", 30.0, failures)
		# The chosen levels must persist to disk.
		var cfg := ConfigFile.new()
		if cfg.load(GameAudio.SETTINGS_PATH) != OK:
			failures.append("audio settings file was not written")
		elif not is_equal_approx(float(cfg.get_value("volumes", "Music", -1.0)), 0.3):
			failures.append("Music volume was not persisted (got %s)" % str(cfg.get_value("volumes", "Music", null)))
	# ---- 3b. Options tabs: Display toggle and Controls rebinding ------------
	if menu._tab_buttons.size() != 3 or not menu._tab_buttons.has("audio") \
			or not menu._tab_buttons.has("display") or not menu._tab_buttons.has("controls"):
		failures.append("Options does not have Audio / Display / Controls tabs")
	elif (menu._tab_buttons["display"] as Button).text != "DISPLAY" or (menu._tab_buttons["controls"] as Button).text != "CONTROLS":
		failures.append("Options tab captions are not AUDIO / DISPLAY / CONTROLS")
	elif not (menu._tab_contents["audio"] as Control).visible:
		failures.append("Options did not open on the Audio tab")
	# Display: PSX filter toggle flips the effect and persists.
	menu._tab_buttons["display"].pressed.emit()
	await get_tree().process_frame
	if not (menu._tab_contents["display"] as Control).visible or (menu._tab_contents["audio"] as Control).visible:
		failures.append("Display tab did not switch the Options content")
	elif menu._display_toggle_btn == null or not menu._display_toggle_btn.is_visible_in_tree():
		failures.append("Display tab has no visible PSX filter toggle")
	else:
		GameSettings.set_psx_filter(orig_psx)
		ps2.set_effect_enabled(orig_psx)
		menu.refresh_display_state()
		var state_text := "ON" if orig_psx else "OFF"
		if menu._display_toggle_btn.text != state_text:
			failures.append("PSX filter toggle reads '%s' instead of '%s'" % [menu._display_toggle_btn.text, state_text])
		menu._display_toggle_btn.pressed.emit()
		await get_tree().process_frame
		if GameSettings.psx_filter == orig_psx:
			failures.append("PSX filter toggle did not flip the Display setting")
		if ps2.effect_enabled != GameSettings.psx_filter or ps2.rect == null or ps2.rect.visible != GameSettings.psx_filter:
			failures.append("PSX filter toggle did not update the PS2 post-process layer")
		var flipped_text := "ON" if GameSettings.psx_filter else "OFF"
		if menu._display_toggle_btn.text != flipped_text:
			failures.append("PSX filter toggle label did not follow its state")
		var dcfg := ConfigFile.new()
		if dcfg.load(GameSettings.SETTINGS_PATH) != OK:
			failures.append("game settings file was not written by the PSX filter toggle")
		elif bool(dcfg.get_value("display", "psx_filter", orig_psx)) != GameSettings.psx_filter:
			failures.append("PSX filter setting was not persisted")
		menu._display_toggle_btn.pressed.emit()
		await get_tree().process_frame
		if GameSettings.psx_filter != orig_psx or ps2.effect_enabled != orig_psx:
			failures.append("PSX filter toggle did not toggle back")
	# Controls: every action is listed with a rebind button; rebinding works,
	# Esc cancels a rebind, and Reset Defaults restores the defaults.
	menu._tab_buttons["controls"].pressed.emit()
	await get_tree().process_frame
	if not (menu._tab_contents["controls"] as Control).visible or (menu._tab_contents["display"] as Control).visible:
		failures.append("Controls tab did not switch the Options content")
	if menu._binding_buttons.size() != GameSettings.BINDINGS.size():
		failures.append("Controls tab listed %d binding buttons for %d rebindable actions" % [menu._binding_buttons.size(), GameSettings.BINDINGS.size()])
	elif menu._binding_buttons.has("toggle_hints"):
		failures.append("Controls tab still lists the removed Hide Hints action")
	if GameSettings.binding_hint_text("lock_on") != "middle mouse button":
		failures.append("lock-on prompt phrase does not name the middle mouse button ('%s')" % GameSettings.binding_hint_text("lock_on"))
	else:
		for entry in GameSettings.BINDINGS:
			var action: String = entry["id"]
			if not menu._binding_buttons.has(action) or not is_instance_valid(menu._binding_buttons[action]):
				failures.append("Controls tab is missing a binding button for %s" % action)
	var visible_rows := menu._controls_list.get_child_count() if menu._controls_list != null else 0
	if visible_rows != GameSettings.BINDINGS.size() + GameSettings.FIXED_CONTROLS.size():
		failures.append("Controls tab listed %d rows instead of %d (actions + fixed controls)" % [visible_rows, GameSettings.BINDINGS.size() + GameSettings.FIXED_CONTROLS.size()])
	var cbar := menu._controls_scroll.get_v_scroll_bar() if menu._controls_scroll != null else null
	if cbar == null or cbar.max_value <= cbar.page + 1.0:
		failures.append("Controls list is not scrollable (max %.1f page %.1f)" % [cbar.max_value if cbar != null else 0.0, cbar.page if cbar != null else 0.0])
	# Establish defaults before exercising a rebind.
	menu._reset_bindings_btn.pressed.emit()
	await get_tree().process_frame
	if GameSettings.binding_text("jump") != "SPACE" or GameSettings.binding_text("move_forward") != "W / UP":
		failures.append("Reset Defaults did not restore the default bindings")
	if (menu._binding_buttons["jump"] as Button).text != "SPACE":
		failures.append("Controls tab did not refresh the Jump button after Reset Defaults")
	# Rebind Jump from Space to J.
	var jump_btn: Button = menu._binding_buttons["jump"]
	jump_btn.pressed.emit()
	await get_tree().process_frame
	if menu._rebind_action != "jump" or jump_btn.text != "PRESS A KEY...":
		failures.append("clicking a binding button did not start listening for a new input")
	else:
		await _send_key(KEY_J)
		if menu._rebind_action != "":
			failures.append("pressing J did not finish capturing the new Jump binding")
		if GameSettings.binding_text("jump") != "J" or jump_btn.text != "J":
			failures.append("Jump was not rebound to J (reads '%s')" % GameSettings.binding_text("jump"))
		var found_j := false
		for ev in InputMap.action_get_events("jump"):
			if ev is InputEventKey and ((ev as InputEventKey).physical_keycode == KEY_J or (ev as InputEventKey).keycode == KEY_J):
				found_j = true
		if not found_j:
			failures.append("InputMap for Jump does not use J after rebinding")
		var jcfg := ConfigFile.new()
		if jcfg.load(GameSettings.SETTINGS_PATH) != OK:
			failures.append("rebound control was not saved to the settings file")
		else:
			var jdata = jcfg.get_value("bindings", "jump", [])
			if not (jdata is Array) or (jdata as Array).size() != 1 or int((jdata as Array)[0].get("code", 0)) != KEY_J:
				failures.append("saved Jump binding does not contain key J (%s)" % str(jdata))
		if hud.get_node_or_null("TitleBlock") != null or hud.get_node_or_null("Controls") != null:
			failures.append("HUD still contains the old title block or controls hint panel")
		if hud.vitality_root == null or hud.vitality_root.anchor_top != 0.0 or hud.vitality_root.offset_top > 80.0:
			failures.append("hunter vitality bar was not moved into the top-left corner")
		# Esc while listening must cancel, not bind Esc or close Options.
		jump_btn.pressed.emit()
		await get_tree().process_frame
		await _send_key(KEY_ESCAPE)
		if menu._rebind_action != "" or not menu.options_open or GameSettings.binding_text("jump") != "J":
			failures.append("Esc did not cancel the rebind prompt cleanly")
	# Reset Defaults puts everything back for the rest of the test.
	menu._reset_bindings_btn.pressed.emit()
	await get_tree().process_frame
	if GameSettings.binding_text("jump") != "SPACE":
		failures.append("Reset Defaults did not restore the default Jump binding")
	# Back to the Audio tab for the rest of the flow.
	menu._tab_buttons["audio"].pressed.emit()
	await get_tree().process_frame
	if not (menu._tab_contents["audio"] as Control).visible or (menu._tab_contents["controls"] as Control).visible:
		failures.append("Audio tab did not come back after visiting Controls")
	# Back out to the title panel.
	menu._options_back_btn.pressed.emit()
	await get_tree().process_frame
	if menu.options_open or not menu._title_panel.visible:
		failures.append("Back did not return from title options to the title screen")

	# ---- 4. New Game from the title screen -----------------------------------
	menu._title_new_btn.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	if menu.view != GameMenu.View.HIDDEN or menu.visible or get_tree().paused:
		failures.append("Begin did not leave the title screen and unpause")
	if not hud.visible:
		failures.append("HUD did not appear when the game began")
	if audio._music_mode != "explore":
		failures.append("exploration theme did not start after leaving the title (mode=%s)" % audio._music_mode)
	if not menu.gameplay_active:
		failures.append("menu did not mark gameplay active after Begin")
	var saw_confirm := false
	for i in range(ui_before, audio.ui_play_log.size()):
		if str(audio.ui_play_log[i]).ends_with("ui_menu_confirm.ogg"):
			saw_confirm = true
	if not saw_confirm:
		failures.append("menu confirm sound did not play")
	var ui_mid: int = audio.ui_play_log.size()

	# Restore the player's original volumes now that persistence was checked.
	for bus_name in orig_vol.keys():
		audio.set_volume(bus_name, float(orig_vol[bus_name]))

	# ---- 5. Walking plays footsteps -----------------------------------------
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(4)
	player.input_locked = false
	player.restore_full_health()
	var sfx_before: int = audio.play_log.size()
	Input.action_press("move_forward")
	await get_tree().create_timer(1.4).timeout
	Input.action_release("move_forward")
	await _wait_frames(3)
	player.velocity = Vector3.ZERO
	var steps_heard := 0
	for i in range(sfx_before, audio.play_log.size()):
		if audio.play_log[i] == "res://assets/sfx/footstep.ogg":
			steps_heard += 1
	if steps_heard < 2:
		failures.append("walking did not play footstep samples (heard %d)" % steps_heard)

	# ---- 5b. Dash SFX plays dash.ogg on a flat, non-positional DODGE_DB voice
	player.velocity = Vector3.ZERO
	player._dodge_cd = 0.0
	player._hurt_time = 0.0
	var dodge_mark: int = audio.play_log.size()
	player.request_dodge(Vector3(0.0, 0.0, -1.0))
	if audio._dodge_voice == null or not (audio._dodge_voice is AudioStreamPlayer):
		failures.append("dash sfx is not on a flat non-positional voice")
	elif not audio._dodge_voice.playing or audio._dodge_voice.stream != GameAudio.SFX_DASH:
		failures.append("dash sfx did not play dash.ogg on the dodge voice")
	elif absf(audio._dodge_voice.volume_db - GameAudio.DODGE_DB) > 0.001:
		failures.append("dash sfx volume is %.2f dB instead of flat DODGE_DB (%.2f dB)" % [audio._dodge_voice.volume_db, GameAudio.DODGE_DB])
	elif not is_equal_approx(audio._dodge_voice.pitch_scale, 1.0):
		failures.append("dash sfx was repitched (%.2f) instead of playing dash.ogg as authored" % audio._dodge_voice.pitch_scale)
	if audio.play_log.size() <= dodge_mark or audio.play_log[audio.play_log.size() - 1] != "res://assets/sfx/dash.ogg":
		failures.append("dash sfx was not logged as res://assets/sfx/dash.ogg")
	# Let the roll finish before testing the pause menu.
	await get_tree().create_timer(0.65).timeout
	player.velocity = Vector3.ZERO
	player.stop_combat()
	await _wait_frames(2)

	# ---- 6. Tab opens the pause menu (real key event) and freezes the world -
	var pos_before := player.global_position
	await _send_key(KEY_TAB)
	if menu.view != GameMenu.View.PAUSE or not menu.visible or not menu._pause_panel.visible:
		failures.append("Tab did not open the pause menu")
	if not get_tree().paused:
		failures.append("pause menu did not pause the scene tree")
	if not menu._pause_resume_btn.has_focus():
		failures.append("pause menu did not put focus on Resume (GUI focus stole Tab?)")
	if menu._pause_save_btn == null or menu._pause_load_btn == null:
		failures.append("pause menu has no Save Game / Load Game buttons")
	elif menu._pause_load_btn.disabled == SaveSystem.has_save():
		failures.append("pause Load Game enabled/disabled state does not match whether a save exists")
	var saw_hover := false
	for i in range(ui_mid, audio.ui_play_log.size()):
		if str(audio.ui_play_log[i]).ends_with("ui_menu_hover.ogg"):
			saw_hover = true
	if not saw_hover:
		failures.append("menu hover sound did not play when opening the pause menu")
	Input.action_press("move_forward")
	await get_tree().create_timer(0.3).timeout
	Input.action_release("move_forward")
	if player.global_position.distance_to(pos_before) > 0.05:
		failures.append("hunter moved while the pause menu was open")

	# ---- 7. Pause -> Options -> Tab backs out one level, Esc resumes --------
	menu._pause_options_btn.pressed.emit()
	await get_tree().process_frame
	if not menu.options_open or not menu._options_panel.visible or menu._pause_panel.visible:
		failures.append("pause Options did not open the options panel")
	await _send_key(KEY_TAB)
	if menu.options_open or menu.view != GameMenu.View.PAUSE or not get_tree().paused:
		failures.append("Tab did not close Options back to the pause menu")
	menu._pause_options_btn.pressed.emit()
	await get_tree().process_frame
	await _send_key(KEY_ESCAPE)
	if menu.options_open or menu.view != GameMenu.View.PAUSE or not get_tree().paused:
		failures.append("Esc did not close Options back to the pause menu")
	await _send_key(KEY_ESCAPE)
	await get_tree().process_frame
	if menu.view != GameMenu.View.HIDDEN or menu.visible or get_tree().paused:
		failures.append("Esc did not resume the game from the pause menu")

	# ---- 8. Resume button path and Exit to Menu signal ----------------------
	await _send_key(KEY_TAB)
	await get_tree().process_frame
	if menu.view != GameMenu.View.PAUSE:
		failures.append("Tab did not re-open the pause menu")
	menu._pause_resume_btn.pressed.emit()
	await get_tree().process_frame
	if menu.view != GameMenu.View.HIDDEN or get_tree().paused:
		failures.append("Resume button did not resume the game")
	await _send_key(KEY_TAB)
	await get_tree().process_frame
	var exits := [0]
	var count_exit := func() -> void: exits[0] += 1
	menu.exit_to_title_requested.disconnect(_on_menu_exit_to_title)
	menu.exit_to_title_requested.connect(count_exit)
	menu._pause_exit_btn.pressed.emit()
	await get_tree().process_frame
	menu.exit_to_title_requested.disconnect(count_exit)
	menu.exit_to_title_requested.connect(_on_menu_exit_to_title)
	if exits[0] != 1:
		failures.append("Exit to Menu button did not emit exit_to_title_requested")
	if get_tree().paused or menu.view != GameMenu.View.HIDDEN or menu.visible or menu.gameplay_active:
		failures.append("Exit to Menu did not release the pause state")

	# ---- 9. Quit to Desktop signal (main handler detached so the test lives)
	menu.show_title()
	hud.visible = false
	audio.play_title_music()
	await get_tree().process_frame
	var quits := [0]
	var count_quit := func() -> void: quits[0] += 1
	menu.quit_requested.disconnect(_on_menu_quit)
	menu.quit_requested.connect(count_quit)
	menu._title_quit_btn.pressed.emit()
	await get_tree().process_frame
	menu.quit_requested.disconnect(count_quit)
	menu.quit_requested.connect(_on_menu_quit)
	if quits[0] != 1:
		failures.append("Quit to Desktop button did not emit quit_requested")
	menu.close()
	get_tree().paused = false

	# Leave the saved volumes as the player had them before the test ran.
	for bus_name in orig_vol.keys():
		audio.set_volume(bus_name, float(orig_vol[bus_name]))
	# Restore the player's own control bindings / display settings too.
	_restore_file_bytes(GameSettings.SETTINGS_PATH, settings_backup)
	GameSettings.psx_filter = orig_psx
	GameSettings.reload_from_disk()
	ps2.set_effect_enabled(GameSettings.psx_filter)

	if failures.is_empty():
		print("[menutest] PASS - title/pause/options flow ok; NEW GAME/Continue/Load buttons wired, save controls absent from Options; Options tabs Audio/Display/Controls work - PSX filter toggle updates/persists the post-process, controls list scrolls, rebinding Jump to J updates InputMap, Esc cancels, Reset Defaults restores; HUD title block and hint panel removed, vitality bar top-left, lock-on prompt phrase matches lock_on; Master/Sound/Music sliders drive the buses in dB and persist; hover never cuts off the confirm chime; dash.ogg plays on a flat DODGE_DB voice; ui hover + confirm sfx and %d walk footsteps played; pause freezes the world; exit-to-menu and quit signals fired" % steps_heard)
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[menutest] FAIL - ", f)
		await _quit_clean(1)


# ---------------------------------------------------------------------------
# Automated save / load test (`-- --savetest`). Drives the real title/pause
# menus: Continue/Load disabled without saves, New Game, pause > Save Game >
# New Save Slot, loading slots from pause and from the title screen, Continue
# loading the newest slot, several slots scrolling, overwrite, and corrupt
# save handling. Backs up and restores the player's own save file.
# ---------------------------------------------------------------------------

func _panel_has_button_text(root: Node, needle: String) -> bool:
	if root == null:
		return false
	for child in root.get_children():
		if child is Button and (child as Button).text.to_upper().contains(needle):
			return true
		if _panel_has_button_text(child, needle):
			return true
	return false


func _restore_test_save(had_save: bool, backup: PackedByteArray) -> void:
	SaveSystem.delete_all()
	if had_save and not backup.is_empty():
		var wf := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.WRITE)
		if wf != null:
			wf.store_buffer(backup)
			wf.close()


func _slot_button_for(slot_id: int) -> Button:
	for b in menu._slot_buttons:
		if is_instance_valid(b) and int(b.get_meta("slot_id", 0)) == slot_id:
			return b
	return null


func _run_savetest() -> void:
	var failures: Array[String] = []
	# Preserve the player's real save file (any format) while the test runs.
	var had_save := FileAccess.file_exists(SaveSystem.SAVE_PATH)
	var backup := PackedByteArray()
	if had_save:
		var rf := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.READ)
		if rf != null:
			backup = rf.get_buffer(rf.get_length())
			rf.close()
	SaveSystem.delete_all()

	menu.enabled = true
	player.set_mouse_captured(false)
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(6)

	# ---- 1. Fresh title: Continue and Load disabled, Options has no save/load
	# controls, and the start button reads NEW GAME. ---------------------------
	menu.show_title()
	hud.visible = false
	audio.play_title_music()
	await get_tree().process_frame
	await get_tree().process_frame
	if menu._title_new_btn == null or menu._title_new_btn.text != "NEW GAME":
		failures.append("title start button is not named NEW GAME")
	if menu._title_continue_btn == null or not menu._title_continue_btn.disabled:
		failures.append("Continue was not disabled when no save file exists")
	if menu._title_load_btn == null or not menu._title_load_btn.disabled:
		failures.append("Load Game was not disabled when no save file exists")
	if menu._title_new_btn != null and not menu._title_new_btn.has_focus():
		failures.append("title focus did not fall back to New Game when Continue is disabled")
	# Trying Continue with no save must leave the title screen up.
	menu._title_continue_pressed()
	await get_tree().process_frame
	if menu.view != GameMenu.View.TITLE or not get_tree().paused:
		failures.append("Continue left the title screen without a save file")
	menu._title_options_btn.pressed.emit()
	await get_tree().process_frame
	if _panel_has_button_text(menu._options_panel, "SAVE") or _panel_has_button_text(menu._options_panel, "LOAD"):
		failures.append("Options still shows Save / Load controls instead of the main menu")
	menu._options_back_btn.pressed.emit()
	await get_tree().process_frame

	# ---- 2. NEW GAME enters the run ------------------------------------------
	menu._title_new_btn.pressed.emit()
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(6)
	if not menu.gameplay_active or get_tree().paused:
		failures.append("NEW GAME did not enter gameplay from the title screen")
	if ghouls.is_empty() or not is_instance_valid(ghouls[0]):
		failures.append("no bridge ghoul to save")
		_restore_test_save(had_save, backup)
		await _quit_clean(1)
		return

	# ---- 3. Scenario A: pause > Save Game > New Save Slot captures a mid-fight
	# snapshot (wounded ghoul, sealed gate). -----------------------------------
	var bridge_y: float = world.BRIDGE_TOP + 0.12
	var ghoul: BridgeGhoul = ghouls[0]
	ghoul.passive = true
	ghoul.reset_enemy()
	ghoul.hp = 57.0
	player.restore_full_health()
	player.teleport(Vector3(0.85, bridge_y, -23.2), 0.63, -0.11)
	player.safe_position = Vector3(0.4, bridge_y, -22.5)
	player.hp = 61.0
	player.health_changed.emit(player.hp, HunterPlayer.MAX_HP)
	await _wait_frames(4)
	ghoul.passive = true
	ghoul.hp = 57.0
	ghoul.model.rotation.y = 0.35
	ghoul.bar_timer = 0.0
	var pos_a := player.global_position
	var safe_a := player.safe_position
	var gpos_a := ghoul.global_position
	var gyaw_a := ghoul.model.rotation.y
	var ghp_a := ghoul.hp

	await _send_key(KEY_TAB)
	if menu.view != GameMenu.View.PAUSE:
		failures.append("Tab did not open the pause menu for saving")
	if menu._pause_save_btn == null or menu._pause_load_btn == null:
		failures.append("pause menu has no Save Game / Load Game buttons")
	elif not menu._pause_load_btn.disabled:
		failures.append("pause Load Game should be disabled before the first save")
	if menu._pause_save_btn != null:
		menu._pause_save_btn.pressed.emit()
	await get_tree().process_frame
	if not menu.slots_open or not menu._slots_panel.visible or menu._slots_title.text != "SAVE GAME":
		failures.append("Save Game did not open the Save Slots panel")
	if menu.slot_mode != GameMenu.SlotMode.SAVE:
		failures.append("Save Slots panel did not open in save mode")
	if menu._slots_new_btn == null or not menu._slots_new_btn.visible or menu._slots_new_btn.disabled:
		failures.append("Save Slots panel did not offer an enabled NEW SAVE SLOT button")
	if not menu._slot_buttons.is_empty():
		failures.append("Save Slots list should be empty before the first save")
	if menu._slots_new_btn != null and not menu._slots_new_btn.has_focus():
		failures.append("NEW SAVE SLOT button did not take focus when saving")
	if menu._slots_new_btn != null:
		menu._slots_new_btn.pressed.emit()
	await get_tree().process_frame
	if not SaveSystem.has_save() or SaveSystem.slot_count() != 1:
		failures.append("NEW SAVE SLOT did not write the first save slot (count=%d)" % SaveSystem.slot_count())
	var slots_a := SaveSystem.list_slots()
	if slots_a.size() != 1 or int(slots_a[0].get("id", 0)) != 1:
		failures.append("first save slot is not Slot 01")
	if menu._slot_buttons.size() != 1 or int(menu._slot_buttons[0].get_meta("slot_id", 0)) != 1:
		failures.append("slot list did not refresh with Slot 01 after saving")
	if not menu._slots_status_label.text.to_lower().contains("saved") or not menu._slots_status_label.text.contains("Slot 01"):
		failures.append("save status did not confirm Slot 01 ('%s')" % menu._slots_status_label.text)
	if menu._title_continue_btn.disabled or menu._title_load_btn.disabled:
		failures.append("Continue / Load title buttons stayed disabled after saving")
	if menu._pause_load_btn.disabled:
		failures.append("pause Load Game stayed disabled after saving")
	var saved_a := SaveSystem.load_slot(1)
	if saved_a.is_empty():
		failures.append("saved snapshot A could not be read back from Slot 01")
	elif absf(float(saved_a.get("player_hp", 0.0)) - 61.0) > 0.01 or (saved_a.get("ghouls", []) as Array).size() != 1:
		failures.append("saved snapshot A lacks the hunter health or the living ghoul")
	# The persisted snapshot is the source of truth for what Load must restore
	# (the ghoul's idle pose may drift a hair while the pause menu is opening).
	var exp_pos_a: Vector3 = saved_a.get("player_pos", pos_a)
	var exp_safe_a: Vector3 = saved_a.get("player_safe", safe_a)
	var exp_yaw_a := float(saved_a.get("player_yaw", 0.63))
	var exp_pitch_a := float(saved_a.get("player_pitch", -0.11))
	var exp_hp_a := float(saved_a.get("player_hp", 61.0))
	var exp_ghouls_a: Array = saved_a.get("ghouls", [])
	var exp_ghoul_a: Dictionary = exp_ghouls_a[0] if exp_ghouls_a.size() == 1 and exp_ghouls_a[0] is Dictionary else {}

	# Back out of the Save Slots panel to pause, resume, and wreck the state.
	menu._slots_back_btn.pressed.emit()
	await get_tree().process_frame
	if menu.slots_open or menu.options_open or not menu._pause_panel.visible or menu.view != GameMenu.View.PAUSE:
		failures.append("Back from Save Slots did not return to the pause menu")
	menu._pause_resume_btn.pressed.emit()
	await get_tree().process_frame
	player.teleport(Vector3(-3.0, 0.2, 5.0), -0.5, -0.2)
	player.hp = 100.0
	player.health_changed.emit(player.hp, HunterPlayer.MAX_HP)
	ghoul.passive = true
	ghoul.hp = 112.0
	ghoul.model.rotation.y = -0.7
	ghoul.global_position = Vector3(-0.8, ghoul.global_position.y, -29.0)
	await _wait_frames(3)

	# Load Slot 01 back through pause > Load Game > slot row.
	await _send_key(KEY_TAB)
	if menu.view != GameMenu.View.PAUSE:
		failures.append("Tab did not reopen the pause menu for loading")
	if menu._pause_load_btn != null and not menu._pause_load_btn.disabled:
		menu._pause_load_btn.pressed.emit()
	await get_tree().process_frame
	if not menu.slots_open or not menu._slots_panel.visible or menu._slots_title.text != "LOAD GAME" or menu.slot_mode != GameMenu.SlotMode.LOAD:
		failures.append("Load Game did not open the Save Slots panel in load mode")
	if menu._slots_new_btn.visible:
		failures.append("Load Slots panel should not offer NEW SAVE SLOT")
	if menu._slot_buttons.size() != 1:
		failures.append("Load Slots list should show exactly Slot 01 (rows=%d)" % menu._slot_buttons.size())
	else:
		menu._slot_buttons[0].pressed.emit()
	# The snapshot is applied synchronously inside the slot handler.
	if get_tree().paused or menu.view != GameMenu.View.HIDDEN or menu.visible or not menu.gameplay_active:
		failures.append("Load Game did not close the menu and resume play")
	if not hud.visible:
		failures.append("HUD was hidden after Load Game")
	if player.input_locked:
		failures.append("hunter input stayed locked after Load Game")
	if audio._music_mode == "title":
		failures.append("title music kept playing after Load Game")
	var loaded_ghoul: BridgeGhoul = ghouls[0] if (ghouls.size() == 1 and is_instance_valid(ghouls[0])) else null
	if loaded_ghoul == null:
		failures.append("Load Game did not restore the living ghoul (ghouls=%d)" % ghouls.size())
	elif exp_ghoul_a.is_empty():
		failures.append("saved snapshot A has no ghoul entry to compare")
	else:
		loaded_ghoul.passive = true
		var exp_gpos: Vector3 = exp_ghoul_a.get("pos", gpos_a)
		var exp_gyaw := float(exp_ghoul_a.get("yaw", gyaw_a))
		var exp_ghp := float(exp_ghoul_a.get("hp", ghp_a))
		if not loaded_ghoul.is_alive():
			failures.append("restored ghoul is not alive")
		if absf(loaded_ghoul.hp - exp_ghp) > 0.01:
			failures.append("ghoul health was not restored (%.1f vs %.1f)" % [loaded_ghoul.hp, exp_ghp])
		if absf(wrapf(loaded_ghoul.model.rotation.y - exp_gyaw, -PI, PI)) > 0.05:
			failures.append("ghoul facing was not restored (%.2f vs %.2f)" % [loaded_ghoul.model.rotation.y, exp_gyaw])
		if loaded_ghoul.global_position.distance_to(exp_gpos) > 0.35:
			failures.append("ghoul post was not restored (%s vs %s)" % [str(loaded_ghoul.global_position), str(exp_gpos)])
	if world.gate_unlocked:
		failures.append("gate unlocked when loading the sealed-gate save")
	if player.global_position.distance_to(exp_pos_a) > 0.45:
		failures.append("hunter position was not restored (%s vs %s)" % [str(player.global_position), str(exp_pos_a)])
	if absf(player.hp - exp_hp_a) > 0.01:
		failures.append("hunter health was not restored (%.1f vs %.1f)" % [player.hp, exp_hp_a])
	if absf(wrapf(player.yaw - exp_yaw_a, -PI, PI)) > 0.03 or absf(player.pitch - exp_pitch_a) > 0.03:
		failures.append("hunter camera angles were not restored (yaw %.2f pitch %.2f)" % [player.yaw, player.pitch])
	if player.safe_position.distance_to(exp_safe_a) > 0.2:
		failures.append("hunter safe ground was not restored")

	# ---- 4. Scenario B: fell the ghoul, let the doors open, save into a second
	# slot from the pause menu. ------------------------------------------------
	if loaded_ghoul != null and is_instance_valid(loaded_ghoul):
		loaded_ghoul.passive = true
		loaded_ghoul.take_damage(maxf(loaded_ghoul.hp, 1.0), Vector3(0.0, 0.0, -1.0), 5)
	else:
		failures.append("could not fell the ghoul for scenario B")
	await get_tree().create_timer(2.3).timeout
	if not world.gate_unlocked:
		failures.append("ghoul death did not part the doors before save B")
	await get_tree().create_timer(1.3).timeout
	if world.gate_body_left == null or world.gate_body_left.collision_layer != 0:
		failures.append("gate collider still blocks after the doors opened")
	player.teleport(Vector3(-1.6, world.PLATFORM_Y + 0.12, -45.2), 1.2, -0.05)
	player.safe_position = Vector3(-1.6, world.PLATFORM_Y + 0.12, -45.2)
	player.hp = 43.0
	player.health_changed.emit(player.hp, HunterPlayer.MAX_HP)
	await _wait_frames(4)
	if _ending_started:
		failures.append("test position triggered the ending prematurely")
	var pos_b := player.global_position
	var safe_b := player.safe_position

	await _send_key(KEY_TAB)
	if menu.view != GameMenu.View.PAUSE:
		failures.append("Tab did not open the pause menu for save B")
	if menu._pause_save_btn != null:
		menu._pause_save_btn.pressed.emit()
	await get_tree().process_frame
	if menu._slots_new_btn == null or menu._slots_new_btn.disabled:
		failures.append("NEW SAVE SLOT was not available for save B")
	else:
		menu._slots_new_btn.pressed.emit()
	await get_tree().process_frame
	var slots_b := SaveSystem.list_slots()
	if slots_b.size() != 2 or int(slots_b[0].get("id", 0)) != 2:
		failures.append("second save did not create Slot 02 at the top of the list (count=%d)" % slots_b.size())
	var saved_b := SaveSystem.load_slot(2)
	if saved_b.is_empty() or not bool(saved_b.get("gate_unlocked", false)) or not bool(saved_b.get("ghoul_slain", false)):
		failures.append("save B did not record the open gate / slain ghoul")
	if (saved_b.get("ghouls", []) as Array).size() != 0:
		failures.append("save B still lists a living ghoul")
	if not str(SaveSystem.get_slot_info(2).get("summary", "")).contains("open"):
		failures.append("save B summary does not mention the open doors ('%s')" % str(SaveSystem.get_slot_info(2).get("summary", "")))
	if not menu._slots_status_label.text.contains("Slot 02"):
		failures.append("save B status did not name Slot 02 ('%s')" % menu._slots_status_label.text)
	var exp_pos_b: Vector3 = saved_b.get("player_pos", pos_b)
	var exp_safe_b: Vector3 = saved_b.get("player_safe", safe_b)
	var exp_yaw_b := float(saved_b.get("player_yaw", 1.2))
	var exp_pitch_b := float(saved_b.get("player_pitch", -0.05))
	var exp_hp_b := float(saved_b.get("player_hp", 43.0))

	# Leave the panel, resume, and mutate the world into a fresh-run-like state:
	# sealed doors, a living ghoul, hunter back at the spawn point at low health.
	menu._slots_back_btn.pressed.emit()
	await get_tree().process_frame
	menu._pause_resume_btn.pressed.emit()
	await get_tree().process_frame
	if world.gate_unlocked:
		world.lock_gate(true)
	_restore_ghouls([{"hp": 80.0, "pos": GHOUL_SPAWN, "yaw": 0.0}])
	if ghouls.size() == 1 and is_instance_valid(ghouls[0]):
		ghouls[0].passive = true
	player.teleport(SPAWN_POINT + Vector3(0.0, 0.15, 0.0), 0.0, HunterPlayer.CAM_PITCH)
	player.safe_position = SPAWN_POINT + Vector3(0.0, 0.15, 0.0)
	player.hp = 100.0
	player.health_changed.emit(player.hp, HunterPlayer.MAX_HP)
	await _wait_frames(2)
	if world.gate_unlocked or world.gate_body_left.collision_layer != 1 or ghouls.size() != 1:
		failures.append("could not stage the changed world state for load B")

	# Show the title screen (without reloading), open Load Game, and pick Slot 02.
	menu.close()
	get_tree().paused = false
	menu.show_title()
	hud.visible = false
	audio.play_title_music()
	await get_tree().process_frame
	await get_tree().process_frame
	if menu._title_continue_btn.disabled or menu._title_load_btn.disabled:
		failures.append("Continue / Load were disabled on the title screen despite saves existing")
	if menu._title_load_btn != null and not menu._title_load_btn.disabled:
		menu._title_load_btn.pressed.emit()
	await get_tree().process_frame
	if not menu.slots_open or menu.slot_mode != GameMenu.SlotMode.LOAD or menu._slots_title.text != "LOAD GAME":
		failures.append("title Load Game did not open the Load Slots panel")
	if menu._slot_buttons.size() != 2:
		failures.append("Load Slots panel should list two slots (rows=%d)" % menu._slot_buttons.size())
	var row_b := _slot_button_for(2)
	if row_b == null:
		failures.append("Slot 02 row missing from the title Load Slots panel")
	else:
		if menu._slot_buttons[0] != row_b:
			failures.append("newest slot (Slot 02) is not listed first")
		row_b.pressed.emit()
		if get_tree().paused or menu.view != GameMenu.View.HIDDEN or menu.visible or not menu.gameplay_active:
			failures.append("loading from the title screen did not start gameplay")
		if not hud.visible or player.input_locked:
			failures.append("loading from the title screen left the HUD hidden or input locked")
		if player.global_position.distance_to(exp_pos_b) > 0.45:
			failures.append("load B did not restore the hunter position (%s vs %s)" % [str(player.global_position), str(exp_pos_b)])
		if absf(player.hp - exp_hp_b) > 0.01:
			failures.append("load B did not restore hunter health (%.1f vs %.1f)" % [player.hp, exp_hp_b])
		if absf(wrapf(player.yaw - exp_yaw_b, -PI, PI)) > 0.03 or absf(player.pitch - exp_pitch_b) > 0.03:
			failures.append("load B did not restore camera angles (yaw %.2f pitch %.2f)" % [player.yaw, player.pitch])
		if player.safe_position.distance_to(exp_safe_b) > 0.2:
			failures.append("load B did not restore safe ground")
		if not world.gate_unlocked:
			failures.append("load B did not reopen the doors of Chaythe")
		if world.gate_body_left == null or world.gate_body_right == null \
				or world.gate_body_left.collision_layer != 0 or world.gate_body_right.collision_layer != 0:
			failures.append("load B left the gate colliders blocking")
		if absf(world.gate_left.position.x - (world.gate_left_closed_x - 2.15)) > 0.05 \
				or absf(world.gate_right.position.x - (world.gate_right_closed_x + 2.15)) > 0.05:
			failures.append("load B did not slide the doors open (left %.2f right %.2f)" % [world.gate_left.position.x, world.gate_right.position.x])
		if not ghouls.is_empty():
			failures.append("load B left %d ghoul(s) in the world" % ghouls.size())
		if not player.targets.is_empty():
			failures.append("load B left stale lock-on targets")
		if _ending_started or (hud.ending_root != null and hud.ending_root.visible):
			failures.append("load B left the ending active")
		if audio._music_mode == "title":
			failures.append("title music kept playing after loading from the title screen")
		# Let physics settle: the doors stay open and no ghoul appears.
		await _wait_frames(6)
		if not ghouls.is_empty() or not world.gate_unlocked:
			failures.append("load B state drifted after a few frames")
		if player.global_position.distance_to(exp_pos_b) > 0.8:
			failures.append("hunter was not standing safely after load B (%s vs %s)" % [str(player.global_position), str(exp_pos_b)])

	# ---- 5. Continue loads the newest slot (Slot 02) from the title screen ---
	if world.gate_unlocked:
		world.lock_gate(true)
	_restore_ghouls([{"hp": 80.0, "pos": GHOUL_SPAWN, "yaw": 0.0}])
	if ghouls.size() == 1 and is_instance_valid(ghouls[0]):
		ghouls[0].passive = true
	player.teleport(SPAWN_POINT + Vector3(0.0, 0.15, 0.0), 0.0, HunterPlayer.CAM_PITCH)
	player.safe_position = SPAWN_POINT + Vector3(0.0, 0.15, 0.0)
	player.hp = 12.0
	player.health_changed.emit(player.hp, HunterPlayer.MAX_HP)
	await _wait_frames(2)
	menu.close()
	get_tree().paused = false
	menu.show_title()
	hud.visible = false
	audio.play_title_music()
	await get_tree().process_frame
	await get_tree().process_frame
	if menu._title_continue_btn.disabled:
		failures.append("Continue stayed disabled on the title screen with saves present")
	elif not menu._title_continue_btn.has_focus():
		failures.append("Continue did not take focus on the title screen when a save exists")
	if menu._title_continue_btn != null:
		menu._title_continue_btn.pressed.emit()
	if get_tree().paused or menu.view != GameMenu.View.HIDDEN or menu.visible or not menu.gameplay_active:
		failures.append("Continue did not close the title screen and resume play")
	if player.global_position.distance_to(exp_pos_b) > 0.45:
		failures.append("Continue did not load the newest slot's hunter position (%s vs %s)" % [str(player.global_position), str(exp_pos_b)])
	if absf(player.hp - exp_hp_b) > 0.01:
		failures.append("Continue did not load the newest slot's hunter health (%.1f vs %.1f)" % [player.hp, exp_hp_b])
	if not world.gate_unlocked or not ghouls.is_empty():
		failures.append("Continue did not load the newest slot's world state (gate=%s ghouls=%d)" % [str(world.gate_unlocked), ghouls.size()])
	if world.gate_body_left == null or world.gate_body_left.collision_layer != 0:
		failures.append("Continue left the gate colliders blocking")
	if audio._music_mode == "title":
		failures.append("title music kept playing after Continue")
	await _wait_frames(3)

	# ---- 6. Multiple save slots: create Slots 03..08 from the save panel and
	# verify the slot list scrolls, then overwrite the newest slot in place. ----
	await _send_key(KEY_TAB)
	if menu.view != GameMenu.View.PAUSE:
		failures.append("Tab did not open the pause menu for the multi-slot test")
	if menu._pause_save_btn != null:
		menu._pause_save_btn.pressed.emit()
	await get_tree().process_frame
	for i in range(6):
		if menu._slots_new_btn == null or menu._slots_new_btn.disabled:
			failures.append("NEW SAVE SLOT was disabled while creating Slots 03..08")
			break
		menu._slots_new_btn.pressed.emit()
		await get_tree().process_frame
	await _wait_frames(2)
	if SaveSystem.slot_count() != 8 or menu._slot_buttons.size() != 8:
		failures.append("multiple save slots were not created (count=%d rows=%d)" % [SaveSystem.slot_count(), menu._slot_buttons.size()])
	var vbar := menu._slots_scroll.get_v_scroll_bar()
	if vbar == null or vbar.max_value <= vbar.page + 1.0:
		failures.append("slot list did not overflow into a scrollbar with 8 slots (max %.1f page %.1f)" % [vbar.max_value if vbar != null else 0.0, vbar.page if vbar != null else 0.0])
	else:
		if menu._slots_scroll.scroll_vertical > 0:
			failures.append("slot list did not start at the top")
		menu._slots_scroll.scroll_vertical = int(vbar.max_value)
		await get_tree().process_frame
		if menu._slots_scroll.scroll_vertical <= 0:
			failures.append("save slot list did not scroll down with 8 slots")
		if vbar.value <= vbar.min_value:
			failures.append("save slot scrollbar thumb did not move")
	var newest_id := SaveSystem.latest_slot_id()
	var row_newest := _slot_button_for(newest_id)
	if row_newest == null:
		failures.append("newest slot row missing in Save Slots panel")
	else:
		row_newest.pressed.emit()
		await get_tree().process_frame
		if SaveSystem.slot_count() != 8:
			failures.append("overwriting a slot changed the slot count to %d" % SaveSystem.slot_count())
		if not menu._slots_status_label.text.contains("Slot %02d" % newest_id):
			failures.append("overwrite status did not name Slot %02d ('%s')" % [newest_id, menu._slots_status_label.text])

	# ---- 7. Title > Load Game shows all 8 slots in a scrollable list, and Back
	# returns to the title screen. ---------------------------------------------
	menu._slots_back_btn.pressed.emit()
	await get_tree().process_frame
	if menu.slots_open or not menu._pause_panel.visible or menu.view != GameMenu.View.PAUSE:
		failures.append("Back from the multi-slot save panel did not return to pause")
	menu._pause_resume_btn.pressed.emit()
	await get_tree().process_frame
	menu.close()
	get_tree().paused = false
	menu.show_title()
	hud.visible = false
	audio.play_title_music()
	await get_tree().process_frame
	await get_tree().process_frame
	if menu._title_load_btn == null or menu._title_load_btn.disabled:
		failures.append("title Load Game was disabled despite 8 save slots")
	elif menu._title_load_btn != null:
		menu._title_load_btn.pressed.emit()
	await _wait_frames(2)
	if not menu.slots_open or menu.slot_mode != GameMenu.SlotMode.LOAD or menu._slots_title.text != "LOAD GAME":
		failures.append("title Load Game did not reopen the Load Slots panel with 8 slots")
	if menu._slots_new_btn.visible:
		failures.append("Load Slots panel showed NEW SAVE SLOT with 8 slots")
	if menu._slot_buttons.size() != 8:
		failures.append("Load Slots panel listed %d rows instead of 8" % menu._slot_buttons.size())
	var lbar := menu._slots_scroll.get_v_scroll_bar()
	if lbar == null or lbar.max_value <= lbar.page + 1.0:
		failures.append("load slot list did not overflow into a scrollbar with 8 slots (max %.1f page %.1f)" % [lbar.max_value if lbar != null else 0.0, lbar.page if lbar != null else 0.0])
	else:
		menu._slots_scroll.scroll_vertical = int(lbar.max_value)
		await get_tree().process_frame
		if menu._slots_scroll.scroll_vertical <= 0:
			failures.append("load slot list did not scroll down with 8 slots")
		if lbar.value <= lbar.min_value:
			failures.append("load slot scrollbar thumb did not move")
	# Tab backs out of the title slot list without leaving the title screen.
	await _send_key(KEY_TAB)
	if menu.slots_open or not menu._title_panel.visible or menu.view != GameMenu.View.TITLE or not get_tree().paused:
		failures.append("Tab did not close the Load Slots panel back to the title screen")

	# ---- 8. Corrupt save file: Continue and Load disable, loading reports an
	# error, and a missing slot id leaves the menu up. ------------------------
	SaveSystem.delete_all()
	var bad := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.WRITE)
	if bad != null:
		bad.store_string("[meta]\nversion=999\n")
		bad.close()
	menu.refresh_save_state()
	if not menu._title_continue_btn.disabled or not menu._title_load_btn.disabled:
		failures.append("Continue / Load stayed enabled with a corrupt save file")
	if menu._title_load_btn != null:
		menu._title_load_btn.pressed.emit()
	await get_tree().process_frame
	if menu.slots_open or not menu._title_panel.visible:
		failures.append("Load Slots opened with a corrupt save file")
	menu._title_continue_pressed()
	await get_tree().process_frame
	if menu.view != GameMenu.View.TITLE or not get_tree().paused:
		failures.append("Continue left the title screen with a corrupt save file")
	_on_menu_load_requested(999)
	if menu.view != GameMenu.View.TITLE or not get_tree().paused or not menu._slots_status_label.text.to_lower().contains("no valid"):
		failures.append("loading a missing slot did not report an error and stay on the title")

	# ---- 9. Version-1 single-slot saves carry over as Slot 01 and upgrade on
	# the next write. -----------------------------------------------------------
	SaveSystem.delete_all()
	var legacy := ConfigFile.new()
	legacy.set_value("meta", "version", 1)
	legacy.set_value("meta", "saved_at_text", "2026-01-01 00:00:00")
	legacy.set_value("meta", "saved_at_unix", 1.0)
	legacy.set_value("meta", "summary", "Legacy journey")
	legacy.set_value("game", "state", {"player_hp": 50.0})
	if legacy.save(SaveSystem.SAVE_PATH) == OK:
		var legacy_slots := SaveSystem.list_slots()
		if legacy_slots.size() != 1 or int(legacy_slots[0].get("id", 0)) != 1 or str(legacy_slots[0].get("summary", "")) != "Legacy journey":
			failures.append("legacy single-slot save was not read as Slot 01")
		elif SaveSystem.create_slot({"player_hp": 77.0}, "Fresh journey") != 2:
			failures.append("a slot created after a legacy save was not Slot 02")
		else:
			var upgraded := ConfigFile.new()
			if upgraded.load(SaveSystem.SAVE_PATH) != OK or int(upgraded.get_value("meta", "version", 0)) != SaveSystem.SAVE_VERSION:
				failures.append("legacy save file was not upgraded to the multi-slot format")
	else:
		failures.append("test could not write the legacy save fixture")

	_restore_test_save(had_save, backup)
	if failures.is_empty():
		print("[savetest] PASS - main menu: NEW GAME, Continue disabled without saves and loading the newest slot, Load Slots scrollable; pause: Save Game > NEW SAVE SLOT creates Slots 01/02, overwriting keeps count; mid-fight snapshot and open-gate snapshot restored from pause and title; Options has no save controls; 8 slots scroll; corrupt/legacy save handling verified")
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[savetest] FAIL - ", f)
		await _quit_clean(1)

# ---------------------------------------------------------------------------
# Menu screenshot director (`-- --menushots=<dir>`). Renders the title screen
# (empty and with saves), options, Tab pause menu, pause options, and the
# scrollable Save / Load slot panels for visual QA. Backs up and restores the
# player's own save file around the temporary slots it creates for the shots.
# ---------------------------------------------------------------------------

func _run_menushots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	menu.enabled = true
	player.set_mouse_captured(false)
	player.input_locked = true
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(8)

	var settings_backup := _backup_file_bytes(GameSettings.SETTINGS_PATH)
	var had_save := FileAccess.file_exists(SaveSystem.SAVE_PATH)
	var backup := PackedByteArray()
	if had_save:
		var rf := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.READ)
		if rf != null:
			backup = rf.get_buffer(rf.get_length())
			rf.close()
	SaveSystem.delete_all()

	menu.show_title()
	hud.visible = false
	audio.play_title_music()
	await get_tree().create_timer(1.0).timeout
	await _save_shot(dir, "50_menu_title")

	menu._title_options_btn.pressed.emit()
	await _wait_frames(4)
	await _save_shot(dir, "51_menu_title_options")
	menu._tab_buttons["display"].pressed.emit()
	await _wait_frames(3)
	await _save_shot(dir, "51b_menu_title_display")
	menu._display_toggle_btn.pressed.emit()
	await _wait_frames(3)
	await _save_shot(dir, "51c_menu_title_display_toggled")
	menu._display_toggle_btn.pressed.emit()
	await _wait_frames(2)
	menu._tab_buttons["controls"].pressed.emit()
	await _wait_frames(3)
	await _save_shot(dir, "51d_menu_title_controls")
	menu._tab_buttons["audio"].pressed.emit()
	await _wait_frames(2)
	menu._options_back_btn.pressed.emit()
	await _wait_frames(2)

	# Start a NEW GAME, skip the opening card and open the pause menu over the world.
	menu._title_new_btn.pressed.emit()
	await _wait_frames(4)
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await get_tree().create_timer(0.8).timeout
	menu.open_pause()
	await _wait_frames(4)
	await _save_shot(dir, "52_menu_pause")

	menu._pause_options_btn.pressed.emit()
	await _wait_frames(4)
	await _save_shot(dir, "53_menu_pause_options")
	menu._options_back_btn.pressed.emit()
	await _wait_frames(2)

	# Save menu with an empty slot list, then with six slots (scrollable).
	menu._pause_save_btn.pressed.emit()
	await _wait_frames(4)
	await _save_shot(dir, "54_menu_save_slots")
	for i in range(6):
		if menu._slots_new_btn != null and not menu._slots_new_btn.disabled:
			menu._slots_new_btn.pressed.emit()
	await get_tree().process_frame
	await _wait_frames(3)
	menu._slots_scroll.scroll_vertical = 0
	await _wait_frames(2)
	await _save_shot(dir, "55_menu_save_slots_populated")
	var vbar := menu._slots_scroll.get_v_scroll_bar()
	if vbar != null:
		menu._slots_scroll.scroll_vertical = int(vbar.max_value)
	await _wait_frames(3)
	await _save_shot(dir, "56_menu_save_slots_scrolled")
	menu._slots_back_btn.pressed.emit()
	await _wait_frames(2)

	# Title screen again, now with saves: Continue / Load enabled and the
	# scrollable Load Slots panel populated.
	menu.close()
	get_tree().paused = false
	menu.show_title()
	hud.visible = false
	audio.play_title_music()
	await _wait_frames(5)
	await _save_shot(dir, "57_menu_title_with_saves")
	menu._title_load_btn.pressed.emit()
	await _wait_frames(4)
	await _save_shot(dir, "58_menu_load_slots")

	menu.close()
	get_tree().paused = false
	_restore_test_save(had_save, backup)
	_restore_file_bytes(GameSettings.SETTINGS_PATH, settings_backup)
	await _wait_frames(3)
	print("[menushots] done")
	await _quit_clean(0)
