shader_type spatial;
// レンズ、バイザー、目のガラス。不透明な1枚の面の中に、奥の光・内側の壁・表面の映り込みを描く。
// 半透明の重ね描きをしないので、スマホでも1画素1回で済む。
// UV は板の上の位置 (mm / uv_mm + 0.5)。左右を鏡にした板でも、傾きは画面上の変化から求めるので同じ UV でよい。
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
uniform float uv_mm = 80.0;
uniform vec2 light_shape[8];             // 奥の光の輪郭 (mm)
uniform int light_count = 6;
uniform vec2 glass_shape[8];             // ガラスの外形 (mm)
uniform int glass_count = 6;
uniform float light_depth = 6.0;         // ガラスの面から光までの奥行き (mm)
uniform vec3 light_color : source_color = vec3(1.0, 0.62, 0.10);
uniform vec3 hot_color : source_color = vec3(1.0, 0.93, 0.62);
uniform vec3 tint : source_color = vec3(0.045, 0.050, 0.062);
uniform float hot_reach = 3.0;             // 縁から芯の白さになるまでの幅 (mm)
uniform float halo = 0.55;
uniform float reflection = 0.55;
uniform float dome = 0.0;                  // 丸いガラスに、空と地平線の映り込みを付ける強さ。0 なら付けない
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 paint_all : source_color = vec4(0.0); // 塗装の色。a が 0 なら元の色のまま

// 白い光の分は残し、色の分だけを選んだ色へ替える
vec3 repaint(vec3 c) {
    if (paint_all.a <= 0.0) { return c; }
    float white = min(c.r, min(c.g, c.b));
    return vec3(white) * 0.9 + paint_all.rgb * (max(c.r, max(c.g, c.b)) - white) * 1.12;
}

float shape_distance(vec2 p, vec2 s[8], int count) {
    float d = dot(p - s[0], p - s[0]);
    float side = 1.0;
    for (int i = 0, j = count - 1; i < count; j = i, i++) {
        vec2 e = s[j] - s[i];
        vec2 w = p - s[i];
        vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
        d = min(d, dot(b, b));
        bvec3 c = bvec3(p.y >= s[i].y, p.y < s[j].y, e.x * w.y > e.y * w.x);
        if (all(c) || all(not(c))) { side = -side; }
    }
    return side * sqrt(d);
}

void fragment() {
    vec3 n = normalize(NORMAL);
    vec3 dx = dFdx(VERTEX);
    vec3 dy = dFdy(VERTEX);
    vec2 ux = dFdx(UV);
    vec2 uy = dFdy(UV);
    vec3 r1 = cross(dy, n);
    vec3 r2 = cross(n, dx);
    float area = dot(dx, r1);
    area = abs(area) < 1e-14 ? 1e-14 : area;
    vec3 across = (r1 * ux.x + r2 * uy.x) / area;   // UV が増える向き (1mあたり)
    vec3 upward = (r1 * ux.y + r2 * uy.y) / area;
    vec3 look = -normalize(VIEW);
    float facing = max(dot(n, -look), 0.22);
    vec2 p = (UV - 0.5) * uv_mm;
    vec2 slide = vec2(dot(across, look), dot(upward, look)) / facing * 0.001 * uv_mm;
    vec2 q = p + slide * light_depth;
    float pixel = max(length(fwidth(p)), 0.02) * 0.7;
    float rim = shape_distance(p, glass_shape, glass_count);
    float d = shape_distance(q, light_shape, light_count);
    float body = smoothstep(pixel, -pixel, d);
    float glow = exp(-max(d, 0.0) / 2.6) * halo;
    // 奥の壁に回り込む光と、枠の影
    vec3 color = tint * (0.55 + 0.45 * smoothstep(0.0, -4.0, rim));
    color += light_color * glow * (1.0 - body);
    vec3 lamp = mix(light_color, hot_color, smoothstep(-0.3, -hot_reach, d) * 0.85);
    lamp *= mix(0.80, 1.0, smoothstep(0.0, -2.2, rim));
    color = mix(color, lamp, body);
    // 表面の映り込み: ゆるく丸めた向きで、細い帯が角度で流れる
    vec3 curved = normalize(n + normalize(across) * p.x / uv_mm * 1.5 + normalize(upward) * p.y / uv_mm * 2.4);
    vec3 bounce = reflect(look, curved);
    float s = dot(bounce, normalize(vec3(-0.34, 0.80, 0.50)));
    float strip = smoothstep(0.66, 0.72, s) * (1.0 - smoothstep(0.80, 0.84, s)) + 0.5 * smoothstep(0.885, 0.90, s) * (1.0 - smoothstep(0.93, 0.945, s));
    float grazing = pow(1.0 - max(dot(n, -look), 0.0), 3.0);
    color += vec3(0.80, 0.88, 1.0) * reflection * (strip * 0.42 * mix(1.0, 0.55, body) + grazing * 0.35);
    if (dome > 0.0) {
        // 球の面の映り込み: 上に広い空の明かり、下に淡い地平線、まわりの縁は明るく
        vec3 r = reflect(look, n);
        float sky = smoothstep(0.02, 0.80, r.y);
        sky = pow(sky, 1.5) * (1.0 - 0.55 * smoothstep(0.25, 0.85, abs(r.x)));
        float land = smoothstep(-0.26, -0.34, r.y + 0.06 * r.x * r.x) * smoothstep(-1.0, -0.30, r.y);
        float edge = pow(1.0 - max(dot(n, -look), 0.0), 2.6);
        color += dome * (vec3(0.86, 0.90, 1.0) * sky + vec3(0.15, 0.155, 0.175) * land + vec3(0.40, 0.43, 0.50) * edge);
    }
    // 縁の光る線 (上側だけ)
    color += vec3(0.62, 0.68, 0.78) * smoothstep(pixel * 1.6 + 0.35, 0.0, abs(rim + 0.45)) * smoothstep(0.0, 6.0, p.y + 2.0) * 0.55;
    ALBEDO = sera_far_side(clamp(repaint(color), vec3(0.0), vec3(1.0)));
}
