// 機体の塗りの中身。使う所は3つ。
//   works_machine_join.gdshader : 同じ塗りの部品をまとめて1枚で描く(JOINED)。戦闘の大半
//   works_machine_optic.gdshader : 目・砲口・バイザー。硝子の奥まで描く(OPTIC)
//   works_machine.gdshader : 部品1つを1枚で描く。戦闘の外で形を見る道具用
// 白色工廠の機体の塗り。1枚にまとめた形(works_mesh_book.gd)用。
// 平らな面の光は、画素ではなく、面の最後の頂点で1回だけ計算する。画素では、出た色に陰と傷を掛けるだけ。
// 丸い部品(CUSTOM0 に 1024)だけは、なめらかな向きから画素で計算する。段の境目が曲面に沿って流れる。
// 光沢(つや 0.62 以上)は、絵を描かず、工廠の天窓と照明を向きと位置から計算して映す。機体やカメラが動くと映り込みも動く。
// 光の式は works_coat.gdshaderinc。
// COLOR.rgb = 塗りの色、COLOR.a = 接地と溝の陰(計算済み)、CUSTOM0.x = つや(小数)+部品の番号(0〜255)+灯りの組(256)+縁の面(512) を1つに詰めた値
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;
#include "res://works_gate/works_coat.gdshaderinc"
#ifdef OPTIC
#include "res://works_gate/works_optic.gdshaderinc"
#endif
#ifdef JOINED
uniform vec4 joint_rows[51];             // 部品17個ぶんの置き場所。1つにつき3行(works_ink.gd)
uniform float charge = 0.0;              // 砲の溜め 0〜1
#endif
global uniform float sera_cel_strength;
#ifdef TRIM
uniform bool foundry_lighting = true;
#endif
uniform mediump float world_key = 0.0;           // 1 = 光を場面に固定する(ボス)。0 = 画面に固定する(自機)
uniform mediump float shade_depth = 0.62;        // 計算済みの陰の濃さ
uniform mediump vec3 shade_tint = vec3(0.13, 0.15, 0.20);
uniform mediump vec3 lamp_color = vec3(1.0);     // 灯りの色に掛ける
uniform mediump float lamp_power = 1.0;          // 0 = 消えている
uniform mediump vec4 hit_tint = vec4(1.0, 0.34, 0.45, 0.0);
uniform mediump vec4 burnt = vec4(0.106, 0.102, 0.110, 0.0);
uniform mediump vec4 glow_over = vec4(0.0);      // 熱を持った部品。a = 強さ
uniform mediump float open_glow = 0.0;           // 空を切って開いた脚の橙(加算)
uniform float wear = 0.0;                        // 0 = 無傷、4 = 残り2割以下。境目を決める値なので、精度を落とさない(落とすとドットが入れ替わる)
uniform float grain = 0.0045;            // 傷のドットの大きさ(部品の座標)
uniform float led_gap = 0.0;                // 灯りの中の発光素子の間隔(m)。0 = 並べない
uniform vec3 near_at = vec3(0.0);        // 近くの光(噴射、斬撃)の場所と色。形を照らす
uniform vec3 near_tone = vec3(0.0);
uniform float near_reach = 1.2;
uniform mediump float far_amount = 0.0;
uniform mediump float far_haze = 0.0;
uniform mediump float far_haze_light = 0.44;
// 画素へ渡す値。少ないほど軽い。位置のほかは16ビットの小数で足りる
varying flat mediump vec3 tone;
varying flat mediump vec4 kind;          // 段の明るさかつや、灯り、部品の番号、縁の面(1)+曲面(2)+模様を貼る軸(0・4・8)
varying mediump vec3 bend;               // 曲面のなめらかな向き(視線座標)
varying mediump float open_sky;
varying vec3 at;
varying mediump vec3 near_light;
#ifdef TRIM
uniform mediump sampler2D trim_sheet : filter_linear_mipmap, repeat_disable;      // 溝とねじの絵。rg = 向き、b = 濃さ(4*b*b)
varying vec2 trim_at;
#endif

