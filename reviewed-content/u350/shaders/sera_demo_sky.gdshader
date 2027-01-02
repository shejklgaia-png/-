shader_type spatial;
// 霞と雲間の光は遠景の色にだけ合成。機体・照準・UIの前に膜を置かない。
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform highp vec3 day_axis;
uniform vec3 day_tint;
uniform vec3 sky_fill;
uniform vec4 weather;
uniform highp vec2 sun_along;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying highp vec3 sight;

void vertex() {
    if (abs(COLOR.a - 0.5) < 0.2) {
        VERTEX += CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
    }
    sight = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

void fragment() {
    vec3 ray = normalize(sight);
    vec2 crosswind = vec2(-sun_along.y, sun_along.x);
    float along = dot(ray.xz, crosswind);
    float drift = weather.x * TIME;
    float veil = texture(grain, vec2(along * 0.87 + drift, ray.y * 2.1 + 0.53)).r;
    float dust = texture(grain, vec2(along * 1.8 - drift * 0.48, ray.y * 6.2 + veil * 0.3)).r;
    float toward = max(0.0, dot(ray, day_axis));
    float halo = smoothstep(0.78, 1.0, toward);
    float low = 1.0 - smoothstep(0.02, 0.26, abs(ray.y - 0.025));
    float sky = smoothstep(0.08, 0.36, ray.y);
    float gap = smoothstep(0.34, 0.70, veil * 0.75 + dust * 0.25);
    float scattering = (0.12 + 0.19 * halo) * gap + 0.046 * dust;
    vec3 base = COLOR.rgb * mix(sky_fill * 0.84 + 0.12, vec3(1.0), low);
    base *= 1.0 - (0.10 + 0.22 * weather.w) * (1.0 - gap) * (0.36 + 0.64 * sky);
    vec3 haze = day_tint * (weather.y * low * scattering + 0.095 * halo * halo);
    // 地平近くの太陽だけ白く。上空は見上げた時にも白い文字を残す。
    haze += day_tint * (0.15 * smoothstep(0.991, 1.0, toward) * (0.4 + gap));
    ALBEDO = base + haze * (1.0 - 0.75 * sky);
}
