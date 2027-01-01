shader_type spatial;
// 給弾ホース。塗装した金属のようなつや。輪の上面に細く強い光、下の縁に弱い照り返し。溝(暗い色)には光を乗せない。
render_mode unshaded, cull_back, depth_draw_opaque;
uniform sampler2D source_texture : source_color, filter_nearest, repeat_disable;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"

// 遠くで細い光がちらつかないよう、境を画面の細かさに合わせてぼかす
float edge(float at, float value) {
    float soft = max(fwidth(value), 0.012);
    return smoothstep(at - soft, at + soft, value);
}

void fragment() {
    vec3 pigment = texture(source_texture, UV).rgb * COLOR.rgb;
    vec3 n = normalize(NORMAL);
    vec3 eye = normalize(VIEW);
    float skin = smoothstep(0.20, 0.30, texture(source_texture, UV).r);
    vec3 paint = sera_armor_cel(pigment, n, 0.0, 0.0, 1.0, false);
    // 上は明るく、横の腹は一段沈める。つやのある物は、明暗の差が大きい
    vec3 ray = reflect(-eye, n);
    float sky = smoothstep(-0.10, 0.12, ray.y * 0.85 + ray.x * -0.35);
    paint *= mix(1.0, mix(0.66, 1.10, sky), skin);
    // 細く強い光
    float key = dot(n, normalize(normalize(vec3(-0.42, 0.80, 0.42)) + eye));
    float line = edge(0.978, key);
    float glow = smoothstep(0.80, 0.98, key);
    // 立った管にも光が途切れず走るよう、縦に長い灯りの映り込みを足す
    float tall = abs(ray.x + 0.60);
    float soft = max(fwidth(tall), 0.02);
    line = max(line, (1.0 - smoothstep(0.075 - soft, 0.075 + soft, tall)) * smoothstep(-0.35, 0.05, ray.y) * 0.62);
    paint += skin * (vec3(0.085, 0.075, 0.055) * glow);
    paint = mix(paint, vec3(1.0, 0.965, 0.88), skin * line * 0.88);
    // 反対の縁の弱い照り返し
    float rim = pow(1.0 - clamp(dot(n, eye), 0.0, 1.0), 3.0) * smoothstep(0.0, 0.6, -n.y + n.x * 0.6);
    paint += skin * rim * vec3(0.12, 0.13, 0.15);
    ALBEDO = sera_far_side(clamp(paint, vec3(0.0), vec3(1.0)));
}
