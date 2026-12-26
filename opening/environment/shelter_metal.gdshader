shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;
#include "res://opening/environment/runoff.gdshaderinc"
#include "res://shaders/sera_armor_cel.gdshaderinc"
// The weighbridge roof, standing, breaking and lying flat. Paint, rust and
// runoff are read from where each piece was built (CUSTOM0 / CUSTOM1), so
// they stay on the iron while it folds.
uniform float rain_wet = 1.;
uniform float opening_light_mix = 0.;
uniform sampler2D mill_patina : filter_linear_mipmap, repeat_enable;
varying vec3 built;
varying vec3 built_normal;

void vertex() {
    built = CUSTOM0.xyz;
    built_normal = CUSTOM1.xyz;
}
vec3 mill_sample(vec3 p, vec3 axis, float scale_factor) {
    vec3 a = abs(axis);
    vec2 coords = a.y > max(a.x,a.z) ? p.xz : (a.x > a.z ? p.zy : p.xy);
    return texture(mill_patina,coords*scale_factor+vec2(.308,.421)).rgb;
}
void fragment() {
    vec3 p = built;
    vec3 n = normalize(built_normal);
    vec3 wn = normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
    float sheet = step(.5,COLOR.a);
    float aa = clamp(max(length(dFdx(p)),length(dFdy(p)))*.66,.001,.16);
    float detail = 1.-smoothstep(.014,.065,aa);
    float readable = 1.-smoothstep(.074,.23,aa);
    float u = abs(n.x) > abs(n.z) ? p.z : p.x;
    vec2 film_uv = mix(vec2(u,p.y),p.xz,sheet);
    float flake = rain_field(film_uv*vec2(6.6,7.2)+3.7);
    float islands = rain_field(film_uv*vec2(1.7,2.2)+2.1);
    float grit = mix(.5,rain_field(film_uv*29.+3.7),detail);
    float old = smoothstep(.34,.72,.68*flake+.22*islands+.16*grit);
    // Sheets shed water to the rear eave; rust runs with the ribs from every
    // row of screws. Posts carry theirs down from the braces to the foot.
    float run = rain_field(vec2(p.x*31.,p.z*1.9)+5.3);
    float below = sheet*smoothstep(.50,.86,run)*(.45+.55*islands);
    float foot = (1.-sheet)*(1.-smoothstep(.04,.62,p.y));
    float streak = (1.-sheet)*rain_wash(vec2(u,2.6-p.y),.071,2.1,4.3,aa)*(1.-smoothstep(.3,.8,abs(n.y)));
    float scale = clamp(.17*old+.52*below*readable+.62*foot*old+.55*streak*readable,0.,.90);
    float smut = clamp(.24*islands*sheet*step(n.y,0.)+.30*foot,0.,.55);
    vec3 base = COLOR.rgb;
    float crumble = smoothstep(.20,.84,.62*old+.38*grit);
    base = mix(base,mix(vec3(.145,.086,.066),vec3(.462,.240,.136),crumble),scale*.72);
    base = mix(base,vec3(.109,.102,.097),smut);
    vec3 mask_value = mill_sample(p,n,.79);
    vec3 weather = base*(.54+.86*mask_value.r+.19*(1.-mask_value.g));
    weather = mix(weather,vec3(.32,.158,.074)*(.48+mask_value.r),mask_value.b*.55);
    weather += vec3(.156,.173,.179)*smoothstep(.74,.94,mask_value.r);
    base = mix(base,weather,.82);
    float up = smoothstep(.25,.85,wn.y);
    float water = rain_wet*(.30*up*smoothstep(.35,.75,islands)+.05*up);
    float graze = 1.-clamp(dot(normalize(VIEW),normalize(NORMAL)),0.,1.);
    base *= mix(vec3(1.),vec3(.69,.77,.84),water);
    base += water*graze*graze*vec3(.074,.100,.124);
    float amount = opening_light_mix*sera_cel_strength;
    ALBEDO = sera_world_cel(base,wn,.60,.24);
    ROUGHNESS = mix(mix(mix(.66,.97,scale),1.,amount),.38,water);
    METALLIC = mix(.22,0.,clamp(scale+amount,0.,1.));
    SPECULAR = mix(.5*(1.-.78*amount),.40,water);
}
