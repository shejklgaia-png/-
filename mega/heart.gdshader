shader_type spatial;
// 核の結晶。割れる前、斬られてひびが入る間、砕けて飛ぶ間を、1つの形と1回の描画で見せる。形と飛び方は heartstone.gd が頂点に持たせる
// vertex() では、配列、ループ、逆行列、自作の関数を使わない(スマホで面が裂けたことがある)
render_mode unshaded, cull_back;
uniform sampler2D map : filter_linear, repeat_disable;      // ひびの地図。作り方は heartstone.gd の先頭
uniform mat3 frame = mat3(1.0);      // 地図の向き。3列目が、最初に斬られた所
uniform float crack = 0.0;      // ひびの進み具合 0..1
uniform float gape = 0.0;       // かけらどうしの隙間(m)
uniform float shiver = 0.0;     // かけらの震え(m)
uniform float live = 1.0;       // 明滅
uniform float alert = 0.0; uniform float flash = 0.0;
uniform float fly = -1.0;       // 砕けてからの秒数
uniform vec2 pop = vec2(-1.0);      // 途中で抜け落ちる小さなかけら2組の、抜けてからの秒数
uniform vec4 chip_a = vec4(0.0, 0.0, 1.0, -1.0); uniform vec4 chip_b = vec4(0.0, 0.0, 1.0, -1.0);      // 斬られてこぼれる欠片: 場所の向きと、斬られてからの秒数
uniform float kern = 0.55;      // 奥で光る芯の大きさ
uniform vec3 shy = vec3(0.0);     // 見ている側。大きなかけらが、手前をふさがないように流す
// 刃の跡5本。c=場所の向きと半分の長さ(m) t=刃が走った向きと熱(1→0)
uniform vec4 c0 = vec4(0.0); uniform vec4 t0 = vec4(0.0); uniform vec4 c1 = vec4(0.0); uniform vec4 t1 = vec4(0.0); uniform vec4 c2 = vec4(0.0); uniform vec4 t2 = vec4(0.0); uniform vec4 c3 = vec4(0.0); uniform vec4 t3 = vec4(0.0); uniform vec4 c4 = vec4(0.0); uniform vec4 t4 = vec4(0.0);
const float FLOOR_ = -2.4; const float DRAG = 4.2; const float FALL = 4.6;
varying vec3 rp; varying vec3 rn; varying vec3 own; varying vec3 eye_; varying float age; varying float edge; varying float seed_; varying float iso; varying flat int kind;

