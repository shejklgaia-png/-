shader_type spatial;
// クアッド・アウトリガーの弾、光、砲口の火。長さ1、半径1の筒(+Zが前)を1つの形で使い回す。
// COLOR = 光の色(rgb)と濃さ(a)。INSTANCE_CUSTOM = x 後ろの太さ、y 前の太さ、z 流れの速さ、w 芯の白さ
render_mode unshaded, cull_back, blend_premul_alpha, depth_draw_never, shadows_disabled;
varying vec3 face;
varying float along;
varying float flow;
varying float hot;

void vertex() {
	along = UV.y;
	float middle = 4.0 * along * (1.0 - along);
	float wide = mix(mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, along), 1.0, middle);
	VERTEX.xy *= wide;
	flow = INSTANCE_CUSTOM.z;
	hot = INSTANCE_CUSTOM.w;
	face = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	float middle = abs(normalize(face).z);
	float node = 0.5 + 0.5 * sin(along * 26.0 - mod(TIME, 64.0) * flow);
	float core = smoothstep(1.0 - hot, 1.0, middle + node * 0.10);
	float rim = smoothstep(0.04, 0.5, middle);
	vec3 light = mix(COLOR.rgb, vec3(1.0, 0.985, 0.93), core);
	float cover = COLOR.a * rim * mix(0.72, 1.0, core);
	ALBEDO = light * cover;
	ALPHA = cover * mix(0.55, 0.96, core);
}
