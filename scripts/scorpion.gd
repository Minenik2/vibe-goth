class_name DesertScorpion
extends CharacterBody3D
## Dune scorpion: a chitinous, eight-legged predator that lies buried under the
## Pale Shore's sand until the hunter draws near. It scuttles after its prey,
## snaps with its pincers, whips its segmented tail overhead and leaves a
## drainable husk when slain. Hunter hits also fill its white break meter; a
## full meter stuns it for 1 s and makes it vulnerable (taking extra damage)
## for 5 s. Stats come from res://resource/enemies/dune_scorpion.tres.
## Fully procedural, no imported clips.

signal damaged(amount: float, world_pos: Vector3, step: int)
signal died(scorpion: DesertScorpion)
signal attack_evaded(world_pos: Vector3)
signal freed(scorpion: DesertScorpion)
## Emitted the instant a telegraphed attack releases into its strike.
signal swung(world_pos: Vector3, variant: int)
## Emitted the instant the break meter fills and the scorpion is stunned.
signal broke(world_pos: Vector3)

enum State { IDLE, CHASE, ATTACK, STAGGER, DEAD }

const MAX_HP := 82.0
const GRAVITY := 19.0
const AGGRO_RANGE := 11.5
const LEASH_RANGE := 24.0
const CHASE_SPEED := 2.85
const TURN_RATE := 6.2
const ATTACK_TRIGGER := 2.35
const ATTACK_REACH := 3.05
const ATTACK_HALF_ARC := deg_to_rad(62.0)
const EMERGE_TIME := 0.75
const DISSOLVE_START := 2.3
const DISSOLVE_END := 3.5
## Blood banked by absorbing a slain scorpion's corpse at the hunter's hand.
const BLOOD_REWARD := 45

## Two telegraphed attacks. Rake of pincers is quick; the tail lash rears up and
## hits harder with a longer tell.
const ATTACKS := [
	{"name": "PincerRake", "windup": 0.44, "strike": 0.14, "recover": 0.56, "hit_at": 0.045, "damage": 14.0, "lunge": 0.85},
	{"name": "TailLash", "windup": 0.64, "strike": 0.16, "recover": 0.80, "hit_at": 0.05, "damage": 21.0, "lunge": 0.5},
]

var player: HunterPlayer
var fx_parent: Node3D
## QA hook: a passive scorpion stays aware but never chases or attacks.
var passive := false
var spawn_point := Vector3.ZERO
var home_yaw := 0.0

var hp := MAX_HP
## Per-instance stats loaded from resource/enemies/dune_scorpion.tres.
## Defaults mirror that resource for bare DesertScorpion.new() tests.
var stats: EnemyStats = null
var max_hp := MAX_HP
var display_name := "DUNE SCORPION"
var attack := 14.0
var heavy_attack := 21.0
var defense := 0.0
var break_threshold := 100.0
## Current break meter (0..break_threshold); fills on hunter hits and resets
## when the scorpion breaks.
var break_meter := 0.0
## Remaining break stun and vulnerability windows in seconds.
var stun_time := 0.0
var vulnerable_time := 0.0
var blood_reward := BLOOD_REWARD
var boss := false
var felled_text := "DUNE SCORPION SLAIN"
var state: int = State.IDLE
var state_time := 0.0
var attack_variant := 0
var attack_cooldown := 0.7
var attack_hit_done := false
var attack_fx_done := false
var stagger_duration := 0.22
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
var emerged := false
var emerge_time := 0.0
## Slain husks hold their shape until the hunter absorbs their blood (or the
## hunter rests at the shrine and the shore resets); once harvested they
## crumble into pale sand.
var harvested := false

var rig: Node3D
var body: Node3D
var tail_base: Node3D
var tail_segs: Array = []
var stinger: Node3D
var arm_l: Node3D
var arm_r: Node3D
var finger_l: Node3D
var finger_r: Node3D
var legs: Array = []
var eye_light: OmniLight3D

var m_chitin: StandardMaterial3D
var m_plate: StandardMaterial3D
var m_under: StandardMaterial3D
var m_leg: StandardMaterial3D
var m_pincer: StandardMaterial3D
var m_sting: StandardMaterial3D
var m_eye: StandardMaterial3D
var m_sting_tip: StandardMaterial3D
var flash_mats: Array = []
var world_bar: EnemyWorldBar = null

var _t := 0.0
var _phase := 0.0
var _walking_home := false
var _next_variant := 0
var _cur: Dictionary = {}
var _scurry := 0.0
var _dissolve_started := false
var _puff: CPUParticles3D


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.5
	safe_margin = 0.02
	var col := CollisionShape3D.new()
	col.name = "ScorpionCapsule"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.1
	col.shape = cap
	col.position = Vector3(0.0, 0.55, 0.0)
	add_child(col)

	_make_materials()
	_build_model()
	_cur = _rest_pose()
	_apply_pose(_cur)
	world_bar = EnemyWorldBar.new()
	world_bar.position = Vector3(0.0, 1.78, 0.0)
	add_child(world_bar)
	_update_world_bar()
	global_position = spawn_point
	rotation.y = 0.0
	rig.rotation.y = home_yaw
	visible = emerged


