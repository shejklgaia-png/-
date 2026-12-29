shader_type spatial;
// RENDER_POLICY: HIT_SPARKS; depth_test=on
// 剣の当たり。硬い破片、装甲の欠片、斬れ目の光。1枚の形で、飛ぶ道は当たってからの時間だけで決まる(CPUは形を作り直さない)。
// 座標は画面の向き(x=右、y=上、z=手前)。長さの1 = 元の火花の150画素
// CUSTOM0=(向きxy、速さ、寿命)、CUSTOM1=(太さ、長さ、落ちる量、種類 0=破片 1=欠片 2=斬れ目 3=光)、COLOR=色
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float age = 9.0;
uniform vec2 down = vec2(0.0, -1.0);      // 形は刃の向きへ回して置くので、下の向きを別に渡す
varying flat vec3 tone;
void vertex() {
    float t = age / CUSTOM0.w;
    float left = clamp(1.0 - t, 0.0, 1.0) * step(0.0001, 1.0 - t);
    vec2 way = CUSTOM0.xy;
    vec3 at;
    if (CUSTOM1.w < 1.5) {
        float go = CUSTOM0.z * age * (1.0 - 0.22 * t);
        vec2 speed = way * CUSTOM0.z * (1.0 - 0.44 * t) + down * (2.0 * CUSTOM1.z * age);
        vec2 along = CUSTOM1.w < 0.5 ? normalize(speed) : vec2(cos(age * 17.0 + CUSTOM1.z * 9.0), sin(age * 17.0 + CUSTOM1.z * 9.0));
        float slim = CUSTOM1.x * (0.35 + 0.65 * left) * smoothstep(0.0, 0.035, age);
        float tall = CUSTOM1.y * (CUSTOM1.w < 0.5 ? smoothstep(0.0, 0.05, age) * (0.30 + 0.70 * left) : 0.45 + 0.55 * left);
        vec2 p = along * VERTEX.y * tall + vec2(along.y, -along.x) * VERTEX.x * slim;
        at = vec3(way * go + down * (CUSTOM1.z * age * age) + p, VERTEX.z * slim + 0.06);
    } else if (CUSTOM1.w < 2.5) {
        // 斬れ目: 刃の向きへ一気に伸び、細くなって消える
        float open = 1.0 - (1.0 - min(t * 3.0, 1.0)) * (1.0 - min(t * 3.0, 1.0));
        vec2 p = way * (VERTEX.y * CUSTOM1.y * (0.35 + 0.65 * open) + CUSTOM0.z * t) + vec2(way.y, -way.x) * VERTEX.x * CUSTOM1.x * left;
        at = vec3(p, 0.04 + VERTEX.z * 0.01);
    } else {
        at = vec3(VERTEX.xy * CUSTOM1.x * (0.4 + 0.6 * left), 0.05 + VERTEX.z * 0.01);
    }
    VERTEX = at * step(0.0001, left);
    tone = COLOR.rgb;
}
void fragment() {
    ALBEDO = tone;
    ALPHA = 1.0;
}
