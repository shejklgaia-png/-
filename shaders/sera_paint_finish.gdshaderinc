// 塗装の「質感」。選んだ区分だけに使い、選んでいない材質のシェーダーには入らない（scripts/sera_paint_finish.gd）。
// 映り込みは見る向きと位置から計算する。画像、画面の読み取り、追加の描画は使わない。
// 1 マット / 2 光沢 / 3 メタル / 4 強いメタル / 5 偏光
uniform int finish_style = 0;
uniform int zone_style[8];

// 上は空、下は床。地平線の明暗の段が、磨いた金属に見える決め手。x = 明るさ、y = 灯りの帯。
vec2 sera_finish_room(vec3 r, vec3 at, float blur) {
    float h = r.y + 0.10 + 0.12 * sin(at.y * 2.1 - 1.2); // 波にして、高い所や遠い所でも一色にならない
    float edge = 0.015 + blur * 0.42 + fwidth(h);
    float sky = mix(1.15, 0.44, smoothstep(0.02, 0.80, h));
    float ground = mix(0.30, 0.56, smoothstep(-0.04, -0.70, h));
    float tone = mix(ground, sky, smoothstep(-edge, edge, h));
    // 天井に並ぶ細長い灯り。機体やカメラが動くと流れる。
    float s = r.x * 0.95 + r.z * 0.34 + (at.x + at.z * 0.6) * 0.42 + at.y * 0.36 + h * 0.30;
    float soft = 0.02 + blur * 0.20 + fwidth(s);
    float lamp = smoothstep(0.11 + soft, 0.11 - soft, abs(fract(s) - 0.5));
    return vec2(tone, lamp * smoothstep(0.02, 0.16, h) * (1.0 - blur * 0.8));
}

vec3 sera_finish_hue(vec3 c, float turn) {
    const vec3 k = vec3(0.57735);
    float a = turn * TAU;
    return c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a));
}

