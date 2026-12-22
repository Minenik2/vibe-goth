class_name CharacterMenu
extends CanvasLayer
## The hunter's character screen (opened with the `character_menu` binding, C
## by default). A dedicated 3D stage renders the hunter on the right side of
## the screen against a blood-moon apse while the left column carries the
## hunter's record: soul level, banked blood, vitality and the six D&D-style
## attributes, plus weapon, gear and talent pages.
##
## The top tab bar (CHARACTER / WEAPON / GEAR / TALENTS) is clickable or driven
## with A / D: switching tabs smoothly orbits and re-frames the stage camera,
## swaps the hunter into a tab-specific stance and fades the new page in.
## Built entirely in code, like the HUD, pause menu and Vigil Flame screen.

signal closed

const C_IVORY := Color(0.94, 0.88, 0.80)
const C_GOLD := Color(0.86, 0.70, 0.48)
const C_ROSE := Color(0.86, 0.44, 0.42)
const C_CRIMSON := Color(0.82, 0.24, 0.24)
const C_MUTED := Color(0.72, 0.66, 0.62, 0.88)
const C_DIM := Color(0.52, 0.47, 0.45, 0.82)

const TAB_IDS := ["character", "weapon", "gear", "talents"]
const TABS := [
	{"id": "character", "label": "CHARACTER", "index": "01"},
	{"id": "weapon", "label": "WEAPON", "index": "02"},
	{"id": "gear", "label": "GEAR", "index": "03"},
	{"id": "talents", "label": "TALENTS", "index": "04"},
]

## Per-tab pose and camera rig for the 3D stage. `yaw` orbits the camera around
## the hunter (0 = dead ahead), `shift` slides the aim point left so the hunter
## sits on the right side of the frame, and `pose` is the showcase stance.
const TAB_RIGS := [
	{"pose": "character", "yaw": 0.34, "height": 1.30, "dist": 5.30, "fov": 31.0, "shift": 1.06, "focus_y": 1.02, "model_yaw": 0.00},
	{"pose": "weapon", "yaw": -0.62, "height": 1.06, "dist": 5.65, "fov": 33.0, "shift": 0.58, "focus_y": 1.12, "model_yaw": 0.10},
	{"pose": "gear", "yaw": 0.88, "height": 1.22, "dist": 5.05, "fov": 32.0, "shift": 0.90, "focus_y": 1.04, "model_yaw": 0.24},
	{"pose": "talents", "yaw": 0.18, "height": 0.92, "dist": 5.40, "fov": 36.0, "shift": 0.74, "focus_y": 1.30, "model_yaw": 0.00},
]

const STATS := [
	{"id": "str", "abbr": "STR", "name": "STRENGTH", "desc": "Raw might. The arm that carries the greatsword."},
	{"id": "dex", "abbr": "DEX", "name": "DEXTERITY", "desc": "Grace under the blade. A steadier hand, a quicker step."},
	{"id": "con", "abbr": "CON", "name": "CONSTITUTION", "desc": "The body's stubbornness. Endure what would break lesser men."},
	{"id": "int", "abbr": "INT", "name": "INTELLIGENCE", "desc": "Cold reason. Read the signs the dead left behind."},
	{"id": "wis", "abbr": "WIS", "name": "WISDOM", "desc": "The hunter's instinct. Know when the night is lying."},
	{"id": "cha", "abbr": "CHA", "name": "CHARISMA", "desc": "A voice in the dark. Some doors open for words, not steel."},
]

const ATTACK_NOTES := [
	"A falling diagonal cut from the upper right.",
	"A backhand sweep rising from the low left.",
	"A two-handed overhead cleave.",
	"A full turn that carves everything around you.",
	"A coiled leap into an executioner's smash.",
]

const GEAR_ITEMS := [
	{"badge": "HAT", "name": "VIGIL WIDE-BRIM", "tier": "SIGNATURE", "desc": "Brim pulled low against the blood moon; its shadow hides the dhampir's eyes."},
	{"badge": "COAT", "name": "CRIMSON-LINED GREATCOAT", "tier": "SIGNATURE", "desc": "Ragged past mending, scarlet within. It remembers every wind off the ravine."},
	{"badge": "SCARF", "name": "SABLE SCARF", "tier": "WORN", "desc": "Torn tails that stream behind a running hunter."},
	{"badge": "GLOVE", "name": "LEATHER GAUNTLETS", "tier": "FINE", "desc": "The grip worn smooth by the greatsword's leather."},
	{"badge": "BOOTS", "name": "SILVER-BUCKLED BOOTS", "tier": "FINE", "desc": "Quiet soles for graveyards; iron toes for what crawls out of them."},
]

const DISCIPLINE := [
	{"name": "VESPER'S VERDICT", "desc": "Chain five strikes; the fifth is a leaping two-handed smash."},
	{"name": "RELENTLESS ROLL", "desc": "Roll through danger with i-frames; hold Shift to roll straight into a sprint."},
	{"name": "BLOOD TITHE", "desc": "Hold the absorb binding beside a husk to drain its banked blood."},
	{"name": "VIGIL GRACE", "desc": "Rest at the Vigil Flame to heal, set your respawn and offer blood."},
]

const FEATS := [
	{"stat": "str", "threshold": 12, "name": "CLEAVER'S MIGHT"},
	{"stat": "dex", "threshold": 12, "name": "QUICKENED STEP"},
	{"stat": "con", "threshold": 12, "name": "STUBBORN FLESH"},
	{"stat": "int", "threshold": 12, "name": "COLD REASON"},
	{"stat": "wis", "threshold": 12, "name": "HUNTER'S INSTINCT"},
	{"stat": "cha", "threshold": 12, "name": "VOICE IN THE DARK"},
]

var f_title: Font
var f_caps: Font
var f_body: Font
var f_body_i: Font
var f_caps_wide: FontVariation
var f_caps_med: FontVariation
var f_caps_small: FontVariation

var _root: Control
var _viewport_container: SubViewportContainer
var _viewport: SubViewport
var _hunter: HunterModel
var _stage_cam: Camera3D
var _flash: ColorRect
var _filter_rect: ColorRect
var _filter_material: ShaderMaterial

var _tab_buttons: Array[Button] = []
var _tab_underlines: Array[ColorRect] = []
var _tab_roots: Array[VBoxContainer] = []
var _tab_bar: HBoxContainer
var _content_holder: VBoxContainer
var _scroll: ScrollContainer
var _tab_tween: Tween
var _flash_tween: Tween
var _hint_label: Label
var _level_chip_label: Label
var _blood_chip_label: Label

