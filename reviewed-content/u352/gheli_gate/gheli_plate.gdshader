shader_type spatial;
// 胴の塗り。機体の共通の塗り(sera_fullbody_material_shading_back のセル調の道)と同じ計算に、分割線の溝のノーマルマップを足す。
// 溝の絵は、機体の横(前後と高さ)と上(前後と左右)から当てる。左右は同じ絵で、向きは面ごとに合わせるので、鏡の側でも溝はへこむ。
// UV.y が 0.5 より大きい面だけに当てる。
render_mode unshaded, cull_back, depth_draw_opaque;
uniform sampler2D source_texture : source_color, filter_nearest, repeat_disable;
uniform sampler2D line_texture : filter_linear_mipmap, repeat_disable;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"
varying vec3 at;
varying flat vec3 left_way;
varying flat vec3 up_way;
varying flat vec3 front_way;

void vertex() {
    at = VERTEX / 1.2;
    left_way = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
    up_way = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
    front_way = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
}

uniform float counter_light = 0.0;

void fragment() {
    vec3 original = texture(source_texture, UV).rgb;
    vec3 authored = normalize(NORMAL);
    vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
    float size = dot(face, face);
    vec3 n = authored;
    if (UV2.x < 0.5 && size > 1e-20) {
        n = face * inversesqrt(size);
        if (dot(n, authored) < 0.0) {
            n = -n;
        }
    }
    vec2 side_at = vec2((at.z + 3.10) * 200.0, (0.98 - at.y) * 200.0) / vec2(1024.0, 512.0);
    vec2 top_at = vec2((at.z + 3.10) * 200.0, 320.0 + abs(at.x) * 200.0) / vec2(1024.0, 512.0);
    vec3 side_line = texture(line_texture, side_at).rgb;
    vec3 top_line = texture(line_texture, top_at).rgb;
    bool from_side = abs(dot(n, left_way)) > 0.5;
    vec3 line = from_side ? side_line : top_line;
    bool inside = from_side ? (at.y > -0.60 && at.y < 0.97) : abs(at.x) < 0.94;
    float shade = 1.0;
    float lip = 0.0;
    if (UV.y > 0.5 && inside) {
        vec2 tilt = (line.rg - vec2(128.0 / 255.0)) * (255.0 / 127.0) * 1.2;
        vec3 across = from_side ? up_way : left_way * sign(at.x);
        vec3 bend = front_way * tilt.x + across * tilt.y;
        bend -= n * dot(bend, n);
        lip = dot(bend, normalize(vec3(-0.50, 0.80, 0.30)));      // 光の当たる側の縁だけ、少し明るく
        n = normalize(n + bend * 1.3);
        shade = 1.0 - 0.30 * (1.0 - line.b);
    }
    ALBEDO = clamp(sera_armor_cel(original * shade, n, 0.32, 1.0, 1.0, false)
        + vec3(0.150, 0.146, 0.138) * smoothstep(0.08, 0.55, lip), vec3(0.0), vec3(1.0));
    ALBEDO = sera_far_side(ALBEDO);
    ALBEDO = mix(ALBEDO, vec3(1.0, 0.42, 0.044), 0.72 * counter_light);
}
