shader_type spatial;
// Character.flash() for meshes whose own material cuts holes by alpha, such as the tuft cards on
// the knight helmets: the mesh covered in one colour, leaving out the pixels its own texture leaves
// out, so a card flashes in its own shape and not as a rectangle. Every other mesh keeps the plain
// StandardMaterial3D flash. Used as a material_overlay; render_priority max on the material
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 flash_color : source_color = vec4(1.0);
// The mesh's own texture and the alpha below which it cuts (Gear_Master.gdshader uses 0.3)
uniform sampler2D alpha_texture : filter_nearest_mipmap;
uniform float alpha_cut = 0.3;

void fragment() {
	if (texture(alpha_texture, UV).a < alpha_cut) {
		discard;
	}
	ALBEDO = flash_color.rgb;
	ALPHA = flash_color.a;
}
