shader_type spatial;
// 壊れたガトリング砲。表面に、焦げと、細い割れ目を重ねる。形は変えず、動かさない。
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform vec3 soot : source_color = vec3(0.045, 0.035, 0.032);
uniform vec3 ember : source_color = vec3(0.95, 0.36, 0.10);
varying vec3 spot;

float pick(vec3 p) {
    return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.55);
}

float cloud(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(pick(i), pick(i + vec3(1, 0, 0)), f.x), mix(pick(i + vec3(0, 1, 0)), pick(i + vec3(1, 1, 0)), f.x), f.y),
        mix(mix(pick(i + vec3(0, 0, 1)), pick(i + vec3(1, 0, 1)), f.x), mix(pick(i + vec3(0, 1, 1)), pick(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
    spot = VERTEX;
}

void fragment() {
    float burn = smoothstep(0.47, 0.60, cloud(spot * 3.1 + 4.0));
    float crack = 1.0 - smoothstep(0.012, 0.030, abs(cloud(spot * 5.5 + 9.0) - 0.5));
    crack *= smoothstep(0.50, 0.62, cloud(spot * 2.3 + 1.7));
    ALBEDO = mix(soot, ember, crack);
    ALPHA = max(burn * 0.72, crack);
}
