shader_type spatial;
// 溜めの球へ吸い込まれる光の筋と、光線が床に当たった所の飛沫。1枚の形を、時間だけで動かす。
// CUSTOM0=(向きxyz、ずれ0〜1)、COLOR=色、UV=(太さ、長さ)、mode 0=吸い込み 1=飛沫
render_mode unshaded, cull_disabled, shadows_disabled;
uniform int mode = 0;
varying flat vec3 tone;
void vertex() {
    float t = fract(mod(TIME, 64.0) * (mode == 0 ? 1.75 : 2.5) + CUSTOM0.w);
    vec3 way = CUSTOM0.xyz;
    vec3 at;
    vec3 fly;
    float slim;
    float tall;
    if (mode == 0) {
        float far = 0.56 + 0.95 * (1.0 - t * t);
        at = way * far;
        fly = way;
        slim = smoothstep(0.0, 0.25, t);
        tall = 0.35 + 1.1 * t;
    } else {
        float age = t * 0.42;
        at = way * age * 7.0 + vec3(0.0, -9.0 * age * age, 0.0);
        fly = normalize(way * 7.0 + vec3(0.0, -18.0 * age, 0.0));
        slim = 1.0 - t;
        tall = 1.0 - 0.6 * t;
    }
    // 画面の側の座標で、筋の幅をこちらへ向ける
    vec3 spot = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
    vec3 along = normalize(mat3(MODELVIEW_MATRIX) * fly);
    vec3 side = normalize(cross(along, spot));
    float size = length(MODEL_MATRIX[1].xyz);
    spot += (along * VERTEX.y * UV.y * tall + side * VERTEX.x * UV.x * slim) * size;
    POSITION = PROJECTION_MATRIX * vec4(spot, 1.0);
    tone = COLOR.rgb;
}
void fragment() {
    ALBEDO = tone;
}