# Dynamic Character page widgets.
var _level_big_label: Label
var _blood_big_label: Label
var _cost_line: Label
var _offering_bar: ProgressBar
var _vitality_label: Label
var _vitality_bar: ProgressBar
var _stat_rows: Array[Dictionary] = []
var _stat_desc_label: Label
var _feat_state_labels: Array[Label] = []
var _feat_name_labels: Array[Label] = []

# Live state.
var _open := false
var _active_tab := -1
var _selected_stat := 0
var _level := 1
var _blood := 0
var _stats: Dictionary = {"str": 10, "dex": 10, "con": 10, "int": 10, "wis": 10, "cha": 10}
var _cost := 45
var _hp := 100.0
var _max_hp := 100.0

# Camera rig state (current values ease toward the active tab's target).
var _cam_target: Dictionary = {}
var _cam_cur: Dictionary = {}
var _model_yaw_cur := 0.0
var _idle_t := 0.0


func _ready() -> void:
	layer = 23
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	f_title = load("res://assets/fonts/CinzelDecorative-Bold.ttf")
	f_caps = load("res://assets/fonts/Cinzel-Regular.ttf")
	f_body = load("res://assets/fonts/CormorantGaramond-Regular.ttf")
	f_body_i = load("res://assets/fonts/CormorantGaramond-Italic.ttf")
	f_caps_wide = _spaced(f_caps, 4)
	f_caps_med = _spaced(f_caps, 2)
	f_caps_small = _spaced(f_caps, 1)
	_build()


