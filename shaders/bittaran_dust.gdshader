shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// ビットタラン戦の土煙。1粒は絵1枚。動きは生まれた時の値から頂点で計算し、CPUは毎コマ触らない。
// 透けさせず、縁から欠けて消える。重なっても塗りが増えにくい。
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;
uniform sampler2D shapes : filter_linear_mipmap, repeat_disable;   // RG=面の向き B=欠ける順 A=形
uniform float clock;            // 0〜SPAN を回る
uniform vec3 lit : source_color; uniform vec3 mid : source_color; uniform vec3 dark : source_color;
const float SPAN = 16.0;
const float DRAG = 5.0;
varying flat vec4 v;            // 年齢0〜1、回転cos、回転sin、絵の番号
void vertex() {
	// CUSTOM: 生まれた時刻、寿命、大きさ、乱数。COLOR: 初めの速さxyz、昇る速さ
	float t = mod(clock - INSTANCE_CUSTOM.x + SPAN, SPAN);
	float age = t / INSTANCE_CUSTOM.y;
	vec3 at = MODEL_MATRIX[3].xyz + COLOR.xyz * (1.0 - exp(-t * DRAG)) / DRAG + vec3(0.0, COLOR.w * t, 0.0);
	float size = INSTANCE_CUSTOM.z * mix(0.62, 1.0, 1.0 - pow(1.0 - min(age, 1.0), 3.0)) * step(age, 1.0);
	float r = INSTANCE_CUSTOM.w * 6.2832;
	vec2 s = vec2(cos(r), sin(r));
	at.y = max(at.y, size * 0.26);
	vec4 e = VIEW_MATRIX * vec4(at, 1.0);
	// 縦を少しつぶして、床をはって広がる土ぼこりに見せる
	e.xy += vec2(VERTEX.x * s.x - VERTEX.y * s.y, (VERTEX.x * s.y + VERTEX.y * s.x) * 0.74) * size;
	POSITION = PROJECTION_MATRIX * e;
	v = vec4(min(age, 1.0), s, floor(fract(INSTANCE_CUSTOM.w * 7.0) * 4.0));
}
void fragment() {
	vec4 s = texture(shapes, (UV * 0.98 + 0.01 + vec2(mod(v.w, 2.0), floor(v.w * 0.5))) * 0.5);
	float gone = smoothstep(0.22, 1.0, v.x);
	if (s.a < 0.5 || s.b < gone) discard;
	vec2 n = s.rg * 2.0 - 1.0;
	n = vec2(n.x * v.y - n.y * v.z, n.x * v.z + n.y * v.y);
	float l = dot(vec3(n, sqrt(max(0.0, 1.0 - dot(n, n)))), vec3(-0.349, 0.848, 0.399));
	ALBEDO = mix(l > 0.60 ? lit : (l > 0.0 ? mid : dark), dark, step(s.b - gone, 0.04) * 0.6);
	ALPHA = 1.0;
}
