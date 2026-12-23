shader_type spatial;
// RENDER_POLICY: PHYSICAL_TINTED_ARMOR; depth_test=on
// Closed armor shape, constant coverage, no texture alpha / scene reads.
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 shell_tint : source_color = vec4(1.0);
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
    float line = smoothstep(0.972, 0.997, dot(reflect(-VIEW, n), vec3(0.407, 0.588, 0.699)));
    ALBEDO = mix(shade, vec3(0.865, 0.915, 0.98), line * 0.115);
    ALPHA = 0.25;
    ALBEDO = sera_far_side(ALBEDO);
}
