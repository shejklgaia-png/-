// 砲火と噴射の反射。合わせて2か所、照明ノード・画面の読み込みは不要。
uniform highp vec3 day_axis = vec3(0.0);
uniform vec3 day_tint = vec3(1.0);
uniform vec3 sky_fill = vec3(1.0);
uniform highp vec4 source_a = vec4(0.0);
uniform highp vec4 source_b = vec4(0.0);

vec3 reflected_light(vec4 emitter, vec3 point, vec3 n) {
    vec3 gap = emitter.xyz - point;
    float d2 = dot(gap, gap);
    float power = abs(emitter.w);
    float jet = 1.0 - step(0.0, emitter.w);
    float soft = mix(0.078, 0.21, jet) / (0.6 + power);
    float falloff = 1.0 / (1.0 + d2 * soft);
    float facing = max(0.0, dot(gap, n) * inversesqrt(d2 + 0.06));
    vec3 light_rgb = mix(vec3(1.0, 0.81, 0.53), vec3(0.27, 0.73, 1.0), jet);
    return light_rgb * (power * (0.16 + 0.84 * facing) * falloff * falloff);
}

vec3 bounce_light(vec3 point, vec3 n) {
    // 強い順に詰めるので、先頭が空なら発光源なし。
    if (source_a.w == 0.0) return vec3(0.0);
    vec3 glow = reflected_light(source_a, point, n);
    if (source_b.w != 0.0) glow += reflected_light(source_b, point, n);
    return glow / (1.0 + glow);
}

#ifndef DEMO_GROUND
// 装甲の面の明暗は広く、鋼の反射だけ細くする。黒い隙間と焦げには反射を乗せない。
vec3 demo_steel(vec3 paint, vec3 normal_view, vec3 view_point, mat4 to_world) {
    // 背景の太陽が登録されていない単体表示では従来の塗りを保つ。
    if (day_axis.y <= 0.0) return paint;
    vec3 n = mat3(to_world) * normal_view;
    vec3 eye = mat3(to_world) * normalize(-view_point);
    vec3 point = (to_world * vec4(view_point, 1.0)).xyz;
    float open_sky = smoothstep(-0.56, 0.90, n.y);
    float key = smoothstep(-0.27, 0.86, dot(n, day_axis));
    vec3 reflection = reflect(-eye, n);
    float strip = smoothstep(0.938, 0.993, dot(reflection, day_axis));
    float edge = 1.0 - clamp(dot(n, eye), 0.0, 1.0);
    float steel = smoothstep(0.033, 0.21, dot(paint, vec3(0.3, 0.59, 0.11)));
    vec3 shade = mix(vec3(0.79, 0.80, 0.84), sky_fill * 0.94 + 0.14, open_sky);
    vec3 body = paint * mix(shade, day_tint * 0.56 + 0.58, key);
    vec3 sheen = day_tint * (0.23 * strip + 0.17 * key * edge * edge);
    sheen += sky_fill * (0.045 * open_sky + 0.055 * edge * edge);
    vec3 returned = sheen + 0.65 * bounce_light(point, n);
    return body + returned * steel * clamp(1.0 - body, 0.0, 1.0);
}
#endif