func _mat(albedo: Color, rough: float, metal: float = 0.0, rim: float = 0.0, rim_tint: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.55
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = rim_tint
	return m


func _make_materials() -> void:
	m_chitin = _mat(Color(0.115, 0.080, 0.058), 0.34, 0.30, 0.55, 0.55)
	m_plate = _mat(Color(0.225, 0.155, 0.095), 0.30, 0.35, 0.6, 0.5)
	m_under = _mat(Color(0.30, 0.235, 0.15), 0.62, 0.05, 0.3, 0.4)
	m_leg = _mat(Color(0.085, 0.062, 0.048), 0.38, 0.28, 0.45, 0.5)
	m_pincer = _mat(Color(0.165, 0.105, 0.07), 0.28, 0.34, 0.55, 0.5)
	m_sting = _mat(Color(0.045, 0.035, 0.035), 0.24, 0.38, 0.5, 0.5)
	m_sting_tip = _mat(Color(0.20, 0.14, 0.08), 0.3, 0.3, 0.3, 0.5)
	m_sting_tip.emission_enabled = true
	m_sting_tip.emission = Color(0.95, 0.62, 0.18)
	m_sting_tip.emission_energy_multiplier = 1.6
	m_eye = _mat(Color(0.3, 0.14, 0.03), 0.3)
	m_eye.emission_enabled = true
	m_eye.emission = Color(1.0, 0.58, 0.16)
	m_eye.emission_energy_multiplier = 4.2
	flash_mats = [m_chitin, m_plate, m_leg, m_pincer, m_sting]
	for fm in flash_mats:
		var mm: StandardMaterial3D = fm
		mm.emission_enabled = true
		mm.emission = Color(1.0, 0.50, 0.26)
		mm.emission_energy_multiplier = 0.0


func _build_model() -> void:
	rig = Node3D.new()
	rig.name = "ScorpionRig"
	add_child(rig)

	body = Node3D.new()
	body.name = "Body"
	body.position = Vector3(0.0, 0.62, 0.0)
	rig.add_child(body)

	# Carapace: broad head shield, plated back and a tail of abdomen segments.
	MeshKit.sphere(body, 0.42, Vector3(0.0, 0.05, 0.22), m_chitin, Vector3(1.06, 0.56, 1.16), Vector3.ZERO, 14, 8, "Carapace")
	MeshKit.sphere(body, 0.30, Vector3(0.0, -0.04, 0.30), m_under, Vector3(1.0, 0.45, 1.15), Vector3.ZERO, 12, 6, "Belly")
	for i in range(3):
		var pz := -0.05 - float(i) * 0.23
		var pw := 0.44 - 0.035 * float(i)
		MeshKit.box(body, Vector3(pw, 0.10, 0.24), Vector3(0.0, 0.20 - 0.01 * float(i), pz), m_plate, Vector3(-0.06, 0.0, 0.0), "BackPlate")
		MeshKit.sphere(body, 0.24 - 0.02 * float(i), Vector3(0.0, 0.0, pz - 0.12), m_chitin, Vector3(1.0, 0.62, 0.95), Vector3.ZERO, 10, 6, "AbdomenSeg")
	for s in [-1.0, 1.0]:
		MeshKit.cone(body, 0.055, 0.24, Vector3(float(s) * 0.10, -0.04, 0.60), m_sting, Vector3(PI * 0.5 + 0.25, 0.0, float(s) * 0.35), 6, "Mandible")
		MeshKit.sphere(body, 0.06, Vector3(float(s) * 0.15, 0.15, 0.55), m_eye, Vector3(1.0, 0.9, 0.9), Vector3.ZERO, 8, 5, "EyeMain")
		MeshKit.sphere(body, 0.036, Vector3(float(s) * 0.26, 0.10, 0.48), m_eye, Vector3.ONE, Vector3.ZERO, 6, 4, "EyeSmall")
	# Faint glow so the eyes read at dusk.
	eye_light = OmniLight3D.new()
	eye_light.name = "EyeGlow"
	eye_light.position = Vector3(0.0, 0.24, 0.72)
	eye_light.light_color = Color(1.0, 0.56, 0.22)
	eye_light.light_energy = 0.55
	eye_light.omni_range = 3.0
	eye_light.omni_attenuation = 2.0
	body.add_child(eye_light)

	# Segmented tail arching over the back (chain of 5 nodes ending in a stinger).
	tail_base = Node3D.new()
	tail_base.name = "TailBase"
	tail_base.position = Vector3(0.0, 0.06, -0.86)
	body.add_child(tail_base)
	var prev := tail_base
	for i in range(5):
		var seg := Node3D.new()
		seg.name = "TailSeg%d" % i
		if i > 0:
			seg.position = Vector3(0.0, 0.0, -0.34)
		prev.add_child(seg)
		var r0 := 0.155 - 0.014 * float(i)
		var r1 := 0.15 - 0.014 * float(i + 1)
		MeshKit.cyl(seg, r1, r0, 0.36, Vector3(0.0, 0.0, -0.17), m_chitin, Vector3(-PI * 0.5, 0.0, 0.0), 10, "TailPlate")
		MeshKit.sphere(seg, r0 * 1.06, Vector3(0.0, 0.0, -0.02), m_plate, Vector3(1.0, 1.0, 0.7), Vector3.ZERO, 10, 5, "TailJoint")
		for s in [-1.0, 1.0]:
			MeshKit.cone(seg, 0.035, 0.14, Vector3(float(s) * r0 * 0.95, 0.02, -0.17), m_sting, Vector3(0.0, 0.0, -float(s) * PI * 0.5), 5, "TailSpine")
		tail_segs.append(seg)
		prev = seg
	# Stinger: bulb and hooked barb.
	stinger = Node3D.new()
	stinger.name = "Stinger"
	stinger.position = Vector3(0.0, 0.0, -0.36)
	prev.add_child(stinger)
	MeshKit.sphere(stinger, 0.14, Vector3(0.0, 0.0, 0.0), m_sting, Vector3(0.9, 1.0, 1.2), Vector3.ZERO, 10, 6, "StingBulb")
	MeshKit.cone(stinger, 0.075, 0.42, Vector3(0.0, -0.04, -0.30), m_sting_tip, Vector3(-PI * 0.5 - 0.22, 0.0, 0.0), 8, "StingBarb")

	# Pincer arms.
	arm_l = Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(0.34, 0.02, 0.40)
	body.add_child(arm_l)
	finger_l = _build_pincer(arm_l, 1.0)
	arm_r = Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(-0.34, 0.02, 0.40)
	body.add_child(arm_r)
	finger_r = _build_pincer(arm_r, -1.0)

	# Eight jointed legs (four per side).
	for side in [-1.0, 1.0]:
		var s: float = side
		for i in range(4):
			var lz := 0.40 - float(i) * 0.24
			var hip := Node3D.new()
			hip.name = "LegHip%d" % (i if s > 0.0 else i + 4)
			hip.position = Vector3(s * 0.34, -0.02, lz)
			body.add_child(hip)
			var base_yaw := s * (0.62 + 0.22 * float(i) + (0.18 if i >= 2 else 0.0))
			var base_z := -s * 0.62
			var knee := Node3D.new()
			knee.name = "LegKnee"
			knee.position = Vector3(0.0, 0.44, 0.0)
			hip.add_child(knee)
			# Upper leg (hip -> knee) and lower shin with a pointed foot.
			MeshKit.capsule(hip, 0.07, 0.48, Vector3(0.0, 0.20, 0.0), m_leg, Vector3.ZERO, Vector3(1.0, 1.0, 0.85), "Femur")
			MeshKit.sphere(hip, 0.085, Vector3(0.0, 0.44, 0.0), m_pincer, Vector3.ONE, Vector3.ZERO, 8, 5, "KneeJoint")
			MeshKit.cyl(knee, 0.04, 0.058, 0.66, Vector3(0.0, -0.31, 0.0), m_leg, Vector3.ZERO, 7, "Tibia")
			MeshKit.cone(knee, 0.045, 0.22, Vector3(0.0, -0.72, 0.03), m_sting, Vector3(0.25, 0.0, 0.0), 6, "FootClaw")
			var knee_bend := s * 0.30
			knee.rotation.z = knee_bend
			legs.append({"hip": hip, "knee": knee, "side": s, "index": i, "base_yaw": base_yaw, "base_z": base_z, "knee_bend": knee_bend})

	# Soft contact shadow blob under the body.
	MeshKit.cyl(rig, 0.62, 0.62, 0.02, Vector3(0.0, 0.02, -0.05), _make_shadow_mat(), Vector3.ZERO, 16, "ContactShadow")


func _make_shadow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.03, 0.035, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_pincer(arm: Node3D, side: float) -> Node3D:
	var s: float = side
	# Segmented arm reaching forward along +Z.
	MeshKit.sphere(arm, 0.13, Vector3.ZERO, m_pincer, Vector3(1.0, 0.9, 1.0), Vector3.ZERO, 8, 5, "ShoulderJoint")
	MeshKit.capsule(arm, 0.085, 0.52, Vector3(0.0, 0.0, 0.24), m_chitin, Vector3(PI * 0.5, 0.0, 0.0), Vector3(1.0, 1.0, 0.85), "UpperArm")
	var claw := Node3D.new()
	claw.name = "Claw"
	claw.position = Vector3(0.0, 0.0, 0.48)
	claw.rotation = Vector3(0.0, -s * 0.42, 0.0)
	arm.add_child(claw)
	MeshKit.sphere(claw, 0.16, Vector3(0.0, 0.0, 0.14), m_pincer, Vector3(1.05, 0.78, 1.7), Vector3.ZERO, 10, 6, "ClawPalm")
	# Fixed lower finger and hinged upper finger.
	var fixed := MeshKit.cone(claw, 0.075, 0.36, Vector3(0.0, -0.065, 0.42), m_pincer, Vector3(PI * 0.5 - 0.10, 0.0, 0.0), 8, "ClawFingerLow")
	fixed.scale = Vector3(0.8, 1.0, 1.0)
	var finger := Node3D.new()
	finger.name = "FingerMovable"
	finger.position = Vector3(0.0, 0.07, 0.22)
	claw.add_child(finger)
	var up := MeshKit.cone(finger, 0.07, 0.34, Vector3(0.0, 0.0, 0.17), m_pincer, Vector3(PI * 0.5 + 0.06, 0.0, 0.0), 8, "ClawFingerHigh")
	up.scale = Vector3(0.8, 1.0, 1.0)
	return finger


## Copies editable resource stats onto this instance. Called by spawners before
## the scorpion enters the tree (and safe to call again at runtime).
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
	return emerged and state != State.DEAD and hp > 0.0


func is_boss() -> bool:
	return boss


func is_buried() -> bool:
	return not emerged


## True while the corpse lies whole and its blood can still be drawn out.
func can_harvest() -> bool:
	return emerged and state == State.DEAD and not harvested and not boss and not _dissolve_started


func get_harvest_point() -> Vector3:
	return global_position + Vector3(0.0, 0.52, 0.0)


## Called when the hunter finishes absorbing the corpse's blood: the husk
## immediately begins crumbling to pale sand.
func mark_harvested() -> void:
	if state != State.DEAD or boss:
		return
	harvested = true
	death_time = maxf(death_time, DISSOLVE_START)


func get_bar_ratio() -> float:
	return clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)


