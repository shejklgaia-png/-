shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// レールガンの光線と、溜めの球。太さは元のまま(当たる太さと同じ)。芯は白く、縁へ向かって青へ沈み、明るい節が前へ走る。
// 出力は、足す光(ALBEDO)と隠す濃さ(ALPHA)を分けて書く。
// part 0=白い芯 1=外側の炎 2=巻き付く帯 3=溜めの球
render_mode unshaded, cull_back, blend_premul_alpha, depth_draw_never, shadows_disabled;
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
    const vec3 WHITE = vec3(0.97, 0.995, 1.0);
    const vec3 PALE = vec3(0.420, 0.840, 1.000);
    const vec3 BLUE = vec3(0.060, 0.380, 1.000);
    const vec3 DEEP = vec3(0.010, 0.110, 0.560);
    vec3 light;
    float cover;
    if (part == 0) {
        // 芯。真ん中は白、縁は水色。明るい節が砲口から前へ走る
        float lick = flow(vec2(UV.x * 8.0, along * 0.9 - t * 34.0), 8.0) * 0.6 + flow(vec2(UV.x * 16.0, along * 2.6 - t * 58.0), 16.0) * 0.4;
        float node = pow(0.5 + 0.5 * sin(along * 1.15 - t * 30.0), 6.0);
        float heat = smoothstep(0.10, 0.80, middle + (lick - 0.5) * 0.55 + node * 0.30);
        light = mix(PALE, WHITE, heat) * (0.62 + 0.42 * heat);
        cover = 0.55 + 0.40 * heat;
        float veil = smoothstep(0.02, 0.35, middle + node * 0.2);
        light *= veil;
        cover *= veil;
    } else if (part == 1) {
        // まわりの炎。縁へ向かって消え、流れる筋だけが残る
        float lick = flow(vec2(UV.x * 7.0 + t * 1.0, along * 0.70 - t * 26.0), 7.0) * 0.6 + flow(vec2(UV.x * 15.0 - t * 2.0, along * 1.9 - t * 41.0), 15.0) * 0.4;
        float body = smoothstep(0.02, 0.85, middle);
        float thread = smoothstep(0.52, 0.72, lick);
        light = mix(DEEP, BLUE, body) * body * (0.40 + 0.40 * lick) + mix(BLUE, PALE, thread) * thread * (0.30 + 0.55 * body);
        cover = body * 0.16 + thread * 0.16;
        light *= smoothstep(0.0, 0.10, middle);
    } else if (part == 2) {
        float hot = 1.0 - abs(edge);
        float spark = 0.65 + 0.35 * sin(along * 6.0 - t * 60.0);
        light = mix(BLUE, WHITE, smoothstep(0.15, 0.75, hot)) * smoothstep(0.0, 0.45, hot) * spark * 1.1;
        cover = smoothstep(0.2, 0.8, hot) * 0.45;
    } else {
        // 溜めの球。中心の白い玉、渦を巻く細い筋、縁の光る膜
        vec2 q = vec2(UV.x * 10.0 + sin(UV.y * 9.0 + t * 3.0) + t * 2.0, UV.y * 6.0 - t * 5.0);
        float lick = flow(q, 10.0) * 0.6 + flow(vec2(UV.x * 20.0 - t * 4.0, UV.y * 13.0 + t * 8.0), 20.0) * 0.4;
        float ridge = 1.0 - smoothstep(0.0, 0.11, abs(lick - 0.5));            // 細い筋
        float rim = pow(1.0 - middle, 3.0);
        float beat = 0.92 + 0.08 * sin(t * 47.0);
        float seed = smoothstep(0.80, 0.985, middle * beat + (lick - 0.5) * 0.10);
        float halo = pow(middle, 5.0);
        light = DEEP * 0.45 + BLUE * (halo * 0.75 + rim * 0.55) + PALE * (ridge * (0.25 + 0.65 * middle) + rim * 0.45);
        light = mix(light, WHITE * 1.05, seed);
        light *= smoothstep(0.0, 0.12, middle);
        cover = clamp(0.30 + 0.45 * halo + 0.20 * ridge, 0.0, 0.95) * smoothstep(0.0, 0.12, middle);
    }
    ALBEDO = light;
    ALPHA = clamp(cover, 0.0, 0.96);
}
