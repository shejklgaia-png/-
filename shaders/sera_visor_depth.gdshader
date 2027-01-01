shader_type spatial;
// 奥行きのある色ガラスのバイザー。不透明のまま描くので、半透明の重ね描きは増えない。
// 目線をガラスの中へ延ばし、奥の目の灯り(線分)と暗い内側の面までの近さで明るさを決める。見る角度で奥の灯りと映り込みが動く。
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D source_texture : source_color, filter_nearest, repeat_disable;
uniform vec3 eye_a = vec3(0.0); // 目の灯りの両端(部品の座標、右側。左は x を反転)
uniform vec3 eye_b = vec3(0.0);
uniform vec3 core_center = vec3(0.0); // 奥の暗い機械の芯
uniform vec3 core_size = vec3(0.05, 0.05, 0.05);
uniform float eye_radius = 0.0040;
uniform vec3 haze_at = vec3(0.0); // 奥の淡い光
uniform float haze_size = 0.034;
uniform float haze_power = 0.22;
uniform float eye_soft = 0.0; // 1 なら目を棒でなく、奥のぼんやりした光にする
uniform float front_map = 0.0; // 1 なら原画の正面の濃淡(上は濃い橙、中央の下は黄)を部品の座標から描く
uniform vec3 eye_color : source_color = vec3(1.0, 0.86, 0.46);
uniform vec3 glow_color : source_color = vec3(1.0, 0.45, 0.08);
#include "res://shaders/sera_armor_cel.gdshaderinc"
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

float ray_to_bar(vec3 o, vec3 d, vec3 a, vec3 b) {
    vec3 ab = b - a;
    vec3 w = o - a;
    float dd = dot(ab, ab);
    float bd = dot(d, ab);
    float den = max(dd - bd * bd, 1e-8);
    float s = clamp((dot(w, ab) - dot(w, d) * bd) / den, 0.0, 1.0);
    vec3 p = a + ab * s;
    float t = max(dot(p - o, d), 0.0);
    return length(o + d * t - p);
}

// 額のつやの筋。絵の画素に頼らず、部品の座標から滑らかに描く(機体ごとの単位は shine_unit)
uniform vec3 shine_unit = vec3(0.002355, 1.6082, -0.01899); // 原画1画素の長さ、頭の骨の高さと前後
// 正面の原画の画素(中央が 0、下が正)での濃淡。w はつやの強さ
vec4 front_paint(vec3 v) {
    vec2 p = vec2(abs(v.x) * 281.09, 316.46 - v.y * 281.09);
    vec3 c = mix(vec3(0.60, 0.235, 0.020), vec3(0.96, 0.49, 0.030), smoothstep(274.0, 303.0, p.y - p.x * 0.10));
    vec2 y = (p - vec2(0.0, 333.0)) / vec2(21.0, 15.0);
    c = mix(c, vec3(1.0, 0.86, 0.17), exp(-dot(y, y)));
    c = mix(c, vec3(0.62, 0.19, 0.012), 0.75 * smoothstep(312.0, 327.0, p.y) * smoothstep(23.0, 31.0, p.x));
    vec2 k = (p - vec2(25.5, 305.0)) / vec2(4.2, 4.6);
    c = mix(c, vec3(0.42, 0.13, 0.012), 0.75 * exp(-dot(k, k)));
    vec2 s = p - vec2(31.5, 287.0);
    s = vec2(s.x * 0.95 + s.y * 0.26, s.y * 0.95 - s.x * 0.26) / vec2(4.0, 8.0);
    return vec4(c, 1.0 - smoothstep(0.55, 1.05, length(s)));
}
float taper(vec2 p, vec2 a, vec2 b, float ra, float rb) {
    vec2 ab = b - a;
    float h = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
    return length(p - a - ab * h) - mix(ra, rb, h);
}

float brow_shine(vec3 v) {
    vec2 p = vec2(-v.x / shine_unit.x, 857.0 - (v.y + shine_unit.y) / shine_unit.x);
    float front = smoothstep(12.0, 26.0, (-v.z + shine_unit.z) / shine_unit.x);
    p.x = abs(p.x);
    float bar = taper(p, vec2(0.0, 109.6), vec2(9.5, 107.6), 1.7, 0.5);
    float stem = taper(p, vec2(0.0, 110.5), vec2(0.0, 133.0), 2.3, 1.1);
    vec2 q = (p - vec2(0.0, 142.5)) / vec2(2.1, 5.2);
    float drop = (length(q) - 1.0) * 2.1;
    float soft = 0.9 + max(fwidth(p.y), fwidth(p.x)) * 0.7;
    return (1.0 - smoothstep(-soft, soft * 0.7, min(min(bar, stem), drop))) * front;
}