func get_break_ratio() -> float:
	return clampf(break_meter / maxf(break_threshold, 1.0), 0.0, 1.0)


func is_stunned() -> bool:
	return stun_time > 0.0 and is_alive()


func is_vulnerable() -> bool:
	return vulnerable_time > 0.0 and is_alive()


func get_lock_point() -> Vector3:
	return global_position + Vector3(0.0, 0.85, 0.0)


func get_enemy_name() -> String:
	return display_name


func get_felled_text() -> String:
	return felled_text


func get_blood_reward() -> int:
	return blood_reward


## Attack damage for the telegraphed variant (0 = light, 1 = heavy).
func get_attack_damage(variant: int = 0) -> float:
	return attack if variant == 0 else heavy_attack


func _update_world_bar() -> void:
	if world_bar == null:
		return
	world_bar.set_ratio(get_bar_ratio())
	world_bar.set_break_ratio(get_break_ratio())
	world_bar.set_bar_visible(not boss and is_alive() and emerged)


## Bursts out of the sand. `instant` skips the rise animation (used on load and
## when scorpions are restored to a saved hunt).
func emerge(instant: bool = false) -> void:
	if emerged:
		return
	emerged = true
	visible = true
	emerge_time = EMERGE_TIME if instant else 0.0
	rig.visible = true
	state = State.CHASE if instant else State.IDLE
	state_time = 0.0
	attack_cooldown = 0.6
	bar_timer = 3.0
	_update_world_bar()
	if not instant and fx_parent != null and is_instance_valid(fx_parent):
		CombatFX.ash_puff(fx_parent, global_position + Vector3(0.0, 0.25, 0.0), Color(0.82, 0.74, 0.58, 0.88), 30)


