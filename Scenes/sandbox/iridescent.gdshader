
shader_type spatial;

render_mode blend_mix, depth_draw_never, cull_back;

// --------------------------------------------------
// ENCHANTMENT STREAKS
// --------------------------------------------------

uniform float shimmer_speed = 0.35;
uniform float shimmer_scale = 3.5;
uniform float shimmer_strength = 0.7;

// --------------------------------------------------
// RAINBOW
// --------------------------------------------------

uniform float rainbow_speed = 0.18;
uniform float rainbow_scale = 2.5;

// --------------------------------------------------
// ORGANIC NOISE
// --------------------------------------------------

uniform float noise_scale = 4.0;
uniform float noise_speed = 0.15;
uniform float noise_strength = 0.75;

// --------------------------------------------------
// CAMERA ANGLE
// --------------------------------------------------

uniform float fresnel_strength = 0.8;
uniform float fresnel_power = 2.5;

// --------------------------------------------------
// APPEARANCE
// --------------------------------------------------

uniform float alpha_strength = 0.65;
uniform float glow_strength = 0.5;
uniform float purple_tint = 0.2;

// --------------------------------------------------
// TRIPLANAR
// --------------------------------------------------

uniform float triplanar_scale = 1.0;
uniform float triplanar_blend = 4.0;

// --------------------------------------------------
// DISTANCE STABILITY
// --------------------------------------------------

// How quickly fine details disappear at a distance.
uniform float detail_fade_start = 0.25;
uniform float detail_fade_end = 1.0;

// Controls how quickly the finest streaks disappear.
uniform float fine_detail_fade_start = 0.15;
uniform float fine_detail_fade_end = 0.8;

// --------------------------------------------------
// WORLD SPACE VARYINGS
// --------------------------------------------------

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
    world_position = (
        MODEL_MATRIX * vec4(VERTEX, 1.0)
    ).xyz;

    world_normal = normalize(
        MODEL_NORMAL_MATRIX * NORMAL
    );
}

// --------------------------------------------------
// RAINBOW GENERATOR
// --------------------------------------------------

vec3 rainbow(float t) {
    return 0.5 + 0.5 * cos(
        6.28318 * (
            t + vec3(0.0, 0.33, 0.67)
        )
    );
}

// --------------------------------------------------
// PROCEDURAL NOISE
// --------------------------------------------------

float hash(vec3 p) {
    p = fract(p * 0.3183099 + 0.1);
    p *= 17.0;

    return fract(
        p.x * p.y * p.z *
        (p.x + p.y + p.z)
    );
}

float noise(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);

    f = f * f * (3.0 - 2.0 * f);

    float n000 = hash(i);
    float n100 = hash(i + vec3(1,0,0));
    float n010 = hash(i + vec3(0,1,0));
    float n110 = hash(i + vec3(1,1,0));

    float n001 = hash(i + vec3(0,0,1));
    float n101 = hash(i + vec3(1,0,1));
    float n011 = hash(i + vec3(0,1,1));
    float n111 = hash(i + vec3(1,1,1));

    float x00 = mix(n000, n100, f.x);
    float x10 = mix(n010, n110, f.x);

    float x01 = mix(n001, n101, f.x);
    float x11 = mix(n011, n111, f.x);

    float y0 = mix(x00, x10, f.y);
    float y1 = mix(x01, x11, f.y);

    return mix(y0, y1, f.z);
}

float fbm(vec3 p) {
    float value = 0.0;
    float amplitude = 0.5;

    for (int i = 0; i < 4; i++) {
        value += noise(p) * amplitude;

        p *= 2.0;
        amplitude *= 0.5;
    }

    return value;
}

// --------------------------------------------------
// TRIPLANAR WEIGHTS
// --------------------------------------------------

vec3 get_triplanar_weights(vec3 normal) {
    vec3 weights = pow(
        abs(normal),
        vec3(triplanar_blend)
    );

    return weights / max(
        weights.x + weights.y + weights.z,
        0.0001
    );
}

// --------------------------------------------------
// FRAGMENT
// --------------------------------------------------

