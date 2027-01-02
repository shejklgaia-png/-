shader_type spatial;
// ドレッドノートの体。全部の部品を1枚で描く(renso_joined.gd)。塗りの色の付け方は sera_fullbody_material_shading_back の機体の通り道と同じ。
// CUSTOM0 = 色(rgb)と、部品の番号×2(光る面は+1)。state = x 光の強さ、y 斬られた時の赤み、z 焦げ、w 装甲のヒビ
render_mode unshaded, cull_back, depth_draw_opaque;
uniform vec4 joint_rows[288];
uniform vec4 state[96];
uniform vec4 hit_tint : source_color = vec4(1.0, 0.34, 0.16, 0.33);
varying flat vec3 skin;
varying flat vec4 now;
varying flat float glows;
varying vec3 worn;
varying vec3 spot;
#include "res://shaders/sera_armor_cel.gdshaderinc"
#include "res://shaders/sera_demo_light.gdshaderinc"

// 撃たれた所から走るヒビ。x = 割れ目、y = めくれた縁の明るい線
vec2 fracture(vec2 p, float seed, float size, float wide) {
	float r = length(p);
	if (r > size) {
		return vec2(0.0);
	}
	float bend = 0.16 * sin(r * 9.0 + seed * 3.0) + 0.10 * sin(r * 23.0 + seed);
	float turn = (atan(p.y, p.x) + bend) * 7.0 / 6.2831853 + seed;
	float ray = floor(turn);
	float dice = fract(sin(ray * 12.9898 + seed * 78.233) * 43758.5453);
	float slip = (fract(turn) - 0.32 - 0.36 * dice) * r * 0.8976;     // 割れ目の線からの距離(m)
	float thick = wide * (1.0 - r / (size * (0.55 + 0.45 * dice)));
	float hoop = r - size * (0.34 + 0.12 * dice);                      // 枝をつなぐ弧
	float arc = dice > 0.35 ? step(abs(hoop), wide * 0.55) : 0.0;
	float pit = step(r, wide * (2.4 + 1.2 * dice));
	float dark = max(max(step(abs(slip), thick), arc), pit);
	float lip = step(abs(slip - thick - wide * 0.45), wide * 0.45) * step(0.001, thick);
	return vec2(dark, lip * (1.0 - dark));
}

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
	spot = at.xyz;
}



void fragment() {
	vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
	vec3 authored = normalize(NORMAL);
	float long2 = dot(face, face);
	vec3 flat_normal = authored;
	if (long2 > 1e-20) {
		flat_normal = face * inversesqrt(long2);
		if (dot(flat_normal, authored) < 0.0) {
			flat_normal = -flat_normal;
		}
	}
	vec3 paint;
	if (glows > 0.5) {
		// 消えている時は墨色、点くと琥珀、強い時は芯が白へ寄る
		vec3 lit = mix(skin, vec3(1.0, 0.94, 0.72), clamp((now.x - 1.0) * 0.55, 0.0, 0.8));
		paint = mix(vec3(0.030, 0.024, 0.022), lit, clamp(now.x, 0.0, 1.0));
	} else {
		vec3 base = skin * worn * (1.0 - 0.72 * now.z);
		if (now.w > 0.01) {
			vec2 at = vec2(atan(spot.x, spot.z + 0.25) * 0.75, spot.y);
			float bad = step(0.75, now.w);
			vec2 split = fracture(at - vec2(-0.50, -0.98), 1.7, mix(0.62, 0.90, bad), mix(0.034, 0.046, bad));
			split = max(split, fracture(at - vec2(0.50, -0.98), 5.2, mix(0.62, 0.90, bad), mix(0.034, 0.046, bad)));
			split = max(split, bad * fracture(at - vec2(0.0, -0.72), 7.9, 0.75, 0.042));
			base = mix(base, base * 0.62, bad * 0.55);                   // 残りわずかは、装甲ごと煤ける
			base = mix(mix(base, vec3(0.62, 0.61, 0.58), split.y * 0.7), vec3(0.012, 0.011, 0.012), split.x);
		}
		paint = sera_armor_cel(base, flat_normal, 0.32, 1.0, 1.0, false);
		paint = demo_steel(paint, flat_normal, VERTEX, INV_VIEW_MATRIX);
	}
	ALBEDO = clamp(mix(paint, hit_tint.rgb, hit_tint.a * now.y), vec3(0.0), vec3(1.0));
    ALBEDO = mix(ALBEDO, vec3(1.0, 0.42, 0.044), 0.32 * counter_light);
}
