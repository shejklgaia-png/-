shader_type spatial;
// セラホワイト(ハイモデル版)のバイザー。不透明の1枚のまま、暗いガラスの奥で光る受像器の列を、見る向きから計算する。
// 位置は頭の関節から見た頂点の位置。-Z が前。
render_mode unshaded, cull_back, depth_draw_opaque;
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 paint_all : source_color = vec4(0.0); // 塗装の色。a が 0 なら元の色のまま
uniform float power = 1.0;
uniform float broken = 0.0; // 1 = 破損。向かって左の列が消え、残りも弱い
varying vec3 spot;
varying vec3 ray;

// 白い光の分は残し、色の分だけを選んだ色へ替える
vec3 repaint(vec3 c) {
    if (paint_all.a <= 0.0) { return c; }
    float white = min(c.r, min(c.g, c.b));
    return vec3(white) * 0.9 + paint_all.rgb * (max(c.r, max(c.g, c.b)) - white) * 1.12;
}

void vertex() {
    mat3 back = transpose(mat3(MODELVIEW_MATRIX));
    vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
    ray = back * (PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, -1.0) : seen);
    spot = VERTEX;
}

void fragment() {
    const float CELL = 0.0215;
    vec3 r = normalize(ray);
    // 面の継ぎ目が光に出ないよう、向きは硝子の丸み(だ円体)から計算する
    vec3 n = normalize(vec3(spot.x / 0.0174, (spot.y - 0.118) / 0.0225, (spot.z + 0.020) / 0.0207));
    // 奥: 顔の丸みに沿う横一列の受像器。明かりがゆっくり左右へ動く
    vec3 d = refract(r, n, 0.80);
    vec2 q = spot.xy + d.xy * ((-0.098 - spot.z) / max(d.z, 0.15));
    q.y -= 0.094 + q.x * q.x * 0.55;
    float soft = clamp(fwidth(q.y) * 1.3, 0.0008, 0.02);
    float reach = 1.0 - smoothstep(0.066, 0.100, abs(q.x));
    float beam = (1.0 - smoothstep(0.0125, 0.0125 + soft, abs(q.y))) * reach;
    float edge = (1.0 - smoothstep(0.0006, 0.0006 + soft, abs(abs(q.y) - 0.0132))) * reach;
    float id = floor(q.x / CELL + 0.5);
    float far = length(vec2(q.x - id * CELL, q.y));
    float scan = exp(-pow((id * CELL - 0.075 * sin(TIME * 1.1)) * 24.0, 2.0));
    float live = mix(1.0, step(-0.5, id) * (0.45 + 0.55 * step(0.12, fract(TIME * 0.37 + id * 0.31))), broken) * power;
    vec3 col = vec3(0.012, 0.016, 0.024);
    col += vec3(0.034, 0.046, 0.058) * beam + vec3(0.075, 0.120, 0.150) * edge;
    col = mix(col, vec3(0.012, 0.022, 0.032), (1.0 - smoothstep(0.0084, 0.0084 + soft, far)) * reach);
    col += vec3(0.080, 0.180, 0.220) * (1.0 - smoothstep(0.0006, 0.0006 + soft, abs(far - 0.0080))) * reach * mix(0.4, 1.0, live);
    vec3 lamp = mix(vec3(0.045, 0.330, 0.480), vec3(0.300, 0.860, 1.000), scan);
    col += lamp * (1.0 - smoothstep(0.0044, 0.0044 + soft, far)) * reach * live;
    col += vec3(0.60, 0.72, 0.76) * (1.0 - smoothstep(0.0016, 0.0016 + soft, far)) * reach * scan * live;
    col += lamp * (0.26 * exp(-abs(q.y) * 62.0) + 0.09 * exp(-abs(q.y) * 18.0)) * reach * mix(1.0, smoothstep(0.045, -0.030, q.x), broken) * power * (0.45 + 0.75 * exp(-pow((q.x - 0.075 * sin(TIME * 1.1)) * 15.0, 2.0)));
    // 手前: 斜めから見るほど濃く、空の映り込みが細く動く
    float slant = 1.0 - clamp(-dot(r, n), 0.0, 1.0);
    vec3 mirror = reflect(r, n);
    float strip = smoothstep(0.055, 0.015, abs(mirror.y - 0.17 - 0.10 * mirror.x)) * smoothstep(0.62, 0.20, abs(mirror.x + 0.42));
    strip += 0.45 * smoothstep(0.018, 0.004, abs(mirror.y - 0.075 - 0.10 * mirror.x)) * smoothstep(0.55, 0.20, abs(mirror.x + 0.42));
    col = col * (1.0 - 0.40 * slant * slant) + vec3(0.150, 0.190, 0.230) * strip + vec3(0.040, 0.056, 0.078) * smoothstep(-0.35, 0.55, mirror.y) + vec3(0.070, 0.092, 0.122) * pow(slant, 2.5);
    ALBEDO = sera_far_side(clamp(repaint(col), vec3(0.0), vec3(1.0)));
}
