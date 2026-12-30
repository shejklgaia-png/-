shader_type spatial;
// 目の前にかぶさる、煤けて透けるバイザー。まわりの黒い面と同じ塗りの式を使うので、境目が出ない。
// 絵の不透明度(A)で透け方を決め、動く映り込みだけを目の上にも薄く残す。奥の目を白く洗わない。
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
uniform sampler2D source_texture : source_color, filter_nearest, repeat_disable;
uniform float reflection_over_eye : hint_range(0.0, 1.0) = 0.12;
uniform vec4 paint_all : source_color = vec4(0.0); // 塗装の色。a が 0 なら元の色のまま
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"
void fragment() {
    vec4 smoke = texture(source_texture, UV);
    if (paint_all.a > 0.0) { smoke.rgb = paint_all.rgb * clamp(max(smoke.r, max(smoke.g, smoke.b)) * 1.15, 0.0, 1.0); }
    vec3 paint = sera_armor_cel(smoke.rgb, normalize(NORMAL), 0.32, 1.0, 1.0, false);
    vec3 n = normalize(NORMAL);
    float strip = smoothstep(0.944, 0.979, dot(reflect(vec3(0.0, 0.0, -1.0), n.z < 0.0 ? -n : n), normalize(vec3(-0.92, 0.49, -0.20))));
    // 明るいガラス(額のゴーグルなど)だけ、窓のような四角い映り込みを1つ足す。見る向きで動く。目の覆いは暗いので出ない。
    float bright = smoothstep(0.25, 0.60, dot(smoke.rgb, vec3(0.333)));
    float side = 2.0 * n.z * n.x;
    float up = 2.0 * n.z * n.y;
    // 角の丸い窓。右の縁ははっきり、左と下はやわらかく消える
    float pane = smoothstep(-0.52, -0.45, side) * (1.0 - smoothstep(-0.13, -0.09, side)) * smoothstep(0.42, 0.80, up);
    pane = pane * (0.70 + 0.30 * smoothstep(0.16, 0.02, length(vec2(side + 0.31, (up - 0.86) * 0.8)))) * bright;
    ALBEDO = sera_far_side(clamp(mix(paint, vec3(0.86, 1.0, 0.98), pane * 0.92), vec3(0.0), vec3(1.0)));
    ALPHA = max(max(smoke.a, strip * reflection_over_eye * (1.0 - bright)), pane * 0.86);
}
