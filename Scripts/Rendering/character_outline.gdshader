shader_type spatial;
// The character outline (CharacterOutline): the mesh drawn again as its back faces only, pushed
// outwards by a fixed number of screen pixels, so the outline is as wide at any distance. Used as
// a material_overlay, so the mesh's own materials are untouched
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Width in screen pixels; CharacterOutline sets it to one pixelate block
uniform float width_pixels = 2.0;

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
	ALBEDO = outline_color.rgb;
}
