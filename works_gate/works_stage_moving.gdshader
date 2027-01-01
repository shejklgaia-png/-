shader_type spatial;
// 白色工廠の動く設備。1枚の形の中の部品を、頂点の計算だけで動かす。8秒で1工程(台車が15度進み、止まり、腕が下りて溶接する)。
// CUSTOM0 = 位置か向き, 種類(1腕 2換気扇 3クレーン 4火花 5台車 6溶接の光 7つり下げ線の部品 8縁石の流れる灯り) / CUSTOM1 = 段や速さ
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
#include "res://works_gate/works_foundry.gdshaderinc"
uniform vec3 horizon = vec3(0.36, 0.42, 0.45);
uniform vec3 top = vec3(0.215, 0.267, 0.294);
uniform vec2 pose = vec2(0.72, 1.51);
varying vec3 tone;

void vertex() {
    vec3 p = VERTEX;
    float kind = CUSTOM0.w;
    float turn = fract(TIME * 0.125);
    float work = smoothstep(0.44, 0.54, turn) * (1.0 - smoothstep(0.88, 0.98, turn));
    float arc = smoothstep(0.54, 0.56, turn) * (1.0 - smoothstep(0.86, 0.88, turn));
    float beat = 0.62 + 0.38 * sin(TIME * 53.0 + MODEL_MATRIX[0].x * 9.0) * sin(TIME * 31.0 + MODEL_MATRIX[0].z * 7.0);
    // 溶接しながら、当てる所が横へ少しずつ動く
    float sweep = (turn - 0.71) * 0.32 * arc;
    float glow = 0.0;
    float lit = 1.0;
    if (kind < 1.5) {
        float level = CUSTOM1.x;
        float idle = sin(TIME * 0.9 + MODEL_MATRIX[0].x * 5.0) * 0.02;
        float upper = mix(pose.x * 0.35 + idle, pose.x, work);
        float fore = mix(pose.y * 0.80 - idle, pose.y, work);
        if (level > 2.5) {
            float c = cos(fore);
            float s = sin(fore);
            float y = p.y - 5.375;
            p.y = 5.375 + y * c - p.z * s;
            p.z = y * s + p.z * c;
        }
        if (level > 1.5) {
            float c = cos(upper);
            float s = sin(upper);
            float y = p.y - 1.9375;
            p.y = 1.9375 + y * c - p.z * s;
            p.z = y * s + p.z * c;
        }
        float face = CUSTOM0.y;
        if (level > 0.5) {
            face += (sweep + (1.0 - work) * 0.55 * sin(turn * 6.2832)) * CUSTOM1.y;
        }
        float c = cos(face);
        float s = sin(face);
        p = vec3(p.x * c + p.z * s + CUSTOM0.x, p.y, p.z * c - p.x * s + CUSTOM0.z);
    } else if (kind < 2.5) {
        vec3 q = p - CUSTOM0.xyz;
        float c = cos(CUSTOM1.y);
        float s = sin(CUSTOM1.y);
        q = vec3(q.x * c + q.z * s, q.y, q.z * c - q.x * s);
        float a = TIME * CUSTOM1.x;
        float d = cos(a);
        float e = sin(a);
        q = vec3(q.x * d - q.y * e, q.x * e + q.y * d, q.z);
        p = CUSTOM0.xyz + vec3(q.x * c - q.z * s, q.y, q.z * c + q.x * s);
    } else if (kind < 3.5) {
        float a = TIME * CUSTOM1.y * 6.2832 * 0.25;
        p += CUSTOM0.xyz * sin(a);
        p.y += CUSTOM1.x * CUSTOM1.w * sin(a * 2.0 + 1.0);
    } else if (kind < 4.5) {
        // 火花。源から飛び、落ちて消える。止まっている間は面をつぶして描かない
        float t = fract(TIME * 1.9 + CUSTOM1.w);
        float age = t * 0.62;
        vec3 fly = CUSTOM1.xyz * age + vec3(0.0, -4.9 * age * age, 0.0);
        p = p * (1.0 - t) * arc * 1.6 + CUSTOM0.xyz + fly * arc;
        p.y = max(p.y, 0.0);
        glow = 1.0;
    } else if (kind < 5.5) {
        // 台車。1工程で15度進む。45度(3台分)で元の並びに重なる
        float a = -(mod(floor(TIME * 0.125), 3.0) + smoothstep(0.0, 0.42, turn)) * 0.2617994;
        float c = cos(a);
        float s = sin(a);
        p = vec3(p.x * c + p.z * s, p.y, p.z * c - p.x * s);
    } else if (kind > 7.5) {
        // 縁石の灯り。明るい所が輪に沿って走る。ふだんは暗い
        float run = fract(CUSTOM1.x - TIME * 0.22);
        lit = 0.10 + 0.90 * smoothstep(0.72, 0.98, run);
        glow = 0.6 * lit;
    } else if (kind > 6.5) {
        // つり下げ線。3種類で15度の並びなので、15度進むごとに元へ戻っても見分けがつかない
        float a = -fract(TIME / 12.0) * 0.2617994;
        float c = cos(a);
        float s = sin(a);
        p = vec3(p.x * c + p.z * s, p.y, p.z * c - p.x * s);
    } else {
        p = p * arc * (0.55 + 0.75 * beat) + CUSTOM0.xyz;
        glow = 1.0;
    }
    VERTEX = p;
    vec3 gap = (MODEL_MATRIX * vec4(p, 1.0)).xyz - CAMERA_POSITION_WORLD;
    float away = length(gap);
    float high = clamp(gap.y / away * 4.2, 0.0, 1.0);
    vec3 air = mix(horizon, top, high * (2.0 - high));
    float haze = (1.0 - exp(-away * away * 0.000118)) * (1.0 - 0.8 * glow);
    if (COLOR.a < 0.25) {
        haze *= 0.55;
    }
    tone = mix(COLOR.rgb * lit, air, haze);
}

void fragment() {
    ALBEDO = furnace_air ? works_air(tone, CAMERA_POSITION_WORLD, mat3(INV_VIEW_MATRIX)*VERTEX, TIME) : tone;
}
