shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// レールガンの光線と、溜めの球。太さは元のまま(当たる太さと同じ)。流れる筋を、平らな段の色で塗り分ける。
// part 0=白い芯 1=外側の炎 2=巻き付く帯 3=溜めの球
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
uniform int part = 0;
uniform float span = 22.0;       // 光線の長さ(元の座標)
varying float along;
varying vec3 face;
varying float edge;

float dice(vec2 p) {
    p = fract(p * vec2(0.1031, 0.1373));
    p += dot(p, p.yx + 19.19);
    return fract((p.x + p.y) * p.x * 7.0);
}
float flow(vec2 p, float lap) {
    vec2 c = floor(p);
    vec2 f = p - c;
    f = f * f * (3.0 - 2.0 * f);
    float x0 = mod(c.x, lap);
    float x1 = mod(c.x + 1.0, lap);
    return mix(mix(dice(vec2(x0, c.y)), dice(vec2(x1, c.y)), f.x), mix(dice(vec2(x0, c.y + 1.0)), dice(vec2(x1, c.y + 1.0)), f.x), f.y);
}

void vertex() {
    float t = mod(TIME, 64.0);
    along = UV.y * span;
    edge = 0.0;
    if (part == 0) {
        // 芯は、流れる節で細かく太ったりやせたりする
        VERTEX.xz *= 0.86 + 0.20 * sin(along * 2.3 - t * 42.0) * sin(along * 0.9 - t * 27.0);
    } else if (part == 2) {
        // UV.x=帯の番号+左右、UV.y=進んだ割合。光線に巻き付いて前へ流れる
        float strand = floor(UV.x);
        edge = fract(UV.x) * 4.0 - 1.0;
        float a = strand * 2.0944 + along * 1.35 - t * 15.0;
        float far = 0.31 + 0.05 * sin(along * 1.7 + strand * 2.0 - t * 19.0);
        float wide = 0.17 * (0.55 + 0.45 * sin(along * 0.8 + strand * 4.0 - t * 11.0));
        a += edge * 0.16;
        VERTEX = vec3(cos(a) * far, VERTEX.y + edge * wide / span, sin(a) * far);
        NORMAL = vec3(cos(a), 0.0, sin(a));
    }
    face = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
    float t = mod(TIME, 64.0);
    float middle = abs(normalize(face).z);
    vec3 white = vec3(0.96, 0.99, 1.0);
    vec3 pale = vec3(0.58, 0.90, 1.0);
    vec3 blue = vec3(0.13, 0.55, 1.0);
    if (part == 0) {
        float lick = flow(vec2(UV.x * 8.0, along * 1.1 - t * 34.0), 8.0);
        float heat = middle + lick * 0.35;
        ALBEDO = heat > 0.62 ? white : pale;
        ALPHA = 0.96;
    } else if (part == 1) {
        float lick = flow(vec2(UV.x * 7.0, along * 0.75 - t * 26.0), 7.0) * 0.6 + flow(vec2(UV.x * 15.0, along * 1.9 - t * 41.0), 15.0) * 0.4;
        if (lick + middle * 0.18 < 0.40) discard;
        ALBEDO = lick > 0.62 ? pale : blue;
        ALPHA = lick > 0.62 ? 0.50 : 0.34;
    } else if (part == 2) {
        ALBEDO = abs(edge) < 0.35 ? white : pale;
        ALPHA = 0.85;
    } else {
        float lick = flow(vec2(UV.x * 10.0 + sin(UV.y * 9.0 + t * 3.0), UV.y * 6.0 - t * 5.0), 10.0) * 0.6 + flow(vec2(UV.x * 20.0, UV.y * 13.0 + t * 8.0), 20.0) * 0.4;
        float heat = middle * 0.95 + (lick - 0.5) * 0.75;
        ALBEDO = heat > 0.80 ? white : (heat > 0.45 ? pale : blue);
        ALPHA = heat > 0.45 ? 0.95 : 0.80;
    }
}
