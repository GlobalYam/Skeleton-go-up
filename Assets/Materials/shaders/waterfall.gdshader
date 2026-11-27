
shader_type spatial;

render_mode blend_mix, depth_draw_never, cull_disabled;

// Water appearance
uniform vec2 sprite_or_color_rect_resolution = vec2(65.0, 400.0);

uniform sampler2D noise_texture : repeat_enable;
uniform float noise_zoom = 2.0;
uniform vec2 noise_stretch = vec2(1.0, 0.1);

uniform sampler2D water_gradient : source_color;
uniform vec3 foam_color : source_color = vec3(0.915, 0.965, 0.938);

// Color thresholds
uniform float lighter_water_color_threshold_1 = 0.47;
uniform float lighter_water_color_threshold_2 = 0.57;
uniform float foam_color_threshold = 0.6;

// Animation
uniform float waterfall_speed = 140.0;
uniform float waterfall_noise_blend_speed = 8.0;

// Transparency
uniform float opacity_strength = 0.9;
uniform float opacity_edge_up = 2.0;
uniform float opacity_edge_down = 50.0;
uniform float opacity_edge_left = 6.0;
uniform float opacity_edge_right = 6.0;

// Foam
uniform float edge_foam_up = 7.0;
uniform float edge_foam_down = 70.0;
uniform float edge_foam_left = 5.0;
uniform float edge_foam_right = 5.0;

// Terrain foam
uniform bool use_terrain_foam_mask = false;
uniform sampler2D terrain_foam_mask;

// New 3D controls
uniform bool use_3d_lighting = false;
uniform float water_opacity = 1.0;


// Moving noise
float get_moving_noise_layer(
    vec2 uv,
    vec2 noise_scale,
    vec2 move_dir,
    vec2 random_noise_offset
) {
    vec2 speed =
        vec2(waterfall_noise_blend_speed, waterfall_speed)
        * noise_scale;

    return texture(
        noise_texture,
        uv + move_dir * TIME * speed + random_noise_offset
    ).r;
}


// Water coloring
vec3 color_noise(float noise, vec2 uv) {

    vec3 waterfall_color =
        texture(water_gradient, vec2(uv.y, 0.5)).rgb;

    if (noise > lighter_water_color_threshold_1) {
        waterfall_color += vec3(0.07);
    }

    if (noise > lighter_water_color_threshold_2) {
        waterfall_color += vec3(0.07);
    }

    if (noise > foam_color_threshold) {
        waterfall_color = foam_color;
    }

    return waterfall_color;
}


void fragment() {

    vec2 uv = UV;

    // Noise scaling
    vec2 noise_scale =
        (noise_zoom * noise_stretch) /
        vec2(textureSize(noise_texture, 0));

    vec2 scaled_uv =
        uv * sprite_or_color_rect_resolution * noise_scale;


    // Three animated noise layers
    float noise = (
        get_moving_noise_layer(
            scaled_uv, noise_scale,
            vec2(0.0, -1.0),
            vec2(46.2, -32.1)
        ) +

        get_moving_noise_layer(
            scaled_uv, noise_scale,
            vec2(1.0, -1.0),
            vec2(23.7, 41.2)
        ) +

        get_moving_noise_layer(
            scaled_uv, noise_scale,
            vec2(-1.0, -1.0),
            vec2(-81.3, 12.9)
        )
    ) / 3.0;


    // Opacity edges
    float o_up = pow(
        1.0 - uv.y,
        sprite_or_color_rect_resolution.y / opacity_edge_up
    );

    float o_down = pow(
        uv.y,
        sprite_or_color_rect_resolution.y / opacity_edge_down
    );

    float o_left = pow(
        1.0 - uv.x,
        sprite_or_color_rect_resolution.x / opacity_edge_left
    );

    float o_right = pow(
        uv.x,
        sprite_or_color_rect_resolution.x / opacity_edge_right
    );

    float opacity_edges =
        o_up + o_down + o_left + o_right;

    float opacity_noise = noise + opacity_edges;

    // Smooth transparency instead of binary transparency
    float waterfall_opacity =
        1.0 - smoothstep(
            opacity_strength - 0.03,
            opacity_strength + 0.03,
            opacity_noise
        );


    // Foam edges
    float f_up = pow(
        1.0 - uv.y,
        sprite_or_color_rect_resolution.y / edge_foam_up
    );

    float f_down = pow(
        uv.y,
        sprite_or_color_rect_resolution.y / edge_foam_down
    );

    float f_left = pow(
        1.0 - uv.x,
        sprite_or_color_rect_resolution.x / edge_foam_left
    );

    float f_right = pow(
        uv.x,
        sprite_or_color_rect_resolution.x / edge_foam_right
    );

    noise += f_up + f_down + f_left + f_right;


    // Terrain foam mask
    if (use_terrain_foam_mask) {
        noise += texture(terrain_foam_mask, uv).a;
    }


    // Final water color
    vec3 waterfall_color = color_noise(noise, uv);

    ALBEDO = waterfall_color;

    // Optional 3D lighting
    if (use_3d_lighting) {
        ROUGHNESS = 0.25;
        METALLIC = 0.0;
    } else {
        EMISSION = waterfall_color;
    }

    ALPHA = waterfall_opacity * water_opacity;
}
