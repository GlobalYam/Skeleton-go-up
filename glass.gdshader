
shader_type spatial;

render_mode blend_mix, depth_draw_never, cull_back;

// ==================================================
// GLASS BASE
// ==================================================

uniform vec4 glass_color : source_color = vec4(0.85, 0.95, 1.0, 1.0);

uniform float glass_opacity : hint_range(0.0, 1.0) = 0.045;

uniform float glass_roughness : hint_range(0.0, 1.0) = 0.08;

uniform float shell_offset : hint_range(0.0, 0.05) = 0.002;


// ==================================================
// FRESNEL
// ==================================================

uniform float fresnel_strength : hint_range(0.0, 5.0) = 1.4;

uniform float fresnel_power : hint_range(0.5, 10.0) = 3.0;

uniform vec4 fresnel_color : source_color = vec4(0.75, 0.9, 1.0, 1.0);


// ==================================================
// IRIDESCENCE
// ==================================================

uniform float rainbow_strength : hint_range(0.0, 5.0) = 0.8;

uniform float rainbow_scale : hint_range(0.0, 10.0) = 3.0;

uniform float rainbow_variation : hint_range(0.0, 5.0) = 1.5;

uniform float rainbow_speed : hint_range(0.0, 2.0) = 0.12;


// ==================================================
// PEARLESCENT SHEEN
// ==================================================

uniform float pearl_strength : hint_range(0.0, 5.0) = 0.65;

uniform float pearl_scale : hint_range(0.0, 10.0) = 2.0;

uniform float pearl_speed : hint_range(0.0, 2.0) = 0.08;


// ==================================================
// GLOSSY HIGHLIGHTS
// ==================================================

uniform vec4 highlight_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

uniform float highlight_strength : hint_range(0.0, 5.0) = 2.0;

uniform float highlight_power : hint_range(1.0, 128.0) = 48.0;

uniform float highlight_softness : hint_range(1.0, 64.0) = 8.0;

// Direction towards the stylized light source, in world space.
uniform vec3 highlight_direction = vec3(0.4, 0.7, 0.6);


// ==================================================
// VERTEX
// ==================================================

void vertex() {
    VERTEX += NORMAL * shell_offset;
}


// ==================================================
// FRAGMENT
// ==================================================

void fragment() {

    vec3 normal = normalize(NORMAL);
    vec3 view_dir = normalize(VIEW);

    // Convert surface directions into world space.
    vec3 world_normal = normalize(
        (INV_VIEW_MATRIX * vec4(normal, 0.0)).xyz
    );

    vec3 world_view = normalize(
        (INV_VIEW_MATRIX * vec4(view_dir, 0.0)).xyz
    );


    // ----------------------------------------------
    // FRESNEL
    // ----------------------------------------------

    float ndv = clamp(dot(normal, view_dir), 0.0, 1.0);

    float fresnel = pow(
        1.0 - ndv,
        fresnel_power
    );

    float rim = fresnel * fresnel_strength;


    // ----------------------------------------------
    // RAINBOW IRIDESCENCE
    // ----------------------------------------------

    float rainbow_phase =
        fresnel * rainbow_scale
        + dot(world_normal, vec3(0.65, 0.35, 0.25))
            * rainbow_variation
        + TIME * rainbow_speed;

    vec3 rainbow_color = 0.5 + 0.5 * cos(
        6.28318 * (
            rainbow_phase
            + vec3(0.0, 0.3333, 0.6666)
        )
    );

    vec3 rainbow = rainbow_color
        * rim
        * rainbow_strength;


    // ----------------------------------------------
    // PEARLESCENT COLOR
    // ----------------------------------------------

    float pearl_phase =
        dot(world_normal, vec3(0.4, 0.8, 0.3))
        * pearl_scale
        + TIME * pearl_speed;

    vec3 pearl_color = vec3(
        0.8 + 0.2 * sin(pearl_phase),
        0.8 + 0.2 * sin(pearl_phase + 2.1),
        0.8 + 0.2 * sin(pearl_phase + 4.2)
    );

    float pearl_mask = pow(
        1.0 - ndv,
        1.5
    );

    vec3 pearl = pearl_color
        * pearl_mask
        * pearl_strength;


    // ----------------------------------------------
    // SHARP GLASS HIGHLIGHT
    // ----------------------------------------------

    vec3 light_dir = normalize(highlight_direction);

    float highlight_dot = max(
        dot(
            reflect(-light_dir, world_normal),
            world_view
        ),
        0.0
    );

    float sharp_highlight = pow(
        highlight_dot,
        highlight_power
    );

    float soft_highlight = pow(
        highlight_dot,
        highlight_softness
    );

    vec3 highlights = highlight_color.rgb
        * (sharp_highlight + soft_highlight * 0.15)
        * highlight_strength;


    // ----------------------------------------------
    // FINAL COLOR
    // ----------------------------------------------

    vec3 final_color =
        glass_color.rgb * 0.2
        + fresnel_color.rgb * rim * 0.25
        + rainbow
        + pearl
        + highlights;


    // ----------------------------------------------
    // TRANSPARENCY
    // ----------------------------------------------

    float alpha =
        glass_opacity
        + fresnel * 0.28
        + sharp_highlight * 0.12
        + soft_highlight * 0.025;

    ALBEDO = final_color;

    EMISSION =
        rainbow * 0.2
        + highlights * 0.15;

    ALPHA = clamp(alpha, 0.0, 0.8);

    ROUGHNESS = glass_roughness;
    METALLIC = 0.0;
    SPECULAR = 1.0;
}
