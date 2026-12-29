shader_type spatial;
// 巨大重機の専用描画。1部品=1描画命令で済むよう、色と影は頂点、板目は8層の1枚に入れてある。
render_mode unshaded, cull_back, depth_draw_opaque;
global uniform float sera_cel_strength;
// 赤=明暗 緑=塗膜のはげやすさ(値が 1-√A を超える広さが、ちょうど A になる) 青=雨だれ。8枚目=大きなむら 9枚目=注意書き
uniform sampler2DArray plates : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 haze_color : source_color = vec3(0.65,0.55,0.47);
uniform vec2 haze_range = vec2(50.0, 260.0);
uniform float haze_max = 0.50;
uniform float burn = 0.0;      // 壊れた部品の焦げ
uniform float heat = 0.0;      // 狙う場所の点灯
uniform float flash = 0.0;     // 命中の白
uniform float wear = 1.0;      // 使い込みの強さ。顔は控えめ
float lin(float c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
// セラとカメラの間に入った所を網目で抜く。me は、カメラから見たセラの胸の位置
global uniform vec4 mega_me;
global uniform vec4 mega_face;    // 首の場面で、カメラと顔の間の甲板も抜く
uniform vec4 lamp = vec4(0.0);     // 内部だけ: 核の光(位置と届く距離)
uniform float dim = 1.0;
global uniform mat4 mega_room;      // 画面の座標 → 重機の座標。床の明かりの場所を知るため
uniform float baked = 0.0;      // 中の部品だけ: 光る所からの照り返しが頂点に焼いてある
uniform float beat = 0.0;       // 核の鼓動(0..1)。光の管と照り返しが、核から外へ脈打つ
uniform float power = 1.0;      // 光る所の点灯。0=眠っている
uniform vec2 alert = vec2(0.0);  // 核の部屋の警報。x: 赤さ(1を超えた分は、灯りの落ちた暗さ) y: 回る灯りの向き
uniform float core = 0.0;       // 核。正面ほど白く、縁ほど深い青に、面ごとに段をつける
uniform float dust = 0.0;       // 足元の土ぼこり。外の重機だけ
uniform float neutral = 0.0;    // 1=灰色の塗装。影を赤茶に寄せず、灰色のまま落とす
uniform float solid = 0.0;        // 頭と首そのものは抜かない
// 落ちる影(sun.gd)
global uniform mat4 mega_sun;
uniform sampler2D mega_sun_tex : filter_nearest, repeat_disable, hint_default_white;
global uniform vec4 mega_sun_k;
global uniform vec3 mega_sun_d;
varying highp vec3 wp;
// 奥行きは赤緑青に5桁ずつ。暗い側は描画の変換で削れるので使わず、1段を5/255あけて、読む時に丸める
float sun_z(vec2 uv) { vec3 k = round((texture(mega_sun_tex, uv).rgb * 255.0 - 89.0) / 5.0); return dot(k, vec3(1024.0, 32.0, 1.0)) / 32767.0; }
float seen_by_sun(vec3 p) {      // 1=日なた 0=影。4点をなめらかに混ぜて、縁だけをぼかす
    vec3 q = (mega_sun * vec4(p, 1.0)).xyz;
    if (any(lessThan(q.xy, vec2(0.004))) || any(greaterThan(q.xy, vec2(0.996)))) return 1.0;
    vec2 g = q.xy / mega_sun_k.z - 0.5; vec2 f = fract(g); vec2 o = (floor(g) + 0.5) * mega_sun_k.z; float e = mega_sun_k.z; vec4 s;
    s = step(vec4(q.z), vec4(sun_z(o), sun_z(o + vec2(e, 0.0)), sun_z(o + vec2(0.0, e)), sun_z(o + vec2(e, e))));
    return smoothstep(0.25, 0.75, mix(mix(s.x, s.y, f.x), mix(s.z, s.w, f.x), f.y));
}
// 室内の床の明かり。核の真下の光る円と、床を走る光の線。いちばん近い光る所からの、向きと距離で照らす
const vec3 PIT = vec3(0.0, 2.0, 2.45); const float ROOM_Z = -12.6; const float KEEL_Z = -30.6; const vec3 HEART = vec3(0.0, 27.0, 2.55);
float seg(vec2 p, vec2 a, vec2 b, inout vec2 near, float best) { vec2 e = b - a; vec2 q = a + e * clamp(dot(p - a, e) / dot(e, e), 0.0, 1.0); float d = distance(p, q); if (d < best) { near = q; return d; } return best; }
vec2 floor_light(vec3 w, vec3 n) {      // x: 円の光 y: 線の光
    vec3 p = (mega_room * vec4(w, 1.0)).xyz; vec3 m = mat3(mega_room) * n; vec2 out_ = vec2(0.0);
    vec3 pit = p.z > 13.4 ? HEART : PIT; vec2 g = p.xz - pit.xy; float gl = length(g); vec2 q = pit.xy + g * min(1.0, pit.z * 0.8 / max(gl, 0.01)); vec3 l = vec3(q.x, 5.0, q.y) - p; float d = length(l); float nd = dot(m, l / max(d, 0.01));
    float flat_ = smoothstep(0.85, 0.95, m.y) * smoothstep(5.6, 5.3, p.y);      // 床そのもの: 光る所のまわりが、段をつけて明るむ
    float fa = 1.0 / (1.0 + d * d / mix(22.0, 62.0, step(5.6, p.y) * baked)); float cel = 0.30 * smoothstep(-0.30, -0.22, nd) + 0.42 * smoothstep(0.10, 0.18, nd) + 0.40 * smoothstep(0.52, 0.60, nd); float e = max(0.0, gl - pit.z);
    out_.x = mix(fa * cel, 0.62 * exp(-e / 1.6) + 0.10 * exp(-e / 6.0), flat_);
    vec2 a = vec2(abs(p.x), p.z); vec2 s = a; float b = 99.0;
    if (p.z > 13.4) b = seg(a, vec2(2.03, 14.7), vec2(2.03, 21.5), s, b); else if (p.z > ROOM_Z - 1.0) { b = seg(a, vec2(2.05, ROOM_Z), vec2(6.4, -2.2), s, b); b = seg(a, vec2(6.4, -2.2), vec2(6.4, 6.2), s, b); b = seg(a, vec2(6.4, 6.2), vec2(2.3, 10.4), s, b); } else b = seg(a, vec2(2.05, KEEL_Z), vec2(2.05, ROOM_Z), s, b);
    l = vec3(s.x, 5.0, s.y) - vec3(a.x, p.y, a.y); d = length(l); nd = dot(vec3(m.x * (p.x < 0.0 ? -1.0 : 1.0), m.yz), l / max(d, 0.01)); fa = 1.0 / (1.0 + d * d / mix(3.2, 6.5, baked));
    out_.y = mix(fa * (0.22 * smoothstep(-0.30, -0.22, nd) + 0.40 * smoothstep(0.10, 0.18, nd) + 0.38 * smoothstep(0.55, 0.62, nd)), 0.46 * exp(-b / 0.55) + 0.10 * exp(-b / 2.2), flat_);
    if (p.z < -29.0 && p.y > 5.6) {      // 縦穴: 壁を下へ走る光の管が、足場の縁を照らす
        l = vec3(6.6, clamp(p.y, 6.2, 22.0), -33.8) - vec3(a.x, p.y, a.y); d = length(l); nd = dot(vec3(m.x * (p.x < 0.0 ? -1.0 : 1.0), m.yz), l / max(d, 0.01));
        out_.y = max(out_.y, (0.30 + 0.45 * smoothstep(-0.05, 0.05, nd) + 0.35 * smoothstep(0.5, 0.6, nd) + 0.25 * smoothstep(0.85, 0.95, m.y)) / (1.0 + d * d / 26.0));
    }
    return out_;
}
varying vec3 wn;
varying vec4 ed;      // xyz: 面の輪郭3本までの距離(m) w: 継ぎ目を引く深さ(0=なし, 0.01=縁だけ)
varying flat float layer;
varying flat float emit;
varying float floor_y;
varying float alt;       // 重機の足元からの高さ。登ると場面の方が下がるので、画面の高さでは測れない
varying vec2 fl_v;
varying vec2 glow_v;     // x: 炉の暖かい光 y: 光の管の青い光
void vertex() {
    wn = normalize(mat3(MODEL_MATRIX) * NORMAL); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    layer = floor(UV2.x * 8.0);
    emit = step(0.6, UV2.y); ed = CUSTOM0; glow_v = baked > 0.5 ? vec2(UV2.y * 2.04 * (1.0 - emit), clamp((fract(UV2.x * 8.0) - 0.04) / 0.92, 0.0, 1.0) * (1.0 - emit)) : vec2(0.0);
    floor_y = wp.y; alt = (mega_room * vec4(wp, 1.0)).y;
    fl_v = lamp.w > 0.0 && neutral > 0.5 ? floor_light(wp, wn) : vec2(0.0);      // 動く相手は面が細かいので、頂点ごとで足りる(画素ごとより軽い)
}
void fragment() {
    if (CAMERA_VISIBLE_LAYERS == 524288u) {      // 光源からの1枚: 奥行きを2つの色に分けて書く
        float z = floor(clamp((mega_sun * vec4(wp, 1.0)).z, 0.0, 1.0) * 32767.0); float a = floor(z / 1024.0); z -= a * 1024.0; float b = floor(z / 32.0);
        ALBEDO = (vec3(a, b, z - b * 32.0) * 5.0 + 89.0) / 255.0;
    } else {
    if (mega_me.w > 0.5 && floor_y > 0.3 && solid < 1.5) {      // solid=2: 自機の前でも抜かない(作業ロボ)
        float t = clamp(dot(VERTEX, mega_me.xyz) / dot(mega_me.xyz, mega_me.xyz), 0.0, 1.0);
        float r = mix(1.0, 1.75, t);
        float a = t < 0.88 ? smoothstep(r, r * 1.5, length(VERTEX - mega_me.xyz * t)) : 1.0;
        a = min(a, smoothstep(1.2, 3.4, length(VERTEX)));
        if (mega_face.w > 0.5 && solid < 0.5) {
            float u = clamp(dot(VERTEX, mega_face.xyz) / dot(mega_face.xyz, mega_face.xyz), 0.0, 1.0); float q = mix(1.6, 4.4, u);
            a = min(a, u < 0.92 ? smoothstep(q, q * 1.3, length(VERTEX - mega_face.xyz * u)) : 1.0);
        }
        int qx = int(FRAGCOORD.x) % 4; int qy = int(FRAGCOORD.y) % 4; int qz = qx ^ qy;
        int b = ((qz & 1) << 3) | ((qy & 1) << 2) | (qz & 2) | ((qy & 2) >> 1);
        if (a < (float(b) + 0.5) / 16.0) discard;
    }
    if (solid > 1.5) {      // 作業ロボは、カメラのすぐ前に来た時だけ網目で透ける
        int qx = int(FRAGCOORD.x) % 4; int qy = int(FRAGCOORD.y) % 4; int qz = qx ^ qy; int b = ((qz & 1) << 3) | ((qy & 1) << 2) | (qz & 2) | ((qy & 2) >> 1);
        if (smoothstep(2.4, 5.0, length(VERTEX)) < (float(b) + 0.5) / 16.0) discard;
    }
    vec3 tint = COLOR.rgb;   // 読み込みの時に線形へ直っている
    vec3 raw = texture(plates, vec3(UV, layer)).rgb; float grain = lin(raw.r); vec3 plate = vec3(grain); int lay = int(layer + 0.5);
    if (lay == 3) { plate = mix(vec3(0.020, 0.018, 0.016), vec3(0.86, 0.52, 0.045), raw.r); grain = 0.9; }
    vec3 n = normalize(wn);
    float edge_ = 0.0; float lamp_ = 1.0;
    if (ed.w > 0.0) {      // 塗装の縁・板の継ぎ目・角のボルト。輪郭からの距離で描くので、必ず部品の形に沿う
        float lo_ = min(ed.x, min(ed.y, ed.z)); float md = max(min(ed.x, ed.y), min(max(ed.x, ed.y), ed.z));
        float px = length(VERTEX) * 0.0016 / max(0.22, abs(dot(normalize(NORMAL), normalize(VERTEX))));      // 1画素の大きさ
        float far_ = clamp(1.0 - px / 0.09, 0.0, 1.0);
        if (emit > 0.5) lamp_ = smoothstep(0.10, 0.50, lo_ / ed.w);
        else {
            float rough = (plate.r - 0.86) * 0.5; float w0 = ed.w > 0.02 ? 0.055 : 0.035;
            edge_ = (1.0 - smoothstep(w0 - rough * 0.3, w0 - rough * 0.3 + px, lo_)) * far_;
            if (ed.w > 0.02) {
                float g = abs(lo_ - ed.w); float gw = max(0.020, px * 0.55); float k = far_ * min(1.0, 0.024 / (px * 0.4 + 0.012));
                plate *= 1.0 - 0.46 * k * (1.0 - smoothstep(gw, gw + px, g));                                       // 継ぎ目
                plate *= 1.0 + 0.13 * k * (1.0 - smoothstep(gw, gw + px, abs(lo_ - ed.w - 0.045)));                 // その内側の光る縁
                plate *= mix(0.945, 1.0, smoothstep(ed.w - px, ed.w + px, lo_));                                    // 外の枠は一段沈む
                if (ed.w > 0.184) {      // 細い板では、左右の縁の釘が中央で重なるので打たない
                vec2 q = vec2(lo_, md) - (ed.w + 0.13); float r = length(q); float br = 0.040;
                float bolt = (1.0 - smoothstep(br, br + px, r)) * clamp(1.5 - px / 0.03, 0.0, 1.0); float ring = (1.0 - smoothstep(br + 0.016, br + 0.016 + px, r)) * clamp(1.5 - px / 0.03, 0.0, 1.0);
                plate = mix(plate, plate * 0.50, ring); plate = mix(plate, plate * (q.x + q.y > 0.0 ? 1.75 : 2.25), bolt);
                }
            }
        }
    }
    // 使い込み: 塗装 → 下塗りの輪 → 地金と錆。縁と低い所ほど大きくはげ、同じ面の中でも場所でむらが出る
    float soot = 0.6; float rub = 0.0; float bare = 0.0; float ring_ = 0.0; float run = 0.0; float oil = 0.0; float lift = 0.0; vec3 metal = vec3(0.0);
    if (wear > 0.0 && neutral < 0.5 && emit < 0.5 && lay != 7) {
        vec2 mq = texture(plates, vec3(UV * 0.173 + vec2(0.31, 0.57) * (layer + 1.0), 8.0)).gb; soot = smoothstep(0.25, 0.75, mq.x) * 0.7 + 0.6 * raw.g; float px_ = length(VERTEX) * 0.0016;
        float lo2 = min(ed.x, min(ed.y, ed.z)); float low = dust * clamp(1.0 - alt / 7.0, 0.0, 1.0); float A;
        if (lay == 2) A = 0.002 + 0.016 * mq.x * mq.x * mq.x;                            // 床
        else if (lay == 4) A = 0.006 + 0.045 * mq.x * mq.x;                                                       // 錆びた鋼
        else if (lay == 5) A = 0.002 + 0.030 * mq.x * mq.x * mq.x + 0.03 * low;                                  // 面取りの縁・管
        else if (lay == 9) A = 0.03 + 0.16 * mq.x * mq.x;                                                       // 吹き付けた文字
        else if (lay == 6) A = 0.003 + 0.020 * mq.x * mq.x;                                                       // 履板
        else A = 0.0004 + 0.0035 * pow(mq.x, 5.0) + 0.02 * low * mq.x;     // 塗装の面
        float d = raw.g - 1.0 + sqrt(clamp(A * wear, 0.0, 0.85)); vec2 gr = vec2(dFdx(raw.g), dFdy(raw.g)); float w = max(length(gr) * 0.7, 0.012); float seen = clamp(1.4 - px_ / 0.05, 0.0, 1.0);
        bare = smoothstep(-w, w, d) * seen; ring_ = smoothstep(-w, w, d + 0.045) * seen - bare;
        if (ed.w > 0.0) {      // 角の擦れ: 縁に沿って細く続き、ぶつかりやすい所だけ少し太い。面の中へは広がらない
            float hw = (0.003 + 0.020 * smoothstep(0.42, 0.85, mq.x) + 0.016 * raw.g * raw.g) * wear * (lay == 2 ? 0.5 : 1.0); float ew = max(px_ * 0.6, 0.004);
            float rim = (1.0 - smoothstep(hw - ew, hw + ew, lo2)) * clamp(hw / (px_ * 0.7), 0.0, 1.0) * clamp(1.4 - px_ / 0.05, 0.0, 1.0);
            rub = rim * (1.0 - bare);
        }
        lift = clamp(gr.y / max(length(gr), 1e-4), -1.0, 1.0) * ring_;                                          // 塗膜の段差。下の縁が光を拾い、上の縁は影になる
        float rot = smoothstep(0.05, 0.16, d + (raw.b - 0.3) * 0.05) * (lay == 2 || lay == 6 ? 0.20 : lay == 5 ? 0.45 : 0.80);
        vec3 steel = lay == 1 || lay == 5 && dot(tint, vec3(0.333)) < 0.30 ? vec3(0.30, 0.295, 0.30) : lay == 6 || lay == 2 ? vec3(0.42, 0.41, 0.42) : vec3(0.150, 0.138, 0.134);
        metal = mix(steel, vec3(0.150, 0.070, 0.036), rot);
        run = raw.b * (0.30 + 0.90 * mq.x) * (1.0 - smoothstep(0.55, 0.80, abs(n.y))) * (lay == 5 ? 0.35 : 1.0) * wear; oil = smoothstep(0.70, 0.735, mq.y) * (lay == 2 ? 1.0 : 0.35) * wear;
        if (lay == 9) { if (raw.r < 0.5 || bare > 0.5) discard; bare = 0.0; ring_ = 0.0; plate = vec3(0.92); grain = 0.92; }
        tint = mix(tint, dot(tint, vec3(0.333)) < 0.30 ? vec3(0.44, 0.435, 0.44) : mix(tint * 1.25, vec3(0.86, 0.82, 0.74), 0.45), rub * 0.62); plate = mix(plate, vec3(1.0), rub * 0.5);      // すれて地が光る角。黒い縁取りは付けない
        tint = mix(tint, tint * vec3(0.50, 0.44, 0.42), ring_ * 0.8); tint = mix(tint, metal, bare); plate = mix(plate, vec3(1.0), bare * 0.7); edge_ *= 1.0 - bare;
    }
    float key = dot(n, lamp.w > 0.0 ? normalize(vec3(-0.45, 0.65, 0.70)) : mega_sun_d);
    float lo = smoothstep(-0.34, -0.26, key);
    float mi = smoothstep(0.06, 0.14, key);
    float hi = smoothstep(0.56, 0.62, key);
    float sun = 1.0;
    if (mega_sun_k.x > 0.0) { float sl = clamp(1.0 - dot(n, mega_sun_d), 0.0, 1.0); sun = mix(1.0, seen_by_sun(wp + n * mega_sun_k.y * (1.2 + 1.6 * sl) + mega_sun_d * mega_sun_k.y * 0.8), mega_sun_k.x); }
    float core_sun = sun; if (lamp.w > 0.0) sun = 1.0;      // 内部では、核の光だけがさえぎられる
    mi *= sun; hi *= sun;
    float band = 0.58 + 0.14 * lo + 0.24 * mi + 0.24 * hi + 0.04 * key - 0.15 * lo * (1.0 - sun) + (lamp.w > 0.0 ? 0.0 : 0.13 * smoothstep(0.55, 0.95, n.y) * (1.0 - mi));      // 最後の項: 日陰の床は、空の光で少し持ち上がる(足元が読めるように)
    // 影は黒でなく色で落とす。灰色の鋼は青紫へ、黄や銅の塗装は緑に濁らないよう赤茶へ。日の当たる面は金色へ寄せる
    float chroma = (1.0 - neutral) * clamp((tint.r - tint.b) / max(max(tint.r, tint.g), 0.001) * 1.35 - 0.25, 0.0, 1.0);
    vec3 warm = mix(mix(vec3(0.95, 0.98, 1.06), vec3(1.01, 0.95, 0.96), chroma), mix(vec3(1.0), vec3(1.07, 1.01, 0.91), mi), clamp((band - 0.56) / 0.38, 0.0, 1.0));
    // 空からの青い回り込みと、地面からの赤茶の照り返し
    vec3 amb = mix(mix(vec3(0.99, 0.95, 0.94), vec3(1.06, 0.94, 0.86), chroma), mix(vec3(0.97, 1.0, 1.045), vec3(0.98, 0.98, 1.02), chroma), clamp(n.y * 0.5 + 0.5, 0.0, 1.0));
    warm = mix(warm, mix(vec3(0.96, 0.98, 1.05), vec3(1.0), clamp((band - 0.56) / 0.38, 0.0, 1.0)), neutral); amb = mix(amb, vec3(1.0), neutral);
    float ao = COLOR.a;
    float occ = mix(0.35, 1.0, smoothstep(0.02, 0.82, ao));
    tint = mix(tint, mix(tint * 1.30 + 0.03, vec3(0.56, 0.54, 0.55), 0.22), edge_ * (0.35 + 0.65 * mi) * (0.4 + 0.6 * occ));
    float spend = 1.0;      // 彩度の配分。色は光の当たる所と灯りのそばだけに使い、広い面は無彩に近づけて休ませる
    vec3 c = tint * plate * band * amb * occ * mix(mix(vec3(0.94, 0.97, 1.08), vec3(1.06, 0.93, 0.92), chroma), vec3(1.0), occ) * warm;
    c *= 1.0 + 0.55 * lift * (0.35 + 0.65 * mi);
    c = mix(c, c * vec3(0.62, 0.44, 0.34), clamp(run, 0.0, 1.0) * mix(0.50, 0.30, chroma) * (1.0 - bare));                         // 錆の流れた跡
    c *= 1.0 - oil * vec3(0.10, 0.105, 0.10);                                                                      // 油じみ
    c += bare * hi * (0.10 + 0.16 * step(0.80, key)) * vec3(1.0, 0.97, 0.92) * step(0.2, metal.b);                 // こすれた鋼の照り
    if (lamp.w > 0.0) {               // 核に向いた面だけ、段のついた青い光を受ける
        vec3 ld = lamp.xyz - wp; float ll = length(ld); float nd = dot(n, ld / ll); float fa = clamp(1.0 - ll / 40.0, 0.0, 1.0); float live = clamp(lamp.w / 40.0, 0.0, 1.6);
        // 色の設計: 影は青紫、床と核の光は水色、壁の奥の炉は橙。黄や銅の塗装は、水色を浴びると緑に濁るので、色味の強い塗装ほど光の色を抜く
        float up_ = baked * smoothstep(8.5, 21.0, (mega_room * vec4(wp, 1.0)).y);
        vec3 paint = mix(mix(tint, vec3(0.27), 0.52) * mix(1.0, 0.74, chroma), tint, neutral) * plate * mix(0.45, 1.0, occ); vec2 fl = (neutral > 0.5 ? fl_v : floor_light(wp, n)) * live;
        c = c * dim * mix(mix(mix(vec3(0.62, 0.74, 1.06), vec3(0.62, 0.70, 0.82), baked * smoothstep(0.85, 0.95, n.y)), vec3(0.56, 0.47, 0.52), chroma) * mix(1.0, 0.50, up_), vec3(0.94, 0.96, 1.04), neutral);                  // 光の届かない所の、うっすら青い暗さ
        c += paint * mix(mix(vec3(0.40, 0.90, 1.02), vec3(1.02, 0.88, 0.62), chroma), vec3(0.78, 0.88, 0.92), neutral) * (fl.x * mix(1.55, 1.05, neutral) * mix(0.25, 1.0, core_sun) + fl.y * mix(1.05, 0.55, neutral));
        c += paint * mix(vec3(0.30, 0.78, 1.0), vec3(0.95, 0.85, 0.66), chroma) * live * fa * fa * mix(0.13, 0.20 + 0.20 * smoothstep(0.44, 0.52, nd), baked) * smoothstep(0.02, 0.10, nd);   // 頭上の核は、ごく弱く
        spend = mix(mix(0.24, 0.16, up_), 1.0, smoothstep(0.30, 1.05, fl.x * 1.15 + fl.y * 0.75 + max(glow_v.x * 1.25, glow_v.y * 0.9) * baked)); if (neutral > 0.5) spend = 1.0;
        if (baked > 0.5) c += paint * mix(vec3(1.0), tint * 1.6, 0.35) * live * (glow_v.x * vec3(3.10, 1.20, 0.28) + glow_v.y * vec3(0.34, 1.20, 1.45)) * (0.82 + 0.30 * beat);
        float rim = smoothstep(0.60, 0.72, 1.0 - abs(dot(normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz), normalize(-VERTEX)))); c += neutral * rim * mix(vec3(0.36, 0.17, 0.05), vec3(0.15, 0.27, 0.31), smoothstep(-0.15, 0.45, n.y)) * mix(0.4, 1.0, occ);      // 動く相手の縁だけは、必ず拾う
    }
    float red_ = 0.0;
    float al = min(alert.x, 1.0);
    if (al > 0.0 && lamp.w > 0.0) {      // 警報: 明るさは残して色だけを赤へ寄せ、回る灯りが壁をなめていく
        vec3 rp = (mega_room * vec4(wp, 1.0)).xyz; vec3 rn = mat3(mega_room) * n; vec2 o = vec2(0.0, rp.z > 14.6 ? 27.0 : 2.0); vec2 rd = rp.xz - o; float rl = max(length(rd), 0.3);
        float ray = pow(max(0.0, dot(rd / rl, vec2(cos(alert.y), sin(alert.y)))), 10.0) * smoothstep(-0.35, 0.35, -dot(normalize(vec3(rd.x, rn.y * 2.0, rd.y)), rn) + 0.25) * clamp(1.3 - rl / 16.0, 0.0, 1.0);
        float y = dot(c, vec3(0.30, 0.56, 0.14)); float dk = mix(0.60, 1.0, smoothstep(0.10, 0.55, y)); c = mix(c, y * dk * vec3(1.22, 0.74, 0.70) + vec3(0.010, 0.0, 0.0), al * mix(0.85, 0.40, neutral)); c += (tint * plate * 0.55 + 0.09) * vec3(1.45, 0.17, 0.10) * ray * al * (2.0 - max(alert.x, 1.0)) * occ * 1.5; red_ = al; spend = max(spend, 0.8);
    }
    if (lamp.w <= 0.0 && neutral < 0.5) spend = mix(1.0, mix(0.54, 0.94, mi), chroma) * mix(1.0, 0.80, smoothstep(30.0, 90.0, length(VERTEX)));      // 外の塗装: 日陰では色が抜け、日なたの面だけ黄色が立つ
    c = mix(vec3(dot(c, vec3(0.30, 0.56, 0.14))), c, spend);
    if (dust > 0.0) {                 // 低い所ほど、上を向いた面ほど、土がのる。段をつけて塗り分ける
        float d = clamp(1.0 - alt / 9.0, 0.0, 1.0); d = d * d * 0.62 + smoothstep(0.75, 0.95, n.y) * 0.06 * clamp(1.0 - alt / 30.0, 0.0, 1.0); d += (0.9 - grain) * 0.5 * d;
        c = mix(c, vec3(0.30, 0.215, 0.155) * band * occ, dust * clamp(d, 0.0, 0.62) * (1.0 - emit));
    }
    if (burn > 0.0) { float bk = clamp(burn * (0.55 + 0.75 * soot) + 0.35 * burn * (1.0 - occ), 0.0, 1.0); c = mix(c, c * vec3(0.30, 0.265, 0.255) + vec3(0.008), bk); }      // すすは、むらを付けて残す
    c = mix(c, vec3(1.0, 0.36, 0.05), heat);
    c = mix(c, vec3(1.0), flash);
    c *= mix(1.0, 0.32, emit * (1.0 - power));
    float glow = emit * (1.0 - burn) * power;
    vec3 hot = tint * 1.25 + vec3(0.10, 0.05, 0.0); if (ed.w > 0.0) hot = mix(tint * (tint.b > tint.r ? vec3(0.20, 0.34, 0.48) : vec3(0.62, 0.50, 0.45)), mix(hot, vec3(1.0, 0.93, 0.74), 0.55 * smoothstep(0.55, 0.95, lamp_)), smoothstep(0.0, 0.6, lamp_));      // 灯りは、枠・硝子・芯の順に明るい
    if (core > 0.0) { float f = dot(normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz), normalize(-VERTEX)) + 0.10 * n.y; hot = mix(vec3(0.02, 0.30, 0.50), vec3(0.05, 0.62, 0.85), smoothstep(0.30, 0.34, f)); hot = mix(hot, vec3(0.22, 0.92, 1.0), smoothstep(0.62, 0.66, f)); hot = mix(hot, vec3(0.80, 1.0, 1.0), smoothstep(0.90, 0.93, f)); }
    if (red_ > 0.0 && core <= 0.0) hot = mix(hot, dot(hot, vec3(0.30, 0.56, 0.14)) * vec3(1.55, 0.30, 0.20), red_ * 0.85);
    if (alert.x > 1.0) { c *= mix(1.0, 0.17, alert.x - 1.0); hot *= mix(1.0, 0.03, alert.x - 1.0); }      // 灯りが落ちた部屋
    c = mix(c, hot, glow);
    float away = length(VERTEX);
    float hz = clamp((away - haze_range.x) / (haze_range.y - haze_range.x), 0.0, 1.0);
    hz = (1.0 - (1.0 - hz) * (1.0 - hz)) * haze_max * (1.0 - 0.7 * glow);
    vec3 hc = haze_color; if (baked > 0.5) hc *= mix(vec3(0.95, 1.12, 1.08), vec3(0.95, 0.82, 1.02), smoothstep(8.0, 22.0, (mega_room * vec4(wp, 1.0)).y));      // 奥へ行くほど霞み、床の近くは青緑、天井は青紫に沈む
    ALBEDO = mix(c, hc, hz);
    }
}
