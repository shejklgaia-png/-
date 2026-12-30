shader_type spatial;
// 奥で光る小さなガラス窓(胸の灯りなど)。不透明のまま、目線を奥の面まで延ばして、灯りの棒、囲みの段、壁の影を計算する。
render_mode unshaded, cull_back, shadows_disabled;
uniform vec3 lens_center = vec3(0.0); // 左側(x が負)の窓の中心と外向き。右側は x を反転して使う
uniform vec3 lens_normal = vec3(0.0, 0.0, -1.0);
uniform vec2 lens_half = vec2(0.036, 0.026);
uniform float lens_depth = 0.024;
uniform vec3 hot_color : source_color = vec3(1.0, 0.90, 0.56);
uniform vec3 glow_color : source_color = vec3(1.0, 0.56, 0.12);
uniform vec3 deep_color : source_color = vec3(0.44, 0.13, 0.03);
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 paint_all : source_color = vec4(0.0); // 塗装の色。a が 0 なら元の橙のまま

// 白い光の分は残し、色の分だけを選んだ色へ替える
vec3 repaint(vec3 c) {
    if (paint_all.a <= 0.0) { return c; }
    float white = min(c.r, min(c.g, c.b));
    return vec3(white) * 0.9 + paint_all.rgb * (max(c.r, max(c.g, c.b)) - white) * 1.12;
}
varying vec3 at;
varying vec3 eye;
varying vec3 out_n;

void vertex() {
    at = VERTEX;
    out_n = NORMAL;
    eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
    vec3 side = vec3(at.x > 0.0 ? -1.0 : 1.0, 1.0, 1.0);
    vec3 v = at * side;
    vec3 dir = normalize(at - eye) * side;
    vec3 ln = normalize(out_n) * side;
    if (dot(ln, dir) > 0.0) { ln = -ln; }
    vec3 zn = normalize(lens_normal);
    vec3 d = refract(dir, ln, 0.72);
    vec3 ux = normalize(cross(vec3(0.0, 1.0, 0.0), zn));
    vec3 uy = cross(zn, ux);
    float reach = max(dot(v - lens_center, zn) + lens_depth, 0.0) / max(-dot(d, zn), 0.25);
    vec3 hit = v + d * reach - lens_center;
    vec2 q = vec2(dot(hit, ux), dot(hit, uy)) / lens_half;
    float r = length(q);
    float aa = max(fwidth(r), 0.02);
    // 奥の面: 中ほどが明るく、囲みの段で一度暗くなり、壁は濃い
    vec3 c = mix(glow_color, deep_color, smoothstep(0.25, 1.05, r));
    c = mix(c, deep_color * 0.55, (smoothstep(0.62 - aa, 0.62, r) - smoothstep(0.72, 0.72 + aa, r)) * 0.75);
    vec2 w = vec2(max(abs(q.x) - 0.26, 0.0), q.y * lens_half.y / lens_half.x);
    float bar = length(w);
    c += glow_color * 0.45 * exp(-bar * bar / 0.05);
    c = mix(c, hot_color, 1.0 - smoothstep(0.13, 0.13 + aa, bar));
    // 手前のガラス: 斜めに見るほど色が濃く、上の縁に明るい映り込み
    float face = clamp(-dot(ln, dir), 0.0, 1.0);
    c = mix(c, vec3(0.93, 0.47, 0.10), mix(0.60, 0.10, smoothstep(0.25, 0.85, face)));
    vec2 f = vec2(dot(v - lens_center, ux), dot(v - lens_center, uy)) / lens_half;
    float flat_face = smoothstep(0.90, 0.97, dot(ln, zn));
    float slide = dot(dir, ux) * 0.9;
    float s = f.x * 0.80 - f.y * 0.60 + slide;
    float strip = smoothstep(-0.62, -0.58, s) - smoothstep(-0.36, -0.32, s) + (smoothstep(-0.26, -0.23, s) - smoothstep(-0.18, -0.15, s)) * 0.7;
    c += vec3(0.30, 0.26, 0.18) * strip * flat_face * smoothstep(-0.5, 0.5, f.y);
    c = mix(mix(vec3(0.62, 0.25, 0.05), vec3(1.0, 0.74, 0.36), smoothstep(-0.3, 0.7, ln.y)), c, flat_face);
    ALBEDO = sera_far_side(clamp(repaint(c), vec3(0.0), vec3(1.0)));
}
