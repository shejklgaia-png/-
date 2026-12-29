shader_type spatial;
// 白色工廠の機体の塗り。1枚にまとめた形(works_mesh_book.gd)用。
// 平らな面の光は、画素ではなく、面の最後の頂点で1回だけ計算する。画素では、出た色に陰と傷を掛けるだけ。
// 丸い部品(CUSTOM0 に 1024)だけは、なめらかな向きから画素で計算する。段の境目が曲面に沿って流れる。
// 光沢(つや 0.62 以上)は、絵を描かず、工廠の天窓と照明を向きと位置から計算して映す。機体やカメラが動くと映り込みも動く。
// 光の式は works_coat.gdshaderinc。
// COLOR.rgb = 塗りの色、COLOR.a = 接地と溝の陰(計算済み)、CUSTOM0.x = つや(小数)+部品の番号(0〜255)+灯りの組(256)+縁の面(512) を1つに詰めた値
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;
#include "res://works_gate/works_coat.gdshaderinc"
#include "res://works_gate/works_optic.gdshaderinc"
global uniform float sera_cel_strength;
uniform float world_key = 0.0;           // 1 = 光を場面に固定する(ボス)。0 = 画面に固定する(自機)
uniform float shade_depth = 0.62;        // 計算済みの陰の濃さ
uniform vec3 shade_tint = vec3(0.13, 0.15, 0.20);
uniform vec3 lamp_color = vec3(1.0);     // 灯りの色に掛ける
uniform float lamp_power = 1.0;          // 0 = 消えている
uniform vec4 hit_tint = vec4(1.0, 0.34, 0.45, 0.0);
uniform vec4 burnt = vec4(0.106, 0.102, 0.110, 0.0);
uniform vec4 glow_over = vec4(0.0);      // 熱を持った部品。a = 強さ
uniform float open_glow = 0.0;           // 空を切って開いた脚の橙(加算)
uniform float wear = 0.0;                // 0 = 無傷、4 = 残り2割以下
uniform float grain = 0.0045;            // 傷のドットの大きさ(部品の座標)
uniform float led_gap = 0.0;                // 灯りの中の発光素子の間隔(m)。0 = 並べない
uniform vec3 near_at = vec3(0.0);        // 近くの光(噴射、斬撃)の場所と色。形を照らす
uniform vec3 near_tone = vec3(0.0);
uniform float near_reach = 1.2;
uniform float far_amount = 0.0;
uniform float far_haze = 0.0;
uniform float far_haze_light = 0.44;
varying flat vec3 tone;
varying flat vec4 kind;
varying flat vec3 facing;
varying vec3 bend;               // 曲面のなめらかな向き(視線座標)
varying float open_sky;
varying vec3 at;
varying vec3 near_light;

