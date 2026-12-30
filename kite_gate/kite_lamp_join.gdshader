shader_type spatial;
// カイトの灯りと噴射口。全部の関節を1枚で描く(kite_look.gd)。塗りは元の材質(StandardMaterial3D)と同じ。
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec4 joint_rows[288];
uniform float power = 1.0;
varying flat vec3 tint;
varying flat vec4 glow;

void vertex() {
    int k = int(CUSTOM0.w + 0.5) * 3;
    vec4 at = vec4(VERTEX, 1.0);
    VERTEX = vec3(dot(joint_rows[k], at), dot(joint_rows[k + 1], at), dot(joint_rows[k + 2], at));
    NORMAL = vec3(dot(joint_rows[k].xyz, NORMAL), dot(joint_rows[k + 1].xyz, NORMAL), dot(joint_rows[k + 2].xyz, NORMAL));
    tint = CUSTOM0.rgb;
    glow = CUSTOM1;
}

void fragment() {
    ALBEDO = tint;
    METALLIC = 0.0;
    ROUGHNESS = glow.w;
    EMISSION = glow.rgb * power;
}
