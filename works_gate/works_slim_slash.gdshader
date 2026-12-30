shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_test_disabled, depth_draw_never, shadows_disabled;
// 厚みのある、透ける斬撃。vertex() は、配列、ループ、逆行列、自作の関数を使わない(剣のエフェクトの決まり)
uniform float head = 1.0;      // 弧のどこまで伸びたか
uniform float tail = 0.0;      // 弧のどこまで消えたか
uniform float thin = 1.0;      // 消える時に痩せる
uniform vec4 tint : source_color = vec4(1.0);
varying float inner;
varying vec3 facet;
void vertex() {
    // 中心線へ寄せて、伸びる先と消える端をいつもとがらせる
    float k = clamp((head - UV.x) * 7.0, 0.0, 1.0) * clamp((UV.x - tail) * 5.0 + step(tail, 0.0001), 0.0, 1.0);
    VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * sqrt(k) * thin;
    inner = UV.y;
    facet = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
    float lit = dot(normalize(facet), vec3(-0.35, 0.75, 0.55));      // 上の斜面と下の斜面を2段に塗り分ける
    vec3 c = COLOR.rgb * mix(vec3(0.80, 0.87, 0.93), vec3(1.0), step(0.12, lit));
    c = mix(c, vec3(1.0), smoothstep(0.10, 0.0, abs(inner)) * 0.9);      // 稜線の光
    c = mix(c, vec3(1.0), smoothstep(-0.45, -0.75, inner));              // 刃先の光
    ALBEDO = c * tint.rgb;
    ALPHA = COLOR.a * (1.0 - 0.75 * smoothstep(0.05, 1.0, inner));
}