func _spaced(base: Font, spacing: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	return fv


# ---------------------------------------------------------------------------
# Public API (driven by main.gd)
# ---------------------------------------------------------------------------

func open(level: int, blood: int, stats: Dictionary, cost: int, hp: float = 100.0, max_hp: float = 100.0) -> void:
	_open = true
	visible = true
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_filter_enabled(GameSettings.psx_filter)
	refresh(level, blood, stats, cost, hp, max_hp)
	_selected_stat = 0
	_paint_stat_rows()
	_active_tab = -1
	select_tab(0, true)
	# Ease in from a wider, off-axis establishing angle.
	_cam_cur["yaw"] = float(_cam_target["yaw"]) + 0.24
	_cam_cur["dist"] = float(_cam_target["dist"]) + 0.85
	_cam_cur["fov"] = float(_cam_target["fov"]) + 3.0
	_apply_camera()
	_play_ui("play_ui_confirm")


func close(silent: bool = false) -> void:
	if not _open:
		return
	_open = false
	visible = false
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _tab_tween and _tab_tween.is_valid():
		_tab_tween.kill()
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	if not silent:
		_play_ui("play_ui_confirm")
		closed.emit()


func is_open() -> bool:
	return _open


## Mirrors the world's PSX presentation filter onto the 3D showcase stage. The
## menu text, tabs and panels stay crisp above it, exactly like the gameplay
## HUD over the filtered world.
func set_filter_enabled(on: bool) -> void:
	if _filter_rect != null:
		_filter_rect.visible = on


func get_active_tab_id() -> String:
	if _active_tab < 0 or _active_tab >= TAB_IDS.size():
		return ""
	return str(TAB_IDS[_active_tab])


## Refreshes the live record shown across the pages.
func refresh(level: int, blood: int, stats: Dictionary, cost: int, hp: float = 100.0, max_hp: float = 100.0) -> void:
	_level = maxi(1, level)
	_blood = maxi(0, blood)
	_stats = stats.duplicate()
	_cost = maxi(1, cost)
	_hp = hp
	_max_hp = maxf(1.0, max_hp)

	_level_chip_label.text = "SOUL LEVEL  %d" % _level
	_blood_chip_label.text = "BLOOD  %d" % _blood

	_level_big_label.text = str(_level)
	_blood_big_label.text = str(_blood)
	_cost_line.text = "Next offering  ·  %d blood" % _cost
	_offering_bar.max_value = float(_cost)
	_offering_bar.value = float(mini(_blood, _cost))

	_vitality_label.text = "%d / %d" % [roundi(_hp), roundi(_max_hp)]
	_vitality_bar.max_value = _max_hp
	_vitality_bar.value = clampf(_hp, 0.0, _max_hp)

	for i in range(_stat_rows.size()):
		var stat_id := str(STATS[i]["id"])
		var score := int(_stats.get(stat_id, 10))
		var val_label: Label = _stat_rows[i]["value"]
		var mod_label: Label = _stat_rows[i]["mod"]
		val_label.text = str(score)
		var mod := _modifier(score)
		mod_label.text = "%+d" % mod
		mod_label.add_theme_color_override("font_color", C_GOLD if mod > 0 else Color(0.78, 0.68, 0.62, 0.9))
	_paint_stat_rows()
	_refresh_feats()
	if _hint_label != null:
		var close_key := GameSettings.binding_text_short("character_menu")
		if close_key == "UNBOUND" or close_key == "":
			close_key = "C"
		_hint_label.text = "A / D  ·  SWITCH TAB        W / S  ·  SELECT        ESC / %s  ·  CLOSE" % close_key


## Switches the active page. With `immediate` the camera and styles snap instead
## of easing (used when the menu first opens).
func select_tab(index: int, immediate: bool = false) -> void:
	if index < 0 or index >= TABS.size():
		return
	if index == _active_tab and not immediate:
		return
	_active_tab = index
	_style_tabs()
	for i in range(_tab_roots.size()):
		_tab_roots[i].visible = i == index
	var rig: Dictionary = TAB_RIGS[index]
	_cam_target = rig.duplicate()
	if is_instance_valid(_hunter):
		_hunter.set_showcase(str(rig["pose"]))
	if immediate:
		_cam_cur = _cam_target.duplicate()
		_model_yaw_cur = float(rig["model_yaw"])
		_idle_t = 0.0
		if is_instance_valid(_hunter):
			_hunter.rotation.y = _model_yaw_cur
		_apply_camera()
		if index < _tab_roots.size():
			_tab_roots[index].modulate.a = 1.0
		if _flash != null:
			_flash.color.a = 0.0
		return
	# Content fade-in + a brief gold flash across the stage, ZZZ style.
	if _tab_tween and _tab_tween.is_valid():
		_tab_tween.kill()
	var root := _tab_roots[index]
	root.modulate.a = 0.0
	_tab_tween = create_tween()
	_tab_tween.tween_property(root, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _flash != null and _flash_tween != null:
		if _flash_tween.is_valid():
			_flash_tween.kill()
		_flash.color = Color(0.95, 0.80, 0.62, 0.0)
		_flash_tween = create_tween()
		_flash_tween.tween_property(_flash, "color:a", 0.12, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_flash_tween.tween_property(_flash, "color:a", 0.0, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_play_ui("play_ui_confirm")


# ---------------------------------------------------------------------------
# Per-frame showcase animation (runs even while the scene tree is paused)
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _open:
		return
	_idle_t += delta
	if is_instance_valid(_hunter):
		_hunter.animate(delta, 0.0, true, 0.0, false)
	_update_camera(delta)


func _update_camera(delta: float) -> void:
	if _cam_target.is_empty():
		return
	var k := 1.0 - exp(-5.2 * delta)
	var drift_yaw := sin(_idle_t * 0.33) * 0.045
	var drift_h := sin(_idle_t * 0.27 + 1.0) * 0.022
	for key in ["yaw", "height", "dist", "fov", "shift", "focus_y"]:
		var target := float(_cam_target.get(key, 0.0))
		if key == "yaw":
			target += drift_yaw
		elif key == "height":
			target += drift_h
		_cam_cur[key] = lerpf(float(_cam_cur.get(key, target)), target, k)
	_model_yaw_cur = lerp_angle(_model_yaw_cur, float(_cam_target.get("model_yaw", 0.0)), k)
	if is_instance_valid(_hunter):
		_hunter.rotation.y = _model_yaw_cur
	_apply_camera()


func _apply_camera() -> void:
	if not is_instance_valid(_stage_cam) or _cam_cur.is_empty():
		return
	var yaw := float(_cam_cur["yaw"])
	var height := float(_cam_cur["height"])
	var dist := float(_cam_cur["dist"])
	var focus := Vector3(0.0, float(_cam_cur["focus_y"]), 0.0)
	var pos := Vector3(sin(yaw) * dist, height, cos(yaw) * dist)
	var fwd := (focus - pos).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	# Aim left of the hunter so he stands on the right-hand side of the frame.
	var look := focus - right * float(_cam_cur["shift"])
	_stage_cam.look_at_from_position(pos, look, Vector3.UP)
	_stage_cam.fov = float(_cam_cur["fov"])


# ---------------------------------------------------------------------------
# Building: 3D stage
# ---------------------------------------------------------------------------

func _stage_mat(albedo: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.5
	return m


func _build_stage() -> void:
	_viewport_container = SubViewportContainer.new()
	_viewport_container.name = "StageViewport"
	_viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewport_container.stretch = true
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_viewport_container)

	_viewport = SubViewport.new()
	_viewport.name = "StageWorld"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.audio_listener_enable_3d = false
	_viewport_container.add_child(_viewport)

	# --- Dusk sky + dim ambient ------------------------------------------------
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.016, 0.011, 0.042)
	sky_mat.sky_horizon_color = Color(0.22, 0.045, 0.058)
	sky_mat.sky_curve = 0.11
	sky_mat.ground_bottom_color = Color(0.008, 0.006, 0.012)
	sky_mat.ground_horizon_color = Color(0.11, 0.028, 0.042)
	sky_mat.ground_curve = 0.07
	sky_mat.sun_angle_max = 0.0
	sky_mat.sun_curve = 0.01
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.38, 0.58)
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.name = "StageEnvironment"
	world_env.environment = env
	_viewport.add_child(world_env)

	# --- Pedestal + floor ------------------------------------------------------
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "StageFloor"
	var floor_cyl := CylinderMesh.new()
	floor_cyl.top_radius = 8.0
	floor_cyl.bottom_radius = 8.0
	floor_cyl.height = 0.08
	floor_cyl.radial_segments = 48
	floor_cyl.rings = 1
	floor_mesh.mesh = floor_cyl
	floor_mesh.position = Vector3(0.0, -0.44, 0.0)
	var floor_mat := _stage_mat(Color(0.040, 0.032, 0.052), 0.62, 0.15)
	floor_mesh.material_override = floor_mat
	_viewport.add_child(floor_mesh)

	var pedestal := MeshInstance3D.new()
	pedestal.name = "Pedestal"
	var ped_cyl := CylinderMesh.new()
	ped_cyl.top_radius = 1.55
	ped_cyl.bottom_radius = 1.90
	ped_cyl.height = 0.40
	ped_cyl.radial_segments = 56
	ped_cyl.rings = 4
	pedestal.mesh = ped_cyl
	pedestal.position = Vector3(0.0, -0.20, 0.0)
	var ped_mat := _stage_mat(Color(0.072, 0.062, 0.092), 0.46, 0.28)
	pedestal.material_override = ped_mat
	_viewport.add_child(pedestal)

	var ring := MeshInstance3D.new()
	ring.name = "PedestalRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.50
	torus.outer_radius = 1.60
	torus.rings = 72
	torus.ring_segments = 10
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.012, 0.0)
	var ring_mat := _stage_mat(Color(0.88, 0.64, 0.36), 0.30, 0.55)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.96, 0.54, 0.26)
	ring_mat.emission_energy_multiplier = 1.15
	ring.material_override = ring_mat
	_viewport.add_child(ring)

	var inner_ring := MeshInstance3D.new()
	inner_ring.name = "PedestalInnerRing"
	var torus2 := TorusMesh.new()
	torus2.inner_radius = 0.90
	torus2.outer_radius = 0.945
	torus2.rings = 56
	torus2.ring_segments = 8
	inner_ring.mesh = torus2
	inner_ring.position = Vector3(0.0, 0.006, 0.0)
	var ring2_mat := _stage_mat(Color(0.55, 0.12, 0.16), 0.35, 0.3)
	ring2_mat.emission_enabled = true
	ring2_mat.emission = Color(0.78, 0.14, 0.18)
	ring2_mat.emission_energy_multiplier = 0.75
	inner_ring.material_override = ring2_mat
	_viewport.add_child(inner_ring)

	# --- Ruined apse pillars in the background ---------------------------------
	var stone := _stage_mat(Color(0.070, 0.058, 0.086), 0.72, 0.10)
	var pillar_plan := [
		Vector3(-4.1, 1.7, -4.4), Vector3(-2.3, 1.7, -5.4), Vector3(2.1, 1.7, -5.3), Vector3(4.0, 1.7, -4.2),
	]
	for i in range(pillar_plan.size()):
		var p := MeshInstance3D.new()
		p.name = "Pillar%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(0.78, 4.6 if i % 2 == 0 else 3.7, 0.78)
		p.mesh = box
		p.position = pillar_plan[i]
		p.material_override = stone
		_viewport.add_child(p)
		var cap := MeshInstance3D.new()
		var cap_box := BoxMesh.new()
		cap_box.size = Vector3(1.02, 0.24, 1.02)
		cap.mesh = cap_box
		cap.position = pillar_plan[i] + Vector3(0.0, (2.3 if i % 2 == 0 else 1.85) + 0.02, 0.0)
		cap.material_override = stone
		_viewport.add_child(cap)

	# Broken architrave linking the two central pillars.
	var lintel := MeshInstance3D.new()
	lintel.name = "Lintel"
	var lintel_box := BoxMesh.new()
	lintel_box.size = Vector3(5.3, 0.44, 0.82)
	lintel.mesh = lintel_box
	lintel.position = Vector3(-0.1, 4.05, -5.35)
	lintel.rotation.z = -0.035
	lintel.material_override = stone
	_viewport.add_child(lintel)

	# --- Blood moon -------------------------------------------------------------
	var moon := MeshInstance3D.new()
	moon.name = "BloodMoon"
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 1.55
	moon_mesh.height = 3.1
	moon_mesh.radial_segments = 40
	moon_mesh.rings = 20
	moon.mesh = moon_mesh
	moon.position = Vector3(-2.6, 4.3, -13.0)
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color(1.0, 0.52, 0.30)
	moon_mat.emission_enabled = true
	moon_mat.emission = Color(1.0, 0.42, 0.22)
	moon_mat.emission_energy_multiplier = 1.25
	moon.material_override = moon_mat
	_viewport.add_child(moon)

	# --- Stage lighting ---------------------------------------------------------
	var key := SpotLight3D.new()
	key.name = "KeyLight"
	key.position = Vector3(2.7, 3.2, 3.9)
	key.light_color = Color(1.0, 0.90, 0.78)
	key.light_energy = 7.2
	key.spot_range = 16.0
	key.spot_angle = 30.0
	key.spot_angle_attenuation = 1.4
	key.spot_attenuation = 0.75
	key.shadow_enabled = true
	key.light_specular = 0.6
	_viewport.add_child(key)
	key.look_at_from_position(key.position, Vector3(0.0, 1.05, 0.0), Vector3.UP)

	var fill := SpotLight3D.new()
	fill.name = "CoolFill"
	fill.position = Vector3(-2.9, 2.5, 3.2)
	fill.light_color = Color(0.58, 0.64, 1.0)
	fill.light_energy = 3.0
	fill.spot_range = 14.0
	fill.spot_angle = 38.0
	fill.spot_attenuation = 0.8
	fill.shadow_enabled = false
	_viewport.add_child(fill)
	fill.look_at_from_position(fill.position, Vector3(0.0, 1.05, 0.0), Vector3.UP)

	var rim := OmniLight3D.new()
	rim.name = "CrimsonRim"
	rim.position = Vector3(0.9, 2.4, -2.5)
	rim.light_color = Color(0.98, 0.24, 0.20)
	rim.light_energy = 4.6
	rim.omni_range = 8.0
	rim.omni_attenuation = 1.25
	rim.shadow_enabled = false
	_viewport.add_child(rim)

	var rim_cool := OmniLight3D.new()
	rim_cool.name = "MoonRim"
	rim_cool.position = Vector3(-2.4, 1.5, -1.2)
	rim_cool.light_color = Color(0.48, 0.54, 1.0)
	rim_cool.light_energy = 2.6
	rim_cool.omni_range = 7.0
	rim_cool.omni_attenuation = 1.1
	_viewport.add_child(rim_cool)

	var bounce := OmniLight3D.new()
	bounce.name = "WarmBounce"
	bounce.position = Vector3(0.0, 0.25, 1.8)
	bounce.light_color = Color(1.0, 0.60, 0.42)
	bounce.light_energy = 1.1
	bounce.omni_range = 4.5
	bounce.omni_attenuation = 1.2
	_viewport.add_child(bounce)

	# --- The hunter on show -----------------------------------------------------
	_hunter = HunterModel.new()
	_hunter.name = "ShowcaseHunter"
	_viewport.add_child(_hunter)
	_hunter.position = Vector3(0.0, 0.0, 0.0)
	_hunter.rotation.y = 0.0

	_stage_cam = Camera3D.new()
	_stage_cam.name = "StageCamera"
	_stage_cam.near = 0.05
	_stage_cam.far = 80.0
	_stage_cam.fov = 31.0
	_viewport.add_child(_stage_cam)
	_stage_cam.current = true

	# --- PSX presentation pass over the stage only ----------------------------
	# The same shader and tuning constants as the world's PS2Post, drawn on a
	# CanvasLayer inside the stage's SubViewport so the hunter, pedestal and
	# blood moon pick up the low-resolution pixel grid, posterization and
	# ordered dithering while the menu's own UI stays crisp above it.
	var post_layer := CanvasLayer.new()
	post_layer.name = "StagePostLayer"
	post_layer.layer = 5
	_viewport.add_child(post_layer)
	_filter_rect = ColorRect.new()
	_filter_rect.name = "StagePost"
	_filter_rect.color = Color.WHITE
	_filter_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filter_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter_material = ShaderMaterial.new()
	_filter_material.shader = load("res://shaders/ps2.gdshader")
	_filter_material.set_shader_parameter("virtual_height", PS2Post.VIRTUAL_HEIGHT)
	_filter_material.set_shader_parameter("color_levels", PS2Post.COLOR_LEVELS)
	_filter_material.set_shader_parameter("dither_strength", PS2Post.DITHER_STRENGTH)
	_filter_material.set_shader_parameter("contrast", PS2Post.CONTRAST)
	_filter_material.set_shader_parameter("saturation", PS2Post.SATURATION)
	_filter_rect.material = _filter_material
	_filter_rect.visible = GameSettings.psx_filter
	post_layer.add_child(_filter_rect)


