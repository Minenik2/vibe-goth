class_name HunterPlayer
extends CharacterBody3D
## Third-person dhampir hunter controller: orbit camera with soft lock-on,
## spring-arm collision, coyote-time jumping, sprinting, dodge rolls with
## invulnerability frames, a five-hit light attack chain scaled by the
## PlayerStats ATK resource (whose HP total drives maximum vitality) and
## respawn safety nets. All combat animation lives in HunterModel.

signal respawned
signal health_changed(hp: float, max_hp: float)
signal hurt(amount: float)
signal died
signal attack_swung(step: int, world_pos: Vector3)
signal dodged(world_pos: Vector3)
signal footstep(world_pos: Vector3, sprinting: bool)
signal ultimate_started
signal ultimate_impact(world_pos: Vector3, radius: float)
signal ultimate_ended
signal ultimate_energy_changed(energy: float, max_energy: float)
signal gun_fired(world_pos: Vector3, target_pos: Vector3, hit: bool)
signal gun_ammo_changed(ammo: int, max_ammo: int)
signal gun_empty(world_pos: Vector3)

const WALK_SPEED := 3.15
const RUN_SPEED := 6.35
const LOCKED_MOVE_SPEED := 3.35
## Careful stalk speed while holding the absorb / aim binding.
const AIM_MOVE_SPEED := 1.45
const JUMP_VELOCITY := 6.3
const GRAVITY := 19.0
const ACCEL_GROUND := 24.0
const ACCEL_AIR := 8.5
const MOUSE_SENS := 0.0024
const PITCH_MIN := -1.05
const PITCH_MAX := 0.34
const FALL_RECLAIM_Y := -2.3

# --- Camera framing --------------------------------------------------------
## The eye rides above the hunter's shoulders and looks down the road rather
## than level with the hips. Lock-on lifts it a little further and keeps the
## same raised, slightly downward vantage instead of flattening out.
const CAM_HEIGHT := 1.95
const CAM_PITCH := -0.24
const LOCK_CAM_HEIGHT := 2.18
const LOCK_PITCH_BIAS := 0.06

## Holding the absorb binding settles the hunter into an aiming stance: the
## camera draws in a touch and slips right over the shoulder, the walk slows
## to a careful stalk and the left hand points along the centre-screen gothic
## reticle.
const AIM_SPRING_PULL := 1.0
const AIM_MIN_SPRING := 2.4
const AIM_FOV_PULL := 7.0
const AIM_ZOOM_RATE := 10.0
const AIM_FACE_RATE := 16.0
const AIM_SHOULDER := 0.58
## How close (as a fraction of viewport height) a blood-suck point must sit to
## the centre reticle before the hunter may draw blood from it.
const AIM_RETICLE_TOLERANCE := 0.07

# --- Combat tuning ---------------------------------------------------------
const HURT_STUN := 0.30
const HURT_KNOCKBACK := 6.8
const LOCK_RANGE := 28.0
const LOCK_BREAK_RANGE := 34.0
const LOCK_CAM_RATE := 10.0
const LOCK_SHOULDER := 0.72
const LOCK_YAW_MAX := 0.28
const DODGE_DURATION := 0.56
const DODGE_DIST := 4.4
const DODGE_BACKSTEP_DIST := 2.7
const DODGE_IFRAME_START := 0.03
const DODGE_IFRAME_END := 0.42
const DODGE_COOLDOWN := 0.16
## Fraction of the roll after which holding Shift + a direction cancels the
## stand-up tail and bursts straight into a sprint (i-frames end at 0.75).
const DODGE_SPRINT_CANCEL := 0.84
const COMBO_GRACE := 0.55

## Five-hit light attack chain. Every link escalates in damage, reach, lunge,
## blade glow, screen-shake and silhouette. `hit` is the moment the blade
## connects, `cancel` the moment a buffered next attack may begin.
## `damage` is the strike's base damage at PlayerStats.REFERENCE_ATK; the
## actual hit scales with the hunter's ATK (strike_damage). `ammo` is the
## Ammunition fed into the handgun when that strike lands (the 1st and 3rd
## grant 1, the 2nd and 4th grant none, the 5th grants 2).
const ATTACKS := [
	{"name": "Opening Cut", "damage": 14.0, "ammo": 1, "duration": 0.50, "hit": 0.19, "cancel": 0.30, "lunge": 1.05, "range": 2.55, "arc": 105.0, "fx": "diag_r", "fx_radius": 2.35, "shake": 0.10, "glow": Color(0.62, 0.78, 1.0, 0.95)},
	{"name": "Rising Riposte", "damage": 17.0, "ammo": 0, "duration": 0.48, "hit": 0.185, "cancel": 0.30, "lunge": 1.05, "range": 2.60, "arc": 105.0, "fx": "diag_l", "fx_radius": 2.45, "shake": 0.12, "glow": Color(0.68, 0.82, 1.0, 0.95)},
	{"name": "Heaven's Cleave", "damage": 21.0, "ammo": 1, "duration": 0.56, "hit": 0.245, "cancel": 0.39, "lunge": 1.30, "range": 2.85, "arc": 72.0, "fx": "vertical", "fx_radius": 2.50, "shake": 0.18, "glow": Color(0.76, 0.86, 1.0, 1.0)},
	{"name": "Wheel of Vesper", "damage": 26.0, "ammo": 0, "duration": 0.66, "hit": 0.365, "cancel": 0.52, "lunge": 1.15, "range": 3.05, "arc": 180.0, "fx": "spin", "fx_radius": 2.90, "shake": 0.22, "glow": Color(0.92, 0.86, 0.97, 1.0)},
	{"name": "Vesper's Verdict", "damage": 34.0, "ammo": 2, "duration": 0.76, "hit": 0.375, "cancel": 0.55, "lunge": 1.65, "range": 3.30, "arc": 98.0, "fx": "verdict", "fx_radius": 3.30, "shake": 0.34, "glow": Color(1.0, 0.62, 0.42, 1.0)},
]

# --- Ultimate: Vesper's Wrath ----------------------------------------------
## Landing sword hits charges the bottom-right gauge; at full charge the
## `ultimate` binding (Q) freezes the world, swings the camera in front of the
## hunter for a dramatic wind-up, then detonates a massive crimson-gold AoE
## slash before the camera returns and the ability counts down its cooldown.
const ULT_MAX := 100.0
const ULT_ENERGY_PER_HIT := 14.0
const ULT_ENERGY_ON_KILL := 16.0
const ULT_COOLDOWN := 18.0
const ULT_DURATION := 2.75
const ULT_IMPACT_TIME := 1.55
const ULT_CAM_IN := 0.85
const ULT_DAMAGE := 90.0
const ULT_RADIUS := 8.0

# Victorian sidearm: five chambers, one round per trigger pull, only fired
# into the locked target. Basic strikes feed Ammunition according to ATTACKS
# (`ammo`): 1st +1, 2nd +0, 3rd +1, 4th +0, 5th +2 on hit. A landed ultimate
# strike also feeds one fresh round back into the cylinder.
const GUN_MAX_AMMO := 5
const GUN_DAMAGE := 20.0
const GUN_COOLDOWN := 0.45
## Ammunition restored by an ultimate strike that lands on an enemy.
const GUN_REGEN_PER_HIT := 1
const GUN_EMPTY_CLICK_CD := 0.30

var model: HunterModel
var cam_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var hero_light: OmniLight3D

