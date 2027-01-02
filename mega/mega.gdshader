shader_type spatial;
// 巨大重機の専用描画。1部品=1描画命令。
// 重さの決まり: 画素ごとの計算は、絵2枚と影と、色を混ぜるだけ。面の向き、高さ、距離、部屋の光で決まる色は、全部、頂点で済ませる(60fpsが出ているビットタラン戦と同じ考え方)。
// 溝、溶接、へこみの陰と、雨の筋は、絵に焼いてある(mega_skin.bin。作り方は SERA_knowledge の mega_machine_rebuild_20261230/tools/skin_tex.py)。画素ごとに向きを求め直さない。
// 使う場所ごとに、要らない計算を外した版を作る(mega_kit.gd の shade)。OUT=外の機体と雑魚 / ROOM=内部の部屋と臓器 / GUARD=ガーディアン / CORE=核
render_mode unshaded, cull_back, depth_draw_opaque;
#if defined(ROOM) || defined(CORE)
#define INSIDE
#endif
// 赤=色の明るさ(1.5倍まで。溝の陰と雨の筋も入っている) 緑=塗膜のはげやすさ(値が 1-√A を超える広さが、ちょうど A になる)。8枚目は赤=大きなむら 緑=雨だれと油じみ。3枚目(縞)と9枚目(文字)は、赤が柄
uniform mediump sampler2DArray skin : filter_linear_mipmap, repeat_enable;
uniform mediump vec3 haze_color : source_color = vec3(0.65,0.55,0.47);
uniform mediump vec2 haze_range = vec2(50.0, 260.0);
uniform mediump float haze_max = 0.50;
uniform mediump float burn = 0.0;      // 壊れた部品の焦げ
uniform mediump float counter_light = 0.0;
uniform mediump float heat = 0.0;      // 狙う場所の点灯
uniform mediump float flash = 0.0;     // 命中の白
uniform mediump float wear = 1.0;      // 使い込みの強さ。顔は控えめ
uniform mediump float power = 1.0;      // 光る所の点灯。0=眠っている
uniform mediump float relief = 1.0;    // 肌の凹凸の強さ。小さい相手は浅く
uniform mediump float solid = 0.0;        // 頭と首そのものは抜かない
#ifdef OUT
const mediump vec4 lamp = vec4(0.0); const mediump float dim = 1.0; const mediump float beat = 0.0; const mediump vec2 alert = vec2(0.0);
#else
uniform highp vec4 lamp = vec4(0.0);     // 内部だけ: 核の光(位置と届く距離)
uniform mediump float dim = 1.0;
uniform mediump float beat = 0.0;       // 核の鼓動(0..1)。光の管と照り返しが、核から外へ脈打つ
uniform highp vec2 alert = vec2(0.0);  // 核の部屋の警報。x: 赤さ(1を超えた分は、灯りの落ちた暗さ) y: 回る灯りの向き
#endif
#ifdef INSIDE
uniform mediump float baked = 0.0;      // 中の部品だけ: 光る所からの照り返しが頂点に焼いてある
#else
const mediump float baked = 0.0;
#endif
#ifdef OUT
uniform mediump float dust = 0.0;       // 足元の土ぼこり。外の重機だけ
#else
const mediump float dust = 0.0;
#endif
#ifdef CORE
uniform mediump float neutral = 0.0; uniform mediump float core = 0.0;       // 核。正面ほど白く、縁ほど深い青に、面ごとに段をつける
#elif defined(GUARD)
const mediump float neutral = 1.0; const mediump float core = 0.0;      // 1=灰色の塗装。影を赤茶に寄せず、灰色のまま落とす
#else
const mediump float neutral = 0.0; const mediump float core = 0.0;
#endif
// セラとカメラの間に入った所を網目で抜く。me は、カメラから見たセラの胸の位置
global uniform highp vec4 mega_me;
global uniform highp vec4 mega_face;    // 首の場面で、カメラと顔の間の甲板も抜く
global uniform highp mat4 mega_room;      // 画面の座標 → 重機の座標。床の明かりの場所を知るため
// 落ちる影(sun.gd)
global uniform bool mega_lighting;
global uniform highp mat4 mega_sun;
uniform mediump sampler2D mega_sun_tex : filter_nearest, repeat_disable, hint_default_white;
global uniform highp vec4 mega_sun_k;
global uniform highp vec3 mega_sun_d;
varying highp vec3 sq;            // 影の絵での位置と奥行き
varying mediump vec3 ca;          // 日陰の色(灯りの面では、灯りの色そのもの)
varying mediump vec3 cb;          // 日なたの色
varying mediump vec4 veil;        // かすみ、土、命中の白をまとめて重ねる。rgb=足す色 a=元の色の残り
varying mediump vec4 lt;          // x: 日の当たる向き y: 日陰の明るさ z: 照り w: 奥まりの陰
varying mediump vec3 worn;        // はげの広さ(下地, むらの分)と、汚れの濃さ
varying mediump float rain;       // 雨だれの出やすさ
varying flat mediump vec4 steel;  // 地金の色と、錆びやすさ
varying flat mediump vec4 kind;   // 絵の層、灯りか、その層の平均の明るさ、凹凸の強さ
#ifndef FULL
varying highp float hi_y;
#endif
#ifndef OUT
varying mediump vec3 pa;          // 部屋の光を受ける塗りの色
varying mediump vec3 pb;          // 頂点で決まる、足す光
varying mediump vec4 rl;          // x: 円の光 y: 線の光 z: 縁(ガーディアン)か、光る所の照り返し w: つやか、彩度の下限
varying highp vec3 rp;            // 重機の座標で見た位置
varying mediump vec3 rn;          // 重機の座標で見た向き
#endif
// 奥行きは赤緑青に5桁ずつ。暗い側は描画の変換で削れるので使わず、1段を5/255あけて、読む時に丸める
highp float sun_z(highp vec2 uv) { return dot(round(texture(mega_sun_tex, uv).rgb * 51.0 - 17.8), vec3(1024.0, 32.0, 1.0)); }
mediump float seen_by_sun(highp vec3 q) {      // 1=日なた 0=影。4点をなめらかに混ぜて、縁だけをぼかす
    mediump vec2 lim = abs(q.xy - 0.5); if (max(lim.x, lim.y) > 0.496) return 1.0;
    highp float e = mega_sun_k.z; highp vec2 g = q.xy / e - 0.5; highp vec2 b = floor(g); mediump vec2 f = g - b; highp vec2 o = (b + 0.5) * e;
    mediump vec4 s = step(vec4(q.z * 32767.0), vec4(sun_z(o), sun_z(o + vec2(e, 0.0)), sun_z(o + vec2(0.0, e)), sun_z(o + vec2(e, e))));
    mediump vec2 m = mix(s.xz, s.yw, f.x); mediump float t = clamp(mix(m.x, m.y, f.y) * 1.2 - 0.1, 0.0, 1.0); return t * t * (3.0 - 2.0 * t);
}
#ifndef OUT
// 室内の床の明かり。核の真下の光る円と、床を走る光の線。いちばん近い光る所からの、向きと距離で照らす
const vec3 PIT = vec3(0.0, 2.0, 2.45); const float ROOM_Z = -12.6; const float KEEL_Z = -30.6; const vec3 HEART = vec3(0.0, 27.0, 2.55);
highp float seg(highp vec2 p, highp vec2 a, highp vec2 b, inout highp vec2 near, highp float best) { highp vec2 e = b - a; highp vec2 q = a + e * clamp(dot(p - a, e) / dot(e, e), 0.0, 1.0); highp float d = dot(p - q, p - q); if (d < best) { near = q; return d; } return best; }
mediump vec2 floor_light(highp vec3 p, mediump vec3 m) {      // p, m: 重機の座標での位置と向き。返す値 x: 円の光 y: 線の光
    mediump vec2 out_ = vec2(0.0);
    highp vec3 pit = p.z > 13.4 ? HEART : PIT; highp vec2 g = p.xz - pit.xy; highp float gl = length(g);
    highp vec2 a = vec2(abs(p.x), p.z); highp vec2 s = a; highp float b = 99.0 * 99.0;
    if (p.z > 13.4) b = seg(a, vec2(2.03, 14.7), vec2(2.03, 21.5), s, b); else if (p.z > ROOM_Z - 1.0) { b = seg(a, vec2(2.05, ROOM_Z), vec2(6.4, -2.2), s, b); b = seg(a, vec2(6.4, -2.2), vec2(6.4, 6.2), s, b); b = seg(a, vec2(6.4, 6.2), vec2(2.3, 10.4), s, b); } else b = seg(a, vec2(2.05, KEEL_Z), vec2(2.05, ROOM_Z), s, b);
    b = sqrt(b);
    mediump float e = max(0.0, gl - pit.z);
    // 平らな床では光源までの距離だけで色が決まる。壁用の法線と明暗の段階は混ざらない。
    mediump vec2 glow_floor = vec2(0.62 * exp(-e / 1.6) + 0.10 * exp(-e / 6.0),
                                   0.46 * exp(-b / 0.55) + 0.10 * exp(-b / 2.2));
    mediump float flat_ = smoothstep(0.85, 0.95, m.y) * (1.0 - smoothstep(5.3, 5.6, p.y));      // 床そのもの: 光る所のまわりが、段をつけて明るむ
    if (flat_ >= 1.0 && p.y <= 5.3) { return glow_floor; }
    highp vec2 q = pit.xy + g * min(1.0, pit.z * 0.8 / max(gl, 0.01)); highp vec3 l = vec3(q.x, 5.0, q.y) - p; mediump float d = length(l); mediump float nd = dot(m, l) / max(d, 0.01);
    mediump float fa = 1.0 / (1.0 + d * d / mix(22.0, 62.0, step(5.6, p.y) * baked)); mediump float cel = 0.30 * smoothstep(-0.30, -0.22, nd) + 0.42 * smoothstep(0.10, 0.18, nd) + 0.40 * smoothstep(0.52, 0.60, nd);
    out_.x = mix(fa * cel, glow_floor.x, flat_);
    mediump vec3 mm = vec3(p.x < 0.0 ? -m.x : m.x, m.yz);
    l = vec3(s.x, 5.0, s.y) - vec3(a.x, p.y, a.y); d = length(l); nd = dot(mm, l) / max(d, 0.01); fa = 1.0 / (1.0 + d * d / mix(3.2, 6.5, baked));
    out_.y = mix(fa * (0.22 * smoothstep(-0.30, -0.22, nd) + 0.40 * smoothstep(0.10, 0.18, nd) + 0.38 * smoothstep(0.55, 0.62, nd)), glow_floor.y, flat_);
    if (p.z < -29.0 && p.y > 5.6) {      // 縦穴: 壁を下へ走る光の管が、足場の縁を照らす
        l = vec3(6.6, clamp(p.y, 6.2, 22.0), -33.8) - vec3(a.x, p.y, a.y); d = length(l); nd = dot(mm, l) / max(d, 0.01);
        out_.y = max(out_.y, (0.30 + 0.45 * smoothstep(-0.05, 0.05, nd) + 0.35 * smoothstep(0.5, 0.6, nd) + 0.25 * smoothstep(0.85, 0.95, m.y)) / (1.0 + d * d / 26.0));
    }
    return out_;
}
#endif
vec3 shaded(vec3 tint, float chroma, float up, float mi, float bt) {      // 影は黒でなく色で落とす。灰色の鋼は青紫へ、黄や銅の塗装は赤茶へ。日の当たる面は金色へ寄せる
    if (neutral > 0.5) return tint * mix(vec3(0.96, 0.98, 1.05), vec3(1.0), bt);
    return tint * mix(mix(vec3(0.95, 0.98, 1.06), vec3(1.01, 0.95, 0.96), chroma), mix(vec3(1.0), vec3(1.07, 1.01, 0.91), mi), bt) * mix(mix(vec3(0.99, 0.95, 0.94), vec3(1.06, 0.94, 0.86), chroma), mix(vec3(0.97, 1.0, 1.045), vec3(0.98, 0.98, 1.02), chroma), up);
}
void vertex() {
    vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL); vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 mp = (mega_room * vec4(wp, 1.0)).xyz; vec3 away3 = wp - CAMERA_POSITION_WORLD; float away = length(away3); vec3 eye = away3 / away;
