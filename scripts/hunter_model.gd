class_name HunterModel
extends Node3D
## Procedurally sculpted and animated dhampir hunter: wide-brimmed hat, long
## split coat, crimson scarf, asymmetric pauldron and a greatsword on his back.
## All animation is procedural (no imported clips required).

## Emitted each time a foot plants on the ground while walking or running.
signal footstep(world_pos: Vector3, sprinting: bool)

var roll_root: Node3D
var body: Node3D
var hips: Node3D
var torso: Node3D
var head: Node3D
var hat: Node3D
var thigh_l: Node3D
var thigh_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var shoulder_l: Node3D
var shoulder_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var skirt_panels: Array = []
var ribbons: Array = []
var sword_rig: Node3D
var hand_r: Node3D
var hand_l: Node3D
var wield_sword: Node3D
var wield_gun: Node3D
var m_blade: StandardMaterial3D
var m_blade_glow: StandardMaterial3D
var m_gun_metal: StandardMaterial3D
var m_gun_wood: StandardMaterial3D
var m_gun_dark: StandardMaterial3D

# Combat animation state (driven by HunterPlayer).
var attack_step := 0            # 0 = locomotion, 1..5 = chain attack
var attack_time := 0.0
var attack_duration := 0.46
var attack_hit_time := 0.17
var dodge_time := -1.0          # < 0 = not dodging
var dodge_duration := 0.62
var dodge_backward := false
# Ultimate ability animation (Vesper's Wrath): raise the blade overhead, coil,
# then smash it down in a wide crimson-gold arc.
var ult_active := false
var ult_time := 0.0
var ult_duration := 2.75
var ult_impact_time := 1.55
# Sidearm shot: the right arm snaps up with a short recoil, then lowers.
# Negative means the handgun is holstered / hidden.
var gun_shot_time := -1.0
var gun_shot_duration := 0.44
# Absorb / aim stance: the left hand points straight ahead in line with the
# camera's gothic reticle while the body squares up behind it.
var aiming := false
var _aim_pose_w := 0.0

# Scripted story poses (the cathedral parasite scene). Empty = normal play.
var cutscene_name := ""
var cutscene_time := 0.0
var _cut_cur := {}
## Character-menu showcase stance ("" = normal play). Driven by CharacterMenu;
## the hunter instance owned by the player never sets this.
var showcase_name := ""
var showcase_time := 0.0
var _show_cur := {}

var m_coat: StandardMaterial3D
var m_coat_lining: StandardMaterial3D
var m_leather: StandardMaterial3D
var m_boot: StandardMaterial3D
var m_pants: StandardMaterial3D
var m_skin: StandardMaterial3D
var m_hair: StandardMaterial3D
var m_scarf: StandardMaterial3D
var m_silver: StandardMaterial3D
var m_gold: StandardMaterial3D
var m_lips: StandardMaterial3D
var m_eye: StandardMaterial3D
var m_gem: StandardMaterial3D
var m_shirt: StandardMaterial3D

var _phase := 0.0
var _step_count := 0
var _t := 0.0
var _move := 0.0
var _air := 0.0
var _speed_ratio := 0.0
var _land_kick := 0.0
var _was_on_floor := true


func _ready() -> void:
	_make_materials()
	_build()
	_build_attack_cfgs()


func _mat(albedo: Color, rough: float, metal: float = 0.0, rim: float = 0.0, rim_tint: float = 0.5, cull_disabled: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.5
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = rim_tint
	if cull_disabled:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _make_materials() -> void:
	m_coat = _mat(Color(0.050, 0.058, 0.098), 0.78, 0.0, 0.42, 0.65)
	m_coat_lining = _mat(Color(0.235, 0.020, 0.038), 0.86, 0.0, 0.22, 0.8, true)
	m_leather = _mat(Color(0.095, 0.066, 0.062), 0.52, 0.05, 0.18, 0.5)
	m_boot = _mat(Color(0.034, 0.030, 0.044), 0.42, 0.08, 0.28, 0.55)
	m_pants = _mat(Color(0.042, 0.044, 0.065), 0.86, 0.0, 0.2, 0.6)
	m_skin = _mat(Color(0.77, 0.66, 0.64), 0.58, 0.0, 0.22, 0.4)
	m_hair = _mat(Color(0.025, 0.025, 0.048), 0.46, 0.05, 0.35, 0.6)
	m_scarf = _mat(Color(0.44, 0.040, 0.058), 0.86, 0.0, 0.38, 0.75, true)
	m_silver = _mat(Color(0.50, 0.52, 0.60), 0.30, 0.86, 0.2, 0.4)
	m_gold = _mat(Color(0.57, 0.43, 0.23), 0.34, 0.84, 0.2, 0.4)
	m_lips = _mat(Color(0.36, 0.21, 0.24), 0.62)
	m_eye = _mat(Color(0.035, 0.03, 0.04), 0.28)
	m_shirt = _mat(Color(0.38, 0.36, 0.42), 0.7, 0.0, 0.2, 0.4)
	m_gem = _mat(Color(0.45, 0.03, 0.08), 0.2, 0.0, 0.0, 0.5)
	m_gem.emission_enabled = true
	m_gem.emission = Color(1.0, 0.06, 0.12)
	m_gem.emission_energy_multiplier = 2.6


func _panel_poly(top_w: float, bottom_w: float, length: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-top_w * 0.5, 0.03), Vector2(top_w * 0.5, 0.03),
		Vector2(bottom_w * 0.5, -length), Vector2(-bottom_w * 0.5, -length),
	])


func _add_coat_panel(parent: Node3D, pos: Vector3, rot: Vector3, top_w: float, bottom_w: float, length: float, base_x: float, base_z: float, billow: float, phase: float, trim: bool = true, lining: bool = true, tag: String = "CoatTail", mat_override: Material = null) -> Node3D:
	var panel := Node3D.new()
	panel.name = tag
	panel.position = pos
	panel.rotation = rot
	parent.add_child(panel)
	var mat: Material = mat_override if mat_override != null else m_coat
	MeshKit.extrude_polygon(panel, _panel_poly(top_w, bottom_w, length), 0.042, Vector3.ZERO, mat, Vector3.ZERO, "Panel")
	if lining:
		var lin_poly := _panel_poly(top_w * 0.80, bottom_w * 0.86, length * 0.95)
		MeshKit.extrude_polygon(panel, lin_poly, 0.018, Vector3(0, 0, 0.026), m_coat_lining, Vector3.ZERO, "Lining")
	if trim:
		# Gilded hem band and a small central motif.
		MeshKit.box(panel, Vector3(bottom_w - 0.035, 0.028, 0.052), Vector3(0, -length + 0.018, 0), m_gold if mat == m_scarf else m_silver, Vector3.ZERO, "HemTrim")
		if mat == m_coat:
			MeshKit.box(panel, Vector3(0.03, 0.22, 0.052), Vector3(bottom_w * 0.24, -length + 0.26, 0), m_silver, Vector3.ZERO, "HemDiamond")
	skirt_panels.append({"node": panel, "base_x": base_x, "base_z": base_z, "billow": billow, "phase": phase})
	return panel


