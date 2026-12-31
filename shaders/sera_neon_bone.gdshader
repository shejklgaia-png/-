shader_type spatial;
// RENDER_POLICY: opaque; depth_test=on
// 透過外装の中の骨格。手前の骨は明るく、奥の骨は暗くして、殻の中の前後を見せる。
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;
uniform vec4 bone_tint : source_color = vec4(1.0);
uniform vec3 heart = vec3(0.0);       // 部位の中心（関節の座標）
uniform vec3 across = vec3(1.0);      // 前後を測る向き。長い骨は長さの向きを 0 にする
uniform float span = 0.07;            // 中心から手前・奥までの長さ
uniform float far_tone = 0.94;
varying float v_near;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"

void vertex() {
    v_near = (MODELVIEW_MATRIX * vec4((VERTEX - heart) * across, 0.0)).z
        / (max(length(MODELVIEW_MATRIX[0].xyz), 1e-5) * span);
}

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
    vec3 shade = sera_armor_cel(bone_tint.rgb, n, 0.05, 0.25, 0.6, false);
    float key = clamp(dot(n, normalize(vec3(-0.71, 0.73, 0.44))) * 0.5 + 0.5, 0.0, 1.0);
    shade = mix(shade, bone_tint.rgb * mix(1.02, 1.42, smoothstep(0.30, 0.80, key)), 0.70);
    ALBEDO = shade * mix(far_tone, 1.0, smoothstep(-0.55, 0.05, v_near));
    ALBEDO = sera_far_side(ALBEDO);
}
