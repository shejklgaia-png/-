shader_type spatial;
// 1体を1枚で描く塗り。部品の置き場所は、毎コマの表(downburst_look.gd)から読む。色の式は本編の装甲と同じ(sera_armor_cel)。
// UV.x = 関節の番号、UV.y = 塗りの番号、COLOR = 溝の陰(計算済み)。面の向きは頂点の物を使うので、筒はなめらか、装甲の面は平ら。
// kin = 関節の組(0 胴、1 左の送風機、2 右の送風機、3 巨大送風機)。now = 組ごとの x 灯り、y 斬られた時の赤み、z 焦げ
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_demo_light.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 joint_rows[288];
uniform vec3 tones[32];
uniform float lamps[32];
uniform float kin[96];
uniform vec4 now[4];
uniform vec4 hit_tint : source_color = vec4(1.0, 0.34, 0.16, 0.33);
varying mediump vec3 pigment;
varying flat mediump float lamp;
varying flat mediump vec3 mood;
void vertex() {
    int j = int(UV.x + 0.5);
    int k = j * 3;
    int m = int(UV.y + 0.5);
    vec4 at = vec4(VERTEX, 1.0);
    vec4 a = joint_rows[k];
    vec4 b = joint_rows[k + 1];
    vec4 c = joint_rows[k + 2];
    VERTEX = vec3(dot(a, at), dot(b, at), dot(c, at));
    NORMAL = vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL));
    pigment = tones[m] * COLOR.rgb;
    lamp = lamps[m];
    mood = now[int(kin[j] + 0.5)].xyz;
}
uniform float counter_light = 0.0;

void fragment() {
    vec3 paint = lamp > 0.5 ? mix(pigment * 0.12, pigment * 1.2, mood.x) : sera_armor_cel(pigment * (1.0 - 0.70 * mood.z), normalize(NORMAL), 0.32, 1.0, 1.0, false);
    if (lamp <= 0.5) paint = demo_steel(paint, normalize(NORMAL), VERTEX, INV_VIEW_MATRIX);
    paint = mix(paint, hit_tint.rgb, hit_tint.a * mood.y);
    ALBEDO = sera_far_side(clamp(paint, vec3(0.0), vec3(1.0)));
    ALBEDO = mix(ALBEDO, vec3(1.0, 0.42, 0.044), 0.72 * counter_light);
}
