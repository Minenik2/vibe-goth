extends RefCounted
## Automated QA and screenshot director for "The Black Spiral".
##
## Run with:
##   godot --headless --path . res://assets/environments/ink_stair/ink_stair.tscn -- --inkstairtest
##   godot --path . res://assets/environments/ink_stair/ink_stair.tscn -- --inkstairshots=<dir>
##
## `--inkstairtest` walks the exported level, checks every gameplay hook the
## Blender build is contracted to provide (markers, collision, lights, enemies,
## checkpoint, menus, boss gating, ending) and probes the floor colliders at
## walkable points along the intended route. `--inkstairshots` drives the camera
## to a list of viewpoints and writes PNGs for visual QA.

const Data := preload("res://assets/environments/ink_stair/ink_stair_data.gd")
const SETTINGS_PATH := "user://game_settings.cfg"

var level: Node3D
var player: HunterPlayer
var hud: GameHUD
var passes := 0
var fails := 0
var _saved_psx := true


func _init(level_node: Node3D) -> void:
	level = level_node
	player = level.player
	hud = level.hud


# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------

func _check(cond: bool, label: String, detail: String = "") -> bool:
	if cond:
		passes += 1
		print("[PASS] ", label, ("  (" + detail + ")") if detail != "" else "")
	else:
		fails += 1
		print("[FAIL] ", label, ("  (" + detail + ")") if detail != "" else "")
	return cond


func _wait_frames(n: int) -> void:
	for i in range(n):
		await level.get_tree().physics_frame


func _ui_sound_count(audio_node, from_idx: int, suffix: String) -> int:
	var heard := 0
	for i in range(from_idx, audio_node.ui_play_log.size()):
		if str(audio_node.ui_play_log[i]).ends_with(suffix):
			heard += 1
	return heard


func _read_bytes(path: String) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedByteArray()
	return f.get_buffer(f.get_length())


