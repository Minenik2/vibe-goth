shader_type canvas_item;
render_mode unshaded;

// Frosted-glass menu backdrop: samples the frame behind the overlay on a
// multi-tap gaussian footprint, then dims and tints it so foreground panels
// stay readable while the menu/stage behind shows through softly blurred.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

// Blur footprint in screen pixels.
uniform float blur_radius : hint_range(0.0, 16.0) = 5.0;
// 0 = untouched blurred scene, 1 = flat tint colour.
uniform float tint_strength : hint_range(0.0, 1.0) = 0.42;
uniform vec4 tint : source_color = vec4(0.024, 0.016, 0.036, 1.0);
uniform float brightness : hint_range(0.0, 1.5) = 0.70;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * blur_radius;
	vec2 uv = SCREEN_UV;

	// 17-tap gaussian footprint (weights sum to 1.0) for a soft frosted look.
	vec3 acc = texture(screen_texture, uv).rgb * 0.20;
	vec2 inner = px * 1.2;
	vec2 outer = px * 2.4;
	vec3 ring = texture(screen_texture, uv + vec2(inner.x, 0.0)).rgb
		+ texture(screen_texture, uv - vec2(inner.x, 0.0)).rgb
		+ texture(screen_texture, uv + vec2(0.0, inner.y)).rgb
		+ texture(screen_texture, uv - vec2(0.0, inner.y)).rgb;
	acc += ring * 0.10;
	vec3 corners = texture(screen_texture, uv + inner).rgb
		+ texture(screen_texture, uv - inner).rgb
		+ texture(screen_texture, uv + vec2(inner.x, -inner.y)).rgb
		+ texture(screen_texture, uv + vec2(-inner.x, inner.y)).rgb;
	acc += corners * 0.045;
	vec3 far_ring = texture(screen_texture, uv + vec2(outer.x, 0.0)).rgb
		+ texture(screen_texture, uv - vec2(outer.x, 0.0)).rgb
		+ texture(screen_texture, uv + vec2(0.0, outer.y)).rgb
		+ texture(screen_texture, uv - vec2(0.0, outer.y)).rgb
		+ texture(screen_texture, uv + outer).rgb
		+ texture(screen_texture, uv - outer).rgb
		+ texture(screen_texture, uv + vec2(outer.x, -outer.y)).rgb
		+ texture(screen_texture, uv + vec2(-outer.x, outer.y)).rgb;
	acc += far_ring * 0.0275;

	vec3 col = acc * brightness;
	col = mix(col, tint.rgb, clamp(tint_strength, 0.0, 1.0));
	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
