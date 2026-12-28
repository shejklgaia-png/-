shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// 透かした時に、重なった部品(ネオンの透明な外装と内壁など)で帯が二重に濃くならないよう、1画素に1回だけ塗る。
stencil_mode read, write, compare_not_equal, 43;

// ENが切れた時に、体の表面を上から下へ通る、尖った波。機体の材質は変えず、material_overlay で重ねる。
// 黄色とグレーの層が、尖った歯を半分ずつずらして重なる。横の位置はカメラから見た左右で測るので、
// 腕や武器をまたいでも歯がつながり、見える形(シルエット)の中だけに出る。
uniform vec3 origin;              // 機体の足元(ワールド)
uniform float front = 99.0;       // いちばん下の層の縁の高さ(足元から m)
uniform float layer = 0.28;       // 層1枚の高さ(m)
uniform float spike = 0.28;       // 歯の高さ(m)
uniform float tooth = 0.21;       // 歯1つの幅(m)
uniform float slip = 0.0;         // 歯が横へずれる量(歯1つ=1)
uniform vec3 yellow : source_color = vec3(1.0, 0.80, 0.05);
uniform vec3 gray : source_color = vec3(0.56, 0.58, 0.62);
uniform float strength : hint_range(0.0, 1.0) = 0.75; // 帯の濃さ(1 = 下の機体が見えない)

varying vec2 spot;

void vertex() {
    vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
    spot = vec2(dot(at, INV_VIEW_MATRIX[0].xyz) / tooth, at.y - front);
}

void fragment() {
    // 大小の歯を交ぜる。x は1枚おきに半分ずらした2通り。
    vec2 u = spot.x + vec2(slip, 0.5 - slip);
    vec2 cut = (abs(fract(u) - 0.5) * 1.3 + abs(fract(u * 0.5 + 0.25) - 0.5) * 0.7) * spike;
    // 下から 黄、グレー、黄、グレー。上の層が下の層へ重なり、5枚目の縁より上は元の機体に戻る。
    vec4 edge = vec4(cut.x, cut.y + layer, cut.x + layer * 2.0, cut.y + layer * 3.0);
    vec4 over = step(edge, vec4(spot.y));
    float shown = over.x * (1.0 - step(cut.x + layer * 4.0, spot.y));
    if (shown < 0.5) {
        discard; // 帯の外は、塗った印も残さない
    }
    float is_yellow = clamp(over.x - over.y * (1.0 - over.z) - over.w, 0.0, 1.0);
    ALBEDO = mix(gray, yellow, is_yellow);
    ALPHA = strength;
}
