class_name BridgeGhoul
extends CharacterBody3D
## Procedural ghoul. A hunched, ember-eyed undead that shambles along the Moon
## Bridge — and off it, chasing the hunter along the path or up the cathedral
## stair — rakes with its claws when the hunter comes close, flinches under
## lighter blows, staggers under heavy ones and collapses when slain. Hunter
## hits also fill its white break meter; a full meter stuns it for 1 s and makes
## it vulnerable (taking extra damage) for 5 s. Normal ghouls leave a drainable
## husk; bosses dissolve on death. Stats come from
## res://resource/enemies/ghoul.tres (or thorn_warden.tres for the boss).
## All motion is procedural (no imported clips).

signal damaged(amount: float, world_pos: Vector3, step: int)
signal died(ghoul: BridgeGhoul)
signal attack_evaded(world_pos: Vector3)
signal freed(ghoul: BridgeGhoul)
## Emitted the instant a telegraphed claw attack releases into its strike.
signal swung(world_pos: Vector3, variant: int)
## Emitted the instant the break meter fills and the ghoul is stunned.
signal broke(world_pos: Vector3)

enum State { IDLE, CHASE, ATTACK, STAGGER, DEAD }

const MAX_HP := 112.0
const GRAVITY := 19.0
const AGGRO_RANGE := 12.5
const LEASH_RANGE := 26.0
const CHASE_SPEED := 1.85
const TURN_RATE := 5.0
const ATTACK_TRIGGER := 2.45
const ATTACK_REACH := 3.05
const ATTACK_HALF_ARC := deg_to_rad(62.0)
## If the ghoul is lured over an edge into the ravine, return it to its post.
const FALL_RECLAIM_Y := -2.3
const DISSOLVE_START := 3.4
const DISSOLVE_END := 5.0

## Two telegraphed claw attacks. `windup` gives the hunter time to read the
## tell (the eyes flare and the arms coil), `strike` is the lunge, `recover`
## is the punish window.
const ATTACKS := [
	{"name": "Rake", "windup": 0.46, "strike": 0.16, "recover": 0.62, "hit_at": 0.05, "damage": 20.0, "lunge": 0.95},
	{"name": "Slam", "windup": 0.62, "strike": 0.16, "recover": 0.82, "hit_at": 0.045, "damage": 26.0, "lunge": 1.20},
]

var player: HunterPlayer
var fx_parent: Node3D
## QA / capture hook: a passive ghoul stays aware of the hunter (so it will not
## walk home or regenerate) but never chases or attacks.
var passive := false
var spawn_point := Vector3(0.0, 0.05, -27.0)
var home_yaw := 0.0

var hp := MAX_HP
## Per-instance stats (loaded from resource/enemies/*.tres by the spawners).
## Defaults mirror ghoul.tres so a bare BridgeGhoul.new() still works in tests.
var stats: EnemyStats = null
var max_hp := MAX_HP
var display_name := "GHOUL"
var attack := 20.0
var heavy_attack := 26.0
var defense := 0.0
var break_threshold := 100.0
## Current break meter (0..break_threshold); fills on hunter hits and resets
## when the enemy breaks.
var break_meter := 0.0
## Remaining break stun and vulnerability windows in seconds.
var stun_time := 0.0
var vulnerable_time := 0.0
var blood_reward := 120
var boss := false
var felled_text := "GHOUL SLAIN"
## Slain non-boss ghouls hold their shape until the hunter drains their blood
## (or a boss dissolves on its own); once harvested they crumble into ash.
var harvested := false
var state: int = State.IDLE
var state_time := 0.0
var attack_variant := 0
var attack_cooldown := 0.7
var attack_hit_done := false
var attack_fx_done := false
var stagger_duration := 0.24
var knock := Vector3.ZERO
var flash := 0.0
## White-gold break detonation glow (1 -> 0 over half a second).
var break_flash := 0.0
var bar_timer := 0.0
var death_time := 0.0
var attacks_landed := 0
var attacks_evaded := 0
## Frozen solid during the hunter's ultimate choreography: no AI, physics,
## timers or contact damage until thawed.
var frozen := false

var model: Node3D
var rig: Node3D
var hips: Node3D
var torso: Node3D
var head: Node3D
var sh_l: Node3D
var sh_r: Node3D
var el_l: Node3D
var el_r: Node3D
var hand_l: Node3D
var hand_r: Node3D
var th_l: Node3D
var th_r: Node3D
var kn_l: Node3D
var kn_r: Node3D
var eye_light: OmniLight3D

var m_skin: StandardMaterial3D
var m_skin_dark: StandardMaterial3D
var m_rag: StandardMaterial3D
var m_cloth: StandardMaterial3D
var m_bone: StandardMaterial3D
var m_claw: StandardMaterial3D
var m_hair: StandardMaterial3D
var m_eye: StandardMaterial3D
var flash_mats: Array = []
var world_bar: EnemyWorldBar = null

var _t := 0.0
var _phase := 0.0
var _walking_home := false
var _next_variant := 0
var _stagger_side := 1.0
var _cur: Dictionary = {}
var _death_sign := -1.0
var _dissolve_started := false
var _ash_particles: CPUParticles3D


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.5
	safe_margin = 0.02
	var col := CollisionShape3D.new()
	col.name = "GhoulCapsule"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0.0, 0.9, 0.0)
	add_child(col)

	_make_materials()
	_build_model()
	_cur = _rest_pose(0.0)
	_apply_pose(_cur)

	world_bar = EnemyWorldBar.new()
	world_bar.position = Vector3(0.0, 2.18, 0.0)
	add_child(world_bar)
	_update_world_bar()

	global_position = spawn_point
	model.rotation.y = home_yaw


