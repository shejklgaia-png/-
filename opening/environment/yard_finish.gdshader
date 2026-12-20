shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_surface_wear.gdshaderinc"
#include "res://opening/environment/runoff.gdshaderinc"
uniform float yard_metal_wet = 1.;

uniform sampler2D mill_patina : filter_linear_mipmap, repeat_enable;
vec3 mill_sample(vec3 p,vec3 axis,float scale_factor) {
    vec3 a=abs(axis);
    vec2 coords=a.y>max(a.x,a.z)?p.xz:(a.x>a.z?p.zy:p.xy);
    return texture(mill_patina,coords*scale_factor+vec2(.308,.421)).rgb;
}
vec3 mill_finish(vec3 base, vec3 mask_value,float fade) {
    float abrasion=smoothstep(.74,.94,mask_value.r);
    float rust=mask_value.b*.59;
    vec3 weather=base*(.54+.86*mask_value.r+.19*(1.-mask_value.g));
    weather=mix(weather,vec3(.32,.158,.074)*(.48+mask_value.r),rust);
    weather+=vec3(.156,.173,.179)*abrasion;
    return mix(base,weather,fade);
}
void fragment() {
    vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
    vec3 paint = COLOR.rgb;
    // Separate cool bedrock steel from the oxidation band and from the
    // warm, moving actor. Keep deep apertures legible after distance fog.
    float steel = 1.0 - smoothstep(.02,.16,paint.r-paint.b);
    paint *= mix(vec3(.97,.91,.84),vec3(.82,.97,1.12),steel);
    paint *= mix(.70,1.07,smoothstep(.13,.6,paint.g));
    float near = 1.0 - smoothstep(12.0, 38.0, -VERTEX.z);
    float oxide = 0.;
    float water = 0.;
    if (near > 0.0) {
        // The low debris is half buried in sediment. At the grazing camera
        // limit keep single close-up rust pixels from outshouting the cast.
        float loose = 1. - smoothstep(.17,.50,sera_wear_position.y);
        paint = mix(paint, sera_surface_wear(paint).rgb, near*mix(.57,.19,loose));
        paint = mix(paint, vec3(.40,.358,.301), .41*loose*near);
        // Sector geometry is already vertex-painted. Sediment only cakes
        // the bases and inward-facing patches, not every facet or the sky.
        vec3 p = sera_wear_position;
        vec2 strip = vec2((abs(n.x) > abs(n.z)) ? p.z : p.x,p.y);
        float top = smoothstep(.25,.87,n.y);
        float flank = 1.-smoothstep(.18,.76,abs(n.y));
        float aa = max(length(dFdx(strip)),length(dFdy(strip)))*.75+.005;
        float contour = 1.-smoothstep(.07,.24,aa);
        float field = rain_field(strip*vec2(1.52,2.47));
        float burst = rain_field(strip*vec2(5.05,7.2)+3.8);
        float damp_foot = (1.-smoothstep(.09,1.56,p.y))*(.23+.77*field);
        float coarse = rain_field(strip*vec2(.842,.42)+4.6);
        // Staining on broad structural faces is broader at a distance than
        // the drip filaments; the exposed edges stay the original colours.
        float plate_run = rain_wash(vec2(strip.x,3.9-p.y),.74,3.85,8.7,aa)*flank;
        float drains = rain_wash(vec2(strip.x,1.33-p.y),.414,1.25,2.17,aa)*flank;
        oxide = near*clamp(.49*drains*contour+.51*burst*damp_foot+.35*plate_run,0.,.71);
        float mud = near * smoothstep(.22,.78,damp_foot*burst) * .44;
        paint = mix(paint,mix(vec3(.22,.112,.064),vec3(.485,.266,.133),field),oxide);
        paint = mix(paint,vec3(.22,.184,.153),mud);
        paint *= 1.- near*.17*flank*coarse*plate_run;
        water = yard_metal_wet*near*(.44*drains*contour+.31*top*burst*damp_foot);
        float graze = 1.-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.);
        paint *= mix(vec3(1.),vec3(.66,.77,.85),water);
        paint += water*graze*graze*vec3(.077,.108,.132);
    }
    // The base of a fixed, buried structure is in the cool shadow of its ledge.
    paint *= mix(vec3(.69,.72,.77),vec3(1.),smoothstep(.0,5.6,sera_wear_position.y));
    vec3 scale_deposit=mill_sample(sera_wear_position,n,.148);
    paint=mill_finish(paint,scale_deposit,.81);
    ALBEDO = sera_world_cel(paint, n, .60, .24);
    ROUGHNESS = mix(mix(.84,.97,oxide),.40,water);
    METALLIC = .08*(1.-oxide);
    SPECULAR = mix(.20,.36,water);
}