#include "res://shaders/sera_equipment_atlas.gdshaderinc"

void fragment() {
    vec3 surface = af_region.x > 0.0 ? af_read(UV) : texture(source_texture, UV).rgb;
    vec3 n = normalize(NORMAL);
    vec3 ln = normalize(out_n);
    vec3 dir = normalize(at - eye);
    if (dot(ln, dir) > 0.0) { ln = -ln; }
    vec3 d = refract(dir, ln, 0.80);
    // 奥の暗い芯: 楕円に当たった所だけ、向きで少し明るくする
    vec3 q = (at - core_center) / core_size;
    vec3 e = d / core_size;
    float b = dot(q, e);
    float a2 = dot(e, e);
    float disc = b * b - a2 * (dot(q, q) - 1.0);
    vec3 inner = vec3(0.58, 0.215, 0.032); // 奥も明るい橙。暗いのは目のまわりだけ
    if (disc > 0.0) {
        vec3 hit = q + e * ((-b - sqrt(disc)) / a2);
        inner = mix(inner, mix(vec3(0.36, 0.115, 0.018), vec3(0.50, 0.175, 0.026), smoothstep(-0.6, 0.9, hit.y)), smoothstep(0.0, 0.8, disc / a2)); // なめらかな濃淡だけ(横縞は置かない)
    }
    float near = min(ray_to_bar(at, d, eye_a, eye_b), ray_to_bar(at, d, eye_a * vec3(-1.0, 1.0, 1.0), eye_b * vec3(-1.0, 1.0, 1.0)));
    float halo = exp(-max(near - eye_radius, 0.0) / (eye_radius * 2.0));
    float lit = 1.0 - smoothstep(eye_radius * 0.92, eye_radius * 1.06, near);
    float socket = smoothstep(eye_radius * 1.05, eye_radius * 1.2, near) * (1.0 - smoothstep(eye_radius * 2.0, eye_radius * 2.5, near)); // 目を囲む暗い枠
    socket *= 1.0 - eye_soft;
    lit = mix(lit, exp(-pow(near / (eye_radius * 1.7), 2.0)) * 0.84, eye_soft);
    inner = mix(inner, vec3(0.16, 0.050, 0.014), exp(-pow(near / (eye_radius * 5.4), 2.0)) * 0.88); // 目のくぼみ
    inner = mix(inner + glow_color * halo * 0.30, vec3(0.045, 0.018, 0.012), socket * 0.70);
    float haze = length(cross(haze_at - at, d)) / haze_size;
    inner += vec3(1.0, 0.50, 0.14) * haze_power * exp(-haze * haze) * (1.0 - lit);
    // 縁ほど厚く見えるので色が濃く、正面は奥が見える
    float face = clamp(-dot(ln, dir), 0.0, 1.0);
    float thick = mix(0.95, 0.34, smoothstep(0.30, 0.92, face));
    vec3 tint = sera_armor_cel(surface, n, 0.55, 1.35, 1.0, false);
    float shine = brow_shine(at);
    float scratch = 1.0 - smoothstep(0.16, 0.30, surface.r);
    float painted = max(shine * 0.45, scratch);
    vec3 glass = mix(inner, tint * vec3(1.06, 1.08, 1.0), thick);
    glass = mix(glass, vec3(1.0, 0.92, 0.78), shine * 0.85);
    glass = mix(glass, tint, scratch * 0.86);
    glass = mix(glass, eye_color, lit * (1.0 - painted * 0.8) * smoothstep(0.10, 0.40, face));
    if (front_map > 0.0) {
        vec4 paint = front_paint(at);
        vec3 deep = paint.rgb * mix(0.62, 1.0, smoothstep(0.05, 0.45, face)); // 縁は厚く濃い
        deep = mix(deep, vec3(1.0, 0.90, 0.68), paint.a * 0.62 * smoothstep(0.1, 0.5, face));
        glass = mix(glass, mix(deep, eye_color, lit), front_map);
    }
    vec3 vn = n.z < 0.0 ? -n : n;
    vec3 ray = reflect(vec3(0.0, 0.0, -1.0), vn);
    float strip = (1.0 - front_map * 0.85) * smoothstep(0.944, 0.972, dot(ray, normalize(vec3(-0.78, 0.60, 0.10))));
    float line2 = (1.0 - front_map * 0.85) * smoothstep(0.985, 0.992, dot(ray, normalize(vec3(0.70, 0.62, 0.20))));
    glass += vec3(0.30, 0.23, 0.16) * strip * (1.0 - lit) * (1.0 - 0.6 * halo) + vec3(0.24, 0.20, 0.17) * line2;
    ALBEDO = sera_far_side(clamp(repaint(glass), vec3(0.0), vec3(1.0)));
}
