shader_type spatial;
// RENDER_POLICY: opaque; depth_test=on
// 厚い色ガラスの部品。中の筋と面、鋭い映り込みは殻と同じで、奥は透けない。
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;
uniform vec4 shell_tint : source_color = vec4(1.0);
uniform sampler2D inner_glass : filter_linear_mipmap, repeat_enable, hint_default_black;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"
#include "res://shaders/sera_neon_glass.gdshaderinc"

void fragment() {
    vec3 n = normalize(NORMAL);
    n = dot(n, VIEW) < 0.0 ? -n : n;
    vec4 g = neon_glass(shell_tint.rgb, n, VIEW, VERTEX, UV, inner_glass, 0.70, 0.98);
    ALBEDO = sera_far_side(mix(shell_tint.rgb * 0.26 + vec3(0.010, 0.006, 0.014), g.rgb, g.a));
}
