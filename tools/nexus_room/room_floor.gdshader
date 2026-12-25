// Deck material of the NEXUS room: stamped plates of the atlas under the lamp
// pools of the hall.
// Display-space colours, no light nodes, no extra pass.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D albedo_image : source_color, filter_linear_mipmap, repeat_enable;
uniform float brightness : hint_range(0.5, 1.5) = 1.0;
varying vec3 world_at;

void vertex() { world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// Four flat steps, brightest inside.
float pool(float d, float reach) {
    float k = 1.0 - d / reach;
    float aa = max(fwidth(k), 0.002);
    return 0.22 * smoothstep(0.0, aa * 2.0, k) + 0.24 * smoothstep(0.24, 0.24 + aa * 2.0, k)
        + 0.26 * smoothstep(0.46, 0.46 + aa * 2.0, k) + 0.28 * smoothstep(0.66, 0.66 + aa * 2.0, k);
}

// Light on the stamped plates (marked by vertex alpha 0): depth, standing
// shade and the lamp pools, continuous across the joints.
vec3 deck(vec2 p) {
    float depth = smoothstep(7.0, -20.0, p.y);
    float k = mix(1.0, 0.62, depth);
    float ring = length(p - vec2(0.0, -4.75));
    k *= 1.0 - 0.34 * (1.0 - smoothstep(2.36, 2.90, ring));
    vec2 stair = max(abs(p - vec2(-4.95, -8.9)) - vec2(1.55, 4.3), vec2(0.0));
    k *= 1.0 - 0.36 * (1.0 - smoothstep(0.0, 0.75, length(stair)));
    k *= 1.0 - 0.30 * smoothstep(7.6, 9.4, abs(p.x));
    // Lamp pools: exhibit, gate, ceiling rows.
    vec3 lit = vec3(0.50, 0.86, 1.00) * pool(ring - 1.6, 4.4) * 0.34 * (p.y < -4.75 ? 0.55 : 1.0);
    vec2 g = p - vec2(4.55, -17.4);
    lit += vec3(0.50, 0.86, 1.00) * pool(length(g * vec2(1.0, 0.62)), 3.0) * 0.36;
    lit += vec3(0.80, 0.90, 0.96) * pool(length((p - vec2(0.0, 4.6)) * vec2(0.62, 0.55)), 3.6) * 0.16;
    return vec3(k) * (1.0 + 1.5 * lit);
}

void fragment() {
    vec3 tint = COLOR.rgb;
    if (COLOR.a < 0.5) {
        tint *= deck(world_at.xz);
    }
    if (!OUTPUT_IS_SRGB) {
        tint = mix(tint / 12.92, pow((tint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), tint));
    }
    ALBEDO = texture(albedo_image, UV).rgb * tint * brightness;
}
