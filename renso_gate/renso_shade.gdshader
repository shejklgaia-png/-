shader_type spatial;
// 宙にある子機と砲弾の、床の影。ふつうの影と同じ薄さで、範囲を知らせる印ではない。
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.035, 0.035, 0.04);
	ALPHA = COLOR.a * smoothstep(1.0, 0.45, d);
}