func _build() -> void:
	# roll_root is the pivot at the hunter's centre of mass; rolling it around X
	# gives a clean forward dodge roll, while body keeps its usual local offset.
	roll_root = Node3D.new()
	roll_root.name = "RollRoot"
	roll_root.position = Vector3(0, 0.95, 0)
	add_child(roll_root)
	body = Node3D.new()
	body.name = "Body"
	body.position = Vector3(0, -0.95, 0)
	roll_root.add_child(body)

	hips = Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0, 1.0, 0)
	body.add_child(hips)

	# Hips / tailored breeches.
	MeshKit.capsule(hips, 0.155, 0.34, Vector3(0, -0.01, 0), m_pants, Vector3.ZERO, Vector3(1.12, 1.0, 0.80), "Pelvis")

	# Coat skirt: split tail panels around the hips.
	var skirt_root := Node3D.new()
	skirt_root.name = "CoatSkirt"
	hips.add_child(skirt_root)
	# Back split tails (most prominent from the follow camera).
	_add_coat_panel(skirt_root, Vector3(-0.105, 0.045, -0.095), Vector3(0, 0.12, 0), 0.24, 0.42, 0.89, 0.08, -0.035, 1.00, 0.0, true, true, "CoatTailBackL")
	_add_coat_panel(skirt_root, Vector3(0.105, 0.045, -0.095), Vector3(0, -0.12, 0), 0.24, 0.42, 0.89, 0.08, 0.035, 1.00, 1.9, true, true, "CoatTailBackR")
	# Side skirts.
	_add_coat_panel(skirt_root, Vector3(-0.155, 0.035, -0.015), Vector3(0, 0.95, 0), 0.17, 0.31, 0.86, 0.035, -0.10, 0.78, 0.8, true, true, "CoatTailSideL")
	_add_coat_panel(skirt_root, Vector3(0.155, 0.035, -0.015), Vector3(0, -0.95, 0), 0.17, 0.31, 0.86, 0.035, 0.10, 0.78, 2.7, true, true, "CoatTailSideR")
	# Narrow front skirts frame the legs with an open gap so the boots read.
	_add_coat_panel(skirt_root, Vector3(-0.108, 0.04, 0.078), Vector3(0, 0.34, 0), 0.15, 0.215, 0.76, -0.02, -0.09, 0.58, 1.3, true, false, "CoatTailFrontL")
	_add_coat_panel(skirt_root, Vector3(0.108, 0.04, 0.078), Vector3(0, -0.34, 0), 0.15, 0.215, 0.76, -0.02, 0.09, 0.58, 3.1, true, false, "CoatTailFrontR")

	# Torso.
	torso = Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0, 0.07, 0)
	hips.add_child(torso)

	# Waistcoat / lower torso.
	MeshKit.cyl(torso, 0.168, 0.172, 0.31, Vector3(0, 0.15, 0), m_coat, Vector3.ZERO, 14, "Waist")
	MeshKit.sphere(torso, 0.22, Vector3(0, 0.32, 0.005), m_coat, Vector3(1.10, 0.92, 0.72), Vector3.ZERO, 14, 8, "Chest")
	# Lapels with pale trim forming a V over the shirt.
	for side in [-1.0, 1.0]:
		MeshKit.box(torso, Vector3(0.085, 0.34, 0.035), Vector3(side * 0.105, 0.345, 0.147), m_coat, Vector3(-0.10, 0, side * 0.24), "Lapel")
		MeshKit.box(torso, Vector3(0.022, 0.34, 0.040), Vector3(side * 0.135, 0.345, 0.150), m_silver, Vector3(-0.10, 0, side * 0.24), "LapelTrim")
	MeshKit.box(torso, Vector3(0.13, 0.19, 0.045), Vector3(0, 0.43, 0.135), m_shirt, Vector3(-0.10, 0, 0), "ShirtFront")
	# Crimson cravat and silver clasp.
	MeshKit.box(torso, Vector3(0.085, 0.075, 0.055), Vector3(0, 0.475, 0.145), m_scarf, Vector3(0, 0, 0.02), "Cravat")
	MeshKit.sphere(torso, 0.036, Vector3(0, 0.45, 0.172), m_gem, Vector3(1, 1.25, 0.6), Vector3.ZERO, 10, 5, "CravatGem")
	MeshKit.torus(torso, 0.04, 0.056, Vector3(0, 0.45, 0.174), m_silver, Vector3(PI * 0.5, 0, 0), 14, 5, "CravatSetting")

	# Wide leather belt with an ornate buckle and hip pouches.
	var belt := MeshKit.torus(torso, 0.155, 0.202, Vector3(0, 0.032, 0.0), m_leather, Vector3.ZERO, 18, 6, "Belt")
	belt.scale.z = 0.76
	MeshKit.box(torso, Vector3(0.105, 0.085, 0.045), Vector3(0, 0.032, 0.153), m_silver, Vector3.ZERO, "BeltBuckleFrame")
	MeshKit.box(torso, Vector3(0.055, 0.042, 0.052), Vector3(0, 0.032, 0.156), m_leather, Vector3.ZERO, "BeltBuckleInset")
	MeshKit.sphere(torso, 0.022, Vector3(0, 0.032, 0.182), m_gem, Vector3(1, 1, 0.6), Vector3.ZERO, 8, 4, "BeltGem")
	for side in [-1.0, 1.0]:
		MeshKit.sphere(torso, 0.03, Vector3(side * 0.125, 0.032, 0.125), m_gold, Vector3.ONE, Vector3.ZERO, 8, 4, "BeltStud")
	# Hip pouch on the right and a slim dagger on the left.
	MeshKit.box(torso, Vector3(0.115, 0.155, 0.075), Vector3(0.205, -0.055, 0.045), m_leather, Vector3(0.05, -0.35, -0.05), "HipPouch")
	MeshKit.box(torso, Vector3(0.12, 0.04, 0.082), Vector3(0.205, -0.005, 0.043), m_leather, Vector3(0.05, -0.35, -0.05), "PouchStrap")
	MeshKit.sphere(torso, 0.022, Vector3(0.213, -0.02, 0.092), m_silver, Vector3(1, 1, 0.5), Vector3.ZERO, 8, 4, "PouchStud")
	MeshKit.cyl(torso, 0.035, 0.042, 0.42, Vector3(-0.225, -0.08, 0.01), m_leather, Vector3(0.15, 0, 0.10), 8, "DaggerSheath")
	MeshKit.torus(torso, 0.035, 0.058, Vector3(-0.228, 0.12, 0.025), m_silver, Vector3(PI * 0.5, 0, 0.1), 12, 5, "DaggerGuard")
	MeshKit.cyl(torso, 0.025, 0.028, 0.15, Vector3(-0.238, 0.2, 0.03), m_leather, Vector3(0.15, 0, 0.10), 8, "DaggerGrip")
	MeshKit.sphere(torso, 0.04, Vector3(-0.245, 0.285, 0.036), m_silver, Vector3.ONE, Vector3.ZERO, 8, 4, "DaggerPommel")

	# Diagonal leather bandolier across the chest and back.
	MeshKit.box(torso, Vector3(0.062, 0.68, 0.03), Vector3(0.0, 0.27, 0.166), m_leather, Vector3(-0.07, 0, 0.62), "BandolierFront")
	MeshKit.box(torso, Vector3(0.062, 0.68, 0.03), Vector3(0.0, 0.27, -0.165), m_leather, Vector3(0.07, 0, -0.62), "BandolierBack")
	for i in range(4):
		var t := float(i) / 3.0
		MeshKit.sphere(torso, 0.022, Vector3(lerp(0.19, -0.17, t), lerp(0.48, 0.07, t), 0.185), m_silver, Vector3(1, 1, 0.55), Vector3.ZERO, 6, 3, "BandolierStud")
	# Back seam / corset lacing detail.
	MeshKit.box(torso, Vector3(0.03, 0.31, 0.025), Vector3(0, 0.23, -0.166), m_leather, Vector3.ZERO, "CoatBackSeam")
	for by in [0.13, 0.23, 0.33]:
		MeshKit.box(torso, Vector3(0.15, 0.022, 0.03), Vector3(0, by, -0.168), m_silver, Vector3.ZERO, "CoatBackLace")

	# High collar, coat outside, crimson inside.
	for side in [-1.0, 1.0]:
		MeshKit.box(torso, Vector3(0.055, 0.22, 0.20), Vector3(side * 0.155, 0.505, -0.025), m_coat, Vector3(0.12, 0, side * 0.30), "CollarSide")
		MeshKit.box(torso, Vector3(0.035, 0.20, 0.17), Vector3(side * 0.168, 0.50, -0.005), m_coat_lining, Vector3(0.12, 0, side * 0.30), "CollarLining")
	MeshKit.box(torso, Vector3(0.30, 0.24, 0.055), Vector3(0, 0.53, -0.115), m_coat, Vector3(-0.16, 0, 0), "CollarBack")
	MeshKit.box(torso, Vector3(0.25, 0.20, 0.04), Vector3(0, 0.52, -0.092), m_coat_lining, Vector3(-0.16, 0, 0), "CollarBackLining")

	# Scarf wrapped twice around the neck with two trailing ends.
	var scarf_wrap := MeshKit.torus(torso, 0.108, 0.188, Vector3(0, 0.485, 0.005), m_scarf, Vector3(0, 0, 0), 18, 7, "ScarfWrap")
	scarf_wrap.scale = Vector3(1.04, 0.82, 0.98)
	var scarf_wrap2 := MeshKit.torus(torso, 0.11, 0.175, Vector3(0.01, 0.445, 0.015), m_scarf, Vector3(0.15, 0.1, -0.1), 18, 7, "ScarfWrap2")
	scarf_wrap2.scale = Vector3(1.04, 0.75, 0.98)
	_add_ribbon(torso, Vector3(0.115, 0.455, -0.105), Vector3(0.16, -0.18, 0.10), 0.10, 0.125, 0.48, 0.22, 0.055, 1.18, 0.0, "ScarfTailA")
	_add_ribbon(torso, Vector3(0.045, 0.445, -0.125), Vector3(0.23, -0.10, -0.06), 0.09, 0.12, 0.68, 0.24, 0.075, 1.30, 1.8, "ScarfTailB")

	# Asymmetric left pauldron (character's left, -X) with layered plate and a short shoulder cape.
	var pauldron := Node3D.new()
	pauldron.name = "Pauldron"
	pauldron.position = Vector3(-0.265, 0.405, 0.0)
	torso.add_child(pauldron)
	MeshKit.sphere(pauldron, 0.155, Vector3(-0.015, 0.035, 0), _mat(Color(0.085, 0.09, 0.13), 0.42, 0.55, 0.35, 0.6), Vector3(1.22, 0.62, 1.05), Vector3(0, 0, 0.25), 12, 6, "PauldronTop")
	MeshKit.sphere(pauldron, 0.145, Vector3(-0.035, -0.035, 0), _mat(Color(0.07, 0.075, 0.115), 0.45, 0.5, 0.35, 0.6), Vector3(1.08, 0.5, 0.98), Vector3(0, 0, 0.36), 12, 6, "PauldronMid")
	MeshKit.sphere(pauldron, 0.125, Vector3(-0.055, -0.10, 0), _mat(Color(0.06, 0.065, 0.10), 0.48, 0.45, 0.35, 0.6), Vector3(1.0, 0.46, 0.9), Vector3(0, 0, 0.42), 12, 6, "PauldronLow")
	var pauldron_rim := MeshKit.torus(pauldron, 0.13, 0.158, Vector3(-0.03, 0.018, 0), m_silver, Vector3(0, 0, 0.25), 18, 5, "PauldronRim")
	pauldron_rim.scale = Vector3(1.2, 1.0, 1.02)
	MeshKit.sphere(pauldron, 0.028, Vector3(-0.175, 0.04, 0.07), m_gold, Vector3(1, 1, 0.6), Vector3.ZERO, 8, 4, "PauldronStudA")
	MeshKit.sphere(pauldron, 0.025, Vector3(-0.17, 0.02, -0.09), m_gold, Vector3(1, 1, 0.6), Vector3.ZERO, 8, 4, "PauldronStudB")
	# Right shoulder silver clasp for the cape strap.
	MeshKit.sphere(torso, 0.048, Vector3(0.235, 0.43, 0.075), m_silver, Vector3(1, 1, 0.5), Vector3.ZERO, 10, 5, "ShoulderClasp")
	MeshKit.sphere(torso, 0.024, Vector3(0.238, 0.432, 0.102), m_gem, Vector3.ONE, Vector3.ZERO, 8, 4, "ShoulderClaspGem")

	# Asymmetric shoulder mantle cascading down the left shoulder blade.
	_add_coat_panel(torso, Vector3(-0.165, 0.438, -0.142), Vector3(0.13, 0.10, 0.06), 0.27, 0.49, 0.63, 0.13, 0.06, 1.05, 0.6, true, true, "ShoulderMantle")
	# A second, shorter ragged layer over it.
	_add_coat_panel(torso, Vector3(-0.12, 0.45, -0.158), Vector3(0.16, -0.04, 0.0), 0.19, 0.30, 0.34, 0.10, 0.02, 0.8, 2.3, true, true, "ShoulderMantleTop")

	# --- Head ----------------------------------------------------------------
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.555, 0.012)
	torso.add_child(head)
	MeshKit.cyl(head, 0.057, 0.066, 0.16, Vector3(0, 0.02, 0), m_skin, Vector3.ZERO, 10, "Neck")
	MeshKit.sphere(head, 1.0, Vector3(0, 0.155, 0.005), m_skin, Vector3(0.092, 0.124, 0.102), Vector3.ZERO, 16, 10, "Skull")
	MeshKit.sphere(head, 1.0, Vector3(0, 0.095, 0.04), m_skin, Vector3(0.068, 0.066, 0.07), Vector3.ZERO, 12, 7, "Jaw")
	# Cheekbones / brow plane.
	MeshKit.box(head, Vector3(0.142, 0.028, 0.035), Vector3(0, 0.178, 0.086), m_skin, Vector3(-0.12, 0, 0), "BrowPlane")
	# Sharp nose.
	MeshKit.prism(head, Vector3(0.030, 0.070, 0.042), Vector3(0, 0.142, 0.102), m_skin, Vector3(0.20, 0, 0), 0.5, "Nose")
	# Narrow, watchful eyes and brows.
	for side in [-1.0, 1.0]:
		MeshKit.box(head, Vector3(0.036, 0.012, 0.012), Vector3(side * 0.038, 0.16, 0.096), m_eye, Vector3(0, side * 0.12, side * 0.12), "Eye")
		MeshKit.box(head, Vector3(0.048, 0.012, 0.017), Vector3(side * 0.039, 0.181, 0.097), m_hair, Vector3(0, side * 0.12, side * -0.16), "Brow")
		MeshKit.sphere(head, 0.011, Vector3(side * 0.037, 0.16, 0.103), m_gem, Vector3(1, 1, 0.4), Vector3.ZERO, 6, 3, "EyeGlint")
		# Ears.
		MeshKit.sphere(head, 0.025, Vector3(side * 0.094, 0.15, 0.0), m_skin, Vector3(0.5, 1.3, 0.8), Vector3.ZERO, 8, 4, "Ear")
		# Long side locks of hair framing the face.
		MeshKit.box(head, Vector3(0.045, 0.26, 0.065), Vector3(side * 0.093, 0.045, 0.035), m_hair, Vector3(-0.08, 0, side * -0.07), "HairSideLock")
		MeshKit.box(head, Vector3(0.032, 0.21, 0.05), Vector3(side * 0.104, 0.02, -0.005), m_hair, Vector3(0.03, 0, side * -0.12), "HairSideLock2")
		MeshKit.box(head, Vector3(0.052, 0.10, 0.055), Vector3(side * 0.068, 0.225, 0.068), m_hair, Vector3(0.2, 0, side * 0.34), "HairFringeSide")
	# Mouth.
	MeshKit.box(head, Vector3(0.046, 0.012, 0.015), Vector3(0, 0.085, 0.101), m_lips, Vector3(0.05, 0, 0), "Lips")
	MeshKit.box(head, Vector3(0.055, 0.008, 0.014), Vector3(0, 0.073, 0.097), m_skin, Vector3(0.08, 0, 0), "ChinShadow")
	# Thick swept hair at the crown and long hair down the back.
	MeshKit.sphere(head, 0.11, Vector3(0, 0.19, -0.018), m_hair, Vector3(0.97, 0.95, 1.02), Vector3.ZERO, 14, 8, "HairCrown")
	MeshKit.box(head, Vector3(0.16, 0.14, 0.075), Vector3(0.0, 0.12, -0.085), m_hair, Vector3(0.10, 0, 0), "HairBackMass")
	MeshKit.box(head, Vector3(0.13, 0.34, 0.065), Vector3(0.0, -0.04, -0.105), m_hair, Vector3(0.08, 0, 0), "HairBackLong")
	for i in range(5):
		var hx := -0.07 + float(i) * 0.035
		var hl := 0.30 + 0.07 * sin(float(i) * 1.7)
		MeshKit.box(head, Vector3(0.036, hl, 0.042), Vector3(hx, -0.06 - hl * 0.3, -0.128 - 0.012 * cos(float(i) * 1.3)), m_hair, Vector3(0.16 + 0.05 * cos(float(i)), 0, hx * 1.4), "HairStrand")
	# Swept fringe under the hat brim.
	MeshKit.box(head, Vector3(0.15, 0.045, 0.065), Vector3(0.0, 0.248, 0.068), m_hair, Vector3(0.28, 0, 0.06), "HairFringe")
	MeshKit.box(head, Vector3(0.075, 0.05, 0.06), Vector3(0.062, 0.232, 0.078), m_hair, Vector3(0.24, 0.2, 0.42), "HairFringeSweep")
	MeshKit.box(head, Vector3(0.055, 0.06, 0.055), Vector3(-0.065, 0.232, 0.07), m_hair, Vector3(0.22, -0.2, -0.30), "HairFringeLeft")

	# The wide-brimmed hunter's hat (lathe-turned solid with a slouched crown).
	hat = Node3D.new()
	hat.name = "Hat"
	hat.position = Vector3(0.0, 0.25, -0.005)
	hat.rotation = Vector3(0.105, 0.0, -0.055)
	head.add_child(hat)
	var profile: Array = [
		Vector2(0.0, 0.175), Vector2(0.045, 0.174), Vector2(0.088, 0.162), Vector2(0.112, 0.140),
		Vector2(0.125, 0.108), Vector2(0.137, 0.055), Vector2(0.151, 0.015), Vector2(0.165, 0.006),
		Vector2(0.265, -0.008), Vector2(0.365, -0.032), Vector2(0.445, -0.065), Vector2(0.492, -0.094),
		Vector2(0.498, -0.114), Vector2(0.472, -0.122), Vector2(0.385, -0.096), Vector2(0.275, -0.068),
		Vector2(0.175, -0.038), Vector2(0.158, -0.028), Vector2(0.118, -0.020), Vector2(0.0, -0.014),
	]
	var hat_mat := _mat(Color(0.040, 0.043, 0.072), 0.72, 0.0, 0.45, 0.65, true)
	MeshKit.lathe(hat, profile, 30, Vector3.ZERO, hat_mat, Vector3.ZERO, "HatBrimCrown")
	# Hat band and silver buckle.
	var band := MeshKit.cyl(hat, 0.159, 0.160, 0.058, Vector3(0, 0.025, 0), m_scarf, Vector3.ZERO, 22, "HatBand")
	MeshKit.box(hat, Vector3(0.078, 0.075, 0.03), Vector3(0, 0.026, 0.158), m_silver, Vector3.ZERO, "HatBuckle")
	MeshKit.box(hat, Vector3(0.040, 0.040, 0.036), Vector3(0, 0.026, 0.163), m_scarf, Vector3.ZERO, "HatBuckleInset")
	MeshKit.sphere(hat, 0.018, Vector3(0, 0.026, 0.183), m_gem, Vector3.ONE, Vector3.ZERO, 8, 4, "HatGem")
	# A small sweep of feather / charm tucked into the band.
	MeshKit.box(hat, Vector3(0.03, 0.22, 0.018), Vector3(0.155, 0.09, 0.055), _mat(Color(0.42, 0.38, 0.42), 0.8, 0.0, 0.3, 0.5), Vector3(0.10, 0.15, -0.42), "HatCharm")

	# --- Arms ----------------------------------------------------------------
	shoulder_l = _build_arm(torso, -1.0)
	shoulder_r = _build_arm(torso, 1.0)

	# --- Legs ----------------------------------------------------------------
	thigh_l = _build_leg(hips, -1.0)
	thigh_r = _build_leg(hips, 1.0)

	# --- Greatsword slung across the back ------------------------------------
	_build_sword(torso)
	# --- Drawn greatsword, held in the right hand during attacks -------------
	_build_wielded_sword()
	# --- Victorian handgun, drawn briefly for the sidearm skill ---------------
	_build_wielded_gun()


