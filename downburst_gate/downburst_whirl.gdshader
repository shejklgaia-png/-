shader_type spatial;
// 鉄片の渦の、すき間に見える風の筋。長い帯を、根元から上へ広がる筒に斜めに巻き付け、回しながら昇らせる。縁と端は薄く消す。
// UV.x = 帯の幅、UV.y = 帯の長さ。INSTANCE_CUSTOM = x 昇る順番、y 散らし、z まわりの角、w 帯の幅。置き場所は行列の原点、強さは行列の大きさ
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
uniform float clock = 0.0;
const float RISE = 0.42;      // 1本が昇る高さ(全体の割合)
varying mediump float shade;
varying mediump float veil;
varying mediump vec2 at;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	float climb = fract(INSTANCE_CUSTOM.x + clock * (0.20 + 0.07 * INSTANCE_CUSTOM.y));
	float tall = climb * (1.0 + RISE) - RISE + UV.y * RISE;
	float low = clamp(tall, 0.0, 1.0);
	float a = INSTANCE_CUSTOM.z * 6.2832 + clock * 6.2 - UV.y * (6.6 + 2.0 * INSTANCE_CUSTOM.y);
	float wide = INSTANCE_CUSTOM.w * (0.55 + 0.75 * low);
	float edge = UV.x - 0.5;
	float r = (0.95 + 1.05 * low * low + edge * wide * 0.45 + 0.10 * INSTANCE_CUSTOM.y) * size;
	float y = (0.10 + 5.4 * low + edge * wide) * size;
	vec2 sway = vec2(sin(clock * 2.1 + root.x + low * 2.0), cos(clock * 1.7 + root.z + low * 2.0)) * 0.38 * low * size;
	VERTEX = vec3(root.x + cos(a) * r + sway.x, max(0.03, y), root.z + sin(a) * r + sway.y);
	shade = INSTANCE_CUSTOM.y;
	at = UV;
	veil = smoothstep(-0.02, 0.10, tall) * smoothstep(1.0, 0.62, tall) * mix(0.55, 0.32, smoothstep(0.15, 0.80, low));
}
void fragment() {
	// 土を巻き込んだ風の色
	ALBEDO = mix(vec3(0.36, 0.40, 0.44), vec3(0.64, 0.70, 0.74), shade);
	float soft = smoothstep(0.0, 0.42, at.x) * smoothstep(1.0, 0.58, at.x) * smoothstep(0.0, 0.22, at.y) * smoothstep(1.0, 0.70, at.y);
	ALPHA = soft * veil;
}