# ---------------------------------------------------------------------------
# Building: UI
# ---------------------------------------------------------------------------

func _flat(bg: Color, border: Color, width: int = 1, radius: int = 2, pad_h: int = 14, pad_v: int = 8, left_bar: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if left_bar > 0:
		sb.border_width_left = left_bar
		sb.border_color = border
	return sb


func _label(text: String, font: Font, size_px: int, color: Color, outline: int = 4, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.015, 0.008, 0.02, 0.88))
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(fill_color: Color, height: float = 8.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.035, 0.024, 0.042, 0.88)
	bg.border_color = Color(0.62, 0.46, 0.34, 0.45)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.border_color = Color(1.0, 0.72, 0.56, 0.35)
	fill.border_width_top = 1
	fill.set_corner_radius_all(1)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _gradient_tex(colors: Array, offsets: Array, horizontal: bool) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 256 if horizontal else 4
	tex.height = 4 if horizontal else 256
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(1, 0) if horizontal else Vector2(0, 1)
	return tex


func _shade(colors: Array, offsets: Array, horizontal: bool, rect_anchors: Array) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = _gradient_tex(colors, offsets, horizontal)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.anchor_left = float(rect_anchors[0])
	tr.anchor_top = float(rect_anchors[1])
	tr.anchor_right = float(rect_anchors[2])
	tr.anchor_bottom = float(rect_anchors[3])
	tr.offset_left = float(rect_anchors[4])
	tr.offset_top = float(rect_anchors[5])
	tr.offset_right = float(rect_anchors[6])
	tr.offset_bottom = float(rect_anchors[7])
	_root.add_child(tr)
	return tr