func _add_ribbon(parent: Node3D, pos: Vector3, rot: Vector3, top_w: float, bottom_w: float, length: float, base_x: float, base_z: float, billow: float, phase: float, tag: String) -> void:
	var ribbon := Node3D.new()
	ribbon.name = tag
	ribbon.position = pos
	ribbon.rotation = rot
	parent.add_child(ribbon)
	MeshKit.extrude_polygon(ribbon, _panel_poly(top_w, bottom_w, length), 0.022, Vector3.ZERO, m_scarf, Vector3.ZERO, "Cloth")
	# A slightly shorter overlapping tail for a tattered, layered look.
	MeshKit.extrude_polygon(ribbon, _panel_poly(top_w * 0.8, bottom_w * 0.7, length * 0.62), 0.018, Vector3(0.012, 0, -0.018), m_scarf, Vector3(0, 0, -0.08), "ClothLayer")
	skirt_panels.append({"node": ribbon, "base_x": base_x, "base_z": base_z, "billow": billow, "phase": phase, "ribbon": true})
	ribbons.append(ribbon)


func _build_arm(parent: Node3D, side: float) -> Node3D:
	var shoulder := Node3D.new()
	shoulder.name = "ShoulderL" if side < 0.0 else "ShoulderR"
	shoulder.position = Vector3(side * 0.262, 0.405, 0.0)
	parent.add_child(shoulder)
	# Shoulder cap and upper sleeve.
	MeshKit.sphere(shoulder, 0.103, Vector3(0, -0.005, 0), m_coat, Vector3(1.0, 0.95, 0.95), Vector3.ZERO, 12, 6, "ShoulderCap")
	MeshKit.capsule(shoulder, 0.084, 0.35, Vector3(0, -0.165, 0), m_coat, Vector3.ZERO, Vector3(1.0, 1.0, 0.94), "UpperSleeve")
	MeshKit.torus(shoulder, 0.075, 0.10, Vector3(0, -0.10, 0), m_coat_lining, Vector3.ZERO, 12, 5, "SleeveBand")
	var elbow := Node3D.new()
	elbow.name = "ElbowL" if side < 0.0 else "ElbowR"
	elbow.position = Vector3(0, -0.325, 0)
	shoulder.add_child(elbow)
	MeshKit.sphere(elbow, 0.08, Vector3.ZERO, m_coat, Vector3.ONE, Vector3.ZERO, 10, 5, "Elbow")
	MeshKit.capsule(elbow, 0.072, 0.31, Vector3(0, -0.15, 0), m_coat, Vector3.ZERO, Vector3(1.0, 1.0, 0.94), "ForearmSleeve")
	# Cropped crimson cuff lining and a leather vambrace.
	MeshKit.torus(elbow, 0.062, 0.092, Vector3(0, -0.245, 0), m_coat_lining, Vector3.ZERO, 12, 5, "CuffLining")
	MeshKit.cyl(elbow, 0.072, 0.085, 0.14, Vector3(0, -0.275, 0), m_leather, Vector3.ZERO, 10, "Vambrace")
	MeshKit.torus(elbow, 0.077, 0.095, Vector3(0, -0.33, 0), m_silver, Vector3.ZERO, 12, 5, "VambraceBand")
	MeshKit.sphere(elbow, 0.03, Vector3(0, -0.275, 0.083), m_silver, Vector3(1.0, 1.2, 0.55), Vector3.ZERO, 8, 4, "VambraceStud")
	# Gloved hand with a hint of curled fingers.
	MeshKit.sphere(elbow, 0.07, Vector3(0, -0.39, 0.012), m_leather, Vector3(0.82, 1.08, 0.72), Vector3.ZERO, 10, 5, "Hand")
	MeshKit.capsule(elbow, 0.032, 0.15, Vector3(-side * 0.0, -0.435, 0.045), m_leather, Vector3(0.55, 0, 0), Vector3(1.0, 1.0, 0.85), "Fingers")
	MeshKit.capsule(elbow, 0.028, 0.11, Vector3(side * -0.055, -0.39, 0.045), m_leather, Vector3(0.35, 0, side * 0.45), Vector3.ONE, "Thumb")
	if side < 0.0:
		elbow_l = elbow
		hand_l = Node3D.new()
		hand_l.name = "HandL"
		hand_l.position = Vector3(0, -0.405, 0.025)
		elbow.add_child(hand_l)
	else:
		elbow_r = elbow
		hand_r = Node3D.new()
		hand_r.name = "HandR"
		hand_r.position = Vector3(0, -0.405, 0.025)
		elbow.add_child(hand_r)
	return shoulder


func _build_leg(parent: Node3D, side: float) -> Node3D:
	var thigh := Node3D.new()
	thigh.name = "ThighL" if side < 0.0 else "ThighR"
	thigh.position = Vector3(side * 0.112, -0.025, 0.0)
	parent.add_child(thigh)
	MeshKit.capsule(thigh, 0.098, 0.47, Vector3(0, -0.235, 0), m_pants, Vector3.ZERO, Vector3(1.02, 1.0, 0.95), "Thigh")
	# A hint of coat-adjacent strap around the thigh.
	var thigh_strap := MeshKit.torus(thigh, 0.084, 0.105, Vector3(0, -0.155, 0), m_leather, Vector3.ZERO, 12, 5, "ThighStrap")
	thigh_strap.scale.z = 0.96
	var knee := Node3D.new()
	knee.name = "KneeL" if side < 0.0 else "KneeR"
	knee.position = Vector3(0, -0.46, 0)
	thigh.add_child(knee)
	MeshKit.sphere(knee, 0.088, Vector3(0, 0, 0.012), m_pants, Vector3(0.95, 0.82, 0.95), Vector3.ZERO, 10, 5, "Knee")
	# Tall riding boot.
	MeshKit.cyl(knee, 0.082, 0.092, 0.34, Vector3(0, -0.185, 0), m_boot, Vector3.ZERO, 12, "BootShaft")
	MeshKit.torus(knee, 0.082, 0.108, Vector3(0, -0.035, 0), m_leather, Vector3.ZERO, 14, 5, "BootCuff")
	MeshKit.torus(knee, 0.088, 0.108, Vector3(0, -0.36, 0), m_silver, Vector3.ZERO, 14, 5, "BootAnkleBand")
	MeshKit.box(knee, Vector3(0.03, 0.27, 0.02), Vector3(0, -0.19, 0.092), m_leather, Vector3(0.06, 0, 0), "BootLaceGuard")
	for i in range(3):
		MeshKit.sphere(knee, 0.018, Vector3(0, -0.09 - float(i) * 0.085, 0.103), m_silver, Vector3(1, 1, 0.5), Vector3.ZERO, 6, 3, "BootButton")
	# Foot with pointed toe and silver toe cap.
	MeshKit.box(knee, Vector3(0.135, 0.11, 0.29), Vector3(0, -0.455, 0.068), m_boot, Vector3.ZERO, "BootFoot")
	var boot_toe := MeshKit.prism(knee, Vector3(0.13, 0.085, 0.14), Vector3(0, -0.452, 0.235), m_boot, Vector3(PI * 0.5, 0, 0), 0.5, "BootToe")
	boot_toe.scale = Vector3(1.0, 0.85, 1.0)
	MeshKit.box(knee, Vector3(0.138, 0.035, 0.16), Vector3(0, -0.502, 0.12), m_silver, Vector3.ZERO, "ToeCap")
	MeshKit.box(knee, Vector3(0.10, 0.035, 0.21), Vector3(0, -0.505, 0.02), m_leather, Vector3.ZERO, "BootHeel")
	if side < 0.0:
		knee_l = knee
	else:
		knee_r = knee
	return thigh


func _build_sword(parent: Node3D) -> void:
	sword_rig = Node3D.new()
	sword_rig.name = "Greatsword"
	sword_rig.position = Vector3(0.03, 0.23, -0.215)
	sword_rig.rotation = Vector3(0.08, 0.0, -0.60)
	parent.add_child(sword_rig)
	# Long scabbard.
	var scabbard := MeshKit.cyl(sword_rig, 0.038, 0.03, 1.15, Vector3(0, -0.11, 0), m_boot, Vector3.ZERO, 8, "Scabbard")
	scabbard.scale.z = 0.62
	var throat := MeshKit.cyl(sword_rig, 0.052, 0.047, 0.13, Vector3(0, 0.37, 0), m_silver, Vector3.ZERO, 8, "ScabbardThroat")
	throat.scale.z = 0.65
	for sy in [-0.58, -0.24, 0.12]:
		var band := MeshKit.cyl(sword_rig, 0.044, 0.044, 0.055, Vector3(0, sy, 0), m_silver, Vector3.ZERO, 8, "ScabbardBand")
		band.scale.z = 0.68
	MeshKit.sphere(sword_rig, 0.048, Vector3(0, -0.69, 0), m_silver, Vector3(1, 1.7, 0.7), Vector3.ZERO, 8, 4, "Chape")
	# Ornate guard and long grip rising above the right shoulder.
	MeshKit.box(sword_rig, Vector3(0.36, 0.055, 0.075), Vector3(0, 0.46, 0), m_silver, Vector3.ZERO, "Crossguard")
	for side in [-1.0, 1.0]:
		MeshKit.sphere(sword_rig, 0.048, Vector3(side * 0.18, 0.46, 0), m_gold, Vector3(1.0, 1.0, 0.75), Vector3.ZERO, 8, 4, "GuardFinial")
		MeshKit.cone(sword_rig, 0.038, 0.16, Vector3(side * 0.235, 0.46, 0), m_silver, Vector3(0, 0, -side * PI * 0.5), 6, "GuardQuillon")
	MeshKit.cyl(sword_rig, 0.030, 0.034, 0.27, Vector3(0, 0.62, 0), m_scarf, Vector3.ZERO, 8, "Grip")
	for gy in [0.51, 0.62, 0.73]:
		MeshKit.cyl(sword_rig, 0.036, 0.036, 0.022, Vector3(0, gy, 0), m_silver, Vector3.ZERO, 8, "GripRing")
	MeshKit.sphere(sword_rig, 0.058, Vector3(0, 0.785, 0), m_gold, Vector3(1.0, 1.1, 0.85), Vector3.ZERO, 10, 5, "Pommel")
	MeshKit.sphere(sword_rig, 0.026, Vector3(0, 0.79, 0.05), m_gem, Vector3(1, 1, 0.5), Vector3.ZERO, 8, 4, "PommelGem")


