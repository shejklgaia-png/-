shader_type spatial;
// ボス戦の床・遠景・空。色は頂点に入れてあり、光の計算はしない。
// 頂点の色の透明度で役を分ける。1は床(カメラから離れるほど地平の色へ溶かす)、0は遠景、0.5は空(カメラに付いて動く)。
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 haze_color = vec3(0.5);
uniform vec2 haze_range = vec2(16.0, 120.0);
varying vec3 world_point;

void vertex() {
    if (abs(COLOR.a - 0.5) < 0.2) {
        VERTEX += CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
    }
    world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    float away = length(world_point.xz - CAMERA_POSITION_WORLD.xz);
    float haze = clamp((away - haze_range.x) / (haze_range.y - haze_range.x), 0.0, 1.0);
    haze = (1.0 - (1.0 - haze) * (1.0 - haze)) * step(0.75, COLOR.a);
    ALBEDO = mix(COLOR.rgb, haze_color, haze);
}
