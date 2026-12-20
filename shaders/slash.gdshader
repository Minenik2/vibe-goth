shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Sword-slash crescent. UV.x runs along the swing trail (0 = leading blade
// edge, 1 = fading tail) and UV.y runs across the crescent (0 = inner ghost
// edge, 1 = bright cutting rim).
uniform vec4 tint : source_color = vec4(0.70, 0.80, 1.0, 1.0);
uniform float fade = 1.0;
uniform float energy = 1.9;

void fragment() {
	float rim = smoothstep(0.0, 0.60, UV.y);
	rim = rim * rim;
	float core = smoothstep(0.74, 1.0, UV.y);
	float head = smoothstep(0.0, 0.06, UV.x);
	float tail = 1.0 - smoothstep(0.22, 1.0, UV.x);
	float a = (rim * 0.80 + core * 0.55) * head * tail * fade;
	ALBEDO = tint.rgb * energy * (0.5 + core * 1.0);
	ALPHA = clamp(a * tint.a, 0.0, 1.0);
}
