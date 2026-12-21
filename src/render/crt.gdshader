shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

// Accurate-style CRT. Adapted from the MIT-licensed "CRT Screen: Scanlines,
// Curvature, RGB Mask, Vignette" shader (godotshaders.com).
// Barrel curvature, RGB aperture mask, chromatic fringing, static scanlines,
// corner-only vignette, brightness compensation.
// Flicker and noise are intentionally OFF (readability law, docs/decisions.md).

uniform vec3 background_color = vec3(0.0353, 0.0353, 0.0706); // Palette.VOID #090912
uniform float curvature = 0.02;
uniform float scanline_count = 270.0;
uniform float scanline_strength = 0.20;
uniform float mask_strength = 0.15;
uniform float mask_size = 3.0; // px per RGB triad
uniform float chroma_offset = 0.8; // px
uniform float vignette_strength = 0.5;
uniform float brightness = 1.12;

vec2 barrel(vec2 uv) {
	vec2 cc = uv * 2.0 - 1.0;
	cc += cc * dot(cc, cc) * curvature;
	return cc * 0.5 + 0.5;
}

void fragment() {
	vec2 uv = barrel(SCREEN_UV);
	vec3 col;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		// Outside the tube curve: void.
		col = background_color;
	} else {
		// Chromatic fringing: R and B sampled a half-pixel apart.
		float px = chroma_offset * SCREEN_PIXEL_SIZE.x;
		col.r = texture(SCREEN_TEXTURE, uv + vec2(px, 0.0)).r;
		col.g = texture(SCREEN_TEXTURE, uv).g;
		col.b = texture(SCREEN_TEXTURE, uv - vec2(px, 0.0)).b;
		col *= brightness;

		// Static scanlines: ~scanline_count dark bands across the screen height.
		float screen_h = 1.0 / SCREEN_PIXEL_SIZE.y;
		float scan = 0.5 + 0.5 * sin(FRAGCOORD.y * TAU * scanline_count / screen_h);
		col *= 1.0 - scanline_strength * scan;

		// RGB aperture grille.
		float mx = mod(FRAGCOORD.x, mask_size);
		vec3 grille = vec3(0.4, 0.4, 1.0);
		if (mx < mask_size / 3.0) {
			grille = vec3(1.0, 0.4, 0.4);
		} else if (mx < 2.0 * mask_size / 3.0) {
			grille = vec3(0.4, 1.0, 0.4);
		}
		col *= mix(vec3(1.0), grille, mask_strength);

		// Corners only: product of UV offsets is 0 at edge midpoints and center.
		vec2 d = SCREEN_UV - vec2(0.5);
		float corner = abs(d.x) * abs(d.y) * 4.0;
		float vig = smoothstep(0.45, 1.0, corner);
		col *= 1.0 - vignette_strength * vig;
	}
	COLOR = vec4(col, 1.0);
}
