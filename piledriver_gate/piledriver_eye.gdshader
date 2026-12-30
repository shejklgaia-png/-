shader_type spatial;
// 目のガラス。不透明の1枚の板のまま、暗い奥行きの底で光る灯りを、見る向きからずらして描く。半透明の重ね描きをしないので軽い。
// 頂点の色 r,g=板の中の位置(0..1) b=種類(0:頭の横長の目 1:測距の灯)
render_mode unshaded, cull_back, shadows_disabled;
uniform vec3 core : source_color = vec3(1.0, 0.94, 0.55);
uniform vec3 glow : source_color = vec3(1.0, 0.58, 0.08);
uniform vec3 deep : source_color = vec3(0.030, 0.036, 0.048);
uniform vec3 sky : source_color = vec3(0.62, 0.72, 0.80);
varying vec3 way;
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r; }
void vertex() { way = NORMAL; }
void fragment() {
    vec2 size = COLOR.b < 0.5 ? vec2(1.04, 0.19) : vec2(0.24, 0.13);
    vec2 uv = COLOR.rg;
    vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX); vec2 ux = dFdx(uv); vec2 uy = dFdy(uv);
    float det = ux.x * uy.y - ux.y * uy.x; det = abs(det) < 1e-12 ? 1e-12 : det;
    vec3 tu = normalize((dx * uy.y - dy * ux.y) / det); vec3 tv = normalize((dy * ux.x - dx * uy.x) / det);
    vec3 n = normalize(NORMAL); vec3 ray = normalize(VERTEX); float nv = max(-dot(ray, n), 0.22);
    vec2 lean = vec2(dot(ray, tu), dot(ray, tv)) / nv;          // 奥へ1m進むと、板の上で何mずれるか
    vec2 p = (uv - 0.5) * size;
    vec2 q = p + lean * (COLOR.b < 0.5 ? 0.075 : 0.035);
    float d = COLOR.b < 0.5 ? min(box(q - vec2(-0.17, 0.0), vec2(0.27, 0.050), 0.024), min(length(q - vec2(0.215, 0.0)), min(length(q - vec2(0.325, 0.0)), length(q - vec2(0.435, 0.0)))) - 0.046) : box(q, vec2(0.062, 0.026), 0.018);
    float px = max(fwidth(p.x), fwidth(p.y)) + 1e-5;
    float lit = 1.0 - smoothstep(-px, px, d);
    vec3 c = deep + glow * (0.62 * exp(-max(d, 0.0) * 34.0) + 0.10 * exp(-max(d, 0.0) * 9.0));      // 灯りが板の中でにじむ
    c = mix(c, mix(glow, core, smoothstep(0.004, -0.012, d)), lit);
    vec2 g = p + lean * 0.035; float bar = COLOR.b < 0.5 ? smoothstep(0.006 + px, 0.006, abs(fract(g.x * 8.0 + 0.5) - 0.5) / 8.0) : 0.0;
    c *= 1.0 - 0.28 * bar;                                       // 灯りの手前の細い桟
    vec3 r = reflect(ray, n); float s = p.x + p.y * 0.9 - r.x * 0.55 + r.y * 0.20;      // 斜めの細い映り込み。見る向きで流れる
    float st = abs(fract(s * 1.35 + 0.18) - 0.5); float streak = 1.0 - smoothstep(0.045, 0.045 + px * 1.5, st); float thin = 1.0 - smoothstep(0.012, 0.012 + px * 1.5, abs(st - 0.085));
    c = mix(c, sky, 0.26 * max(streak, thin * 0.7)); c = mix(c, sky, 0.30 * pow(1.0 - nv, 3.0));
    float edge = min(min(uv.x, 1.0 - uv.x) * size.x, min(uv.y, 1.0 - uv.y) * size.y); c *= mix(0.45, 1.0, smoothstep(0.0, 0.014, edge));
    ALBEDO = c;
}