func bury() -> void:
	emerged = false
	visible = false
	state = State.IDLE
	state_time = 0.0
	hp = max_hp
	harvested = false
	_clear_break()
	velocity = Vector3.ZERO
	knock = Vector3.ZERO
	_update_world_bar()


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
	var energy := flash * 1.35 + break_flash * 4.8
	for fm in flash_mats:
		var mm: StandardMaterial3D = fm
		mm.emission_energy_multiplier = energy


func _physics_process(delta: float) -> void:
	if frozen:
		return
	_t += delta
	if not emerged:
		return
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

	# Bursting out of the sand: the rig rises while scattering grains.
	if emerge_time < EMERGE_TIME:
		emerge_time += delta
		var eu := clampf(emerge_time / EMERGE_TIME, 0.0, 1.0)
		rig.position.y = lerpf(-0.85, 0.0, 1.0 - pow(1.0 - eu, 2.2))
		rig.rotation.y = home_yaw
		velocity.x = 0.0
		velocity.z = 0.0
		_update_animation(delta, 99.0)
		move_and_slide()
		return
	rig.position.y = 0.0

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
	if home.length() > 0.4 and (not has_target or dist > LEASH_RANGE * 0.9):
		_walking_home = true
		var hd := home.normalized()
		rig.rotation.y = rotate_toward(rig.rotation.y, atan2(hd.x, hd.z), TURN_RATE * delta)
		velocity.x = move_toward(velocity.x, hd.x * CHASE_SPEED * 0.8, 12.0 * delta)
		velocity.z = move_toward(velocity.z, hd.z * CHASE_SPEED * 0.8, 12.0 * delta)
		hp = minf(max_hp, hp + 24.0 * delta)
	else:
		_walking_home = false
		velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
		rig.rotation.y = rotate_toward(rig.rotation.y, home_yaw, TURN_RATE * 0.6 * delta)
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
		velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
		return
	rig.rotation.y = rotate_toward(rig.rotation.y, atan2(to_player.x, to_player.z), TURN_RATE * delta)
	if dist <= ATTACK_TRIGGER and attack_cooldown <= 0.0 and absf(player.global_position.y - global_position.y) < 1.8:
		_begin_attack()
		return
	var dir := to_player.normalized() if dist > 0.05 else Vector3.ZERO
	var want_speed := 0.0
	if dist > 1.65:
		want_speed = CHASE_SPEED * (0.6 if dist < 2.5 else 1.0)
	velocity.x = move_toward(velocity.x, dir.x * want_speed, 11.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * want_speed, 11.0 * delta)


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
	if state_time < windup * 0.8 and has_target and dist < 9.0:
		rig.rotation.y = rotate_toward(rig.rotation.y, atan2(to_player.x, to_player.z), 2.0 * delta)
	var fwd := Vector3(sin(rig.rotation.y), 0.0, cos(rig.rotation.y))
	if state_time >= windup and state_time < windup + strike:
		var u := (state_time - windup) / strike
		var spd: float = float(cfg["lunge"]) / strike * (0.45 + 0.95 * u)
		if has_target and dist < 1.4:
			spd = 0.0
		velocity.x = fwd.x * spd
		velocity.z = fwd.z * spd
	else:
		velocity.x = move_toward(velocity.x, 0.0, 26.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 26.0 * delta)
	if not attack_fx_done and state_time >= windup:
		attack_fx_done = true
		_spawn_attack_fx(fwd)
	if not attack_hit_done and state_time >= windup + float(cfg["hit_at"]):
		attack_hit_done = true
		_do_attack_hit(fwd, cfg)
	if state_time >= total:
		state = State.CHASE
		state_time = 0.0
		attack_cooldown = randf_range(0.6, 1.0) + (0.22 if attack_variant == 1 else 0.0)