func _mat(albedo: Color, rough: float, metal: float = 0.0, rim: float = 0.0, rim_tint: float = 0.5, cull_disabled: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.4
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = rim_tint
	if cull_disabled:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _make_materials() -> void:
	m_skin = _mat(Color(0.42, 0.46, 0.44), 0.82, 0.0, 0.32, 0.55)
	m_skin_dark = _mat(Color(0.24, 0.27, 0.29), 0.88, 0.0, 0.24, 0.5)
	m_rag = _mat(Color(0.115, 0.085, 0.095), 0.94, 0.0, 0.22, 0.5, true)
	m_cloth = _mat(Color(0.21, 0.075, 0.075), 0.9, 0.0, 0.28, 0.6, true)
	m_bone = _mat(Color(0.68, 0.64, 0.54), 0.62, 0.0, 0.22, 0.4)
	m_claw = _mat(Color(0.15, 0.125, 0.12), 0.34, 0.28, 0.3, 0.5)
	m_hair = _mat(Color(0.045, 0.04, 0.05), 0.85, 0.0, 0.25, 0.5)
	m_eye = _mat(Color(0.25, 0.06, 0.02), 0.3)
	m_eye.emission_enabled = true
	m_eye.emission = Color(1.0, 0.36, 0.10)
	m_eye.emission_energy_multiplier = 5.0
	flash_mats = [m_skin, m_skin_dark, m_rag, m_cloth, m_bone, m_hair, m_claw]
	for fm in flash_mats:
		var mm: StandardMaterial3D = fm
		mm.emission_enabled = true
		mm.emission = Color(1.0, 0.34, 0.2)
		mm.emission_energy_multiplier = 0.0


func _build_model() -> void:
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	rig = Node3D.new()
	rig.name = "Rig"
	model.add_child(rig)

	# --- Pelvis & ragged wrappings -------------------------------------------
	hips = Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0.0, 0.97, 0.0)
	rig.add_child(hips)
	MeshKit.capsule(hips, 0.185, 0.36, Vector3(0, -0.01, 0), m_rag, Vector3.ZERO, Vector3(1.12, 1.0, 0.84), "Pelvis")
	MeshKit.box(hips, Vector3(0.30, 0.46, 0.035), Vector3(0, -0.30, 0.135), m_cloth, Vector3(0.10, 0, 0.04), "LoinFront")
	MeshKit.box(hips, Vector3(0.24, 0.36, 0.03), Vector3(0.03, -0.25, 0.15), m_rag, Vector3(0.16, 0.1, -0.10), "LoinFrontTatter")
	MeshKit.box(hips, Vector3(0.34, 0.52, 0.035), Vector3(0, -0.33, -0.135), m_cloth, Vector3(-0.12, 0, -0.03), "LoinBack")
	MeshKit.box(hips, Vector3(0.26, 0.42, 0.03), Vector3(-0.05, -0.29, -0.15), m_rag, Vector3(-0.18, 0.1, 0.08), "LoinBackTatter")
	for side in [-1.0, 1.0]:
		MeshKit.box(hips, Vector3(0.03, 0.38, 0.26), Vector3(side * 0.205, -0.24, 0.0), m_cloth, Vector3(0, 0, side * -0.08), "HipWrap")
	var belt := MeshKit.torus(hips, 0.195, 0.24, Vector3(0, 0.085, 0.0), m_bone, Vector3.ZERO, 14, 5, "BeltRope")
	belt.scale = Vector3(1.0, 0.75, 0.86)

	# --- Torso: exposed ribs, sternum, spine spurs, tattered shroud ----------
	torso = Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0.0, 0.10, 0.0)
	hips.add_child(torso)
	MeshKit.capsule(torso, 0.135, 0.40, Vector3(0, 0.12, 0.0), m_skin_dark, Vector3.ZERO, Vector3(1.0, 1.0, 0.82), "Spine")
	MeshKit.capsule(torso, 0.205, 0.50, Vector3(0, 0.40, 0.01), m_skin, Vector3.ZERO, Vector3(1.10, 1.0, 0.80), "Ribcage")
	for i in range(4):
		var ry := 0.28 + float(i) * 0.078
		for side in [-1.0, 1.0]:
			MeshKit.box(torso, Vector3(0.185 - float(i) * 0.012, 0.022, 0.034), Vector3(side * 0.095, ry, 0.148 - float(i) * 0.006), m_bone, Vector3(0.0, side * -0.42, side * 0.20), "Rib")
	MeshKit.box(torso, Vector3(0.03, 0.30, 0.035), Vector3(0, 0.38, 0.168), m_bone, Vector3.ZERO, "Sternum")
	for i in range(5):
		MeshKit.cone(torso, 0.034, 0.16 + 0.02 * float(i), Vector3(0.0, 0.20 + float(i) * 0.085, -0.165 - 0.012 * float(i)), m_bone, Vector3(-PI * 0.5 - 0.35, 0, 0), 5, "SpineSpur")
	MeshKit.box(torso, Vector3(0.46, 0.50, 0.035), Vector3(0, 0.34, -0.182), m_rag, Vector3(0.10, 0, 0.03), "BackShroud")
	MeshKit.box(torso, Vector3(0.30, 0.36, 0.03), Vector3(0.05, 0.16, -0.20), m_cloth, Vector3(0.16, 0, -0.10), "BackShroudTatter")
	MeshKit.sphere(torso, 0.115, Vector3(-0.285, 0.535, 0.0), m_rag, Vector3(1.15, 0.72, 1.05), Vector3(0, 0, -0.25), 10, 5, "ShoulderRagL")
	MeshKit.sphere(torso, 0.115, Vector3(0.285, 0.535, 0.0), m_rag, Vector3(1.15, 0.72, 1.05), Vector3(0, 0, 0.25), 10, 5, "ShoulderRagR")
	MeshKit.torus(torso, 0.115, 0.185, Vector3(0, 0.575, -0.015), m_rag, Vector3(0.35, 0, 0), 14, 6, "Cowl")

	# --- Head: gaunt skull, ember eyes, needle teeth, lank hair --------------
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.60, 0.07)
	torso.add_child(head)
	MeshKit.cyl(head, 0.055, 0.07, 0.16, Vector3(0, 0.02, -0.02), m_skin_dark, Vector3(0.25, 0, 0), 8, "Neck")
	MeshKit.sphere(head, 0.132, Vector3(0, 0.155, 0.02), m_skin, Vector3(0.92, 1.06, 1.02), Vector3.ZERO, 14, 8, "Skull")
	MeshKit.capsule(head, 0.062, 0.17, Vector3(0, 0.045, 0.075), m_skin_dark, Vector3.ZERO, Vector3(1.30, 1.0, 0.95), "Jaw")
	MeshKit.capsule(head, 0.040, 0.13, Vector3(0, 0.085, 0.135), m_skin, Vector3.ZERO, Vector3(1.35, 1.0, 0.55), "Muzzle")
	for side in [-1.0, 1.0]:
		MeshKit.box(head, Vector3(0.075, 0.028, 0.05), Vector3(side * 0.055, 0.195, 0.128), m_skin_dark, Vector3(-0.25, side * -0.2, side * 0.30), "Brow")
		MeshKit.sphere(head, 0.036, Vector3(side * 0.088, 0.105, 0.085), m_skin_dark, Vector3(0.8, 1.3, 0.8), Vector3.ZERO, 8, 4, "CheekHollow")
		MeshKit.sphere(head, 0.030, Vector3(side * 0.054, 0.163, 0.128), m_eye, Vector3.ONE, Vector3.ZERO, 10, 5, "Eye")
		MeshKit.cone(head, 0.03, 0.13, Vector3(side * 0.125, 0.165, -0.005), m_skin_dark, Vector3(0, 0, side * -1.15), 5, "Ear")
		MeshKit.box(head, Vector3(0.03, 0.24, 0.03), Vector3(side * 0.075, 0.03, -0.085), m_hair, Vector3(-0.28, 0, side * 0.12), "HairStrand")
		MeshKit.box(head, Vector3(0.024, 0.20, 0.02), Vector3(side * 0.035, 0.05, -0.105), m_hair, Vector3(-0.34, 0, side * 0.05), "HairStrand")
	for i in range(5):
		var tx := (float(i) - 2.0) * 0.024
		MeshKit.cone(head, 0.010, 0.048, Vector3(tx, 0.108, 0.168), m_bone, Vector3(PI, 0, 0), 4, "ToothUpper")
		MeshKit.cone(head, 0.008, 0.034, Vector3(tx * 0.9, 0.058, 0.160), m_bone, Vector3.ZERO, 4, "ToothLower")
	eye_light = OmniLight3D.new()
	eye_light.name = "EyeGlow"
	eye_light.position = Vector3(0.0, 0.16, 0.26)
	eye_light.light_color = Color(1.0, 0.38, 0.14)
	eye_light.light_energy = 0.85
	eye_light.omni_range = 2.8
	eye_light.omni_attenuation = 1.3
	eye_light.shadow_enabled = false
	head.add_child(eye_light)

	# --- Limbs ---------------------------------------------------------------
	var arm_l := _build_arm(-1.0)
	var arm_r := _build_arm(1.0)
	sh_l = arm_l["sh"]; el_l = arm_l["el"]; hand_l = arm_l["hand"]
	sh_r = arm_r["sh"]; el_r = arm_r["el"]; hand_r = arm_r["hand"]
	var leg_l := _build_leg(-1.0)
	var leg_r := _build_leg(1.0)
	th_l = leg_l["th"]; kn_l = leg_l["kn"]
	th_r = leg_r["th"]; kn_r = leg_r["kn"]