func _section(title: String, right_text: String = "") -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_l := _label(title, f_caps_med, 13, C_GOLD, 4)
	h.add_child(title_l)
	var rule := ColorRect.new()
	rule.color = Color(0.80, 0.58, 0.38, 0.30)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(rule)
	if right_text != "":
		var right_l := _label(right_text, f_caps_small, 10, C_MUTED, 3)
		h.add_child(right_l)
	return h


func _build() -> void:
	_root = Control.new()
	_root.name = "CharacterRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_build_stage()

	# Left readability shade, top bar shade, bottom hint shade.
	_shade([Color(0.012, 0.007, 0.018, 0.97), Color(0.014, 0.008, 0.020, 0.90), Color(0.014, 0.008, 0.020, 0.0)],
		[0.0, 0.56, 1.0], true, [0.0, 0.0, 0.74, 1.0, 0.0, 0.0, 0.0, 0.0])
	_shade([Color(0.012, 0.007, 0.018, 0.88), Color(0.012, 0.007, 0.018, 0.42), Color(0.012, 0.007, 0.018, 0.0)],
		[0.0, 0.55, 1.0], false, [0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 160.0])
	_shade([Color(0.012, 0.007, 0.018, 0.0), Color(0.012, 0.007, 0.018, 0.72)],
		[0.0, 1.0], false, [0.0, 1.0, 1.0, 1.0, 0.0, -96.0, 0.0, 0.0])

	# Brief gold flash over the stage when a tab is chosen.
	_flash = ColorRect.new()
	_flash.name = "TabFlash"
	_flash.color = Color(0.95, 0.80, 0.62, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_flash)

	# --- Header: brand, tab bar, soul chips -----------------------------------
	var brand := VBoxContainer.new()
	brand.name = "Brand"
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.add_theme_constant_override("separation", -2)
	brand.position = Vector2(56, 18)
	_root.add_child(brand)
	var brand_title := _label("CRIMSON VESPER", f_title, 26, C_IVORY, 5)
	brand_title.add_theme_color_override("font_shadow_color", Color(0.50, 0.04, 0.07, 0.6))
	brand_title.add_theme_constant_override("shadow_offset_x", 2)
	brand_title.add_theme_constant_override("shadow_offset_y", 3)
	brand.add_child(brand_title)
	brand.add_child(_label("THE HUNTER'S RECORD", f_caps_wide, 10, C_GOLD, 3))

	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "TabBar"
	_tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_tab_bar.add_theme_constant_override("separation", 6)
	_tab_bar.anchor_left = 0.5
	_tab_bar.anchor_right = 0.5
	_tab_bar.offset_left = -356.0
	_tab_bar.offset_right = 356.0
	_tab_bar.offset_top = 12.0
	_tab_bar.offset_bottom = 74.0
	_root.add_child(_tab_bar)
	for i in range(TABS.size()):
		var slot := VBoxContainer.new()
		slot.name = "TabSlot_%s" % str(TABS[i]["id"])
		slot.custom_minimum_size = Vector2(172, 58)
		slot.add_theme_constant_override("separation", 0)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var btn := Button.new()
		btn.name = "Tab_%s" % str(TABS[i]["id"])
		btn.text = str(TABS[i]["label"])
		btn.custom_minimum_size = Vector2(172, 46)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", f_caps_med)
		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_color_override("font_color", Color(0.74, 0.68, 0.64, 0.86))
		btn.add_theme_color_override("font_hover_color", Color(0.98, 0.90, 0.76))
		btn.add_theme_color_override("font_pressed_color", C_GOLD)
		btn.add_theme_stylebox_override("normal", _flat(Color(0.06, 0.04, 0.055, 0.0), Color(0, 0, 0, 0), 0, 2, 8, 4))
		btn.add_theme_stylebox_override("hover", _flat(Color(0.14, 0.07, 0.07, 0.72), Color(0.80, 0.58, 0.38, 0.35), 1, 2, 8, 4))
		btn.add_theme_stylebox_override("pressed", _flat(Color(0.18, 0.07, 0.07, 0.85), Color(0.92, 0.68, 0.42, 0.85), 1, 2, 8, 4))
		btn.pressed.connect(_on_tab_pressed.bind(i))
		btn.mouse_entered.connect(_on_tab_hover.bind(i))
		slot.add_child(btn)
		var line := ColorRect.new()
		line.name = "TabLine"
		line.custom_minimum_size = Vector2(100, 2)
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		line.color = Color(0, 0, 0, 0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(line)
		_tab_bar.add_child(slot)
		_tab_buttons.append(btn)
		_tab_underlines.append(line)

	var header_rule := ColorRect.new()
	header_rule.name = "HeaderRule"
	header_rule.color = Color(0.80, 0.58, 0.38, 0.16)
	header_rule.anchor_left = 0.0
	header_rule.anchor_right = 1.0
	header_rule.anchor_top = 0.0
	header_rule.offset_left = 0.0
	header_rule.offset_right = 0.0
	header_rule.offset_top = 78.0
	header_rule.offset_bottom = 79.0
	header_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(header_rule)

	var chips := HBoxContainer.new()
	chips.name = "SoulChips"
	chips.alignment = BoxContainer.ALIGNMENT_END
	chips.add_theme_constant_override("separation", 10)
	chips.anchor_left = 1.0
	chips.anchor_right = 1.0
	chips.offset_left = -420.0
	chips.offset_right = -56.0
	chips.offset_top = 26.0
	chips.offset_bottom = 58.0
	_root.add_child(chips)
	var level_chip := PanelContainer.new()
	level_chip.add_theme_stylebox_override("panel", _flat(Color(0.055, 0.036, 0.045, 0.86), Color(0.86, 0.70, 0.48, 0.45), 1, 2, 14, 5))
	chips.add_child(level_chip)
	_level_chip_label = _label("SOUL LEVEL  1", f_caps_med, 11, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
	level_chip.add_child(_level_chip_label)
	var blood_chip := PanelContainer.new()
	blood_chip.add_theme_stylebox_override("panel", _flat(Color(0.070, 0.032, 0.038, 0.86), Color(0.86, 0.40, 0.38, 0.45), 1, 2, 14, 5))
	chips.add_child(blood_chip)
	_blood_chip_label = _label("BLOOD  0", f_caps_med, 11, C_ROSE, 3, HORIZONTAL_ALIGNMENT_CENTER)
	blood_chip.add_child(_blood_chip_label)

	# --- Left column: scrollable record pages ---------------------------------
	_scroll = ScrollContainer.new()
	_scroll.name = "MenuScroll"
	_scroll.anchor_left = 0.0
	_scroll.anchor_top = 0.0
	_scroll.anchor_right = 0.0
	_scroll.anchor_bottom = 1.0
	_scroll.offset_left = 56.0
	_scroll.offset_top = 104.0
	_scroll.offset_right = 602.0
	_scroll.offset_bottom = -44.0
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_root.add_child(_scroll)
	var scroll_bar := _scroll.get_v_scroll_bar()
	scroll_bar.custom_minimum_size = Vector2(5, 0)
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.10, 0.07, 0.09, 0.55)
	sb_bg.set_corner_radius_all(2)
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.80, 0.58, 0.38, 0.65)
	sb_grab.set_corner_radius_all(2)
	scroll_bar.add_theme_stylebox_override("scroll", sb_bg)
	scroll_bar.add_theme_stylebox_override("grabber", sb_grab)
	scroll_bar.add_theme_stylebox_override("grabber_highlight", sb_grab)
	scroll_bar.add_theme_stylebox_override("grabber_pressed", sb_grab)

	_content_holder = VBoxContainer.new()
	_content_holder.name = "Pages"
	_content_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_holder.add_theme_constant_override("separation", 0)
	_content_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_content_holder)

	_add_page(_build_character_page())
	_add_page(_build_weapon_page())
	_add_page(_build_gear_page())
	_add_page(_build_talents_page())

	# --- Footer hint ------------------------------------------------------------
	_hint_label = _label("A / D  ·  SWITCH TAB        W / S  ·  SELECT        ESC / C  ·  CLOSE",
		f_caps_small, 11, Color(0.72, 0.64, 0.60, 0.9), 3)
	_hint_label.name = "QuickHint"
	_hint_label.anchor_left = 0.0
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_left = 56.0
	_hint_label.offset_right = 820.0
	_hint_label.offset_top = -34.0
	_hint_label.offset_bottom = -14.0
	_root.add_child(_hint_label)

	_style_tabs()
	refresh(_level, _blood, _stats, _cost, _hp, _max_hp)


