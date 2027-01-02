shader_type spatial;
// カイトのハイ版の装甲。全部の関節を1枚で描く(kite_look.gd)。曲面は、形が持つ向きでなめらかに塗る。隙間の陰は頂点の色に入れてある。
//色の付け方は sera_fullbody_material_shading_back の、単色の装甲の通り道と同じ。
render_mode unshaded, cull_back, depth_draw_opaque;
uniform vec4 joint_rows[288];
varying vec3 skin;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_demo_light.gdshaderinc"

uniform float counter_mask[96];
varying flat float counter_light;

void vertex() {
    int k = int(COLOR.a * 255.0 + 0.5) * 3;
    counter_light = counter_mask[k / 3];
    vec4 at = vec4(VERTEX, 1.0);
    VERTEX = vec3(dot(joint_rows[k], at), dot(joint_rows[k + 1], at), dot(joint_rows[k + 2], at));
    NORMAL = vec3(dot(joint_rows[k].xyz, NORMAL), dot(joint_rows[k + 1].xyz, NORMAL), dot(joint_rows[k + 2].xyz, NORMAL));
    skin = COLOR.rgb;
}



void fragment() {
    vec3 paint = sera_armor_cel(skin, normalize(NORMAL), 0.32, 1.0, 1.0, false);
    paint = demo_steel(paint, normalize(NORMAL), VERTEX, INV_VIEW_MATRIX);
    ALBEDO = clamp(paint, vec3(0.0), vec3(1.0));
    ALBEDO = mix(ALBEDO, vec3(1.0, 0.42, 0.044), 0.32 * counter_light);
}
