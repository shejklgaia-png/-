shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// 背中の噴射。長さ、広がる速さ、強さは back_thruster_fx.gd のまま。1つの形の中に4種類が入り、1回で描く。
// UV2.x = 0:炎の筒 1:噴射口の奥の円盤 2:点火の輪 3:火の筋 / UV2.y = 1つごとの乱れ(0〜1)
// 芯(core=1)は、細くなった所が白く光る衝撃の節(ショックダイヤモンド)。外側は渦を巻く青い炎。
render_mode unshaded, cull_back, blend_premul_alpha, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform vec4 flame_tint : source_color = vec4(0.2, 0.76, 1.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float burst : hint_range(0.0, 1.0) = 0.0;
uniform float melee_sustain : hint_range(0.0, 1.0) = 0.0;
uniform float tube_length = 0.65;
uniform float phase_offset = 0.0;
uniform float core = 0.0;
uniform float since = 9.0;          // 点火してからの秒
varying float along;
varying vec3 face;
varying flat vec2 kind;

void vertex() {
    kind = UV2;
    vec3 p = VERTEX;
    along = UV.y;
    face = vec3(0.0, 0.0, 1.0);
    if (UV2.x < 0.5) {
        float flutter = sin(TIME * 17.0 + along * 18.0 + phase_offset);
        float flutter2 = cos(TIME * 23.0 + along * 13.0 + phase_offset * 1.7);
        // 芯は、節ごとに太さが変わる。外側は、根元でふくらんで先が細い
        float cells = cos(along * (26.0 - 5.0 * melee_sustain) + 0.5);
        p.xy *= mix(1.0 + 0.10 * along * sin(TIME * 20.0 + along * 11.0), 1.0 - 0.34 * cells * (1.0 - along), core);
        p.xy *= 1.0 + mix(14.0, 4.0, core) * burst * smoothstep(0.0, 0.25, along);
        p.xy *= mix(mix(1.10 + 1.15 * along - 2.20 * along * along, 1.05 - 0.90 * along, core), 1.0, burst);
        p.xy += along * along * 0.018 * vec2(flutter, flutter2);
        p.z *= (1.12 + 0.28 * burst * along) * (1.0 + 0.65 * melee_sustain * along);
        face = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
        VERTEX = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
    } else if (UV2.x < 1.5) {
        VERTEX = (MODELVIEW_MATRIX * vec4(p.xy * (0.060 + 0.012 * strength), 0.006, 1.0)).xyz;
    } else if (UV2.x < 2.5) {
        // 点火の輪。2つが順に広がって後ろへ流れる
        float t = clamp((since - UV2.y * 0.10) / 0.30, 0.0, 1.0);
        along = t;
        float wide = (0.05 + (0.31 - 0.09 * UV2.y) * (1.0 - (1.0 - t) * (1.0 - t))) * step(0.0001, t) * step(t, 0.9999);
        VERTEX = (MODELVIEW_MATRIX * vec4(p.xy * wide, 0.05 + (0.30 + 0.50 * UV2.y) * t, 1.0)).xyz;
    } else {
        // 火の筋。根元で生まれ、後ろへ流れて消える。幅はカメラの方を向く
        float seed = UV2.y;
        float wild = fract(seed * 47.31);
        float t = fract(TIME * (1.9 + 1.5 * wild) + seed * 13.7);
        along = t;
        float turn = seed * 39.7 + TIME * 1.5;
        float away = (0.018 + (0.030 + 0.085 * wild) * t) * (1.0 + 6.0 * burst * t);
        vec3 spot = vec3(cos(turn) * away, sin(turn) * away, 0.03 + tube_length * (1.75 + 0.8 * melee_sustain) * t);
        vec3 way = normalize((MODELVIEW_MATRIX * vec4(cos(turn) * (0.12 + burst), sin(turn) * (0.12 + burst), 1.0, 0.0)).xyz);
        vec3 mid = (MODELVIEW_MATRIX * vec4(spot, 1.0)).xyz;
        vec3 side = normalize(cross(way, mid) + vec3(0.00001, 0.0, 0.0));
        float live = strength * (1.0 - t);
        VERTEX = mid + way * p.y * (0.030 + 0.065 * wild) * (0.4 + live) + side * p.x * 0.0050 * (0.35 + 0.65 * live);
    }
}

float dice(vec2 p) {
    p = fract(p * vec2(0.1031, 0.1373));
    p += dot(p, p.yx + 19.19);
    return fract((p.x + p.y) * p.x * 7.0);
}

float flow(vec2 p, float round_trip) {
    vec2 c = floor(p);
    vec2 f = p - c;
    f = f * f * (3.0 - 2.0 * f);
    float x0 = mod(c.x, round_trip);
    float x1 = mod(c.x + 1.0, round_trip);
    return mix(mix(dice(vec2(x0, c.y)), dice(vec2(x1, c.y)), f.x), mix(dice(vec2(x0, c.y + 1.0)), dice(vec2(x1, c.y + 1.0)), f.x), f.y);
}

void fragment() {
    vec3 light;
    float cover;
    vec2 q = UV * 2.0 - 1.0;
    const vec3 DEEP = vec3(0.010, 0.170, 0.700);
    const vec3 ICE = vec3(0.560, 0.900, 1.000);
    if (kind.x > 2.5) {
        float line = (1.0 - q.y * q.y) * (1.0 - abs(q.x));
        light = mix(flame_tint.rgb, vec3(0.92, 0.985, 1.0), 1.0 - along) * line * strength * (1.0 - along * along) * 1.5;
        cover = 0.0;
    } else if (kind.x > 1.5) {
        float r = length(q);
        float band = smoothstep(0.84, 0.955, r) * (1.0 - smoothstep(0.965, 1.0, r));
        float left = (1.0 - along) * (1.0 - along) * (1.0 - along);
        light = mix(flame_tint.rgb, ICE, band) * band * 0.70 * left;
        cover = band * left * 0.20;
    } else if (kind.x > 0.5) {
        // 噴射口の奥。回る羽根の向こうで燃えている
        float r = length(q);
        float a = atan(q.y, q.x);
        float vane = smoothstep(0.10, 0.45, abs(sin(a * 5.0 + r * 1.6 - TIME * 9.0)));
        float hot = exp(-r * r * 3.0) + 0.55 * smoothstep(0.14, 0.02, abs(r - 0.78)) * (0.35 + 0.65 * vane);
        float disc = 1.0 - smoothstep(0.94, 1.0, r);
        light = mix(flame_tint.rgb * 0.8, vec3(0.92, 0.985, 1.0), clamp(hot, 0.0, 1.0)) * (0.25 + 0.95 * hot) * (0.55 + 0.45 * vane) * disc * strength;
        cover = disc * strength * 0.55;
    } else {
        float t = mod(TIME, 64.0);
        float middle = abs(normalize(face).z);      // 筒の真ん中ほど厚い
        float swirl = UV.x + along * 0.30;
        float lick = flow(vec2(swirl * 7.0 + t * 1.0, along * 2.0 - t * 6.0 + phase_offset * 7.0), 7.0) * 0.60
            + flow(vec2(swirl * 17.0 - t * 1.0, along * 4.5 - t * 11.0 + phase_offset * 3.0), 17.0) * 0.40;
        if (core > 0.5) {
            float cells = 0.5 + 0.5 * cos(along * (26.0 - 5.0 * melee_sustain) + 0.5);
            float left = 1.0 - along;
            float node = smoothstep(0.30, 0.95, cells) * (0.35 + 0.65 * left);      // 細くなった所が、白く光る
            float root = smoothstep(0.13, 0.0, along);
            float body = left * 1.35 - lick * (0.18 + 0.85 * along) - 0.10;
            float shape = smoothstep(0.0, 0.16, body) * smoothstep(0.05, 0.75, middle);
            float hot = clamp(node * smoothstep(0.30, 0.80, middle) + root, 0.0, 1.0);
            light = mix(vec3(0.060, 0.420, 0.950), vec3(0.95, 0.99, 1.0), hot) * shape * (0.38 + 0.95 * hot);
            cover = shape * (0.12 + 0.70 * hot);
            light *= 1.0 - 0.55 * burst * smoothstep(0.05, 0.25, along);
        } else {
            float body = (1.0 - along) * 1.30 - lick * (0.30 + 1.10 * along + 0.55 * burst) + (middle - 0.55) * 0.35;
            float shape = smoothstep(0.02, 0.30, body);
            float inside = smoothstep(0.40 + 0.25 * burst, 0.80 + 0.25 * burst, body);
            float thread = smoothstep(0.50, 0.72, lick) * (1.0 - along * 0.5);      // 流れる明るい筋
            float rim = (1.0 - middle) * (1.0 - middle);
            light = mix(DEEP, flame_tint.rgb, inside * 0.55 + thread * 0.65) * (0.16 + 0.24 * inside + 0.62 * thread + 0.40 * rim) * shape;
            light += ICE * rim * thread * 0.40 * shape;
            cover = shape * (0.06 + 0.10 * inside + 0.10 * thread);
            // 広がった傘は、縁と筋だけを光らせ、真ん中は透かす(自機を隠さない)
            light *= mix(1.0, 0.10 + 1.10 * rim + 0.55 * thread * thread, burst * smoothstep(0.03, 0.25, along));
        }
        // 一気に広がる間は、根元だけを濃くし、まわりは薄い縁で見せる(自機を隠さない)
        float thin = (1.0 - 0.76 * burst) * (1.0 + 0.25 * melee_sustain);
        light *= strength * thin;
        cover *= strength * thin * (1.0 - 0.6 * burst);
    }
    if (max(light.g, light.b) < 0.004) discard;
    ALBEDO = light;
    ALPHA = clamp(cover, 0.0, 0.85);
}