func _build_arm(side: float) -> Dictionary:
	var sh := Node3D.new()
	sh.name = "ShoulderL" if side < 0.0 else "ShoulderR"
	sh.position = Vector3(side * 0.275, 0.50, 0.0)
	torso.add_child(sh)
	MeshKit.capsule(sh, 0.064, 0.44, Vector3(0, -0.20, 0), m_skin, Vector3.ZERO, Vector3(1.0, 1.0, 0.95), "UpperArm")
	MeshKit.sphere(sh, 0.078, Vector3.ZERO, m_skin_dark, Vector3.ONE, Vector3.ZERO, 10, 5, "ShoulderJoint")
	MeshKit.torus(sh, 0.068, 0.094, Vector3(0, -0.14, 0), m_rag, Vector3.ZERO, 10, 5, "ArmWrap")
	var el := Node3D.new()
	el.name = "ElbowL" if side < 0.0 else "ElbowR"
	el.position = Vector3(0, -0.40, 0)
	sh.add_child(el)
	MeshKit.sphere(el, 0.066, Vector3.ZERO, m_skin_dark, Vector3.ONE, Vector3.ZERO, 10, 5, "ElbowJoint")
	MeshKit.capsule(el, 0.054, 0.42, Vector3(0, -0.19, 0), m_skin_dark, Vector3.ZERO, Vector3(1.0, 1.0, 0.95), "Forearm")
	MeshKit.cone(el, 0.032, 0.15, Vector3(0, 0.0, -0.085), m_bone, Vector3(-PI * 0.5 - 0.5, 0, 0), 5, "ElbowSpur")
	MeshKit.box(el, Vector3(0.022, 0.28, 0.03), Vector3(0, -0.19, 0.05), m_bone, Vector3(0.06, 0, 0), "ForearmBone")
	var hand := Node3D.new()
	hand.name = "HandL" if side < 0.0 else "HandR"
	hand.position = Vector3(0, -0.41, 0.0)
	el.add_child(hand)
	MeshKit.box(hand, Vector3(0.105, 0.10, 0.062), Vector3(0, -0.045, 0.0), m_skin_dark, Vector3.ZERO, "Palm")
	for ci in range(3):
		var cx := (float(ci) - 1.0) * 0.038
		var spread := (float(ci) - 1.0) * 0.22
		MeshKit.cone(hand, 0.020, 0.22, Vector3(cx, -0.185, 0.055), m_claw, Vector3(2.62, 0.0, spread * side * -1.0), 5, "Claw")
		MeshKit.sphere(hand, 0.024, Vector3(cx, -0.092, 0.035), m_skin, Vector3.ONE, Vector3.ZERO, 6, 4, "Knuckle")
	MeshKit.cone(hand, 0.018, 0.15, Vector3(side * -0.072, -0.10, 0.035), m_claw, Vector3(2.35, 0.0, side * 0.85), 5, "ThumbClaw")
	return {"sh": sh, "el": el, "hand": hand}


func _build_leg(side: float) -> Dictionary:
	var th := Node3D.new()
	th.name = "ThighL" if side < 0.0 else "ThighR"
	th.position = Vector3(side * 0.125, -0.04, 0.0)
	hips.add_child(th)
	MeshKit.capsule(th, 0.085, 0.50, Vector3(0, -0.22, 0), m_rag, Vector3.ZERO, Vector3(1.0, 1.0, 0.95), "Thigh")
	MeshKit.torus(th, 0.078, 0.108, Vector3(0, -0.30, 0), m_cloth, Vector3.ZERO, 10, 5, "ThighWrap")
	var kn := Node3D.new()
	kn.name = "KneeL" if side < 0.0 else "KneeR"
	kn.position = Vector3(0, -0.44, 0.0)
	th.add_child(kn)
	MeshKit.sphere(kn, 0.07, Vector3(0, 0.0, 0.02), m_bone, Vector3(1.0, 1.0, 0.9), Vector3.ZERO, 8, 4, "KneeCap")
	MeshKit.capsule(kn, 0.062, 0.46, Vector3(0, -0.21, 0.0), m_skin_dark, Vector3.ZERO, Vector3(1.0, 1.0, 0.95), "Shin")
	MeshKit.box(kn, Vector3(0.125, 0.075, 0.27), Vector3(0, -0.435, 0.065), m_skin_dark, Vector3.ZERO, "Foot")
	for ti in range(3):
		MeshKit.cone(kn, 0.018, 0.10, Vector3((float(ti) - 1.0) * 0.042, -0.455, 0.21), m_claw, Vector3(PI * 0.5, 0, 0), 4, "ToeClaw")
	return {"th": th, "kn": kn}

## Copies editable resource stats onto this instance. Called by spawners before
## the ghoul enters the tree (and safe to call again at runtime).
func apply_stats(res: EnemyStats) -> void:
	if res == null:
		return
	stats = res
	max_hp = maxf(res.max_hp, 1.0)
	hp = max_hp
	display_name = res.display_name
	attack = maxf(res.attack, 0.0)
	heavy_attack = maxf(res.heavy_attack, 0.0)
	defense = maxf(res.def, 0.0)
	break_threshold = maxf(res.break_threshold, 1.0)
	break_meter = 0.0
	stun_time = 0.0
	vulnerable_time = 0.0
	blood_reward = maxi(res.blood_reward, 0)
	boss = res.boss
	felled_text = res.felled
	_update_world_bar()


## Holds or releases the enemy for the ultimate's frozen camera sequence.
func set_frozen(on: bool) -> void:
	frozen = on


func is_alive() -> bool:
	return state != State.DEAD and hp > 0.0


func is_boss() -> bool:
	return boss


func get_bar_ratio() -> float:
	return clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)


func get_break_ratio() -> float:
	return clampf(break_meter / maxf(break_threshold, 1.0), 0.0, 1.0)


