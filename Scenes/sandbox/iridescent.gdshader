
shader_type spatial;

render_mode blend_mix, depth_draw_never, cull_back;

// Enchantment streaks
uniform float shimmer_speed = 0.35;
uniform float shimmer_scale = 3.5;
uniform float shimmer_strength = 0.7;

// Rainbow
uniform float rainbow_speed = 0.18;
uniform float rainbow_scale = 2.5;

// Organic noise
uniform float noise_scale = 4.0;
uniform float noise_speed = 0.15;
uniform float noise_strength = 0.75;

// Camera angle
uniform float fresnel_strength = 0.8;
uniform float fresnel_power = 2.5;

// Appearance
uniform float alpha_strength = 0.65;
uniform float glow_strength = 0.5;
uniform float purple_tint = 0.2;

// Triplanar
uniform float triplanar_scale = 1.0;
uniform float triplanar_blend = 4.0;

// Rainbow generator
vec3 rainbow(float t) {
    return 0.5 + 0.5 * cos(
        6.28318 * (
            t + vec3(0.0, 0.33, 0.67)
        )
    );
}

// Procedural noise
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

    return mix(
        mix(
            mix(hash(i), hash(i + vec3(1,0,0)), f.x),
            mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x),
            f.y
        ),
        mix(
            mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x),
            mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x),
            f.x
        ),
        f.z
    );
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

// Triplanar coordinate blending
vec3 get_triplanar_weights(vec3 normal) {
    vec3 weights = pow(abs(normal), vec3(triplanar_blend));
    return weights / max(
        weights.x + weights.y + weights.z,
        0.0001
    );
}

void fragment() {

    // World-space coordinates
    vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

    // World-space normal
    vec3 world_normal = normalize(
        mat3(MODEL_MATRIX) * NORMAL
    );

    // Triplanar blending weights
    vec3 weights = get_triplanar_weights(world_normal);

    // Three projection planes
    vec2 uv_x = world_pos.zy * triplanar_scale;
    vec2 uv_y = world_pos.xz * triplanar_scale;
    vec2 uv_z = world_pos.xy * triplanar_scale;

    // Diagonal Minecraft-style bands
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

    float pattern = sin(movement * 6.28318);

    float streaks = smoothstep(
        0.45,
        0.95,
        pattern
    );

    float fine_pattern = sin(
        movement * 12.0 + TIME * 0.3
    );

    float fine_streaks = smoothstep(
        0.65,
        0.95,
        fine_pattern
    );

    // Camera-angle iridescence
    float fresnel = pow(
        1.0 - abs(
            dot(normalize(NORMAL), normalize(VIEW))
        ),
        fresnel_power
    );

    // Triplanar animated organic noise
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

    // Distorted rainbow
    float hue =
        diagonal * rainbow_scale
        + noisy * noise_strength
        + TIME * rainbow_speed
        + fresnel * fresnel_strength;

    vec3 holo = rainbow(hue);

    // Purple enchantment undertone
    vec3 purple = vec3(0.35, 0.12, 0.65);

    holo = mix(
        holo,
        purple,
        purple_tint * 0.35
    );

    // Combined glint
    float glint = clamp(
        streaks * shimmer_strength
        + fine_streaks * 0.2,
        0.0,
        1.0
    );

    // Transparency
    float opacity = clamp(
        (glint * 0.7 + fresnel * 0.3)
        * alpha_strength,
        0.0,
        0.85
    );

    // Output overlay color
    ALBEDO = holo;

    // Holographic glow
    EMISSION = holo * (
        streaks * glow_strength
        + fresnel * glow_strength * 0.3
    );

    ALPHA = opacity;
}
