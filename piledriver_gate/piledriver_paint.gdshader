shader_type spatial;
// 1体を1枚で描く塗り。部品の置き場所は、毎コマの表(piledriver_look.gd)から読む。色の式は本編の装甲と同じ(sera_armor_cel)。
// UV.x = 関節の番号、UV.y = 塗りの番号、COLOR = 溝の陰(計算済み)。面の向きは頂点の物を使うので、筒はなめらか、装甲の面は平ら。
// UV2.y が 1〜2 の所は分割線。溝の絵と読み方は全機共通の物(textures/sera_groove_normal.png)。絵が無い間は平らに描く。
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 joint_rows[288];
uniform vec3 tones[32];
uniform float lamps[32];
uniform sampler2D groove_map : filter_linear_mipmap, repeat_disable;
uniform bool groove_on = false;
varying mediump vec3 pigment;
varying flat mediump float lamp;
void vertex() {
    int k = int(UV.x + 0.5) * 3;
    int m = int(UV.y + 0.5);
    vec4 at = vec4(VERTEX, 1.0);
    vec4 a = joint_rows[k];
    vec4 b = joint_rows[k + 1];
    vec4 c = joint_rows[k + 2];
    VERTEX = vec3(dot(a, at), dot(b, at), dot(c, at));
    NORMAL = vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL));
    pigment = tones[m] * COLOR.rgb;
    lamp = lamps[m];
}
void fragment() {
    vec3 n = normalize(NORMAL);
    vec3 color = pigment;
    if (groove_on && UV2.y > 0.9) {
        vec4 groove = texture(groove_map, vec2(UV2.y - 1.0, 0.5));
        vec3 across = cross(dFdy(VERTEX), n) * dFdx(UV2.y) + cross(n, dFdx(VERTEX)) * dFdy(UV2.y);
        across *= sign(dot(cross(dFdx(VERTEX), dFdy(VERTEX)), n));
        float across_length = length(across);
        if (across_length > 1e-12) {
            n = normalize(n * (groove.b * 2.0 - 1.0) + across / across_length * (groove.r * 2.0 - 1.0));
        }
        color *= groove.a;
    }
    vec3 paint = lamp > 0.5 ? pigment * 1.2 : sera_armor_cel(color, n, 0.32, 1.0, 1.0, false);
    ALBEDO = sera_far_side(clamp(paint, vec3(0.0), vec3(1.0)));
}
