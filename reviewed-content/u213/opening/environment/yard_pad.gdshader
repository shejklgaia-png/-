shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_surface_wear.gdshaderinc"

// A single L8 mask of the fixed wrecks only. No silhouettes of actors or moving props.
uniform sampler2D yard_contact : hint_default_white, filter_linear_mipmap, repeat_disable;
// 1: the turntable and its rails, with the haul road coming in from -Z.
// 0: the bare slabs among the heaps.
uniform float loading_yard = 1.;
uniform float yard_wetness : hint_range(0.,1.) = 0.;

// All pigment in a single opaque layer. No coplanar decals and no screen reads.
float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(.11369,.13787,.11023));
    p3 += dot(p3, p3.yzx + 19.19);
    return fract((p3.x+p3.y)*p3.z);
}
float dust(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = fract(p);
    f = f*f*(3.0-2.0*f);
    return mix(mix(hash21(cell),hash21(cell+vec2(1.,0.)),f.x),
               mix(hash21(cell+vec2(0.,1.)),hash21(cell+vec2(1.)),f.x), f.y);
}
float stroke(float d, float radius, float pixel) {
    return 1.0 - smoothstep(radius-pixel,radius+pixel,abs(d));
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
    vec3 normal = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
    vec2 p = sera_wear_position.xz + vec2(0.,5.);
    vec2 px = max(fwidth(p)*.72,vec2(.001));
    float pix = max(px.x,px.y);
    float field = dust(p*vec2(.19,.143)+.33);
    float sand = dust(p*vec2(.85,1.51)+field*.6);
    float grit = hash21(floor(p*24.0));
    float fine = 1.0-smoothstep(.016,.077,pix);
    float dirt = smoothstep(.50,.85,.6*field+.4*sand + .14*fine*(grit-.5));
    // Rail slabs at different lengths, with a few broad repair patches.
    // Among the heaps the slabs lie the other way and are smaller.
    vec2 lay = loading_yard>.5 ? p : p.yx*vec2(1.31,1.19)+vec2(.74,1.93);
    vec2 slab = (lay+vec2(1.8,.32))/vec2(3.65,5.20);
    slab.y += floor(slab.x)*.34;
    vec2 gap = abs(fract(slab+.50)-.5)*vec2(3.65,5.20);
    float shade = (.5 - hash21(floor(slab)))*.061;
    vec3 base = COLOR.rgb + vec3(shade + .055*(sand-.5) + .026*fine*(grit-.5));
    float seam = max(stroke(gap.x,.022,px.x),stroke(gap.y,.024,px.y));
    float bevel = max(stroke(gap.x-.049,.014,px.x),stroke(gap.y-.055,.018,px.y));
    base += (bevel*.045-seam*.106) * (1.0-smoothstep(.07,.4,pix));
    float track = abs(p.x)-3.44;
    float flanges = loading_yard*stroke(abs(track)-.14,.055,px.x);
    base = mix(base,vec3(.235,.244,.248),loading_yard*stroke(track,.115,px.x)*.87);
    base = mix(base,vec3(.476,.461,.429),flanges);
    float radial = length(p);
    float rail = radial-11.50;
    float wheel = loading_yard*stroke(rail,.17,pix);
    float edge = loading_yard*stroke(abs(rail)-.124,.021,pix);
    base = mix(base,vec3(.268,.254,.241),wheel*.80);
    base += edge*.092;
    float remnants = smoothstep(.23,.49,field*.5+sand*.5);
    float check = abs(fract((p.y+3.07)/9.7)-.5);
    float rail_limit = smoothstep(.06,.11,check);
    float paint = loading_yard*(stroke(rail+.30,.066,pix) + rail_limit*stroke(abs(p.x)-3.93,.044,px.x));
    base = mix(base, vec3(.73,.55,.34), min(1.0,paint)*remnants*.7);
    // Interrupted tie strips and pockets cut into the rail bed. Coverage
    // fades in the distance rather than aliasing into parallel black lines.
    float lock = abs(abs(p.x)-3.44);
    float slot = abs(fract((p.y+1.7)*.64)-.50)/.64;
    float steel = loading_yard*stroke(lock,.315,px.x)*stroke(slot,.089,px.y);
    float recesses = loading_yard*stroke(lock-.23,.05,px.x)*stroke(slot,.048,px.y);
    float visible = 1.-smoothstep(.05,.16,pix);
    base *= 1.-visible*(.11*steel+.27*recesses);
    base = mix(base, vec3(.51,.445,.376)*(.85+.35*field),dirt*.70);
    if (fine > 0.) {
        // The shared 25 mm wear pixels were reading as regularly
        // spaced craters in the low repair close-ups. Protect quiet panels.
        float patina = .064 + .053*dirt + .14*seam + .06*flanges + .10*wheel;
        base = mix(base,sera_surface_wear(base).rgb,patina*fine);
    }
    // Recesses only at the ends of heavy steel slabs. Faded where the two
    // rails are worn through, so the foreground stays quiet.
    float corner_x = stroke(gap.x-.158,.072,px.x);
    float corner_y = stroke(gap.y-.181,.041,px.y);
    base *= 1. - .212*visible*corner_x*corner_y*remnants;
    base *= mix(.88,1.06,field);
    base *= mix(vec3(.72,.78,.86),vec3(1.),1.-smoothstep(11.,27.,radial));
    float contact = texture(yard_contact,p/64.+.5).r;
    base *= contact;
    // Settled iron runoff belongs to the bottom of the rail, below gaps
    // and the fixed wreck footprints. Keep the slab surface readable.
    // Interrupted deposits that bleed out of low rail pockets, not a
    // constant-width painted track parallel to the safety marking.
    float bank = dust(p*vec2(3.11,1.26)+vec2(1.37,2.72));
    float pocket = dust(p*vec2(.81,.96)+vec2(3.84,7.61));
    float curb = loading_yard*stroke(abs(track)-mix(.20,.38,bank),mix(.032,.174,pocket),px.x);
    float irregular = smoothstep(.23,.79,.54*bank+.46*pocket);
    float fall = smoothstep(.26,.64,.49*sand+.31*field+.20*irregular);
    float soak = clamp(.49*curb*irregular*fall+.20*seam*fall+.76*(1.-contact)*dirt,0.,.55);
    base = mix(base,vec3(.296,.232,.177)*(.85+.24*field),soak);
    // Multiple passes from tracks are along their path, not uniform grit.
    float scrape = loading_yard*stroke(abs(track)-.33,.019+field*.014,px.x)*visible;
    float broken_streak = smoothstep(.59,.83,dust(p*vec2(8.5,.72)));
    base += vec3(.080,.068,.055)*scrape*broken_streak;
    // The way the reclaimer comes in: two beds pressed by its treads, the
    // print of the shoes in them, mud between. It thins out on the slabs.
    float road = loading_yard*smoothstep(5.,13.,-p.y+3.*(sand-.5));
    float wander = .16*(dust(vec2(p.y*.19,7.3))-.5);
    float bed = abs(abs(p.x+wander)-2.33);
    float rut = 1.-smoothstep(.44,.62+pix,bed+.16*(sand-.5));
    float lip = stroke(bed-.68,.07,pix)*(1.-rut);
    float shoe = stroke((fract(p.y*2.62)-.5)/2.62,.062,px.y)*(1.-smoothstep(.10,.34,pix));
    float shoulder = 1.-smoothstep(4.6,6.6,abs(p.x)+1.2*(field-.5));
    base = mix(base,vec3(.262,.226,.194)*(.82+.36*sand),road*shoulder*(.34+.30*field));
    base = mix(base,vec3(.170,.150,.136)*(.80+.34*grit*fine+.25*field),road*rut*.80);
    base *= 1.-.30*road*rut*shoe;
    base += vec3(.070,.060,.050)*road*lip;
    // Uneven wet steel. Reuse the existing fields; preserve seams and
    // boundary paint. No second pass, reflection buffer or texture fetch.
    float pool = smoothstep(.45,.72,.48*field+.38*sand + .20*soak + .21*(1.-contact) + .20*road*rut);
    float water = yard_wetness*(.25+.75*pool);
    float grazing = clamp(1.-dot(VIEW,NORMAL),0.,1.);
    base *= mix(vec3(1.),vec3(.52,.64,.75),water);
    base += water*grazing*grazing*vec3(.105,.155,.19);
    vec3 gravel=texture(mill_patina,p*.213).rgb;
    vec3 powder=texture(mill_patina,p.yx*.083+vec2(.314,.428)).rgb;
    base*=mix(1.,(.57+.79*gravel.r)*(.78+.41*powder.r),.93);
    base=mix(base,vec3(.26,.161,.103),powder.b*.18);
    base*=1.-.32*smoothstep(.55,.84,gravel.g);
    ALBEDO = sera_world_cel(base,normal,.60,.17);
    ROUGHNESS = mix(.91,.38,water*(.65+.34*gravel.g));
    METALLIC = .02;
    SPECULAR = mix(.12,.33,water);
}