var yaw := 0.0
var pitch := CAM_PITCH
var spring_dist := 5.35
var _target_spring := 5.35
var input_locked := false
## Scripted arrival walk: a world-space horizontal velocity driven by a
## cinematic while input is locked. Zero during normal play.
var cinematic_walk := Vector3.ZERO
## Depth below which the hunter is reclaimed as "fallen". Chaythe's ravine
## uses the default; the Pale Shore lowers it so its low dunes never count.
var fall_reclaim_y := FALL_RECLAIM_Y
var spawn_point := Vector3(0.0, 0.15, 18.0)
var safe_position := Vector3(0.0, 0.15, 18.0)
var _safe_timer := 0.0
var _coyote := 0.0
var _jump_buffer := 0.0
var _cam_height := CAM_HEIGHT
var _shoulder_x := 0.0
var _land_smooth := 0.0
var _fall_cooldown := 0.0
var _step_time := 0.0
var mouse_captured := false
var _aiming := false
var _aim_blend := 0.0

# --- Combat state ----------------------------------------------------------
## Base/bonus ATK, HP, DEF and CRIT pools; base values are copied from the
## editable resource/player.tres and bonus stats come from the D&D attributes
## (STR / ERO / CON) through set_attributes().
var stats: PlayerStats = PlayerStats.load_base()
var hp := 100.0
## Maximum vitality, derived from PlayerStats.hp (base + bonus HP).
var max_hp: float:
	get:
		return stats.hp
var targets: Array = []
var lock_target: Node3D = null
var fx_parent: Node3D

var _attack_queued := false
var _combo_buffer := false
var combo_step := 0
var combo_window := 0.0
var _attack_dir := Vector3(0.0, 0.0, -1.0)
var _attack_hit_done := true
var _attack_fx_done := true

var _dodge_dir := Vector3.ZERO
var _dodge_dist := 0.0
var _dodge_cd := 0.0
var _dodge_backward := false
var _sprint_snap := false
var _hurt_time := 0.0
var _hurt_knock := Vector3.ZERO
var _shake := 0.0
var _fov_punch := 0.0

# --- Ultimate state ---------------------------------------------------------
var ultimate_energy := 0.0
var _ult_active := false
var _ult_time := 0.0
var _ult_cd := 0.0
var _ult_impact_done := false
var _ult_fx_stage := 0
var _ult_dir := Vector3(0.0, 0.0, -1.0)
var _ult_camera: Camera3D = null
var _ult_light: OmniLight3D = null
var _ult_cam_from_pos := Vector3.ZERO
var _ult_cam_from_basis := Basis.IDENTITY
var _ult_cam_from_fov := 64.0

# --- Sidearm state ----------------------------------------------------------
# Victorian handgun: five chambers. One round per trigger pull at the locked
# target; landed hits refill the cylinder. See GUN_* constants above.
var gun_ammo := GUN_MAX_AMMO
var _gun_cd := 0.0
var _gun_empty_cd := 0.0

# Instrumentation read by the automated combat self-test.
var attack_log: Array = []
var hit_log: Array = []


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.5
	floor_stop_on_slope = true
	safe_margin = 0.02

	var col := CollisionShape3D.new()
	col.name = "BodyCapsule"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.78
	col.shape = cap
	col.position = Vector3(0, 0.89, 0)
	add_child(col)

	model = HunterModel.new()
	model.name = "HunterModel"
	model.rotation.y = PI
	model.footstep.connect(_on_model_footstep)
	add_child(model)

	cam_pivot = Node3D.new()
	cam_pivot.name = "CameraPivot"
	cam_pivot.position = Vector3(0, 1.52, 0)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.name = "SpringArm"
	spring_arm.spring_length = spring_dist
	spring_arm.collision_mask = 1
	spring_arm.margin = 0.22
	var sphere := SphereShape3D.new()
	sphere.radius = 0.24
	spring_arm.shape = sphere
	cam_pivot.add_child(spring_arm)
	spring_arm.add_excluded_object(get_rid())

	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.current = true
	camera.fov = 64.0
	camera.near = 0.06
	camera.far = 340.0
	spring_arm.add_child(camera)

	# A whisper of cool fill light travelling with the camera keeps the dark
	# costume legible without flattening the moonlit scene.
	hero_light = OmniLight3D.new()
	hero_light.name = "HeroFill"
	hero_light.position = Vector3(0.95, 0.55, -1.2)
	hero_light.light_color = Color(0.66, 0.72, 1.0)
	hero_light.light_energy = 3.4
	hero_light.omni_range = 10.0
	hero_light.omni_attenuation = 0.85
	hero_light.light_specular = 0.35
	hero_light.shadow_enabled = false
	camera.add_child(hero_light)

	hp = stats.hp
	global_position = spawn_point
	safe_position = spawn_point
	model.rotation.y = PI
	_update_camera_transform(0.0)
	if DisplayServer.get_name() != "headless":
		set_mouse_captured(true)


func _on_model_footstep(world_pos: Vector3, sprinting: bool) -> void:
	footstep.emit(world_pos, sprinting)


func set_mouse_captured(capture: bool) -> void:
	mouse_captured = capture
	if capture:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Scripted walk for cinematics: sets a world-space horizontal velocity that
## drives the hunter while input stays locked. Clear with Vector3.ZERO.
func set_cinematic_walk(world_velocity: Vector3) -> void:
	cinematic_walk = Vector3(world_velocity.x, 0.0, world_velocity.z)


func set_control_enabled(enabled: bool) -> void:
	if not enabled:
		cancel_ultimate()
	input_locked = not enabled
	if not enabled:
		_cancel_actions()
	elif DisplayServer.get_name() != "headless":
		set_mouse_captured(true)


# ---------------------------------------------------------------------------
# Public combat requests (also used by the automated QA drivers)
# ---------------------------------------------------------------------------

func request_attack() -> void:
	if _ult_active:
		return
	_attack_queued = true


func request_lock_toggle() -> void:
	if input_locked or _ult_active:
		return
	if _lock_active():
		lock_target = null
	else:
		lock_target = _find_lock_target()


## True while the hunter is holding the absorb / aim binding.
func is_aiming() -> bool:
	return _aiming


## True when the hunter is in the aim stance and the centre-screen gothic
## reticle rests on `world_pos`. Harvesting a husk requires aiming at its
## `get_harvest_point()`.
func is_aiming_at(world_pos: Vector3) -> bool:
	if not _aiming or camera == null:
		return false
	if camera.is_position_behind(world_pos):
		return false
	var vp := get_viewport().get_visible_rect().size
	if vp.y < 1.0 or vp.x < 1.0:
		return false
	var sp := camera.unproject_position(world_pos)
	var tolerance := maxf(34.0, vp.y * AIM_RETICLE_TOLERANCE)
	return sp.distance_to(vp * 0.5) <= tolerance


## Rotates the camera so its centre aim ray passes through `world_pos`. Used by
## the automated QA drivers to line up a blood-absorption shot.
func aim_camera_at(world_pos: Vector3) -> void:
	_update_camera_transform(0.0)
	var shoulder := _shoulder_x
	var sd := spring_dist
	var h := _cam_height
	for i in range(12):
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		var pivot := global_position + Vector3(0.0, h, 0.0) + right * shoulder
		var cam_pos := pivot + Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3(0.0, 0.0, sd)
		var to := world_pos - cam_pos
		var flat := Vector2(to.x, to.z).length()
		if flat > 0.001:
			yaw = atan2(-to.x, -to.z)
		pitch = clampf(atan2(to.y, flat), PITCH_MIN, PITCH_MAX)
	_update_camera_transform(0.0)


## Starts a dodge roll in `dir` (or a backstep when `dir` is zero). Used by the
## automated QA driver; in normal play Shift drives the same code path.
func request_dodge(dir: Vector3 = Vector3.ZERO) -> void:
	var d := Vector3(dir.x, 0.0, dir.z)
	_start_dodge(d, d.length() > 0.08)


## Starts an attack directly, bypassing input (capture director / QA hook).
func force_attack(step: int, dir: Vector3 = Vector3.ZERO) -> void:
	_start_attack(clampi(step, 1, ATTACKS.size()), dir)