func _build_wielded_sword() -> void:
	wield_sword = Node3D.new()
	wield_sword.name = "WieldedGreatsword"
	wield_sword.visible = false
	hand_r.add_child(wield_sword)
	m_blade = _mat(Color(0.34, 0.38, 0.52), 0.26, 0.88, 0.35, 0.55)
	m_blade.emission_enabled = true
	m_blade.emission = Color(0.16, 0.20, 0.40)
	m_blade.emission_energy_multiplier = 0.55
	m_blade_glow = _mat(Color(0.82, 0.88, 1.0), 0.2, 0.2, 0.0, 0.5)
	m_blade_glow.emission_enabled = true
	m_blade_glow.emission = Color(0.55, 0.68, 1.0)
	m_blade_glow.emission_energy_multiplier = 1.5
	# Blade runs along local +Y ("down the arm, past the hand"). The attack
	# poses steer it with the wrist (sw) rotation.
	var outer := PackedVector2Array([
		Vector2(-0.064, 0.17), Vector2(0.064, 0.17), Vector2(0.084, 0.24),
		Vector2(0.072, 1.20), Vector2(0.0, 1.70), Vector2(-0.072, 1.20), Vector2(-0.084, 0.24),
	])
	var inner := PackedVector2Array([
		Vector2(-0.050, 0.19), Vector2(0.050, 0.19), Vector2(0.064, 0.25),
		Vector2(0.054, 1.17), Vector2(0.0, 1.58), Vector2(-0.054, 1.17), Vector2(-0.064, 0.25),
	])
	MeshKit.extrude_polygon(wield_sword, outer, 0.018, Vector3.ZERO, m_blade_glow, Vector3.ZERO, "BladeAura")
	MeshKit.extrude_polygon(wield_sword, inner, 0.030, Vector3.ZERO, m_blade, Vector3.ZERO, "Blade")
	MeshKit.box(wield_sword, Vector3(0.022, 0.95, 0.036), Vector3(0, 0.68, 0), m_boot, Vector3.ZERO, "Fuller")
	MeshKit.box(wield_sword, Vector3(0.38, 0.06, 0.085), Vector3(0, 0.16, 0), m_silver, Vector3.ZERO, "WieldGuard")
	for side in [-1.0, 1.0]:
		MeshKit.sphere(wield_sword, 0.05, Vector3(side * 0.19, 0.16, 0), m_gold, Vector3(1.0, 1.0, 0.8), Vector3.ZERO, 8, 4, "WieldGuardFinial")
		MeshKit.cone(wield_sword, 0.036, 0.17, Vector3(side * 0.255, 0.16, 0), m_silver, Vector3(0, 0, -side * PI * 0.5), 6, "WieldQuillon")
	MeshKit.cyl(wield_sword, 0.032, 0.036, 0.34, Vector3(0, -0.02, 0), m_leather, Vector3.ZERO, 8, "WieldGrip")
	for gy in [-0.13, -0.05, 0.03, 0.10]:
		MeshKit.cyl(wield_sword, 0.038, 0.038, 0.024, Vector3(0, gy, 0), m_silver, Vector3.ZERO, 8, "WieldGripRing")
	MeshKit.sphere(wield_sword, 0.064, Vector3(0, -0.22, 0), m_gold, Vector3(1.0, 1.1, 0.85), Vector3.ZERO, 10, 5, "WieldPommel")
	MeshKit.sphere(wield_sword, 0.032, Vector3(0, -0.23, 0.052), m_gem, Vector3(1, 1, 0.5), Vector3.ZERO, 8, 4, "WieldPommelGem")
	wield_sword.rotation = Vector3(PI, 0, 0)


## Small engraved Victorian revolver carried in the right hand for the sidearm
## skill. Built along hand-local -Y so the barrel points where the raised arm
## aims; the rosewood grip hangs toward -Z (down once the arm comes up).
func _build_wielded_gun() -> void:
	wield_gun = Node3D.new()
	wield_gun.name = "WieldedHandgun"
	wield_gun.position = Vector3(0.0, -0.015, 0.030)
	wield_gun.visible = false
	hand_r.add_child(wield_gun)
	m_gun_metal = _mat(Color(0.11, 0.11, 0.145), 0.27, 0.92, 0.38, 0.55)
	m_gun_wood = _mat(Color(0.34, 0.115, 0.065), 0.50, 0.0, 0.28, 0.5)
	m_gun_dark = _mat(Color(0.028, 0.026, 0.036), 0.58, 0.42)
	# Barrel, top rib with gold front sight, dark bore and under-barrel ejector.
	MeshKit.cyl(wield_gun, 0.0155, 0.019, 0.170, Vector3(0.0, -0.112, 0.0), m_gun_metal, Vector3.ZERO, 10, "Barrel")
	MeshKit.cyl(wield_gun, 0.0095, 0.0095, 0.012, Vector3(0.0, -0.200, 0.0), m_gun_dark, Vector3.ZERO, 8, "Bore")
	MeshKit.box(wield_gun, Vector3(0.010, 0.170, 0.010), Vector3(0.0, -0.112, 0.019), m_gun_metal, Vector3.ZERO, "BarrelRib")
	MeshKit.box(wield_gun, Vector3(0.010, 0.026, 0.018), Vector3(0.0, -0.180, 0.022), m_gold, Vector3.ZERO, "FrontSight")
	MeshKit.cyl(wield_gun, 0.008, 0.008, 0.120, Vector3(0.0, -0.105, -0.022), m_gun_metal, Vector3.ZERO, 8, "EjectorRod")
	# Six-chamber cylinder with fluted chambers and ornate gold bands.
	MeshKit.cyl(wield_gun, 0.031, 0.031, 0.062, Vector3(0.0, -0.032, 0.0), m_gun_metal, Vector3.ZERO, 12, "Cylinder")
	for i in range(6):
		var a := TAU * float(i) / 6.0
		MeshKit.cyl(wield_gun, 0.0065, 0.0065, 0.066, Vector3(cos(a) * 0.021, -0.032, sin(a) * 0.021), m_gun_dark, Vector3.ZERO, 6, "Chamber")
	MeshKit.torus(wield_gun, 0.029, 0.036, Vector3(0.0, -0.061, 0.0), m_gold, Vector3.ZERO, 16, 6, "CylinderBandRear")
	MeshKit.torus(wield_gun, 0.029, 0.036, Vector3(0.0, -0.003, 0.0), m_gold, Vector3.ZERO, 16, 6, "CylinderBandFront")
	# Frame, hammer with a gold spur, and backstrap.
	MeshKit.box(wield_gun, Vector3(0.030, 0.086, 0.060), Vector3(0.0, -0.030, -0.002), m_gun_metal, Vector3.ZERO, "Frame")
	MeshKit.box(wield_gun, Vector3(0.034, 0.092, 0.018), Vector3(0.0, 0.010, -0.034), m_gun_metal, Vector3(-0.32, 0.0, 0.0), "Backstrap")
	MeshKit.box(wield_gun, Vector3(0.014, 0.050, 0.020), Vector3(0.0, -0.004, -0.040), m_gun_metal, Vector3(0.50, 0.0, 0.0), "Hammer")
	MeshKit.sphere(wield_gun, 0.009, Vector3(0.0, 0.019, -0.049), m_gold, Vector3(1.2, 0.8, 0.9), Vector3.ZERO, 8, 4, "HammerSpur")
	# Rosewood grip, gold butt cap, checkering ridge and lanyard ring.
	MeshKit.box(wield_gun, Vector3(0.032, 0.120, 0.052), Vector3(0.0, 0.055, -0.052), m_gun_wood, Vector3(-0.36, 0.0, 0.0), "Grip")
	MeshKit.box(wield_gun, Vector3(0.038, 0.018, 0.060), Vector3(0.0, 0.112, -0.074), m_gold, Vector3(-0.36, 0.0, 0.0), "GripCap")
	MeshKit.sphere(wield_gun, 0.012, Vector3(0.0, 0.060, -0.052), m_gold, Vector3(0.55, 1.0, 0.55), Vector3.ZERO, 8, 4, "GripMedallion")
	MeshKit.torus(wield_gun, 0.009, 0.015, Vector3(0.0, 0.105, -0.098), m_gold, Vector3(0.0, 0.0, PI * 0.5), 12, 5, "LanyardRing")
	# Trigger guard and curved trigger underneath the frame.
	MeshKit.torus(wield_gun, 0.018, 0.028, Vector3(0.0, 0.020, -0.046), m_gun_metal, Vector3(PI * 0.5, 0.0, 0.0), 14, 5, "TriggerGuard")
	MeshKit.box(wield_gun, Vector3(0.007, 0.036, 0.010), Vector3(0.0, 0.036, -0.036), m_gold, Vector3(0.28, 0.0, 0.0), "Trigger")
	# Silver filigree along both sides of the frame.
	for side in [-1.0, 1.0]:
		MeshKit.sphere(wield_gun, 0.012, Vector3(side * 0.016, -0.036, 0.002), m_silver, Vector3(0.35, 1.5, 0.9), Vector3.ZERO, 8, 4, "FrameFiligree")


# ---------------------------------------------------------------------------
# Combat animation: five-attack chain + dodge roll (all procedural)
# ---------------------------------------------------------------------------

const ATTACK_NAMES := ["Opening Cut", "Rising Riposte", "Heaven's Cleave", "Wheel of Vesper", "Vesper's Verdict"]

var _attack_cfgs: Array = []
var _dodge_base := {}


func _pose(base: Dictionary, over: Dictionary) -> Dictionary:
	var out := base.duplicate()
	for k in over:
		out[k] = over[k]
	return out


func _guard_pose() -> Dictionary:
	return {
		"body_y": 0.0, "body_roll": 0.0,
		"hips": Vector3(0.0, -0.18, 0.0),
		"torso": Vector3(0.12, 0.28, 0.0),
		"head": Vector3(-0.08, -0.24, 0.0),
		"sr": Vector3(-0.70, 0.10, 0.36), "er": Vector3(-1.00, 0.0, 0.0),
		"sw": Vector3(PI - 0.55, 0.0, 0.22),
		"sl": Vector3(-0.55, -0.10, -0.42), "el": Vector3(-0.95, 0.0, 0.10),
		"tl": -0.30, "tr": 0.24, "kl": 0.44, "kr": 0.32, "tlz": -0.10, "trz": 0.12,
	}