func _state_stagger(delta: float, has_target: bool, dist: float) -> void:
	state_time += delta
	knock = knock.lerp(Vector3.ZERO, 1.0 - exp(-5.5 * delta))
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
	swung.emit(global_position + Vector3(0.0, 0.8, 0.0), attack_variant)
	if fx_parent == null or not is_instance_valid(fx_parent):
		return
	if attack_variant == 0:
		CombatFX.slash(fx_parent, global_position + Vector3(0.0, 0.72, 0.0) + fwd * 0.6, rig.rotation.y, "diag_l", 1.9, Color(1.0, 0.74, 0.42, 0.85), 0.22)
	else:
		CombatFX.slash(fx_parent, global_position + Vector3(0.0, 0.9, 0.0) + fwd * 0.75, rig.rotation.y, "vertical", 2.2, Color(1.0, 0.62, 0.28, 0.88), 0.24)


func _do_attack_hit(fwd: Vector3, cfg: Dictionary) -> void:
	if attack_variant == 1 and fx_parent != null and is_instance_valid(fx_parent):
		CombatFX.impact_ring(fx_parent, global_position + fwd * 1.3, Color(1.0, 0.66, 0.32, 0.78), 2.1, 0.34)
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
		attack_evaded.emit(player.global_position + Vector3(0.0, 1.2, 0.0))


func _recover_if_fallen() -> void:
	if global_position.y >= spawn_point.y - 6.0:
		return
	state = State.IDLE
	state_time = 0.0
	_walking_home = false
	knock = Vector3.ZERO
	velocity = Vector3.ZERO
	_clear_break()
	global_position = spawn_point
	rig.rotation.y = home_yaw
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


## Hunter strikes the scorpion with `amount` damage coming from `hit_dir`.
## Steps 1-3 flinch, 4 staggers, 5 is a heavy stagger. Hits also fill the
## break meter scaled by `break_efficiency` (defaults to the hunter's stat);
## a full meter stuns for 1 s and makes the scorpion vulnerable for 5 s.
## Returns damage dealt (after DEF and the vulnerability multiplier).
func take_damage(amount: float, hit_dir: Vector3, step: int, break_efficiency: float = -1.0) -> float:
	if not emerged or state == State.DEAD or hp <= 0.0:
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
	var pos := global_position + Vector3(0.0, 0.9, 0.0) - flat * 0.2
	damaged.emit(dealt, pos, step)
	if hp <= 0.0:
		_enter_death(flat)
		return dealt
	if emerge_time < EMERGE_TIME:
		_update_world_bar()
		return dealt
	# Break buildup is paused while the scorpion is already stunned or vulnerable.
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
		stagger_duration = 0.22 if step <= 3 else (0.42 if step == 4 else 0.85)
		var kb := 1.5 if step <= 3 else (3.4 if step == 4 else 6.6)
		knock = flat * kb
	_update_world_bar()
	return dealt


## Full break: stall the scorpion for 1 s and leave it vulnerable for 5 s. The
## meter's last point detonates in world-space FX and a white-hot body flash.
func _trigger_break(flat: Vector3) -> void:
	break_meter = 0.0
	stun_time = EnemyStats.BREAK_STUN_TIME
	vulnerable_time = EnemyStats.VULNERABLE_TIME
	attack_hit_done = true
	state = State.STAGGER
	state_time = 0.0
	stagger_duration = EnemyStats.BREAK_STUN_TIME
	knock = flat * 3.0
	break_flash = 1.0
	flash = maxf(flash, 1.0)
	_apply_flash()
	if world_bar != null:
		world_bar.play_break_flash()
	if fx_parent != null and is_instance_valid(fx_parent):
		CombatFX.break_burst(fx_parent, global_position, Color(1.0, 0.90, 0.68, 1.0), 1.0)
	broke.emit(global_position + Vector3(0.0, 0.9, 0.0))


