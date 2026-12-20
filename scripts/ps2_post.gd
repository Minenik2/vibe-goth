class_name PS2Post
extends CanvasLayer
## Full-screen PS2-style presentation: a low-resolution pixel grid plus colour
## posterization and 4x4 ordered dithering. The layer sits below the HUD (layer
## 10) so the world gets the 2001-console look while the UI stays readable.
##
## F2 toggles the effect for comparison; the tuning constants below are the
## knobs for the look (resolution, colour levels, dither, contrast).

const VIRTUAL_HEIGHT := 270.0   # 480x270 at 16:9 — chunky but readable
const COLOR_LEVELS := 18.0      # posterization steps per channel
const DITHER_STRENGTH := 0.55
const CONTRAST := 1.05
const SATURATION := 1.04

var rect: ColorRect
var material: ShaderMaterial
var effect_enabled := true


func _ready() -> void:
	layer = 5
	rect = ColorRect.new()
	rect.name = "PostRect"
	rect.color = Color.WHITE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/ps2.gdshader")
	material.set_shader_parameter("virtual_height", VIRTUAL_HEIGHT)
	material.set_shader_parameter("color_levels", COLOR_LEVELS)
	material.set_shader_parameter("dither_strength", DITHER_STRENGTH)
	material.set_shader_parameter("contrast", CONTRAST)
	material.set_shader_parameter("saturation", SATURATION)
	rect.material = material
	add_child(rect)


func set_effect_enabled(on: bool) -> void:
	effect_enabled = on
	if is_instance_valid(rect):
		rect.visible = on


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_F2:
			set_effect_enabled(not effect_enabled)