void vertex() {
    at = VERTEX;
#ifdef TRIM
    trim_at = UV;
#endif
#ifdef OPTIC
    if (optic > 0.5 && optic < 1.5) {
        // ピント環と小歯車だけを、歯の数の比(20:8)で回す。場所は作った時の寸法(boss.py の GEAR_R と PIN_C)
        vec2 pinion = VERTEX.xy - vec2(-0.239291, -0.215460);
        float band = step(-0.0525, VERTEX.z) * step(VERTEX.z, -0.0025);
        float small = step(length(pinion), 0.0720) * band;
        float ring = step(0.2400, length(VERTEX.xy)) * step(length(VERTEX.xy), 0.2730) * band * (1.0 - small);
        float turn = focus * ring - focus * 2.5 * small;
        mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
        VERTEX.xy = mix(VERTEX.xy, vec2(-0.239291, -0.215460), small);
        VERTEX.xy = spin * mix(VERTEX.xy, pinion, small) + vec2(-0.239291, -0.215460) * small;
        NORMAL.xy = spin * NORMAL.xy;
    }
#endif
    vec3 facing = abs(NORMAL);
    float packed_kind = floor(CUSTOM0.x);
    float gloss = CUSTOM0.x - packed_kind;
#ifdef JOINED
    // 部品の番号を外し、その部品の置き場所へ動かす。向きは余因子の行列で回す(縦横の倍率が違う伸び縮みの筒でも正しい)
    int slot = int(packed_kind / 2048.0 + 0.0001);
    packed_kind -= float(slot) * 2048.0;
    vec4 row_x = joint_rows[slot * 3];
    vec4 row_y = joint_rows[slot * 3 + 1];
    vec4 row_z = joint_rows[slot * 3 + 2];
    vec4 spot = vec4(VERTEX, 1.0);
    VERTEX = vec3(dot(row_x, spot), dot(row_y, spot), dot(row_z, spot));
    vec3 turned = vec3(dot(cross(row_y.xyz, row_z.xyz), NORMAL), dot(cross(row_z.xyz, row_x.xyz), NORMAL), dot(cross(row_x.xyz, row_y.xyz), NORMAL));
    vec3 n = normalize(mat3(MODELVIEW_MATRIX) * turned);
    vec3 w = normalize(mat3(MODEL_MATRIX) * turned);
#else
    vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
    vec3 w = normalize(MODEL_NORMAL_MATRIX * NORMAL);
#endif
    mediump vec3 pigment = COLOR.rgb;
    float packed_all = packed_kind;
    packed_kind -= 1024.0 * step(1023.5, packed_kind);
    float rim = step(511.5, packed_kind);
    packed_kind -= 512.0 * rim;
    float lit = step(255.5, packed_kind);
    packed_kind -= 256.0 * lit;
    float bent = step(1023.5, packed_all);
    n = n.z < 0.0 && bent < 0.5 ? -n : n;
    mediump float shade = gloss;
    if (bent > 0.5) {
        tone = pigment;            // 曲面と光沢の面。塗りは画素で決める
    } else {
        WORKS_COAT
        tone = mix(paint, hit_tint.rgb, hit_tint.a * (1.0 - lit));      // 灯りは染めない(目の合図を残す)
    }
    bend = n;
    float axis = facing.x >= facing.y && facing.x >= facing.z ? 0.0 : (facing.y >= facing.z ? 4.0 : 8.0);
    kind = vec4(shade, lit, packed_kind, rim + 2.0 * bent + axis);
    open_sky = mix(1.0, COLOR.a, shade_depth * (1.0 - lit));
    near_light = vec3(0.0);
    if (near_tone.b > 0.004) {
        vec3 gap = near_at - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
        float far = length(gap) / near_reach;
        near_light = near_tone * clamp(dot(w, gap) / max(length(gap), 0.001) * 0.75 + 0.25, 0.0, 1.0) / (1.0 + 5.0 * far * far) * (1.0 - smoothstep(0.6, 1.6, far)) * (1.0 - lit) * COLOR.a;
    }
}

float dice(vec3 p) {
    p = fract(p * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.x + p.y) * p.z);
}

float blot(vec2 p, float seed) {
    vec2 c = floor(p);
    vec2 f = p - c;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(dice(vec3(c, seed)), dice(vec3(c + vec2(1.0, 0.0), seed)), f.x),
        mix(dice(vec3(c + vec2(0.0, 1.0), seed)), dice(vec3(c + vec2(1.0), seed)), f.x), f.y);
}

// 面に貼り付く模様の座標
vec2 on_face(vec3 p, float axis) {
    return axis < 2.0 ? p.zy : (axis < 6.0 ? p.xz : p.xy);
}

