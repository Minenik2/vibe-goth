shader_type sky;

uniform vec3 moon_dir = vec3(0.38, 0.30, -0.87);
uniform float moon_radius : hint_range(0.02, 0.3) = 0.105;
uniform vec3 zenith_color : source_color = vec3(0.012, 0.014, 0.055);
uniform vec3 mid_color : source_color = vec3(0.075, 0.035, 0.135);
uniform vec3 horizon_color : source_color = vec3(0.36, 0.085, 0.095);
uniform vec3 moon_color_a : source_color = vec3(1.0, 0.46, 0.28);
uniform vec3 moon_color_b : source_color = vec3(0.58, 0.07, 0.09);
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.55;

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
	vec3 mdir = normalize(moon_dir);
	float h = dir.y;

	// Deep violet night melting into a blood-orange horizon.
	vec3 col = mix(horizon_color, mid_color, smoothstep(-0.02, 0.26, h));
	col = mix(col, zenith_color, smoothstep(0.16, 0.72, h));

	// Warm glow where the dying sun meets the horizon.
	vec2 flat_dir = normalize(vec2(dir.x, dir.z));
	vec2 flat_moon = normalize(vec2(mdir.x, mdir.z));
	float toward = max(dot(flat_dir, flat_moon), 0.0);
	col += vec3(0.62, 0.20, 0.08) * pow(toward, 3.0) * exp(-max(h, 0.0) * 6.5) * 0.9;
	col += vec3(0.22, 0.06, 0.16) * exp(-max(h, 0.0) * 14.0) * 0.6;

	// Layered, wind-torn cloud bands near the horizon.
	float az = atan(dir.x, dir.z);
	vec2 cuv = vec2(az * 1.8, h * 6.5);
	float cloud = fbm(cuv + vec2(TIME * 0.008, 0.0));
	cloud += 0.5 * fbm(cuv * 2.4 - vec2(TIME * 0.012, 3.0));
	cloud = smoothstep(0.62, 1.25, cloud);
	cloud *= smoothstep(0.62, 0.03, h) * smoothstep(-0.06, 0.04, h);
	vec3 cloud_lit = mix(vec3(0.24, 0.07, 0.12), vec3(0.65, 0.22, 0.13), pow(toward, 2.0) * 0.8 + 0.1);
	col = mix(col, cloud_lit, cloud * cloud_amount);

	// Cold stars scattered across the upper sky.
	vec2 suv = vec2(az * 2.2, asin(clamp(h, -1.0, 1.0))) * 115.0;
	vec2 cell = floor(suv);
	vec2 f = fract(suv) - 0.5;
	float rnd = hash21(cell);
	float star = step(0.975, rnd) * smoothstep(0.32, 0.02, length(f + (vec2(hash21(cell + 3.1), hash21(cell + 7.7)) - 0.5) * 0.55));
	float twinkle = 0.6 + 0.4 * sin(TIME * (0.8 + rnd * 2.5) + rnd * 50.0);
	vec3 star_col = mix(vec3(0.75, 0.82, 1.0), vec3(1.0, 0.86, 0.72), hash21(cell + 11.0));
	col += star_col * star * twinkle * smoothstep(0.06, 0.28, h) * (1.0 - cloud * 0.7) * 1.6;

	// The blood moon.
	float dist = acos(clamp(dot(dir, mdir), -1.0, 1.0));
	float rr = moon_radius;
	vec3 mu = normalize(cross(vec3(0.0, 1.0, 0.0), mdir));
	vec3 mv = cross(mdir, mu);
	vec2 mp = vec2(dot(dir, mu), dot(dir, mv)) / rr;
	float r2 = dot(mp, mp);
	float disc = 1.0 - smoothstep(rr - 0.0025, rr + 0.001, dist);

	float maria = fbm(mp * 2.3 + vec2(4.7, 1.9));
	float mare_band = fbm(mp * 4.7 + vec2(-8.0, 3.0));
	float craters = fbm(mp * 9.0 + vec2(21.0, 5.0));
	float limb = sqrt(clamp(1.0 - r2, 0.0, 1.0));
	vec3 mcol = mix(moon_color_a, moon_color_b, smoothstep(0.38, 0.68, maria) * 0.6 + smoothstep(0.50, 0.78, mare_band) * 0.25);
	mcol *= 0.80 + 0.26 * craters;
	mcol *= 0.62 + 0.38 * limb;
	mcol = mix(mcol, vec3(1.0, 0.42, 0.20), (1.0 - limb) * 0.42);
	// Subtle terminator / shading on the lower-left limb.
	float shade = smoothstep(-1.2, 0.3, mp.x * 0.75 + mp.y * 0.55);
	mcol *= mix(0.72, 1.0, shade);
	col = mix(col, mcol * 1.22, disc);

	// Halo bloom around the moon, dimmed by cloud.
	float halo = exp(-max(dist - rr, 0.0) * 6.0) * 0.30 + exp(-max(dist - rr, 0.0) * 19.0) * 0.36;
	halo *= 1.0 - cloud * 0.35;
	col += vec3(1.0, 0.26, 0.11) * halo;

	// Below the horizon fade to a murky void.
	col = mix(col, vec3(0.025, 0.018, 0.045), smoothstep(0.0, -0.25, h));
	COLOR = col;
}
