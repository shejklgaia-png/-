shader_type spatial;
// Rain-soaked yard. Dark steel-grey earth, standing water and tyre ruts are
// computed here; lamp light from the three buildings lies on it as flat pools
// and long reflections in the water. No textures.
render_mode diffuse_lambert, specular_disabled;
uniform vec4 pools[4];
uniform vec4 pool_tint[4];
uniform vec4 trails[4];
// Horizontal direction from the ground towards the camera.
uniform vec2 toward_camera = vec2(-0.611, 0.792);
varying vec3 world_at;

void vertex() { world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
    vec2 i = floor(p), u = fract(p);
    u = u * u * (3.0 - 2.0 * u);
    return mix(mix(hash2(i), hash2(i + vec2(1, 0)), u.x), mix(hash2(i + vec2(0, 1)), hash2(i + 1.0), u.x), u.y);
}
vec2 segment(vec2 p, vec4 s) {
    vec2 v = s.zw - s.xy;
    float k = clamp(dot(p - s.xy, v) / max(dot(v, v), 0.0001), 0.0, 1.0);
    vec2 d = p - (s.xy + v * k);
    // x: distance, y: signed offset across the track
    return vec2(length(d), dot(d, normalize(vec2(-v.y, v.x) + vec2(0.00001))));
}

void fragment() {
    vec2 xz = world_at.xz;
    float wide = noise2(xz * 0.23) + 0.32 * noise2(xz * 0.83 + 7.0);
    float fine = noise2(xz * 2.7) * 0.6 + noise2(xz * 7.1) * 0.4;
    float rut = 0.0;
    float worn = 0.0;
    for (int i = 0; i < 4; i++) {
        vec2 q = segment(xz, trails[i]);
        worn = max(worn, 1.0 - smoothstep(0.6, 2.2, q.x + fine * 0.5));
        float wheel = abs(abs(q.y) - 0.52);
        rut = max(rut, (1.0 - smoothstep(0.10, 0.22, wheel)) * (1.0 - step(1.2, q.x)));
    }
    vec3 dry = mix(vec3(0.128, 0.150, 0.170), vec3(0.200, 0.224, 0.245), clamp(0.55 * wide + 0.34 * worn - 0.12, 0.0, 1.0));
    dry *= 0.88 + 0.24 * fine;
    dry *= 1.0 - 0.16 * rut * smoothstep(0.30, 0.55, fine);
    float water = smoothstep(0.86, 0.90, wide + 0.10 * noise2(xz * 1.9) + 0.10 * rut - 0.10 * worn);
    vec3 pond = mix(vec3(0.115, 0.145, 0.172), vec3(0.215, 0.258, 0.295), smoothstep(0.92, 1.28, wide));
    vec3 lit = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        vec2 d = xz - pools[i].xy;
        float r = max(pools[i].z, 0.01);
        // 円光は半径1、反射は横0.62×縦2.1まで。外側では両方とも0。
        if (dot(d, d) > 4.84 * r * r) { continue; }
        float level = 1.0 - length(d) / r;
        float pool = 0.34 * smoothstep(0.02, 0.10, level) + 0.30 * smoothstep(0.34, 0.42, level) + 0.36 * smoothstep(0.62, 0.70, level);
        // Water draws the lamp out towards the viewer.
        vec2 q = vec2(dot(d, vec2(-toward_camera.y, toward_camera.x)), dot(d, toward_camera));
        float streak = (1.0 - smoothstep(0.35, 0.62, abs(q.x) / r)) * smoothstep(-0.7, 0.1, q.y / r) * (1.0 - smoothstep(0.9, 2.1, q.y / r));
        float ripple = 1.0;
        if (water > 0.0 && streak > 0.0) {
            ripple = 0.72 + 0.28 * step(0.42, noise2(vec2(xz.x * 1.4, xz.y * 1.4) + vec2(q.y * 2.2, 0.0)));
        }
        lit += pool_tint[i].rgb * pools[i].w * mix(pool * 0.62, max(pool * 0.75, streak * 0.80 * ripple), water);
    }
    vec3 earth = mix(dry, pond, water);
    ALBEDO = earth;
    EMISSION = (earth * 0.8 + vec3(0.27)) * lit;
    ROUGHNESS = 0.9;
}
