shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// カイトの壊れた所の黒い煙。1粒は絵1枚で、全部まとめて1回で描く。動きは生まれた時の値から頂点で計算する。
// 速く飛ぶ間は、粒を飛ぶ向きへ伸ばして重ね、切れない1本の流れに見せる。透けさせず、縁から欠けて消える。
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;
uniform sampler2D shapes : filter_linear_mipmap, repeat_disable;   // RG=面の向き B=欠ける順 A=形
uniform float clock;            // 0〜SPAN を回る
const float SPAN = 16.0;
varying flat vec4 v;            // 残り具合、回転cos、回転sin、絵の番号
varying flat float ash;
void vertex() {
	// 行列: 1列目=漂う速さ、2列目=伸ばす向きと量、3列目=(濃くなるまで, 始めの大きさ, 昇る勢い)、4列目=生まれた所
	// CUSTOM: 生まれた時刻、寿命、大きさ、乱数
	float t = mod(clock - INSTANCE_CUSTOM.x + SPAN, SPAN);
	float age = t / INSTANCE_CUSTOM.y;
	vec3 own = MODEL_MATRIX[2].xyz;
	vec4 e = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * t + vec3(0.0, own.z * t * t * 0.5, 0.0), 1.0);
	float size = INSTANCE_CUSTOM.z * mix(own.y, 1.0, min(age, 1.0)) * step(age, 1.0) * smoothstep(1.2, 3.6, -e.z);
	float r = INSTANCE_CUSTOM.w * 6.2832;
	vec2 s = vec2(cos(r), sin(r));
	vec2 p = vec2(VERTEX.x * s.x - VERTEX.y * s.y, VERTEX.x * s.y + VERTEX.y * s.x) * size;
	vec2 along = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz, 0.0)).xy;
	e.xy += p + along * (dot(p, along) / max(length(along), 0.001));
	POSITION = PROJECTION_MATRIX * e;
	v = vec4(min(age / own.x, (1.0 - min(age, 1.0)) / (1.0 - own.x)), s, floor(fract(INSTANCE_CUSTOM.w * 7.0) * 4.0));
	ash = mix(0.06, 0.16, min(age, 1.0));
}
void fragment() {
	vec4 t = texture(shapes, (UV * 0.98 + 0.01 + vec2(mod(v.w, 2.0), floor(v.w * 0.5))) * 0.5);
	if (t.a < 0.5 || t.b < 1.0 - v.x) discard;
	vec2 n = t.rg * 2.0 - 1.0;
	n = vec2(n.x * v.y - n.y * v.z, n.x * v.z + n.y * v.y);
	float l = dot(vec3(n, sqrt(max(0.0, 1.0 - dot(n, n)))), vec3(-0.349, 0.848, 0.399));
	ALBEDO = vec3(ash) + (l > 0.62 ? 0.20 : (l > 0.0 ? 0.13 : 0.08));
	ALPHA = 1.0;
}
