shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

// Phosphor-monitor overlay: horizontal scanlines, corner-only vignette,
// faint green tint. No flicker, no chromatic aberration, no noise.
// Readability-capped: scanlines darken at most 15%, vignette never
// touches the center of the screen.

uniform float scanline_period_px = 3.0;
uniform float scanline_max_darken = 0.15;
uniform float vignette_strength = 0.45;
uniform vec3 tint = vec3(0.82, 1.0, 0.86);

void fragment() {
	vec4 col = texture(SCREEN_TEXTURE, SCREEN_UV);

	// One dark band per ~3 px row.
	float band = fract(FRAGCOORD.y / scanline_period_px);
	float line = 1.0 - smoothstep(0.0, 0.3, band);
	col.rgb *= 1.0 - scanline_max_darken * line;

	// Corners only: product of UV offsets is 0 at edge midpoints and center.
	vec2 d = SCREEN_UV - vec2(0.5);
	float corner = abs(d.x) * abs(d.y) * 4.0;
	float vig = smoothstep(0.45, 1.0, corner);
	col.rgb *= 1.0 - vignette_strength * vig;

	// Faint phosphor tint.
	col.rgb *= tint;

	COLOR = col;
}
