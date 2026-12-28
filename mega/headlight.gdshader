shader_type spatial;
// 胸のライト。1枚の面だけで、厚い強化ガラスの奥にある反射板・投光レンズ・橙の光る帯を、視線に合わせて計算する。半透明の重ね描きは使わない。
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform vec3 edge[9];      // 灯りの縁の直線(外向きの法線, 距離)
uniform float power = 1.0; uniform float burn = 0.0; uniform float flash = 0.0; uniform float heat = 0.0;
uniform vec3 haze_color : source_color = vec3(0.65,0.55,0.47); uniform vec2 haze_range = vec2(50.0, 260.0); uniform float haze_max = 0.0;
global uniform vec4 mega_me;
varying vec3 vt; varying vec3 vb; varying vec3 vn;
void vertex() { mat3 m = mat3(MODELVIEW_MATRIX); vt = m * TANGENT; vb = m * BINORMAL; vn = m * NORMAL; }
float sd(vec2 p) { float a = -9.0; for (int i = 0; i < 9; i++) a = max(a, dot(edge[i].xy, p) - edge[i].z); return a; }
float bandf(float x, float a, float w) { return 1.0 - smoothstep(w * 0.75, w, abs(x - a)); }
void fragment() {
    if (mega_me.w > 0.5) {
        float t = clamp(dot(VERTEX, mega_me.xyz) / dot(mega_me.xyz, mega_me.xyz), 0.0, 1.0); float r = mix(1.0, 1.75, t);
        float a = t < 0.88 ? smoothstep(r, r * 1.5, length(VERTEX - mega_me.xyz * t)) : 1.0; a = min(a, smoothstep(1.2, 3.4, length(VERTEX)));
        int qx = int(FRAGCOORD.x) % 4; int qy = int(FRAGCOORD.y) % 4; int qz = qx ^ qy; int b = ((qz & 1) << 3) | ((qy & 1) << 2) | (qz & 2) | ((qy & 2) >> 1);
        if (a < (float(b) + 0.5) / 16.0) discard;
    }
    vec3 T = normalize(vt), B = normalize(vb), N = normalize(vn), v = normalize(VERTEX);
    vec3 l = vec3(dot(v, T), dot(v, B), dot(v, N));
    vec2 p = UV; float s = sd(p); float px = fwidth(s) + 0.0001;
    // ガラスで曲がって、奥へ進む視線
    vec3 d = normalize(vec3(l.xy * 0.70, min(l.z, -0.22))); vec2 k = d.xy / -d.z;
    float on = power * (1.0 - burn);
    const float SH = -0.27; const float D = 1.25;
    // 奥の反射板。電球を中心に広がる、面の細かい鏡
    vec2 pb = p + k * D; vec2 c1 = vec2(0.42, 0.50); vec2 q = pb - c1; float r = length(q); float ang = atan(q.y, q.x);
    float seg = fract(ang * 14.0 / 6.2832); float fac = smoothstep(0.0, 0.10, seg) * (1.0 - 0.75 * seg); fac *= 0.55 + 0.45 * smoothstep(0.35, 0.95, fract(r * 1.7 + 0.25)); fac = clamp(fac * 1.15 + 0.35 * smoothstep(0.3, 1.0, q.y / (r + 0.01)), 0.0, 1.0);
    float mir = mix(0.16, 0.66, fac) * (1.0 - 0.45 * smoothstep(0.5, 1.9, r));
    vec3 c = mix(vec3(0.105, 0.075, 0.055), vec3(0.62, 0.45, 0.28), mir) + on * vec3(0.95, 0.58, 0.20) * mir * 1.25 / (1.0 + 2.2 * r * r);
    float wall = smoothstep(-0.10, 0.12, sd(pb) + 0.10); c = mix(c, vec3(0.055, 0.045, 0.045) + on * vec3(0.20, 0.10, 0.03) * (1.0 - smoothstep(0.0, 1.8, r)), wall);
    // 仕切りの棚。上と下で光の当たり方が違う
    if (abs(d.y - 0.12 * d.x) > 0.001) { float ts = (SH + 0.12 * p.x - p.y) / (d.y - 0.12 * d.x); float z = -d.z * ts; float us = p.x + d.x * ts; if (ts > 0.0 && z > 0.12 && z < D) c = p.y > SH + 0.12 * us ? mix(vec3(0.10, 0.07, 0.05), vec3(0.42, 0.24, 0.09), on * (1.0 - z / D)) : mix(vec3(0.12, 0.08, 0.05), vec3(0.86, 0.44, 0.07), on); }
    // 上の投光レンズ。厚い玉の奥で、芯が光る
    vec2 pl = p + k * 0.42; vec2 e = pl - c1; float re = length(e); float w = fwidth(re) + 0.001;
    float ring = bandf(re, 0.47, 0.075); c = mix(c, mix(vec3(0.20, 0.17, 0.16), vec3(0.93, 0.90, 0.84), smoothstep(-0.2, 0.9, dot(e / max(re, 0.001), normalize(vec2(-0.5, 0.8))))), ring * step(SH + 0.02, pl.y));
    float ball = 1.0 - smoothstep(0.40 - w, 0.40 + w, re); vec2 h = e / 0.40; float bulge = sqrt(max(0.0, 1.0 - dot(h, h)));
    vec3 lens = mix(vec3(0.075, 0.055, 0.05), vec3(0.30, 0.19, 0.11), bulge); float core = exp(-3.2 * dot(h + k * 0.55, h + k * 0.55));
    lens += on * (vec3(1.0, 0.62, 0.20) * exp(-1.1 * dot(h + k * 0.4, h + k * 0.4)) * 0.95 + vec3(1.0, 0.95, 0.80) * core * 1.0); lens += vec3(0.85) * bandf(length(h - vec2(-0.42, 0.45)), 0.0, 0.16);
    c = mix(c, lens, ball);
    // 下の橙の帯。縦の筋の入った導光板で、内寄りがいちばん明るい
    vec2 pw = p + k * 0.36; float y = pw.y - SH - 0.12 * pw.x + 0.03; float low = smoothstep(0.02, -0.02, y); float mid = -0.33 + 0.07 * pw.x;
    float glow = exp(-9.0 * (y - mid) * (y - mid)); float spot = exp(-5.0 * dot(pw - vec2(-0.50, SH - 0.38), pw - vec2(-0.50, SH - 0.38)));
    float rib = 0.86 + 0.14 * smoothstep(-0.3, 0.5, sin(pw.x * 21.0));
    vec3 amber = mix(vec3(0.90, 0.40, 0.03), vec3(1.0, 0.76, 0.20), glow * rib); amber = mix(amber, vec3(1.0, 0.94, 0.62), clamp(glow * glow * glow * 0.62 * rib + spot * 0.85, 0.0, 1.0));
    amber = mix(vec3(0.24, 0.115, 0.035) * (0.6 + 0.6 * rib * glow), amber, on); float sb = sd(pw) + 0.16; amber = mix(amber, vec3(0.10, 0.055, 0.03) + on * vec3(0.26, 0.11, 0.01), smoothstep(-0.04, 0.08, sb));
    c = mix(c, amber, low);
    // ガラスの中のにじみ
    c += on * vec3(0.55, 0.27, 0.05) * (0.42 * exp(-1.6 * length(p + k * 0.4 - c1)) + 0.30 * exp(-2.4 * abs(p.y - SH + 0.40)));
    c = c * vec3(0.97, 0.99, 1.0) + vec3(0.012, 0.018, 0.022);
    // 強化ガラスの表面。空と窓の映り込みは、見る角度で動く
    float fr = pow(1.0 - clamp(-l.z, 0.0, 1.0), 3.0); vec3 nn = normalize(vec3(p * vec2(0.16, 0.20), 1.0)); vec3 rf = reflect(l, nn); vec3 wr = (INV_VIEW_MATRIX * vec4(T * rf.x + B * rf.y + N * rf.z, 0.0)).xyz;
    vec3 sky = mix(vec3(0.20, 0.24, 0.28), vec3(0.80, 0.90, 0.97), smoothstep(-0.05, 0.35, wr.y)); c = mix(c, sky, clamp(0.05 + 0.75 * fr, 0.0, 0.7));
    vec2 g = p - rf.xy * 0.55; float dg = g.x * 0.80 + g.y * 0.60; float st = bandf(dg, -0.62, 0.13) + 0.55 * bandf(dg, -0.36, 0.045); c = mix(c, vec3(0.97, 0.99, 1.0), st * 0.34 * smoothstep(0.02, -0.14, s + 0.20));
    vec2 gh = p - vec2(-0.98, 0.34) - rf.xy * 0.10; gh = vec2(gh.x * 0.94 - gh.y * 0.34, gh.x * 0.34 + gh.y * 0.94); c = mix(c, vec3(1.0), 0.92 * (1.0 - smoothstep(0.85, 1.0, length(gh / vec2(0.15, 0.27)))));
    // ガラスの厚み。縁の面取りが光を拾い、いちばん外は黒い枠
    vec2 gr = vec2(sd(p + vec2(0.01, 0.0)) - s, sd(p + vec2(0.0, 0.01)) - s); gr /= max(length(gr), 0.0001);
    float bev = smoothstep(-0.20 - px, -0.20 + px, s); vec3 rim = mix(vec3(0.20, 0.22, 0.25), vec3(0.90, 0.95, 0.98), smoothstep(-0.25, 0.75, dot(gr, normalize(vec2(-0.45, 0.80))))); rim += on * vec3(0.95, 0.55, 0.14) * smoothstep(0.15, 0.9, -gr.y) * 0.85;
    c = mix(c, mix(c, rim, 0.72), bev); c = mix(c, c * 0.45, bandf(s, -0.20, 0.025 + px)); c = mix(c, vec3(0.045, 0.045, 0.055), smoothstep(-0.085 - px, -0.085 + px, s));
    c = mix(c, vec3(0.05, 0.045, 0.04), burn * 0.8); c = mix(c, vec3(1.0), flash);
    c = pow(clamp(c, vec3(0.0), vec3(1.0)), vec3(2.2)); float hz = clamp((length(VERTEX) - haze_range.x) / (haze_range.y - haze_range.x), 0.0, 1.0); hz = (1.0 - (1.0 - hz) * (1.0 - hz)) * haze_max * 0.5;
    ALBEDO = mix(c, haze_color, hz);
}
