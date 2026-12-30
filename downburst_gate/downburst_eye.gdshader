shader_type spatial;
// ダウンバーストの目。ガーディアンの胸のライト(mega/headlight.gdshader)と同じ考え: 1枚の面だけで、厚い強化ガラスの奥の反射板・投光レンズ・光る帯を、視線に合わせて計算する。
// UV は目の中心からの距離(0.07m = 1)。x=外へ, y=上へ
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform vec3 edge[8];      // ガラスの縁の直線(外向きの法線, 距離)
uniform float power = 1.0; uniform float heat = 0.0; uniform float burn = 0.0; uniform float flash = 0.0;
uniform vec3 hot = vec3(1.0, 0.95, 0.80); uniform vec3 lamp = vec3(1.0, 0.62, 0.20); uniform vec3 deep = vec3(0.90, 0.40, 0.03); uniform vec3 pale = vec3(1.0, 0.76, 0.20);
varying vec3 vt; varying vec3 vb; varying vec3 vn;
void vertex() { mat3 m = mat3(MODELVIEW_MATRIX); vt = m * TANGENT; vb = m * BINORMAL; vn = m * NORMAL; }
float sd(vec2 p) { float a = -9.0; for (int i = 0; i < 8; i++) a = max(a, dot(edge[i].xy, p) - edge[i].z); return a; }
float bandf(float x, float a, float w) { return 1.0 - smoothstep(w * 0.75, w, abs(x - a)); }
float low(vec2 p) { return p.y + 0.86; }      // 下の光る帯の高さ。下の縁に沿う
void fragment() {
    vec3 T = normalize(vt), B = normalize(vb), N = normalize(vn), v = normalize(VERTEX); vec3 l = vec3(dot(v, T), dot(v, B), dot(v, N));
    vec2 p = UV; float s = sd(p); vec2 p0 = p; float px = fwidth(s) + 0.0001;
    vec3 d = normalize(vec3(l.xy * 0.70, min(l.z, -0.24))); vec2 k = d.xy / -d.z;      // ガラスで曲がって、奥へ進む視線
    float on = power * (1.0 - burn); const float PITCH = 2.05; const float R = 0.62; vec2 C = vec2(clamp(round((p.x + k.x * 0.34) / PITCH), -1.0, 1.0) * PITCH + 0.15, 0.10 + 0.05 * clamp(round(p.x / PITCH), -1.0, 1.0));
    // 奥の反射板。電球を中心に広がる、面の細かい鏡
    vec2 pb = p + k * 0.95; vec2 q = pb - C; float r = length(q); float ang = atan(q.y, q.x);
    float seg = fract(ang * 14.0 / 6.2832); float fac = smoothstep(0.0, 0.10, seg) * (1.0 - 0.75 * seg) * (0.55 + 0.45 * smoothstep(0.35, 0.95, fract(r * 1.7 + 0.25))); fac = clamp(fac * 1.15 + 0.35 * smoothstep(0.3, 1.0, q.y / (r + 0.01)), 0.0, 1.0);
    float mir = mix(0.16, 0.70, fac) * (1.0 - 0.40 * smoothstep(0.6, 2.3, r));
    vec3 c = mix(vec3(0.075), vec3(0.20) + lamp * 0.34, mir) + on * (0.9 + 0.7 * heat) * lamp * mir * 1.35 / (1.0 + 0.75 * r * r);
    c = mix(c, vec3(0.045) + on * lamp * 0.16 * (1.0 - smoothstep(0.0, 2.2, r)), smoothstep(-0.10, 0.10, sd(pb) + 0.06));
    // 投光レンズ。厚い玉の奥で芯が光る
    vec2 e = p + k * 0.34 - C; float re = length(e); float w = fwidth(re) + 0.001; vec2 h = e / R; float bulge = sqrt(max(0.0, 1.0 - min(dot(h, h), 1.0)));
    vec3 lens = mix(vec3(0.06), vec3(0.08) + lamp * 0.24, bulge); vec2 g = h + k * 0.5; float core = exp(-(3.4 - 1.8 * heat) * dot(g, g));
    lens += on * (lamp * exp(-1.0 * dot(g, g)) * 1.05 + hot * core * 1.10); lens *= 0.92 + 0.08 * smoothstep(0.35, 0.9, fract(re / R * 4.0)); lens += vec3(0.85) * bandf(length(h - vec2(-0.40, 0.44)), 0.0, 0.17);
    float up = clamp(dot(e / max(re, 0.001), normalize(vec2(-0.5, 0.8))) * 0.5 + 0.5, 0.0, 1.0); vec3 ring = mix(vec3(0.14), vec3(0.92), up * up) + on * lamp * 0.30;
    c = mix(c, ring, 1.0 - smoothstep(R * 1.20 - w, R * 1.20 + w, re)); c = mix(c, lens, 1.0 - smoothstep(R - w, R + w, re));
    // 下の光る帯。縦の筋の入った導光板。目の端から端まで
    vec2 pw = p + k * 0.16; float y = low(pw); float by = 1.0 - smoothstep(0.38, 0.41, abs(y)); by = 1.0 - smoothstep(0.20, 0.23, abs(y)); float rw = fwidth(pw.x) * 18.0; float rib = mix(0.80 + 0.20 * smoothstep(-0.3, 0.5, sin(pw.x * 18.0)), 0.92, clamp(rw * 0.4, 0.0, 1.0)); float gl = exp(-9.0 * y * y);
    vec3 am = mix(deep, pale, gl * rib); am = mix(am, hot, gl * gl * 0.85 * rib); c = mix(c, mix(deep * 0.26 * (0.6 + 0.6 * rib * gl), am, on), by);
    // ガラスの中のにじみ
    c += on * (0.7 + 0.8 * heat) * lamp * (0.55 * exp(-1.2 * length(p + k * 0.34 - C)) + 0.30 * exp(-2.4 * abs(low(p))));
    // 強化ガラスの表面。空の映り込みは見る角度で動く
    float fr = pow(1.0 - clamp(-l.z, 0.0, 1.0), 3.0); vec3 rf = reflect(l, normalize(vec3(p * vec2(0.10, 0.22), 1.0))); vec3 wr = (INV_VIEW_MATRIX * vec4(T * rf.x + B * rf.y + N * rf.z, 0.0)).xyz;
    c = mix(c, mix(vec3(0.20, 0.24, 0.28), vec3(0.80, 0.90, 0.97), smoothstep(-0.05, 0.35, wr.y)), clamp(0.04 + 0.70 * fr, 0.0, 0.65));
    float dg = (p.x - rf.x * 0.6) * 0.80 + (p.y - rf.y * 0.6) * 0.60; float st = bandf(dg, 0.62, 0.12) + 0.55 * bandf(dg, 0.86, 0.045); c = mix(c, vec3(0.97, 0.99, 1.0), st * 0.30 * smoothstep(0.02, -0.12, s + 0.16));
    // ガラスの厚み。縁の面取りが光を拾い、いちばん外は黒い枠
    vec2 gr = vec2(sd(p + vec2(0.01, 0.0)) - s, sd(p + vec2(0.0, 0.01)) - s); gr /= max(length(gr), 0.0001);
    vec3 rim = mix(vec3(0.18, 0.20, 0.23), vec3(0.90, 0.95, 0.98), smoothstep(-0.25, 0.75, dot(gr, normalize(vec2(-0.45, 0.80))))) + on * lamp * smoothstep(0.15, 0.9, -gr.y) * 0.75;
    c = mix(c, mix(c, rim, 0.72), smoothstep(-0.15 - px, -0.15 + px, s)); c = mix(c, vec3(0.035, 0.035, 0.045), smoothstep(-0.065 - px, -0.065 + px, s));
    c = mix(c, vec3(1.0), flash); ALBEDO = pow(clamp(c, vec3(0.0), vec3(1.0)), vec3(2.2));
}
