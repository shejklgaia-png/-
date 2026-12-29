// 機体の塗りの中身。平らな面は vertex() の最後の頂点で1回、曲面と光沢の面は fragment() の画素ごとに、同じ式で計算する。
// 入力: n(視線座標の向き) w(場面の向き) pigment gloss rim lit / 出力: paint shade key
// 光の式は sera_armor_cel.gdshaderinc の sera_armor_cel と同じ(baked なし)。片方を直したら、もう片方も直す。
// 同じ式を2か所で使うため、1つの定義にしてある(同じファイルの2回目の読み込みは無視される)。
#define WORKS_COAT \
    float key = mix(dot(n, vec3(-0.6400, 0.6580, 0.3966)), dot(w, vec3(-0.4264, 0.6159, 0.6633)), world_key); \
    float low_band = smoothstep(-0.27, -0.18, key); \
    float mid_band = smoothstep(0.095, 0.18, key); \
    float high_band = smoothstep(0.55, 0.61, key); \
    shade = 0.492 + 0.115 * low_band + 0.223 * mid_band + 0.182 * high_band + 0.064 * key; \
    float lum = dot(pigment, vec3(0.30, 0.60, 0.10)); \
    float pale = smoothstep(0.47, 0.69, lum); \
    float chroma = max(pigment.r, max(pigment.g, pigment.b)) - min(pigment.r, min(pigment.g, pigment.b)); \
    vec3 base = mix(vec3(lum), pigment, 0.65 + 0.35 * smoothstep(0.06, 0.26, chroma)); \
    vec3 dark = vec3(0.024, 0.020, 0.034) + base * (shade * 0.85 + 0.056); \
    vec3 ivory = base * shade + vec3(0.038, 0.024, 0.039) * (1.0 - high_band); \
    vec3 paint = mix(dark, ivory, pale); \
    float silk = smoothstep(0.55, 0.88, dot(n, vec3(0.8023, 0.5896, 0.1160))); \
    float graze = clamp(1.0 - n.z, 0.0, 1.0); \
    vec3 ray = reflect(vec3(0.0, 0.0, -1.0), n); \
    float strip = smoothstep(0.944, 0.979, dot(ray, vec3(-0.8668, 0.4617, -0.1884))); \
    float sheen = smoothstep(0.91, 0.96, dot(ray, vec3(-0.6366, 0.7366, 0.2274))); \
    vec3 edge = vec3(0.062, 0.079, 0.098) * (silk + 0.72 * graze * graze * graze) * (0.67 + pale * 0.62); \
    edge += vec3(0.037, 0.041, 0.050) * smoothstep(0.68, 0.94, dot(n, vec3(0.7300, 0.6779, -0.1043))) * (0.6 + 0.4 * pale); \
    vec3 shine = vec3(0.158, 0.167, 0.178) * strip * 0.90 + vec3(0.075, 0.074, 0.079) * sheen * (0.80 + 0.22 * pale); \
    paint += edge + shine * gloss * 2.0; \
    paint += smoothstep(0.37, 0.95, key) * vec3(0.036, 0.024, 0.013) * 0.88; \
    paint += vec3(0.012, 0.018, 0.026) * smoothstep(-0.84, -0.20, key) * (1.0 - high_band); \
    paint += vec3(0.038, 0.041, 0.046) * rim * (0.4 + pale); \
    paint = mix(pigment * shade, paint, smoothstep(0.012, 0.085, lum)); \
    paint = mix(pigment * mix(0.55, 1.05, clamp(key * 0.5 + 0.5, 0.0, 1.0)), paint, clamp(sera_cel_strength, 0.0, 1.0)); \
    paint = mix(paint, burnt.rgb * (0.55 + shade * 0.6), burnt.a); \
    vec3 lamp = pigment * lamp_color; \
    lamp = mix(pigment * 0.16, lamp, clamp(lamp_power, 0.0, 1.0)); \
    lamp = mix(lamp, vec3(1.0), clamp((lamp_power - 1.0) * 0.2, 0.0, 0.8)); \
    paint = mix(paint, lamp, lit); \
    paint = mix(paint, mix(paint * 0.55, vec3(0.090, 0.129, 0.184), 0.35), far_amount); \
    paint = mix(paint, mix(vec3(0.090, 0.129, 0.184), vec3(0.439, 0.537, 0.604), far_haze_light), far_haze * 0.75); \
    paint = mix(paint, glow_over.rgb, glow_over.a * (1.0 - lit) * clamp(0.35 + 0.65 * (1.0 - pale), 0.0, 1.0)); \
    paint += vec3(1.0, 0.52, 0.10) * open_glow;
