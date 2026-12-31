shader_type spatial;
// RENDER_POLICY: opaque; depth_test=on
// ネオンの骨格と金具(黒、銀、黄、橙)。艶のある塗膜: 広い照り、鋭い白の一筋、縁へ回る光。UV2.y は焼いた影。
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;
uniform vec4 body_tint : source_color = vec4(1.0);
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"

void fragment() {
    vec3 n = normalize(NORMAL);
    n = dot(n, VIEW) < 0.0 ? -n : n;
    float ao = mix(1.0, UV2.y, step(0.5, UV2.x));
    vec3 pigment = body_tint.rgb;
    float lum = dot(pigment, vec3(0.30, 0.60, 0.10));
    float dark = 1.0 - smoothstep(0.02, 0.30, lum);
    float key = dot(n, normalize(vec3(-0.55, 0.78, 0.40)));
    vec3 r = reflect(-VIEW, n);
    vec3 l0 = normalize(vec3(-0.52, 0.72, 0.46));
    float wide = smoothstep(0.30, 1.0, dot(r, l0));
    float hot = smoothstep(0.90, 0.985, dot(r, l0));
    float side = smoothstep(0.22, 0.02, abs(r.x - 0.72)) * smoothstep(-0.55, 0.25, r.y);
    float graze = pow(clamp(1.0 - dot(n, VIEW), 0.0, 1.0), 3.0);
    vec3 col = pigment * (0.46 + 0.62 * smoothstep(-0.70, 0.85, key)) * mix(0.42, 1.0, ao);
    col += pigment * wide * mix(0.22, 1.25, dark) * ao;
    col += (vec3(0.30, 0.27, 0.28) * hot + vec3(0.050, 0.046, 0.058) * side) * mix(0.8, 1.0, dark) * ao;
    col += vec3(0.085, 0.040, 0.070) * graze * ao * dark;
    ALBEDO = sera_far_side(col);
}
