shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// 背中の噴射の炎。長さ、広がり、揺れの式は back_thruster.gdshader と同じ。塗りは、奥へ流れる筋でちぎれる炎を3段の色で塗る。
render_mode unshaded, cull_back, blend_add, depth_draw_never, shadows_disabled;
uniform vec4 flame_tint : source_color = vec4(0.2, 0.76, 1.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float burst : hint_range(0.0, 1.0) = 0.0;
uniform float melee_sustain : hint_range(0.0, 1.0) = 0.0;
uniform float tube_length = 0.65;
uniform float phase_offset = 0.0;
uniform float core = 0.0;
varying float along;
varying vec3 face;

void vertex() {
    along = clamp(VERTEX.z / max(tube_length, 0.01), 0.0, 1.0);
    float flutter = sin(TIME * 17.0 + along * 18.0 + phase_offset);
    float flutter2 = cos(TIME * 23.0 + along * 13.0 + phase_offset * 1.7);
    VERTEX.x += along * along * 0.014 * flutter;
    VERTEX.y += along * along * 0.014 * flutter2;
    VERTEX.xy *= 1.0 + along * 0.19 * sin(TIME * 20.0 + along * 11.0);
    float fan = burst * smoothstep(0.0, 0.25, along);
    VERTEX.xy *= 1.0 + 14.0 * fan;
    // 先は細くすぼまる。広がる時はすぼめない
    VERTEX.xy *= mix(1.0 + 0.35 * along - 0.95 * along * along, 1.0, burst);
    VERTEX.z *= 1.0 + 0.28 * burst * along;
    VERTEX.z *= 1.0 + 0.65 * melee_sustain * along;
    face = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float dice(vec2 p) {
    p = fract(p * vec2(0.1031, 0.1373));
    p += dot(p, p.yx + 19.19);
    return fract((p.x + p.y) * p.x * 7.0);
}

float flow(vec2 p, float round_trip) {
    vec2 c = floor(p);
    vec2 f = p - c;
    f = f * f * (3.0 - 2.0 * f);
    float x0 = mod(c.x, round_trip);
    float x1 = mod(c.x + 1.0, round_trip);
    return mix(mix(dice(vec2(x0, c.y)), dice(vec2(x1, c.y)), f.x), mix(dice(vec2(x0, c.y + 1.0)), dice(vec2(x1, c.y + 1.0)), f.x), f.y);
}

void fragment() {
    float t = mod(TIME, 64.0);
    float lick = flow(vec2(UV.x * 9.0, along * 2.0 - t * 5.0 + phase_offset * 7.0), 9.0) * 0.62
        + flow(vec2(UV.x * 17.0, along * 4.5 - t * 9.0 + phase_offset * 3.0), 17.0) * 0.38;
    float body = (1.0 - along) * 1.30 - lick * (0.22 + 0.80 * along + 0.35 * burst);
    float middle = abs(normalize(face).z);      // 筒の真ん中ほど厚い
    float heat = body + (middle - 0.55) * 0.55;
    if (heat < 0.06) discard;
    // 一気に広がる間は、根元だけを白くし、まわりは薄い縁で見せる(自機を隠さない)
    float white = step(0.86 - 0.20 * core + 0.42 * burst, heat);
    float light = step(0.44 + 0.30 * burst, heat);
    float skirt = 1.0 - step(0.20, heat);
    vec3 tone = mix(flame_tint.rgb, vec3(0.52, 0.88, 1.0), max(light * 0.65, skirt * burst));
    tone = mix(tone, vec3(0.93, 0.99, 1.0), white);
    ALBEDO = tone * (0.90 + 0.35 * light);
    ALPHA = clamp(strength * (0.34 + 0.22 * light + 0.22 * white + 0.10 * skirt * burst) * (1.0 - 0.58 * burst) * (1.0 + 0.45 * melee_sustain), 0.0, 0.9);
}