func _enter_death(hit_dir: Vector3) -> void:
	state = State.DEAD
	state_time = 0.0
	death_time = 0.0
	knock = hit_dir * 3.2
	attack_cooldown = 99.0
	_dissolve_started = false
	harvested = false
	_clear_break()
	_update_world_bar()
	died.emit(self)


## Restores the scorpion to full health at its post. `emerge_now` false keeps it
## buried under the sand (fresh chapter spawn).
func reset_enemy(emerge_now: bool = true) -> void:
	state = State.IDLE
	state_time = 0.0
	hp = max_hp
	_clear_break()
	knock = Vector3.ZERO
	velocity = Vector3.ZERO
	global_position = spawn_point
	rig.rotation.y = home_yaw
	rig.position = Vector3.ZERO
	rig.scale = Vector3.ONE
	rig.rotation.x = 0.0
	rig.rotation.z = 0.0
	attack_cooldown = 1.0
	bar_timer = 0.0
	_walking_home = false
	_next_variant = 0
	flash = 0.0
	_apply_flash()
	_dissolve_started = false
	harvested = false
	death_time = 0.0
	emerge_time = EMERGE_TIME
	_cur = _rest_pose()
	_apply_pose(_cur)
	if emerge_now:
		emerged = false
		emerge(true)
	else:
		emerged = false
		visible = false
	_update_world_bar()


func _update_animation(delta: float, dist: float) -> void:
	var target: Dictionary
	var rate := 10.0
	if emerge_time < EMERGE_TIME and state != State.CHASE:
		var eu2 := clampf(emerge_time / EMERGE_TIME, 0.0, 1.0)
		target = _rest_pose()
		target["leg_amp"] = 0.85
		target["leg_phase"] = _t * 26.0
		target["claw_l_open"] = 0.85 * (1.0 - eu2 * 0.4)
		target["claw_r_open"] = 0.85 * (1.0 - eu2 * 0.4)
		target["tail_raise"] = 1.05
		target["tail_curl"] = 0.36
		rate = 18.0
	elif state == State.ATTACK:
		target = _attack_pose(attack_variant, state_time)
		var cfg: Dictionary = ATTACKS[attack_variant]
		var windup: float = cfg["windup"]
		var strike: float = cfg["strike"]
		if state_time < windup:
			rate = 16.0
		elif state_time < windup + strike:
			rate = 44.0
		else:
			rate = 12.0
	elif state == State.STAGGER:
		target = _stagger_pose(state_time, stagger_duration)
		rate = 26.0
	elif state == State.CHASE or _walking_home:
		var hspeed := Vector2(velocity.x, velocity.z).length()
		var ratio := clampf(hspeed / CHASE_SPEED, 0.0, 1.0)
		_scurry += delta * (10.0 + 8.0 * ratio) * (1.0 if ratio > 0.08 else 0.0)
		target = _scurry_pose(_t, ratio, dist if state == State.CHASE else 6.0)
		rate = 14.0
	else:
		target = _rest_pose()
		rate = 7.0
	_smooth_to(target, rate, delta)
	_apply_pose(_cur)
	# Eyes flare with the attack tell, with pain, and white-hot on a break.
	var eye_e := 4.2 + flash * 5.0 + break_flash * 14.0
	if state == State.ATTACK:
		var w: float = float(ATTACKS[attack_variant]["windup"])
		eye_e += 4.5 * clampf(state_time / maxf(w, 0.001), 0.0, 1.0)
	m_eye.emission_energy_multiplier = eye_e
	m_sting_tip.emission_energy_multiplier = 1.6 + (3.2 if state == State.ATTACK else 0.0) + break_flash * 5.0
	if eye_light != null:
		eye_light.light_energy = 0.35 + eye_e * 0.06


# ---------------------------------------------------------------------------
# Procedural poses
# ---------------------------------------------------------------------------

func _rest_pose() -> Dictionary:
	return {
		"body_y": 0.60, "body_pitch": 0.0, "body_roll": 0.0,
		"tail_raise": 0.86, "tail_curl": 0.42, "tail_sway": 0.0,
		"arm_l_yaw": 0.52, "arm_r_yaw": -0.52,
		"arm_l_pitch": -0.10, "arm_r_pitch": -0.10,
		"claw_l_open": 0.24, "claw_r_open": 0.24,
		"leg_amp": 0.0, "leg_phase": 0.0,
	}


func _scurry_pose(t: float, ratio: float, dist: float) -> Dictionary:
	var threat := clampf((3.6 - dist) / 1.8, 0.0, 1.0)
	return {
		"body_y": 0.60 + 0.025 * sin(t * 9.0) * ratio,
		"body_pitch": 0.04 * threat + 0.03 * sin(t * 4.0) * ratio,
		"body_roll": 0.05 * sin(t * 8.0 + 0.7) * ratio,
		"tail_raise": 0.96 + 0.12 * threat + 0.07 * sin(t * 2.8),
		"tail_curl": 0.44 + 0.06 * sin(t * 2.2 + 0.6),
		"tail_sway": 0.18 * sin(t * 2.6) + 0.08 * sin(t * 5.3 + 0.4),
		"arm_l_yaw": 0.52 + 0.16 * threat, "arm_r_yaw": -0.52 - 0.16 * threat,
		"arm_l_pitch": -0.06 - 0.24 * threat + 0.06 * sin(t * 5.0),
		"arm_r_pitch": -0.06 - 0.24 * threat + 0.06 * sin(t * 5.0 + PI),
		"claw_l_open": 0.26 + 0.34 * threat + 0.09 * sin(t * 6.0),
		"claw_r_open": 0.26 + 0.34 * threat + 0.09 * sin(t * 6.0 + PI * 0.7),
		"leg_amp": 0.35 + 0.65 * ratio,
		"leg_phase": _scurry,
	}


