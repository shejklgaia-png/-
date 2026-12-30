shader_type spatial;
// カイトのハイ版の灯り。バイザーだけは塗りを変え、暗いガラスの奥で目が光るように描く。半透明は使わず、奥の位置は視線をガラスの中へ伸ばして求める。ほかの灯りは kite_lamp_join と同じ。
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec4 joint_rows[288];
uniform float power = 1.0;
const float DEPTH_IN = 0.045;      // 目の深さ(m)
uniform int visor = -1;      // 頭の部品の番号
varying flat vec3 tint;
varying flat vec4 glow;
varying flat float glass;      // 0 ふつうの灯り、1 バイザーのガラス、2 その枠
varying vec3 at_head;
varying vec3 from_eye;

void vertex() {
    int k = int(CUSTOM0.w + 0.5) * 3;
    vec4 at = vec4(VERTEX, 1.0);
    VERTEX = vec3(dot(joint_rows[k], at), dot(joint_rows[k + 1], at), dot(joint_rows[k + 2], at));
    NORMAL = vec3(dot(joint_rows[k].xyz, NORMAL), dot(joint_rows[k + 1].xyz, NORMAL), dot(joint_rows[k + 2].xyz, NORMAL));
    glass = int(CUSTOM0.w + 0.5) == visor ? (CUSTOM1.g > 0.6 ? 1.0 : 2.0) : 0.0;
    vec3 away = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - vec3(joint_rows[k].w, joint_rows[k + 1].w, joint_rows[k + 2].w);
    at_head = at.xyz;
    from_eye = at.xyz - (joint_rows[k].xyz * away.x + joint_rows[k + 1].xyz * away.y + joint_rows[k + 2].xyz * away.z);
    tint = CUSTOM0.rgb;
    glow = CUSTOM1;
}

// 奥にある2本の目。中央へ下がる細い光で、そこからの遠さを返す
float eye_gap(vec3 p) {
    vec2 q = vec2(abs(p.x), p.y);
    const vec2 a = vec2(0.006, -0.026);
    const vec2 b = vec2(0.066, 0.010);
    return length(q - a - (b - a) * clamp(dot(q - a, b - a) / dot(b - a, b - a), 0.0, 1.0));
}

void fragment() {
    METALLIC = 0.0;
    if (glass > 0.5) {
        vec3 into = normalize(from_eye);
        float gap = eye_gap(at_head + into * DEPTH_IN);
        float lit = exp(-gap * 24.0) * power;
        vec3 back = reflect(-VIEW, NORMAL);
        float shine = smoothstep(0.30, 0.36, back.y) - smoothstep(0.44, 0.50, back.y);      // 細い映り込み。向きで動く
        float side = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.0);
        vec3 deep = glass < 1.5 ? vec3(0.03, 0.13, 0.18) : vec3(0.05, 0.08, 0.11);
        vec3 seen = mix(deep, vec3(0.24, 0.80, 0.96), clamp(lit * (glass < 1.5 ? 1.25 : 0.55), 0.0, 1.0));
        seen = mix(seen, vec3(0.93, 1.0, 1.0), glass < 1.5 ? smoothstep(0.014, 0.006, gap) * clamp(power, 0.0, 1.0) : 0.0);
        ALBEDO = vec3(0.0);
        ROUGHNESS = 1.0;
        SPECULAR = 0.0;
        EMISSION = seen + vec3(0.55, 0.66, 0.72) * (shine * 0.55 + side * 0.30);
    } else {
        ALBEDO = tint;
        ROUGHNESS = glow.w;
        EMISSION = glow.rgb * power;
    }
}
