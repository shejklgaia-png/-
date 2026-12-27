shader_type spatial;
// 格闘腕がまとうエネルギー。白い機体の上でも色が見えるよう、足し算ではなく重ねて描く
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 core : source_color = vec3(1.0);
uniform vec3 rim : source_color = vec3(1.0, 0.2, 0.7);
uniform float power = 1.0;
uniform float bands = 3.0; // まわりの筋の数
uniform float flow = 6.0;  // 筋が先へ流れる速さ
void fragment() {
    float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.4);
    float line = 0.5 + 0.5 * sin(UV.x * 6.2831853 * bands + UV.y * 7.0 - TIME * flow);
    line = smoothstep(0.55, 0.95, line);
    float heat = COLOR.a * (0.30 + 0.62 * edge + 0.42 * line);
    ALBEDO = mix(rim, core, clamp(heat * 1.25 - 0.45 + 0.35 * power, 0.0, 1.0));
    ALPHA = clamp(heat * power, 0.0, 0.94);
}
