shader_type spatial;
// 前後の窓の、煤けた厚いガラス。不透明のまま描くので、半透明の重ね描きは増えない。
// UV2 に車体の座標(左右、高さ)が入っている。目線をガラスの奥へ延ばし、手前の骨と奥の壁を違う深さに置くので、見る角度で中がずれて動く。
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D source_texture : source_color, filter_nearest, repeat_disable;
uniform float rib_depth = 0.10;   // 手前の骨までの深さ(m)
uniform float wall_depth = 0.34;  // 奥の壁までの深さ(m)
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"
varying vec3 at;
varying vec3 eye;
varying vec3 out_n;

void vertex() {
    at = VERTEX;
    out_n = NORMAL;
    eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

float bar(float v, float half_width, float soft) {
    return 1.0 - smoothstep(half_width, half_width + soft, abs(v));
}

void fragment() {
    vec3 surface = texture(source_texture, UV).rgb;
    vec3 n = normalize(NORMAL);
    vec3 ln = normalize(out_n);
    vec3 dir = normalize(at - eye);
    vec3 d = refract(dir, ln, 0.80);
    vec2 slide = d.xy / max(abs(d.z), 0.30);
    vec2 p1 = UV2 + slide * rib_depth;
    vec2 p2 = UV2 + slide * wall_depth;
    // 奥の壁: 下ほど暗い。横の桟と、中央の柱
    float wall = mix(0.012, 0.050, smoothstep(4.25, 5.05, p2.y));
    wall += 0.030 * bar(fract(p2.y / 0.150) - 0.5, 0.10, 0.05) * bar(p2.x, 0.150, 0.010);
    wall += 0.045 * bar(p2.x, 0.022, 0.008);
    vec3 inner = vec3(0.92, 0.97, 1.08) * wall;
    // 手前の骨: 左右2本の縦の骨と、折れ目の高さの横の骨
    float rib = max(bar(abs(p1.x) - 0.115, 0.011, 0.005), bar(p1.y - 4.93, 0.012, 0.005) * bar(p1.x, 0.115, 0.005));
    inner = mix(inner, vec3(0.105, 0.108, 0.116), rib);
    // 縁や斜めから見た所ほどガラスの色が濃く、正面は奥が見える
    float face = clamp(-dot(ln, dir), 0.0, 1.0);
    float thick = mix(0.96, 0.66, smoothstep(0.25, 0.92, face));
    vec3 glass = mix(inner, sera_armor_cel(surface, n, 0.55, 1.2, 1.0, false), thick);
    // 細い映り込み。中とは逆へ、見る角度で動く斜めの筋
    vec2 r = UV2 - slide * 0.45;
    float a = r.y - r.x * 0.62;
    float strip = smoothstep(5.015, 5.022, a) * (1.0 - smoothstep(5.070, 5.077, a));
    float line2 = smoothstep(4.985, 4.989, a) * (1.0 - smoothstep(4.997, 5.001, a));
    float sky = pow(1.0 - face, 3.0);
    glass += vec3(0.085, 0.092, 0.105) * strip + vec3(0.055, 0.060, 0.070) * line2 + vec3(0.10, 0.12, 0.15) * sky;
    ALBEDO = sera_far_side(clamp(glass, vec3(0.0), vec3(1.0)));
}
