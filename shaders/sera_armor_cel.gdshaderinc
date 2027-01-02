// Device-wide preference registered in project.godot; 1.0 preserves the authored look.
global uniform float sera_cel_strength;

// ARIA R7, expressed in GL Compatibility display colour. Use view space so
// the key and reflected strips read from both the chase and preview cameras.
// The supplied geometric normal keeps each facet flat, including mirrored parts.
// No scene textures, depth reads, extra lights or additional draw passes.
vec3 sera_armor_cel(vec3 pigment, vec3 normal_view, float metalness,
        float gloss, float highlight_mask, bool baked) {
    vec3 n = normal_view.z < 0.0 ? -normal_view : normal_view;
    float key = dot(n, normalize(vec3(-0.71, 0.73, 0.44)));
    // Continuous flat-face lighting retains form and baked texture at 0%.
    float soft_shade = mix(0.55, 1.05, clamp(key * 0.5 + 0.5, 0.0, 1.0));
    if (baked) {
        soft_shade = mix(1.0, soft_shade, 0.58);
    }
    vec3 neutral = pigment * soft_shade;
    if (sera_cel_strength <= 0.0) {
        return neutral;
    }
    float low_band = smoothstep(-0.27, -0.18, key);
    float mid_band = smoothstep(0.095, 0.18, key);
    float high_band = smoothstep(0.55, 0.61, key);
    // Deepen shadow bands while retaining the original sunlit level (1.012).
    float shade = 0.360 + 0.148 * low_band + 0.275 * mid_band
        + 0.229 * high_band + 0.064 * key;
    // Keep the direction-painted 96x32 atlas from receiving full shadow twice.
    if (baked) {
        shade = mix(1.0, shade, 0.58);
    }
    float lum = dot(pigment, vec3(0.30, 0.60, 0.10));
    float pale = smoothstep(0.47, 0.69, lum);
    float chroma = max(pigment.r, max(pigment.g, pigment.b))
        - min(pigment.r, min(pigment.g, pigment.b));
    // Temper the grey shell, but keep player-selected paints and insignia.
    vec3 base = mix(vec3(lum), pigment, 0.65 + 0.35 * smoothstep(0.06, 0.26, chroma));
    vec3 dark = vec3(0.024, 0.020, 0.034) + base * (shade * 0.85 + 0.056);
    vec3 ivory = base * shade + vec3(0.038, 0.024, 0.039) * (1.0 - high_band);
    vec3 paint = mix(dark, ivory, pale);
    float silk = smoothstep(0.55, 0.88, dot(n, normalize(vec3(0.83, 0.61, 0.12))));
    float graze = clamp(1.0 - n.z, 0.0, 1.0);
    vec3 ray = reflect(vec3(0.0, 0.0, -1.0), n);
    float strip = smoothstep(0.944, 0.979, dot(ray, normalize(vec3(-0.92, 0.49, -0.20))));
    float sheen = smoothstep(0.91, 0.96, dot(ray, normalize(vec3(-0.70, 0.81, 0.25))));
    vec3 edge = vec3(0.062, 0.079, 0.098)
        * (silk + 0.72 * graze * graze * graze) * (0.67 + pale * 0.62);
    edge += vec3(0.037, 0.041, 0.050)
        * smoothstep(0.68, 0.94, dot(n, normalize(vec3(0.70, 0.65, -0.10)))) * (0.6 + 0.4 * pale);
    vec3 shine = vec3(0.158, 0.167, 0.178) * strip * (0.58 + metalness)
        + vec3(0.075, 0.074, 0.079) * sheen * (0.48 + metalness + 0.22 * pale);
    paint += (edge + shine * gloss) * highlight_mask;
    paint += smoothstep(0.37, 0.95, key) * vec3(0.036, 0.024, 0.013) * (0.56 + metalness);
    paint += vec3(0.012, 0.018, 0.026) * smoothstep(-0.84, -0.20, key) * (1.0 - high_band);
    if (pigment.r > 1.5 * pigment.g) {
        paint = mix(base, pigment, 0.62) * (0.71 + 0.28 * shade);
    }
    // Ink and near-black vents should never flash white at grazing angles.
    vec3 cel = mix(pigment * shade, paint, smoothstep(0.012, 0.085, lum));
    return mix(neutral, cel, clamp(sera_cel_strength, 0.0, 1.0));
}

// KRG R04: cool lacquer on the two shell materials, warm highlights on bronze.
// View-space reflection bands follow the camera without a cubemap or extra pass.
vec3 sera_raven_finish(vec3 shaded, vec3 pigment, vec3 normal_view,
        int surface_id, float gloss, float wear_mask, float custom_paint) {
    vec3 n = normal_view.z < 0.0 ? -normal_view : normal_view;
    float key = dot(n, normalize(vec3(-0.71, 0.73, 0.44)));
    float lit = smoothstep(0.14, 0.48, key);
    float shade = mix(0.61, 1.09, lit);
    float bronze = surface_id == 3 ? 1.0 : 0.0;
    vec3 tint = mix(vec3(0.91, 0.96, 1.02), vec3(1.16, 1.01, 0.84), bronze);
    vec3 spec = mix(vec3(0.77, 0.88, 1.0), vec3(1.0, 0.76, 0.45), bronze);
    vec3 ray = reflect(vec3(0.0, 0.0, -1.0), n);
    float band = abs(dot(ray, normalize(vec3(0.32, 0.93, 0.18))) - 0.61);
    float ribbon = (1.0 - smoothstep(0.018, 0.12, band)) * smoothstep(-0.3, 0.45, ray.z);
    float graze = 1.0 - clamp(n.z, 0.0, 1.0);
    float rim = graze * graze * smoothstep(-0.32, 0.66, n.y + 0.65 * n.x);
    float clearcoat = (0.32 * ribbon + 0.26 * rim + 0.055 * lit) * gloss * wear_mask;
    float visible = smoothstep(0.035, 0.18, max(pigment.r, max(pigment.g, pigment.b)));
    vec3 finish_color = shaded * shade * mix(tint, vec3(1.0), custom_paint)
        + mix(spec, vec3(0.86), custom_paint) * clearcoat;
    return mix(shaded, finish_color, visible * clamp(sera_cel_strength, 0.0, 1.0));
}

// World-fixed palette grade for architecture and terrain. No view direction,
// light sampling, screen reads or new pass. Native-lit callers still receive
// their existing directional/spot lighting after this low-contrast grade.
vec3 sera_world_cel(vec3 pigment, vec3 world_normal, float strength, float gloss) {
    float amount = clamp(strength * sera_cel_strength, 0.0, 1.0);
    if (amount <= 0.0) {
        return pigment;
    }
    vec3 n = normalize(world_normal);
    float key = dot(n, normalize(vec3(-0.45, 0.65, 0.70)));
    float low = smoothstep(-0.28, -0.18, key);
    float mid = smoothstep(0.08, 0.18, key);
    float high = smoothstep(0.52, 0.62, key);
    float shade = 0.76 + 0.12 * low + 0.10 * mid + 0.06 * high;
    float bounce = (1.0 - mid) * smoothstep(-0.7, 0.3,
        dot(n, normalize(vec3(0.75, 0.35, -0.45))));
    vec3 tint = mix(vec3(1.0), vec3(0.95, 0.99, 1.07), bounce * 0.50);
    float edge = smoothstep(0.72, 0.92,
        dot(n, normalize(vec3(0.80, 0.58, 0.12))));
    vec3 graded = pigment * (shade * tint + vec3(0.07, 0.08, 0.10) * edge * gloss);
    return mix(pigment, graded, amount);
}