# ---------------------------------------------------------------------------
# Ultimate: Vesper's Wrath
# ---------------------------------------------------------------------------

func ultimate_cooldown_left() -> float:
	return _ult_cd


func is_ultimate_active() -> bool:
	return _ult_active


func is_ultimate_ready() -> bool:
	return not _ult_active and _ult_cd <= 0.0 and ultimate_energy >= ULT_MAX and hp > 0.0


## Seconds the camera choreography has been running (0 when inactive).
func ultimate_phase_time() -> float:
	return _ult_time if _ult_active else 0.0


# ---------------------------------------------------------------------------
# Victorian handgun
# ---------------------------------------------------------------------------

## Seconds until the next round can be fired.
func gun_cooldown_left() -> float:
	return _gun_cd


## Refills the cylinder to GUN_MAX_AMMO (chapter changes, save loads, respawns).
func reset_gun() -> void:
	_gun_cd = 0.0
	_gun_empty_cd = 0.0
	if gun_ammo != GUN_MAX_AMMO:
		gun_ammo = GUN_MAX_AMMO
		gun_ammo_changed.emit(gun_ammo, GUN_MAX_AMMO)


## Feeds fresh rounds into the cylinder, capped at GUN_MAX_AMMO.
func add_gun_ammo(amount: int) -> void:
	if amount <= 0:
		return
	var before := gun_ammo
	gun_ammo = mini(GUN_MAX_AMMO, gun_ammo + amount)
	if gun_ammo != before:
		gun_ammo_changed.emit(gun_ammo, GUN_MAX_AMMO)


## Fires one round into the locked target. Returns true when a shot left the
## barrel; a dry trigger pull emits `gun_empty` instead.
func request_gun_shot() -> bool:
	if input_locked or _ult_active or hp <= 0.0 or _hurt_time > 0.0:
		return false
	if not is_instance_valid(model):
		return false
	if model.attack_step > 0 or model.dodge_time >= 0.0:
		return false
	if _gun_cd > 0.0:
		return false
	if not _lock_active():
		return false
	if gun_ammo <= 0:
		if _gun_empty_cd <= 0.0:
			_gun_empty_cd = GUN_EMPTY_CLICK_CD
			gun_empty.emit(global_position)
		return false
	_fire_gun()
	return true


func _fire_gun() -> void:
	var t: Node3D = lock_target
	var target_pos: Vector3 = t.global_position + Vector3(0.0, 1.12, 0.0)
	var dir := _flat_dir_to(t.global_position, Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y)))
	model.rotation.y = atan2(dir.x, dir.z)
	gun_ammo -= 1
	_gun_cd = GUN_COOLDOWN
	var dealt: float = t.take_damage(GUN_DAMAGE, dir, 1, stats.break_efficiency)
	var hit := dealt > 0.0
	if hit:
		hit_log.append({"step": 1, "damage": dealt, "gun": true})
	# Muzzle sits slightly to the hunter's right so the flash clears the hat
	# brim from the chase camera.
	var muzzle_right := dir.cross(Vector3.UP)
	if muzzle_right.length() > 0.01:
		muzzle_right = muzzle_right.normalized()
	var muzzle := global_position + Vector3(0.0, 1.40, 0.0) + dir * 0.68 + muzzle_right * 0.34
	if fx_parent != null and is_instance_valid(fx_parent):
		CombatFX.gun_muzzle_flash(fx_parent, muzzle, dir, Color(1.0, 0.80, 0.46, 0.95))
		CombatFX.hit_burst(fx_parent, muzzle, Color(1.0, 0.84, 0.54, 0.95), 1.1)
		if hit:
			CombatFX.hit_burst(fx_parent, target_pos, Color(1.0, 0.72, 0.46, 0.95), 1.25)
			CombatFX.impact_ring(fx_parent, t.global_position + Vector3(0.0, 0.1, 0.0), Color(1.0, 0.66, 0.36, 0.8), 0.9, 0.24)
		var end_pos: Vector3 = target_pos if hit else muzzle + dir * 14.0
		CombatFX.gun_tracer(fx_parent, muzzle, end_pos, Color(1.0, 0.86, 0.60, 0.92), 0.16 * CombatFX.fx_lifetime_scale)
	_shake = maxf(_shake, 0.34)
	_fov_punch = maxf(_fov_punch, 0.5)
	model.start_gun_shot()
	gun_ammo_changed.emit(gun_ammo, GUN_MAX_AMMO)
	gun_fired.emit(muzzle, target_pos, hit)


## Adds a camera kick (and optional FOV punch) without touching gameplay
## state; used by heavy beats such as an enemy's break detonation.
func add_shake(strength: float, fov_punch: float = 0.0) -> void:
	_shake = maxf(_shake, maxf(strength, 0.0))
	_fov_punch = maxf(_fov_punch, maxf(fov_punch, 0.0))


## Adds charge to the ultimate gauge (hits call this; also a QA/capture hook).
func add_ult_energy(amount: float) -> void:
	if amount <= 0.0:
		return
	var before := ultimate_energy
	ultimate_energy = clampf(ultimate_energy + amount, 0.0, ULT_MAX)
	if ultimate_energy != before:
		ultimate_energy_changed.emit(ultimate_energy, ULT_MAX)


## Clears the gauge and any cooldown (save loads, chapter changes, respawns).
func reset_ultimate() -> void:
	cancel_ultimate()
	_ult_cd = 0.0
	if ultimate_energy != 0.0:
		ultimate_energy = 0.0
		ultimate_energy_changed.emit(0.0, ULT_MAX)


## Triggers the ultimate when the gauge is full and off cooldown.
func request_ultimate() -> bool:
	if input_locked or _ult_active or _ult_cd > 0.0 or ultimate_energy < ULT_MAX or hp <= 0.0:
		return false
	if not is_instance_valid(model):
		return false
	_begin_ultimate()
	return true


## Aborts the ultimate immediately (restoring the camera and ending the
## freeze). The cooldown and charge are left untouched.
func cancel_ultimate() -> void:
	if not _ult_active:
		return
	_ult_active = false
	_ult_time = 0.0
	_ult_impact_done = false
	if is_instance_valid(model):
		model.cancel_ultimate()
	_destroy_ult_camera()
	ultimate_ended.emit()


func _begin_ultimate() -> void:
	_ult_active = true
	_ult_time = 0.0
	_ult_impact_done = false
	_ult_fx_stage = 0
	_ult_cd = ULT_COOLDOWN
	ultimate_energy = 0.0
	ultimate_energy_changed.emit(0.0, ULT_MAX)
	_ult_dir = Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	if _ult_dir.length() < 0.1:
		_ult_dir = Vector3(0.0, 0.0, 1.0)
	else:
		_ult_dir = _ult_dir.normalized()
	velocity = Vector3.ZERO
	_hurt_time = 0.0
	_hurt_knock = Vector3.ZERO
	_dodge_cd = 0.0
	_attack_queued = false
	_combo_buffer = false
	combo_step = 0
	combo_window = 0.0
	_attack_hit_done = true
	_attack_fx_done = true
	if model.attack_step > 0 or model.dodge_time >= 0.0:
		model.cancel_combat()
	model.start_ultimate(ULT_DURATION, ULT_IMPACT_TIME)
	_create_ult_camera()
	if fx_parent != null and is_instance_valid(fx_parent):
		var center := global_position + Vector3(0.0, 1.12, 0.0)
		CombatFX.slash(fx_parent, center, atan2(_ult_dir.x, _ult_dir.z), "spin", 2.5, Color(1.0, 0.42, 0.32, 0.95), 0.65)
		CombatFX.impact_ring(fx_parent, global_position, Color(1.0, 0.62, 0.35, 0.9), 3.2, 0.85)
	ultimate_started.emit()


