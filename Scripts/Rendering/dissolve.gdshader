shader_type spatial;
// Dissolve.run(): a mesh eaten away in blocks with a glowing edge. Draws the mesh's own texture and
// colour unshaded, like Gear_Master.gdshader. One material per texture and colour is shared by every
// mesh; how far each mesh has dissolved and its height range are instance uniforms, set per mesh
render_mode unshaded, cull_disabled, specular_disabled, shadows_disabled;

uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_texture = true;
// Pixels whose own alpha is under this are cut, as in Gear_Master.gdshader
uniform float alpha_cut = 0.3;
uniform vec4 edge_color : source_color = vec4(1.0, 0.55, 0.15, 1.0);
// How wide the glowing band is, in the same 0-1 units as progress
uniform float edge_width = 0.1;
// The size of the blocks that vanish, in metres
uniform float block_size = 0.08;
// 0 = blocks vanish anywhere, 1 = a clean line from the feet up. In between: feet first, noisy
uniform float height_bias = 0.6;

// 0 = whole, 1 = gone
instance uniform float progress = 0.0;
// The world heights of the whole model's feet and top, so every mesh of it dissolves as one
instance uniform float bottom = 0.0;
instance uniform float top = 2.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 cell) {
	return fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	vec4 color = albedo_color;
	if (use_texture) {
		color *= texture(albedo_texture, UV);
	}
	if (color.a < alpha_cut) {
		discard;
	}
	float noise = hash(floor(world_position / block_size));
	float height = clamp((world_position.y - bottom) / max(top - bottom, 0.01), 0.0, 1.0);
	float value = mix(noise, height, height_bias);
	// Grows from 0 to 1 + edge_width, so at progress 1 the band has passed the last pixel
	float reach = progress * (1.0 + edge_width);
	if (value < reach - edge_width) {
		discard;
	}
	ALBEDO = value < reach ? edge_color.rgb : color.rgb;
}
