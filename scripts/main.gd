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
var _capture_mode := false

const GHOUL_SPAWN := Vector3(0.0, 0.07, -27.3)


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
		or user_args.has("--walktest") or user_args.has("--combattest") or user_args.has("--menutest")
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
	var actions := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT],
		"dodge": [KEY_SHIFT],
		"jump": [KEY_SPACE],
	}
	for action in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in actions[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _spawn_ghouls() -> void:
	enemies_root = Node3D.new()
	enemies_root.name = "Enemies"
	add_child(enemies_root)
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
	player.targets = ghouls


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


func _on_player_dodged(world_pos: Vector3) -> void:
	if is_instance_valid(audio):
		audio.play_dodge(world_pos)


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
		hud.show_ending()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_R and _ending_started and not _capture_mode:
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

	# ---- 1. Lock-on acquires the ghoul and swings the camera onto it --------
	ghoul.player = player
	ghoul.passive = true  # keep the ghoul still while we frame it
	player.restore_full_health()
	player.input_locked = false
	ghoul.reset_enemy()
	player.teleport(Vector3(0.0, bridge_y, -23.3), 0.0, -0.10)
	player.safe_position = Vector3(0.0, bridge_y, -23.3)
	await _wait_frames(6)
	player.yaw = 0.9  # deliberately off-target
	player.pitch = 0.0
	player.request_lock_toggle()
	if player.lock_target != ghoul:
		failures.append("MMB lock-on did not acquire the bridge ghoul")
	for i in range(80):
		await get_tree().physics_frame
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
		print("[combattest] PASS - lock-on acquired (yaw err %.3f rad); ghoul hit hunter for %.0f; dodge i-frames negated a blow; roll->sprint instant (%.2fs at %.1f m/s); chain %s dealt %s, spawned %d numbers, %d swing + %d impact sfx, combat score active, felled the ghoul and reached its death pose" % [yaw_err, hp_lost, roll_t, exit_speed, str(player.attack_log), str(damages), nums_after - nums_before, swings_heard, impacts_heard])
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


func _run_menutest() -> void:
	var failures: Array[String] = []
	menu.enabled = true
	player.set_mouse_captured(false)
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(6)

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

	# ---- 3. Title options: sliders drive the buses in dB --------------------
	var ui_before: int = audio.ui_play_log.size()
	menu._title_options_btn.pressed.emit()
	await get_tree().process_frame
	if not menu.options_open or not menu._options_panel.visible or menu._title_panel.visible:
		failures.append("title Options did not open the options panel")
	for bus_name in ["Master", "Sound", "Music"]:
		if not menu._sliders.has(bus_name):
			failures.append("options has no %s volume slider" % bus_name)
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
	# Back out to the title panel.
	menu._options_back_btn.pressed.emit()
	await get_tree().process_frame
	if menu.options_open or not menu._title_panel.visible:
		failures.append("Back did not return from title options to the title screen")

	# ---- 4. Enter the game from the title screen ----------------------------
	menu._title_begin_btn.pressed.emit()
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

	# ---- 6. Tab opens the pause menu (real key event) and freezes the world -
	var pos_before := player.global_position
	await _send_key(KEY_TAB)
	if menu.view != GameMenu.View.PAUSE or not menu.visible or not menu._pause_panel.visible:
		failures.append("Tab did not open the pause menu")
	if not get_tree().paused:
		failures.append("pause menu did not pause the scene tree")
	if not menu._pause_resume_btn.has_focus():
		failures.append("pause menu did not put focus on Resume (GUI focus stole Tab?)")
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

	if failures.is_empty():
		print("[menutest] PASS - title/pause/options flow ok; Master/Sound/Music sliders drive the buses in dB and persist; ui hover + confirm sfx and %d walk footsteps played; pause freezes the world; exit-to-menu and quit signals fired" % steps_heard)
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[menutest] FAIL - ", f)
		await _quit_clean(1)


# ---------------------------------------------------------------------------
# Menu screenshot director (`-- --menushots=<dir>`). Renders the title screen,
# title options, Tab pause menu and pause options for visual QA.
# ---------------------------------------------------------------------------

func _run_menushots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	menu.enabled = true
	player.set_mouse_captured(false)
	player.input_locked = true
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(8)

	menu.show_title()
	hud.visible = false
	audio.play_title_music()
	await get_tree().create_timer(1.0).timeout
	await _save_shot(dir, "50_menu_title")

	menu._title_options_btn.pressed.emit()
	await _wait_frames(4)
	await _save_shot(dir, "51_menu_title_options")
	menu._options_back_btn.pressed.emit()
	await _wait_frames(2)

	# Enter the game, skip the opening card and open the pause menu over the world.
	menu._title_begin_btn.pressed.emit()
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

	menu.close()
	get_tree().paused = false
	await _wait_frames(3)
	print("[menushots] done")
	await _quit_clean(0)