func _step_ultimate(delta: float) -> void:
	_ult_time += delta
	_shake = maxf(0.0, _shake - delta * 2.6)
	_fov_punch = maxf(0.0, _fov_punch - delta * 4.5)
	_hurt_time = 0.0
	combo_window = 0.0
	_attack_queued = false
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		velocity.y = maxf(velocity.y, -32.0)
	elif velocity.y < 0.0:
		velocity.y = 0.0
	move_and_slide()
	model.animate(delta, 0.0, is_on_floor(), velocity.y, false)
	_update_ultimate_fx()
	if not _ult_impact_done and _ult_time >= ULT_IMPACT_TIME:
		_ult_impact_done = true
		_resolve_ultimate_strike()
	_update_ultimate_camera()
	if _ult_time >= ULT_DURATION:
		cancel_ultimate()


func _update_ultimate_fx() -> void:
	if fx_parent == null or not is_instance_valid(fx_parent):
		return
	var center := global_position + Vector3(0.0, 1.15, 0.0)
	var yaw := atan2(_ult_dir.x, _ult_dir.z)
	if _ult_fx_stage == 0 and _ult_time >= 0.38:
		_ult_fx_stage = 1
		CombatFX.impact_ring(fx_parent, global_position, Color(1.0, 0.52, 0.34, 0.85), 2.6, 0.65)
		CombatFX.slash(fx_parent, center, yaw + 0.8, "diag_l", 2.1, Color(1.0, 0.66, 0.42, 0.9), 0.5)
	elif _ult_fx_stage == 1 and _ult_time >= 0.86:
		_ult_fx_stage = 2
		CombatFX.impact_ring(fx_parent, global_position, Color(1.0, 0.70, 0.42, 0.9), 3.9, 0.7)
		CombatFX.slash(fx_parent, center, yaw - 0.7, "vertical", 2.7, Color(1.0, 0.74, 0.50, 0.95), 0.55)
		CombatFX.hit_burst(fx_parent, center + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.72, 0.5, 0.9), 1.2)
	elif _ult_fx_stage == 2 and _ult_time >= ULT_IMPACT_TIME - 0.30:
		_ult_fx_stage = 3
		CombatFX.impact_ring(fx_parent, global_position, Color(1.0, 0.86, 0.62, 0.95), 1.6, 0.45)


func _resolve_ultimate_strike() -> void:
	_shake = maxf(_shake, 1.25)
	_fov_punch = maxf(_fov_punch, 2.4)
	var yaw := atan2(_ult_dir.x, _ult_dir.z)
	var glow := Color(1.0, 0.55, 0.36, 1.0)
	if fx_parent != null and is_instance_valid(fx_parent):
		var center := global_position + Vector3(0.0, 1.0, 0.0)
		CombatFX.impact_ring(fx_parent, global_position, Color(1.0, 0.72, 0.42, 0.95), ULT_RADIUS, 0.75)
		CombatFX.impact_ring(fx_parent, global_position, Color(1.0, 0.30, 0.24, 0.9), ULT_RADIUS * 0.62, 0.52)
		CombatFX.slash(fx_parent, center, yaw, "verdict", 4.4, Color(1.0, 0.55, 0.36, 1.0), 0.55)
		CombatFX.slash(fx_parent, center, yaw + PI * 0.5, "spin", ULT_RADIUS * 0.55, Color(0.82, 0.24, 0.30, 0.95), 0.5)
		CombatFX.hit_burst(fx_parent, center + _ult_dir * 1.2, Color(1.0, 0.66, 0.42, 0.95), 2.4)
	for t in targets:
		if not is_instance_valid(t) or not t.is_alive():
			continue
		var to: Vector3 = t.global_position - global_position
		if absf(to.y) > 4.5:
			continue
		to.y = 0.0
		var d := to.length()
		if d > ULT_RADIUS + 0.4:
			continue
		var dir := to.normalized() if d > 0.05 else _ult_dir
		var dealt: float = t.take_damage(ULT_DAMAGE, dir, 5, stats.break_efficiency)
		if dealt > 0.0:
			hit_log.append({"step": 5, "damage": dealt, "ultimate": true})
			# A landed strike also feeds the sidearm.
			add_gun_ammo(GUN_REGEN_PER_HIT)
			if fx_parent != null and is_instance_valid(fx_parent):
				CombatFX.hit_burst(fx_parent, t.global_position + Vector3(0.0, 1.25, 0.0), Color(1.0, 0.6, 0.36, 0.95), 1.8)
				CombatFX.impact_ring(fx_parent, t.global_position, glow, 3.2, 0.5)
	ultimate_impact.emit(global_position, ULT_RADIUS)


func _create_ult_camera() -> void:
	_ult_cam_from_pos = camera.global_position
	_ult_cam_from_basis = camera.global_transform.basis.orthonormalized()
	_ult_cam_from_fov = camera.fov
	var cam := Camera3D.new()
	cam.name = "UltimateCamera"
	cam.top_level = true
	cam.near = 0.06
	cam.far = 340.0
	cam.fov = _ult_cam_from_fov
	add_child(cam)
	_ult_camera = cam
	var fill := OmniLight3D.new()
	fill.name = "UltFill"
	fill.light_color = Color(1.0, 0.58, 0.45)
	fill.light_energy = 4.4
	fill.omni_range = 10.0
	fill.omni_attenuation = 0.8
	fill.light_specular = 0.4
	fill.shadow_enabled = false
	cam.add_child(fill)
	_ult_light = fill
	_update_ultimate_camera()
	cam.current = true


func _destroy_ult_camera() -> void:
	if is_instance_valid(_ult_camera):
		_ult_camera.current = false
		_ult_camera.queue_free()
	_ult_camera = null
	_ult_light = null
	if is_instance_valid(camera):
		camera.current = true
		_update_camera_transform(0.0)


func _cam_basis_at(pos: Vector3, look: Vector3) -> Basis:
	var t := Transform3D(Basis.IDENTITY, pos)
	if (look - pos).length_squared() < 0.0001:
		return Basis.IDENTITY
	return t.looking_at(look, Vector3.UP).basis


