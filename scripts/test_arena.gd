extends Node3D
## "The Testing Ground" - a standalone enemy sandbox authored in code at
## res://test.tscn.
##
## Builds a moonlit gothic arena, then wires the hunter, HUD, audio, combat FX
## and the EnemySpawner (scripts/enemy_spawner.gd), which owns the roster of
## every enemy in Crimson Vesper. The left-hand resources panel lets the player
## type any amount of banked blood and Vesper Essence to add, and opens the
## full Character Menu (Mementos Amplify / Ascend / Equip). Controls:
##   1-3  spawn that enemy        B  spawn one of every enemy
##   0    clear all enemies       R  reset arena (tallies, bank, hunter, spawn)
##   C    open / close the character menu (see the panel button too)
##   ESC / F1  release / capture the cursor (click the panels while released)
##   F2   toggle the PSX filter
## Combat controls are the game's own rebindable defaults (LMB attack,
## RMB absorb blood, MMB lock on, Q ultimate, E handgun, Shift dodge/sprint,
## Space jump).

const EnemySpawnerScript := preload("res://scripts/enemy_spawner.gd")
const SPAWN_POINT := Vector3(0.0, 0.08, 10.5)
const BASE_STATS := {"str": 10, "erosion": 10, "con": 10}
const LEVEL_UP_COST_BASE := 45
const LEVEL_UP_COST_STEP := 20
## Upper bound for one typed "add amount" entry and the banked totals.
const MAX_BANK_AMOUNT := 999_999_999
const ARENA_HALF := 23.0
const WALL_HEIGHT := 5.0
const WALL_THICK := 1.0
const PILLAR_POS := [
	Vector3(-21.0, 0.0, -21.0), Vector3(21.0, 0.0, -21.0),
	Vector3(-21.0, 0.0, 21.0), Vector3(21.0, 0.0, 21.0),
]

var arena_root: Node3D
var fx_root: Node3D
var enemies_root: Node3D
var player: HunterPlayer
var hud: GameHUD
var audio: GameAudio
var ps2: PS2Post
var spawner
var character_menu: CharacterMenu
var world_env: WorldEnvironment
var moon_light: DirectionalLight3D

var _torches: Array = []
var _elapsed := 0.0
var _quitting := false

# --- Character bank / memento progression (shared with the Character Menu) ---
var _blood := 0
var _vesper_essence := 0
var _level := 1
var _stats: Dictionary = {"str": 10, "erosion": 10, "con": 10}
var _equipped_memento := ""
var _memento_ascensions: Dictionary = {}
var _memento_levels: Dictionary = {}
## Field-only Overworld Bonus ATK (e.g. memento passives / overworld effects).
var _overworld_bonus_atk := 0.0
var _character_menu_restore_capture := true

# --- Left-hand resources panel (add any amount of blood / essence, menu) ---
var _resources_layer: CanvasLayer
var _resources_root: Control
var _resources_panel: PanelContainer
var _blood_value_label: Label
var _essence_value_label: Label
var _amount_input: LineEdit
var _f_title: Font
var _f_caps: Font
var _f_body: Font

var mat_stone: StandardMaterial3D
var mat_stone_dark: StandardMaterial3D
var mat_stone_light: StandardMaterial3D
var mat_trim: StandardMaterial3D
var mat_iron: StandardMaterial3D
var mat_rune: StandardMaterial3D
var mat_gold: StandardMaterial3D
var mat_ember: StandardMaterial3D


func _ready() -> void:
	get_tree().auto_accept_quit = false
	GameSettings.setup()
	_build_arena()
	_build_environment()

	ps2 = PS2Post.new()
	ps2.name = "PS2Post"
	ps2.set_effect_enabled(GameSettings.psx_filter)
	add_child(ps2)

	fx_root = Node3D.new()
	fx_root.name = "CombatFX"
	add_child(fx_root)

	audio = GameAudio.new()
	audio.name = "Audio"
	add_child(audio)

	hud = GameHUD.new()
	hud.name = "HUD"
	# The sandbox never plays the opening title card.
	hud.defer_intro = true
	add_child(hud)
	hud.finish_intro()
	hud.set_relic_tracker_visible(false)
	hud.set_quest_visible(false)
	hud.set_progress_visible(false)

	_build_player()
	_build_spawner()
	_build_character_menu()
	_build_resources_ui()
	_sync_combat_hud()

	audio.play_explore_music()


# ---------------------------------------------------------------------------
# Arena geometry, lighting and collision
# ---------------------------------------------------------------------------