func _build_attack_cfgs() -> void:
	_attack_cfgs.clear()
	var g := _guard_pose()

	# I - Opening Cut: diagonal downward cut from the upper right.
	var w1 := _pose(g, {
		"body_y": -0.04, "hips": Vector3(0.0, 0.25, 0.0), "torso": Vector3(0.0, 0.72, 0.08),
		"head": Vector3(-0.05, -0.55, 0.0), "sr": Vector3(-2.55, 0.15, 0.55), "er": Vector3(-0.55, 0.0, 0.0),
		"sw": Vector3(PI - 0.29, 0.0, 0.10), "sl": Vector3(-0.45, -0.20, -0.62), "el": Vector3(-1.05, 0.0, 0.10),
		"tl": -0.22, "tr": 0.30, "kl": 0.38, "kr": 0.34, "tlz": -0.14, "trz": 0.16,
	})
	var f1 := _pose(g, {
		"body_y": -0.10, "hips": Vector3(0.0, -0.30, 0.0), "torso": Vector3(0.34, -0.58, -0.06),
		"head": Vector3(-0.18, 0.35, 0.0), "sr": Vector3(-0.85, -0.25, -0.42), "er": Vector3(-0.28, 0.0, 0.0),
		"sw": Vector3(PI + 0.18, 0.0, 0.0), "sl": Vector3(-0.75, 0.20, -0.85), "el": Vector3(-0.60, 0.0, 0.10),
		"tl": -0.55, "tr": 0.42, "kl": 0.62, "kr": 0.22, "tlz": -0.10, "trz": 0.14,
	})
	_attack_cfgs.append({"windup": w1, "follow": f1, "recover": g, "w0": 0.24, "hold_end": 0.30, "strike_end": 0.44})

	# II - Rising Riposte: backhand cut sweeping from low left up to the right.
	var w2 := _pose(g, {
		"body_y": -0.12, "hips": Vector3(0.0, -0.30, 0.0), "torso": Vector3(0.30, -0.62, -0.05),
		"head": Vector3(-0.15, 0.40, 0.0), "sr": Vector3(-0.60, -0.30, -0.50), "er": Vector3(-0.55, 0.0, 0.0),
		"sw": Vector3(PI + 0.30, 0.0, 0.0), "sl": Vector3(-0.65, 0.15, -0.80), "el": Vector3(-0.70, 0.0, 0.10),
		"tl": -0.40, "tr": 0.34, "kl": 0.55, "kr": 0.30, "tlz": -0.12, "trz": 0.15,
	})
	var f2 := _pose(g, {
		"body_y": 0.04, "hips": Vector3(0.0, 0.30, 0.0), "torso": Vector3(-0.06, 0.62, 0.08),
		"head": Vector3(-0.02, -0.50, 0.0), "sr": Vector3(-2.35, 0.20, 0.55), "er": Vector3(-0.30, 0.0, 0.0),
		"sw": Vector3(PI - 0.35, 0.0, 0.0), "sl": Vector3(-0.50, -0.20, -0.70), "el": Vector3(-1.00, 0.0, 0.10),
		"tl": -0.38, "tr": 0.34, "kl": 0.20, "kr": 0.30, "tlz": -0.10, "trz": 0.12,
	})
	_attack_cfgs.append({"windup": w2, "follow": f2, "recover": g, "w0": 0.22, "hold_end": 0.29, "strike_end": 0.44})

	# III - Heaven's Cleave: two-handed overhead cleave.
	var w3 := _pose(g, {
		"body_y": 0.02, "hips": Vector3(0.0, 0.10, 0.0), "torso": Vector3(-0.26, 0.15, 0.0),
		"head": Vector3(0.18, -0.05, 0.0), "sr": Vector3(-2.85, -0.05, 0.28), "er": Vector3(-0.60, 0.0, 0.0),
		"sw": Vector3(PI - 0.15, 0.0, 0.0), "sl": Vector3(-2.55, 0.0, 0.35), "el": Vector3(-0.85, 0.0, 0.20),
		"tl": -0.25, "tr": 0.30, "kl": 0.32, "kr": 0.34, "tlz": -0.12, "trz": 0.14,
	})
	var f3 := _pose(g, {
		"body_y": -0.22, "hips": Vector3(0.0, -0.08, 0.0), "torso": Vector3(0.52, -0.10, 0.0),
		"head": Vector3(-0.28, 0.05, 0.0), "sr": Vector3(-0.80, 0.0, 0.22), "er": Vector3(-0.22, 0.0, 0.0),
		"sw": Vector3(PI + 0.55, 0.0, 0.0), "sl": Vector3(-0.70, 0.25, 0.25), "el": Vector3(-0.55, 0.0, 0.15),
		"tl": -0.72, "tr": 0.52, "kl": 0.92, "kr": 0.30, "tlz": -0.10, "trz": 0.14,
	})
	_attack_cfgs.append({"windup": w3, "follow": f3, "recover": g, "w0": 0.22, "hold_end": 0.30, "strike_end": 0.48})

	# IV - Wheel of Vesper: a full-body spinning sweep.
	var w4 := _pose(g, {
		"body_y": -0.10, "body_roll": -0.55, "hips": Vector3(0.0, 0.35, 0.0), "torso": Vector3(0.14, 0.75, 0.0),
		"head": Vector3(-0.05, -0.70, 0.0), "sr": Vector3(-1.35, 0.35, 0.85), "er": Vector3(-0.30, 0.0, 0.0),
		"sw": Vector3(PI - 0.90, 0.0, 0.20), "sl": Vector3(-0.90, -0.25, -0.75), "el": Vector3(-0.85, 0.0, 0.10),
		"tl": -0.34, "tr": 0.36, "kl": 0.50, "kr": 0.44, "tlz": -0.22, "trz": 0.24,
	})
	var f4 := _pose(g, {
		"body_y": -0.08, "body_roll": TAU - 0.25, "hips": Vector3(0.0, -0.20, 0.0), "torso": Vector3(0.16, -0.35, 0.05),
		"head": Vector3(-0.05, 0.30, 0.0), "sr": Vector3(-1.42, 0.0, 0.55), "er": Vector3(-0.18, 0.0, 0.0),
		"sw": Vector3(PI - 1.05, 0.0, 0.0), "sl": Vector3(-0.55, 0.0, -0.95), "el": Vector3(-0.60, 0.0, 0.10),
		"tl": -0.42, "tr": 0.38, "kl": 0.55, "kr": 0.40, "tlz": -0.20, "trz": 0.22,
	})
	var r4 := _pose(g, {"body_roll": TAU})
	_attack_cfgs.append({"windup": w4, "follow": f4, "recover": r4, "w0": 0.28, "hold_end": 0.34, "strike_end": 0.60})

	# V - Vesper's Verdict: coiled leap into a two-handed executioner smash.
	var w5 := _pose(g, {
		"body_y": -0.20, "hips": Vector3(0.0, 0.22, 0.0), "torso": Vector3(-0.34, 0.25, 0.05),
		"head": Vector3(0.22, -0.20, 0.0), "sr": Vector3(-3.00, 0.0, 0.32), "er": Vector3(-0.85, 0.0, 0.0),
		"sw": Vector3(PI + 0.15, 0.0, 0.0), "sl": Vector3(-2.85, 0.15, 0.38), "el": Vector3(-1.05, 0.0, 0.22),
		"tl": -0.55, "tr": 0.50, "kl": 0.95, "kr": 0.80, "tlz": -0.18, "trz": 0.20,
	})
	var f5 := _pose(g, {
		"body_y": -0.36, "hips": Vector3(0.0, -0.12, 0.0), "torso": Vector3(0.66, -0.16, 0.0),
		"head": Vector3(-0.38, 0.08, 0.0), "sr": Vector3(-0.55, 0.0, 0.18), "er": Vector3(-0.15, 0.0, 0.0),
		"sw": Vector3(PI + 0.75, 0.0, 0.0), "sl": Vector3(-0.62, 0.22, 0.20), "el": Vector3(-0.42, 0.0, 0.12),
		"tl": -0.85, "tr": 0.62, "kl": 1.20, "kr": 0.45, "tlz": -0.14, "trz": 0.16,
	})
	_attack_cfgs.append({"windup": w5, "follow": f5, "recover": g, "w0": 0.26, "hold_end": 0.38, "strike_end": 0.52})


## Returns the pose window fractions for an attack step (used by the player
## controller to time lunges and FX).
func get_attack_window(step: int) -> Dictionary:
	var cfg: Dictionary = _attack_cfgs[clampi(step - 1, 0, _attack_cfgs.size() - 1)]
	return {"w0": cfg["w0"], "hold_end": cfg["hold_end"], "strike_end": cfg["strike_end"]}


func start_attack(step: int, duration: float, hit_time: float) -> void:
	attack_step = clampi(step, 1, 5)
	attack_time = 0.0
	attack_duration = duration
	attack_hit_time = hit_time
	dodge_time = -1.0
	roll_root.rotation.x = 0.0
	dodge_backward = false
	cancel_gun_shot()
	if sword_rig:
		sword_rig.visible = false
	if wield_sword:
		wield_sword.visible = true


## Raises the Victorian handgun for a single shot (animated by animate()).
func start_gun_shot() -> void:
	if cutscene_name != "" or ult_active or attack_step > 0 or dodge_time >= 0.0:
		return
	gun_shot_time = 0.0
	if wield_gun:
		wield_gun.visible = true


## Lowers and hides the handgun immediately.
func cancel_gun_shot() -> void:
	gun_shot_time = -1.0
	if wield_gun:
		wield_gun.visible = false


## Enters or leaves the left-hand-forward aim stance driven by the absorb
## binding. The overlay eases in and out on top of locomotion in animate().
func set_aiming(on: bool) -> void:
	aiming = on


## Begins the ultimate pose sequence. `impact_time` is the moment the blade
## comes down (matches HunterPlayer.ULT_IMPACT_TIME).
func start_ultimate(duration: float, impact_time: float) -> void:
	ult_active = true
	ult_time = 0.0
	ult_duration = maxf(duration, 0.2)
	ult_impact_time = clampf(impact_time, 0.08, ult_duration - 0.08)
	attack_step = 0
	attack_time = 0.0
	dodge_time = -1.0
	dodge_backward = false
	roll_root.rotation.x = 0.0
	body.rotation.y = 0.0
	cancel_gun_shot()
	if sword_rig:
		sword_rig.visible = false
	if wield_sword:
		wield_sword.visible = true
	# The blade burns crimson-gold for Vesper's Wrath instead of its usual
	# moonlit blue; cancel_ultimate() restores the standard steel glow.
	if m_blade_glow:
		m_blade_glow.emission = Color(1.0, 0.46, 0.26)
	if m_blade:
		m_blade.emission = Color(0.72, 0.20, 0.14)


func cancel_ultimate() -> void:
	if not ult_active:
		return
	ult_active = false
	ult_time = 0.0
	if sword_rig:
		sword_rig.visible = true
	if wield_sword:
		wield_sword.visible = false
	if m_blade_glow:
		m_blade_glow.emission = Color(0.55, 0.68, 1.0)
		m_blade_glow.emission_energy_multiplier = 1.5
	if m_blade:
		m_blade.emission = Color(0.16, 0.20, 0.40)


func start_dodge(duration: float, backward: bool = false) -> void:
	dodge_time = 0.0
	dodge_duration = duration
	dodge_backward = backward
	attack_step = 0
	attack_time = 0.0
	body.rotation.y = 0.0
	roll_root.rotation.x = 0.0
	cancel_gun_shot()
	# Remember the upright stance we are rolling out of: the tuck blends out
	# of it and unwinds back into it as the roll completes.
	_capture_dodge_base()
	if sword_rig:
		sword_rig.visible = true
	if wield_sword:
		wield_sword.visible = false


func _capture_dodge_base() -> void:
	_dodge_base = {
		"hips": hips.rotation, "torso": torso.rotation, "head": head.rotation,
		"sr": shoulder_r.rotation, "er": elbow_r.rotation,
		"sl": shoulder_l.rotation, "el": elbow_l.rotation,
		"tl": thigh_l.rotation, "tr": thigh_r.rotation,
		"kl": knee_l.rotation, "kr": knee_r.rotation,
		"hat": hat.rotation,
	}


func cancel_combat() -> void:
	# Scripted story poses own the body and sword while a cutscene is running.
	if cutscene_name != "":
		return
	# The ultimate owns the body until the player calls cancel_ultimate().
	if ult_active:
		return
	attack_step = 0
	attack_time = 0.0
	dodge_time = -1.0
	dodge_backward = false
	roll_root.rotation.x = 0.0
	body.rotation.y = 0.0
	cancel_gun_shot()
	if sword_rig:
		sword_rig.visible = true
	if wield_sword:
		wield_sword.visible = false
	if m_blade_glow:
		m_blade_glow.emission_energy_multiplier = 1.5


func is_busy() -> bool:
	return attack_step > 0 or dodge_time >= 0.0 or ult_active or cutscene_name != ""


## Fades the hunter out (alpha 0) or back in (alpha 1) during the story
## cutscene by making every material transparent and tweening its alpha.
func set_fade(alpha: float) -> void:
	var a := clampf(alpha, 0.0, 1.0)
	var use_alpha := a < 0.999
	var all_mats := [m_coat, m_coat_lining, m_leather, m_boot, m_pants, m_skin, m_hair, m_scarf, m_silver, m_gold, m_lips, m_eye, m_shirt, m_gem, m_blade, m_blade_glow, m_gun_metal, m_gun_wood, m_gun_dark]
	for m in all_mats:
		if m == null:
			continue
		var sm: StandardMaterial3D = m
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if use_alpha else BaseMaterial3D.TRANSPARENCY_DISABLED
		var c: Color = sm.albedo_color
		c.a = a
		sm.albedo_color = c


## Switches the hunter into a scripted story pose (or back to normal play with
## ""). The drawn greatsword follows the pose: raised for the parasite beats.
func set_cutscene(pose_name: String) -> void:
	if pose_name == cutscene_name:
		return
	cutscene_name = pose_name
	cutscene_time = 0.0
	attack_step = 0
	attack_time = 0.0
	dodge_time = -1.0
	dodge_backward = false
	roll_root.rotation.x = 0.0
	cancel_gun_shot()
	if pose_name == "":
		_cut_cur = {}
		if sword_rig:
			sword_rig.visible = true
		if wield_sword:
			wield_sword.visible = false
		return
	_cut_cur = _capture_pose()
	var drawn := pose_name == "parasite_raise" or pose_name == "parasite_strike"
	if sword_rig:
		sword_rig.visible = not drawn
	if wield_sword:
		wield_sword.visible = drawn


func clear_cutscene() -> void:
	set_cutscene("")


func _capture_pose() -> Dictionary:
	return {
		"body_y": body.position.y + 0.95, "body_roll": body.rotation.y,
		"hips": hips.rotation, "torso": torso.rotation, "head": head.rotation,
		"sr": shoulder_r.rotation, "er": elbow_r.rotation, "sw": wield_sword.rotation,
		"sl": shoulder_l.rotation, "el": elbow_l.rotation,
		"tl": thigh_l.rotation.x, "tr": thigh_r.rotation.x,
		"tlz": thigh_l.rotation.z, "trz": thigh_r.rotation.z,
		"kl": knee_l.rotation.x, "kr": knee_r.rotation.x,
	}


