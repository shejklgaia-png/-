shader_type spatial;
// ビットタランの装甲の塗り。1枚にまとめた部品(sera_part_weld.gd)用で、色、粗さ、傷の場所は頂点に入っている。
// 傷の計算は bittaran_lit_wear.gdshader と同じ。片方を直したら、もう片方も直す。
// 光の当たり方は元の材質(StandardMaterial3D)と同じ。
// 足したのは、体力で増える傷と、斬られた瞬間の赤い光と、倒れた後に冷めていく色だけ。どれも無い時は、元の材質と同じ絵になる。
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec3 soot = vec3(0.106, 0.102, 0.110);   // 焦げた色
uniform float burnt = 0.0;          // 焦げた色へ寄せる割合
uniform vec4 hit_tint : source_color = vec4(1.0, 0.34, 0.45, 1.0);
uniform vec3 hit_glow : source_color = vec3(0.77, 0.18, 0.26);
uniform float hit = 0.0;
uniform float wear = 0.0;           // 0 = 無傷、4 = 残り2割以下
uniform float cold = 0.0;           // 倒れた後、冷めた鋼の色へ寄せる割合
uniform vec3 steel = vec3(0.063, 0.078, 0.102);   // 冷めきった鋼の色(sRGBのまま)
uniform float metres = 1.0;         // 部品の座標から、場面のmへ
const float GRAIN = 0.011;          // 傷のドットの大きさ(m)
varying vec3 at;
varying vec3 facing;
varying flat vec3 paint_here;
varying flat float roughness;
varying flat float seed;                 // 部品ごとに傷の場所を変える
varying flat vec3 box_low;
varying flat vec3 box_high;

#include "res://shaders/bittaran_works_metal.gdshaderinc"

void vertex() {
    BT_WORKS_METAL
    at = CUSTOM1.xyz * metres;
    seed = CUSTOM1.w;
    facing = abs(NORMAL);
    box_low = CUSTOM2.xyz;
    box_high = CUSTOM3.xyz;
    roughness = CUSTOM0.w;
    paint_here = mix(CUSTOM0.rgb, soot, burnt);
}

float dice(vec3 p) {
    p = fract(p * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.x + p.y) * p.z);
}

float cloud(vec2 p, float salt) {
    vec2 i = floor(p);
    vec2 f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(dice(vec3(i, salt)), dice(vec3(i + vec2(1.0, 0.0), salt)), f.x),
        mix(dice(vec3(i + vec2(0.0, 1.0), salt)), dice(vec3(i + vec2(1.0, 1.0), salt)), f.x), f.y);
}

// 1マスに多くて1本の斬り跡。x = 溝、y = 溝のふちでめくれた地金。
vec2 slash(vec2 p, float cell, float share, float salt) {
    vec2 home = floor(p / cell);
    float pick = dice(vec3(home, salt));
    if (pick > share) {
        return vec2(0.0);
    }
    vec2 q = p - (home + 0.5) * cell;
    q -= (vec2(dice(vec3(home, salt + 5.0)), dice(vec3(home, salt + 9.0))) - 0.5) * cell * 0.16;
    // 袈裟に斬る向きへ寄せる。左右どちらの振りもある。
    float turn = mix(0.35, 1.05, dice(vec3(home, salt + 13.0))) * (dice(vec3(home, salt + 17.0)) < 0.5 ? -1.0 : 1.0);
    vec2 along = vec2(cos(turn), sin(turn));
    float t = dot(q, along) / (cell * mix(0.34, 0.50, dice(vec3(home, salt + 21.0))));
    float side = dot(q, vec2(-along.y, along.x));
    float wide = 0.027 * (1.0 - t * t) * mix(1.0, 0.35, smoothstep(-0.8, 1.0, t));   // 入りが太く、抜けが細い
    if (wide <= 0.0) {
        return vec2(0.0);
    }
    return vec2(step(abs(side), wide), step(abs(side + 0.022), wide + 0.004));
}

vec3 scarred(vec3 paint) {
    vec2 p = facing.x >= facing.y && facing.x >= facing.z ? at.zy : (facing.y >= facing.z ? at.xz : at.xy);
    p = (floor(p / GRAIN) + 0.5) * GRAIN;
    vec3 gap = min(at - box_low * metres, box_high * metres - at);
    float rim = max(min(gap.x, gap.y), min(max(gap.x, gap.y), gap.z));     // 角からの近さ(m)
    float light = smoothstep(0.10, 0.55, dot(paint, vec3(0.30, 0.59, 0.11)));   // 白い板か、暗い骨組みか
    vec3 col = paint;
    // すすけ。ぼかさず2段の濃さで乗せる。面をべったり塗る、この絵の影の付き方に合わせる。
    float haze = cloud(p * 1.3, seed + 41.0) * 0.7 + cloud(p * 6.0, seed + 43.0) * 0.3 + 0.13 * wear;
    col *= 1.0 - (0.11 * step(0.98, haze) + 0.19 * step(1.12, haze)) * mix(0.6, 1.0, light);
    // 板の角から塗りがはがれ、下の地金が出る。面の真ん中は、はがさない。
    float reach = 0.04 + 0.045 * wear;
    float flake = cloud(p * 8.0, seed + 47.0) * 0.55 + cloud(p * 21.0, seed + 53.0) * 0.45;
    float bare = step(mix(0.64 - 0.07 * wear, 1.05, smoothstep(0.0, reach, rim)), flake);
    col = mix(col, mix(vec3(0.40, 0.41, 0.43), vec3(0.23, 0.24, 0.26), light), bare * mix(0.55, 0.92, light));
    // 斬り跡。溝は黒く、めくれたふちだけ地金が明るい。
    vec2 cut = max(slash(p, 0.68, 0.20 * wear, seed + 3.0), slash(p + 0.37, 0.47, 0.17 * (wear - 1.0), seed + 29.0));
    col = mix(col, mix(vec3(0.62, 0.63, 0.65), vec3(0.45, 0.46, 0.49), light), cut.y * 0.9);
    col = mix(col, vec3(0.03, 0.033, 0.04), cut.x * 0.96);
    return col;
}

void fragment() {
    vec3 paint = paint_here;
    if (wear > 0.0) {
        paint = scarred(paint);
    }
    if (cold > 0.0) {
        // 色の混ぜ方は、ほかの所の Color.lerp に合わせる(sRGBのまま混ぜる)。
        paint = pow(mix(pow(paint, vec3(1.0 / 2.2)), steel, cold), vec3(2.2));
    }
    ALBEDO = mix(paint, hit_tint.rgb, hit * 0.8);
    ROUGHNESS = roughness;
    EMISSION = hit_glow * hit * 0.52;
    EMISSION += roof_fill * (0.42 + 0.58 * paint) * (1.0 - hit) * (1.0 - cold);
}
