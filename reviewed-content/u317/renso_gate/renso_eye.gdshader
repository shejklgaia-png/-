shader_type spatial;
// 測距儀の目。1枚の面だけで、厚いガラスの奥の反射鏡と投光の芯を、見る向きから計算する。白い筋や点は描かず、映り込みは空と床の向きで動く。
render_mode unshaded, cull_back, depth_draw_opaque;
uniform float power = 1.0; uniform float heat = 0.0;
uniform vec3 hot = vec3(1.0, 0.96, 0.82); uniform vec3 lamp = vec3(1.0, 0.66, 0.20); uniform vec3 deep = vec3(0.62, 0.20, 0.03);
varying vec3 vt; varying vec3 vb; varying vec3 vn;
void vertex() { mat3 m = mat3(MODELVIEW_MATRIX); vt = m * TANGENT; vb = m * BINORMAL; vn = m * NORMAL; }
void fragment() {
    vec3 T = normalize(vt), B = normalize(vb), N = normalize(vn), v = normalize(VERTEX); vec3 l = vec3(dot(v, T), dot(v, B), dot(v, N));
    vec2 p = UV; vec2 k = l.xy * 0.72 / max(-l.z, 0.30); float r = length(p);
    vec2 a = p + k * 0.62; float ra = length(a);                                   // 奥の鏡
    float lit = min(power, 1.0), over = clamp(power - 1.0, 0.0, 1.5); float cone = smoothstep(1.05, 0.15, ra); float step_ = 0.82 + 0.18 * smoothstep(0.35, 0.65, fract(ra * 3.0));
    vec3 c = mix(deep * 0.35, mix(deep, lamp, cone * step_), lit);
    vec2 g = p + k * 0.30; float core = exp(-(9.0 - 4.0 * heat) * dot(g, g)); c = mix(c, hot, clamp(core * (1.25 + over), 0.0, 1.0) * lit); c += lamp * cone * over * 0.22;   // 投光の芯
    float w = fwidth(length(g)) + 0.001; c = mix(c, c * 0.45, (1.0 - smoothstep(0.05, 0.05 + w, abs(length(g) - 0.52))) * 0.8);          // 芯を囲む輪
    vec3 n = normalize(vec3(p * 0.55, 1.0)); vec3 rf = reflect(l, n); vec3 wr = (INV_VIEW_MATRIX * vec4(T * rf.x + B * rf.y + N * rf.z, 0.0)).xyz;
    float fr = pow(1.0 - clamp(dot(-l, n), 0.0, 1.0), 3.0); vec3 sky = mix(vec3(0.16, 0.18, 0.22), vec3(0.86, 0.92, 1.0), smoothstep(0.10, 0.45, wr.y));
    c = mix(c, sky, clamp(0.10 * smoothstep(0.2, 0.7, wr.y) + 0.75 * fr, 0.0, 0.7)); c = mix(c, vec3(0.05, 0.05, 0.06), smoothstep(0.90, 0.96, r));
    ALBEDO = pow(clamp(c, vec3(0.0), vec3(1.0)), vec3(2.2));
}
