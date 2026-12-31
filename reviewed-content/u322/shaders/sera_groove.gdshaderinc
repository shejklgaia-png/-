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

// 機体の分割線の影の濃さ。全機共通で、ここだけで変える。0 = 影なし、1 = 黒。
uniform float groove_dark : hint_range(0.0, 1.0) = 0.55;
// 1 = 白い板の影を温かい灰へ寄せる（ふつうの機体）。0 = 原画どおりの灰色（sera_fullbody_material_preview.gd の GREY_GROOVES）。
uniform float groove_warm : hint_range(0.0, 1.0) = 1.0;

// 寄りで線を細く戻す強さ。0 = 戻さない（戦闘、カスタマイズ）、1 = 戻す（オープニングの映像。opening/cinema/light_pass.gd）。
uniform float groove_close : hint_range(0.0, 1.0) = 0.0;

// 溝の中の場所ごとの、影の強さ（x、0〜1）と、縁に乗る光（y、0〜1）。
// 遠くで細い時は、溝の絵の断面をそのまま使って1本の線として読ませる。
// 近くで大きく見える時（帯が5画素より広い）は、光の側の壁を濃い影、反対側の壁と縁を明るくして、描いた線でなく彫った溝に見せる。
vec2 sera_groove_cut(vec3 normal, vec3 right, vec3 up, float band_x, float band_y, float band, vec3 light) {
    // 帯は遊ぶ距離で見える幅まで広げてある（scripts/sera_groove_width.gd）。映像の寄りでは、彫った時の幅（約0.56倍）へ戻す
    float slim = mix(1.0, 1.78, groove_close * smoothstep(6.0, 14.0, 1.0 / max(length(vec2(band_x, band_y)), 1e-4)));
    band = clamp((band - 1.5) * slim + 1.5, 1.0, 2.0);
    band_x *= slim;
    band_y *= slim;
    float line = (1.0 - texture(groove_map, vec2(band - 1.0, 0.5)).a) / 0.86;
    float near = smoothstep(5.0, 8.0, 1.0 / max(length(vec2(band_x, band_y)), 1e-4));
    if (near <= 0.0) {
        return vec2(line, 0.0);
    }
    vec3 across = cross(up, normal) * band_x + cross(normal, right) * band_y;
    across *= sign(dot(cross(right, up), normal));
    vec3 slant = light - normal * dot(light, normal);
    float side = dot(across, slant) / max(length(across) * length(slant), 1e-6);
    // 板が光へまっすぐ向く所は、どちらの壁が光の側か決まらない。明暗が途中で入れ替わらないよう、ふつうの断面へ戻す
    near *= mix(smoothstep(0.20, 0.45, length(slant)), 1.0, groove_warm);
    float lit = mix(2.0 - band, band - 1.0, smoothstep(-0.25, 0.25, side)); // 1 = 光の側の縁
    float cut = mix(0.35, 1.0, smoothstep(0.30, 0.45, lit));        // 光を受ける壁 → 底
    cut = mix(cut, 1.25, smoothstep(0.62, 0.74, lit));              // 光の側の壁は、いちばん濃い
    cut *= smoothstep(0.16, 0.22, lit) * (1.0 - smoothstep(0.88, 0.94, lit));
    float lip = smoothstep(0.0, 0.06, lit) * (1.0 - smoothstep(0.14, 0.20, lit));
    return mix(vec2(line, 0.0), vec2(cut, lip), near);
}

// 影は黒や灰色で塗らず、周りの板の色を暗く、少し濃くした色にする（白い板は温かい灰、青い板は濃い青）。
vec3 sera_groove_color(vec3 plate, vec2 cut) {
    float dark = min(groove_dark * cut.x, 0.95);
    vec3 deep = plate * (1.0 - dark);
    float grey = dot(deep, vec3(0.30, 0.60, 0.10));
    float hue = max(plate.r, max(plate.g, plate.b)) - min(plate.r, min(plate.g, plate.b));
    deep = max(mix(vec3(grey), deep, 1.0 + 0.6 * dark), vec3(0.0));
    deep *= mix(vec3(1.0), vec3(1.06, 1.0, 0.90), min(dark * 2.0, 1.0) * (1.0 - smoothstep(0.08, 0.25, hue)) * groove_warm);
    return deep + (vec3(1.0) - deep) * 0.45 * cut.y * smoothstep(0.05, 0.6, max(plate.r, max(plate.g, plate.b)));
}