#ifndef FULL
    hi_y = wp.y;
#endif
    float layer = floor(UV2.x * 8.0); float emit = step(0.6, UV2.y); int lay = int(layer + 0.5); kind = vec4(layer, emit, lay == 1 ? 0.64 : lay == 2 ? 0.74 : lay == 4 ? 0.57 : lay == 6 ? 0.71 : lay == 5 ? 0.865 : 0.84, baked > 0.5 ? 0.55 : lamp.w > 0.0 ? 0.70 : relief); vec3 tint = COLOR.rgb; float ao = COLOR.a; float dark = dot(tint, vec3(0.333));
    vec3 sd = mega_sun_d; if (lamp.w > 0.0) sd = vec3(-0.426162, 0.615568, 0.662919);
    float key = dot(n, sd); float kd = dot(n, mega_sun_d); sq = (mega_sun * vec4(wp + n * (mega_sun_k.y * (1.2 + 1.6 * clamp(1.0 - kd, 0.0, 1.0))) + mega_sun_d * mega_sun_k.y * 0.8, 1.0)).xyz;
    float occ = mix(0.35, 1.0, smoothstep(0.02, 0.82, ao)); float wall = 1.0 - smoothstep(0.45, 0.75, abs(n.y)); worn = vec3(0.0); rain = 0.0; steel = vec4(0.150, 0.138, 0.134, 0.8);
