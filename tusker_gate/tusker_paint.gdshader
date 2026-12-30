shader_type spatial;
// 1体を1枚で描く塗り。関節の置き場所は、毎コマの表(tusker_look.gd)から読む。色の式は本編の装甲と同じ(sera_armor_cel)。
// UV.x = 関節の番号、UV.y = 1なら灯り、2なら目のガラス。COLOR = 塗りの色。面の向きは頂点の物なので、丸い所はなめらか、装甲の面は平ら。
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 joint_rows[288];
uniform sampler2D groove_map : filter_linear_mipmap, repeat_disable;      // 分割線の溝のノーマルマップ(全機共通)。横=溝を横切る向き、A=底の薄い影
uniform sampler2D wear_map : filter_linear_mipmap, repeat_enable;      // R=欠けの塊 G=むら
uniform vec4 hit = vec4(0.0);      // 被弾の色と濃さ
varying vec3 pigment;
varying mediump float lamp;
varying vec3 spot;      // ガラスの、頭から見た位置
varying mediump vec3 flat_n;
varying mediump float grime;
varying mediump float cross_at;      // 溝を横切る位置 0〜1
varying vec3 look;      // 目からガラスへ向かう線(頭から見た向き)

// 暗く透けるガラス。灯りは板の0.16m奥にあり、見る角度で動く。絵は使わず、不透明のまま1回で描く
vec3 glass(vec3 at, vec3 ray, float facing) {
    vec3 d = normalize(ray);
    vec3 p = at + d * (0.16 / max(-d.z, 0.35));
    float down = clamp((1.60 - p.y) / 0.63, 0.0, 1.0);
    vec3 deep = mix(vec3(0.010, 0.120, 0.180), vec3(0.030, 0.430, 0.550), down * 0.85);
    vec2 q = vec2(p.x / 0.55, (p.y - 1.13) / 0.27);
    float glow = exp(-dot(q, q));
    vec3 c = mix(deep, vec3(0.170, 0.870, 0.950), glow * 0.92);
    c *= mix(0.42, 1.0, smoothstep(1.62, 1.47, p.y));      // 奥に落ちる、ひさしの影
    float s = fract((at.x + at.y * 0.7 - d.x * 0.9) / 1.2) * 1.2;      // 表の映り込み
    float shine = smoothstep(0.92, 0.94, s) * smoothstep(1.06, 1.04, s) + 0.7 * smoothstep(1.10, 1.115, s) * smoothstep(1.155, 1.14, s);
    float rim = 1.0 - clamp(facing, 0.0, 1.0);
    return c + vec3(0.50, 0.72, 0.78) * (shine * 0.20 + rim * rim * rim * 0.30);
}
// 透けるガラスの灯り。面は1枚の不透明のまま、奥の銀の椀と光る球を、見る角度でずらして見せる。
// q 板の中の位置(-1〜1)、size 半分の大きさ(m)と種類(0角 1丸 2赤)、ray 板から見た視線、px 1画素の大きさ(m)
vec3 lens(vec2 q, vec3 size, vec3 ray, float px) {
    vec2 h = size.xy;
    float m = min(h.x, h.y);
    vec3 t = normalize(ray);
    vec2 slide = t.xy / max(-t.z, 0.32);
    vec2 p = q * h;
    bool ball = size.z > 0.5 && size.z < 1.5;
    vec3 tint = size.z > 1.5 ? vec3(1.0, 0.10, 0.06) : vec3(1.0, 0.56, 0.10);
    vec3 hot = size.z > 1.5 ? vec3(1.0, 0.74, 0.62) : vec3(1.0, 0.90, 0.58);
    // 表のガラスの、細い縦の筋。細かすぎて見えない距離では消す
    float pitch = clamp(m * 0.36, 0.016, 0.045);
    float near = clamp(1.7 - 2.4 * px / pitch, 0.0, 1.0);
    float flute = abs(fract(p.x / pitch) - 0.5) * 2.0;
    // 長い灯りは、椀を横(縦)に並べる
    vec2 n = ball ? vec2(1.0) : max(vec2(1.0), floor(h / m * 0.72 + 0.30));
    bool tube = !ball && size.z < 1.5 && max(h.x, h.y) > m * 3.4;      // 細長い灯りは、奥に1本の光る管
    n = tube ? vec2(1.0) : n;
    vec2 cell = h / n;
    vec2 mid = ((clamp(floor((q * 0.5 + 0.5) * n), vec2(0.0), n - 1.0) + 0.5) / n * 2.0 - 1.0) * h;
    float c = min(cell.x, cell.y);
    vec2 b = (p + slide * m * 0.70 - mid) / min(cell, vec2(c * 1.12));      // 鏡は丸く
    vec2 along = tube ? max(h - c * 1.35, vec2(0.0)) : vec2(0.0);
    vec2 deep = p + slide * m * 0.70 - mid;
    float r = tube ? length(deep - clamp(deep, -along, along)) / (c * 1.12) : length(b);
    // 銀の椀。奥から口へなめらかに暗くし、輪は口の縁の1本だけ
    float shine = smoothstep(0.9, -0.9, b.y + 0.35 * b.x);
    vec3 silver = mix(vec3(0.30, 0.29, 0.31), vec3(1.0, 0.99, 0.97), shine) * mix(1.0, 0.34, smoothstep(0.35, 1.15, r));
    float lip = smoothstep(0.07, 0.025, abs(r - 0.93)) * smoothstep(0.12, 0.04, px / m);
    // 中心に、丸い球を1つ
    vec2 core = p + slide * m * 0.34 - mid;
    float e = length(core - clamp(core, -along, along)) / c * (tube ? 1.3 : 1.0);
    vec3 lit = silver * mix(vec3(1.0), tint, 0.86);      // 小さい灯りは色つきのガラス
    lit *= mix(1.0, 0.95 + 0.07 * flute, near);
    lit += tint * lip * mix(0.10, 0.45, shine);
    lit += tint * exp(-e * e * 1.5) * 0.66;
    lit = mix(lit, mix(hot, vec3(1.0, 0.98, 0.90), smoothstep(0.30, 0.05, e) * 0.6), smoothstep(0.47, 0.33, e));      // 球。中ほど白い
    lit = mix(lit, tint * 0.98 + hot * 0.14, smoothstep(0.16, 0.48, px / m));      // 遠くでは、点いた1つの光に
    if (size.z > 1.5) {      // 尾灯。縦の細かい溝と、反射の粒
        float rib = abs(fract(q.x * h.x / 0.030) - 0.5) * 2.0;
        vec2 g = fract(vec2(q.x * h.x / 0.030, q.y * h.y / 0.034)) - 0.5;
        float fine = clamp(1.7 - 80.0 * px, 0.0, 1.0);
        lit *= mix(1.0, 0.62 + 0.62 * rib, fine);
        lit += vec3(1.0, 0.55, 0.48) * smoothstep(0.30, 0.10, length(g)) * fine * 0.34;
    }
    // 板の縁と、表の映り込み。大きい灯りだけにはっきり、灯りごとに傾きと太さを変える
    float edge = ball ? 1.0 - length(q) : min(h.x - abs(q.x * h.x), h.y - abs(q.y * h.y)) / m;
    lit *= mix(1.0, mix(0.45, 1.0, smoothstep(0.02, 0.15, edge)), clamp(1.6 - 9.0 * px / m, 0.0, 1.0));
    float odd = fract(h.x * 43.7 + h.y * 91.3);
    float s = fract((q.x * h.x + q.y * h.y * (0.35 + 0.9 * odd)) / (m * 5.0) - t.x * 0.8 + 0.15 + 0.3 * odd);
    float glint = smoothstep(0.42, 0.45, s) * smoothstep(0.63 - 0.12 * odd, 0.60 - 0.12 * odd, s) + 0.7 * smoothstep(0.64, 0.655, s) * smoothstep(0.70, 0.685, s);
    float rim = 1.0 + t.z;
    return lit + vec3(0.80, 0.86, 0.92) * (glint * near * mix(0.03, 0.22, smoothstep(0.045, 0.085, m)) + rim * rim * rim * 0.40);
}

