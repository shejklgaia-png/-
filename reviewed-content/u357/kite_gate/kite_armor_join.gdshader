shader_type spatial;
// カイトの装甲。全部の関節を1枚で描く(kite_look.gd)。色の付け方は sera_fullbody_material_shading_back の、単色の装甲の通り道と同じ。
render_mode unshaded, cull_back, depth_draw_opaque;
uniform vec4 joint_rows[288];
varying flat vec3 skin;
#include "res://shaders/sera_armor_cel.gdshaderinc"

uniform float counter_mask[96];
varying flat float counter_light;

void vertex() {
    int k = int(CUSTOM0.w + 0.5) * 3;
    counter_light = counter_mask[k / 3];
    vec4 at = vec4(VERTEX, 1.0);
    VERTEX = vec3(dot(joint_rows[k], at), dot(joint_rows[k + 1], at), dot(joint_rows[k + 2], at));
    NORMAL = vec3(dot(joint_rows[k].xyz, NORMAL), dot(joint_rows[k + 1].xyz, NORMAL), dot(joint_rows[k + 2].xyz, NORMAL));
    skin = CUSTOM0.rgb;
}



void fragment() {
    vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
    vec3 authored = normalize(NORMAL);
    float long2 = dot(face, face);
    vec3 flat_normal = authored;
    if (long2 > 1e-20) {
        flat_normal = face * inversesqrt(long2);
        if (dot(flat_normal, authored) < 0.0) {
            flat_normal = -flat_normal;
        }
    }
    ALBEDO = clamp(sera_armor_cel(skin, flat_normal, 0.32, 1.0, 1.0, false), vec3(0.0), vec3(1.0));
    ALBEDO = mix(ALBEDO, vec3(1.0, 0.42, 0.044), 0.32 * counter_light);
}