func _add_page(page: VBoxContainer) -> void:
	var idx := _tab_roots.size()
	page.name = "Page_%s" % str(TAB_IDS[idx])
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.visible = false
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_holder.add_child(page)
	_tab_roots.append(page)


func _panel_box(pad_h: int = 16, pad_v: int = 12, bar: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(Color(0.040, 0.028, 0.038, 0.80), Color(0.62, 0.44, 0.32, 0.45), 1, 2, pad_h, pad_v, bar))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# ---- CHARACTER page ---------------------------------------------------------

func _build_character_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 9)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Soul level + banked blood card.
	var card := _panel_box(18, 12, 3)
	var card_sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	if card_sb != null:
		card_sb.border_color = Color(0.72, 0.34, 0.30, 0.80)
	page.add_child(card)
	var card_h := HBoxContainer.new()
	card_h.add_theme_constant_override("separation", 18)
	card_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(card_h)
	var lvl_v := VBoxContainer.new()
	lvl_v.add_theme_constant_override("separation", -6)
	lvl_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_h.add_child(lvl_v)
	lvl_v.add_child(_label("SOUL LEVEL", f_caps_med, 11, C_GOLD, 3))
	_level_big_label = _label("1", f_title, 58, C_IVORY, 6)
	_level_big_label.name = "LevelValue"
	_level_big_label.add_theme_color_override("font_shadow_color", Color(0.45, 0.05, 0.08, 0.55))
	_level_big_label.add_theme_constant_override("shadow_offset_y", 3)
	lvl_v.add_child(_level_big_label)
	var card_spacer := Control.new()
	card_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_h.add_child(card_spacer)
	var blood_v := VBoxContainer.new()
	blood_v.alignment = BoxContainer.ALIGNMENT_CENTER
	blood_v.add_theme_constant_override("separation", 0)
	blood_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_h.add_child(blood_v)
	blood_v.add_child(_label("BANKED BLOOD", f_caps_med, 11, C_MUTED, 3, HORIZONTAL_ALIGNMENT_RIGHT))
	_blood_big_label = _label("0", f_title, 36, C_ROSE, 5, HORIZONTAL_ALIGNMENT_RIGHT)
	_blood_big_label.name = "BloodValue"
	blood_v.add_child(_blood_big_label)
	_cost_line = _label("Next offering  ·  45 blood", f_body_i, 16, Color(0.84, 0.76, 0.70, 0.92), 3, HORIZONTAL_ALIGNMENT_RIGHT)
	blood_v.add_child(_cost_line)
	_offering_bar = _bar(Color(0.70, 0.16, 0.19, 0.95), 7.0)
	_offering_bar.name = "OfferingBar"
	_offering_bar.custom_minimum_size = Vector2(190, 7)
	_offering_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	blood_v.add_child(_offering_bar)

	# Vitality row.
	var vit_panel := _panel_box(16, 9)
	page.add_child(vit_panel)
	var vit_v := VBoxContainer.new()
	vit_v.add_theme_constant_override("separation", 5)
	vit_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vit_panel.add_child(vit_v)
	var vit_h := HBoxContainer.new()
	vit_h.add_theme_constant_override("separation", 8)
	vit_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vit_v.add_child(vit_h)
	vit_h.add_child(_label("VITALITY", f_caps_med, 11, C_GOLD, 3))
	var vit_sp := Control.new()
	vit_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vit_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vit_h.add_child(vit_sp)
	_vitality_label = _label("100 / 100", f_caps_med, 12, C_IVORY, 3, HORIZONTAL_ALIGNMENT_RIGHT)
	vit_h.add_child(_vitality_label)
	_vitality_bar = _bar(Color(0.76, 0.16, 0.18, 0.96), 9.0)
	_vitality_bar.name = "VitalityBar"
	vit_v.add_child(_vitality_bar)

	# Attributes.
	page.add_child(_section("ATTRIBUTES", "D&D ABILITY SCORES"))
	for i in range(STATS.size()):
		var row := PanelContainer.new()
		row.name = "StatRow_%s" % str(STATS[i]["id"])
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		var abbr := _label(str(STATS[i]["abbr"]), f_caps_med, 13, C_GOLD, 3)
		abbr.custom_minimum_size = Vector2(46, 0)
		h.add_child(abbr)
		var nm := _label(str(STATS[i]["name"]), f_caps_med, 13, C_IVORY, 3)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		var val := _label("10", f_title, 21, C_IVORY, 4, HORIZONTAL_ALIGNMENT_RIGHT)
		val.custom_minimum_size = Vector2(44, 0)
		h.add_child(val)
		var mod := _label("+0", f_caps_med, 12, Color(0.78, 0.68, 0.62, 0.9), 3, HORIZONTAL_ALIGNMENT_CENTER)
		mod.custom_minimum_size = Vector2(52, 0)
		h.add_child(mod)
		row.gui_input.connect(_on_stat_gui_input.bind(i))
		row.mouse_entered.connect(_on_stat_hover.bind(i))
		page.add_child(row)
		_stat_rows.append({"panel": row, "value": val, "mod": mod})

	var desc_panel := _panel_box(16, 9)
	page.add_child(desc_panel)
	_stat_desc_label = _label("", f_body_i, 17, Color(0.86, 0.80, 0.76, 0.94), 3)
	_stat_desc_label.name = "StatDescription"
	_stat_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stat_desc_label.custom_minimum_size = Vector2(0, 44)
	desc_panel.add_child(_stat_desc_label)

	return page


