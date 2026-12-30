shader_type spatial;
// 黒い丸いガラス。縁に薄紫の回り込み、小さな白い光の点。どれも見る角度で動く。
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
uniform sampler2D source_texture : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(0.09, 0.086, 0.12, 1.0);
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 paint_all : source_color = vec4(0.0); // 塗装の色。a が 0 なら元の色のまま

void fragment() {
    vec3 n = normalize(NORMAL);
    vec3 v = normalize(VIEW);
    float face = clamp(dot(n, v), 0.0, 1.0);
    vec3 color = (paint_all.a > 0.0 ? paint_all.rgb : tint.rgb) * mix(1.25, 0.72, smoothstep(0.25, 0.95, face));
    vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
    float rim = pow(1.0 - face, 2.2);
    color += vec3(0.44, 0.42, 0.56) * rim * (0.35 + 0.65 * clamp(dot(n, up) * 0.5 + 0.6, 0.0, 1.0));
    vec3 ray = reflect(-v, n);
    vec3 lamp = normalize((VIEW_MATRIX * vec4(normalize(vec3(-0.25, 0.80, -0.55)), 0.0)).xyz + vec3(0.0, 0.0, 0.9));
    float s = dot(ray, lamp);
    color += vec3(0.16, 0.16, 0.21) * smoothstep(0.80, 0.97, s);
    color += vec3(1.0) * smoothstep(0.990, 0.9945, s);
    ALBEDO = sera_far_side(clamp(color, vec3(0.0), vec3(1.0)));
}