func is_stunned() -> bool:
	return stun_time > 0.0 and is_alive()


func is_vulnerable() -> bool:
	return vulnerable_time > 0.0 and is_alive()


func get_lock_point() -> Vector3:
	return global_position + Vector3(0.0, 1.50, 0.0)


func get_enemy_name() -> String:
	return display_name


func get_felled_text() -> String:
	return felled_text


func get_blood_reward() -> int:
	return blood_reward


## Attack damage for the telegraphed variant (0 = light, 1 = heavy).
func get_attack_damage(variant: int = 0) -> float:
	return attack if variant == 0 else heavy_attack


## True while a slain, non-boss ghoul lies whole and its blood can be drawn.
func can_harvest() -> bool:
	return state == State.DEAD and not harvested and not boss and not _dissolve_started


func get_harvest_point() -> Vector3:
	return global_position + Vector3(0.0, 0.65, 0.0)


## Called when the hunter finishes absorbing the corpse's blood: the husk
## immediately begins crumbling to ash.
func mark_harvested() -> void:
	if state != State.DEAD or boss:
		return
	harvested = true
	death_time = maxf(death_time, DISSOLVE_START)


func _update_world_bar() -> void:
	if world_bar == null:
		return
	world_bar.set_ratio(get_bar_ratio())
	world_bar.set_break_ratio(get_break_ratio())
	world_bar.set_bar_visible(not boss and is_alive())


func _target_valid() -> bool:
	return player != null and is_instance_valid(player) and not player.input_locked


func _process(delta: float) -> void:
	_update_world_bar()
	# The break detonation glow decays even while frozen for the ultimate.
	if flash > 0.0 or break_flash > 0.0:
		flash = maxf(0.0, flash - delta * 5.5)
		break_flash = maxf(0.0, break_flash - delta * 2.1)
		_apply_flash()
	if frozen:
		return


func _apply_flash() -> void:
	var energy := flash * 1.45 + break_flash * 5.2
	for fm in flash_mats:
		var mm: StandardMaterial3D = fm
		mm.emission_energy_multiplier = energy


func _physics_process(delta: float) -> void:
	if frozen:
		return
	_t += delta
	if state == State.DEAD:
		_physics_dead(delta)
		return
	stun_time = maxf(0.0, stun_time - delta)
	vulnerable_time = maxf(0.0, vulnerable_time - delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	bar_timer = maxf(0.0, bar_timer - delta)

	var has_target := _target_valid()
	var to_player := Vector3.ZERO
	var dist := 9999.0
	if has_target:
		to_player = player.global_position - global_position
		to_player.y = 0.0
		dist = to_player.length()

	match state:
		State.IDLE:
			_state_idle(delta, has_target, dist)
		State.CHASE:
			_state_chase(delta, has_target, to_player, dist)
		State.ATTACK:
			_state_attack(delta, has_target, to_player, dist)
		State.STAGGER:
			_state_stagger(delta, has_target, dist)

	move_and_slide()
	_recover_if_fallen()
	_update_animation(delta, dist)


func _state_idle(delta: float, has_target: bool, dist: float) -> void:
	if has_target and dist <= AGGRO_RANGE and not passive:
		state = State.CHASE
		state_time = 0.0
		_walking_home = false
		return
	var home := spawn_point - global_position
	home.y = 0.0
	if home.length() > 0.35 and (not has_target or dist > LEASH_RANGE * 0.9):
		_walking_home = true
		var hd := home.normalized()
		model.rotation.y = rotate_toward(model.rotation.y, atan2(hd.x, hd.z), TURN_RATE * delta)
		velocity.x = move_toward(velocity.x, hd.x * CHASE_SPEED * 0.85, 10.0 * delta)
		velocity.z = move_toward(velocity.z, hd.z * CHASE_SPEED * 0.85, 10.0 * delta)
		hp = minf(max_hp, hp + 30.0 * delta)
	else:
		_walking_home = false
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		model.rotation.y = rotate_toward(model.rotation.y, home_yaw, TURN_RATE * 0.6 * delta)
		if hp < max_hp and (not has_target or dist > LEASH_RANGE):
			hp = max_hp
			_clear_break()


func _state_chase(delta: float, has_target: bool, to_player: Vector3, dist: float) -> void:
	if not has_target or dist > LEASH_RANGE:
		state = State.IDLE
		state_time = 0.0
		return
	if passive:
		state = State.IDLE
		state_time = 0.0
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		return
	model.rotation.y = rotate_toward(model.rotation.y, atan2(to_player.x, to_player.z), TURN_RATE * delta)
	if dist <= ATTACK_TRIGGER and attack_cooldown <= 0.0 and absf(player.global_position.y - global_position.y) < 1.8:
		_begin_attack()
		return
	var dir := to_player.normalized() if dist > 0.05 else Vector3.ZERO
	var want_speed := 0.0
	if dist > 1.75:
		want_speed = CHASE_SPEED * (0.55 if dist < 2.6 else 1.0)
	velocity.x = move_toward(velocity.x, dir.x * want_speed, 9.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * want_speed, 9.0 * delta)


func _begin_attack() -> void:
	state = State.ATTACK
	state_time = 0.0
	attack_variant = _next_variant
	_next_variant = (_next_variant + 1) % ATTACKS.size()
	attack_hit_done = false
	attack_fx_done = false
	velocity.x = 0.0
	velocity.z = 0.0


func _state_attack(delta: float, has_target: bool, to_player: Vector3, dist: float) -> void:
	state_time += delta
	var cfg: Dictionary = ATTACKS[attack_variant]
	var windup: float = cfg["windup"]
	var strike: float = cfg["strike"]
	var total: float = windup + strike + float(cfg["recover"])
	# Keep tracking the hunter for most of the wind-up, then commit.
	if state_time < windup * 0.8 and has_target and dist < 9.0:
		model.rotation.y = rotate_toward(model.rotation.y, atan2(to_player.x, to_player.z), 1.7 * delta)
	var fwd := Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	if state_time >= windup and state_time < windup + strike:
		var u := (state_time - windup) / strike
		var spd: float = float(cfg["lunge"]) / strike * (0.45 + 0.95 * u)
		if has_target and dist < 1.35:
			spd = 0.0
		velocity.x = fwd.x * spd
		velocity.z = fwd.z * spd
	else:
		velocity.x = move_toward(velocity.x, 0.0, 24.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 24.0 * delta)
	if not attack_fx_done and state_time >= windup:
		attack_fx_done = true
		_spawn_attack_fx(fwd)
	if not attack_hit_done and state_time >= windup + float(cfg["hit_at"]):
		attack_hit_done = true
		_do_attack_hit(fwd, cfg)
	if state_time >= total:
		state = State.CHASE
		state_time = 0.0
		attack_cooldown = randf_range(0.55, 0.95) + (0.25 if attack_variant == 1 else 0.0)


func _state_stagger(delta: float, has_target: bool, dist: float) -> void:
	state_time += delta
	knock = knock.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))
	velocity.x = knock.x
	velocity.z = knock.z
	# A break stun holds the full 1 s even if regular stagger time elapses.
	if stun_time > 0.0:
		return
	if state_time >= stagger_duration:
		state = State.CHASE if (has_target and dist <= LEASH_RANGE and not passive) else State.IDLE
		state_time = 0.0
		knock = Vector3.ZERO
		attack_cooldown = maxf(attack_cooldown, 0.3)


