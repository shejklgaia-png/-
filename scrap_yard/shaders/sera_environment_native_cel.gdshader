shader_type spatial;
// Native-lit environment cel: preserve actual work lights and source surface.
// Culling, sampler and diffuse/specular variants are selected once per material.
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;
uniform sampler2D source_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 source_tint : source_color = vec4(1.0);
uniform vec2 texture_uv_scale = vec2(1.0);
uniform vec2 texture_uv_offset = vec2(0.0);
uniform bool use_vertex_color = false;
uniform float source_roughness = 1.0;
uniform float source_metallic = 0.0;
uniform float source_specular = 0.5;
uniform float environment_cel_strength : hint_range(0.0, 1.0) = 0.60;
uniform float environment_cel_gloss : hint_range(0.0, 1.0) = 0.24;
#include "res://scrap_yard/shaders/sera_armor_cel.gdshaderinc"
void fragment() {
    vec3 pigment = texture(source_texture, UV * texture_uv_scale + texture_uv_offset).rgb * source_tint.rgb;
    if (use_vertex_color) {
        pigment *= COLOR.rgb;
    }
    vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz);
    ALBEDO = clamp(sera_world_cel(pigment, world_n, environment_cel_strength, environment_cel_gloss), vec3(0.0), vec3(1.0));
    ROUGHNESS = source_roughness;
    METALLIC = source_metallic;
    SPECULAR = source_specular;
}
