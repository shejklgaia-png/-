shader_type spatial;
// RENDER_POLICY: DEPTH_TESTED_EMISSIVE; depth_test=on
// 踏みつけの衝撃波。足の裏の縁から、当たる範囲の縁まで走って止まる。
// 形: VERTEX.xz=範囲の縁、COLOR.rg=足の裏の縁(±span m)、UV.x=ひと回り、UV.y=高さ。
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;
uniform float age = 9.0;
uniform float span = 2.0;
uniform vec2 drift;     // 足が落ちてきた側へ、当たる範囲が広い分(m)
uniform vec3 lit : source_color; uniform vec3 mid : source_color;
const float TALL = 0.95;
float roll(float p) { return fract(sin(p * 91.7) * 4375.5); }
float wave(float p, float m) { float i = floor(p); float f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(roll(mod(i, m)), roll(mod(i + 1.0, m)), f); }
void vertex() {
	vec2 inner = (COLOR.rg * 2.0 - 1.0) * span;
	vec2 outer = VERTEX.xz;
	if (dot(drift, drift) > 0.0001) outer += drift * smoothstep(-0.15, 0.15, dot(normalize(outer), normalize(drift)));
	float go = 1.0 - pow(1.0 - clamp(age / 0.13, 0.0, 1.0), 3.0);
	float up = smoothstep(0.0, 0.05, age) * (1.0 - smoothstep(0.16, 0.42, age));
	vec2 at = mix(inner, outer, go);
	VERTEX = vec3(at.x, UV.y * TALL * up + 0.015, at.y);
}
void fragment() {
	float n = wave(UV.x * 26.0, 26.0) * 0.6 + wave(UV.x * 61.0 + 7.0, 61.0) * 0.4;
	if (UV.y > mix(0.12, 1.0, n * n * n) * (1.0 - smoothstep(0.18, 0.44, age))) discard;
	ALBEDO = UV.y < 0.20 ? lit : mix(mid, lit, 0.45);
	ALPHA = 1.0;
}
