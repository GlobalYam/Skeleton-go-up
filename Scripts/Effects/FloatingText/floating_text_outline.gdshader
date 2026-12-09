shader_type canvas_item;
render_mode unshaded;

// Outline and shadow for FloatingText, drawn on its CanvasGroup: exactly one font pixel on every
// side (the font's own outline rounds unevenly at pixel-font scales). The group's modulate tints
// the fill only and fades everything together. See docs/effects.md

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
// Screen pixels per font pixel, set by FloatingText every frame
uniform float font_px = 2.0;
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 0.6);

float fill_at(vec2 uv) {
	return textureLod(screen_texture, uv, 0.0).a;
}

// Fill or outline at uv: the fill grown by one font pixel in all 8 directions
float shape_at(vec2 uv, vec2 step) {
	float a = fill_at(uv);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			a = max(a, fill_at(uv + vec2(float(x), float(y)) * step));
		}
	}
	return a;
}

void fragment() {
	vec2 step = SCREEN_PIXEL_SIZE * font_px;
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	if (c.a > 0.0001) {
		c.rgb /= c.a;
	}
	float shape = shape_at(SCREEN_UV, step);
	// The shadow: the whole shape one font pixel lower
	float shadow = shape_at(SCREEN_UV - vec2(0.0, step.y), step) * shadow_color.a;
	vec4 under = vec4(shadow_color.rgb, shadow);
	under = mix(under, vec4(outline_color.rgb, 1.0), shape * outline_color.a);
	vec4 result = mix(under, vec4(c.rgb * COLOR.rgb, 1.0), c.a);
	result.a = max(under.a, c.a) * COLOR.a;
	COLOR = result;
}