#ifndef GUARD
    if (wear > 0.0 && neutral < 0.5 && emit < 0.5 && lay != 7) {      // 使い込みの出やすさ: 層と、低さと、面取りの縁かどうかで決まる
        float rim_ = lay == 5 && tint.b < 0.60 && baked < 0.5 ? smoothstep(0.21, 0.31, dark) : 0.0; float low = dust * clamp(1.0 - mp.y / 7.0, 0.0, 1.0); float seen = clamp(1.4 - away * 0.032, 0.0, 1.0);
        if (lay == 2) worn.xy = vec2(0.002, 0.016); else if (lay == 4) worn.xy = vec2(0.006, 0.060); else if (lay == 5) worn.xy = vec2(0.002 + 0.03 * low + 0.04 * rim_, 0.030 + 0.32 * rim_); else if (lay == 6) worn.xy = vec2(0.003, 0.026); else worn.xy = vec2(0.0010, 0.0060 + 0.03 * low);
        worn.xy *= wear * seen * seen; steel.rgb = lay == 1 || lay == 5 && dark < 0.30 ? vec3(0.30, 0.295, 0.30) : lay == 6 ? vec3(0.31, 0.305, 0.31) : lay == 2 ? vec3(0.42, 0.41, 0.42) : steel.rgb; steel.rgb = mix(steel.rgb, vec3(0.37, 0.365, 0.36), rim_);
        steel.a = (lay == 2 || lay == 6 ? 0.20 : lay == 5 ? 0.45 : 0.80) * (1.0 - 0.85 * rim_);
        if (lay == 0) { worn.z = 0.80 * (1.0 - smoothstep(0.35, 0.95, ao)); rain = 0.62 * wall; } else if (lay == 6 || lay == 5 && dark < 0.14 || lay == 1) worn.z = 0.95 * (1.0 - smoothstep(0.45, 0.95, ao)); if (lay != 0) rain = (lay == 5 ? 0.12 : 0.30) * wall;
        if (dust > 0.0 && lay != 2) tint = mix(tint, vec3(0.150, 0.112, 0.082), dust * 0.62 * (1.0 - smoothstep(1.3, 4.6, mp.y)));      // 足元の泥はね
        if (lay == 6) { float open_ = smoothstep(0.45, 0.95, ao); tint = mix(tint, vec3(0.36, 0.35, 0.345), 0.28 * open_); worn.x += 0.05 * open_ * wear; }      // 地面と擦れる鋼は、磨かれて光る
    }