func _modifier(score: int) -> int:
	return floori((score - 10) / 2.0)


func _paint_stat_rows() -> void:
	for i in range(_stat_rows.size()):
		var row: PanelContainer = _stat_rows[i]["panel"]
		var selected := i == _selected_stat
		var bg := Color(0.045, 0.032, 0.042, 0.72)
		var border := Color(0.42, 0.34, 0.30, 0.45)
		if selected:
			bg = Color(0.14, 0.050, 0.058, 0.95)
			border = Color(0.95, 0.66, 0.42, 0.92)
		var sb := _flat(bg, border, 1, 2, 14, 4, 3 if selected else 0)
		row.add_theme_stylebox_override("panel", sb)
		var abbr_label := row.get_child(0).get_child(0) as Label
		if abbr_label != null:
			abbr_label.add_theme_color_override("font_color", C_GOLD if selected else Color(0.76, 0.62, 0.44, 0.9))
	if _stat_desc_label != null and _selected_stat >= 0 and _selected_stat < STATS.size():
		var info: Dictionary = STATS[_selected_stat]
		var stat_id := str(info["id"])
		var score := int(_stats.get(stat_id, 10))
		_stat_desc_label.text = "%s  (%s)  —  modifier %+d\n%s" % [str(info["name"]), str(info["abbr"]), _modifier(score), str(info["desc"])]


func _select_stat(index: int, silent: bool = false) -> void:
	if STATS.is_empty():
		return
	var count := STATS.size()
	var next := ((index % count) + count) % count
	if next == _selected_stat:
		return
	_selected_stat = next
	_paint_stat_rows()
	if not silent:
		_play_ui("play_ui_hover")


func _on_stat_gui_input(event: InputEvent, i: int) -> void:
	if not _open or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		_selected_stat = i
		_paint_stat_rows()
		_play_ui("play_ui_confirm")


func _on_stat_hover(i: int) -> void:
	if _open and i != _selected_stat:
		_selected_stat = i
		_paint_stat_rows()


# ---- WEAPON page ------------------------------------------------------------

func _build_weapon_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 9)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var head := _label("VESPER", f_title, 44, C_IVORY, 6)
	head.add_theme_color_override("font_shadow_color", Color(0.45, 0.05, 0.08, 0.55))
	head.add_theme_constant_override("shadow_offset_y", 3)
	page.add_child(head)
	page.add_child(_label("GREATSWORD  ·  THE EVENING BLADE", f_caps_med, 12, C_GOLD, 3))
	var flavor := _label("A dhampir's greatsword, heavy as a verdict. Its fuller drinks the moonlight and gives it back as a cold blue edge.", f_body_i, 19, Color(0.86, 0.79, 0.74, 0.92), 3)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(flavor)

	# Summary chips built from the real attack table.
	var dmg_min := 9999.0
	var dmg_max := 0.0
	var reach := 0.0
	for a in HunterPlayer.ATTACKS:
		dmg_min = minf(dmg_min, float(a["damage"]))
		dmg_max = maxf(dmg_max, float(a["damage"]))
		reach = maxf(reach, float(a["range"]))
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(chips)
	chips.add_child(_weapon_chip("DAMAGE", "%d – %d" % [roundi(dmg_min), roundi(dmg_max)]))
	chips.add_child(_weapon_chip("HITS", "%d" % HunterPlayer.ATTACKS.size()))
	chips.add_child(_weapon_chip("REACH", "%.1f m" % reach))

	page.add_child(_section("FIVE-HIT CHAIN", "TAP ATTACK TO CONTINUE"))
	var romans := ["I", "II", "III", "IV", "V"]
	for i in range(HunterPlayer.ATTACKS.size()):
		var attack: Dictionary = HunterPlayer.ATTACKS[i]
		var panel := _panel_box(14, 8)
		page.add_child(panel)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(h)
		var num := _label(str(romans[i]), f_caps_med, 13, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
		num.custom_minimum_size = Vector2(28, 0)
		num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(num)
		var txt := VBoxContainer.new()
		txt.add_theme_constant_override("separation", -2)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(txt)
		txt.add_child(_label(str(attack["name"]).to_upper(), f_caps_med, 14, C_IVORY, 3))
		var note := _label(str(ATTACK_NOTES[mini(i, ATTACK_NOTES.size() - 1)]), f_body_i, 17, C_MUTED, 3)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.add_child(note)
		var dmg := _label("%d" % roundi(float(attack["damage"])), f_title, 22, C_ROSE, 4, HORIZONTAL_ALIGNMENT_RIGHT)
		dmg.custom_minimum_size = Vector2(52, 0)
		dmg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dmg)

	var foot := _label("Each swing steps the hunter forward. The fifth — Vesper's Verdict — ends anything still standing.", f_body_i, 17, Color(0.78, 0.70, 0.66, 0.88), 3)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(foot)
	return page


