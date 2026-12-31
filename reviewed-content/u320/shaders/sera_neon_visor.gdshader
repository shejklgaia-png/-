shader_type spatial;
// RENDER_POLICY: opaque; depth_test=on
// 黒いバイザー。表面の鋭い映り込みと、奥で光る目の帯(視線でずれて、奥にあると分かる)。
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;
uniform vec4 body_tint : source_color = vec4(0.01, 0.01, 0.015, 1.0);
uniform vec4 glow_tint : source_color = vec4(1.0, 0.12, 0.52, 1.0);
uniform float eye_glow = 0.0; // 目の光: 1=あり、0=なし(黒いバイザーだけ)
varying vec3 v_local;
varying vec3 v_eye;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"

void vertex() {
    v_local = VERTEX;
    v_eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
    vec3 n = normalize(NORMAL);
    n = dot(n, VIEW) < 0.0 ? -n : n;
    vec3 r = reflect(-VIEW, n);
    float edge = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
    // 目の帯: 面から3.5cm奥。左右へ少し上がり、中央で切れる
    vec3 d = normalize(v_local - v_eye);
    vec3 q = v_local + d * 0.035;
    float x = abs(q.x);
    float line = q.y - (0.036 + x * 0.20);
    float w = mix(0.0085, 0.0030, smoothstep(0.022, 0.080, x));
    float on = eye_glow * smoothstep(0.014, 0.022, x) * smoothstep(0.086, 0.070, x) * step(q.z, 0.02);
    float core = smoothstep(w, w * 0.35, abs(line)) * on;
    float halo = exp(-line * line * 1500.0) * smoothstep(0.0, 0.030, x) * smoothstep(0.110, 0.050, x) * eye_glow;
    vec3 col = body_tint.rgb * 0.7 + vec3(0.010, 0.008, 0.013) * (1.0 + n.y);
    col += glow_tint.rgb * (halo * 0.20 + core * 0.95) + vec3(0.75, 0.62, 0.70) * core * core * 0.8;
    float top = smoothstep(0.93, 0.985, dot(r, normalize(vec3(0.0, 0.80, 0.60))));
    float strip = smoothstep(0.10, 0.03, abs(abs(r.x) - 0.80)) * smoothstep(-0.7, 0.1, r.y);
    float sweep = smoothstep(0.0, 0.9, dot(r, normalize(vec3(-0.55, 0.60, 0.58))));
    col += vec3(0.62, 0.64, 0.70) * top * 0.55 + vec3(0.34, 0.36, 0.42) * strip * 0.55 + vec3(0.030, 0.030, 0.038) * sweep;
    // 透ける黒いガラスの厚み: 縁に灰色の帯、一番外に白い線
    col += vec3(0.15, 0.15, 0.17) * smoothstep(0.52, 0.62, edge) * (1.0 - smoothstep(0.84, 0.88, edge));
    col = mix(col, vec3(0.92, 0.93, 0.97), smoothstep(0.84, 0.92, edge));
    ALBEDO = sera_far_side(col);
}
