shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec2 half_size = vec2(22.0, 42.0);
uniform vec2 pad = vec2(16.0, 16.0);
uniform float strength = 0.52;
void fragment() {
    vec2 p = abs(UV - 0.5) * 2.0 * (half_size + pad);
    float d = length(max(p - half_size + 6.0, 0.0));
    ALBEDO = vec3(0.045, 0.035, 0.035);
    ALPHA = strength * (1.0 - smoothstep(0.0, 6.0 + pad.x, d));
}
