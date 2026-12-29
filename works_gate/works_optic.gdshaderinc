// 光学部品の奥行き。三角形を増やさず、表面から奥の部品までの距離を画素ごとに計算して描く。見る向きが変わると、奥ほど大きくずれて見える。
// 使う場所: 1=ビットタランの目(前玉の奥の筒・9枚の絞り・受光部) 2=砲口(加速の輪が並ぶ筒) 3=セラのバイザー(硝子の奥の受像器)
// 座標は関節ごとの部品の座標。目と砲口は +Z が前、バイザーは -Z が前。
uniform float optic = 0.0;
uniform float iris = 0.62;          // 絞りの開き 0〜1
uniform float focus = 0.0;          // ピント環の回転(rad)
uniform float charge = 0.0;         // 砲の溜め 0〜1

float works_ring(float r, float at, float wide, float soft) {
    return 1.0 - smoothstep(wide, wide + soft, abs(r - at));
}

// 明るい所の色。0=濃い青 1=ほぼ白
vec3 works_blue(float t) {
    vec3 low = mix(vec3(0.012, 0.045, 0.190), vec3(0.060, 0.290, 0.860), smoothstep(0.0, 0.45, t));
    return mix(mix(low, vec3(0.300, 0.720, 1.000), smoothstep(0.40, 0.72, t)), vec3(0.930, 0.985, 1.000), smoothstep(0.72, 1.0, t));
}

vec3 works_eye(vec3 p, vec3 ray, vec3 n, float power) {
    const float WALL = 0.198;
    const float BLADE_Z = -0.012;
    const float CORE_Z = -0.120;
    const float SEG = 0.69813;                                     // 360度 / 9枚
    vec3 d = refract(ray, n, 0.74);                                // 前玉で内側へ曲がる
    float start = length(p.xy);
    vec2 q = p.xy + d.xy * ((BLADE_Z - p.z) / min(d.z, -0.12));    // 絞りの面に当たる所
    float r = length(q);
    float wide = mix(0.038, 0.150, iris);
    float turn = atan(q.y, q.x) + (1.0 - iris) * 1.15;
    float across = r * cos(mod(turn + SEG * 0.5, SEG) - SEG * 0.5);
    float soft = clamp(fwidth(r) * 1.2, 0.0008, 0.02);
    float live = clamp(power, 0.0, 1.0);
    // 羽根。縁は、瞳の角から外へ伸びる接線
    float place = (turn - acos(clamp(wide / max(r, wide), 0.0, 1.0))) / SEG;
    float leaf = floor(place);
    float side = place - leaf;
    float metal = 0.5 + 0.5 * cos(leaf * SEG - 2.2 - ray.x * 2.0);
    vec3 blade = mix(vec3(0.030, 0.040, 0.066), vec3(0.200, 0.250, 0.330), metal * (0.30 + 0.70 * smoothstep(0.0, 0.50, side)));
    blade += vec3(0.340, 0.460, 0.580) * (1.0 - smoothstep(0.0, 0.060 + soft * 5.0, side)) * (0.40 + 0.60 * metal);
    float leak = exp(-(across - wide) * 40.0);                     // 瞳から漏れる光
    blade += works_blue(0.46) * leak * 0.80 * live;
    vec2 pin = vec2(cos((leaf + 0.62) * SEG), sin((leaf + 0.62) * SEG)) * 0.176;      // 羽根の軸
    vec2 flat_q = vec2(cos(turn), sin(turn)) * r;
    float hub = 1.0 - smoothstep(0.0085, 0.0085 + soft, length(flat_q - pin));
    blade = mix(blade, vec3(0.330, 0.400, 0.480), hub * 0.85);
    // 瞳の奥。後ろの玉の縁、光る輪、受光部
    vec2 far = p.xy + d.xy * ((CORE_Z - p.z) / min(d.z, -0.12));
    float s = length(far);
    float glow = 0.60 * exp(-s * s * 90.0) + 0.62 * (1.0 - smoothstep(0.030, 0.046, s)) + 0.20;
    glow += 0.26 * works_ring(s, 0.076, 0.004, 0.006) + 0.12 * works_ring(s, 0.108, 0.003, 0.006);
    glow -= 0.18 * works_ring(s, 0.056, 0.005, 0.006);
    vec3 deep = works_blue(clamp(glow, 0.0, 1.0) * mix(0.18, 1.0, live));
    vec3 seen = mix(deep, blade, smoothstep(wide - soft, wide + soft, across));
    // 筒の内側。光を殺す段が並ぶ
    float hit = clamp((WALL - start) / max(r - start, 0.0001), 0.0, 1.0);
    float down = mix(p.z, BLADE_Z, hit);
    float step_ = abs(fract(down * 62.0) - 0.5) * 2.0;
    vec3 wall = mix(vec3(0.020, 0.028, 0.050), vec3(0.085, 0.125, 0.200), smoothstep(0.35, 0.65, step_)) + works_blue(0.40) * 0.22 * live * (1.0 - smoothstep(0.0, 0.07, down - BLADE_Z));
    seen = mix(seen, wall, smoothstep(WALL - soft, WALL + soft, r));
    return mix(seen, vec3(1.0), clamp((power - 1.0) * 0.12, 0.0, 0.55));
}

