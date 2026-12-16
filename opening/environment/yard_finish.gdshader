shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_surface_wear.gdshaderinc"

void fragment() {
    vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
    vec3 paint = COLOR.rgb;
    // Separate cool bedrock steel from the oxidation band and from the
    // warm, moving actor. Keep deep apertures legible after distance fog.
    float steel = 1.0 - smoothstep(.02,.16,paint.r-paint.b);
    paint *= mix(vec3(.97,.91,.84),vec3(.82,.97,1.12),steel);
    paint *= mix(.70,1.07,smoothstep(.13,.6,paint.g));
    float near = 1.0 - smoothstep(8.0, 24.0, -VERTEX.z);
    if (near > 0.0) {
        // The low debris is half buried in sediment. At the grazing camera
        // limit keep single close-up rust pixels from outshouting the cast.
        float loose = 1. - smoothstep(.17,.50,sera_wear_position.y);
        paint = mix(paint, sera_surface_wear(paint).rgb, near*mix(.57,.19,loose));
        paint = mix(paint, vec3(.40,.358,.301), .41*loose*near);
    }
    // The base of a fixed, buried structure is in the cool shadow of its ledge.
    paint *= mix(vec3(.69,.72,.77),vec3(1.),smoothstep(.0,5.6,sera_wear_position.y));
    ALBEDO = sera_world_cel(paint, n, .60, .24);
    ROUGHNESS = .84;
    METALLIC = .08;
    SPECULAR = .20;
}