func _mat(albedo: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	return m


func _mat_emissive(albedo: Color, emission: Color, energy: float, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.45
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _make_materials() -> void:
	mat_stone = _mat(Color(0.085, 0.082, 0.105), 0.90, 0.04)
	mat_stone_dark = _mat(Color(0.045, 0.043, 0.062), 0.94, 0.03)
	mat_stone_light = _mat(Color(0.118, 0.108, 0.126), 0.82, 0.06)
	mat_trim = _mat(Color(0.22, 0.175, 0.145), 0.68, 0.20)
	mat_iron = _mat(Color(0.09, 0.085, 0.10), 0.46, 0.55)
	mat_rune = _mat_emissive(Color(0.32, 0.05, 0.05), Color(1.0, 0.20, 0.16), 2.4)
	mat_gold = _mat_emissive(Color(0.40, 0.28, 0.16), Color(0.90, 0.54, 0.24), 0.35)
	mat_gold.metallic = 0.55
	mat_gold.roughness = 0.45
	mat_ember = _mat_emissive(Color(1.0, 0.52, 0.20), Color(1.0, 0.44, 0.15), 4.2)


func _build_arena() -> void:
	arena_root = Node3D.new()
	arena_root.name = "Arena"
	add_child(arena_root)
	_make_materials()

	# Floor slab and ritual medallion.
	MeshKit.box(arena_root, Vector3(ARENA_HALF * 2.0, 0.6, ARENA_HALF * 2.0),
		Vector3(0.0, -0.3, 0.0), mat_stone_dark, Vector3.ZERO, "Floor")
	MeshKit.cyl(arena_root, 7.4, 7.4, 0.04, Vector3(0.0, 0.02, 0.0), mat_stone_light, Vector3.ZERO, 40, "Medallion")
	MeshKit.torus(arena_root, 6.85, 7.12, Vector3(0.0, 0.06, 0.0), mat_trim, Vector3.ZERO, 48, 8, "MedallionRim")
	MeshKit.torus(arena_root, 3.25, 3.42, Vector3(0.0, 0.06, 0.0), mat_gold, Vector3.ZERO, 36, 8, "MedallionInner")
	MeshKit.torus(arena_root, 1.02, 1.14, Vector3(0.0, 0.06, 0.0), mat_rune, Vector3.ZERO, 28, 8, "MedallionCore")
	for i in range(2):
		MeshKit.box(arena_root, Vector3(0.22, 0.02, 13.0), Vector3(0.0, 0.055, 0.0), mat_trim,
			Vector3(0.0, PI * 0.25 + float(i) * PI * 0.5, 0.0), "MedallionSpoke%d" % i)

	# Outer walls with a cap rail and buttresses on the inner faces.
	var wall_len := ARENA_HALF * 2.0 + WALL_THICK * 2.0
	var wall_off := ARENA_HALF + WALL_THICK * 0.5
	MeshKit.box(arena_root, Vector3(wall_len, WALL_HEIGHT, WALL_THICK),
		Vector3(0.0, WALL_HEIGHT * 0.5, -wall_off), mat_stone, Vector3.ZERO, "WallNorth")
	MeshKit.box(arena_root, Vector3(wall_len, WALL_HEIGHT, WALL_THICK),
		Vector3(0.0, WALL_HEIGHT * 0.5, wall_off), mat_stone, Vector3.ZERO, "WallSouth")
	MeshKit.box(arena_root, Vector3(WALL_THICK, WALL_HEIGHT, wall_len),
		Vector3(-wall_off, WALL_HEIGHT * 0.5, 0.0), mat_stone, Vector3.ZERO, "WallWest")
	MeshKit.box(arena_root, Vector3(WALL_THICK, WALL_HEIGHT, wall_len),
		Vector3(wall_off, WALL_HEIGHT * 0.5, 0.0), mat_stone, Vector3.ZERO, "WallEast")
	var cap_len := wall_len + 0.4
	var cap_y := WALL_HEIGHT + 0.14
	var cap_w := WALL_THICK + 0.46
	MeshKit.box(arena_root, Vector3(cap_len, 0.32, cap_w),
		Vector3(0.0, cap_y, -wall_off), mat_trim, Vector3.ZERO, "CapNorth")
	MeshKit.box(arena_root, Vector3(cap_len, 0.32, cap_w),
		Vector3(0.0, cap_y, wall_off), mat_trim, Vector3.ZERO, "CapSouth")
	MeshKit.box(arena_root, Vector3(cap_w, 0.32, cap_len),
		Vector3(-wall_off, cap_y, 0.0), mat_trim, Vector3.ZERO, "CapWest")
	MeshKit.box(arena_root, Vector3(cap_w, 0.32, cap_len),
		Vector3(wall_off, cap_y, 0.0), mat_trim, Vector3.ZERO, "CapEast")
	for bx in [-17.25, -5.75, 5.75, 17.25]:
		for side in [-1.0, 1.0]:
			MeshKit.box(arena_root, Vector3(1.15, 4.3, 0.42),
				Vector3(float(bx), 2.3, float(side) * (ARENA_HALF - 0.2)), mat_stone_dark,
				Vector3.ZERO, "ButtressNS")
	for bz in [-17.25, -5.75, 5.75, 17.25]:
		for side in [-1.0, 1.0]:
			MeshKit.box(arena_root, Vector3(0.42, 4.3, 1.15),
				Vector3(float(side) * (ARENA_HALF - 0.2), 2.3, float(bz)), mat_stone_dark,
				Vector3.ZERO, "ButtressEW")

	# Corner pillars with a crimson ember braziers' glow on top.
	for p in PILLAR_POS:
		var pos: Vector3 = p
		MeshKit.box(arena_root, Vector3(1.9, 0.9, 1.9), Vector3(pos.x, 0.45, pos.z), mat_stone_dark, Vector3.ZERO, "PillarBase")
		MeshKit.cyl(arena_root, 0.62, 0.74, 4.6, Vector3(pos.x, 3.2, pos.z), mat_stone, Vector3.ZERO, 12, "PillarShaft")
		MeshKit.box(arena_root, Vector3(1.7, 0.42, 1.7), Vector3(pos.x, 5.68, pos.z), mat_trim, Vector3.ZERO, "PillarCap")
		MeshKit.cyl(arena_root, 0.52, 0.26, 0.34, Vector3(pos.x, 5.98, pos.z), mat_iron, Vector3.ZERO, 10, "PillarBowl")
		var flame := MeshKit.sphere(arena_root, 0.24, Vector3(pos.x, 6.32, pos.z), mat_ember,
			Vector3(1.0, 1.55, 1.0), Vector3.ZERO, 9, 6, "PillarFlame")

	# Wall sconces: four ember lights wash the arena, flickering gently.
	_add_sconce(Vector3(0.0, 3.1, -ARENA_HALF + 0.18), 0.0)
	_add_sconce(Vector3(0.0, 3.1, ARENA_HALF - 0.18), PI)
	_add_sconce(Vector3(ARENA_HALF - 0.18, 3.1, 0.0), -PI * 0.5)
	_add_sconce(Vector3(-ARENA_HALF + 0.18, 3.1, 0.0), PI * 0.5)

	# A cool fill from above so the centre of the floor never goes pitch black.
	var fill := OmniLight3D.new()
	fill.name = "ArenaFill"
	fill.position = Vector3(0.0, 9.0, -1.0)
	fill.light_color = Color(0.56, 0.60, 0.92)
	fill.light_energy = 1.25
	fill.omni_range = 34.0
	fill.omni_attenuation = 0.9
	fill.light_specular = 0.25
	fill.shadow_enabled = false
	arena_root.add_child(fill)

	# A huge crimson moon hanging beyond the north wall.
	var moon_mat := _mat_emissive(Color(0.78, 0.10, 0.14), Color(0.95, 0.16, 0.20), 1.5, true)
	moon_mat.disable_fog = true
	var moon := MeshKit.sphere(arena_root, 9.5, Vector3(-21.0, 27.0, -66.0), moon_mat,
		Vector3.ONE, Vector3.ZERO, 24, 12, "BloodMoon")
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_build_collision()


func _add_sconce(pos: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	arena_root.add_child(root)
	MeshKit.box(root, Vector3(0.42, 0.72, 0.14), Vector3(0.0, -0.2, 0.0), mat_iron, Vector3.ZERO, "Bracket")
	MeshKit.box(root, Vector3(0.16, 0.10, 0.52), Vector3(0.0, -0.48, 0.24), mat_iron, Vector3.ZERO, "Arm")
	MeshKit.cone(root, 0.26, 0.32, Vector3(0.0, -0.3, 0.46), mat_iron, Vector3.ZERO, 9, "Bowl")
	MeshKit.sphere(root, 0.17, Vector3(0.0, 0.02, 0.46), mat_ember,
		Vector3(1.0, 1.6, 1.0), Vector3.ZERO, 9, 6, "Flame")
	var light := OmniLight3D.new()
	light.name = "Ember"
	light.position = Vector3(0.0, 0.1, 0.72)
	light.light_color = Color(1.0, 0.54, 0.26)
	light.light_energy = 2.7
	light.omni_range = 22.0
	light.omni_attenuation = 1.1
	light.light_specular = 0.3
	light.shadow_enabled = false
	root.add_child(light)
	_torches.append({
		"light": light, "energy": light.light_energy,
		"phase": float(_torches.size()) * 1.73 + 0.4,
	})


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.020, 0.012, 0.026)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.30, 0.44)
	env.ambient_light_energy = 0.62
	env.ambient_light_sky_contribution = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 1.35

	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_strength = 1.05
	env.glow_bloom = 0.10
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 2.0
	for i in range(7):
		env.set_glow_level(i, [0.0, 0.25, 0.85, 1.0, 0.75, 0.45, 0.2][i])

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.12, 0.085, 0.135)
	env.fog_light_energy = 0.75
	env.fog_density = 0.0075
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 0.0

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.88

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	moon_light = DirectionalLight3D.new()
	moon_light.name = "Moonlight"
	moon_light.light_color = Color(0.70, 0.62, 0.92)
	moon_light.light_energy = 0.62
	moon_light.light_specular = 0.5
	moon_light.shadow_enabled = true
	moon_light.shadow_bias = 0.05
	moon_light.shadow_normal_bias = 1.5
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon_light.directional_shadow_max_distance = 70.0
	moon_light.directional_shadow_fade_start = 1.0
	var mdir := Vector3(0.38, -1.0, 0.46).normalized()
	moon_light.transform = Transform3D(Basis.looking_at(mdir, Vector3.UP), Vector3(0.0, 40.0, 0.0))
	add_child(moon_light)


