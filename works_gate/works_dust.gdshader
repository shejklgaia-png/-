shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// 白色工廠の土煙。1粒は、こぶを8つ集めた形(絵の板ではない)。動きは生まれた時の値から頂点で計算し、CPUは毎コマ触らない。
// 外のこぶから順に、下から穴が開いて三日月になり、ちぎれて消える。透けさせない。
// NORMAL=こぶの中心から見た向き、UV=こぶの中心、UV2=(中心の手前への出、消える順 0〜1)
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;
uniform float clock;
uniform vec3 lit : source_color; uniform vec3 mid : source_color; uniform vec3 dark : source_color;
const float SPAN = 16.0;
const float DRAG = 5.0;
varying vec3 way;               // 粒全体の丸みを混ぜた向き(塗り分け用)
varying vec2 dome;              // こぶの中の位置(穴用)
varying flat vec2 state;        // 年齢、穴の大きさ
void vertex() {
    // INSTANCE_CUSTOM: 生まれた時刻、寿命、大きさ、乱数。COLOR: 初めの速さxyz、昇る速さ
    float t = mod(clock - INSTANCE_CUSTOM.x + SPAN, SPAN);
    float age = min(t / INSTANCE_CUSTOM.y, 1.0);
    vec3 at = MODEL_MATRIX[3].xyz + COLOR.xyz * (1.0 - exp(-t * DRAG)) / DRAG + vec3(0.0, COLOR.w * t, 0.0);
    float open = 1.0 - (1.0 - age) * (1.0 - age) * (1.0 - age);
    float size = INSTANCE_CUSTOM.z * mix(0.55, 1.0, open);
    float hole = smoothstep(0.26 + 0.34 * UV2.y, 0.66 + 0.34 * UV2.y, age);
    float alive = step(t, INSTANCE_CUSTOM.y);
    float r = INSTANCE_CUSTOM.w * 6.2832;
    vec2 s = vec2(cos(r), sin(r));
    vec2 hub = UV * mix(0.80, 1.16, open);
    vec3 spot = (vec3(hub, UV2.x) + (VERTEX - vec3(UV, UV2.x)) * (1.0 - 0.25 * hole)) * alive;
    at.y = max(at.y, size * 0.30);
    vec4 e = VIEW_MATRIX * vec4(at, 1.0);
    e.xyz += vec3(spot.x * s.x - spot.y * s.y, (spot.x * s.y + spot.y * s.x) * 0.80, spot.z) * size;
    POSITION = PROJECTION_MATRIX * e;
    vec3 n = NORMAL * 0.62 + normalize(VERTEX + vec3(0.0, 0.0, 0.35)) * 0.60;
    way = vec3(n.x * s.x - n.y * s.y, n.x * s.y + n.y * s.x, n.z);
    dome = vec2(NORMAL.x * s.x - NORMAL.y * s.y, NORMAL.x * s.y + NORMAL.y * s.x);
    state = vec2(age, hole);
}
void fragment() {
    float bite = sin(dome.x * 8.0 + state.x * 3.0) * sin(dome.y * 9.0) * 0.16;
    if (length(dome - vec2(0.42, -0.62) * (1.0 - state.y * 0.55)) + bite < state.y * 1.50) discard;
    vec3 n = normalize(way);
    float l = dot(n, vec3(-0.349, 0.848, 0.399)) - state.x * 0.16;
    ALBEDO = l > 0.56 ? lit : (l > 0.02 ? mid : dark);
    ALPHA = 1.0;
}
