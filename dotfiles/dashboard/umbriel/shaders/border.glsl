// Amber ring for the focused window: hot inner core with a slow sheen.
vec4 border(vec2 uv) {
    vec4 c = umbriel_sample(uv);
    float d = max(umbriel_border_distance(uv), 0.0);
    vec3 tint = umbriel_palette_count > 0 ? umbriel_palette_at(0.0).rgb : vec3(1.0, 0.62, 0.18);
    vec2 centre = umbriel_border_hole.xy + 0.5 * umbriel_border_hole.zw;
    float angle = atan(uv.y - centre.y, uv.x - centre.x);
    float sheen = 0.5 + 0.5 * sin(angle * 2.0 - umbriel_time * 1.7);
    float outer = exp(-d / 12.0) * (0.30 + 0.70 * sheen);
    float core = exp(-d * d / 10.0);
    float glow = clamp(core * 0.55 + outer * 0.55, 0.0, 1.0);
    vec3 amber = mix(tint, vec3(1.0, 0.90, 0.62), core * 0.55);
    return vec4(amber * glow + c.rgb * (1.0 - glow), glow + c.a * (1.0 - glow));
}