func _add_box_shape(body: StaticBody3D, size: Vector3, pos: Vector3, shape_name: String) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var cs := CollisionShape3D.new()
	cs.name = shape_name
	cs.shape = box
	cs.position = pos
	body.add_child(cs)


func _add_cyl_shape(body: StaticBody3D, radius: float, height: float, pos: Vector3, shape_name: String) -> void:
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	var cs := CollisionShape3D.new()
	cs.name = shape_name
	cs.shape = cyl
	cs.position = pos
	body.add_child(cs)


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "ArenaCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_add_box_shape(body, Vector3(ARENA_HALF * 2.0, 0.6, ARENA_HALF * 2.0),
		Vector3(0.0, -0.3, 0.0), "FloorShape")
	var wall_off := ARENA_HALF + WALL_THICK * 0.5
	var wall_len := ARENA_HALF * 2.0 + WALL_THICK * 2.0
	_add_box_shape(body, Vector3(wall_len, 8.0, WALL_THICK),
		Vector3(0.0, 3.0, -wall_off), "WallNorthShape")
	_add_box_shape(body, Vector3(wall_len, 8.0, WALL_THICK),
		Vector3(0.0, 3.0, wall_off), "WallSouthShape")
	_add_box_shape(body, Vector3(WALL_THICK, 8.0, wall_len),
		Vector3(-wall_off, 3.0, 0.0), "WallWestShape")
	_add_box_shape(body, Vector3(WALL_THICK, 8.0, wall_len),
		Vector3(wall_off, 3.0, 0.0), "WallEastShape")
	for i in range(PILLAR_POS.size()):
		var p: Vector3 = PILLAR_POS[i]
		_add_cyl_shape(body, 0.98, 6.4, Vector3(p.x, 3.2, p.z), "PillarShape%d" % i)


