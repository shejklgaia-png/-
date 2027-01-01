shader_type spatial;
// 無印専用。床の頂点色・距離の霞・深度は共通の床と同じ。
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/bittaran_works_glass.gdshaderinc"
uniform vec3 haze_color = vec3(0.5);
uniform vec2 haze_range = vec2(16.0, 120.0);
varying vec3 world_point;
void vertex() {
    world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    float away = length(world_point.xz - CAMERA_POSITION_WORLD.xz);
    float haze = clamp((away - haze_range.x) / (haze_range.y - haze_range.x), 0.0, 1.0);
    vec2 p = world_point.xz;
    vec3 tile = works_roof(COLOR.rgb, p, vec2(p.x + 0.42*p.y, p.y - 0.18*p.x), 1.0);
    ALBEDO = mix(haze_color, tile, (1.0-haze)*(1.0-haze));
}
