shader_type spatial;
// Make the Material Override unique for unique textures ik its so fucked up this engine just weird like that
// Change between render_mode vertex_lighting and unshaded and nothing for different shading lol
render_mode vertex_lighting, cull_disabled, specular_disabled;
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap;
void fragment() {
    vec4 tex_color = texture(albedo_texture, UV);
    ALBEDO = tex_color.rgb;
    ALPHA = tex_color.a;
    ALPHA_SCISSOR_THRESHOLD = 0.3;
}