func _restore_bytes(path: String, bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(bytes)


func _restore_settings(backup: PackedByteArray) -> void:
	_restore_bytes(SETTINGS_PATH, backup)
	GameSettings.reload_from_disk()
	GameSettings.psx_filter = _saved_psx
	if is_instance_valid(level.ps2):
		level.ps2.set_effect_enabled(_saved_psx)


# ---------------------------------------------------------------------------
# Headless test run
# ---------------------------------------------------------------------------

func run_test() -> void:
	print("=== The Black Spiral :: InkStair QA ===")
	_saved_psx = GameSettings.psx_filter
	var backup := _read_bytes(SETTINGS_PATH)
	await _wait_frames(4)

	await _test_structure()
	await _test_layout()
	await _test_lights()
	await _test_player_start()

	# Freeze every ghoul while probing floors so nothing wanders or attacks.
	level._set_all_enemies_frozen(true)
	await _test_floors()
	await _test_no_floor_reclaim()
	await _test_checkpoint_and_levelup()
	await _test_character_menu()
	await _test_psx_toggle()
	await _test_respawn_resets_enemies()
	await _test_boss_and_ending()
	await _test_methodology_and_gates()
	await _test_restart_binding()

	_restore_settings(backup)
	print("=== INKSTAIR QA: %d passed, %d failed ===" % [passes, fails])
	if fails == 0:
		print("=== INKSTAIR QA: ALL CHECKS PASSED ===")
	await level._quit_clean(0 if fails == 0 else 1)


# ---------------------------------------------------------------------------
# Structure: GLB contract, collision, markers, enemies, content tables
# ---------------------------------------------------------------------------

func _test_structure() -> void:
	print("-- structure --")
	var exp: Dictionary = Data.EXPECTED
	_check(level.glb_root != null, "level GLB instantiated")
	_check(level.markers.size() == int(exp["markers"]), "marker count",
		"%d / %d" % [level.markers.size(), int(exp["markers"])])
	for mn in ["MARKER_Start_Gate", "MARKER_End_Crown", "MARKER_Checkpoint_Dais",
			"MARKER_Gate_PosternW", "MARKER_Gate_PosternE", "MARKER_Gate_MarginSeal",
			"MARKER_Vantage_Loft"]:
		_check(level.markers.has(mn), "marker " + mn,
			str(level.markers.get(mn, Vector3.ZERO)))
	for en in ["MARKER_Enemy_Cloister_ghoul", "MARKER_Enemy_Maze_ghoul",
			"MARKER_Enemy_Scriptorium_ghoul", "MARKER_Enemy_Summit_boss"]:
		_check(level.markers.has(en), "marker " + en)

	# Collision bodies were rebuilt from COL_* trimeshes and the meshes retired.
	var want_col := int(exp["collision"])
	_check(level._collision_count == want_col, "collision bodies built",
		"%d / %d" % [level._collision_count, want_col])
	var col_root := level.get_node_or_null("Collision")
	var bodies := 0
	var shapes_ok := 0
	var layers_ok := 0
	if col_root != null:
		for c in col_root.get_children():
			if c is StaticBody3D and not c.is_queued_for_deletion():
				bodies += 1
				if c.collision_layer == 1 and c.collision_mask == 0:
					layers_ok += 1
				for cc in c.get_children():
					if cc is CollisionShape3D and cc.shape is ConcavePolygonShape3D:
						shapes_ok += 1
	_check(bodies == want_col, "StaticBody3D count", str(bodies))
	_check(layers_ok == want_col, "collision layer 1 / mask 0", str(layers_ok))
	_check(shapes_ok == want_col, "trimesh shapes", str(shapes_ok))
	var leftover := 0
	for nd in level.glb_root.find_children("COL_*", "", true, false):
		if not nd.is_queued_for_deletion():
			leftover += 1
	_check(leftover == 0, "COL_* nodes retired after build", str(leftover))

	# Spinners.
	var spins: Array = level.spinners
	_check(spins.size() == int(exp["spinners"]), "spinner nodes", str(spins.size()))
	var halo := 0
	var crown := 0
	var zero_speed := 0
	for sp in spins:
		if is_zero_approx(float(sp["speed"])):
			zero_speed += 1
		var nm := String(sp["node"].name)
		if nm.begins_with("SPIN_AtriumHalo"):
			halo += 1
		elif nm.begins_with("SPIN_SummitCrown"):
			crown += 1
	_check(halo == 3 and crown == 3, "spinner parts AtriumHalo 3 / SummitCrown 3",
		"%d / %d" % [halo, crown])
	_check(zero_speed == 0, "every spinner part has a nonzero speed", str(zero_speed))
	# Watch them turn for a few frames.
	var halo_node: Node3D = null
	var crown_node: Node3D = null
	for sp in spins:
		var nm2 := String(sp["node"].name)
		if halo_node == null and nm2.begins_with("SPIN_AtriumHalo"):
			halo_node = sp["node"]
		if crown_node == null and nm2.begins_with("SPIN_SummitCrown"):
			crown_node = sp["node"]
	if halo_node != null and crown_node != null:
		var h0 := halo_node.rotation.y
		var c0 := crown_node.rotation.y
		await _wait_frames(10)
		_check(halo_node.rotation.y > h0, "AtriumHalo turns (positive yaw)",
			"%.4f -> %.4f" % [h0, halo_node.rotation.y])
		_check(crown_node.rotation.y < c0, "SummitCrown turns (negative yaw)",
			"%.4f -> %.4f" % [c0, crown_node.rotation.y])
	else:
		_check(false, "spinner nodes resolvable")

	# Enemies.
	_check(level.ghouls.size() == int(exp["enemies"]), "ghoul roster",
		str(level.ghouls.size()))
	var linked := 0
	for g in level.ghouls:
		if g.player == player and is_instance_valid(g.fx_parent):
			linked += 1
	_check(linked == level.ghouls.size(), "every ghoul linked to player/fx", str(linked))
	_check(level.boss != null and is_instance_valid(level.boss), "boss present")
	if level.boss != null:
		_check(level.boss.display_name == "THE THORN WARDEN", "boss name",
			level.boss.display_name)
		_check(is_equal_approx(level.boss.max_hp, 330.0) and is_equal_approx(level.boss.hp, 330.0),
			"boss hp 330", "%.0f / %.0f" % [level.boss.hp, level.boss.max_hp])
		_check(level.boss.scale.x > 1.2, "boss scaled up", str(level.boss.scale))
		_check(is_equal_approx(level.boss.get_bar_ratio(), 1.0), "boss bar ratio 1.0")
	_check(is_instance_valid(player) and player.targets.size() == level.ghouls.size(),
		"lock-on targets mirror roster", str(player.targets.size()))
	# One ghoul type: every non-boss post reads res://resource/enemies/ghoul.tres
	# and shows a floating world-space hp bar; the boss reads thorn_warden.tres,
	# keeps the top-centre bar only and hides its world bar.
	var ghoul_stats := load(Data.GHOUL_STATS_PATH) as EnemyStats
	var boss_stats := load(Data.THORN_WARDEN_STATS_PATH) as EnemyStats
	_check(ghoul_stats != null and boss_stats != null, "enemy stat resources load",
		"ghoul=%s boss=%s" % [str(ghoul_stats), str(boss_stats)])
	var ghouls_ok := true
	var non_boss_count := 0
	for g in level.ghouls:
		if g.is_boss():
			if g.world_bar == null or g.world_bar.is_bar_visible():
				ghouls_ok = false
			continue
		non_boss_count += 1
		if ghoul_stats == null:
			ghouls_ok = false
			continue
		if g.display_name != ghoul_stats.display_name \
				or not is_equal_approx(g.max_hp, ghoul_stats.max_hp) \
				or not is_equal_approx(g.defense, ghoul_stats.def) \
				or not is_equal_approx(g.attack, ghoul_stats.attack) \
				or not is_equal_approx(g.heavy_attack, ghoul_stats.heavy_attack):
			ghouls_ok = false
		if g.world_bar == null or not g.world_bar.is_bar_visible():
			ghouls_ok = false
	_check(non_boss_count == 3, "three non-boss ghoul posts share one type", str(non_boss_count))
	_check(ghouls_ok, "all ghouls share the ghoul resource and show world hp bars")

	print("   markers: %d  ghouls: %d" % [level.markers.size(), level.ghouls.size()])


# ---------------------------------------------------------------------------
# Expanded route: opened walls, new rooms, clear doorways, no lore/secrets
# ---------------------------------------------------------------------------

func _test_layout() -> void:
	print("-- expanded layout --")
	# No lore lecterns or secret markers remain in the rebuilt GLB.
	var leftovers: Array = []
	for mn in level.markers.keys():
		if String(mn).begins_with("MARKER_Lore_") or String(mn).begins_with("MARKER_Secret_"):
			leftovers.append(String(mn))
	_check(leftovers.is_empty(), "no lore / secret markers remain", str(leftovers))

	# Collision bodies backing the new and opened-up spaces.
	var col_root := level.get_node_or_null("Collision")
	var col_names := {}
	if col_root != null:
		for c in col_root.get_children():
			col_names[String(c.name)] = true
	for want_col in ["COL_LandingChambers", "COL_LandingChamberWalls", "COL_LandingChamberProps",
			"COL_MazeEastAnnexFloor", "COL_MazeWalls", "COL_VestryFloors", "COL_VestryWalls",
			"COL_VestryProps", "COL_SummitApron", "COL_SummitFloor", "COL_SummitParapet",
			"COL_CloisterCourt", "COL_ScriptoriumAlcove", "COL_MazeAnnexFloor",
			"COL_PosternWFloor", "COL_PosternWWalls", "COL_PosternWGate",
			"COL_PosternEFloor", "COL_PosternEWalls", "COL_PosternEGate",
			"COL_LoftBridge", "COL_LoftBalcony", "COL_LoftRails", "COL_LoftProps",
			"COL_MarginSeal", "COL_MarginSealFrame",
			"COL_AtriumEastGateWall", "COL_ScriptoriumNorthPlatform"]:
		_check(col_names.has(want_col), "area collider present: " + want_col)

	# Light markers for the new rooms and the re-opened wings.
	for want_m in ["MARKER_Light_Moon_ChamberE_05", "MARKER_Light_Moon_ChamberW_04",
			"MARKER_Light_Moon_MazeEast_13", "MARKER_Light_Moon_MazeAnnex_12",
			"MARKER_Light_Moon_VestryE_11", "MARKER_Light_Moon_VestryW_09",
			"MARKER_Light_Lantern_ScriptAlcove_28",
			"MARKER_Light_Lantern_Postern_51", "MARKER_Light_Lantern_Postern_54",
			"MARKER_Light_Lantern_Loft_55", "MARKER_Light_Lantern_Loft_56",
			"MARKER_Light_Lantern_Seal_57", "MARKER_Light_Lantern_Seal_58",
			"MARKER_Light_Moon_Loft_18", "MARKER_Light_Moon_Seal_19"]:
		_check(level.markers.has(want_m), "marker " + want_m)

	# Doorways and the summit mouth must be clear of static geometry.
	var space := level.get_viewport().world_3d.direct_space_state
	var sph := SphereShape3D.new()
	sph.radius = 0.40
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.collision_mask = 1
	var doors := [
		["landing corridor west chamber door", Vector3(-2.45, 15.4, -14.9)],
		["landing corridor east chamber door", Vector3(2.45, 15.4, -14.9)],
		["west chamber maze door", Vector3(-7.45, 15.4, -18.3)],
		["east chamber maze door", Vector3(4.95, 15.4, -18.3)],
		["east annex south door", Vector3(10.375, 15.4, -23.65)],
		["east annex north door", Vector3(10.375, 15.4, -29.95)],
		["west vestry door", Vector3(-34.0, 0.9, 19.0)],
		["east vestry door", Vector3(34.0, 0.9, 19.0)],
		["cloister court doorway", Vector3(-35.29, 0.9, 34.0)],
		["scriptorium alcove mouth", Vector3(40.5, 0.9, 30.9)],
		["summit mouth centre", Vector3(0.0, 27.9, -56.95)],
		["summit mouth east", Vector3(2.5, 27.9, -56.95)],
		["summit mouth west", Vector3(-2.5, 27.9, -56.95)],
		["west postern hub mouth", Vector3(-9.0, 1.0, 44.6)],
		["east postern hub mouth", Vector3(9.0, 1.0, 44.6)],
		["loft bridge mouth at gallery rim", Vector3(-1.15, 15.4, 22.45)],
		["loft balcony interior", Vector3(0.0, 15.4, 28.75)],
		["scriptorium north doorway", Vector3(31.0, 1.0, 28.1)],
	]
	var blocked: Array = []
	for d in doors:
		q.transform = Transform3D(Basis(), d[1])
		var hits := space.intersect_shape(q, 4)
		if not hits.is_empty():
			var names: Array = []
			for h in hits:
				var c = h.get("collider")
				if c != null and not names.has(String(c.name)):
					names.append(String(c.name))
			blocked.append("%s -> %s" % [String(d[0]), str(names)])
	_check(blocked.is_empty(), "all %d opened doorways are clear" % doors.size(), str(blocked))

	# The hand-placed wall must seal the Atrium's east gateway all the way up
	# (Godot x 18.41, z 5.00..11.06, y -0.44..20.94) with its own collider.
	var wall_probes := [
		Vector3(18.41, 1.0, 8.03), Vector3(18.41, 15.0, 8.03),
		Vector3(18.41, 1.0, 5.45), Vector3(18.41, 1.0, 10.60),
	]
	var wall_hits := 0
	for wp in wall_probes:
		if not _hits_collider(wp, "COL_AtriumEastGateWall", 0.65):
			wall_hits += 1
	_check(wall_hits == 0, "east-gateway wall collider blocks the closed east gate",
		"%d / %d probes" % [wall_probes.size() - wall_hits, wall_probes.size()])


# ---------------------------------------------------------------------------
# Lights, environment, post-processing
# ---------------------------------------------------------------------------

func _test_lights() -> void:
	print("-- lights & environment --")
	var exp: Dictionary = Data.EXPECTED
	var kinds: Dictionary = {}
	var unparented := 0
	var shadowed := 0
	for e in level.lights:
		var k := String(e["kind"])
		kinds[k] = int(kinds.get(k, 0)) + 1
		var n: OmniLight3D = e["node"]
		if not n.is_inside_tree():
			unparented += 1
		if n.shadow_enabled:
			shadowed += 1
	_check(level.lights.size() == int(exp["lights"]), "light nodes",
		"%d / %d" % [level.lights.size(), int(exp["lights"])])
	var want: Dictionary = exp["light_kinds"]
	var kinds_ok := true
	for k in want.keys():
		if int(kinds.get(k, -1)) != int(want[k]):
			kinds_ok = false
	_check(kinds_ok, "light kinds", str(kinds))
	_check(unparented == 0, "all omni lights parented to the level", str(unparented))
	_check(shadowed == 0, "omni lights cast no shadows (GL budget)", str(shadowed))

	# Budget: at most LIGHT_BUDGET enabled, driven by the hunter's position.
	level._select_lights()
	var vis := 0
	for e in level.lights:
		if (e["node"] as OmniLight3D).visible:
			vis += 1
	var budget := mini(level.LIGHT_BUDGET, level.lights.size())
	_check(vis == budget, "nearest-light budget respected", "%d / %d" % [vis, budget])
	player.teleport(level.marker_pos("MARKER_End_Crown"), 0.0, -0.2)
	level._select_lights()
	var vis2 := 0
	var farthest_vis := 0.0
	var nearest_hidden := 99999.0
	var origin := player.global_position + Vector3(0.0, 1.4, 0.0)
	for e in level.lights:
		var ln: OmniLight3D = e["node"]
		var d := origin.distance_to(ln.global_position)
		if ln.visible:
			vis2 += 1
			farthest_vis = maxf(farthest_vis, d)
		else:
			nearest_hidden = minf(nearest_hidden, d)
	_check(vis2 == budget and farthest_vis <= nearest_hidden + 0.001,
		"light selection follows the hunter to the summit (nearest %d kept)" % budget,
		"%d visible, farthest %.1f m / nearest hidden %.1f m" % [vis2, farthest_vis, nearest_hidden])
	player.teleport(level.marker_pos("MARKER_Start_Gate"), 0.0, -0.2)
	await _wait_frames(4)

	# Flicker only touches visible flickering lights.
	level.elapsed = 1.37
	level._update_light_flicker()
	var energies_ok := true
	for e in level.lights:
		var ln2: OmniLight3D = e["node"]
		if not ln2.visible:
			continue
		var base := float(e["energy"])
		var fl := float(e["flicker"])
		if ln2.light_energy < base * (1.0 - fl - 0.001) or ln2.light_energy > base * (1.0 + fl + 0.001):
			energies_ok = false
	_check(energies_ok, "flicker wobble stays inside its amplitude")

	_check(level.moon_light != null and level.moon_light is DirectionalLight3D
		and level.moon_light.shadow_enabled and level.moon_light.light_energy > 0.0,
		"moon key light with shadows")
	_check(level.world_env != null and level.world_env.environment != null, "WorldEnvironment present")
	if level.world_env != null and level.world_env.environment != null:
		var env: Environment = level.world_env.environment
		_check(env.tonemap_mode == Environment.TONE_MAPPER_ACES, "ACES tonemap")
		_check(env.glow_enabled and env.glow_hdr_threshold <= 1.0, "HDR glow on emissives")
		_check(env.fog_enabled and env.fog_density > 0.0, "ink-haze fog")
		_check(env.adjustment_enabled, "colour adjustment pass")
	_check(level.ps2 != null and level.ps2 is PS2Post, "PS2 post-process layer present")
	_check(level.audio != null and level.audio is GameAudio, "audio director present")
	_check(level.rest_menu != null and level.character_menu != null, "menus present")


# ---------------------------------------------------------------------------
# Start state
# ---------------------------------------------------------------------------

func _test_player_start() -> void:
	print("-- start state --")
	var start: Vector3 = level.marker_pos("MARKER_Start_Gate")
	await _wait_frames(24)
	_check(player.global_position.distance_to(start) < 1.0, "player stands at MARKER_Start_Gate",
		str(player.global_position))
	_check(player.hp > 0.0 and is_equal_approx(player.hp, player.max_hp),
		"player starts at full vitality", "%.0f / %.0f" % [player.hp, player.max_hp])
	_check(player.input_locked == false, "player control enabled at boot")
	_check(player.targets.size() == level.ghouls.size() and player.targets is Array,
		"targets is an untyped copy of the roster")
	_check(hud.objective_root != null and not hud.objective_root.visible, "relic tracker hidden")
	_check(hud.quest_root != null and not hud.quest_root.visible, "campaign quest tracker hidden")
	_check(hud.progress_label != null and hud.progress_label.visible, "soul level / blood readout shown")
	_check(hud.progress_label.text == "LEVEL 1   ·   BLOOD 0", "progress readout at boot",
		hud.progress_label.text)
	_check(level.level == 1 and level.blood == 0, "level 1 / 0 blood")
	_check(not level.rest_menu_open and not level.final_ending,
		"no overlay open at boot")
	_check(hud.vitality_value != null and int(hud.vitality_value.text) == int(ceil(player.hp)),
		"vitality readout mirrors player hp", hud.vitality_value.text)


# ---------------------------------------------------------------------------
# Floor probes: every walkable zone in the route
# ---------------------------------------------------------------------------

## [label, Vector3(x, expected_floor_y, z)] in Godot coordinates.
func _floor_probes() -> Array:
	return [
		# -- ground floor: narthex, hub, threshold, corridors, wings, loops --
		["narthex start", Vector3(0.0, 0.0, 55.4)],
		["narthex gate", Vector3(0.0, 0.0, 49.0)],
		["hub inner south", Vector3(0.0, 0.0, 41.0)],
		["hub inner north", Vector3(0.0, 0.0, 34.2)],
		["hub inner east", Vector3(3.4, 0.0, 37.6)],
		["hub outer ring", Vector3(0.0, 0.0, 28.3)],
		["threshold hub-atrium", Vector3(0.0, 0.0, 26.5)],
		["west corridor", Vector3(-15.0, 0.0, 37.6)],
		["cloister ring east", Vector3(-23.2, 0.0, 37.6)],
		["cloister ring south", Vector3(-31.0, 0.0, 46.6)],
		["cloister ring north", Vector3(-31.0, 0.0, 28.6)],
		["cloister inner court", Vector3(-32.37, 0.0, 41.36)],
		["cloister court corner", Vector3(-32.92, 0.0, 35.99)],
		["cloister court doorway", Vector3(-34.83, 0.0, 34.39)],
		["west loop vertical", Vector3(-31.0, 0.0, 15.0)],
		["west loop connector", Vector3(-25.0, 0.0, 8.0)],
		["west vestry doorway", Vector3(-34.0, 0.0, 19.0)],
		["west vestry floor", Vector3(-37.1, 0.0, 19.5)],
		["east corridor", Vector3(15.0, 0.0, 37.6)],
		["scriptorium west door", Vector3(23.0, 0.0, 37.6)],
		["scriptorium nave", Vector3(28.0, 0.0, 37.6)],
		["scriptorium north door", Vector3(31.0, 0.0, 29.0)],
		["scriptorium north doorway", Vector3(31.0, 0.0, 28.1)],
		["scriptorium north platform", Vector3(31.0, 0.0, 27.6)],
		["scriptorium reading alcove", Vector3(43.0, 0.0, 30.5)],
		["scriptorium alcove doorway", Vector3(40.9, 0.0, 30.9)],
		["east loop top", Vector3(31.0, 0.0, 24.0)],
		["east loop vertical", Vector3(31.0, 0.0, 15.0)],
		["east loop connector", Vector3(25.0, 0.0, 8.0)],
		["east vestry doorway", Vector3(34.0, 0.0, 19.0)],
		["east vestry floor", Vector3(37.1, 0.0, 19.5)],
		# -- atrium ground: ring, bridges, dais --
		["atrium ring south", Vector3(0.0, 0.0, 23.5)],
		["atrium ring south-west", Vector3(-5.66, 0.0, 13.66)],
		["atrium ring north", Vector3(0.0, 0.0, -9.5)],
		["atrium east bridge", Vector3(5.5, 0.0, 8.0)],
		["atrium west bridge", Vector3(-5.5, 0.0, 8.0)],
		["atrium north bridge", Vector3(0.0, 0.0, 2.5)],
		["atrium south bridge", Vector3(0.0, 0.0, 13.5)],
		["atrium dais", Vector3(0.0, 0.0, 6.6)],
		["atrium dais east", Vector3(4.04, 0.0, 6.53)],
		# -- twin spiral stairs --
		["inner stair a-75", Vector3(3.132, 1.208, 19.687)],
		["inner stair a-45", Vector3(8.556, 3.625, 16.556)],
		["inner stair a-15", Vector3(11.688, 6.042, 11.132)],
		["inner stair a0", Vector3(12.1, 7.25, 8.0)],
		["inner stair a20", Vector3(11.37, 8.861, 3.862)],
		["inner stair a45", Vector3(8.556, 10.875, -0.556)],
		["inner stair a70", Vector3(4.138, 12.889, -3.37)],
		["inner stair a85", Vector3(1.055, 14.097, -4.054)],
		["outer stair a10", Vector3(15.855, 0.392, 5.204)],
		["outer stair a-15", Vector3(15.551, 2.351, 12.167)],
		["outer stair a-45", Vector3(11.384, 4.703, 19.384)],
		["outer stair a-75", Vector3(4.167, 7.054, 23.551)],
		["outer stair a-105", Vector3(-4.167, 9.405, 23.551)],
		["outer stair a-135", Vector3(-11.384, 11.757, 19.384)],
		["outer stair a-160", Vector3(-15.13, 13.716, 13.506)],
		["outer stair landing", Vector3(-16.0, 14.5, 9.4)],
		# -- upper gallery and north landing --
		["gallery a110", Vector3(-4.17, 14.5, -3.46)],
		["gallery a140", Vector3(-9.35, 14.5, 0.16)],
		["gallery a170", Vector3(-12.02, 14.5, 5.88)],
		["gallery a200", Vector3(-11.46, 14.5, 12.17)],
		["gallery a230", Vector3(-7.84, 14.5, 17.35)],
		["gallery a260", Vector3(-2.12, 14.5, 19.88)],
		["gallery landing junction", Vector3(-14.15, 14.5, 9.24)],
		["landing corridor entry", Vector3(0.0, 14.5, -10.3)],
		["landing corridor", Vector3(0.0, 14.5, -12.0)],
		["landing corridor north", Vector3(0.0, 14.5, -16.5)],
		["landing west chamber door", Vector3(-2.45, 14.5, -14.9)],
		["landing west chamber", Vector3(-5.7, 14.5, -15.1)],
		["landing west chamber to maze", Vector3(-7.45, 14.5, -18.2)],
		["landing east chamber door", Vector3(2.45, 14.5, -14.9)],
		["landing east chamber", Vector3(5.7, 14.5, -15.1)],
		["landing east chamber to maze", Vector3(4.95, 14.5, -18.2)],
		# -- methodology layer: shortcut posterns (hub side of the closed gates) --
		["west postern floor", Vector3(-15.0, 0.0, 44.6)],
		["east postern floor", Vector3(14.0, 0.0, 44.6)],
		# -- Scribe's Loft (skybridge + vantage balcony over the hub) --
		["loft bridge", Vector3(-1.15, 14.5, 24.6)],
		["loft balcony", Vector3(0.0, 14.5, 28.75)],
		# -- hall of the long margin (maze) + annex --
		["maze south mouth", Vector3(0.0, 14.5, -18.8)],
		["maze cell 2,0", Vector3(0.0, 14.5, -20.025)],
		["maze cell 3,0", Vector3(4.15, 14.5, -20.025)],
		["maze cell 4,0", Vector3(7.3, 14.5, -19.3)],
		["maze cell 4,1", Vector3(8.3, 14.5, -23.475)],
		["maze cell 2,1", Vector3(0.0, 14.5, -23.475)],
		["maze cell 3,1", Vector3(4.15, 14.5, -23.475)],
		["maze cell 0,0", Vector3(-8.3, 14.5, -20.025)],
		["maze cell 0,1", Vector3(-8.3, 14.5, -23.475)],
		["maze cell 4,2", Vector3(8.3, 14.5, -26.925)],
		["maze cell 2,2", Vector3(0.0, 14.5, -26.925)],
		["maze cell 1,2", Vector3(-4.15, 14.5, -26.925)],
		["maze cell 2,3", Vector3(0.0, 14.5, -30.375)],
		["maze cell 3,3", Vector3(4.15, 14.5, -30.375)],
		["maze north mouth", Vector3(0.0, 14.5, -31.8)],
		["maze west annex floor", Vector3(-14.3, 14.5, -20.775)],
		["east annex door low", Vector3(10.7, 14.5, -23.65)],
		["east annex south", Vector3(14.2, 14.5, -21.0)],
		["east annex centre", Vector3(14.19, 14.5, -25.2)],
		["east annex north", Vector3(14.2, 14.5, -29.4)],
		["east annex door high", Vector3(10.7, 14.5, -29.95)],
		# -- grand stair and summit --
		["grand stair landing", Vector3(0.0, 14.5, -33.2)],
		["grand stair low", Vector3(0.0, 15.558, -36.1)],
		["grand stair quarter", Vector3(0.0, 17.73, -40.0)],
		["grand stair mid", Vector3(0.0, 20.735, -45.4)],
		["grand stair upper", Vector3(0.0, 23.30, -50.0)],
		["grand stair high", Vector3(0.0, 25.52, -54.0)],
		["grand stair top", Vector3(0.0, 26.63, -56.0)],
		["summit threshold", Vector3(0.0, 27.0, -57.2)],
		["summit apron east", Vector3(2.4, 27.0, -57.1)],
		["summit apron west", Vector3(-2.4, 27.0, -57.1)],
		["summit throne side", Vector3(0.0, 27.0, -63.5)],
		["summit east", Vector3(7.0, 27.0, -68.25)],
		["summit crown marker", Vector3(0.0, 27.0, -73.6)],
		["summit altar approach", Vector3(0.0, 27.0, -74.0)],
	]


func _test_floors() -> void:
	print("-- floor probes --")
	var probes := _floor_probes()
	var bad := 0
	var worst := 0.0
	for probe in probes:
		var pos: Vector3 = probe[1]
		var expected := pos.y
		var label := String(probe[0])
		player.teleport(Vector3(pos.x, expected + 0.45, pos.z), 0.0, -0.20)
		await _wait_frames(40)
		var dy := player.global_position.y - expected
		var dxz := Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length()
		var ok := absf(dy) < 0.22 and dxz < 0.40
		worst = maxf(worst, absf(dy))
		if not ok:
			bad += 1
			_check(false, "floor: " + label, "y=%.3f want %.3f (dy %+.3f), drift %.2f m" % [
				player.global_position.y, expected, dy, dxz])
	_check(bad == 0, "all %d floor probes land on their collider" % probes.size(),
		"%d failed, worst |dy| %.3f m" % [bad, worst])
	# Return to the start.
	player.teleport(level.marker_pos("MARKER_Start_Gate") + Vector3(0, 0.05, 0.0), 0.0, -0.20)
	await _wait_frames(30)


func _test_no_floor_reclaim() -> void:
	print("-- void fall --")
	var start: Vector3 = level.marker_pos("MARKER_Start_Gate")
	# Over the atrium abyss at 45 degrees (between the four cardinal bridges):
	# there is no floor, so the hunter must drop.
	var abyss := Vector3(3.889, 0.45, 11.889)
	player.teleport(abyss, 0.0, -0.2)
	# Reclaim to the start gate so the second half of the check is stable.
	player.safe_position = Vector3(start.x, 0.15, start.z)
	await _wait_frames(30)
	var drop := abyss.y - player.global_position.y
	_check(drop > 1.2, "atrium abyss has no floor (hunter drops)", "drop %.2f m in 0.5 s" % drop)
	# Fall reclaim: y < -2.3 triggers respawn() to safe_position + 0.35, and the
	# respawn signal resets every living enemy. Wait for the recall + landing.
	await _wait_frames(80)
	_check(player.is_on_floor() and player.global_position.distance_to(start) < 1.0,
		"fall reclaim returns the hunter to safe ground",
		"pos %s hp %.0f" % [str(player.global_position), player.hp])
	_check(player.hp > 0.0 and is_equal_approx(player.hp, player.max_hp),
		"hunter survives the reclaim at full vitality", "hp %.0f" % player.hp)
	# The respawn handler released the freeze; restore it for the next checks.
	level._set_all_enemies_frozen(true)
	await _wait_frames(20)


# ---------------------------------------------------------------------------
# Checkpoint dais: rest, heal, respawn point, levelling
# ---------------------------------------------------------------------------

func _test_checkpoint_and_levelup() -> void:
	print("-- checkpoint & levelling --")
	var cp: Vector3 = level.marker_pos("MARKER_Checkpoint_Dais")
	player.teleport(Vector3(0.0, 0.45, 6.6), 0.0, -0.20)
	await _wait_frames(30)
	_check(level._near_checkpoint(), "checkpoint marker is inside interact range from the dais",
		str(player.global_position))
	level._update_interact_prompt()
	_check(hud._interact_show and hud._interact_text.begins_with(level._binding_hint("interact"))
		and hud._interact_text.contains("VIGIL CANDLE"),
		"interact prompt names the vigil candle", hud._interact_text)

	player.hp = 31.0
	player.health_changed.emit(player.hp, player.max_hp)
	level._open_checkpoint_menu()
	_check(level.rest_menu_open and level.rest_menu.is_open(), "checkpoint menu opens")
	_check(hud.felled_label.text == Data.RESTED_NOTE, "rest note shown", hud.felled_label.text)
	_check(is_equal_approx(player.hp, player.max_hp), "rest restores full vitality",
		"%.0f / %.0f" % [player.hp, player.max_hp])
	_check(player.safe_position.distance_to(cp) < 0.001,
		"checkpoint becomes the respawn point", str(player.safe_position))
	_check(player.input_locked, "control locked while resting")
	_check(level.rest_menu._blood_name_label.text == "Blood Held"
		and level.rest_menu._cost_name_label.text == "Blood Needed",
		"upgrade menu labels read Blood Held / Blood Needed",
		"%s / %s" % [level.rest_menu._blood_name_label.text, level.rest_menu._cost_name_label.text])
	_check(level.rest_menu._base_rows["hp"]["name"].text == "HP"
		and level.rest_menu._base_rows["atk"]["name"].text == "ATK"
		and level.rest_menu._base_rows["def"]["name"].text == "DEF"
		and level.rest_menu._base_rows["break"]["name"].text == "Break Efficiency",
		"upgrade menu Base Stats lists HP / ATK / DEF / Break Efficiency")
	_check(level.rest_menu._rows.size() == 3, "upgrade menu lists three attributes",
		str(level.rest_menu._rows.size()))
	level.rest_menu.close(false)
	await _wait_frames(2)
	_check(not level.rest_menu_open and not level.rest_menu.is_open(),
		"checkpoint menu closes and reports back")
	_check(not player.input_locked, "control restored after resting")

	# Levelling: queue multiple points with the row chevrons before Confirm,
	# preview the escalating total, and commit every queued point at once.
	level.blood = 120
	level._refresh_progress_hud()
	var atk0: float = player.stats.atk
	var def0: float = player.stats.def
	var mhp0: float = player.max_hp
	var res_ps := PlayerStats.load_base()
	var base_hp_txt := "%d" % roundi(res_ps.hp)
	var base_atk_txt := "%d" % roundi(res_ps.atk)
	var base_atk_plus1 := "%d" % roundi(res_ps.atk + 1.0)
	var base_atk_plus2 := "%d" % roundi(res_ps.atk + 2.0)
	var base_hp_plus5 := "%d" % roundi(res_ps.hp + 5.0)
	_check(is_equal_approx(player.stats.base_atk, res_ps.base_atk)
		and is_equal_approx(player.stats.base_hp, res_ps.base_hp)
		and is_equal_approx(atk0, res_ps.atk)
		and is_equal_approx(mhp0, res_ps.hp),
		"hunter base stats mirror resource/player.tres",
		"atk %.1f/%.1f hp %.1f/%.1f" % [player.stats.base_atk, res_ps.base_atk, player.stats.base_hp, res_ps.base_hp])
	level._open_checkpoint_menu()
	_check(level.rest_menu_open, "checkpoint menu reopens for levelling")
	_check(level._level_up_cost() == 45, "first offering costs 45", str(level._level_up_cost()))
	_check(level.rest_menu._hp_label.text == base_hp_txt and level.rest_menu._atk_label.text == base_atk_txt
		and level.rest_menu._def_label.text == "0" and level.rest_menu._break_label.text == "10",
		"base stats show HP %s / ATK %s / DEF 0 / Break Efficiency 10" % [base_hp_txt, base_atk_txt],
		"%s / %s / %s / %s" % [level.rest_menu._hp_label.text, level.rest_menu._atk_label.text, level.rest_menu._def_label.text, level.rest_menu._break_label.text])
	_check(is_equal_approx(player.stats.break_efficiency, 10.0),
		"Break Efficiency starts at 10", "%.1f" % player.stats.break_efficiency)
	_check(level.rest_menu._level_preview.text == "1" and level.rest_menu._blood_preview.text == "120"
		and level.rest_menu._cost_label.text == "45" and level.rest_menu._offer_btn.disabled,
		"no queued points leaves previews unchanged and Confirm disabled",
		"level %s blood %s cost %s disabled %s" % [
			level.rest_menu._level_preview.text, level.rest_menu._blood_preview.text,
			level.rest_menu._cost_label.text, str(level.rest_menu._offer_btn.disabled)])

	# One STR point via the right chevron: +1 STR / +1 ATK, level 1 -> 2,
	# blood 120 -> 75, and the boosted attribute / ATK turn blue. Queueing a
	# point plays clock_tick.ogg on its own flat non-positional voice.
	level.rest_menu._select(0)
	var tick_mark: int = level.audio.ui_play_log.size()
	level.rest_menu._rows[0]["chev_r"].pressed.emit()
	_check(level.rest_menu._atk_preview.text == base_atk_plus1 and level.rest_menu._rows[0]["preview"].text == "11"
		and level.rest_menu._level_preview.text == "2" and level.rest_menu._blood_preview.text == "75"
		and level.rest_menu._cost_label.text == "65" and not level.rest_menu._offer_btn.disabled,
		"queued STR previews +1 ATK / level 2 / 75 blood / next Blood Needed 65",
		"%s / %s / level %s / blood %s / cost %s" % [
			level.rest_menu._atk_preview.text, level.rest_menu._rows[0]["preview"].text,
			level.rest_menu._level_preview.text, level.rest_menu._blood_preview.text,
			level.rest_menu._cost_label.text])
	var tick_voice: AudioStreamPlayer = level.audio._clock_tick_voice
	_check(_ui_sound_count(level.audio, tick_mark, "clock_tick.ogg") == 1
		and tick_voice != null and tick_voice.playing
		and tick_voice.stream == GameAudio.SFX_CLOCK_TICK
		and absf(tick_voice.volume_db - GameAudio.CLOCK_TICK_DB) < 0.001
		and is_equal_approx(tick_voice.pitch_scale, 1.0),
		"allocating a point plays clock_tick.ogg on the clock-tick voice",
		"heard %d" % _ui_sound_count(level.audio, tick_mark, "clock_tick.ogg"))
	_check(level.rest_menu._rows[0]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE
		and level.rest_menu._base_rows["atk"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE
		and level.rest_menu._base_rows["hp"]["preview"].get_theme_color("font_color") != CheckpointMenu.C_BLUE
		and level.rest_menu._base_rows["def"]["preview"].get_theme_color("font_color") != CheckpointMenu.C_BLUE,
		"queued STR highlights the attribute and increased ATK blue")
	# Second STR point via the right chevron: escalating cost 45 + 65 = 110.
	tick_mark = level.audio.ui_play_log.size()
	level.rest_menu._rows[0]["chev_r"].pressed.emit()
	_check(level.rest_menu._rows[0]["preview"].text == "12" and level.rest_menu._atk_preview.text == base_atk_plus2
		and level.rest_menu._level_preview.text == "3" and level.rest_menu._blood_preview.text == "10"
		and level.rest_menu._cost_label.text == "85",
		"second queued STR point previews STR 12 / ATK %s / level 3 / 10 blood / next Blood Needed 85" % base_atk_plus2,
		"%s / %s / level %s / blood %s / cost %s" % [
			level.rest_menu._rows[0]["preview"].text, level.rest_menu._atk_preview.text,
			level.rest_menu._level_preview.text, level.rest_menu._blood_preview.text,
			level.rest_menu._cost_label.text])
	_check(_ui_sound_count(level.audio, tick_mark, "clock_tick.ogg") == 1,
		"each extra allocated point ticks again")
	# Left chevron removes one queued point again.
	tick_mark = level.audio.ui_play_log.size()
	level.rest_menu._rows[0]["chev_l"].pressed.emit()
	_check(level.rest_menu._rows[0]["preview"].text == "11" and level.rest_menu._atk_preview.text == base_atk_plus1
		and level.rest_menu._level_preview.text == "2" and level.rest_menu._cost_label.text == "65",
		"left chevron removes one queued STR point (Blood Needed returns to 65)")
	_check(_ui_sound_count(level.audio, tick_mark, "clock_tick.ogg") == 1,
		"removing a queued point also plays clock_tick.ogg")
	# Queue CON as a second attribute (total cost still 110): CON previews
	# +5 HP / +1 DEF while ATK keeps its +1 from STR.
	level.rest_menu._select(2)
	level.rest_menu._rows[2]["chev_r"].pressed.emit()
	_check(level.rest_menu._hp_preview.text == base_hp_plus5 and level.rest_menu._def_preview.text == "1"
		and level.rest_menu._atk_preview.text == base_atk_plus1 and level.rest_menu._rows[2]["preview"].text == "11"
		and level.rest_menu._level_preview.text == "3" and level.rest_menu._blood_preview.text == "10"
		and level.rest_menu._cost_label.text == "85",
		"CON + STR previews HP %s / DEF 1 / ATK %s / level 3 / next Blood Needed 85" % [base_hp_plus5, base_atk_plus1],
		"%s / %s / %s / level %s / blood %s / cost %s" % [
			level.rest_menu._hp_preview.text, level.rest_menu._def_preview.text,
			level.rest_menu._atk_preview.text, level.rest_menu._level_preview.text,
			level.rest_menu._blood_preview.text, level.rest_menu._cost_label.text])
	_check(level.rest_menu._base_rows["hp"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE
		and level.rest_menu._base_rows["def"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE
		and level.rest_menu._base_rows["atk"]["preview"].get_theme_color("font_color") == CheckpointMenu.C_BLUE,
		"STR + CON highlight HP / ATK / DEF blue")
	_check(level.rest_menu._rows[0]["name"].get_theme_color("font_color") == CheckpointMenu.C_BLUE
		and level.rest_menu._rows[2]["name"].get_theme_color("font_color") == CheckpointMenu.C_BLUE,
		"both queued attribute rows stay blue while unselected")
	_check((level.rest_menu._rows[0]["panel"].get_theme_stylebox("panel") as StyleBoxFlat).bg_color == CheckpointMenu.C_BLUE_BG
		and (level.rest_menu._rows[2]["panel"].get_theme_stylebox("panel") as StyleBoxFlat).bg_color == CheckpointMenu.C_BLUE_BG_SELECTED,
		"queued rows use blue panel backgrounds (selected brighter)")
	# A third point (Erosion) would cost 45 + 65 + 85 = 195 > 120 blood: refused
	# silently (no tick for a refused allocation).
	level.rest_menu._select(1)
	tick_mark = level.audio.ui_play_log.size()
	level.rest_menu._add_point(1)
	_check(level.rest_menu._pending_total() == 2 and level.rest_menu._pending_of("erosion") == 0
		and level.rest_menu._cost_label.text == "85" and level.rest_menu._blood_preview.text == "10"
		and level.rest_menu._rows[1]["preview"].text == "10",
		"unaffordable third point is refused",
		"pending %d erosion %d cost %s blood %s" % [
			level.rest_menu._pending_total(), level.rest_menu._pending_of("erosion"),
			level.rest_menu._cost_label.text, level.rest_menu._blood_preview.text])
	_check(_ui_sound_count(level.audio, tick_mark, "clock_tick.ogg") == 0,
		"a refused allocation stays silent")
	# Confirm commits every queued point: STR +1 and CON +1, level 1 -> 3,
	# blood 120 -> 10 (45 + 65), next offering 85, and one clock tick for the spend.
	tick_mark = level.audio.ui_play_log.size()
	level.rest_menu._request_level_up()
	_check(_ui_sound_count(level.audio, tick_mark, "clock_tick.ogg") == 1
		and level.audio._clock_tick_voice.playing,
		"Confirming / spending queued points plays clock_tick.ogg",
		"heard %d" % _ui_sound_count(level.audio, tick_mark, "clock_tick.ogg"))
	_check(level.level == 3 and int(level.stats["str"]) == 11 and int(level.stats["con"]) == 11
		and int(level.stats["erosion"]) == 10,
		"Confirm committed STR +1 and CON +1 at soul level 3",
		"level %d str %d erosion %d con %d" % [
			level.level, int(level.stats["str"]), int(level.stats["erosion"]), int(level.stats["con"])])
	_check(level.blood == 10, "Confirm deducted the escalating total (110)", str(level.blood))
	_check(is_equal_approx(player.stats.atk, atk0 + 1.0), "ATK rises by 1 per STR",
		"%.1f -> %.1f" % [atk0, player.stats.atk])
	_check(is_equal_approx(player.max_hp, mhp0 + 5.0), "HP rises by 5 per CON",
		"%.1f -> %.1f" % [mhp0, player.max_hp])
	_check(is_equal_approx(player.stats.def, def0 + 1.0), "DEF rises by 1 per CON",
		"%.1f -> %.1f" % [def0, player.stats.def])
	_check(is_equal_approx(player.stats.break_efficiency, 10.0)
		and level.rest_menu._break_label.text == "10",
		"STR + CON leave Break Efficiency at 10",
		"%.1f / %s" % [player.stats.break_efficiency, level.rest_menu._break_label.text])
	_check(level._level_up_cost() == 85, "third offering costs 85", str(level._level_up_cost()))
	_check(level.rest_menu._pending_total() == 0 and level.rest_menu._level_preview.text == "3"
		and level.rest_menu._blood_preview.text == "10" and level.rest_menu._cost_label.text == "85"
		and level.rest_menu._offer_btn.disabled,
		"Confirm clears the queue and refreshes the ledger",
		"pending %d level %s blood %s cost %s disabled %s" % [
			level.rest_menu._pending_total(), level.rest_menu._level_preview.text,
			level.rest_menu._blood_preview.text, level.rest_menu._cost_label.text,
			str(level.rest_menu._offer_btn.disabled)])
	_check(level.rest_menu._rows[0]["preview"].get_theme_color("font_color") != CheckpointMenu.C_BLUE
		and level.rest_menu._base_rows["atk"]["preview"].get_theme_color("font_color") != CheckpointMenu.C_BLUE,
		"blue highlights clear after Confirm")
	_check(hud.progress_label.text.contains("LEVEL 3") and hud.progress_label.text.contains("BLOOD 10"),
		"progress readout updates", hud.progress_label.text)

	level.blood = 10
	level.rest_menu.level_up_requested.emit("erosion")
	_check(level.level == 3 and int(level.stats["erosion"]) == 10 and level.blood == 10,
		"levelling refused when blood is short", "level %d erosion %d blood %d" % [
			level.level, int(level.stats["erosion"]), level.blood])
	level.blood = 75
	level._refresh_progress_hud()
	_check(level.rest_menu._finish_btn != null and level.rest_menu._finish_btn.text == "Finish"
		and not level.rest_menu._finish_btn.disabled,
		"Finish button is present and enabled")
	_check(level.rest_menu._finish_btn.get_parent() == level.rest_menu._offer_btn.get_parent()
		and level.rest_menu._finish_btn.get_index() == level.rest_menu._offer_btn.get_index() + 1,
		"Finish is placed next to Confirm")
	level.rest_menu._finish_btn.pressed.emit()
	await _wait_frames(2)
	_check(not level.rest_menu_open and not level.rest_menu.is_open() and not player.input_locked,
		"Finish button closes the checkpoint menu and returns control")
	_check(level.blood == 75 and level.level == 3, "blood / level state consistent",
		"level %d blood %d" % [level.level, level.blood])


# ---------------------------------------------------------------------------
# Character menu (pauses the tree)
# ---------------------------------------------------------------------------

func character_menu_has_legacy_attr_text(cmenu) -> bool:
	var attr_page: Node = (cmenu._stat_rows[0]["panel"] as Node).get_parent()
	for nd in attr_page.find_children("*", "Label", true, false):
		var lt := (nd as Label).text
		if lt.contains("D&D") or lt.contains("ABILITY SCORES") or lt.begins_with("+") or lt.contains("STRENGTH") or lt.contains("EROSION") or lt.contains("CONSTITUTION"):
			return true
	return false


func _test_character_menu() -> void:
	print("-- character menu --")
	var start: Vector3 = level.marker_pos("MARKER_Start_Gate")
	player.teleport(Vector3(start.x, 0.15, start.z), 0.0, -0.20)
	await _wait_frames(24)
	_check(level._can_open_character_menu(), "character menu can open on the floor")
	level._open_character_menu()
	_check(level.character_menu.is_open(), "character menu opens")
	_check(level.audio._music_mode == "character"
		and level.audio._deck[level.audio._active_deck].stream == GameAudio.MUSIC_CHARACTER,
		"character menu plays character_menu.ogg")
	_check(level.get_tree().paused, "opening the character menu pauses the tree")
	_check(player.input_locked, "player control locked inside the character menu")
	_check(not player.mouse_captured, "mouse released inside the character menu")
	# Character page stat strip + clickable stat sheet overlay.
	_check(level.character_menu._stat_strip != null and level.character_menu._stat_strip_labels.size() == 5,
		"character page builds the five-cell stat strip")
	_check(str(level.character_menu.STATS[1]["id"]) == "erosion" and str(level.character_menu.STATS[1]["name"]) == "Erosion",
		"character menu uses the erosion attribute id / Erosion name")
	var attr_names_ok: bool = level.character_menu.STATS.size() == 3
	var attr_help := ["Increases ATK", "Increases CRIT Rate and Break Efficiency", "Increases HP and DEF"]
	var attr_names := ["Strength", "Erosion", "Constitution"]
	for si in range(3):
		var srow: Dictionary = level.character_menu._stat_rows[si]
		var spane: Control = srow["panel"]
		if str(level.character_menu.STATS[si]["name"]) != attr_names[si] or srow.has("mod") \
				or spane.get_child(0).get_child_count() != 2 \
				or (spane.get_child(0).get_child(0) as Label).text != attr_names[si]:
			attr_names_ok = false
	_check(attr_names_ok and not character_menu_has_legacy_attr_text(level.character_menu),
		"character attributes show only full names + score, no abbr / modifier / D&D subtitle")
	level.character_menu._on_stat_hover(0)
	var hover_ok: bool = level.character_menu._stat_desc_label.text == attr_help[0]
	level.character_menu._on_stat_hover(1)
	hover_ok = hover_ok and level.character_menu._stat_desc_label.text == attr_help[1]
	level.character_menu._on_stat_hover(2)
	hover_ok = hover_ok and level.character_menu._stat_desc_label.text == attr_help[2]
	_check(hover_ok, "hovering each attribute shows its simple explanation",
		level.character_menu._stat_desc_label.text)
	level.character_menu._on_stat_hover(0)
	_check(level.character_menu._stat_sheet != null and not level.character_menu._stat_sheet.visible and not level.character_menu._stat_sheet_open,
		"stat sheet starts hidden")
	var strip_click := InputEventMouseButton.new()
	strip_click.button_index = MOUSE_BUTTON_LEFT
	strip_click.pressed = true
	level.character_menu._on_stat_strip_gui_input(strip_click)
	_check(level.character_menu._stat_sheet_open and level.character_menu._stat_sheet.visible,
		"clicking the stat strip opens the stat sheet")
	_check(level.character_menu._stat_sheet_base_rows.size() == 5
		and level.character_menu._stat_sheet_advanced_rows.size() == 1,
		"stat sheet lists 5 Base Stats rows and 1 Advanced Stats row")
	var adv: Dictionary = level.character_menu._stat_sheet_advanced_rows[0]
	_check((adv["label"] as Label).text == "Break Efficiency"
		and (level.character_menu._stat_strip_labels["crit_rate"] as Label).text == "%.1f%%" % (player.stats.crit_rate * 100.0)
		and (adv["value"] as Label).text == str(roundi(player.stats.break_efficiency)),
		"stat sheet shows Break Efficiency and live CRIT RATE")
	level.character_menu._break_info_button.mouse_entered.emit()
	_check(not level.character_menu._stat_sheet_tip.visible,
		"Break Efficiency info circle ignores hover")
	level.character_menu._break_info_button.pressed.emit()
	_check(level.character_menu._stat_sheet_tip.visible
		and level.character_menu._stat_sheet_tip_label.text == "The higher the character's break efficiency, the faster you build up the enemy's stun bar.",
		"clicking Break Efficiency info shows the stun-bar explanation")
	level.character_menu._break_info_button.pressed.emit()
	_check(not level.character_menu._stat_sheet_tip.visible,
		"clicking Break Efficiency info again hides the explanation")
	level.character_menu._on_stat_sheet_close_pressed()
	_check(not level.character_menu._stat_sheet_open and not level.character_menu._stat_sheet.visible,
		"close button dismisses the stat sheet")
	level.character_menu.close(false)
	await level.get_tree().process_frame
	await _wait_frames(2)
	_check(not level.character_menu.is_open(), "character menu closes")
	_check(level.audio._music_mode != "character", "closing the character menu leaves the character theme")
	_check(not level.get_tree().paused, "closing the character menu unpauses the tree")
	_check(not player.input_locked, "player control restored after the character menu")
	# Make sure nothing is left paused even if a check failed mid-way.
	if level.get_tree().paused:
		level.get_tree().paused = false
		level._close_character_menu_silent()
		player.set_control_enabled(true)


# ---------------------------------------------------------------------------
# Presentation filter toggle
# ---------------------------------------------------------------------------

func _test_psx_toggle() -> void:
	print("-- presentation filter --")
	var before := GameSettings.psx_filter
	level._toggle_psx_filter()
	var after := GameSettings.psx_filter
	_check(after == (not before), "F2 flips GameSettings.psx_filter",
		"%s -> %s" % [str(before), str(after)])
	_check(level.ps2.effect_enabled == after, "PS2 post layer follows the toggle",
		str(level.ps2.effect_enabled))
	_check(FileAccess.file_exists(SETTINGS_PATH), "settings file written by the toggle")
	level._toggle_psx_filter()
	_check(GameSettings.psx_filter == before, "second toggle restores the filter", str(GameSettings.psx_filter))
	_check(level.ps2.effect_enabled == before, "PS2 post layer restored", str(level.ps2.effect_enabled))


# ---------------------------------------------------------------------------
# Respawn resets the living, leaves the fallen alone
# ---------------------------------------------------------------------------

func _test_respawn_resets_enemies() -> void:
	print("-- respawn & enemy reset --")
	var target: BridgeGhoul = null
	for g in level.ghouls:
		if g != level.boss and g.is_alive():
			target = g
			break
	_check(target != null, "a living non-boss ghoul exists for the reset check")
	if target == null:
		return
	var post := target.spawn_point
	target.global_position = post + Vector3(3.0, 0.0, 1.5)
	target.hp = 17.0
	target.state = BridgeGhoul.State.CHASE
	target.state_time = 0.0
	target.bar_timer = 5.0
	var start: Vector3 = level.marker_pos("MARKER_Start_Gate")
	player.safe_position = Vector3(start.x, 0.15, start.z)
	player.hp = 12.0
	player.respawn()
	await _wait_frames(20)
	_check(is_equal_approx(player.hp, player.max_hp), "respawn restores full vitality",
		"%.0f / %.0f" % [player.hp, player.max_hp])
	_check(not player.input_locked, "control available after respawn")
	_check(target.global_position.distance_to(post) < 0.25, "living ghoul returned to its post",
		"%.2f m from post" % target.global_position.distance_to(post))
	_check(is_equal_approx(target.hp, target.max_hp), "living ghoul healed to max hp",
		"%.0f / %.0f" % [target.hp, target.max_hp])
	_check(target.state == BridgeGhoul.State.IDLE, "living ghoul reset to IDLE",
		str(target.state))
	_check(level.boss != null and level.boss.is_alive(), "boss stays alive through a respawn")
	_check(player.targets.size() == level.ghouls.size(), "targets still mirror the roster")

	# Break impact: a full stun bar detonates in world FX, a white-hot ghoul
	# flash, a HUD/overlay surge with a BREAK! callout, a camera kick and the
	# layered break stinger - while the break meter itself still resets to 0.
	target.reset_enemy()
	await _wait_frames(2)
	player._shake = 0.0
	player._fov_punch = 0.0
	var br_hud_before: int = hud.break_flash_count
	var br_overlay_before: int = hud.combat_overlay.break_flashes
	var br_bar_before: int = target.world_bar.break_flash_count
	var br_sfx_before: int = level.audio.play_log.size()
	var br_hit: float = target.break_threshold * 0.5
	target.take_damage(br_hit, Vector3(0.0, 0.0, 1.0), 1, 10.0)
	target.take_damage(br_hit, Vector3(0.0, 0.0, 1.0), 2, 10.0)
	_check(target.is_stunned() and target.break_meter == 0.0 and absf(target.world_bar.get_break_ratio()) < 0.001,
		"break still stuns and resets the meter to zero",
		"meter %.1f / ratio %.2f" % [target.break_meter, target.world_bar.get_break_ratio()])
	_check(target.break_flash > 0.0 and target.world_bar.is_break_flashing()
		and target.world_bar.break_flash_count == br_bar_before + 1,
		"break ignites the ghoul and flares its world break bar")
	_check(level.fx_root.get_node_or_null("BreakBurstFX") != null,
		"break spawns the world-space detonation burst")
	_check(hud.break_flash_count == br_hud_before + 1 and hud.is_break_bar_flashing()
		and hud.combat_overlay.break_flashes == br_overlay_before + 1
		and hud.combat_overlay.last_break_callout == "BREAK!",
		"HUD + combat overlay fire the golden surge and BREAK! callout")
	_check(player._shake >= 0.8 and player._fov_punch >= 1.5,
		"break kicks the camera", "shake %.2f fov %.2f" % [player._shake, player._fov_punch])
	var br_confirm := false
	for i in range(br_sfx_before, level.audio.play_log.size()):
		if String(level.audio.play_log[i]) == "res://assets/sfx/ui_menu_confirm.ogg":
			br_confirm = true
	_check(level.audio.play_log.size() >= br_sfx_before + 3 and br_confirm,
		"break layers its audio stinger", str(level.audio.play_log.size() - br_sfx_before))
	target.reset_enemy()
	level._set_all_enemies_frozen(true)
	await _wait_frames(10)


# ---------------------------------------------------------------------------
# Boss gate, ending card, freed-enemy cleanup, restart binding
# ---------------------------------------------------------------------------

func _test_boss_and_ending() -> void:
	print("-- boss gate & ending --")
	_check(level.boss != null and level.boss.is_alive(), "Thorn Warden alive before the kill")
	if level.boss == null:
		return
	# Stand at the crown while the Warden still lives: the ending must stay shut.
	player.teleport(Vector3(0.0, 27.45, -74.0), 0.0, -0.20)
	await _wait_frames(30)
	level.boss_note_cooldown = 0.0
	level._update_crown()
	_check(not level.final_ending and not level.ending_started,
		"crown ending gated while the boss lives")
	_check(hud.felled_label.text == Data.BOSS_BLOCKS_CROWN,
		"boss-blocks-crown note shown", hud.felled_label.text)
	_check(not hud.ending_root.visible, "ending card hidden while gated")

	# Fell the boss.
	var blood_before: int = level.blood
	var level_before: int = level.level
	var events: Array = []
	var boss_ref: BridgeGhoul = level.boss
	boss_ref.died.connect(func(_g: BridgeGhoul) -> void: events.append("died"))
	boss_ref.freed.connect(func(_g: BridgeGhoul) -> void: events.append("freed"))
	boss_ref.take_damage(9999.0, Vector3(0.0, 0.0, 1.0), 5)
	_check(events.has("died"), "boss death signal fired")
	_check(level.boss_slain, "boss_slain flag set")
	_check(not boss_ref.can_harvest(), "boss is not harvestable")
	_check(boss_ref.world_bar == null or not boss_ref.world_bar.is_bar_visible(),
		"boss hides its floating world hp bar")
	_check(level.blood == blood_before + 420, "boss awards 420 blood",
		"%d -> %d" % [blood_before, level.blood])
	_check(level.level == level_before, "boss kill does not change soul level")
	_check(hud.felled_label.text == "THE THORN WARDEN FALLS  ·  BLOOD +420",
		"felled note names the Warden and the blood", hud.felled_label.text)
	_check(hud.toast_tag.text == Data.BOSS_FALLEN_TAG
		and hud.toast_title.text == Data.BOSS_FALLEN_TITLE.to_upper()
		and hud.toast_flavor.text == "\"%s\"" % Data.BOSS_FALLEN_FLAVOR,
		"boss-fallen banner text", hud.toast_tag.text + " / " + hud.toast_title.text)
	_check(hud.progress_label.text == "LEVEL %d   ·   BLOOD %d" % [level.level, level.blood],
		"progress readout reflects the boss blood", hud.progress_label.text)

	# Now the crown opens the ending.
	level._update_crown()
	_check(level.final_ending and level.ending_started, "crown triggers the final ending")
	_check(hud.ending_root.visible, "ending overlay visible")
	_check(hud.ending_tag.text == String(Data.ENDING["tag"]), "ending tag", hud.ending_tag.text)
	_check(hud.ending_title.text == String(Data.ENDING["title"]), "ending title", hud.ending_title.text)
	_check(hud.ending_sub.text == String(Data.ENDING["sub"]), "ending subtitle")
	var want_hint: String = Data.ENDING_HINT % GameSettings.binding_hint_text("restart").to_upper()
	_check(hud.ending_hint.text == want_hint, "ending hint uses the restart binding", hud.ending_hint.text)
	_check(player.input_locked, "control locked for the ending card")
	_check(player.lock_target == null, "lock-on cleared for the ending card")
	_check(not hud.dialogue_root.visible, "dialogue hidden under the ending")
	_check(hud.ending_hint.visible, "ending hint label visible")

	# Clean up the ending state so the dissolve can play out and QA can quit.
	level.final_ending = false
	level.ending_started = false
	hud.hide_story_overlay()
	hud.set_lock_target(null)
	hud.set_enemy_bar("", 0.0, false)
	hud.set_lock_hint(false)
	hud.set_interact_prompt(false)
	player.set_control_enabled(true)
	player.set_mouse_captured(false)

	# Let the death dissipate: 5 s of death_time, then freed + queue_free.
	boss_ref.set_frozen(false)
	await _wait_frames(340)
	_check(events.has("freed"), "boss freed signal fired after dissolve")
	var roster_valid := true
	for g in level.ghouls:
		if not is_instance_valid(g) or not g.is_alive():
			roster_valid = false
	var targets_valid := true
	for t in player.targets:
		if not is_instance_valid(t):
			targets_valid = false
	_check(level.ghouls.size() == 3 and roster_valid,
		"freed boss erased from ghoul roster (3 living remain)", str(level.ghouls.size()))
	_check(level.ghouls.size() == player.targets.size() and targets_valid,
		"freed boss erased from lock targets; roster and targets shrink together",
		"%d / %d" % [level.ghouls.size(), player.targets.size()])
	_check(not is_instance_valid(boss_ref), "freed boss queue_freed")
	_check(level._boss_alive() == false, "_boss_alive false after the Warden is gone")

	# Return to the start for a clean final state.
	var start: Vector3 = level.marker_pos("MARKER_Start_Gate")
	player.teleport(Vector3(start.x, 0.15, start.z), 0.0, -0.20)
	await _wait_frames(20)


# ---------------------------------------------------------------------------
# Methodology layer: shortcut posterns, Scribe's Loft, Margin Seal
# ---------------------------------------------------------------------------

func _query_hits(pos: Vector3, radius: float = 0.38) -> Array:
	var space := level.get_viewport().world_3d.direct_space_state
	var sph := SphereShape3D.new()
	sph.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), pos)
	return space.intersect_shape(q, 8)


func _hit_names(hits: Array) -> Array:
	var names: Array = []
	for h in hits:
		var c = h.get("collider")
		if c != null and not names.has(String(c.name)):
			names.append(String(c.name))
	return names


func _hits_collider(pos: Vector3, col_name: String, radius: float = 0.38) -> bool:
	return _hit_names(_query_hits(pos, radius)).has(col_name)


func _test_methodology_and_gates() -> void:
	print("-- methodology layer --")
	# Closed-gate probe points (Godot coords: x, y, z = Blender x, z, -y).
	var gate_probe := {
		"PosternW": Vector3(-20.9, 1.8, 44.6),
		"PosternE": Vector3(20.7, 1.8, 44.6),
		"MarginSeal": Vector3(0.0, 16.2, -32.6),
	}
	var gids := ["PosternW", "PosternE", "MarginSeal"]

	# Every gate starts closed with its own visible group and active collider,
	# and physically blocks a probe at its plane.
	for gid in gids:
		var meta: Dictionary = Data.GATES[gid]
		var vis: Array = level.gate_visuals.get(gid, [])
		_check(vis.size() >= 2, gid + " visual group collected", str(vis.size()))
		_check(not level.gate_is_open(gid), gid + " closed at boot")
		var body: StaticBody3D = level._gate_body(gid)
		_check(body != null and body.collision_layer == 1 and body.collision_mask == 0,
			gid + " collider active at boot", str(body))
		var all_visible := true
		for nd in vis:
			if not (nd as Node3D).visible:
				all_visible = false
		_check(all_visible, gid + " gate visuals visible at boot")
		_check(_hits_collider(gate_probe[gid], String(meta["collider"])),
			gid + " blocks a probe while closed", str(_hit_names(_query_hits(gate_probe[gid]))))
	# The three groups are disjoint: no node is shared between gates.
	var shared := 0
	for i in range(gids.size()):
		for j in range(i + 1, gids.size()):
			for nd in level.gate_visuals[gids[i]]:
				if level.gate_visuals[gids[j]].has(nd):
					shared += 1
	_check(shared == 0, "gate visual groups are disjoint", str(shared))

	# Scribe's Loft: vantage marker, deck colliders, rails and open mouth.
	var vpos: Vector3 = level.marker_pos("MARKER_Vantage_Loft")
	_check(vpos.distance_to(Vector3(0.0, 14.56, 28.75)) < 0.06,
		"MARKER_Vantage_Loft sits on the balcony", str(vpos))
	_check(_hits_collider(Vector3(-1.15, 14.35, 24.6), "COL_LoftBridge", 0.30),
		"loft bridge deck collider")
	_check(_hits_collider(Vector3(0.0, 14.35, 28.75), "COL_LoftBalcony", 0.30),
		"loft balcony deck collider")
	_check(_hits_collider(Vector3(-2.35, 15.25, 24.6), "COL_LoftRails", 0.28),
		"bridge west rail collider")
	_check(_hits_collider(Vector3(0.0, 15.25, 24.6), "COL_LoftRails", 0.28),
		"bridge east rail collider")
	_check(_hits_collider(Vector3(-3.0, 15.25, 27.2), "COL_LoftRails", 0.28),
		"balcony atrium-side rail (west of mouth) collider")
	_check(_hits_collider(Vector3(1.8, 15.25, 27.2), "COL_LoftRails", 0.28),
		"balcony atrium-side rail (east of mouth) collider")
	_check(_hits_collider(Vector3(0.0, 15.25, 30.2), "COL_LoftRails", 0.28),
		"balcony far rail collider")
	var bridge_span := _hit_names(_query_hits(Vector3(-1.15, 15.35, 24.6), 0.30))
	_check(bridge_span.is_empty(), "loft bridge span clear of geometry", str(bridge_span))
	var bal_span := _hit_names(_query_hits(Vector3(0.0, 15.35, 28.75), 0.30))
	_check(bal_span.is_empty(), "loft balcony span clear of geometry", str(bal_span))
	var mouth_hits := _hit_names(_query_hits(Vector3(-1.15, 15.35, 22.45), 0.30))
	_check(not mouth_hits.has("COL_GalleryRail") and mouth_hits.is_empty(),
		"gallery outer rail opens at the loft bridge mouth", str(mouth_hits))

	# Gate opening fireworks: each linked ghoul raises exactly its gate on
	# death, leaves a drainable husk (no automatic blood or note), then yields
	# its blood when absorbed and dissolves. The opening banner still shows.
	var ghoul_stats := load(Data.GHOUL_STATS_PATH) as EnemyStats
	var steps := [
		["PosternW", "Cloister", "Enemy_Cloister"],
		["PosternE", "Scriptorium", "Enemy_Scriptorium"],
		["MarginSeal", "Maze", "Enemy_Maze"],
	]
	var opened := {}
	for step in steps:
		var gid: String = step[0]
		var enemy_key: String = step[1]
		var ghoul := level.enemies_root.get_node_or_null(String(step[2])) as BridgeGhoul
		_check(ghoul != null and ghoul.is_alive(), gid + " ghoul alive before its kill")
		if ghoul == null:
			continue
		var blood_before: int = level.blood
		var award := ghoul_stats.blood_reward if ghoul_stats != null else 120
		var felled_before := hud.felled_label.text if hud.felled_label != null else ""
		ghoul.take_damage(9999.0, Vector3(0.0, 0.0, 1.0), 5)
		opened[gid] = true
		_check(level.gate_is_open(gid), gid + " opens immediately on its ghoul's death")
		_check(level.blood == blood_before, gid + " ghoul death does not auto-award blood",
			"%d -> %d" % [blood_before, level.blood])
		var felled_after := hud.felled_label.text if hud.felled_label != null else ""
		_check(felled_after == felled_before, gid + " ghoul death shows no slain/blood note",
			felled_after)
		_check(ghoul.can_harvest(), gid + " ghoul leaves a drainable husk")
		_check(ghoul.world_bar != null and not ghoul.world_bar.is_bar_visible(),
			gid + " ghoul world hp bar hidden on death")
		level._finish_harvest(ghoul)
		_check(level.blood == blood_before + award, gid + " absorbed husk banks its blood",
			"%d -> %d" % [blood_before, level.blood])
		_check(ghoul.harvested and not ghoul.can_harvest(),
			gid + " absorbed ghoul marked harvested")
		_check(hud.felled_label.text == "BLOOD ABSORBED  ·  +%d" % award,
			gid + " absorb note names the blood", hud.felled_label.text)
		var body: StaticBody3D = level._gate_body(gid)
		_check(body != null and body.collision_layer == 0 and body.collision_mask == 0,
			gid + " collider switched off (layer/mask 0)",
			str(body.collision_layer) if body != null else "no body")
		var shapes_off := body != null
		if body != null:
			for c in body.get_children():
				if c is CollisionShape3D and not c.disabled:
					shapes_off = false
		_check(shapes_off, gid + " collision shape disabled")
		var still_visible := 0
		for nd in level.gate_visuals[gid]:
			if (nd as Node3D).visible:
				still_visible += 1
		_check(still_visible == 0, gid + " gate visuals hidden", str(still_visible))
		# Other gates stay in their own state until their own ghoul falls.
		for other in gids:
			if other == gid:
				continue
			_check(level.gate_is_open(other) == bool(opened.get(other, false)),
				"%s state untouched when %s opens" % [other, gid])
		await _wait_frames(2)
		var after_hits := _hit_names(_query_hits(gate_probe[gid]))
		_check(not after_hits.has(String(Data.GATES[gid]["collider"])),
			gid + " passage clear after opening", str(after_hits))
		var txt: Dictionary = Data.GATES[gid]
		_check(hud.toast_tag.text == String(txt["tag"])
			and hud.toast_title.text == String(txt["title"]).to_upper()
			and hud.toast_flavor.text == "\"%s\"" % String(txt["flavor"]),
			gid + " opening banner text", hud.toast_tag.text + " / " + hud.toast_title.text)

	# Opening is idempotent and stays open through a respawn.
	_check(not level.open_gate("PosternW"), "opening an already open gate is a no-op")
	level._on_player_respawned()
	# Every gate ghoul has fallen and been absorbed; unfreeze so dissolve runs.
	await _wait_frames(4)
	var persist_ok := true
	for gid in gids:
		var body2: StaticBody3D = level._gate_body(gid)
		if not level.gate_is_open(gid) or body2 == null or body2.collision_layer != 0:
			persist_ok = false
		for nd in level.gate_visuals[gid]:
			if (nd as Node3D).visible:
				persist_ok = false
	_check(persist_ok, "opened gates persist through respawn")
	await _wait_frames(2)
	for gid in gids:
		var names := _hit_names(_query_hits(gate_probe[gid]))
		_check(not names.has(String(Data.GATES[gid]["collider"])),
			gid + " stays clear after respawn", str(names))

	# The three absorbed ghoul husks dissolve and leave the roster like the Warden.
	await _wait_frames(400)
	var alive_gate_ghouls := 0
	for g in level.ghouls:
		if is_instance_valid(g) and g.is_alive():
			alive_gate_ghouls += 1
	_check(level.ghouls.is_empty() and alive_gate_ghouls == 0,
		"fallen gate ghouls freed from the roster", str(level.ghouls.size()))
	_check(player.targets.size() == level.ghouls.size(),
		"lock targets shrink with the freed gate ghouls", str(player.targets.size()))


func _test_restart_binding() -> void:
	print("-- restart binding --")
	_check(InputMap.has_action("restart"), "restart action exists")
	var evs: Array = GameSettings.get_binding_events("restart")
	_check(evs.size() > 0, "restart action has a bound input", str(evs.size()))
	_check(GameSettings.binding_hint_text("restart") != "", "restart binding hint resolves",
		GameSettings.binding_hint_text("restart"))
	_check(Data.ENDING_HINT.contains("%s"), "ending hint template has one placeholder")


# ---------------------------------------------------------------------------
# Screenshot director
# ---------------------------------------------------------------------------

func _wait_process(n: int) -> void:
	for i in range(n):
		await level.get_tree().process_frame


## Lets HUD fades settle (prompts, bars, banners) then saves the frame.
func _capture(dir: String, shot_name: String) -> void:
	await _wait_process(14)
	await RenderingServer.frame_post_draw
	var img := level.get_viewport().get_texture().get_image()
	var path := dir.path_join(shot_name + ".png")
	var err := img.save_png(path)
	print("[inkstair shot] ", path, " -> ", error_string(err))


## Clears banners / felled notes left over from earlier beats so they do not
## bleed through the next screenshot.
func _clear_transient_hud() -> void:
	if hud.felled_tween != null and hud.felled_tween.is_valid():
		hud.felled_tween.kill()
	if hud.felled_label != null:
		hud.felled_label.text = ""
		hud.felled_label.modulate.a = 0.0
	hud.hide_toast()
	if hud.toast_panel != null:
		hud.toast_panel.modulate.a = 0.0


func _place_player(pos: Vector3, yaw_v: float, pitch_v: float, spring: float = -1.0,
		frames: int = 16) -> void:
	player.teleport(pos, yaw_v, pitch_v)
	if spring > 0.0:
		player.spring_dist = spring
		player._target_spring = spring
		player._update_camera_transform(0.0)
	player.velocity = Vector3.ZERO
	await _wait_frames(frames)
	player.velocity = Vector3.ZERO
	player._update_camera_transform(0.0)
	level._select_lights()
	level._sync_combat_hud(0.0)
	level._update_interact_prompt()


func _shoot(dir: String, shot_name: String, pos: Vector3, yaw_v: float, pitch_v: float,
		spring: float = -1.0) -> void:
	await _place_player(pos, yaw_v, pitch_v, spring)
	await _capture(dir, shot_name)


func run_shots(dir: String) -> void:
	print("=== The Black Spiral :: InkStair shots -> ", dir, " ===")
	_saved_psx = GameSettings.psx_filter
	var backup := _read_bytes(SETTINGS_PATH)
	DirAccess.make_dir_recursive_absolute(dir)
	level._set_all_enemies_frozen(true)
	await _wait_frames(8)

	# 01-04: approach, narthex, hub and the gate into the atrium.
	await _shoot(dir, "01_start_narthex", Vector3(0.0, 0.15, 55.4), 0.0, -0.10)
	await _shoot(dir, "02_narthex_threshold", Vector3(0.0, 0.12, 49.2), 0.0, -0.04)
	await _shoot(dir, "03_hub", Vector3(0.0, 0.12, 42.8), 0.0, 0.02)
	await _shoot(dir, "04_threshold_atrium", Vector3(0.0, 0.12, 27.0), 0.0, 0.16)

	# 05-08: atrium from the west ring, the checkpoint dais, the halo and the
	# inner spiral stair.
	await _shoot(dir, "05_atrium_wide_west", Vector3(-12.5, 0.12, 8.0), -1.5708, 0.22, 4.6)
	await _shoot(dir, "06_atrium_checkpoint_dais", Vector3(0.0, 0.12, 11.6), 0.0, 0.02)
	await _shoot(dir, "07_atrium_halo_gallery", Vector3(-3.13, 14.62, 19.69), -0.262, 0.50, 3.6)
	await _shoot(dir, "08_inner_stair_mid", Vector3(12.1, 7.30, 8.0), 0.0, 0.14, 5.6)

	# 09-12: gallery, outer stair, landing.
	await _shoot(dir, "09_gallery_west", Vector3(-10.97, 14.62, 2.89), 2.705, 0.03, 5.0)
	await _shoot(dir, "10_gallery_lanterns", Vector3(-4.2, 14.62, 18.6), 0.80, 0.03, 5.4)
	await _shoot(dir, "11_outer_stair_low", Vector3(11.38, 4.76, 19.38), 1.96, 0.12, 5.8)
	await _shoot(dir, "12_outer_stair_landing", Vector3(-16.0, 14.62, 9.4), 0.80, 0.04, 5.4)

	# 13-22: north landing and chambers, maze, west/east annexes, grand stair
	# and the throne arena with the boss bar.
	await _shoot(dir, "13_landing_corridor", Vector3(1.9, 14.62, -10.0), 0.18, 0.08, 5.0)
	await _shoot(dir, "14_maze_entry", Vector3(0.0, 14.62, -19.8), 0.0, 0.03)
	await _shoot(dir, "15_landing_west_chamber", Vector3(-5.6, 14.62, -13.6), 0.85, 0.02, 4.6)
	await _shoot(dir, "16_maze_west_annex", Vector3(-13.0, 14.62, -20.2), 1.207, 0.02, 2.8)
	await _shoot(dir, "17_maze_east_annex", Vector3(11.1, 14.62, -23.65), -1.35, 0.03, 4.8)
	await _shoot(dir, "18_grand_stair_low", Vector3(0.0, 14.62, -33.4), 0.0, 0.24, 6.0)
	await _shoot(dir, "19_grand_stair_mid", Vector3(0.0, 20.80, -45.4), 0.0, 0.14, 5.8)
	await _shoot(dir, "20_summit_threshold", Vector3(0.0, 27.08, -59.2), 0.0, 0.10, 6.2)
	level.boss.bar_timer = 12.0
	await _place_player(Vector3(2.6, 27.08, -61.8), 0.383, 0.07, 6.2)
	await _wait_process(26)
	await _capture(dir, "21_summit_arena_boss")
	level.boss.bar_timer = 0.0
	hud.set_enemy_bar("", 0.0, false)

	# 22: checkpoint rest menu.
	await _place_player(Vector3(0.0, 0.12, 6.6), 0.0, -0.06)
	level._open_checkpoint_menu()
	await _wait_process(8)
	await _capture(dir, "22_checkpoint_rest_menu")
	level.rest_menu.close(false)
	await _wait_process(4)
	_clear_transient_hud()

	# 23: character menu (pauses the tree while open).
	await _place_player(Vector3(0.0, 0.15, 55.4), 0.0, -0.10)
	_clear_transient_hud()
	level._open_character_menu()
	await _wait_process(10)
	await _capture(dir, "23_character_menu")
	level.character_menu.close(false)
	await _wait_process(6)

	# 24: the ending card, once the Warden is slain at the crown.
	if level.boss != null and level.boss.is_alive():
		level.boss.take_damage(9999.0, Vector3(0.0, 0.0, 1.0), 5)
	await _place_player(Vector3(0.0, 27.08, -74.0), 0.0, 0.04, 5.8)
	_clear_transient_hud()
	level._update_crown()
	await _wait_process(108)
	await _capture(dir, "24_ending_crown")
	hud.hide_story_overlay()
	level.final_ending = false
	level.ending_started = false
	player.set_control_enabled(true)
	player.set_mouse_captured(false)
	_clear_transient_hud()

	# 25-28: west wing cloister, east wing scriptorium and the loop vestries.
	hud.set_enemy_bar("", 0.0, false)
	hud.set_lock_target(null)
	await _place_player(Vector3(-31.0, 0.12, 46.6), 1.30, 0.06, 5.2)
	await _capture(dir, "25_cloister_ring")
	await _place_player(Vector3(28.0, 0.12, 37.6), -1.45, 0.06, 5.8)
	await _capture(dir, "26_scriptorium_nave")
	await _place_player(Vector3(-31.0, 0.12, 18.0), 1.62, 0.04, 5.8)
	await _capture(dir, "27_west_vestry")
	await _place_player(Vector3(31.0, 0.12, 18.0), -1.56, 0.04, 5.8)
	await _capture(dir, "28_east_vestry")

	# 29-35: methodology layer - shortcut posterns, Margin Seal, Scribe's Loft.
	_clear_transient_hud()
	await _place_player(Vector3(-13.6, 0.12, 44.6), PI * 0.5, 0.03, 4.6)
	await _capture(dir, "29_postern_west_closed")
	var cghoul := level.enemies_root.get_node_or_null("Enemy_Cloister") as BridgeGhoul
	if cghoul != null:
		cghoul.take_damage(9999.0, Vector3(0.0, 0.0, 1.0), 5)
	await _wait_frames(80)
	_clear_transient_hud()
	await _place_player(Vector3(-13.6, 0.12, 44.6), PI * 0.5, 0.03, 4.6)
	await _capture(dir, "30_postern_west_open")
	var sghoul := level.enemies_root.get_node_or_null("Enemy_Scriptorium") as BridgeGhoul
	if sghoul != null:
		sghoul.take_damage(9999.0, Vector3(0.0, 0.0, 1.0), 5)
	await _wait_frames(80)
	_clear_transient_hud()
	await _place_player(Vector3(13.6, 0.12, 44.6), -PI * 0.5, 0.03, 4.6)
	await _capture(dir, "31_postern_east_open")
	await _place_player(Vector3(0.0, 14.62, -28.6), 0.0, 0.02, 4.8)
	await _capture(dir, "32_margin_seal_closed")
	var mghoul := level.enemies_root.get_node_or_null("Enemy_Maze") as BridgeGhoul
	if mghoul != null:
		mghoul.take_damage(9999.0, Vector3(0.0, 0.0, 1.0), 5)
	await _wait_frames(80)
	_clear_transient_hud()
	await _place_player(Vector3(0.0, 14.62, -28.6), 0.0, 0.02, 4.8)
	await _capture(dir, "33_margin_seal_open")
	await _place_player(Vector3(-1.15, 14.62, 25.6), PI, 0.06, 4.8)
	await _capture(dir, "34_loft_bridge")
	await _place_player(Vector3(-0.9, 14.62, 28.7), PI, -0.34, 4.8)
	await _capture(dir, "35_loft_vantage")

	# 36-37: hand-placed additions - east-gateway wall and Scriptorium north
	# doorway platform into the east loop corridor.
	_clear_transient_hud()
	await _place_player(Vector3(7.0, 0.12, 8.0), -PI * 0.5, 0.18, 5.0)
	await _capture(dir, "36_east_gate_wall")
	await _place_player(Vector3(31.0, 0.12, 22.6), PI, 0.06, 5.4)
	await _capture(dir, "37_scriptorium_north_platform")

	_restore_settings(backup)
	print("=== INKSTAIR SHOTS: done ===")
	await level._quit_clean(0)


# END_PART_TWO