func _cutscene_target(pose_name: String) -> Dictionary:
	var g := _guard_pose()
	match pose_name:
		"parasite_inspect":
			# Left hand raised before the face, staring at the thing on it.
			return _pose(g, {
				"body_y": -0.02, "hips": Vector3(0.0, -0.10, 0.03),
				"torso": Vector3(0.20, -0.16, -0.05),
				"head": Vector3(0.34, -0.34, 0.10),
				"sl": Vector3(-0.82, 0.30, 0.62), "el": Vector3(-1.42, 0.0, 0.24),
				"sr": Vector3(-0.28, 0.05, 0.26), "er": Vector3(-0.35, 0.0, 0.0),
				"sw": Vector3(PI, 0.0, 0.0),
				"tl": -0.18, "tr": 0.16, "kl": 0.30, "kr": 0.24, "tlz": -0.08, "trz": 0.10,
			})
		"parasite_panic":
			# Recoils, thrusting the infected arm away from the body.
			return _pose(g, {
				"body_y": 0.02, "hips": Vector3(0.0, 0.22, -0.05),
				"torso": Vector3(-0.10, 0.30, 0.08),
				"head": Vector3(0.16, -0.38, -0.10),
				"sl": Vector3(-1.30, 0.20, 0.35), "el": Vector3(-0.85, 0.0, 0.15),
				"sr": Vector3(-0.55, -0.15, 0.55), "er": Vector3(-0.95, 0.0, 0.0),
				"sw": Vector3(PI, 0.0, 0.0),
				"tl": -0.28, "tr": 0.30, "kl": 0.42, "kr": 0.32, "tlz": -0.12, "trz": 0.14,
			})
		"parasite_raise":
			# Greatsword drawn and hoisted overhead; the left arm is held out.
			return _pose(g, {
				"body_y": -0.04, "hips": Vector3(0.0, 0.25, 0.0),
				"torso": Vector3(-0.26, 0.20, 0.06),
				"head": Vector3(0.12, -0.32, 0.06),
				"sr": Vector3(-2.92, -0.05, 0.26), "er": Vector3(-0.62, 0.0, 0.0),
				"sw": Vector3(PI - 0.12, 0.0, 0.0),
				"sl": Vector3(-1.15, 0.28, -0.78), "el": Vector3(-0.42, 0.0, 0.12),
				"tl": -0.30, "tr": 0.26, "kl": 0.40, "kr": 0.34, "tlz": -0.14, "trz": 0.16,
			})
		"parasite_strike":
			# The chop comes down toward the infected forearm.
			return _pose(g, {
				"body_y": -0.20, "hips": Vector3(0.0, -0.30, -0.04),
				"torso": Vector3(0.46, -0.36, -0.08),
				"head": Vector3(0.18, -0.06, -0.04),
				"sr": Vector3(-0.78, -0.34, -0.24), "er": Vector3(-0.20, 0.0, 0.0),
				"sw": Vector3(PI + 0.52, 0.0, 0.0),
				"sl": Vector3(-0.86, 0.34, -0.46), "el": Vector3(-0.66, 0.0, 0.16),
				"tl": -0.72, "tr": 0.52, "kl": 1.05, "kr": 0.36, "tlz": -0.12, "trz": 0.16,
			})
		"collapse":
			return _pose(g, {
				"body_y": -0.46, "hips": Vector3(0.10, 0.10, 0.0),
				"torso": Vector3(0.82, -0.10, 0.12),
				"head": Vector3(0.44, -0.30, 0.10),
				"sr": Vector3(-0.38, 0.10, 0.30), "er": Vector3(-0.30, 0.0, 0.0),
				"sw": Vector3(PI, 0.0, 0.0),
				"sl": Vector3(-0.35, 0.10, -0.42), "el": Vector3(-0.95, 0.0, 0.10),
				"tl": -1.15, "tr": 0.72, "kl": 1.85, "kr": 1.60, "tlz": -0.16, "trz": 0.18,
			})
	return g


func _apply_cutscene(delta: float) -> void:
	cutscene_time += delta
	var target := _cutscene_target(cutscene_name)
	if cutscene_name == "parasite_inspect":
		var tr := smoothstep(0.6, 1.6, cutscene_time) * 0.012
		target["sl"] = (target["sl"] as Vector3) + Vector3(sin(cutscene_time * 46.0) * tr, 0.0, sin(cutscene_time * 37.0 + 0.7) * tr * 1.2)
		target["torso"] = (target["torso"] as Vector3) + Vector3(sin(cutscene_time * 29.0) * tr * 0.5, 0.0, 0.0)
	elif cutscene_name == "parasite_panic":
		var tr2 := 0.016
		target["sl"] = (target["sl"] as Vector3) + Vector3(sin(cutscene_time * 52.0) * tr2, 0.0, sin(cutscene_time * 41.0 + 0.5) * tr2 * 1.4)
		target["torso"] = (target["torso"] as Vector3) + Vector3(sin(cutscene_time * 31.0 + 1.0) * tr2 * 0.6, 0.0, 0.0)
	elif cutscene_name == "parasite_raise":
		var tr3 := 0.008 + 0.012 * clampf(cutscene_time / 1.4, 0.0, 1.0)
		target["sr"] = (target["sr"] as Vector3) + Vector3(sin(cutscene_time * 44.0) * tr3, 0.0, 0.0)
		target["sw"] = (target["sw"] as Vector3) + Vector3(sin(cutscene_time * 39.0 + 0.6) * tr3 * 1.2, 0.0, 0.0)
	var rate := 7.0
	if cutscene_name == "parasite_strike":
		rate = 34.0
	elif cutscene_name == "collapse":
		rate = 5.0
	if _cut_cur.is_empty():
		_cut_cur = _capture_pose()
	var f := 1.0 - exp(-rate * delta)
	for k in _cut_cur:
		var cv = _cut_cur[k]
		var tv = target.get(k, cv)
		if cv is Vector3:
			_cut_cur[k] = (cv as Vector3).lerp(tv, f)
		else:
			_cut_cur[k] = lerpf(float(cv), float(tv), f)
	_apply_pose(_cut_cur)
	if m_blade_glow:
		var glow := 1.5
		if cutscene_name == "parasite_raise":
			glow = 1.5 + 3.2 * smoothstep(0.2, 1.5, cutscene_time)
		elif cutscene_name == "parasite_strike":
			glow = 5.0
		m_blade_glow.emission_energy_multiplier = glow


# ---------------------------------------------------------------------------
# Character-menu showcase poses (not used during gameplay)
# ---------------------------------------------------------------------------

## Switches the showcase stance used by the character menu ("" restores normal
## locomotion). Weapon and talent stances draw the greatsword; character and
## gear keep it sheathed on the back.
func set_showcase(pose_name: String) -> void:
	if pose_name == showcase_name:
		return
	showcase_name = pose_name
	showcase_time = 0.0
	attack_step = 0
	attack_time = 0.0
	dodge_time = -1.0
	dodge_backward = false
	roll_root.rotation.x = 0.0
	body.rotation.y = 0.0
	if pose_name == "":
		_show_cur = {}
		if sword_rig:
			sword_rig.visible = true
		if wield_sword:
			wield_sword.visible = false
		return
	_show_cur = _capture_pose()
	var drawn := pose_name == "weapon" or pose_name == "talents"
	if sword_rig:
		sword_rig.visible = not drawn
	if wield_sword:
		wield_sword.visible = drawn


func _showcase_target(pose_name: String) -> Dictionary:
	var relaxed := {
		"body_y": 0.0, "body_roll": 0.0,
		"hips": Vector3(0.0, 0.16, 0.02),
		"torso": Vector3(-0.015, -0.20, 0.015),
		"head": Vector3(0.02, 0.10, -0.02),
		"sr": Vector3(0.10, 0.0, 0.22), "er": Vector3(-0.30, 0.0, 0.0),
		"sw": Vector3(PI, 0.0, 0.0),
		"sl": Vector3(0.16, 0.0, -0.26), "el": Vector3(-0.36, 0.0, 0.04),
		"tl": -0.06, "tr": 0.10, "tlz": -0.06, "trz": 0.08, "kl": 0.08, "kr": 0.16,
	}
	match pose_name:
		"character":
			# Grounded, relaxed three-quarter stance: weight on the back leg,
			# left hand resting at the belt, chin lifted toward the viewer.
			return _pose(relaxed, {
				"body_y": 0.0, "hips": Vector3(0.0, 0.20, 0.035),
				"torso": Vector3(-0.025, -0.24, 0.02),
				"head": Vector3(0.02, 0.15, -0.04),
				"sr": Vector3(0.10, 0.0, 0.24), "er": Vector3(-0.32, 0.0, 0.0),
				"sw": Vector3(PI, 0.0, 0.0),
				"sl": Vector3(-0.22, 0.10, -0.62), "el": Vector3(-1.25, 0.0, 0.55),
				"tl": -0.10, "tr": 0.12, "tlz": -0.08, "trz": 0.10, "kl": 0.10, "kr": 0.18,
			})
		"weapon":
			# Drawn greatsword: staggered guard with the blade swept low and
			# wide, off hand out for balance.
			return _pose(_guard_pose(), {
				"body_y": 0.0, "hips": Vector3(0.0, 0.30, 0.0),
				"torso": Vector3(0.06, -0.14, 0.02),
				"head": Vector3(-0.04, 0.02, 0.0),
				"sr": Vector3(-1.10, 0.22, 0.46), "er": Vector3(-0.42, 0.0, 0.0),
				"sw": Vector3(PI - 0.92, 0.0, 0.18),
				"sl": Vector3(-0.50, -0.15, -0.52), "el": Vector3(-0.80, 0.0, 0.10),
				"tl": -0.32, "tr": 0.28, "tlz": -0.13, "trz": 0.15, "kl": 0.42, "kr": 0.34,
			})
		"gear":
			# Attire showcase: weight settled, left hand at the hat brim, the
			# greatcoat's tails catching a slow wind.
			return _pose(relaxed, {
				"body_y": 0.0, "hips": Vector3(0.0, -0.16, 0.04),
				"torso": Vector3(0.02, 0.18, -0.02),
				"head": Vector3(0.10, -0.10, 0.03),
				"sl": Vector3(-1.72, 0.30, 0.55), "el": Vector3(-1.55, 0.0, 0.18),
				"sr": Vector3(0.12, -0.10, 0.34), "er": Vector3(-0.42, 0.0, 0.0),
				"sw": Vector3(PI, 0.0, 0.0),
				"tl": -0.05, "tr": 0.12, "tlz": -0.09, "trz": 0.10, "kl": 0.08, "kr": 0.20,
			})
		"talents":
			# Grounded power stance for the high overhead talent view: greatsword
			# swept low and wide to the right, left arm flung out for balance,
			# face tilted up toward the viewer.
			return _pose(_guard_pose(), {
				"body_y": 0.0, "body_roll": 0.0, "hips": Vector3(0.0, 0.24, 0.0),
				"torso": Vector3(0.02, -0.10, 0.04),
				"head": Vector3(-0.16, 0.12, -0.02),
				"sr": Vector3(-0.46, 0.12, 0.62), "er": Vector3(-0.28, 0.0, 0.0),
				"sw": Vector3(PI - 0.78, 0.0, 0.18),
				"sl": Vector3(-0.78, 0.0, -0.86), "el": Vector3(-0.82, 0.0, 0.12),
				"tl": -0.26, "tr": 0.24, "kl": 0.38, "kr": 0.32, "tlz": -0.16, "trz": 0.18,
			})
	return relaxed


func _apply_showcase(delta: float) -> void:
	showcase_time += delta
	var t := showcase_time
	var target := _showcase_target(showcase_name)
	# A little breath and drift keeps the tableau from looking like a statue.
	match showcase_name:
		"character":
			target["torso"] = (target["torso"] as Vector3) + Vector3(sin(t * 1.35) * 0.012, sin(t * 0.7) * 0.02, 0.0)
			target["head"] = (target["head"] as Vector3) + Vector3(sin(t * 0.9 + 0.5) * 0.016, sin(t * 0.55) * 0.03, 0.0)
			target["sr"] = (target["sr"] as Vector3) + Vector3(sin(t * 1.2) * 0.018, 0.0, sin(t * 1.1) * 0.012)
		"weapon":
			target["torso"] = (target["torso"] as Vector3) + Vector3(sin(t * 1.25) * 0.014, 0.0, 0.0)
			target["sr"] = (target["sr"] as Vector3) + Vector3(sin(t * 1.1) * 0.022, 0.0, sin(t * 0.85) * 0.014)
			target["sw"] = (target["sw"] as Vector3) + Vector3(sin(t * 0.9 + 0.4) * 0.028, 0.0, 0.0)
		"gear":
			target["head"] = (target["head"] as Vector3) + Vector3(sin(t * 0.8) * 0.012, sin(t * 0.5) * 0.025, 0.0)
			target["torso"] = (target["torso"] as Vector3) + Vector3(sin(t * 1.15) * 0.012, sin(t * 0.6) * 0.018, 0.0)
			target["sl"] = (target["sl"] as Vector3) + Vector3(sin(t * 1.0) * 0.014, 0.0, 0.0)
		"talents":
			target["sr"] = (target["sr"] as Vector3) + Vector3(sin(t * 2.1) * 0.018, 0.0, 0.0)
			target["sw"] = (target["sw"] as Vector3) + Vector3(sin(t * 1.8 + 0.6) * 0.026, 0.0, 0.0)
			target["torso"] = (target["torso"] as Vector3) + Vector3(sin(t * 1.3) * 0.014, 0.0, 0.0)
	if _show_cur.is_empty():
		_show_cur = _capture_pose()
	var f := 1.0 - exp(-6.2 * delta)
	for k in _show_cur:
		var cv = _show_cur[k]
		var tv = target.get(k, cv)
		if cv is Vector3:
			_show_cur[k] = (cv as Vector3).lerp(tv, f)
		else:
			_show_cur[k] = lerpf(float(cv), float(tv), f)
	_apply_pose(_show_cur)
	if m_blade_glow:
		var glow := 1.5
		if showcase_name == "weapon":
			glow = 2.1 + 0.4 * sin(t * 2.2)
		elif showcase_name == "talents":
			glow = 3.2 + 0.8 * sin(t * 2.6)
		m_blade_glow.emission_energy_multiplier = glow


