shader_type spatial;
// クアッド・アウトリガーの体。全部の部品を1枚で描く(quadtwin_joined.gd)。塗りの色の付け方は sera_fullbody_material_shading_back の機体の通り道と同じ。
// CUSTOM0 = 色(rgb)と、部品の番号×2(光る面は+1)。state = x 光の強さ、y 斬られた時の赤み、z 焦げ
render_mode unshaded, cull_back, depth_draw_opaque;
uniform vec4 joint_rows[288];
uniform vec4 state[96];
uniform vec4 hit_tint : source_color = vec4(1.0, 0.34, 0.16, 0.33);
varying flat vec3 skin;
varying flat vec4 now;
varying flat float glows;
varying vec3 worn;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_demo_light.gdshaderinc"

uniform float counter_mask[96];
varying flat float counter_light;

void vertex() {
	int packed = int(CUSTOM0.w + 0.5);
	int i = packed / 2;
	int k = i * 3;
	vec4 at = vec4(VERTEX, 1.0);
	VERTEX = vec3(dot(joint_rows[k], at), dot(joint_rows[k + 1], at), dot(joint_rows[k + 2], at));
	NORMAL = vec3(dot(joint_rows[k].xyz, NORMAL), dot(joint_rows[k + 1].xyz, NORMAL), dot(joint_rows[k + 2].xyz, NORMAL));
	skin = CUSTOM0.rgb;
	glows = float(packed - i * 2);
	now = state[i];
	counter_light = counter_mask[i];
	worn = COLOR.rgb;
}



void fragment() {
	// 形に入れた面の向きをそのまま使う。平らな面は1つの向き、丸い面だけなめらか(quadtwin_look.gd と同じ考え)
	vec3 shaped = normalize(NORMAL);
	vec3 paint;
	if (glows > 0.5) {
		// 消えている時は墨色、点くと琥珀、強い時は芯が白へ寄る
		vec3 lit = mix(skin, vec3(1.0, 0.94, 0.72), clamp((now.x - 1.0) * 0.55, 0.0, 0.8));
		paint = mix(vec3(0.030, 0.024, 0.022), lit, clamp(now.x, 0.0, 1.0));
	} else {
		paint = sera_armor_cel(skin * worn * (1.0 - 0.72 * now.z), shaped, 0.32, 1.0, 1.0, false);
		paint = demo_steel(paint, shaped, VERTEX, INV_VIEW_MATRIX);
	}
	ALBEDO = clamp(mix(paint, hit_tint.rgb, hit_tint.a * now.y), vec3(0.0), vec3(1.0));
    ALBEDO = mix(ALBEDO, vec3(1.0, 0.42, 0.044), 0.32 * counter_light);
}
