class_name EnemyWorldBar
extends Node3D
## Camera-facing vitality bar drawn directly above a non-boss enemy's 3D model,
## with a white break meter directly under the crimson HP bar. Built as one
## vertex-coloured, unshaded billboard mesh so the dark frame, troughs and
## fills always draw in that order inside a single surface. (Separate coplanar
## translucent quads could tie in the transparent sort and let the dark frame
## draw over the fill, making the whole bar look black.)

const BAR_WIDTH := 1.14
const BAR_HEIGHT := 0.10
const BREAK_HEIGHT := 0.055
const BREAK_GAP := 0.05
const BORDER_W := 0.07
const BORDER_H := 0.055
const BREAK_BORDER_W := 0.05
const BREAK_BORDER_H := 0.04
const FILL_PAD_Y := 0.026
const BREAK_FILL_PAD_Y := 0.014
const BORDER_COLOR := Color(0.015, 0.012, 0.018, 0.96)
const TROUGH_COLOR := Color(0.075, 0.052, 0.062, 0.94)
const FILL_COLOR := Color(0.86, 0.14, 0.12, 1.0)
const BREAK_TROUGH_COLOR := Color(0.055, 0.05, 0.06, 0.94)
const BREAK_FILL_COLOR := Color(0.97, 0.96, 0.92, 1.0)
const BREAK_FLASH_COLOR := Color(1.0, 0.92, 0.68, 1.0)

var _bar_width := BAR_WIDTH
var _bar_height := BAR_HEIGHT
var _break_height := BREAK_HEIGHT
var _mesh := ArrayMesh.new()
var _bar_mesh: MeshInstance3D
var _ratio := 1.0
var _break_ratio := 0.0
var _bar_visible := true
var _break_fx: Node3D
var _break_glow: MeshInstance3D
var _break_glow_mat: StandardMaterial3D
var _break_sparks: CPUParticles3D
var _break_flash_time := 0.0
var _break_tween: Tween
## Instrumentation for the break-impact tests.
var break_flash_count := 0


func _init(width: float = BAR_WIDTH, height: float = BAR_HEIGHT) -> void:
	_bar_width = maxf(width, 0.05)
	_bar_height = maxf(height, 0.02)
	name = "WorldHealthBar"
	_build()


func _make_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = true
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 2
	m.disable_receive_shadows = true
	return m


func _build() -> void:
	_bar_mesh = MeshInstance3D.new()
	_bar_mesh.name = "BarMesh"
	_bar_mesh.mesh = _mesh
	_bar_mesh.material_override = _make_mat()
	_bar_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_bar_mesh)
	_build_break_flash()
	_rebuild_mesh()


func _break_bar_center_y() -> float:
	var total_h := _bar_height + BREAK_GAP + _break_height
	return -total_h * 0.5 + _break_height * 0.5


## Full-bar impact flare laid over the white break meter: a glowing gold slash
## that snaps and fades while sparks fly off. Kept separate from BarMesh so the
## meter's real fill ratio still resets to zero the instant the enemy breaks.
func _build_break_flash() -> void:
	_break_fx = Node3D.new()
	_break_fx.name = "BreakFlash"
	_break_fx.position = Vector3(0.0, _break_bar_center_y(), 0.01)
	_break_fx.visible = false
	add_child(_break_fx)
	_break_glow_mat = _make_flash_mat()
	var quad := QuadMesh.new()
	quad.size = Vector2(_bar_width + BREAK_BORDER_W, _break_height * 2.0)
	_break_glow = MeshInstance3D.new()
	_break_glow.name = "BreakGlow"
	_break_glow.mesh = quad
	_break_glow.material_override = _break_glow_mat
	_break_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_break_fx.add_child(_break_glow)
	_break_sparks = CPUParticles3D.new()
	_break_sparks.name = "BreakSparks"
	var spark_quad := QuadMesh.new()
	spark_quad.size = Vector2(0.075, 0.075)
	_break_sparks.mesh = spark_quad
	_break_sparks.material_override = CombatFX._particle_material()
	_break_sparks.color = BREAK_FLASH_COLOR
	_break_sparks.one_shot = true
	_break_sparks.emitting = false
	_break_sparks.amount = 18
	_break_sparks.lifetime = 0.46
	_break_sparks.explosiveness = 0.96
	_break_sparks.randomness = 0.55
	_break_sparks.local_coords = false
	_break_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_break_sparks.emission_box_extents = Vector3(_bar_width * 0.5, 0.02, 0.02)
	_break_sparks.direction = Vector3.UP
	_break_sparks.spread = 82.0
	_break_sparks.gravity = Vector3(0.0, -4.5, 0.0)
	_break_sparks.initial_velocity_min = 1.3
	_break_sparks.initial_velocity_max = 3.8
	_break_sparks.damping_min = 0.8
	_break_sparks.damping_max = 1.8
	_break_sparks.scale_amount_min = 0.45
	_break_sparks.scale_amount_max = 1.15
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.4, 0.75))
	curve.add_point(Vector2(1.0, 0.05))
	_break_sparks.scale_amount_curve = curve
	_break_fx.add_child(_break_sparks)


func _make_flash_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = Color(BREAK_FLASH_COLOR.r, BREAK_FLASH_COLOR.g, BREAK_FLASH_COLOR.b, 0.0)
	m.albedo_texture = CombatFX._soft_texture()
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.no_depth_test = true
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 3
	return m


