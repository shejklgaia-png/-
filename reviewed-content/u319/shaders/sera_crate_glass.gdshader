shader_type spatial;
// クレートのハイ版だけで使う、灯りと顔のガラスの塗り。1つの面で両方を描くので、描く回数は今と同じ。
// UV2.y が 1 の所が顔の黒いガラス。不透明のまま、表面の映り込みを見る角度で流す。ほかの所は水色の灯り。
render_mode cull_back, shadows_disabled, specular_disabled;
uniform sampler2D source_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 lamp_color : source_color = vec3(0.384, 0.863, 1.0);
uniform float lamp_power = 1.6;
uniform float reflection = 0.20;
#include "res://shaders/sera_far_side.gdshaderinc"
varying vec3 at;

void vertex() {
    at = VERTEX;
}

void fragment() {
    ROUGHNESS = 0.45;
    if (UV2.y < 0.5) {
        ALBEDO = lamp_color;
        EMISSION = lamp_color * lamp_power;
    } else {
        vec3 n = normalize(NORMAL);
        vec3 look = -normalize(VIEW);
        vec3 r = reflect(look, n);
        // まっすぐな斜めの帯が2本。位置は見る角度と一緒に動く
        float s = at.x * 3.1 + at.y * 1.9 + dot(r, vec3(1.15, 0.85, 0.0));
        s = fract(s * 0.62 + 0.08);
        float soft = max(fwidth(s), 0.006);
        float strip = smoothstep(0.18, 0.18 + soft, s) * (1.0 - smoothstep(0.34, 0.34 + soft, s));
        strip += 0.55 * smoothstep(0.39, 0.39 + soft, s) * (1.0 - smoothstep(0.43, 0.43 + soft, s));
        float grazing = pow(1.0 - max(dot(n, -look), 0.0), 3.0);
        vec3 color = texture(source_texture, UV).rgb * 0.80;
        color += vec3(0.62, 0.78, 0.90) * reflection * (strip + grazing * 1.4);
        ALBEDO = vec3(0.0);
        EMISSION = sera_far_side(clamp(color, vec3(0.0), vec3(1.0)));
    }
}