void vertex() {
    int joint = int(UV.x + 0.5);
    int k = joint * 3;
    grime = (UV.x - float(joint)) * 2.5;
    spot = VERTEX;
    flat_n = NORMAL;
    vec4 at = vec4(VERTEX, 1.0);
    vec4 a = joint_rows[k];
    vec4 b = joint_rows[k + 1];
    vec4 c = joint_rows[k + 2];
    if (UV.y > 1.5) {
        vec3 far = transpose(mat3(MODEL_MATRIX)) * ((MODEL_MATRIX * vec4(dot(a, at), dot(b, at), dot(c, at), 1.0)).xyz - CAMERA_POSITION_WORLD);
        look = far.x * a.xyz + far.y * b.xyz + far.z * c.xyz;
    }
    pigment = COLOR.rgb;
    lamp = UV.y;
    cross_at = COLOR.a;
    if (UV.y < -0.5) {      // 分割線の溝。横切る向きを、画面の向きへ
        float turn = (-UV.y - 1.05) / 0.9 * TAU;
        vec3 t0 = normalize(cross(abs(NORMAL.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), NORMAL));
        vec3 u = t0 * cos(turn) + cross(NORMAL, t0) * sin(turn);
        look = normalize(mat3(MODELVIEW_MATRIX) * vec3(dot(a.xyz, u), dot(b.xyz, u), dot(c.xyz, u)));
    }
    if (UV.y > 9.5) {      // 灯り。色の欄に、板の中の位置と大きさが入っている
        float code = UV.y - 10.0;
        float turn = (fract(code) - 0.05) / 0.9 * TAU;
        float whole = floor(code);
        vec3 t0 = normalize(cross(abs(NORMAL.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), NORMAL));
        vec3 u = t0 * cos(turn) + cross(NORMAL, t0) * sin(turn);
        look = vec3(dot(look, u), dot(look, cross(NORMAL, u)), dot(look, NORMAL));
        spot = vec3(COLOR.rg * 2.0 - 1.0, 0.0);
        pigment = vec3(COLOR.b * 0.64, floor(whole / 4.0) * 0.01, mod(whole, 4.0));
        lamp = 9.0;
    }
    VERTEX = vec3(dot(a, at), dot(b, at), dot(c, at));
    NORMAL = vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL));
}
void fragment() {
    vec2 step_px = fwidth(spot.xy);      // 分かれ道の外で測る
    vec3 tint = pigment;
    vec3 face = NORMAL;
    if (lamp < -0.5) {      // 分割線の溝。線は描かず、ノーマルマップで両側の壁を傾け、底だけ薄く暗くする
        vec4 g = texture(groove_map, vec2(cross_at, 0.5));
        float lean = g.r * 2.0 - 1.0;
        face = NORMAL * sqrt(max(1.0 - lean * lean, 0.0)) + look * lean;
        tint *= g.a;
    } else if (lamp < 0.5) {      // 縁の擦れと、下側の汚れ。1画素に絵を1回だけ読む
        vec3 an = abs(flat_n);
        vec2 at = an.z > max(an.x, an.y) ? spot.xy : (an.x > an.y ? spot.zy : spot.xz);
        vec2 m = texture(wear_map, at * 0.42).rg;
        float bright = smoothstep(0.24, 0.45, max(tint.r, tint.b));
        float edge = clamp(lamp * 2.86, 0.0, 1.0);      // 面0 面取り0.57 稜線1
        float chip = smoothstep(0.0, 0.04, m.r - mix(1.18, 0.80, edge) - 0.26 * (1.0 - smoothstep(0.45, 0.85, m.g)) + 0.13 * grime) * bright;      // 縁だけ。むらの濃い所に集め、地面に近いほど増やす
        tint = mix(tint, vec3(0.42, 0.31, 0.23) * (0.55 + 0.45 * tint.r), chip * 0.58);
        float soil = clamp(grime * (0.35 + 0.95 * m.g) , 0.0, 1.0);
        tint = mix(tint, vec3(0.42, 0.31, 0.20), soil * mix(0.14, 0.26, bright));
        tint *= 0.975 + 0.04 * m.g;
    }
    vec3 paint = lamp > 0.5 ? pigment * 1.06 : sera_armor_cel(tint, normalize(face), 0.32, 1.0, 1.0, false);
    if (lamp > 5.0) {
        paint = lens(spot.xy, pigment, look, max(step_px.x * pigment.x, step_px.y * pigment.y));
    } else if (lamp > 1.5) {
        paint = glass(spot, look, dot(normalize(NORMAL), VIEW));
    }
    paint = mix(clamp(paint, vec3(0.0), vec3(1.0)), hit.rgb, hit.a);
    ALBEDO = sera_far_side(paint);
}
