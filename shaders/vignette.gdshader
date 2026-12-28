shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.2) = 0.62;
uniform float radius : hint_range(0.2, 1.2) = 0.78;
uniform float grain : hint_range(0.0, 0.2) = 0.035;
uniform vec3 tint : source_color = vec3(0.02, 0.0, 0.035);
uniform float damage_flash = 0.0;
uniform float break_flash = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec2 q = uv - 0.5;
	q.x *= 1.25;
	float d = length(q);
	float vig = smoothstep(radius * 0.52, radius, d) * strength;
	// Soft bottom gradient for HUD readability.
	float bottom = smoothstep(0.55, 1.0, uv.y) * 0.34;
	float top = smoothstep(0.35, 0.0, uv.y) * 0.22;
	float a = clamp(vig + bottom + top, 0.0, 0.92);
	// Faint film grain.
	float g = (hash(floor(uv * vec2(1280.0, 720.0)) + floor(TIME * 24.0)) - 0.5) * grain;
	vec3 col = tint + vec3(g) + vec3(0.32, 0.0, 0.025) * damage_flash;
	// Break surge: a white-gold flash that blooms from the screen edges and
	// briefly washes the whole frame when an enemy's stun meter fills.
	float bf = clamp(break_flash, 0.0, 1.5);
	float bf_edge = smoothstep(radius * 0.30, radius * 1.05, d);
	col += vec3(1.0, 0.86, 0.58) * bf * (0.22 + bf_edge * 1.35);
	a = clamp(a + bf * (0.13 + bf_edge * 0.27), 0.0, 0.97);
	COLOR = vec4(col, clamp(a + abs(g) * 0.7, 0.0, 0.98));
}
