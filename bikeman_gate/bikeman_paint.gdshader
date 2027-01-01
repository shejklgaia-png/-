shader_type spatial;
// 装甲と管の塗り。色の式は共通の装甲(sera_armor_cel)をそのまま呼ぶ。足したのは、分割線をノーマルマップの浅い溝で見せる所だけ。
// UV2.x が 0.5 より大きい = なめらかに描く印(共通の塗りと同じ決まり)。残りの幅に、溝の絵の位置を入れてある。
render_mode unshaded, cull_back, depth_draw_opaque;
uniform sampler2D source_texture : source_color, filter_nearest, repeat_disable;
uniform sampler2D groove_texture : filter_linear_mipmap, repeat_disable; // 赤緑=溝の壁の傾き、青=溝の底
uniform float floor_shade = 0.42;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"
varying vec2 groove_uv;

void vertex() {
    groove_uv = vec2((UV2.x > 0.5 ? UV2.x - 0.55 : UV2.x) / 0.45, UV2.y);
}

void fragment() {
    vec3 surface = texture(source_texture, UV).rgb;
    vec3 n = normalize(NORMAL);
    vec3 groove = texture(groove_texture, groove_uv).rgb;
    vec2 tilt = (groove.rg * 255.0 - 128.0) / 127.0;
    // 絵の横と縦が、画面の上でどちらを向くかを画素の並びから出す。左右を鏡に写した腕や脚でも、溝の向きは裏返らない。
    vec3 px = dFdx(VERTEX);
    vec3 py = dFdy(VERTEX);
    vec2 ux = dFdx(groove_uv);
    vec2 uy = dFdy(groove_uv);
    if (dot(tilt, tilt) > 0.0006) {
        vec3 a = cross(py, n);
        vec3 b = cross(n, px);
        vec3 along_u = a * ux.x + b * uy.x;
        vec3 along_v = a * ux.y + b * uy.y;
        float size = inversesqrt(max(max(dot(along_u, along_u), dot(along_v, along_v)), 1e-24));
        float side = dot(cross(px, py), n) < 0.0 ? -1.0 : 1.0;
        n = normalize(n * sqrt(max(1.0 - dot(tilt, tilt), 0.1)) + (along_u * tilt.x + along_v * tilt.y) * size * side);
    }
    ALBEDO = sera_far_side(clamp(sera_armor_cel(surface * (1.0 - floor_shade * groove.b), n, 0.32, 1.0, 1.0, false), vec3(0.0), vec3(1.0)));
}
