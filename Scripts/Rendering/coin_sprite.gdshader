shader_type spatial;
// The dropped coin (coin_drop.tscn): one frame of the coin sheet on a camera-facing quad, unshaded
// like a sprite, with a dark outline round it like the character outline (CharacterOutline sets
// width_pixels to one pixelate block, or 0 when outlines are off). The quad is `padding` times one
// cell, so the outline has room round the coin: the cells themselves have almost no margin.
// The frame is an instance uniform, so all coins share this material and are drawn together
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D sheet : source_color, filter_nearest;
uniform vec2 grid = vec2(6.0, 5.0);
uniform float padding = 1.5;
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Screen pixels. CharacterOutline keeps it at one pixelate block
uniform float width_pixels = 4.0;
uniform float alpha_cut = 0.5;
instance uniform float frame = 0.0;

void vertex() {
	// Face the camera, keeping the node's scale (as a billboard sprite)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2],
			MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

// The sheet's colour at a point of the current frame's cell (0..1 across the cell); clear outside it
vec4 cell_color(vec2 local) {
	if (local.x < 0.0 || local.y < 0.0 || local.x > 1.0 || local.y > 1.0) {
		return vec4(0.0);
	}
	float f = mod(floor(frame + 0.5), grid.x * grid.y);
	vec2 cell = vec2(mod(f, grid.x), floor(f / grid.x));
	return texture(sheet, (cell + local) / grid);
}

void fragment() {
	vec2 local = (UV - 0.5) * padding + 0.5;
	vec4 color = cell_color(local);
	if (color.a >= alpha_cut) {
		ALBEDO = color.rgb;
	} else {
		// One screen pixel in cell units. Every distance up to the width is tried, so the coin's
		// edge-on frames (thinner than the outline) are still found
		vec2 step = fwidth(local);
		bool near = false;
		for (float r = 1.0; r <= width_pixels && !near; r += 1.0) {
			for (int i = 0; i < 8; i++) {
				float angle = float(i) * 0.785398;
				if (cell_color(local + vec2(cos(angle), sin(angle)) * step * r).a >= alpha_cut) {
					near = true;
					break;
				}
			}
		}
		if (!near) {
			discard;
		}
		ALBEDO = outline_color.rgb;
	}
}
