shader_type spatial;
// 風防とレンズ。不透明のまま1枚で描き、奥の座席、計器、灯りは、見る向きの線を機体の中へのばして計算する。手前には動く映り込みを重ねる。
// UV2.x: 0 風防 / 1 機首の灯り / 2 顎の照準器
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.060, 0.090, 0.130);
uniform vec3 mid : source_color = vec3(0.22, 0.32, 0.42);
uniform vec3 sky : source_color = vec3(0.72, 0.80, 0.86);
uniform vec3 lamp : source_color = vec3(1.0, 0.24, 0.12);
varying vec3 at;
varying vec3 way;
varying vec3 look;
varying flat float kind;

void vertex() {
    at = VERTEX / 1.2;
    way = NORMAL;
    kind = UV2.x;
    mat4 inside = inverse(MODEL_MATRIX);
    if (PROJECTION_MATRIX[3][3] > 0.5) {
        look = -(inside * vec4(INV_VIEW_MATRIX[2].xyz, 0.0)).xyz;
    } else {
        look = VERTEX - (inside * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
    }
}

float ball(vec3 p, vec3 d, vec3 c, vec3 r) {
    vec3 o = (p - c) / r;
    vec3 q = d / r;
    float a = dot(q, q);
    float b = dot(o, q);
    float h = b * b - a * (dot(o, o) - 1.0);
    return h < 0.0 ? 99.0 : (-b - sqrt(h)) / a;
}

// 操縦席の中。座席2つと計器台を、丸い塊で表す
vec3 cabin(vec3 p, vec3 d) {
    vec3 c[6] = {vec3(0.0, 0.19, 1.02), vec3(0.0, 0.365, 1.01), vec3(0.0, 0.35, 0.60), vec3(0.0, 0.535, 0.59), vec3(0.0, 0.05, 1.37), vec3(0.0, 0.24, 0.84)};
    vec3 r[6] = {vec3(0.125, 0.16, 0.06), vec3(0.065, 0.060, 0.045), vec3(0.135, 0.18, 0.06), vec3(0.070, 0.062, 0.045), vec3(0.20, 0.085, 0.07), vec3(0.17, 0.075, 0.05)};
    float near = 99.0;
    int pick = -1;
    for (int i = 0; i < 6; i++) {
        float t = ball(p, d, c[i], r[i]);
        if (t > 0.0 && t < near) {
            near = t;
            pick = i;
        }
    }
    vec3 back = mix(deep, mid, 0.15 + 0.45 * smoothstep(-0.1, 0.5, p.y + d.y * 0.3));
    if (pick < 0) {
        return back;
    }
    vec3 q = p + d * near;
    vec3 n = normalize((q - c[pick]) / (r[pick] * r[pick]));
    float lit = smoothstep(0.30, 0.36, n.y * 0.8 + n.z * 0.35);
    vec3 tone = mix(vec3(0.030, 0.035, 0.045), vec3(0.145, 0.165, 0.185), lit);
    if (pick < 4) {      // 計器の明かりが、座席の下の前側へ返る
        tone += vec3(0.02, 0.17, 0.17) * smoothstep(0.2, 0.7, n.z) * smoothstep(0.12, -0.10, q.y - c[pick].y);
    } else {             // 計器台の上の縁の小さな灯り
        tone += vec3(0.06, 0.42, 0.40) * smoothstep(0.62, 0.70, n.y) * step(0.5, fract(q.x * 14.0));
    }
    return tone;
}

void fragment() {
    vec3 n = normalize(NORMAL);
    vec3 ray = normalize(VERTEX);
    vec3 r = mat3(INV_VIEW_MATRIX) * reflect(ray, n);
    vec3 d = normalize(look);
    float rim = pow(1.0 - clamp(dot(-ray, n), 0.0, 1.0), 3.0);
    vec3 paint;
    if (kind < 0.5) {
        // 青灰色のガラス。窓の面ごとに明るさを変え、上は空の色、下は暗く。中の座席は薄く透かす
        float top = smoothstep(0.55, 0.75, way.y);
        float pane = at.z < 0.97 ? 0.10 : (at.z < 1.355 ? -0.04 : 0.07);
        float tone = 0.20 + 0.42 * smoothstep(-0.10, 0.58, at.y + (at.z - 0.97) * 0.62) + pane + 0.10 * top + 0.12 * r.y;
        vec3 glass = mix(vec3(0.115, 0.165, 0.220), vec3(0.570, 0.675, 0.760), clamp(tone, 0.0, 1.0));
        // 映った地面。下の側は暗く、境は折れ線
        float ground = at.y + (at.z - 0.97) * 0.14 + 0.07 * abs(fract(at.z * 2.3 + at.x * 1.6 + r.x * 0.5) * 2.0 - 1.0) + r.y * 0.10;
        glass = mix(vec3(0.120, 0.170, 0.225), glass, 0.18 + 0.82 * smoothstep(0.235, 0.265, ground));
        vec3 room = cabin(at, d);
        float lamps = smoothstep(0.10, 0.30, room.g - room.r);
        paint = mix(glass, room, 0.26);
        paint = mix(paint, room * 1.25 + 0.06, lamps * 0.38);
        // 雲の縁のように折れた、斜めの映り込み。見る向きで流れる
        float slope = r.y * 1.10 + 0.55 * r.x + at.y * 0.34 + at.z * 0.22;
        float bend = 0.13 * abs(fract(at.z * 1.10 + at.y * 0.55 + r.x * 0.6) * 2.0 - 1.0);
        float upper = smoothstep(0.0, 0.05, slope - 1.62 - bend) * (1.0 - smoothstep(0.0, 0.05, slope - 2.02 - bend));
        float lower = smoothstep(0.0, 0.05, slope - 1.18 + bend);
        paint = mix(paint, mid, lower * 0.20);
        paint = mix(paint, sky, upper * 0.55);
        float front = smoothstep(0.50, 0.56, abs(way.y) * 0.75 + max(way.z, 0.0) * 0.5) * (1.0 - smoothstep(0.55, 0.65, abs(way.x)));
        float side = at.x * 4.2 + r.x * 0.9 + at.y * 0.22;
        float streak = smoothstep(-0.95, -0.90, side) * (1.0 - smoothstep(-0.34, -0.29, side));
        paint = mix(paint, sky, front * streak * 0.68);
        float flank = smoothstep(0.50, 0.62, abs(way.x));
        float cut = at.z * 1.05 + at.y * 1.25 + r.z * 0.35 + 0.05 * abs(fract(at.y * 2.6) * 2.0 - 1.0);
        float band = fract(cut * 0.95 + 0.18);
        float glint = smoothstep(0.08, 0.11, band) * (1.0 - smoothstep(0.42, 0.45, band)) + 0.55 * smoothstep(0.52, 0.55, band) * (1.0 - smoothstep(0.62, 0.65, band));
        paint = mix(paint, sky, flank * glint * 0.34);
        paint = mix(paint, sky, rim * 0.45);
    } else {
        bool eye = kind > 1.5;
        vec2 c = eye ? vec2(0.0, -0.125) : vec2(0.0, -0.305);
        vec2 half_size = eye ? vec2(0.050) : vec2(0.047, 0.043);
        vec2 q = (at.xy - c) / half_size;
        vec2 slide = d.xy / max(abs(d.z), 0.25);
        vec2 deep1 = q + slide * (eye ? 0.55 : 0.45);      // 奥にある物ほど大きくずれる
        vec2 deep2 = q + slide * (eye ? 1.10 : 0.35);
        if (eye) {
            float a = length(deep1);
            float b = length(deep2);
            paint = mix(vec3(0.06, 0.10, 0.16), vec3(0.015, 0.02, 0.03), smoothstep(0.62, 0.70, a));
            paint = mix(paint, vec3(0.16, 0.28, 0.40), smoothstep(0.50, 0.54, a) * (1.0 - smoothstep(0.60, 0.64, a)));
            paint = mix(paint, vec3(0.01, 0.012, 0.02), 1.0 - smoothstep(0.28, 0.33, b));
        } else {
            float core = length(deep1 * vec2(1.0, 1.15));
            paint = vec3(0.035, 0.012, 0.012) + lamp * 0.75 * exp(-core * core * 1.1) + lamp * 0.10 * (1.0 - smoothstep(0.6, 1.0, max(abs(deep2.x), abs(deep2.y))));
            paint = mix(paint, lamp, 1.0 - smoothstep(0.56, 0.64, core));
            paint = mix(paint, vec3(1.0, 0.80, 0.62), 1.0 - smoothstep(0.22, 0.30, core));
        }
        float gleam = q.x * 0.7 + q.y + r.x * 0.9 - r.y * 0.5;
        paint = mix(paint, sky, (smoothstep(0.50, 0.56, gleam) * (1.0 - smoothstep(0.82, 0.88, gleam))) * (eye ? 0.75 : 0.40));
        paint = mix(paint, sky, rim * 0.4);
    }
    ALBEDO = sera_far_side(clamp(paint, vec3(0.0), vec3(1.0)));
}
