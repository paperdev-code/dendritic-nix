// Warm amber screen grade: soft vignette and slow film grain.
const float GRAIN_HZ = 12.0;
const float GRAIN_AMOUNT = 0.028;

vec4 screen(vec2 uv) {
    vec4 c = umbriel_sample(uv);
    vec3 tint = umbriel_palette_count > 0 ? umbriel_palette_at(0.0).rgb : vec3(1.0, 0.63, 0.20);
    vec2 p = uv - 0.5;
    float vignette = smoothstep(0.42, 1.0, length(p) * 1.15);
    vec3 rgb = c.rgb * (1.0 - 0.30 * vignette);
    // Warm the edges instead of crushing them to black.
    rgb += tint * c.a * vignette * 0.05;
    // Faint amber lift on bright pixels.
    float luma = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
    rgb += tint * c.a * smoothstep(0.55, 1.0, luma) * 0.04;
    // Pixel-locked grain, refreshed 12 times a second.
    vec2 cell = floor(uv * umbriel_size);
    vec2 seed = fract(cell * 0.1031 + fract(floor(umbriel_time * GRAIN_HZ) * 0.3719));
    float noise = fract(sin(dot(seed, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    rgb += noise * GRAIN_AMOUNT * c.a;
    // Keep premultiplied alpha: the additive lifts can exceed c.a on bright pixels.
    return vec4(clamp(rgb, 0.0, c.a), c.a);
}
