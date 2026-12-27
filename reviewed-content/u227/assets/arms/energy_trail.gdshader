shader_type spatial;
// 格闘腕の軌跡。形の濃さは大剣の帯(radiance.png)と同じで、色だけを機体ごとに変える
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D bands : repeat_disable, filter_linear_mipmap;
uniform vec3 core : source_color = vec3(1.0);
uniform vec3 mid : source_color = vec3(1.0, 0.4, 0.8);
uniform vec3 rim : source_color = vec3(0.9, 0.1, 0.5);
void fragment() {
    vec3 mask = texture(bands, UV).rgb;
    float whole = clamp(mask.r + mask.g + mask.b, 0.0, 1.0);
    ALBEDO = clamp((core * mask.r + mid * mask.g + rim * mask.b) / max(whole, 0.05), 0.0, 1.0);
    ALPHA = whole * UV2.x * 0.92;
}