// 映り込む景色。上は天窓の並び、横は工廠の大窓、下は床に落ちた窓の明かり。r=場面での反射の向き、from=場面での位置
// 窓は太く少なく、縁は画素の幅に合わせてぼかす(曲面の端で細かい縞にならない)
mediump vec3 works_view(mediump vec3 r, vec3 from, mediump float blur) {
    mediump float up = r.y;
    vec2 p = from.xz * 0.9 + r.xz / max(up, 0.10) * 9.0;
    vec2 q = vec2(p.x + p.y * 0.42, p.y - p.x * 0.18) * vec2(0.075, 0.040);
    mediump vec2 soft = vec2(0.03, 0.02) + blur * 0.16 + clamp(fwidth(q), 0.0, 0.3);
    mediump vec2 inside = smoothstep(vec2(0.30, 0.41) + soft, vec2(0.30, 0.41) - soft, abs(fract(q) - 0.5));
    mediump float sky = inside.x * inside.y * smoothstep(0.42, 0.52, up);
    float around = atan(r.x, r.z) * 0.6366 + (from.x - from.z) * 0.07 + up * 0.35;
    mediump float edge = 0.03 + blur * 0.25 + clamp(fwidth(around), 0.0, 0.2);
    mediump float pane = abs(fract(around) - 0.5);
    mediump float wide = smoothstep(0.30 + edge, 0.30 - edge, pane) * (1.0 - 0.75 * smoothstep(0.035 + edge * 0.5, 0.035, abs(pane - 0.13)));
    mediump float hall = smoothstep(-0.04, -0.01 + blur * 0.2, up) * (1.0 - smoothstep(0.30, 0.34 + blur * 0.3, up));
    mediump float puddle = smoothstep(-0.10, -0.24, up) * smoothstep(-0.75, -0.30, up);
    return mix(vec3(0.040, 0.050, 0.060), vec3(0.17, 0.22, 0.26), smoothstep(-0.10, 0.75, up))
        + sky * vec3(0.78, 0.89, 0.96) + wide * (hall * vec3(0.60, 0.72, 0.78) + puddle * vec3(0.085, 0.11, 0.125));
}

