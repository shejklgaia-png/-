shader_type spatial;
// RENDER_POLICY: PHYSICAL_TINTED_ARMOR; depth_test=on
// 踏みつけた床のひび。割れ目は細い面で、中心から外へ伸び、しばらくして消える。
// VERTEX=割れ目の芯、CUSTOM0.xy=太さの向きと量(m)、UV=(中心からの割合、0=溝 1=欠けた縁)
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float age = 9.0;
uniform vec3 gap : source_color; uniform vec3 lip : source_color;
varying flat float side;
void vertex() {
    float grow = 0.42 + 0.58 * clamp(age / 0.09, 0.0, 1.0);
    VERTEX.xz += CUSTOM0.xy * smoothstep(0.0, 0.10, grow - UV.x + 0.02) * (1.0 - 0.55 * smoothstep(1.4, 2.1, age));
    side = UV.y;
}
void fragment() {
    ALBEDO = mix(gap, lip, side);
    ALPHA = 1.0 - smoothstep(1.4, 2.1, age);
}