func _update_ultimate_camera() -> void:
	if not is_instance_valid(_ult_camera):
		return
	var t := _ult_time
	var impact := ULT_IMPACT_TIME
	var hunter := global_position
	var f := _ult_dir
	var lat := Vector3(f.z, 0.0, -f.x)
	# Key frames: a three-quarter front view, a low push-in on the coiled
	# wind-up, then a shaken wide angle as the blade detonates.
	var front_a := hunter + Vector3(0.0, 1.20, 0.0) + f * 3.05 + lat * 1.15
	var look_a := hunter + Vector3(0.0, 1.42, 0.0)
	var front_b := hunter + Vector3(0.0, 0.98, 0.0) + f * 2.45 + lat * 0.52
	var look_b := hunter + Vector3(0.0, 1.50, 0.0)
	var strike_pos := hunter + Vector3(0.0, 1.15, 0.0) + f * 3.05 + lat * 0.95
	var look_strike := hunter + Vector3(0.0, 1.05, 0.0) + f * 0.40
	var strike_start := front_b.lerp(strike_pos, 0.5)
	var strike_look := look_b.lerp(look_strike, 0.5)
	var wide_pos := hunter + Vector3(0.0, 2.00, 0.0) + f * 4.35 + lat * 2.30
	var look_wide := hunter + Vector3(0.0, 0.98, 0.0) + f * 0.65
	var swing_start := maxf(ULT_CAM_IN + 0.05, impact - 0.16)
	var strike_end := impact + 0.42
	var pos: Vector3
	var look: Vector3
	var fov: float
	var basis: Basis
	if t < ULT_CAM_IN:
		var u := smoothstep(0.0, 1.0, t / ULT_CAM_IN)
		pos = _ult_cam_from_pos.lerp(front_a, u)
		pos.y += sin(u * PI) * 0.42
		look = look_a
		basis = _ult_cam_from_basis.slerp(_cam_basis_at(pos, look), u)
		fov = lerpf(_ult_cam_from_fov, 49.0, u)
	elif t < swing_start:
		var u := smoothstep(0.0, 1.0, (t - ULT_CAM_IN) / maxf(swing_start - ULT_CAM_IN, 0.001))
		pos = front_a.lerp(front_b, u)
		pos += lat * sin(t * 2.2) * 0.035 + Vector3.UP * sin(t * 3.1) * 0.020
		look = look_a.lerp(look_b, u)
		basis = _cam_basis_at(pos, look)
		fov = lerpf(49.0, 43.0, u)
	elif t < impact:
		var u := smoothstep(0.0, 1.0, (t - swing_start) / maxf(impact - swing_start, 0.001))
		pos = front_b.lerp(strike_start, u)
		var jitter := 0.010 + 0.016 * u
		pos += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * jitter
		look = look_b.lerp(strike_look, u)
		basis = _cam_basis_at(pos, look)
		fov = lerpf(43.0, 38.0, u)
	elif t < strike_end:
		var u := clampf((t - impact) / maxf(strike_end - impact, 0.001), 0.0, 1.0)
		var e := 1.0 - pow(1.0 - u, 2.4)
		pos = strike_start.lerp(wide_pos, e)
		look = strike_look.lerp(look_wide, e)
		var decay := 1.0 - u
		pos += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * (0.17 * decay)
		basis = _cam_basis_at(pos, look) * Basis(Vector3(0.0, 0.0, 1.0), randf_range(-1.0, 1.0) * 0.035 * decay)
		fov = lerpf(82.0, 66.0, e)
	else:
		var u := clampf((t - strike_end) / maxf(ULT_DURATION - strike_end, 0.001), 0.0, 1.0)
		pos = wide_pos + lat * 0.22 * u + Vector3.UP * 0.08 * u
		look = look_wide
		basis = _cam_basis_at(pos, look)
		fov = lerpf(66.0, 60.0, u)
	_ult_camera.global_transform = Transform3D(basis.orthonormalized(), pos)
	_ult_camera.fov = fov
	if is_instance_valid(_ult_light):
		var charge := clampf(t / maxf(impact, 0.001), 0.0, 1.0)
		var burst := 2.4 if t >= impact and t < impact + 0.3 else 0.0
		_ult_light.light_energy = 4.2 + 3.2 * charge + burst


func stop_combat() -> void:
	cancel_ultimate()
	_cancel_actions()
	_hurt_time = 0.0
	_hurt_knock = Vector3.ZERO


## Switches the hunter rig into a scripted story pose ("" restores normal play).
func set_cutscene_pose(pose_name: String) -> void:
	if not is_instance_valid(model):
		return
	cancel_ultimate()
	_hurt_time = 0.0
	_hurt_knock = Vector3.ZERO
	combo_step = 0
	combo_window = 0.0
	_combo_buffer = false
	_attack_hit_done = true
	model.set_cutscene(pose_name)


func clear_cutscene_pose() -> void:
	if is_instance_valid(model):
		model.set_cutscene("")


## Fades the whole hunter (and anything parented to the hand) via material alpha.
func set_model_fade(alpha: float) -> void:
	if is_instance_valid(model):
		model.set_fade(alpha)


func set_hero_fill(color: Color, energy: float) -> void:
	if is_instance_valid(hero_light):
		hero_light.light_color = color
		hero_light.light_energy = energy


## Recomputes bonus ATK/HP/DEF/CRIT/Break Efficiency from the hunter's D&D
## attributes and clamps current vitality to the new HP total.
func set_attributes(attrs: Dictionary) -> void:
	stats.apply_attributes(attrs)
	hp = minf(hp, stats.hp)
	health_changed.emit(hp, stats.hp)


## Folds the equipped memento's flat bonuses into the hunter's base ATK / HP
## (on top of resource/player.tres) and clamps current vitality to the new max.
func set_memento_bonus(atk_bonus: float, hp_bonus: float) -> void:
	stats.set_memento_bonus(atk_bonus, hp_bonus)
	hp = minf(hp, stats.hp)
	health_changed.emit(hp, stats.hp)


## Sets the field-only Overworld Bonus ATK (memento passives / overworld
## effects) without touching the permanent base or attribute ATK pools.
func set_overworld_bonus_atk(value: float) -> void:
	stats.set_overworld_bonus_atk(value)


## Base damage of a chain strike scaled by the hunter's current ATK.
func strike_damage(step: int) -> float:
	return strike_damage_at(stats.atk, step)


## Base strike damage scaled by an arbitrary ATK value (used by the menus).
static func strike_damage_at(atk_value: float, step: int) -> float:
	var cfg: Dictionary = ATTACKS[clampi(step, 1, ATTACKS.size()) - 1]
	return PlayerStats.scale_strike_damage(float(cfg["damage"]), atk_value)


func restore_full_health() -> void:
	hp = stats.hp
	health_changed.emit(hp, stats.hp)


func is_invulnerable() -> bool:
	if _ult_active:
		return true
	return model.dodge_time >= DODGE_IFRAME_START and model.dodge_time <= DODGE_IFRAME_END


## Called by enemies. Returns true when the blow actually connected.
func take_damage(amount: float, from_pos: Vector3) -> bool:
	if input_locked or hp <= 0.0 or is_invulnerable():
		return false
	var dealt := stats.mitigate(amount)
	hp = maxf(0.0, hp - dealt)
	health_changed.emit(hp, stats.hp)
	hurt.emit(dealt)
	_shake = maxf(_shake, 0.55)
	var away := global_position - from_pos
	away.y = 0.0
	if away.length() > 0.01:
		away = away.normalized()
	else:
		away = -Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	_hurt_knock = away * HURT_KNOCKBACK
	# Being struck interrupts a swing in progress.
	if model.attack_step > 0:
		model.cancel_combat()
	combo_step = 0
	combo_window = 0.0
	_combo_buffer = false
	_attack_hit_done = true
	_hurt_time = HURT_STUN
	if hp <= 0.0:
		_on_death()
	return true


func _on_death() -> void:
	died.emit()
	respawn()


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mouse_captured and not input_locked:
		if not _lock_active():
			var mm := event as InputEventMouseMotion
			yaw -= mm.relative.x * MOUSE_SENS
			pitch -= mm.relative.y * MOUSE_SENS
			pitch = clampf(pitch, PITCH_MIN, PITCH_MAX)
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_spring = clampf(_target_spring - 0.45, 3.0, 7.6)
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_spring = clampf(_target_spring + 0.45, 3.0, 7.6)
			return
	# Attack, lock-on and cursor release go through rebindable actions.
	if event.is_action_pressed("attack") and not input_locked:
		if not mouse_captured:
			# First attack while the cursor is released only recaptures it.
			set_mouse_captured(true)
		else:
			request_attack()
	elif event.is_action_pressed("lock_on") and not input_locked:
		if not mouse_captured:
			set_mouse_captured(true)
		request_lock_toggle()
	elif event.is_action_pressed("ultimate") and not input_locked and not event.is_echo():
		if not mouse_captured:
			# First press while the cursor is released only recaptures it.
			set_mouse_captured(true)
		else:
			request_ultimate()
	elif event.is_action_pressed("handgun") and not input_locked and not event.is_echo():
		if not mouse_captured:
			# First press while the cursor is released only recaptures it.
			set_mouse_captured(true)
		else:
			request_gun_shot()
	elif event.is_action_pressed("harvest") and not input_locked and not event.is_echo():
		if not mouse_captured:
			set_mouse_captured(true)
	elif event.is_action_pressed("release_cursor"):
		set_mouse_captured(not mouse_captured)


