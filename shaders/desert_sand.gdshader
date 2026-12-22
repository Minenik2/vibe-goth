shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Pale wind-rippled sand for the desert chapter. Ivory crests, tan bodies and
// cool grey-brown troughs, with fine ripple lines combed across the dunes.

uniform vec3 sand_light : source_color = vec3(0.86, 0.80, 0.68);
uniform vec3 sand_mid : source_color = vec3(0.70, 0.62, 0.48);
uniform vec3 sand_trough : source_color = vec3(0.47, 0.40, 0.31);
uniform vec3 sand_cool : source_color = vec3(0.52, 0.55, 0.52);
uniform float ripple_scale = 1.0;

varying vec3 wpos;
varying vec3 wnrm;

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
		p = p * 2.03 + vec2(11.3, 5.9);
		a *= 0.5;
	}
	return v;
}

float noise3(vec2 p) {
	return mix(noise2(p), noise2(p * 2.07 + vec2(4.1, 9.3)), 0.5);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 wp = wpos.xz;
	float big = fbm(wp * 0.055 + vec2(3.0, 11.0));
	float med = fbm(wp * 0.21 + vec2(19.0, 2.0));
	float fine = noise2(wp * 1.6);

	// Wind-combed ripples: bands drift across the dunes with a slow warp.
	float warp = fbm(wp * 0.085 + vec2(7.0, 4.0)) * 7.0 + med * 2.2;
	float ripple = sin((wp.x * 0.82 + wp.y * 1.25) * 2.6 * ripple_scale + warp);
	float crest = smoothstep(0.15, 0.95, ripple * 0.5 + 0.5);
	float ripple_fine = sin((wp.x * 0.35 + wp.y * 0.95) * 8.5 * ripple_scale + warp * 2.3 + fine * 1.5) * 0.5 + 0.5;

	vec3 col = mix(sand_trough, sand_mid, smoothstep(0.22, 0.68, big * 0.65 + med * 0.35));
	col = mix(col, sand_light, crest * 0.5 + smoothstep(0.55, 0.86, med * 0.5 + fine * 0.5) * 0.42);
	col *= 0.90 + 0.14 * ripple_fine;

	// Steep slip faces read darker and cooler; crests stay sun-bleached.
	float steep = smoothstep(0.10, 0.42, length(wnrm.xz));
	col = mix(col, sand_cool * 0.72, steep * 0.55);
	float high = smoothstep(0.5, 3.2, wpos.y);
	col = mix(col, sand_light * 1.04, high * 0.22);

	// Fine grain sparkle.
	col *= 0.94 + 0.10 * fine;

	ALBEDO = col;
	ROUGHNESS = mix(0.93, 0.78, crest * 0.5);
	METALLIC = 0.0;
	SPECULAR = 0.22;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = vec3(0.34, 0.40, 0.38) * fres * 0.045;
}
