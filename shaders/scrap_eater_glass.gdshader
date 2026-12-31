shader_type spatial;
// 目と灯りのガラス。暗いガラスの奥に光る灯りを、見る向きから計算して置く。不透明1枚で、重ね描きも画像も使わない。
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec3 middle = vec3(0.0);
uniform vec2 reach = vec2(1.0, 0.1);   // ガラスの半分の幅と高さ(m)
uniform float depth = 0.09;            // ガラスから灯りまでの奥行き(m)
uniform int kind = 0;                  // 0 目(横長1本と両端の斜め), 1 前の灯り(3段)
uniform vec3 dark : source_color = vec3(0.085, 0.055, 0.062);
uniform vec3 ember : source_color = vec3(0.50, 0.135, 0.035);
uniform vec3 glow : source_color = vec3(0.95, 0.35, 0.05);
uniform vec3 hot : source_color = vec3(1.0, 0.70, 0.24);
uniform vec3 sky : source_color = vec3(0.60, 0.66, 0.74);
varying vec3 at;
varying vec3 out_way;
varying vec3 look;

void vertex() {
    at = VERTEX;
    out_way = NORMAL;
    vec3 eye = PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, -1.0) : (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
    look = transpose(mat3(MODELVIEW_MATRIX)) * eye;
}

float box(vec2 p, vec2 h) {
    vec2 q = abs(p) - h;
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
}

void fragment() {
    vec3 n = normalize(out_way);
    vec3 r = normalize(look);
    vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), n));
    vec3 up = cross(n, side);
    vec3 q = at + r * depth / max(-dot(r, n), 0.30) - middle;
    vec2 p = vec2(dot(q, side), dot(q, up));
    float d;
    if (kind == 0) {
        p.y += reach.y * 0.10;   // ひさしの下で上から見られるので、灯りを少し下げる
        d = box(p, vec2(reach.x * 0.76, reach.y * 0.36));
        vec2 e = vec2(abs(p.x) - p.y * 0.45, p.y);
        d = min(d, box(e - vec2(reach.x * 0.84, 0.0), vec2(reach.y * 0.15, reach.y * 0.42)));
        d = min(d, box(e - vec2(reach.x * 0.925, 0.0), vec2(reach.y * 0.15, reach.y * 0.42)));
    } else {
        // 四角い灯りの箱。奥の面いっぱいに光り、細い桟が手前を横切る
        d = box(p, vec2(reach.x * 0.80, reach.y * 0.66));
    }
    float w = reach.y;
    vec3 c = mix(dark, ember, 0.30 * step(d, w * 0.95) + 0.55 * step(d, w * 0.38));
    float aa = fwidth(d) + 0.0005;
    c = mix(c, glow, 1.0 - smoothstep(0.0, aa, d));
    c = mix(c, hot, 1.0 - smoothstep(0.0, aa, d + w * (kind == 0 ? 0.12 : 0.07)));
    if (kind == 1) {
        // 中ほどほど白く熱い。桟は灯りより手前にあるので、見る向きで灯りとずれる
        float heat = 1.0 - clamp(length(p / (reach * vec2(0.95, 0.85))), 0.0, 1.0);
        c = mix(c, vec3(1.0, 0.86, 0.50), step(d, 0.0) * smoothstep(0.35, 0.75, heat) * 0.7);
        vec3 b = at + r * depth * 0.35 / max(-dot(r, n), 0.30) - middle;
        vec2 k = vec2(dot(b, side), dot(b, up)) / reach;
        float bars = min(abs(abs(k.y) - 0.24) * reach.y, abs(k.x) * reach.x);
        c = mix(ember * 0.55, c, smoothstep(0.006, 0.010, bars));
    }
    // 奥行きの壁: 斜めから見ると、手前の縁の影が灯りへかかる
    float wall = max(abs(p.x) - reach.x, abs(p.y) - reach.y);
    c = mix(c, dark * 0.55, smoothstep(-0.004, 0.004, wall));
    // 表面の映り込み。機体やカメラの向きで横へ流れる
    vec3 f = reflect(r, n);
    vec3 s = at - middle;
    float slide = dot(s, side) - dot(s, up) * 0.9 + f.x * reach.x * 1.6;
    float t = slide / reach.x;
    float streak = smoothstep(0.02, 0.04, abs(fract(t * 0.5 + 0.15) - 0.5) - 0.40);
    c = mix(c, sky, streak * 0.20);
    ALBEDO = sera_far_side(clamp(c, vec3(0.0), vec3(1.0)));
}
