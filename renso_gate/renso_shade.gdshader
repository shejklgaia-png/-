shader_type spatial;
// 宙にある子機と砲弾の、床の影。ふつうの影と同じ薄さで、範囲を知らせる印ではない。
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	ALBEDO = vec3(0.035, 0.035, 0.04);
	if (COLOR.r < 0.5) {
		// 床の油。縁がはっきりして、形が崩れ、片側だけ鈍く光る
		float edge = 0.78 + 0.10 * sin(p.x * 5.0 + 1.3) + 0.09 * sin(p.y * 6.0 - p.x * 2.0);
		ALBEDO = mix(vec3(0.006, 0.005, 0.005), vec3(0.085, 0.082, 0.078), smoothstep(0.10, 0.02, abs(d - edge * 0.62)) * step(0.0, p.x - p.y));
		ALPHA = COLOR.a * smoothstep(edge, edge - 0.08, d);
	} else {
		ALPHA = COLOR.a * smoothstep(1.0, 0.45, d);
	}
}