func _attack_pose(variant: int, t: float) -> Dictionary:
	var cfg: Dictionary = ATTACKS[variant]
	var windup: float = cfg["windup"]
	var strike: float = cfg["strike"]
	var recover: float = cfg["recover"]
	var total: float = windup + strike + recover
	var base := _rest_pose()
	var wind: Dictionary
	var follow: Dictionary
	if variant == 0:
		# Pincer rake: rear back with both claws spread wide, then slam them shut.
		wind = {
			"body_y": 0.68, "body_pitch": -0.32, "body_roll": 0.0,
			"tail_raise": 1.08, "tail_curl": 0.40, "tail_sway": 0.0,
			"arm_l_yaw": 0.86, "arm_r_yaw": -0.86,
			"arm_l_pitch": -0.78, "arm_r_pitch": -0.78,
			"claw_l_open": 0.95, "claw_r_open": 0.95,
			"leg_amp": 0.15, "leg_phase": _scurry,
		}
		follow = {
			"body_y": 0.50, "body_pitch": 0.26, "body_roll": 0.0,
			"tail_raise": 0.80, "tail_curl": 0.44, "tail_sway": 0.0,
			"arm_l_yaw": 0.16, "arm_r_yaw": -0.16,
			"arm_l_pitch": 0.24, "arm_r_pitch": 0.24,
			"claw_l_open": -0.06, "claw_r_open": -0.06,
			"leg_amp": 0.15, "leg_phase": _scurry,
		}
	else:
		# Tail lash: arch the tail high and quiver, then whip it down and forward.
		wind = {
			"body_y": 0.66, "body_pitch": -0.24, "body_roll": 0.10,
			"tail_raise": 1.22, "tail_curl": 0.34, "tail_sway": 0.26,
			"arm_l_yaw": 0.78, "arm_r_yaw": -0.78,
			"arm_l_pitch": -0.42, "arm_r_pitch": -0.42,
			"claw_l_open": 0.55, "claw_r_open": 0.55,
			"leg_amp": 0.15, "leg_phase": _scurry,
		}
		follow = {
			"body_y": 0.46, "body_pitch": 0.30, "body_roll": -0.08,
			"tail_raise": 0.32, "tail_curl": 0.62, "tail_sway": -0.16,
			"arm_l_yaw": 0.42, "arm_r_yaw": -0.42,
			"arm_l_pitch": 0.16, "arm_r_pitch": 0.16,
			"claw_l_open": 0.2, "claw_r_open": 0.2,
			"leg_amp": 0.15, "leg_phase": _scurry,
		}
	if t < windup:
		var u := smoothstep(0.0, 1.0, t / maxf(windup, 0.001))
		var quiver := 0.018 * u
		var w := _blend_pose(base, wind, u)
		w["arm_l_pitch"] = float(w["arm_l_pitch"]) + sin(t * 60.0) * quiver
		w["arm_r_pitch"] = float(w["arm_r_pitch"]) + sin(t * 60.0 + 1.0) * quiver
		w["tail_sway"] = float(w["tail_sway"]) + sin(t * 52.0) * quiver * 4.0
		return w
	elif t < windup + strike:
		var u2 := (t - windup) / strike
		return _blend_pose(wind, follow, 1.0 - pow(1.0 - u2, 2.4))
	else:
		var u3 := smoothstep(0.0, 1.0, clampf((t - windup - strike) / maxf(recover, 0.001), 0.0, 1.0))
		var f := _blend_pose(follow, base, u3)
		f["leg_amp"] = 0.12
		f["leg_phase"] = _scurry
		return f


func _stagger_pose(t: float, dur: float) -> Dictionary:
	var p := _rest_pose()
	var u := clampf(t / maxf(dur, 0.001), 0.0, 1.0)
	var k := sin(u * PI)
	p["body_y"] = 0.60 + 0.06 * k
	p["body_roll"] = 0.34 * k
	p["body_pitch"] = -0.26 * k
	p["tail_raise"] = 0.86 + 0.2 * k
	p["tail_curl"] = 0.42 - 0.12 * k
	p["tail_sway"] = 0.4 * k
	p["arm_l_yaw"] = 0.52 + 0.42 * k
	p["arm_r_yaw"] = -0.52 - 0.42 * k
	p["arm_l_pitch"] = -0.10 - 0.5 * k
	p["arm_r_pitch"] = -0.10 - 0.5 * k
	p["claw_l_open"] = 0.24 + 0.6 * k
	p["claw_r_open"] = 0.24 + 0.6 * k
	p["leg_amp"] = 0.6 * k
	p["leg_phase"] = _t * 22.0
	return p


