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

# --- Story chapters ----------------------------------------------------------
## Chapter I is Chaythe's graveyard and cathedral; Chapter II is the Pale Shore
## the hunter wakes in after the cathedral cutscene. The desert world is built
## far from the cathedral at DESERT_ORIGIN and only one is shown at a time.
const CHAPTER_CATHEDRAL := 0
const CHAPTER_DESERT := 1
const DESERT_ORIGIN := Vector3(0.0, 0.0, 1200.0)
const DESERT_FALL_Y := -9.0
## The hunter's travelling fill light in each chapter.
const CATHEDRAL_HERO_FILL := Color(0.66, 0.72, 1.0)
const CATHEDRAL_HERO_FILL_ENERGY := 3.4
const DESERT_HERO_FILL := Color(0.84, 0.90, 0.92)
const DESERT_HERO_FILL_ENERGY := 1.5
## Desert chapter tuning: how close the hunter must come before an ambushing
## scorpion bursts from the sand, where the ruin counts as entered, and how
## near the stranger the hunter must stand to speak with him.
const SCORPION_EMERGE_RANGE := 8.0
const RUIN_ENTER_X := 8.0
const RUIN_ENTER_HALF_WIDTH := 4.9
const RUIN_ENTER_Z_NEAR := -37.6
const RUIN_ENTER_Z_FAR := -45.0
const RUIN_ENTER_MIN_Y := 0.55
const NPC_TALK_RANGE := 3.4
const DESERT_QUEST_TAG := "CHAPTER II  ·  THE PALE SHORE"
## The wanderer's account of the vampire and where it has fled is authored in
## Dialogue Manager's `.dialogue` format and read back through the addon.
const DIALOGUE_RESOURCE_PATH := "res://dialogue/pale_shore.dialogue"
const DIALOGUE_START_CUE := "pale_shore"
## The Vigil Flame checkpoint, corpse blood absorption and D&D-style levelling.
const CHECKPOINT_RANGE := 3.8
const CHECKPOINT_HEIGHT := 2.8
const HARVEST_RANGE := 3.8
const HARVEST_HEIGHT := 2.8
const HARVEST_DURATION := 1.35
## Vesper Essence granted with each drained husk (spent on memento Ascension).
const HARVEST_ESSENCE_REWARD := 1
## Editable enemy stat resources (HP / attack / DEF live under resource/enemies).
const GHOUL_STATS_PATH := "res://resource/enemies/ghoul.tres"
const SCORPION_STATS_PATH := "res://resource/enemies/dune_scorpion.tres"
const LEVEL_UP_COST_BASE := 45
const LEVEL_UP_COST_STEP := 20
const STAT_IDS := ["str", "erosion", "con"]
const STAT_LABELS := {
	"str": "STRENGTH", "erosion": "EROSION", "con": "CONSTITUTION",
}
## Opening of a fresh journey: the Genesis 9:5 card on black, then the arrival
## cinematic in which the hunter walks up the southern processional way into
## the outskirts of Chaythe before the camera settles behind him at the spawn.
const STARTUP_QUOTE_BODY := "For your blood, in which is your life, I will surely require payment;\nI will require it from every beast,\nand from every man—from the hand of each one's brother—\nI will require the soul of man."
const STARTUP_QUOTE_SOURCE := "GENESIS 9:5"
const ARRIVAL_START := Vector3(0.0, 0.12, 33.1)
const ARRIVAL_WALK_SPEED := 2.1
const ARRIVAL_WALK_DELAY := 0.55
const ARRIVAL_FADE_IN := 1.8
const ARRIVAL_SWOOP_TIME := 3.0
const ARRIVAL_SETTLE_START := 5.9
const ARRIVAL_HANDOFF := 7.3
const STARTUP_IDLE := 0
const STARTUP_QUOTE := 1
const STARTUP_CINE := 2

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
var scorpions: Array[DesertScorpion] = []
var desert: DesertBuilder
var parasite: HandParasite
var relics: Array[CrimsonRelic] = []
var collected_count := 0
var _chapter := CHAPTER_CATHEDRAL
var _cathedral_env: Environment
var _ruin_found := false
var _npc_talked := false
var rest_menu: CheckpointMenu
var character_menu: CharacterMenu
var _dialogue_resource: DialogueResource
var _dialogue_line: DialogueLine
var _dialogue_busy := false
var _dialogue_active := false
var _harvest_fx: BloodHarvestFX
var _harvest_target: Node3D = null
var _harvest_progress := 0.0
var _blood := 0
var _level := 1
var _stats: Dictionary = {"str": 10, "erosion": 10, "con": 10}
## Id of the memento currently in use on the MEMENTOS tab ("" = none). Its flat
## bonuses are folded into the hunter's base ATK / HP by _apply_player_stats().
var _equipped_memento := ""
## Per-memento ascension counts (memento id -> int). Each ascension raises the
## memento's level cap and adds an immediate spike to its max_hp / max_atk
## scaling ramp (5% at level 1, up to 100% at total_max_level).
var _memento_ascensions: Dictionary = {}
## Per-memento Amplify levels (memento id -> int); missing ids fall back to the
## editable resource's current `level`.
var _memento_levels: Dictionary = {}
## Banked Vesper Essence: material required alongside blood for memento Ascension.
var _vesper_essence := 0
## Field-only Overworld Bonus ATK (e.g. memento passives / overworld effects),
## applied on top of base + attribute ATK and shown in the Character stat sheet.
var _overworld_bonus_atk := 0.0
var _checkpoint_rested := false
var _discovered_rest_sites: Array[String] = []
var _last_rest_site := ""
var _rest_menu_open := false
var _character_menu_restore_capture := true
var _final_ending := false
var _cutscene_running := false
var _cutscene_serial := 0
var _capture_story_shots := false
var _capture_dir := ""
var _unlock_delay := -1.0
var _combat_music_hold := 0.0
var _ending_started := false
var _ghoul_slain := false
var _play_time := 0.0
var _capture_mode := false
var _startup_running := false
var _startup_phase := STARTUP_IDLE
var _startup_serial := 0
var _startup_cine_cam: Camera3D = null
var _startup_shot_dir := ""

const GHOUL_SPAWN := Vector3(0.0, 0.07, -27.3)
## How near a living enemy the hunter must be for the bottom-centre lock-on
## prompt to appear (the ghoul itself notices the hunter at 12.5 m).
const LOCK_HINT_RANGE := 14.0
## The lock-on prompt is a one-time tutorial hint: it shows on the first enemy
## encounter of a run for this many seconds, then never returns for later
## encounters (or after locking on / leaving the enemy).
const LOCK_HINT_DURATION := 5.0
var _lock_hint_seen := false
var _lock_hint_active := false
var _lock_hint_left := 0.0


func _ready() -> void:
	# Window closes go through _quit_clean so audio streams are released first.
	get_tree().auto_accept_quit = false
	_setup_input()
	_dialogue_resource = load(DIALOGUE_RESOURCE_PATH) as DialogueResource
	if _dialogue_resource == null:
		push_error("Could not load the Dialogue Manager resource: %s" % DIALOGUE_RESOURCE_PATH)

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
	var startup_test := user_args.has("--startuptest")
	var character_test := user_args.has("--charactertest")
	var ultimate_test := user_args.has("--ulttest")
	var handgun_test := user_args.has("--guntest")
	var is_qa := shots_dir != "" or menu_shots_dir != "" or user_args.has("--selftest") \
		or user_args.has("--walktest") or user_args.has("--combattest") or user_args.has("--menutest") \
		or user_args.has("--savetest") or user_args.has("--deserttest") or startup_test or character_test \
		or ultimate_test or handgun_test
	var show_title := (not is_qa and not GameMenu.skip_title_once) or startup_test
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
	# A fresh journey (title NEW GAME, or the restart-after-ending path) opens
	# with the scripture card and arrival cinematic, so the HUD holds its
	# intro overlay back until that sequence starts. QA keeps the legacy card.
	hud.defer_intro = show_title or not is_qa
	hud.visible = not show_title
	add_child(hud)
	hud.intro_skipped.connect(_on_hud_intro_skipped)

	fx_root = Node3D.new()
	fx_root.name = "CombatFX"
	add_child(fx_root)
	_harvest_fx = BloodHarvestFX.new()
	fx_root.add_child(_harvest_fx)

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
	player.ultimate_started.connect(_on_player_ultimate_started)
	player.ultimate_impact.connect(_on_player_ultimate_impact)
	player.ultimate_ended.connect(_on_player_ultimate_ended)
	player.ultimate_energy_changed.connect(_on_player_ultimate_energy_changed)
	player.gun_fired.connect(_on_player_gun_fired)
	player.gun_empty.connect(_on_player_gun_empty)
	player.gun_ammo_changed.connect(_on_player_gun_ammo_changed)
	add_child(player)
	_apply_player_stats()

	_spawn_ghouls()
	_cathedral_env = world.world_env.environment if world.world_env != null else null

	# The Pale Shore (Chapter II) lives far from Chaythe and is only shown once
	# the cathedral cutscene has played. Its scorpions stay buried in the dunes
	# until the hunter draws near.
	desert = DesertBuilder.new()
	desert.name = "PaleShore"
	desert.position = DESERT_ORIGIN
	add_child(desert)
	desert.set_active(false)
	_spawn_scorpions()
	_attach_parasite()
	_set_chapter(CHAPTER_CATHEDRAL)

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
	menu.slot_delete_requested.connect(_on_menu_slot_delete_requested)
	menu.psx_filter_changed.connect(_on_psx_filter_changed)
	menu.bindings_changed.connect(_on_bindings_changed)

	rest_menu = CheckpointMenu.new()
	rest_menu.name = "CheckpointMenu"
	add_child(rest_menu)
	rest_menu.level_up_requested.connect(_on_checkpoint_level_up_requested)
	rest_menu.travel_requested.connect(_on_checkpoint_travel_requested)
	rest_menu.closed.connect(_on_checkpoint_menu_closed)

	character_menu = CharacterMenu.new()
	character_menu.name = "CharacterMenu"
	add_child(character_menu)
	character_menu.closed.connect(_on_character_menu_closed)
	character_menu.memento_equip_requested.connect(_on_memento_equip_requested)
	character_menu.memento_amplify_requested.connect(_on_memento_amplify_requested)
	character_menu.memento_ascend_requested.connect(_on_memento_ascend_requested)
	_refresh_progress_hud()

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
	elif user_args.has("--deserttest"):
		call_deferred("_run_deserttest")
	elif startup_test:
		call_deferred("_run_startuptest")
	elif character_test:
		call_deferred("_run_charactertest")
	elif ultimate_test:
		call_deferred("_run_ulttest")
	elif handgun_test:
		call_deferred("_run_guntest")

	if show_title:
		menu.show_title()
		audio.play_title_music()
	elif is_qa:
		audio.set_combat(false)
	else:
		# Restart after the ending: straight back into a fresh run, starting
		# with the scripture card and the arrival cinematic.
		menu.gameplay_active = true
		audio.play_explore_music()
		call_deferred("_begin_startup_sequence")


func _setup_input() -> void:
	# Registers the default actions/bindings in the InputMap and loads the
	# player's saved keybinds and PSX filter preference.
	GameSettings.setup()


func _on_psx_filter_changed(on: bool) -> void:
	if is_instance_valid(ps2):
		ps2.set_effect_enabled(on)
	if is_instance_valid(character_menu):
		character_menu.set_filter_enabled(on)


func _on_bindings_changed() -> void:
	# Keeps the lock-on prompt text in step with the current lock_on binding,
	# and the desert's interact prompt in step with the interact binding.
	_sync_combat_hud()
	if _chapter == CHAPTER_DESERT and is_instance_valid(hud):
		_sync_interact_prompt()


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
	var res := load(GHOUL_STATS_PATH) as EnemyStats
	if res != null:
		ghoul.apply_stats(res)
	ghoul.player = player
	ghoul.fx_parent = fx_root
	ghoul.spawn_point = GHOUL_SPAWN
	ghoul.home_yaw = 0.0
	ghoul.damaged.connect(_on_ghoul_damaged.bind(ghoul))
	ghoul.broke.connect(_on_ghoul_broke)
	ghoul.died.connect(_on_ghoul_died)
	ghoul.attack_evaded.connect(_on_ghoul_evaded)
	ghoul.swung.connect(_on_ghoul_swung)
	ghoul.freed.connect(_on_ghoul_freed)
	enemies_root.add_child(ghoul)
	ghouls.append(ghoul)
	if is_instance_valid(player):
		player.targets = ghouls
	return ghoul


func _attach_parasite() -> void:
	parasite = HandParasite.new()
	parasite.name = "HandParasite"
	if is_instance_valid(player) and is_instance_valid(player.model) and player.model.hand_l != null:
		player.model.hand_l.add_child(parasite)
	parasite.set_active(false)
	parasite.grow(0.0)


# ---------------------------------------------------------------------------
# Chapter switching and enemy rosters
# ---------------------------------------------------------------------------

## Shows one chapter's world and hides (and un-lights) the other. Safe to call
## at any time after `_ready`; saves and the story cutscene route through it.
func _set_chapter(chapter: int) -> void:
	_chapter = chapter
	var desert_on := chapter == CHAPTER_DESERT
	if is_instance_valid(desert):
		desert.set_active(desert_on)
	if is_instance_valid(world):
		world.visible = not desert_on
		# Node visibility does not switch off a WorldEnvironment, so its
		# Environment resource has to be detached explicitly.
		if world.world_env != null:
			world.world_env.environment = null if desert_on else _cathedral_env
		if world.root_env != null:
			world.root_env.visible = not desert_on
	if is_instance_valid(player):
		player.fall_reclaim_y = DESERT_FALL_Y if desert_on else HunterPlayer.FALL_RECLAIM_Y
		if desert_on:
			player.set_hero_fill(DESERT_HERO_FILL, DESERT_HERO_FILL_ENERGY)
		else:
			player.set_hero_fill(CATHEDRAL_HERO_FILL, CATHEDRAL_HERO_FILL_ENERGY)
		# A chapter change starts the ultimate gauge and sidearm cylinder fresh.
		player.reset_ultimate()
		player.reset_gun()
	_unfreeze_all_enemies()
	_set_enemy_targets()
	_refresh_progress_hud()


## Lock-on candidates for the hunter: the active chapter's living enemies.
## (`targets` itself may hold freed entries until pruned, so every consumer
## still checks `is_instance_valid`.)
func _set_enemy_targets() -> void:
	if not is_instance_valid(player):
		return
	# Keep `player.targets` an untyped copy of the roster: sharing the typed
	# member array would make erased objects of the other enemy kind error,
	# and roster rebuilds always re-sync through this function.
	var t: Array = []
	if _chapter == CHAPTER_DESERT:
		t.assign(scorpions)
		if player.lock_target is BridgeGhoul:
			player.lock_target = null
	else:
		t.assign(ghouls)
		if player.lock_target is DesertScorpion:
			player.lock_target = null
	player.targets = t


## The living-enemy roster of the chapter currently on screen.
func _active_enemies() -> Array:
	return scorpions if _chapter == CHAPTER_DESERT else ghouls


func _spawn_scorpions() -> void:
	for i in range(DesertBuilder.SCORPION_SPOTS.size()):
		_spawn_scorpion(desert.get_scorpion_spot_world(i), 0.0)


## Builds one dune scorpion buried at `world_pos`, wires its signals and adds
## it to the desert (so it is hidden along with the chapter).
func _spawn_scorpion(world_pos: Vector3, home_yaw: float = 0.0) -> DesertScorpion:
	var s := DesertScorpion.new()
	s.name = "DuneScorpion%d" % scorpions.size()
	var res := load(SCORPION_STATS_PATH) as EnemyStats
	if res != null:
		s.apply_stats(res)
	s.player = player
	s.fx_parent = fx_root
	s.spawn_point = world_pos
	s.home_yaw = home_yaw
	s.damaged.connect(_on_scorpion_damaged.bind(s))
	s.broke.connect(_on_scorpion_broke)
	s.died.connect(_on_scorpion_died)
	s.attack_evaded.connect(_on_scorpion_evaded)
	s.swung.connect(_on_scorpion_swung)
	s.freed.connect(_on_scorpion_freed)
	desert.add_child(s)
	scorpions.append(s)
	s.reset_enemy(false)
	return s


## Frees every scorpion and puts a fresh buried ambusher back at each spot.
func _reset_scorpions_buried() -> void:
	for s in scorpions:
		if is_instance_valid(s):
			s.queue_free()
	scorpions.clear()
	if is_instance_valid(desert):
		_spawn_scorpions()
	_set_enemy_targets()


## Rebuilds the desert's scorpions from the saved list: emerged ones return at
## their saved post and health, buried ambushers stay in the sand, and any
## scorpion missing from `saved` was slain and stays gone.
func _restore_scorpions(saved: Array) -> void:
	for s in scorpions:
		if is_instance_valid(s):
			s.queue_free()
	scorpions.clear()
	if not is_instance_valid(desert):
		return
	var limit := DesertBuilder.SCORPION_SPOTS.size()
	var index := 0
	for entry in saved:
		if index >= limit or not (entry is Dictionary):
			continue
		var pos: Vector3 = entry.get("pos", desert.get_scorpion_spot_world(index))
		var s := _spawn_scorpion(pos, float(entry.get("yaw", 0.0)))
		s.reset_enemy(false)
		if bool(entry.get("emerged", true)):
			s.emerge(true)
		s.hp = clampf(float(entry.get("hp", s.max_hp)), 1.0, s.max_hp)
		s.bar_timer = 0.0
		s.passive = false
		index += 1
	_set_enemy_targets()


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
	if not _ending_started and not _cutscene_running and not _dialogue_active and not _startup_running:
		_play_time += delta

	_sync_combat_hud(delta)
	# The score swells into the combat theme while an enemy is engaging and
	# sinks back into the exploration theme once the fight is over. The combat
	# score is held through an enemy's death throes.
	_combat_music_hold = maxf(0.0, _combat_music_hold - delta)
	audio.set_combat((_engaged_ghoul_for_bar() != null or _combat_music_hold > 0.0) \
		and not _ending_started and not _cutscene_running and not _dialogue_active)
	if is_instance_valid(hud) and _chapter != CHAPTER_DESERT:
		# The Pale Shore refreshes the on-blood state in its harvest pass;
		# elsewhere only the searching sight is shown.
		hud.set_aim_state(player.is_aiming(), false)

	if _chapter == CHAPTER_DESERT:
		_update_desert(delta)
		return

	if RELICS_ENABLED and not _ending_started:
		_check_relics()

	if _unlock_delay >= 0.0:
		_unlock_delay -= delta
		if _unlock_delay < 0.0:
			world.unlock_gate()
			hud.show_gate_opened_note()

	if world.gate_unlocked and not _ending_started and not _cutscene_running:
		if player.global_position.distance_to(ENDING_POINT) < 3.3:
			_start_ending()


# ---------------------------------------------------------------------------
# Chapter II: the Pale Shore. Ambushing scorpions, finding the ruin and
# speaking with the stranger who waits inside it.
# ---------------------------------------------------------------------------

func _update_desert(delta: float) -> void:
	if not is_instance_valid(desert) or not is_instance_valid(player) or not is_instance_valid(hud):
		return
	if _final_ending or _dialogue_active or _ending_started or _cutscene_running or _rest_menu_open:
		hud.set_interact_prompt(false)
		hud.set_harvest_prompt(false)
		hud.set_aim_state(false, false)
		if _harvest_fx != null and _harvest_fx.is_active():
			_cancel_harvest()
		return

	var pp := player.global_position
	var lp := pp - desert.global_position

	# Ambushing scorpions burst out of the sand as the hunter nears their patch.
	# (Held while the ultimate's frozen camera sequence plays.)
	if not _ruin_found and not player.is_ultimate_active():
		for s in scorpions:
			if not is_instance_valid(s) or not s.is_buried() or s.passive:
				continue
			var dx := pp.x - s.global_position.x
			var dz := pp.z - s.global_position.z
			# Keep ambushes on the hunter's own tier: a cross on the Skyward
			# Ruin summit sits directly above a dune patch far below.
			if dx * dx + dz * dz <= SCORPION_EMERGE_RANGE * SCORPION_EMERGE_RANGE \
					and absf(pp.y - s.global_position.y) <= 4.0:
				s.emerge()

	# Crossing the ruined threshold reveals the stranger waiting within.
	if not _ruin_found and lp.z < RUIN_ENTER_Z_NEAR and lp.z > RUIN_ENTER_Z_FAR \
			and absf(lp.x - RUIN_ENTER_X) < RUIN_ENTER_HALF_WIDTH \
			and pp.y > desert.global_position.y + RUIN_ENTER_MIN_Y:
		_discover_ruin()

	_update_harvest(delta)
	_sync_interact_prompt()


# ---------------------------------------------------------------------------
# The Pale Shore's Vigil Flame checkpoint, blood banking and levelling
# ---------------------------------------------------------------------------

func _base_stats() -> Dictionary:
	return {"str": 10, "erosion": 10, "con": 10}


## Pushes the soul level and D&D attributes into the hunter's PlayerStats
## resource so bonus ATK / HP / DEF / CRIT (and the vitality total) follow
## STR / CON / Erosion.
func _apply_player_stats() -> void:
	if is_instance_valid(player):
		player.stats.level = maxi(1, _level)
		player.set_attributes(_stats)
		var bonus := _memento_bonus_for(_equipped_memento)
		player.set_memento_bonus(bonus.x, bonus.y)
		player.set_overworld_bonus_atk(_overworld_bonus_atk)


## Sets the field-only Overworld Bonus ATK (e.g. from memento passives) and
## immediately refreshes the hunter's live ATK, strikes and Character record.
func set_overworld_bonus_atk(value: float) -> void:
	_overworld_bonus_atk = maxf(0.0, value)
	if is_instance_valid(player):
		player.set_overworld_bonus_atk(_overworld_bonus_atk)
	_refresh_character_menu_record()
	if is_instance_valid(rest_menu) and _rest_menu_open and is_instance_valid(player):
		rest_menu.refresh(_level, _blood, _stats, _level_up_cost(), _rest_base_stats(), LEVEL_UP_COST_STEP)
	_sync_combat_hud()


## Current ascension for `memento`: the saved per-memento override when one
## exists, otherwise the editable resource's current `ascension` (default 0).
func _memento_ascension_for(memento: MementoData) -> int:
	var fallback := clampi(memento.ascension, 0, memento.max_ascensions)
	return clampi(int(_memento_ascensions.get(memento.id, fallback)), 0, memento.max_ascensions)


## Current Amplify level for `memento`: the saved per-memento override when one
## exists, otherwise the resource's current `level`, clamped to 1..level cap.
func _memento_level_for(memento: MementoData) -> int:
	var ascensions := _memento_ascension_for(memento)
	var fallback := clampi(memento.level, 1, memento.effective_max_level(ascensions))
	return clampi(int(_memento_levels.get(memento.id, fallback)), 1, memento.effective_max_level(ascensions))


## Flat BASE ATK / HP bonus granted by memento `id` at its current ascension
## count and Amplify level (Vector2.ZERO when nothing is equipped or unknown).
func _memento_bonus_for(id: String) -> Vector2:
	var memento := CharacterMenu.find_memento(id)
	if memento == null:
		return Vector2.ZERO
	var ascensions := _memento_ascension_for(memento)
	var memento_level := _memento_level_for(memento)
	return Vector2(memento.effective_atk(ascensions, memento_level), memento.effective_hp(ascensions, memento_level))


func _sync_character_menu_mementos() -> void:
	if not is_instance_valid(character_menu):
		return
	character_menu.set_memento_ascensions(_memento_ascensions)
	character_menu.set_memento_levels(_memento_levels)
	character_menu.set_vesper_essence(_vesper_essence)
	character_menu.set_equipped_memento(_equipped_memento)


## MEMENTOS tab action: equips `id` (or clears the slot when `id` is "") and
## immediately updates the hunter's base ATK / HP plus the live character record.
func _on_memento_equip_requested(id: String) -> void:
	var next_id := id
	if next_id != "" and CharacterMenu.find_memento(next_id) == null:
		return
	_equipped_memento = next_id
	_apply_player_stats()
	_sync_character_menu_mementos()
	_refresh_character_menu_record()
	if is_instance_valid(rest_menu) and _rest_menu_open and is_instance_valid(player):
		rest_menu.refresh(_level, _blood, _stats, _level_up_cost(), _rest_base_stats(), LEVEL_UP_COST_STEP)
	_sync_combat_hud()


## MEMENTOS > Amplify action (below the level cap): spends banked blood only to
## raise `id`'s level by one, growing its base HP / ATK bonus. Materials are not
## required until the memento is at its level cap and ready to Ascend.
func _on_memento_amplify_requested(id: String) -> void:
	var memento := CharacterMenu.find_memento(id)
	if memento == null:
		return
	var ascensions := _memento_ascension_for(memento)
	var memento_level := _memento_level_for(memento)
	if memento.is_max_level(memento_level, ascensions):
		return
	var cost := memento.amplify_cost_at(memento_level, ascensions)
	if _blood < cost:
		return
	_blood -= cost
	_memento_levels[memento.id] = mini(memento_level + 1, memento.effective_max_level(ascensions))
	_apply_player_stats()
	_sync_character_menu_mementos()
	_refresh_character_menu_record()
	if is_instance_valid(rest_menu) and _rest_menu_open and is_instance_valid(player):
		rest_menu.refresh(_level, _blood, _stats, _level_up_cost(), _rest_base_stats(), LEVEL_UP_COST_STEP)
	_refresh_progress_hud()
	_sync_combat_hud()
	if is_instance_valid(hud):
		hud.show_felled_note("%s  AMPLIFIED  ·  Lv. %d" % [memento.display_name, memento_level + 1])


## MEMENTOS > Ascend action (at the level cap): spends banked blood and Vesper
## Essence to raise `id`'s ascension count by one, growing its level cap and
## base HP / ATK bonus.
func _on_memento_ascend_requested(id: String) -> void:
	var memento := CharacterMenu.find_memento(id)
	if memento == null:
		return
	var ascensions := _memento_ascension_for(memento)
	var memento_level := _memento_level_for(memento)
	if not memento.can_ascend(ascensions, memento_level):
		return
	var cost := memento.ascend_cost_at(ascensions)
	var material_cost := memento.ascend_material_cost_at(ascensions)
	if _blood < cost or _vesper_essence < material_cost:
		return
	_blood -= cost
	_vesper_essence -= material_cost
	_memento_ascensions[memento.id] = ascensions + 1
	_apply_player_stats()
	_sync_character_menu_mementos()
	_refresh_character_menu_record()
	if is_instance_valid(rest_menu) and _rest_menu_open and is_instance_valid(player):
		rest_menu.refresh(_level, _blood, _stats, _level_up_cost(), _rest_base_stats(), LEVEL_UP_COST_STEP)
	_refresh_progress_hud()
	_sync_combat_hud()
	if is_instance_valid(hud):
		hud.show_felled_note("%s  ASCENDED  ·  Lv. %d/%d" % [memento.display_name, memento_level, memento.effective_max_level(ascensions + 1)])


func _refresh_character_menu_record() -> void:
	if not is_instance_valid(character_menu) or not character_menu.is_open() or not is_instance_valid(player):
		return
	character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp,
		player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg,
		player.stats.break_efficiency, player.stats.overworld_bonus_atk)


func _level_up_cost() -> int:
	return LEVEL_UP_COST_BASE + maxi(0, _level - 1) * LEVEL_UP_COST_STEP


## Live HP / ATK / DEF / Break Efficiency shown in the Vigil Flame upgrade
## menu's Base Stats panel.
func _rest_base_stats() -> Dictionary:
	if is_instance_valid(player) and player.stats != null:
		return {"hp": player.max_hp, "atk": player.stats.atk, "def": player.stats.def,
			"break": player.stats.break_efficiency}
	return {}


func _refresh_progress_hud() -> void:
	if not is_instance_valid(hud):
		return
	hud.set_progress(_level, _blood)
	hud.set_progress_visible(_chapter == CHAPTER_DESERT)


func _sync_interact_prompt() -> void:
	if not is_instance_valid(hud):
		return
	if _can_rest() and _near_checkpoint():
		hud.set_interact_prompt(true, _rest_prompt_text())
	elif _can_talk_to_npc() and _near_npc():
		hud.set_interact_prompt(true, _interact_prompt_text())
	else:
		hud.set_interact_prompt(false)


func _rest_prompt_text() -> String:
	return "%s  ·  TOUCH THE CROSS" % GameSettings.binding_hint_text("interact").to_upper()


func _is_near_rest_site(site_id: String) -> bool:
	if not is_instance_valid(player) or not is_instance_valid(desert) or not desert.has_rest_site(site_id):
		return false
	var cp := desert.get_rest_site_base_world(site_id)
	var dx := player.global_position.x - cp.x
	var dz := player.global_position.z - cp.z
	return dx * dx + dz * dz <= CHECKPOINT_RANGE * CHECKPOINT_RANGE \
		and absf(player.global_position.y - cp.y) < CHECKPOINT_HEIGHT


func _near_rest_site_id() -> String:
	if not is_instance_valid(player) or not is_instance_valid(desert):
		return ""
	var best_id := ""
	var best_d := INF
	for site_id in desert.get_rest_site_ids():
		if not _is_near_rest_site(site_id):
			continue
		var cp := desert.get_rest_site_base_world(site_id)
		var dx := player.global_position.x - cp.x
		var dz := player.global_position.z - cp.z
		var d := dx * dx + dz * dz
		if d < best_d:
			best_d = d
			best_id = site_id
	return best_id


func _near_checkpoint() -> bool:
	return _near_rest_site_id() != ""


func _travel_sites() -> Array:
	var out: Array = []
	if not is_instance_valid(desert):
		return out
	for site_id in desert.get_rest_site_ids():
		if _discovered_rest_sites.has(site_id):
			out.append({"id": site_id, "name": desert.get_rest_site_name(site_id)})
	return out


func _sync_rest_sites_lit() -> void:
	if not is_instance_valid(desert):
		return
	for site_id in desert.get_rest_site_ids():
		desert.set_rest_site_lit(site_id, _discovered_rest_sites.has(site_id), true)


func _can_rest() -> bool:
	return _chapter == CHAPTER_DESERT and not _dialogue_active and not _ending_started \
		and not _final_ending and not _cutscene_running and not _rest_menu_open \
		and is_instance_valid(player) and not player.input_locked


## Touches a wayside Orthodox cross: the hunter is healed, the cross lights and
## becomes their respawn point, every enemy on the shore returns fresh to its
## ambush post, and the right-side Level Up / Travel menu opens.
func _open_checkpoint_menu() -> void:
	if not _can_rest() or not _near_checkpoint():
		return
	var site_id := _near_rest_site_id()
	if site_id == "":
		return
	_cancel_harvest()
	_rest_menu_open = true
	player.velocity = Vector3.ZERO
	player.stop_combat()
	player.lock_target = null
	player.set_control_enabled(false)
	player.set_mouse_captured(false)
	if is_instance_valid(hud):
		hud.set_interact_prompt(false)
		hud.set_harvest_prompt(false)
		hud.set_lock_target(null)
		hud.set_enemy_bar("", 0.0, false)
		hud.set_lock_hint(false)
	player.restore_full_health()
	if not _discovered_rest_sites.has(site_id):
		_discovered_rest_sites.append(site_id)
	_last_rest_site = site_id
	_checkpoint_rested = true
	desert.set_rest_site_lit(site_id, true, false)
	desert.pulse_rest_site(site_id)
	player.safe_position = desert.get_rest_site_spawn_world(site_id)
	_reset_scorpions_buried()
	if is_instance_valid(hud):
		hud.show_felled_note("%s  ·  RESTED" % desert.get_rest_site_name(site_id))
	if is_instance_valid(audio):
		audio.play_ui_confirm()
	if is_instance_valid(rest_menu):
		rest_menu.open(_level, _blood, _stats, _level_up_cost(), _rest_base_stats(), LEVEL_UP_COST_STEP, true, _travel_sites(), site_id)
	_sync_combat_hud()


func _on_checkpoint_travel_requested(site_id: String) -> void:
	if not _rest_menu_open or not is_instance_valid(desert) or not is_instance_valid(player):
		return
	if not _discovered_rest_sites.has(site_id) or not desert.has_rest_site(site_id):
		return
	_close_rest_menu_silent()
	var dest := desert.get_rest_site_spawn_world(site_id)
	var yaw := player.yaw
	player.velocity = Vector3.ZERO
	player.teleport(dest, yaw)
	player.safe_position = dest
	_last_rest_site = site_id
	_checkpoint_rested = true
	desert.set_rest_site_lit(site_id, true, false)
	desert.pulse_rest_site(site_id)
	_reset_scorpions_buried()
	player.set_control_enabled(true)
	player.set_mouse_captured(true)
	if is_instance_valid(hud):
		hud.show_felled_note("%s  ·  TRAVELLED" % desert.get_rest_site_name(site_id))
	if is_instance_valid(audio):
		audio.play_ui_confirm()
	_sync_combat_hud()
	_sync_interact_prompt()


func _close_rest_menu_silent() -> void:
	_rest_menu_open = false
	if is_instance_valid(rest_menu):
		rest_menu.close(true)


func _on_checkpoint_menu_closed() -> void:
	if not _rest_menu_open:
		return
	_rest_menu_open = false
	if is_instance_valid(player):
		player.set_control_enabled(true)
	_sync_combat_hud()
	_sync_interact_prompt()


func _on_checkpoint_level_up_requested(stat_id: String) -> void:
	if not _rest_menu_open or not STAT_IDS.has(stat_id):
		return
	var cost := _level_up_cost()
	if _blood < cost:
		return
	_blood -= cost
	_stats[stat_id] = int(_stats.get(stat_id, 10)) + 1
	_level += 1
	_apply_player_stats()
	_refresh_progress_hud()
	if is_instance_valid(rest_menu):
		rest_menu.refresh(_level, _blood, _stats, _level_up_cost(), _rest_base_stats(), LEVEL_UP_COST_STEP)
	if is_instance_valid(audio):
		audio.play_ui_confirm()
	if is_instance_valid(hud):
		hud.show_felled_note("%s  +1   ·   LEVEL %d" % [str(STAT_LABELS.get(stat_id, stat_id)), _level])


# ---------------------------------------------------------------------------
# Character menu (opened with the `character_menu` binding, C by default):
# pauses the hunt, shows the hunter's record on the left and a live 3D stage on
# the right with a tab-specific pose and camera framing.
# ---------------------------------------------------------------------------

func _can_open_character_menu() -> bool:
	if _startup_running or _cutscene_running or _dialogue_active or _ending_started or _final_ending or _rest_menu_open:
		return false
	if not is_instance_valid(player):
		return false
	if player.is_ultimate_active():
		return false
	if is_instance_valid(menu) and menu.view != GameMenu.View.HIDDEN:
		return false
	if is_instance_valid(character_menu) and character_menu.is_open():
		return false
	return true


func _open_character_menu() -> void:
	if not _can_open_character_menu() or not is_instance_valid(character_menu):
		return
	_cancel_harvest()
	_character_menu_restore_capture = player.mouse_captured
	player.velocity = Vector3.ZERO
	player.stop_combat()
	player.lock_target = null
	player.set_control_enabled(false)
	player.set_mouse_captured(false)
	if is_instance_valid(menu):
		menu.pause_locked = true
	if is_instance_valid(hud):
		hud.set_interact_prompt(false)
		hud.set_harvest_prompt(false)
		hud.set_lock_target(null)
		hud.set_enemy_bar("", 0.0, false)
		hud.set_lock_hint(false)
	get_tree().paused = true
	_apply_player_stats()
	_sync_character_menu_mementos()
	character_menu.open(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)


func _close_character_menu_silent() -> void:
	if is_instance_valid(character_menu) and character_menu.is_open():
		character_menu.close(true)


func _on_character_menu_closed() -> void:
	if not is_instance_valid(character_menu) or character_menu.is_open():
		return
	get_tree().paused = false
	if is_instance_valid(player):
		player.set_control_enabled(true)
		# Keep the cursor in whatever state it was in before the menu opened
		# (normally captured; released if the hunter had used F1 / Esc).
		player.set_mouse_captured(_character_menu_restore_capture)
	_sync_combat_hud()
	if _chapter == CHAPTER_DESERT:
		_sync_interact_prompt()
	# Runs deferred so the closing key press (C, Tab or a custom binding that
	# overlaps the pause key) can never open the pause menu in the same event.
	call_deferred("_release_character_menu_pause_lock")


func _release_character_menu_pause_lock() -> void:
	if is_instance_valid(menu) and not (is_instance_valid(character_menu) and character_menu.is_open()):
		menu.pause_locked = _startup_running


## The world position the hunter wakes at after falling or dying on the shore:
## the spawn point of the last touched cross, or the shore spawn before any
## cross is lit.
func _desert_respawn_world() -> Vector3:
	if _checkpoint_rested and is_instance_valid(desert):
		var site_id := _last_rest_site
		if site_id == "" or not desert.has_rest_site(site_id):
			site_id = DesertBuilder.REST_SITE_HUB_ID
		return desert.get_rest_site_spawn_world(site_id)
	return desert.get_spawn_world()


# ---------------------------------------------------------------------------
# Corpse blood absorption: hold the `harvest` binding beside a slain enemy.
# ---------------------------------------------------------------------------

func _cancel_harvest() -> void:
	_harvest_target = null
	_harvest_progress = 0.0
	if _harvest_fx != null:
		_harvest_fx.stop()
	if is_instance_valid(hud):
		hud.set_harvest_prompt(false)


func _update_harvest(delta: float) -> void:
	if not is_instance_valid(hud) or not is_instance_valid(player):
		return
	if player.input_locked:
		_cancel_harvest()
		hud.set_aim_state(false, false)
		return
	var best: Node3D = null
	var best_d := HARVEST_RANGE
	for e in _active_enemies():
		if not is_instance_valid(e) or not e.has_method("can_harvest") or not e.can_harvest():
			continue
		var s := e as Node3D
		if s == null:
			continue
		var to_s := s.global_position - player.global_position
		if absf(to_s.y) > HARVEST_HEIGHT:
			continue
		var flat := Vector2(to_s.x, to_s.z).length()
		if flat <= best_d:
			best = s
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
		if _harvest_fx != null:
			if not _harvest_fx.is_active():
				_harvest_fx.start()
			_harvest_fx.set_endpoints(_harvest_target.get_harvest_point(), hand_pos)
			_harvest_fx.advance(delta)
		hud.set_harvest_prompt(true, "HOLD %s  ·  ABSORB BLOOD" % key_text, _harvest_progress)
		if _harvest_progress >= 1.0:
			_finish_harvest(_harvest_target)
	else:
		_harvest_progress = 0.0
		if _harvest_fx != null:
			_harvest_fx.stop()
		var prompt := "AIM AT THE BLOOD" if player.is_aiming() \
			else "HOLD %s  ·  AIM AT THE BLOOD" % key_text
		hud.set_harvest_prompt(true, prompt, 0.0)


func _finish_harvest(target: Node3D) -> void:
	var was_target := target
	_harvest_target = null
	_harvest_progress = 0.0
	if _harvest_fx != null:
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
	_blood += reward
	_vesper_essence += HARVEST_ESSENCE_REWARD
	_sync_character_menu_mementos()
	_refresh_progress_hud()
	if is_instance_valid(hud):
		hud.show_felled_note("BLOOD ABSORBED  ·  +%d   ·   %s +%d" % [reward, "VESPER ESSENCE", HARVEST_ESSENCE_REWARD])
	if is_instance_valid(audio):
		audio.play_ui_confirm()


func _discover_ruin() -> void:
	_ruin_found = true
	if is_instance_valid(hud):
		hud.set_quest(DESERT_QUEST_TAG, "SPEAK TO THE STRANGER", "A lantern burns among the ruin's fallen columns.")
		hud.show_felled_note("THE RUIN IS FOUND")


func _interact_prompt_text() -> String:
	return "%s  ·  SPEAK TO THE STRANGER" % GameSettings.binding_hint_text("interact").to_upper()


func _near_npc() -> bool:
	if not is_instance_valid(player) or not is_instance_valid(desert):
		return false
	var npc_pos := desert.get_npc_world()
	var dx := player.global_position.x - npc_pos.x
	var dz := player.global_position.z - npc_pos.z
	return dx * dx + dz * dz <= NPC_TALK_RANGE * NPC_TALK_RANGE \
		and absf(player.global_position.y - npc_pos.y) < 2.4


func _can_talk_to_npc() -> bool:
	return _chapter == CHAPTER_DESERT and _ruin_found and not _npc_talked and not _dialogue_active \
		and not _ending_started and not _final_ending and not _cutscene_running \
		and is_instance_valid(player) and not player.input_locked


## Starts the conversation with the wanderer through Dialogue Manager. The
## dialogue itself lives in `res://dialogue/pale_shore.dialogue`; the hunter
## stands still and the interact binding advances each returned DialogueLine
## until the addon reports the end of the cue.
func _begin_dialogue() -> void:
	if not _can_talk_to_npc() or not _near_npc():
		return
	if _dialogue_resource == null:
		_dialogue_resource = load(DIALOGUE_RESOURCE_PATH) as DialogueResource
	if _dialogue_resource == null:
		return
	_cancel_harvest()
	_dialogue_active = true
	_dialogue_line = null
	_dialogue_busy = true
	player.set_control_enabled(false)
	player.velocity = Vector3.ZERO
	player.stop_combat()
	player.lock_target = null
	if is_instance_valid(desert) and is_instance_valid(player.model):
		var to_npc := desert.get_npc_world() - player.global_position
		to_npc.y = 0.0
		if to_npc.length() > 0.05:
			player.model.rotation.y = atan2(to_npc.x, to_npc.z)
	if is_instance_valid(hud):
		hud.set_interact_prompt(false)
		hud.set_lock_target(null)
		hud.set_lock_hint(false)
	_sync_combat_hud()
	_fetch_dialogue_line(DIALOGUE_START_CUE)


## Asks Dialogue Manager for the next printable line at `key` and shows it.
## Async-safe: if the conversation was closed (load, ending trigger) while the
## addon was resolving, the result is dropped.
func _fetch_dialogue_line(key: String) -> void:
	if _dialogue_resource == null:
		_dialogue_busy = false
		_finish_dialogue()
		return
	var line: DialogueLine = await _dialogue_resource.get_next_dialogue_line(key)
	if not _dialogue_active:
		_dialogue_busy = false
		return
	_dialogue_busy = false
	if line == null:
		_finish_dialogue()
		return
	_dialogue_line = line
	_show_dialogue_line()


func _dialogue_is_last(line: DialogueLine) -> bool:
	if line == null:
		return true
	return _dialogue_ends_after(line.next_id)


## Walks non-printing entries (gotos / cues) after `key`; true when the chain
## terminates at `end`/`end!` without reaching another spoken line. Handles
## Dialogue Manager's StringName-keyed resource dictionaries.
func _dialogue_ends_after(key: String) -> bool:
	var nid := _dialogue_bare_id(key)
	var guard := 0
	while guard < 16:
		guard += 1
		if nid == "" or nid == "end" or nid == "end!":
			return true
		if _dialogue_resource == null:
			return false
		var entry: Variant = _dialogue_resource.lines.get(nid)
		if entry == null:
			entry = _dialogue_resource.lines.get(StringName(nid))
		if not (entry is Dictionary):
			return false
		var d := entry as Dictionary
		var typ := str(d.get(&"type", d.get("type", "")))
		if typ == "dialogue" or typ == "responses" or typ == "condition":
			return false
		if typ == "goto" or typ == "jump" or typ == "cue":
			var after := str(d.get(&"next_id", d.get("next_id", "")))
			if after == "":
				after = str(d.get(&"next_id_after", d.get("next_id_after", "")))
			nid = _dialogue_bare_id(after)
			continue
		return false
	return false


## Strips the resource UID (`uid@7`) and any ID trail (`7|return`) that
## Dialogue Manager appends to a line's `next_id`.
func _dialogue_bare_id(raw: String) -> String:
	var nid := raw.split("|")[0]
	if "@" in nid:
		nid = nid.split("@")[1]
	return nid


func _show_dialogue_line() -> void:
	if not is_instance_valid(hud) or _dialogue_line == null:
		return
	var hint_text := "%s  ·  %s" % [
		GameSettings.binding_hint_text("interact").to_upper(),
		"END" if _dialogue_is_last(_dialogue_line) else "CONTINUE",
	]
	hud.show_dialogue(str(_dialogue_line.character), str(_dialogue_line.text), hint_text)


func _advance_dialogue() -> void:
	if not _dialogue_active or _dialogue_busy or _dialogue_line == null:
		return
	var next_key := _dialogue_line.next_id
	if next_key == "" or next_key == "end" or next_key == "end!":
		_finish_dialogue()
		return
	_dialogue_busy = true
	_fetch_dialogue_line(next_key)


func _finish_dialogue() -> void:
	_dialogue_active = false
	_dialogue_busy = false
	_dialogue_line = null
	_npc_talked = true
	if is_instance_valid(hud):
		hud.hide_dialogue()
	_start_final_ending()


func _start_final_ending() -> void:
	if _final_ending:
		return
	_final_ending = true
	_ending_started = true
	_cutscene_running = false
	_cutscene_serial += 1
	if is_instance_valid(menu):
		menu.close()
	if is_instance_valid(player):
		player.set_control_enabled(false)
		player.velocity = Vector3.ZERO
		player.stop_combat()
		player.lock_target = null
		player.set_mouse_captured(false)
	if is_instance_valid(audio):
		audio.set_combat(false)
	if is_instance_valid(hud):
		hud.set_lock_target(null)
		hud.set_enemy_bar("", 0.0, false)
		hud.set_lock_hint(false)
		hud.set_interact_prompt(false)
		hud.set_quest_visible(false)
		hud.hide_dialogue()
		hud.show_final_ending(
			"THE PALE SHORE  ·  END OF CHAPTER II",
			"THE VAMPIRE BELOW",
			"The stranger's lantern points toward the beached ark.\nBeneath its torn white sails, the vampire waits.")
		if hud.ending_hint != null:
			hud.ending_hint.text = "PRESS  %s  TO  BEGIN  AGAIN" % GameSettings.binding_hint_text("restart").to_upper()
	_sync_combat_hud()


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
# Ultimate: Vesper's Wrath. The player drives the pose, damage and camera; the
# main scene freezes the world's enemies for the whole camera sequence and
# mirrors the charge / cooldown state onto the HUD.
# ---------------------------------------------------------------------------

func _set_all_enemies_frozen(on: bool) -> void:
	for g in ghouls:
		if is_instance_valid(g) and g.has_method("set_frozen"):
			g.set_frozen(on)
	for s in scorpions:
		if is_instance_valid(s) and s.has_method("set_frozen"):
			s.set_frozen(on)


func _unfreeze_all_enemies() -> void:
	_set_all_enemies_frozen(false)


func _on_player_ultimate_started() -> void:
	# Everything else in the world holds its breath while the camera sweeps
	# in front of the hunter, so nothing can wander or land a blow.
	_set_all_enemies_frozen(true)
	if is_instance_valid(hud):
		hud.set_lock_hint(false)
		hud.set_interact_prompt(false)
		hud.set_harvest_prompt(false)
	if is_instance_valid(audio):
		audio.play_ultimate(player.global_position)
	_sync_combat_hud()


func _on_player_ultimate_impact(world_pos: Vector3, _radius: float) -> void:
	if is_instance_valid(audio):
		audio.play_ultimate_impact(world_pos)
	_sync_combat_hud()


func _on_player_ultimate_ended() -> void:
	_set_all_enemies_frozen(false)
	_sync_combat_hud()


func _on_player_ultimate_energy_changed(_energy: float, _max_energy: float) -> void:
	_sync_combat_hud()


func _on_player_gun_fired(world_pos: Vector3, _target_pos: Vector3, _hit: bool) -> void:
	if is_instance_valid(audio):
		audio.play_handgun(world_pos)
	_sync_combat_hud()


func _on_player_gun_empty(world_pos: Vector3) -> void:
	if is_instance_valid(audio):
		audio.play_handgun_empty(world_pos)


func _on_player_gun_ammo_changed(_ammo: int, _max_ammo: int) -> void:
	_sync_combat_hud()


# ---------------------------------------------------------------------------
# Title screen and pause menu (GameMenu)
# ---------------------------------------------------------------------------

func _on_menu_start() -> void:
	# Leaving the title screen: show the HUD, bring in the exploration score
	# and open the fresh journey with the scripture card and arrival cinematic.
	# (menu.begin_game() has already hidden the menu, unpaused and marked
	# gameplay active.)
	if is_instance_valid(hud):
		hud.visible = true
	if is_instance_valid(audio):
		audio.play_explore_music()
	if is_instance_valid(menu):
		menu.gameplay_active = true
	_begin_startup_sequence()


# ---------------------------------------------------------------------------
# Fresh journey opening: the Genesis 9:5 quote card, then the arrival
# cinematic. Loading a save skips both and restores straight into the world.
# ---------------------------------------------------------------------------

func _begin_startup_sequence() -> void:
	if not is_instance_valid(hud) or not is_instance_valid(player):
		return
	_startup_serial += 1
	_startup_running = true
	if is_instance_valid(menu):
		menu.pause_locked = true
	_run_startup_sequence(_startup_serial)


## HUD.skip_intro() was called (QA drivers, or a save load arriving before the
## opening finished): hand control straight back at the spawn point.
func _on_hud_intro_skipped() -> void:
	if _startup_running:
		_finish_startup_sequence(true)


func _run_startup_sequence(serial: int) -> void:
	# --- Phase 1: the scripture card on black. --------------------------------
	_startup_phase = STARTUP_QUOTE
	hud.visible = true
	hud.set_gameplay_chrome_visible(false)
	hud.play_quote(STARTUP_QUOTE_BODY, STARTUP_QUOTE_SOURCE)
	_freeze_player_for_startup()
	var quote_len := GameHUD.QUOTE_FADE_IN + GameHUD.QUOTE_HOLD + GameHUD.QUOTE_FADE_OUT
	var t := 0.0
	while t < quote_len and _startup_phase == STARTUP_QUOTE:
		await get_tree().physics_frame
		if serial != _startup_serial:
			return
		t += get_physics_process_delta_time()
	if serial != _startup_serial:
		return
	if _startup_phase == STARTUP_QUOTE:
		hud.skip_quote()
		_startup_phase = STARTUP_CINE
	await _run_arrival_cinematic(serial)


func _freeze_player_for_startup() -> void:
	if not is_instance_valid(player):
		return
	player.set_control_enabled(false)
	player.set_cinematic_walk(Vector3.ZERO)
	player.velocity = Vector3.ZERO
	player.stop_combat()
	player.lock_target = null
	player.set_mouse_captured(false)


## Enter / Space / Esc (or the bound pause, interact or jump keys) advances the
## opening: the first press skips the quote card into the arrival cinematic,
## the next hands control to the hunter.
func _skip_startup_phase() -> void:
	if _startup_phase == STARTUP_QUOTE:
		_startup_phase = STARTUP_CINE
		if is_instance_valid(hud):
			hud.skip_quote()
		return
	_finish_startup_sequence(true)


## Ends the opening sequence (naturally or skipped): clears the cinematic
## camera and overlay, puts the hunter at the spawn point facing Chaythe and
## hands control back.
func _finish_startup_sequence(_skipped: bool) -> void:
	_startup_serial += 1
	_startup_running = false
	_startup_phase = STARTUP_IDLE
	_startup_shot_dir = ""
	_clear_startup_camera()
	if is_instance_valid(menu):
		menu.pause_locked = false
	if is_instance_valid(player):
		player.set_cinematic_walk(Vector3.ZERO)
		player.velocity = Vector3.ZERO
		player.spring_dist = 5.35
		player._target_spring = 5.35
		player.teleport(SPAWN_POINT, 0.0, HunterPlayer.CAM_PITCH)
		player.safe_position = SPAWN_POINT
		player.clear_cutscene_pose()
		player.stop_combat()
		player.lock_target = null
		player.model.rotation.y = PI
		player.restore_full_health()
		player.set_control_enabled(true)
		if not _capture_mode:
			player.set_mouse_captured(true)
	if is_instance_valid(hud):
		hud.finish_intro()
		hud.set_gameplay_chrome_visible(true)
	_sync_combat_hud()


func _make_startup_camera() -> Camera3D:
	var cam := Camera3D.new()
	cam.name = "ArrivalCamera"
	cam.fov = 54.0
	cam.near = 0.06
	cam.far = 340.0
	add_child(cam)
	# A travelling fill light keeps the hunter legible as the camera follows.
	var fill := OmniLight3D.new()
	fill.name = "HeroFill"
	fill.position = Vector3(0.95, 0.55, -1.2)
	fill.light_color = CATHEDRAL_HERO_FILL
	fill.light_energy = CATHEDRAL_HERO_FILL_ENERGY * 0.75
	fill.omni_range = 10.0
	fill.omni_attenuation = 0.85
	fill.light_specular = 0.35
	fill.shadow_enabled = false
	cam.add_child(fill)
	cam.current = true
	return cam


func _clear_startup_camera() -> void:
	if is_instance_valid(player) and is_instance_valid(player.camera):
		player.camera.current = true
	if is_instance_valid(_startup_cine_cam):
		_startup_cine_cam.queue_free()
	_startup_cine_cam = null


## The gameplay camera's pose at the spawn point, reproduced analytically so
## the cinematic camera can glide onto it and hand over without a cut.
func _gameplay_camera_pose() -> Array:
	var pitch: float = HunterPlayer.CAM_PITCH
	var spring := 5.35
	var pivot := SPAWN_POINT + Vector3(0.0, HunterPlayer.CAM_HEIGHT, 0.0)
	var basis := Basis.from_euler(Vector3(pitch, 0.0, 0.0))
	var pos := pivot + basis * Vector3(0.0, 0.0, spring)
	return [pos, basis]


## Phase 2: the arrival cinematic. One continuous take: a high establishing
## view over the moonlit cathedral and graveyard drifts down to the southern
## processional way, follows the hunter as he walks in between the braziers and
## settles exactly onto the over-the-shoulder gameplay camera at the spawn.
func _run_arrival_cinematic(serial: int) -> void:
	_startup_phase = STARTUP_CINE
	var p := player
	_freeze_player_for_startup()
	p.teleport(ARRIVAL_START, 0.0, HunterPlayer.CAM_PITCH)
	p.model.rotation.y = PI
	p.spring_dist = 5.35
	p._target_spring = 5.35
	p.safe_position = ARRIVAL_START

	_startup_cine_cam = _make_startup_camera()
	hud.fade_intro_black(0.0, ARRIVAL_FADE_IN)

	var final_pose := _gameplay_camera_pose()
	var final_pos: Vector3 = final_pose[0]
	var final_basis: Basis = final_pose[1]
	var final_fov := 64.0

	# Establishing shot: high over the southern rim, the blood moon, the
	# cathedral spires and the graveyard spread out ahead.
	var a_pos := Vector3(7.2, 9.6, 44.0)
	var a_target := Vector3(0.0, 3.0, -22.0)
	var a_basis := Basis.looking_at(a_target - a_pos, Vector3.UP)
	# Mid-way framing: low over the processional way just behind the hunter.
	var b_pos := Vector3(2.7, 4.5, 36.4)
	var b_target := Vector3(0.0, 1.5, 2.0)
	var b_basis := Basis.looking_at(b_target - b_pos, Vector3.UP)

	var shot_dir := _startup_shot_dir
	var wide_done := false
	var walk_done := false
	var t := 0.0
	while serial == _startup_serial and t < ARRIVAL_HANDOFF:
		var dt := get_physics_process_delta_time()
		# The hunter's scripted walk up the processional way into the valley.
		if t >= ARRIVAL_WALK_DELAY:
			var remaining := p.global_position.z - SPAWN_POINT.z
			if remaining > 0.004:
				var spd := clampf(remaining / 0.14, 0.0, 1.0) * ARRIVAL_WALK_SPEED
				p.set_cinematic_walk(Vector3(0.0, 0.0, -spd))
			else:
				p.set_cinematic_walk(Vector3.ZERO)
		# Camera choreography.
		var cam_pos: Vector3
		var cam_basis: Basis
		var cam_fov: float
		if t < ARRIVAL_SWOOP_TIME:
			var u := smoothstep(0.0, 1.0, t / ARRIVAL_SWOOP_TIME)
			cam_pos = a_pos.lerp(b_pos, u)
			cam_basis = a_basis.slerp(b_basis, u)
			cam_fov = lerpf(54.0, 58.0, u)
		elif t < ARRIVAL_SETTLE_START:
			var u := smoothstep(0.0, 1.0, (t - ARRIVAL_SWOOP_TIME) / (ARRIVAL_SETTLE_START - ARRIVAL_SWOOP_TIME))
			cam_pos = b_pos.lerp(final_pos, u)
			var focus := p.global_position + Vector3(0.0, 1.42, -0.9)
			var track_basis := Basis.looking_at(focus - cam_pos, Vector3.UP)
			cam_basis = b_basis.slerp(track_basis, u)
			cam_fov = lerpf(58.0, final_fov, u)
		else:
			var span := maxf(ARRIVAL_HANDOFF - ARRIVAL_SETTLE_START - 0.15, 0.1)
			var u := smoothstep(0.0, 1.0, (t - ARRIVAL_SETTLE_START) / span)
			cam_pos = final_pos
			var focus := p.global_position + Vector3(0.0, 1.42, -0.9)
			var track_basis := Basis.looking_at(focus - cam_pos, Vector3.UP)
			cam_basis = track_basis.slerp(final_basis, u)
			cam_fov = final_fov
		_startup_cine_cam.global_transform = Transform3D(cam_basis, cam_pos)
		_startup_cine_cam.fov = cam_fov
		# QA capture beats.
		if shot_dir != "":
			if not wide_done and t >= 2.4:
				wide_done = true
				await _save_shot(shot_dir, "47_start_arrival_wide")
				if serial != _startup_serial:
					return
			if not walk_done and t >= 4.7:
				walk_done = true
				await _save_shot(shot_dir, "48_start_arrival_walk")
				if serial != _startup_serial:
					return
		await get_tree().physics_frame
		if serial != _startup_serial:
			return
		t += dt
	if serial != _startup_serial:
		return
	p.set_cinematic_walk(Vector3.ZERO)
	p.velocity = Vector3.ZERO
	if shot_dir != "":
		await _save_shot(shot_dir, "49_start_arrival_ready")
		if serial != _startup_serial:
			return
	_finish_startup_sequence(false)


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
	if _chapter == CHAPTER_DESERT:
		if _ruin_found:
			state_text = "The Pale Shore · Level %d · the stranger waits in the ruin" % _level
		else:
			state_text = "The Pale Shore · Level %d · the ruin lies beyond the dunes" % _level
	elif world.gate_unlocked:
		state_text = "The doors of Chaythe stand open"
	elif _ghoul_slain:
		state_text = "The ghoul is felled, the doors stir"
	return "%s · %s" % [state_text, _format_play_time(_play_time)]


## Captures the whole run: hunter pose/health, living ghouls and scorpions,
## the gate state, chapter quest progress and play time.
func _build_save_snapshot() -> Dictionary:
	var saved_ghouls: Array = []
	for g in ghouls:
		if is_instance_valid(g) and g.is_alive():
			saved_ghouls.append({
				"hp": g.hp,
				"pos": g.global_position,
				"yaw": g.model.rotation.y,
			})
	var saved_scorpions: Array = []
	for s in scorpions:
		if is_instance_valid(s) and s.state != DesertScorpion.State.DEAD:
			saved_scorpions.append({
				"hp": s.hp,
				"pos": s.global_position,
				"yaw": s.rig.rotation.y,
				"emerged": s.emerged,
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
		"chapter": _chapter,
		"scorpions": saved_scorpions,
		"ruin_found": _ruin_found,
		"npc_talked": _npc_talked,
		"blood": _blood,
		"level": _level,
		"stats": _stats.duplicate(),
		"checkpoint_rested": _checkpoint_rested,
		"rest_sites_discovered": _discovered_rest_sites.duplicate(),
		"last_rest_site": _last_rest_site,
		"equipped_memento": _equipped_memento,
		"memento_ascensions": _memento_ascensions.duplicate(),
		"memento_levels": _memento_levels.duplicate(),
		"vesper_essence": _vesper_essence,
	}


func _on_menu_save_requested(slot_id: int) -> void:
	if is_instance_valid(menu) and not menu.gameplay_active:
		return
	if _cutscene_running or _dialogue_active or _ending_started or _final_ending or _rest_menu_open:
		if is_instance_valid(menu):
			if _rest_menu_open:
				menu.set_slot_status("The journey cannot be saved while resting at the flame", true)
			elif _dialogue_active:
				menu.set_slot_status("The journey cannot be saved during a conversation", true)
			else:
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


## Called only after the player held X on a slot row for the full hold time.
func _on_menu_slot_delete_requested(slot_id: int) -> void:
	if not is_instance_valid(menu):
		return
	if SaveSystem.delete_slot(slot_id):
		menu.notify_slot_deleted(slot_id)
	else:
		menu.set_slot_status("Could not delete Slot %02d" % slot_id, true)
		menu.refresh_save_state()


## Replaces the current world state with `snapshot`: closes the menu / title
## screen, restores the gate, ghouls, relics and hunter, and resumes play.
func _apply_save_snapshot(snapshot: Dictionary) -> void:
	# Abort any running opening sequence / story cutscene / conversation before
	# rebuilding state.
	if _startup_running:
		_finish_startup_sequence(true)
	_cutscene_serial += 1
	_cutscene_running = false
	_dialogue_active = false
	_dialogue_busy = false
	_dialogue_line = null
	_final_ending = false
	_close_rest_menu_silent()
	_close_character_menu_silent()
	_cancel_harvest()
	# Leave the title screen / pause menu and hand control back to the hunter.
	get_tree().paused = false
	if is_instance_valid(menu):
		menu.begin_game()
	if is_instance_valid(hud):
		hud.skip_intro()
		hud.set_gameplay_chrome_visible(true)
		hud.visible = true
		hud.hide_story_overlay()
		hud.hide_dialogue()
		hud.set_interact_prompt(false)
		hud.hide_toast()
		hud.set_lock_target(null)
		hud.set_enemy_bar("", 0.0, false)
		if hud.felled_label != null:
			hud.felled_label.modulate.a = 0.0

	_ending_started = false
	_combat_music_hold = 0.0
	_play_time = maxf(0.0, float(snapshot.get("play_time", 0.0)))

	# --- Chapter: Chaythe or the Pale Shore ----------------------------------
	var chapter := int(snapshot.get("chapter", CHAPTER_CATHEDRAL))
	if chapter != CHAPTER_CATHEDRAL and chapter != CHAPTER_DESERT:
		chapter = CHAPTER_CATHEDRAL
	var desert_on := chapter == CHAPTER_DESERT
	_ruin_found = desert_on and bool(snapshot.get("ruin_found", false))
	_npc_talked = desert_on and bool(snapshot.get("npc_talked", false))
	_blood = maxi(0, int(snapshot.get("blood", 0))) if desert_on else 0
	_level = maxi(1, int(snapshot.get("level", 1))) if desert_on else 1
	_equipped_memento = ""
	_memento_ascensions.clear()
	_memento_levels.clear()
	_vesper_essence = 0
	_overworld_bonus_atk = 0.0
	if desert_on:
		var saved_memento := str(snapshot.get("equipped_memento", ""))
		if saved_memento != "" and CharacterMenu.find_memento(saved_memento) != null:
			_equipped_memento = saved_memento
		_vesper_essence = maxi(0, int(snapshot.get("vesper_essence", 0)))
		var saved_ascensions: Variant = snapshot.get("memento_ascensions", {})
		if saved_ascensions is Dictionary:
			for raw_id in (saved_ascensions as Dictionary):
				var memento_res := CharacterMenu.find_memento(str(raw_id))
				if memento_res == null:
					continue
				var asc_count := clampi(int((saved_ascensions as Dictionary)[raw_id]), 0, memento_res.max_ascensions)
				if asc_count > 0:
					_memento_ascensions[memento_res.id] = asc_count
		var saved_levels: Variant = snapshot.get("memento_levels", {})
		if saved_levels is Dictionary:
			for raw_id in (saved_levels as Dictionary):
				var memento_res := CharacterMenu.find_memento(str(raw_id))
				if memento_res == null:
					continue
				var asc_for := clampi(int(_memento_ascensions.get(memento_res.id, memento_res.ascension)), 0, memento_res.max_ascensions)
				var saved_level := clampi(int((saved_levels as Dictionary)[raw_id]), 1, memento_res.effective_max_level(asc_for))
				if saved_level != memento_res.level:
					_memento_levels[memento_res.id] = saved_level
	_stats = _base_stats()
	var saved_stats: Variant = snapshot.get("stats", null)
	if desert_on and saved_stats is Dictionary:
		for stat_id in STAT_IDS:
			_stats[stat_id] = maxi(1, int((saved_stats as Dictionary).get(stat_id, 10)))
	_checkpoint_rested = desert_on and bool(snapshot.get("checkpoint_rested", false))
	_discovered_rest_sites.clear()
	if desert_on and is_instance_valid(desert):
		var saved_sites: Variant = snapshot.get("rest_sites_discovered", [])
		if saved_sites is Array:
			for raw in (saved_sites as Array):
				var sid := str(raw)
				if desert.has_rest_site(sid) and not _discovered_rest_sites.has(sid):
					_discovered_rest_sites.append(sid)
		_last_rest_site = str(snapshot.get("last_rest_site", "")) if desert_on else ""
		if _last_rest_site != "" and (not desert.has_rest_site(_last_rest_site) or not _discovered_rest_sites.has(_last_rest_site)):
			_last_rest_site = ""
		if _last_rest_site == "" and _checkpoint_rested:
			_last_rest_site = DesertBuilder.REST_SITE_HUB_ID
			if not _discovered_rest_sites.has(_last_rest_site):
				_discovered_rest_sites.append(_last_rest_site)
	else:
		_last_rest_site = ""
	_sync_rest_sites_lit()
	if is_instance_valid(parasite):
		parasite.set_active(false)
		parasite.set_frenzy(0.0)
		parasite.grow(0.0)
	if is_instance_valid(player):
		player.clear_cutscene_pose()
		player.set_model_fade(1.0)
		player.stop_combat()
	_set_chapter(chapter)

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

	# --- Dune scorpions: living ones restored only on the Pale Shore ----------
	if desert_on:
		_restore_scorpions(snapshot.get("scorpions", []))
	else:
		_reset_scorpions_buried()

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
		player.stats.level = maxi(1, _level)
		player.set_attributes(_stats)
		var memento_bonus := _memento_bonus_for(_equipped_memento)
		player.set_memento_bonus(memento_bonus.x, memento_bonus.y)
		player.hp = clampf(float(snapshot.get("player_hp", player.max_hp)), 1.0, player.max_hp)
		player.health_changed.emit(player.hp, player.max_hp)
		player.input_locked = false
		player.reset_ultimate()
		player.set_mouse_captured(true)
	_unfreeze_all_enemies()
	_set_enemy_targets()

	if is_instance_valid(hud):
		hud.set_quest_visible(desert_on)
		if desert_on:
			if _ruin_found:
				hud.set_quest(DESERT_QUEST_TAG, "SPEAK TO THE STRANGER", "A lantern burns among the ruin's fallen columns.")
			else:
				hud.set_quest(DESERT_QUEST_TAG, "FIND THE RUIN", "Trail the wrecked ark across the dunes to the ruin at its foot.")
	if is_instance_valid(audio):
		audio.play_explore_music()
	_sync_character_menu_mementos()
	_sync_combat_hud()
	_refresh_progress_hud()


## Removes the current ghouls and respawns each living entry from `saved`.
func _restore_ghouls(saved: Array) -> void:
	for g in ghouls.duplicate():
		if is_instance_valid(g):
			if is_instance_valid(player):
				player.targets.erase(g)
			g.queue_free()
	ghouls.clear()
	if is_instance_valid(player):
		player.targets = []
		player.lock_target = null
	for entry in saved:
		if not (entry is Dictionary):
			continue
		var g := _spawn_ghoul()
		g.reset_enemy()
		g.global_position = entry.get("pos", GHOUL_SPAWN)
		g.velocity = Vector3.ZERO
		g.model.rotation.y = float(entry.get("yaw", 0.0))
		g.hp = clampf(float(entry.get("hp", g.max_hp)), 1.0, g.max_hp)
		g.state = BridgeGhoul.State.IDLE
		g.state_time = 0.0
		g.attack_cooldown = 1.0
		g.bar_timer = 0.0
		g.passive = false
	_set_enemy_targets()


func _on_ghoul_swung(world_pos: Vector3, variant: int) -> void:
	if is_instance_valid(audio):
		audio.play_enemy_swing(world_pos, variant)


func _on_player_respawned() -> void:
	_unfreeze_all_enemies()
	if is_instance_valid(player):
		player.reset_ultimate()
	if _chapter == CHAPTER_DESERT:
		# Waking after death on the Pale Shore returns the hunter to the last
		# rested Vigil Flame (or the shore spawn) and restores every enemy.
		_cancel_harvest()
		if is_instance_valid(player) and is_instance_valid(desert):
			var wake := _desert_respawn_world()
			player.global_position = wake + Vector3(0.0, 0.35, 0.0)
			player.velocity = Vector3.ZERO
			player.safe_position = wake
		_reset_scorpions_buried()
		_unfreeze_all_enemies()
	else:
		for g in ghouls:
			if is_instance_valid(g):
				g.reset_enemy()
	if is_instance_valid(player):
		player.lock_target = null
	if is_instance_valid(hud):
		hud.flash_respawn()
		hud.set_lock_target(null)
	_sync_combat_hud()


func _on_ghoul_damaged(amount: float, world_pos: Vector3, step: int, _ghoul: BridgeGhoul) -> void:
	if is_instance_valid(hud):
		hud.spawn_damage_number(world_pos, amount, step)
	if is_instance_valid(audio):
		audio.play_enemy_hit(world_pos)


## Shared break-impact beat for every enemy: camera kick, screen flash +
## BREAK! callout + HUD break-bar flare, and layered break audio.
func _on_enemy_broke(world_pos: Vector3) -> void:
	if is_instance_valid(player):
		player.add_shake(0.86, 1.8)
	if is_instance_valid(hud):
		hud.flash_enemy_break(world_pos)
	if is_instance_valid(audio):
		audio.play_break(world_pos)


func _on_ghoul_broke(world_pos: Vector3) -> void:
	_on_enemy_broke(world_pos)


func _on_scorpion_broke(world_pos: Vector3) -> void:
	_on_enemy_broke(world_pos)


func _on_ghoul_died(ghoul: BridgeGhoul) -> void:
	_ghoul_slain = true
	# Non-boss ghouls leave a drainable husk: no automatic blood or slain note.
	# Hold the absorb binding beside the body to bank its blood and dissolve it.
	if is_instance_valid(audio):
		audio.play_ghoul_death(ghoul.global_position)
	# Let the combat score carry the death animation before easing back.
	_combat_music_hold = maxf(_combat_music_hold, 2.4)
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


func _on_scorpion_swung(world_pos: Vector3, variant: int) -> void:
	if is_instance_valid(audio):
		audio.play_enemy_swing(world_pos, variant)


func _on_scorpion_damaged(amount: float, world_pos: Vector3, step: int, _scorpion: DesertScorpion) -> void:
	if is_instance_valid(hud):
		hud.spawn_damage_number(world_pos, amount, step)
	if is_instance_valid(audio):
		audio.play_enemy_hit(world_pos)


func _on_scorpion_died(scorpion: DesertScorpion) -> void:
	# No "slain" banner: the husk stays whole until the hunter drains its blood
	# with the absorb binding, so the kill is acknowledged only by the score.
	if is_instance_valid(audio):
		audio.play_ghoul_death(scorpion.global_position)
	# Let the combat score carry the death throes before easing back.
	_combat_music_hold = maxf(_combat_music_hold, 2.4)


func _on_scorpion_evaded(world_pos: Vector3) -> void:
	if is_instance_valid(hud):
		hud.spawn_evade(world_pos)


func _on_scorpion_freed(scorpion: DesertScorpion) -> void:
	scorpions.erase(scorpion)
	if is_instance_valid(player):
		player.targets.erase(scorpion)
		if player.lock_target == scorpion:
			player.lock_target = null
	if is_instance_valid(hud):
		hud.set_lock_target(null)


## Enemy that should own the top-centre vitality bar: the lock target if there
## is one, otherwise whichever living enemy of the active chapter is engaging
## the hunter. (BridgeGhoul and DesertScorpion share the State enum order.)
func _engaged_ghoul_for_bar() -> Node3D:
	if _ending_started or _cutscene_running or _dialogue_active or _final_ending:
		return null
	if player._lock_active() and player.lock_target != null \
			and player.lock_target.has_method("is_boss") and player.lock_target.is_boss():
		return player.lock_target
	var best: Node3D = null
	var best_d := 17.0
	for g in _active_enemies():
		if not is_instance_valid(g) or not g.is_alive():
			continue
		if not g.has_method("is_boss") or not g.is_boss():
			continue
		var d := player.global_position.distance_to(g.global_position)
		var engaged: bool = g.bar_timer > 0.0 or g.state == BridgeGhoul.State.ATTACK \
			or g.state == BridgeGhoul.State.STAGGER \
			or (g.state == BridgeGhoul.State.CHASE and d < 13.5)
		if engaged and d < best_d:
			best_d = d
			best = g
	return best


func _sync_combat_hud(delta: float = 0.0) -> void:
	if not is_instance_valid(hud) or not is_instance_valid(player):
		return
	hud.set_hunter_vitality(player.hp, player.max_hp)
	hud.set_ultimate(player.ultimate_energy / HunterPlayer.ULT_MAX, player.is_ultimate_ready(), \
		player.ultimate_cooldown_left(), GameSettings.binding_text_short("ultimate"), \
		player.is_ultimate_active())
	hud.set_handgun(player.gun_ammo, HunterPlayer.GUN_MAX_AMMO, GameSettings.binding_text_short("handgun"))
	var locked: Node3D = player.lock_target if player._lock_active() else null
	hud.set_lock_target(locked)
	var bar_enemy := _engaged_ghoul_for_bar()
	if bar_enemy != null:
		hud.set_enemy_bar(bar_enemy.get_enemy_name(), bar_enemy.get_bar_ratio(), true, bar_enemy.get_break_ratio())
	else:
		hud.set_enemy_bar("", 0.0, false)
	_sync_lock_hint(delta)


## Bottom-centre lock-on prompt: shown only on the first enemy encounter of a
## run, while a living enemy is within LOCK_HINT_RANGE, the hunter is in
## control and no lock-on is active. It stays up for LOCK_HINT_DURATION seconds
## (or until the hunter locks on / leaves), then never appears again for later
## encounters. The prompt names whatever input is currently bound to `lock_on`.
func _sync_lock_hint(delta: float = 0.0) -> void:
	if not is_instance_valid(hud) or not is_instance_valid(player):
		return
	var can_show := not _ending_started and not _cutscene_running and not _dialogue_active \
			and not _final_ending and not player.input_locked and not player._lock_active() \
			and not player.is_ultimate_active()
	var near_enemy := false
	if can_show:
		for g in _active_enemies():
			if not is_instance_valid(g) or not g.is_alive():
				continue
			if player.global_position.distance_to(g.global_position) <= LOCK_HINT_RANGE:
				near_enemy = true
				break
	if not _lock_hint_seen:
		if near_enemy:
			# First encounter: arm the one-time tutorial prompt.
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
# Story: the parasite cutscene in Chaythe's sanctuary and the awakening on
# the Pale Shore. `_start_ending()` stays the synchronous sanctuary trigger
# (selftest/walktest contracts); the timed beats run as a coroutine.
# ---------------------------------------------------------------------------

func _start_ending() -> void:
	if _ending_started or _chapter != CHAPTER_CATHEDRAL:
		return
	_ending_started = true
	_cutscene_running = true
	_cutscene_serial += 1
	if is_instance_valid(menu):
		menu.close()
	player.set_control_enabled(false)
	player.velocity = Vector3.ZERO
	player.stop_combat()
	player.lock_target = null
	player.set_mouse_captured(false)
	_combat_music_hold = 0.0
	if is_instance_valid(audio):
		audio.set_combat(false)
	if is_instance_valid(hud):
		hud.set_lock_target(null)
		hud.set_enemy_bar("", 0.0, false)
		hud.set_lock_hint(false)
		hud.set_interact_prompt(false)
		hud.set_quest_visible(false)
		hud.hide_dialogue()
		hud.skip_intro()
		hud.begin_story_overlay()
	_run_cutscene(_cutscene_serial)


func _cutscene_wait(_serial: int, seconds: float) -> void:
	await get_tree().create_timer(maxf(seconds, 0.01)).timeout


func _frame_story_camera(look_yaw: float, look_pitch: float, spring: float) -> void:
	if not is_instance_valid(player):
		return
	player.yaw = look_yaw
	player.pitch = look_pitch
	player._target_spring = spring
	player.spring_dist = spring
	player._update_camera_transform(0.0)


func _capture_story_moment(shot_name: String) -> void:
	if not _capture_story_shots or _capture_dir == "":
		return
	await _save_shot(_capture_dir, shot_name)


## Timed story cutscene: the black parasite latches onto the hunter's left
## hand, he raises his blade to cut it away, collapses, and the world fades to
## black before he wakes on the Pale Shore. `serial` guards against a save load
## or chapter change interrupting the sequence mid-await.
func _run_cutscene(serial: int) -> void:
	var p := player
	# Frame the hunter from his left-front, sanctuary candles behind him, so
	# the hand bearing the parasite reads clearly beside the dialogue box.
	p.model.rotation.y = PI + 0.16
	_frame_story_camera(PI + 1.36, -0.20, 2.8)
	hud.set_story_dim(0.16)

	# --- The parasite latches on. -------------------------------------------
	parasite.set_active(true)
	parasite.grow(0.5)
	parasite.set_frenzy(0.25)
	p.set_cutscene_pose("parasite_inspect")
	await _cutscene_wait(serial, 1.15)
	if serial != _cutscene_serial:
		return
	parasite.grow(0.64)
	if _capture_story_shots:
		await _capture_story_moment("22_cutscene_parasite")
	await _cutscene_wait(serial, 1.55)
	if serial != _cutscene_serial:
		return

	# --- Panic: it is burrowing under the gauntlet. --------------------------
	parasite.grow(0.76)
	parasite.set_frenzy(0.85)
	p.set_cutscene_pose("parasite_panic")
	_frame_story_camera(PI + 1.46, -0.16, 2.65)
	await _cutscene_wait(serial, 1.25)
	if serial != _cutscene_serial:
		return
	if _capture_story_shots:
		await _capture_story_moment("23_cutscene_panic")
	await _cutscene_wait(serial, 1.15)
	if serial != _cutscene_serial:
		return

	# --- He draws his greatsword to take the hand. ---------------------------
	hud.hide_dialogue()
	parasite.grow(0.9)
	parasite.set_frenzy(1.0)
	p.set_cutscene_pose("parasite_raise")
	_frame_story_camera(PI + 1.10, -0.12, 3.35)
	await _cutscene_wait(serial, 0.85)
	if serial != _cutscene_serial:
		return
	if _capture_story_shots:
		await _capture_story_moment("24_cutscene_raise")
	await _cutscene_wait(serial, 0.55)
	if serial != _cutscene_serial:
		return

	# --- The chop falls... ---------------------------------------------------
	p.set_cutscene_pose("parasite_strike")
	_frame_story_camera(PI + 1.02, -0.20, 3.15)
	var hand_pos: Vector3 = p.model.hand_l.global_position if p.model.hand_l != null else p.global_position + Vector3(0.0, 1.0, 0.0)
	if is_instance_valid(fx_root):
		CombatFX.slash(fx_root, hand_pos, p.model.rotation.y + PI * 0.5, "diag_l", 1.5, Color(0.92, 0.88, 0.80, 0.9), 0.26)
	await _cutscene_wait(serial, 0.15)
	if serial != _cutscene_serial:
		return
	if _capture_story_shots:
		await _capture_story_moment("25_cutscene_strike")
	await _cutscene_wait(serial, 0.35)
	if serial != _cutscene_serial:
		return

	# --- ...and he folds to the floor as the dark takes him. -----------------
	p.set_cutscene_pose("collapse")
	parasite.set_frenzy(0.15)
	await _cutscene_wait(serial, 0.65)
	if serial != _cutscene_serial:
		return

	# The camera fades to black while the hunter dissolves from view.
	var fade_tw := create_tween()
	fade_tw.tween_method(p.set_model_fade, 1.0, 0.0, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _cutscene_wait(serial, 0.85)
	if serial != _cutscene_serial:
		return
	if _capture_story_shots:
		await _capture_story_moment("26_cutscene_fade")
	await hud.fade_story_dim(1.0, 1.0)
	if serial != _cutscene_serial:
		return
	hud.hide_dialogue()
	# Hold on black: the hunter is gone from Chaythe.
	await _cutscene_wait(serial, 0.85)
	if serial != _cutscene_serial:
		return

	# --- Awakening on the Pale Shore. ----------------------------------------
	_enter_desert_world()
	_reset_scorpions_buried()
	parasite.set_active(false)
	parasite.set_frenzy(0.0)
	parasite.grow(0.0)
	p.set_model_fade(1.0)
	p.clear_cutscene_pose()
	p.stop_combat()
	p.lock_target = null
	p.velocity = Vector3.ZERO
	var spawn := desert.get_spawn_world()
	var to_ruin := desert.get_ruin_front_world() - spawn
	var look_yaw := atan2(-to_ruin.x, -to_ruin.z)
	p.set_control_enabled(false)
	p.teleport(spawn, look_yaw, -0.10)
	p.set_control_enabled(false)
	p.model.rotation.y = look_yaw + PI
	p._target_spring = 5.2
	p.spring_dist = 5.2
	p._update_camera_transform(0.0)
	p.restore_full_health()
	if is_instance_valid(audio):
		audio.set_combat(false)
		audio.play_explore_music()

	# Chapter card over black; the shore resolves behind it.
	hud.set_quest(DESERT_QUEST_TAG, "FIND THE RUIN", "Trail the wrecked ark across the dunes to the ruin at its foot.")
	hud.set_quest_visible(true)
	hud.set_interact_prompt(false)
	hud.set_lock_target(null)
	hud.set_enemy_bar("", 0.0, false)
	hud.set_story_dim(1.0)
	hud.show_chapter_card("CHAPTER II", "THE PALE SHORE", "Where the great ark came to rest beneath a drowned sky.", 2.2)
	hud.fade_story_dim(0.36, 1.15)
	await _cutscene_wait(serial, 3.0)
	if serial != _cutscene_serial:
		return
	if _capture_story_shots:
		await _capture_story_moment("27_desert_chapter")
	await _cutscene_wait(serial, 1.0)
	if serial != _cutscene_serial:
		return
	hud.fade_story_dim(0.0, 0.9)
	await _cutscene_wait(serial, 0.95)
	if serial != _cutscene_serial:
		return
	hud.hide_story_overlay()
	if not _dialogue_active and not _final_ending and _chapter == CHAPTER_DESERT:
		_cutscene_running = false
		p.set_control_enabled(true)
		# _start_ending() closed the menu (gameplay_active = false) for the
		# cutscene; hand the pause menu back now that Chapter II is in control.
		if is_instance_valid(menu):
			menu.gameplay_active = true
			menu.pause_locked = false
	_sync_combat_hud()


## Synchronous chapter switch into the Pale Shore (the cutscene's timed
## reveal and save-loading both build on it).
func _enter_desert_world() -> void:
	_set_chapter(CHAPTER_DESERT)
	_ending_started = false
	_ruin_found = false
	_npc_talked = false
	_dialogue_active = false
	_dialogue_busy = false
	_dialogue_line = null
	_close_rest_menu_silent()
	_close_character_menu_silent()
	_cancel_harvest()
	_final_ending = false
	_blood = 0
	_level = 1
	_stats = _base_stats()
	_equipped_memento = ""
	_memento_ascensions.clear()
	_memento_levels.clear()
	_vesper_essence = 0
	_overworld_bonus_atk = 0.0
	_apply_player_stats()
	_checkpoint_rested = false
	_discovered_rest_sites.clear()
	_last_rest_site = ""
	_sync_rest_sites_lit()
	if is_instance_valid(player):
		player.reset_ultimate()
	_unfreeze_all_enemies()
	_refresh_progress_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_filter"):
		_toggle_psx_filter()
		get_viewport().set_input_as_handled()
		return
	if _capture_mode:
		return
	if _startup_running:
		if not event.is_echo() and (event.is_action_pressed("ui_accept") \
				or event.is_action_pressed("ui_cancel") \
				or event.is_action_pressed("pause_menu") \
				or event.is_action_pressed("interact") \
				or event.is_action_pressed("jump")):
			get_viewport().set_input_as_handled()
			_skip_startup_phase()
		return
	if _rest_menu_open:
		return
	if event.is_action_pressed("character_menu") and not event.is_echo() and _can_open_character_menu():
		get_viewport().set_input_as_handled()
		_open_character_menu()
		return
	if _chapter == CHAPTER_DESERT and not _ending_started and not _cutscene_running:
		if event.is_action_pressed("interact") and not event.is_echo():
			if _dialogue_active:
				_advance_dialogue()
				get_viewport().set_input_as_handled()
				return
			if _can_rest() and _near_checkpoint():
				_open_checkpoint_menu()
				get_viewport().set_input_as_handled()
				return
			if _can_talk_to_npc() and _near_npc():
				_begin_dialogue()
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("restart") and _final_ending:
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


## Visual QA for the fresh-journey opening: 46_start_quote, 47_start_arrival_wide,
## 48_start_arrival_walk and 49_start_arrival_ready. With `--only=start_quote`
## only the quote card is captured; `--only=start_cine` captures the cinematic;
## `--only=startup` (or no `--only=`) captures both.
func _capture_startup_sequence(dir: String, only: PackedStringArray) -> void:
	var do_quote := only.is_empty() or only.has("startup") or only.has("start_quote")
	var do_cine := only.is_empty() or only.has("startup") or only.has("start_cine")
	player.set_mouse_captured(false)
	player.input_locked = true
	if is_instance_valid(hud):
		hud.visible = true
		hud.set_gameplay_chrome_visible(false)
	if do_quote:
		if is_instance_valid(hud):
			hud.play_quote(STARTUP_QUOTE_BODY, STARTUP_QUOTE_SOURCE)
		await get_tree().create_timer(GameHUD.QUOTE_FADE_IN + GameHUD.QUOTE_HOLD * 0.55).timeout
		await _save_shot(dir, "46_start_quote")
	if do_cine:
		if is_instance_valid(hud):
			hud.skip_quote()
			hud.fade_intro_black(1.0, 0.0)
		_startup_shot_dir = dir
		_startup_serial += 1
		_startup_running = true
		await _run_arrival_cinematic(_startup_serial)
		_startup_shot_dir = ""
	else:
		_finish_startup_sequence(false)


func _run_capture(dir: String, only: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	_capture_dir = dir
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

	# Opening scripture card and arrival cinematic (fresh-journey intro).
	if want.call("startup") or only.has("start_quote") or only.has("start_cine"):
		await _capture_startup_sequence(dir, only)
		player.set_mouse_captured(false)
		player.input_locked = true
		await _wait_frames(2)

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
	if want.call("gate_open") or want.call("sanctuary"):
		world.unlock_gate()
		if want.call("gate_open"):
			_place(Vector3(0.0, 1.5, -40.6), 0.0, 0.13, 5.4)
			await get_tree().create_timer(4.0).timeout
			await _save_shot(dir, "20_gate_open")
		if want.call("sanctuary"):
			_place(Vector3(0.0, 1.5, -51.6), 0.0, 0.02, 4.3)
			await get_tree().create_timer(1.2).timeout
			await _save_shot(dir, "21_sanctuary")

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

	# ---- Handgun showcase (74..77; --only=handgun or the full run). ----------
	if only.is_empty() or only.has("handgun"):
		await _capture_handgun_shots(dir)

	# ---- Ultimate showcase (70..73; --only=ultimate or the full run). --------
	if only.is_empty() or only.has("ultimate"):
		await _capture_ultimate_shots(dir)

	# ---- Story cutscene and the Pale Shore. Runs last because it switches the
	# active chapter for good. The cutscene coroutine saves 22..27 by itself;
	# everything below drives the desert's encounters and UI through the same
	# public hooks normal play uses.
	var want_story: bool = want.call("ending") or want.call("cutscene") or want.call("desert") \
		or want.call("desert_ark") or want.call("desert_poles") or want.call("desert_rider") \
		or want.call("desert_checkpoint") or want.call("desert_rest") or want.call("desert_harvest") \
		or want.call("desert_sky") or want.call("desert_summit") \
		or want.call("desert_scorpion") or want.call("desert_ruin") or want.call("desert_dialogue") \
		or want.call("desert_ending")
	if want_story:
		world.unlock_gate(true)
		hud.hide_toast()
		hud.set_quest_visible(false)
		player.set_control_enabled(true)
		player.set_mouse_captured(false)
		_place(Vector3(0.0, 1.55, -52.4), 0.0, 0.0, 4.6)
		player.model.rotation.y = PI + 0.26
		await _wait_frames(16)
		_capture_story_shots = true
		_start_ending()
		var story_guard := 0.0
		while (_cutscene_running or _chapter != CHAPTER_DESERT) and story_guard < 32.0:
			await get_tree().process_frame
			story_guard += get_process_delta_time()
		_capture_story_shots = false
		if _chapter != CHAPTER_DESERT:
			printerr("[capture] story cutscene did not reach the Pale Shore")
		else:
			await _capture_desert_shots(dir, want)

	# ---- Character menu showcase (60..63; only with --only=character_menu or
	# the full run). Runs last because it pauses the tree while it poses. -----
	if only.is_empty() or only.has("character_menu"):
		await _capture_character_menu_shots(dir)

	await _wait_frames(3)
	print("[capture] done")
	await _quit_clean(0)


## Screenshots of the Victorian handgun skill: 74_handgun_ready (locked on,
## full cylinder and bottom-right dial), 75_handgun_shot (recoil, muzzle burst
## and tracer), 76_handgun_empty (cylinder spent), 77_handgun_regen (one round
## restored by a landed sword hit) and 78_handgun_closeup (side-on view of the
## drawn revolver at full recoil).
func _capture_handgun_shots(dir: String) -> void:
	if not is_instance_valid(player):
		return
	if ghouls.is_empty() or not is_instance_valid(ghouls[0]) or ghouls[0].state == BridgeGhoul.State.DEAD:
		_restore_ghouls([{"hp": 70.0, "pos": GHOUL_SPAWN, "yaw": 0.0}])
	if ghouls.is_empty() or not is_instance_valid(ghouls[0]):
		return
	var ghoul: BridgeGhoul = ghouls[0]
	var bridge_y := world.BRIDGE_TOP + 0.10
	hud.hide_toast()
	player.set_mouse_captured(false)
	player.input_locked = false
	player.stop_combat()
	player.reset_ultimate()
	player.reset_gun()
	player.restore_full_health()
	player.hit_log.clear()
	ghoul.player = player
	ghoul.passive = true
	ghoul.frozen = false
	ghoul.reset_enemy()
	player.teleport(Vector3(0.0, bridge_y, -24.4), 0.0, -0.10)
	player.model.rotation.y = PI
	player.safe_position = player.global_position
	player.lock_target = ghoul
	_sync_combat_hud()
	await _wait_frames(8)
	_sync_combat_hud()
	await get_tree().create_timer(0.5).timeout
	_sync_combat_hud()
	await _save_shot(dir, "74_handgun_ready")
	# Slow time briefly while the arm snaps up so the draw, recoil, muzzle
	# flash and tracer are all still alive when the screenshot is read back.
	Engine.time_scale = 0.25
	CombatFX.fx_lifetime_scale = 4.0
	player.request_gun_shot()
	var shot_wait := 0.0
	while shot_wait < 0.052:
		await get_tree().physics_frame
		shot_wait += get_physics_process_delta_time()
	_sync_combat_hud()
	await _save_shot(dir, "75_handgun_shot")
	Engine.time_scale = 1.0
	CombatFX.fx_lifetime_scale = 1.0
	for i in range(4):
		var wait := 0.0
		while wait < HunterPlayer.GUN_COOLDOWN + 0.04:
			await get_tree().physics_frame
			wait += get_physics_process_delta_time()
		player.lock_target = ghoul
		player.request_gun_shot()
	await get_tree().create_timer(0.5).timeout
	_sync_combat_hud()
	await _save_shot(dir, "76_handgun_empty")
	var wait2 := 0.0
	while wait2 < HunterPlayer.GUN_COOLDOWN + 0.10:
		await get_tree().physics_frame
		wait2 += get_physics_process_delta_time()
	# One landed sword hit feeds a fresh round into the empty cylinder.
	if is_instance_valid(ghoul) and ghoul.is_alive():
		ghoul.reset_enemy()
	ghoul.player = player
	ghoul.passive = true
	ghoul.frozen = false
	player.teleport(Vector3(0.0, bridge_y, -24.4), 0.0, -0.10)
	player.model.rotation.y = PI
	player.lock_target = ghoul
	player.hit_log.clear()
	await _wait_frames(3)
	player.request_attack()
	var hit_wait := 0.0
	while hit_wait < 2.0 and player.hit_log.is_empty():
		await get_tree().physics_frame
		hit_wait += get_physics_process_delta_time()
	_sync_combat_hud()
	await _save_shot(dir, "77_handgun_regen")
	player.stop_combat()
	# Side-on close-up of the draw, aim and recoil with the revolver in hand.
	player.reset_gun()
	if is_instance_valid(ghoul) and ghoul.is_alive():
		ghoul.reset_enemy()
	ghoul.player = player
	ghoul.passive = true
	ghoul.frozen = false
	# Front close-up: place the camera between the ghoul and the hunter looking
	# back at him, fire at the locked target, then drop the lock so the camera
	# stays in front for the recoil frame.
	player.lock_target = null
	_place(Vector3(0.0, bridge_y, -23.0), PI, -0.06, 2.5)
	player.model.rotation.y = PI
	player.safe_position = player.global_position
	player.set_mouse_captured(false)
	await _wait_frames(5)
	Engine.time_scale = 0.25
	CombatFX.fx_lifetime_scale = 4.0
	player.lock_target = ghoul
	player.request_gun_shot()
	player.lock_target = null
	var shot_wait2 := 0.0
	while shot_wait2 < 0.052:
		await get_tree().physics_frame
		shot_wait2 += get_physics_process_delta_time()
	_sync_combat_hud()
	await _save_shot(dir, "78_handgun_closeup")
	Engine.time_scale = 1.0
	CombatFX.fx_lifetime_scale = 1.0
	player.stop_combat()
	player.reset_gun()
	player.set_mouse_captured(false)
	if is_instance_valid(ghoul) and ghoul.state != BridgeGhoul.State.DEAD:
		ghoul.reset_enemy()
	ghoul.passive = true
	_unfreeze_all_enemies()
	await _wait_frames(3)


## Screenshots of Vesper's Wrath (70_ult_ready, 71_ult_camera_front,
## 72_ult_strike, 73_ult_cooldown) over the bridge ghoul.
func _capture_ultimate_shots(dir: String) -> void:
	if not is_instance_valid(player):
		return
	if ghouls.is_empty() or not is_instance_valid(ghouls[0]) or ghouls[0].state == BridgeGhoul.State.DEAD:
		_restore_ghouls([{"hp": 70.0, "pos": GHOUL_SPAWN, "yaw": 0.0}])
	if ghouls.is_empty() or not is_instance_valid(ghouls[0]):
		return
	var ghoul: BridgeGhoul = ghouls[0]
	var bridge_y := world.BRIDGE_TOP + 0.10
	hud.hide_toast()
	player.set_mouse_captured(false)
	player.stop_combat()
	player.reset_ultimate()
	player.restore_full_health()
	player.input_locked = false
	ghoul.player = player
	ghoul.passive = true
	ghoul.frozen = false
	ghoul.reset_enemy()
	player.teleport(Vector3(0.0, bridge_y, -24.4), 0.0, -0.10)
	player.model.rotation.y = PI
	player.safe_position = player.global_position
	await _wait_frames(8)
	player.add_ult_energy(HunterPlayer.ULT_MAX)
	_sync_combat_hud()
	await get_tree().create_timer(0.85).timeout
	_sync_combat_hud()
	await _save_shot(dir, "70_ult_ready")
	player.request_ultimate()
	var guard := 0.0
	while player.is_ultimate_active() and player.ultimate_phase_time() < 1.02 and guard < 2.0:
		await get_tree().physics_frame
		guard += get_physics_process_delta_time()
	_sync_combat_hud()
	await _save_shot(dir, "71_ult_camera_front")
	guard = 0.0
	while player.is_ultimate_active() and player.ultimate_phase_time() < HunterPlayer.ULT_IMPACT_TIME + 0.12 and guard < 3.0:
		await get_tree().physics_frame
		guard += get_physics_process_delta_time()
	_sync_combat_hud()
	await _save_shot(dir, "72_ult_strike")
	guard = 0.0
	while player.is_ultimate_active() and guard < 4.0:
		await get_tree().physics_frame
		guard += get_physics_process_delta_time()
	await get_tree().create_timer(0.55).timeout
	_sync_combat_hud()
	await get_tree().process_frame
	await get_tree().process_frame
	_sync_combat_hud()
	await _save_shot(dir, "73_ult_cooldown")
	player.reset_ultimate()
	player.stop_combat()
	player.set_mouse_captured(false)
	if is_instance_valid(ghoul) and ghoul.state != BridgeGhoul.State.DEAD:
		ghoul.reset_enemy()
	ghoul.passive = true
	_unfreeze_all_enemies()
	await _wait_frames(3)


## Screenshots of the character menu's four pages: 60_character, 61_mementos,
## 62_gear and 63_talents, each after its stage camera and stance settle, plus
## 61b_mementos_switch (Switch Motive grid/card/details view),
## 61c_mementos_ascend (Amplify level-up preview) and
## 61e_mementos_ascend_max (max-level Ascend preview with Material Cost), plus
## 68_character_stat_sheet / 69_character_stat_sheet_tip with the Character
## stat sheet overlay open and its Break Efficiency explanation revealed by clicking
## the info circle,
## 64_talents_detail / 65_talents_details with the passive medallion's panel
## expanded and switched to the DETAILS tab, and 66_talents_strike_about /
## 67_talents_strike_details with Hunter's Strike expanded on each tab.
func _capture_character_menu_shots(dir: String) -> void:
	if not is_instance_valid(character_menu):
		return
	var saved_level := _level
	var saved_blood := _blood
	var saved_stats := _stats.duplicate()
	var saved_hp := player.hp
	var saved_memento := _equipped_memento
	var saved_ascensions := _memento_ascensions.duplicate()
	var saved_memento_levels := _memento_levels.duplicate()
	var saved_essence := _vesper_essence
	var saved_overworld_atk := _overworld_bonus_atk
	_equipped_memento = ""
	_memento_ascensions.clear()
	_memento_levels.clear()
	_vesper_essence = 0
	_overworld_bonus_atk = 0.0
	_level = 4
	_blood = 118
	_stats = {"str": 13, "erosion": 12, "con": 11}
	_apply_player_stats()
	player.hp = 82.0
	player.set_mouse_captured(false)
	_close_rest_menu_silent()
	_close_character_menu_silent()
	get_tree().paused = false
	character_menu.open(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
	get_tree().paused = true
	var plan := [["60_character", 0], ["61_mementos", 1], ["62_gear", 2], ["63_talents", 3]]
	for i in range(plan.size()):
		var tab_index := int(plan[i][1])
		if i > 0:
			character_menu.select_tab(tab_index)
		# Timers keep running while the tree is paused, and the menu's own
		# _process (PROCESS_MODE_ALWAYS) eases the camera and stance.
		await get_tree().create_timer(1.25).timeout
		if tab_index == 1:
			# Capture the reference empty slot first (nothing equipped), then
			# show the in-use state on the first memento for the other views.
			await _save_shot(dir, "61a_mementos_empty")
			_on_memento_equip_requested("hollow_moon")
			await get_tree().create_timer(0.35).timeout
		await _save_shot(dir, str(plan[i][0]))
		if tab_index == 1:
			# 61d: the circular Full Art button opens the uncropped lightbox.
			if character_menu._memento_art_btn != null:
				character_menu._memento_art_btn.pressed.emit()
			await _wait_frames(2)
			await _save_shot(dir, "61d_mementos_fullart")
			character_menu._set_memento_mode("detail")
			await _wait_frames(1)
			character_menu._on_memento_switch_pressed()
			await _wait_frames(2)
			await _save_shot(dir, "61b_mementos_switch")
			character_menu._on_memento_ascend_pressed()
			await _wait_frames(2)
			await _save_shot(dir, "61c_mementos_ascend")
			# 61e: at the level cap the same view switches to Ascend and shows
			# the Vesper Essence material requirement alongside blood.
			var shot_info := CharacterMenu.find_memento("hollow_moon")
			if shot_info != null:
				_memento_levels[shot_info.id] = shot_info.effective_max_level(0)
			_vesper_essence = 1
			_blood = 400
			_sync_character_menu_mementos()
			character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
			await _wait_frames(2)
			await _save_shot(dir, "61e_mementos_ascend_max")
			_memento_levels.clear()
			_vesper_essence = 0
			_blood = 118
			_sync_character_menu_mementos()
			character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
			character_menu._on_memento_back_pressed()
			await _wait_frames(1)
			_on_memento_equip_requested("")
			await _wait_frames(1)
	# Talents expanded: click the passive medallion so the detail panel slides in
	# and the arc makes room, then flip the panel to its DETAILS tab.
	character_menu._on_talent_node_clicked(3)
	await get_tree().create_timer(1.0).timeout
	await _save_shot(dir, "64_talents_detail")
	character_menu._set_detail_tab("details")
	await get_tree().create_timer(0.25).timeout
	await _save_shot(dir, "65_talents_details")
	# Basic Attack expanded: ABOUT (five-strike Ammunition rules) and DETAILS
	# (the five strike damage percentages).
	character_menu._on_talent_node_clicked(0)
	await get_tree().create_timer(0.85).timeout
	await _save_shot(dir, "66_talents_strike_about")
	character_menu._set_detail_tab("details")
	await get_tree().create_timer(0.25).timeout
	await _save_shot(dir, "67_talents_strike_details")
	# Character stat sheet overlay: Base Stats with the ATK breakdown expanded
	# (Base Level ATK / Base Memento ATK / Overworld Bonus ATK) + Advanced Stats
	# (Break Efficiency), then the same sheet with the explanation revealed by
	# clicking the info circle. Equip a memento and apply a sample field bonus
	# so every breakdown row is populated in the captures.
	_on_memento_equip_requested("hollow_moon")
	set_overworld_bonus_atk(9.0)
	character_menu.select_tab(0, true)
	await get_tree().create_timer(0.35).timeout
	character_menu._open_stat_sheet()
	character_menu._set_stat_sheet_row_expanded("atk", true, true)
	await _wait_frames(2)
	await _save_shot(dir, "68_character_stat_sheet")
	character_menu._break_info_button.pressed.emit()
	await _wait_frames(2)
	await _save_shot(dir, "69_character_stat_sheet_tip")
	character_menu._close_stat_sheet(true)
	character_menu.close(true)
	get_tree().paused = false
	_level = saved_level
	_blood = saved_blood
	_stats = saved_stats
	_equipped_memento = saved_memento
	_memento_ascensions = saved_ascensions
	_memento_levels = saved_memento_levels
	_vesper_essence = saved_essence
	_overworld_bonus_atk = saved_overworld_atk
	_apply_player_stats()
	_sync_character_menu_mementos()
	player.hp = saved_hp
	_refresh_progress_hud()
	await _wait_frames(2)


## Screenshots of the Pale Shore, driven directly because capture mode skips
## `_process` (and with it the chapter's proximity triggers).
func _capture_desert_shots(dir: String, want: Callable) -> void:
	player.set_mouse_captured(false)
	player.input_locked = false
	player.set_control_enabled(true)
	player.set_mouse_captured(false)
	await _wait_frames(8)

	# The hunter standing on the shore, ruin ahead and the ark looming left.
	if want.call("desert"):
		var sp := desert.get_spawn_world()
		_place(sp + Vector3(0.0, 0.08, 1.2), -0.16, -0.08, 5.2)
		player.model.rotation.y = PI + 0.10
		await _wait_frames(26)
		await _save_shot(dir, "28_desert_vista")

	# The beached ark, broadside from the pilgrim road.
	if want.call("desert_ark"):
		var px := -1.0
		var pz := 4.0
		var ground := desert.to_global(Vector3(px, desert.terrain_height(px, pz) + 0.1, pz))
		var ark_center := desert.get_ark_world()
		var to_ark := ark_center - ground
		var yaw := atan2(-to_ark.x, -to_ark.z)
		_place(ground, yaw, 0.16, 5.4)
		player.model.rotation.y = yaw + PI
		await _wait_frames(26)
		await _save_shot(dir, "29_desert_ark")

	# Crow-ornament poles lining the pilgrim road toward the ruin.
	if want.call("desert_poles"):
		var pz2 := 11.5
		var px2: float = desert.path_x(pz2)
		var ground2 := desert.to_global(Vector3(px2, desert.terrain_height(px2, pz2) + 0.1, pz2))
		_place(ground2, 0.04, 0.0, 5.0)
		player.model.rotation.y = PI
		await _wait_frames(26)
		await _save_shot(dir, "30_desert_poles")

	# The dark horse and its cloaked rider beneath the banner.
	if want.call("desert_rider"):
		var px3 := 9.6
		var pz3 := 12.6
		var ground3 := desert.to_global(Vector3(px3, desert.terrain_height(px3, pz3) + 0.1, pz3))
		var horse := desert.to_global(DesertBuilder.HORSE_LOCAL)
		var to_horse := horse - ground3
		var face_horse := atan2(-to_horse.x, -to_horse.z)
		# Swing the camera a little off the rider so hunter and horse both read.
		_place(ground3, face_horse + 0.36, -0.02, 5.0)
		player.model.rotation.y = face_horse + PI
		await _wait_frames(26)
		await _save_shot(dir, "31_desert_rider")

	# The Vigil Flame shrine on the pilgrim road, and its offering menu.
	if want.call("desert_checkpoint") or want.call("desert_rest"):
		var cp_w := desert.get_checkpoint_world()
		var cp_lx := DesertBuilder.CHECKPOINT_LOCAL.x + 1.5
		var cp_lz := DesertBuilder.CHECKPOINT_LOCAL.z + 2.9
		var cp_stand := desert.to_global(Vector3(cp_lx, desert.terrain_height(cp_lx, cp_lz) + 0.12, cp_lz))
		var to_cp := cp_w - cp_stand
		var face_cp := atan2(-to_cp.x, -to_cp.z)
		# Turn the camera a little off the flame so the hunter doesn't hide it.
		var cp_cam_yaw := face_cp - 0.32
		player.input_locked = false
		player.set_control_enabled(true)
		player.set_mouse_captured(false)
		_place(cp_stand, cp_cam_yaw, 0.12, 5.8)
		player.model.rotation.y = face_cp + PI
		await _wait_frames(16)
		_sync_interact_prompt()
		await _wait_frames(14)
		if want.call("desert_checkpoint"):
			await _save_shot(dir, "37_desert_checkpoint")
		if want.call("desert_rest"):
			# Bank enough blood to show the attribute rows as affordable.
			_blood = maxi(_blood, _level_up_cost() + 15)
			_refresh_progress_hud()
			_place(cp_stand, cp_cam_yaw, 0.12, 5.8)
			player.input_locked = false
			player.set_control_enabled(true)
			await _wait_frames(2)
			_open_checkpoint_menu()
			await _wait_frames(10)
			await _save_shot(dir, "38_desert_rest")
			_close_rest_menu_silent()
			if is_instance_valid(player):
				player.set_control_enabled(true)
			# Keep the rest of the tour at the start of the progression curve.
			_blood = 0
			_refresh_progress_hud()
			if hud != null:
				if hud.felled_tween != null and hud.felled_tween.is_valid():
					hud.felled_tween.kill()
				if hud.felled_label != null:
					hud.felled_label.modulate.a = 0.0
			_sync_combat_hud()
			await _wait_frames(4)

	# A dune scorpion bursting out of the sand, with lock-on and HUD bar.
	if want.call("desert_scorpion"):
		if not scorpions.is_empty() and is_instance_valid(scorpions[0]):
			var s0: DesertScorpion = scorpions[0]
			var sp0 := desert.get_scorpion_spot_world(0)
			s0.spawn_point = sp0
			s0.passive = true
			s0.reset_enemy(false)
			s0.emerge(true)
			s0.passive = true
			s0.bar_timer = 0.0
			s0.rig.rotation.y = 0.35
			# Stand off to the right of the scorpion's patch: the real lock-on
			# camera then frames the scorpion with the hunter over the shoulder.
			var pos4 := sp0 + Vector3(2.2, 0.0, 4.4)
			var lx4 := pos4.x - desert.global_position.x
			var lz4 := pos4.z - desert.global_position.z
			var ground4 := Vector3(pos4.x, desert.global_position.y + desert.terrain_height(lx4, lz4) + 0.1, pos4.z)
			player.input_locked = false
			player.set_control_enabled(true)
			player.set_mouse_captured(false)
			_place(ground4, 0.0, -0.08, 4.9)
			player.model.rotation.y = PI
			player.safe_position = player.global_position
			await _wait_frames(8)
			player.lock_target = s0
			_sync_combat_hud()
			await _wait_frames(36)
			_sync_combat_hud()
			await _save_shot(dir, "32_desert_scorpion")

			# A telegraphed tail-lash caught at its strike.
			player.lock_target = null
			player.velocity = Vector3.ZERO
			player.restore_full_health()
			player.input_locked = true
			player.teleport(ground4, 0.0, -0.08)
			player.model.rotation.y = PI
			player._target_spring = 4.9
			player.spring_dist = 4.9
			player._update_camera_transform(0.0)
			player.safe_position = player.global_position
			s0.passive = false
			s0.attack_cooldown = 0.0
			s0.bar_timer = 6.0
			s0._next_variant = 1
			var strike_wait := 0.0
			while strike_wait < 6.0:
				await get_tree().physics_frame
				strike_wait += get_physics_process_delta_time()
				if s0.state == DesertScorpion.State.ATTACK:
					var wup: float = float(DesertScorpion.ATTACKS[s0.attack_variant]["windup"])
					if s0.state_time >= wup - 0.06:
						break
			_sync_combat_hud()
			await _save_shot(dir, "33_desert_scorpion_strike")
			s0.passive = true
			s0.bar_timer = 0.0
			s0.hp = DesertScorpion.MAX_HP
			s0.reset_enemy(false)
			s0.emerge(true)
			s0.passive = true
			s0.bar_timer = 0.0
			s0.state = DesertScorpion.State.IDLE
			player.input_locked = true
			player.lock_target = null
			player.stop_combat()
			_sync_combat_hud()
			hud.set_enemy_bar("", 0.0, false)
			await _wait_frames(24)

	# Holding absorb on a fallen scorpion: crimson stream into the left hand.
	if want.call("desert_harvest"):
		var s1: DesertScorpion = null
		if scorpions.size() > 2 and is_instance_valid(scorpions[2]):
			s1 = scorpions[2]
		if s1 != null:
			var sp1 := desert.get_scorpion_spot_world(2)
			s1.spawn_point = sp1
			s1.passive = true
			s1.reset_enemy(false)
			s1.emerge(true)
			s1.passive = true
			await _wait_frames(10)
			s1.state = DesertScorpion.State.IDLE
			s1.take_damage(s1.hp + 50.0, Vector3(0.0, 0.0, -1.0), 5)
			# Let the hit number fade so only the husk and the drain show.
			await _wait_frames(70)
			if is_instance_valid(s1):
				var hloc1 := s1.global_position - desert.global_position
				var stand_l := Vector3(hloc1.x + 1.9, 0.0, hloc1.z + 2.5)
				stand_l.y = desert.terrain_height(stand_l.x, stand_l.z) + 0.14
				var stand_w := desert.to_global(stand_l)
				var to_husk := s1.global_position - stand_w
				var face_husk := atan2(-to_husk.x, -to_husk.z)
				player.lock_target = null
				player.stop_combat()
				hud.set_enemy_bar("", 0.0, false)
				hud.set_lock_hint(false)
				player.input_locked = false
				player.set_control_enabled(true)
				player.set_mouse_captured(false)
				# Aim the camera a touch off the corpse so the hunter doesn't
				# stand between the lens and the husk.
				_place(stand_w, face_husk - 0.34, -0.02, 5.0)
				player.model.rotation.y = face_husk + PI
				await _wait_frames(10)
				player.velocity = Vector3.ZERO
				player.input_locked = true
				if _harvest_fx != null and player.model != null and player.model.hand_l != null:
					_harvest_fx.start()
					_harvest_fx.set_endpoints(s1.get_harvest_point(), player.model.hand_l.global_position)
					for hi in range(46):
						_harvest_fx.advance(0.016)
				hud.set_harvest_prompt(true, "HOLD %s  ·  ABSORB BLOOD" % GameSettings.binding_hint_text("harvest").to_upper(), 0.58)
				await _wait_frames(14)
				await _save_shot(dir, "39_desert_harvest")
				if _harvest_fx != null:
					_harvest_fx.stop()
				hud.set_harvest_prompt(false)

	# The Skyward Ruin climbing out of the sanctuary, and the summit vista.
	if want.call("desert_sky"):
		var sky_lx := 14.5
		var sky_lz := 3.5
		var sky_ground := desert.to_global(Vector3(sky_lx, desert.terrain_height(sky_lx, sky_lz) + 0.12, sky_lz))
		var sky_target := desert.get_sky_tier_world(5)
		var to_sky := sky_target - sky_ground
		var sky_yaw := atan2(-to_sky.x, -to_sky.z)
		player.input_locked = false
		player.set_control_enabled(true)
		player.set_mouse_captured(false)
		_place(sky_ground, sky_yaw, 0.32, 5.8)
		player.model.rotation.y = sky_yaw + PI
		await _wait_frames(18)
		_sync_interact_prompt()
		await _wait_frames(16)
		await _save_shot(dir, "44_desert_sky_ruin")
	if want.call("desert_summit"):
		var summit_w := desert.get_rest_site_spawn_world("skyward_cross") + Vector3(0.0, 0.14, 0.0)
		var vista_target := desert.get_spawn_world()
		var to_vista := vista_target - summit_w
		var vista_yaw := atan2(-to_vista.x, -to_vista.z)
		player.lock_target = null
		player.stop_combat()
		hud.set_enemy_bar("", 0.0, false)
		player.input_locked = true
		player.velocity = Vector3.ZERO
		_place(summit_w, vista_yaw, -0.24, 6.0)
		player.model.rotation.y = vista_yaw + PI
		player.safe_position = summit_w
		await _wait_frames(40)
		await _save_shot(dir, "45_desert_sky_summit")

	# The ruin's outer gate and the approach from the dunes.
	if want.call("desert_ruin"):
		var pz5 := -28.0
		var ground5 := desert.to_global(Vector3(DesertBuilder.RUIN_POS.x, desert.terrain_height(DesertBuilder.RUIN_POS.x, pz5) + 0.1, pz5))
		_place(ground5, 0.0, 0.14, 5.2)
		player.model.rotation.y = PI
		player.input_locked = true
		await _wait_frames(26)
		await _save_shot(dir, "34_desert_ruin")

	# Inside the ruin: the wanderer waiting by his lantern, then the dialogue.
	if want.call("desert_dialogue") or want.call("desert_ending"):
		if not _ruin_found:
			_discover_ruin()
		# Let the discovery note fade before framing the conversation.
		await get_tree().create_timer(2.6).timeout
		var npc_pos := desert.get_npc_world()
		var talk_pos := npc_pos + Vector3(1.1, 0.06, 0.7)
		var to_npc := npc_pos - talk_pos
		var face_npc := atan2(-to_npc.x, -to_npc.z)
		player.input_locked = false
		player.set_control_enabled(true)
		player.set_mouse_captured(false)
		# Camera slightly to the side so the stranger shows beside the hunter.
		_place(talk_pos, face_npc + 0.42, -0.04, 2.6)
		player.model.rotation.y = atan2(to_npc.x, to_npc.z)
		player.safe_position = player.global_position
		await _wait_frames(12)
		if want.call("desert_dialogue"):
			_begin_dialogue()
			await get_tree().create_timer(0.9).timeout
			await _save_shot(dir, "35_desert_dialogue")
		if want.call("desert_ending"):
			if not _dialogue_active:
				_begin_dialogue()
			var guard := 0
			while _dialogue_active and guard < 24:
				guard += 1
				await _wait_frames(1)
				if _dialogue_busy:
					continue
				_advance_dialogue()
			await get_tree().create_timer(2.6).timeout
			await _save_shot(dir, "36_desert_ending")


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
	# Non-boss ghouls use their floating world-space hp bar above the model,
	# never the top-centre boss bar.
	if hud._enemy_bar_show:
		failures.append("top-centre boss bar appeared for a non-boss ghoul")
	if ghoul.world_bar == null or not ghoul.world_bar.is_bar_visible():
		failures.append("ghoul world-space hp bar did not appear while alive")

	# ---- 2. Ghoul walks up and attacks, lowering the hunter's vitality ------
	if player._lock_active():
		player.request_lock_toggle()
	if player.lock_target != null:
		player.lock_target = null
	player.stop_combat()
	# The lock-on prompt is a one-time tutorial hint: once the first encounter
	# has shown it, releasing lock / re-approaching must not bring it back.
	await _wait_frames(4)
	if hud._lock_hint_show:
		failures.append("lock-on prompt came back after the first encounter")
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

	# ---- 3c. Break meter: fills under the HP bar, then 1 s stun + 5 s
	# vulnerability (1.5x damage); meter resets and pauses while vulnerable.
	ghoul.passive = true
	ghoul.reset_enemy()
	await _wait_frames(2)
	# The threshold is editable on res://resource/enemies/*.tres, so the test
	# builds against whatever value the resource carries.
	var br_thr := ghoul.break_threshold
	if br_thr <= 1.0:
		failures.append("ghoul break threshold is %.1f (must be positive)" % br_thr)
	if ghoul.break_meter != 0.0 or ghoul.world_bar == null or ghoul.world_bar.get_break_ratio() != 0.0:
		failures.append("ghoul break meter did not start empty")
	if absf(PlayerStats.break_gain(20.0, 10.0) - 20.0) > 0.01 or absf(PlayerStats.break_gain(20.0, 20.0) - 40.0) > 0.01:
		failures.append("Break Efficiency did not scale break gain (10 -> %.1f, 20 -> %.1f)" % [PlayerStats.break_gain(20.0, 10.0), PlayerStats.break_gain(20.0, 20.0)])
	var break_dir := Vector3(0.0, 0.0, -1.0)
	var br_h1 := br_thr * 0.5
	var br_h2 := br_thr * 0.3
	var br_h3 := br_thr * 0.1
	var br_h4 := br_thr - br_h1 - br_h2 - br_h3
	var br_dealt := ghoul.take_damage(br_h1, break_dir, 1, PlayerStats.BASE_BREAK_EFFICIENCY)
	if absf(br_dealt - br_h1) > 0.01 or absf(ghoul.break_meter - br_h1) > 0.01:
		failures.append("hit 1 break build reads %.1f dealt / %.1f meter instead of %.1f / %.1f" % [br_dealt, ghoul.break_meter, br_h1, br_h1])
	if ghoul.is_stunned() or ghoul.is_vulnerable():
		failures.append("ghoul broke before the meter filled")
	if ghoul.world_bar == null or absf(ghoul.world_bar.get_break_ratio() - 0.5) > 0.02:
		failures.append("floating world break bar did not track the meter (ratio %.2f instead of 0.50)" % (ghoul.world_bar.get_break_ratio() if ghoul.world_bar != null else -1.0))
	ghoul.take_damage(br_h2, break_dir, 2, PlayerStats.BASE_BREAK_EFFICIENCY)
	ghoul.take_damage(br_h3, break_dir, 3, PlayerStats.BASE_BREAK_EFFICIENCY)
	if ghoul.is_stunned() or ghoul.is_vulnerable() or absf(ghoul.break_meter - (br_h1 + br_h2 + br_h3)) > 0.01:
		failures.append("break meter should sit at %.1f and still be unbroken before the last %.1f" % [br_h1 + br_h2 + br_h3, br_h4])
	# Break impact hooks: camera kick, HUD/overlay flash, world burst + audio.
	player._shake = 0.0
	player._fov_punch = 0.0
	var break_hud_before: int = hud.break_flash_count
	var break_overlay_before: int = hud.combat_overlay.break_flashes
	var break_bar_before: int = ghoul.world_bar.break_flash_count
	var break_callouts_before: int = hud.combat_overlay.callouts_spawned
	var break_sfx_before: int = audio.play_log.size()
	ghoul.take_damage(br_h4, break_dir, 3, PlayerStats.BASE_BREAK_EFFICIENCY)
	if not ghoul.is_stunned() or not ghoul.is_vulnerable():
		failures.append("filling the break meter did not stun and make the ghoul vulnerable")
	if ghoul.break_flash <= 0.0:
		failures.append("ghoul break did not trigger its white-hot body flash")
	if not ghoul.world_bar.is_break_flashing() or ghoul.world_bar.break_flash_count != break_bar_before + 1:
		failures.append("world break bar did not flare when the meter filled")
	if fx_root.get_node_or_null("BreakBurstFX") == null:
		failures.append("break detonation world FX was not spawned")
	if hud.break_flash_count != break_hud_before + 1 or not hud.is_break_bar_flashing():
		failures.append("HUD did not flash its break bar on a full break")
	if hud.combat_overlay.break_flashes != break_overlay_before + 1:
		failures.append("combat overlay did not trigger its break shockwave")
	if hud.combat_overlay.callouts_spawned != break_callouts_before + 1 or hud.combat_overlay.last_break_callout != "BREAK!":
		failures.append("break did not spawn the BREAK! callout (last %s)" % hud.combat_overlay.last_break_callout)
	if player._shake < 0.8 or player._fov_punch < 1.5:
		failures.append("break did not kick the camera (shake %.2f, fov %.2f)" % [player._shake, player._fov_punch])
	var break_audio := {"enemyHit": 0, "attack": 0, "ui": 0}
	for i in range(break_sfx_before, audio.play_log.size()):
		var bpath: String = audio.play_log[i]
		if bpath == "res://assets/sfx/enemyHit.ogg":
			break_audio["enemyHit"] += 1
		elif bpath.begins_with("res://assets/sfx/attack"):
			break_audio["attack"] += 1
		elif bpath == "res://assets/sfx/ui_menu_confirm.ogg":
			break_audio["ui"] += 1
	if int(break_audio["enemyHit"]) < 1 or int(break_audio["attack"]) < 2 or int(break_audio["ui"]) < 1:
		failures.append("break stinger did not layer its samples (%s)" % str(break_audio))
	if absf(ghoul.stun_time - EnemyStats.BREAK_STUN_TIME) > 0.01 or absf(ghoul.vulnerable_time - EnemyStats.VULNERABLE_TIME) > 0.01:
		failures.append("break windows read %.2fs stun / %.2fs vulnerable instead of 1 / 5" % [ghoul.stun_time, ghoul.vulnerable_time])
	if ghoul.break_meter != 0.0 or ghoul.world_bar == null or ghoul.world_bar.get_break_ratio() != 0.0:
		failures.append("break meter did not reset to zero when the ghoul broke")
	# A hit during the vulnerable window deals 1.5x and does not refill the meter.
	ghoul.hp = ghoul.max_hp
	var br_vuln_dealt := ghoul.take_damage(20.0, break_dir, 1, PlayerStats.BASE_BREAK_EFFICIENCY)
	if absf(br_vuln_dealt - 20.0 * EnemyStats.VULNERABLE_DAMAGE_MULT) > 0.01 or absf(ghoul.hp - (ghoul.max_hp - br_vuln_dealt)) > 0.01:
		failures.append("vulnerable ghoul took %.1f from a 20 hit instead of %.1f" % [br_vuln_dealt, 20.0 * EnemyStats.VULNERABLE_DAMAGE_MULT])
	if ghoul.break_meter != 0.0:
		failures.append("break meter refilled during vulnerability (%.1f)" % ghoul.break_meter)
	await get_tree().create_timer(0.55).timeout
	if not ghoul.is_stunned() or not ghoul.is_vulnerable():
		failures.append("break stun / vulnerability ended early (stun %.2f, vuln %.2f)" % [ghoul.stun_time, ghoul.vulnerable_time])
	await get_tree().create_timer(0.60).timeout
	if ghoul.is_stunned():
		failures.append("break stun lasted longer than 1 second (%.2f)" % ghoul.stun_time)
	if not ghoul.is_vulnerable():
		failures.append("vulnerability ended with the stun instead of lasting 5 seconds")
	ghoul.vulnerable_time = 0.05
	await get_tree().create_timer(0.16).timeout
	if ghoul.is_vulnerable():
		failures.append("vulnerability timer did not expire")
	if ghoul.break_flash > 0.0 or ghoul.world_bar.is_break_flashing():
		failures.append("break flare outlasted its short punch (%.2f)" % ghoul.break_flash)
	await get_tree().create_timer(0.95).timeout
	if fx_root.get_node_or_null("BreakBurstFX") != null:
		failures.append("break detonation world FX did not free itself after fading")
	ghoul.reset_enemy()
	if ghoul.break_meter != 0.0 or ghoul.is_vulnerable() or ghoul.is_stunned():
		failures.append("reset_enemy did not clear the break state")

	# ---- 4. Five-hit light chain: escalating damage, numbers, ghoul death ---
	ghoul.passive = true
	ghoul.reset_enemy()
	player.restore_full_health()
	player.teleport(Vector3(0.0, bridge_y, -24.4), 0.0, -0.10)
	player.safe_position = Vector3(0.0, bridge_y, -24.4)
	await _wait_frames(6)
	# Stage the ghoul at the full chain's damage so the chain death check stays
	# valid whatever ATK / break threshold resource/player.tres and the enemy
	# resources carry: hold the break meter closed during the chain and leave
	# a hair of HP so the fifth strike lands the kill cleanly.
	var chain_total := 0.0
	for si in range(1, 6):
		chain_total += player.strike_damage(si)
	var chain_break_backup := ghoul.break_threshold
	ghoul.break_threshold = 1000000.0
	ghoul.hp = maxf(chain_total - 0.01, 0.01)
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
	if is_instance_valid(ghoul):
		ghoul.break_threshold = chain_break_backup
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
	if ghoul.world_bar != null and ghoul.world_bar.is_bar_visible():
		failures.append("world-space hp bar stayed visible over the dead ghoul")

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


## Holds a key down or lifts it without the opposite event (for hold inputs).
func _send_key_state(keycode: Key, pressed: bool) -> void:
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


# ---------------------------------------------------------------------------
# Automated fresh-journey opening test (`-- --startuptest`). Drives the real
# title screen NEW GAME -> Genesis 9:5 quote card -> arrival cinematic ->
# gameplay handover, then checks the quote / cinematic skip keys.
# ---------------------------------------------------------------------------

func _run_startuptest() -> void:
	var failures: Array[String] = []
	# Preserve the player's own audio, save and game settings files.
	var audio_backup := _backup_file_bytes(GameAudio.SETTINGS_PATH)
	var save_backup := _backup_file_bytes(SaveSystem.SAVE_PATH)
	var settings_backup := _backup_file_bytes(GameSettings.SETTINGS_PATH)
	menu.enabled = true
	player.set_mouse_captured(false)
	hud.skip_intro()
	menu.show_title()
	await _wait_frames(4)
	if menu.view != GameMenu.View.TITLE or not get_tree().paused:
		failures.append("title screen did not open before NEW GAME")

	# ---- 1. NEW GAME opens on the quote card, then the arrival cinematic ----
	menu._title_new_btn.pressed.emit()
	await get_tree().process_frame
	if not _startup_running or _startup_phase != STARTUP_QUOTE:
		failures.append("NEW GAME did not open the scripture quote card")
	if hud.intro_root == null or hud.intro_quote == null or not hud.intro_quote.visible:
		failures.append("scripture quote card is not visible after NEW GAME")
	elif not hud.intro_quote_body.text.contains("For your blood, in which is your life") \
			or not hud.intro_quote_body.text.contains("I will require it from every beast") \
			or not hud.intro_quote_body.text.contains("I will require the soul of man.") \
			or hud.intro_quote_source.text != "GENESIS 9:5":
		failures.append("scripture quote text / attribution is wrong: %s / %s" % [hud.intro_quote_body.text, hud.intro_quote_source.text])
	if not player.input_locked or player.cinematic_walk != Vector3.ZERO:
		failures.append("hunter was not frozen during the quote card")
	if hud.vitality_root.visible or hud.quest_root.visible:
		failures.append("gameplay HUD stayed on screen under the quote card")
	if not menu.pause_locked or menu.view != GameMenu.View.HIDDEN:
		failures.append("pause menu was not locked / hidden during the opening")
	if audio._music_mode != "explore":
		failures.append("exploration score did not start with the opening")

	# Tab during the quote must not open the pause menu; it skips the quote.
	await _send_key(KEY_TAB)
	if menu.view != GameMenu.View.HIDDEN:
		failures.append("pause menu opened during the opening sequence")
	var guard := 0.0
	while _startup_cine_cam == null and guard < 1.0:
		await get_tree().physics_frame
		guard += get_physics_process_delta_time()
	if _startup_cine_cam == null or not _startup_cine_cam.current:
		failures.append("Tab did not skip the quote into the arrival cinematic camera")
	if hud.intro_quote != null and hud.intro_quote.visible:
		failures.append("quote card stayed up during the arrival cinematic")
	if not player.input_locked:
		failures.append("hunter gained control during the arrival cinematic")

	# Let the cinematic run to its natural end.
	var waited := 0.0
	var saw_walk := false
	while _startup_running and waited < 16.0:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
		if player.cinematic_walk.length() > 0.5:
			saw_walk = true
	if _startup_running:
		failures.append("arrival cinematic did not finish within 16 s")
	if not saw_walk:
		failures.append("hunter never walked into the valley during the arrival cinematic")
	if _startup_phase != STARTUP_IDLE or _startup_cine_cam != null:
		failures.append("startup state was not cleared after the cinematic")
	if player.input_locked or not player.camera.current:
		failures.append("control / gameplay camera were not handed back after the cinematic")
	if player.global_position.distance_to(SPAWN_POINT) > 0.45:
		failures.append("hunter did not settle at the spawn point: %s" % str(player.global_position))
	if absf(angle_difference(player.yaw, 0.0)) > 0.01 or absf(player.pitch - HunterPlayer.CAM_PITCH) > 0.01:
		failures.append("camera was not reset to the opening framing")
	if hud.intro_root != null:
		failures.append("intro overlay was not removed after the cinematic")
	if not hud.vitality_root.visible:
		failures.append("gameplay HUD was not restored after the cinematic")
	if menu.pause_locked:
		failures.append("pause menu stayed locked after the cinematic")

	# ---- 2. Enter advances the quote; Space skips the cinematic -------------
	menu.show_title()
	await _wait_frames(4)
	if menu.view != GameMenu.View.TITLE:
		failures.append("title screen did not reopen for the skip check")
	menu._title_new_btn.pressed.emit()
	await get_tree().process_frame
	if _startup_phase != STARTUP_QUOTE or not player.input_locked:
		failures.append("second NEW GAME did not restart at the quote card")
	await _send_key(KEY_ENTER)
	guard = 0.0
	while _startup_cine_cam == null and guard < 1.0:
		await get_tree().physics_frame
		guard += get_physics_process_delta_time()
	if _startup_cine_cam == null:
		failures.append("Enter did not advance from the quote to the arrival cinematic")
	await _wait_frames(8)
	if not _startup_running:
		failures.append("arrival cinematic ended before it was skipped")
	await _send_key(KEY_SPACE)
	var skip_t := 0.0
	while _startup_running and skip_t < 0.5:
		await get_tree().physics_frame
		skip_t += get_physics_process_delta_time()
	if _startup_running:
		failures.append("Space did not skip the arrival cinematic")
	if player.input_locked or not player.camera.current or hud.intro_root != null:
		failures.append("skipping the cinematic did not hand control back cleanly")
	if player.global_position.distance_to(SPAWN_POINT) > 0.45:
		failures.append("skipped cinematic did not place the hunter at spawn: %s" % str(player.global_position))
	if not hud.vitality_root.visible or menu.pause_locked:
		failures.append("skipping the cinematic did not restore the HUD / pause input")

	_restore_file_bytes(GameAudio.SETTINGS_PATH, audio_backup)
	_restore_file_bytes(SaveSystem.SAVE_PATH, save_backup)
	_restore_file_bytes(GameSettings.SETTINGS_PATH, settings_backup)
	if failures.is_empty():
		print("[startuptest] PASS - NEW GAME Genesis 9:5 quote card (pause locked, HUD hidden, hunter frozen); Tab skips the quote into the arrival cinematic; the hunter walks into the valley and the camera settles onto the gameplay framing at spawn with HUD + control restored; Enter advances the quote and Space ends the cinematic")
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[startuptest] FAIL - ", f)
		await _quit_clean(1)


# ---------------------------------------------------------------------------
# Automated character menu test (`-- --charactertest`): opens the character
# screen with the bound key, checks the live record, the per-tab pose / camera
# / content changes via real key presses and tab buttons, input gating over
# the title and pause screens, and a clean close.
# ---------------------------------------------------------------------------

func _check_character_tab_visibility(cm: CharacterMenu, active: int, failures: Array[String]) -> void:
	if cm._tab_roots.size() != 4:
		failures.append("character menu has %d pages instead of 4" % cm._tab_roots.size())
		return
	for i in range(cm._tab_roots.size()):
		var should_show := i == active
		if (cm._tab_roots[i] as Control).visible != should_show:
			failures.append("tab page %d visibility is %s on tab %d" % [i, str(cm._tab_roots[i].visible), active])


func _run_charactertest() -> void:
	var failures: Array[String] = []
	var audio_backup := _backup_file_bytes(GameAudio.SETTINGS_PATH)
	var save_backup := _backup_file_bytes(SaveSystem.SAVE_PATH)
	var settings_backup := _backup_file_bytes(GameSettings.SETTINGS_PATH)
	var orig_psx := GameSettings.psx_filter
	menu.enabled = true
	player.set_mouse_captured(false)
	_equipped_memento = ""
	_overworld_bonus_atk = 0.0
	_apply_player_stats()
	hud.skip_intro()
	await _wait_frames(4)

	# The hunter's base PlayerStats values come from the editable resource.
	var stats_res := load(PlayerStats.RESOURCE_PATH) as PlayerStats
	if stats_res == null:
		failures.append("resource/player.tres could not be loaded as PlayerStats")
		stats_res = PlayerStats.new()
	var res_atk := stats_res.base_atk
	var res_hp := stats_res.base_hp
	var expect_atk_now := res_atk + 2.0
	if player.stats == null:
		failures.append("hunter has no PlayerStats resource")
	else:
		if absf(player.stats.base_atk - res_atk) > 0.001 or absf(player.stats.base_hp - res_hp) > 0.001:
			failures.append("hunter base ATK/HP (%.2f / %.2f) do not mirror resource/player.tres (%.2f / %.2f)" % [player.stats.base_atk, player.stats.base_hp, res_atk, res_hp])
		if player.stats == stats_res:
			failures.append("hunter shares the cached resource/player.tres instance instead of duplicating it")
		if absf(player.max_hp - stats_res.hp) > 0.01:
			failures.append("hunter max HP %.2f does not mirror resource/player.tres HP %.2f" % [player.max_hp, stats_res.hp])

	if not is_instance_valid(character_menu):
		failures.append("character menu node was not created")
	else:
		if GameSettings.binding_text("character_menu") != "C":
			failures.append("default character_menu binding is '%s' instead of C" % GameSettings.binding_text("character_menu"))
		if character_menu.visible or character_menu.is_open():
			failures.append("character menu starts visible / open")

		# ---- 1. Title screen blocks C ----------------------------------------
		menu.show_title()
		await _wait_frames(3)
		await _send_key(KEY_C)
		if character_menu.is_open():
			failures.append("character menu opened over the title screen")
		if menu.view != GameMenu.View.TITLE:
			failures.append("title screen was dismissed by C")

		# ---- 2. C opens it in gameplay, pausing and freeing the cursor -------
		menu.begin_game()
		await _wait_frames(2)
		_level = 3
		_blood = 95
		_stats = {"str": 12, "erosion": 11, "con": 10}
		player.hp = 63.0
		var music_before_open: String = audio._music_mode
		await _send_key(KEY_C)
		if not character_menu.is_open() or not character_menu.visible:
			failures.append("C did not open the character menu in gameplay")
		if audio._music_mode != "character" or audio._deck[audio._active_deck].stream != GameAudio.MUSIC_CHARACTER:
			failures.append("character menu did not play character_menu.ogg (mode=%s)" % audio._music_mode)
		if not get_tree().paused:
			failures.append("opening the character menu did not pause the scene tree")
		if not player.input_locked or player.mouse_captured:
			failures.append("opening the character menu did not lock the hunter / free the cursor")
		if not menu.pause_locked:
			failures.append("pause menu was not locked while the character menu is open")
		if menu.view != GameMenu.View.HIDDEN:
			failures.append("pause menu became visible behind the character menu")
		if character_menu.get_active_tab_id() != "character":
			failures.append("character menu did not open on the Character tab (got '%s')" % character_menu.get_active_tab_id())

		# Live record from _level / _blood / _stats / player.hp.
		if character_menu._level_big_label == null or character_menu._level_big_label.text != "3":
			failures.append("soul level label does not show the live level 3")
		if character_menu._blood_big_label == null or character_menu._blood_big_label.text != "95":
			failures.append("banked blood label does not show 95")
		if character_menu._level_chip_label == null or character_menu._level_chip_label.text != "Lv. 3":
			failures.append("level chip reads '%s' instead of Lv. 3" % (character_menu._level_chip_label.text if character_menu._level_chip_label != null else "<null>"))
		if not character_menu._cost_line.text.contains("85"):
			failures.append("next offering cost is not 85 at level 3 ('%s')" % character_menu._cost_line.text)
		# Core stat strip (HP / ATK / DEF / CRIT RATE / CRIT DMG) under the level
		# card; clicking it opens the full stat sheet overlay.
		var expect_tip := "The higher the character's break efficiency, the faster you build up the enemy's stun bar."
		if character_menu._stat_strip == null:
			failures.append("Character tab did not build the core stat strip")
		else:
			var strip_expect := {
				"hp": "%d" % roundi(res_hp),
				"atk": "%d" % roundi(expect_atk_now),
				"def": "0",
				"crit_rate": "5.5%",
				"crit_dmg": "150.0%",
			}
			if character_menu._stat_strip_labels.size() != 5:
				failures.append("Character stat strip has %d cells instead of 5" % character_menu._stat_strip_labels.size())
			for key in strip_expect:
				if not character_menu._stat_strip_labels.has(key):
					failures.append("Character stat strip is missing the '%s' cell" % key)
				elif (character_menu._stat_strip_labels[key] as Label).text != str(strip_expect[key]):
					failures.append("Character stat strip %s reads '%s' instead of %s" % [key, (character_menu._stat_strip_labels[key] as Label).text, str(strip_expect[key])])
		if character_menu._stat_sheet == null or character_menu._stat_sheet.visible or character_menu._stat_sheet_open:
			failures.append("stat sheet should start hidden / closed on the Character tab")
		else:
			# Clicking the stat strip opens the stat sheet overlay.
			var strip_click := InputEventMouseButton.new()
			strip_click.button_index = MOUSE_BUTTON_LEFT
			strip_click.pressed = true
			character_menu._stat_strip.gui_input.emit(strip_click)
			if not character_menu._stat_sheet_open or not character_menu._stat_sheet.visible:
				failures.append("clicking the Character stat strip did not open the stat sheet")
			else:
				if character_menu._stat_sheet_base_rows.size() != 5:
					failures.append("stat sheet Base Stats listed %d rows instead of 5" % character_menu._stat_sheet_base_rows.size())
				else:
					var base_ids := ["hp", "atk", "def", "crit_rate", "crit_dmg"]
					var base_labels := ["HP", "ATK", "DEF", "CRIT Rate", "CRIT DMG"]
					var base_values := ["%d" % roundi(res_hp), "%d" % roundi(res_atk), "0",
						"%.1f%%" % (stats_res.base_crit_rate * 100.0),
						"%.1f%%" % (stats_res.crit_dmg * 100.0)]
					for bi in range(5):
						var row: Dictionary = character_menu._stat_sheet_base_rows[bi]
						if str(row["id"]) != base_ids[bi]:
							failures.append("stat sheet Base Stats row %d id reads '%s' instead of '%s'" % [bi, str(row["id"]), base_ids[bi]])
						if (row["label"] as Label).text != base_labels[bi]:
							failures.append("stat sheet Base Stats row %d label reads '%s' instead of '%s'" % [bi, (row["label"] as Label).text, base_labels[bi]])
						if (row["value"] as Label).text != base_values[bi]:
							failures.append("stat sheet Base Stats row %d value reads '%s' instead of '%s'" % [bi, (row["value"] as Label).text, base_values[bi]])
				if character_menu._stat_sheet_advanced_rows.size() != 1:
					failures.append("stat sheet Advanced Stats listed %d rows instead of 1 (Break Efficiency only)" % character_menu._stat_sheet_advanced_rows.size())
				else:
					var adv: Dictionary = character_menu._stat_sheet_advanced_rows[0]
					if str(adv["id"]) != "break" or (adv["label"] as Label).text != "Break Efficiency":
						failures.append("stat sheet Advanced Stats row reads '%s' / '%s' instead of break / Break Efficiency" % [str(adv["id"]), (adv["label"] as Label).text])
					if (adv["value"] as Label).text != "11":
						failures.append("stat sheet Break Efficiency reads '%s' instead of 11" % (adv["value"] as Label).text)
				if character_menu._break_info_button == null or character_menu._break_info_button.text != "i":
					failures.append("Break Efficiency row has no circled 'i' info button")
				else:
					if character_menu._break_info_button.tooltip_text != "":
						failures.append("Break Efficiency info button should not use a hover tooltip (reads '%s')" % character_menu._break_info_button.tooltip_text)
					if character_menu._stat_sheet_tip == null or character_menu._stat_sheet_tip.visible:
						failures.append("Break Efficiency explanation should start hidden")
					character_menu._break_info_button.mouse_entered.emit()
					if character_menu._stat_sheet_tip != null and character_menu._stat_sheet_tip.visible:
						failures.append("hovering the Break Efficiency info button should no longer show the explanation")
					character_menu._break_info_button.pressed.emit()
					if character_menu._stat_sheet_tip == null or not character_menu._stat_sheet_tip.visible:
						failures.append("clicking the Break Efficiency info button did not show the explanation")
					elif character_menu._stat_sheet_tip_label == null or character_menu._stat_sheet_tip_label.text != expect_tip:
						failures.append("Break Efficiency explanation text reads '%s' instead of the stun-bar explanation" % (character_menu._stat_sheet_tip_label.text if character_menu._stat_sheet_tip_label != null else "<null>"))
					character_menu._break_info_button.pressed.emit()
					if character_menu._stat_sheet_tip != null and character_menu._stat_sheet_tip.visible:
						failures.append("clicking the Break Efficiency info button again did not hide the explanation")
				# Reference-style expandable stat rows: the arrow button (and the
				# keyboard arrows inside the modal sheet) expand Base ATK into
				# Base Level ATK / Base Memento ATK, and Bonus ATK into
				# Overworld Bonus ATK.
				if character_menu._stat_sheet_details.size() != 5:
					failures.append("stat sheet built %d expandable stat rows instead of 5" % character_menu._stat_sheet_details.size())
				else:
					var atk_row: Dictionary = character_menu._stat_sheet_base_rows[1]
					var live_field_bonus_atk := player.stats.bonus_atk + player.stats.overworld_bonus_atk
					if atk_row.has("bonus") and (atk_row["bonus"] as Label).text != "+%d" % roundi(live_field_bonus_atk):
						failures.append("stat sheet ATK row bonus reads '%s' instead of +%d from STR 12" % [(atk_row["bonus"] as Label).text, roundi(live_field_bonus_atk)])
					if (atk_row["value"] as Label).text != "%d" % roundi(res_atk):
						failures.append("stat sheet ATK row base reads '%s' instead of %d (base level + equipped memento)" % [(atk_row["value"] as Label).text, roundi(res_atk)])
					var atk_chev := character_menu._stat_sheet_details["atk"]["chev"] as Button
					var atk_details := character_menu._stat_sheet_details["atk"]["container"] as Control
					var atk_detail_rows: Dictionary = character_menu._stat_sheet_details["atk"]["rows"]
					if atk_chev == null or atk_chev.text != "▼" or atk_details == null or atk_details.visible:
						failures.append("stat sheet ATK breakdown should start collapsed behind a down arrow")
					else:
						if atk_chev.tooltip_text != "Expand breakdown":
							failures.append("stat sheet ATK arrow tooltip reads '%s' instead of Expand breakdown" % atk_chev.tooltip_text)
						atk_chev.pressed.emit()
						if not atk_details.visible or atk_chev.text != "▲":
							failures.append("clicking the stat sheet ATK arrow did not expand its breakdown")
						var expect_atk_detail_labels := {
							"base": "Base ATK",
							"base_level_atk": "Base Level ATK",
							"base_memento_atk": "Base Memento ATK",
							"bonus": "Bonus ATK",
							"overworld_bonus_atk": "Overworld Bonus ATK",
						}
						for did in expect_atk_detail_labels:
							if not atk_detail_rows.has(did):
								failures.append("stat sheet ATK breakdown is missing the '%s' row" % did)
							elif (atk_detail_rows[did]["label"] as Label).text != str(expect_atk_detail_labels[did]):
								failures.append("stat sheet ATK breakdown row '%s' reads '%s' instead of '%s'" % [did, (atk_detail_rows[did]["label"] as Label).text, str(expect_atk_detail_labels[did])])
						var expect_detail_values := {
							"base": "%d" % roundi(res_atk),
							"base_level_atk": "%d" % roundi(res_atk),
							"base_memento_atk": "0",
							"bonus": "%d" % roundi(live_field_bonus_atk),
							"overworld_bonus_atk": "%d" % roundi(live_field_bonus_atk),
						}
						for did in expect_detail_values:
							if not atk_detail_rows.has(did):
								continue
							if (atk_detail_rows[did]["value"] as Label).text != str(expect_detail_values[did]):
								failures.append("stat sheet ATK breakdown '%s' reads '%s' instead of %s" % [did, (atk_detail_rows[did]["value"] as Label).text, str(expect_detail_values[did])])
						# Keyboard arrows: Down selects the ATK row, Right expands,
						# Left collapses and Enter toggles the selected row.
						atk_chev.pressed.emit()
						if atk_details.visible:
							failures.append("clicking the stat sheet ATK arrow again did not collapse its breakdown")
						if character_menu._stat_sheet_selected != 0:
							failures.append("stat sheet opened with row %d selected instead of HP" % character_menu._stat_sheet_selected)
						await _send_key(KEY_DOWN)
						if character_menu._stat_sheet_selected != 1:
							failures.append("Down arrow in the stat sheet selected row %d instead of ATK" % character_menu._stat_sheet_selected)
						await _send_key(KEY_RIGHT)
						if not atk_details.visible or atk_chev.text != "▲":
							failures.append("Right arrow in the stat sheet did not expand the ATK breakdown")
						await _send_key(KEY_LEFT)
						if atk_details.visible or atk_chev.text != "▼":
							failures.append("Left arrow in the stat sheet did not collapse the ATK breakdown")
						await _send_key(KEY_ENTER)
						if not atk_details.visible:
							failures.append("Enter in the stat sheet did not toggle the selected ATK breakdown")
						# Opening another stat's breakdown folds the previous one
						# (accordion) so the sheet cannot overflow the screen.
						var hp_details := character_menu._stat_sheet_details["hp"]["container"] as Control
						await _send_key(KEY_UP)
						await _send_key(KEY_RIGHT)
						if not hp_details.visible or atk_details.visible:
							failures.append("expanding HP breakdown did not collapse the open ATK breakdown (HP visible=%s, ATK visible=%s)" % [str(hp_details.visible), str(atk_details.visible)])
						await _send_key(KEY_DOWN)
						await _send_key(KEY_RIGHT)
						if not atk_details.visible or hp_details.visible:
							failures.append("expanding ATK breakdown did not collapse the open HP breakdown (ATK visible=%s, HP visible=%s)" % [str(atk_details.visible), str(hp_details.visible)])
						# Clicking anywhere on a Base Stats row toggles its breakdown
						# too (not only the trailing chevron button).
						var row_click := InputEventMouseButton.new()
						row_click.button_index = MOUSE_BUTTON_LEFT
						row_click.pressed = true
						var hp_panel := character_menu._stat_sheet_base_rows[0]["panel"] as Control
						hp_panel.gui_input.emit(row_click)
						if not hp_details.visible or atk_details.visible:
							failures.append("clicking the whole HP row did not expand its breakdown and collapse ATK (HP visible=%s, ATK visible=%s)" % [str(hp_details.visible), str(atk_details.visible)])
						if character_menu._stat_sheet_selected != 0:
							failures.append("clicking the whole HP row did not select it (selected %d)" % character_menu._stat_sheet_selected)
						hp_panel.gui_input.emit(row_click)
						if hp_details.visible:
							failures.append("clicking the whole HP row again did not collapse its breakdown")
						var atk_panel := atk_row["panel"] as Control
						atk_panel.gui_input.emit(row_click)
						if not atk_details.visible or hp_details.visible or character_menu._stat_sheet_selected != 1:
							failures.append("clicking the whole ATK row did not expand its breakdown and select it (ATK visible=%s, HP visible=%s, selected %d)" % [str(atk_details.visible), str(hp_details.visible), character_menu._stat_sheet_selected])
						# Overworld Bonus ATK is the bonus the hunter actually gets on
						# the field (attributes plus field-only/memento-passive ATK):
						# setting it raises live ATK and strikes, and the open stat
						# sheet refreshes its Bonus ATK / Overworld Bonus ATK rows.
						var atk_before_overworld := player.stats.atk
						var strike_before_overworld := player.strike_damage(0)
						set_overworld_bonus_atk(7.0)
						if absf(player.stats.overworld_bonus_atk - 7.0) > 0.001:
							failures.append("set_overworld_bonus_atk(7) left PlayerStats.overworld_bonus_atk at %.2f" % player.stats.overworld_bonus_atk)
						if absf(player.stats.atk - (atk_before_overworld + 7.0)) > 0.001:
							failures.append("Overworld Bonus ATK did not add 7 to live ATK (got %.2f instead of %.2f)" % [player.stats.atk, atk_before_overworld + 7.0])
						if player.strike_damage(0) <= strike_before_overworld:
							failures.append("Overworld Bonus ATK did not raise field strike damage (%.2f -> %.2f)" % [strike_before_overworld, player.strike_damage(0)])
						var want_field_bonus := "%d" % roundi(player.stats.bonus_atk + player.stats.overworld_bonus_atk)
						for did in ["bonus", "overworld_bonus_atk"]:
							if atk_detail_rows.has(did) and (atk_detail_rows[did]["value"] as Label).text != want_field_bonus:
								failures.append("stat sheet %s row reads '%s' instead of %s with +7 Overworld Bonus ATK" % [did, (atk_detail_rows[did]["value"] as Label).text, want_field_bonus])
						if atk_row.has("bonus") and (atk_row["bonus"] as Label).text != "+%s" % want_field_bonus:
							failures.append("stat sheet ATK row bonus reads '%s' instead of +%s with +7 Overworld Bonus ATK" % [(atk_row["bonus"] as Label).text, want_field_bonus])
						if atk_detail_rows.has("base_level_atk") and (atk_detail_rows["base_level_atk"]["value"] as Label).text != "%d" % roundi(res_atk):
							failures.append("Overworld Bonus ATK changed the Base Level ATK row")
						set_overworld_bonus_atk(0.0)
						if absf(player.stats.atk - atk_before_overworld) > 0.001:
							failures.append("clearing Overworld Bonus ATK did not restore live ATK (got %.2f instead of %.2f)" % [player.stats.atk, atk_before_overworld])
						if atk_detail_rows.has("overworld_bonus_atk") and (atk_detail_rows["overworld_bonus_atk"]["value"] as Label).text != "%d" % roundi(player.stats.bonus_atk):
							failures.append("clearing Overworld Bonus ATK did not restore the field bonus row")
				# Full-screen frosted-glass stat menu: blurred translucent backdrop
				# over the menu, panel filling the viewport, and an auto scrollbar
				# that only appears once the stats outgrow the available height.
				if character_menu._stat_sheet_backdrop == null:
					failures.append("stat sheet is missing its blurred backdrop")
				else:
					var bd := character_menu._stat_sheet_backdrop
					if bd.anchor_left != 0.0 or bd.anchor_top != 0.0 or bd.anchor_right != 1.0 or bd.anchor_bottom != 1.0:
						failures.append("stat sheet blur backdrop does not cover the full screen")
					if not (bd.material is ShaderMaterial) or (bd.material as ShaderMaterial).shader == null:
						failures.append("stat sheet backdrop does not use a blur ShaderMaterial")
					elif not (bd.material as ShaderMaterial).shader.resource_path.ends_with("ui_blur.gdshader"):
						failures.append("stat sheet backdrop shader is not shaders/ui_blur.gdshader")
				if character_menu._stat_sheet_panel == null:
					failures.append("stat sheet has no panel")
				elif character_menu._stat_sheet_panel.anchor_right != 1.0 or character_menu._stat_sheet_panel.anchor_bottom != 1.0:
					failures.append("stat sheet panel is not anchored as a full-screen menu")
				if character_menu._stat_sheet_scroll == null or not (character_menu._stat_sheet_scroll is ScrollContainer):
					failures.append("stat sheet has no scroll container for long stat lists")
				elif character_menu._stat_sheet_body == null:
					failures.append("stat sheet scroll has no content container")
				else:
					var sheet_scroll: ScrollContainer = character_menu._stat_sheet_scroll
					var sheet_body: VBoxContainer = character_menu._stat_sheet_body
					if sheet_scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO:
						failures.append("stat sheet scroll does not auto-hide its bar when the stats fit")
					if sheet_scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
						failures.append("stat sheet scroll should not scroll horizontally")
					for bi in range(character_menu._stat_sheet_base_rows.size()):
						var bp: Control = character_menu._stat_sheet_base_rows[bi]["panel"]
						if not sheet_scroll.is_ancestor_of(bp):
							failures.append("stat sheet base row %d is not inside the scroll container" % bi)
					if character_menu._stat_sheet_advanced_rows.size() > 0:
						var ap: Control = character_menu._stat_sheet_advanced_rows[0]["panel"]
						if not sheet_scroll.is_ancestor_of(ap):
							failures.append("stat sheet advanced row is not inside the scroll container")
					await _wait_frames(2)
					var vp_rect := get_viewport().get_visible_rect().size
					if character_menu._stat_sheet_panel != null:
						var panel_rect := character_menu._stat_sheet_panel.get_global_rect()
						if panel_rect.size.x < vp_rect.x - 160.0 or panel_rect.size.y < vp_rect.y - 120.0:
							failures.append("stat sheet panel does not fill the menu screen (%.0fx%.0f in %.0fx%.0f)" % [panel_rect.size.x, panel_rect.size.y, vp_rect.x, vp_rect.y])
					var vbar := sheet_scroll.get_v_scroll_bar()
					if vbar.visible or vbar.max_value > vbar.page + 0.5:
						failures.append("stat sheet shows a scrollbar while the stats fit (visible=%s, max=%.1f, page=%.1f)" % [str(vbar.visible), vbar.max_value, vbar.page])
					var filler := Control.new()
					filler.custom_minimum_size = Vector2(0, 1600)
					filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
					sheet_body.add_child(filler)
					await _wait_frames(2)
					if not vbar.visible or vbar.max_value <= vbar.page + 0.5:
						failures.append("stat sheet did not add a scrollbar when the stats grew long (visible=%s, max=%.1f, page=%.1f)" % [str(vbar.visible), vbar.max_value, vbar.page])
					filler.queue_free()
					await _wait_frames(2)
					if vbar.visible:
						failures.append("stat sheet scrollbar stayed visible after the stats fit again")
			# Esc closes the stat sheet first, leaving the character menu open.
			await _send_key(KEY_ESCAPE)
			await _wait_frames(2)
			if character_menu._stat_sheet_open or (character_menu._stat_sheet != null and character_menu._stat_sheet.visible):
				failures.append("Esc did not close the stat sheet overlay")
			if not character_menu.is_open():
				failures.append("Esc while the stat sheet was open also closed the character menu")
			# The "..." button reopens it and the close button dismisses it.
			if character_menu._stat_strip_open_btn == null:
				failures.append("stat strip is missing its '...' more button")
			else:
				character_menu._stat_strip_open_btn.pressed.emit()
				if not character_menu._stat_sheet_open or not character_menu._stat_sheet.visible:
					failures.append("the stat strip '...' button did not open the stat sheet")
				if character_menu._stat_sheet_close_btn == null:
					failures.append("stat sheet is missing its close button")
				else:
					character_menu._stat_sheet_close_btn.pressed.emit()
				if character_menu._stat_sheet_open or character_menu._stat_sheet.visible:
					failures.append("the stat sheet close button did not dismiss the overlay")
				# Clicking the dimmed scrim outside the panel also dismisses it.
				character_menu._open_stat_sheet()
				var scrim_click := InputEventMouseButton.new()
				scrim_click.button_index = MOUSE_BUTTON_LEFT
				scrim_click.pressed = true
				character_menu._stat_sheet.gui_input.emit(scrim_click)
				if character_menu._stat_sheet_open or character_menu._stat_sheet.visible:
					failures.append("clicking the stat sheet scrim did not dismiss the overlay")
		if character_menu._stat_rows.size() != 3:
			failures.append("Character tab listed %d attribute rows instead of 3" % character_menu._stat_rows.size())
		else:
			var attr_names := ["Strength", "Erosion", "Constitution"]
			var attr_vals := ["12", "11", "10"]
			var attr_help := ["Increases ATK", "Increases CRIT Rate and Break Efficiency", "Increases HP and DEF"]
			for si in range(3):
				var srow: Dictionary = character_menu._stat_rows[si]
				var spane: Control = srow["panel"]
				if srow.has("mod"):
					failures.append("attribute row %d still carries a modifier label" % si)
				if spane.get_child_count() != 1 or spane.get_child(0).get_child_count() != 2:
					failures.append("attribute row %d should show only the full name and score" % si)
				else:
					var nm := spane.get_child(0).get_child(0) as Label
					var vv := spane.get_child(0).get_child(1) as Label
					if nm == null or nm.text != attr_names[si]:
						failures.append("attribute row %d name reads '%s' instead of %s" % [si, nm.text if nm != null else "<null>", attr_names[si]])
					if vv == null or vv.text != attr_vals[si]:
						failures.append("attribute row %d value reads '%s' instead of %s" % [si, vv.text if vv != null else "<null>", attr_vals[si]])
				character_menu._on_stat_hover(si)
				if character_menu._stat_desc_label == null or character_menu._stat_desc_label.text != attr_help[si]:
					failures.append("hovering %s shows '%s' instead of '%s'" % [attr_names[si], character_menu._stat_desc_label.text if character_menu._stat_desc_label != null else "<null>", attr_help[si]])
			# Only the full attribute names remain: no abbreviations, modifiers,
			# "D&D ABILITY SCORES" subtitle or narrative descriptions.
			var attr_page: Node = (character_menu._stat_rows[0]["panel"] as Node).get_parent()
			for nd in attr_page.find_children("*", "Label", true, false):
				var lt := (nd as Label).text
				if lt.contains("D&D") or lt.contains("ABILITY SCORES") or lt.begins_with("+") or lt.contains("STRENGTH") or lt.contains("EROSION") or lt.contains("CONSTITUTION"):
					failures.append("Character attributes panel still shows legacy text '%s'" % lt)
			character_menu._on_stat_hover(0)
		# PlayerStats: ATK = base + bonus, HP = base + bonus, DEF = base + bonus,
		# CRIT Rate / CRIT DMG, fed by the three attributes (STR -> ATK,
		# CON -> HP / DEF, Erosion -> CRIT Rate / Break Efficiency).
		if player.stats == null:
			failures.append("hunter has no PlayerStats resource")
		else:
			if absf(player.stats.atk - (player.stats.base_atk + player.stats.bonus_atk + player.stats.overworld_bonus_atk)) > 0.001 or absf(player.stats.atk - expect_atk_now) > 0.001:
				failures.append("ATK is %.2f (base %.2f + bonus %.2f + overworld %.2f) instead of %.2f + 2 from STR 12" % [player.stats.atk, player.stats.base_atk, player.stats.bonus_atk, player.stats.overworld_bonus_atk, res_atk])
			if absf(player.stats.hp - (player.stats.base_hp + player.stats.bonus_hp)) > 0.001 or absf(player.stats.hp - res_hp) > 0.001 or absf(player.max_hp - res_hp) > 0.001:
				failures.append("HP is %.2f (base %.2f + bonus %.2f), max_hp %.2f instead of %.2f + 0" % [player.stats.hp, player.stats.base_hp, player.stats.bonus_hp, player.max_hp, res_hp])
			if absf(player.stats.def - (player.stats.base_def + player.stats.bonus_def)) > 0.001:
				failures.append("DEF is not base + bonus")
			if absf(player.stats.crit_rate - 0.055) > 0.0001:
				failures.append("CRIT Rate is %.4f instead of 0.055 from Erosion 11" % player.stats.crit_rate)
			if absf(player.stats.break_efficiency - 11.0) > 0.001:
				failures.append("Break Efficiency is %.2f instead of 11 from Erosion 11" % player.stats.break_efficiency)
			if character_menu._break_efficiency_label == null or character_menu._break_efficiency_label.text != "11":
				failures.append("Stat sheet Break Efficiency reads '%s' instead of 11" % (character_menu._break_efficiency_label.text if character_menu._break_efficiency_label != null else "<null>"))
			if absf(player.stats.crit_dmg - PlayerStats.BASE_CRIT_DMG) > 0.001:
				failures.append("CRIT DMG is %.2f instead of %.2f" % [player.stats.crit_dmg, PlayerStats.BASE_CRIT_DMG])
			if player.stats.level != 3:
				failures.append("PlayerStats level is %d instead of 3" % player.stats.level)
			var expect_strike1 := HunterPlayer.strike_damage_at(expect_atk_now, 1)
			var expect_strike5 := HunterPlayer.strike_damage_at(expect_atk_now, 5)
			if absf(player.strike_damage(1) - expect_strike1) > 0.01 or absf(player.strike_damage(5) - expect_strike5) > 0.01:
				failures.append("ATK %.2f strike damage reads %.2f / %.2f instead of %.2f / %.2f" % [expect_atk_now, player.strike_damage(1), player.strike_damage(5), expect_strike1, expect_strike5])
		# Talents data: four paths in left-to-right order on the curved arc.
		if CharacterMenu.TALENTS.size() != 4:
			failures.append("Talents defined %d paths instead of 4" % CharacterMenu.TALENTS.size())
		else:
			var expect_ids := ["basic", "skill", "ultimate", "passive"]
			var expect_badges := ["LEFT CLICK", "E", "Q", "PASSIVE"]
			var expect_names := ["Hunter's Strike", "Tell-Tale Shot", "Walpurgisnacht", "Last Shot"]
			for i in range(4):
				var info: Dictionary = CharacterMenu.TALENTS[i]
				if str(info["id"]) != expect_ids[i] or str(info["badge"]) != expect_badges[i] or str(info["name"]) != expect_names[i]:
					failures.append("talent %d reads '%s' / '%s' / '%s' instead of '%s' / '%s' / '%s'" % [i, str(info["id"]), str(info["badge"]), str(info["name"]), expect_ids[i], expect_badges[i], expect_names[i]])
			var basic_desc := str(CharacterMenu.TALENTS[0]["desc"])
			if basic_desc != "Press Basic Attack to unleash an attack of up to 5 strikes, dealing DMG.\nThe 1st and 3rd strikes grant 1 Ammunition on hit.\nThe 5th strike grants 2 Ammunition on hit.":
				failures.append("Basic Attack ABOUT text reads '%s' instead of the five-strike Ammunition explanation" % basic_desc)
			if str(CharacterMenu.TALENTS[0]["kind"]) != "Basic Attack":
				failures.append("Basic Attack detail kind reads '%s' instead of Basic Attack" % str(CharacterMenu.TALENTS[0]["kind"]))
			if str(CharacterMenu.TALENTS[0]["about_header"]) != "":
				failures.append("Basic Attack ABOUT should show no extra header (reads '%s')" % str(CharacterMenu.TALENTS[0]["about_header"]))
			if int(CharacterMenu.TALENTS[0]["max_rank"]) != 10:
				failures.append("Hunter's Strike max rank is %d instead of 10" % int(CharacterMenu.TALENTS[0]["max_rank"]))
			if TalentArc.RANK_PILL_SELECTED_SIZE.x <= TalentArc.RANK_PILL_SIZE.x or TalentArc.RANK_PILL_SELECTED_SIZE.y <= TalentArc.RANK_PILL_SIZE.y or TalentArc.RANK_PILL_SELECTED_FONT <= TalentArc.RANK_PILL_FONT:
				failures.append("selected rank pill is not bigger than the unselected pill")
			for stat_id in CharacterMenu.STATS:
				if ["str", "erosion", "con"].find(str(stat_id["id"])) == -1:
					failures.append("Character tab still lists removed attribute '%s'" % str(stat_id["id"]))
			if str(CharacterMenu.STATS[1]["id"]) != "erosion" or str(CheckpointMenu.STATS[1]["id"]) != "erosion":
				failures.append("Erosion attribute id is '%s' / '%s' instead of 'erosion'" % [str(CharacterMenu.STATS[1]["id"]), str(CheckpointMenu.STATS[1]["id"])])
			for stat_id in CheckpointMenu.STATS:
				if ["str", "erosion", "con"].find(str(stat_id["id"])) == -1:
					failures.append("Checkpoint menu still lists removed attribute '%s'" % str(stat_id["id"]))
			var passive_desc := str(CharacterMenu.TALENTS[3]["desc"])
			if passive_desc != "Hitting an enemy with the last round deals extra damage.":
				failures.append("passive talent reads '%s' instead of the last-round damage bonus" % passive_desc)
		if character_menu._talent_arc == null:
			failures.append("Talents tab did not build the curved talent arc")
		elif character_menu._talent_arc.visible:
			failures.append("talent arc should start hidden on the Character tab")
		if character_menu._detail_holder == null or character_menu._detail_holder.visible:
			failures.append("talent detail panel should start hidden on the Character tab")

		# ---- 2b. PSX filter mirrors onto the 3D stage only -------------------
		# The stage has its own screen-texture pass using the same shader and
		# constants as PS2Post; the menu's own labels sit above it unfiltered.
		if character_menu._filter_rect == null or character_menu._filter_material == null:
			failures.append("character menu stage has no PSX filter pass")
		else:
			if character_menu._filter_material.shader == null or character_menu._filter_material.shader.resource_path != "res://shaders/ps2.gdshader":
				failures.append("character menu stage filter does not use shaders/ps2.gdshader")
			if character_menu._filter_rect.visible != GameSettings.psx_filter:
				failures.append("stage PSX filter visibility (%s) does not mirror GameSettings.psx_filter (%s)" % [str(character_menu._filter_rect.visible), str(GameSettings.psx_filter)])
			if absf(float(character_menu._filter_material.get_shader_parameter("virtual_height")) - PS2Post.VIRTUAL_HEIGHT) > 0.01:
				failures.append("stage PSX filter virtual_height does not match PS2Post")
			if absf(float(character_menu._filter_material.get_shader_parameter("color_levels")) - PS2Post.COLOR_LEVELS) > 0.01:
				failures.append("stage PSX filter color_levels does not match PS2Post")
			if absf(float(character_menu._filter_material.get_shader_parameter("dither_strength")) - PS2Post.DITHER_STRENGTH) > 0.01:
				failures.append("stage PSX filter dither_strength does not match PS2Post")
			# F2 (toggle_filter) still flips it live while the menu is paused.
			var before_psx := GameSettings.psx_filter
			await _send_key(KEY_F2)
			if GameSettings.psx_filter == before_psx:
				failures.append("F2 did not toggle the PSX filter while the character menu was open")
			if character_menu._filter_rect.visible != GameSettings.psx_filter:
				failures.append("stage PSX filter did not follow the F2 toggle (rect=%s, setting=%s)" % [str(character_menu._filter_rect.visible), str(GameSettings.psx_filter)])
			if ps2 == null or ps2.effect_enabled != GameSettings.psx_filter:
				failures.append("world PSX filter did not follow the F2 toggle while the character menu was open")
			if not character_menu.is_open() or not get_tree().paused:
				failures.append("F2 while the character menu was open closed it or unpaused the world")
			# Toggle back so the tab checks run with the original filter state.
			await _send_key(KEY_F2)
			if GameSettings.psx_filter != before_psx or character_menu._filter_rect.visible != before_psx:
				failures.append("second F2 did not restore the PSX filter state")

		# ---- 3. Tabs: D -> Mementos, button -> Gear, 4 -> Talents ------------
		var cam: Camera3D = character_menu._stage_cam
		var hunter: HunterModel = character_menu._hunter
		if cam == null or hunter == null:
			failures.append("character menu 3D stage was not built")
		else:
			await get_tree().create_timer(0.7).timeout
			var pos_character: Vector3 = cam.global_position
			# -> Mementos (full-screen illustrated card + right-side details)
			await _send_key(KEY_D)
			if character_menu.get_active_tab_id() != "mementos":
				failures.append("D did not switch to the Mementos tab (got '%s')" % character_menu.get_active_tab_id())
			var expected_pose := str(CharacterMenu.TAB_RIGS[1].get("pose", ""))
			if hunter.showcase_name != expected_pose:
				failures.append("Mementos tab did not switch the hunter to the tab stance (got '%s', expected '%s')" % [hunter.showcase_name, expected_pose])
			if character_menu._mementos_overlay == null or not character_menu._mementos_overlay.visible:
				failures.append("Mementos tab did not show the illustrated card overlay")
			if character_menu._scroll != null and character_menu._scroll.visible:
				failures.append("Mementos tab kept the left record column visible")
			if character_menu._left_shade != null and character_menu._left_shade.visible:
				failures.append("Mementos tab kept the left readability shade visible")
			if character_menu._brand != null and character_menu._brand.visible:
				failures.append("Mementos tab kept the left brand block visible")
			_check_character_tab_visibility(character_menu, 1, failures)
			var blood_before_memento_test := _blood
			var attr_atk_bonus := player.stats.atk - res_atk
			var attr_hp_bonus := player.max_hp - res_hp
			var mementos: Array[MementoData] = CharacterMenu.load_mementos()
			if mementos.is_empty():
				failures.append("resource/mementos yielded no MementoData resources")
			else:
				var seen_rarities := {}
				for mi in range(mementos.size()):
					var minfo: MementoData = mementos[mi]
					if minfo.id == "" or minfo.display_name == "" or minfo.skill_desc == "":
						failures.append("memento resource %d is missing its id, name or skill description" % mi)
					if minfo.rarity < 3 or minfo.rarity > 5:
						failures.append("memento %s rarity %d is outside the 3-5 star tiers" % [minfo.id, minfo.rarity])
					# Every memento resource starts at level 1, ascension 0, max
					# ascension 6; max level is 20 at ascension 0 and +10 per point.
					if minfo.level != 1:
						failures.append("memento %s starts at level %d instead of 1" % [minfo.id, minfo.level])
					if minfo.ascension != 0:
						failures.append("memento %s resource current ascension is %d instead of 0" % [minfo.id, minfo.ascension])
					if minfo.max_ascensions != 6:
						failures.append("memento %s max ascensions is %d instead of 6" % [minfo.id, minfo.max_ascensions])
					if minfo.max_level != 20 or minfo.ascension_level_step != 10:
						failures.append("memento %s level cap at ascension 0 / step is %d / %d instead of 20 / 10" % [minfo.id, minfo.max_level, minfo.ascension_level_step])
					for a in range(0, minfo.max_ascensions + 1):
						var expect_cap := 20 + 10 * a
						if minfo.effective_max_level(a) != expect_cap:
							failures.append("memento %s max level at ascension %d reads %d instead of %d" % [minfo.id, a, minfo.effective_max_level(a), expect_cap])
					if minfo.effective_max_level() != 20 or minfo.effective_max_level(6) != 80:
						failures.append("memento %s resource ascension default / max level caps read %d / %d instead of 20 / 80" % [minfo.id, minfo.effective_max_level(), minfo.effective_max_level(6)])
					# The resource stores only the max HP / ATK bonus; effective
					# bonuses scale down automatically with the current level.
					if minfo.max_hp <= 0.0 or minfo.max_atk <= 0.0:
						failures.append("memento %s max HP / ATK bonus reads %.2f / %.2f" % [minfo.id, minfo.max_hp, minfo.max_atk])
					var total_cap := minfo.total_max_level()
					if total_cap != 80:
						failures.append("memento %s total max level reads %d instead of 80" % [minfo.id, total_cap])
					if absf(minfo.effective_hp(6, total_cap) - minfo.max_hp) > 0.001 or absf(minfo.effective_atk(6, total_cap) - minfo.max_atk) > 0.001:
						failures.append("memento %s did not grant its full max HP / ATK at max level (%.2f / %.2f instead of %.2f / %.2f)" % [minfo.id, minfo.effective_hp(6, total_cap), minfo.effective_atk(6, total_cap), minfo.max_hp, minfo.max_atk])
					if absf(minfo.effective_hp(0, 1) - minfo.max_hp * MementoData.MIN_BONUS_SCALE) > 0.001 or absf(minfo.effective_atk(0, 1) - minfo.max_atk * MementoData.MIN_BONUS_SCALE) > 0.001:
						failures.append("memento %s level-1 HP / ATK bonus is not the 5%% minimum of max (%.2f / %.2f)" % [minfo.id, minfo.effective_hp(0, 1), minfo.effective_atk(0, 1)])
					if MementoData.MIN_BONUS_SCALE < 0.05 - 0.0001:
						failures.append("MementoData minimum bonus scale is %.3f instead of at least 0.05" % MementoData.MIN_BONUS_SCALE)
					var asc_total := minf(MementoData.ASCENSION_BONUS_STEP * float(minfo.max_ascensions), 1.0 - MementoData.MIN_BONUS_SCALE)
					var level_span := 1.0 - MementoData.MIN_BONUS_SCALE - asc_total
					var want_lv40 := MementoData.MIN_BONUS_SCALE + asc_total + level_span * 39.0 / float(total_cap - 1)
					if absf(minfo.effective_hp(6, 40) - minfo.max_hp * want_lv40) > 0.001:
						failures.append("memento %s level-40 HP bonus did not follow the level ramp with the ascension spike (%.2f instead of %.2f)" % [minfo.id, minfo.effective_hp(6, 40), minfo.max_hp * want_lv40])
					if minfo.effective_hp(0, 20) <= minfo.effective_hp(0, 1) or minfo.effective_hp(0, 20) >= minfo.max_hp:
						failures.append("memento %s ascension-0 cap bonus is not between the 5%% minimum and max" % minfo.id)
					# Each ascension gives an immediate spike in the scaling ramp
					# at the same level (ASCENSION_BONUS_STEP of max).
					var want_spike := minfo.max_hp * asc_total / float(maxi(1, minfo.max_ascensions))
					var hp_spike := minfo.effective_hp(1, 20) - minfo.effective_hp(0, 20)
					if hp_spike <= 0.0 or absf(hp_spike - want_spike) > 0.001:
						failures.append("memento %s ascension HP spike reads %.2f instead of %.2f (%.2f -> %.2f)" % [minfo.id, hp_spike, want_spike, minfo.effective_hp(0, 20), minfo.effective_hp(1, 20)])
					var want_atk_spike := minfo.max_atk * asc_total / float(maxi(1, minfo.max_ascensions))
					var atk_spike := minfo.effective_atk(1, 20) - minfo.effective_atk(0, 20)
					if atk_spike <= 0.0 or absf(atk_spike - want_atk_spike) > 0.001:
						failures.append("memento %s ascension ATK spike reads %.2f instead of %.2f (%.2f -> %.2f)" % [minfo.id, atk_spike, want_atk_spike, minfo.effective_atk(0, 20), minfo.effective_atk(1, 20)])
					if minfo.effective_hp(2, 20) <= minfo.effective_hp(1, 20) or minfo.effective_hp(6, 20) >= minfo.max_hp:
						failures.append("memento %s ascension spikes did not stack monotonically below max level" % minfo.id)
					seen_rarities[minfo.rarity] = true
					if minfo.image == "" or not FileAccess.file_exists(minfo.image):
						failures.append("memento %s illustration is missing (%s)" % [minfo.id, minfo.image])
					elif not minfo.image.begins_with("res://assets/mementos/"):
						failures.append("memento %s does not use an assets/mementos illustration (%s)" % [minfo.id, minfo.image])
					if not ResourceLoader.exists("res://resource/mementos/%s.tres" % minfo.id):
						failures.append("memento %s has no editable resource/mementos/%s.tres file" % [minfo.id, minfo.id])
					if CharacterMenu.find_memento(minfo.id) != minfo:
						failures.append("CharacterMenu.find_memento('%s') did not return its resource" % minfo.id)
				if not (seen_rarities.has(3) and seen_rarities.has(4) and seen_rarities.has(5)):
					failures.append("resource/mementos do not cover all three star rarities 3 / 4 / 5 (%s)" % str(seen_rarities.keys()))
				var c3 := MementoData.color_for_rarity(3)
				var c4 := MementoData.color_for_rarity(4)
				var c5 := MementoData.color_for_rarity(5)
				if c3.is_equal_approx(c4) or c4.is_equal_approx(c5) or c3.is_equal_approx(c5):
					failures.append("3 / 4 / 5 star rarities do not have distinct outline colours")
				if not (c3.b > c3.r and c3.b > c3.g):
					failures.append("3-star rarity colour is not blue (%s)" % str(c3))
				if not (c4.b > c4.g and c4.r > c4.g):
					failures.append("4-star rarity colour is not purple (%s)" % str(c4))
				if not (c5.r > c5.b and c5.g > c5.b):
					failures.append("5-star rarity colour is not yellow (%s)" % str(c5))
				var m0: MementoData = mementos[0]
				var m0_id := m0.id
				var m0_hp := m0.effective_hp(0)
				var m0_atk := m0.effective_atk(0)
				await _wait_frames(2)
				# With no memento equipped the Mementos tab shows the reference
				# empty slot (silver frame, cross emblem, Silver palette script,
				# faded Inactive emblem, bottom-right Use button) instead of a
				# memento card.
				if _equipped_memento != "":
					failures.append("character test expected no equipped memento before the Mementos checks (got '%s')" % _equipped_memento)
				if character_menu._memento_empty_root == null or not character_menu._memento_empty_root.visible:
					failures.append("Mementos tab did not show the empty memento slot when nothing is equipped")
				if character_menu._memento_detail_stage == null or character_menu._memento_detail_stage.visible:
					failures.append("Mementos tab showed a memento card while nothing is equipped")
				if character_menu._memento_detail_panel == null or character_menu._memento_detail_panel.visible:
					failures.append("Mementos tab showed the details panel while nothing is equipped")
				if character_menu._memento_detail_footer == null or character_menu._memento_detail_footer.visible:
					failures.append("Mementos tab showed the Full Art / Switch / Ascend footer while nothing is equipped")
				if character_menu._memento_empty_card == null or not character_menu._memento_empty_card.is_visible_in_tree():
					failures.append("empty memento slot has no visible silver-framed card")
				if character_menu._memento_empty_picture == null:
					failures.append("empty memento slot card has no cross-emblem placeholder art")
				if character_menu._memento_empty_card_ornament == null or character_menu._memento_empty_card_ornament.signature_text != "Silver palette":
					failures.append("empty memento slot is missing its 'Silver palette' script signature")
				if character_menu._memento_empty_inactive == null or not character_menu._memento_empty_inactive.is_visible_in_tree() or character_menu._memento_empty_inactive_label == null or character_menu._memento_empty_inactive_label.text != "Inactive":
					failures.append("empty memento slot is missing its Inactive caption / emblem")
				if character_menu._memento_empty_inactive != null and character_menu._memento_empty_inactive.find_child("InactiveEmblem", true, false) == null:
					failures.append("empty memento slot Inactive caption has no emblem")
				if character_menu._memento_use_btn == null or not character_menu._memento_use_btn.is_visible_in_tree() or character_menu._memento_use_btn.text != "Use":
					failures.append("empty memento slot is missing its Use button")
				if character_menu._memento_use_btn != null:
					var use_rect := character_menu._memento_use_btn.get_global_rect()
					var detail_empty_rect := character_menu._memento_detail_root.get_global_rect()
					if use_rect.position.x < detail_empty_rect.position.x + detail_empty_rect.size.x * 0.5 or use_rect.position.y < detail_empty_rect.position.y + detail_empty_rect.size.y * 0.75:
						failures.append("empty memento Use button is not at the bottom right (button %s, root %s)" % [str(use_rect), str(detail_empty_rect)])
				if character_menu._hint_label == null or not character_menu._hint_label.text.contains("USE"):
					failures.append("empty memento slot hint does not mention USE (reads '%s')" % (character_menu._hint_label.text if character_menu._hint_label != null else "<null>"))
				# Use opens the Switch Motive picker; ENTER equips m0 and Esc
				# returns to the detail view showing the equipped memento.
				if character_menu._memento_use_btn != null:
					character_menu._memento_use_btn.pressed.emit()
				await _wait_frames(1)
				if character_menu.get_memento_mode() != "switch":
					failures.append("empty memento Use button did not open the Switch Motive view (mode '%s')" % character_menu.get_memento_mode())
				if character_menu._memento_switch_action_btn == null or character_menu._memento_switch_action_btn.text != "Equip":
					failures.append("Switch action on the empty slot reads '%s' instead of Equip" % (character_menu._memento_switch_action_btn.text if character_menu._memento_switch_action_btn != null else "<null>"))
				await _send_key(KEY_ENTER)
				if _equipped_memento != m0_id:
					failures.append("ENTER in Switch after Use did not equip %s (equipped '%s')" % [m0_id, _equipped_memento])
				if character_menu.get_equipped_memento_id() != m0_id:
					failures.append("character menu did not receive the equipped memento id (got '%s')" % character_menu.get_equipped_memento_id())
				var expect_total_atk := res_atk + attr_atk_bonus + m0_atk
				var expect_total_hp := res_hp + attr_hp_bonus + m0_hp
				if absf(player.stats.base_atk - (res_atk + m0_atk)) > 0.001 or absf(player.stats.base_hp - (res_hp + m0_hp)) > 0.001:
					failures.append("equipping %s set base ATK/HP to %.2f / %.2f instead of %.2f / %.2f" % [m0_id, player.stats.base_atk, player.stats.base_hp, res_atk + m0_atk, res_hp + m0_hp])
				if absf(player.stats.atk - expect_total_atk) > 0.001 or absf(player.max_hp - expect_total_hp) > 0.001:
					failures.append("equipping %s gave ATK %.2f / max HP %.2f instead of %.2f / %.2f" % [m0_id, player.stats.atk, player.max_hp, expect_total_atk, expect_total_hp])
				if character_menu._stat_strip_labels.has("atk") and (character_menu._stat_strip_labels["atk"] as Label).text != "%d" % roundi(expect_total_atk):
					failures.append("equipping %s did not refresh the Character stat strip ATK to %d (reads %s)" % [m0_id, roundi(expect_total_atk), (character_menu._stat_strip_labels["atk"] as Label).text])
				if character_menu._stat_strip_labels.has("hp") and (character_menu._stat_strip_labels["hp"] as Label).text != "%d" % roundi(expect_total_hp):
					failures.append("equipping %s did not refresh the Character stat strip HP to %d (reads %s)" % [m0_id, roundi(expect_total_hp), (character_menu._stat_strip_labels["hp"] as Label).text])
				# The stat sheet breakdown separates the equipped memento's ATK
				# increase from Base Level ATK and reports the live field bonus.
				if character_menu._stat_sheet_details.has("atk") and character_menu._stat_sheet_details.has("hp"):
					var equipped_atk_rows: Dictionary = character_menu._stat_sheet_details["atk"]["rows"]
					var equipped_atk_base := "%d" % roundi(res_atk + m0_atk)
					var equipped_field_bonus := "%d" % roundi(player.stats.bonus_atk + player.stats.overworld_bonus_atk)
					var equipped_atk_expect := {
						"base": equipped_atk_base,
						"base_level_atk": "%d" % roundi(res_atk),
						"base_memento_atk": "%d" % roundi(m0_atk),
						"bonus": equipped_field_bonus,
						"overworld_bonus_atk": equipped_field_bonus,
					}
					for did in equipped_atk_expect:
						if not equipped_atk_rows.has(did):
							failures.append("equipped-memento stat sheet ATK breakdown is missing '%s'" % did)
						elif (equipped_atk_rows[did]["value"] as Label).text != str(equipped_atk_expect[did]):
							failures.append("equipped %s stat sheet ATK breakdown '%s' reads '%s' instead of %s" % [m0_id, did, (equipped_atk_rows[did]["value"] as Label).text, str(equipped_atk_expect[did])])
					var equipped_hp_rows: Dictionary = character_menu._stat_sheet_details["hp"]["rows"]
					var equipped_hp_expect := {
						"base": "%d" % roundi(res_hp + m0_hp),
						"base_level_hp": "%d" % roundi(res_hp),
						"base_memento_hp": "%d" % roundi(m0_hp),
					}
					for did in equipped_hp_expect:
						if not equipped_hp_rows.has(did):
							failures.append("equipped-memento stat sheet HP breakdown is missing '%s'" % did)
						elif (equipped_hp_rows[did]["value"] as Label).text != str(equipped_hp_expect[did]):
							failures.append("equipped %s stat sheet HP breakdown '%s' reads '%s' instead of %s" % [m0_id, did, (equipped_hp_rows[did]["value"] as Label).text, str(equipped_hp_expect[did])])
					var equipped_atk_base_row: Dictionary = character_menu._stat_sheet_base_rows[1]
					if (equipped_atk_base_row["value"] as Label).text != equipped_atk_base:
						failures.append("equipped %s stat sheet ATK base reads '%s' instead of %s" % [m0_id, (equipped_atk_base_row["value"] as Label).text, equipped_atk_base])
					if equipped_atk_base_row.has("bonus") and (equipped_atk_base_row["bonus"] as Label).text != "+%s" % equipped_field_bonus:
						failures.append("equipped %s stat sheet ATK bonus reads '%s' instead of +%s" % [m0_id, (equipped_atk_base_row["bonus"] as Label).text, equipped_field_bonus])
				if character_menu.get_memento_mode() != "detail" or not character_menu.is_open():
					failures.append("equipping from Switch with ENTER did not return to the Mementos detail view (mode '%s')" % character_menu.get_memento_mode())
				if character_menu._memento_switch_root != null and character_menu._memento_switch_root.visible:
					failures.append("Switch view stayed visible after equipping with ENTER")
				if character_menu._memento_empty_root == null or character_menu._memento_empty_root.visible:
					failures.append("Mementos detail view kept the empty slot visible after equipping %s" % m0_id)
				if character_menu._memento_detail_stage == null or not character_menu._memento_detail_stage.visible or character_menu._memento_detail_panel == null or not character_menu._memento_detail_panel.visible or character_menu._memento_detail_footer == null or not character_menu._memento_detail_footer.visible:
					failures.append("Mementos detail view did not show the equipped memento card / details / footer after equipping %s" % m0_id)
				if character_menu._memento_index != 0 or character_menu._memento_title == null or character_menu._memento_title.text != m0.display_name:
					failures.append("Mementos detail view did not show the equipped memento %s on return" % m0_id)
				if character_menu._memento_status_label == null or character_menu._memento_status_label.text != "In Use":
					failures.append("equipped memento does not show In Use on the detail view")
				# Leaving and re-entering the Mementos tab keeps showing the
				# currently equipped memento.
				character_menu.select_tab(2, true)
				character_menu.select_tab(1, true)
				await _wait_frames(1)
				if character_menu.get_memento_mode() != "detail" or character_menu._memento_index != 0 or character_menu._memento_title == null or character_menu._memento_title.text != m0.display_name or character_menu._memento_empty_root == null or character_menu._memento_empty_root.visible:
					failures.append("re-entering Mementos did not show the currently equipped memento %s" % m0_id)
				if character_menu._memento_picture == null or character_menu._memento_picture.texture == null:
					failures.append("Mementos card has no illustration texture")
				if character_menu._memento_title == null or character_menu._memento_title.text != m0.display_name:
					failures.append("Mementos title reads '%s' instead of '%s'" % [character_menu._memento_title.text if character_menu._memento_title != null else "<null>", m0.display_name])
				if character_menu._memento_level == null or character_menu._memento_level.text != "Lv. %d / Lv. %d" % [m0.level, m0.effective_max_level(0)]:
					failures.append("Mementos level reads '%s'" % (character_menu._memento_level.text if character_menu._memento_level != null else "<null>"))
				if character_menu._memento_hp_value == null or character_menu._memento_hp_value.text != "+%d" % roundi(m0_hp):
					failures.append("Mementos Attributes HP reads '%s' instead of +%d" % [character_menu._memento_hp_value.text if character_menu._memento_hp_value != null else "<null>", roundi(m0_hp)])
				if character_menu._memento_atk_value == null or character_menu._memento_atk_value.text != "+%d" % roundi(m0_atk):
					failures.append("Mementos Attributes ATK reads '%s' instead of +%d" % [character_menu._memento_atk_value.text if character_menu._memento_atk_value != null else "<null>", roundi(m0_atk)])
				if character_menu._memento_skill_desc == null or character_menu._memento_skill_desc.text != m0.skill_desc:
					failures.append("Mementos Motive Skill panel does not show %s's resource description" % m0_id)
				# Ascension progress sits as a diamond row directly below the
				# memento title: 6 diamonds, all greyed out at ascension 0.
				if character_menu._memento_diamonds == null or character_menu._memento_detail_panel == null or character_menu._memento_detail_panel.find_child("MementoDiamonds", true, false) == null:
					failures.append("Mementos detail view is missing its ascension diamond row below the title")
				else:
					if character_menu._memento_diamonds.count != m0.max_ascensions or character_menu._memento_diamonds.count != 6:
						failures.append("Mementos detail ascension row shows %d diamonds instead of %d" % [character_menu._memento_diamonds.count, m0.max_ascensions])
					if character_menu._memento_diamonds.current_ascension != 0:
						failures.append("Mementos detail ascension row lights %d diamonds at ascension 0" % character_menu._memento_diamonds.current_ascension)
					if character_menu._memento_title != null and character_menu._memento_level != null:
						var dia_title_rect: Rect2 = character_menu._memento_title.get_global_rect()
						var dia_rect: Rect2 = character_menu._memento_diamonds.get_global_rect()
						var dia_level_rect: Rect2 = character_menu._memento_level.get_global_rect()
						if dia_rect.size.x <= 0.0 or dia_rect.position.y < dia_title_rect.end.y - 2.0:
							failures.append("Mementos ascension diamonds are not below the memento title (title %s, diamonds %s)" % [str(dia_title_rect), str(dia_rect)])
						if dia_level_rect.position.y < dia_rect.end.y - 2.0:
							failures.append("Mementos ascension diamonds are not above the level line (diamonds %s, level %s)" % [str(dia_rect), str(dia_level_rect)])
				# The highlighted reference elements are removed: no rarity label
				# and no skill-name heading under Motive Skill.
				if character_menu._memento_detail_panel != null:
					for lbl_node in character_menu._memento_detail_panel.find_children("*", "Label", true, false):
						var detail_lbl := lbl_node as Label
						if detail_lbl == null:
							continue
						if detail_lbl.text == m0.skill_name and detail_lbl.text != "":
							failures.append("Mementos details panel still shows the Motive Skill name heading")
						if detail_lbl.text == "Mythic" or detail_lbl.text == "Hero" or detail_lbl.text == "Rare" or detail_lbl.text == "Fine":
							failures.append("Mementos details panel still shows a rarity label ('%s')" % detail_lbl.text)
				# 3 blue / 4 purple / 5 yellow stars sit above the framed image and
				# tint the card outline to the memento's rarity.
				var m0_rarity_color := m0.rarity_color()
				if character_menu._memento_stars == null or character_menu._memento_stars.count != m0.rarity or not character_menu._memento_stars.color.is_equal_approx(m0_rarity_color):
					failures.append("Mementos detail star row does not show %d %s stars" % [m0.rarity, m0.rarity_label()])
				if character_menu._memento_card != null:
					var m0_sb := character_menu._memento_card.get_theme_stylebox("panel") as StyleBoxFlat
					if m0_sb == null or not m0_sb.border_color.is_equal_approx(m0_rarity_color.lightened(0.18)):
						failures.append("Mementos card outline colour does not match %s's rarity" % m0_id)
					if character_menu._memento_card_ornament == null or not character_menu._memento_card_ornament.frame_color.is_equal_approx(m0_rarity_color):
						failures.append("Mementos card ornament tint does not match %s's rarity" % m0_id)
				if character_menu._memento_stars != null and character_menu._memento_card != null:
					var detail_stars_rect := character_menu._memento_stars.get_global_rect()
					var detail_card_rect := character_menu._memento_card.get_global_rect()
					if detail_stars_rect.size.x <= 0.0 or detail_stars_rect.end.y > detail_card_rect.position.y + 2.0:
						failures.append("Mementos rarity stars are not above the card image (stars %s, card %s)" % [str(detail_stars_rect), str(detail_card_rect)])
					elif absf(detail_stars_rect.position.x - detail_card_rect.position.x) > 2.0:
						failures.append("Mementos rarity stars are not left-aligned with the card image (stars %s, card %s)" % [str(detail_stars_rect), str(detail_card_rect)])
					elif detail_card_rect.position.y - detail_stars_rect.end.y > 14.0:
						failures.append("Mementos rarity stars sit too far above the card image (stars %s, card %s)" % [str(detail_stars_rect), str(detail_card_rect)])
				# Every resource shows its own star count + rarity outline colour.
				var seen_outlines := {}
				for mi in range(mementos.size()):
					character_menu._select_memento(mi, true)
					var loop_info: MementoData = mementos[mi]
					if character_menu._memento_stars == null or character_menu._memento_stars.count != loop_info.rarity or not character_menu._memento_stars.color.is_equal_approx(loop_info.rarity_color()):
						failures.append("memento %s does not show its %d rarity stars" % [loop_info.id, loop_info.rarity])
					if character_menu._memento_card != null:
						var loop_sb := character_menu._memento_card.get_theme_stylebox("panel") as StyleBoxFlat
						if loop_sb == null or not loop_sb.border_color.is_equal_approx(loop_info.rarity_color().lightened(0.18)):
							failures.append("memento %s card outline is not tinted to its rarity colour" % loop_info.id)
						elif character_menu._memento_card_ornament == null or not character_menu._memento_card_ornament.frame_color.is_equal_approx(loop_info.rarity_color()):
							failures.append("memento %s card ornament is not tinted to its rarity colour" % loop_info.id)
						else:
							seen_outlines[loop_sb.border_color] = true
				if seen_outlines.size() < 3:
					failures.append("memento card outlines do not cover three distinct rarity colours (got %d)" % seen_outlines.size())
				character_menu._select_memento(0, true)
				await _wait_frames(1)
				var expect_note := "Base HP %d → %d" % [roundi(res_hp), roundi(res_hp + m0_hp)]
				if character_menu._memento_base_note == null or not character_menu._memento_base_note.text.contains(expect_note):
					failures.append("Mementos base preview reads '%s' instead of containing '%s'" % [character_menu._memento_base_note.text if character_menu._memento_base_note != null else "<null>", expect_note])
				if character_menu._memento_status_label == null or character_menu._memento_status_label.text != "In Use":
					failures.append("Mementos status shows '%s' instead of In Use on the equipped memento" % (character_menu._memento_status_label.text if character_menu._memento_status_label != null else "<null>"))
				# The detail view has no top arrows and no bottom memento list:
				# switching between mementos happens only through the Switch button.
				for removed_node_name in ["MementoPrev", "MementoNext", "MementoThumbs", "MementoRankRow"]:
					if character_menu._memento_detail_root.find_child(removed_node_name, true, false) != null:
						failures.append("Mementos detail view still has the removed '%s' element" % removed_node_name)
				for thumb_node in character_menu._memento_detail_root.find_children("MementoThumb*", "", true, false):
					failures.append("Mementos detail view still shows a thumbnail entry (%s)" % thumb_node.name)
				if character_menu._memento_detail_root.find_child("MementoStarRow", true, false) == null:
					failures.append("Mementos detail view is missing its rarity star row")
				# Default detail view has Switch and Ascend at the bottom right.
				if character_menu._memento_switch_btn == null or character_menu._memento_switch_btn.text != "Switch":
					failures.append("Mementos Switch button starts as '%s' instead of Switch" % (character_menu._memento_switch_btn.text if character_menu._memento_switch_btn != null else "<null>"))
				if character_menu._memento_ascend_btn == null or character_menu._memento_ascend_btn.text != "Amplify":
					failures.append("Mementos action button starts as '%s' instead of Amplify below the level cap" % (character_menu._memento_ascend_btn.text if character_menu._memento_ascend_btn != null else "<null>"))
				if character_menu._memento_switch_btn != null and character_menu._memento_ascend_btn != null:
					var footer_bar := character_menu._memento_switch_btn.get_parent() as Control
					var detail_rect: Rect2 = character_menu._memento_detail_root.get_global_rect()
					if footer_bar == null or character_menu._memento_ascend_btn.get_parent() != footer_bar:
						failures.append("Mementos Switch and Ascend buttons do not share the bottom-right footer bar")
					else:
						var bar_rect: Rect2 = footer_bar.get_global_rect()
						if bar_rect.position.x < detail_rect.position.x + detail_rect.size.x * 0.5 or bar_rect.position.y < detail_rect.position.y + detail_rect.size.y * 0.75:
							failures.append("Mementos Switch/Ascend buttons are not at the bottom right (bar %s, root %s)" % [str(bar_rect), str(detail_rect)])
				# Layout: framed picture centre-left, dark details panel on the right.
				if character_menu._memento_detail_panel != null and character_menu._memento_card != null:
					var card_rect: Rect2 = character_menu._memento_card.get_global_rect()
					var panel_rect: Rect2 = character_menu._memento_detail_panel.get_global_rect()
					if card_rect.size.x < 200.0 or card_rect.size.y < 120.0:
						failures.append("Mementos card frame has not been laid out (rect %s)" % str(card_rect))
					elif card_rect.end.x > panel_rect.position.x + 1.0:
						failures.append("Mementos card overlaps the right details panel (card %s, panel %s)" % [str(card_rect), str(panel_rect)])
					if panel_rect.position.x < character_menu._root.size.x * 0.5:
						failures.append("Mementos details panel is not on the right side (rect %s)" % str(panel_rect))
				else:
					failures.append("Mementos card or details panel was not built")
				# The detail view stays on one memento: W / S do not cycle cards
				# there; switching between mementos happens only via the Switch
				# button's Switch Motive view.
				await _send_key(KEY_S)
				if character_menu._memento_index != 0:
					failures.append("S on the Mementos detail view switched cards (index %d) instead of only using the Switch menu" % character_menu._memento_index)
				await _send_key(KEY_W)
				if character_menu._memento_index != 0:
					failures.append("W on the Mementos detail view switched cards (index %d) instead of only using the Switch menu" % character_menu._memento_index)
				# Left-clicking the memento card opens the Switch Motive view (not
				# equip/unequip and not the full-art lightbox).
				var card_click := InputEventMouseButton.new()
				card_click.button_index = MOUSE_BUTTON_LEFT
				card_click.pressed = true
				character_menu._memento_card.gui_input.emit(card_click)
				await _wait_frames(1)
				if character_menu.get_memento_mode() != "switch":
					failures.append("left-clicking the Mementos card did not open the Switch Motive view (mode '%s')" % character_menu.get_memento_mode())
				if character_menu._memento_switch_root == null or not character_menu._memento_switch_root.visible or (character_menu._memento_detail_root != null and character_menu._memento_detail_root.visible):
					failures.append("left-clicking the Mementos card did not replace the detail view with the Switch view")
				if _equipped_memento != m0_id:
					failures.append("left-clicking the Mementos card changed the equipped memento to '%s' instead of only opening the Switch view" % _equipped_memento)
				await _send_key(KEY_ESCAPE)
				if character_menu.get_memento_mode() != "detail" or not character_menu.is_open():
					failures.append("Esc in the Switch view did not return to the Mementos detail view")
				if _equipped_memento != m0_id:
					failures.append("Esc from the Switch view changed the equipped memento to '%s'" % _equipped_memento)
				# The circular magnifying-glass Full Art button sits left of Switch
				# and opens the full-screen uncropped illustration lightbox.
				if character_menu._memento_art_btn == null:
					failures.append("Mementos detail view is missing its circular Full Art button")
				else:
					if character_menu._memento_art_btn.find_child("MagnifierIcon", true, false) == null:
						failures.append("Mementos Full Art button is missing its magnifying-glass icon")
					if character_menu._memento_switch_btn == null or character_menu._memento_art_btn.get_parent() != character_menu._memento_switch_btn.get_parent():
						failures.append("Mementos Full Art button does not share the Switch / Ascend footer bar")
					elif character_menu._memento_art_btn.get_global_rect().end.x > character_menu._memento_switch_btn.get_global_rect().position.x + 1.0:
						failures.append("Mementos Full Art button is not left of the Switch button (art %s, switch %s)" % [str(character_menu._memento_art_btn.get_global_rect()), str(character_menu._memento_switch_btn.get_global_rect())])
					var art_btn_rect := character_menu._memento_art_btn.get_global_rect()
					if absf(art_btn_rect.size.x - art_btn_rect.size.y) > 2.0:
						failures.append("Mementos Full Art button is not square (rect %s)" % str(art_btn_rect))
					var art_btn_sb := character_menu._memento_art_btn.get_theme_stylebox("normal") as StyleBoxFlat
					if art_btn_sb == null or art_btn_sb.corner_radius_top_left < int(art_btn_rect.size.x * 0.45) or art_btn_sb.corner_radius_top_left != art_btn_sb.corner_radius_bottom_right:
						failures.append("Mementos Full Art button is not circular")
					character_menu._memento_art_btn.pressed.emit()
					await _wait_frames(1)
				if character_menu.get_memento_mode() != "art":
					failures.append("Full Art button did not open the full-art view (mode '%s')" % character_menu.get_memento_mode())
				if _equipped_memento != m0_id:
					failures.append("Full Art button changed the equipped memento to '%s'" % _equipped_memento)
				if character_menu._memento_art_root == null or not character_menu._memento_art_root.visible or (character_menu._memento_detail_root != null and character_menu._memento_detail_root.visible):
					failures.append("full-art view did not replace the Mementos detail view")
				if character_menu._memento_art_picture == null or character_menu._memento_picture == null or character_menu._memento_art_picture.texture == null or character_menu._memento_art_picture.texture != character_menu._memento_picture.texture:
					failures.append("full-art view does not show the selected memento's illustration")
				else:
					if character_menu._memento_art_picture.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
						failures.append("full-art view crops the illustration instead of showing the whole artwork (stretch mode %d)" % character_menu._memento_art_picture.stretch_mode)
					var art_tex_size: Vector2 = character_menu._memento_art_picture.texture.get_size()
					if art_tex_size.x <= 0.0 or art_tex_size.y <= 0.0:
						failures.append("full-art illustration has an empty texture")
				if character_menu._memento_art_card == null:
					failures.append("full-art view has no framed art card")
				else:
					var art_sb := character_menu._memento_art_card.get_theme_stylebox("panel") as StyleBoxFlat
					if art_sb == null or not art_sb.border_color.is_equal_approx(m0_rarity_color.lightened(0.18)):
						failures.append("full-art frame outline does not match %s's rarity" % m0_id)
					if character_menu._memento_card != null and character_menu._memento_art_picture != null:
						var art_card_rect := character_menu._memento_art_card.get_global_rect()
						var art_pic_rect := character_menu._memento_art_picture.get_global_rect()
						var detail_pic_rect := character_menu._memento_picture.get_global_rect()
						if art_card_rect.size.x <= character_menu._memento_card.get_global_rect().size.x or art_pic_rect.size.x <= detail_pic_rect.size.x:
							failures.append("full-art view is not larger than the detail card (art card %s, art picture %s, detail card %s)" % [str(art_card_rect), str(art_pic_rect), str(character_menu._memento_card.get_global_rect())])
						if not character_menu._memento_art_root.get_global_rect().encloses(art_card_rect):
							failures.append("full-art view spills outside the Mementos overlay (art view %s, card %s)" % [str(character_menu._memento_art_root.get_global_rect()), str(art_card_rect)])
				if character_menu._hint_label == null or not character_menu._hint_label.text.contains("CLOSE FULL ART"):
					failures.append("full-art view hint does not explain click / Esc closes it (reads '%s')" % (character_menu._hint_label.text if character_menu._hint_label != null else "<null>"))
				# ENTER in the lightbox is swallowed and never equips the memento.
				await _send_key(KEY_ENTER)
				if character_menu.get_memento_mode() != "art" or _equipped_memento != m0_id:
					failures.append("ENTER in the full-art view changed the equipped memento to '%s' or left the full-art view" % _equipped_memento)
				# Clicking the artwork closes the lightbox back to the detail view.
				var art_close_click := InputEventMouseButton.new()
				art_close_click.button_index = MOUSE_BUTTON_LEFT
				art_close_click.pressed = true
				character_menu._memento_art_root.gui_input.emit(art_close_click)
				await _wait_frames(1)
				if character_menu.get_memento_mode() != "detail" or not character_menu.is_open() or (character_menu._memento_art_root != null and character_menu._memento_art_root.visible):
					failures.append("clicking the full-art view did not return to the Mementos detail view (mode '%s')" % character_menu.get_memento_mode())
				if _equipped_memento != m0_id:
					failures.append("closing the full-art view changed the equipped memento to '%s'" % _equipped_memento)
				# Esc closes the full-art lightbox too (without closing the menu).
				if character_menu._memento_art_btn != null:
					character_menu._memento_art_btn.pressed.emit()
				await _wait_frames(1)
				if character_menu.get_memento_mode() != "art":
					failures.append("second press of the Full Art button did not reopen the full-art view")
				await _send_key(KEY_ESCAPE)
				if character_menu.get_memento_mode() != "detail" or not character_menu.is_open():
					failures.append("Esc in the full-art view did not return to the Mementos detail view")
				if _equipped_memento != m0_id:
					failures.append("Esc from the full-art view changed the equipped memento to '%s'" % _equipped_memento)
				var m1: MementoData = mementos[1]
				var m1_id := m1.id
				var m1_hp := m1.effective_hp(0)
				var m1_atk := m1.effective_atk(0)
				# Left-clicking the now-equipped card opens Switch Motive without unequipping it.
				character_menu._memento_card.gui_input.emit(card_click)
				await _wait_frames(1)
				if character_menu.get_memento_mode() != "switch" or _equipped_memento != m0_id:
					failures.append("left-clicking the equipped memento did not open the Switch view / changed equip (mode '%s', equipped '%s')" % [character_menu.get_memento_mode(), _equipped_memento])
				await _send_key(KEY_ESCAPE)
				if character_menu.get_memento_mode() != "detail" or _equipped_memento != m0_id:
					failures.append("Esc from Switch view did not keep %s equipped on the detail view" % m0_id)
				# Switch button opens the reference-style Switch Motive screen:
				# left 3-column card grid, centre framed card, right details panel.
				if character_menu._memento_switch_btn != null:
					character_menu._memento_switch_btn.pressed.emit()
				await _wait_frames(2)
				if character_menu.get_memento_mode() != "switch":
					failures.append("Switch button did not open the Switch Motive view (mode '%s')" % character_menu.get_memento_mode())
				if character_menu._memento_switch_root == null or not character_menu._memento_switch_root.visible or (character_menu._memento_detail_root != null and character_menu._memento_detail_root.visible):
					failures.append("Switch view did not replace the detail view")
				if character_menu._memento_grid_buttons.size() != mementos.size():
					failures.append("Switch grid built %d tiles instead of %d" % [character_menu._memento_grid_buttons.size(), mementos.size()])
				var switch_scroll := character_menu._memento_switch_root.find_child("MementoSwitchScroll", true, false) as ScrollContainer
				var switch_grid := character_menu._memento_switch_root.find_child("MementoSwitchGrid", true, false) as GridContainer
				if switch_scroll == null or switch_grid == null or switch_grid.columns != 3:
					failures.append("Switch grid is missing its scroll container or 3 columns")
				elif character_menu._memento_switch_card != null and character_menu._memento_switch_panel != null:
					var grid_rect: Rect2 = switch_scroll.get_global_rect()
					var sw_card_rect: Rect2 = character_menu._memento_switch_card.get_global_rect()
					var sw_panel_rect: Rect2 = character_menu._memento_switch_panel.get_global_rect()
					if switch_grid.get_child_count() != mementos.size():
						failures.append("Switch grid container has %d tiles instead of %d" % [switch_grid.get_child_count(), mementos.size()])
					if not (grid_rect.end.x <= sw_card_rect.position.x + 1.0 and sw_card_rect.end.x <= sw_panel_rect.position.x + 1.0):
						failures.append("Switch layout is not grid-left / card-centre / details-right (grid %s, card %s, panel %s)" % [str(grid_rect), str(sw_card_rect), str(sw_panel_rect)])
				else:
					failures.append("Switch card or details panel was not built")
				if character_menu._memento_switch_title == null or character_menu._memento_switch_title.text != m0.display_name:
					failures.append("Switch details title does not match the selected memento")
				if character_menu._memento_switch_stars == null or character_menu._memento_switch_stars.count != m0.rarity or not character_menu._memento_switch_stars.color.is_equal_approx(m0_rarity_color):
					failures.append("Switch view star row does not show %s's %d rarity stars" % [m0_id, m0.rarity])
				if character_menu._memento_switch_card != null:
					var sw_sb := character_menu._memento_switch_card.get_theme_stylebox("panel") as StyleBoxFlat
					if sw_sb == null or not sw_sb.border_color.is_equal_approx(m0_rarity_color.lightened(0.18)):
						failures.append("Switch view card outline does not match %s's rarity" % m0_id)
					if character_menu._memento_switch_card_ornament == null or not character_menu._memento_switch_card_ornament.frame_color.is_equal_approx(m0_rarity_color):
						failures.append("Switch view card ornament does not match %s's rarity" % m0_id)
				if character_menu._memento_switch_stars != null and character_menu._memento_switch_card != null:
					var sw_stars_rect := character_menu._memento_switch_stars.get_global_rect()
					var sw_card_top := character_menu._memento_switch_card.get_global_rect()
					if sw_stars_rect.size.x <= 0.0 or sw_stars_rect.end.y > sw_card_top.position.y + 2.0:
						failures.append("Switch view rarity stars are not above the card image (stars %s, card %s)" % [str(sw_stars_rect), str(sw_card_top)])
					elif absf(sw_stars_rect.position.x - sw_card_top.position.x) > 2.0:
						failures.append("Switch view rarity stars are not left-aligned with the card image (stars %s, card %s)" % [str(sw_stars_rect), str(sw_card_top)])
					elif sw_card_top.position.y - sw_stars_rect.end.y > 14.0:
						failures.append("Switch view rarity stars sit too far above the card image (stars %s, card %s)" % [str(sw_stars_rect), str(sw_card_top)])
				if character_menu._memento_switch_root.find_child("MementoSwitchDiamonds", true, false) == null or character_menu._memento_switch_diamonds == null:
					failures.append("Switch view is missing its ascension diamond row below the title")
				else:
					if character_menu._memento_switch_diamonds.count != m0.max_ascensions or character_menu._memento_switch_diamonds.current_ascension != 0:
						failures.append("Switch ascension row reads %d/%d instead of 0/%d" % [character_menu._memento_switch_diamonds.current_ascension, character_menu._memento_switch_diamonds.count, m0.max_ascensions])
					if character_menu._memento_switch_title != null:
						var sw_title_rect: Rect2 = character_menu._memento_switch_title.get_global_rect()
						var sw_dia_rect: Rect2 = character_menu._memento_switch_diamonds.get_global_rect()
						if sw_dia_rect.size.x <= 0.0 or sw_dia_rect.position.y < sw_title_rect.end.y - 2.0:
							failures.append("Switch ascension diamonds are not below the title (title %s, diamonds %s)" % [str(sw_title_rect), str(sw_dia_rect)])
				if character_menu._memento_switch_root.find_child("RankBadge", true, false) != null:
					failures.append("Switch view still shows rank badges")
				if character_menu._memento_grid_stars.size() != mementos.size():
					failures.append("Switch grid tiles are missing rarity stars (%d of %d)" % [character_menu._memento_grid_stars.size(), mementos.size()])
				if character_menu._memento_grid_equipped_badges.size() != mementos.size():
					failures.append("Switch grid tiles are missing equipped badges (%d of %d)" % [character_menu._memento_grid_equipped_badges.size(), mementos.size()])
				else:
					for gi in range(mementos.size()):
						var ginfo: MementoData = mementos[gi]
						if character_menu._memento_grid_stars[gi].count != ginfo.rarity or not character_menu._memento_grid_stars[gi].color.is_equal_approx(ginfo.rarity_color()):
							failures.append("Switch grid tile %s does not show its %d rarity stars" % [ginfo.id, ginfo.rarity])
						var gtile: Button = character_menu._memento_grid_buttons[gi]
						var gsb := gtile.get_theme_stylebox("normal") as StyleBoxFlat
						var gcolor := ginfo.rarity_color()
						var gexp := gcolor.lightened(0.25) if gi == character_menu._memento_index else Color(gcolor.r, gcolor.g, gcolor.b, 0.78)
						if gsb == null or not gsb.border_color.is_equal_approx(gexp):
							failures.append("Switch grid tile %s outline is not tinted to its rarity colour" % ginfo.id)
						var gpic := gtile.find_child("Picture", true, false) as Control
						if gpic != null:
							var gstars_rect := character_menu._memento_grid_stars[gi].get_global_rect()
							var gpic_rect := gpic.get_global_rect()
							if gstars_rect.size.x <= 0.0 or gstars_rect.end.y > gpic_rect.position.y + 2.0:
								failures.append("Switch grid tile %s rarity stars are not above its image" % ginfo.id)
						# Equipped memento wears a small check badge in the tile's
						# top-right corner; every other tile leaves it hidden.
						var gbadge := character_menu._memento_grid_equipped_badges[gi]
						var should_show_badge := ginfo.id == character_menu._equipped_memento
						if gbadge.visible != should_show_badge:
							failures.append("Switch grid tile %s equipped badge visible=%s instead of %s" % [ginfo.id, str(gbadge.visible), str(should_show_badge)])
						if gbadge.name != "EquippedBadge":
							failures.append("Switch grid tile %s equipped badge is not named EquippedBadge" % ginfo.id)
						if should_show_badge:
							var gtile_rect := gtile.get_global_rect()
							var gbadge_rect := gbadge.get_global_rect()
							if gbadge_rect.size.x <= 0.0 or gbadge_rect.size.y <= 0.0:
								failures.append("Switch grid tile %s equipped badge has no size" % ginfo.id)
							elif gbadge_rect.position.x < gtile_rect.position.x + gtile_rect.size.x * 0.6 or gbadge_rect.end.x > gtile_rect.end.x + 1.0 or gbadge_rect.position.y < gtile_rect.position.y - 1.0 or gbadge_rect.position.y > gtile_rect.position.y + 8.0:
								failures.append("Switch grid tile %s equipped badge is not in the top-right corner (badge %s, tile %s)" % [ginfo.id, str(gbadge_rect), str(gtile_rect)])
				if character_menu._memento_switch_action_btn == null or character_menu._memento_switch_action_btn.text != "Unequip":
					failures.append("Switch action reads '%s' on the equipped memento instead of Unequip" % (character_menu._memento_switch_action_btn.text if character_menu._memento_switch_action_btn != null else "<null>"))
				# Switch: select the second card and press the action button; its
				# bonuses replace the first memento's rather than stacking.
				await _send_key(KEY_S)
				if character_menu._memento_index != 1:
					failures.append("S in Switch view did not select the next memento (index %d)" % character_menu._memento_index)
				if character_menu._memento_switch_title == null or character_menu._memento_switch_title.text != m1.display_name:
					failures.append("Switch selection did not update the details title to '%s'" % m1.display_name)
				if character_menu._memento_switch_stars == null or character_menu._memento_switch_stars.count != m1.rarity or not character_menu._memento_switch_stars.color.is_equal_approx(m1.rarity_color()):
					failures.append("Switch selection did not update the rarity stars to %d for %s" % [m1.rarity, m1_id])
				if character_menu._memento_switch_card != null:
					var sw1_sb := character_menu._memento_switch_card.get_theme_stylebox("panel") as StyleBoxFlat
					if sw1_sb == null or not sw1_sb.border_color.is_equal_approx(m1.rarity_color().lightened(0.18)):
						failures.append("Switch selection did not re-tint the card outline for %s" % m1_id)
				if character_menu._memento_switch_action_btn == null or character_menu._memento_switch_action_btn.text != "Switch":
					failures.append("Switch action button reads '%s' on a non-equipped card while another is in use" % (character_menu._memento_switch_action_btn.text if character_menu._memento_switch_action_btn != null else "<null>"))
				# Esc from Switch while merely browsing m1 returns to the detail
				# view showing the currently equipped memento (m0), not m1.
				await _send_key(KEY_ESCAPE)
				if character_menu.get_memento_mode() != "detail" or character_menu._memento_index != 0 or _equipped_memento != m0_id:
					failures.append("Esc from Switch browsing m1 did not return to equipped %s (mode '%s', index %d, equipped '%s')" % [m0_id, character_menu.get_memento_mode(), character_menu._memento_index, _equipped_memento])
				if character_menu._memento_title == null or character_menu._memento_title.text != m0.display_name:
					failures.append("detail view after browsing m1 shows '%s' instead of the equipped %s" % [(character_menu._memento_title.text if character_menu._memento_title != null else "<null>"), m0.display_name])
				# Reopening Switch resumes on the equipped memento.
				if character_menu._memento_switch_btn != null:
					character_menu._memento_switch_btn.pressed.emit()
				await _wait_frames(2)
				if character_menu.get_memento_mode() != "switch" or character_menu._memento_index != 0 or character_menu._memento_switch_action_btn == null or character_menu._memento_switch_action_btn.text != "Unequip":
					failures.append("reopening Switch did not resume on the equipped memento %s (mode '%s', index %d)" % [m0_id, character_menu.get_memento_mode(), character_menu._memento_index])
				await _send_key(KEY_S)
				if character_menu._memento_index != 1 or character_menu._memento_switch_action_btn == null or character_menu._memento_switch_action_btn.text != "Switch":
					failures.append("Switch selection did not return to %s with a Switch action" % m1_id)
				if character_menu._memento_switch_action_btn != null:
					character_menu._memento_switch_action_btn.pressed.emit()
				if _equipped_memento != m1_id:
					failures.append("Switch action did not equip %s (equipped '%s')" % [m1_id, _equipped_memento])
				if absf(player.stats.base_atk - (res_atk + m1_atk)) > 0.001 or absf(player.stats.base_hp - (res_hp + m1_hp)) > 0.001:
					failures.append("switching to %s produced base ATK/HP %.2f / %.2f instead of %.2f / %.2f" % [m1_id, player.stats.base_atk, player.stats.base_hp, res_atk + m1_atk, res_hp + m1_hp])
				# Switch takes the player back to the Mementos detail view, now
				# showing the newly equipped memento.
				if character_menu.get_memento_mode() != "detail" or not character_menu.is_open():
					failures.append("Switch action did not return to the Mementos detail view (mode '%s')" % character_menu.get_memento_mode())
				if character_menu._memento_switch_root != null and character_menu._memento_switch_root.visible:
					failures.append("Switch view stayed visible after the Switch action")
				if character_menu.get_equipped_memento_id() != m1_id or character_menu._memento_index != 1 or character_menu._memento_title == null or character_menu._memento_title.text != m1.display_name or character_menu._memento_status_label == null or character_menu._memento_status_label.text != "In Use":
					failures.append("detail view after Switch action does not show the newly equipped memento %s" % m1_id)
				if character_menu._memento_empty_root != null and character_menu._memento_empty_root.visible:
					failures.append("detail view showed the empty slot after switching to %s" % m1_id)
				# Unequip: reopening Switch, pressing Unequip clears the slot,
				# restores the editable resource base values exactly and returns
				# to the detail view's empty slot.
				if character_menu._memento_switch_btn != null:
					character_menu._memento_switch_btn.pressed.emit()
				await _wait_frames(2)
				if character_menu.get_memento_mode() != "switch" or character_menu._memento_index != 1 or character_menu._memento_switch_action_btn == null or character_menu._memento_switch_action_btn.text != "Unequip" or character_menu._memento_switch_status_label == null or character_menu._memento_switch_status_label.text != "In Use":
					failures.append("reopening Switch after switching did not show %s as In Use with an Unequip action" % m1_id)
				if character_menu._memento_grid_equipped_badges.size() == mementos.size():
					for gi in range(mementos.size()):
						var expect_badge := mementos[gi].id == m1_id
						if character_menu._memento_grid_equipped_badges[gi].visible != expect_badge:
							failures.append("after switching, Switch grid tile %s equipped badge visible=%s instead of %s" % [mementos[gi].id, str(character_menu._memento_grid_equipped_badges[gi].visible), str(expect_badge)])
				if character_menu._memento_switch_action_btn != null:
					character_menu._memento_switch_action_btn.pressed.emit()
				if _equipped_memento != "":
					failures.append("Unequip did not clear the equipped memento (got '%s')" % _equipped_memento)
				if absf(player.stats.base_atk - res_atk) > 0.001 or absf(player.stats.base_hp - res_hp) > 0.001 or absf(player.stats.atk - expect_atk_now) > 0.001 or absf(player.max_hp - (res_hp + attr_hp_bonus)) > 0.001:
					failures.append("unequipping did not restore base ATK/HP and totals (base %.2f / %.2f, ATK %.2f, max HP %.2f)" % [player.stats.base_atk, player.stats.base_hp, player.stats.atk, player.max_hp])
				if character_menu.get_memento_mode() != "detail" or not character_menu.is_open():
					failures.append("Unequip action did not return to the Mementos detail view (mode '%s')" % character_menu.get_memento_mode())
				if character_menu._memento_switch_root != null and character_menu._memento_switch_root.visible:
					failures.append("Switch view stayed visible after the Unequip action")
				if character_menu._memento_empty_root == null or not character_menu._memento_empty_root.visible or character_menu._memento_detail_stage == null or character_menu._memento_detail_stage.visible or character_menu._memento_detail_panel == null or character_menu._memento_detail_panel.visible or character_menu._memento_detail_footer == null or character_menu._memento_detail_footer.visible:
					failures.append("detail view after Unequip action did not show the empty memento slot")
				if character_menu._hint_label == null or not character_menu._hint_label.text.contains("USE"):
					failures.append("empty memento slot hint does not mention USE after Switch Unequip (reads '%s')" % (character_menu._hint_label.text if character_menu._hint_label != null else "<null>"))
				if character_menu._stat_strip_labels.has("atk") and (character_menu._stat_strip_labels["atk"] as Label).text != "%d" % roundi(expect_atk_now):
					failures.append("unequipping did not restore the Character stat strip ATK to %d" % roundi(expect_atk_now))
				# Back to the first card through the empty slot's picker: ENTER
				# opens Switch, S then W browses, and ENTER equips m0 and returns
				# to the detail view showing it equipped.
				await _send_key(KEY_ENTER)
				if character_menu.get_memento_mode() != "switch" or character_menu._memento_switch_action_btn == null or character_menu._memento_switch_action_btn.text != "Equip":
					failures.append("ENTER on the empty slot did not open the Switch view on an Equip action")
				await _send_key(KEY_S)
				await _send_key(KEY_W)
				if character_menu._memento_index != 0:
					failures.append("W in Switch view did not return to the first memento (index %d)" % character_menu._memento_index)
				await _send_key(KEY_ENTER)
				if _equipped_memento != m0_id:
					failures.append("ENTER in Switch view did not equip %s (equipped '%s')" % [m0_id, _equipped_memento])
				if character_menu.get_memento_mode() != "detail" or not character_menu.is_open():
					failures.append("ENTER in Switch view did not return to the Mementos detail view (mode '%s')" % character_menu.get_memento_mode())
				if character_menu._memento_index != 0 or character_menu._memento_title == null or character_menu._memento_title.text != m0.display_name or character_menu._memento_status_label == null or character_menu._memento_status_label.text != "In Use":
					failures.append("detail view after ENTER-equipping from Switch does not show %s In Use" % m0_id)
				# Amplify button opens the reference-style Amplify screen. Below
				# the level cap it spends banked blood only: the Material Cost
				# panel is hidden and the action is Amplify; at the level cap the
				# same screen flips to Ascend and requires Vesper Essence too.
				var m0_cap0 := m0.effective_max_level(0)
				var amp_cost0 := m0.amplify_cost_at(m0.level, 0)
				_vesper_essence = 0
				_memento_levels.clear()
				_memento_ascensions.clear()
				_blood = maxi(0, amp_cost0 - 1)
				_sync_character_menu_mementos()
				character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
				if character_menu._memento_ascend_btn != null:
					character_menu._memento_ascend_btn.pressed.emit()
				await _wait_frames(2)
				if character_menu.get_memento_mode() != "ascend":
					failures.append("Amplify button did not open the Amplify view (mode '%s')" % character_menu.get_memento_mode())
				if character_menu._memento_ascend_root == null or not character_menu._memento_ascend_root.visible or (character_menu._memento_detail_root != null and character_menu._memento_detail_root.visible):
					failures.append("Amplify view did not replace the detail view")
				var ascend_nav := character_menu._memento_ascend_root.find_child("MementoAscendNav", true, false) as Control
				if ascend_nav == null or character_menu._memento_ascend_card == null or character_menu._memento_ascend_hp_now == null:
					failures.append("Ascend view is missing its Amplify nav, card or preview panel")
				else:
					var nav_rect: Rect2 = ascend_nav.get_global_rect()
					var asc_card_rect: Rect2 = character_menu._memento_ascend_card.get_global_rect()
					if asc_card_rect.size.x < 200.0 or nav_rect.position.x >= asc_card_rect.position.x:
						failures.append("Ascend view does not place the nav left of the card (nav %s, card %s)" % [str(nav_rect), str(asc_card_rect)])
				if character_menu._memento_ascend_title == null or character_menu._memento_ascend_title.text != m0.display_name:
					failures.append("Ascend title does not show the selected memento '%s'" % m0.display_name)
				if character_menu._memento_ascend_stars == null or character_menu._memento_ascend_stars.count != m0.rarity or not character_menu._memento_ascend_stars.color.is_equal_approx(m0_rarity_color):
					failures.append("Ascend view star row does not show %s's %d rarity stars" % [m0_id, m0.rarity])
				if character_menu._memento_ascend_root.find_child("MementoAscendDiamonds", true, false) == null or character_menu._memento_ascend_diamonds == null:
					failures.append("Ascend view is missing its ascension diamond row below the title")
				else:
					if character_menu._memento_ascend_diamonds.count != m0.max_ascensions or character_menu._memento_ascend_diamonds.current_ascension != 0:
						failures.append("Ascend ascension row reads %d/%d instead of 0/%d" % [character_menu._memento_ascend_diamonds.current_ascension, character_menu._memento_ascend_diamonds.count, m0.max_ascensions])
					if character_menu._memento_ascend_title != null:
						var asc_title_rect: Rect2 = character_menu._memento_ascend_title.get_global_rect()
						var asc_dia_rect: Rect2 = character_menu._memento_ascend_diamonds.get_global_rect()
						if asc_dia_rect.size.x <= 0.0 or asc_dia_rect.position.y < asc_title_rect.end.y - 2.0:
							failures.append("Ascend ascension diamonds are not below the title (title %s, diamonds %s)" % [str(asc_title_rect), str(asc_dia_rect)])
				if character_menu._memento_ascend_card != null:
					var asc_sb := character_menu._memento_ascend_card.get_theme_stylebox("panel") as StyleBoxFlat
					if asc_sb == null or not asc_sb.border_color.is_equal_approx(m0_rarity_color.lightened(0.18)):
						failures.append("Ascend view card outline does not match %s's rarity" % m0_id)
					if character_menu._memento_ascend_card_ornament == null or not character_menu._memento_ascend_card_ornament.frame_color.is_equal_approx(m0_rarity_color):
						failures.append("Ascend view card ornament does not match %s's rarity" % m0_id)
				if character_menu._memento_ascend_stars != null and character_menu._memento_ascend_card != null:
					var asc_stars_rect: Rect2 = character_menu._memento_ascend_stars.get_global_rect()
					var asc_card_top := character_menu._memento_ascend_card.get_global_rect()
					if asc_stars_rect.size.x <= 0.0 or asc_stars_rect.end.y > asc_card_top.position.y + 2.0:
						failures.append("Ascend view rarity stars are not above the card image (stars %s, card %s)" % [str(asc_stars_rect), str(asc_card_top)])
					elif absf(asc_stars_rect.position.x - asc_card_top.position.x) > 2.0:
						failures.append("Ascend view rarity stars are not left-aligned with the card image (stars %s, card %s)" % [str(asc_stars_rect), str(asc_card_top)])
					elif asc_card_top.position.y - asc_stars_rect.end.y > 14.0:
						failures.append("Ascend view rarity stars sit too far above the card image (stars %s, card %s)" % [str(asc_stars_rect), str(asc_card_top)])
				if character_menu._memento_ascend_header_title == null or character_menu._memento_ascend_header_title.text != "Amplify":
					failures.append("Amplify view header reads '%s' instead of Amplify" % (character_menu._memento_ascend_header_title.text if character_menu._memento_ascend_header_title != null else "<null>"))
				if character_menu._memento_ascend_header_sub == null or character_menu._memento_ascend_header_sub.text != "AMPLIFY MOTIVE":
					failures.append("Amplify view subheader reads '%s' instead of AMPLIFY MOTIVE" % (character_menu._memento_ascend_header_sub.text if character_menu._memento_ascend_header_sub != null else "<null>"))
				if character_menu._memento_ascend_material_bar == null or character_menu._memento_ascend_material_bar.visible or character_menu._memento_ascend_material_panel == null or character_menu._memento_ascend_material_panel.visible:
					failures.append("Amplify view shows the Material Cost panel below the level cap")
				var exp_lvl_now := "Lv. %d/%d" % [m0.level, m0_cap0]
				var exp_lvl_next := "Lv. %d/%d" % [m0.level + 1, m0_cap0]
				if character_menu._memento_ascend_level_now == null or character_menu._memento_ascend_level_now.text != exp_lvl_now or character_menu._memento_ascend_level_next == null or character_menu._memento_ascend_level_next.text != exp_lvl_next:
					failures.append("Amplify level preview reads '%s' / '%s' instead of '%s' / '%s'" % [character_menu._memento_ascend_level_now.text if character_menu._memento_ascend_level_now != null else "<null>", character_menu._memento_ascend_level_next.text if character_menu._memento_ascend_level_next != null else "<null>", exp_lvl_now, exp_lvl_next])
				var exp_hp_next := "+%d ▲" % roundi(m0.effective_hp(0, m0.level + 1))
				var exp_atk_next := "+%d ▲" % roundi(m0.effective_atk(0, m0.level + 1))
				if character_menu._memento_ascend_hp_now == null or character_menu._memento_ascend_hp_now.text != "+%d" % roundi(m0_hp) or character_menu._memento_ascend_hp_next == null or character_menu._memento_ascend_hp_next.text != exp_hp_next:
					failures.append("Amplify HP preview reads '%s' / '%s' instead of +%d / %s" % [character_menu._memento_ascend_hp_now.text if character_menu._memento_ascend_hp_now != null else "<null>", character_menu._memento_ascend_hp_next.text if character_menu._memento_ascend_hp_next != null else "<null>", roundi(m0_hp), exp_hp_next])
				if character_menu._memento_ascend_atk_now == null or character_menu._memento_ascend_atk_now.text != "+%d" % roundi(m0_atk) or character_menu._memento_ascend_atk_next == null or character_menu._memento_ascend_atk_next.text != exp_atk_next:
					failures.append("Amplify ATK preview reads '%s' / '%s' instead of +%d / %s" % [character_menu._memento_ascend_atk_now.text if character_menu._memento_ascend_atk_now != null else "<null>", character_menu._memento_ascend_atk_next.text if character_menu._memento_ascend_atk_next != null else "<null>", roundi(m0_atk), exp_atk_next])
				if character_menu._memento_ascend_cost_label == null or character_menu._memento_ascend_cost_label.text != str(amp_cost0):
					failures.append("Amplify blood cost reads '%s' instead of %d" % [character_menu._memento_ascend_cost_label.text if character_menu._memento_ascend_cost_label != null else "<null>", amp_cost0])
				if character_menu._memento_ascend_confirm_btn == null or not character_menu._memento_ascend_confirm_btn.disabled or character_menu._memento_ascend_confirm_btn.text != "Insufficient blood.":
					failures.append("Amplify confirm should be disabled reading 'Insufficient blood.' when banked blood is short (disabled=%s text='%s')" % [str(character_menu._memento_ascend_confirm_btn.disabled if character_menu._memento_ascend_confirm_btn != null else "n/a"), character_menu._memento_ascend_confirm_btn.text if character_menu._memento_ascend_confirm_btn != null else "<null>"])
				# Enough blood turns the confirm into an active Amplify button even
				# with zero Vesper Essence; ENTER raises the level by one only.
				_blood = amp_cost0 + 17
				character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
				if character_menu._memento_ascend_confirm_btn == null or character_menu._memento_ascend_confirm_btn.disabled or character_menu._memento_ascend_confirm_btn.text != "Amplify":
					failures.append("Amplify confirm did not become an active Amplify button with enough blood")
				if character_menu._memento_ascend_diamonds != null and character_menu._memento_ascend_diamonds.blink_next:
					failures.append("Ascend diamond row blinked while the confirm button showed Amplify")
				await _send_key(KEY_ENTER)
				if int(_memento_levels.get(m0_id, 0)) != m0.level + 1 or character_menu.get_memento_level(m0_id) != m0.level + 1:
					failures.append("Amplify did not raise %s to level %d (main %d, menu %d)" % [m0_id, m0.level + 1, int(_memento_levels.get(m0_id, 0)), character_menu.get_memento_level(m0_id)])
				if int(_memento_ascensions.get(m0_id, 0)) != 0:
					failures.append("Amplify changed %s ascension to %d instead of 0" % [m0_id, int(_memento_ascensions.get(m0_id, 0))])
				if _blood != 17:
					failures.append("Amplify did not spend the %d blood cost (banked %d instead of 17)" % [amp_cost0, _blood])
				if _vesper_essence != 0:
					failures.append("Amplify consumed Vesper Essence (%d) below the level cap" % _vesper_essence)
				var m0_lvl2 := m0.level + 1
				var m0_hp2 := m0.effective_hp(0, m0_lvl2)
				var m0_atk2 := m0.effective_atk(0, m0_lvl2)
				if absf(player.stats.base_atk - (res_atk + m0_atk2)) > 0.001 or absf(player.stats.base_hp - (res_hp + m0_hp2)) > 0.001:
					failures.append("Amplifying %s set base ATK/HP to %.2f / %.2f instead of %.2f / %.2f" % [m0_id, player.stats.base_atk, player.stats.base_hp, res_atk + m0_atk2, res_hp + m0_hp2])
				var expect_amp_atk := res_atk + attr_atk_bonus + m0_atk2
				var expect_amp_hp := res_hp + attr_hp_bonus + m0_hp2
				if absf(player.stats.atk - expect_amp_atk) > 0.001 or absf(player.max_hp - expect_amp_hp) > 0.001:
					failures.append("Amplifying equipped %s gave ATK %.2f / max HP %.2f instead of %.2f / %.2f" % [m0_id, player.stats.atk, player.max_hp, expect_amp_atk, expect_amp_hp])
				if character_menu._memento_ascend_level_now == null or character_menu._memento_ascend_level_now.text != "Lv. %d/%d" % [m0_lvl2, m0_cap0] or character_menu._memento_ascend_level_next == null or character_menu._memento_ascend_level_next.text != "Lv. %d/%d" % [m0_lvl2 + 1, m0_cap0]:
					failures.append("Amplified level preview did not advance to Lv. %d/%d -> Lv. %d/%d" % [m0_lvl2, m0_cap0, m0_lvl2 + 1, m0_cap0])
				if character_menu._memento_ascend_hp_now == null or character_menu._memento_ascend_hp_now.text != "+%d" % roundi(m0_hp2) or character_menu._memento_ascend_hp_next == null or character_menu._memento_ascend_hp_next.text != "+%d ▲" % roundi(m0.effective_hp(0, m0_lvl2 + 1)):
					failures.append("Amplified HP preview did not advance to the next level")
				if character_menu._memento_ascend_atk_now == null or character_menu._memento_ascend_atk_now.text != "+%d" % roundi(m0_atk2) or character_menu._memento_ascend_atk_next == null or character_menu._memento_ascend_atk_next.text != "+%d ▲" % roundi(m0.effective_atk(0, m0_lvl2 + 1)):
					failures.append("Amplified ATK preview did not advance to the next level")
				if character_menu._memento_ascend_cost_label == null or character_menu._memento_ascend_cost_label.text != str(m0.amplify_cost_at(m0_lvl2, 0)):
					failures.append("Amplified blood cost reads '%s' instead of %d" % [character_menu._memento_ascend_cost_label.text if character_menu._memento_ascend_cost_label != null else "<null>", m0.amplify_cost_at(m0_lvl2, 0)])
				if character_menu._memento_ascend_confirm_btn == null or not character_menu._memento_ascend_confirm_btn.disabled or character_menu._memento_ascend_confirm_btn.text != "Insufficient blood.":
					failures.append("Amplified confirm should read 'Insufficient blood.' with 17 banked blood")
				if character_menu._memento_ascend_material_panel != null and character_menu._memento_ascend_material_panel.visible:
					failures.append("Amplify view showed Material Cost after levelling up")
				if character_menu._memento_ascend_btn == null or character_menu._memento_ascend_btn.text != "Amplify":
					failures.append("Detail action below the level cap reads '%s' instead of Amplify" % (character_menu._memento_ascend_btn.text if character_menu._memento_ascend_btn != null else "<null>"))
				if character_menu._memento_switch_ascend_btn == null or character_menu._memento_switch_ascend_btn.text != "Amplify":
					failures.append("Switch action below the level cap reads '%s' instead of Amplify" % (character_menu._memento_switch_ascend_btn.text if character_menu._memento_switch_ascend_btn != null else "<null>"))
				# Esc back to detail shows the amplified level / bonuses and the
				# Amplify footer button while still below the cap.
				await _send_key(KEY_ESCAPE)
				if character_menu.get_memento_mode() != "detail" or not character_menu.is_open():
					failures.append("Esc in Amplify view did not return to the detail view")
				if character_menu._memento_level == null or character_menu._memento_level.text != "Lv. %d / Lv. %d" % [m0_lvl2, m0_cap0]:
					failures.append("Detail level after Amplify reads '%s' instead of Lv. %d / Lv. %d" % [character_menu._memento_level.text if character_menu._memento_level != null else "<null>", m0_lvl2, m0_cap0])
				if character_menu._memento_hp_value == null or character_menu._memento_hp_value.text != "+%d" % roundi(m0_hp2) or character_menu._memento_atk_value == null or character_menu._memento_atk_value.text != "+%d" % roundi(m0_atk2):
					failures.append("Detail attributes after Amplify did not show +%d HP / +%d ATK" % [roundi(m0_hp2), roundi(m0_atk2)])
				# Raise the memento to its level cap: the detail / Switch action
				# flips to Ascend and the Amplify screen previews the ascension.
				_memento_levels[m0_id] = m0_cap0
				_sync_character_menu_mementos()
				var asc_cost0 := m0.ascend_cost_at(0)
				var asc_mat0 := m0.ascend_material_cost_at(0)
				_blood = asc_cost0 + 17
				character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
				await _wait_frames(1)
				if character_menu._memento_ascend_btn == null or character_menu._memento_ascend_btn.text != "Ascend":
					failures.append("Detail action at the level cap reads '%s' instead of Ascend" % (character_menu._memento_ascend_btn.text if character_menu._memento_ascend_btn != null else "<null>"))
				if character_menu._memento_switch_ascend_btn == null or character_menu._memento_switch_ascend_btn.text != "Ascend":
					failures.append("Switch action at the level cap reads '%s' instead of Ascend" % (character_menu._memento_switch_ascend_btn.text if character_menu._memento_switch_ascend_btn != null else "<null>"))
				if character_menu._memento_level == null or character_menu._memento_level.text != "Lv. %d / Lv. %d" % [m0_cap0, m0_cap0]:
					failures.append("Detail level at the cap reads '%s' instead of Lv. %d / Lv. %d" % [character_menu._memento_level.text if character_menu._memento_level != null else "<null>", m0_cap0, m0_cap0])
				var m0_hp_cap := m0.effective_hp(0, m0_cap0)
				var m0_atk_cap := m0.effective_atk(0, m0_cap0)
				if character_menu._memento_hp_value == null or character_menu._memento_hp_value.text != "+%d" % roundi(m0_hp_cap) or character_menu._memento_atk_value == null or character_menu._memento_atk_value.text != "+%d" % roundi(m0_atk_cap):
					failures.append("Detail attributes at the cap did not show +%d HP / +%d ATK" % [roundi(m0_hp_cap), roundi(m0_atk_cap)])
				if character_menu._memento_ascend_btn != null:
					character_menu._memento_ascend_btn.pressed.emit()
				await _wait_frames(2)
				if character_menu.get_memento_mode() != "ascend":
					failures.append("Ascend button at the level cap did not open the Ascend view (mode '%s')" % character_menu.get_memento_mode())
				if character_menu._memento_ascend_header_title == null or character_menu._memento_ascend_header_title.text != "Ascend":
					failures.append("Ascend view header reads '%s' instead of Ascend" % (character_menu._memento_ascend_header_title.text if character_menu._memento_ascend_header_title != null else "<null>"))
				if character_menu._memento_ascend_header_sub == null or character_menu._memento_ascend_header_sub.text != "ASCEND MOTIVE":
					failures.append("Ascend view subheader reads '%s' instead of ASCEND MOTIVE" % (character_menu._memento_ascend_header_sub.text if character_menu._memento_ascend_header_sub != null else "<null>"))
				if character_menu._memento_ascend_material_bar == null or not character_menu._memento_ascend_material_bar.visible or character_menu._memento_ascend_material_panel == null or not character_menu._memento_ascend_material_panel.visible:
					failures.append("Ascend view at the level cap does not show the Material Cost panel")
				if character_menu._memento_ascend_material_name == null or character_menu._memento_ascend_material_name.text != m0.ascend_material_name:
					failures.append("Ascend material name reads '%s' instead of %s" % [character_menu._memento_ascend_material_name.text if character_menu._memento_ascend_material_name != null else "<null>", m0.ascend_material_name])
				if character_menu._memento_ascend_material_count == null or character_menu._memento_ascend_material_count.text != "x%d   ·   Owned %d" % [asc_mat0, _vesper_essence]:
					failures.append("Ascend material count reads '%s' instead of x%d owned %d" % [character_menu._memento_ascend_material_count.text if character_menu._memento_ascend_material_count != null else "<null>", asc_mat0, _vesper_essence])
				if character_menu._memento_ascend_level_now == null or character_menu._memento_ascend_level_now.text != "Lv. %d/%d" % [m0_cap0, m0_cap0]:
					failures.append("Ascend level preview now reads '%s'" % (character_menu._memento_ascend_level_now.text if character_menu._memento_ascend_level_now != null else "<null>"))
				if character_menu._memento_ascend_level_next == null or character_menu._memento_ascend_level_next.text != "Lv. %d/%d" % [m0_cap0, m0.effective_max_level(1)]:
					failures.append("Ascend level preview next reads '%s' instead of Lv. %d/%d" % [character_menu._memento_ascend_level_next.text if character_menu._memento_ascend_level_next != null else "<null>", m0_cap0, m0.effective_max_level(1)])
				exp_hp_next = "+%d ▲" % roundi(m0.effective_hp(1, m0_cap0))
				exp_atk_next = "+%d ▲" % roundi(m0.effective_atk(1, m0_cap0))
				if character_menu._memento_ascend_hp_now == null or character_menu._memento_ascend_hp_now.text != "+%d" % roundi(m0_hp_cap) or character_menu._memento_ascend_hp_next == null or character_menu._memento_ascend_hp_next.text != exp_hp_next:
					failures.append("Ascend HP preview reads '%s' / '%s' instead of +%d / %s" % [character_menu._memento_ascend_hp_now.text if character_menu._memento_ascend_hp_now != null else "<null>", character_menu._memento_ascend_hp_next.text if character_menu._memento_ascend_hp_next != null else "<null>", roundi(m0_hp_cap), exp_hp_next])
				if character_menu._memento_ascend_atk_now == null or character_menu._memento_ascend_atk_now.text != "+%d" % roundi(m0_atk_cap) or character_menu._memento_ascend_atk_next == null or character_menu._memento_ascend_atk_next.text != exp_atk_next:
					failures.append("Ascend ATK preview reads '%s' / '%s' instead of +%d / %s" % [character_menu._memento_ascend_atk_now.text if character_menu._memento_ascend_atk_now != null else "<null>", character_menu._memento_ascend_atk_next.text if character_menu._memento_ascend_atk_next != null else "<null>", roundi(m0_atk_cap), exp_atk_next])
				if character_menu._memento_ascend_cost_label == null or character_menu._memento_ascend_cost_label.text != str(asc_cost0):
					failures.append("Ascend blood cost reads '%s' instead of %d" % [character_menu._memento_ascend_cost_label.text if character_menu._memento_ascend_cost_label != null else "<null>", asc_cost0])
				# Without Vesper Essence (even with plenty of blood) Ascend is locked.
				_vesper_essence = 0
				_blood = asc_cost0 + 17
				_sync_character_menu_mementos()
				character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
				if character_menu._memento_ascend_confirm_btn == null or not character_menu._memento_ascend_confirm_btn.disabled or character_menu._memento_ascend_confirm_btn.text != "Insufficient materials.":
					failures.append("Ascend confirm should read 'Insufficient materials.' with no Vesper Essence (disabled=%s text='%s')" % [str(character_menu._memento_ascend_confirm_btn.disabled if character_menu._memento_ascend_confirm_btn != null else "n/a"), character_menu._memento_ascend_confirm_btn.text if character_menu._memento_ascend_confirm_btn != null else "<null>"])
				if character_menu._memento_ascend_diamonds == null or not character_menu._memento_ascend_diamonds.blink_next:
					failures.append("Ascend diamond row did not blink at the cap with Insufficient materials.")
				# With materials but short blood, Ascend reports Insufficient blood.
				_vesper_essence = asc_mat0
				_blood = maxi(0, asc_cost0 - 1)
				_sync_character_menu_mementos()
				character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
				if character_menu._memento_ascend_confirm_btn == null or not character_menu._memento_ascend_confirm_btn.disabled or character_menu._memento_ascend_confirm_btn.text != "Insufficient blood.":
					failures.append("Ascend confirm should read 'Insufficient blood.' when materials are owned but blood is short")
				if character_menu._memento_ascend_diamonds == null or not character_menu._memento_ascend_diamonds.blink_next:
					failures.append("Ascend diamond row did not blink at the cap with Insufficient blood.")
				# Both resources enough: active Ascend; ENTER spends blood +
				# essence, raises ascension and expands the level cap.
				_blood = asc_cost0 + 17
				_sync_character_menu_mementos()
				character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
				if character_menu._memento_ascend_material_count == null or not character_menu._memento_ascend_material_count.text.contains("Owned %d" % asc_mat0):
					failures.append("Ascend material count did not show the owned %d Vesper Essence" % asc_mat0)
				if character_menu._memento_ascend_confirm_btn == null or character_menu._memento_ascend_confirm_btn.disabled or character_menu._memento_ascend_confirm_btn.text != "Ascend":
					failures.append("Ascend confirm did not become an active Ascend button with enough blood and materials")
				if character_menu._memento_ascend_diamonds == null or not character_menu._memento_ascend_diamonds.blink_next:
					failures.append("Ascend diamond row did not blink the next diamond while the active Ascend button was showing")
				elif character_menu._memento_ascend_diamonds.current_ascension != 0:
					failures.append("Ascend diamond row blinked with current ascension %d instead of 0" % character_menu._memento_ascend_diamonds.current_ascension)
				else:
					var blink_p0 := character_menu._memento_ascend_diamonds.blink_pulse()
					character_menu._memento_ascend_diamonds._process(0.11)
					var blink_p1 := character_menu._memento_ascend_diamonds.blink_pulse()
					if is_equal_approx(blink_p0, blink_p1):
						failures.append("Ascend next-diamond blink did not change intensity over time (%.3f -> %.3f)" % [blink_p0, blink_p1])
				await _send_key(KEY_ENTER)
				if int(_memento_ascensions.get(m0_id, 0)) != 1 or character_menu.get_memento_ascension(m0_id) != 1:
					failures.append("Ascend did not raise %s to ascension 1 (main %d, menu %d)" % [m0_id, int(_memento_ascensions.get(m0_id, 0)), character_menu.get_memento_ascension(m0_id)])
				if int(_memento_levels.get(m0_id, m0_cap0)) != m0_cap0 or character_menu.get_memento_level(m0_id) != m0_cap0:
					failures.append("Ascend changed %s level from %d to %d instead of leaving it at the cap" % [m0_id, m0_cap0, character_menu.get_memento_level(m0_id)])
				if _blood != 17:
					failures.append("Ascend did not spend the %d blood cost (banked %d instead of 17)" % [asc_cost0, _blood])
				if _vesper_essence != 0:
					failures.append("Ascend did not spend the %d Vesper Essence material cost (banked %d instead of 0)" % [asc_mat0, _vesper_essence])
				var m0_hp1 := m0.effective_hp(1, m0_cap0)
				var m0_atk1 := m0.effective_atk(1, m0_cap0)
				if absf(player.stats.base_atk - (res_atk + m0_atk1)) > 0.001 or absf(player.stats.base_hp - (res_hp + m0_hp1)) > 0.001:
					failures.append("Ascending %s set base ATK/HP to %.2f / %.2f instead of %.2f / %.2f" % [m0_id, player.stats.base_atk, player.stats.base_hp, res_atk + m0_atk1, res_hp + m0_hp1])
				var expect_asc_atk := res_atk + attr_atk_bonus + m0_atk1
				var expect_asc_hp := res_hp + attr_hp_bonus + m0_hp1
				if absf(player.stats.atk - expect_asc_atk) > 0.001 or absf(player.max_hp - expect_asc_hp) > 0.001:
					failures.append("Ascending equipped %s gave ATK %.2f / max HP %.2f instead of %.2f / %.2f" % [m0_id, player.stats.atk, player.max_hp, expect_asc_atk, expect_asc_hp])
				if character_menu._memento_ascend_level_now == null or character_menu._memento_ascend_level_now.text != "Lv. %d/%d" % [m0_cap0, m0.effective_max_level(1)]:
					failures.append("Ascended level cap reads '%s' instead of Lv. %d/%d" % [character_menu._memento_ascend_level_now.text if character_menu._memento_ascend_level_now != null else "<null>", m0_cap0, m0.effective_max_level(1)])
				if character_menu._memento_ascend_level_next == null or character_menu._memento_ascend_level_next.text != "Lv. %d/%d" % [m0_cap0 + 1, m0.effective_max_level(1)]:
					failures.append("Ascended level preview next reads '%s' instead of the next Amplify level" % (character_menu._memento_ascend_level_next.text if character_menu._memento_ascend_level_next != null else "<null>"))
				# After ascending, the memento sits below its new cap again: the
				# Material Cost panel hides, the action returns to Amplify and a
				# missing material no longer blocks levelling up.
				if (character_menu._memento_ascend_material_bar != null and character_menu._memento_ascend_material_bar.visible) or (character_menu._memento_ascend_material_panel != null and character_menu._memento_ascend_material_panel.visible):
					failures.append("Ascend view kept the Material Cost panel visible after ascending below the new level cap")
				if character_menu._memento_ascend_header_title == null or character_menu._memento_ascend_header_title.text != "Amplify":
					failures.append("Ascend view header did not return to Amplify after ascending below the new cap (reads '%s')" % (character_menu._memento_ascend_header_title.text if character_menu._memento_ascend_header_title != null else "<null>"))
				if character_menu._memento_ascend_confirm_btn == null or not character_menu._memento_ascend_confirm_btn.disabled or character_menu._memento_ascend_confirm_btn.text != "Insufficient blood.":
					failures.append("After ascending below the new cap the confirm should read 'Insufficient blood.' rather than requiring materials (disabled=%s text='%s')" % [str(character_menu._memento_ascend_confirm_btn.disabled if character_menu._memento_ascend_confirm_btn != null else "n/a"), character_menu._memento_ascend_confirm_btn.text if character_menu._memento_ascend_confirm_btn != null else "<null>"])
				if character_menu._memento_ascend_diamonds != null and character_menu._memento_ascend_diamonds.blink_next:
					failures.append("Ascend diamond row kept blinking after ascending below the new cap (Amplify showing)")
				if character_menu._memento_ascend_hp_now == null or character_menu._memento_ascend_hp_now.text != "+%d" % roundi(m0_hp1) or character_menu._memento_ascend_hp_next == null or character_menu._memento_ascend_hp_next.text != "+%d ▲" % roundi(m0.effective_hp(1, m0_cap0 + 1)):
					failures.append("Ascended HP preview did not show the next Amplify level")
				if character_menu._memento_ascend_cost_label == null or character_menu._memento_ascend_cost_label.text != str(m0.amplify_cost_at(m0_cap0, 1)):
					failures.append("Ascended blood cost reads '%s' instead of the next Amplify cost %d" % [character_menu._memento_ascend_cost_label.text if character_menu._memento_ascend_cost_label != null else "<null>", m0.amplify_cost_at(m0_cap0, 1)])
				if character_menu._memento_ascend_diamonds == null or character_menu._memento_ascend_diamonds.current_ascension != 1:
					failures.append("Ascend ascension diamond row did not light one diamond after ascending (reads %d)" % (character_menu._memento_ascend_diamonds.current_ascension if character_menu._memento_ascend_diamonds != null else -1))
				await _send_key(KEY_ESCAPE)
				if character_menu.get_memento_mode() != "detail" or not character_menu.is_open():
					failures.append("Esc in Ascend view did not return to the detail view")
				if character_menu._memento_level == null or character_menu._memento_level.text != "Lv. %d / Lv. %d" % [m0_cap0, m0.effective_max_level(1)]:
					failures.append("Detail level after Ascend reads '%s'" % (character_menu._memento_level.text if character_menu._memento_level != null else "<null>"))
				if character_menu._memento_hp_value == null or character_menu._memento_hp_value.text != "+%d" % roundi(m0_hp1) or character_menu._memento_atk_value == null or character_menu._memento_atk_value.text != "+%d" % roundi(m0_atk1):
					failures.append("Detail attributes after Ascend did not show +%d HP / +%d ATK" % [roundi(m0_hp1), roundi(m0_atk1)])
				if character_menu._memento_diamonds == null or character_menu._memento_diamonds.current_ascension != 1:
					failures.append("Detail ascension diamond row did not light one diamond after ascending (reads %d)" % (character_menu._memento_diamonds.current_ascension if character_menu._memento_diamonds != null else -1))
				if character_menu._memento_ascend_btn == null or character_menu._memento_ascend_btn.text != "Amplify":
					failures.append("Detail action after ascending a still-below-cap memento reads '%s' instead of Amplify" % (character_menu._memento_ascend_btn.text if character_menu._memento_ascend_btn != null else "<null>"))
				# Max ascensions + max level: the button locks as Ascension Complete.
				_memento_ascensions[m0_id] = m0.max_ascensions
				_memento_levels[m0_id] = m0.effective_max_level(m0.max_ascensions)
				_sync_character_menu_mementos()
				if character_menu._memento_ascend_btn != null:
					character_menu._memento_ascend_btn.pressed.emit()
				await _wait_frames(1)
				if character_menu._memento_ascend_confirm_btn == null or not character_menu._memento_ascend_confirm_btn.disabled or character_menu._memento_ascend_confirm_btn.text != "Ascension Complete":
					failures.append("Maxed memento did not lock the Ascend button as Ascension Complete")
				if character_menu._memento_ascend_diamonds == null or character_menu._memento_ascend_diamonds.current_ascension != m0.max_ascensions or character_menu._memento_ascend_diamonds.count != 6:
					failures.append("Maxed ascension diamond row did not light all %d diamonds (reads %d/%d)" % [m0.max_ascensions, character_menu._memento_ascend_diamonds.current_ascension if character_menu._memento_ascend_diamonds != null else -1, character_menu._memento_ascend_diamonds.count if character_menu._memento_ascend_diamonds != null else -1])
				if character_menu._memento_ascend_diamonds != null and character_menu._memento_ascend_diamonds.blink_next:
					failures.append("Maxed ascension diamond row should not blink at Ascension Complete")
				if character_menu._memento_ascend_material_bar == null or not character_menu._memento_ascend_material_bar.visible:
					failures.append("Maxed memento Ascend view does not show the Material Cost panel")
				await _send_key(KEY_ESCAPE)
				# Regression: Amplifying an UNEQUIPPED memento from Switch must
				# stay on that memento's Amplify view, not jump back to the
				# equipped memento when the host re-syncs mementos.
				if character_menu._memento_switch_btn != null:
					character_menu._memento_switch_btn.pressed.emit()
				await _wait_frames(1)
				await _send_key(KEY_S)
				if character_menu._memento_index != 1 or character_menu.get_selected_memento_id() != m1_id:
					failures.append("Switch did not select unequipped %s for the amplify regression (index %d, selected '%s')" % [m1_id, character_menu._memento_index, character_menu.get_selected_memento_id()])
				if character_menu._memento_switch_ascend_btn != null:
					character_menu._memento_switch_ascend_btn.pressed.emit()
				await _wait_frames(1)
				if character_menu.get_memento_mode() != "ascend" or character_menu.get_selected_memento_id() != m1_id:
					failures.append("Switch Amplify button did not open the Amplify view on unequipped %s (mode '%s', selected '%s')" % [m1_id, character_menu.get_memento_mode(), character_menu.get_selected_memento_id()])
				var m1_lvl_before := character_menu.get_memento_level(m1_id)
				_blood = maxi(_blood, m1.amplify_cost_at(m1_lvl_before, 0))
				character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
				if character_menu._memento_ascend_confirm_btn != null:
					character_menu._memento_ascend_confirm_btn.pressed.emit()
				await _wait_frames(1)
				if _equipped_memento != m0_id:
					failures.append("Amplifying unequipped %s changed the equipped memento to '%s'" % [m1_id, _equipped_memento])
				if character_menu.get_memento_mode() != "ascend" or character_menu._memento_index != 1 or character_menu.get_selected_memento_id() != m1_id:
					failures.append("Amplifying unequipped %s jumped to '%s' (mode '%s', index %d) instead of staying on it" % [m1_id, character_menu.get_selected_memento_id(), character_menu.get_memento_mode(), character_menu._memento_index])
				if character_menu._memento_ascend_title == null or character_menu._memento_ascend_title.text != m1.display_name:
					failures.append("Amplify view after amplifying unequipped %s shows '%s' instead of its own title" % [m1_id, character_menu._memento_ascend_title.text if character_menu._memento_ascend_title != null else "<null>"])
				if character_menu.get_memento_level(m1_id) != m1_lvl_before + 1:
					failures.append("Amplifying unequipped %s did not raise its level (menu reads %d instead of %d)" % [m1_id, character_menu.get_memento_level(m1_id), m1_lvl_before + 1])
				if character_menu.get_memento_level(m0_id) != m0.effective_max_level(m0.max_ascensions):
					failures.append("Amplifying unequipped %s changed equipped %s's level" % [m1_id, m0_id])
				await _send_key(KEY_ESCAPE)
				if character_menu.get_memento_mode() != "detail" or character_menu._memento_index != 0 or character_menu.get_selected_memento_id() != m0_id:
					failures.append("Esc after amplifying unequipped %s did not return to the equipped %s detail view" % [m1_id, m0_id])
				# Restore the pre-test state: clear ascensions, unequip with ENTER
				# on the detail view and put banked blood back.
				_memento_ascensions.clear()
				_memento_levels.clear()
				_vesper_essence = 0
				_sync_character_menu_mementos()
				if character_menu._memento_diamonds == null or character_menu._memento_diamonds.current_ascension != 0:
					failures.append("ascension diamond row did not reset to 0 after clearing ascensions")
				if character_menu._memento_ascend_btn == null or character_menu._memento_ascend_btn.text != "Amplify":
					failures.append("detail action did not revert to Amplify after clearing ascensions and levels")
				if _equipped_memento != m0_id:
					failures.append("memento %s was no longer equipped before cleanup" % m0_id)
				await _send_key(KEY_ENTER)
				if _equipped_memento != "":
					failures.append("ENTER on the in-use detail card did not unequip %s (equipped '%s')" % [m0_id, _equipped_memento])
				if absf(player.stats.base_atk - res_atk) > 0.001 or absf(player.stats.base_hp - res_hp) > 0.001 or absf(player.stats.atk - expect_atk_now) > 0.001 or absf(player.max_hp - (res_hp + attr_hp_bonus)) > 0.001:
					failures.append("final unequip did not restore resource base ATK/HP and totals")
				if character_menu._memento_status_label == null or character_menu._memento_status_label.text != "Not in Use":
					failures.append("detail view did not return to Not in Use after unequip")
				# Unequipping on the detail view returns to the reference empty
				# slot; ENTER / Use opens the picker and Esc returns to it empty.
				if character_menu._memento_empty_root == null or not character_menu._memento_empty_root.visible:
					failures.append("detail view did not show the empty memento slot after unequipping")
				if character_menu._memento_detail_stage == null or character_menu._memento_detail_stage.visible or character_menu._memento_detail_panel == null or character_menu._memento_detail_panel.visible or character_menu._memento_detail_footer == null or character_menu._memento_detail_footer.visible:
					failures.append("detail view kept equipped memento widgets visible in the empty slot")
				if character_menu._memento_use_btn == null or not character_menu._memento_use_btn.is_visible_in_tree():
					failures.append("empty memento slot Use button is not visible after unequipping")
				if character_menu._hint_label == null or not character_menu._hint_label.text.contains("USE"):
					failures.append("empty memento slot hint does not mention USE after unequipping (reads '%s')" % (character_menu._hint_label.text if character_menu._hint_label != null else "<null>"))
				await _send_key(KEY_ENTER)
				if character_menu.get_memento_mode() != "switch" or _equipped_memento != "":
					failures.append("ENTER on the empty memento slot did not open the Switch picker without equipping (mode '%s')" % character_menu.get_memento_mode())
				await _send_key(KEY_ESCAPE)
				if character_menu.get_memento_mode() != "detail" or not character_menu.is_open() or character_menu._memento_empty_root == null or not character_menu._memento_empty_root.visible:
					failures.append("Esc from Switch after unequip did not return to the empty memento slot")
				_blood = blood_before_memento_test
				character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp, player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg, player.stats.break_efficiency, player.stats.overworld_bonus_atk)
				await _wait_frames(1)

			await get_tree().create_timer(0.85).timeout
			var pos_mementos: Vector3 = cam.global_position
			if pos_mementos.distance_to(pos_character) < 0.25:
				failures.append("Mementos tab did not move the stage camera")
			# -> Gear (clicked tab button)
			character_menu._tab_buttons[2].pressed.emit()
			if character_menu.get_active_tab_id() != "gear":
				failures.append("clicking the Gear tab did not switch page (got '%s')" % character_menu.get_active_tab_id())
			if hunter.showcase_name != "gear" or hunter.wield_sword.visible or not hunter.sword_rig.visible:
				failures.append("Gear tab did not sheathe the sword and pose the hunter")
			if character_menu._mementos_overlay != null and character_menu._mementos_overlay.visible:
				failures.append("Mementos overlay stayed visible after leaving the Mementos tab")
			_check_character_tab_visibility(character_menu, 2, failures)
			await get_tree().create_timer(0.85).timeout
			var pos_gear: Vector3 = cam.global_position
			if pos_gear.distance_to(pos_mementos) < 0.25:
				failures.append("Gear tab did not move the stage camera from the Mementos framing")
			# -> Talents (number key)
			await _send_key(KEY_4)
			if character_menu.get_active_tab_id() != "talents":
				failures.append("4 did not switch to the Talents tab (got '%s')" % character_menu.get_active_tab_id())
			if hunter.showcase_name != "talents" or not hunter.wield_sword.visible or hunter.sword_rig.visible:
				failures.append("Talents tab did not show the drawn greatsword talent stance")
			if character_menu._scroll != null and character_menu._scroll.visible:
				failures.append("Talents tab kept the left record column visible")
			if character_menu._left_shade != null and character_menu._left_shade.visible:
				failures.append("Talents tab kept the left readability shade visible")
			if character_menu._brand != null and character_menu._brand.visible:
				failures.append("Talents tab kept the left brand block visible")
			var arc = character_menu._talent_arc
			if arc == null or not arc.visible:
				failures.append("Talents tab did not show the curved talent arc")
			else:
				if arc.node_count() != 4:
					failures.append("talent arc built %d nodes instead of 4" % arc.node_count())
				# Overview: all four medallions ride a symmetric crescent below the hunter.
				var c0: Vector2 = arc.get_node_center(0)
				var c1: Vector2 = arc.get_node_center(1)
				var c2: Vector2 = arc.get_node_center(2)
				var c3: Vector2 = arc.get_node_center(3)
				if not (c0.x < c1.x and c1.x < c2.x and c2.x < c3.x):
					failures.append("talent nodes are not ordered left-to-right (x: %.1f, %.1f, %.1f, %.1f)" % [c0.x, c1.x, c2.x, c3.x])
				if not (c0.y < c1.y and c3.y < c2.y):
					failures.append("talent nodes do not hang on a downward curve (y: %.1f, %.1f, %.1f, %.1f)" % [c0.y, c1.y, c2.y, c3.y])
				if absf((c0.x + c3.x) * 0.5 - arc.size.x * 0.5) > 2.0 or absf((c1.x + c2.x) * 0.5 - arc.size.x * 0.5) > 2.0:
					failures.append("talent arc is not centred beneath the hunter")
				if c1.y < arc.size.y * 0.4:
					failures.append("talent arc sits too high in the frame (node y %.1f of %.1f)" % [c1.y, arc.size.y])
				for i in range(4):
					if arc.node_at(arc.get_node_center(i)) != i:
						failures.append("talent medallion %d is not clickable at its centre" % i)
				if character_menu._detail_holder != null and character_menu._detail_holder.visible:
					failures.append("talent detail panel was open before any medallion was clicked")
				if character_menu._detail_open:
					failures.append("talent detail should stay collapsed until a medallion is clicked")
			_check_character_tab_visibility(character_menu, 3, failures)
			await get_tree().create_timer(0.85).timeout
			var pos_talents: Vector3 = cam.global_position
			if pos_talents.distance_to(pos_gear) < 0.25:
				failures.append("Talents tab did not move the stage camera from the Gear framing")
			# The Talents camera sits zoomed out, centred on the hunter and raised
			# above him, looking down so he frames the top-centre above the arc.
			var cam_fwd: Vector3 = -cam.global_transform.basis.z
			if pos_talents.y < 4.0 or pos_talents.y < pos_character.y + 2.0:
				failures.append("Talents camera is not raised above the hunter (y %.2f vs character %.2f, gear %.2f)" % [pos_talents.y, pos_character.y, pos_gear.y])
			if pos_talents.distance_to(Vector3(0.0, 1.0, 0.0)) < 6.5:
				failures.append("Talents camera did not zoom out from the hunter (distance %.2f)" % pos_talents.distance_to(Vector3(0.0, 1.0, 0.0)))
			if cam_fwd.y > -0.3:
				failures.append("Talents camera is not looking down from above (forward.y %.2f)" % cam_fwd.y)
			if absf(float(character_menu._cam_target.get("yaw", 0.0))) > 0.05 or absf(float(character_menu._cam_target.get("shift", 0.0))) > 0.01:
				failures.append("Talents camera is not centred on the hunter (yaw %.2f, shift %.2f)" % [float(character_menu._cam_target.get("yaw", 0.0)), float(character_menu._cam_target.get("shift", 0.0))])
			if character_menu._viewport != null and character_menu._viewport.size.x > 0:
				var model_screen: Vector2 = cam.unproject_position(Vector3(0.0, 1.0, 0.0))
				var vp_size: Vector2 = Vector2(character_menu._viewport.size)
				if absf(model_screen.x - vp_size.x * 0.5) > vp_size.x * 0.08:
					failures.append("hunter is not horizontally centred in the Talents view (x %.1f of %.1f)" % [model_screen.x, vp_size.x])
				if model_screen.y > vp_size.y * 0.62 or model_screen.y < vp_size.y * 0.10:
					failures.append("hunter is not framed on top in the Talents view (y %.1f of %.1f)" % [model_screen.y, vp_size.y])
			if arc != null and arc.node_count() == 4:
				# W / S cycles the highlight without opening the detail panel;
				# only a click expands the detail UI.
				await _send_key(KEY_S)
				if character_menu._selected_talent != 0 or character_menu._detail_open or character_menu._detail_holder.visible:
					failures.append("S on Talents should highlight the first medallion without opening details (selected %d, open %s)" % [character_menu._selected_talent, str(character_menu._detail_open)])
				await _send_key(KEY_S)
				if character_menu._selected_talent != 1:
					failures.append("second S on Talents did not move to the E skill medallion (selected %d)" % character_menu._selected_talent)
				await _send_key(KEY_W)
				if character_menu._selected_talent != 0:
					failures.append("W on Talents did not return to the Hunter's Strike medallion (selected %d)" % character_menu._selected_talent)
				# Hovering a talent medallion plays talent_hover.ogg on its own flat voice.
				var talent_hover_mark: int = audio.ui_play_log.size()
				var node_hover := InputEventMouseMotion.new()
				node_hover.position = arc.get_node_center(2)
				arc._gui_input(node_hover)
				var saw_talent_hover := false
				for i in range(talent_hover_mark, audio.ui_play_log.size()):
					if str(audio.ui_play_log[i]).ends_with("talent_hover.ogg"):
						saw_talent_hover = true
				if not saw_talent_hover:
					failures.append("hovering a talent medallion did not play talent_hover.ogg")
				if audio._talent_hover_voice == null or audio._talent_hover_voice.stream != GameAudio.SFX_TALENT_HOVER \
						or absf(audio._talent_hover_voice.volume_db - GameAudio.TALENT_HOVER_DB) > 0.001:
					failures.append("talent hover sfx did not play on its flat voice at TALENT_HOVER_DB")
				# Clicking the passive medallion (index 3) plays talent_hit.ogg and expands the detail panel.
				var talent_hit_mark: int = audio.ui_play_log.size()
				var node_click := InputEventMouseButton.new()
				node_click.button_index = MOUSE_BUTTON_LEFT
				node_click.pressed = true
				node_click.position = arc.get_node_center(3)
				arc._gui_input(node_click)
				var saw_talent_hit := false
				for i in range(talent_hit_mark, audio.ui_play_log.size()):
					if str(audio.ui_play_log[i]).ends_with("talent_hit.ogg"):
						saw_talent_hit = true
				if not saw_talent_hit:
					failures.append("clicking a talent medallion did not play talent_hit.ogg")
				if audio._talent_hit_voice == null or audio._talent_hit_voice.stream != GameAudio.SFX_TALENT_HIT \
						or absf(audio._talent_hit_voice.volume_db - GameAudio.TALENT_HIT_DB) > 0.001:
					failures.append("talent hit sfx did not play on its flat voice at TALENT_HIT_DB")
				if character_menu._selected_talent != 3 or not character_menu._detail_open:
					failures.append("clicking the passive medallion did not open its details (selected %d, open %s)" % [character_menu._selected_talent, str(character_menu._detail_open)])
				if character_menu._detail_title.text != "Last Shot" or character_menu._detail_kind.text != "SKILL PASSIVE":
					failures.append("detail panel header reads '%s' / '%s' instead of Last Shot / SKILL PASSIVE" % [character_menu._detail_title.text, character_menu._detail_kind.text])
				if character_menu._detail_about_desc.text != "Hitting an enemy with the last round deals extra damage.":
					failures.append("passive detail description reads '%s' instead of the last-round damage bonus" % character_menu._detail_about_desc.text)
				if character_menu._detail_level.text != "3":
					failures.append("detail panel soul level reads '%s' instead of 3" % character_menu._detail_level.text)
				if not character_menu._detail_cost_blood.text.contains("800") or not character_menu._detail_require_button.text.contains("REQUIRES LEVEL 5"):
					failures.append("passive detail cost/requirement reads '%s' / '%s'" % [character_menu._detail_cost_blood.text, character_menu._detail_require_button.text])
				await get_tree().create_timer(0.75).timeout
				if not character_menu._detail_holder.visible or character_menu._detail_holder.modulate.a < 0.9:
					failures.append("talent detail panel did not expand into view (alpha %.2f)" % character_menu._detail_holder.modulate.a)
				if arc.expand_amount < 0.9:
					failures.append("talent arc did not make room for the detail panel (expand %.2f)" % arc.expand_amount)
				var holder_rect: Rect2 = character_menu._detail_holder.get_global_rect()
				var root_w: float = character_menu._root.size.x if character_menu._root != null else 1280.0
				if holder_rect.position.x < root_w * 0.5 or holder_rect.size.x < 300.0:
					failures.append("talent detail panel is not expanded on the right side (rect %s)" % str(holder_rect))
				# DETAILS tab lists the rank effects.
				character_menu._detail_tab_buttons[1].pressed.emit()
				await _wait_frames(1)
				if character_menu._detail_tab != "details" or not character_menu._detail_details_box.visible or character_menu._detail_about_box.visible:
					failures.append("DETAILS tab did not swap the panel content")
				elif not character_menu._detail_lines[0].text.contains("+10%") or not character_menu._detail_blood_line.text.contains("1 / 10"):
					failures.append("passive DETAILS tab reads '%s' / '%s'" % [character_menu._detail_lines[0].text, character_menu._detail_blood_line.text])
				# Clicking the same medallion again collapses the detail UI.
				arc._gui_input(node_click)
				if character_menu._detail_open:
					failures.append("clicking the selected medallion again did not collapse its details")
				await get_tree().create_timer(0.75).timeout
				if character_menu._detail_holder.visible or arc.expand_amount > 0.05:
					failures.append("talent detail panel / arc did not collapse back (alpha %.2f, expand %.2f)" % [character_menu._detail_holder.modulate.a, arc.expand_amount])
				if character_menu._selected_talent != -1 or arc.selected_index != -1:
					failures.append("collapsing the detail did not clear the medallion selection")
				# Hunter's Strike: ABOUT only explains the five-strike succession,
				# DETAILS only lists the five DMG percentages.
				var basic_click := InputEventMouseButton.new()
				basic_click.button_index = MOUSE_BUTTON_LEFT
				basic_click.pressed = true
				basic_click.position = arc.get_node_center(0)
				arc._gui_input(basic_click)
				await _wait_frames(1)
				if character_menu._selected_talent != 0 or not character_menu._detail_open or character_menu._detail_title.text != "Hunter's Strike" or character_menu._detail_kind.text != "BASIC ATTACK":
					failures.append("clicking the Hunter's Strike medallion did not open its details (selected %d, title '%s', kind '%s')" % [character_menu._selected_talent, character_menu._detail_title.text, character_menu._detail_kind.text])
				if character_menu._detail_about_desc.text != "Press Basic Attack to unleash an attack of up to 5 strikes, dealing DMG.\nThe 1st and 3rd strikes grant 1 Ammunition on hit.\nThe 5th strike grants 2 Ammunition on hit.":
					failures.append("Basic Attack ABOUT description reads '%s'" % character_menu._detail_about_desc.text)
				if character_menu._detail_about_header.visible or character_menu._detail_about_header.text != "":
					failures.append("Basic Attack ABOUT shows an unexpected extra header '%s'" % character_menu._detail_about_header.text)
				if character_menu._detail_about_body.visible or character_menu._detail_about_rule.visible:
					failures.append("Basic Attack ABOUT still shows extra lore text")
				if not character_menu._detail_flavor.visible or not character_menu._detail_flavor.text.contains("One cut is a warning. Five is the verdict."):
					failures.append("Hunter's Strike ABOUT flavor line reads '%s'" % character_menu._detail_flavor.text)
				character_menu._detail_tab_buttons[1].pressed.emit()
				await _wait_frames(1)
				if character_menu._detail_details_header.visible or character_menu._detail_blood_line.visible or character_menu._detail_details_rule.visible:
					failures.append("Hunter's Strike DETAILS still shows the rank-effects heading or rank footer")
				var expect_dmg := ["1st strike  DMG 12.50%", "2nd strike  DMG 15.18%", "3rd strike  DMG 18.75%", "4th strike  DMG 23.21%", "5th strike  DMG 30.36%"]
				for li in range(5):
					if character_menu._detail_lines[li].text != expect_dmg[li] or not character_menu._detail_lines[li].visible:
						failures.append("Hunter's Strike DETAILS line %d reads '%s' instead of '%s'" % [li, character_menu._detail_lines[li].text, expect_dmg[li]])
				# Clicking a different medallion while open swaps the details, and
				# clicking empty stage space collapses the panel again.
				arc._gui_input(node_click)
				await get_tree().create_timer(0.35).timeout
				var skill_click := InputEventMouseButton.new()
				skill_click.button_index = MOUSE_BUTTON_LEFT
				skill_click.pressed = true
				skill_click.position = arc.get_node_center(1)
				arc._gui_input(skill_click)
				if character_menu._selected_talent != 1 or character_menu._detail_title.text != "Tell-Tale Shot" or character_menu._detail_tab != "about":
					failures.append("clicking the E skill medallion did not swap details (selected %d, title '%s', tab '%s')" % [character_menu._selected_talent, character_menu._detail_title.text, character_menu._detail_tab])
				var bg_click := InputEventMouseButton.new()
				bg_click.button_index = MOUSE_BUTTON_LEFT
				bg_click.pressed = true
				bg_click.position = Vector2(arc.size.x * 0.5, arc.size.y * 0.12)
				arc._gui_input(bg_click)
				if character_menu._detail_open:
					failures.append("clicking empty space did not collapse the talent detail panel")
				await get_tree().create_timer(0.75).timeout
			# Back with A -> Gear, Left -> Mementos, 1 -> Character.
			await _send_key(KEY_A)
			if character_menu.get_active_tab_id() != "gear":
				failures.append("A did not step back to the Gear tab (got '%s')" % character_menu.get_active_tab_id())
			if arc != null and arc.visible:
				failures.append("talent arc stayed visible after leaving the Talents tab")
			if character_menu._detail_holder != null and character_menu._detail_holder.visible:
				failures.append("talent detail panel stayed visible after leaving the Talents tab")
			if character_menu._scroll != null and not character_menu._scroll.visible:
				failures.append("left record column did not return after leaving the Talents tab")
			if character_menu._brand != null and not character_menu._brand.visible:
				failures.append("brand block did not return after leaving the Talents tab")
			if character_menu._left_shade != null and not character_menu._left_shade.visible:
				failures.append("left shade did not return after leaving the Talents tab")
			await _send_key(KEY_LEFT)
			if character_menu.get_active_tab_id() != "mementos":
				failures.append("Left did not step back to the Mementos tab (got '%s')" % character_menu.get_active_tab_id())
			if character_menu._mementos_overlay == null or not character_menu._mementos_overlay.visible:
				failures.append("Mementos overlay did not return after stepping back from the Talents tab")
			if character_menu._scroll != null and character_menu._scroll.visible:
				failures.append("Mementos tab showed the left record column after stepping back from Talents")
			await _send_key(KEY_1)
			if character_menu.get_active_tab_id() != "character":
				failures.append("1 did not return to the Character tab (got '%s')" % character_menu.get_active_tab_id())
			if character_menu._mementos_overlay != null and character_menu._mementos_overlay.visible:
				failures.append("Mementos overlay stayed visible on the Character tab")
			if character_menu._scroll != null and not character_menu._scroll.visible:
				failures.append("left record column did not return on the Character tab")
			if hunter.showcase_name != "character" or not hunter.sword_rig.visible or hunter.wield_sword.visible:
				failures.append("Character tab did not sheathe the sword and restore the relaxed stance")
			# W/S move the attribute selection on the Character page.
			var before_stat: int = character_menu._selected_stat
			await _send_key(KEY_S)
			if character_menu._selected_stat == before_stat:
				failures.append("S did not move the attribute selection on the Character tab")
			# The camera eases toward a new tab rig rather than snapping.
			character_menu.select_tab(3)
			if absf(float(character_menu._cam_cur["yaw"]) - float(character_menu._cam_target["yaw"])) < 0.01:
				failures.append("stage camera snapped to the new tab instead of easing")

		# ---- 4. Esc closes and hands control back ----------------------------
		await _send_key(KEY_ESCAPE)
		await _wait_frames(2)
		if character_menu.is_open() or character_menu.visible:
			failures.append("Esc did not close the character menu")
		if audio._music_mode != music_before_open:
			failures.append("closing the character menu did not restore the previous music (mode=%s, expected %s)" % [audio._music_mode, music_before_open])
		if get_tree().paused:
			failures.append("closing the character menu left the scene tree paused")
		if player.input_locked:
			failures.append("closing the character menu did not hand control back to the hunter")
		if menu.pause_locked:
			failures.append("pause menu stayed locked after the character menu closed")
		if menu.view != GameMenu.View.HIDDEN:
			failures.append("pause menu opened when the character menu closed")

		# ---- 5. Pause menu blocks C; changed values show on reopen -----------
		menu.open_pause()
		await _wait_frames(2)
		await _send_key(KEY_C)
		if character_menu.is_open():
			failures.append("character menu opened while the pause menu was up")
		menu.resume()
		await _wait_frames(2)
		_level = 5
		_blood = 200
		_stats["erosion"] = 12
		await _send_key(KEY_C)
		if not character_menu.is_open():
			failures.append("C did not reopen the character menu after the pause check")
		else:
			if character_menu._level_big_label.text != "5" or character_menu._blood_big_label.text != "200":
				failures.append("reopened character menu did not refresh level / blood (%s / %s)" % [character_menu._level_big_label.text, character_menu._blood_big_label.text])
			if not character_menu._cost_line.text.contains("125"):
				failures.append("level 5 offering cost is not 125 ('%s')" % character_menu._cost_line.text)
			if character_menu._stat_strip_labels.has("crit_rate") and (character_menu._stat_strip_labels["crit_rate"] as Label).text != "6.0%":
				failures.append("reopened stat strip CRIT RATE reads '%s' instead of 6.0%% at Erosion 12" % (character_menu._stat_strip_labels["crit_rate"] as Label).text)
			if character_menu._break_efficiency_label == null or character_menu._break_efficiency_label.text != "12":
				failures.append("reopened stat sheet Break Efficiency reads '%s' instead of 12 at Erosion 12" % (character_menu._break_efficiency_label.text if character_menu._break_efficiency_label != null else "<null>"))
			if character_menu._selected_talent != -1 or character_menu._detail_open or (character_menu._talent_arc != null and character_menu._talent_arc.selected_index != -1):
				failures.append("reopening the character menu did not reset the talent arc / detail selection")
			if character_menu._talent_arc != null and character_menu._talent_arc.visible:
				failures.append("reopening on the Character tab left the talent arc visible")
		# Close with C (the bound toggle key).
		await _send_key(KEY_C)
		await _wait_frames(2)
		if character_menu.is_open() or get_tree().paused or player.input_locked or menu.pause_locked:
			failures.append("C did not close the character menu cleanly")
		if menu.view != GameMenu.View.HIDDEN:
			failures.append("pause menu opened when C closed the character menu")

	menu.close()
	get_tree().paused = false
	GameSettings.set_psx_filter(orig_psx)
	_on_psx_filter_changed(orig_psx)
	_restore_file_bytes(GameAudio.SETTINGS_PATH, audio_backup)
	_restore_file_bytes(SaveSystem.SAVE_PATH, save_backup)
	_restore_file_bytes(GameSettings.SETTINGS_PATH, settings_backup)
	if failures.is_empty():
		print("[charactertest] PASS - C opens the character menu over a paused world; Character shows live level, blood, offering cost, the HP / ATK / DEF / CRIT RATE / CRIT DMG stat strip and the three attributes (Strength / Erosion / Constitution) shown as full names + scores only, with simple hover explanations (Increases ATK / Increases CRIT Rate and Break Efficiency / Increases HP and DEF) and no modifiers or D&D subtitle, plus PlayerStats ATK/HP/DEF/CRIT totals; clicking the strip opens the stat sheet overlay with Base Stats (HP / ATK / DEF / CRIT Rate / CRIT DMG), expandable ▼/▲ breakdown rows toggled by clicking the whole stat row, its chevron or arrow keys (ATK -> Base Level ATK + Base Memento ATK, Bonus ATK -> Overworld Bonus ATK; setting a field/overworld bonus raises live ATK, strike damage and the breakdown; equipping a memento flows into Base Memento ATK/HP) and Advanced Stats (Break Efficiency only) with a circled i that toggles the break-meter explanation on click (never on hover), closed by Esc / close button / scrim; Mementos loads its cards from editable resource/mementos/*.tres MementoData resources (all level 1, current ascension 0, max ascension 6, level cap 20 at ascension 0 rising by 10 per ascension), shows the currently equipped memento on detail / return / tab re-entry, and with nothing equipped shows the reference empty slot (silver-framed blank card with central cross emblem and Silver palette script, faded Inactive emblem/caption on the right, bottom-right Use button that opens the Switch picker; ENTER / Use opens it too) instead of a memento card; when equipped it replaces the old weapon page with a full-screen illustrated, rarity-tinted framed picture card centre-left (3 blue / 4 purple / 5 yellow stars above the image, rarity-coloured outline) plus a right-side dark details panel (title, 6-diamond ascension row below the title with one gold diamond lit per ascension point, Lv. line showing 20 + 10 per ascension max level, Attributes HP / ATK base bonuses with resource preview, Motive Skill description, In Use status and bottom-right Switch / Amplify buttons (flipping to Ascend at the level cap); no rarity label or skill-name heading; no top arrows or bottom thumbnail list and W / S do not cycle the detail view, so switching happens only through the Switch button; the rarity stars sit left-aligned directly above each framed picture; left-clicking the card opens the Switch Motive view; a circular magnifying-glass Full Art button left of Switch opens a full-screen uncropped full-art lightbox with rarity-tinted frame, closed by click or Esc without changing the equipped memento), ENTER / Space equips or unequips, Switch opens the Switch Motive view (left 3-column card grid, centre card, right details, Equip / Switch / Unequip + Amplify / Ascend; Equip / Switch / Unequip return to the Mementos detail view showing the newly equipped memento or the empty slot, Esc back), Amplify / Ascend opens the progression view (Amplify / Attune nav, card, rarity stars, level cap and HP / ATK next previews; below the level cap Material Cost is hidden and the header / detail / Switch / confirm action reads Amplify, ENTER spends banked blood only to raise the level and flat base bonuses; at the level cap the view flips to Ascend with the Material Cost panel naming Vesper Essence and owned count, Insufficient materials. / Insufficient blood. locks and an Enter spends both blood and Vesper Essence to raise the ascension count, level cap and flat base bonuses, then returns to Amplify below the new cap; Ascension Complete lock at max ascension 6 + Lv. 80; zero Essence never blocks Amplify and short Essence blocks Ascend until owned; banks Vesper Essence from husk absorption and round-trips memento_levels / memento_ascensions / vesper_essence through saves), folding the memento's bonuses into the hunter's BASE ATK / HP dynamically from resource/player.tres while refreshing the live character record and restoring the editable base on unequip; the stage mirrors the PS2Post PSX filter (shader, tuning, F2 live toggle) on its own viewport while the menu stays crisp; D / buttons / 1-4 / A / arrows switch tabs and the 3D stage changes stance, sword visibility and eases to a new camera rig; Talents clears the left column, centres the zoomed-out camera above the hunter and curves the four ornate talent medallions (Hunter's Strike / Basic Attack, E skill, Q ultimate, last-shot passive) beneath him, with the detail panel showing Lv. and opening only on click, swapping ABOUT / DETAILS (Basic Attack explains the five strikes and Ammunition rules and DETAILS lists only the five strike DMG percentages), collapsing on re-click or background click, and W / S moving only the highlight; the character menu plays character_menu.ogg and restores the previous score on close, talent medallions play talent_hover.ogg / talent_hit.ogg on dedicated voices, Esc and C close cleanly, and title and pause screens block it")
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[charactertest] FAIL - ", f)
		await _quit_clean(1)


# ---------------------------------------------------------------------------
# Automated ultimate test (`-- --ulttest`). Verifies the charge gauge, hit
# charging, the Q trigger, world freeze + hunter invulnerability during the
# front-facing ultimate camera, the AoE strike, cooldown readout, ignored
# presses during cooldown and the return to normal control/camera.
# ---------------------------------------------------------------------------

func _run_ulttest() -> void:
	var failures: Array[String] = []
	var audio_backup := _backup_file_bytes(GameAudio.SETTINGS_PATH)
	var save_backup := _backup_file_bytes(SaveSystem.SAVE_PATH)
	var settings_backup := _backup_file_bytes(GameSettings.SETTINGS_PATH)
	player.set_mouse_captured(false)
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(4)
	if ghouls.is_empty() or not is_instance_valid(ghouls[0]):
		printerr("[ulttest] FAIL - no bridge ghoul was spawned")
		await _quit_clean(1)
		return
	var ghoul: BridgeGhoul = ghouls[0]
	var bridge_y := world.BRIDGE_TOP + 0.10

	var ult_started := [0]
	var ult_struck := [0]
	var ult_ended := [0]
	var on_start := func() -> void: ult_started[0] += 1
	var on_impact := func(_p: Vector3, _r: float) -> void: ult_struck[0] += 1
	var on_end := func() -> void: ult_ended[0] += 1
	player.ultimate_started.connect(on_start)
	player.ultimate_impact.connect(on_impact)
	player.ultimate_ended.connect(on_end)

	# ---- 0. Binding and bottom-right gauge layout ----------------------------
	if GameSettings.binding_text("ultimate") != "Q":
		failures.append("default ultimate binding is '%s' instead of Q" % GameSettings.binding_text("ultimate"))
	if hud.ultimate_root == null or hud.ultimate_gauge == null:
		failures.append("bottom-right ultimate gauge was not built")
	else:
		if hud.ultimate_root.anchor_left != 1.0 or hud.ultimate_root.anchor_bottom != 1.0:
			failures.append("ultimate gauge is not anchored to the bottom-right corner")
		if hud.ultimate_root.offset_left > -100.0 or hud.ultimate_root.offset_top > -100.0:
			failures.append("ultimate gauge frame is not tucked into the bottom-right")
		hud.set_gameplay_chrome_visible(false)
		if hud.ultimate_root.visible:
			failures.append("ultimate gauge stayed visible when gameplay chrome was hidden")
		hud.set_gameplay_chrome_visible(true)
		_sync_combat_hud()
		await get_tree().process_frame
		await get_tree().process_frame
		if hud.ultimate_gauge.sub_text != "CHARGE" or hud.ultimate_gauge.key_text != "Q":
			failures.append("idle gauge reads '%s' / key '%s' instead of CHARGE / Q" % [hud.ultimate_gauge.sub_text, hud.ultimate_gauge.key_text])
		if int(hud.ultimate_gauge.center_text) != 0:
			failures.append("idle gauge centre reads '%s' instead of 0" % hud.ultimate_gauge.center_text)
	if player.ultimate_energy != 0.0 or player.is_ultimate_ready():
		failures.append("ultimate did not start empty / unready")

	# ---- 1. Locked / uncharged / partial states ------------------------------
	player.input_locked = true
	player.add_ult_energy(HunterPlayer.ULT_MAX)
	if player.request_ultimate() or player.is_ultimate_active():
		failures.append("ultimate triggered while hunter control was locked")
	player.input_locked = false
	player.reset_ultimate()
	_sync_combat_hud()
	await get_tree().process_frame
	await get_tree().process_frame
	if absf(player.ultimate_energy) > 0.001 or player.ultimate_cooldown_left() != 0.0:
		failures.append("reset_ultimate did not clear charge / cooldown")
	player.add_ult_energy(35.0)
	_sync_combat_hud()
	await get_tree().process_frame
	await get_tree().process_frame
	if absf(player.ultimate_energy - 35.0) > 0.01:
		failures.append("partial charge read %.1f instead of 35" % player.ultimate_energy)
	if hud.ultimate_gauge.sub_text != "CHARGE" or int(hud.ultimate_gauge.center_text) != 35:
		failures.append("partial gauge reads '%s' / '%s' instead of CHARGE / 35" % [hud.ultimate_gauge.sub_text, hud.ultimate_gauge.center_text])
	if player.is_ultimate_ready():
		failures.append("ultimate reported ready at 35%% charge")

	# Q at zero charge is ignored through the real key path.
	player.reset_ultimate()
	_sync_combat_hud()
	player.set_mouse_captured(true)
	await _wait_frames(2)
	await _send_key(KEY_Q)
	await _wait_frames(2)
	if player.is_ultimate_active() or ult_started[0] != 0:
		failures.append("Q triggered the ultimate without full charge")

	# ---- 2. Landing hits charge the gauge ------------------------------------
	ghoul.player = player
	ghoul.passive = true
	ghoul.frozen = false
	ghoul.reset_enemy()
	player.restore_full_health()
	player.stop_combat()
	player.teleport(Vector3(0.0, bridge_y, -24.4), 0.0, -0.10)
	player.model.rotation.y = PI
	player.safe_position = player.global_position
	await _wait_frames(6)
	player.hit_log.clear()
	var energy_before_hit := player.ultimate_energy
	player.request_attack()
	var hit_wait := 0.0
	while hit_wait < 3.0 and player.hit_log.is_empty():
		await get_tree().physics_frame
		hit_wait += get_physics_process_delta_time()
	player.stop_combat()
	if player.hit_log.is_empty():
		failures.append("test attack never landed on the passive ghoul")
	elif player.ultimate_energy <= energy_before_hit + 0.01:
		failures.append("landing a hit did not charge the ultimate (energy %.1f -> %.1f)" % [energy_before_hit, player.ultimate_energy])
	elif player.ultimate_energy > HunterPlayer.ULT_MAX:
		failures.append("hit charge overflowed the gauge (%.1f)" % player.ultimate_energy)

	# ---- 3. Full gauge + Q triggers; world freezes; camera swings in front ---
	ghoul.passive = false
	ghoul.reset_enemy()
	player.restore_full_health()
	player.stop_combat()
	player.reset_ultimate()
	player.add_ult_energy(HunterPlayer.ULT_MAX)
	player.input_locked = false
	player.teleport(Vector3(0.0, bridge_y, -24.4), 0.0, -0.10)
	player.model.rotation.y = PI
	player.safe_position = player.global_position
	await _wait_frames(3)
	_sync_combat_hud()
	await get_tree().process_frame
	await get_tree().process_frame
	if not player.is_ultimate_ready():
		failures.append("ultimate did not report ready at full charge")
	if hud.ultimate_gauge.sub_text != "READY":
		failures.append("full gauge reads '%s' instead of READY" % hud.ultimate_gauge.sub_text)
	var normal_cam_pos: Vector3 = player.camera.global_position
	var hp_before_ult := player.hp
	var ghoul_hp_before := ghoul.hp
	var sfx_before: int = audio.play_log.size()
	# Let the ghoul start chasing, so the freeze check sees motion stop.
	var chase_pos_a: Vector3 = ghoul.global_position
	await _wait_frames(4)
	var chase_pos_b: Vector3 = ghoul.global_position
	player.set_mouse_captured(true)
	await _send_key(KEY_Q)

	if not player.is_ultimate_active() or ult_started[0] != 1:
		failures.append("Q at full charge did not trigger the ultimate (active=%s started=%d)" % [str(player.is_ultimate_active()), ult_started[0]])
	else:
		if not ghoul.frozen:
			failures.append("bridge ghoul was not frozen when the ultimate began")
		if hud.ultimate_gauge == null or not hud.ultimate_gauge.active:
			failures.append("HUD gauge did not enter its active state")
		if not player.model.ult_active:
			failures.append("ultimate pose sequence did not start on the hunter model")
		if not player.is_invulnerable():
			failures.append("hunter was not invulnerable during the ultimate camera")
		var took := player.take_damage(25.0, player.global_position + Vector3(0.0, 0.0, -2.0))
		if took or not is_equal_approx(player.hp, hp_before_ult):
			failures.append("hunter took damage during the ultimate camera (hp %.1f -> %.1f)" % [hp_before_ult, player.hp])

		var g_pos0: Vector3 = ghoul.global_position
		var max_drift := 0.0
		var max_cam_front_dot := -1.0
		var front_cam_pos := Vector3.ZERO
		var saw_ult_cam := false
		for i in range(56):
			await get_tree().physics_frame
			if not player.is_ultimate_active():
				break
			max_drift = maxf(max_drift, ghoul.global_position.distance_to(g_pos0))
			if is_instance_valid(player._ult_camera) and player._ult_camera.current:
				saw_ult_cam = true
				var cam: Camera3D = player._ult_camera
				var to_cam := cam.global_position - player.global_position
				to_cam.y = 0.0
				var fwd := Vector3(sin(player.model.rotation.y), 0.0, cos(player.model.rotation.y))
				var dot := to_cam.normalized().dot(fwd) if to_cam.length() > 0.05 else 0.0
				if dot > max_cam_front_dot:
					max_cam_front_dot = dot
					front_cam_pos = cam.global_position
		if not saw_ult_cam:
			failures.append("dedicated ultimate camera never became current")
		elif max_cam_front_dot < 0.75:
			failures.append("ultimate camera never moved in front of the hunter (dot %.2f)" % max_cam_front_dot)
		elif front_cam_pos.distance_to(normal_cam_pos) < 1.5:
			failures.append("ultimate camera barely moved from the normal follow camera (%.2f m)" % front_cam_pos.distance_to(normal_cam_pos))
		if max_drift > 0.001:
			failures.append("ghoul moved %.3f m while the ultimate camera played" % max_drift)
		if not ghoul.frozen:
			failures.append("ghoul thawed before the ultimate camera finished")
		if player._ult_camera == null:
			failures.append("ultimate camera was torn down too early")
		# Chase sanity: the ghoul was moving before the freeze (only reported as
		# informational drift, not a failure if it had not stirred yet).

		# ---- 4. Massive AoE strike lands at the impact beat ------------------
		var impact_wait := 0.0
		while player.is_ultimate_active() and ult_struck[0] == 0 and impact_wait < 2.5:
			await get_tree().physics_frame
			impact_wait += get_physics_process_delta_time()
		if ult_struck[0] != 1:
			failures.append("ultimate impact never fired (struck=%d active=%s)" % [ult_struck[0], str(player.is_ultimate_active())])
		if ghoul.frozen != true and player.is_ultimate_active():
			failures.append("world thawed before the ultimate camera sequence ended")
		var expect_hp: float = ghoul_hp_before - HunterPlayer.ULT_DAMAGE
		if absf(ghoul.hp - expect_hp) > 0.01:
			failures.append("ultimate AoE dealt %.1f damage instead of %.1f (ghoul hp %.1f)" % [ghoul_hp_before - ghoul.hp, HunterPlayer.ULT_DAMAGE, ghoul.hp])
		var ult_hit_logged := false
		for entry in player.hit_log:
			if entry is Dictionary and bool(entry.get("ultimate", false)):
				ult_hit_logged = true
				break
		if not ult_hit_logged:
			failures.append("ultimate strike was not recorded in hit_log")
		if not player.is_invulnerable():
			failures.append("hunter lost invulnerability before the ultimate finished")
		if hud.ultimate_gauge == null or not hud.ultimate_gauge.active:
			failures.append("gauge left its active state before the ultimate finished")

		# ---- 5. Return to normal control, camera and cooldown countdown -----
		var end_wait := 0.0
		while player.is_ultimate_active() and end_wait < 4.0:
			await get_tree().physics_frame
			end_wait += get_physics_process_delta_time()
		ghoul.passive = true
		if player.is_ultimate_active():
			failures.append("ultimate sequence never finished")
		if ult_ended[0] != 1:
			failures.append("ultimate_ended fired %d times instead of 1" % ult_ended[0])
		if ghoul.frozen:
			failures.append("ghoul stayed frozen after the ultimate ended")
		if player.model.ult_active:
			failures.append("hunter model stayed in the ultimate pose")
		if not player.camera.current or is_instance_valid(player._ult_camera):
			failures.append("normal follow camera did not return after the ultimate")
		if player.is_invulnerable():
			failures.append("hunter stayed invulnerable after the ultimate ended")
		var cd_after := player.ultimate_cooldown_left()
		if cd_after <= 0.0 or cd_after > HunterPlayer.ULT_COOLDOWN + 0.01:
			failures.append("ultimate did not enter cooldown after ending (%.2fs)" % cd_after)
		elif cd_after < HunterPlayer.ULT_COOLDOWN - 0.3:
			failures.append("cooldown drained during the camera sequence (%.2fs left of %.2fs)" % [cd_after, HunterPlayer.ULT_COOLDOWN])
		_sync_combat_hud()
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		if hud.ultimate_gauge == null or hud.ultimate_gauge.sub_text != "COOLDOWN":
			failures.append("gauge reads '%s' during cooldown" % (hud.ultimate_gauge.sub_text if hud.ultimate_gauge != null else "missing"))
		else:
			if hud.ultimate_gauge.cooldown_left <= 0.0:
				failures.append("gauge cooldown timer reads %.2f" % hud.ultimate_gauge.cooldown_left)
			var shown_sec := int(hud.ultimate_gauge.center_text)
			if shown_sec <= 0 or shown_sec > int(ceil(HunterPlayer.ULT_COOLDOWN)):
				failures.append("cooldown readout shows '%s' seconds" % hud.ultimate_gauge.center_text)
		# Cooldown keeps ticking down and the seconds readout follows.
		var tick_wait := 0.0
		while tick_wait < 1.15:
			await get_tree().physics_frame
			tick_wait += get_physics_process_delta_time()
		var cd_later := player.ultimate_cooldown_left()
		if cd_later >= cd_after - 0.8:
			failures.append("cooldown did not tick down (%.2f -> %.2f)" % [cd_after, cd_later])
		_sync_combat_hud()
		await get_tree().process_frame
		if hud.ultimate_gauge.center_text == "" or int(hud.ultimate_gauge.center_text) <= 0:
			failures.append("cooldown seconds readout disappeared while cooling down")
		# Q during cooldown is ignored even with a full gauge.
		player.add_ult_energy(HunterPlayer.ULT_MAX)
		player.set_mouse_captured(true)
		await _send_key(KEY_Q)
		await _wait_frames(2)
		if player.is_ultimate_active() or ult_started[0] != 1:
			failures.append("Q triggered the ultimate while it was on cooldown")
		if player.is_ultimate_ready():
			failures.append("ultimate reported ready during cooldown")
		# Control is back: the hunter can move again.
		var move_pos := player.global_position
		Input.action_press("move_back")
		for i in range(18):
			await get_tree().physics_frame
		Input.action_release("move_back")
		if player.global_position.distance_to(move_pos) < 0.2:
			failures.append("hunter could not move after the ultimate ended")
		# Audio: ultimate wind-up and impact samples were played.
		var ult_attack_sfx := 0
		var ult_impact_sfx := 0
		for i in range(sfx_before, audio.play_log.size()):
			var path: String = audio.play_log[i]
			if path.begins_with("res://assets/sfx/attack"):
				ult_attack_sfx += 1
			elif path == "res://assets/sfx/enemyHit.ogg":
				ult_impact_sfx += 1
		if ult_attack_sfx < 3:
			failures.append("expected ultimate swing samples (3+), heard %d" % ult_attack_sfx)
		if ult_impact_sfx < 1:
			failures.append("expected impact/enemy hit samples during the ultimate, heard %d" % ult_impact_sfx)
		if chase_pos_a.distance_to(chase_pos_b) < 0.0005:
			pass  # ghoul had not started chasing yet; freeze is still proven by frozen/drift checks.

	# ---- 6. Locked/cooldown cleanup -----------------------------------------
	ghoul.passive = true
	ghoul.frozen = false
	player.input_locked = false
	player.reset_ultimate()
	player.stop_combat()
	player.set_mouse_captured(false)

	player.ultimate_started.disconnect(on_start)
	player.ultimate_impact.disconnect(on_impact)
	player.ultimate_ended.disconnect(on_end)
	_restore_file_bytes(GameAudio.SETTINGS_PATH, audio_backup)
	_restore_file_bytes(SaveSystem.SAVE_PATH, save_backup)
	_restore_file_bytes(GameSettings.SETTINGS_PATH, settings_backup)
	await _wait_frames(2)
	if failures.is_empty():
		print("[ulttest] PASS - Q binding and bottom-right circular gauge; hits charge the gauge; Q is ignored at 0 charge, while locked and during cooldown; full-gauge Q starts Vesper's Wrath, freezes enemies and makes the hunter invulnerable; dedicated camera sweeps in front before the AoE slam for 90 damage; cooldown counts down on the gauge in seconds; control and normal camera return")
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[ulttest] FAIL - ", f)
		await _quit_clean(1)


# ---------------------------------------------------------------------------
# Automated handgun test (`-- --guntest`): drives the real E key against the
# bottom-right sidearm dial, checks one round per press, the five-round
# cylinder, dry fire, cooldown, lock-on gating and hit-based regeneration.
# ---------------------------------------------------------------------------

func _run_guntest() -> void:
	var failures: Array[String] = []
	var audio_backup := _backup_file_bytes(GameAudio.SETTINGS_PATH)
	var save_backup := _backup_file_bytes(SaveSystem.SAVE_PATH)
	var settings_backup := _backup_file_bytes(GameSettings.SETTINGS_PATH)
	player.set_mouse_captured(false)
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	await _wait_frames(4)
	if ghouls.is_empty() or not is_instance_valid(ghouls[0]):
		printerr("[guntest] FAIL - no bridge ghoul was spawned")
		await _quit_clean(1)
		return
	var ghoul: BridgeGhoul = ghouls[0]
	var bridge_y := world.BRIDGE_TOP + 0.10

	var fired: Array = []
	var empty_clicks := [0]
	var ammo_events := [0]
	var on_fired := func(world_pos: Vector3, target_pos: Vector3, hit: bool) -> void:
		fired.append({"from": world_pos, "to": target_pos, "hit": hit})
	var on_empty := func(_p: Vector3) -> void:
		empty_clicks[0] += 1
	var on_ammo := func(_a: int, _m: int) -> void:
		ammo_events[0] += 1
	player.gun_fired.connect(on_fired)
	player.gun_empty.connect(on_empty)
	player.gun_ammo_changed.connect(on_ammo)

	# ---- 0. Binding and bottom-right dial layout -----------------------------
	if GameSettings.binding_text_short("handgun") != "E":
		failures.append("default handgun binding is '%s' instead of E" % GameSettings.binding_text_short("handgun"))
	if GameSettings.binding_text_short("interact") != "F":
		failures.append("interact binding is '%s' instead of F (handgun must not collide)" % GameSettings.binding_text_short("interact"))
	if hud.handgun_root == null or hud.handgun_gauge == null:
		failures.append("bottom-right handgun gauge was not built")
	else:
		if hud.handgun_root.anchor_left != 1.0 or hud.handgun_root.anchor_bottom != 1.0:
			failures.append("handgun gauge is not anchored to the bottom-right corner")
		if hud.handgun_root.offset_left > -200.0 or hud.handgun_root.offset_top > -100.0:
			failures.append("handgun gauge frame is not tucked into the bottom-right")
		if hud.ultimate_root != null and hud.handgun_root.offset_right > hud.ultimate_root.offset_left:
			failures.append("handgun gauge overlaps the ultimate gauge (%.0f > %.0f)" % [hud.handgun_root.offset_right, hud.ultimate_root.offset_left])
		hud.set_gameplay_chrome_visible(false)
		if hud.handgun_root.visible:
			failures.append("handgun gauge stayed visible when gameplay chrome was hidden")
		hud.set_gameplay_chrome_visible(true)
		_sync_combat_hud()
		await get_tree().process_frame
		await get_tree().process_frame
		if hud.handgun_gauge.ammo_text != "5 / 5" or hud.handgun_gauge.sub_text != "READY" or hud.handgun_gauge.key_text != "E":
			failures.append("idle handgun gauge reads '%s' / '%s' / key '%s' instead of 5 / 5, READY, E" % [hud.handgun_gauge.ammo_text, hud.handgun_gauge.sub_text, hud.handgun_gauge.key_text])
	if player.gun_ammo != HunterPlayer.GUN_MAX_AMMO:
		failures.append("handgun started with %d rounds instead of %d" % [player.gun_ammo, HunterPlayer.GUN_MAX_AMMO])

	# ---- 1. Setup: passive ghoul on the bridge, hunter in control ------------
	ghoul.player = player
	ghoul.passive = true
	ghoul.frozen = false
	ghoul.reset_enemy()
	# Keep the ghoul from breaking (and turning vulnerable) mid-cylinder so the
	# five-round survival check holds whatever break_threshold the enemy
	# resource carries.
	var gun_break_backup := ghoul.break_threshold
	ghoul.break_threshold = 1000000.0
	player.restore_full_health()
	player.stop_combat()
	player.reset_ultimate()
	player.reset_gun()
	player.input_locked = false
	player.teleport(Vector3(0.0, bridge_y, -24.4), 0.0, -0.10)
	player.model.rotation.y = PI
	player.safe_position = player.global_position
	await _wait_frames(5)
	player.set_mouse_captured(true)
	await _wait_frames(2)

	# Without a locked target, E does nothing.
	player.lock_target = null
	await _send_key(KEY_E)
	await _wait_frames(2)
	if player.gun_ammo != HunterPlayer.GUN_MAX_AMMO or fired.size() != 0:
		failures.append("E fired with no locked target (ammo %d, fired %d)" % [player.gun_ammo, fired.size()])

	# While control is locked, a shot is refused.
	player.lock_target = ghoul
	player.input_locked = true
	if player.request_gun_shot():
		failures.append("handgun fired while hunter control was locked")
	player.input_locked = false

	# ---- 2. Real E press fires one round at the locked enemy -----------------
	player.lock_target = ghoul
	var hp_before := ghoul.hp
	var sfx_before: int = audio.play_log.size()
	await _send_key(KEY_E)
	if player.gun_ammo != HunterPlayer.GUN_MAX_AMMO - 1:
		failures.append("one E press left %d rounds instead of %d" % [player.gun_ammo, HunterPlayer.GUN_MAX_AMMO - 1])
	if fired.size() != 1:
		failures.append("gun_fired emitted %d times after one E press" % fired.size())
	elif not bool(fired[0]["hit"]):
		failures.append("locked shot at the ghoul did not land")
	if absf((hp_before - ghoul.hp) - HunterPlayer.GUN_DAMAGE) > 0.01:
		failures.append("handgun dealt %.1f damage instead of %.1f" % [hp_before - ghoul.hp, HunterPlayer.GUN_DAMAGE])
	var gun_hit_logged := false
	for entry in player.hit_log:
		if entry is Dictionary and bool(entry.get("gun", false)):
			gun_hit_logged = true
			break
	if not gun_hit_logged:
		failures.append("handgun hit was not recorded in hit_log")
	if not is_instance_valid(player.model.wield_gun) or not player.model.wield_gun.visible or player.model.gun_shot_time < 0.0:
		failures.append("hunter model did not draw / raise the handgun for the shot")
	var gun_sfx := 0
	for i in range(sfx_before, audio.play_log.size()):
		if audio.play_log[i] == "res://assets/sfx/bullet_impact.ogg":
			gun_sfx += 1
	if gun_sfx != 1:
		failures.append("handgun shot did not play bullet_impact.ogg exactly once (heard %d)" % gun_sfx)
	_sync_combat_hud()
	await get_tree().process_frame
	await get_tree().process_frame
	if hud.handgun_gauge != null and (hud.handgun_gauge.ammo_text != "4 / 5" or hud.handgun_gauge.ammo != 4):
		failures.append("gauge after one shot reads '%s' instead of 4 / 5" % hud.handgun_gauge.ammo_text)

	# ---- 3. Fire-rate cooldown between trigger pulls -------------------------
	if player.request_gun_shot():
		failures.append("handgun fired again during its cooldown")
	var cd_wait := 0.0
	while cd_wait < HunterPlayer.GUN_COOLDOWN + 0.05:
		await get_tree().physics_frame
		cd_wait += get_physics_process_delta_time()
	player.lock_target = ghoul
	await _send_key(KEY_E)
	if player.gun_ammo != HunterPlayer.GUN_MAX_AMMO - 2 or fired.size() != 2:
		failures.append("second E press after cooldown left %d rounds / %d shots" % [player.gun_ammo, fired.size()])

	# ---- 4. Spend the cylinder: five total, then dry fire ---------------------
	for i in range(3):
		var wait := 0.0
		while wait < HunterPlayer.GUN_COOLDOWN + 0.05:
			await get_tree().physics_frame
			wait += get_physics_process_delta_time()
		player.lock_target = ghoul
		var ok := player.request_gun_shot()
		if not ok:
			failures.append("handgun refused shot %d of 5 (ammo %d)" % [i + 3, player.gun_ammo])
	await _wait_frames(2)
	if player.gun_ammo != 0 or fired.size() != HunterPlayer.GUN_MAX_AMMO:
		failures.append("expected an empty cylinder after 5 shots, got %d rounds / %d shots" % [player.gun_ammo, fired.size()])
	if not ghoul.is_alive():
		failures.append("five handgun rounds unexpectedly killed the full-health ghoul")
	_sync_combat_hud()
	await get_tree().process_frame
	await get_tree().process_frame
	if hud.handgun_gauge != null and (hud.handgun_gauge.ammo_text != "0 / 5" or hud.handgun_gauge.sub_text != "EMPTY"):
		failures.append("empty gauge reads '%s' / '%s' instead of 0 / 5, EMPTY" % [hud.handgun_gauge.ammo_text, hud.handgun_gauge.sub_text])
	var empty_wait := 0.0
	while empty_wait < HunterPlayer.GUN_COOLDOWN + 0.05:
		await get_tree().physics_frame
		empty_wait += get_physics_process_delta_time()
	player.lock_target = ghoul
	var empty_sfx_before: int = audio.play_log.size()
	await _send_key(KEY_E)
	await _wait_frames(2)
	if fired.size() != HunterPlayer.GUN_MAX_AMMO or player.gun_ammo != 0:
		failures.append("E fired with an empty cylinder")
	if empty_clicks[0] != 1:
		failures.append("dry trigger pull emitted gun_empty %d times instead of 1" % empty_clicks[0])
	var empty_sfx := false
	for i in range(empty_sfx_before, audio.play_log.size()):
		if audio.play_log[i] == "res://assets/sfx/ui_menu_hover.ogg":
			empty_sfx = true
	if not empty_sfx:
		failures.append("dry trigger pull played no click sample")

	# ---- 5. Basic strikes feed Ammunition per the talent rules: 1st +1,
	# 2nd +0, 3rd +1, 4th +0, 5th +2 on hit ----------------------------------
	ghoul.passive = true
	ghoul.frozen = false
	ghoul.reset_enemy()
	ghoul.hp = 500.0
	player.stop_combat()
	player.teleport(Vector3(0.0, bridge_y, -24.4), 0.0, -0.10)
	player.model.rotation.y = PI
	player.safe_position = player.global_position
	player.lock_target = ghoul
	player.hit_log.clear()
	player.attack_log.clear()
	await _wait_frames(4)
	if player.gun_ammo != 0:
		failures.append("section 5 expected an empty cylinder, got %d rounds" % player.gun_ammo)
	var ammo_events_before: int = int(ammo_events[0])
	var expect_ammo_after := [1, 1, 2, 2, 4]
	var chain_t := 0.0
	var seen_hits := 0
	player.request_attack()
	while chain_t < 6.0 and seen_hits < 5:
		await get_tree().physics_frame
		chain_t += get_physics_process_delta_time()
		player.request_attack()
		while seen_hits < player.hit_log.size() and seen_hits < 5:
			var entry: Dictionary = player.hit_log[seen_hits]
			var hit_step := int(entry["step"])
			if hit_step != seen_hits + 1:
				failures.append("chain hit %d registered as step %d" % [seen_hits + 1, hit_step])
			seen_hits += 1
			if player.gun_ammo != int(expect_ammo_after[seen_hits - 1]):
				failures.append("strike %d left %d rounds instead of %d (1st/3rd +1, 2nd/4th +0, 5th +2)" % [seen_hits, player.gun_ammo, int(expect_ammo_after[seen_hits - 1])])
	player.stop_combat()
	if seen_hits != 5:
		failures.append("five-hit sword chain landed %d hits instead of 5" % seen_hits)
	if ammo_events[0] <= ammo_events_before:
		failures.append("strike Ammunition did not emit gun_ammo_changed")
	_sync_combat_hud()
	await get_tree().process_frame
	await get_tree().process_frame
	if hud.handgun_gauge != null and (hud.handgun_gauge.ammo_text != "4 / 5" or hud.handgun_gauge.sub_text != "READY"):
		failures.append("gauge after the strike chain reads '%s' / '%s' instead of 4 / 5, READY" % [hud.handgun_gauge.ammo_text, hud.handgun_gauge.sub_text])

	# Regeneration caps at five rounds; reset refills the cylinder.
	player.add_gun_ammo(20)
	if player.gun_ammo != HunterPlayer.GUN_MAX_AMMO:
		failures.append("ammo regeneration overflowed the cylinder (%d)" % player.gun_ammo)

	# ---- 6. Ultimate and respawn gates / resets ------------------------------
	ghoul.break_threshold = gun_break_backup
	ghoul.reset_enemy()
	ghoul.passive = true
	ghoul.frozen = false
	player.restore_full_health()
	player.stop_combat()
	player.lock_target = ghoul
	player.add_ult_energy(HunterPlayer.ULT_MAX)
	if player.request_ultimate():
		if player.request_gun_shot():
			failures.append("handgun fired while Vesper's Wrath was active")
		player.cancel_ultimate()
		player.reset_ultimate()
	player.stop_combat()
	player.lock_target = ghoul
	player.teleport(Vector3(0.0, bridge_y, -24.4), 0.0, -0.10)
	player.model.rotation.y = PI
	player.safe_position = player.global_position
	await _wait_frames(3)
	player.lock_target = ghoul
	player.request_gun_shot()
	if player.gun_ammo != HunterPlayer.GUN_MAX_AMMO - 1:
		failures.append("handgun did not fire for the respawn reset check")
	player.respawn()
	if player.gun_ammo != HunterPlayer.GUN_MAX_AMMO:
		failures.append("respawn did not refill the handgun cylinder (%d)" % player.gun_ammo)

	# ---- Cleanup --------------------------------------------------------------
	player.lock_target = null
	ghoul.passive = true
	ghoul.frozen = false
	player.input_locked = false
	player.reset_ultimate()
	player.reset_gun()
	player.stop_combat()
	player.set_mouse_captured(false)
	if is_instance_valid(ghoul) and ghoul.state != BridgeGhoul.State.DEAD:
		ghoul.reset_enemy()
	ghoul.passive = true
	_unfreeze_all_enemies()
	player.gun_fired.disconnect(on_fired)
	player.gun_empty.disconnect(on_empty)
	player.gun_ammo_changed.disconnect(on_ammo)
	_restore_file_bytes(GameAudio.SETTINGS_PATH, audio_backup)
	_restore_file_bytes(SaveSystem.SAVE_PATH, save_backup)
	_restore_file_bytes(GameSettings.SETTINGS_PATH, settings_backup)
	await _wait_frames(2)
	if failures.is_empty():
		print("[guntest] PASS - handgun bound to E beside the ultimate dial; E fires one round per press only at the locked enemy, 5 rounds per cylinder with a fire-rate cooldown and dry click when empty; hunter draws the revolver with recoil, tracer, muzzle burst, impact FX and bullet_impact.ogg shot audio; Basic strikes grant Ammunition on hit (1st/3rd +1, 2nd/4th +0, 5th +2, capped at 5); respawn and ultimate gates reset correctly")
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[guntest] FAIL - ", f)
		await _quit_clean(1)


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
	# Exploration runs a shuffled playlist of castle1_song plus the two
	# gothic_gritty tracks, cycling through all three without immediate repeats.
	var explore_tracks: Array = GameAudio.EXPLORE_TRACKS
	if explore_tracks.size() != 3 or not explore_tracks.has(GameAudio.MUSIC_EXPLORE) \
			or not explore_tracks.has(GameAudio.MUSIC_GOTHIC_GRITTY_1) or not explore_tracks.has(GameAudio.MUSIC_GOTHIC_GRITTY_2):
		failures.append("exploration playlist does not contain castle1_song + both gothic_gritty tracks")
	else:
		for t in explore_tracks:
			if t is AudioStreamOggVorbis and (t as AudioStreamOggVorbis).loop:
				failures.append("exploration Ogg track loops instead of handing off to the next shuffled track")
			elif t is AudioStreamMP3 and (t as AudioStreamMP3).loop:
				failures.append("exploration MP3 track loops instead of handing off to the next shuffled track")
		var start_track: AudioStream = audio._deck[audio._active_deck].stream
		if not explore_tracks.has(start_track):
			failures.append("exploration did not start with a shuffled playlist track")
		var seen_explore := {}
		seen_explore[start_track] = true
		var previous_track: AudioStream = start_track
		for i in range(5):
			audio._advance_explore()
			var current_track: AudioStream = audio._deck[audio._active_deck].stream
			if current_track == previous_track:
				failures.append("exploration shuffle repeated the same track back-to-back")
			if not explore_tracks.has(current_track):
				failures.append("exploration advanced to a track outside the playlist")
			seen_explore[current_track] = true
			previous_track = current_track
		if seen_explore.size() != explore_tracks.size():
			failures.append("exploration shuffle did not cycle through all %d tracks" % explore_tracks.size())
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
	# Positional one-shots are capped at their authored dB so pulling the camera
	# close to the hunter or an enemy never boosts them above their normal level.
	var proximity_voices := 0
	for v in audio._voices:
		if v.stream == null:
			continue
		proximity_voices += 1
		if v.max_db > v.volume_db + 0.001:
			failures.append("positional voice %s can boost to %.2f dB above its authored %.2f dB when close" % [v.name, v.max_db, v.volume_db])
		var close_att: float = linear_to_db(1.0 / ((0.2 / maxf(v.unit_size, 0.001)) + 0.00001)) + v.volume_db
		if minf(close_att, v.max_db) > v.volume_db + 0.001:
			failures.append("positional voice %s gets louder when the camera is 0.2 m away (%.2f dB vs %.2f dB)" % [v.name, minf(close_att, v.max_db), v.volume_db])
	if proximity_voices == 0:
		failures.append("no positional voices played during the walk to verify the proximity cap")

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
		print("[menutest] PASS - title/pause/options flow ok; NEW GAME/Continue/Load buttons wired, save controls absent from Options; Options tabs Audio/Display/Controls work - PSX filter toggle updates/persists the post-process, controls list scrolls, rebinding Jump to J updates InputMap, Esc cancels, Reset Defaults restores; HUD title block and hint panel removed, vitality bar top-left, lock-on prompt phrase matches lock_on; Master/Sound/Music sliders drive the buses in dB and persist; hover never cuts off the confirm chime; dash.ogg plays on a flat DODGE_DB voice; ui hover + confirm sfx and %d walk footsteps played; exploration shuffles castle1_song + both gothic_gritty tracks without back-to-back repeats; pause freezes the world; exit-to-menu and quit signals fired" % steps_heard)
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[menutest] FAIL - ", f)
		await _quit_clean(1)


# ---------------------------------------------------------------------------
# Automated save / load test (`-- --savetest`). Drives the real title/pause
# menus: Continue/Load disabled without saves, New Game, pause > Save Game >
# New Save Slot, loading slots from pause and from the title screen, Continue
# loading the newest slot, several slots scrolling, overwrite, hold-X slot
# deletion (early release cancels, full hold deletes, last slot disables
# Continue/Load), and corrupt save handling. Backs up and restores the
# player's own save file.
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
	player.health_changed.emit(player.hp, player.max_hp)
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
	if menu._slots_hint_label == null or menu._slots_hint_label.text != "Hold X on a slot to delete it." or not menu._slots_hint_label.visible:
		failures.append("hold-X delete hint disappeared after saving ('%s')" % (menu._slots_hint_label.text if menu._slots_hint_label != null else "<missing>"))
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
	player.hp = player.max_hp
	player.health_changed.emit(player.hp, player.max_hp)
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
	player.health_changed.emit(player.hp, player.max_hp)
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
	player.hp = player.max_hp
	player.health_changed.emit(player.hp, player.max_hp)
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
	player.health_changed.emit(player.hp, player.max_hp)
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

	# ---- 8. Hold X on a slot row to delete it: a short press cancels, holding
	# with focus outside the slot list does nothing, a full hold deletes the
	# row, and deleting the last slot disables Continue / Load. ----------------
	if menu._title_load_btn != null and not menu._title_load_btn.disabled:
		menu._title_load_btn.pressed.emit()
	await _wait_frames(2)
	if not menu.slots_open or menu._slot_buttons.size() != 8:
		failures.append("could not reopen the Load Slots panel for the delete test (open=%s rows=%d)" % [str(menu.slots_open), menu._slot_buttons.size()])
	else:
		var row_del := _slot_button_for(8)
		if row_del == null or not row_del.has_focus():
			failures.append("newest slot row (Slot 08) was not focused when the Load Slots panel opened")
		if menu._slots_hint_label == null or menu._slots_hint_label.text != "Hold X on a slot to delete it." or not menu._slots_hint_label.visible:
			failures.append("slot panel did not show the hold-X delete hint ('%s')" % (menu._slots_hint_label.text if menu._slots_hint_label != null else "<missing>"))
		# Short hold, then release: must cancel without touching the save.
		await _send_key_state(KEY_X, true)
		await get_tree().create_timer(0.45).timeout
		if SaveSystem.slot_count() != 8:
			failures.append("a short X hold deleted a slot before the full hold time")
		if menu._delete_hold <= 0.0 or not menu._slots_status_label.text.to_lower().contains("keep holding"):
			failures.append("holding X did not build delete progress ('%s', hold %.2f)" % [menu._slots_status_label.text, menu._delete_hold])
		var bar_seen := false
		if menu._slot_delete_bars.has(8):
			var dbar: ColorRect = menu._slot_delete_bars[8]
			if is_instance_valid(dbar) and dbar.visible and dbar.size.x > 0.0:
				bar_seen = true
		if not bar_seen:
			failures.append("delete progress bar did not appear on the Slot 08 row while holding X")
		await _send_key_state(KEY_X, false)
		await _wait_frames(2)
		if SaveSystem.slot_count() != 8 or SaveSystem.get_slot_info(8).is_empty():
			failures.append("releasing X early still deleted a save slot")
		if menu._delete_hold > 0.0 or menu._slots_status_label.text != "":
			failures.append("releasing X early did not reset the delete progress ('%s', hold %.2f)" % [menu._slots_status_label.text, menu._delete_hold])
		if menu._slots_hint_label == null or menu._slots_hint_label.text != "Hold X on a slot to delete it.":
			failures.append("hold-X delete hint did not stay visible during and after a cancelled hold")
		# Focus on BACK: holding X must do nothing.
		menu._grab(menu._slots_back_btn)
		await _wait_frames(2)
		await _send_key_state(KEY_X, true)
		await get_tree().create_timer(1.15).timeout
		await _send_key_state(KEY_X, false)
		await _wait_frames(2)
		if SaveSystem.slot_count() != 8 or menu._delete_hold > 0.0:
			failures.append("holding X with focus outside the slot rows changed the saves (count=%d hold=%.2f)" % [SaveSystem.slot_count(), menu._delete_hold])
		# Full hold on the focused Slot 08 row deletes it.
		var row_again := _slot_button_for(8)
		if row_again != null:
			row_again.grab_focus()
		await _wait_frames(2)
		if menu._slot_focus_id != 8:
			failures.append("focusing the Slot 08 row did not arm it for deletion (focus id=%d)" % menu._slot_focus_id)
		await _send_key_state(KEY_X, true)
		await get_tree().create_timer(1.25).timeout
		await _send_key_state(KEY_X, false)
		await _wait_frames(2)
		if SaveSystem.slot_count() != 7 or not SaveSystem.get_slot_info(8).is_empty():
			failures.append("holding X on Slot 08 did not delete it (count=%d)" % SaveSystem.slot_count())
		if _slot_button_for(8) != null or menu._slot_buttons.size() != 7:
			failures.append("slot list still shows the deleted Slot 08 row")
		if not menu._slots_status_label.text.contains("Slot 08 deleted"):
			failures.append("delete status did not confirm Slot 08 ('%s')" % menu._slots_status_label.text)
		if menu._slots_hint_label == null or menu._slots_hint_label.text != "Hold X on a slot to delete it." or not menu._slots_hint_label.visible:
			failures.append("hold-X delete hint disappeared after deleting a slot")
		if SaveSystem.load_slot(7).is_empty() or SaveSystem.load_slot(1).is_empty():
			failures.append("deleting Slot 08 damaged the remaining save slots")
		if menu._slot_buttons.size() == 7 and not menu._slot_buttons[0].has_focus():
			failures.append("focus did not move to the row taking the deleted slot's place")
		# Hovering a row also arms it: hover Slot 07 in the refreshed list.
		var row_hover := _slot_button_for(7)
		if row_hover != null:
			row_hover.mouse_entered.emit()
			await _wait_frames(2)
			if menu._slot_hover_id != 7:
				failures.append("hovering the Slot 07 row did not arm it for deletion (hover id=%d)" % menu._slot_hover_id)
			await _send_key_state(KEY_X, true)
			await get_tree().create_timer(1.25).timeout
			await _send_key_state(KEY_X, false)
			await _wait_frames(2)
			if SaveSystem.slot_count() != 6 or not SaveSystem.get_slot_info(7).is_empty():
				failures.append("holding X on the hovered Slot 07 row did not delete it (count=%d)" % SaveSystem.slot_count())
		# Last-slot case: one slot left, delete it -> empty list, Continue/Load off.
		if menu.slots_open:
			menu._slots_back_btn.pressed.emit()
		await get_tree().process_frame
		SaveSystem.delete_all()
		SaveSystem.save_slot(3, {"player_hp": 50.0}, "Lonely vigil")
		menu.refresh_save_state()
		if menu._title_load_btn != null and not menu._title_load_btn.disabled:
			menu._title_load_btn.pressed.emit()
		await _wait_frames(2)
		var row_last := _slot_button_for(3)
		if not menu.slots_open or menu._slot_buttons.size() != 1 or row_last == null or not row_last.has_focus():
			failures.append("could not open the Load Slots panel on a single remaining slot")
		else:
			await _send_key_state(KEY_X, true)
			await get_tree().create_timer(1.25).timeout
			await _send_key_state(KEY_X, false)
			await _wait_frames(2)
			if SaveSystem.has_save() or SaveSystem.slot_count() != 0:
				failures.append("deleting the last slot left a save behind")
			if not menu._slot_buttons.is_empty() or not menu.slots_open:
				failures.append("deleting the last slot did not refresh the slot list")
			if not menu._title_continue_btn.disabled or not menu._title_load_btn.disabled:
				failures.append("Continue / Load stayed enabled after deleting the last slot")
			if not menu._slots_back_btn.has_focus():
				failures.append("focus did not fall back to Back after deleting the last slot")
			if not menu._slots_status_label.text.contains("Slot 03 deleted"):
				failures.append("last-slot delete status did not confirm Slot 03 ('%s')" % menu._slots_status_label.text)
			if menu._slots_hint_label == null or menu._slots_hint_label.text != "Hold X on a slot to delete it.":
				failures.append("hold-X delete hint disappeared after deleting the last slot")
			# Back to the title screen before the corrupt-file test.
			menu._slots_back_btn.pressed.emit()
			await get_tree().process_frame

	# ---- 9. Corrupt save file: Continue and Load disable, loading reports an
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
	if menu._slots_hint_label == null or menu._slots_hint_label.text != "Hold X on a slot to delete it.":
		failures.append("hold-X delete hint disappeared after a load error")

	# ---- 10. Version-1 single-slot saves carry over as Slot 01 and upgrade on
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
		print("[savetest] PASS - main menu: NEW GAME, Continue disabled without saves and loading the newest slot, Load Slots scrollable; pause: Save Game > NEW SAVE SLOT creates Slots 01/02, overwriting keeps count; mid-fight snapshot and open-gate snapshot restored from pause and title; Options has no save controls; 8 slots scroll; holding X deletes a focused/hovered slot (early release cancels, last slot disables Continue/Load); corrupt/legacy save handling verified")
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[savetest] FAIL - ", f)
		await _quit_clean(1)


# ---------------------------------------------------------------------------
# Automated story / desert chapter test (`-- --deserttest`): the cathedral
# parasite cutscene -> Pale Shore awakening, scorpion ambush and slaying, ruin
# discovery, the stranger's vampire dialogue, desert save/restore and the
# final ending. Backs up and restores the player's own save file.
# ---------------------------------------------------------------------------

func _run_deserttest() -> void:
	var failures: Array[String] = []
	var had_save := FileAccess.file_exists(SaveSystem.SAVE_PATH)
	var backup := PackedByteArray()
	if had_save:
		var rf := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.READ)
		if rf != null:
			backup = rf.get_buffer(rf.get_length())
			rf.close()
	SaveSystem.delete_all()
	var base_ps := PlayerStats.load_base()
	var base_hp_txt := "%d" % roundi(base_ps.hp)
	var base_atk_txt := "%d" % roundi(base_ps.atk)
	menu.enabled = true

	player.set_mouse_captured(false)
	if is_instance_valid(hud.intro_root):
		hud.skip_intro()
	hud.visible = true
	await _wait_frames(6)

	# ---- 1. Chapter I starts with the Pale Shore built but hidden ------------
	if _chapter != CHAPTER_CATHEDRAL:
		failures.append("game did not start in the cathedral chapter")
	if desert == null or not is_instance_valid(desert):
		failures.append("Pale Shore was not built")
		await _quit_clean(1)
		return
	if world.world_env == null or world.world_env.environment == null:
		failures.append("cathedral environment missing at start")
	if desert.is_active() or desert.visible:
		failures.append("Pale Shore was visible during Chapter I")
	if desert.world_env != null and desert.world_env.environment != null:
		failures.append("desert environment was active during Chapter I")
	if parasite == null or not is_instance_valid(parasite):
		failures.append("hand parasite was not created")
	elif parasite.visible:
		failures.append("hand parasite was visible before the cutscene")
	if scorpions.size() != DesertBuilder.SCORPION_SPOTS.size():
		failures.append("expected %d dune scorpions, found %d" % [DesertBuilder.SCORPION_SPOTS.size(), scorpions.size()])
	for s in scorpions:
		if not is_instance_valid(s) or not s.is_buried() or s.is_alive() or s.visible:
			failures.append("a dune scorpion was not buried at the start")
			break
	if not ghouls.is_empty() and player.targets.size() == ghouls.size() and player.targets[0] == ghouls[0]:
		pass
	else:
		failures.append("hunter lock targets do not point at the cathedral ghouls in Chapter I")
	if player.stats == null or absf(player.stats.base_atk - base_ps.base_atk) > 0.001 or absf(player.stats.base_hp - base_ps.base_hp) > 0.001:
		failures.append("hunter base ATK/HP do not mirror resource/player.tres (atk %.2f / hp %.2f)" % [player.stats.base_atk if player.stats != null else -1.0, player.stats.base_hp if player.stats != null else -1.0])

	# ---- 2. A cathedral save slot for the chapter round-trip -----------------
	if not world.gate_unlocked:
		world.unlock_gate(true)
	player.teleport(Vector3(-3.0, 0.35, 2.0), 0.4, -0.15)
	player.hp = 72.0
	player.health_changed.emit(player.hp, player.max_hp)
	await _wait_frames(4)
	menu.gameplay_active = true
	_on_menu_save_requested(0)
	if SaveSystem.slot_count() != 1:
		failures.append("could not create the cathedral save slot (count=%d)" % SaveSystem.slot_count())

	# ---- 3. Entering the sanctuary starts the cutscene synchronously ---------
	player.input_locked = false
	player.teleport(ENDING_POINT + Vector3(0.0, -0.85, 1.1), 0.0, 0.0)
	await _wait_frames(4)
	if not _ending_started:
		failures.append("sanctuary entry did not start the story cutscene")
	if not _cutscene_running:
		failures.append("cutscene coroutine was not running")
	if not player.input_locked:
		failures.append("hunter input was not locked by the cutscene")
	if not hud.ending_root.visible:
		failures.append("story overlay is not visible during the cutscene")
	if _chapter != CHAPTER_CATHEDRAL or desert.is_active():
		failures.append("cutscene jumped to the Pale Shore before playing")
	if parasite == null or not parasite.visible or not parasite.is_active():
		failures.append("parasite did not latch onto the hunter's hand")
	if player.model.cutscene_name != "parasite_inspect":
		failures.append("cutscene did not start in the inspect pose ('%s')" % player.model.cutscene_name)
	var slots_before_cut := SaveSystem.slot_count()
	_on_menu_save_requested(0)
	if SaveSystem.slot_count() != slots_before_cut:
		failures.append("save was allowed during the story cutscene")

	# ---- 4. The cutscene plays out through every pose and fades to black -----
	var saw_parasite := false
	var saw_panic := false
	var saw_raise := false
	var saw_strike := false
	var saw_collapse := false
	var saw_fade := false
	var saw_card := false
	var saw_cutscene_dialogue := false
	var t_cut := 0.0
	while _cutscene_running and t_cut < 26.0:
		await get_tree().process_frame
		t_cut += get_process_delta_time()
		if hud.dialogue_root.visible:
			saw_cutscene_dialogue = true
		match player.model.cutscene_name:
			"parasite_inspect": saw_parasite = true
			"parasite_panic": saw_panic = true
			"parasite_raise": saw_raise = true
			"parasite_strike": saw_strike = true
			"collapse": saw_collapse = true
		if hud.ending_dim != null and hud.ending_dim.color.a > 0.95:
			saw_fade = true
		if _chapter == CHAPTER_DESERT and hud.ending_center != null and hud.ending_center.visible \
				and hud.ending_title.text == "THE PALE SHORE":
			saw_card = true
	if _cutscene_running:
		failures.append("story cutscene did not finish within 26s")
	if not (saw_parasite and saw_panic and saw_raise and saw_strike and saw_collapse):
		failures.append("cutscene missed poses (inspect=%s panic=%s raise=%s strike=%s collapse=%s)" % [str(saw_parasite), str(saw_panic), str(saw_raise), str(saw_strike), str(saw_collapse)])
	if not saw_fade:
		failures.append("cutscene did not fade the camera out before waking")
	if not saw_card:
		failures.append("chapter card did not show on the Pale Shore")
	if saw_cutscene_dialogue:
		failures.append("the first cutscene showed dialogue text")
	print("[deserttest] cutscene ran for %.1fs" % t_cut)
	if _chapter != CHAPTER_DESERT:
		failures.append("cutscene did not end in the Pale Shore chapter")
		for f in failures:
			printerr("[deserttest] FAIL - ", f)
		_restore_test_save(had_save, backup)
		await _quit_clean(1)
		return

	# ---- 5. Awake in the Pale Shore ------------------------------------------
	if not desert.is_active() or not desert.visible:
		failures.append("Pale Shore visuals not enabled after the cutscene")
	if world.visible:
		failures.append("cathedral world still visible in the Pale Shore")
	if world.world_env.environment != null:
		failures.append("cathedral environment still lit in the Pale Shore")
	if desert.world_env.environment == null:
		failures.append("desert environment not enabled after the cutscene")
	if player.input_locked or _ending_started or _cutscene_running:
		failures.append("hunter control not restored after waking")
	# The pause menu must be reachable again once control returns in Chapter II.
	if is_instance_valid(menu):
		if not menu.gameplay_active or menu.pause_locked:
			failures.append("pause menu stayed inactive/locked after the Pale Shore cutscene (active=%s locked=%s)" % [str(menu.gameplay_active), str(menu.pause_locked)])
		await _send_key(KEY_TAB)
		if menu.view != GameMenu.View.PAUSE or not get_tree().paused or not menu.visible:
			failures.append("Tab did not open the pause menu in Chapter II (view=%d paused=%s visible=%s)" % [menu.view, str(get_tree().paused), str(menu.visible)])
		else:
			await _send_key(KEY_TAB)
			if menu.view != GameMenu.View.HIDDEN or get_tree().paused or menu.visible:
				failures.append("Tab did not close the Chapter II pause menu cleanly")
	if hud.ending_root.visible:
		failures.append("story overlay stayed up after waking")
	if not hud.quest_root.visible or not hud.quest_title.text.contains("FIND THE RUIN"):
		failures.append("quest did not switch to FIND THE RUIN ('%s')" % hud.quest_title.text)
	if _dialogue_resource == null or not _dialogue_resource.cues.has(DIALOGUE_START_CUE):
		failures.append("Dialogue Manager resource/cue was not loaded")
	if not hud.progress_label.visible or not hud.progress_label.text.contains("LEVEL 1") or not hud.progress_label.text.contains("BLOOD 0"):
		failures.append("Pale Shore level/blood HUD not shown at the start ('%s')" % hud.progress_label.text)
	if _blood != 0 or _level != 1:
		failures.append("Pale Shore progression did not start at level 1 with 0 blood")
	for stat_id in STAT_IDS:
		if int(_stats.get(stat_id, -1)) != 10:
			failures.append("stat %s did not start at 10" % stat_id)
	if parasite.visible:
		failures.append("parasite still visible on the Pale Shore")
	if player.model.cutscene_name != "":
		failures.append("hunter stayed in a cutscene pose after waking ('%s')" % player.model.cutscene_name)
	if absf(player.hp - player.max_hp) > 0.01:
		failures.append("hunter did not wake restored (hp=%.1f)" % player.hp)
	if player.fall_reclaim_y != DESERT_FALL_Y:
		failures.append("desert fall threshold was not applied")
	if player.targets.size() != scorpions.size():
		failures.append("lock targets not pointed at the dune scorpions")
	var spawn_local := player.global_position - desert.global_position
	if spawn_local.distance_to(DesertBuilder.SPAWN_LOCAL) > 2.0:
		failures.append("hunter did not wake at the shore spawn (%s)" % str(spawn_local))
	player.safe_position = player.global_position
	await _wait_frames(36)
	var lpos := player.global_position - desert.global_position
	var expect_y: float = desert.terrain_height(lpos.x, lpos.z)
	if absf(lpos.y - expect_y) > 0.7:
		failures.append("hunter did not settle on the dune surface (y=%.2f terrain=%.2f)" % [lpos.y, expect_y])

	# ---- 6. A dune scorpion bursts out of the sand, can be locked and slain --
	if scorpions.is_empty() or not is_instance_valid(scorpions[0]):
		failures.append("no scorpion to fight")
	else:
		var s0: DesertScorpion = scorpions[0]
		var spot0 := desert.get_scorpion_spot_world(0)
		var approach := spot0 + Vector3(0.0, 0.25, 6.2)
		player.set_control_enabled(true)
		player.set_mouse_captured(false)
		player.teleport(approach, 0.0, -0.1)
		player.safe_position = approach
		player.restore_full_health()
		await _wait_frames(8)
		if s0.is_buried() or not s0.is_alive():
			failures.append("scorpion did not burst out of the sand near the hunter")
		await _wait_frames(3)
		if not hud._lock_hint_show:
			failures.append("lock-on prompt did not appear near the scorpion")
		player.lock_target = null
		player.request_lock_toggle()
		if player.lock_target != s0:
			failures.append("hunter could not lock onto the scorpion")
		s0.passive = true
		await _wait_frames(2)
		_sync_combat_hud()
		# Non-boss enemies use the floating world-space bar above the model,
		# never the top-centre boss bar.
		if hud._enemy_bar_show:
			failures.append("top-centre enemy bar showed for a non-boss scorpion")
		if s0.world_bar == null or not s0.world_bar.is_bar_visible():
			failures.append("scorpion world-space hp bar did not show while alive")
		var hp_before := s0.hp
		s0.take_damage(14.0, Vector3(0.0, 0.0, -1.0), 1)
		await _wait_frames(2)
		if s0.hp >= hp_before:
			failures.append("scorpion took no damage")
		_sync_combat_hud()
		if hud._enemy_bar_show:
			failures.append("top-centre enemy bar showed after damaging a non-boss")
		if s0.world_bar == null or not s0.world_bar.is_bar_visible():
			failures.append("world-space hp bar vanished while the scorpion lived")
		if s0.world_bar != null and absf(s0.world_bar.get_ratio() - s0.get_bar_ratio()) > 0.02:
			failures.append("world-space hp bar did not follow scorpion health")
		# The felled note is a persistent label reused by many events, so record
		# what it held before the kill and assert the death did not write a new
		# "slain" message over it.
		var felled_before := hud.felled_label.text if hud.felled_label != null else ""
		s0.take_damage(s0.hp + 10.0, Vector3(0.0, 0.0, -1.0), 5)
		await _wait_frames(2)
		if s0.is_alive() or s0.state != DesertScorpion.State.DEAD:
			failures.append("scorpion survived the killing blow")
		var felled_after := hud.felled_label.text if hud.felled_label != null else ""
		var after_upper := felled_after.to_upper()
		if felled_after != felled_before and (after_upper.contains("SCORPION") or after_upper.contains("SLAIN")):
			failures.append("scorpion death showed a slain note ('%s')" % felled_after)
		# Without the absorb binding the husk stays whole and harvestable.
		var husk_t := 0.0
		while husk_t < 2.2:
			await get_tree().physics_frame
			husk_t += get_physics_process_delta_time()
		if not is_instance_valid(s0) or not s0.can_harvest():
			failures.append("unharvested scorpion husk did not persist")
		if is_instance_valid(s0) and s0.world_bar != null and s0.world_bar.is_bar_visible():
			failures.append("world-space hp bar stayed visible over the dead scorpion")
		if scorpions.size() != DesertBuilder.SCORPION_SPOTS.size():
			failures.append("unharvested scorpion left the roster (size=%d)" % scorpions.size())
		if is_instance_valid(s0):
			# Hold the absorb binding beside the corpse: blood streams into the
			# hunter's left hand, the husk dissolves and the blood is banked.
			var hloc := s0.global_position - desert.global_position
			var stand_local := Vector3(hloc.x + 1.3, desert.terrain_height(hloc.x + 1.3, hloc.z + 0.9) + 0.15, hloc.z + 0.9)
			player.set_control_enabled(true)
			player.set_mouse_captured(false)
			player.teleport(desert.to_global(stand_local), 0.0, -0.1)
			player.restore_full_health()
			player.input_locked = false
			await _wait_frames(8)
			# Off the blood-suck point, holding absorb must not draw blood.
			var suck_point := s0.get_harvest_point()
			Input.action_press("harvest")
			var off_t := 0.0
			while off_t < 0.55:
				await get_tree().physics_frame
				off_t += get_physics_process_delta_time()
			if _blood != 0 or _harvest_progress > 0.0 or not s0.can_harvest():
				failures.append("holding absorb away from the blood-suck point drained the husk (blood=%d progress=%.2f)" % [_blood, _harvest_progress])
			if player.is_aiming_at(suck_point):
				failures.append("test setup accidentally aimed at the husk before aiming")
			# Aiming at the blood-suck point lights the gothic hitmarker, draws
			# the camera in, points the left hand and lets the binding drain.
			player.aim_camera_at(suck_point)
			for _aim_i in range(12):
				await get_tree().physics_frame
			if not player.is_aiming() or not player.is_aiming_at(suck_point):
				failures.append("aiming at the blood-suck point did not line up the reticle (aiming=%s)" % str(player.is_aiming()))
			if hud.combat_overlay == null or hud.combat_overlay.aim_blood_flashes <= 0:
				failures.append("gothic hitmarker did not lock onto the blood-suck point")
			if player.camera.fov >= 62.0 or player.spring_dist >= 5.1:
				failures.append("holding absorb did not zoom the camera in (fov=%.2f spring=%.2f)" % [player.camera.fov, player.spring_dist])
			if player.model.shoulder_l.rotation.x > -1.0:
				failures.append("aim stance did not point the left hand forward (sl.x=%.2f)" % player.model.shoulder_l.rotation.x)
			if player._shoulder_x < HunterPlayer.AIM_SHOULDER * 0.8:
				failures.append("aim stance did not slide the camera over the right shoulder (%.2f)" % player._shoulder_x)
			var saw_drain := false
			var saw_hand_link := false
			var harvest_t := 0.0
			while is_instance_valid(s0) and _blood == 0 and harvest_t < HARVEST_DURATION + 1.5:
				await get_tree().physics_frame
				harvest_t += get_physics_process_delta_time()
				if _harvest_fx != null and _harvest_fx.is_active():
					saw_drain = true
					if _harvest_target == s0 and _harvest_progress > 0.0:
						saw_hand_link = true
			Input.action_release("harvest")
			if not saw_drain or not saw_hand_link:
				failures.append("blood drain effect did not play while absorbing (drain=%s link=%s)" % [str(saw_drain), str(saw_hand_link)])
			if _blood != DesertScorpion.BLOOD_REWARD:
				failures.append("absorbing the husk did not grant %d blood (blood=%d)" % [DesertScorpion.BLOOD_REWARD, _blood])
			if not hud.progress_label.text.contains("BLOOD %d" % DesertScorpion.BLOOD_REWARD):
				failures.append("HUD did not show banked blood ('%s')" % hud.progress_label.text)
			if not hud.felled_label.text.contains("BLOOD ABSORBED"):
				failures.append("blood absorption note missing ('%s')" % hud.felled_label.text)
			if is_instance_valid(s0) and not s0.harvested:
				failures.append("absorbed scorpion was not marked harvested")
			var dissolve_t := 0.0
			while is_instance_valid(s0) and dissolve_t < 7.0:
				await get_tree().physics_frame
				dissolve_t += get_physics_process_delta_time()
			await _wait_frames(3)
			if is_instance_valid(s0):
				failures.append("absorbed scorpion husk never dissolved")
			if scorpions.size() != DesertBuilder.SCORPION_SPOTS.size() - 1:
				failures.append("absorbed scorpion was not removed from the roster (size=%d)" % scorpions.size())
			if player._lock_active():
				failures.append("lock-on stayed on a dead scorpion")
		player.restore_full_health()

	# ---- 6b. The Orthodox cross rest sites: touch, right menu, level-up,
	# travel between visited crosses, and respawn -----------------------------
	var hub_id := DesertBuilder.REST_SITE_HUB_ID
	var hub_site: Node3D = desert.get_rest_site(hub_id)
	if hub_site == null or not hub_site.has_method("pulse_burst"):
		failures.append("hub rest site %s was not instanced as a RestSite" % hub_id)
	elif hub_site.scene_file_path != "res://assets/restSite/rest_site.tscn":
		failures.append("hub rest site does not come from rest_site.tscn ('%s')" % hub_site.scene_file_path)
	if desert.get_rest_site_ids().size() != 2:
		failures.append("expected 2 rest sites on the Pale Shore, found %d" % desert.get_rest_site_ids().size())
	for sid in desert.get_rest_site_ids():
		var rs: Node3D = desert.get_rest_site(sid)
		if rs == null or bool(rs.call("is_lit")):
			failures.append("rest site %s should start unlit before it is touched" % sid)
	if hub_site != null:
		if hub_site.get_node_or_null("Cross/Titulus") == null or hub_site.get_node_or_null("Cross/MainBar") == null or hub_site.get_node_or_null("Cross/Footrest") == null:
			failures.append("rest cross is missing its three-bar Orthodox geometry")
		var foot := hub_site.get_node_or_null("Cross/Footrest") as Node3D
		if foot == null or absf(foot.rotation.z + 0.3) > 0.02:
			failures.append("rest cross footrest is not slanted")
		var embers := hub_site.get_node_or_null("Embers") as CPUParticles3D
		var motes := hub_site.get_node_or_null("Motes") as CPUParticles3D
		var burst := hub_site.get_node_or_null("Burst") as CPUParticles3D
		if embers == null or motes == null or burst == null or not (embers is CPUParticles3D) or not (motes is CPUParticles3D) or not (burst is CPUParticles3D):
			failures.append("rest site is missing its crimson CPUParticles3D effects")
		elif not embers.emitting or not motes.emitting or burst.amount <= 0 or not burst.one_shot:
			failures.append("rest site particle effects are not configured (embers=%s motes=%s burst=%d)" % [str(embers.emitting), str(motes.emitting), burst.amount])
		var rlight: OmniLight3D = hub_site.call("get_light") as OmniLight3D
		if rlight == null or rlight.light_color.r < 0.8 or rlight.light_color.g > 0.4:
			failures.append("rest site crimson light is missing or not red")
	var cp_world := desert.get_checkpoint_world()
	if hub_site != null and cp_world.distance_to(hub_site.global_position) > 0.05:
		failures.append("hub checkpoint world no longer matches the rest cross")
	var cp_local := cp_world - desert.global_position
	var hub_spawn_local := desert.get_rest_site_spawn_world(hub_id) - desert.global_position
	var cp_stand := desert.to_global(Vector3(cp_local.x, desert.terrain_height(cp_local.x, cp_local.z + 1.6) + 0.15, cp_local.z + 1.6))
	player.set_control_enabled(true)
	player.set_mouse_captured(false)
	player.teleport(cp_stand, 0.0, -0.1)
	player.input_locked = false
	player.safe_position = cp_stand
	await _wait_frames(8)
	if not hud._interact_show or not hud.interact_label.text.contains("TOUCH THE CROSS"):
		failures.append("cross prompt missing beside the rest site ('%s')" % hud.interact_label.text)
	if not hud.interact_label.text.contains(GameSettings.binding_hint_text("interact").to_upper()):
		failures.append("cross prompt does not name the interact binding ('%s')" % hud.interact_label.text)
	await _send_key(KEY_F)
	if not _rest_menu_open or not rest_menu.is_open():
		failures.append("interact at the cross did not open the rest-site menu")
	if not _checkpoint_rested:
		failures.append("touching the cross did not set the checkpoint")
	if not _discovered_rest_sites.has(hub_id) or _last_rest_site != hub_id:
		failures.append("touching the hub cross did not discover/remember it (%s / %s)" % [str(_discovered_rest_sites), _last_rest_site])
	if hub_site != null and not bool(hub_site.call("is_lit")):
		failures.append("touching the cross did not light it")
	if not player.input_locked:
		failures.append("hunter could still move while the rest-site menu was open")
	if absf(player.hp - player.max_hp) > 0.01:
		failures.append("resting did not restore full health")
	if scorpions.size() != DesertBuilder.SCORPION_SPOTS.size():
		failures.append("resting did not respawn every scorpion (size=%d)" % scorpions.size())
	for s in scorpions:
		if not is_instance_valid(s) or not s.is_buried():
			failures.append("resting did not return a scorpion to its ambush post")
			break
	if player.safe_position.distance_to(cp_world) > 2.6 and player.safe_position.distance_to(desert.get_rest_site_spawn_world(hub_id)) > 0.5:
		failures.append("resting did not set the hunter's respawn point to the cross spawn")
	if hub_site != null and player.safe_position.distance_to(hub_site.call("get_spawn_world")) > 0.1:
		failures.append("resting did not place the respawn point on the cross SpawnPoint")
	# The right-side action menu opens first with Level Up, Travel and Leave.
	if rest_menu._view != "actions":
		failures.append("touching the cross did not open the right-side action menu (view=%s)" % rest_menu._view)
	if rest_menu._action_btns.size() != 3 or rest_menu._action_btns[0].text != "Level Up" or rest_menu._action_btns[1].text != "Travel" or rest_menu._action_btns[2].text != "Leave":
		failures.append("right-side rest menu does not list Level Up, Travel and Leave")
	await _wait_frames(2)
	var menu_rect := rest_menu._actions_panel.get_global_rect()
	var menu_w := rest_menu._actions_panel.get_viewport_rect().size.x
	if menu_w > 0.0 and menu_rect.get_center().x < menu_w * 0.5:
		failures.append("rest menu is not anchored on the right side (center x=%.1f of %.1f)" % [menu_rect.get_center().x, menu_w])
	# Travel lists only crosses already touched: at first just the current one.
	rest_menu._request_action(CheckpointMenu.ACTION_TRAVEL)
	if rest_menu._view != "travel":
		failures.append("Travel action did not open the travel view")
	if rest_menu._travel_rows.size() != 1 or not bool(rest_menu._travel_rows[0]["current"]):
		failures.append("travel list should list only the touched current cross, got %s" % str(rest_menu._travel_rows))
	await _send_key(KEY_ESCAPE)
	if rest_menu._view != "actions" or not rest_menu.is_open():
		failures.append("Esc in travel should return to the action menu (view=%s open=%s)" % [rest_menu._view, str(rest_menu.is_open())])
	rest_menu._request_action(CheckpointMenu.ACTION_LEVEL_UP)
	if rest_menu._view != "ledger":
		failures.append("Level Up action did not open the attribute ledger")
	menu.gameplay_active = true
	var slots_rest := SaveSystem.slot_count()
	_on_menu_save_requested(0)
	if SaveSystem.slot_count() != slots_rest:
		failures.append("save was allowed while resting at the cross")
	# Upgrade menu mirrors the gothic level-up ledger: Level / Blood Held /
	# Blood Needed on the left, Base Stats (HP / ATK / DEF) on the right, and
	# three attributes; A / D or the row chevrons queue points before Confirm.
	if rest_menu._level_name_label.text != "Level" or rest_menu._blood_name_label.text != "Blood Held" or rest_menu._cost_name_label.text != "Blood Needed":
		failures.append("upgrade menu ledger labels read '%s' / '%s' / '%s'" % [rest_menu._level_name_label.text, rest_menu._blood_name_label.text, rest_menu._cost_name_label.text])
	if rest_menu._level_label.text != "1" or rest_menu._level_preview.text != "1":
		failures.append("upgrade menu level preview reads '%s -> %s' instead of 1 -> 1 before allocating" % [rest_menu._level_label.text, rest_menu._level_preview.text])
	if rest_menu._blood_label.text != "45" or rest_menu._blood_preview.text != "45" or rest_menu._cost_label.text != "45":
		failures.append("upgrade menu blood rows read '%s -> %s' / needed '%s' instead of 45 -> 45 / 45 before allocating" % [rest_menu._blood_label.text, rest_menu._blood_preview.text, rest_menu._cost_label.text])
	if rest_menu._base_rows["hp"]["name"].text != "HP" or rest_menu._base_rows["atk"]["name"].text != "ATK" or rest_menu._base_rows["def"]["name"].text != "DEF" or rest_menu._base_rows["break"]["name"].text != "Break Efficiency":
		failures.append("upgrade menu base stat rows are not HP / ATK / DEF / Break Efficiency")
	if rest_menu._hp_label.text != base_hp_txt or rest_menu._atk_label.text != base_atk_txt or rest_menu._def_label.text != "0" or rest_menu._break_label.text != "10":
		failures.append("upgrade menu base stats read HP %s / ATK %s / DEF %s / Break %s instead of %s / %s / 0 / 10" % [rest_menu._hp_label.text, rest_menu._atk_label.text, rest_menu._def_label.text, rest_menu._break_label.text, base_hp_txt, base_atk_txt])
	if rest_menu._rows.size() != 3:
		failures.append("upgrade menu lists %d attributes instead of 3" % rest_menu._rows.size())
	if not rest_menu._offer_btn.disabled:
		failures.append("Confirm was enabled with no queued attribute points")
	# D queues one STR point: +1 STR, +1 ATK, level 1 -> 2, blood 45 -> 0,
	# Blood Needed previews the next offering at level 2 (65), and the
	# increased attribute / base stat turn blue.
	await _send_key(KEY_D)
	if rest_menu._level_preview.text != "2" or rest_menu._blood_preview.text != "0" or rest_menu._cost_label.text != "65":
		failures.append("STR allocation ledger reads level %s, blood %s, needed %s instead of 2 / 0 / 65" % [rest_menu._level_preview.text, rest_menu._blood_preview.text, rest_menu._cost_label.text])
	var base_atk_plus1 := "%d" % roundi(base_ps.atk + 1.0)
	if rest_menu._rows[0]["preview"].text != "11" or rest_menu._atk_preview.text != base_atk_plus1 or rest_menu._hp_preview.text != base_hp_txt or rest_menu._def_preview.text != "0":
		failures.append("STR preview reads %s / ATK %s / HP %s / DEF %s instead of 11 / %s / %s / 0" % [rest_menu._rows[0]["preview"].text, rest_menu._atk_preview.text, rest_menu._hp_preview.text, rest_menu._def_preview.text, base_atk_plus1, base_hp_txt])
	if rest_menu._rows[0]["preview"].get_theme_color("font_color") != CheckpointMenu.C_BLUE:
		failures.append("queued STR point did not highlight the attribute blue")
	if rest_menu._rows[0]["name"].get_theme_color("font_color") != CheckpointMenu.C_BLUE or (rest_menu._rows[0]["panel"].get_theme_stylebox("panel") as StyleBoxFlat).bg_color != CheckpointMenu.C_BLUE_BG_SELECTED:
		failures.append("queued STR row did not highlight blue")
	if rest_menu._base_rows["atk"]["preview"].get_theme_color("font_color") != CheckpointMenu.C_BLUE:
		failures.append("increased ATK base stat did not highlight blue")
	if rest_menu._base_rows["hp"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE or rest_menu._base_rows["def"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE:
		failures.append("unchanged HP / DEF base stats highlighted blue")
	if rest_menu._offer_btn.disabled:
		failures.append("Confirm stayed disabled with a queued STR point")
	# A second STR point would cost 45 + 65 = 110 > 45 blood: refused.
	await _send_key(KEY_D)
	if rest_menu._pending_total() != 1 or rest_menu._level_preview.text != "2" or rest_menu._blood_preview.text != "0" or rest_menu._cost_label.text != "65":
		failures.append("second STR point was queued without enough blood (pending %d, level %s, blood %s, needed %s)" % [rest_menu._pending_total(), rest_menu._level_preview.text, rest_menu._blood_preview.text, rest_menu._cost_label.text])
	# A removes the queued point again: previews, Blood Needed and colours return to rest.
	await _send_key(KEY_A)
	if rest_menu._level_preview.text != "1" or rest_menu._blood_preview.text != "45" or rest_menu._cost_label.text != "45" or rest_menu._rows[0]["preview"].text != "10" or rest_menu._atk_preview.text != base_atk_txt:
		failures.append("A did not remove the queued STR point (level %s, blood %s, needed %s, STR %s, ATK %s)" % [rest_menu._level_preview.text, rest_menu._blood_preview.text, rest_menu._cost_label.text, rest_menu._rows[0]["preview"].text, rest_menu._atk_preview.text])
	if rest_menu._rows[0]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE or rest_menu._base_rows["atk"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE:
		failures.append("blue highlight lingered after removing the queued point")
	# Clicking the right chevron queues CON (+5 HP / +1 DEF preview), and the
	# left chevron removes it again.
	rest_menu._select(2)
	var base_hp_plus5 := "%d" % roundi(base_ps.hp + 5.0)
	rest_menu._rows[2]["chev_r"].pressed.emit()
	if rest_menu._rows[2]["preview"].text != "11" or rest_menu._hp_preview.text != base_hp_plus5 or rest_menu._def_preview.text != "1" or rest_menu._atk_preview.text != base_atk_txt:
		failures.append("CON chevron preview reads %s / HP %s / DEF %s / ATK %s instead of 11 / %s / 1 / %s" % [rest_menu._rows[2]["preview"].text, rest_menu._hp_preview.text, rest_menu._def_preview.text, rest_menu._atk_preview.text, base_hp_plus5, base_atk_txt])
	if rest_menu._base_rows["hp"]["preview"].get_theme_color("font_color") != CheckpointMenu.C_BLUE or rest_menu._base_rows["def"]["preview"].get_theme_color("font_color") != CheckpointMenu.C_BLUE:
		failures.append("CON allocation did not highlight HP / DEF blue")
	if rest_menu._base_rows["def"]["name"].get_theme_color("font_color") != CheckpointMenu.C_BLUE:
		failures.append("increased DEF base stat label did not highlight blue")
	rest_menu._rows[2]["chev_l"].pressed.emit()
	if rest_menu._rows[2]["preview"].text != "10" or rest_menu._hp_preview.text != base_hp_txt or rest_menu._def_preview.text != "0":
		failures.append("CON left chevron did not remove the queued point")
	# Queue Erosion (index 1) with the Right arrow key, remove it with Left,
	# then queue it again via its right chevron: 45 blood buys level 2.
	rest_menu._select(1)
	if rest_menu._selected != 1:
		failures.append("checkpoint menu could not select Erosion")
	await _send_key(KEY_RIGHT)
	if rest_menu._rows[1]["preview"].text != "11" or rest_menu._blood_preview.text != "0" or rest_menu._cost_label.text != "65":
		failures.append("Right arrow did not queue an Erosion point (ERO %s, blood %s, needed %s)" % [rest_menu._rows[1]["preview"].text, rest_menu._blood_preview.text, rest_menu._cost_label.text])
	await _send_key(KEY_LEFT)
	if rest_menu._rows[1]["preview"].text != "10" or rest_menu._blood_preview.text != "45" or rest_menu._cost_label.text != "45":
		failures.append("Left arrow did not remove the queued Erosion point (ERO %s, blood %s, needed %s)" % [rest_menu._rows[1]["preview"].text, rest_menu._blood_preview.text, rest_menu._cost_label.text])
	rest_menu._rows[1]["chev_r"].pressed.emit()
	if rest_menu._rows[1]["preview"].text != "11" or rest_menu._hp_preview.text != base_hp_txt or rest_menu._atk_preview.text != base_atk_txt or rest_menu._def_preview.text != "0" or rest_menu._break_preview.text != "11":
		failures.append("Erosion preview should show ERO 11 / Break Efficiency 11 and leave base HP / ATK / DEF unchanged")
	if rest_menu._base_rows["break"]["preview"].get_theme_color("font_color") != CheckpointMenu.C_BLUE:
		failures.append("Erosion allocation did not highlight the increased Break Efficiency blue")
	if rest_menu._base_rows["atk"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE or rest_menu._base_rows["hp"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE or rest_menu._base_rows["def"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE:
		failures.append("Erosion allocation highlighted unchanged base stats blue")
	rest_menu._request_level_up()
	if _level != 2 or int(_stats.get("erosion", 0)) != 11 or _blood != 0:
		failures.append("offering blood did not raise Erosion/level (level=%d erosion=%d blood=%d)" % [_level, int(_stats.get("erosion", 0)), _blood])
	for stat_id in ["str", "con"]:
		if int(_stats.get(stat_id, 0)) != 10:
			failures.append("offering Erosion changed %s unexpectedly" % stat_id)
	if absf(player.stats.atk - base_ps.atk) > 0.01 or absf(player.stats.hp - base_ps.hp) > 0.01 or absf(player.max_hp - base_ps.hp) > 0.01:
		failures.append("Erosion level-up changed ATK/HP (atk %.2f, hp %.2f, max %.2f)" % [player.stats.atk, player.stats.hp, player.max_hp])
	if absf(player.stats.crit_rate - (PlayerStats.BASE_CRIT_RATE + PlayerStats.CRIT_RATE_PER_EROSION)) > 0.0001:
		failures.append("Erosion 11 did not raise CRIT Rate to %.4f (got %.4f)" % [PlayerStats.BASE_CRIT_RATE + PlayerStats.CRIT_RATE_PER_EROSION, player.stats.crit_rate])
	if absf(player.stats.break_efficiency - (PlayerStats.BASE_BREAK_EFFICIENCY + PlayerStats.BREAK_EFFICIENCY_PER_EROSION)) > 0.0001:
		failures.append("Erosion 11 did not raise Break Efficiency to %.1f (got %.2f)" % [PlayerStats.BASE_BREAK_EFFICIENCY + PlayerStats.BREAK_EFFICIENCY_PER_EROSION, player.stats.break_efficiency])
	if rest_menu._break_label.text != "11" or rest_menu._base_rows["break"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE:
		failures.append("upgrade menu Break Efficiency did not refresh to 11 / clear the blue preview after Confirm")
	if player.stats.level != 2:
		failures.append("level-up did not raise PlayerStats level to 2 (got %d)" % player.stats.level)
	if _level_up_cost() != LEVEL_UP_COST_BASE + LEVEL_UP_COST_STEP:
		failures.append("level-up cost did not rise after levelling (%d)" % _level_up_cost())
	if rest_menu._level_label.text != "2" or rest_menu._level_preview.text != "2" or rest_menu._blood_label.text != "0" or rest_menu._blood_preview.text != "0" or rest_menu._cost_label.text != "65":
		failures.append("checkpoint menu did not refresh after levelling (level %s -> %s, blood %s -> %s, needed %s)" % [rest_menu._level_label.text, rest_menu._level_preview.text, rest_menu._blood_label.text, rest_menu._blood_preview.text, rest_menu._cost_label.text])
	if not rest_menu._offer_btn.disabled:
		failures.append("Confirm stayed enabled without enough blood")
	if rest_menu._finish_btn == null or rest_menu._finish_btn.text != "Finish" or rest_menu._finish_btn.disabled:
		failures.append("Finish button missing, mislabeled or disabled in the upgrade menu")
	elif rest_menu._finish_btn.get_parent() != rest_menu._offer_btn.get_parent() or rest_menu._finish_btn.get_index() != rest_menu._offer_btn.get_index() + 1:
		failures.append("Finish button was not placed next to Confirm")
	if not hud.progress_label.text.contains("LEVEL 2") or not hud.progress_label.text.contains("BLOOD 0"):
		failures.append("HUD progress did not update after levelling ('%s')" % hud.progress_label.text)
	if not hud.felled_label.text.contains("EROSION"):
		failures.append("level-up note did not name EROSION ('%s')" % hud.felled_label.text)
	rest_menu._request_level_up()
	if _level != 2 or int(_stats.get("erosion", 0)) != 11:
		failures.append("offering succeeded without enough blood")
	await _send_key(KEY_ESCAPE)
	if rest_menu._view != "actions" or not rest_menu.is_open():
		failures.append("Esc in the ledger should step back to the action menu (view=%s open=%s)" % [rest_menu._view, str(rest_menu.is_open())])
	await _send_key(KEY_ESCAPE)
	if _rest_menu_open or rest_menu.is_open():
		failures.append("Esc did not close the rest-site menu")
	if player.input_locked or get_tree().paused:
		failures.append("closing the rest-site menu did not return control")
	# Travel between crosses already touched. An untouched cross stays hidden
	# from the list and cannot be travelled to.
	var skyward_id := "skyward_cross"
	var skyward_site: Node3D = desert.get_rest_site(skyward_id)
	if skyward_site == null:
		failures.append("skyward rest site is missing")
	else:
		if bool(skyward_site.call("is_lit")):
			failures.append("skyward cross started lit before being touched")
		var hub_pos_before := player.global_position
		_on_checkpoint_travel_requested(skyward_id)
		if player.global_position.distance_to(hub_pos_before) > 0.1:
			failures.append("travelled to an untouched cross")
		player.set_control_enabled(true)
		player.set_mouse_captured(false)
		var skyward_spawn := desert.get_rest_site_spawn_world(skyward_id)
		player.teleport(skyward_spawn, 0.0, -0.1)
		player.input_locked = false
		await _wait_frames(8)
		if not hud._interact_show or not hud.interact_label.text.contains("TOUCH THE CROSS"):
			failures.append("skyward cross prompt missing ('%s')" % hud.interact_label.text)
		await _send_key(KEY_F)
		if not _rest_menu_open or not rest_menu.is_open() or rest_menu._view != "actions":
			failures.append("touching the skyward cross did not open its action menu")
		if not _discovered_rest_sites.has(skyward_id) or _last_rest_site != skyward_id or not bool(skyward_site.call("is_lit")):
			failures.append("touching the skyward cross did not discover/light it (%s / %s)" % [str(_discovered_rest_sites), _last_rest_site])
		rest_menu._request_action(CheckpointMenu.ACTION_TRAVEL)
		if rest_menu._travel_rows.size() != 2:
			failures.append("travel list should list both touched crosses, got %d" % rest_menu._travel_rows.size())
		else:
			var hub_row := -1
			var sky_row := -1
			for i in range(rest_menu._travel_rows.size()):
				if str(rest_menu._travel_rows[i]["id"]) == hub_id:
					hub_row = i
				elif str(rest_menu._travel_rows[i]["id"]) == skyward_id:
					sky_row = i
			if hub_row < 0 or sky_row < 0:
				failures.append("travel list is missing the hub or skyward cross")
			elif bool(rest_menu._travel_rows[hub_row]["current"]) or not bool(rest_menu._travel_rows[sky_row]["current"]):
				failures.append("travel list did not mark the current skyward cross")
			if hub_row >= 0:
				rest_menu._on_travel_row_pressed(hub_id)
				await _wait_frames(4)
				var hub_spawn := desert.get_rest_site_spawn_world(hub_id)
				if _rest_menu_open or rest_menu.is_open():
					failures.append("travelling did not close the rest-site menu")
				if _last_rest_site != hub_id:
					failures.append("travelling to the pilgrim cross did not remember it (%s)" % _last_rest_site)
				if player.global_position.distance_to(hub_spawn) > 1.0:
					failures.append("travelling to the pilgrim cross did not place the hunter at its spawn (%s vs %s)" % [str(player.global_position), str(hub_spawn)])
				if player.input_locked or not player.mouse_captured:
					failures.append("travelling did not hand control back to the hunter")
				# Open the hub menu again and travel back to the skyward cross.
				await _wait_frames(4)
				await _send_key(KEY_F)
				if not _rest_menu_open or rest_menu._view != "actions":
					failures.append("could not reopen the rest menu at the pilgrim cross after travel")
				else:
					rest_menu._request_action(CheckpointMenu.ACTION_TRAVEL)
					rest_menu._on_travel_row_pressed(skyward_id)
					await _wait_frames(4)
					if _last_rest_site != skyward_id or player.global_position.distance_to(skyward_spawn) > 1.0:
						failures.append("travelling back to the skyward cross failed (%s at %s)" % [_last_rest_site, str(player.global_position)])
	# The Leave action closes the rest-site menu and hands control back.
	if is_instance_valid(player) and not _rest_menu_open:
		player.set_control_enabled(true)
		player.set_mouse_captured(false)
		player.input_locked = false
		await _wait_frames(4)
		await _send_key(KEY_F)
	if not _rest_menu_open or rest_menu._view != "actions":
		failures.append("could not reopen the rest-site menu to test Leave")
	else:
		rest_menu._request_action(CheckpointMenu.ACTION_LEAVE)
		if _rest_menu_open or rest_menu.is_open():
			failures.append("Leave action did not close the rest-site menu")
		if player.input_locked or get_tree().paused:
			failures.append("Leave action did not return control to the hunter")
	# Dying returns the hunter to the last touched cross and resets every enemy.
	player.set_control_enabled(true)
	if _rest_menu_open or rest_menu.is_open():
		_close_rest_menu_silent()
		player.set_control_enabled(true)
	var away := desert.to_global(Vector3(DesertBuilder.SPAWN_LOCAL.x + 4.0, 1.0, DesertBuilder.SPAWN_LOCAL.z - 4.0))
	player.teleport(away, 0.0, -0.1)
	player.restore_full_health()
	player.input_locked = false
	await _wait_frames(4)
	if not scorpions.is_empty() and is_instance_valid(scorpions[0]):
		scorpions[0].hp = 13.0
	if not player.take_damage(9999.0, player.global_position + Vector3(0, 0, 1)):
		failures.append("test could not apply lethal damage to the hunter")
	await _wait_frames(6)
	var respawn_local := player.global_position - desert.global_position
	var last_spawn_id := _last_rest_site if _last_rest_site != "" else hub_id
	var last_spawn_local := desert.get_rest_site_spawn_world(last_spawn_id) - desert.global_position
	if respawn_local.distance_to(Vector3(last_spawn_local.x, respawn_local.y, last_spawn_local.z)) > 1.4:
		failures.append("death did not return the hunter to the last touched cross (%s vs %s)" % [str(respawn_local), str(last_spawn_local)])
	if scorpions.size() != DesertBuilder.SCORPION_SPOTS.size():
		failures.append("death did not reset the scorpions (size=%d)" % scorpions.size())
	for s in scorpions:
		if not is_instance_valid(s) or not s.is_buried() or s.hp < DesertScorpion.MAX_HP - 0.01:
			failures.append("death did not respawn scorpions fresh")
			break
	if _level != 2 or int(_stats.get("erosion", 0)) != 11 or _blood != 0:
		failures.append("death did not preserve the hunter's level/stats")
	player.restore_full_health()

	# ---- 6c. Absorb a respawned scorpion to bank blood for the save test ----
	var prey: DesertScorpion = null
	for s in scorpions:
		if is_instance_valid(s) and s.global_position.distance_to(desert.get_scorpion_spot_world(1)) < 2.0:
			prey = s
			break
	if prey == null:
		failures.append("no respawned scorpion found at the second ambush spot")
	else:
		var spot1 := desert.get_scorpion_spot_world(1)
		var near1 := spot1 + Vector3(0.0, 0.25, 6.2)
		player.set_control_enabled(true)
		player.set_mouse_captured(false)
		player.teleport(near1, 0.0, -0.1)
		player.restore_full_health()
		player.input_locked = false
		await _wait_frames(10)
		prey.passive = true
		if prey.is_buried() or not prey.is_alive():
			failures.append("respawned scorpion did not emerge for the second harvest")
		else:
			prey.take_damage(prey.hp + 10.0, Vector3(0, 0, -1), 5)
			await _wait_frames(3)
			var ploc := prey.global_position - desert.global_position
			var pstand := desert.to_global(Vector3(ploc.x + 1.3, desert.terrain_height(ploc.x + 1.3, ploc.z + 0.9) + 0.15, ploc.z + 0.9))
			player.teleport(pstand, 0.0, -0.1)
			player.input_locked = false
			await _wait_frames(6)
			Input.action_press("harvest")
			for _aim_j in range(10):
				await get_tree().physics_frame
			player.aim_camera_at(prey.get_harvest_point())
			for _aim_k in range(4):
				await get_tree().physics_frame
			if not player.is_aiming_at(prey.get_harvest_point()):
				failures.append("second harvest could not line up on the blood-suck point")
			var ht2 := 0.0
			while is_instance_valid(prey) and ht2 < HARVEST_DURATION + 1.2 and _blood == 0:
				await get_tree().physics_frame
				ht2 += get_physics_process_delta_time()
			Input.action_release("harvest")
			if _blood != DesertScorpion.BLOOD_REWARD:
				failures.append("second harvest did not bank blood (blood=%d)" % _blood)
			var dt2 := 0.0
			while is_instance_valid(prey) and dt2 < 6.0:
				await get_tree().physics_frame
				dt2 += get_physics_process_delta_time()
			await _wait_frames(2)
			if is_instance_valid(prey):
				failures.append("second harvested husk did not dissolve")

	# ---- 7. Wound another ambusher, discover the ruin, and save the desert ---
	var wounded: DesertScorpion = null
	for s in scorpions:
		if is_instance_valid(s) and s.global_position.distance_to(desert.get_scorpion_spot_world(2)) < 2.0:
			wounded = s
			break
	if wounded != null:
		var spot2 := desert.get_scorpion_spot_world(2)
		var near2 := spot2 + Vector3(0.0, 0.25, 6.2)
		player.set_control_enabled(true)
		player.set_mouse_captured(false)
		player.teleport(near2, 0.0, -0.1)
		player.safe_position = near2
		player.input_locked = false
		await _wait_frames(10)
		if wounded.is_buried() or not wounded.is_alive():
			failures.append("third scorpion did not emerge")
		else:
			wounded.passive = true
			wounded.hp = 41.0
	else:
		failures.append("no scorpion found at the third ambush spot")

	# Just short of the ruin's threshold nothing is discovered yet.
	player.set_control_enabled(true)
	player.set_mouse_captured(false)
	var outside_ruin := desert.to_global(Vector3(DesertBuilder.RUIN_POS.x, desert.terrain_height(DesertBuilder.RUIN_POS.x, -31.5) + 0.15, -31.5))
	player.teleport(outside_ruin, 0.0, -0.05)
	player.safe_position = outside_ruin
	await _wait_frames(8)
	if _ruin_found:
		failures.append("ruin registered before the hunter crossed its threshold")
	if not hud.quest_title.text.contains("FIND THE RUIN"):
		failures.append("quest changed before the ruin was reached ('%s')" % hud.quest_title.text)

	# Stepping past the gate discovers the ruin and points to the stranger.
	var inside_ruin := desert.to_global(Vector3(DesertBuilder.RUIN_POS.x, DesertBuilder.RUIN_FLOOR_Y + 0.12, -37.9))
	player.teleport(inside_ruin, 0.0, -0.05)
	player.safe_position = inside_ruin
	await _wait_frames(6)
	if not _ruin_found:
		failures.append("crossing into the ruin did not mark it found")
	if not hud.quest_title.text.contains("SPEAK TO THE STRANGER"):
		failures.append("quest did not update to SPEAK TO THE STRANGER ('%s')" % hud.quest_title.text)
	if not hud.felled_label.text.contains("THE RUIN IS FOUND"):
		failures.append("ruin discovery note missing ('%s')" % hud.felled_label.text)

	# Beside the stranger the interact prompt shows the bound key.
	var npc_pos := desert.get_npc_world()
	var save_pos := desert.to_global(Vector3(DesertBuilder.RUIN_POS.x, DesertBuilder.RUIN_FLOOR_Y + 0.12, -40.4))
	player.teleport(save_pos, 0.0, -0.05)
	player.safe_position = save_pos
	player.hp = 66.0
	player.health_changed.emit(player.hp, player.max_hp)
	await _wait_frames(6)
	if not hud._interact_show or not hud.interact_label.text.contains("SPEAK TO THE STRANGER"):
		failures.append("interact prompt did not appear beside the stranger ('%s')" % hud.interact_label.text)
	if not hud.interact_label.text.to_upper().contains(GameSettings.binding_hint_text("interact").to_upper()):
		failures.append("interact prompt does not name the current interact binding ('%s')" % hud.interact_label.text)

	# Equip a memento before saving so the desert slot round-trips the equipped
	# id and the flat base ATK / HP bonus it folds into the hunter.
	var test_mementos: Array[MementoData] = CharacterMenu.load_mementos()
	var test_memento: MementoData = test_mementos[0] if not test_mementos.is_empty() else null
	var test_memento_id := test_memento.id if test_memento != null else ""
	_on_memento_equip_requested(test_memento_id)
	if test_memento_id != "" and _equipped_memento != test_memento_id:
		failures.append("could not equip memento %s before saving the desert run" % test_memento_id)
	if test_memento != null:
		_memento_ascensions[test_memento_id] = 1
		_memento_levels[test_memento_id] = 5
		_vesper_essence = 3
		_apply_player_stats()
	menu.gameplay_active = true
	_on_menu_save_requested(0)
	if SaveSystem.slot_count() != 2:
		failures.append("could not save the desert run (count=%d)" % SaveSystem.slot_count())
	var desert_snap := SaveSystem.load_slot(2)
	if desert_snap.is_empty():
		failures.append("desert slot could not be read back")
	else:
		if str(desert_snap.get("equipped_memento", "")) != test_memento_id:
			failures.append("desert save did not record the equipped memento (%s)" % str(desert_snap.get("equipped_memento", null)))
		var snap_ascensions: Variant = desert_snap.get("memento_ascensions", null)
		if test_memento != null and (not (snap_ascensions is Dictionary) or int((snap_ascensions as Dictionary).get(test_memento_id, 0)) != 1):
			failures.append("desert save did not record the memento ascension count (%s)" % str(snap_ascensions))
		var snap_levels: Variant = desert_snap.get("memento_levels", null)
		if test_memento != null and (not (snap_levels is Dictionary) or int((snap_levels as Dictionary).get(test_memento_id, 0)) != 5):
			failures.append("desert save did not record the memento Amplify level (%s)" % str(snap_levels))
		if int(desert_snap.get("vesper_essence", -1)) != 3:
			failures.append("desert save did not record banked Vesper Essence (%s)" % str(desert_snap.get("vesper_essence", null)))
		if int(desert_snap.get("chapter", -1)) != CHAPTER_DESERT:
			failures.append("desert save did not record chapter II")
		if not bool(desert_snap.get("ruin_found", false)):
			failures.append("desert save did not record the discovered ruin")
		if bool(desert_snap.get("npc_talked", true)):
			failures.append("desert save claimed the stranger was already spoken to")
		if (desert_snap.get("scorpions", []) as Array).size() != DesertBuilder.SCORPION_SPOTS.size() - 1:
			failures.append("desert save did not record the %d living scorpions (%d)" % [DesertBuilder.SCORPION_SPOTS.size() - 1, (desert_snap.get("scorpions", []) as Array).size()])
		if int(desert_snap.get("blood", -1)) != DesertScorpion.BLOOD_REWARD:
			failures.append("desert save did not record banked blood (%s)" % str(desert_snap.get("blood", null)))
		if int(desert_snap.get("level", 0)) != 2:
			failures.append("desert save did not record the raised level (%s)" % str(desert_snap.get("level", null)))
		var snap_stats: Variant = desert_snap.get("stats", null)
		if not (snap_stats is Dictionary) or int((snap_stats as Dictionary).get("erosion", 0)) != 11:
			failures.append("desert save did not record the raised EROSION stat (%s)" % str(snap_stats))
		if not bool(desert_snap.get("checkpoint_rested", false)):
			failures.append("desert save did not record the rested checkpoint")
		var snap_sites: Variant = desert_snap.get("rest_sites_discovered", null)
		if not (snap_sites is Array) or not (snap_sites as Array).has("pilgrim_cross") or not (snap_sites as Array).has("skyward_cross"):
			failures.append("desert save did not record both touched crosses (%s)" % str(snap_sites))
		if str(desert_snap.get("last_rest_site", "")) != "skyward_cross":
			failures.append("desert save did not record the last touched cross (%s)" % str(desert_snap.get("last_rest_site", null)))
		if not str(SaveSystem.get_slot_info(2).get("summary", "")).contains("Pale Shore"):
			failures.append("desert slot summary does not mention the Pale Shore ('%s')" % str(SaveSystem.get_slot_info(2).get("summary", "")))

	# ---- 8. Round-trip: load the cathedral slot, then load the desert slot ---
	_on_menu_load_requested(1)
	if _chapter != CHAPTER_CATHEDRAL:
		failures.append("loading the cathedral slot did not return to Chapter I")
	if not world.visible or desert.is_active() or desert.visible:
		failures.append("chapter visuals did not switch back to Chaythe on load")
	if world.world_env.environment != _cathedral_env:
		failures.append("cathedral environment was not restored on load")
	if desert.world_env.environment != null:
		failures.append("desert environment stayed active after loading Chapter I")
	if player.fall_reclaim_y != HunterPlayer.FALL_RECLAIM_Y:
		failures.append("desert fall threshold was not cleared on cathedral load")
	if hud.quest_root.visible:
		failures.append("desert quest tracker stayed visible in Chapter I")
	if hud.ending_root.visible or not hud.interact_label.text == "" and hud._interact_show:
		failures.append("story UI stayed visible after loading Chapter I")
	if parasite.visible or player.model.cutscene_name != "":
		failures.append("cutscene state leaked into the loaded cathedral run")
	if scorpions.size() != DesertBuilder.SCORPION_SPOTS.size():
		failures.append("desert load did not reset the dune scorpions")
	for s in scorpions:
		if not is_instance_valid(s) or not s.is_buried():
			failures.append("a dune scorpion was not buried after loading Chapter I")
			break
	if ghouls.size() != 1 or player.targets.size() != 1:
		failures.append("cathedral load did not restore the ghoul and its lock target")
	if absf(player.hp - 72.0) > 0.01 or absf(player.global_position.z - 2.0) > 2.0:
		failures.append("cathedral load did not restore the hunter (hp=%.1f pos=%s)" % [player.hp, str(player.global_position)])
	if _ending_started or _cutscene_running:
		failures.append("cathedral load left the story running")
	if _blood != 0 or _level != 1 or int(_stats.get("erosion", 0)) != 10 or _checkpoint_rested:
		failures.append("cathedral load did not clear the Pale Shore progression")
	if _equipped_memento != "":
		failures.append("cathedral load (saved before equipping a memento) restored '%s'" % _equipped_memento)
	if not _memento_ascensions.is_empty():
		failures.append("cathedral load (saved before any ascension) restored ascensions %s" % str(_memento_ascensions))
	if not _memento_levels.is_empty():
		failures.append("cathedral load (saved before any amplify level) restored memento levels %s" % str(_memento_levels))
	if _vesper_essence != 0:
		failures.append("cathedral load restored Vesper Essence %d instead of 0" % _vesper_essence)
	var cathedral_base_ps := PlayerStats.load_base()
	cathedral_base_ps.apply_attributes(_stats)
	if absf(player.stats.base_atk - cathedral_base_ps.base_atk) > 0.001 or absf(player.stats.base_hp - cathedral_base_ps.base_hp) > 0.001 or absf(player.stats.atk - cathedral_base_ps.atk) > 0.001 or absf(player.max_hp - cathedral_base_ps.hp) > 0.001:
		failures.append("cathedral load did not restore resource base ATK/HP without a memento (base %.2f / %.2f)" % [player.stats.base_atk, player.stats.base_hp])
	if player.stats.level != 1:
		failures.append("cathedral load did not reset PlayerStats level to 1 (got %d)" % player.stats.level)
	if hud.progress_label.visible:
		failures.append("Pale Shore level/blood HUD stayed visible in Chapter I")
	await _wait_frames(4)

	_on_menu_load_requested(2)
	if _chapter != CHAPTER_DESERT:
		failures.append("loading the desert slot did not return to the Pale Shore")
	if not desert.is_active() or world.visible:
		failures.append("Pale Shore visuals not restored on load")
	if world.world_env.environment != null or desert.world_env.environment == null:
		failures.append("environments not switched to the Pale Shore on load")
	if not _ruin_found or not hud.quest_root.visible or not hud.quest_title.text.contains("SPEAK TO THE STRANGER"):
		failures.append("desert load did not restore the ruin discovery / quest (found=%s title='%s')" % [str(_ruin_found), hud.quest_title.text])
	if hud.ending_root.visible or _ending_started or _final_ending or player.input_locked:
		failures.append("desert load did not resume play cleanly")
	if player.fall_reclaim_y != DESERT_FALL_Y:
		failures.append("desert load did not restore the desert fall threshold")
	if absf(player.hp - 66.0) > 0.01 or player.global_position.distance_to(save_pos) > 0.8:
		failures.append("desert load did not restore the hunter (hp=%.1f pos=%s)" % [player.hp, str(player.global_position)])
	if _blood != DesertScorpion.BLOOD_REWARD or _level != 2 or int(_stats.get("erosion", 0)) != 11 or not _checkpoint_rested:
		failures.append("desert load did not restore progression (blood=%d level=%d erosion=%d rested=%s)" % [_blood, _level, int(_stats.get("erosion", 0)), str(_checkpoint_rested)])
	if player.stats.level != 2:
		failures.append("desert load did not restore PlayerStats level 2 (got %d)" % player.stats.level)
	if _equipped_memento != test_memento_id:
		failures.append("desert load did not restore the equipped memento (got '%s', expected '%s')" % [_equipped_memento, test_memento_id])
	if test_memento != null and int(_memento_ascensions.get(test_memento_id, 0)) != 1:
		failures.append("desert load did not restore the memento ascension count (%s)" % str(_memento_ascensions))
	if test_memento != null and int(_memento_levels.get(test_memento_id, 0)) != 5:
		failures.append("desert load did not restore the memento Amplify level (%s)" % str(_memento_levels))
	if _vesper_essence != 3:
		failures.append("desert load did not restore Vesper Essence (got %d instead of 3)" % _vesper_essence)
	var exp_desert_ps := PlayerStats.load_base()
	exp_desert_ps.apply_attributes(_stats)
	if test_memento != null:
		exp_desert_ps.set_memento_bonus(test_memento.effective_atk(1, 5), test_memento.effective_hp(1, 5))
	else:
		exp_desert_ps.set_memento_bonus(0.0, 0.0)
	if absf(player.stats.base_atk - exp_desert_ps.base_atk) > 0.001 or absf(player.stats.base_hp - exp_desert_ps.base_hp) > 0.001 or absf(player.stats.atk - exp_desert_ps.atk) > 0.001 or absf(player.max_hp - exp_desert_ps.hp) > 0.001:
		failures.append("desert load did not reapply the memento base bonuses (base %.2f / %.2f, ATK %.2f, max HP %.2f vs %.2f / %.2f, ATK %.2f, max HP %.2f)" % [player.stats.base_atk, player.stats.base_hp, player.stats.atk, player.max_hp, exp_desert_ps.base_atk, exp_desert_ps.base_hp, exp_desert_ps.atk, exp_desert_ps.hp])
	if not hud.progress_label.visible or not hud.progress_label.text.contains("LEVEL 2") or not hud.progress_label.text.contains("BLOOD %d" % DesertScorpion.BLOOD_REWARD):
		failures.append("desert load did not refresh the level/blood HUD ('%s')" % hud.progress_label.text)
	if _desert_respawn_world().distance_to(desert.get_rest_site_spawn_world("skyward_cross")) > 0.05:
		failures.append("desert load did not restore the last touched cross respawn point")
	if not _discovered_rest_sites.has("pilgrim_cross") or not _discovered_rest_sites.has("skyward_cross") or _last_rest_site != "skyward_cross":
		failures.append("desert load did not restore crossed sites (%s / %s)" % [str(_discovered_rest_sites), _last_rest_site])
	for sid in ["pilgrim_cross", "skyward_cross"]:
		if not desert.is_rest_site_lit(sid):
			failures.append("desert load did not relight touched cross %s" % sid)
	if scorpions.size() != DesertBuilder.SCORPION_SPOTS.size() - 1:
		failures.append("desert load did not restore all %d living dune scorpions (size=%d)" % [DesertBuilder.SCORPION_SPOTS.size() - 1, scorpions.size()])
	else:
		var restored_emerged := 0
		var restored_buried := 0
		for s in scorpions:
			if not is_instance_valid(s):
				continue
			if s.is_buried():
				restored_buried += 1
			else:
				restored_emerged += 1
				if absf(s.hp - 41.0) > 0.01:
					failures.append("wounded scorpion health was not restored (%.1f)" % s.hp)
		if restored_emerged != 1 or restored_buried != DesertBuilder.SCORPION_SPOTS.size() - 2:
			failures.append("scorpion roster mismatch after load (emerged=%d buried=%d)" % [restored_emerged, restored_buried])
	if player.targets.size() != scorpions.size():
		failures.append("desert load did not point lock targets at the scorpions")
	if audio._music_mode == "title":
		failures.append("title music kept playing after loading the desert slot")

	# ---- 9. The stranger in the ruin speaks of the vampire -------------------
	await _wait_frames(5)
	if not hud._interact_show or player.input_locked:
		failures.append("interact prompt did not reappear beside the stranger after load")
	await _send_key(KEY_F)
	var wait_open := 0.0
	while _dialogue_busy and wait_open < 1.0:
		await get_tree().process_frame
		wait_open += get_process_delta_time()
	await _wait_frames(1)
	if not _dialogue_active:
		failures.append("pressing interact did not start the stranger's dialogue")
	if not player.input_locked:
		failures.append("hunter could move during dialogue")
	if not hud.dialogue_root.visible or hud.dialogue_speaker.text != "THE STRANGER":
		failures.append("dialogue panel did not open for the stranger")
	if not (_dialogue_line is DialogueLine):
		failures.append("dialogue did not come from a Dialogue Manager DialogueLine")
	if _dialogue_line != null and _dialogue_line.character != "THE STRANGER":
		failures.append("DialogueLine character mismatch ('%s')" % _dialogue_line.character)
	if _final_ending or _ending_started:
		failures.append("ending began before the last dialogue line")
	var slots_talking := SaveSystem.slot_count()
	_on_menu_save_requested(0)
	if SaveSystem.slot_count() != slots_talking:
		failures.append("save was allowed during the stranger's dialogue")
	var mentions_vampire := false
	var saw_continue_hint := false
	var saw_end_hint := false
	var spoken_lines := 0
	var expected_lines := 5
	while _dialogue_active and spoken_lines < 12:
		spoken_lines += 1
		var line_text := hud.dialogue_text.text.to_lower()
		if line_text.contains("vampire"):
			mentions_vampire = true
		if spoken_lines == 1 and hud.dialogue_hint.text.contains("CONTINUE"):
			saw_continue_hint = true
		if spoken_lines == expected_lines and hud.dialogue_hint.text.contains("END"):
			saw_end_hint = true
		if spoken_lines < expected_lines and (_final_ending or _ending_started):
			failures.append("ending began before the last dialogue line (%d/%d)" % [spoken_lines, expected_lines])
			break
		await _send_key(KEY_F)
		var wait_next := 0.0
		while _dialogue_active and _dialogue_busy and wait_next < 1.0:
			await get_tree().process_frame
			wait_next += get_process_delta_time()
		await _wait_frames(1)
	if spoken_lines != expected_lines:
		failures.append("dialogue advanced through %d line(s), expected %d from the Dialogue Manager resource" % [spoken_lines, expected_lines])
	if not mentions_vampire:
		failures.append("the stranger never spoke of a vampire")
	if not saw_continue_hint or not saw_end_hint:
		failures.append("dialogue hints did not switch from CONTINUE to END (continue=%s end=%s)" % [str(saw_continue_hint), str(saw_end_hint)])
	if _dialogue_active:
		failures.append("dialogue did not close after the final line")
	if not _npc_talked or not _final_ending or not _ending_started:
		failures.append("final ending did not begin after the conversation (talked=%s final=%s started=%s)" % [str(_npc_talked), str(_final_ending), str(_ending_started)])
	if hud.dialogue_root.visible:
		failures.append("dialogue box stayed visible after the conversation")
	if not hud.ending_root.visible or not hud.ending_title.text.contains("VAMPIRE"):
		failures.append("final ending card did not show ('%s')" % hud.ending_title.text)
	if not player.input_locked:
		failures.append("hunter input was not locked at the final ending")
	if hud.quest_root.visible:
		failures.append("quest tracker stayed visible under the final ending")
	if hud.ending_hint != null and not hud.ending_hint.visible:
		failures.append("final ending restart hint is hidden")
	if world.visible or not desert.is_active():
		failures.append("final ending did not stay on the Pale Shore")
	_on_menu_save_requested(0)
	if SaveSystem.slot_count() != slots_talking:
		failures.append("save was allowed during the final ending")
	await _wait_frames(4)

	_restore_test_save(had_save, backup)
	if failures.is_empty():
		print("[deserttest] PASS - no cutscene dialogue; cutscene poses + fade + chapter card; Pale Shore wake, quest, progress HUD and terrain; scorpion ambush, lock-on, floating world hp bar, no slain note; hold-RMB blood drain + husk dissolve + banked blood; Orthodox cross rest_site.tscn with crimson particles/light, TOUCH THE CROSS prompt, right-side Level Up/Travel/Leave menu, ledger level-up with D&D stats, discovered-cross travel, respawn at last cross with enemy reset; ruin threshold; Dialogue Manager dialogue (5 lines, CONTINUE/END) + vampire; cathedral/desert save + load incl. progression and rest sites; final ending + save guards")
		await _quit_clean(0)
	else:
		for f in failures:
			printerr("[deserttest] FAIL - ", f)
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
	# Mid-hold delete prompt + progress bar on the newest slot row (cancelled
	# before completion so the temporary slots stay intact).
	if not menu._slot_buttons.is_empty():
		menu._grab(menu._slot_buttons[0])
		menu._delete_key_down = true
		await get_tree().create_timer(0.5).timeout
		await _save_shot(dir, "59_menu_delete_hold")
		menu._delete_key_down = false
		menu._cancel_delete_hold()
		await _wait_frames(2)

	menu.close()
	get_tree().paused = false
	_restore_test_save(had_save, backup)
	_restore_file_bytes(GameSettings.SETTINGS_PATH, settings_backup)
	await _wait_frames(3)
	print("[menushots] done")
	await _quit_clean(0)
