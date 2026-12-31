shader_type spatial;
// RENDER_POLICY: opaque; depth_test=on
// 透過外装の奥の壁。裏の面だけを暗い同系色で描き、内部骨格の背景にする。
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled, fog_disabled;
uniform vec4 shell_tint : source_color = vec4(1.0);
uniform float depth_tone = 0.40;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"

void fragment() {
    vec3 n = normalize(NORMAL);
    vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
    float ll = dot(face, face);
    if (ll > 1e-20) {
        face *= inversesqrt(ll);
        n = face.z < 0.0 ? -face : face;
    }
    // 丸い所の印(UV2.x = 1)がある形は、入れてある向きでなめらかに描く。
    if (UV2.x > 0.5) {
        n = normalize(NORMAL);
        n = n.z < 0.0 ? -n : n;
    }
    float key = clamp(dot(n, normalize(vec3(-0.71, 0.73, 0.44))) * 0.5 + 0.5, 0.0, 1.0);
    ALBEDO = shell_tint.rgb * depth_tone * mix(0.65, 1.15, key) + vec3(0.012, 0.007, 0.018);
    ALBEDO = sera_far_side(ALBEDO);
}