void vertex() {
	rp = VERTEX; own = CUSTOM0.xyz; seed_ = CUSTOM0.w; rn = NORMAL; edge = UV.x; kind = int(UV.y + 0.5); age = -1.0; iso = 0.0;
	float grp = CUSTOM3.w; if (fly >= 0.0 && ((grp > 0.5 && grp < 1.5 && pop.x < 0.0) || (grp > 1.5 && grp < 2.5 && pop.y < 0.0))) grp = 0.0;      // 抜け落ちる前に核が砕けたら、ほかと一緒に飛ぶ
	float t = grp < 0.5 ? fly : (grp < 1.5 ? pop.x : (grp < 2.5 ? pop.y : (grp < 3.5 ? chip_a.w : chip_b.w)));
	if (kind == 3) VERTEX *= kern;
	else if (grp > 2.5) {      // 斬られてこぼれる欠片
		vec3 d = grp < 3.5 ? chip_a.xyz : chip_b.xyz; vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), d)); vec3 y = cross(d, x); vec3 v = CUSTOM2.xyz; float k = t < 0.0 ? 0.0 : 1.0 - smoothstep(0.50, 0.85, t);
		float len = max(length(CUSTOM3.xyz), 0.001); vec3 ax = CUSTOM3.xyz / len; float a = len * t; vec3 q = VERTEX * cos(a) + cross(ax, VERTEX) * sin(a) + ax * dot(ax, VERTEX) * (1.0 - cos(a)); rn = NORMAL * cos(a) + cross(ax, NORMAL) * sin(a) + ax * dot(ax, NORMAL) * (1.0 - cos(a)); NORMAL = rn; age = max(t, 0.0);
		VERTEX = d * 1.5 + x * own.x + y * own.y + (x * v.x + d * v.z) * (1.0 - exp(-1.6 * t)) / 1.6 + vec3(0.0, v.y * t - FALL * t * t, 0.0) + q * k; if (k <= 0.0) VERTEX = vec3(0.0);
	} else if (t < 0.0) {
		if (kind == 2 || kind == 4) VERTEX = vec3(0.0);
		else {      // まだ付いている。ひびが回った所から、かけらが少しずつ浮く
			vec3 body = CUSTOM1.xyz + vec3(1e-5); float own_ = fract(body.x * 7.31 + body.y * 3.7 + body.z * 5.3); float th = degrees(acos(clamp(dot(normalize(body), frame[2]), -1.0, 1.0))); seed_ = own_; iso = smoothstep(0.02, 0.14, crack - 0.0055 * th - 0.08); vec3 sh = sin(vec3(12.9, 78.2, 37.7) * (own_ + 1.0) + TIME * vec3(71.0, 83.0, 97.0));
			VERTEX += normalize(body) * gape * iso * (0.15 + 1.7 * own_ * own_) + cross(sin(vec3(3.1, 7.7, 5.3) * (own_ * 9.0 + 1.0)), VERTEX - body) * gape * 1.5 * iso + sh * shiver * iso;      // 浮きながら少し傾くので、隙間の幅がそろわない
		}
	} else {
		age = t; vec3 C = CUSTOM1.xyz; float cut = CUSTOM1.w; vec3 v = CUSTOM2.xyz; float land = CUSTOM2.w; float near = max(0.0, dot(v, shy)); if (grp < 0.5) { v -= shy * near * (kind == 2 || kind == 4 ? 0.55 : 1.12); v += normalize(cross(vec3(0.0, 1.0, 0.0), shy)) * (dot(own, cross(vec3(0.0, 1.0, 0.0), shy)) < 0.0 ? -0.45 : 0.45) * near; }
		float tt = min(t, land); float dr = (1.0 - exp(-DRAG * tt)) / DRAG; float after = t - tt; float ease_ = (1.0 - exp(-4.0 * after)) * 0.25;
		float len = max(length(CUSTOM3.xyz), 0.001); vec3 ax = CUSTOM3.xyz / len; float a1 = len * min(tt, cut); float a = a1 + len * (0.6 + 2.6 * seed_) * (max(0.0, tt - cut) + ease_ * 0.5);
		vec3 q = own - C; vec3 q1 = q * cos(a1) + cross(ax, q) * sin(a1) + ax * dot(ax, q) * (1.0 - cos(a1)); float hop = clamp(after / 0.36, 0.0, 1.0);
		vec3 c = C + vec3(v.x * dr, v.y * dr - FALL * tt * tt * (kind == 4 ? 0.10 : 1.0), v.z * dr) + q1 + q / max(length(q), 0.001) * (1.4 + 2.2 * seed_) * max(0.0, tt - cut) + vec3(v.x, 0.0, v.z) * 0.10 * ease_; if (grp < 0.5 && kind < 2) { vec3 sh = normalize(vec3(shy.x, 0.0, shy.z) + vec3(1e-5)); c -= sh * max(0.0, dot(c, sh) - 0.8) * 0.88; } c.y += hop * (1.0 - hop) * 0.55;
		vec3 p = VERTEX - own; p = p * cos(a) + cross(ax, p) * sin(a) + ax * dot(ax, p) * (1.0 - cos(a)); rn = NORMAL * cos(a) + cross(ax, NORMAL) * sin(a) + ax * dot(ax, NORMAL) * (1.0 - cos(a)); NORMAL = rn;
		VERTEX = c + p * 0.97; VERTEX.y = max(VERTEX.y, FLOOR_ + 0.02);
	}
	eye_ = -(MODELVIEW_MATRIX[3].xyz * mat3(MODELVIEW_MATRIX)) / dot(MODELVIEW_MATRIX[0].xyz, MODELVIEW_MATRIX[0].xyz);      // 結晶から見た目の位置
}
vec4 look(vec3 p) { vec3 q = p * frame; q /= abs(q.x) + abs(q.y) + abs(q.z); vec2 u = q.xy; if (q.z < 0.0) u = (1.0 - abs(q.yx)) * vec2(q.x >= 0.0 ? 1.0 : -1.0, q.y >= 0.0 ? 1.0 : -1.0); return textureLod(map, u * 0.5 + 0.5, 0.0); }
// 刃の跡。x=溝 y=欠けた縁
vec2 scar(vec3 p, vec4 c, vec4 t, float px) {
	if (c.w <= 0.0) return vec2(0.0);
	float x = dot(p, t.xyz) / c.w; float y = dot(p, cross(c.xyz, t.xyz)) - 0.05 * x * x; if (abs(x) > 1.0 || abs(y) > 0.2 || dot(p, c.xyz) < 0.0) return vec2(0.0);
	float w = 0.026 * (1.0 - x * x); float j = x * 4.5 + c.x * 9.0; float side = y > 0.0 ? 0.37 : 0.0; float jag = abs(fract(j + side) - 0.5) * 2.0; float big = 0.35 + 0.65 * fract(sin(floor(j + side) * 12.99 + side) * 437.5);
	return vec2(1.0 - smoothstep(w - px, w + px, abs(y)), 1.0 - smoothstep(-px, px, abs(y) - w - 0.085 * big * (1.0 - jag) * (1.0 - x * x)));
}
void fragment() {
	vec3 n = normalize(NORMAL); float f = dot(n, normalize(-VERTEX)) + 0.10 * rn.y; float px = length(fwidth(rp)) * 0.6 + 0.0005; vec3 leak = mix(vec3(0.80, 1.0, 1.0), vec3(1.0, 0.97, 0.94), alert);
	vec3 hot = mix(vec3(0.02, 0.30, 0.50), vec3(0.05, 0.62, 0.85), smoothstep(0.30, 0.34, f)); hot = mix(hot, vec3(0.22, 0.92, 1.0), smoothstep(0.62, 0.66, f)); hot = mix(hot, vec3(0.80, 1.0, 1.0), smoothstep(0.90, 0.93, f));
	if (kind == 3) ALBEDO = mix(vec3(0.62, 0.97, 1.0), vec3(1.0), smoothstep(0.25, 0.45, f));
	else if (age < 0.0 && kind == 1) {      // 隙間と、欠けた穴の奥。奥ほど明るく、段で分ける
		float dd = smoothstep(1.50, 0.70, length(rp) + 0.10 * rn.x + 0.06 * rn.y); dd = max(floor(dd * 4.0 + 0.5) / 4.0, 0.55 * smoothstep(0.45, 0.85, crack)); dd = mix(dd, 1.0, 0.55 * smoothstep(0.55, 0.90, kern)); vec3 c = mix(vec3(0.02, 0.33, 0.58), vec3(0.10, 0.70, 0.92), smoothstep(0.05, 0.45, dd)); c = mix(c, vec3(0.55, 0.96, 1.0), smoothstep(0.45, 0.75, dd)); c = mix(c, vec3(1.0), smoothstep(0.80, 1.0, dd)); float rib = fract(distance(rp, frame[2] * 1.5) * 4.0); c *= mix(1.0, 0.86, smoothstep(0.0, 0.06, rib) * (1.0 - smoothstep(0.06, 0.40, rib)));
		c = mix(c, mix(vec3(0.85, 1.0, 1.0), vec3(0.30, 0.82, 1.0), smoothstep(0.75, 1.0, dd)), 0.9 * (1.0 - smoothstep(0.006, 0.030, edge))); ALBEDO = mix(c * mix(0.78, 1.0, min(live, 1.0)), vec3(1.0), flash);
	}
	else if (age < 0.0) {
		// ひびが回るほど、結晶は濃く沈み、光はひびへ集まる
		float s = smoothstep(0.0, 0.55, crack); vec3 deep = mix(vec3(0.010, 0.13, 0.26), vec3(0.02, 0.27, 0.46), smoothstep(0.30, 0.34, f)); deep = mix(deep, vec3(0.05, 0.45, 0.66), smoothstep(0.62, 0.66, f)); deep = mix(deep, vec3(0.20, 0.70, 0.86), smoothstep(0.90, 0.93, f));
		hot = mix(hot, deep, s * 0.85) * mix(1.0, 0.72 + 0.56 * seed_, iso); hot *= mix(1.0, mix(0.55, 1.0, min(live, 1.0)), smoothstep(0.0, 0.05, crack)); hot = mix(hot, hot * vec3(1.25, 0.86, 0.92) + vec3(0.05, 0.0, 0.01), alert * 0.6);
		vec3 p = normalize(rp); vec3 ray = normalize(mix(normalize(rp - eye_), -rn, 0.35));
		if (crack > 0.0) {
			// 奥へ続く割れ目の面。表面の少し下を2回のぞく
			float sheet = 0.0; vec4 m1 = look(rp + ray * 0.10); vec4 m2 = look(rp + ray * 0.25);
			sheet = max(sheet, 0.62 * (1.0 - smoothstep(0.016, 0.050, m1.r * 0.25)) * smoothstep(0.03, 0.10, crack - m1.g)); sheet = max(sheet, 0.44 * (1.0 - smoothstep(0.020, 0.065, m2.r * 0.25)) * smoothstep(0.08, 0.18, crack - m2.g));
			hot = mix(hot, leak * vec3(0.55, 0.92, 1.0) * mix(0.7, 1.1, live), sheet);
			vec4 m = look(p); float o = crack - m.g; float w = o > 0.0 ? 0.004 + 0.021 * pow(clamp(o / 0.45, 0.0, 1.0), 0.7) * (1.0 + 0.55 * sin(rp.x * 4.1 + rp.y * 5.3 + rp.z * 3.7)) : 0.0; float d = m.r * 0.25; float o2 = crack - m.a; float w2 = o2 > 0.0 ? 0.003 + 0.006 * clamp(o2 / 0.15, 0.0, 1.0) : 0.0;
			float line = (1.0 - 0.45 * smoothstep(0.012, 0.04, gape)) * step(0.0, o) * (1.0 - smoothstep(w - px, w + px, d)); float hair = step(0.0, o2) * (1.0 - smoothstep(w2 - px, w2 + px, m.b * 0.10));
			hot = mix(hot, vec3(0.005, 0.07, 0.15), 0.75 * step(0.0, o) * (1.0 - smoothstep(w * 1.7 + px, w * 1.7 + 3.0 * px, d)));
			hot = mix(hot, leak * vec3(0.72, 0.95, 1.0), hair * 0.85); hot = mix(hot, leak * mix(0.80, 1.25, live), line);
		}
		vec3 q = p * 1.55; vec2 a0 = scar(q, c0, t0, px); vec2 a1 = scar(q, c1, t1, px); vec2 a2 = scar(q, c2, t2, px); vec2 a3 = scar(q, c3, t3, px); vec2 a4 = scar(q, c4, t4, px);
		float chipped = max(max(max(a0.y, a1.y), max(a2.y, a3.y)), a4.y); float heat = max(max(max(a0.x * t0.w, a1.x * t1.w), max(a2.x * t2.w, a3.x * t3.w)), a4.x * t4.w); float slit = max(max(max(a0.x, a1.x), max(a2.x, a3.x)), a4.x);
		hot = mix(hot, vec3(0.62, 0.90, 0.96) * mix(0.8, 1.1, step(0.5, f)), chipped * 0.85); hot = mix(hot, vec3(0.01, 0.15, 0.29), slit); hot = mix(hot, vec3(1.0), heat);
		ALBEDO = mix(hot, vec3(1.0), flash);
	} else {
		// 飛んでいる。割れた瞬間は、芯の光を背にして暗く、切り口だけが熱い。小さい物から先に冷める
		float cool = smoothstep(0.02, kind > 1 ? 0.30 : 0.22 + 0.30 * seed_, age); float k = -0.45 * n.x + 0.72 * n.y + 0.42 * n.z + 0.18 * (seed_ - 0.5); float rim = 1.0 - abs(f);
		vec3 c = mix(vec3(0.012, 0.10, 0.22), vec3(0.02, 0.27, 0.47), smoothstep(-0.22, -0.18, k)); c = mix(c, vec3(0.08, 0.52, 0.76), smoothstep(0.26, 0.30, k)); c = mix(c, vec3(0.62, 0.93, 1.0), smoothstep(0.70, 0.74, k)); c = mix(c, vec3(0.45, 0.86, 1.0), 0.65 * smoothstep(0.66, 0.70, rim));
		if (kind < 2) c *= mix(1.12, 0.72, smoothstep(0.0, 0.28, edge));      // 透ける物は、縁ほど明るい
		if (kind == 0) c = mix(vec3(0.01, 0.08, 0.19), c * vec3(0.55, 0.72, 0.85), smoothstep(0.0, 0.12, age));
		else {
			c = mix(mix(vec3(0.40, 0.88, 1.0), vec3(1.0), smoothstep(-0.2, 0.3, k)), c, cool);
			if (kind == 1) { float rib = fract(distance(rp, frame[2] * 1.5) * 3.2 + 0.35 * sin(seed_ * 40.0 + rp.y * 2.0)); c *= mix(1.0, 0.72, smoothstep(0.0, 0.10, rib) * (1.0 - smoothstep(0.10, 0.42, rib))); }      // 貝殻のような割れ口の波
		}
		if (kind < 2) c = mix(c, mix(vec3(1.0), vec3(0.58, 0.92, 1.0), cool), (kind == 0 ? 0.55 : 0.75) * (1.0 - smoothstep(0.008 - px, 0.008 + px, edge)));      // 縁の光
		if (kind == 4) c = mix(vec3(0.05, 0.34, 0.50), vec3(0.85, 1.0, 1.0), smoothstep(0.10, 0.60, k)) * (1.0 - 0.6 * smoothstep(1.3, 1.9, age));      // 最後まで舞う、細かいきらめき
		ALBEDO = mix(c, vec3(1.0), flash);
	}
}
