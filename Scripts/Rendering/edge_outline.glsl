#[compute]
#version 450

// Experimental screen-space outline (EdgeOutlineEffect). Works in the pixelate effect's blocks:
// PixelateEffect copies each block's centre pixel to the whole block, so this only decides the
// centre pixel. A block whose neighbouring block is clearly nearer is just outside the edge of
// something (a character, a prop, a wall against the sky) and is painted the line colour, so every
// line is one game pixel wide and sits outside the object, like the character outline.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;
layout(set = 0, binding = 1) uniform sampler2D depth_texture;

layout(push_constant, std430) uniform Params {
	vec4 line_color;
	vec2 raster_size;
	float block_size;
	float threshold;
	vec4 pad;
} params;

// Something proportional to the distance from the camera. The depth buffer is reversed (1 at the
// near plane, 0 at the far plane and where nothing was drawn, such as the sky), and with a far
// plane this far away the distance is near / depth. Only ratios are compared, so near is left out
float linear_depth(ivec2 pixel) {
	float d = texelFetch(depth_texture, pixel, 0).r;
	return 1.0 / max(d, 1e-7);
}

void main() {
	ivec2 size = ivec2(params.raster_size);
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	if (pixel.x >= size.x || pixel.y >= size.y) {
		return;
	}
	int block = max(int(params.block_size), 1);
	ivec2 centre = min((pixel / block) * block + block / 2, size - 1);
	if (pixel != centre) {
		return;
	}

	float here = linear_depth(centre);
	float nearest = here;
	ivec2 offsets[4] = ivec2[](ivec2(block, 0), ivec2(-block, 0), ivec2(0, block), ivec2(0, -block));
	for (int i = 0; i < 4; i++) {
		ivec2 other = clamp(centre + offsets[i], ivec2(0), size - 1);
		nearest = min(nearest, linear_depth(other));
	}
	if (nearest < here * (1.0 - params.threshold)) {
		vec4 color = imageLoad(color_image, centre);
		imageStore(color_image, centre, vec4(mix(color.rgb, params.line_color.rgb, params.line_color.a), color.a));
	}
}
