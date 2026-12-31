shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
// 盾の傷み。盾の部品へ material_overlay で重ねる。機体の材質は変えない。
// ひびは、減るほど数が増えて端までつながる。線の太さは画素で決めるので、離れても同じ太さで読める。
uniform float worn : hint_range(0.0, 1.0) = 0.0;     // 0 = 無傷、1 = 割れた
uniform float dead : hint_range(0.0, 1.0) = 0.0;     // 割れて構えられない間は1。盾全体が灰色に沈む
uniform float flash : hint_range(0.0, 1.0) = 0.0;    // 割れる手前の明滅と、受けた瞬間の光
uniform float cell = 0.17;                           // ひびの升目(m)
uniform vec3 core : source_color = vec3(0.93, 0.99, 1.0);
uniform vec3 rim : source_color = vec3(0.05, 0.09, 0.13);
uniform vec3 ash : source_color = vec3(0.20, 0.22, 0.25);

varying vec3 at;

void vertex() {
    vec3 grow = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
    at = VERTEX * grow / cell;
}

vec3 toss(vec3 p) {
    p = fract(p * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.xxy + p.yxx) * p.zyx);
}

void fragment() {
    vec3 base = floor(at - 0.5);
    float near1 = 9.0;
    float near2 = 9.0;
    vec3 who = vec3(0.0);
    vec3 also = vec3(0.0);
    for (int i = 0; i < 8; i++) {
        vec3 g = base + vec3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1));
        vec3 d = g + 0.15 + 0.7 * toss(g) - at;
        float r = dot(d, d);
        if (r < near1) {
            near2 = near1; also = who;
            near1 = r; who = g;
        } else if (r < near2) {
            near2 = r; also = g;
        }
    }
    float edge = (sqrt(near2) - sqrt(near1)) * cell;                       // 境目までのおよその距離(m)
    float dot_size = -VERTEX.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);   // 1画素の大きさ(m)
    float chance = toss(who + also).x;                                     // 境目ごとに、入り始める傷みが違う
    float open = clamp((worn * 1.25 - 0.12 - chance) * 4.0, 0.0, 1.0);
    float wide = dot_size * (1.4 + 1.6 * open);
    float line = open > 0.0 ? 1.0 - smoothstep(wide, wide + dot_size, edge) : 0.0;
    float dark = open > 0.0 ? 1.0 - smoothstep(wide + dot_size * 1.5, wide + dot_size * 2.5, edge) : 0.0;
    vec3 tint = mix(ash, mix(core, vec3(1.0), flash), step(dark * 0.5, 0.0) * step(0.001, flash));
    tint = mix(tint, rim, dark);
    tint = mix(tint, mix(core, ash * 1.9, dead), line);
    ALBEDO = tint;
    ALPHA = max(max(dead * 0.62, flash * 0.42), max(dark * 0.85, line));
}
