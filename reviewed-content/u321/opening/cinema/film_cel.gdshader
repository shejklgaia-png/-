shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;
uniform sampler2D source_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D source_emission_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 source_tint : source_color = vec4(1.0);
uniform vec3 source_emission : source_color = vec3(0.0);
uniform float source_emission_energy = 1.0;
uniform bool has_emission = false;
uniform bool emission_add = true;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform bool vertex_color = false;
uniform float source_roughness = 1.0;
uniform float source_metallic = 0.0;
uniform float source_specular = 0.5;
uniform bool face_flat = false;
uniform float opening_light_mix = 0.0;
uniform float opening_sun = 0.0;
uniform bool opening_iron = false;
uniform bool opening_crate_dirt = false;
uniform float opening_crate_indicator_power = 1.0;
uniform sampler2D crate_dirt_mask : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float opening_white_relief = 0.0;
#include "res://shaders/sera_armor_cel.gdshaderinc"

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
uniform bool mill_detail=false;
varying vec3 mill_coord;
varying vec3 mill_axis;
void vertex(){
    mill_coord=VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
    mill_axis=NORMAL;
}
void fragment() {
    vec2 coords = UV * uv_scale + uv_offset;
    vec3 base = texture(source_texture, coords).rgb * source_tint.rgb;
    if (vertex_color) {
        base *= COLOR.rgb;
    }
    vec3 brushed=vec3(.5);
    if(mill_detail){
        brushed=mill_sample(mill_coord,mill_axis,.97);
        vec3 broad=mill_sample(mill_coord+vec3(.87,.175,.635),mill_axis,.31);
        base=mill_finish(base,brushed,.87);
        base*=.76+.44*broad.r;
    }
    vec3 original_pigment = base;
    vec3 own_emission = vec3(0.0);
    if (has_emission) {
        vec3 e = texture(source_emission_tex, coords).rgb;
        own_emission = (emission_add ? source_emission + e : source_emission * e) * source_emission_energy;
        EMISSION = own_emission;
    }
    if (opening_crate_dirt) {
        // A real RGB atlas mapped to R2 bind UV. Never move dirt with the
        // camera, polygon normal changes, tread spin, or rain intensity.
        vec3 deposits = texture(crate_dirt_mask, UV).rgb;
        float optics = smoothstep(0.006,0.030,max(own_emission.r,max(own_emission.g,own_emission.b)));
        // Keep dark/off cyan optics and industrial yellow enamel recognizable.
        float cyan = smoothstep(0.019,0.072,min(base.g,base.b)-base.r);
        float amber = smoothstep(0.04,0.21,base.r-base.b) * smoothstep(0.025,0.085,base.g-base.b);
        float usable = (1.0-optics) * (1.0-cyan);
        float porcelain = smoothstep(0.31,0.75,dot(original_pigment,vec3(0.2126,0.7152,0.0722)));
        vec3 dust = mix(vec3(0.10,0.102,0.105),vec3(0.23,0.199,0.160),porcelain);
        vec3 dirt = mix(dust,base*vec3(0.56,0.58,0.60),0.48);
        base = mix(base,dirt,deposits.r*usable*(1.0-0.75*amber)*0.95);
        vec3 iron_oxide = mix(vec3(0.14,0.046,0.020),vec3(0.38,0.146,0.058),
                             smoothstep(0.28,0.82,deposits.g));
        base = mix(base,iron_oxide,deposits.g*usable*(1.0-0.66*amber)*0.97);
        // Worn paint, not an exposure change. The same baked blue channel
        // resolves dark chipped primer around brighter, narrow scoured steel.
        float abrasion = deposits.b*usable;
        float broken_paint = smoothstep(0.16,0.65,abrasion) * (1.0-0.58*amber);
        vec3 stripped_primer = mix(vec3(0.213,0.195,0.176),vec3(0.145,0.169,0.191),
                                  smoothstep(0.23,0.64,abrasion));
        base = mix(base,stripped_primer,broken_paint*0.65);
        float scoured = smoothstep(0.62,0.95,abrasion) * (1.0-0.66*amber);
        vec3 exposed_steel = mix(vec3(0.220,0.254,0.278),vec3(0.323,0.348,0.363),
                                 smoothstep(0.72,1.0,abrasion));
        base = mix(base,exposed_steel,scoured*0.72);
        // The original optical mask still protects the paint and rust above.
        if (opening_crate_indicator_power < 0.9999) {
            float cyan_emit = smoothstep(0.014,0.09,min(own_emission.g,own_emission.b)-own_emission.r);
            base = mix(base,base*vec3(0.23,0.12,0.12),cyan_emit*(1.0-opening_crate_indicator_power));
            EMISSION = own_emission * mix(1.0,opening_crate_indicator_power,cyan_emit);
        }

    }
    // UV2.y on the crate's finer shell is the black glass of its face: two slanting
    // reflections slide across it with the angle of view, as in the game.
    if (opening_crate_dirt && UV2.x > 0.5 && UV2.y > 0.5) {
        vec3 pane = normalize(NORMAL);
        vec3 bounce = reflect(-VIEW, pane);
        float s = mill_coord.x*3.1 + mill_coord.y*1.9 + dot(bounce, vec3(1.15, 0.85, 0.0));
        s = fract(s*0.62 + 0.08);
        float soft = max(fwidth(s), 0.006);
        float strip = smoothstep(0.18,0.18+soft,s) * (1.0-smoothstep(0.34,0.34+soft,s));
        strip += 0.55*smoothstep(0.39,0.39+soft,s) * (1.0-smoothstep(0.43,0.43+soft,s));
        float grazing = pow(1.0-max(dot(pane,VIEW),0.0),3.0);
        base = original_pigment*0.22 + vec3(0.62,0.78,0.90)*0.055*(strip+grazing*1.4);
        // The front pane is mapped flat and mirrored, so its own coordinates place
        // the lamp (19.7 by 2.5 cm) and the light it spills on the glass round it.
        if (UV.x < 0.0885 && UV.y > 0.6155 && UV.y < 0.6645) {
            vec2 spot = vec2((UV.x-0.001)*1.678, 0.547+(UV.y-0.616)*1.688-0.5863);
            float away = length(max(abs(spot)-vec2(0.092,0.008),0.0))-0.0045;
            EMISSION = own_emission + vec3(0.10,0.50,0.58)*0.42*exp(-max(away,0.0)/0.010)*opening_crate_indicator_power;
        }
    }
    float amount = opening_light_mix * sera_cel_strength;
    // UV2.x marks surfaces modelled round: they keep their own normals.
    if (face_flat && UV2.x < 0.5) {
        vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
        float length2 = dot(face, face);
        if (length2 > 1.0e-14) {
            face *= inversesqrt(length2);
            if (dot(face, NORMAL) < 0.0) {
                face = -face;
            }
            NORMAL = normalize(mix(NORMAL, face, opening_light_mix));
        }
    }
    vec3 w = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
    // The actual gameplay shader functions, not a second cinematic ramp.
    // Imported textures/vertex paint feed the same pigment input as the game.
    if (face_flat || opening_iron) {
        float gloss = mix(0.60,1.30,1.0-source_roughness);
        ALBEDO = sera_armor_cel(base, normalize(NORMAL), source_metallic, gloss, 1.0, false);
        // The imported enamel still receives native scene light. A small
        // uniform exposure match prevents the canopy from double-darkening it.
        if (face_flat) { ALBEDO *= 1.08; }
    } else {
        ALBEDO = sera_world_cel(base, w, 0.60, 0.24);
    }
    if (opening_white_relief > 0.0001) {
        // Only the filmed R2 enamel receives this headroom; use the
        // original pigment to leave warning paint and dark trim alone.
        float chroma = max(original_pigment.r,max(original_pigment.g,original_pigment.b)) - min(original_pigment.r,min(original_pigment.g,original_pigment.b));
        float value = dot(original_pigment,vec3(0.2126,0.7152,0.0722));
        float enamel = smoothstep(0.56,0.88,value) * (1.0 - smoothstep(0.10,0.25,chroma));
        // The shell atlas includes emissive pixels. Preserve those
        // independently rather than excluding the whole painted shell.
        float optic = smoothstep(0.014,0.11,max(own_emission.r,max(own_emission.g,own_emission.b)));
        ALBEDO *= 1.0 - opening_white_relief * enamel * (1.0-optic);
    }
    ROUGHNESS = mix(source_roughness,1.0,amount * (face_flat ? 0.75 : 0.35));
    METALLIC = source_metallic;
    if(mill_detail){
        ROUGHNESS=clamp(source_roughness+.35*(brushed.g-.53),.32,.95);
        METALLIC=mix(max(.22,source_metallic),.085,brushed.b);
    }
    SPECULAR = mix(source_specular,0.0,amount * (face_flat ? 0.85 : 0.40));
}
