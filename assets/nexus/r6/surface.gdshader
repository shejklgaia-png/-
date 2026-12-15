// Opaque R6 albedo. The atlas and vertex tint already include the room lighting.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D albedo_image : source_color, filter_linear_mipmap, repeat_enable;
uniform float brightness : hint_range(0.5, 1.5) = 1.0;

void fragment() {
    vec3 tint = COLOR.rgb;
    if (!OUTPUT_IS_SRGB) {
        tint = mix(tint / 12.92, pow((tint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), tint));
    }
    ALBEDO = texture(albedo_image, UV).rgb * tint * brightness;
}
