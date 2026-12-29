shader_type spatial;
// 白色工廠の床の破片と、めくれる床板。飛ぶ道も跳ね返りも、生まれた時の値から頂点で計算する(CPUは毎コマ触らない)。
// 破片: COLOR=初めの速さxyz、色の番号。INSTANCE_CUSTOM=生まれた時刻、寿命、回る速さ、乱数
// 床板: COLOR=外向きxz(xとz)、起きる角度(y)、-1。INSTANCE_CUSTOM は同じ
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
uniform float clock;
uniform vec3 paint : source_color; uniform vec3 steel : source_color; uniform vec3 core : source_color;
const float SPAN = 16.0;
const float FALL = 19.0;
varying flat vec3 tone;
void vertex() {
    float t = mod(clock - INSTANCE_CUSTOM.x + SPAN, SPAN);
    float alive = step(t, INSTANCE_CUSTOM.y);
    vec3 home = MODEL_MATRIX[3].xyz;
    vec3 v = mat3(MODEL_MATRIX) * VERTEX;
    vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
    vec3 at = home;
    vec3 pigment;
    if (COLOR.w >= 0.0) {
        // 落ちて1回だけ低く跳ねる
        float land = (COLOR.y + sqrt(COLOR.y * COLOR.y + 2.0 * FALL * max(home.y - 0.03, 0.0))) / FALL;
        float air = min(t, land);
        float hop = (COLOR.y - FALL * land) * -0.2;
        float late = clamp(t - land, 0.0, 2.0 * hop / FALL);
        at.xz += COLOR.xz * (air + 0.35 * late);
        at.y += COLOR.y * air - 0.5 * FALL * air * air + hop * late - 0.5 * FALL * late * late;
        float a = (air + 0.4 * late) * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.w * 6.2832;
        vec3 k = normalize(vec3(sin(INSTANCE_CUSTOM.w * 41.0), cos(INSTANCE_CUSTOM.w * 23.0), sin(INSTANCE_CUSTOM.w * 67.0) + 0.01));
        float c = cos(a);
        float s = sin(a);
        v = v * c + cross(k, v) * s + k * dot(k, v) * (1.0 - c);
        n = n * c + cross(k, n) * s + k * dot(k, n) * (1.0 - c);
        v *= clamp((INSTANCE_CUSTOM.y - t) / (INSTANCE_CUSTOM.y * 0.25), 0.0, 1.0);
        pigment = COLOR.w < 0.4 ? paint : (COLOR.w < 0.8 ? steel : core);
    } else {
        // 外側が跳ね上がり、しばらくして戻る
        float up = 1.0 - clamp(t / 0.10, 0.0, 1.0);
        up = (1.0 - up * up * up) * (1.0 - smoothstep(1.2, 1.9, t));
        vec3 k = vec3(-COLOR.z, 0.0, COLOR.x);
        float a = up * COLOR.y;
        float c = cos(a);
        float s = sin(a);
        v = v * c + cross(k, v) * s + k * dot(k, v) * (1.0 - c);
        n = n * c + cross(k, n) * s + k * dot(k, n) * (1.0 - c);
        v *= smoothstep(0.0, 0.12, up);
        at.y += 0.10 * up - 0.06 * (1.0 - up);
        pigment = UV.x < 0.5 ? steel : core;
    }
    float key = dot(n, vec3(-0.4264, 0.7159, 0.5633));
    tone = pigment * (key > 0.55 ? 1.0 : (key > 0.05 ? 0.80 : 0.58));
    POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at + v * alive, 1.0));
}
void fragment() {
    ALBEDO = tone;
}