func _weapon_chip(caption: String, value: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(Color(0.052, 0.036, 0.046, 0.82), Color(0.62, 0.44, 0.32, 0.45), 1, 2, 14, 7))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(_label(caption, f_caps_small, 10, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(_label(value, f_title, 20, C_IVORY, 4, HORIZONTAL_ALIGNMENT_CENTER))
	return p


# ---- GEAR page --------------------------------------------------------------

func _build_gear_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 9)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var head := _label("PANOPLY", f_title, 44, C_IVORY, 6)
	head.add_theme_color_override("font_shadow_color", Color(0.45, 0.05, 0.08, 0.55))
	head.add_theme_constant_override("shadow_offset_y", 3)
	page.add_child(head)
	page.add_child(_label("WORN ON THE ROAD TO CHAYTHE", f_caps_med, 12, C_GOLD, 3))
	var flavor := _label("Scavenged, mended and worn thin by the road - every piece has outlived a night that should have killed him.", f_body_i, 19, Color(0.86, 0.79, 0.74, 0.92), 3)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(flavor)

	page.add_child(_section("ATTIRE", "EQUIPPED"))
	for i in range(GEAR_ITEMS.size()):
		var item: Dictionary = GEAR_ITEMS[i]
		var panel := _panel_box(14, 8)
		page.add_child(panel)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(h)
		var badge := _label(str(item["badge"]), f_caps_small, 10, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
		badge.custom_minimum_size = Vector2(56, 22)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(badge)
		var txt := VBoxContainer.new()
		txt.add_theme_constant_override("separation", -2)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(txt)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt.add_child(top)
		var nm := _label(str(item["name"]), f_caps_med, 13, C_IVORY, 3)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nm)
		top.add_child(_label(str(item["tier"]), f_caps_small, 9, C_GOLD, 3, HORIZONTAL_ALIGNMENT_RIGHT))
		var desc := _label(str(item["desc"]), f_body_i, 17, C_MUTED, 3)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.add_child(desc)

	var foot := _label("No enchantments, no relics — only what the hunter carries.", f_body_i, 17, Color(0.78, 0.70, 0.66, 0.88), 3)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(foot)
	return page


# ---- TALENTS page -----------------------------------------------------------

func _build_talents_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var head := _label("TALENTS", f_title, 44, C_IVORY, 6)
	head.add_theme_color_override("font_shadow_color", Color(0.45, 0.05, 0.08, 0.55))
	head.add_theme_constant_override("shadow_offset_y", 3)
	page.add_child(head)
	page.add_child(_label("DISCIPLINE  ·  SOUL FEATS", f_caps_med, 12, C_GOLD, 3))
	var flavor := _label("What the hunter has mastered - and what the blood may yet awaken.", f_body_i, 19, Color(0.86, 0.79, 0.74, 0.92), 3)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(flavor)

	page.add_child(_section("DISCIPLINE", "MASTERED"))
	for i in range(DISCIPLINE.size()):
		var item: Dictionary = DISCIPLINE[i]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(h)
		var dot := _label("·", f_title, 20, C_GOLD, 3, HORIZONTAL_ALIGNMENT_CENTER)
		dot.custom_minimum_size = Vector2(14, 0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(v)
		v.add_child(_label(str(item["name"]), f_caps_med, 13, C_IVORY, 3))
		var desc := _label(str(item["desc"]), f_body_i, 17, C_MUTED, 3)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(desc)

	page.add_child(_section("SOUL FEATS", "REACH AN ATTRIBUTE OF 12"))
	for i in range(FEATS.size()):
		var feat: Dictionary = FEATS[i]
		var row := PanelContainer.new()
		row.name = "Feat_%s" % str(feat["stat"])
		row.add_theme_stylebox_override("panel", _flat(Color(0.042, 0.030, 0.040, 0.66), Color(0.42, 0.34, 0.30, 0.38), 1, 2, 12, 5))
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		var name_l := _label(str(feat["name"]), f_caps_small, 12, C_DIM, 3)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(name_l)
		var state_l := _label("LOCKED  ·  10 / 12", f_caps_small, 10, Color(0.62, 0.50, 0.48, 0.85), 3, HORIZONTAL_ALIGNMENT_RIGHT)
		h.add_child(state_l)
		_feat_name_labels.append(name_l)
		_feat_state_labels.append(state_l)
	return page


func _refresh_feats() -> void:
	for i in range(_feat_state_labels.size()):
		var feat: Dictionary = FEATS[i]
		var stat_id := str(feat["stat"])
		var threshold := int(feat["threshold"])
		var score := int(_stats.get(stat_id, 10))
		var unlocked := score >= threshold
		if unlocked:
			_feat_state_labels[i].text = "UNLOCKED"
			_feat_state_labels[i].add_theme_color_override("font_color", C_GOLD)
			_feat_name_labels[i].add_theme_color_override("font_color", C_IVORY)
		else:
			_feat_state_labels[i].text = "LOCKED  ·  %d / %d" % [score, threshold]
			_feat_state_labels[i].add_theme_color_override("font_color", Color(0.66, 0.52, 0.50, 0.88))
			_feat_name_labels[i].add_theme_color_override("font_color", C_DIM)


func _style_tabs() -> void:
	for i in range(_tab_buttons.size()):
		var active := i == _active_tab
		var btn := _tab_buttons[i]
		btn.add_theme_color_override("font_color", C_IVORY if active else Color(0.72, 0.66, 0.62, 0.82))
		btn.add_theme_stylebox_override("normal", _flat(Color(0.10, 0.048, 0.055, 0.78) if active else Color(0.06, 0.04, 0.055, 0.0),
			Color(0.82, 0.58, 0.38, 0.42) if active else Color(0, 0, 0, 0), 1 if active else 0, 2, 8, 4))
		var line := _tab_underlines[i]
		line.color = C_GOLD if active else Color(0, 0, 0, 0)


func _on_tab_pressed(i: int) -> void:
	if _open:
		select_tab(i)


func _on_tab_hover(i: int) -> void:
	if _open and i != _active_tab:
		_play_ui("play_ui_hover")


# ---------------------------------------------------------------------------
# Input: A/D or arrows switch tabs, W/S selects an attribute, Esc/Tab/C closes
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _open:
		return
	# F2 (or the bound toggle_filter input) still flips the PSX filter while
	# the menu is open, so both the frozen world and the stage update live.
	if event.is_action_pressed("toggle_filter") and not event.is_echo():
		get_viewport().set_input_as_handled()
		var scene := get_tree().current_scene
		if scene != null and scene.has_method("_toggle_psx_filter"):
			scene.call("_toggle_psx_filter")
		set_filter_enabled(GameSettings.psx_filter)
		return
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var code := key.keycode if key.keycode != 0 else key.physical_keycode
	if event.is_action_pressed("character_menu") or code == KEY_ESCAPE or code == KEY_TAB:
		get_viewport().set_input_as_handled()
		close(false)
		return
	match code:
		KEY_LEFT, KEY_A:
			get_viewport().set_input_as_handled()
			select_tab((_active_tab - 1 + TABS.size()) % TABS.size())
		KEY_RIGHT, KEY_D:
			get_viewport().set_input_as_handled()
			select_tab((_active_tab + 1) % TABS.size())
		KEY_1, KEY_2, KEY_3, KEY_4:
			get_viewport().set_input_as_handled()
			select_tab(int(code - KEY_1))
		KEY_UP, KEY_W:
			get_viewport().set_input_as_handled()
			if _active_tab == 0:
				_select_stat(_selected_stat - 1)
			else:
				select_tab((_active_tab - 1 + TABS.size()) % TABS.size())
		KEY_DOWN, KEY_S:
			get_viewport().set_input_as_handled()
			if _active_tab == 0:
				_select_stat(_selected_stat + 1)
			else:
				select_tab((_active_tab + 1) % TABS.size())


func _play_ui(method: String) -> void:
	if not is_inside_tree():
		return
	var audio := get_tree().root.get_node_or_null("Audio")
	if audio != null and audio.has_method(method):
		audio.call(method)
