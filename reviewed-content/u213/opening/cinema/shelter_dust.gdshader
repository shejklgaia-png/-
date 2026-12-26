shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Rust and dry silt knocked out of the roof. Camera-facing puffs whose edge
// is eaten by noise as they thin; INSTANCE_CUSTOM = age 0..1, seed, density.
#include "res://opening/environment/runoff.gdshaderinc"
uniform vec3 tint : source_color = vec3(.58,.555,.515);
// Single puffs outside the batch (the chase) hand the same three over here.
uniform vec3 puff_now = vec3(0.);
varying vec3 puff;
void vertex() {
    puff = INSTANCE_CUSTOM.xyz+puff_now;
    float s = length(MODEL_MATRIX[0].xyz);
    float a = puff.y*6.283+puff.x*.5;
    VERTEX.xy = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*VERTEX.xy;
    MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*s,INV_VIEW_MATRIX[1]*s,INV_VIEW_MATRIX[2]*s,MODEL_MATRIX[3]);
}
void fragment() {
    vec2 p = UV*2.-1.;
    float r = length(p);
    float n = .62*rain_field(p*2.3+puff.y*37.)+.38*rain_field(p*5.9+puff.y*61.+puff.x*1.3);
    float body = smoothstep(1.,.28,r+.55*(1.-n));
    float edge = smoothstep(.05+.75*puff.x,.35+.65*puff.x,n+.30*(1.-r));
    ALBEDO = tint*mix(.72,1.12,n)*mix(1.08,.88,UV.y);
    ALPHA = body*edge*puff.z;
}
