// 分割線の溝。板の上に置いた細い帯（UV2.y が片側1、反対側2）を、溝の断面のノーマルマップで凹ませて見せる。
// 帯を横切る向きを画面上の変化から求めるので、接線は要らず、鏡に写した面や裏返した面でも必ず凹む。
// 返り値: xyz = 傾けた面の向き（視点の座標）、w = 溝の底の薄い影。
uniform sampler2D groove_map : filter_linear_mipmap, repeat_disable;

vec4 sera_groove(vec3 normal, vec3 right, vec3 up, float band_x, float band_y, float band) {
    vec4 cut = texture(groove_map, vec2(band - 1.0, 0.5));
    vec3 across = cross(up, normal) * band_x + cross(normal, right) * band_y;
    across *= sign(dot(cross(right, up), normal));
    float size = length(across);
    if (size < 1e-12) {
        return vec4(normal, 1.0);
    }
    return vec4(normalize(normal * (cut.b * 2.0 - 1.0) + across / size * (cut.r * 2.0 - 1.0)), cut.a);
}