func _spawn_attack_fx(fwd: Vector3) -> void:
	swung.emit(global_position + Vector3(0.0, 1.1, 0.0), attack_variant)
	if fx_parent == null or not is_instance_valid(fx_parent):
		return
	if attack_variant == 0:
		CombatFX.slash(fx_parent, global_position + Vector3(0.0, 1.05, 0.0) + fwd * 0.55, model.rotation.y, "diag_r", 2.15, Color(1.0, 0.46, 0.24, 0.85), 0.24)
	else:
		CombatFX.slash(fx_parent, global_position + Vector3(0.0, 1.15, 0.0) + fwd * 0.50, model.rotation.y, "vertical", 2.2, Color(1.0, 0.42, 0.20, 0.85), 0.24)


func _do_attack_hit(fwd: Vector3, cfg: Dictionary) -> void:
	if attack_variant == 1 and fx_parent != null and is_instance_valid(fx_parent):
		CombatFX.impact_ring(fx_parent, global_position + fwd * 1.35, Color(1.0, 0.46, 0.22, 0.8), 2.4, 0.38)
	if not _target_valid():
		return
	var to: Vector3 = player.global_position - global_position
	var dy := absf(to.y)
	to.y = 0.0
	var d := to.length()
	if d > ATTACK_REACH or dy >= 1.9:
		return
	var ang := rad_to_deg(fwd.angle_to(to.normalized())) if d > 0.05 else 0.0
	if ang > rad_to_deg(ATTACK_HALF_ARC):
		return
	var dealt: bool = player.take_damage(get_attack_damage(attack_variant), global_position)
	if dealt:
		attacks_landed += 1
	else:
		attacks_evaded += 1
		attack_evaded.emit(player.global_position + Vector3(0.0, 1.25, 0.0))


## The ghoul is free to follow the hunter off the bridge (back along the
## processional way or up the cathedral stair). If it is lured over an edge
## and drops into the ravine, put it back on its bridge post.
func _recover_if_fallen() -> void:
	if global_position.y >= FALL_RECLAIM_Y:
		return
	state = State.IDLE
	state_time = 0.0
	_walking_home = false
	knock = Vector3.ZERO
	velocity = Vector3.ZERO
	_clear_break()
	global_position = spawn_point
	model.rotation.y = home_yaw
	attack_cooldown = maxf(attack_cooldown, 0.8)


## Clears the break meter and any stun / vulnerability windows.
func _clear_break() -> void:
	break_meter = 0.0
	stun_time = 0.0
	vulnerable_time = 0.0
	break_flash = 0.0
	if world_bar != null:
		world_bar.cancel_break_flash()
	_apply_flash()


## Hunter strikes a ghoul with `amount` damage coming from `hit_dir`.
## Steps 1-3 flinch it (but not out of an already-telegraphed attack), step 4
## staggers, step 5 is a heavy knockdown-grade stagger. Hits also fill the
## break meter scaled by `break_efficiency` (defaults to the hunter's stat);
## a full meter stuns for 1 s and makes the ghoul vulnerable for 5 s.
## Returns damage dealt (after DEF and the vulnerability multiplier).
func take_damage(amount: float, hit_dir: Vector3, step: int, break_efficiency: float = -1.0) -> float:
	if state == State.DEAD or hp <= 0.0:
		return 0.0
	var efficiency := break_efficiency
	if efficiency < 0.0:
		if player != null and is_instance_valid(player) and player.stats != null:
			efficiency = player.stats.break_efficiency
		else:
			efficiency = PlayerStats.BASE_BREAK_EFFICIENCY
	var mult := EnemyStats.VULNERABLE_DAMAGE_MULT if vulnerable_time > 0.0 else 1.0
	var dealt := EnemyStats.mitigate(amount * mult, defense)
	hp = maxf(0.0, hp - dealt)
	flash = 1.0
	bar_timer = 4.5
	_update_world_bar()
	var flat := Vector3(hit_dir.x, 0.0, hit_dir.z)
	if flat.length() > 0.001:
		flat = flat.normalized()
	var pos := global_position + Vector3(0.0, 1.15, 0.0) - flat * 0.2
	damaged.emit(dealt, pos, step)
	if hp <= 0.0:
		_enter_death(flat)
		return dealt
	# Break buildup is paused while the ghoul is already stunned or vulnerable.
	if vulnerable_time <= 0.0 and stun_time <= 0.0:
		break_meter = minf(break_threshold, break_meter + PlayerStats.break_gain(dealt, efficiency))
		if break_meter >= break_threshold - 0.0001:
			_trigger_break(flat)
			_update_world_bar()
			return dealt
	if stun_time > 0.0:
		_update_world_bar()
		return dealt
	var heavy := step >= 4
	if heavy or state != State.ATTACK:
		if state == State.ATTACK:
			attack_hit_done = true
		state = State.STAGGER
		state_time = 0.0
		stagger_duration = 0.24 if step <= 3 else (0.46 if step == 4 else 0.92)
		var kb := 1.3 if step <= 3 else (3.2 if step == 4 else 6.8)
		knock = flat * kb
		var facing := Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
		_stagger_side = 1.0 if facing.cross(flat).y >= 0.0 else -1.0
	_update_world_bar()
	return dealt


## Full break: stall the ghoul for 1 s and leave it vulnerable for 5 s. The
## meter's last point detonates in world-space FX and a white-hot body flash.
func _trigger_break(flat: Vector3) -> void:
	break_meter = 0.0
	stun_time = EnemyStats.BREAK_STUN_TIME
	vulnerable_time = EnemyStats.VULNERABLE_TIME
	attack_hit_done = true
	state = State.STAGGER
	state_time = 0.0
	stagger_duration = EnemyStats.BREAK_STUN_TIME
	knock = flat * 3.2
	var facing := Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	_stagger_side = 1.0 if facing.cross(flat).y >= 0.0 else -1.0
	break_flash = 1.0
	flash = maxf(flash, 1.0)
	_apply_flash()
	if world_bar != null:
		world_bar.play_break_flash()
	if fx_parent != null and is_instance_valid(fx_parent):
		CombatFX.break_burst(fx_parent, global_position, Color(1.0, 0.90, 0.68, 1.0), 1.0)
	broke.emit(global_position + Vector3(0.0, 1.2, 0.0))


func _enter_death(hit_dir: Vector3) -> void:
	state = State.DEAD
	state_time = 0.0
	death_time = 0.0
	knock = hit_dir * 3.4
	attack_cooldown = 99.0
	_dissolve_started = false
	harvested = false
	_clear_break()
	var facing := Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	_death_sign = 1.0 if facing.cross(hit_dir).y >= 0.0 else -1.0
	_update_world_bar()
	died.emit(self)