# ---------------------------------------------------------------------------
# Hunter, HUD, audio and the spawner
# ---------------------------------------------------------------------------

func _build_player() -> void:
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
	player.restore_full_health()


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
	_sync_combat_hud()


func _build_spawner() -> void:
	enemies_root = Node3D.new()
	enemies_root.name = "Enemies"
	add_child(enemies_root)
	spawner = EnemySpawnerScript.new()
	spawner.name = "EnemySpawner"
	add_child(spawner)
	spawner.configure(player, hud, audio, fx_root, enemies_root)
	spawner.resources_granted.connect(_on_spawner_resources_granted)
	spawner.arena_reset.connect(_on_spawner_arena_reset)
	spawner.set_bank_totals(_blood, _vesper_essence)


func _build_character_menu() -> void:
	character_menu = CharacterMenu.new()
	character_menu.name = "CharacterMenu"
	add_child(character_menu)
	character_menu.closed.connect(_on_character_menu_closed)
	character_menu.memento_equip_requested.connect(_on_memento_equip_requested)
	character_menu.memento_amplify_requested.connect(_on_memento_amplify_requested)
	character_menu.memento_ascend_requested.connect(_on_memento_ascend_requested)


func _sync_combat_hud() -> void:
	if not is_instance_valid(hud) or not is_instance_valid(player):
		return
	hud.set_hunter_vitality(player.hp, player.max_hp)
	hud.set_ultimate(player.ultimate_energy / HunterPlayer.ULT_MAX, player.is_ultimate_ready(),
		player.ultimate_cooldown_left(), GameSettings.binding_text_short("ultimate"),
		player.is_ultimate_active())
	hud.set_handgun(player.gun_ammo, HunterPlayer.GUN_MAX_AMMO, GameSettings.binding_text_short("handgun"))
	var locked: Node3D = player.lock_target if player._lock_active() else null
	hud.set_lock_target(locked)


