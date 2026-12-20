shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 mist_color : source_color = vec4(0.42, 0.34, 0.55, 0.20);
uniform float density = 0.26;
uniform float speed = 0.035;
uniform float scale = 0.07;
uniform float edge_softness = 0.34;

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise2(p);
		p = p * 2.04 + vec2(4.1, 8.7);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV is local quad UV; radial edge fade keeps planes from showing their borders.
	vec2 c = UV * 2.0 - 1.0;
	float edge = 1.0 - smoothstep(1.0 - edge_softness, 1.0, length(c));
	vec2 p = wpos.xz * scale + vec2(TIME * speed, TIME * speed * 0.45);
	float n = fbm(p + vec2(0.0, TIME * speed * 0.3));
	float n2 = fbm(p * 2.3 - vec2(TIME * speed * 1.2, 0.0));
	float wisps = smoothstep(0.42, 0.80, n * 0.75 + n2 * 0.40);
	float a = edge * (0.25 + 0.75 * wisps) * density;
	ALBEDO = mist_color.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
