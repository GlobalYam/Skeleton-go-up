shader_type spatial;
// The character outline (CharacterOutline) for meshes whose own material cuts holes by alpha, such
// as the tuft cards on the knight helmets: as character_outline.gdshader, but it leaves out the
// pixels the mesh's own texture leaves out, so a card's transparent part is not drawn solid black.
// Kept apart so every other mesh keeps the plain outline unchanged
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Width in screen pixels; CharacterOutline sets it to one pixelate block
uniform float width_pixels = 2.0;
// The mesh's own texture and the alpha below which it cuts (Gear_Master.gdshader uses 0.3)
uniform sampler2D alpha_texture : filter_nearest_mipmap;
uniform float alpha_cut = 0.3;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 view_normal = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec2 push = (PROJECTION_MATRIX * vec4(view_normal, 0.0)).xy;
	if (length(push) > 0.0001) {
		clip.xy += normalize(push) * width_pixels * 2.0 / VIEWPORT_SIZE * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	if (texture(alpha_texture, UV).a < alpha_cut) {
		discard;
	}
	ALBEDO = outline_color.rgb;
}