#endif
    float chroma = neutral > 0.5 ? 0.0 : clamp((tint.r - tint.b) / max(max(tint.r, tint.g), 0.001) * 1.35 - 0.25, 0.0, 1.0); float up = clamp(n.y * 0.5 + 0.5, 0.0, 1.0); vec3 deep_ = mix(mix(vec3(0.94, 0.97, 1.08), vec3(1.06, 0.93, 0.92), chroma), vec3(1.0), occ) * occ;
    vec3 t0 = tint; vec3 t1 = tint;
#ifdef GUARD
    float edge_ = (0.30 + 0.70 * smoothstep(0.10, 0.32, dark)) * (1.0 - emit) * (0.4 + 0.6 * occ); vec3 more = tint * 0.014 + vec3(0.1466, 0.1422, 0.1444); t0 += more * edge_ * 0.35; t1 += more * edge_;      // 今の形で見慣れた明るさの灰色。黒い関節と隙間だけは、原画のように深く残す
#endif
    ca = shaded(t0, chroma, up, 0.0, 0.12) * deep_; cb = shaded(t1, chroma, up, 1.0, 1.0) * deep_;
    float lift = lamp.w <= 0.0 ? 0.13 * smoothstep(0.55, 0.95, n.y) : 0.0; cb *= 0.96 / (0.96 + lift);
    lt = vec4(key, 0.58 + 0.04 * key + lift, dot(reflect(eye, n), sd), occ);
    if (neutral < 0.5 && lamp.w <= 0.0) { float far = mix(1.0, 0.80, smoothstep(30.0, 90.0, away)); ca = mix(vec3(dot(ca, vec3(0.30, 0.56, 0.14))), ca, mix(1.0, 0.54, chroma) * far); cb = mix(vec3(dot(cb, vec3(0.30, 0.56, 0.14))), cb, mix(1.0, 0.94, chroma) * far); }      // 彩度の配分。色は光の当たる所と灯りのそばだけに使う
    if (dust > 0.0) {      // 低い所ほど、上を向いた面ほど、土がのる
        float d = clamp(1.0 - mp.y / 9.0, 0.0, 1.0); d = d * d * 0.65 + smoothstep(0.75, 0.95, n.y) * 0.06 * clamp(1.0 - mp.y / 30.0, 0.0, 1.0); d = dust * clamp(d, 0.0, 0.62) * (1.0 - emit); vec3 e = vec3(0.30, 0.215, 0.155) * occ; ca = mix(ca, e, d); cb = mix(cb, e, d); worn.xy *= 1.0 - d;
    }
#ifndef OUT
    pa = vec3(0.0); pb = vec3(0.0); rl = vec4(0.0); rp = mp; rn = mat3(mega_room) * n;
    if (mega_lighting && lamp.w > 0.0) {      // 核に向いた面だけ、段のついた青い光を受ける
        vec2 g = vec2(0.0); if (baked > 0.5) g = vec2(UV2.y * 2.04 * (1.0 - emit), clamp((fract(UV2.x * 8.0) - 0.04) / 0.92, 0.0, 1.0) * (1.0 - emit));
        vec3 ld = lamp.xyz - wp; float ll = length(ld); float nd = dot(n, ld / ll); float fa = clamp(1.0 - ll / 40.0, 0.0, 1.0); float live = clamp(lamp.w / 40.0, 0.0, 1.6);
        rl.xy = floor_light(mp, rn) * live;
        if (neutral > 0.5) {
            ca *= dim * vec3(0.94, 0.96, 1.04); cb *= dim * vec3(0.94, 0.96, 1.04); pa = tint * mix(0.45, 1.0, occ);
            pb = pa * vec3(0.30, 0.78, 1.0) * live * fa * fa * 0.13 * smoothstep(0.02, 0.10, nd); pa *= vec3(0.78, 0.88, 0.92);
        } else {
            float up_ = baked * smoothstep(8.5, 21.0, mp.y); vec3 paint = mix(tint, vec3(0.27), 0.52) * mix(1.0, 0.74, chroma) * mix(0.45, 1.0, occ);
            vec3 k = dim * mix(mix(vec3(0.62, 0.74, 1.06), vec3(0.62, 0.70, 0.82), baked * smoothstep(0.85, 0.95, n.y)), vec3(0.56, 0.47, 0.52), chroma) * mix(1.0, 0.50, up_); ca *= k; cb *= k;                  // 光の届かない所の、うっすら青い暗さ
            pa = paint * mix(vec3(0.40, 0.90, 1.02), vec3(1.02, 0.88, 0.62), chroma); pb = paint * mix(vec3(0.30, 0.78, 1.0), vec3(0.95, 0.85, 0.66), chroma) * (live * fa * fa * mix(0.13, 0.20 + 0.20 * smoothstep(0.44, 0.52, nd), baked) * smoothstep(0.02, 0.10, nd));
            if (baked > 0.5) pb += paint * mix(vec3(1.0), tint * 1.6, 0.35) * (g.x * vec3(3.10, 1.20, 0.28) + g.y * vec3(0.34, 1.20, 1.45)) * (live * (0.82 + 0.30 * beat));
            rl.z = max(g.x * 1.25, g.y * 0.9) * baked; rl.w = mix(0.24, 0.16, up_);
        }
    }
