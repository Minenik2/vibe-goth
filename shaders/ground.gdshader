shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 soil_color : source_color = vec3(0.095, 0.075, 0.095);
uniform vec3 soil_light : source_color = vec3(0.20, 0.16, 0.17);
uniform vec3 heather_color : source_color = vec3(0.135, 0.115, 0.085);
uniform vec3 wet_color : source_color = vec3(0.035, 0.045, 0.06);
uniform float pattern_scale = 0.125;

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

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = wpos.xz * pattern_scale;
	float n1 = fbm(p * 1.4);
	float n2 = fbm(p * 4.5 + vec2(9.2, 2.4));
	float n3 = noise2(wpos.xz * 3.1);
	float patches = smoothstep(0.42, 0.64, n1);
	float tufts = smoothstep(0.55, 0.75, n2 + n3 * 0.15);

	vec3 col = mix(soil_color, soil_light, n2 * 0.85);
	col = mix(col, heather_color, patches * 0.62);
	col = mix(col, soil_color * 0.6, tufts * 0.45);

	// Damp hollows and a coating of ash.
	float cavity = 1.0 - smoothstep(-0.6, 0.6, wpos.y + 0.3);
	col = mix(col, wet_color, cavity * 0.55);
	float ash = smoothstep(0.62, 0.9, fbm(p * 0.7 + vec2(30.0, 12.0)));
	col = mix(col, vec3(0.27, 0.25, 0.29), ash * 0.22);

	// Fine speckle.
	col *= 0.84 + 0.30 * n3;

	// Darken the steep outer cliffs and tint them purple.
	float cliff = smoothstep(0.10, 0.55, length(wnrm.xz));
	col = mix(col, vec3(0.075, 0.065, 0.09) * (0.7 + 0.5 * n2), cliff * 0.7);

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.45, cavity * 0.6);
	METALLIC = 0.0;
	SPECULAR = 0.24;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = vec3(0.10, 0.08, 0.16) * fres * 0.05;
}
