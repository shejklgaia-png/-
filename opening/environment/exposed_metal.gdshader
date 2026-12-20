shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;
#include "res://opening/environment/runoff.gdshaderinc"
#include "res://shaders/sera_armor_cel.gdshaderinc"

uniform vec4 surface_paint : source_color = vec4(1.);
uniform float surface_roughness = .69;
uniform float surface_metallic = .22;
uniform float surface_specular = .5;
uniform bool paint_from_vertices = false;
uniform mat4 paint_space;
uniform int structure = 0; // 1 pod, 2 sliding door, 3 roof, 4 stanchions, 5 low scrap, 6 exposed heap covers
uniform float stencil = 1.;
uniform float seed = 3.1;
uniform float rain_wet = 1.;
uniform float opening_light_mix = 0.;
varying vec3 paint_position;
varying vec3 paint_normal;

void vertex() {
    paint_position = (paint_space * vec4(VERTEX, 1.0)).xyz;
    paint_normal = mat3(paint_space) * NORMAL;
}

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
    vec3 p = paint_position;
    vec3 n = normalize(paint_normal);
    vec3 wn = normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
    float up = smoothstep(.32,.87,n.y);
    float vertical = 1.0-smoothstep(.21,.79,abs(n.y));
    float aa = clamp(max(length(dFdx(p)),length(dFdy(p)))*.66,.001,.16);
    float detail = 1.0-smoothstep(.014,.065,aa);
    float readable = 1.0-smoothstep(.074,.23,aa);
    vec2 xz = p.xz;
    // Predominantly X-facing corrugation unwraps to Z, predominantly Z
    // facing laps unwrap to X. Colour stays on the moving piece.
    float u = (abs(n.x) > abs(n.z)) ? p.z : p.x;
    vec2 film_uv = vec2(u+0.15*xz.x,p.y+up*p.z);
    float flake = rain_field(film_uv*vec2(6.6,7.2)+seed);
    float islands = rain_field(film_uv*vec2(1.7,2.2)+seed*.57);
    float grit = mix(.5,rain_field(film_uv*29.0+seed),detail);
    float old = smoothstep(.34,.72,.68*flake+.22*islands+.16*grit);
    float lap = 0.;
    float wash = 0.;
    float grime = 0.;
    float pond = 0.;
    float scratch = 0.;
    float oxide_edge = 0.;
    float exposed = .72;
    if (structure == 1) {
        // Freight skin: lower flange, last side rib, drip from the real
        // lintel and the edge nearest the rain. Backface has no direct rain.
        float side_out = step(1.52,abs(p.x))*step(.25,p.x*n.x);
        float rear_out = step(4.06,p.z)*step(.30,n.z);
        float near_mouth = 1.-smoothstep(.05,.92,p.z);
        exposed = max(max(side_out,rear_out),max(.12,near_mouth*.75));
        exposed = max(exposed,up*step(2.57,p.y));
        float corner = max(1.-smoothstep(.025,.14,abs(abs(p.x)-1.47)),
                           1.-smoothstep(.02,.20,abs(p.z-4.03)));
        float rib = abs(fract((p.z-.27)/.271+.5)-.5)*.271;
        float tube = rain_band(rib,.024,aa);
        lap = max(rain_band(p.y-.113,.108,aa),rain_band(p.y-2.52,.064,aa));
        lap = max(lap,vertical*(.38*tube + .35*near_mouth + .17*corner));
        wash = rain_wash(vec2(u,2.61-p.y),.221,2.82,seed,aa)
             + .55*rain_wash(vec2(u,2.47-p.y),.362,1.72,seed+2.313,aa);
        // Fainter dry mineral trails below the side beads, even under the
        // roof. The continuously washed paint narrows to the old runoff.
        float stains = rain_wash(vec2(u,2.47-p.y),.142,2.74,seed+9.17,aa);
        oxide_edge = stains*.52*vertical*(.49+.51*exposed);
        float sill = 1.-smoothstep(.028,.14,p.y);
        float run_up = rain_band(abs(p.x)-1.055,.024,aa);
        float grain_run = rain_field(vec2(p.x*21.4,p.z*.93)+seed);
        float repeated = rain_band(abs(p.x)-.65 + (islands-.5)*.11,.027,aa);
        scratch = up*sill*detail*(.28*run_up+.75*repeated)*smoothstep(.32,.84,grain_run);
        lap *= 1.-.64*sill*up;
        grime = max((1.-smoothstep(.055,.55,p.y))*(.32+.61*islands),
                    .28*corner+.24*lap*old);
        pond = up*(.42*near_mouth+.14*grime)*smoothstep(.30,.75,flake);
    } else if (structure == 2) {
        // Actual door bars and under their drain edges. Interior is dusty,
        // except at the threshold under wind-driven rain.
        exposed = (n.z < -.25) ? 1. : .29;
        float jamb = max(rain_band(p.x-.08,.084,aa),rain_band(p.x-1.31,.037,aa));
        lap = max(max(rain_band(p.y-.096,.052,aa),rain_band(p.y-1.167,.060,aa)),
                  rain_band(p.y-2.267,.056,aa));
        lap = max(lap,jamb*.90);
        wash = rain_wash(vec2(p.x,2.245-p.y),.197,2.57,seed,aa)
             + rain_wash(vec2(p.x,1.148-p.y),.215,1.47,seed+4.03,aa)*.79;
        float worn_edge = rain_band(p.x-.151,.014,aa);
        scratch = worn_edge*vertical*detail*smoothstep(.16,.83,islands);
        oxide_edge = .47*vertical*rain_wash(vec2(p.x,2.216-p.y),.108,2.39,seed+12.9,aa);
        grime = (1.-smoothstep(.07,.53,p.y))*(.33+.62*islands) + .29*jamb;
        pond = .36*up*lap;
    } else if (structure == 3) {
        // Follow the existing valleys between the 192 mm roof ribs.
        // Uneven drips at the free edge; underside gets old scale, not a gloss.
        float valley = abs(fract((p.x-.088)/.192+.5)-.5)*.192;
        float channel = rain_band(valley,.033,aa);
        float eave = max(rain_band(p.z-.865,.068,aa),rain_band(p.z+.865,.052,aa));
        float overlap = rain_band(p.x-.466,.061,aa);
        lap = max(max(.74*channel,eave),overlap);
        grime = clamp(.39*channel + .34*eave*old + .13*(1.-up)*islands,0.,1.);
        wash = (.33*channel + .29*eave) * (old+.45*islands);
        // Corrugation directions are still visible at a grazing angle.
        // A patch's original underside has narrow deposited silt, not
        // the large blooms that are appropriate on the exposed tops.
        float raised = rain_band(abs(valley-.055),.016,aa);
        float stripe = rain_field(vec2(p.x*34.,p.z*3.16)+seed);
        scratch = raised * readable * smoothstep(.33,.78,stripe) * (.69+.31*up);
        oxide_edge = .26*channel*(.5+.5*stripe) + .22*eave*old;
        pond = up*(.37*channel+.20*overlap)*smoothstep(.24,.62,islands);
        exposed = .18+.82*up;
    } else if (structure == 4) {
        // Paired support segments share a vertical map; bolted join and
        // foot carry debris. Different stanchions have different drips.
        float bolt = rain_band(p.y-.306,.059,aa);
        lap = max(.66*bolt, max(rain_band(p.x-.113,.042,aa),rain_band(p.x+.102,.035,aa)));
        wash = rain_wash(vec2(u,.29-p.y),.083,1.37,seed,aa);
        grime = .28*lap+.39*old;
        scratch = readable*rain_band(p.x-.040,.009,aa)*smoothstep(.30,.80,islands);
        oxide_edge = .51*vertical*rain_wash(vec2(u,.286-p.y),.053,1.59,seed+4.35,aa);
        pond = .38*up*old;
        exposed = .66;
    } else if (structure == 6) {
        // These cover plates are seen a hand-span from the camera. Corner
        // moisture, flaking paint and dragged scuff follow the actual lip.
        float edge_x = rain_band(abs(p.z)-.156,.015,aa);
        float edge_y = rain_band(abs(p.y)-.127,.013,aa);
        float surface_scale = rain_field(vec2(u*14.,p.y*11.)+seed*1.8);
        float soft = rain_field(vec2(u*4.86,p.y*6.3)+seed);
        lap = clamp(.45 + .42*edge_x + .28*edge_y,0.,1.);
        wash = .76*rain_wash(vec2(u,.145-p.y),.061,.46,seed,aa);
        oxide_edge = max(.58*edge_y*surface_scale,.55*edge_x*soft)
                   + .50*rain_wash(vec2(u,.10-p.y),.087,.41,seed+8.35,aa);
        grime = (.32+.45*surface_scale)*(1.-smoothstep(-.14,.07,p.y))+.22*edge_x;
        float rasp = rain_field(vec2(u+p.y*.511,p.y)*vec2(20.,3.5)+seed);
        float chipped = smoothstep(.57,.88,.5*surface_scale+.31*rasp+.25*soft);
        scratch = .66*readable*chipped*(.52+.48*max(edge_x,edge_y));
        pond = .41*up*smoothstep(.26,.63,soft);
    } else {
        // Resting scrap: torn edges, compacted soil below, broad pan deposits.
        // Wear islands on top are larger than the fine edge chips.
        float mudline = 1.-smoothstep(.15,.91,p.y);
        lap = clamp(.60*up + .70*mudline,0.,1.);
        grime = .78*mudline*(.31+.69*islands)+.20*up*old;
        wash = rain_wash(vec2(u,1.24-p.y),.273,1.30,seed,aa)*.49;
        pond = up*smoothstep(.32,.75,.47*islands+.39*old+.27*mudline)*.83;
        float rustline = rain_wash(vec2(u,.73-p.y),.266,1.53,seed+3.14,aa);
        oxide_edge = .41*vertical*rustline;
        float grain_direction = rain_field(vec2(xz.x*9.5,xz.y*2.36)+seed);
        scratch = (.62*up+.34*vertical)*smoothstep(.58,.87,grain_direction)*detail;
    }
    wash *= vertical*exposed*readable;
    oxide_edge *= readable;
    float pits = smoothstep(.53,.78,old+.10*grit);
    float scale = clamp((.11*old + .54*lap*pits + .79*wash + .66*oxide_edge)*stencil,0.,.93);
    float smut = clamp((.38*grime + .45*wash + .11*old*lap)*stencil,0.,.60);
    vec3 base = surface_paint.rgb;
    if (paint_from_vertices) { base *= COLOR.rgb; }
    // Keep existing panels cool; the newly exposed metal and old porous
    // oxide share their masks across colour / metalness / roughness.
    float sheen = smoothstep(.68,.91,flake) * (1.-scale) * lap * detail;
    float fractured_scale = smoothstep(.20,.84,.62*old+.38*grit);
    vec3 oxide = mix(vec3(.145,.086,.066),vec3(.478,.246,.136),fractured_scale);
    if (structure == 6) {
        oxide = mix(vec3(.108,.058,.038),vec3(.598,.341,.176),fractured_scale);
        scratch *= .8+.2*fractured_scale;
    }
    base = mix(base,oxide,scale*.73);
    base = mix(base,vec3(.109,.102,.097),smut);
    base *= .93 + .10*islands + .06*flake;
    base += sheen*vec3(.119,.107,.095);
    base += scratch*(.75-.44*smut)*vec3(.103,.105,.106);
    // Thin mineral edges reflect differently from loose orange scale.
    base += min(.32,oxide_edge*.56)*vec3(.094,.083,.074);
    float water = rain_wet*exposed*(.76*pond + .46*wash+.045*up);
    float graze = 1.-clamp(dot(normalize(VIEW),normalize(NORMAL)),0.,1.);
    base *= mix(vec3(1.),vec3(.69,.77,.84),water);
    base += water*graze*graze*vec3(.074,.100,.124);
    // Pigment and wet response remain authored per surface. Apply the
    // game's actual architecture/terrain shade, once, after the runoff.
    float amount = opening_light_mix * sera_cel_strength;
    vec3 scuff=mill_sample(p,n,.79);
    base=mill_finish(base,scuff,.82);
    ALBEDO = sera_world_cel(base, wn, 0.60, 0.24);
    ROUGHNESS = mix(mix(mix(surface_roughness,.97,scale),1.,amount),.38,water);
    METALLIC = mix(surface_metallic,0.,clamp(scale+.25*smut+amount,0.,1.));
    SPECULAR = mix(surface_specular*(1.-.78*amount),.40,water);
}