func _blend_pose(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k in a:
		out[k] = lerpf(float(a[k]), float(b.get(k, a[k])), t)
	return out


func _smooth_to(target: Dictionary, rate: float, delta: float) -> void:
	var f := 1.0 - exp(-rate * delta)
	for k in _cur:
		_cur[k] = lerpf(float(_cur[k]), float(target.get(k, _cur[k])), f)


func _apply_pose(p: Dictionary) -> void:
	body.position.y = float(p["body_y"])
	body.rotation = Vector3(float(p["body_pitch"]), 0.0, float(p["body_roll"]))
	# Tail: first joint carries the raise, later joints curl over the back.
	var raise_a := float(p["tail_raise"])
	var curl := float(p["tail_curl"])
	var sway := float(p["tail_sway"])
	tail_base.rotation = Vector3(raise_a, sway, 0.0)
	for i in range(tail_segs.size()):
		var seg: Node3D = tail_segs[i]
		seg.rotation = Vector3(curl * (0.90 + 0.12 * float(i + 1)), sway * (0.30 if i % 2 == 0 else -0.22), 0.0)
	# Pincers.
	arm_l.rotation = Vector3(float(p["arm_l_pitch"]), float(p["arm_l_yaw"]), -0.22)
	arm_r.rotation = Vector3(float(p["arm_r_pitch"]), float(p["arm_r_yaw"]), 0.22)
	finger_l.rotation.x = -float(p["claw_l_open"]) * 0.8
	finger_r.rotation.x = -float(p["claw_r_open"]) * 0.8
	# Legs: alternating gait along local Z with a slight knee lift.
	var amp := float(p["leg_amp"])
	var ph := float(p["leg_phase"])
	for entry in legs:
		var hip: Node3D = entry["hip"]
		var knee: Node3D = entry["knee"]
		var side: float = float(entry["side"])
		var idx: float = float(entry["index"])
		var gait := ph + idx * PI * 0.55 + (0.0 if side > 0.0 else PI)
		var swing := sin(gait) * amp * 0.42
		var lift := maxf(0.0, cos(gait)) * amp * 0.34
		hip.rotation = Vector3(swing, float(entry["base_yaw"]), float(entry["base_z"]))
		knee.rotation = Vector3(-swing * 0.6, 0.0, float(entry["knee_bend"]) + side * lift)


# ---------------------------------------------------------------------------
# Death: curl, topple and crumble into pale sand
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

	var curl := {
		"body_y": 0.40, "body_pitch": 0.22, "body_roll": 0.0,
		"tail_raise": 1.25, "tail_curl": 0.52, "tail_sway": 0.0,
		"arm_l_yaw": 0.22, "arm_r_yaw": -0.22,
		"arm_l_pitch": 0.52, "arm_r_pitch": 0.52,
		"claw_l_open": 0.02, "claw_r_open": 0.02,
		"leg_amp": 0.0, "leg_phase": 0.0,
	}
	var curl_pose := _blend_pose(_cur, curl, smoothstep(0.0, 0.28, death_time))
	curl_pose["body_y"] = float(curl_pose["body_y"]) + 0.05 * maxf(0.0, 1.0 - absf(death_time - 0.5) * 3.0)
	_apply_pose(curl_pose)
	# Legs curl inward under the body, then the whole husk rolls onto its back.
	var flip := smoothstep(0.30, 0.95, death_time) * 0.72
	rig.rotation.z = flip * 0.6
	rig.rotation.x = flip
	for entry in legs:
		var hip: Node3D = entry["hip"]
		var knee: Node3D = entry["knee"]
		var side: float = float(entry["side"])
		var tight := smoothstep(0.0, 0.35, death_time)
		hip.rotation.x = float(hip.rotation.x) + 0.25 * tight
		knee.rotation.z = float(entry["knee_bend"]) + side * (0.9 * tight)

	# Eyes gutter and the venom glow fades.
	var eye_e := clampf(1.0 - death_time / 1.0, 0.0, 1.0)
	m_eye.emission_energy_multiplier = 4.2 + eye_e * 4.5
	m_sting_tip.emission_energy_multiplier = 1.6 * eye_e
	if eye_light != null:
		eye_light.light_energy = eye_e * 0.5

	if (harvested or boss) and death_time >= DISSOLVE_START:
		if not _dissolve_started:
			_dissolve_started = true
			if fx_parent != null and is_instance_valid(fx_parent):
				_puff = CombatFX.ash_puff(fx_parent, global_position + Vector3(0.0, 0.35, 0.0), Color(0.86, 0.78, 0.62, 0.9), 38)
		var du := clampf((death_time - DISSOLVE_START) / (DISSOLVE_END - DISSOLVE_START), 0.0, 1.0)
		rig.scale = Vector3(1.0 + 0.08 * du, maxf(1.0 - 0.95 * du, 0.02), 1.0 + 0.08 * du)
		rig.position.y = -0.08 * du
		if du >= 1.0:
			if is_instance_valid(_puff):
				var puff := _puff
				puff.emitting = false
				var tw := puff.create_tween()
				tw.tween_interval(1.6)
				tw.tween_callback(puff.queue_free)
			freed.emit(self)
			queue_free()