void vertex() {
    at = VERTEX;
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
    vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
    vec3 w = normalize(MODEL_NORMAL_MATRIX * NORMAL);
    vec3 pigment = COLOR.rgb;
    float packed_kind = floor(CUSTOM0.x);
    float packed_all = packed_kind;
    float gloss = CUSTOM0.x - packed_kind;
    packed_kind -= 1024.0 * step(1023.5, packed_kind);
    float rim = step(511.5, packed_kind);
    packed_kind -= 512.0 * rim;
    float lit = step(255.5, packed_kind);
    packed_kind -= 256.0 * lit;
    float bent = step(1023.5, packed_all);
    n = n.z < 0.0 && bent < 0.5 ? -n : n;
    float shade = gloss;
    if (bent > 0.5) {
        tone = pigment;            // 曲面と光沢の面。塗りは画素で決める
    } else {
        WORKS_COAT
        tone = mix(paint, hit_tint.rgb, hit_tint.a * (1.0 - lit));      // 灯りは染めない(目の合図を残す)
    }
    bend = n;
    kind = vec4(shade, lit, packed_kind, rim + 2.0 * bent);
    facing = abs(NORMAL);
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

// 映り込む景色。上は天窓の並び、横は工廠の大窓、下は床に落ちた窓の明かり。r=場面での反射の向き、from=場面での位置
// 窓は太く少なく、縁は画素の幅に合わせてぼかす(曲面の端で細かい縞にならない)
vec3 works_view(vec3 r, vec3 from, float blur) {
    float up = r.y;
    vec2 p = from.xz * 0.9 + r.xz / max(up, 0.10) * 9.0;
    vec2 q = vec2(p.x + p.y * 0.42, p.y - p.x * 0.18) * vec2(0.075, 0.040);
    vec2 soft = vec2(0.03, 0.02) + blur * 0.16 + clamp(fwidth(q), 0.0, 0.3);
    vec2 inside = smoothstep(vec2(0.30, 0.41) + soft, vec2(0.30, 0.41) - soft, abs(fract(q) - 0.5));
    float sky = inside.x * inside.y * smoothstep(0.42, 0.52, up);
    float around = atan(r.x, r.z) * 0.6366 + (from.x - from.z) * 0.07 + up * 0.35;
    float edge = 0.03 + blur * 0.25 + clamp(fwidth(around), 0.0, 0.2);
    float pane = abs(fract(around) - 0.5);
    float wide = smoothstep(0.30 + edge, 0.30 - edge, pane) * (1.0 - 0.75 * smoothstep(0.035 + edge * 0.5, 0.035, abs(pane - 0.13)));
    float hall = smoothstep(-0.04, -0.01 + blur * 0.2, up) * (1.0 - smoothstep(0.30, 0.34 + blur * 0.3, up));
    float puddle = smoothstep(-0.10, -0.24, up) * smoothstep(-0.75, -0.30, up);
    return mix(vec3(0.040, 0.050, 0.060), vec3(0.17, 0.22, 0.26), smoothstep(-0.10, 0.75, up))
        + sky * vec3(0.78, 0.89, 0.96) + wide * (hall * vec3(0.60, 0.72, 0.78) + puddle * vec3(0.085, 0.11, 0.125));
}

void fragment() {
    vec3 base_tone = tone;
    bool optic_free = true;            // 目と砲口の灯りは、奥行きの方で描いてある
    vec2 shade_rim = vec2(kind.x, mod(kind.w, 2.0));
    if (kind.w > 1.5) {
        float gloss = kind.x;
        float lit = kind.y;
        float rim = shade_rim.y;
        vec3 pigment = tone;
        vec3 n = normalize(bend);
        n = normalize(vec3(n.xy, max(n.z, 0.03)));
        mat3 to_world = mat3(INV_VIEW_MATRIX);
        vec3 w = to_world * n;
        float shade;
        WORKS_COAT
        if (gloss > 0.62) {
            float glass = smoothstep(0.80, 0.88, gloss);
            vec3 ray = normalize(VERTEX);
            vec3 bounce = to_world * reflect(ray, n);
            bounce.y += 0.20 * glass;          // 硝子は少し上を映す。窓の明かりが眉の下から見える所へ下りてくる
            vec3 seen = works_view(normalize(bounce), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, 1.0 - glass);
            float clear = 1.0;                 // 奥まで見える硝子は、天窓の映り込みを弱める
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
            float slant = 1.0 - clamp(dot(-ray, n), 0.0, 1.0);
            float much = (mix(0.30, 0.52, glass) + 0.48 * slant * slant * slant) * clear;
            paint = mix(paint, paint * (1.0 - 0.35 * much) + seen * much, 1.0 - lit * 0.45);
        }
        base_tone = mix(paint, hit_tint.rgb, hit_tint.a * (1.0 - lit));
        shade_rim.x = shade;
    }
    vec3 col = base_tone * mix(shade_tint + (1.0 - shade_tint) * open_sky, vec3(1.0), open_sky);
    if (wear > 0.0 && kind.y < 0.5) {
        // 傷。面に貼り付くドットで、傷む所はかたまって増える。すすけ → 塗りのはがれ(縁は明るい下地、中は黒い地金) → 斬り傷。
        vec2 p = facing.x >= facing.y && facing.x >= facing.z ? at.zy : (facing.y >= facing.z ? at.xz : at.xy);
        p = floor(p / grain);
        float area = blot(p / 23.0, kind.z);                 // 大きなむら。ここが高い所だけが傷む
        float bite = blot(p / 5.0, kind.z + 5.0) * 0.72 + dice(vec3(p, kind.z)) * 0.28;
        float hurt = area * 0.62 + bite * 0.38 + shade_rim.y * 0.045 - (0.885 - 0.039 * wear);
        col *= 1.0 - 0.07 * step(0.88 - 0.035 * wear, area) - 0.08 * step(-0.050, hurt);
        col = mix(col, vec3(0.70, 0.72, 0.75) * (0.42 + shade_rim.x * 0.62), step(-0.022, hurt) * 0.80);
        col = mix(col, vec3(0.185, 0.195, 0.220) * (0.6 + shade_rim.x * 0.5), step(0.022, hurt));
        vec2 cell = floor(p / vec2(43.0, 31.0));             // 斬り傷は、たまに1本
        vec2 f = p - cell * vec2(43.0, 31.0);
        float slope = f.y - 8.0 - floor(f.x * (0.22 + 0.24 * dice(vec3(cell, kind.z + 7.0))));
        float cut = step(1.0 - 0.085 * wear, dice(vec3(cell, kind.z + 11.0))) * step(abs(f.x - 21.0), 7.0 + wear * 2.6);
        col = mix(col, vec3(0.085, 0.092, 0.108), cut * step(abs(slope), 0.6 + 0.25 * wear * step(abs(f.x - 21.0), 6.0)) * 0.92);
        col = mix(col, vec3(0.72, 0.74, 0.77) * (0.42 + shade_rim.x * 0.60), cut * step(abs(slope + 1.6), 0.55) * 0.55);
    }
    if (optic > 1.5 && optic < 2.5 && charge > 0.01 && kind.y < 0.5) {
        // 溜めている間、砲の溝とすき間から漏れる光。後ろから砲口へ流れる
        float gapish = smoothstep(0.16, 0.50, 1.0 - open_sky) * (1.0 - smoothstep(1.58, 1.70, at.z)) * step(0.21, max(abs(at.x), abs(at.z)));      // 砲口の前の面(z 1.72 から先)と、支柱(中心から 0.2m 以内)は光らせない
        float run = 0.55 + 0.45 * sin(at.z * 9.0 - TIME * 26.0);
        col += vec3(0.06, 0.34, 0.74) * gapish * charge * run;
    }
    if (led_gap > 0.0 && kind.y > 0.5 && optic_free) {
        // 灯りの中。発光素子が並び、明るい波が流れる
        vec2 p = (facing.x >= facing.y && facing.x >= facing.z ? at.zy : (facing.y >= facing.z ? at.xz : at.xy)) / led_gap;
        vec2 soft = clamp(fwidth(p) * 1.4, 0.02, 0.6);
        vec2 g = abs(fract(p) - 0.5);
        float frame = 1.0 - (1.0 - smoothstep(0.42 - soft.x * 0.5, 0.42 + soft.x * 0.5, g.x)) * (1.0 - smoothstep(0.42 - soft.y * 0.5, 0.42 + soft.y * 0.5, g.y));
        float wave = 0.5 + 0.5 * sin((floor(p.x) + floor(p.y)) * 0.55 - TIME * 5.0);
        float seen = 1.0 - smoothstep(0.35, 0.75, max(soft.x, soft.y));
        col = col * (1.0 - 0.42 * mix(0.30, frame, seen)) + (vec3(1.0) - col) * wave * wave * 0.45 * mix(1.0, 1.0 - frame, seen) * clamp(lamp_power, 0.0, 1.0);
    }
    col += near_light * (0.30 + col);
    ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
