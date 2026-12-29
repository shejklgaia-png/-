shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// 踏みつけの衝撃波。足の裏の縁から、当たる範囲の縁まで走って止まる。歯の1本ずつが立体で、裾は白い帯。
// 走る速さ、高さ、消える時は bittaran_shockwave.gdshader と同じ。
// VERTEX.xz=範囲の縁、VERTEX.y=高さ(0〜1)、UV=足の裏の縁(m)、UV2=(明るさの組、歯の番号)
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;
uniform float age = 9.0;
uniform vec2 drift;
uniform vec3 lit : source_color; uniform vec3 mid : source_color;
const float TALL = 0.95;
varying flat float shade;
void vertex() {
    vec2 outer = VERTEX.xz;
    if (dot(drift, drift) > 0.0001) outer += drift * smoothstep(-0.15, 0.15, dot(normalize(outer), normalize(drift)));
    float go = 1.0 - clamp(age / 0.13, 0.0, 1.0);
    go = 1.0 - go * go * go;
    float up = smoothstep(0.0, 0.05, age) * (1.0 - smoothstep(0.14 + 0.10 * UV2.y, 0.32 + 0.12 * UV2.y, age));
    vec2 at = mix(UV, outer, go);
    float tall = VERTEX.y * TALL * up;
    VERTEX = vec3(at.x, tall + 0.015, at.y);
    shade = UV2.x;
}
void fragment() {
    ALBEDO = mix(mid, lit, shade);
    ALPHA = 1.0;
}