# ---------------------------------------------------------------------------
# Per-frame upkeep and input
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_elapsed += delta
	_update_torches()
	if not is_instance_valid(player):
		return
	# While the cursor is released the hunter ignores raw input, so clicking a
	# spawner button never recaptures the mouse or triggers an attack. ESC/F1
	# (or a click on the open arena) recaptures; see _unhandled_input().
	if is_instance_valid(hud):
		_sync_combat_hud()
	var want_input := player.mouse_captured
	if player.is_processing_input() != want_input:
		player.set_process_input(want_input)


func _update_torches() -> void:
	for entry in _torches:
		var light: OmniLight3D = entry["light"]
		if not is_instance_valid(light):
			continue
		var ph := float(entry["phase"])
		var wobble := 1.0 + 0.085 * (sin(_elapsed * 6.7 + ph) * 0.65 + sin(_elapsed * 12.3 + ph * 1.7) * 0.35)
		light.light_energy = float(entry["energy"]) * wobble


func _capture_cursor() -> void:
	if not is_instance_valid(player):
		return
	player.set_mouse_captured(true)
	player.set_process_input(true)


func _text_field_focused() -> bool:
	var focus_owner := get_viewport().gui_get_focus_owner()
	return focus_owner is LineEdit or focus_owner is TextEdit


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_filter") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_toggle_psx_filter()
		return
	if not is_instance_valid(player):
		return
	if event.is_action_pressed("character_menu") and not event.is_echo() \
			and not _text_field_focused() and _can_open_character_menu():
		get_viewport().set_input_as_handled()
		_open_character_menu()
		return
	if event.is_action_pressed("release_cursor") and not event.is_echo():
		# When captured, HunterPlayer._input has already toggled the cursor off
		# above us; only recapture once it is released and its input is parked.
		if not player.mouse_captured and not player.is_processing_input():
			get_viewport().set_input_as_handled()
			_capture_cursor()
			return
	if not player.mouse_captured and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_capture_cursor()


func _toggle_psx_filter() -> void:
	var on := not GameSettings.psx_filter
	GameSettings.set_psx_filter(on)
	if is_instance_valid(ps2):
		ps2.set_effect_enabled(on)
	if is_instance_valid(character_menu):
		character_menu.set_filter_enabled(on)
	if is_instance_valid(audio):
		audio.play_ui_confirm()


# ---------------------------------------------------------------------------
# Testing-ground bank (any amount of blood / Vesper Essence) and the
# Character Menu (Amplify / Ascend / Equip mementos, live hunter stats)
# ---------------------------------------------------------------------------

## Adds `amount` banked blood to the testing-ground bank (clamped to
## 0..MAX_BANK_AMOUNT). Used by the panel's Add Blood button and QA helpers.
func add_blood(amount: int) -> void:
	if amount <= 0:
		return
	_blood = clampi(_blood + amount, 0, MAX_BANK_AMOUNT)
	_after_bank_changed()


## Adds `amount` banked Vesper Essence to the testing-ground bank.
func add_vesper_essence(amount: int) -> void:
	if amount <= 0:
		return
	_vesper_essence = clampi(_vesper_essence + amount, 0, MAX_BANK_AMOUNT)
	_after_bank_changed()


func get_banked_blood() -> int:
	return _blood


func get_vesper_essence() -> int:
	return _vesper_essence


func get_equipped_memento_id() -> String:
	return _equipped_memento


func _level_up_cost() -> int:
	return LEVEL_UP_COST_BASE + maxi(0, _level - 1) * LEVEL_UP_COST_STEP


func _memento_ascension_for(memento: MementoData) -> int:
	var fallback := clampi(memento.ascension, 0, memento.max_ascensions)
	return clampi(int(_memento_ascensions.get(memento.id, fallback)), 0, memento.max_ascensions)


func _memento_level_for(memento: MementoData) -> int:
	var ascensions := _memento_ascension_for(memento)
	var fallback := clampi(memento.level, 1, memento.effective_max_level(ascensions))
	return clampi(int(_memento_levels.get(memento.id, fallback)), 1, memento.effective_max_level(ascensions))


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


func _refresh_character_menu_record() -> void:
	if not is_instance_valid(character_menu) or not character_menu.is_open() or not is_instance_valid(player):
		return
	character_menu.refresh(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp,
		player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg,
		player.stats.break_efficiency, player.stats.overworld_bonus_atk)


