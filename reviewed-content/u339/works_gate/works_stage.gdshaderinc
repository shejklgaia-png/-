// works_stage.gdshader(まわりの輪・遠景・空)と works_stage_floor.gdshader(床。天窓の光を画素で計算する)の中身。
// 白色工廠の床・まわりの輪・遠景・空。光と陰は頂点の色へ入れてあり、ここでは計算しない。
// 頂点の色の透明度が役: 1=普通 / 0.8=床の細かい溝(遠いほど床の色へ) / 0.30〜0.70=溶接の光を受ける強さ
//                      0.95=硝子のレンズ(動く映り込み) / 0.75=細い線(近くだけ) / 0.2=点いた灯り / 0.13=走る灯りのわき / 0.1=床を走る灯り / 0=空
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
uniform vec3 horizon = vec3(0.36, 0.42, 0.45);
uniform vec3 top = vec3(0.215, 0.267, 0.294);
uniform vec3 plate = vec3(0.274, 0.290, 0.298);
#ifdef BITTARAN_ROOF
#include "res://works_gate/works_slim_roof.gdshaderinc"
#elif !defined(FLOOR)
#include "res://works_gate/works_foundry.gdshaderinc"
#endif
varying mediump vec3 tone;
#ifdef FLOOR
varying vec3 spot;            // 床の上の位置(x,z)と、天窓の光を受ける強さ
// 床へ映る光。works_floor_glow.gd が毎回書く(0=ボスの目 1=セラの噴射 2=砲の充電・光線・斬撃)
uniform vec4 pool_at[3];      // 中心のx,z と、長い方の向き ÷ 長さ
uniform vec4 pool_tone[3];    // 色 × 強さ と、1 ÷ 短い方の長さ
#else
varying vec2 shine;           // 硝子へ映る明かりの帯。位置(見る向きで流れる)と強さ
#endif

void vertex() {
    vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec3 gap = at - CAMERA_POSITION_WORLD;
    float away = length(gap);
    // その高さの空気の色。高いほど暗くして、白い文字を読めるようにする
    float high = clamp(gap.y / away * 4.2, 0.0, 1.0);
    vec3 air = mix(horizon, top, high * (2.0 - high));
    float role = COLOR.a;
#ifdef FLOOR
    spot = vec3(at.xz, 0.0);
#else
    shine = vec2(0.0);
#endif
    if (role < 0.05) {
        tone = air * COLOR.r * 2.0;
    } else {
        float haze = 1.0 - exp(-away * away * 0.000118);
        vec3 own = COLOR.rgb;
        if (role > 0.72) {
            // 1画素より細くなる距離で消えるようにし、遠くのちらつきを防ぐ
            if (role < 0.78) {
                own = mix(own, plate, smoothstep(4.5, 9.0, away));
            } else if (role < 0.9) {
                own = mix(own, plate, 0.82 * smoothstep(7.0, 20.0, away));
            }
#ifndef FLOOR
            else if (role < 0.98) {
                shine = vec2(dot(at, vec3(0.22, 0.34, 0.22)) + dot(gap, vec3(4.0, 5.0, 4.0)) / away, (1.0 - haze) * 0.34);
            }
#endif
        } else if (role > 0.28) {
            // 溶接の光。工程が止まっている間だけ光る。区画の向きごとに時間をずらす
            float turn = fract(TIME * 0.125);
            float work = smoothstep(0.54, 0.56, turn) * (1.0 - smoothstep(0.86, 0.88, turn));
            float beat = 0.62 + 0.38 * sin(TIME * 53.0 + MODEL_MATRIX[0].x * 9.0) * sin(TIME * 31.0 + MODEL_MATRIX[0].z * 7.0);
            own += (own * 1.9 + 0.12) * vec3(0.84, 0.95, 1.0) * (role - 0.30) * 2.5 * work * beat;
            haze *= 0.9;
        } else if (role > 0.15) {
            haze *= 0.55;
        } else {
            // 床の継ぎ目を、灯りが奥へ順に走る
            float run = fract(at.z * 0.0555 + TIME * 0.42);
            run = smoothstep(0.55, 0.97, run);
            if (role > 0.115) {
                own *= 1.0 + 0.55 * run;
            } else {
                own = mix(vec3(0.43, 0.48, 0.45), own, run);
                haze *= 0.7;
            }
        }
        tone = mix(own, air, haze);
#ifdef FLOOR
        spot.z = step(at.y, 0.0) * (1.0 - haze) * step(0.12, role);
#endif
    }
}

#ifdef FLOOR
// 床に塗った線。gap=線の中心からの遠さ half_wide=幅の半分 px=1画素の広さ
mediump float stripe(float gap, float half_wide, float px) {
    return clamp((half_wide - abs(gap)) / px + 0.5, 0.0, 1.0) * min(1.0, half_wide * 2.0 / px);
}
#endif