vec3 sera_paint_finish(int style, vec3 pigment, vec3 normal_view, vec3 view, vec3 at, mat3 to_world, float clean) {
    vec3 n = normal_view.z < 0.0 ? -normal_view : normal_view;
    float lum = dot(pigment, vec3(0.30, 0.60, 0.10));
    float ink = smoothstep(0.004, 0.05, lum); // 溝と墨は光らせない
    float key = dot(n, normalize(vec3(-0.71, 0.73, 0.44)));
    float face = clamp(dot(n, view), 0.0, 1.0);
    float rim = pow(1.0 - face, 3.0);
    if (style == 1) {
        float wrap = 0.60 + 0.34 * smoothstep(-0.55, 0.95, key);
        return mix(vec3(lum), pigment, 0.82) * wrap + vec3(0.050, 0.051, 0.054) * ink * (1.0 - 0.7 * lum);
    }
    // 横は世界に、上下は画面に合わせる。回っても移動しても流れ、どの向きでも上が明るい。
    vec3 ray_view = reflect(-view, n);
    vec3 ray = to_world * ray_view;
    ray.y = mix(ray.y, ray_view.y, 0.6);
    if (style == 2) {
        vec2 room = sera_finish_room(ray, at, 0.0);
        float shade = 0.50 + 0.20 * smoothstep(-0.27, -0.18, key) + 0.22 * smoothstep(0.10, 0.18, key) + 0.12 * smoothstep(0.55, 0.61, key);
        vec3 base = pigment * shade;
        float coat = 0.10 + 0.55 * rim;
        return base * (1.0 - coat * 0.5) + (vec3(0.86, 0.94, 1.0) * room.x * coat + mix(vec3(0.62), pigment, 0.35) * room.y) * ink * clean;
    }
    if (style == 5) {
        vec2 room = sera_finish_room(ray, at, 0.35);
        float grey = 1.0 - smoothstep(0.05, 0.25, max(pigment.r, max(pigment.g, pigment.b)) - min(pigment.r, min(pigment.g, pigment.b)));
        // 正面の色から、斜めの面ほど別の色へ移る。無彩色は青緑から紫へ、色つきは隣の色あいへ（赤は赤紫、青は水色、金は赤）。
        float turn = smoothstep(0.05, 0.75, 1.0 - face + ray.x * 0.16);
        vec3 own = sera_finish_hue(pigment, turn * -0.19);
        vec3 film = mix(vec3(0.10, 0.62, 0.66), vec3(0.52, 0.20, 0.80), turn) * (0.22 + lum * 1.05);
        vec3 tint = clamp(mix(own, mix(pigment, film, 0.80), grey), vec3(0.0), vec3(1.0));
        return tint * (0.35 + 0.85 * room.x) + (vec3(0.45) * room.y + vec3(0.20, 0.24, 0.30) * rim) * ink * clean;
    }
    // 金属は、暗い塗りでも光を返す。色あいを保ったまま明るさを持ち上げ、下を向く面だけ沈める。
    float high = max(pigment.r, max(pigment.g, pigment.b));
    float lift = mix(1.0, pow(max(high, 0.02), style == 3 ? -0.22 : -0.30), ink);
    vec3 body = mix(vec3(lum), pigment, 1.12) * lift + vec3(0.030, 0.034, 0.042) * (1.0 - smoothstep(0.0, 0.35, lum)) * ink;
    body = max(body, vec3(0.0)) * mix(1.0, style == 3 ? 0.84 : 0.88, smoothstep(0.45, 0.90, lum)); // 白は銀になる。灯りの白を残すため
    if (style == 3) {
        // 磨きすぎない金属。境目のやわらかい明暗と、にじんだ灯りの帯が面を横切る。
        vec2 room = sera_finish_room(ray, at, 0.30);
        float tone = 0.05 + 0.90 * room.x + 0.26 * smoothstep(0.20, 0.95, key);
        return mix(pigment * 0.55, body * mix(vec3(0.84, 0.94, 1.10), vec3(1.0), tone) * tone
            + (mix(vec3(0.34), body * 0.55, 0.5) * room.y + vec3(0.14, 0.15, 0.17) * rim) * ink * clean, 0.25 + 0.75 * clean);
    }
    // 鏡のように、空・地平線の黒い帯・床をくっきり映す。白い塗りでも、白い面の隣は濃い灰まで落ちる。
    // 正面を向く大きな面にも帯が横切るよう、高さと左右の位置で映る所をずらす。
    float h = ray.y + 0.06 + (ray.x * 0.42 + ray.z * 0.16)
        + 0.17 * sin(dot(at, vec3(1.9, 2.3, -1.5)));
    float w = 0.012 + fwidth(h);
    float sky = mix(1.30, 0.34, smoothstep(0.06, 0.62, h));
    float floor_tone = mix(0.10, 0.42, smoothstep(-0.10, -0.62, h));
    float tone = mix(floor_tone, sky, smoothstep(-w, w, h));
    tone = mix(tone, 1.22, smoothstep(0.80 - w, 0.80 + w, h)); // 天井の灯り
    tone = mix(tone, 0.92, smoothstep(-0.66 + w, -0.66 - w, h)); // 床の照り返し
    tone *= 0.84 + 0.22 * smoothstep(-0.20, 0.30, key);
    vec3 cast = mix(vec3(0.72, 0.88, 1.16), vec3(1.0), smoothstep(0.15, 0.85, tone));
    vec3 metal = body * cast * tone;
    // 明るい所だけ、塗りの色を越えて白く抜ける。
    metal += mix(vec3(0.70), body, 0.35) * smoothstep(0.96, 1.22, tone) * 0.42 * ink * clean;
    metal += vec3(0.26, 0.29, 0.34) * rim * ink * clean;
    return mix(pigment * 0.55, metal, 0.25 + 0.75 * clean);
}