## Jumps straight into a full sprint stride. Called by the player controller on
## the first frame after a roll is cancelled into a sprint so the run pose
## arrives with the speed instead of blending in afterwards.
func snap_to_sprint() -> void:
	if dodge_time >= 0.0 or attack_step > 0:
		cancel_combat()
	_move = 1.0
	_speed_ratio = 0.95
	_air = 0.0
	roll_root.rotation.x = 0.0
	body.rotation.y = 0.0
	# Lean straight into the sprint instead of easing out of the roll tuck.
	torso.rotation.x = 0.035 + 0.135 * _speed_ratio + 0.035
	torso.rotation.y = 0.0
	torso.rotation.z = 0.0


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


func _apply_pose(p: Dictionary) -> void:
	body.position = Vector3(0.0, -0.95 + float(p["body_y"]), 0.0)
	body.rotation.y = float(p["body_roll"])
	hips.rotation = p["hips"]
	torso.rotation = p["torso"]
	head.rotation = p["head"]
	shoulder_r.rotation = p["sr"]
	elbow_r.rotation = p["er"]
	shoulder_l.rotation = p["sl"]
	elbow_l.rotation = p["el"]
	wield_sword.rotation = p["sw"]
	thigh_l.rotation.x = float(p["tl"])
	thigh_r.rotation.x = float(p["tr"])
	thigh_l.rotation.z = float(p["tlz"])
	thigh_r.rotation.z = float(p["trz"])
	knee_l.rotation.x = float(p["kl"])
	knee_r.rotation.x = float(p["kr"])
	hat.rotation.x = 0.105 - torso.rotation.x * 0.22 - float(p["body_y"]) * 0.3
	hat.rotation.z = -0.055 - float(p["body_roll"]) * 0.025
	if m_blade_glow:
		m_blade_glow.emission_energy_multiplier = 1.5


func _apply_attack_pose(step: int, p: float) -> void:
	var cfg: Dictionary = _attack_cfgs[clampi(step - 1, 0, _attack_cfgs.size() - 1)]
	var w0: float = cfg["w0"]
	var hold_end: float = cfg["hold_end"]
	var strike_end: float = cfg["strike_end"]
	var guard: Dictionary = _guard_pose()
	var wind: Dictionary = cfg["windup"]
	var follow: Dictionary = cfg["follow"]
	var recover: Dictionary = cfg["recover"]
	var pose: Dictionary
	var strike_glow := 0.0
	if p < w0:
		# Snap into the wind-up pose.
		var t: float = 1.0 - pow(1.0 - clampf(p / w0, 0.0, 1.0), 2.2)
		pose = _blend_pose(guard, wind, t)
	elif p < hold_end:
		# Held anticipation, trembling with coiled power.
		pose = wind.duplicate()
		var ht: float = float(step) * 0.55
		var amp: float = 0.012 + 0.008 * float(step)
		pose["torso"] = wind["torso"] + Vector3(sin(attack_time * 34.0 + ht) * amp, 0.0, 0.0)
		pose["sr"] = wind["sr"] + Vector3(sin(attack_time * 41.0 + ht) * amp * 1.4, 0.0, 0.0)
		strike_glow = 0.35
	elif p < strike_end:
		# Explosive strike: accelerating blend into the follow-through.
		var t2: float = clampf((p - hold_end) / maxf(strike_end - hold_end, 0.001), 0.0, 1.0)
		var e: float = t2 * t2
		pose = _blend_pose(wind, follow, e)
		strike_glow = sin(t2 * PI)
	else:
		# Recovery back to guard / into the next chain link.
		var t3: float = clampf((p - strike_end) / maxf(1.0 - strike_end, 0.001), 0.0, 1.0)
		var s: float = t3 * t3 * (3.0 - 2.0 * t3)
		pose = _blend_pose(follow, recover, s)
	_apply_pose(pose)
	if m_blade_glow:
		m_blade_glow.emission_energy_multiplier = 1.5 + strike_glow * (1.2 * float(step))


func _ult_impact_p() -> float:
	return clampf(ult_impact_time / maxf(ult_duration, 0.001), 0.15, 0.86)


## Vesper's Wrath pose timeline: draw the greatsword, lift it high overhead,
## hold the coiled charge trembling with power, then smash it down on the
## impact beat and recover to guard while the blade's glow cools.
func _apply_ultimate_pose(p: float) -> void:
	var g := _guard_pose()
	var ready := _pose(g, {
		"body_y": -0.12, "body_roll": 0.0,
		"hips": Vector3(0.0, 0.22, 0.0), "torso": Vector3(-0.06, 0.38, 0.05),
		"head": Vector3(0.04, -0.34, 0.0),
		"sr": Vector3(-2.05, 0.12, 0.52), "er": Vector3(-0.72, 0.0, 0.0),
		"sw": Vector3(PI - 0.42, 0.0, 0.16),
		"sl": Vector3(-0.62, -0.18, -0.66), "el": Vector3(-1.05, 0.0, 0.12),
		"tl": -0.42, "tr": 0.36, "kl": 0.66, "kr": 0.44, "tlz": -0.16, "trz": 0.18,
	})
	var lift := _pose(g, {
		"body_y": -0.20, "body_roll": 0.0,
		"hips": Vector3(0.0, 0.18, 0.0), "torso": Vector3(-0.34, 0.16, 0.0),
		"head": Vector3(0.26, -0.10, 0.0),
		"sr": Vector3(-3.02, 0.02, 0.30), "er": Vector3(-0.82, 0.0, 0.0),
		"sw": Vector3(PI + 0.12, 0.0, 0.0),
		"sl": Vector3(-2.88, 0.12, 0.36), "el": Vector3(-1.02, 0.0, 0.22),
		"tl": -0.52, "tr": 0.48, "kl": 0.90, "kr": 0.78, "tlz": -0.18, "trz": 0.20,
	})
	var smash := _pose(g, {
		"body_y": -0.40, "body_roll": 0.0,
		"hips": Vector3(0.0, -0.10, 0.0), "torso": Vector3(0.70, -0.14, 0.0),
		"head": Vector3(-0.42, 0.08, 0.0),
		"sr": Vector3(-0.48, 0.0, 0.16), "er": Vector3(-0.12, 0.0, 0.0),
		"sw": Vector3(PI + 0.82, 0.0, 0.0),
		"sl": Vector3(-0.56, 0.22, 0.18), "el": Vector3(-0.38, 0.0, 0.10),
		"tl": -0.88, "tr": 0.64, "kl": 1.24, "kr": 0.46, "tlz": -0.14, "trz": 0.16,
	})
	var impact_p := _ult_impact_p()
	var p_ready := 0.10
	var p_lift := 0.34
	var swing0 := maxf(p_lift, impact_p - 0.055)
	var swing1 := minf(0.95, impact_p + 0.075)
	var hold_end := minf(0.94, swing1 + 0.20)
	var pose: Dictionary
	var glow := 1.5
	if p < p_ready:
		var t := smoothstep(0.0, 1.0, p / p_ready)
		pose = _blend_pose(g, ready, t)
		glow = 1.5 + 0.8 * t
	elif p < p_lift:
		var t := smoothstep(0.0, 1.0, (p - p_ready) / (p_lift - p_ready))
		pose = _blend_pose(ready, lift, t)
		glow = 2.3 + 1.5 * t
	elif p < swing0:
		# Held apex, trembling harder as the strike approaches.
		pose = lift.duplicate()
		var charge := clampf((p - p_lift) / maxf(swing0 - p_lift, 0.001), 0.0, 1.0)
		var amp := 0.014 + 0.010 * charge
		pose["torso"] = lift["torso"] + Vector3(sin(ult_time * 46.0) * amp, 0.0, sin(ult_time * 39.0) * amp * 0.6)
		pose["sr"] = lift["sr"] + Vector3(sin(ult_time * 52.0) * amp * 1.5, 0.0, 0.0)
		pose["head"] = lift["head"] + Vector3(sin(ult_time * 44.0 + 1.0) * amp * 0.7, 0.0, 0.0)
		glow = 3.8 + 1.1 * charge + 0.25 * sin(ult_time * 30.0)
	elif p < swing1:
		var u := clampf((p - swing0) / maxf(swing1 - swing0, 0.001), 0.0, 1.0)
		pose = _blend_pose(lift, smash, u * u)
		glow = 5.0 + 2.0 * sin(u * PI)
	elif p < hold_end:
		pose = smash.duplicate()
		var hu := clampf((p - swing1) / maxf(hold_end - swing1, 0.001), 0.0, 1.0)
		pose["body_y"] = lerpf(float(smash["body_y"]), float(smash["body_y"]) + 0.03, hu)
		glow = lerpf(5.6, 3.2, hu)
	else:
		var u := smoothstep(0.0, 1.0, (p - hold_end) / maxf(1.0 - hold_end, 0.001))
		pose = _blend_pose(smash, g, u)
		glow = lerpf(3.2, 1.5, u)
	_apply_pose(pose)
	if m_blade_glow:
		m_blade_glow.emission_energy_multiplier = glow


## Aim overlay applied on top of the locomotion pose: the left arm extends
## straight ahead (the blood hand pointing along the reticle line), the torso
## turns slightly left-shoulder-forward and the head stays on the target.
func _apply_aim_pose(delta: float) -> void:
	var target_w := 1.0 if aiming else 0.0
	_aim_pose_w = lerpf(_aim_pose_w, target_w, 1.0 - exp(-delta * 12.0))
	if _aim_pose_w <= 0.001:
		return
	var w := _aim_pose_w
	var point_sl := Vector3(-1.50, 0.10, -0.10)
	var point_el := Vector3(-0.07, 0.0, 0.04)
	shoulder_l.rotation = shoulder_l.rotation.lerp(point_sl, w)
	elbow_l.rotation = elbow_l.rotation.lerp(point_el, w)
	torso.rotation.y = lerp_angle(torso.rotation.y, 0.20, w * 0.7)
	head.rotation.y = lerp_angle(head.rotation.y, -0.16, w * 0.7)


## Sidearm overlay applied on top of the locomotion pose: snap the right arm
## up to aim, kick it with recoil on the shot frame, then ease it back down.
func _apply_gun_pose() -> void:
	if gun_shot_time < 0.0 or wield_gun == null:
		return
	var t := gun_shot_time
	var w := smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(gun_shot_duration - 0.16, gun_shot_duration, t))
	if w <= 0.0001:
		return
	var kick := exp(-maxf(t - 0.03, 0.0) * 13.0) * smoothstep(0.0, 0.03, t)
	var aim_sr := Vector3(-1.36 - 0.28 * kick, 0.02, 0.32 - 0.06 * kick)
	var aim_er := Vector3(-0.12 - 0.26 * kick, 0.0, 0.05)
	shoulder_r.rotation.x = lerp_angle(shoulder_r.rotation.x, aim_sr.x, w)
	shoulder_r.rotation.y = lerp_angle(shoulder_r.rotation.y, aim_sr.y, w)
	shoulder_r.rotation.z = lerp_angle(shoulder_r.rotation.z, aim_sr.z, w)
	elbow_r.rotation.x = lerp_angle(elbow_r.rotation.x, aim_er.x, w)
	elbow_r.rotation.y = lerp_angle(elbow_r.rotation.y, aim_er.y, w)
	elbow_r.rotation.z = lerp_angle(elbow_r.rotation.z, aim_er.z, w)
	torso.rotation.y = lerp_angle(torso.rotation.y, -0.20, w * 0.75)
	head.rotation.y = lerp_angle(head.rotation.y, 0.18, w * 0.75)
	wield_gun.rotation.x = -0.16 * kick
	wield_gun.position = Vector3(0.0, -0.015, 0.030 + 0.018 * kick)


