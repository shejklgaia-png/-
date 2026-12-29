shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// 噴射が空中に残す帯。UV.x=幅方向(0〜1) UV.y=古さ(0=今 1=消える)。長さ方向の筋は場面の位置から計算し、帯が動いても流れない。
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled;
varying vec3 spot;

void vertex() {
    spot = VERTEX;
}

float dice(vec2 p) {
    p = fract(p * vec2(0.1031, 0.1373));
    p += dot(p, p.yx + 19.19);
    return fract((p.x + p.y) * p.x * 7.0);
}

void fragment() {
    float x = UV.x * 2.0 - 1.0;
    float left = 1.0 - UV.y;
    float soft = 1.0 - x * x;
    float run = dot(spot, vec3(5.0, 7.0, 5.0));
    float c = floor(run);
    float f = run - c;
    f = f * f * (3.0 - 2.0 * f);
    float sway = mix(dice(vec2(c, 3.0)), dice(vec2(c + 1.0, 3.0)), f) - 0.5;
    float thread = smoothstep(0.17, 0.0, abs(x - sway * 0.9)) + 0.6 * smoothstep(0.11, 0.0, abs(x + 0.45 + sway * 0.7)) + 0.6 * smoothstep(0.11, 0.0, abs(x - 0.52 + sway * 0.5));
    vec3 tone = mix(vec3(0.040, 0.200, 0.850), vec3(0.200, 0.760, 1.000), left);
    float power = left * left;
    vec3 light = tone * soft * power * 0.30 + mix(tone, vec3(0.80, 0.96, 1.0), left) * thread * soft * power * 0.55;
    if (light.b < 0.004) discard;
    ALBEDO = light;
    ALPHA = soft * power * 0.12;
}
