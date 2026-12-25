// Shell material of the NEXUS room: plain castings, and the deck (marked by
// vertex alpha 0) with its plates, walkway and lamp pools computed in place.
// Display-space colours, no light nodes, no extra pass.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D albedo_image : source_color, filter_linear_mipmap, repeat_enable;
uniform float brightness : hint_range(0.5, 1.5) = 1.0;
varying vec3 world_at;

void vertex() { world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float hash2(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

float line(float at, float target, float half_width) {
    float d = abs(at - target);
    float aa = max(fwidth(at), 0.0005);
    return (1.0 - smoothstep(half_width - aa * 0.5, half_width + aa, d)) * min(1.0, half_width * 2.0 / aa);
}

// Four flat steps, brightest inside.
float pool(float d, float reach) {
    float k = 1.0 - d / reach;
    float aa = max(fwidth(k), 0.002);
    return 0.22 * smoothstep(0.0, aa * 2.0, k) + 0.24 * smoothstep(0.24, 0.24 + aa * 2.0, k)
        + 0.26 * smoothstep(0.46, 0.46 + aa * 2.0, k) + 0.28 * smoothstep(0.66, 0.66 + aa * 2.0, k);
}

vec3 deck(vec2 p) {
    // The hall recedes: near plates are light, the far end stays quiet
    // behind the exhibit.
    float depth = smoothstep(7.0, -20.0, p.y);
    vec3 base = mix(vec3(0.282, 0.323, 0.355), vec3(0.165, 0.195, 0.222), depth);
    bool behind = abs(p.x) < 2.6 && p.y < -7.0;
    vec2 pitch = vec2(3.0, behind ? 6.0 : 3.0);
    vec2 shift = vec2(1.5, behind ? 1.0 : 1.0);
    vec2 cell = floor((p + shift) / pitch);
    float tone = behind ? 1.0 : 0.90 + 0.18 * hash2(cell);
    vec3 c = base * tone;
    vec2 local = (fract((p + shift) / pitch) - 0.5) * pitch;
    float joint = max(line(abs(local.x), pitch.x * 0.5, behind ? 0.0 : 0.030), line(abs(local.y), pitch.y * 0.5, 0.030));
    c *= 1.0 - 0.42 * joint * (behind ? 0.6 : 1.0);
    // Walkway: from the entrance to the exhibit, then from its right to the gate.
    float walk = (1.0 - step(0.92, abs(p.x))) * step(-1.55, p.y);
    vec2 a = vec2(2.75, -6.3);
    vec2 b = vec2(4.30, -18.2);
    vec2 along = normalize(b - a);
    vec2 q = p - a;
    float run = dot(q, along);
    float side = abs(dot(q, vec2(-along.y, along.x)));
    float spur = (1.0 - step(0.80, side)) * step(0.0, run) * step(run, length(b - a));
    c = mix(c, c * 1.16 + vec3(0.010), max(walk, spur));
    vec3 brass = vec3(0.560, 0.480, 0.320);
    float edge = line(abs(p.x), 0.98, 0.030) * step(-1.55, p.y);
    edge = max(edge, line(side, 0.86, 0.030) * step(0.0, run) * step(run, length(b - a)));
    c = mix(c, brass * mix(0.95, 0.55, depth), edge * 0.85);
    // Standing shade where castings meet the deck.
    float ring = length(p - vec2(0.0, -4.75));
    c *= 1.0 - 0.34 * (1.0 - smoothstep(2.30, 2.72, ring));
    vec2 stair = max(abs(p - vec2(-4.95, -8.9)) - vec2(1.55, 4.3), vec2(0.0));
    c *= 1.0 - 0.36 * (1.0 - smoothstep(0.0, 0.75, length(stair)));
    c *= 1.0 - 0.30 * smoothstep(7.6, 9.4, abs(p.x));
    // Lamp pools: exhibit, gate, ceiling rows.
    vec3 lit = vec3(0.50, 0.86, 1.00) * pool(ring - 1.6, 4.4) * 0.34 * (p.y < -4.75 ? 0.55 : 1.0);
    vec2 g = p - vec2(4.55, -17.4);
    lit += vec3(0.50, 0.86, 1.00) * pool(length(g * vec2(1.0, 0.62)), 3.0) * 0.36;
    float rows = pool(length(vec2(abs(p.x) - 4.2, mod(p.y + 0.75, 7.75) - 3.87) * vec2(1.0, 0.70)), 3.4);
    lit += vec3(0.80, 0.90, 0.96) * rows * 0.16 * (1.0 - depth * 0.5) * (behind ? 0.0 : 1.0);
    lit += vec3(0.86, 0.93, 0.97) * pool(length((p - vec2(0.0, 4.6)) * vec2(0.62, 0.55)), 3.6) * 0.14;
    return c * (1.0 + 1.5 * lit) + lit * 0.030;
}

void fragment() {
    vec3 tint = COLOR.rgb;
    if (COLOR.a < 0.5) {
        tint = deck(world_at.xz);
    }
    if (!OUTPUT_IS_SRGB) {
        tint = mix(tint / 12.92, pow((tint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), tint));
    }
    ALBEDO = (COLOR.a < 0.5 ? vec3(1.0) : texture(albedo_image, UV).rgb) * tint * brightness;
}
