shader_type spatial;
// 作業灯。床に落ちる明かり(cone=0)と、灯りから伸びる淡い光の筋(cone=1)
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.62, 0.20);
uniform float power = 0.0; uniform float cone = 0.0;
varying float face;
void vertex() { face = abs(dot(normalize(mat3(MODELVIEW_MATRIX) * NORMAL), normalize((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz))); }
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float r = length(q);
	float pool = (0.62 * smoothstep(1.0, 0.55, r) + 0.38 * smoothstep(0.62, 0.0, r)) * 0.50;
	float ray = smoothstep(0.0, 0.8, face) * (1.0 - UV.y) * 0.10;
	ALBEDO = tint * mix(pool, ray, cone) * power;
}