## Keeps the spawner readout, the resources panel and (when open) the Character
## Menu record in step after any bank change.
func _after_bank_changed() -> void:
	if is_instance_valid(spawner):
		spawner.set_bank_totals(_blood, _vesper_essence)
	_refresh_resource_ui()
	if is_instance_valid(character_menu):
		character_menu.set_vesper_essence(_vesper_essence)
		_refresh_character_menu_record()


func _on_spawner_resources_granted(blood_gain: int, essence_gain: int) -> void:
	if blood_gain > 0:
		_blood = clampi(_blood + blood_gain, 0, MAX_BANK_AMOUNT)
	if essence_gain > 0:
		_vesper_essence = clampi(_vesper_essence + essence_gain, 0, MAX_BANK_AMOUNT)
	_after_bank_changed()


func _on_spawner_arena_reset() -> void:
	_blood = 0
	_vesper_essence = 0
	_after_bank_changed()


func _can_open_character_menu() -> bool:
	if _quitting or not is_instance_valid(player) or not is_instance_valid(character_menu):
		return false
	if character_menu.is_open():
		return false
	if player.is_ultimate_active():
		return false
	return true


func _open_character_menu() -> void:
	if not _can_open_character_menu():
		return
	if is_instance_valid(spawner):
		spawner.cancel_harvest()
	_character_menu_restore_capture = player.mouse_captured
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
	get_tree().paused = true
	_apply_player_stats()
	_sync_character_menu_mementos()
	character_menu.open(_level, _blood, _stats, _level_up_cost(), player.hp, player.max_hp,
		player.stats.atk, player.stats.def, player.stats.crit_rate, player.stats.crit_dmg,
		player.stats.break_efficiency, player.stats.overworld_bonus_atk)


func _on_character_menu_closed() -> void:
	if not is_instance_valid(character_menu) or character_menu.is_open():
		return
	get_tree().paused = false
	if is_instance_valid(player):
		player.set_control_enabled(true)
		player.set_mouse_captured(_character_menu_restore_capture)
	_sync_combat_hud()


func _on_memento_equip_requested(id: String) -> void:
	var next_id := id
	if next_id != "" and CharacterMenu.find_memento(next_id) == null:
		return
	_equipped_memento = next_id
	_apply_player_stats()
	_sync_character_menu_mementos()
	_refresh_character_menu_record()
	_sync_combat_hud()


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
	_after_bank_changed()
	_sync_combat_hud()
	if is_instance_valid(hud):
		hud.show_felled_note("%s  AMPLIFIED  ·  Lv. %d" % [memento.display_name, memento_level + 1])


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
	_after_bank_changed()
	_sync_combat_hud()
	if is_instance_valid(hud):
		hud.show_felled_note("%s  ASCENDED  ·  Lv. %d/%d" % [
			memento.display_name, memento_level, memento.effective_max_level(ascensions + 1)])


# ---------------------------------------------------------------------------
# Left-hand resources panel: add any amount of blood / Vesper Essence and open
# the Character Menu (also bound to the `character_menu` action, C by default)
# ---------------------------------------------------------------------------

