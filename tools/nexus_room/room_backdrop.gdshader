// Backdrop of the NEXUS room: deck, walls, ceiling. Kept apart from the
// machines so that it can stand back: stamped detail fades and one even tone
// takes over with distance. Lamps keep their colour.
// Display-space colours, no light nodes, no extra pass.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D albedo_image : source_color, filter_linear_mipmap, repeat_enable;
uniform float brightness : hint_range(0.5, 1.5) = 1.0;
// Even tones, display space: rear wall, slab behind the exhibit, side walls
// and far deck, ceiling.
uniform vec3 rear_tone = vec3(0.040, 0.062, 0.086);
uniform vec3 slab_tone = vec3(0.175, 0.232, 0.285);
// Brightness of the leaf paint as baked.
uniform float leaf_paint = 0.1501;
uniform vec3 side_tone = vec3(0.185, 0.245, 0.300);
uniform vec3 roof_tone = vec3(0.095, 0.130, 0.165);
// Hue of each zone at unit brightness.
uniform vec3 wall_tint = vec3(1.0);
uniform vec3 deck_tint = vec3(1.0);
uniform vec3 roof_tint = vec3(1.0);
varying vec3 world_at;

void vertex() { world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// Four flat steps, brightest inside.
float pool(float d, float reach) {
    float k = 1.0 - d / reach;
    float aa = max(fwidth(k), 0.002);
    return 0.22 * smoothstep(0.0, aa * 2.0, k) + 0.24 * smoothstep(0.24, 0.24 + aa * 2.0, k)
        + 0.26 * smoothstep(0.46, 0.46 + aa * 2.0, k) + 0.28 * smoothstep(0.66, 0.66 + aa * 2.0, k);
}

// Light on the stamped plates (marked by vertex alpha 0): standing shade and
// the lamp pools, continuous across the joints.
vec3 deck(vec2 p, out vec3 glow) {
    float k = mix(1.0, 0.80, smoothstep(7.0, -20.0, p.y));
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
    glow = 1.0 + 1.5 * lit;
    return vec3(k) * glow;
}

void fragment() {
    float depth = smoothstep(5.0, -22.0, world_at.z);
    float high = smoothstep(7.6, 9.0, world_at.y);
    float rear = 1.0 - step(-25.9, world_at.z);
    float slab = rear * step(-3.5, world_at.x) * step(world_at.x, 3.4) * step(world_at.y, 5.31);
    vec3 art = texture(albedo_image, UV).rgb;
    vec3 plain = textureLod(albedo_image, UV, 4.0).rgb;
    float lamp = smoothstep(0.50, 0.66, max(max(COLOR.r, COLOR.g), COLOR.b) * max(max(art.r, art.g), art.b));
    float keep = mix(mix(0.85, 0.45, depth), 0.60, high);
    float amount = mix(mix(0.06, 0.55, depth), 0.40, high);
    // The side walls close down towards the rear, so that gate and archive
    // stand against dark on every side.
    float shut = smoothstep(-11.0, -23.0, world_at.z) * smoothstep(0.25, 0.60, world_at.y);
    vec3 even = mix(mix(side_tone, rear_tone, shut), roof_tone, high);
    amount = mix(amount, 0.80, shut);
    keep = mix(keep, 0.35, rear);
    amount = mix(amount, 0.82, rear);
    // The door keeps its relief: tone of the paint against that of a leaf.
    vec3 leaf = slab_tone * clamp(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)) / leaf_paint, 0.40, 1.70);
    even = mix(mix(even, rear_tone, rear), leaf, slab);
    art = mix(mix(plain, art, keep), art, lamp);
    vec3 tint = COLOR.rgb;
    vec3 glow = vec3(1.0);
    if (COLOR.a < 0.5) {
        tint *= deck(world_at.xz, glow);
    }
    amount *= 1.0 - lamp;
    vec3 zone = mix(mix(deck_tint, wall_tint, smoothstep(0.20, 0.30, world_at.y)), roof_tint, high);
    zone *= pow(glow / dot(glow, vec3(0.299, 0.587, 0.114)), vec3(1.6));
    if (!OUTPUT_IS_SRGB) {
        tint = mix(tint / 12.92, pow((tint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), tint));
        even = mix(even / 12.92, pow((even + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), even));
    }
    vec3 paint = mix(art * tint, even, amount);
    // Same brightness, hue of the zone. Lamps and their pools keep their own.
    float level = pow(dot(pow(paint, vec3(OUTPUT_IS_SRGB ? 1.0 : 1.0 / 2.2)), vec3(0.299, 0.587, 0.114)), OUTPUT_IS_SRGB ? 1.0 : 2.2);
    // The deepest darks keep no hue.
    float shown = OUTPUT_IS_SRGB ? level : pow(level, 1.0 / 2.2);
    zone = mix(vec3(1.0), zone, smoothstep(0.02, 0.07, shown));
    vec3 zoned = level * pow(zone, vec3(OUTPUT_IS_SRGB ? 1.0 : 2.2));
    ALBEDO = mix(paint, zoned, 0.88 * (1.0 - lamp)) * brightness;
}
