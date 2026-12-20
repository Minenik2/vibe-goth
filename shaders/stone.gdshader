shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 stone_color : source_color = vec3(0.23, 0.225, 0.27);
uniform vec3 stone_color_dark : source_color = vec3(0.085, 0.08, 0.115);
uniform vec3 moss_color : source_color = vec3(0.12, 0.15, 0.10);
uniform vec3 rim_tint : source_color = vec3(0.36, 0.28, 0.48);
uniform float pattern_scale = 0.35;
uniform float roughness_base : hint_range(0.0, 1.0) = 0.88;
uniform float moss_amount : hint_range(0.0, 1.0) = 0.55;
uniform float block_lines : hint_range(0.0, 1.0) = 0.45;
uniform float emission_boost = 0.0;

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
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p = p * 2.07 + vec2(13.7, 7.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Triplanar-ish sampling so stretched boxes never show stretched noise.
	vec3 an = abs(wnrm);
	vec2 uv;
	if (an.y > 0.65) {
		uv = wpos.xz;
	} else if (an.x > an.z) {
		uv = vec2(wpos.z, wpos.y);
	} else {
		uv = vec2(wpos.x, wpos.y);
	}
	vec2 p = uv * pattern_scale;

	float grime = fbm(p * 2.0 + vec2(3.0, 8.0));
	float fine = noise2(uv * 3.7);
	float streaks = fbm(vec2(uv.x * 2.8, uv.y * 0.35));
	float weather = smoothstep(0.30, 0.72, grime * 0.7 + fine * 0.3);

	// Dressed stone courses.
	vec2 course = vec2(uv.x * 0.82, uv.y * 1.35);
	vec2 cid = floor(course);
	course.x += mod(cid.y, 2.0) * 0.5;
	vec2 cf = fract(course);
	float mortar = smoothstep(0.0, 0.045, cf.x) * smoothstep(0.0, 0.06, cf.y) * smoothstep(0.0, 0.045, 1.0 - cf.x) * smoothstep(0.0, 0.06, 1.0 - cf.y);
	mortar = mix(1.0, mortar, block_lines);
	float block_tint = 0.86 + 0.24 * hash21(cid);

	vec3 base = mix(stone_color_dark, stone_color, weather) * block_tint;
	base *= mix(0.42, 1.0, mortar);

	// Lichen / moss creeps down from upward facing ledges.
	float ledge = smoothstep(0.25, 0.9, wnrm.y);
	float moss = smoothstep(0.45, 0.78, streaks * 0.75 + grime * 0.5) * (0.35 + 0.65 * ledge) * moss_amount;
	base = mix(base, moss_color, clamp(moss, 0.0, 1.0) * 0.75);

	// Damp darkening near the ground and drips.
	float height_fade = smoothstep(0.0, 2.2, wpos.y);
	base *= mix(0.62, 1.0, height_fade);
	base *= 0.82 + 0.36 * streaks;

	ALBEDO = base * (1.0 + emission_boost);
	ROUGHNESS = clamp(roughness_base + (grime - 0.5) * 0.25, 0.25, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.28;
	// Faint cool rim so silhouettes read against the night.
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = rim_tint * fres * 0.055 + base * emission_boost * 0.6;
}
