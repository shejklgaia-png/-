shader_type spatial;
// 白色工廠の足元の影。関節ごとの角ばった塊(1つの形を大きさだけ変えて並べた物)を、光の向きへ床まで押しつぶす。全部で1回の描く命令。
// 重なった所が二重に濃くならないよう、後の塊ほどわずかに奥へ置き、奥行きの比べで落とす。
render_mode unshaded, cull_back, blend_mix, depth_draw_always, shadows_disabled;
uniform float floor_y = -0.030;
uniform vec2 lean = vec2(0.10, -0.13);      // 高さ1mあたり、影が横へずれる長さ
uniform vec4 shade : source_color = vec4(0.055, 0.070, 0.095, 0.66);
void vertex() {
    vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    p.xz += lean * max(p.y - floor_y, 0.0);
    p.y = floor_y;
    POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
    POSITION.z -= float(INSTANCE_ID) * 2.4e-7 * POSITION.w;
}
void fragment() {
    ALBEDO = shade.rgb;
    ALPHA = shade.a;
}
