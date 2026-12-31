shader_type spatial;
// 斬られた部位に短く重ねる赤い光(kite_look.gd)。部位でない所は1点につぶす
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform vec4 joint_rows[288];
uniform float shown[96];
uniform bool fine = false;      // ハイ版は、部品の番号を頂点の色の A に持つ
uniform vec4 tint : source_color = vec4(1.0, 0.34, 0.16, 0.33);

void vertex() {
    int i = int((fine ? COLOR.a * 255.0 : CUSTOM0.w) + 0.5);
    vec4 at = vec4(VERTEX, 1.0);
    VERTEX = shown[i] * vec3(dot(joint_rows[i * 3], at), dot(joint_rows[i * 3 + 1], at), dot(joint_rows[i * 3 + 2], at));
    VERTEX.z += 0.012 * shown[i];      // カメラの側へわずかに浮かせ、下の面とまだらに混ざらないようにする
}

void fragment() {
    ALBEDO = tint.rgb;
    ALPHA = tint.a;
}
