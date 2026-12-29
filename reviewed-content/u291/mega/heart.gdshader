shader_type spatial;
// 核の結晶。ひびは、かけらどうしの境目に沿って走る。割れた後は、かけらごとに飛ぶ(頂点だけで動かすので、描画は1回)
render_mode unshaded, cull_back;
uniform vec4 seeds[32]; uniform int count = 0;
uniform vec3 hit = vec3(0.0, 0.0, -1.5);      // 斬られた側。ここからひびが広がる
uniform float crack = 0.0;      // 0..1
uniform float live = 1.0;       // 明滅
uniform float alert = 0.0; uniform float flash = 0.0;
uniform float fly = -1.0;       // 割れてからの秒数
uniform vec3 shy = vec3(0.0);     // 見ている側。大きなかけらが、手前をふさがないように流す
uniform float floor_ = -2.4;    // 結晶の中心から見た、床の高さ
varying vec3 rp; varying vec3 rn; varying float inner; varying vec3 own; varying float age;
mat3 turn(vec3 a, float t) { float c = cos(t); float s = sin(t); vec3 k = a * (1.0 - c); return mat3(vec3(c + a.x * k.x, a.y * k.x + a.z * s, a.z * k.x - a.y * s), vec3(a.x * k.y - a.z * s, c + a.y * k.y, a.z * k.y + a.x * s), vec3(a.x * k.z + a.y * s, a.y * k.z - a.x * s, c + a.z * k.z)); }
void vertex() {
	rp = VERTEX; own = CUSTOM0.xyz; inner = COLOR.r; rn = NORMAL; age = 0.0;
	bool bit = COLOR.g > 0.5;      // 割れた時だけ現れる細かいかけら
	if (bit && fly < 0.0) VERTEX = vec3(0.0);
	if (fly >= 0.0) {
		float r = CUSTOM0.w; float r2 = fract(r * 17.31); float r3 = fract(r * 41.7); age = fly;
		vec3 v = normalize(own + vec3(0.0, 0.25, 0.0)) * mix(5.5, 11.0, r) + vec3((r2 - 0.5) * 2.5, 2.2 + 3.0 * r3, (r3 - 0.5) * 2.5);
		if (bit) v *= mix(0.7, 2.1, r3); else v -= shy * max(0.0, dot(v, shy)) * 0.75;
		mat3 m = turn(normalize(vec3(r - 0.5, r2 - 0.5, r3 - 0.4)), (4.0 + 9.0 * r2) * min(fly, 1.6)); float dr = (1.0 - exp(-0.9 * fly)) / 0.9;
		vec3 c = own + v * dr + vec3(0.0, -4.6 * fly * fly, 0.0); c.y = max(c.y, floor_ + 0.22);
		VERTEX = c + m * (VERTEX - own) * (1.0 - 0.10 * smoothstep(0.0, 0.4, fly)); rn = m * NORMAL; NORMAL = rn;
	}
}
void fragment() {
	vec3 n = normalize(NORMAL); float f = dot(n, normalize(-VERTEX)) + 0.10 * rn.y;
	vec3 hot = mix(vec3(0.02, 0.30, 0.50), vec3(0.05, 0.62, 0.85), smoothstep(0.30, 0.34, f)); hot = mix(hot, vec3(0.22, 0.92, 1.0), smoothstep(0.62, 0.66, f)); hot = mix(hot, vec3(0.80, 1.0, 1.0), smoothstep(0.90, 0.93, f));
	hot = mix(hot, hot * vec3(1.0, 0.86, 0.94) + vec3(0.22, 0.0, 0.02), alert * 0.6);
	hot *= mix(0.34, 1.0, live);
	if (fly < 0.0) {
		vec3 p = rp + 0.045 * sin(rp.yzx * 7.0 + vec3(0.0, 2.0, 4.0)) + 0.018 * sin(rp.zxy * 23.0); float d = 9.0;
		for (int i = 0; i < count; i++) { vec3 e = seeds[i].xyz - own; float l = length(e); if (l > 0.001) d = min(d, dot(0.5 * (own + seeds[i].xyz) - p, e / l)); }
		float on = smoothstep(0.0, 0.5, crack * 4.4 - distance(rp, hit)); float w = on * (0.018 + 0.075 * crack);
		hot = mix(hot, vec3(0.010, 0.10, 0.17), 0.85 * on * (1.0 - smoothstep(w, w * 1.9 + 0.012, d)));      // ひびの両わきは暗く沈む
		hot = mix(hot, mix(vec3(0.75, 1.0, 1.0), vec3(1.0, 0.95, 0.88), alert) * mix(0.8, 1.35, live), on * (1.0 - smoothstep(w * 0.45, w * 0.8, d)));      // 奥から光が漏れる
	} else {
		vec3 glass = mix(hot, vec3(0.03, 0.10, 0.15) + 0.35 * hot * smoothstep(0.7, 0.95, f), smoothstep(0.05, 1.1, age)); float lit = smoothstep(0.15, 0.95, f + 0.25 * rn.y); vec3 meat = mix(mix(vec3(0.16, 0.62, 0.86), vec3(0.93, 1.0, 1.0), lit), mix(vec3(0.03, 0.20, 0.30), vec3(0.16, 0.56, 0.72), lit), smoothstep(0.05, 1.1, age));
		hot = mix(glass, meat, step(0.5, inner));
	}
	ALBEDO = mix(hot, vec3(1.0), flash);
}