void fragment() {
#ifdef FLOOR
    // 天窓の光が、床へ斜めの窓の形で落ちる。輪が動いても床に固定されたまま
    vec2 at = vec2(spot.x + spot.y * 0.42, spot.y - spot.x * 0.18);
    vec2 grain = fwidth(spot.xy);
    float px = max(length(grain), 0.0005);
#ifdef BITTARAN_ROOF
    mediump vec3 col = tone;
#else
    vec2 pane = abs(fract(at * vec2(0.27, 0.105)) - 0.5);
    vec2 soft = vec2(0.010, 0.004) + px * vec2(0.27, 0.105);
    mediump vec2 inside = smoothstep(vec2(0.455, 0.478) + soft, vec2(0.455, 0.478) - soft, pane);
    mediump float bay = smoothstep(0.02, 0.10, sin(at.x * 0.2121 + 0.9) * 0.55 + sin(at.y * 0.165 + 2.1) * 0.45 - 0.25);
    mediump vec3 col = tone * (1.0 + spot.z * 0.24 * (inside.x * inside.y * bay - 0.35));
#endif
    // 工場の白線。48m ごとの丸い作業場と通路、24m ごとの置き場の角。すり減らしてある
    vec2 yard = abs(mod(spot.xy + 24.0, 48.0) - 24.0);
    float far_out = length(yard);
    mediump float lines = stripe(far_out - 11.0, 0.10, px) + stripe(far_out - 11.55, 0.035, px);
    lines += (stripe(yard.x - 2.6, 0.05, px) + stripe(yard.y - 2.6, 0.05, px)) * step(11.6, far_out);
    vec2 berth = abs(mod(spot.xy, 24.0) - 12.0);
    lines += stripe(max(berth.x, berth.y) - 3.4, 0.05, px) * step(2.3, min(berth.x, berth.y));
    if (lines > 0.0) {      // すり減りの模様は、線の上だけで計算する
        float worn = 0.72 + 0.28 * sin(spot.x * 3.1 + sin(spot.y * 1.7) * 2.0) * sin(spot.y * 2.7 + spot.x * 0.9);
        col = mix(col, col * 0.45 + vec3(0.300, 0.315, 0.318), min(lines, 1.0) * worn * 0.62 * step(0.01, spot.z) * smoothstep(0.17, 0.24, tone.g));
    }
#ifdef BITTARAN_ROOF
    col = works_roof(col, spot.xy, at, spot.z, CAMERA_POSITION_WORLD.xz);
#endif
    // 磨かれた床へ映る光
#ifdef BITTARAN_ROOF
    // 目だけが楕円。噴射・斬撃・着弾は正円なので方向の復元を省く。
    float reflection = 0.25 + tone.g * 2.4;
    if (pool_tone[0].b > 0.0) {
        vec2 off = spot.xy - pool_at[0].xy;
        vec2 way = pool_at[0].zw;
        float along = dot(off, way);
        float side = dot(off, vec2(way.y,-way.x)) * inversesqrt(max(dot(way, way),0.00001)) * pool_tone[0].w;
        float q = max(0.0, 1.0 - along*along - side*side);
        col += pool_tone[0].rgb * q*q * reflection;
    }
    for (int j = 1; j < 3; j++) {
        if (pool_tone[j].b > 0.0) {
            vec2 off = (spot.xy - pool_at[j].xy) * pool_tone[j].w;
            float q = max(0.0, 1.0 - dot(off,off));
            vec3 reflected = pool_tone[j].rgb * q*q * reflection;
            col += reflected * max(vec3(0.0), 1.0 - 0.81 * col);
        }
    }
#else
    for (int i = 0; i < 3; i++) {
        vec2 off = spot.xy - pool_at[i].xy;
        vec2 way = pool_at[i].zw;
        float along = dot(off, way);
        if (along * along < 1.0 && pool_tone[i].b > 0.0) {      // 光の届く帯の外と、消えている光は計算しない
            float across = (off.x * way.y - off.y * way.x) * inversesqrt(max(dot(way, way), 0.00001)) * pool_tone[i].w;
            float near = max(0.0, 1.0 - along * along - across * across);
            col += pool_tone[i].rgb * near * near * (0.25 + tone.g * 2.4);
        }
    }
#endif
    ALBEDO = col;
#else
    ALBEDO = furnace_air ? works_air(tone, CAMERA_POSITION_WORLD, mat3(INV_VIEW_MATRIX)*VERTEX, TIME) : tone;
    if (shine.y > 0.0) {      // 硝子だけ
        float lit = abs(fract(shine.x) - 0.5);
        ALBEDO += vec3(0.80, 0.93, 1.0) * shine.y * (smoothstep(0.20, 0.17, lit) + 0.5 * smoothstep(0.03, 0.01, abs(lit - 0.27)));
    }
#endif
}
