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

var _bar_width := BAR_WIDTH
var _bar_height := BAR_HEIGHT
var _break_height := BREAK_HEIGHT
var _mesh := ArrayMesh.new()
var _bar_mesh: MeshInstance3D
var _ratio := 1.0
var _break_ratio := 0.0
var _bar_visible := true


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
	_rebuild_mesh()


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
