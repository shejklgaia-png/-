shader_type spatial;
// R13: opaque single pass; authored UV gain, fasteners, age and HP damage are independent.
render_mode unshaded, cull_front, depth_draw_opaque;
uniform sampler2D detail_tex : filter_linear, repeat_disable;
uniform sampler2D fastener_tex : filter_linear, repeat_disable;
uniform sampler2D age_tex : filter_nearest, repeat_disable;
uniform vec3 base_rgb = vec3(0.67, 0.72, 0.76);
uniform float lens_emission = 0.0;
uniform int material_kind = 0;
uniform vec4 paint_all : source_color = vec4(0.0);
uniform vec2 finish_all = vec2(-1.0);
#include "res://shaders/sera_surface_wear.gdshaderinc"

void fragment() {
    vec3 detail = texture(detail_tex, UV).rgb;
    vec4 bolt = texture(fastener_tex, UV);
    vec4 age = texture(age_tex, UV);
    vec3 pigment = mix(base_rgb, paint_all.rgb, paint_all.a);
    vec3 original = pigment * detail.r * 1.5;
    original = mix(original, bolt.rgb, bolt.a);
    float rough = mix(finish_all.x >= 0.0 ? finish_all.x : detail.g, detail.g, bolt.a);
    float metal = mix(finish_all.y >= 0.0 ? finish_all.y : detail.b, detail.b, bolt.a);
    if (lens_emission <= 0.0) {
        original = mix(original, age.rgb, age.a);
        // The existing damage function is driven by HP only (age channel fixed at 1).
        // Corrosion is supplied exclusively by the authored independent age texture.
        vec4 hit = sera_surface_wear(original);
        original = mix(original, hit.rgb, 1.0 - bolt.a * 0.8);
        rough = mix(rough, 0.88, age.a * 0.4);
        metal = mix(metal, 0.12, age.a * 0.3);
    }
    vec3 normal_view = normalize(NORMAL);
    vec3 light_world = normalize(vec3(-0.45, 0.65, 0.70));
    vec3 normal_world = normalize((INV_VIEW_MATRIX * vec4(normal_view, 0.0)).xyz);
    float illumination = clamp(dot(normal_world, light_world) * 0.5 + 0.5, 0.0, 1.0);
    float levels = material_kind == 1 ? 2.0 : 8.0;
    float threshold = material_kind == 1 ? 0.70 : 0.65;
    float band = floor(clamp(illumination + 0.5 - threshold, 0.0, 0.99999) * levels);
    float brightness = mix(0.55, 1.05, band / (levels - 1.0));
    vec3 lv = normalize((VIEW_MATRIX * vec4(light_world, 0.0)).xyz);
    vec3 hv = normalize(lv + normalize(VIEW));
    float spec = pow(max(dot(normal_view, hv), 0.0), mix(64.0, 8.0, rough)) * (1.0 - rough);
    vec3 shaded = original * brightness + (vec3(0.028) * (1.0 - metal) + original * 0.20 * metal) * spec;
    // Same static optical emission as the approved preview; no extra pass.
    ALBEDO = clamp(mix(shaded, pigment, lens_emission), vec3(0.0), vec3(1.0));
}