func _apply_dodge_pose(q: float) -> void:
	# The tuck ramps in, then unwinds back into the captured stance as the spin
	# completes, so the roll ends upright instead of half-curled.
	var tuck := smoothstep(0.0, 0.16, q) * (1.0 - smoothstep(0.58, 0.82, q))
	var spin := smoothstep(0.02, 0.80, q)
	roll_root.rotation.x = TAU * (-1.0 if dodge_backward else 1.0) * spin
	var b: Dictionary = _dodge_base
	if b.is_empty():
		_capture_dodge_base()
		b = _dodge_base
	var bh: Vector3 = b["hips"]
	hips.rotation = bh.lerp(Vector3(bh.x, 0.0, bh.z), tuck)
	torso.rotation = (b["torso"] as Vector3).lerp(Vector3(0.92, 0.0, 0.0), tuck)
	head.rotation = (b["head"] as Vector3).lerp(Vector3(0.60, 0.0, 0.0), tuck)
	var bsr: Vector3 = b["sr"]
	shoulder_r.rotation = bsr.lerp(Vector3(-1.15, bsr.y, 0.30), tuck)
	var ber: Vector3 = b["er"]
	elbow_r.rotation = ber.lerp(Vector3(-1.75, ber.y, ber.z), tuck)
	var bsl: Vector3 = b["sl"]
	shoulder_l.rotation = bsl.lerp(Vector3(-1.05, bsl.y, -0.30), tuck)
	var bel: Vector3 = b["el"]
	elbow_l.rotation = bel.lerp(Vector3(-1.70, bel.y, bel.z), tuck)
	var btl: Vector3 = b["tl"]
	thigh_l.rotation = btl.lerp(Vector3(-1.55, btl.y, btl.z), tuck)
	var btr: Vector3 = b["tr"]
	thigh_r.rotation = btr.lerp(Vector3(-1.40, btr.y, btr.z), tuck)
	var bkl: Vector3 = b["kl"]
	knee_l.rotation = bkl.lerp(Vector3(2.05, bkl.y, bkl.z), tuck)
	var bkr: Vector3 = b["kr"]
	knee_r.rotation = bkr.lerp(Vector3(1.95, bkr.y, bkr.z), tuck)
	var bhat: Vector3 = b["hat"]
	hat.rotation = bhat.lerp(Vector3(0.105 + 0.15 * sin(q * PI), bhat.y, bhat.z), tuck)


func _animate_cloth(delta: float, billow_base: float) -> void:
	var t := _t
	for entry in skirt_panels:
		var node: Node3D = entry["node"]
		var phase: float = entry["phase"]
		var is_ribbon: bool = entry.get("ribbon", false)
		var flutter_speed := 3.6 if is_ribbon else 2.2
		var flutter := sin(t * flutter_speed + phase) * (0.045 if is_ribbon else 0.024) + sin(_phase * 2.0 + phase) * (0.075 if is_ribbon else 0.055) * _move
		var wind := sin(t * (4.6 if is_ribbon else 2.8) + phase * 1.7) * (0.045 if is_ribbon else 0.02)
		node.rotation.x = entry["base_x"] * (1.0 - _move * 0.15) + billow_base * entry["billow"] + flutter + wind
		node.rotation.z = entry["base_z"] + sin(_phase + phase) * 0.045 * _move + sin(t * (2.9 if is_ribbon else 1.6) + phase) * (0.06 if is_ribbon else 0.025)
		if is_ribbon:
			node.rotation.y = node.rotation.y + sin(t * 3.2 + phase) * 0.10 * delta * 10.0


## Called every physics tick by the player controller.
func animate(delta: float, speed: float, on_floor: bool, vertical_velocity: float, sprinting: bool) -> void:
	_t += delta
	if on_floor and not _was_on_floor:
		_land_kick = 1.0
	_was_on_floor = on_floor
	_land_kick = move_toward(_land_kick, 0.0, delta * 5.5)
	if gun_shot_time >= 0.0:
		gun_shot_time += delta
		if gun_shot_time >= gun_shot_duration:
			cancel_gun_shot()

	# ---- Combat states override locomotion (timeline advanced here) ---------
	if cutscene_name != "":
		_move = move_toward(_move, 0.0, delta * 8.0)
		_air = move_toward(_air, 0.0, delta * 7.0)
		_speed_ratio = lerpf(_speed_ratio, 0.0, 1.0 - exp(-delta * 8.0))
		_apply_cutscene(delta)
		_animate_cloth(delta, 0.14 + 0.04 * sin(_t * 2.2))
		return
	if showcase_name != "":
		_move = move_toward(_move, 0.0, delta * 8.0)
		_air = move_toward(_air, 0.0, delta * 7.0)
		_speed_ratio = lerpf(_speed_ratio, 0.0, 1.0 - exp(-delta * 8.0))
		_apply_showcase(delta)
		var billow := 0.12 + 0.035 * sin(_t * 1.6)
		if showcase_name == "gear":
			billow = 0.36 + 0.08 * sin(_t * 1.1)
			body.rotation.y = 0.02 * sin(_t * 0.55)
		elif showcase_name == "weapon":
			billow = 0.18 + 0.05 * sin(_t * 1.4)
		elif showcase_name == "talents":
			billow = 0.28 + 0.07 * sin(_t * 1.9)
		_animate_cloth(delta, billow)
		return
	if ult_active:
		ult_time += delta
		_move = move_toward(_move, 0.0, delta * 8.0)
		_air = move_toward(_air, 0.0, delta * 7.0)
		_speed_ratio = lerpf(_speed_ratio, 0.0, 1.0 - exp(-delta * 8.0))
		var up := clampf(ult_time / maxf(ult_duration, 0.001), 0.0, 1.0)
		_apply_ultimate_pose(up)
		var impact_p := _ult_impact_p()
		var billow := 0.42 + 0.10 * sin(_t * 5.0)
		if up >= impact_p and up < impact_p + 0.22:
			billow = 1.30
		elif up >= impact_p + 0.22:
			billow = lerpf(1.30, 0.20, clampf((up - impact_p - 0.22) / 0.30, 0.0, 1.0))
		_animate_cloth(delta, billow)
		return
	if dodge_time >= 0.0:
		dodge_time += delta
		var q := clampf(dodge_time / maxf(dodge_duration, 0.001), 0.0, 1.0)
		_move = move_toward(_move, 0.0, delta * 8.0)
		_air = move_toward(_air, 0.0, delta * 7.0)
		_speed_ratio = lerpf(_speed_ratio, 0.0, 1.0 - exp(-delta * 8.0))
		_apply_dodge_pose(q)
		_animate_cloth(delta, 1.05)
		return
	if attack_step > 0:
		attack_time += delta
		var p := clampf(attack_time / maxf(attack_duration, 0.001), 0.0, 1.0)
		_move = move_toward(_move, 0.0, delta * 7.0)
		_air = move_toward(_air, 0.0, delta * 7.0)
		_speed_ratio = lerpf(_speed_ratio, 0.0, 1.0 - exp(-delta * 8.0))
		_apply_attack_pose(attack_step, p)
		_animate_cloth(delta, 0.26 + 0.13 * float(attack_step))
		return

	var moving := speed > 0.25
	_move = move_toward(_move, 1.0 if moving else 0.0, delta * 5.5)
	_air = move_toward(_air, 0.0 if on_floor else 1.0, delta * 7.0)
	var target_ratio := clampf(speed / 6.2, 0.0, 1.0)
	_speed_ratio = lerpf(_speed_ratio, target_ratio, 1.0 - exp(-delta * 6.0))
	var sr := _speed_ratio
	if moving and on_floor:
		_phase += delta * (4.3 + speed * 1.45 + (0.35 if sprinting else 0.0))
		# Each half-cycle of the stride is one footfall: emit on every PI crossing.
		var step_now := int(floor(_phase / PI))
		if step_now != _step_count:
			_step_count = step_now
			footstep.emit(global_position, sprinting)

	var leg_amp := (0.50 + 0.30 * sr) * _move
	var knee_amp := (0.85 + 0.42 * sr) * _move
	var arm_amp := (0.40 + 0.42 * sr) * _move
	var sp := sin(_phase)
	var cp := cos(_phase)
	var t := _t

	# ---- Legs -------------------------------------------------------------
	var tl := -sp * leg_amp
	var tr := sp * leg_amp
	var kl := maxf(0.0, cos(_phase - 0.35)) * knee_amp + 0.045
	var kr := maxf(0.0, -cos(_phase + 0.35)) * knee_amp + 0.045
	# Air pose (one knee drawn up, the other trailing).
	tl = lerpf(tl, -0.48, _air)
	tr = lerpf(tr, 0.26, _air)
	kl = lerpf(kl, 0.92 + clampf(-vertical_velocity * 0.04, -0.2, 0.3), _air)
	kr = lerpf(kr, 0.48, _air)
	# Landing squash.
	tl += _land_kick * 0.18
	tr += _land_kick * 0.18
	kl += _land_kick * 0.50
	kr += _land_kick * 0.50
	thigh_l.rotation.x = tl
	thigh_r.rotation.x = tr
	thigh_l.rotation.z = -0.035
	thigh_r.rotation.z = 0.035
	knee_l.rotation.x = kl
	knee_r.rotation.x = kr

	# ---- Body bob, hips and torso ------------------------------------------
	var bob := (-absf(cp) * 0.032 * (0.55 + 0.45 * sr)) * _move * (1.0 - _air)
	var breath := sin(t * 1.65) * 0.006 * (1.0 - _move * 0.7)
	var land_dip := -_land_kick * 0.075
	body.position = Vector3(0, -0.95 + bob + breath + land_dip, 0)
	hips.rotation.y = sp * 0.085 * _move * (1.0 - _air)
	hips.rotation.z = cp * 0.030 * _move
	hips.rotation.x = 0.0

	var torso_lean := (0.035 + 0.135 * sr + (0.035 if sprinting else 0.0)) * _move + _air * 0.05 + _land_kick * 0.12
	torso.rotation.x = lerpf(torso.rotation.x, torso_lean + sin(t * 1.3) * 0.008, 1.0 - exp(-delta * 10.0))
	torso.rotation.y = -sp * 0.11 * _move * (1.0 - _air) + sin(t * 0.43) * 0.025 * (1.0 - _move)
	torso.rotation.z = -cp * 0.022 * _move
	torso.position.y = 0.07 + 0.006 * sin(t * 1.65) * (1.0 - _move * 0.5)

	# ---- Head / hat ---------------------------------------------------------
	var look_yaw := sin(t * 0.47) * 0.14 * (1.0 - _move) + sin(t * 0.21 + 1.0) * 0.05
	head.rotation.y = look_yaw + sp * 0.04 * _move
	head.rotation.x = -torso_lean * 0.55 + sin(t * 1.1 + 0.6) * 0.012
	head.rotation.z = sin(t * 0.36 + 1.5) * 0.025 * (1.0 - _move)
	hat.rotation.x = 0.105 + sin(t * 1.35 + 0.4) * 0.008 - _land_kick * 0.05 + _air * clampf(-vertical_velocity * 0.012, -0.04, 0.06)
	hat.rotation.z = -0.055 + sin(t * 0.9) * 0.010

	# ---- Arms ---------------------------------------------------------------
	var sl := sp * arm_amp
	var sr_arm := -sp * arm_amp
	# Idle relaxed arms with a tiny outward spring; air pose spreads them for balance.
	sl = lerpf(sl, -0.55, _air)
	sr_arm = lerpf(sr_arm, -0.35, _air)
	var out_angle := 0.095 + 0.20 * _air + 0.08 * sr + sin(t * 1.2) * 0.012 * (1.0 - _move)
	shoulder_l.rotation.x = sl - _land_kick * 0.28 + 0.05 * _move
	shoulder_r.rotation.x = sr_arm - _land_kick * 0.28 + 0.05 * _move
	shoulder_l.rotation.z = -out_angle
	shoulder_r.rotation.z = out_angle
	# Elbows bend more when the arm swings forward and while airborne.
	var el := -(0.24 + 0.28 * sr + maxf(0.0, -sp) * 0.55 * _move * (0.6 + 0.5 * sr)) - _air * 0.55 - _land_kick * 0.2
	var er := -(0.24 + 0.28 * sr + maxf(0.0, sp) * 0.55 * _move * (0.6 + 0.5 * sr)) - _air * 0.50 - _land_kick * 0.2
	elbow_l.rotation.x = clampf(el, -1.7, 0.1)
	elbow_r.rotation.x = clampf(er, -1.7, 0.1)
	elbow_l.rotation.z = 0.06
	elbow_r.rotation.z = -0.06
	_apply_aim_pose(delta)
	_apply_gun_pose()

	# ---- Coat tails, mantle and scarf ribbons -------------------------------
	var billow_base := _move * (0.12 + 0.52 * sr) + _air * (0.24 + 0.05 * clampf(-vertical_velocity, -4.0, 6.0)) + _land_kick * 0.22
	_animate_cloth(delta, billow_base)
