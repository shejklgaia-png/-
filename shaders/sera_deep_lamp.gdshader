shader_type spatial;
// 暗い枠の奥で光る灯り。UV2 = 灯りの中心から測った位置(mm)、頂点の色 = 灯りの長さの半分/200mm、太さの半分/20mm、奥行き/40mm、形(1 = 棒、0.5 = 両端のとがった目)。
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D source_texture : source_color, filter_linear, repeat_disable;
uniform vec3 light_color : source_color = vec3(1.0, 0.56, 0.05);
uniform vec3 hot_color : source_color = vec3(1.0, 0.95, 0.42);
uniform vec3 wall : source_color = vec3(0.155, 0.135, 0.165);
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 paint_all : source_color = vec4(0.0); // 塗装の色。a が 0 なら元の色のまま

// 白い光の分は残し、色の分だけを選んだ色へ替える
vec3 repaint(vec3 c) {
    if (paint_all.a <= 0.0) { return c; }
    float white = min(c.r, min(c.g, c.b));
    return vec3(white) * 0.9 + paint_all.rgb * (max(c.r, max(c.g, c.b)) - white) * 1.12;
}

float bar(vec2 p, vec2 h) {
    vec2 q = abs(p) - h + h.y * 0.55;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - h.y * 0.55;
}

// 両端のとがった目の形
float almond(vec2 p, vec2 h) {
    float r = (h.x * h.x + h.y * h.y) / (2.0 * h.y);
    p = abs(p);
    return max(length(vec2(p.x, p.y + r - h.y)) - r, p.x - h.x);
}

void fragment() {
    vec2 size = vec2(COLOR.r * 200.0, COLOR.g * 20.0);
    float depth = COLOR.b * 0.040;
    vec3 n = normalize(NORMAL);
    vec3 dx = dFdx(VERTEX);
    vec3 dy = dFdy(VERTEX);
    vec2 ux = dFdx(UV2);
    vec2 uy = dFdy(UV2);
    vec3 r1 = cross(dy, n);
    vec3 r2 = cross(n, dx);
    float area = dot(dx, r1);
    area = abs(area) < 1e-14 ? 1e-14 : area;
    vec3 across = (r1 * ux.x + r2 * uy.x) / area;
    vec3 upward = (r1 * ux.y + r2 * uy.y) / area;
    vec3 look = -normalize(VIEW);
    float facing = max(dot(n, -look), 0.55);
    vec2 q = UV2 + vec2(dot(across, look), dot(upward, look)) / facing * depth;
    float soft = max(length(fwidth(UV2)), 0.05) * 0.7;
    float d = COLOR.a > 0.75 ? bar(q, size) : almond(q, size);
    float body = smoothstep(soft, -soft, d);
    float out_d = max(d, 0.0);
    vec3 color = wall * (0.55 + 0.45 * clamp(dot(n, vec3(-0.5, 0.7, 0.5)), 0.0, 1.0));
    color += light_color * (exp(-out_d / (size.y * 0.9 + 1.5)) * 0.62 + exp(-out_d / 16.0) * 0.26) * (1.0 - body);
    vec3 lamp = mix(light_color * 1.05, hot_color, smoothstep(0.0, -size.y * 0.55, d));
    color = mix(color, lamp, body);
    vec3 ray = reflect(vec3(0.0, 0.0, -1.0), n.z < 0.0 ? -n : n);
    float strip = smoothstep(0.944, 0.972, dot(ray, normalize(vec3(-0.80, 0.58, 0.0))));
    color += vec3(0.10, 0.10, 0.13) * strip * mix(1.0, 0.45, body);
    ALBEDO = sera_far_side(clamp(repaint(color), vec3(0.0), vec3(1.0)));
}
