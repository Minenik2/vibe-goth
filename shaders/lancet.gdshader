shader_type spatial;
render_mode unshaded, cull_back;

uniform vec3 color_a : source_color = vec3(0.95, 0.42, 0.12);
uniform vec3 color_b : source_color = vec3(0.95, 0.12, 0.10);
uniform vec3 color_c : source_color = vec3(0.35, 0.22, 0.75);
uniform float energy = 1.8;
uniform float dim = 1.0;
uniform float panes = 3.0;
uniform float bands = 7.0;
uniform float wake = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 grid = vec2(uv.x * panes, uv.y * bands + floor(uv.x * panes) * 0.5);
	vec2 id = floor(grid);
	vec2 f = fract(grid);
	float edge = smoothstep(0.0, 0.055, f.x) * smoothstep(0.0, 0.055, 1.0 - f.x) * smoothstep(0.0, 0.075, f.y) * smoothstep(0.0, 0.075, 1.0 - f.y);
	float rnd = hash21(id + floor(uv * vec2(panes, bands)) * 0.0 + 5.0);
	vec3 col = mix(color_a, color_b, smoothstep(0.25, 0.75, rnd));
	col = mix(col, color_c, smoothstep(0.72, 0.95, rnd) * 0.8);
	// A warm glow pooled near the bottom of each lancet.
	col *= 0.70 + 0.55 * (1.0 - uv.y) + 0.25 * hash21(id + 2.0);
	float lead = mix(0.025, 1.0, edge);
	// Slow breathing light, plus extra flare when the chapel wakes.
	float flick = 0.88 + 0.08 * sin(TIME * 1.25 + uv.y * 9.0 + uv.x * 4.0);
	ALBEDO = col * lead * energy * dim * flick * (1.0 + wake * 1.1);
}