func _ui_flat(bg: Color, border: Color, width: int = 1, radius: int = 3, pad_h: int = 12, pad_v: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _ui_label(text: String, font: Font, size: int, color: Color, outline: int = 2) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.035, 0.8))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_resources_button(text: String, tooltip: String, accent: bool = false, height: float = 36.0) -> Button:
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
	b.add_theme_stylebox_override("normal", _ui_flat(Color(0.062, 0.048, 0.088, 0.92), border, 1, 3, 12, 6))
	b.add_theme_stylebox_override("hover", _ui_flat(Color(0.17, 0.06, 0.075, 0.96), Color(0.86, 0.42, 0.34, 0.95), 1, 3, 12, 6))
	b.add_theme_stylebox_override("pressed", _ui_flat(Color(0.27, 0.085, 0.085, 0.98), Color(1.0, 0.62, 0.46, 1.0), 1, 3, 12, 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_entered.connect(func() -> void:
		if is_instance_valid(audio):
			audio.play_ui_hover())
	return b


func _build_resources_ui() -> void:
	_f_title = load("res://assets/fonts/CinzelDecorative-Bold.ttf") as Font
	_f_caps = load("res://assets/fonts/Cinzel-Regular.ttf") as Font
	_f_body = load("res://assets/fonts/CormorantGaramond-Regular.ttf") as Font

	_resources_layer = CanvasLayer.new()
	_resources_layer.name = "ArenaResourcesUI"
	_resources_layer.layer = 21
	add_child(_resources_layer)

	_resources_root = Control.new()
	_resources_root.name = "Root"
	_resources_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resources_layer.add_child(_resources_root)
	_resources_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_resources_panel = PanelContainer.new()
	_resources_panel.name = "ResourcesPanel"
	_resources_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_resources_panel.add_theme_stylebox_override("panel",
		_ui_flat(Color(0.028, 0.022, 0.045, 0.92), Color(0.48, 0.38, 0.27, 0.9), 1, 4, 16, 13))
	_resources_root.add_child(_resources_panel)

	var col := VBoxContainer.new()
	col.name = "Resources"
	col.add_theme_constant_override("separation", 7)
	_resources_panel.add_child(col)

	var tag := _ui_label("THE TESTING GROUND", _f_caps, 11, Color(0.86, 0.70, 0.48, 0.95))
	col.add_child(tag)
	var title := _ui_label("HUNTER RESOURCES", _f_title, 21, Color(0.94, 0.88, 0.80, 1.0), 4)
	col.add_child(title)
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = Color(0.62, 0.48, 0.32, 0.65)
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule)

	_blood_value_label = _ui_label("", _f_caps, 13, Color(0.96, 0.66, 0.62, 1.0), 3)
	_blood_value_label.name = "BloodValue"
	col.add_child(_blood_value_label)
	_essence_value_label = _ui_label("", _f_caps, 13, Color(0.86, 0.80, 0.96, 1.0), 3)
	_essence_value_label.name = "EssenceValue"
	col.add_child(_essence_value_label)

	var rule2 := ColorRect.new()
	rule2.name = "Rule2"
	rule2.color = Color(0.62, 0.48, 0.32, 0.35)
	rule2.custom_minimum_size = Vector2(0.0, 1.0)
	rule2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule2)

	var amount_head := _ui_label("ADD ANY AMOUNT", _f_caps, 10, Color(0.72, 0.64, 0.58, 0.9))
	col.add_child(amount_head)

	var amount_row := HBoxContainer.new()
	amount_row.name = "AmountRow"
	amount_row.add_theme_constant_override("separation", 8)
	col.add_child(amount_row)
	var amount_lbl := _ui_label("AMOUNT", _f_caps, 11, Color(0.80, 0.74, 0.68, 0.9), 2)
	amount_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	amount_row.add_child(amount_lbl)
	_amount_input = LineEdit.new()
	_amount_input.name = "AmountInput"
	_amount_input.text = "100"
	_amount_input.placeholder_text = "0"
	_amount_input.max_length = 9
	_amount_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_amount_input.caret_blink = true
	_amount_input.context_menu_enabled = true
	_amount_input.tooltip_text = "Type any amount (1 - 999,999,999), then press Enter or click an Add button."
	_amount_input.custom_minimum_size = Vector2(0.0, 36.0)
	_amount_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_amount_input.add_theme_font_override("font", _f_body)
	_amount_input.add_theme_font_size_override("font_size", 19)
	_amount_input.add_theme_color_override("font_color", Color(0.96, 0.90, 0.82, 1.0))
	_amount_input.add_theme_color_override("font_placeholder_color", Color(0.55, 0.50, 0.48, 0.8))
	_amount_input.add_theme_color_override("caret_color", Color(0.94, 0.74, 0.48, 1.0))
	_amount_input.add_theme_color_override("selection_color", Color(0.50, 0.16, 0.18, 0.65))
	_amount_input.add_theme_stylebox_override("normal",
		_ui_flat(Color(0.055, 0.043, 0.078, 0.95), Color(0.40, 0.32, 0.24, 0.9), 1, 3, 10, 7))
	_amount_input.add_theme_stylebox_override("focus",
		_ui_flat(Color(0.075, 0.05, 0.085, 0.98), Color(0.88, 0.56, 0.38, 0.95), 1, 3, 10, 7))
	_amount_input.text_changed.connect(_on_amount_text_changed)
	_amount_input.text_submitted.connect(_on_amount_text_submitted)
	_amount_input.gui_input.connect(_on_amount_gui_input)
	amount_row.add_child(_amount_input)

	var add_blood_btn := _make_resources_button("+ ADD BLOOD",
		"Add the typed amount to your banked blood. Spend it on Memento Amplify / Ascend (and Ascension blood costs) in the character menu.", true)
	add_blood_btn.name = "AddBlood"
	add_blood_btn.pressed.connect(_on_add_blood_pressed)
	col.add_child(add_blood_btn)
	var add_essence_btn := _make_resources_button("+ ADD VESPER ESSENCE",
		"Add the typed amount of Vesper Essence to your bank. Required alongside blood to Ascend a memento at its level cap.")
	add_essence_btn.name = "AddEssence"
	add_essence_btn.pressed.connect(_on_add_essence_pressed)
	col.add_child(add_essence_btn)

	var rule3 := ColorRect.new()
	rule3.name = "Rule3"
	rule3.color = Color(0.62, 0.48, 0.32, 0.35)
	rule3.custom_minimum_size = Vector2(0.0, 1.0)
	rule3.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule3)

	var menu_btn := _make_resources_button("CHARACTER MENU  [C]",
		"Open the Character Menu: MEMENTOS (equip, Amplify with blood, Ascend at the cap with blood + Vesper Essence), stats and talents.", true, 38.0)
	menu_btn.name = "OpenCharacterMenu"
	menu_btn.pressed.connect(_on_menu_button_pressed)
	col.add_child(menu_btn)

	var hint := _ui_label("Type any amount, then add it. Banked blood and Vesper Essence are spent in the Character Menu (C).",
		_f_body, 15, Color(0.74, 0.68, 0.62, 0.86), 2)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)

	_refresh_resource_ui()
	if not get_viewport().size_changed.is_connected(_layout_resources_panel):
		get_viewport().size_changed.connect(_layout_resources_panel)
	call_deferred("_layout_resources_panel")


