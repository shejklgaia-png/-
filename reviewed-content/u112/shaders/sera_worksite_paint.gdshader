shader_type spatial;
// Painted castings of the facility worksites. Vertex colour carries the
// authored paint (linear); alpha 0 marks lamps and screens as self-lit.
// "bounce" is a fixed analytic light such as the furnace mouth or the print
// lamp: no extra light node, shadow map or pass.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D surface_map : source_color, filter_linear_mipmap, repeat_enable;
uniform float gain = 0.80;
uniform float wear_amount : hint_range(0.0, 1.0) = 0.30;
uniform float environment_cel_strength : hint_range(0.0, 1.0) = 0.60;
uniform vec4 bounce_at = vec4(0.0);
uniform vec3 bounce_tint : source_color = vec3(1.0);
uniform float bounce_strength = 0.0;
uniform vec3 haze : source_color = vec3(0.60, 0.70, 0.72);
uniform vec2 haze_range = vec2(70.0, 260.0);
#include "res://shaders/sera_armor_cel.gdshaderinc"

void fragment() {
    vec3 grain = texture(surface_map, UV).rgb;
    float lamp = 1.0 - COLOR.a;
    // Lamps show their authored colour: no wear and no gain.
    vec3 pigment = COLOR.rgb * mix(gain * mix(vec3(1.0), max(grain, vec3(0.45)), wear_amount), vec3(1.0), lamp);
    vec3 n = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz);
    vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec3 shaded = sera_world_cel(pigment, n, environment_cel_strength, 0.24);
    float fog = smoothstep(haze_range.x, haze_range.y, length(VERTEX)) * 0.85;
    vec3 toward = bounce_at.xyz - at;
    float span = length(toward);
    float facing = max(dot(n, toward / max(span, 0.001)), 0.0);
    float reach = clamp(1.0 - span / max(bounce_at.w, 0.001), 0.0, 1.0);
    float level = facing * reach;
    // Two steps keep the reflected light in the same flat-paint language.
    float step_light = 0.45 * smoothstep(0.05, 0.10, level) + 0.55 * smoothstep(0.24, 0.31, level);
    ALBEDO = shaded * (1.0 - lamp) * (1.0 - fog);
    EMISSION = pigment * lamp + haze * fog * (1.0 - lamp)
        + (shaded + vec3(0.015)) * bounce_tint * step_light * bounce_strength * (1.0 - lamp) * (1.0 - fog);
    ROUGHNESS = 0.86;
    METALLIC = 0.05;
}
