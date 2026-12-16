// Metre-scale weather masks. A little irregularity changes a stain's edge,
// never its cause: every downstream run starts at an authored edge or seam.
float rain_hash(vec2 p) {
    vec3 h = fract(p.xyx * vec3(.10973,.11791,.13783));
    h += dot(h, h.yzx + 17.91);
    return fract((h.x + h.z) * h.y);
}
float rain_field(vec2 p) {
    vec2 i = floor(p);
    vec2 u = fract(p);
    u = u*u*(3.0-2.0*u);
    return mix(mix(rain_hash(i),rain_hash(i+vec2(1.,0.)),u.x),
               mix(rain_hash(i+vec2(0.,1.)),rain_hash(i+vec2(1.)),u.x),u.y);
}
float rain_band(float d, float width, float aa) {
    return 1.0 - smoothstep(width,width+aa,abs(d));
}
// Staggered longitudinal runs from a cut edge/lap joint. q.x is across
// the flow in metres, q.y is distance below it, never screen coordinates.
float rain_wash(vec2 q, float pitch, float reach, float seed, float aa) {
    float u = q.x/pitch;
    float cell = floor(u);
    float tooth = rain_hash(vec2(cell,seed));
    float age_line = smoothstep(.29,.65,tooth);
    float stem = .18+.64*rain_hash(vec2(cell,seed+3.23));
    float y = max(q.y,0.);
    float sway = ((tooth-.5)*.07 + .028 * (rain_field(vec2(y*2.2,cell))-.5))*min(y,1.);
    float width = pitch * mix(.058,.36,tooth*tooth) * mix(1.0,.40,clamp(y/reach,0.,1.));
    float lead = reach * mix(.17,1.18,tooth*tooth);
    float line = rain_band((fract(u)-stem)*pitch-sway,width,aa*.7);
    float end = 1.-smoothstep(lead*.42,lead+aa,y);
    return age_line*line*end*smoothstep(-aa,.008,q.y);
}
