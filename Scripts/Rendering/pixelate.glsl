#[compute]
#version 450

// Pixelates the finished 3D image in place: every pixel copies the centre pixel of its block.
// The centre pixel copies itself, so reading and writing the same image is safe.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;

layout(push_constant, std430) uniform Params {
	vec2 raster_size;
	float block_size;
	float pad;
} params;

void main() {
	ivec2 size = ivec2(params.raster_size);
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	if (pixel.x >= size.x || pixel.y >= size.y) {
		return;
	}

	int block = max(int(params.block_size), 1);
	ivec2 source = (pixel / block) * block + block / 2;
	source = min(source, size - 1);

	imageStore(color_image, pixel, imageLoad(color_image, source));
}
