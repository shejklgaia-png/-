shader_type spatial;
// 重機の目。ガーディアンの胸のライトと同じ作り: 1枚の面だけで、厚い強化ガラスの奥の反射板・2つの投光レンズ・橙の光る帯を、視線に合わせて計算する。
// UV は目の付け根からの距離(m)。x=外へ, y=上へ
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform vec3 edge[5];      // ガラスの縁の直線(外向きの法線, 距離)
uniform float power = 1.0; uniform float burn = 0.0; uniform float heat = 0.0; uniform float crack = 0.0; uniform float flash = 0.0;
uniform vec3 haze_color : source_color = vec3(0.65,0.55,0.47); uniform vec2 haze_range = vec2(50.0, 260.0); uniform float haze_max = 0.0;
varying vec3 vt; varying vec3 vb; varying vec3 vn;
void vertex() { mat3 m = mat3(MODELVIEW_MATRIX); vt = m * TANGENT; vb = m * BINORMAL; vn = m * NORMAL; }
float sd(vec2 p) { float a = -9.0; for (int i = 0; i < 5; i++) a = max(a, dot(edge[i].xy, p) - edge[i].z); return a; }
float bandf(float x, float a, float w) { return 1.0 - smoothstep(w * 0.75, w, abs(x - a)); }
float lid(float x) { return 0.47 + 0.055 * x; }      // まぶたの板。レンズの上を切って、にらむ形にする
// 投光レンズ1つ。q: 中心からの位置, r: 半径, k: 視線の傾き
vec4 lamp(vec2 q, float r, vec2 k, float on, float hot) {
    float d = length(q) / r; float w = fwidth(d) + 0.002; vec2 h = q / r;
    float bulge = sqrt(max(0.0, 1.0 - min(dot(h, h), 1.0)));
    vec3 c = mix(vec3(0.07, 0.05, 0.045), vec3(0.34, 0.20, 0.10), bulge);
    // 奥へくぼんだ反射板(縦みぞの鏡)、その真ん中の電球、手前の透けた硝子。電球は奥にあるので、見る向きで大きくずれる
    vec2 g = h + k * 0.95; float gr_ = length(g); float an_ = atan(g.y, g.x); float flute = mix(0.55 + 0.45 * smoothstep(-0.4, 0.6, sin(an_ * 14.0)), 0.8, clamp(w * 9.0, 0.0, 1.0)); float bowl = smoothstep(0.16, 1.05, gr_);
    vec3 cup = mix(vec3(0.26, 0.17, 0.11), vec3(0.055, 0.038, 0.034), bowl); cup += on * vec3(1.0, 0.46, 0.08) * flute * (0.62 + 0.45 * hot) * exp(-2.3 * gr_ * gr_) * (0.45 + 0.75 * clamp(0.5 - g.y * 0.7, 0.0, 1.0)); c = mix(c, cup, 0.88);
    float bulb = 1.0 - smoothstep(0.32, 0.32 + w * 1.5 + 0.02, gr_); vec3 bl = mix(vec3(0.42, 0.33, 0.27), mix(vec3(1.0, 0.62, 0.16), vec3(1.0, 0.97, 0.86), smoothstep(0.32, 0.14, gr_)), on); c = mix(c, vec3(0.05, 0.035, 0.03), 0.8 * (1.0 - smoothstep(0.0, 0.05 + w, abs(gr_ - 0.37)))); c = mix(c, bl, bulb);
    c += on * vec3(1.0, 0.55, 0.14) * (0.55 + 0.75 * hot) * exp(-4.2 * max(gr_ - 0.28, 0.0));
    float fr = smoothstep(0.35, 0.9, fract(d * 4.0)); c *= 0.94 + 0.06 * mix(fr, 0.5, clamp(w * 5.0, 0.0, 1.0));      // 玉に刻まれた、同心の段
    c += vec3(0.85) * bandf(length(h - vec2(-0.36, 0.20)), 0.0, 0.17);
    float up = clamp(dot(q / max(length(q), 0.001), normalize(vec2(-0.5, 0.8))) * 0.5 + 0.5, 0.0, 1.0);
    vec3 ring = mix(vec3(0.13, 0.11, 0.11), vec3(0.93, 0.88, 0.80), up * up); ring = mix(ring, vec3(0.05, 0.045, 0.05), smoothstep(1.02, 1.06, d) * 0.6); ring += on * vec3(0.26, 0.11, 0.02);
    c = mix(c, ring, smoothstep(1.0 - w, 1.0 + w, d)); c = mix(c, vec3(0.035, 0.03, 0.035), smoothstep(1.17 - w, 1.17 + w, d));
    return vec4(c, 1.0 - smoothstep(1.30 - w, 1.30 + w, d));
}
void fragment() {
    vec3 T = normalize(vt), B = normalize(vb), N = normalize(vn), v = normalize(VERTEX);
    vec3 l = vec3(dot(v, T), dot(v, B), dot(v, N)); vec2 p = UV; float s = sd(p); float px = fwidth(s) + 0.0001;
    vec3 d = normalize(vec3(l.xy * 0.70, min(l.z, -0.24))); vec2 k = d.xy / -d.z;      // ガラスで曲がって、奥へ進む視線
    float on = power * (1.0 - burn); float hot = clamp(heat, 0.0, 1.0);
    vec2 A = vec2(1.08, 0.25), Bc = vec2(2.24, 0.27); float ra = 0.33, rb = 0.25;
    // いちばん奥の反射板。面の細かい鏡が、2つの電球を中心に広がる
    vec2 pb = p + k * 0.62; vec2 qa = pb - A, qb = pb - Bc; vec2 q = length(qa) < length(qb) + 0.12 ? qa : qb; float r = length(q); float ang = atan(q.y, q.x);
    float seg = fract(ang * 18.0 / 6.2832); float fac = smoothstep(0.0, 0.12, seg) * (1.0 - 0.75 * seg) * (0.55 + 0.45 * smoothstep(0.35, 0.95, fract(r * 3.6))); fac = clamp(fac * 1.1 + 0.3 * smoothstep(0.2, 1.0, q.y / (r + 0.01)), 0.0, 1.0);
    float mir = mix(0.12, 0.70, fac) * (1.0 - 0.5 * smoothstep(0.3, 1.0, r)); vec3 c = mix(vec3(0.075, 0.052, 0.04), vec3(0.56, 0.39, 0.24), mir) + on * (0.50 + 0.9 * hot) * vec3(1.0, 0.50, 0.12) * mir * 1.15 / (1.0 + 5.0 * r * r);
    c = mix(c, vec3(0.05, 0.035, 0.032) + on * vec3(0.24, 0.09, 0.02) * exp(-2.0 * r), smoothstep(-0.05, 0.05, sd(pb) + 0.04));
    // 投光レンズ
    vec2 pl = p + k * 0.20; vec4 a = lamp(pl - A, ra, k, on * (1.0 - crack * 0.0), hot); vec4 b = lamp(pl - Bc, rb, k, on * (1.0 - crack), hot); c = mix(c, a.rgb, a.a); c = mix(c, b.rgb, b.a);
    // まぶたの板。下の縁だけ、レンズの光を受ける
    vec2 pu = p + k * 0.13; float ey = pu.y - lid(pu.x); float ew = fwidth(ey) + 0.002; vec3 shade = mix(vec3(0.085, 0.075, 0.075), vec3(0.17, 0.15, 0.145), smoothstep(0.0, 0.3, ey)); shade += on * vec3(0.95, 0.48, 0.12) * bandf(ey, 0.018, 0.028);
    c = mix(c, shade, smoothstep(-ew, ew, ey));
    // 下の橙の帯。縦の筋の入った導光板。目の端から端まで
    vec2 pw = p + k * 0.10; float y = pw.y - 0.055 + 0.018 * pw.x; float by = bandf(y, 0.0, 0.075); float rw = fwidth(pw.x) * 40.0; float rib = mix(0.80 + 0.20 * smoothstep(-0.3, 0.5, sin(pw.x * 40.0)), 0.92, clamp(rw * 0.4, 0.0, 1.0));
    float ends = smoothstep(0.02, 0.16, pw.x) * (1.0 - smoothstep(2.92, 3.08, pw.x)); float g = exp(-260.0 * y * y);
    vec3 am = mix(vec3(0.24, 0.11, 0.03) * (0.6 + 0.6 * rib * g), mix(vec3(0.92, 0.40, 0.03), vec3(1.0, 0.90, 0.52), g * rib * (0.75 + 0.25 * hot)), on * (1.0 - crack * step(1.7, pw.x))); c = mix(c, am, by * ends);
    // ガラスの中のにじみ
    vec2 gl = p + k * 0.2; c += on * (0.30 + 1.1 * hot) * vec3(0.62, 0.28, 0.05) * (0.50 * exp(-3.4 * length(gl - A)) + 0.42 * (1.0 - crack) * exp(-4.0 * length(gl - Bc)));
    c = c * vec3(0.98, 0.98, 0.98) + vec3(0.018, 0.016, 0.016);
    // 強化ガラスの表面。空の映り込みは見る角度で動く
    float fr = pow(1.0 - clamp(-l.z, 0.0, 1.0), 3.0); vec3 rf = reflect(l, normalize(vec3((p - vec2(1.6, 0.3)) * vec2(0.10, 0.45), 1.0))); vec3 wr = (INV_VIEW_MATRIX * vec4(T * rf.x + B * rf.y + N * rf.z, 0.0)).xyz;
    vec3 sky = mix(vec3(0.17, 0.13, 0.12), vec3(0.80, 0.77, 0.78), smoothstep(-0.05, 0.40, wr.y)); c = mix(c, sky, clamp(0.03 + 0.60 * fr, 0.0, 0.55));
    float dg = p.x * 0.80 + p.y * 0.60 - rf.x * 0.9; float st = bandf(dg, 1.02, 0.11) + 0.6 * bandf(dg, 1.24, 0.035) + 0.8 * bandf(dg, 2.22, 0.07); c = mix(c, vec3(0.99, 0.97, 0.95), st * 0.26 * smoothstep(0.0, -0.06, s + 0.05));
    // 割れ。当たった所から放射と、同心のひび
    float cr = max(crack, burn);
    if (cr > 0.0) { vec2 h = p - vec2(2.05, 0.34); float hr = length(h); float an = atan(h.y, h.x); float u = (an + 3.1416) * 13.0 / 6.2832; float id = floor(u); float jt = fract(sin(id * 12.99) * 43758.5); float f = abs(fract(u) - 0.3 - 0.4 * jt + 0.05 * (abs(fract(hr * 5.0 + jt) - 0.5) - 0.25)) * hr * 0.483; float w = 0.007 * (1.0 - 0.5 * hr) + fwidth(h.x) * 0.5; float ln = (1.0 - smoothstep(w, w * 1.8, f)) * step(hr, 0.35 + 1.3 * jt); float poly_ = hr * cos((fract(u - 0.3) - 0.5) * 0.483); ln = max(ln, bandf(poly_, 0.17 + 0.05 * jt, w * 1.3) * step(0.25, jt)); ln = max(ln, bandf(poly_, 0.42 + 0.10 * jt, w * 1.2) * step(0.5, jt)); c = mix(c, vec3(0.92, 0.88, 0.84), clamp(ln, 0.0, 1.0) * 0.72 * cr * (1.0 - smoothstep(0.5, 1.7, hr))); c = mix(c, vec3(0.02), cr * (1.0 - smoothstep(0.05, 0.075, hr + 0.015 * sin(an * 7.0)))); }
    // ガラスの厚み。面取りが光を拾い、外は黒い枠
    vec2 gr = vec2(sd(p + vec2(0.01, 0.0)) - s, sd(p + vec2(0.0, 0.01)) - s); gr /= max(length(gr), 0.0001);
    vec3 rim = mix(vec3(0.16, 0.15, 0.16), vec3(0.88, 0.86, 0.84), smoothstep(-0.25, 0.75, dot(gr, normalize(vec2(-0.45, 0.80))))); rim += on * vec3(0.90, 0.46, 0.10) * smoothstep(0.15, 0.9, -gr.y) * 0.8;
    c = mix(c, rim, 0.70 * smoothstep(-0.055 - px, -0.055 + px, s)); c = mix(c, vec3(0.04, 0.035, 0.04), smoothstep(-0.028 - px, -0.028 + px, s));
    c = mix(c, vec3(1.0), flash); c = pow(clamp(c, vec3(0.0), vec3(1.0)), vec3(2.2)); float hz = clamp((length(VERTEX) - haze_range.x) / (haze_range.y - haze_range.x), 0.0, 1.0); hz = (1.0 - (1.0 - hz) * (1.0 - hz)) * haze_max * 0.5;
    ALBEDO = mix(c, haze_color, hz);
}
