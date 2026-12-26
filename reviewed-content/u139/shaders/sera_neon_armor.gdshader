shader_type spatial;
// RENDER_POLICY: PHYSICAL_TINTED_ARMOR; depth_test=on
// 透過外装の手前の殻。正面を向く面は薄く、縁へ回る面は濃い（色ガラスの厚み）。
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 shell_tint : source_color = vec4(1.0);
uniform float clear_alpha = 0.34;
uniform float rim_alpha = 0.92;
uniform float backed = 0.0;   // 1 = 奥の壁の色を同じ面に重ね、不透明にする
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"

void fragment() {
    vec3 n = normalize(NORMAL);
    vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
    float ll = dot(face, face);
    if (ll > 1e-20) {
        face *= inversesqrt(ll);
        n = dot(face, n) > 0.0 ? face : -face;
    }
    vec3 shade = sera_armor_cel(shell_tint.rgb, n, 0.08, 0.42, 1.0, false);
    float edge = clamp(1.0 - abs(dot(n, normalize(VIEW))), 0.0, 1.0);
    float line = smoothstep(0.965, 0.995, dot(reflect(-VIEW, n), vec3(0.407, 0.588, 0.699)));
    // 色ガラスは内側からも光る。影の側でも顔料の彩度を残す。
    shade = mix(shade, shell_tint.rgb * 1.10, 0.70);
    ALBEDO = mix(shade, vec3(1.0), line * 0.14);
    ALPHA = max(mix(clear_alpha, rim_alpha, smoothstep(0.28, 0.80, edge)), line * 0.56);
    if (backed > 0.5) {
        ALBEDO = mix(shell_tint.rgb * 0.09 + vec3(0.012, 0.007, 0.018), ALBEDO, ALPHA);
        ALPHA = 1.0;
    }
    ALBEDO = sera_far_side(ALBEDO);
}
