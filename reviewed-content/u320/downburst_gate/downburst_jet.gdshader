shader_type spatial;
// 足元の送風機の噴流。長さ1、半径1の筒を、置き場所の行列で太さと長さに伸ばして使い回す。先は太い歯に分かれて切れる。床に当たると外へ広がる。
// COLOR = 色と濃さ。INSTANCE_CUSTOM = x 歯の数、y 歯の深さ、z 先の細さ、w 広がり
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
uniform float clock = 0.0;
varying float along;
varying flat vec2 cut;
void vertex() {
	float z = UV.y;
	along = z;
	cut = INSTANCE_CUSTOM.xy;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 axle = MODEL_MATRIX[2].xyz;
	vec3 mid = root + axle * z;
	float wide = mix(1.0, 1.0 + INSTANCE_CUSTOM.w, z) * mix(1.0, INSTANCE_CUSTOM.z, smoothstep(0.35, 1.0, z)) * (1.0 + 0.04 * sin(z * 9.0 - clock * 47.0));
	vec3 w = mid + (VERTEX - mid) * wide;
	float dig = max(0.0, 0.06 - w.y);
	vec2 out_by = w.xz - mid.xz;
	w.y += dig * (1.0 + 0.16 * step(0.001, dig));
	w.xz += normalize(out_by + vec2(0.0001)) * min(dig, 1.6) * 0.62;
	VERTEX = w;
}
void fragment() {
	float s = UV.x * cut.x + 0.22 * sin(clock * 13.0 + along * 4.0);
	float t = abs(fract(s) * 2.0 - 1.0);
	float big = 0.5 + 0.5 * sin(floor(s) * 2.4 + floor(clock * 18.0) * 1.7);
	if (along > 1.0 - cut.y * (0.45 + 0.55 * big) * smoothstep(0.05, 0.95, 1.0 - t)) discard;
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