void fragment() {
    mediump vec3 base_tone = tone;
    bool optic_free = true;            // 目と砲口の灯りは、奥行きの方で描いてある
    mediump float axis = floor(kind.w * 0.25 + 0.01) * 4.0;
    mediump float sort = kind.w - axis;              // 1 = 縁の面、2 = 曲面
    mediump vec2 shade_rim = vec2(kind.x, mod(sort, 2.0));
    if (sort > 1.5) {
        mediump float gloss = kind.x;
        mediump float lit = kind.y;
        mediump float rim = shade_rim.y;
        mediump vec3 pigment = tone;
        mediump vec3 n = normalize(bend);
        if (n.z < 0.03) {
            n = normalize(vec3(n.xy, 0.03));
        }
#ifdef TRIM
        mediump float ink = 1.0;
        if (trim_at.x > 0.004) {      // 溝とねじ。面の向きを絵の分だけ傾けて、下の光の式へ渡す
            mediump vec4 trim = texture(trim_sheet, trim_at);
            mediump vec2 lean = trim.rg * 2.0 - 1.0;
            vec3 dx = dFdx(VERTEX);
            vec3 dy = dFdy(VERTEX);
            vec3 a = cross(dy, n);
            vec3 b = cross(n, dx);
            vec2 ux = dFdx(trim_at);
            vec2 uy = dFdy(trim_at);
            float way = sign(dot(cross(dx, dy), n));
            mediump vec3 along = normalize((a * ux.x + b * uy.x) * way);
            mediump vec3 across = cross(n, along);
            across *= sign(dot(a * ux.y + b * uy.y, across) * way);
            n = normalize(n * sqrt(max(0.05, 1.0 - dot(lean, lean))) + along * lean.x + across * lean.y);
            ink = 4.0 * trim.b * trim.b;
        }
#endif
        mediump mat3 to_world = mat3(INV_VIEW_MATRIX);
        mediump vec3 w = to_world * n;
        mediump float shade;
        WORKS_COAT
        if (gloss > 0.62) {
            mediump float glass = smoothstep(0.80, 0.88, gloss);
            mediump vec3 ray = normalize(VERTEX);
            mediump vec3 bounce = to_world * reflect(ray, n);
            bounce.y += 0.20 * glass;          // 硝子は少し上を映す。窓の明かりが眉の下から見える所へ下りてくる
            mediump vec3 seen = works_view(normalize(bounce), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, 1.0 - glass);
            mediump float clear = 1.0;                 // 奥まで見える硝子は、天窓の映り込みを弱める
#ifdef OPTIC
            if (optic > 0.5 && glass > 0.5) {
                mat3 to_part = transpose(mat3(MODEL_MATRIX));
                vec3 look = normalize(to_part * (to_world * ray));
                vec3 out_ = normalize(to_part * w);
                if (optic > 2.5) {
                    paint += works_visor(at, look, out_);
                } else if (lit > 0.5) {
                    paint = optic < 1.5 ? works_eye(at, look, out_, lamp_power) + works_coating(at, look, out_) : works_muzzle(at, look, lamp_power, mod(TIME, 60.0));
                    clear = optic < 1.5 ? 0.45 : 0.0;
                    optic_free = false;
                }
            }
#endif
            mediump float slant = 1.0 - clamp(dot(-ray, n), 0.0, 1.0);
            mediump float much = (mix(0.30, 0.52, glass) + 0.48 * slant * slant * slant) * clear;
            paint = mix(paint, paint * (1.0 - 0.35 * much) + seen * much, 1.0 - lit * 0.45);
        }
#ifdef TRIM
        paint *= ink;
#endif
        base_tone = mix(paint, hit_tint.rgb, hit_tint.a * (1.0 - lit));
        shade_rim.x = shade;
    }
    mediump vec3 col = base_tone * mix(shade_tint + (1.0 - shade_tint) * open_sky, vec3(1.0), open_sky);
    if (wear > 0.0 && kind.y < 0.5) {
        // 傷。面に貼り付くドットで、傷む所はかたまって増える。すすけ → 塗りのはがれ(縁は明るい下地、中は黒い地金) → 斬り傷。
        vec2 p = on_face(at, axis);
        p = floor(p / grain);
        float area = blot(p / 23.0, kind.z);                 // 大きなむら。ここが高い所だけが傷む
        float limit = area * 0.62 + shade_rim.y * 0.045 - (0.885 - 0.039 * wear);
        float soil = 1.0 - 0.07 * step(0.88 - 0.035 * wear, area);
        float hurt = -1.0;
        if (limit + 0.38 >= -0.050) {                        // 細かい粗さが一番大きくても傷まない所では、粗さを計算しない
            hurt = limit + 0.38 * (blot(p / 5.0, kind.z + 5.0) * 0.72 + dice(vec3(p, kind.z)) * 0.28);
            soil -= 0.08 * step(-0.050, hurt);
        }
        col *= soil;
        col = mix(col, vec3(0.70, 0.72, 0.75) * (0.42 + shade_rim.x * 0.62), step(-0.022, hurt) * 0.80);
        col = mix(col, vec3(0.185, 0.195, 0.220) * (0.6 + shade_rim.x * 0.5), step(0.022, hurt));
        vec2 cell = floor(p / vec2(43.0, 31.0));             // 斬り傷は、たまに1本
        if (dice(vec3(cell, kind.z + 11.0)) >= 1.0 - 0.085 * wear) {
            vec2 f = p - cell * vec2(43.0, 31.0);
            float slope = f.y - 8.0 - floor(f.x * (0.22 + 0.24 * dice(vec3(cell, kind.z + 7.0))));
            float cut = step(abs(f.x - 21.0), 7.0 + wear * 2.6);
            col = mix(col, vec3(0.085, 0.092, 0.108), cut * step(abs(slope), 0.6 + 0.25 * wear * step(abs(f.x - 21.0), 6.0)) * 0.92);
            col = mix(col, vec3(0.72, 0.74, 0.77) * (0.42 + shade_rim.x * 0.60), cut * step(abs(slope + 1.6), 0.55) * 0.55);
        }
    }
#if defined(OPTIC) || defined(JOINED)
#ifdef OPTIC
    if (optic > 1.5 && optic < 2.5 && charge > 0.01 && kind.y < 0.5) {
#else
    if (charge > 0.01 && kind.y < 0.5) {
#endif
        // 溜めている間、砲の溝とすき間から漏れる光。後ろから砲口へ流れる
        float gapish = smoothstep(0.16, 0.50, 1.0 - open_sky) * (1.0 - smoothstep(1.58, 1.70, at.z)) * step(0.21, max(abs(at.x), abs(at.z)));      // 砲口の前の面(z 1.72 から先)と、支柱(中心から 0.2m 以内)は光らせない
        float run = 0.55 + 0.45 * sin(at.z * 9.0 - TIME * 26.0);
        col += vec3(0.06, 0.34, 0.74) * gapish * charge * run;
    }
#endif
    if (led_gap > 0.0 && kind.y > 0.5 && optic_free) {
        // 灯りの中。発光素子が並び、明るい波が流れる
        vec2 p = (on_face(at, axis)) / led_gap;
        vec2 soft = clamp(fwidth(p) * 1.4, 0.02, 0.6);
        vec2 g = abs(fract(p) - 0.5);
        float frame = 1.0 - (1.0 - smoothstep(0.42 - soft.x * 0.5, 0.42 + soft.x * 0.5, g.x)) * (1.0 - smoothstep(0.42 - soft.y * 0.5, 0.42 + soft.y * 0.5, g.y));
        float wave = 0.5 + 0.5 * sin((floor(p.x) + floor(p.y)) * 0.55 - TIME * 5.0);
        float seen = 1.0 - smoothstep(0.35, 0.75, max(soft.x, soft.y));
        col = col * (1.0 - 0.42 * mix(0.30, frame, seen)) + (vec3(1.0) - col) * wave * wave * 0.45 * mix(1.0, 1.0 - frame, seen) * clamp(lamp_power, 0.0, 1.0);
    }
#ifdef TRIM
    if (foundry_lighting) {
        // ハイだけ。広い窓の拡散と、切削面の細い映り込みを分ける。
        mediump vec3 an = normalize(bend);
        mediump vec3 wn = mat3(INV_VIEW_MATRIX)*an;
        mediump vec3 view_ray = normalize(VERTEX);
        mediump vec3 sheen_ray = mat3(INV_VIEW_MATRIX)*reflect(view_ray,an);
        vec3 overhead = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).xyz;
        float phase = dot(overhead,vec3(0.052,0.03536,0.02184))+0.37;
        mediump float in_sun = 1.0-smoothstep(0.09,0.395,abs(fract(phase)-0.5));
        mediump float cap = smoothstep(-0.38,0.82,dot(wn,vec3(-0.57,0.81,0.13)));
        mediump float steep = 1.0-clamp(dot(an,-view_ray),0.0,1.0);
        mediump float back = smoothstep(0.1,0.88,dot(wn,vec3(0.64,0.49,-0.59)));
        mediump float edge_light = smoothstep(0.73,0.98,steep);
        mediump float west = dot(sheen_ray, vec3(-0.693,0.716,0.081));
        mediump float line = smoothstep(0.982,0.997,west);
        mediump float cold = smoothstep(0.84,0.92,dot(sheen_ray,vec3(0.787,0.285,-0.546)));
        mediump float glint = (0.03+shade_rim.y*0.97)*smoothstep(-0.22,0.82,wn.y);
        mediump vec3 face = col*mix(vec3(0.37,0.49,0.60),vec3(0.927,0.904,0.866),cap);
        face *= mix(0.48,1.0,open_sky) * mix(vec3(0.744,0.815,0.909),vec3(1.0),in_sun);
        face += (vec3(0.088,0.083,0.066)*smoothstep(0.78,1.0,cap) + vec3(0.49,0.402,0.29)*line
              + vec3(0.25,0.23,0.191)*glint + vec3(0.15,0.293,0.39)*(back*(0.42+edge_light)+0.57*cold)
              + vec3(0.30,0.27,0.221)*edge_light*cap) * open_sky;
        // 漆喰のように真っ白になるのを避け、上面の継ぎ目を残す。
        mediump float peak = max(face.r,max(face.g,face.b));
        face *= 1.0 / (1.0 + max(peak-0.875,0.0)*0.75);
        mediump float cover = (1.0-kind.y)*(1.0-clamp(open_glow+hit_tint.a+glow_over.a,0.0,1.0));
        col = mix(col,face,cover);
    }
#endif
    col += near_light * (0.30 + col);
    ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