// 反射防止の膜の色。見る角度で青から紫へ移り、前玉の中に裏返しの明かりが2つ浮く
vec3 works_coating(vec3 p, vec3 ray, vec3 n) {
    float slant = 1.0 - clamp(dot(-ray, n), 0.0, 1.0);
    vec3 film = mix(vec3(0.05, 0.20, 0.34), vec3(0.24, 0.13, 0.42), smoothstep(0.15, 0.60, slant)) * (0.10 + 0.75 * slant * slant);
    vec2 g = p.xy + ray.xy * 0.16;
    float a = 1.0 - smoothstep(0.55, 1.0, length((g - vec2(-0.062, 0.078)) / vec2(0.048, 0.030)));
    float b = 1.0 - smoothstep(0.55, 1.0, length((g * -0.8 - vec2(-0.040, 0.066)) / vec2(0.026, 0.017)));
    return film + vec3(0.62, 0.82, 0.95) * a * 0.55 + vec3(0.40, 0.32, 0.75) * b * 0.45;
}

vec3 works_muzzle(vec3 p, vec3 ray, float power, float t) {
    const vec2 MID = vec2(0.0, 1.0822);
    vec2 q = p.xy - MID;
    vec2 v = ray.xy / max(-ray.z, 0.12);                           // 奥へ1進む間のずれ
    float a = dot(v, v) + 0.00001;
    float b = dot(q, v);
    float deep = (-b + sqrt(max(b * b + a * (0.0231 - dot(q, q)), 0.0))) / a;      // 筒の壁に当たる深さ(半径0.152)
    float line = deep * 11.0 + t * mix(0.0, 9.0, charge);
    float coil = abs(fract(line) - 0.5) * 2.0;
    float soft = clamp(fwidth(deep) * 22.0, 0.04, 0.9);
    float lit = smoothstep(0.62 - soft, 0.62 + soft, coil) * (1.0 - smoothstep(0.7, 1.0, soft));
    float fade = exp(-deep * mix(1.7, 0.8, charge));
    vec3 seen = mix(vec3(0.018, 0.050, 0.085), vec3(0.070, 0.480, 0.690), lit * mix(0.45, 1.0, charge)) * (0.30 + 0.70 * fade);
    vec2 end = q + v * 1.15;                                       // 奥の突き当たり
    float s = length(end);
    float eye = exp(-s * s * 60.0);
    seen = mix(seen, mix(vec3(0.10, 0.62, 0.85), vec3(0.86, 0.985, 1.0), eye), (1.0 - smoothstep(0.150, 0.158, s)) * mix(0.75, 1.0, charge));
    return seen * mix(0.20, 1.0 + 0.35 * charge, clamp(power, 0.0, 1.0));
}

// 硝子の奥の受像器。横一列に小さな玉が並ぶ梁。ふだんはかすかに見え、明かりがゆっくり左右へ動く
vec3 works_visor(vec3 p, vec3 ray, vec3 n) {
    const float CELL = 0.0215;
    vec3 d = refract(ray, n, 0.80);
    vec2 q = p.xy + d.xy * ((-0.098 - p.z) / max(d.z, 0.15));
    q.y -= 0.094;
    q.y -= q.x * q.x * 0.55;                                       // 梁は顔の丸みに沿う
    float soft = clamp(fwidth(q.y) * 1.3, 0.0008, 0.02);
    float reach = 1.0 - smoothstep(0.058, 0.092, abs(q.x));                  // 両端は奥の暗がりへ消える
    float beam = (1.0 - smoothstep(0.0120, 0.0120 + soft, abs(q.y))) * reach;
    float edge = works_ring(abs(q.y), 0.0126, 0.0006, soft) * reach;
    float id = floor(q.x / CELL + 0.5);
    float r = length(vec2(q.x - id * CELL, q.y));
    float scan = exp(-pow((id * CELL - 0.075 * sin(TIME * 1.1)) * 26.0, 2.0));
    float lens = 1.0 - smoothstep(0.0084, 0.0084 + soft, r);
    vec3 seen = vec3(0.040, 0.052, 0.064) * beam + vec3(0.070, 0.110, 0.130) * edge;
    seen = mix(seen, vec3(0.018, 0.026, 0.034), lens * reach);
    seen += vec3(0.090, 0.150, 0.175) * works_ring(r, 0.0080, 0.0006, soft) * reach;
    seen += mix(vec3(0.030, 0.100, 0.125), vec3(0.150, 0.420, 0.500), scan) * (1.0 - smoothstep(0.0030, 0.0030 + soft, r)) * reach;
    return seen;
}
