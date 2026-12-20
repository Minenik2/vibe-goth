shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

uniform vec3 base_color : source_color = vec3(0.9, 0.06, 0.15);
uniform vec3 core_color : source_color = vec3(1.0, 0.62, 0.38);
uniform float energy = 2.4;
uniform float pulse_speed = 2.2;
uniform float collected = 0.0;

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float pulse = 0.82 + 0.18 * sin(TIME * pulse_speed);
	float bands = 0.72 + 0.28 * sin(VERTEX.y * 38.0 + TIME * 3.0);
	vec3 col = mix(base_color, core_color, clamp(fres * 0.8 + 0.18 * bands, 0.0, 1.0));
	col *= energy * pulse * bands;
	ALBEDO = col;
	EMISSION = col * 0.35;
	ALPHA = clamp((0.68 + fres * 0.32) * (1.0 - collected), 0.0, 1.0);
}