void fragment() {

    // World-space coordinates
    vec3 world_pos = world_position;

    vec3 world_n = normalize(world_normal);

    // Triplanar blending
    vec3 weights = get_triplanar_weights(world_n);

    // Projection planes
    vec2 uv_x = world_pos.zy * triplanar_scale;
    vec2 uv_y = world_pos.xz * triplanar_scale;
    vec2 uv_z = world_pos.xy * triplanar_scale;

    // --------------------------------------------------
    // DISTANCE-AWARE NOISE FILTERING
    // --------------------------------------------------

    float noise_footprint = max(
        max(
            fwidth(uv_x.x * noise_scale) +
            fwidth(uv_x.y * noise_scale),

            fwidth(uv_y.x * noise_scale) +
            fwidth(uv_y.y * noise_scale)
        ),
        fwidth(uv_z.x * noise_scale) +
        fwidth(uv_z.y * noise_scale)
    );

    float noise_visibility = 1.0 - smoothstep(
        detail_fade_start,
        detail_fade_end,
        noise_footprint
    );

    // --------------------------------------------------
    // DIAGONAL STREAKS
    // --------------------------------------------------

    float diagonal_x = uv_x.x + uv_x.y * 0.65;
    float diagonal_y = uv_y.x + uv_y.y * 0.65;
    float diagonal_z = uv_z.x + uv_z.y * 0.65;

    float diagonal =
        diagonal_x * weights.x +
        diagonal_y * weights.y +
        diagonal_z * weights.z;

    float movement =
        diagonal * shimmer_scale
        - TIME * shimmer_speed;

    // Main streaks
    float streak_phase = movement * 6.28318;

    float pattern = sin(streak_phase);

    // Screen-space anti-aliasing
    float streak_aa = clamp(
        fwidth(streak_phase),
        0.001,
        0.5
    );

    float streaks = smoothstep(
        0.45 - streak_aa,
        0.95 + streak_aa,
        pattern
    );

    // Fade details that cannot be represented
    // reliably at the current screen resolution.
    float streak_visibility = 1.0 - smoothstep(
        detail_fade_start,
        detail_fade_end,
        fwidth(streak_phase)
    );

    streaks *= streak_visibility;

    // --------------------------------------------------
    // FINE STREAKS
    // --------------------------------------------------

    float fine_phase =
        movement * 12.0 + TIME * 0.3;

    float fine_pattern = sin(fine_phase);

    float fine_aa = clamp(
        fwidth(fine_phase),
        0.001,
        0.5
    );

    float fine_streaks = smoothstep(
        0.65 - fine_aa,
        0.95 + fine_aa,
        fine_pattern
    );

    float fine_visibility = 1.0 - smoothstep(
        fine_detail_fade_start,
        fine_detail_fade_end,
        fwidth(fine_phase)
    );

    fine_streaks *= fine_visibility;

    // --------------------------------------------------
    // FRESNEL
    // --------------------------------------------------

    float fresnel = pow(
        1.0 - abs(
            dot(
                normalize(NORMAL),
                normalize(VIEW)
            )
        ),
        fresnel_power
    );

    // --------------------------------------------------
    // ANIMATED ORGANIC NOISE
    // --------------------------------------------------

    vec3 noise_x = vec3(
        uv_x * noise_scale,
        TIME * noise_speed
    );

    vec3 noise_y = vec3(
        uv_y * noise_scale,
        TIME * noise_speed
    );

    vec3 noise_z = vec3(
        uv_z * noise_scale,
        TIME * noise_speed
    );

    float distortion_x = fbm(noise_x * 0.7);
    float distortion_y = fbm(noise_y * 0.7);
    float distortion_z = fbm(noise_z * 0.7);

    float noisy_x = fbm(
        noise_x + distortion_x * 2.0
    );

    float noisy_y = fbm(
        noise_y + distortion_y * 2.0
    );

    float noisy_z = fbm(
        noise_z + distortion_z * 2.0
    );

    float noisy =
        noisy_x * weights.x +
        noisy_y * weights.y +
        noisy_z * weights.z;

    // Fade noise towards a neutral value
    // instead of allowing distant noise to flicker.
    noisy = mix(
        0.5,
        noisy,
        noise_visibility
    );

    // --------------------------------------------------
    // DISTORTED RAINBOW
    // --------------------------------------------------

    float hue =
        diagonal * rainbow_scale
        + noisy * noise_strength
        + TIME * rainbow_speed
        + fresnel * fresnel_strength;

    vec3 holo = rainbow(hue);

    // --------------------------------------------------
    // PURPLE UNDERTONE
    // --------------------------------------------------

    vec3 purple = vec3(
        0.35,
        0.12,
        0.65
    );

    holo = mix(
        holo,
        purple,
        purple_tint * 0.35
    );

    // --------------------------------------------------
    // COMBINED GLINT
    // --------------------------------------------------

    float glint = clamp(
        streaks * shimmer_strength
        + fine_streaks * 0.2,
        0.0,
        1.0
    );

    // --------------------------------------------------
    // TRANSPARENCY
    // --------------------------------------------------

    float opacity = clamp(
        (glint * 0.7 + fresnel * 0.3)
        * alpha_strength,
        0.0,
        0.85
    );

    // --------------------------------------------------
    // OUTPUT
    // --------------------------------------------------

    ALBEDO = holo;

    EMISSION = holo * (
        streaks * glow_strength
        + fresnel * glow_strength * 0.3
    );

    ALPHA = opacity;
}