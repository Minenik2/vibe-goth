shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.015, 0.03, 0.045);
uniform vec3 shallow_color : source_color = vec3(0.055, 0.045, 0.085);
uniform vec3 glint_color : source_color = vec3(0.75, 0.30, 0.20);
uniform vec3 sky_reflect : source_color = vec3(0.18, 0.10, 0.24);
uniform float wave_speed = 0.35;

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
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p = p * 2.05 + vec2(7.3, 2.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	VERTEX.y += sin(VERTEX.x * 0.9 + TIME * 0.8) * 0.025 + cos(VERTEX.z * 1.3 + TIME * 0.6) * 0.02;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME * wave_speed;
	float w1 = fbm(p * 0.7 + vec2(t * 0.6, t * 0.4));
	float w2 = fbm(p * 1.9 - vec2(t * 0.5, t * 0.2) + 5.0);
	float ripple = w1 * 0.65 + w2 * 0.35;
	vec3 col = mix(deep_color, shallow_color, smoothstep(0.3, 0.75, ripple));

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col = mix(col, sky_reflect, fres * 0.65);

	// Cold moon-sheen on ripple crests.
	float glint = smoothstep(0.60, 0.78, ripple) * smoothstep(0.52, 0.70, w2);
	vec3 emit = sky_reflect * (0.25 + 0.55 * fres) + glint_color * glint * 0.75;
	// Faint red glimmer reflected from the cathedral windows near the centre.
	float center_glow = exp(-abs(p.x) * 0.09) * exp(-pow((p.y + 29.0) * 0.22, 2.0));
	emit += vec3(0.75, 0.13, 0.09) * center_glow * (0.35 + glint * 1.4);

	ALBEDO = col;
	EMISSION = emit;
	ROUGHNESS = 0.10 + ripple * 0.14;
	METALLIC = 0.55;
	SPECULAR = 0.85;
}