# ---------------------------------------------------------------------------
# Lock-on helpers
# ---------------------------------------------------------------------------

func _lock_active() -> bool:
	return lock_target != null and is_instance_valid(lock_target) and lock_target.is_alive()


func _validate_lock() -> void:
	if lock_target == null:
		return
	if not is_instance_valid(lock_target) or not lock_target.is_alive():
		lock_target = null
		return
	var d := global_position.distance_to(lock_target.global_position)
	if d > LOCK_BREAK_RANGE or absf(lock_target.global_position.y - global_position.y) > 4.5:
		lock_target = null


func _find_lock_target() -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var cam_fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	for t in targets:
		if not is_instance_valid(t) or not t.is_alive():
			continue
		var to: Vector3 = t.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > LOCK_RANGE or absf(t.global_position.y - global_position.y) > 4.5:
			continue
		# Prefer whatever the camera is already looking at, then distance.
		var facing := cam_fwd.dot(to.normalized()) if d > 0.1 else 1.0
		var score := d * (1.55 - 0.55 * facing)
		if score < best_score:
			best_score = score
			best = t
	return best


# ---------------------------------------------------------------------------
# Attack / dodge state machine
# ---------------------------------------------------------------------------

func _flat(v: Vector3) -> Vector3:
	var f := Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length() > 0.0001 else Vector3(0.0, 0.0, -1.0)


func _flat_dir_to(pos: Vector3, fallback: Vector3) -> Vector3:
	var f := Vector3(pos.x - global_position.x, 0.0, pos.z - global_position.z)
	return f.normalized() if f.length() > 0.05 else fallback


func _flat_dist_to(pos: Vector3) -> float:
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length()


func _handle_attack_input() -> void:
	if model.dodge_time >= 0.0 or _hurt_time > 0.0:
		return
	if model.attack_step > 0:
		# Buffer the next link of the chain while the current swing plays out.
		if model.attack_step < ATTACKS.size():
			_combo_buffer = true
		return
	var next_step := 1
	if combo_step >= 1 and combo_step < ATTACKS.size() and combo_window > 0.0:
		next_step = combo_step + 1
	_start_attack(next_step)


func _start_attack(step: int, dir_override: Vector3 = Vector3.ZERO) -> void:
	step = clampi(step, 1, ATTACKS.size())
	var cfg: Dictionary = ATTACKS[step - 1]
	combo_step = step
	combo_window = 0.0
	_combo_buffer = false
	_attack_hit_done = false
	_attack_fx_done = false
	_hurt_time = 0.0
	_dodge_cd = 0.0
	if dir_override.length() > 0.01:
		_attack_dir = _flat(dir_override)
	elif _lock_active():
		_attack_dir = _flat_dir_to(lock_target.global_position, Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y)))
	else:
		_attack_dir = Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	model.rotation.y = atan2(_attack_dir.x, _attack_dir.z)
	model.start_attack(step, float(cfg["duration"]), float(cfg["hit"]))
	attack_log.append(step)


func _start_dodge(move_dir: Vector3, has_input: bool) -> void:
	if _ult_active or _dodge_cd > 0.0 or model.dodge_time >= 0.0 or input_locked or _hurt_time > 0.0:
		return
	# Rolling cancels a swing in progress and resets the chain.
	if model.attack_step > 0:
		model.cancel_combat()
	combo_step = 0
	combo_window = 0.0
	_combo_buffer = false
	_attack_hit_done = true
	if has_input and move_dir.length() > 0.05:
		_dodge_dir = _flat(move_dir)
		_dodge_dist = DODGE_DIST
		_dodge_backward = false
		model.rotation.y = atan2(_dodge_dir.x, _dodge_dir.z)
	else:
		# No direction held: a quick backstep away from where the hunter faces.
		_dodge_dir = -Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
		_dodge_dist = DODGE_BACKSTEP_DIST
		_dodge_backward = true
	model.start_dodge(DODGE_DURATION, _dodge_backward)
	dodged.emit(global_position)


## Ends the roll (naturally or cancelled into a sprint) and resets the chain.
func _finish_dodge(into_sprint: bool = false) -> void:
	model.cancel_combat()
	_dodge_cd = DODGE_COOLDOWN
	combo_step = 0
	combo_window = 0.0
	_combo_buffer = false
	_sprint_snap = into_sprint


func _spawn_slash_fx(step: int, cfg: Dictionary) -> void:
	attack_swung.emit(step, global_position)
	if fx_parent == null or not is_instance_valid(fx_parent):
		return
	var glow: Color = cfg["glow"]
	var origin := global_position + Vector3(0.0, 1.08 + 0.025 * float(step), 0.0) + _attack_dir * (0.38 + 0.04 * float(step))
	CombatFX.slash(fx_parent, origin, atan2(_attack_dir.x, _attack_dir.z), String(cfg["fx"]), float(cfg["fx_radius"]), glow, 0.24 + 0.025 * float(step))
	if step >= 3:
		# Heavier links release a pulse of force when the wind-up snaps.
		CombatFX.impact_ring(fx_parent, global_position + _attack_dir * 1.1, glow, 1.4 + 0.42 * float(step), 0.34)


func _resolve_attack_hit(step: int, cfg: Dictionary) -> void:
	var dmg: float = strike_damage(step)
	var ammo_gain := int(cfg.get("ammo", 0))
	var reach: float = float(cfg["range"])
	var half_arc := deg_to_rad(float(cfg["arc"]) * 0.5)
	var glow: Color = cfg["glow"]
	var hits := 0
	for t in targets:
		if not is_instance_valid(t) or not t.is_alive():
			continue
		var to: Vector3 = t.global_position - global_position
		if absf(to.y) > 2.3:
			continue
		to.y = 0.0
		var d := to.length()
		if d > reach + 0.35:
			continue
		var ang := _attack_dir.angle_to(to.normalized()) if d > 0.05 else 0.0
		# A foe practically on top of the hunter always counts as in the arc.
		if d > 0.75 and ang > half_arc:
			continue
		var dealt: float = t.take_damage(dmg, _attack_dir, step, stats.break_efficiency)
		if dealt > 0.0:
			hits += 1
			hit_log.append({"step": step, "damage": dealt})
			# Landing hits charges Vesper's Wrath; a killing blow gives extra.
			add_ult_energy(ULT_ENERGY_PER_HIT + (ULT_ENERGY_ON_KILL if not t.is_alive() else 0.0))
			if fx_parent != null and is_instance_valid(fx_parent):
				var hp_pos: Vector3 = t.global_position + Vector3(0.0, 1.2, 0.0) - _attack_dir * 0.35
				CombatFX.hit_burst(fx_parent, hp_pos, Color(glow.r, glow.g, glow.b, 0.95), 0.9 + 0.28 * float(step))
				if step >= 4:
					CombatFX.impact_ring(fx_parent, t.global_position, glow, 1.6 + 0.45 * float(step), 0.38)
	if hits > 0:
		# Ammunition on hit depends on the strike: 1st/3rd grant 1,
		# 2nd/4th grant none, and the 5th grants 2. A strike only feeds the
		# cylinder once even if it catches several foes.
		add_gun_ammo(ammo_gain)
		_shake = maxf(_shake, float(cfg["shake"]) * (1.0 + 0.45 * float(step - 1)))
		_fov_punch = 1.0 + 0.25 * float(step)


func _cancel_actions() -> void:
	_aiming = false
	if model != null:
		model.set_aiming(false)
		model.cancel_gun_shot()
		if model.is_busy():
			model.cancel_combat()
	combo_step = 0
	combo_window = 0.0
	_combo_buffer = false
	_sprint_snap = false
	_attack_hit_done = true
	lock_target = null


# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	# The ultimate owns the hunter and camera until its choreography finishes.
	# Its cooldown only starts ticking once control returns.
	if _ult_active:
		_step_ultimate(delta)
		return
	_ult_cd = maxf(0.0, _ult_cd - delta)
	_gun_cd = maxf(0.0, _gun_cd - delta)
	_gun_empty_cd = maxf(0.0, _gun_empty_cd - delta)
	_fall_cooldown = maxf(0.0, _fall_cooldown - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_hurt_time = maxf(0.0, _hurt_time - delta)
	combo_window = maxf(0.0, combo_window - delta)
	if combo_window <= 0.0 and combo_step > 0 and model.attack_step == 0:
		combo_step = 0
	_validate_lock()

	# ---- Aim stance (hold absorb binding) ------------------------------------
	_aiming = not input_locked and _hurt_time <= 0.0 and not _ult_active \
		and Input.is_action_pressed("harvest")
	if model != null:
		model.set_aiming(_aiming)

	# ---- Input direction relative to the camera -----------------------------
	var input_vec := Vector2.ZERO
	if not input_locked and _hurt_time <= 0.0:
		input_vec = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if input_vec.length() > 1.0:
			input_vec = input_vec.normalized()
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var move_dir := fwd * (-input_vec.y) + right * input_vec.x
	var has_input := move_dir.length() > 0.08
	if has_input:
		move_dir = move_dir.normalized()

	# ---- Combat input edges -------------------------------------------------
	var locked := _lock_active()
	if not input_locked and _hurt_time <= 0.0:
		if Input.is_action_just_pressed("dodge"):
			_start_dodge(move_dir, has_input)
		if _attack_queued:
			_handle_attack_input()
	_attack_queued = false

	# Holding Shift through a roll cancels the stand-up tail the moment the spin
	# completes, so a roll flows straight into a sprint with no pause. (Sprint
	# is unavailable while locked on, where movement is a strafe instead.)
	if model.dodge_time >= 0.0 and not locked and not input_locked and _hurt_time <= 0.0 \
			and Input.is_action_pressed("sprint") and has_input and not _aiming \
			and model.dodge_time >= model.dodge_duration * DODGE_SPRINT_CANCEL:
		_finish_dodge(true)

	# ---- Horizontal velocity by state ---------------------------------------
	var sprinting := false
	if model.attack_step > 0:
		# Attack lunge: drive along the committed swing direction while the
		# strike is playing, easing off once the target is within blade reach.
		var cfg: Dictionary = ATTACKS[clampi(model.attack_step - 1, 0, ATTACKS.size() - 1)]
		var win: Dictionary = model.get_attack_window(model.attack_step)
		var dur: float = model.attack_duration
		var t0: float = float(win["hold_end"]) * dur
		var t1: float = float(win["strike_end"]) * dur
		var at: float = model.attack_time
		var lunge_speed := 0.0
		if at >= t0 and at < t1:
			var u := clampf((at - t0) / maxf(t1 - t0, 0.001), 0.0, 1.0)
			lunge_speed = float(cfg["lunge"]) / maxf(t1 - t0, 0.001) * (0.45 + 0.95 * u)
			if locked:
				var gap := _flat_dist_to(lock_target.global_position) - 1.35
				lunge_speed *= clampf(gap / 0.55, 0.0, 1.0)
		velocity.x = _attack_dir.x * lunge_speed
		velocity.z = _attack_dir.z * lunge_speed
		_sprint_snap = false
	elif model.dodge_time >= 0.0:
		var q := clampf(model.dodge_time / maxf(model.dodge_duration, 0.001), 0.0, 1.0)
		var spd: float = _dodge_dist * 2.2 * pow(1.0 - q, 1.2) / maxf(model.dodge_duration, 0.001)
		velocity.x = _dodge_dir.x * spd
		velocity.z = _dodge_dir.z * spd
		_sprint_snap = false
	elif _hurt_time > 0.0:
		velocity.x = move_toward(velocity.x, _hurt_knock.x, 16.0 * delta)
		velocity.z = move_toward(velocity.z, _hurt_knock.z, 16.0 * delta)
		sprinting = false
		_sprint_snap = false
	else:
		var target_vel := Vector3.ZERO
		if has_input and not input_locked:
			sprinting = Input.is_action_pressed("sprint") and not _aiming
			var max_speed := AIM_MOVE_SPEED if _aiming \
				else (LOCKED_MOVE_SPEED if locked else (RUN_SPEED if sprinting else WALK_SPEED))
			target_vel = move_dir * max_speed
		elif input_locked and cinematic_walk.length_squared() > 0.0001:
			# Arrival cinematic: the hunter strides into the valley at the
			# velocity the camera director asks for; no player input is read.
			target_vel = Vector3(cinematic_walk.x, 0.0, cinematic_walk.z)
		if _sprint_snap and sprinting and not locked:
			# Roll -> sprint is seamless: full run speed on the very first frame
			# out of the roll, with the stride pose snapped in.
			velocity.x = target_vel.x
			velocity.z = target_vel.z
			model.snap_to_sprint()
		else:
			var accel := ACCEL_GROUND if is_on_floor() else ACCEL_AIR
			velocity.x = move_toward(velocity.x, target_vel.x, accel * delta)
			velocity.z = move_toward(velocity.z, target_vel.z, accel * delta)
		_sprint_snap = false

	# ---- Coyote time & jump buffering ---------------------------------------
	var busy := model.attack_step > 0 or model.dodge_time >= 0.0 or _hurt_time > 0.0
	var on_floor_now := is_on_floor()
	if on_floor_now:
		_coyote = 0.13
	else:
		_coyote = maxf(0.0, _coyote - delta)
	if Input.is_action_just_pressed("jump") and not input_locked and not busy:
		_jump_buffer = 0.14
	else:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
	if _jump_buffer > 0.0 and _coyote > 0.0 and not busy:
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0

	# ---- Gravity -------------------------------------------------------------
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		velocity.y = maxf(velocity.y, -32.0)
	elif velocity.y < 0.0:
		velocity.y = -1.5 if not on_floor_now else 0.0

	move_and_slide()

	# ---- Facing --------------------------------------------------------------
	if not input_locked and _hurt_time <= 0.0:
		if model.attack_step > 0:
			# Early wind-up can still correct toward the locked foe; the strike
			# direction itself is committed once the swing begins.
			var hit_t: float = float(ATTACKS[model.attack_step - 1]["hit"])
			if locked and model.attack_time < hit_t * 0.55:
				_attack_dir = _flat_dir_to(lock_target.global_position, _attack_dir)
				model.rotation.y = lerp_angle(model.rotation.y, atan2(_attack_dir.x, _attack_dir.z), 1.0 - exp(-22.0 * delta))
		elif model.dodge_time < 0.0:
			if locked:
				# Strafing around the locked target: body keeps facing it.
				var to_t := lock_target.global_position - global_position
				model.rotation.y = lerp_angle(model.rotation.y, atan2(to_t.x, to_t.z), 1.0 - exp(-16.0 * delta))
			elif _aiming:
				# Aim stance: square the body to the camera line so the pointing
				# hand tracks the centre-screen reticle.
				var aim_angle := atan2(-sin(yaw), -cos(yaw))
				model.rotation.y = lerp_angle(model.rotation.y, aim_angle, 1.0 - exp(-AIM_FACE_RATE * delta))
			elif has_input:
				var target_angle := atan2(move_dir.x, move_dir.z)
				model.rotation.y = lerp_angle(model.rotation.y, target_angle, 1.0 - exp(-13.0 * delta))
	elif input_locked and cinematic_walk.length_squared() > 0.01 \
			and model.attack_step == 0 and model.dodge_time < 0.0:
		# Arrival walk faces the scripted path.
		model.rotation.y = lerp_angle(model.rotation.y, atan2(cinematic_walk.x, cinematic_walk.z), 1.0 - exp(-9.0 * delta))

	# ---- Animation (advances attack / dodge timelines) -----------------------
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	model.animate(delta, horiz_speed, is_on_floor(), velocity.y, sprinting and horiz_speed > 4.2)
	_update_combat_timeline(delta)

	# ---- Safe checkpoint & falling into the ravine ---------------------------
	_safe_timer -= delta
	if _safe_timer <= 0.0:
		_safe_timer = 0.3
		# Chaythe keeps the old floor cutoff; the Pale Shore lowers the fall
		# threshold, so any firm ground above its reclaim line (low dunes as
		# well as the skyward ruins) counts as safe footing.
		var min_safe_y := -0.4 if fall_reclaim_y <= FALL_RECLAIM_Y + 0.01 else fall_reclaim_y + 1.0
		if is_on_floor() and global_position.y > min_safe_y and velocity.length() < 12.0:
			safe_position = global_position
	# The cursed water sits at y = -2.75 and the ravine bed (-4.6) is walkable,
	# so the hunter is reclaimed by the water as soon as they sink to its surface.
	if global_position.y < fall_reclaim_y and _fall_cooldown <= 0.0:
		respawn()

	_update_camera_transform(delta)


func _update_combat_timeline(delta: float) -> void:
	_fov_punch = maxf(0.0, _fov_punch - delta * 4.5)
	_shake = maxf(0.0, _shake - delta * 2.6)

	if model.attack_step > 0:
		var step: int = model.attack_step
		var cfg: Dictionary = ATTACKS[step - 1]
		var at: float = model.attack_time
		# Slash crescent at the instant the wind-up releases into the strike.
		if not _attack_fx_done:
			var win: Dictionary = model.get_attack_window(step)
			if at >= float(win["hold_end"]) * model.attack_duration:
				_attack_fx_done = true
				_spawn_slash_fx(step, cfg)
		# Single hit check per swing at the blade's contact frame.
		if not _attack_hit_done and at >= float(cfg["hit"]):
			_attack_hit_done = true
			_resolve_attack_hit(step, cfg)
		# Buffered chain link: cancel the recovery once the strike has landed.
		if _combo_buffer and step < ATTACKS.size() and at >= float(cfg["cancel"]):
			_start_attack(step + 1)
			return
		if at >= model.attack_duration:
			model.cancel_combat()
			_combo_buffer = false
			if step < ATTACKS.size():
				combo_step = step
				combo_window = COMBO_GRACE
			else:
				combo_step = 0
				combo_window = 0.0
		return

	if model.dodge_time >= 0.0:
		if model.dodge_time >= model.dodge_duration:
			_finish_dodge(false)


func _update_camera_transform(delta: float) -> void:
	if delta > 0.0:
		_aim_blend = lerpf(_aim_blend, 1.0 if _aiming else 0.0, 1.0 - exp(-AIM_ZOOM_RATE * delta))
	else:
		_aim_blend = 1.0 if _aiming else 0.0
	var want_spring := clampf(_target_spring - AIM_SPRING_PULL * _aim_blend, AIM_MIN_SPRING, 7.6)
	spring_dist = lerpf(spring_dist, want_spring, 1.0 - exp(-delta * 8.0)) if delta > 0.0 else want_spring
	spring_arm.spring_length = spring_dist
	var base_height := CAM_HEIGHT
	# The aim stance slips the eye to the hunter's right shoulder so he sits
	# left of the gothic reticle while his pointing hand stays on the sight.
	var shoulder_target := AIM_SHOULDER * _aim_blend
	if delta > 0.0 and _lock_active() and not input_locked:
		# Soft lock-on: an over-the-shoulder framing that keeps the target near
		# the centre of view while the hunter slides to the left of the reticle.
		# The eye is lifted a touch higher than free-look so the lock-on shot
		# still looks down on the hunter from above.
		base_height = LOCK_CAM_HEIGHT
		var focus: Vector3 = lock_target.get_lock_point()
		# Sideways camera offset: full shoulder clearance at range, easing off
		# when toe-to-toe so the view never orbits far around a close target.
		var dist_flat := _flat_dist_to(lock_target.global_position)
		var lock_shoulder := clampf(dist_flat * tan(LOCK_YAW_MAX), 0.0, LOCK_SHOULDER)
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		shoulder_target = maxf(lock_shoulder, shoulder_target)
		var dx := focus.x - (global_position.x + right.x * shoulder_target)
		var dz := focus.z - (global_position.z + right.z * shoulder_target)
		var flat := Vector2(dx, dz).length()
		if flat > 0.05:
			yaw = lerp_angle(yaw, atan2(-dx, -dz), 1.0 - exp(-LOCK_CAM_RATE * delta))
		var dy := (focus.y - 0.22) - (global_position.y + base_height)
		var want_pitch := clampf(atan2(dy, maxf(flat, 0.8)) - LOCK_PITCH_BIAS, -0.52, 0.14)
		pitch = lerpf(pitch, want_pitch, 1.0 - exp(-7.5 * delta))
	# Smooth only the vertical follow so stairs feel silky; X/Z stay tight.
	_cam_height = lerpf(_cam_height, base_height, 1.0 - exp(-delta * 12.0)) if delta > 0.0 else base_height
	_shoulder_x = lerpf(_shoulder_x, shoulder_target, 1.0 - exp(-delta * 9.0)) if delta > 0.0 else shoulder_target
	var sh := _shake * _shake if delta > 0.0 else 0.0
	var sh_off := Vector3.ZERO
	var sh_rot := Vector3.ZERO
	if sh > 0.0:
		sh_off = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * sh * 0.22
		sh_rot = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * sh * 0.030
	var cam_right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var side := _shoulder_x + sh_off.x
	cam_pivot.position = Vector3(cam_right.x * side, _cam_height + sh_off.y, cam_right.z * side)
	cam_pivot.rotation = Vector3(pitch + sh_rot.x, yaw + sh_rot.y, sh_rot.z)
	# FOV kick: tightens into heavy swings and the aim stance, punches out on
	# impact and widens slightly at full sprint.
	var aim_fov := 64.0 - AIM_FOV_PULL * _aim_blend
	var target_fov := aim_fov
	if model.attack_step > 0:
		target_fov = aim_fov - 0.55 * float(model.attack_step) - _fov_punch * 1.5
	elif Vector2(velocity.x, velocity.z).length() > 4.5 and Input.is_action_pressed("sprint") \
			and not _lock_active() and not _aiming:
		target_fov = 67.0
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-delta * 6.0)) if delta > 0.0 else target_fov


func respawn() -> void:
	_fall_cooldown = 1.0
	velocity = Vector3.ZERO
	_cancel_actions()
	reset_ultimate()
	reset_gun()
	_hurt_time = 0.0
	_hurt_knock = Vector3.ZERO
	_shake = 0.0
	hp = stats.hp
	health_changed.emit(hp, stats.hp)
	global_position = safe_position + Vector3(0.0, 0.35, 0.0)
	respawned.emit()


## Used by the automated capture tool to frame specific shots.
func teleport(pos: Vector3, look_yaw: float, look_pitch: float = -0.20) -> void:
	cancel_ultimate()
	_cancel_actions()
	cinematic_walk = Vector3.ZERO
	_hurt_time = 0.0
	_hurt_knock = Vector3.ZERO
	velocity = Vector3.ZERO
	global_position = pos
	safe_position = pos
	yaw = look_yaw
	pitch = look_pitch
	_target_spring = spring_dist
	_cam_height = CAM_HEIGHT
	_shoulder_x = 0.0
	_shake = 0.0
	_fov_punch = 0.0
	_update_camera_transform(0.0)
