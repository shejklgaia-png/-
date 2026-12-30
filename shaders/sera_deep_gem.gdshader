shader_type spatial;
// 透ける宝石。目線を中へ折り曲げ、奥の割れ目と骨組みを2つの深さに描く。稜線の帯は絵の明るい所で分かる。
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
uniform sampler2D source_texture : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(0.29, 0.47, 1.0, 1.0);
uniform vec3 ridge : source_color = vec3(0.60, 0.72, 1.0);
uniform float cell = 0.052;
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 paint_all : source_color = vec4(0.0); // 塗装の色。a が 0 なら元の色のまま
varying vec3 at;
varying vec3 eye;
varying vec3 out_n;

void vertex() {
    at = VERTEX;
    out_n = NORMAL;
    eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

vec2 cracks(vec3 p, float s) { // x = 割れ目の面の明るさ, y = 割れ目の線
    vec3 a = vec3(dot(p, vec3(0.83, 0.42, 0.36)), dot(p, vec3(-0.30, 0.88, -0.37)), dot(p, vec3(0.42, -0.28, 0.86))) / s;
    vec3 f = fract(a);
    vec3 w = abs(f * 2.0 - 1.0);
    vec3 edge = min(f, 1.0 - f);
    vec3 soft = max(fwidth(a), vec3(0.02));
    vec3 l = 1.0 - smoothstep(vec3(0.015), vec3(0.015) + soft * 1.6, edge);
    float side = mod(dot(floor(a), vec3(1.0, 2.0, 3.0)), 5.0) * 0.2;
    return vec2(0.24 + 0.36 * side + 0.22 * w.x * w.y, max(l.x, max(l.y, l.z * 0.7)));
}

void fragment() {
    vec3 paint = texture(source_texture, UV).rgb;
    vec3 base = tint.rgb;
    vec3 shine = ridge;
    if (paint_all.a > 0.0) { // 選んだ色は、絵の明るさだけを掛けて使う
        base = paint_all.rgb;
        shine = mix(paint_all.rgb, vec3(1.0), 0.5);
        paint = vec3(max(paint.r, max(paint.g, paint.b)));
    }
    vec3 n = normalize(NORMAL);
    vec3 ln = normalize(out_n);
    vec3 dir = normalize(at - eye);
    float face = clamp(-dot(ln, dir), 0.0, 1.0);
    vec3 d = refract(dir, ln, 0.62);
    vec2 near = cracks(at + d * 0.020, cell);
    vec2 far = cracks(at + d * 0.055 + vec3(0.013), cell * 1.35);
    vec3 body = paint * base;
    vec3 deep = base * vec3(0.07, 0.06, 0.22);
    vec3 inner = mix(deep, body * 1.15, near.x * 0.7 + far.x * 0.3);
    inner += base * (near.y * 0.02 + far.y * 0.01);      // 奥の割れ目は面の濃淡だけで見せ、線はほぼ消す
    // 縁は厚く見えて明るく、正面は奥の暗さが見える
    vec3 color = mix(body * 1.25 + base * 0.10, inner, smoothstep(0.10, 0.75, face) * 0.85);
    vec3 vn = n.z < 0.0 ? -n : n;
    color *= mix(0.70, 1.18, smoothstep(-0.35, 0.75, dot(vn, normalize(vec3(-0.71, 0.73, 0.44)))));
    float edge = smoothstep(0.62, 0.92, paint.r);
    color = mix(color, shine, edge * 0.62);
    vec3 wave = normalize(vn + vec3(sin(at.y * 46.0 + at.z * 21.0), sin(at.x * 39.0 - at.z * 33.0), 0.0) * 0.16); // 平らな面が一度に白く光らないように
    vec3 ray = reflect(vec3(0.0, 0.0, -1.0), wave);
    float strip = smoothstep(0.930, 0.968, dot(ray, normalize(vec3(-0.80, 0.58, -0.05))));
    float thin = smoothstep(0.978, 0.990, dot(ray, normalize(vec3(0.62, 0.70, 0.30))));
    color += vec3(0.20, 0.26, 0.40) * strip + vec3(0.14, 0.18, 0.26) * thin;
    ALBEDO = sera_far_side(clamp(color, vec3(0.0), vec3(1.0)));
}
