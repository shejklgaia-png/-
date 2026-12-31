// The high-model film only. Same names as the shared cel include, but the
// authored pigment comes straight through: the scene's own lights, sky and
// shadows model it instead of painted bands.
global uniform float sera_cel_strength;
uniform sampler2D real_grain : filter_linear_mipmap, repeat_enable;
uniform float real_wet = 0.;
uniform float real_white = .66;
uniform float real_grain_scale = 1.35;
uniform float real_grain_depth = .55;

vec3 sera_armor_cel(vec3 pigment, vec3 normal_view, float metalness,
        float gloss, float highlight_mask, bool baked) {
    return pigment;
}
vec3 sera_world_cel(vec3 pigment, vec3 world_normal, float strength, float gloss) {
    return pigment;
}
vec2 real_wrap(vec3 p, vec3 axis) {
    vec3 a = abs(axis);
    return a.y > max(a.x,a.z) ? p.xz : (a.x > a.z ? p.zy : p.xy);
}
// Tilt a view-space normal by a tangent-space slope laid out along uv.
vec3 real_tilt(vec3 n, vec3 at, vec2 uv, vec2 slope) {
    vec3 px = dFdx(at);
    vec3 py = dFdy(at);
    vec2 ux = dFdx(uv);
    vec2 uy = dFdy(uv);
    vec3 a = cross(py,n);
    vec3 b = cross(n,px);
    vec3 t = a*ux.x + b*uy.x;
    vec3 s = a*ux.y + b*uy.y;
    float size = max(dot(t,t),dot(s,s));
    if (size < 1e-20) { return n; }
    float turn = dot(cross(px,py),n) < 0. ? -1. : 1.;
    return normalize(n + (t*slope.x + s*slope.y)*inversesqrt(size)*turn);
}
// Painted steel, bare steel, rubber and rust are told apart by their pigment.
void real_metal(inout vec3 base, inout vec3 n, out float rough, out float metal, out float spec,
        vec3 at, vec2 uv, float up, float exposed) {
    vec4 grain = texture(real_grain,uv*real_grain_scale);
    float high = max(base.r,max(base.g,base.b));
    // The authored whites were mixed for unlit panels; real enamel returns less.
    base *= mix(1.,real_white,smoothstep(.30,.85,high));
    float chroma = max(base.r,max(base.g,base.b))-min(base.r,min(base.g,base.b));
    float rust = smoothstep(.045,.15,base.r-base.g)*smoothstep(.02,.09,base.g-base.b*.92)*(1.-smoothstep(.22,.42,base.g));
    float bare = (1.-smoothstep(.030,.075,chroma))*smoothstep(.028,.075,high)*(1.-smoothstep(.20,.36,high));
    // Polished steel shows every dent as a glint, so it carries far less relief.
    n = real_tilt(n,at,uv,(grain.xy*2.-1.)*real_grain_depth*(1.-.62*bare)*(1.-.45*real_wet*up)*(1.-.85*smoothstep(5.,20.,length(at))));
    float black = 1.-smoothstep(.012,.045,high);
    rough = mix(.50,.42,bare)+.22*(grain.b-.5);
    rough = mix(rough,.93,rust);
    rough = mix(rough,.74,black);
    metal = .46*bare*(1.-rust);
    spec = mix(.50,.30,max(rust,black));
    // Paint worn through to the steel along scratches and pits.
    float worn = smoothstep(.30,.75,(1.-grain.a))*(1.-black)*.55;
    base = mix(base,mix(vec3(.20,.13,.095),vec3(.30,.31,.32),step(.5,grain.b)),worn*.6);
    base *= .84+.32*grain.b;
    float wet = real_wet*exposed*(.45+.55*up);
    base *= mix(1.,.70,wet*(1.-.5*metal));
    rough = mix(rough,.25+.11*grain.b,wet*.78);
    // Relief finer than a pixel turns into gloss that no longer sparkles.
    vec3 fine = fwidth(n);
    rough = clamp(sqrt(rough*rough+min(dot(fine,fine)*.6,.22)),.08,1.);
}
