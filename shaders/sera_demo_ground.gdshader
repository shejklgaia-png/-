shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#define SERA_DEMO_LIGHT
#define DEMO_GROUND
#include "res://shaders/sera_demo_light.gdshaderinc"
uniform vec3 haze_color = vec3(0.5);
uniform vec2 haze_range = vec2(16.0, 120.0);
uniform vec4 weather;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying highp vec3 world_point;

void vertex() {
    world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    // 床が24mずつ移っても、雲の影と噴射の反射はその場に残す。
    vec3 path = world_point - CAMERA_POSITION_WORLD;
    float away = length(path.xz);
    vec2 along = normalize(day_axis.xz);
    vec2 crosswind = vec2(-along.y, along.x);
    vec2 deck = vec2(dot(world_point.xz, crosswind), dot(world_point.xz, along));
    float cloud = texture(grain, deck * vec2(0.025, 0.011) + vec2(TIME * weather.x, 0.34)).r;
    float wear = texture(grain, deck * vec2(0.32, 0.094)).r;
    float shade = weather.w * (1.0 - smoothstep(0.31, 0.66, cloud));
    vec3 fill = mix(vec3(1.03), sky_fill * 0.86, shade);
    vec3 paint = COLOR.rgb * (fill + day_tint * (0.13 * (1.0 - shade) + 0.10 * (wear - 0.5)));
    // 暖かい夕光は乾いた舗装に広く、雨雲の下の滑走路は細長く映り込む。
    vec3 ray = path / max(0.01, length(path));
    float shine = dot(reflect(ray, vec3(0.0, 1.0, 0.0)), day_axis);
    float band = smoothstep(0.76 + 0.12 * weather.z, 1.0, shine);
    float glint = smoothstep(0.942, 1.0, shine + 0.028 * (wear - 0.5));
    paint += day_tint * (0.06 * band + 0.19 * glint * weather.z) * (1.0 - 0.77 * shade) * (0.41 + wear);
    paint += 0.58 * bounce_light(world_point, vec3(0.0, 1.0, 0.0)) * (0.59 + wear * 0.50);
    float haze = smoothstep(haze_range.x * 0.65, haze_range.y, away);
    ALBEDO = mix(paint, haze_color, 1.0 - (1.0 - haze) * (1.0 - haze));
}
