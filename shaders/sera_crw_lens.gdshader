shader_type spatial;
// 目のレンズ。不透明の1枚のまま、暗く透ける板の奥で光る面を、見る向きから計算する。
// 位置は頭の関節から見た頂点の位置(左右は鏡)。UV.x は縁から中心へ向かう値(0.1 未満は、奥の光がにじむ枠)。
render_mode unshaded, cull_back, depth_draw_opaque;
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 paint_all : source_color = vec4(0.0); // 塗装の色。a が 0 なら元の色のまま

// 白い光の分は残し、色の分だけを選んだ色へ替える
vec3 repaint(vec3 c) {
    if (paint_all.a <= 0.0) { return c; }
    float white = min(c.r, min(c.g, c.b));
    return vec3(white) * 0.9 + paint_all.rgb * (max(c.r, max(c.g, c.b)) - white) * 1.12;
}
uniform vec3 at;
uniform vec3 along;
uniform vec3 up;
uniform vec3 face;
uniform vec2 size = vec2(0.058, 0.026);
uniform float depth = 0.020;
uniform float power = 1.0;
varying vec3 spot;
varying vec3 ray;
varying vec3 bend;

void vertex() {
    mat3 back = transpose(mat3(MODELVIEW_MATRIX));
    vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
    ray = back * (PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, -1.0) : seen);
    spot = VERTEX;
    bend = NORMAL;
    if (VERTEX.x < 0.0) {
        spot.x = -spot.x;
        ray.x = -ray.x;
        bend.x = -bend.x;
    }
}

void fragment() {
    vec3 r = normalize(ray);
    vec3 n = normalize(bend);
    vec3 q = spot - at;
    float into = max(-dot(r, face), 0.30);
    vec2 top = vec2(dot(q, along), dot(q, up));
    vec2 slip = vec2(dot(r, along), dot(r, up)) / into;
    vec2 low = (top + slip * depth) / size;
    float rim = smoothstep(0.10, 0.40, UV.x);
    // 奥の面: 横に長い光の芯と、それを受ける反射鏡
    float bowl = exp(-dot(low, low) * 0.75);
    float core = exp(-pow(abs(low.y + 0.10 - 0.16 * low.x), 2.0) * 9.0) * smoothstep(1.35, 0.35, abs(low.x));
    vec3 light = mix(vec3(0.050, 0.090, 0.0), vec3(0.50, 0.80, 0.006), clamp(bowl * 1.05 + 0.10, 0.0, 1.0));
    light = mix(light, vec3(0.88, 1.0, 0.26), core * 0.85);
    light *= mix(0.08, 1.0, rim) * power;
    // 手前の板: 斜めから見るほど暗く、空の映り込みが細く動く
    float slant = 1.0 - clamp(-dot(r, n), 0.0, 1.0);
    vec3 mirror = reflect(r, n);
    float strip = smoothstep(0.055, 0.0, abs(mirror.y - 0.62)) + 0.35 * smoothstep(0.02, 0.0, abs(mirror.y - 0.72));
    vec3 col = light * (1.0 - 0.45 * slant * slant) + vec3(0.62, 0.78, 0.70) * strip * 0.75 + vec3(0.10, 0.13, 0.16) * pow(slant, 3.0);
    if (UV.x < 0.10) {
        col = vec3(0.050, 0.085, 0.003) * (0.35 + 0.9 * power);
    }
    ALBEDO = sera_far_side(clamp(repaint(col), vec3(0.0), vec3(1.0)));
}