#ifdef GUARD
    vec3 rf = reflect(eye, n); rl.z = 1.0 - abs(dot(n, eye)); rl.w = rf.y + 0.22 * rf.x;
#endif
#endif
    // 屋外は日陰に空の青、稜線に砂ぼこり越しの夕光。影の判定は同じ深度画像を使う。
#ifdef OUT
    if (mega_lighting) {
        float grazing = 1.0 - clamp(abs(dot(eye, n)), 0.0, 1.0);
        float dusk = grazing * grazing * smoothstep(-0.25, 0.64, n.y - 0.38 * n.x - 0.88 * n.z);
        ca = ca * vec3(0.82, 0.91, 1.04) + vec3(0.13, 0.099, 0.060) * dusk * occ;
        cb = cb * vec3(1.08, 1.0, 0.90) + vec3(0.095, 0.078, 0.061) * dusk * occ;
    }
#else
    // 核の二拍と停電に追従。警報中は反射を弱め、既存の赤い回転灯と狙いの合図を優先する。
    if (mega_lighting && lamp.w > 0.0 && emit < 0.5) {
        float response = clamp(lamp.w * 0.025, 0.0, 1.0) * (1.0 - smoothstep(0.0, 1.0, alert.x));
#ifdef GUARD
        float rail = smoothstep(0.06, 0.76, rl.z) * smoothstep(-0.45, 0.56, rn.y);
        pb += vec3(0.025, 0.078, 0.104) * (rail * occ * response);
#else
        float pulse = response * (0.19 + 0.81 * beat);
        pa *= vec3(0.93, 0.99, 1.07);
        pb += vec3(0.035, 0.112, 0.146) * (pulse * occ * min(1.0, rl.x + rl.z));
#endif
    }
#endif
    float hz = 1.0 - clamp((away - haze_range.x) / (haze_range.y - haze_range.x), 0.0, 1.0); hz = (1.0 - hz * hz) * haze_max * (1.0 - 0.7 * emit * (1.0 - burn) * power); vec3 hc = haze_color;
#ifndef OUT
    if (baked > 0.5) hc *= mix(vec3(0.95, 1.12, 1.08), vec3(0.95, 0.82, 1.02), smoothstep(8.0, 22.0, mp.y));      // 奥へ行くほど霞み、床の近くは青緑、天井は青紫に沈む
