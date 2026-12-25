shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Far skyline. COLOR.rgb is the authored steel, COLOR.a selects the surface:
// 1 plain, 0.5 walls that carry lit windows, 0 self-lit beacons and strips.
uniform vec3 haze_low : source_color = vec3(0.60, 0.70, 0.72);
uniform vec3 haze_high : source_color = vec3(0.39, 0.53, 0.60);
uniform vec2 haze_range = vec2(48.0, 168.0);
uniform vec3 window_tint : source_color = vec3(1.0, 0.80, 0.52);
uniform float window_amount : hint_range(0.0, 1.0) = 0.5;
varying vec3 world_normal;
varying vec3 at;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(17.3, 311.7))) * 4375.85);
}

void vertex() {
    world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
    at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec3 n = normalize(world_normal);
    float key = dot(n, normalize(vec3(-0.55, 0.62, 0.56)));
    // Three flat tones keep the towers solid behind the bright horizon.
    float face = 0.74 + 0.16 * smoothstep(0.02, 0.06, key) + 0.16 * smoothstep(0.50, 0.56, key);
    vec3 tint = COLOR.rgb * face;
    float d = length(VERTEX);
    float air = smoothstep(haze_range.x, haze_range.y, d) * 0.84;
    // Mist gathers at street level, so tall crowns stay darker than the feet.
    air = clamp(air + 0.22 * (1.0 - smoothstep(0.0, 20.0, at.y)) * smoothstep(40.0, 95.0, d), 0.0, 0.93);
    vec3 fog = mix(haze_low, haze_high, smoothstep(14.0, 62.0, at.y));
    vec3 c = mix(tint, fog, air);
    if (COLOR.a < 0.25) {
        c = mix(COLOR.rgb, fog, air * 0.35);
    } else if (COLOR.a < 0.75 && abs(n.y) < 0.5) {
        float u = abs(n.x) > abs(n.z) ? at.z : at.x;
        vec2 grid = vec2(u / 2.1, at.y / 2.9);
        vec2 px = fwidth(grid);
        vec2 q = fract(grid);
        float pane = step(0.24, q.x) * step(q.x, 0.78) * step(0.34, q.y) * step(q.y, 0.70);
        float on = step(1.0 - 0.17 * window_amount, hash(floor(grid)));
        float seen = 1.0 - smoothstep(0.45, 0.95, max(px.x, px.y));
        c = mix(c, mix(window_tint, fog, air * 0.45), pane * on * seen * 0.9);
    }
    ALBEDO = c;
}
