shader_type canvas_item;

// Tiles a small texture across the whole rect and scrolls it by an offset
// that the script drives. Works in local pixel space, so the tile size stays
// constant no matter how big the rect is.

uniform sampler2D tile_texture : filter_nearest, repeat_enable;
uniform float tile_scale = 2.0;          // 16px tile * 2 = 32px on screen
uniform vec2 scroll_offset = vec2(0.0);  // in screen pixels
uniform float rotation_degrees : hint_range(-180.0, 180.0) = 0.0; // rotates pattern and scroll together

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 tex_size = vec2(textureSize(tile_texture, 0)) * tile_scale;
	float a = radians(rotation_degrees);
	vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * local_pos;
	// floor() keeps the scroll on whole pixels so the pixel art doesn't shimmer
	vec2 uv = (p + floor(scroll_offset)) / tex_size;
	COLOR = texture(tile_texture, uv);
}