#endif
    float orange = max(heat, 0.32 * counter_light);
    veil = vec4(0.0, 0.0, 0.0, 1.0); veil.rgb = mix(veil.rgb, vec3(1.0, 0.36, 0.05), orange); veil.rgb = mix(veil.rgb, vec3(1.0), flash); veil.a = (1.0 - orange) * (1.0 - flash); if (emit < 0.5) { veil.rgb = mix(veil.rgb, hc, hz); veil.a *= 1.0 - hz; } else { ca = tint; cb = hc; worn.z = hz; }
}
mediump float net(highp vec2 at) {      // 網目の順番(4×4)
    int qx = int(at.x) & 3; int qy = int(at.y) & 3; int qz = qx ^ qy; return (float(((qz & 1) << 3) | ((qy & 1) << 2) | (qz & 2) | ((qy & 2) >> 1)) + 0.5) / 16.0;
}
void fragment() {
#ifndef FULL
    highp float away = length(VERTEX);
    if (mega_me.w > 0.5 && solid < 1.5 && hi_y > 0.3) {      // solid=2: 自機の前でも抜かない(作業ロボ)
        highp float t = clamp(dot(VERTEX, mega_me.xyz) / dot(mega_me.xyz, mega_me.xyz), 0.0, 1.0); mediump float a = smoothstep(1.2, 3.4, away);
        if (t < 0.88) { mediump float r = 1.0 + 0.75 * t; a = min(a, smoothstep(r, r * 1.5, length(VERTEX - mega_me.xyz * t))); }
        if (mega_face.w > 0.5 && solid < 0.5) {
            highp float u = clamp(dot(VERTEX, mega_face.xyz) / dot(mega_face.xyz, mega_face.xyz), 0.0, 1.0);
            if (u < 0.92) { mediump float q = 1.6 + 2.8 * u; a = min(a, smoothstep(q, q * 1.3, length(VERTEX - mega_face.xyz * u))); }
        }
        if (a < 1.0) { if (a < net(FRAGCOORD.xy)) discard; }
    }
    if (solid > 1.5 && away < 5.0) { if (smoothstep(2.4, 5.0, away) < net(FRAGCOORD.xy)) discard; }      // 作業ロボは、カメラのすぐ前に来た時だけ網目で透ける
#endif
    mediump vec3 c;
    if (kind.y > 0.5) {      // 灯り。数が少ないので、奥行きのある硝子まで画素ごとに描く
        mediump vec3 tint = ca; mediump vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL); highp vec3 wp = mat3(INV_VIEW_MATRIX) * VERTEX; highp float away_ = length(wp); mediump vec3 eye = wp / away_; mediump float px_ = away_ * 0.0016; mediump float lamp_ = 1.0; mediump float red_ = min(alert.x, 1.0);
        bool lens_ = UV.y > 50.0; mediump vec2 gu = vec2(UV.x, UV.y < 70.0 ? UV.y - 60.0 : UV.y - 80.0); bool glass_ = lens_ && UV.y < 90.0; if (glass_) lamp_ = 1.0 - (UV.y < 70.0 ? length(gu) : max(abs(gu.x), abs(gu.y))); else if (lens_) lamp_ = smoothstep(0.08, 0.50, UV.x);      // 灯りは、縁からの近さを絵の座標に持つ
        mediump float glow = (1.0 - burn) * power; c = tint * lt.w * (0.62 + 0.30 * smoothstep(0.06, 0.14, lt.x)) * mix(1.0, 0.32, 1.0 - power) * (1.0 - 0.7 * burn);
        mediump vec3 hot = tint * 1.25 + vec3(0.10, 0.05, 0.0); if (lens_) hot = mix(tint * (tint.b > tint.r ? vec3(0.20, 0.34, 0.48) : vec3(0.62, 0.50, 0.45)), mix(hot, vec3(1.0, 0.93, 0.74), 0.55 * smoothstep(0.55, 0.95, lamp_)), smoothstep(0.0, 0.6, lamp_));      // 灯りは、枠・硝子・芯の順に明るい
        highp vec3 gX = dFdx(wp); highp vec3 gY = dFdy(wp); mediump float front = max(0.30, -dot(n, eye)); mediump vec3 slip = (eye + n * -dot(n, eye)) / front;      // 奥の物は、見る向きの分だけ表面をすべって見える
        highp float ga = dot(gX, gX); highp float gb = dot(gX, gY); highp float gc = dot(gY, gY); highp float gd = max(ga * gc - gb * gb, 1e-12);
        if (glass_) {      // 暗く透ける硝子の奥で、灯りが光る。UV は硝子の中心からの座標(-1〜1)。作り方は SERA_knowledge の mega_machine_rebuild_20261230/tools/glass.py
            mediump float e0 = lamp_; highp vec2 a2 = vec2(dFdx(UV.x), dFdy(UV.x)); highp vec2 b2 = vec2(dFdx(UV.y), dFdy(UV.y));
            highp vec3 gA = (gX * (gc * a2.x - gb * a2.y) + gY * (ga * a2.y - gb * a2.x)) / gd; highp vec3 gB = (gX * (gc * b2.x - gb * b2.y) + gY * (ga * b2.y - gb * b2.x)) / gd; highp float la = max(length(gA), 1e-3); highp float lb = max(length(gB), 1e-3); highp float lm = max(la, lb);
            // 遠くで既に単色へ混ざり切る灯りは反射板の溝・奥行きを計算しない。
            if (lm * px_ >= 0.55) {
                hot = tint * 0.95 + vec3(0.06, 0.03, 0.0);
            } else {
                mediump vec3 rf = reflect(eye, n); mediump float sky = smoothstep(0.24, 0.28, rf.y + 0.25 * rf.x) * (1.0 - smoothstep(0.44, 0.48, rf.y + 0.25 * rf.x)) + 0.6 * smoothstep(0.55, 0.58, rf.y + 0.25 * rf.x) * (1.0 - smoothstep(0.63, 0.66, rf.y + 0.25 * rf.x));      // 硝子の表の細い映り込み。見る向きで動く
                mediump vec2 q2 = gu + vec2(dot(gA, slip), dot(gB, slip)) * (0.42 / lm);      // 奥の灯りは、硝子の半分ほど奥にある
                mediump float deep; if (UV.y < 70.0) deep = 1.0 - length(q2); else { mediump vec2 w2 = (1.0 - abs(q2)) * vec2(lm / la, lm / lb); deep = min(w2.x, w2.y); mediump vec2 w0 = (1.0 - abs(gu)) * vec2(lm / la, lm / lb); e0 = min(w0.x, w0.y); }
                mediump float fin_ = 0.88 + 0.12 * step(0.0, sin(q2.x * lm / la * 14.0));      // 奥の反射板の、縦のみぞ
                mediump vec3 in_ = tint * (0.07 + 0.42 * smoothstep(-0.20, 0.50, deep) * fin_); in_ = mix(in_, tint * 1.20 + vec3(0.08, 0.04, 0.0), smoothstep(0.44, 0.50, deep)); in_ = mix(in_, vec3(1.0, 0.96, 0.84), 0.80 * smoothstep(0.66, 0.74, deep));
                in_ *= 0.30 + 0.70 * smoothstep(0.03, 0.12, e0); in_ += vec3(0.42, 0.46, 0.50) * sky * 0.40 * smoothstep(0.04, 0.09, e0); hot = mix(in_, tint * 0.95 + vec3(0.06, 0.03, 0.0), smoothstep(0.20, 0.55, lm * px_));      // 小さく見える時は、ならした色でちらつかせない
            }
        }
#ifdef GUARD
        if (lens_ && UV.y > 110.0) {      // 兜のバイザー: 暗く透ける硝子の奥で、1枚の灯りが光る。UV は左右の角度と上下(-1〜1、120 を足した値)。作り方は SERA_knowledge の mega_machine_rebuild_20261230/tools/glass.py
            mediump vec2 v0 = vec2(UV.x, UV.y - 120.0); mediump float turn_ = eye.x * n.z - eye.z * n.x;      // turn_ は、面を横からのぞく向き。映り込みがこれですべる
            // 目は作らない(本人の指示)。硝子の奥の1枚の灯りが、面いっぱいに光る。縁だけが沈み、奥の真ん中の帯がいちばん明るい。帯は、見上げると上へ、見下ろすと下へずれる
            mediump float ends_ = 1.0 - smoothstep(0.30, 1.04, abs(v0.x)); mediump float dy_ = v0.y - 0.10 + 0.45 * eye.y; mediump float mid_ = exp(-dy_ * dy_ * 1.5);
            hot = mix(vec3(0.70, 0.150, 0.012), vec3(1.0, 0.46, 0.060), smoothstep(0.08, 0.62, mid_)); hot = mix(hot, vec3(1.0, 0.78, 0.40), smoothstep(0.62, 1.0, mid_) * (0.35 + 0.65 * ends_));
            mediump float rim_ = smoothstep(0.0, 0.20, 1.0 - abs(v0.y)); hot *= (0.30 + 0.70 * rim_) * (0.50 + 0.50 * ends_); mediump float sl = v0.x + 0.22 * v0.y - 1.1 * turn_;
            mediump float gl = (smoothstep(-0.52, -0.47, sl) * (1.0 - smoothstep(-0.34, -0.29, sl)) + 0.6 * smoothstep(-0.25, -0.22, sl) * (1.0 - smoothstep(-0.18, -0.15, sl))) * smoothstep(-0.55, 0.9, v0.y) + 0.35 * (1.0 - rim_); hot += vec3(0.30, 0.34, 0.38) * gl * 0.40; c = vec3(0.026, 0.020, 0.020) + vec3(0.30, 0.34, 0.38) * gl;      // 消えている時も、映り込みのある暗い硝子
        }
#endif
        if (core > 0.0) { mediump float f = -dot(n, eye) + 0.10 * n.y; hot = mix(vec3(0.02, 0.30, 0.50), vec3(0.05, 0.62, 0.85), smoothstep(0.30, 0.34, f)); hot = mix(hot, vec3(0.22, 0.92, 1.0), smoothstep(0.62, 0.66, f)); hot = mix(hot, vec3(0.80, 1.0, 1.0), smoothstep(0.90, 0.93, f)); }
#ifndef OUT
        if (red_ > 0.0 && core <= 0.0) hot = mix(hot, dot(hot, vec3(0.30, 0.56, 0.14)) * vec3(1.55, 0.30, 0.20), red_ * 0.85);
        if (alert.x > 1.0) hot *= mix(1.0, 0.03, alert.x - 1.0);
#endif
        if (alert.x > 1.0) c *= mix(1.0, 0.17, alert.x - 1.0);
        if (alert.x > 1.0) c *= mix(1.0, 0.17, alert.x - 1.0);
        c = mix(c, hot, glow); c = c * veil.a + veil.rgb; ALBEDO = mix(c, cb, worn.z);
    } else {
        mediump vec2 s = texture(skin, vec3(UV, kind.x)).rg;
        mediump vec2 w = vec2(0.0);
#ifdef GUARD
        // ガーディアンの2枚目は焦げにだけ使う。
        if (burn > 0.0) {
#endif
            w = texture(skin, vec3(UV * vec2(0.13, 0.16) + vec2(0.31, 0.57) * kind.x, 8.0)).rg;      // 大きなむらと、離れても読める雨だれ
#ifdef GUARD
        }
        mediump vec3 st = clamp(lt.x * vec3(4.5, 4.5, 6.0) + vec3(1.85, 0.05, -3.04), 0.0, 1.0);      // 明暗の境は、曲面の装甲が粗い三角でまだらに見えないよう幅を持たせる
#else
        mediump vec3 st = clamp(lt.x * vec3(12.5, 12.5, 16.666667) + vec3(4.25, -0.75, -9.333333), 0.0, 1.0);
#endif
        st = st * st * (3.0 - 2.0 * st);      // 影・日なた・いちばん明るい所の3段
        mediump float sun = 1.0;
#ifdef OUT
        if (st.x > 0.0) {      // 日に背を向けた面は、影の絵を読んでも何も変わらない。日の向きと面が並ぶ所は、面の向きだけでなめらかに影へ入れる
            mediump float t = clamp(lt.x * 12.5 - 0.625, 0.0, 1.0); if (t > 0.0 && mega_sun_k.x > 0.0) t = min(t, seen_by_sun(sq)); sun = 1.0 - mega_sun_k.x * (1.0 - t);
        }
#else
        mediump vec2 fl = rl.xy; mediump float cs = 1.0;
        if (lamp.w <= 0.0) { if (mega_sun_k.x > 0.0 && st.x > 0.0) sun = 1.0 - mega_sun_k.x * (1.0 - seen_by_sun(sq)); }
        else {
#ifndef GUARD
            if (mega_lighting && rn.y > 0.85 && rp.y < 5.6) fl = floor_light(rp, vec3(0.0, 1.0, 0.0)) * clamp(lamp.w / 40.0, 0.0, 1.6);      // 床に落ちる光の形だけは、画素ごと
#endif
            if (mega_sun_k.x > 0.0 && fl.x > 0.02) cs = 1.0 - mega_sun_k.x * (1.0 - seen_by_sun(sq));      // 内部では、核の光だけがさえぎられる
        }
#endif
        mediump float mi = st.y * sun; mediump float hi = st.z * sun; mediump float band = lt.y + st.x * (0.14 - 0.15 * (1.0 - sun)) + 0.24 * (mi + hi);
        mediump float r = s.r * 1.5; mediump vec3 stripe = vec3(1.0); mediump float gz_ = 0.0;
#ifdef GUARD
        r = (r - kind.z) * mix(0.36, 0.09, smoothstep(0.55, 0.85, cb.g)); gz_ = r; r += 0.85;      // 小さい相手なので、肌は細かく浅い
#else
        if (kind.x > 2.5 && kind.x < 3.5) { stripe = mix(vec3(0.020, 0.018, 0.016), vec3(0.86, 0.52, 0.045), s.r); r = 1.0; } else r = kind.z + (r - kind.z) * (kind.w + 0.55 * mi * kind.w);      // 日なたでは、溝の陰が濃い
#endif
        c = mix(ca, cb, mi) * stripe * (band * r);
#ifndef GUARD
#ifndef FULL
        if (kind.x > 8.5) { if (s.r < 0.5) discard; c = ca * band * 0.92; }      // 吹き付けた文字
#endif
        mediump float grime = worn.z * (0.30 + 0.90 * w.r * w.r) + rain * w.g; c *= (0.93 + 0.14 * w.r) * (1.0 - clamp(grime, 0.0, 0.9) * vec3(0.58, 0.66, 0.72));
        mediump float d = s.g - 1.0 + sqrt(worn.x + worn.y * w.r * w.r * w.r); mediump float iw = 0.55 / max(fwidth(s.g), 0.014);      // 使い込み: 塗装 → 下塗りの輪 → 地金と錆
        mediump vec2 b = clamp(vec2(d, d + 0.045) * iw + 0.5, 0.0, 1.0) * step(1e-5, worn.x); mediump vec3 metal = mix(steel.rgb, vec3(0.150, 0.070, 0.036), steel.a * clamp(d * 9.0 - 0.45, 0.0, 1.0));
        c = mix(c * (1.0 - (b.y - b.x) * vec3(0.40, 0.448, 0.464)), metal * (band * lt.w) + hi * lt.w * 0.12, b.x);
#endif
        
#ifndef GUARD
        gz_ = r - kind.z;
#endif
        mediump float gs = clamp(lt.z + gz_ * 0.8, 0.0, 1.0); gs *= gs; gs *= gs; c += (cb * 0.30 + 0.05) * (gs * gs * mi * lt.w * 0.55);      // 鋼の鈍い照り。肌の凹凸で割れて、厚い鉄に見える
#ifndef OUT
        if (lamp.w > 0.0) {
            if (mega_lighting) {
                mediump float cx = fl.x * mix(0.25, 1.0, cs);
#ifdef GUARD
                c += (pa * (cx * 1.05 + fl.y * 0.55) + pb) * r; c += smoothstep(0.60, 0.72, rl.z) * mix(vec3(0.36, 0.17, 0.05), vec3(0.15, 0.27, 0.31), smoothstep(-0.15, 0.45, rn.y)) * mix(0.4, 1.0, lt.w);      // 動く相手の縁だけは、必ず拾う
#else
                c += (pa * (cx * 1.55 + fl.y * 1.05) + pb) * r; mediump float spend = mix(rl.w, 1.0, smoothstep(0.30, 1.05, fl.x * 1.15 + fl.y * 0.75 + rl.z)); if (alert.x > 0.0) spend = max(spend, 0.8); c = mix(vec3(dot(c, vec3(0.30, 0.56, 0.14))), c, spend);
#endif
            }
            if (alert.x > 0.0) {      // 警報: 明るさは残して色だけを赤へ寄せ、回る灯りが壁をなめていく
                mediump float al = min(alert.x, 1.0); highp vec2 rd = rp.xz - vec2(0.0, rp.z > 14.6 ? 27.0 : 2.0); mediump float rll = max(length(rd), 0.3);
                mediump float r2 = max(0.0, dot(rd / rll, vec2(cos(alert.y), sin(alert.y)))); r2 *= r2; mediump float r4 = r2 * r2; mediump float ray = r4 * r4 * r2 * smoothstep(-0.35, 0.35, 0.25 - dot(normalize(vec3(rd.x, rn.y * 2.0, rd.y)), rn)) * clamp(1.3 - rll / 16.0, 0.0, 1.0);
                mediump float y = dot(c, vec3(0.30, 0.56, 0.14)); mediump float dk = mix(0.60, 1.0, smoothstep(0.10, 0.55, y)); c = mix(c, y * dk * vec3(1.22, 0.74, 0.70) + vec3(0.010, 0.0, 0.0), al * mix(0.85, 0.40, neutral)); c += (ca * r * 0.55 + 0.09) * vec3(1.45, 0.17, 0.10) * (ray * al * (2.0 - max(alert.x, 1.0)) * lt.w * 1.5);
                if (alert.x > 1.0) c *= mix(1.0, 0.17, alert.x - 1.0);      // 灯りが落ちた部屋
            }
        }
#endif
#ifdef GUARD
        if (mega_lighting) {
            c += (cb * 0.36 + 0.012) * vec3(0.92, 0.98, 1.06) * (smoothstep(0.66, 0.94, rl.w) * r) * clamp(1.15 - 1.1 * c, 0.10, 1.0);      // 装甲のつや。天井の灯りの映り込みを、見る向きで動かす
        }
#endif
        if (burn > 0.0) c = mix(c, c * vec3(0.30, 0.265, 0.255) + vec3(0.008), clamp(burn * (0.55 + 0.75 * w.r) + 0.35 * burn * (1.0 - lt.w), 0.0, 1.0));      // すすは、むらを付けて残す
        ALBEDO = c * veil.a + veil.rgb;
    }
}
