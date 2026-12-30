shader_type spatial;
// 巨大重機の専用描画。1部品=1描画命令で済むよう、色と影は頂点、板目は8層の1枚に入れてある。
// 使う場所ごとに、要らない計算を外した版を作る(mega_kit.gd の shade)。OUT=外の機体と雑魚 / ROOM=内部の部屋と臓器 / GUARD=ガーディアン。何も付けないと全部入り。
// 画面の1点ごとに走るので、重さはここで決まる。色の計算は mediump(スマホは2倍速い)、位置と絵の座標だけ highp。直したら Mali の計算量を数えること(docs/ledger 参照)
render_mode unshaded, cull_back, depth_draw_opaque;
// 赤=明暗 緑=塗膜のはげやすさ(値が 1-√A を超える広さが、ちょうど A になる) 青=雨だれ。8枚目=大きなむら 9枚目=注意書き
uniform mediump sampler2DArray plates : filter_linear_mipmap_anisotropic, repeat_enable;
uniform mediump sampler2DArray bumps : filter_linear_mipmap, repeat_enable;      // 溝、溶接、へこみ、鋼の肌の傾き。斜めの面では早めに平らになるが、軽く、ちらつかない
uniform mediump vec3 haze_color : source_color = vec3(0.65,0.55,0.47);
uniform mediump vec2 haze_range = vec2(50.0, 260.0);
uniform mediump float haze_max = 0.50;
uniform mediump float burn = 0.0;      // 壊れた部品の焦げ
uniform mediump float heat = 0.0;      // 狙う場所の点灯
uniform mediump float flash = 0.0;     // 命中の白
uniform mediump float wear = 1.0;      // 使い込みの強さ。顔は控えめ
uniform mediump float power = 1.0;      // 光る所の点灯。0=眠っている
uniform mediump float solid = 0.0;        // 頭と首そのものは抜かない
#ifdef OUT
const mediump vec4 lamp = vec4(0.0); const mediump float dim = 1.0; const mediump float beat = 0.0; const mediump vec2 alert = vec2(0.0);
#else
uniform highp vec4 lamp = vec4(0.0);     // 内部だけ: 核の光(位置と届く距離)
uniform mediump float dim = 1.0;
uniform mediump float beat = 0.0;       // 核の鼓動(0..1)。光の管と照り返しが、核から外へ脈打つ
uniform highp vec2 alert = vec2(0.0);  // 核の部屋の警報。x: 赤さ(1を超えた分は、灯りの落ちた暗さ) y: 回る灯りの向き
#endif
#if defined(OUT) || defined(GUARD)
const mediump float baked = 0.0;
#else
uniform mediump float baked = 0.0;      // 中の部品だけ: 光る所からの照り返しが頂点に焼いてある
#endif
#if defined(ROOM) || defined(GUARD)
const mediump float dust = 0.0;
#else
uniform mediump float dust = 0.0;       // 足元の土ぼこり。外の重機だけ
#endif
#if defined(OUT) || defined(ROOM)
const mediump float neutral = 0.0; const mediump float core = 0.0;
#elif defined(GUARD)
const mediump float neutral = 1.0; const mediump float core = 0.0;
#else
uniform mediump float neutral = 0.0;    // 1=灰色の塗装。影を赤茶に寄せず、灰色のまま落とす
uniform mediump float core = 0.0;       // 核。正面ほど白く、縁ほど深い青に、面ごとに段をつける
#endif
// セラとカメラの間に入った所を網目で抜く。me は、カメラから見たセラの胸の位置
global uniform highp vec4 mega_me;
global uniform highp vec4 mega_face;    // 首の場面で、カメラと顔の間の甲板も抜く
global uniform highp mat4 mega_room;      // 画面の座標 → 重機の座標。床の明かりの場所を知るため
// 落ちる影(sun.gd)
global uniform highp mat4 mega_sun;
uniform mediump sampler2D mega_sun_tex : filter_nearest, repeat_disable, hint_default_white;
global uniform highp vec4 mega_sun_k;
global uniform highp vec3 mega_sun_d;
varying highp vec3 wp;
varying highp vec3 rp;       // 重機の座標で見た位置。登ると場面の方が下がるので、画面の高さでは高さを測れない
varying mediump vec3 wn;
varying mediump vec4 ed;      // xyz: 面の輪郭3本までの距離(m) w: 継ぎ目を引く深さ(0=なし, 0.01=縁だけ)
varying flat mediump float layer;
varying flat mediump float emit;
varying mediump vec2 fl_v;
varying mediump vec2 glow_v;     // x: 炉の暖かい光 y: 光の管の青い光
// 自作の関数の戻り値は、書き出しで highp に戻される。まわりの計算まで遅くなるので、段の計算は組み込みの smoothstep だけを使う
// 奥行きは赤緑青に5桁ずつ。暗い側は描画の変換で削れるので使わず、1段を5/255あけて、読む時に丸める
highp float sun_z(highp vec2 uv) { return dot(round(texture(mega_sun_tex, uv).rgb * 51.0 - 17.8), vec3(1024.0, 32.0, 1.0)); }
mediump float seen_by_sun(highp vec3 p) {      // 1=日なた 0=影。4点をなめらかに混ぜて、縁だけをぼかす
    highp vec3 q = (mega_sun * vec4(p, 1.0)).xyz; mediump vec2 lim = abs(q.xy - 0.5);
    if (max(lim.x, lim.y) > 0.496) return 1.0;
    highp float e = mega_sun_k.z; highp vec2 g = q.xy / e - 0.5; highp vec2 b = floor(g); mediump vec2 f = g - b; highp vec2 o = (b + 0.5) * e;
    mediump vec4 s = step(vec4(q.z * 32767.0), vec4(sun_z(o), sun_z(o + vec2(e, 0.0)), sun_z(o + vec2(0.0, e)), sun_z(o + vec2(e, e))));
    mediump vec2 m = mix(s.xz, s.yw, f.x); mediump float t = clamp(mix(m.x, m.y, f.y) * 1.2 - 0.1, 0.0, 1.0); return t * t * (3.0 - 2.0 * t);
}
#ifndef OUT
// 室内の床の明かり。核の真下の光る円と、床を走る光の線。いちばん近い光る所からの、向きと距離で照らす
const vec3 PIT = vec3(0.0, 2.0, 2.45); const float ROOM_Z = -12.6; const float KEEL_Z = -30.6; const vec3 HEART = vec3(0.0, 27.0, 2.55);
highp float seg(highp vec2 p, highp vec2 a, highp vec2 b, inout highp vec2 near, highp float best) { highp vec2 e = b - a; highp vec2 q = a + e * clamp(dot(p - a, e) / dot(e, e), 0.0, 1.0); highp float d = distance(p, q); if (d < best) { near = q; return d; } return best; }
mediump vec2 floor_light(highp vec3 p, mediump vec3 m) {      // p, m: 重機の座標での位置と向き。返す値 x: 円の光 y: 線の光
    mediump vec2 out_ = vec2(0.0);
    highp vec3 pit = p.z > 13.4 ? HEART : PIT; highp vec2 g = p.xz - pit.xy; highp float gl = length(g); highp vec2 q = pit.xy + g * min(1.0, pit.z * 0.8 / max(gl, 0.01)); highp vec3 l = vec3(q.x, 5.0, q.y) - p; mediump float d = length(l); mediump float nd = dot(m, l) / max(d, 0.01);
    mediump float flat_ = smoothstep(0.85, 0.95, m.y) * (1.0 - smoothstep(5.3, 5.6, p.y));      // 床そのもの: 光る所のまわりが、段をつけて明るむ
    mediump float fa = 1.0 / (1.0 + d * d / mix(22.0, 62.0, step(5.6, p.y) * baked)); mediump float cel = 0.30 * smoothstep(-0.30, -0.22, nd) + 0.42 * smoothstep(0.10, 0.18, nd) + 0.40 * smoothstep(0.52, 0.60, nd); mediump float e = max(0.0, gl - pit.z);
    out_.x = mix(fa * cel, 0.62 * exp(-e / 1.6) + 0.10 * exp(-e / 6.0), flat_);
    highp vec2 a = vec2(abs(p.x), p.z); highp vec2 s = a; highp float b = 99.0;
    if (p.z > 13.4) b = seg(a, vec2(2.03, 14.7), vec2(2.03, 21.5), s, b); else if (p.z > ROOM_Z - 1.0) { b = seg(a, vec2(2.05, ROOM_Z), vec2(6.4, -2.2), s, b); b = seg(a, vec2(6.4, -2.2), vec2(6.4, 6.2), s, b); b = seg(a, vec2(6.4, 6.2), vec2(2.3, 10.4), s, b); } else b = seg(a, vec2(2.05, KEEL_Z), vec2(2.05, ROOM_Z), s, b);
    mediump vec3 mm = vec3(p.x < 0.0 ? -m.x : m.x, m.yz);
    l = vec3(s.x, 5.0, s.y) - vec3(a.x, p.y, a.y); d = length(l); nd = dot(mm, l) / max(d, 0.01); fa = 1.0 / (1.0 + d * d / mix(3.2, 6.5, baked));
    out_.y = mix(fa * (0.22 * smoothstep(-0.30, -0.22, nd) + 0.40 * smoothstep(0.10, 0.18, nd) + 0.38 * smoothstep(0.55, 0.62, nd)), 0.46 * exp(-b / 0.55) + 0.10 * exp(-b / 2.2), flat_);
    if (p.z < -29.0 && p.y > 5.6) {      // 縦穴: 壁を下へ走る光の管が、足場の縁を照らす
        l = vec3(6.6, clamp(p.y, 6.2, 22.0), -33.8) - vec3(a.x, p.y, a.y); d = length(l); nd = dot(mm, l) / max(d, 0.01);
        out_.y = max(out_.y, (0.30 + 0.45 * smoothstep(-0.05, 0.05, nd) + 0.35 * smoothstep(0.5, 0.6, nd) + 0.25 * smoothstep(0.85, 0.95, m.y)) / (1.0 + d * d / 26.0));
    }
    return out_;
}
#endif
void vertex() {
    wn = normalize(mat3(MODEL_MATRIX) * NORMAL); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; rp = (mega_room * vec4(wp, 1.0)).xyz;
    layer = floor(UV2.x * 8.0);
    emit = step(0.6, UV2.y); ed = CUSTOM0;
    if (ed.x + ed.y + ed.z == 0.0 && ed.w == 1.0) ed.w = 0.0;      // 作り直した形は、縁までの距離を持たない(持たない時の既定の値は 0,0,0,1)
    glow_v = vec2(0.0); fl_v = vec2(0.0);
#ifndef OUT
    if (baked > 0.5) glow_v = vec2(UV2.y * 2.04 * (1.0 - emit), clamp((fract(UV2.x * 8.0) - 0.04) / 0.92, 0.0, 1.0) * (1.0 - emit));
    if (lamp.w > 0.0 && neutral > 0.5) fl_v = floor_light(rp, mat3(mega_room) * wn);      // 動く相手は面が細かいので、頂点ごとで足りる(画素ごとより軽い)
#endif
}
mediump float net(highp vec2 at) {      // 網目の順番(4×4)
    int qx = int(at.x) & 3; int qy = int(at.y) & 3; int qz = qx ^ qy; return (float(((qz & 1) << 3) | ((qy & 1) << 2) | (qz & 2) | ((qy & 2) >> 1)) + 0.5) / 16.0;
}
void fragment() {
    highp float away_ = length(VERTEX); mediump float away = away_;
#ifndef FULL
    if (mega_me.w > 0.5 && solid < 1.5 && wp.y > 0.3) {      // solid=2: 自機の前でも抜かない(作業ロボ)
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
    mediump vec3 n = normalize(wn); mediump float px_ = away * 0.0016;      // 1画素の大きさ
    mediump vec3 eye = (wp - CAMERA_POSITION_WORLD) / away_; mediump float face_ = abs(dot(n, eye));      // 面がどれだけ正面を向いているか
    // 位置だけで決まる光を先に済ませる。結果は数個の数なので、後ろの塗りの計算が作業場所を広く使える(スマホで同時に進む点が増える)
#ifdef OUT
    mediump vec3 sd = mega_sun_d; mediump float key = dot(n, sd);
#else
    mediump vec3 sd = mega_sun_d; if (lamp.w > 0.0) sd = vec3(-0.426162, 0.615568, 0.662919); mediump float key = dot(n, sd);
#endif
#ifdef GUARD
    mediump vec3 st = clamp(key * vec3(4.5, 4.5, 6.0) + vec3(1.85, 0.05, -3.04), 0.0, 1.0);      // 明暗の境は、曲面の装甲が粗い三角でまだらに見えないよう幅を持たせる
#else
    mediump vec3 st = clamp(key * vec3(12.5, 12.5, 16.666667) + vec3(4.25, -0.75, -9.333333), 0.0, 1.0);
#endif
    st = st * st * (3.0 - 2.0 * st);      // 影・日なた・いちばん明るい所の3段
    mediump float sun = 1.0;
#ifndef OUT
    mediump vec2 fl = vec2(0.0);
    if (lamp.w > 0.0) fl = neutral > 0.5 ? fl_v : floor_light(rp, mat3(mega_room) * n);
    if (mega_sun_k.x > 0.0 && (lamp.w <= 0.0 || fl.x > 0.0))
#else
    if (mega_sun_k.x > 0.0 && st.x > 0.0)      // 日に背を向けた面は、影の絵を読んでも何も変わらない
#endif
    {   // 日の向きと面が並ぶ所は、自分の影の縁が影の絵の画素で刻まれる。そこは絵を読まず、面の向きだけでなめらかに影へ入れる
        mediump float kd = dot(n, mega_sun_d); mediump float sl = clamp(1.0 - kd, 0.0, 1.0); mediump float k = mega_sun_k.x; mediump float turn_ = lamp.w > 0.0 ? 1.0 : smoothstep(0.05, 0.13, kd); mediump float lit_ = 0.0; if (turn_ > 0.0) lit_ = min(turn_, seen_by_sun(wp + n * (mega_sun_k.y * (1.2 + 1.6 * sl)) + mega_sun_d * mega_sun_k.y * 0.8)); sun = 1.0 - k + k * lit_; }
    mediump float core_sun = sun; if (lamp.w > 0.0) sun = 1.0;      // 内部では、核の光だけがさえぎられる
    mediump vec3 tint = COLOR.rgb;   // 読み込みの時に線形へ直っている
    mediump vec3 raw = texture(plates, vec3(UV, layer)).rgb; mediump float grain = raw.r * (raw.r * (raw.r * 0.305306011 + 0.682171111) + 0.012522878); mediump vec3 plate = vec3(grain); int lay = int(layer + 0.5);
    if (lay == 3) { plate = mix(vec3(0.020, 0.018, 0.016), vec3(0.86, 0.52, 0.045), raw.r); grain = 0.9; }
    mediump vec3 dn = vec3(0.0); mediump float dip = 0.0;      // dn: 溝、溶接、へこみ、鋳物の肌で、面の向きが変わる分 dip: くぼみの深さ(負が深い)
    mediump float near_ = clamp(3.0 - away * 0.028, 0.0, 1.0);
    if (near_ > 0.0 && emit < 0.5 && lay < 7) {      // 100mより先は、凹凸が1画素より小さいので計算しない。絵の向きは画素の差から求めるので、左右を鏡に写した面でも、へこみのまま。遠くでは絵の縮小で平らになり、ちらつかない
        highp vec3 bX = dFdx(wp); highp vec3 bY = dFdy(wp); highp vec2 bu = vec2(dFdx(UV.x), dFdy(UV.x)); highp vec2 bv = vec2(dFdx(UV.y), dFdy(UV.y)); highp float ba = dot(bX, bX); highp float bb = dot(bX, bY); highp float bc = dot(bY, bY);
        highp vec3 tU = bX * (bc * bu.x - bb * bu.y) + bY * (ba * bu.y - bb * bu.x); highp vec3 tV = bX * (bc * bv.x - bb * bv.y) + bY * (ba * bv.y - bb * bv.x);
        mediump vec3 bp = texture(bumps, vec3(UV, lay == 1 ? 0.0 : lay == 2 ? 1.0 : lay == 4 ? 2.0 : lay == 5 ? 4.0 : lay == 6 ? 5.0 : 3.0)).rgb * 255.0; mediump vec2 sl_ = (bp.rg - 127.5) * 0.012; sl_ -= sign(sl_) * min(abs(sl_), vec2(0.006)); dip = (bp.b - 128.0) / 90.0;
        mediump float calm_ = lay == 5 ? 1.0 - 0.9 * step(0.50, COLOR.b) : 1.0; calm_ *= near_;      // 磨いた軸(明るい鋼)は、なめらかなまま
        highp vec2 dens_ = vec2(length(tU), length(tV)) / max(ba * bc - bb * bb, 1e-20); calm_ *= clamp(2.4 - 2.6 * max(dens_.x, dens_.y), 0.0, 1.0) * step(0.01, min(dens_.x, dens_.y));      // 1mに絵が何枚入るか。縮めて使う細い筒では絵が詰まり、絵の座標を持たない部品では向きが決まらないので、どちらも平らに戻す
        if (calm_ > 0.001) { calm_ *= 1.0 - 0.45 * baked; sl_ *= calm_; dip *= calm_; } else dip = 0.0;
#ifdef GUARD
        sl_ *= 0.8; dip *= 0.6;      // 小さい相手なので、肌は細かく浅い
#endif
        if (calm_ > 0.001) dn = normalize(n - vec3(tU * inversesqrt(max(dot(tU, tU), 1e-20))) * sl_.x - vec3(tV * inversesqrt(max(dot(tV, tV), 1e-20))) * sl_.y) - n;
    }
    mediump float edge_ = 0.0; mediump float lamp_ = 1.0; mediump float lo_ = min(ed.x, min(ed.y, ed.z));
    bool lens_ = emit > 0.5 && UV.y > 50.0; mediump vec2 gu = vec2(UV.x, UV.y < 70.0 ? UV.y - 60.0 : UV.y - 80.0); bool glass_ = lens_ && UV.y < 90.0; if (glass_) lamp_ = 1.0 - (UV.y < 70.0 ? length(gu) : max(abs(gu.x), abs(gu.y))); else if (lens_) lamp_ = smoothstep(0.08, 0.50, UV.x);      // 作り直した形の灯りは、縁からの近さを絵の座標に持つ
    if (ed.w > 0.0) {      // 塗装の縁・板の継ぎ目・角のボルト。輪郭からの距離で描くので、必ず部品の形に沿う
        if (emit > 0.5) lamp_ = smoothstep(0.10, 0.50, lo_ / ed.w);
        else {
            mediump float px = px_ / max(0.22, face_);      // 斜めに見るほど、1画素が広い範囲を受け持つ
            mediump float far_ = clamp(1.0 - px / 0.09, 0.0, 1.0); mediump float rough = (plate.r - 0.86) * 0.5; mediump float w0 = (ed.w > 0.02 ? 0.055 : 0.035) - rough * 0.3; mediump float ip = 1.0 / px;
            edge_ = far_ - far_ * smoothstep(0.0, 1.0, (lo_ - w0) * ip);
            if (ed.w > 0.02) {
                mediump float gw = max(0.020, px * 0.55); mediump float k = far_ * min(1.0, 0.024 / (px * 0.4 + 0.012));
                mediump vec3 t = clamp(vec3(abs(lo_ - ed.w) - gw, abs(lo_ - ed.w - 0.045) - gw, (lo_ - ed.w + px) * 0.5) * ip, 0.0, 1.0); t = t * t * (3.0 - 2.0 * t);
                plate *= (1.0 - 0.46 * k * (1.0 - t.x)) * (1.0 + 0.13 * k * (1.0 - t.y)) * (0.945 + 0.055 * t.z);      // 継ぎ目 / その内側の光る縁 / 外の枠は一段沈む
                if (ed.w > 0.184 && px < 0.045) {      // 細い板では、左右の縁の釘が中央で重なるので打たない
                    mediump float md = max(min(ed.x, ed.y), min(max(ed.x, ed.y), ed.z)); mediump vec2 q = vec2(lo_, md) - (ed.w + 0.13); mediump float r = length(q); mediump float fade = clamp(1.5 - px / 0.03, 0.0, 1.0);
                    mediump vec2 b = clamp(vec2(r - 0.040, r - 0.056) * ip, 0.0, 1.0); b = (1.0 - b * b * (3.0 - 2.0 * b)) * fade;
                    plate *= (1.0 - 0.50 * b.y) * mix(1.0, q.x + q.y > 0.0 ? 1.75 : 2.25, b.x);
                }
            }
        }
    }
    // 使い込み: 塗装 → 下塗りの輪 → 地金と錆。縁と低い所ほど大きくはげ、同じ面の中でも場所でむらが出る
    mediump float soot = 0.6; mediump float bare = 0.0; mediump float run = 0.0; mediump float oil = 0.0; mediump float lift = 0.0; mediump float shine = 0.0;
#ifndef GUARD
    if (wear > 0.0 && neutral < 0.5 && emit < 0.5 && lay != 7) {
        mediump vec2 mq = texture(plates, vec3(UV * 0.173 + vec2(0.31, 0.57) * (layer + 1.0), 8.0)).gb; soot = smoothstep(0.25, 0.75, mq.x) * 0.7 + 0.6 * raw.g; mediump float m2 = mq.x * mq.x;
        mediump float dark = dot(tint, vec3(0.333)); mediump float rim_ = lay == 5 && tint.b < 0.60 && baked < 0.5 ? smoothstep(0.21, 0.31, dark) : 0.0;      // rim_: 面取りの縁(縁だけは明るい色の材質で作ってある)
        mediump float low = dust * clamp(1.0 - rp.y / 7.0, 0.0, 1.0); mediump float A;
        if (lay == 2) A = 0.002 + 0.016 * m2 * mq.x;                            // 床
        else if (lay == 4) A = 0.006 + 0.045 * m2;                                                       // 錆びた鋼
        else if (lay == 5) A = 0.002 + 0.030 * m2 * mq.x + 0.03 * low + rim_ * (0.04 + 0.24 * m2);                                  // 面取りの縁・管
        else if (lay == 9) A = 0.03 + 0.16 * m2;                                                       // 吹き付けた文字
        else if (lay == 6) A = 0.003 + 0.020 * m2;                                                       // 履板
        else A = 0.0004 + 0.0035 * m2 * m2 * mq.x + 0.02 * low * mq.x;     // 塗装の面
        mediump float seen = clamp(1.4 - px_ / 0.05, 0.0, 1.0); mediump float ring_ = 0.0; mediump float rub = 0.0;
        mediump float d = raw.g - 1.0 + sqrt(clamp(A * wear, 0.0, 0.85));
        {
            highp vec2 gr = vec2(dFdx(raw.g), dFdy(raw.g)); highp float gl = length(gr); mediump float iw = 0.5 / max(gl * 0.7, 0.012);
            mediump vec2 b = clamp(vec2(d, d + 0.045) * iw + 0.5, 0.0, 1.0); b = b * b * (3.0 - 2.0 * b) * seen; bare = b.x; ring_ = b.y - b.x;
            lift = clamp(gr.y / max(gl, 1e-4), -1.0, 1.0) * ring_;                                          // 塗膜の段差。下の縁が光を拾い、上の縁は影になる
        }
        if (ed.w > 0.0) {      // 角の擦れ: 縁に沿って細く続き、ぶつかりやすい所だけ少し太い。面の中へは広がらない
            mediump float hw = (0.003 + 0.020 * smoothstep(0.42, 0.85, mq.x) + 0.016 * raw.g * raw.g) * wear * (lay == 2 ? 0.5 : 1.0); mediump float ew = max(px_ * 0.6, 0.004);
            rub = (1.0 - smoothstep(hw - ew, hw + ew, lo_)) * clamp(hw / (px_ * 0.7), 0.0, 1.0) * seen * (1.0 - bare);
        }
        mediump float rot = smoothstep(0.05, 0.16, d + (raw.b - 0.3) * 0.05) * (lay == 2 || lay == 6 ? 0.20 : lay == 5 ? 0.45 : 0.80);
        mediump vec3 steel = lay == 1 || lay == 5 && dark < 0.30 ? vec3(0.30, 0.295, 0.30) : lay == 6 ? vec3(0.31, 0.305, 0.31) : lay == 2 ? vec3(0.42, 0.41, 0.42) : vec3(0.150, 0.138, 0.134);
        steel = mix(steel, vec3(0.37, 0.365, 0.36), rim_); rot *= 1.0 - 0.85 * rim_;
        mediump vec3 metal = mix(steel, vec3(0.150, 0.070, 0.036), rot); shine = step(0.2, metal.b);
        run = raw.b * (0.30 + 0.90 * mq.x) * (1.0 - smoothstep(0.55, 0.80, abs(n.y))) * (lay == 5 ? 0.35 : 1.0) * wear; oil = smoothstep(0.70, 0.735, mq.y) * (lay == 2 ? 1.0 : 0.35) * wear;
        if (lay == 9) {
#ifndef FULL
            if (raw.r < 0.5 || bare > 0.5) discard;
#endif
            bare = 0.0; ring_ = 0.0; plate = vec3(0.92); grain = 0.92; }
        if (lay == 0) {      // 塗った厚板: 奥まった所と、雨の筋に汚れがたまる。面の中ほどは日と砂で少し白ける
            mediump float open_ = smoothstep(0.35, 0.95, COLOR.a); mediump float mud = (1.0 - open_) * (0.35 + 0.65 * smoothstep(0.30, 0.65, mq.y + 0.35 * raw.g - 0.1)); mediump float streak = smoothstep(0.30, 0.75, raw.b + 0.25 * mq.x) * (1.0 - smoothstep(0.55, 0.80, abs(n.y)));
            mediump float rain = smoothstep(0.30, 0.72, texture(plates, vec3(UV * vec2(0.105, 0.150) + vec2(0.37, 0.11), 0.0)).b) * (1.0 - smoothstep(0.45, 0.75, abs(n.y)));      // 離れても読める、幅10〜30cmの雨だれ
            tint *= mix(vec3(1.0), vec3(0.40, 0.32, 0.27), 0.52 * rain);
            tint *= mix(vec3(1.0), vec3(0.50, 0.42, 0.36), 0.75 * mud + 0.24 * streak * (0.4 + 0.6 * mq.x)); tint *= 0.90 + 0.16 * smoothstep(0.30, 0.65, mq.x) + 0.10 * (raw.g - 0.35);
        }
        if (dust > 0.0 && rp.y < 9.0 && lay != 2) {      // 足元の泥はね: 下ほど濃く、上の端は粒になって散る
            mediump float h_ = 1.6 + 5.0 * mq.x * mq.x + 2.2 * raw.g; tint = mix(tint, vec3(0.150, 0.112, 0.082), dust * 0.62 * (1.0 - smoothstep(h_ - 1.3, h_ + 0.35, rp.y)));
        }
        if (lay == 6 || lay == 5 && dark < 0.14 || lay == 1) {
            mediump float open_ = smoothstep(0.45, 0.95, COLOR.a); mediump float mud = (1.0 - open_) * (0.45 + 0.55 * smoothstep(0.30, 0.60, mq.y + 0.35 * raw.g - 0.1));
            tint = mix(tint, vec3(0.034, 0.027, 0.022), 0.72 * mud);      // 奥まった所には、油と土がたまる
            if (lay == 6) { mediump float worn = open_ * smoothstep(0.34, 0.62, mq.x * 0.75 + raw.g * 0.35); tint = mix(tint, vec3(0.36, 0.35, 0.345), 0.55 * worn); bare = max(bare, 0.45 * worn); shine = max(shine, worn); }      // 地面と擦れる鋼は、磨かれて光る
        }
        tint = mix(tint, dark < 0.30 ? vec3(0.44, 0.435, 0.44) : mix(tint * 1.25, vec3(0.86, 0.82, 0.74), 0.45), rub * 0.62); plate = mix(plate, vec3(1.0), rub * 0.5);      // すれて地が光る角。黒い縁取りは付けない
        tint = mix(tint * (1.0 - ring_ * vec3(0.40, 0.448, 0.464)), metal, bare); plate = mix(plate, vec3(1.0), bare * 0.7); edge_ *= 1.0 - bare;
    }
#endif
    mediump float mi = st.y * sun; mediump float hi = st.z * sun;
    plate *= 1.0 + clamp(dot(dn, mix(vec3(0.42, 0.78, 0.46), sd, mi)) * mix(lay == 1 || lay == 2 || lay == 4 ? 0.90 : 0.60, 1.45, mi), -0.45, 0.70);      // 溝の、光に向いた壁は明るく、背を向けた壁は暗い。日陰では空の光で
    plate *= 1.0 + (dip < 0.0 ? 0.42 : 0.16) * dip;      // くぼみには汚れがたまって暗く、出っ張りはすれて明るい
    mediump float band = 0.58 + st.x * (0.14 - 0.15 * (1.0 - sun)) + 0.24 * (mi + hi) + 0.04 * key;
    if (lamp.w <= 0.0) band += 0.13 * smoothstep(0.55, 0.95, n.y) * (1.0 - mi);      // 日陰の床は、空の光で少し持ち上がる(足元が読めるように)
    // 影は黒でなく色で落とす。灰色の鋼は青紫へ、黄や銅の塗装は緑に濁らないよう赤茶へ。日の当たる面は金色へ寄せる
    mediump float chroma = neutral > 0.5 ? 0.0 : clamp((tint.r - tint.b) / max(max(tint.r, tint.g), 0.001) * 1.35 - 0.25, 0.0, 1.0); mediump float bt = clamp((band - 0.56) / 0.38, 0.0, 1.0);
    mediump float occ = mix(0.35, 1.0, smoothstep(0.02, 0.82, COLOR.a)); mediump vec3 warm;
    // 空からの青い回り込みと、地面からの赤茶の照り返し
    if (neutral > 0.5) warm = mix(vec3(0.96, 0.98, 1.05), vec3(1.0), bt);
    else warm = mix(mix(vec3(0.95, 0.98, 1.06), vec3(1.01, 0.95, 0.96), chroma), mix(vec3(1.0), vec3(1.07, 1.01, 0.91), mi), bt) * mix(mix(vec3(0.99, 0.95, 0.94), vec3(1.06, 0.94, 0.86), chroma), mix(vec3(0.97, 1.0, 1.045), vec3(0.98, 0.98, 1.02), chroma), clamp(n.y * 0.5 + 0.5, 0.0, 1.0));
#ifdef GUARD
    if (ed.w <= 0.0 && emit < 0.5) { edge_ = 0.30 + 0.70 * smoothstep(0.10, 0.32, dot(tint, vec3(0.333))); plate = mix(vec3(0.90), plate, 0.35) * 0.945; }      // 今の形で見慣れた明るさの灰色。黒い関節と隙間だけは、原画のように深く残す
#endif
    tint = mix(tint, tint * 1.014 + vec3(0.1466, 0.1422, 0.1444), edge_ * (0.35 + 0.65 * mi) * (0.4 + 0.6 * occ));
    mediump vec3 c = tint * plate * warm * mix(mix(vec3(0.94, 0.97, 1.08), vec3(1.06, 0.93, 0.92), chroma), vec3(1.0), occ) * (band * occ * (1.0 + 0.55 * lift * (0.35 + 0.65 * mi)));
#ifndef GUARD
    c *= 1.0 - clamp(run, 0.0, 1.0) * mix(0.50, 0.30, chroma) * (1.0 - bare) * vec3(0.38, 0.56, 0.66);                         // 錆の流れた跡
    c *= 1.0 - oil * vec3(0.10, 0.105, 0.10);                                                                      // 油じみ
    c += bare * hi * (0.10 + 0.16 * step(0.80, key)) * shine * vec3(1.0, 0.97, 0.92);                 // こすれた鋼の照り
#endif
    if (near_ > 0.0 && mi > 0.0 && lay < 7) { mediump float gs = max(dot(reflect(eye, normalize(n + dn * 1.3)), sd), 0.0); gs *= gs; gs *= gs; c += (tint * 0.30 + 0.05) * (1.0 + 1.8 * bare * shine) * (gs * gs * near_ * mi * (1.0 + 0.8 * dip) * occ * 0.55); }      // 鋼の鈍い照り。肌の凹凸で割れて、厚い鉄に見える
    mediump float spend = 1.0;      // 彩度の配分。色は光の当たる所と灯りのそばだけに使い、広い面は無彩に近づけて休ませる
#ifndef OUT
    mediump float red_ = 0.0;
    if (lamp.w > 0.0) {               // 核に向いた面だけ、段のついた青い光を受ける
        highp vec3 ld = lamp.xyz - wp; mediump float ll = length(ld); mediump float nd = dot(n, ld / ll); mediump float fa = clamp(1.0 - ll / 40.0, 0.0, 1.0); mediump float live = clamp(lamp.w / 40.0, 0.0, 1.6); fl *= live;
        // 色の設計: 影は青紫、床と核の光は水色、壁の奥の炉は橙。黄や銅の塗装は、水色を浴びると緑に濁るので、色味の強い塗装ほど光の色を抜く
        if (neutral > 0.5) {
            mediump vec3 paint = tint * plate * mix(0.45, 1.0, occ); c *= dim * vec3(0.94, 0.96, 1.04);
            c += paint * vec3(0.78, 0.88, 0.92) * (fl.x * 1.05 * mix(0.25, 1.0, core_sun) + fl.y * 0.55);
            c += paint * vec3(0.30, 0.78, 1.0) * live * fa * fa * 0.13 * smoothstep(0.02, 0.10, nd);
            mediump float rim = smoothstep(0.60, 0.72, 1.0 - face_); c += rim * mix(vec3(0.36, 0.17, 0.05), vec3(0.15, 0.27, 0.31), smoothstep(-0.15, 0.45, n.y)) * mix(0.4, 1.0, occ);      // 動く相手の縁だけは、必ず拾う
        } else {
            mediump float up_ = baked * smoothstep(8.5, 21.0, rp.y);
            mediump vec3 paint = mix(tint, vec3(0.27), 0.52) * mix(1.0, 0.74, chroma) * plate * mix(0.45, 1.0, occ);
            c *= dim * mix(mix(vec3(0.62, 0.74, 1.06), vec3(0.62, 0.70, 0.82), baked * smoothstep(0.85, 0.95, n.y)), vec3(0.56, 0.47, 0.52), chroma) * mix(1.0, 0.50, up_);                  // 光の届かない所の、うっすら青い暗さ
            mediump vec3 lit = mix(vec3(0.40, 0.90, 1.02), vec3(1.02, 0.88, 0.62), chroma) * (fl.x * 1.55 * mix(0.25, 1.0, core_sun) + fl.y * 1.05);
            lit += mix(vec3(0.30, 0.78, 1.0), vec3(0.95, 0.85, 0.66), chroma) * (live * fa * fa * mix(0.13, 0.20 + 0.20 * smoothstep(0.44, 0.52, nd), baked) * smoothstep(0.02, 0.10, nd));   // 頭上の核は、ごく弱く
            spend = mix(mix(0.24, 0.16, up_), 1.0, smoothstep(0.30, 1.05, fl.x * 1.15 + fl.y * 0.75 + max(glow_v.x * 1.25, glow_v.y * 0.9) * baked));
            if (baked > 0.5) lit += mix(vec3(1.0), tint * 1.6, 0.35) * (glow_v.x * vec3(3.10, 1.20, 0.28) + glow_v.y * vec3(0.34, 1.20, 1.45)) * (live * (0.82 + 0.30 * beat));
            c += paint * lit;
        }
        if (alert.x > 0.0) {      // 警報: 明るさは残して色だけを赤へ寄せ、回る灯りが壁をなめていく
            mediump float al = min(alert.x, 1.0); mediump vec3 rn = mat3(mega_room) * n; highp vec2 rd = rp.xz - vec2(0.0, rp.z > 14.6 ? 27.0 : 2.0); mediump float rl = max(length(rd), 0.3);
            mediump float r2 = max(0.0, dot(rd / rl, vec2(cos(alert.y), sin(alert.y)))); r2 *= r2; mediump float r4 = r2 * r2; mediump float ray = r4 * r4 * r2 * smoothstep(-0.35, 0.35, 0.25 - dot(normalize(vec3(rd.x, rn.y * 2.0, rd.y)), rn)) * clamp(1.3 - rl / 16.0, 0.0, 1.0);
            mediump float y = dot(c, vec3(0.30, 0.56, 0.14)); mediump float dk = mix(0.60, 1.0, smoothstep(0.10, 0.55, y)); c = mix(c, y * dk * vec3(1.22, 0.74, 0.70) + vec3(0.010, 0.0, 0.0), al * mix(0.85, 0.40, neutral)); c += (tint * plate * 0.55 + 0.09) * vec3(1.45, 0.17, 0.10) * (ray * al * (2.0 - max(alert.x, 1.0)) * occ * 1.5); red_ = al; spend = max(spend, 0.8);
        }
    } else
#endif
    if (neutral < 0.5) spend = mix(1.0, mix(0.54, 0.94, mi), chroma) * mix(1.0, 0.80, smoothstep(30.0, 90.0, away));      // 外の塗装: 日陰では色が抜け、日なたの面だけ黄色が立つ
#ifndef GUARD
    c = mix(vec3(dot(c, vec3(0.30, 0.56, 0.14))), c, spend);
#endif
#if !defined(ROOM) && !defined(GUARD)
    if (dust > 0.0) {                 // 低い所ほど、上を向いた面ほど、土がのる。段をつけて塗り分ける
        mediump float d = clamp(1.0 - rp.y / 9.0, 0.0, 1.0); d = d * d * 0.62 + smoothstep(0.75, 0.95, n.y) * 0.06 * clamp(1.0 - rp.y / 30.0, 0.0, 1.0); d += (0.9 - grain) * 0.5 * d;
        c = mix(c, vec3(0.30, 0.215, 0.155) * band * occ, dust * clamp(d, 0.0, 0.62) * (1.0 - emit));
    }
#endif
#ifdef GUARD
    if (emit < 0.5) {      // 装甲のつや。絵には描かず、天井の灯りの映り込みを見る向きで動かす。
        mediump vec3 rf = reflect(eye, n); mediump float gl = smoothstep(0.66, 0.94, rf.y + 0.22 * rf.x);
        c += (tint * 0.34 + 0.012) * vec3(0.92, 0.98, 1.06) * (gl * occ * plate.r) * clamp(1.15 - 1.1 * c, 0.10, 1.0);
    }
#endif
    if (burn > 0.0) { mediump float bk = clamp(burn * (0.55 + 0.75 * soot) + 0.35 * burn * (1.0 - occ), 0.0, 1.0); c = mix(c, c * vec3(0.30, 0.265, 0.255) + vec3(0.008), bk); }      // すすは、むらを付けて残す
    c = mix(mix(c, vec3(1.0, 0.36, 0.05), heat), vec3(1.0), flash);
    mediump float glow = 0.0;
    if (emit > 0.5) {
        c *= mix(1.0, 0.32, 1.0 - power); glow = (1.0 - burn) * power;
        mediump vec3 hot = tint * 1.25 + vec3(0.10, 0.05, 0.0); if (ed.w > 0.0 || lens_) hot = mix(tint * (tint.b > tint.r ? vec3(0.20, 0.34, 0.48) : vec3(0.62, 0.50, 0.45)), mix(hot, vec3(1.0, 0.93, 0.74), 0.55 * smoothstep(0.55, 0.95, lamp_)), smoothstep(0.0, 0.6, lamp_));      // 灯りは、枠・硝子・芯の順に明るい
        highp vec3 gX = dFdx(wp); highp vec3 gY = dFdy(wp); mediump float front = max(0.30, -dot(n, eye)); mediump vec3 slip = (eye + n * -dot(n, eye)) / front;      // 奥の物は、見る向きの分だけ表面をすべって見える
        highp float ga = dot(gX, gX); highp float gb = dot(gX, gY); highp float gc = dot(gY, gY); highp float gd = max(ga * gc - gb * gb, 1e-12);
        mediump vec3 rf = reflect(eye, n); mediump float sky = smoothstep(0.24, 0.28, rf.y + 0.25 * rf.x) * (1.0 - smoothstep(0.44, 0.48, rf.y + 0.25 * rf.x)) + 0.6 * smoothstep(0.55, 0.58, rf.y + 0.25 * rf.x) * (1.0 - smoothstep(0.63, 0.66, rf.y + 0.25 * rf.x));      // 硝子の表の細い映り込み。見る向きで動く
        if (glass_) {      // 暗く透ける硝子の奥で、灯りが光る。UV は硝子の中心からの座標(-1〜1)。作り方は SERA_knowledge の mega_machine_rebuild_20261230/tools/glass.py
            mediump float e0 = lamp_; highp vec2 a2 = vec2(dFdx(UV.x), dFdy(UV.x)); highp vec2 b2 = vec2(dFdx(UV.y), dFdy(UV.y));
            highp vec3 gA = (gX * (gc * a2.x - gb * a2.y) + gY * (ga * a2.y - gb * a2.x)) / gd; highp vec3 gB = (gX * (gc * b2.x - gb * b2.y) + gY * (ga * b2.y - gb * b2.x)) / gd; highp float la = max(length(gA), 1e-3); highp float lb = max(length(gB), 1e-3); highp float lm = max(la, lb);
            mediump vec2 q2 = gu + vec2(dot(gA, slip), dot(gB, slip)) * (0.42 / lm);      // 奥の灯りは、硝子の半分ほど奥にある
            mediump float deep; if (UV.y < 70.0) deep = 1.0 - length(q2); else { mediump vec2 w2 = (1.0 - abs(q2)) * vec2(lm / la, lm / lb); deep = min(w2.x, w2.y); mediump vec2 w0 = (1.0 - abs(gu)) * vec2(lm / la, lm / lb); e0 = min(w0.x, w0.y); }
            mediump float fin_ = 0.88 + 0.12 * step(0.0, sin(q2.x * lm / la * 14.0));      // 奥の反射板の、縦のみぞ
            mediump vec3 in_ = tint * (0.07 + 0.42 * smoothstep(-0.20, 0.50, deep) * fin_); in_ = mix(in_, tint * 1.20 + vec3(0.08, 0.04, 0.0), smoothstep(0.44, 0.50, deep)); in_ = mix(in_, vec3(1.0, 0.96, 0.84), 0.80 * smoothstep(0.66, 0.74, deep));
            in_ *= 0.30 + 0.70 * smoothstep(0.03, 0.12, e0); in_ += vec3(0.42, 0.46, 0.50) * sky * 0.40 * smoothstep(0.04, 0.09, e0); hot = mix(in_, tint * 0.95 + vec3(0.06, 0.03, 0.0), smoothstep(0.20, 0.55, lm * px_));      // 小さく見える時は、ならした色でちらつかせない
        }
#ifdef GUARD
        if (lens_ && UV.y > 110.0) {      // 兜の目: 暗く透ける硝子の奥で、左右の目が光る。UV は左右の角度と上下(-1〜1、120 を足した値)。作り方は SERA_knowledge の mega_machine_rebuild_20261230/tools/glass.py
            highp vec2 a3 = vec2(dFdx(UV.x), dFdy(UV.x)); highp vec2 b3 = vec2(dFdx(UV.y), dFdy(UV.y)); highp vec3 vA = (gX * (gc * a3.x - gb * a3.y) + gY * (ga * a3.y - gb * a3.x)) / gd; highp vec3 vB = (gX * (gc * b3.x - gb * b3.y) + gY * (ga * b3.y - gb * b3.x)) / gd; highp float lv = max(length(vB), 1e-3);
            mediump vec2 v0 = vec2(UV.x, UV.y - 120.0); mediump vec2 v2 = v0 + vec2(dot(vA, slip), dot(vB, slip)) * (0.55 / lv); mediump float ax = min(abs(v2.x), 1.2); mediump float far2 = smoothstep(0.10, 0.35, lv * px_);
            mediump float ex = (ax - 0.33) * 3.6; mediump float ey = (v2.y + 0.10 - 0.16 * ax) / (0.44 - 0.17 * clamp(ex, -1.0, 1.0)); mediump vec2 e2 = vec2(ex + 0.35 * ey, ey); e2 *= e2; mediump float ds = sqrt(sqrt(dot(e2, e2))); mediump float halo = 1.0 / (1.0 + 1.5 * max(ds - 0.7, 0.0)); halo *= halo;      // 左右1つずつ、外へ細く切れ上がる目
            hot = vec3(0.045, 0.018, 0.008) + vec3(0.80, 0.27, 0.030) * halo;      // 奥の灯りが、硝子の中へにじむ
            hot = mix(hot, vec3(1.0, 0.46, 0.06), 1.0 - smoothstep(0.80, 1.0 + 0.3 * far2, ds)); hot = mix(hot, vec3(1.0, 0.90, 0.58), 1.0 - smoothstep(0.50, 0.68, ds));
            mediump float rim_ = smoothstep(0.0, 0.22, 1.0 - abs(v0.y)); hot *= 0.35 + 0.65 * rim_; mediump float sl = v0.x + 0.16 * v0.y + 1.6 * dot(vA, slip) / max(length(vA), 1e-3); mediump float gl = (smoothstep(-0.50, -0.47, sl) * (1.0 - smoothstep(-0.36, -0.33, sl)) + 0.6 * smoothstep(-0.29, -0.27, sl) * (1.0 - smoothstep(-0.24, -0.22, sl))) * smoothstep(-0.55, 0.9, v0.y) + 0.35 * (1.0 - rim_); hot += vec3(0.30, 0.34, 0.38) * gl * 0.55; c = vec3(0.026, 0.020, 0.020) + vec3(0.30, 0.34, 0.38) * gl;      // 消えている時も、映り込みのある暗い硝子
        }
#endif
        if (core > 0.0) { mediump float f = -dot(n, eye) + 0.10 * n.y; hot = mix(vec3(0.02, 0.30, 0.50), vec3(0.05, 0.62, 0.85), smoothstep(0.30, 0.34, f)); hot = mix(hot, vec3(0.22, 0.92, 1.0), smoothstep(0.62, 0.66, f)); hot = mix(hot, vec3(0.80, 1.0, 1.0), smoothstep(0.90, 0.93, f)); }
#ifndef OUT
        if (red_ > 0.0 && core <= 0.0) hot = mix(hot, dot(hot, vec3(0.30, 0.56, 0.14)) * vec3(1.55, 0.30, 0.20), red_ * 0.85);
        if (alert.x > 1.0) hot *= mix(1.0, 0.03, alert.x - 1.0);
#endif
        if (alert.x > 1.0) c *= mix(1.0, 0.17, alert.x - 1.0);
        c = mix(c, hot, glow);
    } else if (alert.x > 1.0) c *= mix(1.0, 0.17, alert.x - 1.0);      // 灯りが落ちた部屋
    mediump float hz = 1.0 - clamp((away - haze_range.x) / (haze_range.y - haze_range.x), 0.0, 1.0);
    hz = (1.0 - hz * hz) * haze_max * (1.0 - 0.7 * glow);
    mediump vec3 hc = haze_color;
#ifndef OUT
    if (baked > 0.5) hc *= mix(vec3(0.95, 1.12, 1.08), vec3(0.95, 0.82, 1.02), smoothstep(8.0, 22.0, rp.y));      // 奥へ行くほど霞み、床の近くは青緑、天井は青紫に沈む
#endif
    ALBEDO = mix(c, hc, hz);
}
