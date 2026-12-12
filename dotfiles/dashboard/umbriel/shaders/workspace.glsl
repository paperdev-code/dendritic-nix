// Horizontal workspace reveal with an amber seam at the wipe front.
uniform vec2 umbriel_workspace_axis;

vec4 animation(vec2 uv) {
    float p = umbriel_clamped_progress;
    vec4 outgoing = umbriel_sample(uv);
    if (p <= 0.0) {
        return outgoing;
    }
    vec4 incoming = umbriel_sample_incoming(uv);
    if (p >= 1.0) {
        return incoming;
    }
    vec2 axis = abs(umbriel_workspace_axis);
    float coord = dot(uv, axis);
    if (umbriel_workspace_axis.x + umbriel_workspace_axis.y < 0.0) {
        coord = 1.0 - coord;
    }
    float lengthPx = max(dot(umbriel_size, axis), 1.0);
    float soft = 1.5 / lengthPx;
    vec4 scene = mix(incoming, outgoing, smoothstep(p - soft, p + soft, coord));
    // Amber seam at the wipe front, antialiased and fading at both ends.
    float q = (coord - p) * lengthPx / 10.0;
    float band = exp(-q * q);
    float fade = smoothstep(0.0, 0.06, p) * (1.0 - smoothstep(0.94, 1.0, p));
    vec3 tint = umbriel_palette_count > 0 ? umbriel_palette_at(0.0).rgb : vec3(1.0, 0.62, 0.18);
    scene.rgb = mix(scene.rgb, tint * scene.a, band * fade * 0.55);
    return scene;
}
