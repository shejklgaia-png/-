shader_type spatial;
// 目のまわりの、ごく弱い光のにじみ。ガーディアンと同じ仕組み(mega/halo.gdshader)
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint = vec3(1.0, 0.46, 0.09); uniform float power = 1.0; uniform float burn = 0.0; uniform float size = 0.42; uniform float lift = 0.10; uniform float heat = 0.0;
varying float k;
void vertex() { vec3 c = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 n = normalize(mat3(MODELVIEW_MATRIX) * NORMAL); k = smoothstep(0.10, 0.85, dot(n, normalize(-c))); POSITION = PROJECTION_MATRIX * vec4(c + vec3((UV - 0.5) * 2.0 * size * (1.0 + 0.5 * heat), 0.0) + normalize(-c) * lift, 1.0); }
void fragment() { vec2 q = (UV - 0.5) * 2.0; float r = length(q); float a = pow(max(0.0, 1.0 - r), 2.6) * 0.34 + pow(max(0.0, 1.0 - length(q * vec2(1.0, 5.5))), 2.0) * 0.16; ALBEDO = tint * a * (1.0 + 0.9 * heat) * k * power * (1.0 - burn); }
