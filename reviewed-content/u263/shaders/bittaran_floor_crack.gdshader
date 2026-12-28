shader_type spatial;
// RENDER_POLICY: PHYSICAL_TINTED_ARMOR; depth_test=on
// 踏みつけた床のひび。衝撃波と一緒に外へ伸び、しばらくして消える。
render_mode unshaded, blend_mix, depth_draw_never;
uniform sampler2D lines : filter_linear_mipmap, repeat_disable;
uniform float age = 9.0;
uniform vec3 gap : source_color; uniform vec3 lip : source_color;
void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float d = smoothstep(0.30, 0.55, texture(lines, UV).r);
	float edge = smoothstep(0.30, 0.55, texture(lines, UV + vec2(0.008, 0.010)).r) * (1.0 - d);
	ALBEDO = mix(lip, gap, d);
	ALPHA = max(d, edge) * step(max(p.x, p.y), 0.42 + 0.58 * clamp(age / 0.09, 0.0, 1.0)) * (1.0 - smoothstep(1.4, 2.1, age));
}
