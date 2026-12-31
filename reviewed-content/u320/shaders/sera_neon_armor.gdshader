shader_type spatial;
// RENDER_POLICY: PHYSICAL_TINTED_ARMOR; depth_test=on
// 透過外装の手前の殻。色ガラス: 正面は中が透け、縁へ回る面は濃く明るい。中の筋と面は奥行きつきで見え、表面には鋭い白い映り込みが乗る。
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 shell_tint : source_color = vec4(1.0);
uniform float clear_alpha = 0.34;
uniform float rim_alpha = 0.94;
uniform float backed = 0.0;   // 1 = 奥の壁の色を同じ面に重ね、不透明にする
uniform sampler2D inner_glass : filter_linear_mipmap, repeat_enable, hint_default_black;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"
#include "res://shaders/sera_neon_glass.gdshaderinc"

void fragment() {
    vec3 n = normalize(NORMAL);
    if (UV2.x < 0.5) {      // 印のない古い形は、面ごとの平らな向き
        vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
        float ll = dot(face, face);
        if (ll > 1e-20) {
            face *= inversesqrt(ll);
            n = dot(face, n) > 0.0 ? face : -face;
        }
    }
    vec4 g = neon_glass(shell_tint.rgb, n, VIEW, VERTEX, UV, inner_glass, clear_alpha, rim_alpha);
    ALBEDO = g.rgb;
    ALPHA = g.a;
    if (backed > 0.5) {
        ALBEDO = mix(shell_tint.rgb * 0.09 + vec3(0.012, 0.007, 0.018), ALBEDO, ALPHA);
        ALPHA = 1.0;
    }
    ALBEDO = sera_far_side(ALBEDO);
}