## Flashes a full-width golden slash and sparks over the break meter at the
## instant an enemy breaks. Purely visual: the bar's own ratio stays at zero.
func play_break_flash() -> void:
	break_flash_count += 1
	_break_flash_time = 0.5
	if _break_fx == null:
		return
	if _break_tween and _break_tween.is_valid():
		_break_tween.kill()
	_break_fx.visible = true
	_break_fx.scale = Vector3.ONE
	_break_glow.scale = Vector3(0.82, 0.9, 1.0)
	_break_glow_mat.albedo_color = BREAK_FLASH_COLOR
	if _break_sparks != null:
		_break_sparks.restart()
		_break_sparks.emitting = true
	_break_tween = _break_fx.create_tween().set_parallel(true)
	_break_tween.tween_property(_break_glow, "scale", Vector3(1.34, 3.8, 1.0), 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_break_tween.tween_property(_break_glow_mat, "albedo_color", Color(BREAK_FLASH_COLOR.r, BREAK_FLASH_COLOR.g, BREAK_FLASH_COLOR.b, 0.0), 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func is_break_flashing() -> bool:
	return _break_flash_time > 0.0


## Cuts a running break flare short (reset / death / burial).
func cancel_break_flash() -> void:
	_break_flash_time = 0.0
	if _break_tween and _break_tween.is_valid():
		_break_tween.kill()
	if _break_fx != null:
		_break_fx.visible = false
	if _break_sparks != null:
		_break_sparks.emitting = false
	if _break_glow_mat != null:
		_break_glow_mat.albedo_color = Color(BREAK_FLASH_COLOR.r, BREAK_FLASH_COLOR.g, BREAK_FLASH_COLOR.b, 0.0)


func _process(delta: float) -> void:
	if _break_flash_time > 0.0:
		_break_flash_time = maxf(0.0, _break_flash_time - delta)
		if _break_flash_time <= 0.0 and _break_fx != null:
			_break_fx.visible = false


func _rebuild_mesh() -> void:
	if _bar_mesh == null:
		return
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	# Frame, ink-black trough, then the crimson fill anchored to the left,
	# with the white break meter stacked directly underneath.
	# All rects share one surface, so their draw order can never re-sort.
	var total_h := _bar_height + BREAK_GAP + _break_height
	var hp_cy := total_h * 0.5 - _bar_height * 0.5
	var break_cy := -total_h * 0.5 + _break_height * 0.5
	var bw := _bar_width + BORDER_W
	var bh := _bar_height + BORDER_H
	var rects: Array = [
		[-bw * 0.5, hp_cy - bh * 0.5, bw * 0.5, hp_cy + bh * 0.5, BORDER_COLOR],
		[-_bar_width * 0.5, hp_cy - _bar_height * 0.5, _bar_width * 0.5, hp_cy + _bar_height * 0.5, TROUGH_COLOR],
	]
	if _ratio > 0.001:
		var fill_w := maxf(_bar_width * _ratio, 0.0001)
		var fill_h := maxf(_bar_height - FILL_PAD_Y, 0.01)
		var fx0 := -_bar_width * 0.5
		rects.append([fx0, hp_cy - fill_h * 0.5, fx0 + fill_w, hp_cy + fill_h * 0.5, FILL_COLOR])
	var bbw := _bar_width + BREAK_BORDER_W
	var bbh := _break_height + BREAK_BORDER_H
	rects.append([-bbw * 0.5, break_cy - bbh * 0.5, bbw * 0.5, break_cy + bbh * 0.5, BORDER_COLOR])
	rects.append([-_bar_width * 0.5, break_cy - _break_height * 0.5, _bar_width * 0.5, break_cy + _break_height * 0.5, BREAK_TROUGH_COLOR])
	if _break_ratio > 0.001:
		var bfill_w := maxf(_bar_width * _break_ratio, 0.0001)
		var bfill_h := maxf(_break_height - BREAK_FILL_PAD_Y, 0.01)
		var bfx0 := -_bar_width * 0.5
		rects.append([bfx0, break_cy - bfill_h * 0.5, bfx0 + bfill_w, break_cy + bfill_h * 0.5, BREAK_FILL_COLOR])
	for r in rects:
		var base := verts.size()
		verts.append(Vector3(r[0], r[1], 0.0))
		verts.append(Vector3(r[2], r[1], 0.0))
		verts.append(Vector3(r[2], r[3], 0.0))
		verts.append(Vector3(r[0], r[3], 0.0))
		for i in range(4):
			normals.append(Vector3(0.0, 0.0, 1.0))
			colors.append(r[4])
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)
		indices.append(base)
		indices.append(base + 2)
		indices.append(base + 3)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## Sets HP fill 0..1 while keeping the bar anchored at its left edge.
func set_ratio(ratio: float) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	if absf(clamped - _ratio) < 0.0005:
		return
	_ratio = clamped
	_rebuild_mesh()


func get_ratio() -> float:
	return _ratio


## Sets the white break meter fill 0..1 under the HP bar.
func set_break_ratio(ratio: float) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	if absf(clamped - _break_ratio) < 0.0005:
		return
	_break_ratio = clamped
	_rebuild_mesh()


func get_break_ratio() -> float:
	return _break_ratio


## Hides or shows the bar (dead, buried or boss enemies hide it).
func set_bar_visible(show_bar: bool) -> void:
	_bar_visible = show_bar
	if visible != show_bar:
		visible = show_bar


func is_bar_visible() -> bool:
	return _bar_visible and visible