## Restores the ghoul to full health and its bridge post (called when the
## hunter falls or respawns).
func reset_enemy() -> void:
	if state == State.DEAD:
		return
	state = State.IDLE
	state_time = 0.0
	hp = max_hp
	harvested = false
	_clear_break()
	knock = Vector3.ZERO
	velocity = Vector3.ZERO
	global_position = spawn_point
	model.rotation.y = home_yaw
	rig.rotation = Vector3.ZERO
	rig.scale = Vector3.ONE
	rig.position = Vector3.ZERO
	attack_cooldown = 1.0
	bar_timer = 0.0
	_walking_home = false
	_next_variant = 0
	flash = 0.0
	_apply_flash()
	_cur = _rest_pose(_t)
	_apply_pose(_cur)
	m_eye.emission_energy_multiplier = 5.0
	if eye_light != null:
		eye_light.light_energy = 0.85
	_update_world_bar()


func _update_animation(delta: float, dist: float) -> void:
	var target: Dictionary
	var rate := 10.0
	if state == State.ATTACK:
		target = _attack_pose(attack_variant, state_time)
		var cfg: Dictionary = ATTACKS[attack_variant]
		var windup: float = cfg["windup"]
		var strike: float = cfg["strike"]
		if state_time < windup:
			rate = 17.0
		elif state_time < windup + strike:
			rate = 46.0
		else:
			rate = 13.0
	elif state == State.STAGGER:
		if stun_time > 0.0 or break_flash > 0.0:
			target = _break_pose(state_time)
			rate = 27.0
		else:
			target = _stagger_pose(state_time, stagger_duration)
			rate = 24.0
	elif state == State.CHASE or _walking_home:
		var hspeed := Vector2(velocity.x, velocity.z).length()
		var ratio := clampf(hspeed / CHASE_SPEED, 0.0, 1.0)
		if hspeed > 0.25:
			_phase += delta * (5.2 + 2.4 * ratio)
		target = _chase_pose(_t, _phase, ratio, dist if state == State.CHASE else 6.0)
		rate = 11.0
	else:
		target = _rest_pose(_t)
		rate = 7.0
	_smooth_to(target, rate, delta)
	_apply_pose(_cur)
	# Eyes flare while an attack is telegraphed, gutter with pain, and blaze
	# white-hot while a break detonation rings out.
	var eye_e := 5.0 + flash * 6.0 + break_flash * 16.0
	if state == State.ATTACK:
		var w: float = float(ATTACKS[attack_variant]["windup"])
		eye_e += 5.0 * clampf(state_time / maxf(w, 0.001), 0.0, 1.0)
	m_eye.emission_energy_multiplier = eye_e
	if eye_light != null:
		eye_light.light_energy = 0.55 + eye_e * 0.075
		eye_light.light_color = Color(1.0, 0.38, 0.14).lerp(Color(1.0, 0.86, 0.58), clampf(break_flash, 0.0, 1.0))


# ---------------------------------------------------------------------------
# Procedural pose library
# ---------------------------------------------------------------------------

func _apply_pose(p: Dictionary) -> void:
	rig.position.y = float(p["rig_y"])
	rig.rotation.x = 0.0
	rig.rotation.z = float(p["rig_rz"])
	hips.rotation = p["hips"]
	torso.rotation = p["torso"]
	head.rotation = p["head"]
	sh_l.rotation = p["sh_l"]
	el_l.rotation = p["el_l"]
	hand_l.rotation = p["hand_l"]
	sh_r.rotation = p["sh_r"]
	el_r.rotation = p["el_r"]
	hand_r.rotation = p["hand_r"]
	th_l.rotation = p["th_l"]
	th_r.rotation = p["th_r"]
	kn_l.rotation.x = float(p["kn_l"])
	kn_r.rotation.x = float(p["kn_r"])


func _pose_merge(base: Dictionary, over: Dictionary) -> Dictionary:
	var out := base.duplicate()
	for k in over:
		out[k] = over[k]
	return out


