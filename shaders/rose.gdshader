shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform float glow_energy = 2.6;
uniform float awaken = 0.0;
uniform vec3 glass_red : source_color = vec3(0.95, 0.09, 0.12);
uniform vec3 glass_amber : source_color = vec3(1.0, 0.52, 0.16);
uniform vec3 glass_violet : source_color = vec3(0.30, 0.18, 0.70);
uniform vec3 glass_blue : source_color = vec3(0.10, 0.28, 0.62);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);

	// Twelve-petal rose tracery.
	float petals = abs(cos(a * 6.0));
	float inner = abs(cos(a * 6.0 + 1.5708));
	float ring_mid = 0.44 + 0.085 * petals;
	float ring_in = 0.21 + 0.04 * inner;

	vec3 col = glass_red * 0.85;
	col = mix(col, glass_amber, smoothstep(0.55, 0.95, petals) * 0.75);
	col = mix(col, glass_violet, smoothstep(0.55, 0.92, inner) * 0.85);
	col = mix(col, glass_blue, smoothstep(0.15, 0.50, 0.5 - abs(r - 0.31)) * 0.35);

	// Alternate petal colors for a jewelled look.
	float sector = mod(floor((a + 3.14159) / (3.14159 / 6.0)), 2.0);
	col = mix(col, col.gbr * vec3(1.0, 0.7, 0.85), sector * 0.35 * smoothstep(0.5, 0.9, petals));

	float shimmer = 0.85 + 0.18 * sin(r * 28.0 - TIME * 1.6 + a * 3.0) + 0.08 * hash21(floor(p * 22.0));
	col *= shimmer * (glow_energy + awaken * 2.5);

	// Dark lead came lines.
	float lead = 1.0;
	lead *= smoothstep(0.018, 0.035, abs(r - 0.985));
	lead *= smoothstep(0.020, 0.045, abs(r - 0.74 + 0.055 * petals));
	lead *= smoothstep(0.016, 0.035, abs(r - ring_mid));
	lead *= smoothstep(0.014, 0.030, abs(r - ring_in));
	lead *= smoothstep(0.020, 0.050, abs(r - 0.115));
	lead *= smoothstep(0.007, 0.020, abs(fract((a + 3.14159) / (3.14159 / 6.0) + 0.5) - 0.5) * r * 4.5 + 0.012);
	// Radial mullions through the outer ring only.
	float spoke_a = abs(fract((a + 3.14159) / (3.14159 / 12.0)) - 0.5);
	lead *= mix(1.0, smoothstep(0.008, 0.022, spoke_a), smoothstep(0.70, 0.76, r));
	lead *= smoothstep(0.020, 0.045, abs(r - 0.90 + 0.03 * cos(a * 12.0)));

	// Central sun-burst.
	col += glass_amber * smoothstep(0.15, 0.0, r) * 2.0;

	ALBEDO = col * mix(0.03, 1.0, lead);
	EMISSION = col * mix(0.05, 1.0, lead) * (0.75 + awaken * 0.7);
}
