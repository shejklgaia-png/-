shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// 壊れた脚の煙。CPUParticles3D 用。土煙と同じ絵と陰で、色は粒の色を使う。粒の透け具合で欠ける。
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;
uniform sampler2D shapes : filter_linear_mipmap, repeat_disable;
varying flat vec2 s;
varying flat float cell;
void vertex() {
	float r = INSTANCE_CUSTOM.x;
	s = vec2(cos(r), sin(r));
	cell = floor(fract(r * 3.7) * 4.0);
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 e = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	e.xy += vec2(VERTEX.x * s.x - VERTEX.y * s.y, VERTEX.x * s.y + VERTEX.y * s.x) * size;
	POSITION = PROJECTION_MATRIX * e;
}
void fragment() {
	vec4 t = texture(shapes, (UV * 0.98 + 0.01 + vec2(mod(cell, 2.0), floor(cell * 0.5))) * 0.5);
	if (t.a < 0.5 || t.b < 1.0 - COLOR.a / 0.85) discard;
	vec2 n = t.rg * 2.0 - 1.0;
	n = vec2(n.x * s.x - n.y * s.y, n.x * s.y + n.y * s.x);
	float l = dot(vec3(n, sqrt(max(0.0, 1.0 - dot(n, n)))), vec3(-0.349, 0.848, 0.399));
	ALBEDO = COLOR.rgb + (l > 0.62 ? 0.20 : (l > 0.0 ? 0.13 : 0.08));
	ALPHA = 1.0;
}