func _blend_pose(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k in a:
		var va = a[k]
		var vb = b.get(k, va)
		if va is Vector3:
			out[k] = (va as Vector3).lerp(vb, t)
		else:
			out[k] = lerpf(float(va), float(vb), t)
	return out


func _smooth_to(target: Dictionary, rate: float, delta: float) -> void:
	var f := 1.0 - exp(-rate * delta)
	for k in _cur:
		var cv = _cur[k]
		if cv is Vector3:
			_cur[k] = (cv as Vector3).lerp(target.get(k, cv), f)
		else:
			_cur[k] = lerpf(float(cv), float(target.get(k, cv)), f)


func _rest_pose(t: float, reach: float = 0.0) -> Dictionary:
	var sway := sin(t * 1.3)
	var sway2 := sin(t * 0.9 + 1.1)
	return {
		"rig_y": -0.035 + 0.018 * sin(t * 1.7),
		"rig_rz": 0.035 * sway2,
		"hips": Vector3(0.16, 0.0, 0.03 * sway),
		"torso": Vector3(0.50 + 0.04 * sin(t * 1.1 + 0.4), 0.06 * sway2, 0.05 * sway),
		"head": Vector3(-0.34 + 0.04 * sway, -0.06 * sway2 + 0.05 * sin(t * 2.3), 0.06 * sway),
		"sh_l": Vector3(-0.42 - 0.35 * reach, 0.05, -0.30 - 0.25 * reach + 0.03 * sway),
		"el_l": Vector3(-0.62 - 0.15 * reach, 0.0, 0.0),
		"hand_l": Vector3(0.32 + 0.10 * sin(t * 1.9), 0.0, 0.0),
		"sh_r": Vector3(-0.46 - 0.30 * reach, -0.05, 0.30 + 0.25 * reach - 0.03 * sway),
		"el_r": Vector3(-0.68 - 0.10 * reach, 0.0, 0.0),
		"hand_r": Vector3(0.34 + 0.10 * sin(t * 1.7 + 1.0), 0.0, 0.0),
		"th_l": Vector3(-0.26, 0.0, -0.07),
		"th_r": Vector3(-0.20, 0.0, 0.07),
		"kn_l": 0.46,
		"kn_r": 0.40,
	}


func _chase_pose(t: float, phase: float, ratio: float, dist: float) -> Dictionary:
	var sp := sin(phase)
	var cp := cos(phase)
	var reach := clampf((4.2 - dist) / 2.2, 0.0, 1.0)
	return {
		"rig_y": -0.05 - absf(cp) * 0.07 * ratio,
		"rig_rz": sp * 0.07 * ratio,
		"hips": Vector3(0.20, sp * 0.14 * ratio, cp * 0.05 * ratio),
		"torso": Vector3(0.62 + 0.08 * sin(phase * 2.0) * ratio, sp * 0.18 * ratio, cp * 0.10 * ratio),
		"head": Vector3(-0.42, -sp * 0.12 * ratio, -cp * 0.08 * ratio + 0.08 * sin(t * 5.3)),
		"sh_l": Vector3(-0.36 - 0.75 * reach + sp * 0.28 * ratio * (1.0 - reach), 0.05, -0.34 - 0.30 * reach),
		"el_l": Vector3(-0.70 - 0.25 * reach + 0.20 * maxf(sp, 0.0) * ratio * (1.0 - reach), 0.0, 0.0),
		"hand_l": Vector3(0.36 - 0.50 * reach, 0.0, 0.0),
		"sh_r": Vector3(-0.40 - 0.70 * reach - sp * 0.28 * ratio * (1.0 - reach), -0.05, 0.34 + 0.30 * reach),
		"el_r": Vector3(-0.74 - 0.20 * reach - 0.20 * maxf(-sp, 0.0) * ratio * (1.0 - reach), 0.0, 0.0),
		"hand_r": Vector3(0.38 - 0.50 * reach, 0.0, 0.0),
		"th_l": Vector3(-0.22 - sp * 0.58 * ratio, 0.0, -0.07),
		"th_r": Vector3(-0.20 + sp * 0.58 * ratio, 0.0, 0.07),
		"kn_l": 0.48 + maxf(0.0, cos(phase - 0.5)) * 0.72 * ratio,
		"kn_r": 0.44 + maxf(0.0, -cos(phase + 0.5)) * 0.72 * ratio,
	}


func _attack_pose(variant: int, t: float) -> Dictionary:
	var cfg: Dictionary = ATTACKS[variant]
	var windup: float = cfg["windup"]
	var strike: float = cfg["strike"]
	var recover: float = cfg["recover"]
	var total: float = windup + strike + recover
	var guard := _rest_pose(_t, 0.5)
	var wind: Dictionary
	var follow: Dictionary
	if variant == 0:
		# Rake: coil to the right with the claws drawn high, then tear across.
		wind = _pose_merge(guard, {
			"rig_y": -0.13, "rig_rz": -0.10,
			"hips": Vector3(0.16, 0.42, 0.0),
			"torso": Vector3(0.20, 0.86, 0.12),
			"head": Vector3(-0.30, -0.78, -0.06),
			"sh_r": Vector3(-2.25, -0.10, 1.00), "el_r": Vector3(-0.80, 0.0, -0.25), "hand_r": Vector3(0.55, 0.0, 0.0),
			"sh_l": Vector3(-0.95, 0.20, -0.72), "el_l": Vector3(-0.85, 0.0, 0.15), "hand_l": Vector3(-0.10, 0.0, 0.0),
			"th_l": Vector3(-0.50, 0.0, -0.22), "th_r": Vector3(-0.10, 0.0, 0.28), "kn_l": 0.78, "kn_r": 0.50,
		})
		follow = _pose_merge(guard, {
			"rig_y": -0.20, "rig_rz": 0.12,
			"hips": Vector3(0.20, -0.32, 0.0),
			"torso": Vector3(0.48, -0.68, -0.12),
			"head": Vector3(-0.36, 0.48, 0.05),
			"sh_r": Vector3(-0.98, -0.55, -0.42), "el_r": Vector3(-0.38, 0.0, 0.0), "hand_r": Vector3(-0.25, 0.0, 0.0),
			"sh_l": Vector3(-0.15, 0.25, -0.85), "el_l": Vector3(-1.05, 0.0, 0.20), "hand_l": Vector3(0.45, 0.0, 0.0),
			"th_l": Vector3(-0.80, 0.0, -0.16), "th_r": Vector3(0.12, 0.0, 0.20), "kn_l": 1.00, "kn_r": 0.38,
		})
	else:
		# Slam: rear up with both claws overhead, then crash down in a crouch.
		wind = _pose_merge(guard, {
			"rig_y": 0.05, "rig_rz": 0.0,
			"hips": Vector3(-0.12, 0.0, 0.0),
			"torso": Vector3(-0.34, 0.0, 0.0),
			"head": Vector3(0.18, 0.0, 0.0),
			"sh_l": Vector3(-2.80, 0.18, -0.30), "el_l": Vector3(-0.85, 0.0, 0.0), "hand_l": Vector3(0.55, 0.0, 0.0),
			"sh_r": Vector3(-2.80, -0.18, 0.30), "el_r": Vector3(-0.85, 0.0, 0.0), "hand_r": Vector3(0.55, 0.0, 0.0),
			"th_l": Vector3(-0.34, 0.0, -0.14), "th_r": Vector3(-0.30, 0.0, 0.14), "kn_l": 0.58, "kn_r": 0.54,
		})
		follow = _pose_merge(guard, {
			"rig_y": -0.34, "rig_rz": 0.0,
			"hips": Vector3(0.34, 0.0, 0.0),
			"torso": Vector3(0.80, 0.0, 0.0),
			"head": Vector3(-0.46, 0.0, 0.0),
			"sh_l": Vector3(-0.72, -0.28, -0.10), "el_l": Vector3(-0.18, 0.0, 0.0), "hand_l": Vector3(-0.40, 0.0, 0.0),
			"sh_r": Vector3(-0.72, 0.28, 0.10), "el_r": Vector3(-0.18, 0.0, 0.0), "hand_r": Vector3(-0.40, 0.0, 0.0),
			"th_l": Vector3(-0.98, 0.0, -0.20), "th_r": Vector3(-0.86, 0.0, 0.20), "kn_l": 1.42, "kn_r": 1.28,
		})
	if t < windup:
		var k := clampf(t / maxf(windup, 0.001), 0.0, 1.0)
		var amp := 0.015 + 0.025 * k
		var out := wind.duplicate()
		out["sh_l"] = wind["sh_l"] + Vector3(sin(t * 47.0) * amp, 0.0, 0.0)
		out["sh_r"] = wind["sh_r"] + Vector3(sin(t * 53.0 + 0.8) * amp, 0.0, 0.0)
		out["torso"] = wind["torso"] + Vector3(sin(t * 38.0) * amp * 0.6, 0.0, 0.0)
		return out
	if t < windup + strike:
		var u := clampf((t - windup) / strike, 0.0, 1.0)
		return _blend_pose(wind, follow, u * u)
	if t < total:
		var u2 := clampf((t - windup - strike) / recover, 0.0, 1.0)
		var s := u2 * u2 * (3.0 - 2.0 * u2)
		return _blend_pose(follow, guard, s)
	return guard


## Break stun pose: the ghoul reels backward with its arms flung wide, head
## thrown back, then sags forward as the 1 s stun runs out.
func _break_pose(t: float) -> Dictionary:
	var k := clampf(t / maxf(EnemyStats.BREAK_STUN_TIME, 0.001), 0.0, 1.0)
	var recoil := clampf(1.0 - k * 1.35, 0.0, 1.0)
	var slump := 1.0 - recoil
	var side := _stagger_side
	var p := _rest_pose(_t, 0.0)
	p["rig_y"] = -0.075 - 0.07 * recoil
	p["rig_rz"] = 0.21 * recoil * side
	p["hips"] = Vector3(0.02 + 0.30 * slump, 0.10 * recoil * side, 0.05 * recoil * side)
	p["torso"] = Vector3(-0.36 * recoil + 0.42 * slump, 0.24 * recoil * side, 0.12 * recoil * side)
	p["head"] = Vector3(0.56 * recoil - 0.10 * slump, -0.26 * recoil * side, 0.15 * recoil * side)
	p["sh_l"] = Vector3(-0.92 - 0.70 * recoil + 0.40 * slump, 0.10, -0.96 - 0.48 * recoil)
	p["sh_r"] = Vector3(-0.92 - 0.70 * recoil + 0.40 * slump, -0.10, 0.96 + 0.48 * recoil)
	p["el_l"] = Vector3(-0.85 + 0.25 * recoil, 0.0, 0.0)
	p["el_r"] = Vector3(-0.90 + 0.25 * recoil, 0.0, 0.0)
	return p


func _stagger_pose(t: float, dur: float) -> Dictionary:
	var k := 1.0 - clampf(t / maxf(dur, 0.001), 0.0, 1.0)
	var side := _stagger_side
	var p := _rest_pose(_t, 0.2)
	p["rig_y"] = -0.10 * k - 0.035
	p["rig_rz"] = 0.16 * k * side
	p["hips"] = Vector3(0.10 - 0.18 * k, 0.15 * k * side, 0.06 * k * side)
	p["torso"] = Vector3(0.20 - 0.38 * k, 0.38 * k * side, 0.14 * k * side)
	p["head"] = Vector3(-0.10 + 0.50 * k, -0.30 * k * side, 0.12 * k * side)
	p["sh_l"] = Vector3(-0.55 + 0.35 * k, 0.0, -0.62 - 0.35 * k)
	p["sh_r"] = Vector3(-0.60 + 0.35 * k, 0.0, 0.62 + 0.35 * k)
	p["el_l"] = Vector3(-0.95 + 0.35 * k, 0.0, 0.0)
	p["el_r"] = Vector3(-1.00 + 0.35 * k, 0.0, 0.0)
	return p


# ---------------------------------------------------------------------------
# Death: recoil -> topple onto its back -> dissolve into drifting ash
# ---------------------------------------------------------------------------

func _physics_dead(delta: float) -> void:
	death_time += delta
	state_time += delta
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	knock = knock.lerp(Vector3.ZERO, 1.0 - exp(-5.5 * delta))
	velocity.x = knock.x
	velocity.z = knock.z
	move_and_slide()

	var sign_s := _death_sign
	var recoil := _pose_merge(_rest_pose(_t, 0.2), {
		"rig_y": 0.03, "rig_rz": 0.08 * sign_s,
		"hips": Vector3(-0.10, -0.05 * sign_s, 0.0),
		"torso": Vector3(-0.42, -0.20 * sign_s, 0.06 * sign_s),
		"head": Vector3(0.45, 0.30 * sign_s, 0.15 * sign_s),
		"sh_l": Vector3(-1.55, 0.25, -0.95), "el_l": Vector3(-0.75, 0.0, 0.20), "hand_l": Vector3(-0.55, 0.0, 0.0),
		"sh_r": Vector3(-1.35, -0.25, 0.90), "el_r": Vector3(-0.65, 0.0, -0.20), "hand_r": Vector3(-0.55, 0.0, 0.0),
		"th_l": Vector3(-0.58, 0.0, -0.20), "th_r": Vector3(-0.24, 0.0, 0.20), "kn_l": 0.92, "kn_r": 0.52,
	})
	var settle := _pose_merge(_rest_pose(_t, 0.0), {
		"rig_y": 0.14, "rig_rz": 0.0,
		"hips": Vector3(0.04, 0.0, 0.08 * sign_s),
		"torso": Vector3(0.06, 0.10 * sign_s, 0.12 * sign_s),
		"head": Vector3(0.10 + 0.04 * sin(death_time * 2.0), 0.45 * sign_s, 0.25 * sign_s),
		"sh_l": Vector3(-0.30, 0.20, -1.20), "el_l": Vector3(-0.50, 0.0, 0.10), "hand_l": Vector3(0.30, 0.0, 0.0),
		"sh_r": Vector3(-0.55, -0.20, 1.05), "el_r": Vector3(-0.30 + 0.14 * sin(death_time * 9.0) * maxf(0.0, 1.0 - death_time), 0.0, -0.10), "hand_r": Vector3(0.20, 0.0, 0.0),
		"th_l": Vector3(-0.38, 0.0, -0.32), "th_r": Vector3(-0.10, 0.0, 0.30), "kn_l": 0.80, "kn_r": 0.35,
	})
	var p: Dictionary
	var fall := 0.0
	if death_time < 0.26:
		var u := death_time / 0.26
		p = _blend_pose(_cur, recoil, 1.0 - pow(1.0 - u, 2.0))
		fall = -0.10 * u
	elif death_time < 1.05:
		var u2 := (death_time - 0.26) / 0.79
		p = _blend_pose(recoil, settle, smoothstep(0.0, 1.0, u2))
		fall = lerpf(-0.10, -(PI * 0.5 - 0.03), minf(u2 * u2 * 1.04, 1.0))
	else:
		p = settle.duplicate()
		var since := death_time - 1.05
		var bounce := 0.05 * exp(-since * 8.0) * absf(sin(since * 16.0))
		fall = -(PI * 0.5 - 0.03) - bounce
	_apply_pose(p)
	rig.rotation.x = fall
	rig.rotation.z = sign_s * 0.30 * clampf((death_time - 0.26) / 0.8, 0.0, 1.0)
	rig.position.y = float(p["rig_y"]) + 0.02 * clampf(fall / -1.57, 0.0, 1.0)

	# Eyes gutter out as the unlife leaves the body.
	var eye_e := clampf(1.0 - death_time / 1.2, 0.0, 1.0)
	m_eye.emission_energy_multiplier = 5.0 + eye_e * 6.0
	if eye_light != null:
		eye_light.light_energy = eye_e * 0.8

	# Normal ghouls lie whole until drained; bosses and drained husks dissolve
	# into drifting ash embers.
	if (harvested or boss) and death_time >= DISSOLVE_START:
		if not _dissolve_started:
			_dissolve_started = true
			if fx_parent != null and is_instance_valid(fx_parent):
				_ash_particles = CombatFX.ash_puff(fx_parent, global_position + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.46, 0.22, 0.85), 34)
		var du := clampf((death_time - DISSOLVE_START) / (DISSOLVE_END - DISSOLVE_START), 0.0, 1.0)
		rig.scale = Vector3(1.0 + 0.10 * du, maxf(1.0 - du, 0.015), 1.0 + 0.10 * du)
		rig.position.y += du * 0.22
		m_eye.emission_energy_multiplier = 0.0
		if du >= 1.0:
			if is_instance_valid(_ash_particles):
				var puff := _ash_particles
				puff.emitting = false
				var tw := puff.create_tween()
				tw.tween_interval(1.7)
				tw.tween_callback(puff.queue_free)
			freed.emit(self)
			queue_free()


