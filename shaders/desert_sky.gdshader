shader_type sky;
// The Pale Shore: a cold, sunless-feeling sky for the desert chapter. Dark
// teal melts up into near-black, with a band of pale mist hugging the horizon
// where the light comes from. Thin wisps of high cloud and a few shy stars.

uniform vec3 zenith_color : source_color = vec3(0.008, 0.016, 0.022);
uniform vec3 high_color : source_color = vec3(0.022, 0.066, 0.080);
uniform vec3 mid_color : source_color = vec3(0.064, 0.172, 0.182);
uniform vec3 horizon_color : source_color = vec3(0.230, 0.355, 0.350);
uniform vec3 mist_color : source_color = vec3(0.640, 0.700, 0.630);
uniform vec3 cloud_color : source_color = vec3(0.420, 0.530, 0.520);
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.42;
uniform vec2 glow_dir = vec2(0.34, -0.94);
uniform float star_amount : hint_range(0.0, 1.0) = 0.30;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise2(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;

	// Teal horizon band fading upward into deep teal and near-black.
	vec3 col = mix(horizon_color, mid_color, smoothstep(-0.01, 0.13, h));
	col = mix(col, high_color, smoothstep(0.10, 0.42, h));
	col = mix(col, zenith_color, smoothstep(0.34, 0.86, h));

	vec2 flat_dir = normalize(vec2(dir.x, dir.z));
	vec2 gdir = normalize(glow_dir);
	float toward = max(dot(flat_dir, gdir), 0.0);

	// Pale mist bank glowing along the horizon.
	float horizon_band = exp(-max(h, 0.0) * 9.5) * smoothstep(-0.05, 0.02, h);
	col += mist_color * horizon_band * (0.28 + 0.34 * pow(toward, 2.5));
	col += vec3(0.14, 0.20, 0.18) * exp(-max(h, 0.0) * 24.0) * 0.55;

	// Long, thin, wind-combed cloud wisps high above the haze.
	float az = atan(dir.x, dir.z);
	vec2 cuv = vec2(az * 2.1 + h * 1.2, h * 9.5);
	float cloud = fbm(cuv + vec2(TIME * 0.006, 0.0));
	cloud += 0.5 * fbm(cuv * 2.6 - vec2(TIME * 0.009, 3.0));
	cloud = smoothstep(0.66, 1.22, cloud);
	cloud *= smoothstep(0.03, 0.16, h) * smoothstep(0.72, 0.24, h);
	vec3 clit = mix(cloud_color, mist_color, pow(toward, 2.0) * 0.55 * exp(-max(h, 0.0) * 3.0));
	col = mix(col, clit, cloud * cloud_amount);

	// A sparse scattering of faint stars in the darker upper sky.
	vec2 suv = vec2(az * 2.2, asin(clamp(h, -1.0, 1.0))) * 125.0;
	vec2 cell = floor(suv);
	vec2 f = fract(suv) - 0.5;
	float rnd = hash21(cell);
	float star = step(0.976, rnd) * smoothstep(0.32, 0.02, length(f + (vec2(hash21(cell + 3.1), hash21(cell + 7.7)) - 0.5) * 0.55));
	float twinkle = 0.55 + 0.45 * sin(TIME * (0.7 + rnd * 2.2) + rnd * 48.0);
	vec3 star_col = mix(vec3(0.78, 0.90, 0.88), vec3(0.96, 0.93, 0.82), hash21(cell + 11.0));
	col += star_col * star * twinkle * smoothstep(0.20, 0.55, h) * (1.0 - cloud * 0.6) * star_amount;

	// Below the horizon sink into dusty dark teal.
	col = mix(col, vec3(0.055, 0.082, 0.082), smoothstep(0.0, -0.22, h));
	COLOR = col;
}
