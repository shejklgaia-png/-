// ネオンの色ガラス。uv は面の上の長さ(模様1枚=約16cm)。追加の描画回数はなし、読む絵は1枚を2回だけ。
vec2 neon_glass_shift(vec3 p, vec2 uv, vec3 n, vec3 v, float depth) {
    vec3 px = dFdx(p);
    vec3 py = dFdy(p);
    vec2 ux = dFdx(uv);
    vec2 uy = dFdy(uv);
    vec3 a = cross(py, n);
    vec3 b = cross(n, px);
    float d = dot(px, a);
    if (abs(d) < 1e-12) {
        return vec2(0.0);
    }
    vec3 w = -(v - n * dot(v, n)) * depth;      // 奥へ進んだ視線の、面に沿うずれ
    return vec2(dot(a * ux.x + b * uy.x, w), dot(a * ux.y + b * uy.y, w)) / d;
}

vec4 neon_glass(vec3 tint, vec3 n, vec3 v, vec3 p, vec2 uv, sampler2D tex, float clear_a, float rim_a) {
    float facing = clamp(abs(dot(n, v)), 0.0, 1.0);
    float edge = 1.0 - facing;
    vec2 u1 = uv + neon_glass_shift(p, uv, n, v, 0.030);
    vec3 deep = texture(tex, u1).rgb;
    vec3 near = texture(tex, uv * 1.9 + 0.37).rgb;
    float key = dot(n, normalize(vec3(-0.55, 0.78, 0.40)));
    // 顔料: 暗い所も濁らせず、光の側はわずかに白へ寄せる
    float lit = 0.70 + 0.40 * smoothstep(-0.55, 0.85, key) + 0.46 * (deep.g - 0.5) + 0.26 * (deep.b - 0.5);
    lit *= mix(1.40, 0.86, smoothstep(0.42, 0.96, facing) * (0.72 + 0.5 * (0.5 - deep.b)));   // 真正面は奥が深く、暗い
    vec3 col = tint * lit;
    float vein = deep.r * smoothstep(0.10, 0.45, facing);
    col += tint * vein * 0.42 + vec3(0.05, 0.02, 0.03) * vein;
    // 縁に回る光: 細く明るい輪郭
    float rim = smoothstep(0.34, 0.74, edge);
    col = mix(col, tint * 1.16 + vec3(0.03, 0.0, 0.02), rim * 0.92);
    col = mix(col, tint * 0.92 + vec3(0.34, 0.24, 0.30), smoothstep(0.80, 0.97, edge) * smoothstep(-0.75, 0.35, key) * 0.80);
    // 映り込み: 細く鋭い線と点だけ。広い白い面は作らない
    vec3 r = reflect(-v, normalize(n + vec3(near.g - 0.5, near.b - 0.5, 0.0) * 0.020));
    vec3 l0 = normalize(vec3(-0.52, 0.72, 0.46));
    float s0 = smoothstep(0.984, 0.994, dot(r, l0));
    float band = smoothstep(0.040, 0.010, abs(r.x - 0.80)) * smoothstep(-0.45, 0.25, r.y) * 0.58;
    band = max(band, smoothstep(0.032, 0.008, abs(r.x + 0.90)) * smoothstep(-0.55, 0.10, r.y) * 0.50);
    // 上の縁のすぐ内側に走る、鋭い白い線(原画の兜、胸、腿のつや)
    float crest = smoothstep(0.60, 0.65, edge) * (1.0 - smoothstep(0.74, 0.79, edge)) * smoothstep(0.42, 0.62, key);
    float glint = max(s0, max(band, crest));
    col = mix(col, mix(tint, vec3(1.0), 0.90), clamp(glint, 0.0, 1.0) * 0.94);
    float a = mix(clear_a, rim_a, smoothstep(0.14, 0.62, edge));
    a = max(a, clear_a + vein * 0.42 + (deep.g - 0.5) * 0.22);
    return vec4(col, clamp(max(a, glint * 0.92), 0.0, 1.0));
}
