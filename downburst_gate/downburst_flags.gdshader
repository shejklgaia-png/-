shader_type spatial;
// 吹き流しの付いた柱。風の向きと強さで布がなびく。全部まとめて1回で描く。
// UV.x = 布の根元からの割合(柱は -1)、COLOR = 塗り。INSTANCE_CUSTOM.x = 散らし
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;
uniform vec3 centre;          // 画面の中心(自機)
uniform float tile = 20.0;
uniform vec4 mouth;           // xz 風の集まる所、z 強さ(正は吸う、負は吹く)、w 届く半径
uniform vec3 body;            // xz 機体の真下、z 噴流の強さ
uniform float clock = 0.0;
varying mediump vec3 paint;
varying mediump float lit;
void vertex() {
	float h = INSTANCE_CUSTOM.x;
	vec3 home = MODEL_MATRIX[3].xyz;
	vec3 local = VERTEX - home;
	vec2 gap = mod(home.xz - centre.xz + 0.5 * tile, vec2(tile)) - 0.5 * tile;
	vec3 at = vec3(centre.x + gap.x, 0.0, centre.z + gap.y);
	float seen = smoothstep(0.0, 1.5, 0.5 * tile - max(abs(gap.x), abs(gap.y)));
	// カメラと自機の間に入った柱は出さない
	vec3 sight = centre + vec3(0.0, 0.95, 0.0) - CAMERA_POSITION_WORLD;
	float reach = length(sight);
	float deep = dot(at + vec3(0.0, 1.0, 0.0) - CAMERA_POSITION_WORLD, sight / reach);
	seen *= smoothstep(-0.8, 0.6, deep - reach);
	// ふだんは弱い横風。送風機が回ると、吸われる所へ、または吹く所から外へ
	vec2 blow = vec2(0.30, 0.12) * (0.8 + 0.35 * sin(clock * 0.9 + h * 6.0));
	vec2 off = mouth.xy - at.xz;
	float far = length(off);
	blow += off / max(far, 0.5) * mouth.z * (1.0 - smoothstep(0.45 * mouth.w, mouth.w, far)) * 1.9;
	vec2 out_ = at.xz - body.xy;
	float under = length(out_);
	blow += out_ / max(under, 0.4) * body.z * (1.0 - smoothstep(4.0, 10.0, under)) * 0.9;
	float force = length(blow);
	vec2 way = blow / max(force, 0.001);
	// 自機と機体の近くには立てない。布が姿を隠さない
	seen *= smoothstep(2.5, 3.6, length(at.xz - centre.xz)) * smoothstep(4.8, 6.4, under);
	// 柱のしなり
	float tilt = min(force, 1.6) * 0.12 + 0.02 * sin(clock * 9.0 + h * 9.0) * force;
	vec3 up = vec3(way.x * sin(tilt), cos(tilt), way.y * sin(tilt));
	vec3 p;
	if (UV.x < -0.5) {
		p = at + up * local.y + vec3(local.x, 0.0, local.z);
	} else {
		float u = UV.x;
		float rise = clamp(force * 1.05, 0.0, 1.0);                       // 0 で垂れ、1 で水平
		float bend = mix(-1.45, -0.05, rise) - 0.30 * u * (1.0 - rise);
		vec3 along = normalize(vec3(way.x * cos(bend), sin(bend), way.y * cos(bend)));
		vec3 side = normalize(cross(along, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
		vec3 top = cross(side, along);
		float wave = sin(u * 7.0 - clock * (7.0 + 7.0 * force) + h * 20.0) * u * (0.05 + 0.13 * min(force, 1.5));
		p = at + up * 3.6 + along * u * 3.1 + top * (local.y - 3.6 + 0.6 * wave) + side * (local.x + wave);
	}
	VERTEX = mix(at, p, seen);
	paint = COLOR.rgb;
	lit = UV.x < -0.5 ? 1.0 : 0.86 + 0.14 * sin(UV.x * 7.0 - clock * (7.0 + 7.0 * force) + h * 20.0 + 1.2);
}
void fragment() { ALBEDO = paint * lit * (FRONT_FACING ? 1.0 : 0.88); }