func _layout_resources_panel() -> void:
	if _resources_panel == null or _resources_root == null:
		return
	var area := _resources_root.size
	if area.x <= 0.0 or area.y <= 0.0:
		area = get_viewport().get_visible_rect().size
	var min_size := _resources_panel.get_combined_minimum_size()
	_resources_panel.size = Vector2(maxf(340.0, min_size.x), min_size.y)
	_resources_panel.position = Vector2(24.0, 24.0)


func _refresh_resource_ui() -> void:
	if _blood_value_label != null:
		_blood_value_label.text = "BANKED BLOOD   %d" % _blood
	if _essence_value_label != null:
		_essence_value_label.text = "VESPER ESSENCE   %d" % _vesper_essence


func _on_amount_text_changed(new_text: String) -> void:
	var filtered := ""
	for i in range(new_text.length()):
		var ch := new_text.substr(i, 1)
		if ch >= "0" and ch <= "9":
			filtered += ch
	if filtered.length() > 9:
		filtered = filtered.substr(0, 9)
	if filtered != new_text:
		var removed := new_text.length() - filtered.length()
		var caret := _amount_input.caret_column
		_amount_input.text = filtered
		_amount_input.caret_column = clampi(caret - removed, 0, filtered.length())


func _on_amount_gui_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and key.keycode == KEY_ESCAPE:
			_amount_input.release_focus()
			get_viewport().set_input_as_handled()


func _on_amount_text_submitted(_text: String) -> void:
	_on_add_blood_pressed()


func _read_amount() -> int:
	if _amount_input == null:
		return 0
	var raw := _amount_input.text.strip_edges()
	var digits := ""
	for i in range(raw.length()):
		var ch := raw.substr(i, 1)
		if ch >= "0" and ch <= "9":
			digits += ch
	if digits == "":
		return 0
	return clampi(int(digits), 0, MAX_BANK_AMOUNT)


func _add_typed_amount(to_blood: bool) -> bool:
	var amount := _read_amount()
	if _amount_input != null:
		_amount_input.release_focus()
	if amount <= 0:
		return false
	if to_blood:
		add_blood(amount)
	else:
		add_vesper_essence(amount)
	return true


func _on_add_blood_pressed() -> void:
	if _add_typed_amount(true) and is_instance_valid(audio):
		audio.play_ui_confirm()


func _on_add_essence_pressed() -> void:
	if _add_typed_amount(false) and is_instance_valid(audio):
		audio.play_ui_confirm()


func _on_menu_button_pressed() -> void:
	if is_instance_valid(audio):
		audio.play_ui_confirm()
	_open_character_menu()


# ---------------------------------------------------------------------------
# Hunter signal handlers
# ---------------------------------------------------------------------------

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


func _on_player_ultimate_started() -> void:
	if spawner != null:
		spawner.set_all_frozen(true)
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
	if spawner != null:
		spawner.set_all_frozen(false)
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


func _on_player_respawned() -> void:
	if spawner != null:
		spawner.set_all_frozen(false)
		spawner.on_player_respawned()
	if is_instance_valid(player):
		player.reset_ultimate()
		player.lock_target = null
	if is_instance_valid(hud):
		hud.flash_respawn()
	_sync_combat_hud()


# ---------------------------------------------------------------------------
# Clean shutdown
# ---------------------------------------------------------------------------

func _quit_clean(code: int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	if get_tree().paused:
		get_tree().paused = false
	if is_instance_valid(audio):
		audio.shutdown()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(code)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_clean(0)
