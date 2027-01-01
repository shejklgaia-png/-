shader_type spatial;
// 床専用。遠景と空は sera_battle_backdrop で描く。
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 haze_color = vec3(0.5);
uniform vec2 haze_range = vec2(16.0, 120.0);
varying vec3 world_point;

void vertex() {
    world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    float away = length(world_point.xz - CAMERA_POSITION_WORLD.xz);
    float haze = clamp((away - haze_range.x) / (haze_range.y - haze_range.x), 0.0, 1.0);
    haze = 1.0 - (1.0 - haze) * (1.0 - haze);
    ALBEDO = mix(COLOR.rgb, haze_color, haze);
}
