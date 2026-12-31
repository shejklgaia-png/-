shader_type spatial;
// 巨大送風機の風の筋。先細りの帯を、送風機の口から風の道に沿って流す。床に当たった風は、床を這って外へ広がる。
// UV.x = 帯の左右(0〜1)、UV.y = 帯の前後(0〜1)。INSTANCE_CUSTOM = 筋ごとの散らし x y、まわりの角、濃さの順番
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
uniform vec3 mouth;
uniform vec3 axis = vec3(0.0, 0.0, 1.0);
uniform vec3 across = vec3(1.0, 0.0, 0.0);
uniform vec3 upward = vec3(0.0, 1.0, 0.0);
uniform float power = 0.0;    // + で吸う、- で吹く
uniform float flow = 0.0;
uniform float far = 12.0;
uniform float open = 0.07;    // 1m 進むごとの広がり
uniform float swirl = 0.16;
uniform float bend = 0.0;     // 吸う時、床の近くから弧を描いて上がってくる
varying mediump float shade;
void vertex() {
	float h = INSTANCE_CUSTOM.x;
	float h2 = INSTANCE_CUSTOM.y;
	float force = abs(power);
	float live = step(INSTANCE_CUSTOM.w * 0.9, force);
	float u = fract(flow * (0.80 + 0.40 * h2) + h2 * 7.31);
	float len = 0.20 + 0.16 * h;
	float v = clamp(u + len * (UV.y - 0.5), 0.0, 1.0);
	float back = step(0.0, power);
	float d = far * mix(v, 1.0 - v, back);
	float e = d + 0.12;
	float ring = 0.55 + 1.50 * sqrt(h);
	float a = INSTANCE_CUSTOM.z * 6.2832 + swirl * d;
	float b = INSTANCE_CUSTOM.z * 6.2832 + swirl * e;
	vec3 p = mouth + axis * (0.5 + d) + (across * cos(a) + upward * sin(a)) * ring * (1.0 + open * d);
	vec3 q = mouth + axis * (0.5 + e) + (across * cos(b) + upward * sin(b)) * ring * (1.0 + open * e);
	p.y -= bend * d * d;
	q.y -= bend * e * e;
	float low = 0.10 + 0.35 * h2;
	// 床より下へ行く分を、当たった所から外へ寝かせる
	vec2 hub = mouth.xz + axis.xz * (mouth.y / max(0.12, -axis.y));
	vec2 lay = normalize(p.xz - hub + axis.xz * 3.0 * (1.0 - smoothstep(0.55, 0.95, -axis.y)) + vec2(0.001));
	// 角を立てず、丸く寝かせる
	float dp = 0.5 * (low - p.y + sqrt((low - p.y) * (low - p.y) + 1.6));
	float dq = 0.5 * (low - q.y + sqrt((low - q.y) * (low - q.y) + 1.6));
	p = vec3(p.x + lay.x * dp * 0.9, p.y + dp, p.z + lay.y * dp * 0.9);
	q = vec3(q.x + lay.x * dq * 0.9, q.y + dq, q.z + lay.y * dq * 0.9);
	vec3 side = normalize(cross(q - p, CAMERA_POSITION_WORLD - p));
	float ends = min(1.0, 7.0 * min(v, 1.0 - v) + 0.1);
	float wide = (0.030 + 0.036 * h2) * sin(3.1416 * UV.y) * ends * live * min(1.0, force * 1.3);
	VERTEX = p + side * (UV.x * 2.0 - 1.0) * wide;
	shade = step(0.4, h2);
}
void fragment() {
	ALBEDO = mix(vec3(0.44, 0.62, 0.76), vec3(0.86, 0.94, 1.0), shade);
	ALPHA = 0.90;
}
