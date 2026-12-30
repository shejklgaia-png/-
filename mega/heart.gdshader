shader_type spatial;
// 核の結晶。割れる前、斬られてひびが入る間、砕けて飛ぶ間を、1つの形と1回の描画で見せる。形と飛び方は heartstone.gd が頂点に持たせる
// vertex() では、配列、ループ、逆行列、自作の関数を使わない(スマホで面が裂けたことがある)
render_mode unshaded, cull_back;
uniform sampler2D map : filter_linear, repeat_disable; uniform mediump sampler2D relief : filter_linear_mipmap, repeat_disable; uniform mediump sampler2D grain : filter_linear_mipmap, repeat_enable;      // ひびの地図。作り方は heartstone.gd の先頭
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
varying vec3 rp; varying vec3 rn; varying vec3 own; varying vec3 eye_; varying float age; varying float edge; varying float seed_; varying float iso; varying highp vec2 cut_; varying flat int kind;

void vertex() {
	rp = VERTEX; own = CUSTOM0.xyz; seed_ = CUSTOM0.w; rn = NORMAL; cut_ = UV2; edge = UV.x; kind = int(UV.y + 0.5); age = -1.0; iso = 0.0;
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
vec2 fold(vec3 p) { vec3 q = p * frame; q /= abs(q.x) + abs(q.y) + abs(q.z); vec2 u = q.xy; if (q.z < 0.0) u = (1.0 - abs(q.yx)) * vec2(q.x >= 0.0 ? 1.0 : -1.0, q.y >= 0.0 ? 1.0 : -1.0); return u * 0.5 + 0.5; }
vec4 look(vec3 p) { return textureLod(map, fold(p), 0.0); }
// 刃の跡。x=溝 y=欠けた縁 z=溝の向こう側へ向かう傾き
vec3 scar(vec3 p, vec4 c, vec4 t, float px) {
	if (c.w <= 0.0) return vec3(0.0);
	float x = dot(p, t.xyz) / c.w; float y = dot(p, cross(c.xyz, t.xyz)) - 0.05 * x * x; if (abs(x) > 1.0 || abs(y) > 0.2 || dot(p, c.xyz) < 0.0) return vec3(0.0);
	float e = 1.0 - x * x; float w = 0.026 * e; float side = y > 0.0 ? 2.1 : 0.0; float k = x * 9.0 + c.x * 17.0 + side; float big = 0.42 + 0.30 * sin(k) + 0.18 * sin(k * 2.3 + 1.7) + 0.10 * sin(k * 5.1 + side);      // 欠けた縁は、ゆるくうねる。のこぎりの歯のような筋は出さない
	float over = abs(y) - w - 0.034 * big * e; float lip = 1.0 - smoothstep(-0.010 - px, px, over); return vec3(1.0 - smoothstep(w - px, w + px, abs(y)), lip, lip * sign(y));
}
// 面の上の傾き(画面の1画素ごとの増え方)を、見ている側の向きのずれへ直す。絵の凹凸も、式で作る溝も、これ1つで面を傾ける
vec3 lift(vec2 s, vec3 X, vec3 Y) { float a = dot(X, X); float b = dot(X, Y); float c = dot(Y, Y); float d = max(a * c - b * b, 1e-12); return (X * (c * s.x - b * s.y) + Y * (a * s.y - b * s.x)) / d; }
// 面の向き f で、結晶の色を4段に分ける
vec3 ramp(float f, vec3 a, vec3 b, vec3 c, vec3 d) { return mix(mix(mix(a, b, smoothstep(0.30, 0.34, f)), c, smoothstep(0.62, 0.66, f)), d, smoothstep(0.90, 0.93, f)); }
void fragment() {
	vec3 n = normalize(NORMAL); vec3 V = normalize(-VERTEX); float px = length(fwidth(rp)) * 0.6 + 0.0005; vec3 leak = mix(vec3(0.80, 1.0, 1.0), vec3(1.0, 0.97, 0.94), alert);
	vec3 X = dFdx(VERTEX); vec3 Y = dFdy(VERTEX); vec3 rX = dFdx(rp); vec3 rY = dFdy(rp); const vec3 KEY = vec3(-0.46, 0.66, 0.59);
	float far_ = clamp(1.0 - px * 40.0, 0.0, 1.0) * (0.25 + 0.75 * smoothstep(0.08, 0.42, dot(n, V)));      // 遠いほど凹凸を弱める(ちらつかせない)。斜めから見る面も弱める
	if (kind == 3) { float f = dot(n, V) + 0.10 * rn.y; ALBEDO = mix(mix(vec3(0.05, 0.50, 0.76), vec3(0.34, 0.86, 1.0), smoothstep(0.42, 0.48, f)), vec3(0.94, 1.0, 1.0), fly >= 0.0 ? 1.0 : smoothstep(0.86, 0.92, f)); }      // 芯は真ん中だけ白い
	else if (age < 0.0 && kind == 1) {      // 隙間の壁と、欠けた穴の奥。奥ほど明るい。割れ口の波と肌で、面が光を散らす
		float r = length(cut_); vec2 g = texture(grain, cut_ * 1.1 + seed_).rg - 0.5; float wave = cos(r * 21.0 + seed_ * 9.0 + 5.0 * g.x) * smoothstep(0.03, 0.25, r);
		vec3 m = normalize(n - (lift(vec2(dFdx(r), dFdy(r)) * wave * 0.40 + (g.x * vec2(dFdx(cut_.x), dFdy(cut_.x)) + g.y * vec2(dFdx(cut_.y), dFdy(cut_.y))) * 0.45, X, Y)) * far_); float k = dot(m, V) * 0.45 + dot(m, KEY) * 0.55;
		float dd = smoothstep(1.52, 0.75, length(rp) + 0.05 * rn.x); dd = max(dd, 0.22 * smoothstep(0.45, 0.85, crack)); dd = mix(dd, 1.0, 0.22 * smoothstep(0.55, 0.90, kern)); dd += 0.62 * smoothstep(0.30, 0.85, crack) * smoothstep(1.62, 1.20, length(rp)) * mix(0.66, 1.0, smoothstep(0.95, 1.35, length(rp)));      // 壊れる直前は、すき間も奥からの光で満ちる dd += (k - 0.45) * 0.75;
		vec3 c = mix(vec3(0.012, 0.16, 0.31), vec3(0.03, 0.40, 0.62), smoothstep(0.10, 0.16, dd)); c = mix(c, vec3(0.10, 0.70, 0.92), smoothstep(0.36, 0.42, dd)); c = mix(c, vec3(0.42, 0.90, 1.0), smoothstep(0.78, 0.84, dd)); c = mix(c, vec3(0.92, 1.0, 1.0), smoothstep(1.10, 1.18, dd)); { float gb_ = texture(grain, cut_ * 2.3 + seed_).b; c *= mix(vec3(0.86 + 0.28 * gb_), vec3(0.70 + 0.55 * gb_, 0.95 + 0.10 * gb_, 1.0), smoothstep(0.70, 1.05, dd)); }
		c = mix(c, mix(vec3(0.85, 1.0, 1.0), vec3(0.30, 0.82, 1.0), smoothstep(0.75, 1.0, dd)), 0.42 * smoothstep(-0.3, 0.6, sin(rp.x * 5.0 + rp.y * 6.3 + seed_ * 9.0)) * (1.0 - smoothstep(0.003, 0.013 + 0.016 * g.x, edge)));
		if (iso < 0.08) { float f = dot(normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * (rp / vec3(2.25, 2.96, 2.25))), V) + 0.05; vec3 h = ramp(f, vec3(0.02, 0.30, 0.50), vec3(0.05, 0.62, 0.85), vec3(0.22, 0.92, 1.0), vec3(0.80, 1.0, 1.0)); c = mix(mix(h, ramp(f, vec3(0.010, 0.13, 0.26), vec3(0.02, 0.27, 0.46), vec3(0.05, 0.45, 0.66), vec3(0.20, 0.70, 0.86)), 0.85 * smoothstep(0.0, 0.55, crack)), c, smoothstep(0.0, 0.08, iso)); }      // ひびがまだ届いていない所は、すき間から光を漏らさない
		ALBEDO = mix(c * mix(0.78, 1.0, min(live, 1.0)), vec3(1.0), flash);
	}
	else if (age < 0.0) {
		vec3 p = normalize(rp); vec3 ray = normalize(mix(normalize(rp - eye_), -rn, 0.35)); vec3 tilt = vec3(0.0); float frost = 0.0; float line = 0.0; float hair = 0.0; float pit = 0.0; float sheet = 0.0; float glow = 0.0; float near_ = 0.0; float wall = 0.0; float w = 0.0; float s = smoothstep(0.0, 0.55, crack);
		if (crack > 0.0) {
			vec4 m = look(p); float o = crack - m.g; bool split = cut_.x < 8.0; float d = split ? cut_.x : m.r * 0.25; vec2 dg = vec2(dFdx(d), dFdy(d));
			vec4 R = textureLod(relief, fold(p), clamp(log2(px / 0.0042), 0.0, 6.0)); vec3 G = frame * (R.rgb * 2.0 - 1.0); float open = smoothstep(0.0, 0.10, o);
			// 表のくぼみ: ひびが届いた所から、縁が貝殻のように欠け、斬られた所は細かく砕ける
			tilt = lift(vec2(dot(G, rX), dot(G, rY)), X, Y) * open * 1.55; frost = R.a * open; float fr_ = textureLod(relief, fold(p), clamp(log2(px / 0.0042), 0.0, 6.0) + 3.0).a * open; d = max(0.0, d - 0.011 * fr_ * smoothstep(8.0, 14.0, degrees(acos(clamp(dot(p, frame[2]), -1.0, 1.0)))));      // 欠けた所は、溝の口が広がる
			// 大きなひび: V字の溝。縁は斜めに落ち、底だけが光る
			float main_ = smoothstep(0.38, 0.72, 0.5 + 0.32 * sin(rp.x * 3.3 + rp.y * 2.1 + 0.6) + 0.24 * sin(rp.y * 3.7 - rp.z * 2.9 - rp.x * 1.3 + 2.2)); main_ = max(main_, 1.0 - smoothstep(9.0, 26.0, degrees(acos(clamp(dot(p, frame[2]), -1.0, 1.0)))));      // 主のひび。場所ごとに太い筋と細い枝に分ける
			w = o > 0.0 ? 0.004 + 0.034 * mix(0.14, 1.55, main_) * pow(clamp(o / 0.60, 0.0, 1.0), 1.1) * (1.0 + 0.6 * sin(rp.x * 7.1 + rp.y * 9.3 + rp.z * 6.7)) : 0.0; w *= 1.0 + 0.45 * smoothstep(0.35, 0.85, crack); w = o > 0.0 ? max(w, px * mix(0.9, 1.8, main_)) : 0.0;      // 離れても、溝が画面から消えない太さ
			vec3 gd = lift(dg, X, Y); gd /= max(length(gd), 0.3); if (!split) gd *= 0.35;      // 地図から読む距離は刻みが粗く、傾きがざらつくので弱める
			float jag = 0.5 + 0.26 * sin(rp.x * 8.3 + rp.y * 11.9 - rp.z * 9.7) + 0.24 * sin(rp.x * 13.1 - rp.y * 7.3 + rp.z * 15.7 + 1.3); float lip = w * (1.5 + 0.9 * main_ * jag) + 0.005 * open;      // 主のひびの両側は、ゆるくうねって欠ける
			 float in_ = step(0.0, o) * (1.0 - smoothstep(lip - px, lip + px, d)); pit = step(0.0, o) * (1.0 - smoothstep(w - px, w + px, d)); tilt -= gd * (in_ * (0.45 + 9.0 * w) + pit * (0.8 + 9.0 * w));      // 太いひびほど深い
			near_ = smoothstep(0.25, 0.80, crack);      // 壊れる直前ほど、奥の光が太く、強く漏れる
			float bed = w * mix(mix(0.16, 0.52, main_), mix(0.55, 0.86, main_), near_) * (1.0 + 0.38 * sin(rp.x * 23.0 + rp.y * 31.0 + rp.z * 27.0)); bed = max(bed, px * mix(0.5, 1.6, main_)); line = step(0.0, o) * (1.0 - smoothstep(bed - px, bed + px, d)) * mix(mix(0.30, 1.0, main_), 1.0, near_ * 0.7); wall = 1.0 - smoothstep(bed, max(w, bed + px), d); glow = open * exp(-max(d - w, 0.0) * mix(17.0, 9.0, near_));
			// 細いひび: 途中から走る筋。片側へ光が抜ける
			float o2 = crack - m.a; float w2 = o2 > 0.0 ? 0.0022 + 0.0042 * clamp(o2 / 0.15, 0.0, 1.0) : 0.0; float h = m.b * 0.10; hair = step(0.0, o2) * (1.0 - smoothstep(w2 - px, w2 + px, h)); float gap_ = smoothstep(-0.15, 0.25, sin(rp.x * 9.1 + rp.y * 12.7 + rp.z * 10.3) + 0.5 * sin(rp.y * 23.0 - rp.x * 19.0)); hair *= gap_;
			if (split && cut_.y < 8.0) { float o3 = o - 0.22; float w3 = 0.0018 + 0.0035 * clamp(o3 / 0.4, 0.0, 1.0); float e3 = step(0.0, o3) * (1.0 - smoothstep(w3 - px, w3 + px, cut_.y)); hair = max(hair, e3 * gap_); vec3 g3 = lift(vec2(dFdx(cut_.y), dFdy(cut_.y)), X, Y); tilt -= g3 / max(length(g3), 0.3) * step(0.0, o3) * (1.0 - smoothstep(w3, w3 * 3.0 + px, cut_.y)) * 0.35; }
			// 奥へ続く割れ目の面。表面の下をのぞく
			vec4 m2 = look(rp + ray * 0.17); sheet = 0.55 * (1.0 - smoothstep(0.018, 0.070, m2.r * 0.25)) * smoothstep(0.04, 0.14, crack - m2.g);
		}
		vec3 q = p * 1.55; vec3 a0 = scar(q, c0, t0, px); vec3 a1 = scar(q, c1, t1, px); vec3 a2 = scar(q, c2, t2, px); vec3 a3 = scar(q, c3, t3, px); vec3 a4 = scar(q, c4, t4, px);
		float chipped = max(max(max(a0.y, a1.y), max(a2.y, a3.y)), a4.y); float heat = max(max(max(a0.x * t0.w, a1.x * t1.w), max(a2.x * t2.w, a3.x * t3.w)), a4.x * t4.w); float slit = max(max(max(a0.x, a1.x), max(a2.x, a3.x)), a4.x);
		vec3 cn = cross(c0.xyz, t0.xyz) * a0.z + cross(c1.xyz, t1.xyz) * a1.z + cross(c2.xyz, t2.xyz) * a2.z + cross(c3.xyz, t3.xyz) * a3.z + cross(c4.xyz, t4.xyz) * a4.z; vec3 cl = lift(vec2(dot(cn, rX), dot(cn, rY)), X, Y); tilt -= cl * min(1.0, 1.2 / max(length(cl), 0.01)) * 0.60;
		// 傾いた面で、向きの段と、上からの光を決め直す
		vec3 m_ = normalize(n + tilt * far_); float f = dot(m_, V) * 0.70 + dot(n, V) * 0.30 + 0.10 * rn.y; float lamp = dot(m_ - n, KEY); f = clamp(f + lamp * 0.45, 0.0, 1.2);
		vec3 hot = ramp(f, vec3(0.02, 0.30, 0.50), vec3(0.05, 0.62, 0.85), vec3(0.22, 0.92, 1.0), vec3(0.80, 1.0, 1.0)); vec3 deep = ramp(f, vec3(0.010, 0.13, 0.26), vec3(0.02, 0.27, 0.46), vec3(0.05, 0.45, 0.66), vec3(0.20, 0.70, 0.86));
		hot = mix(hot, deep, s * 0.85) * mix(1.0, 0.72 + 0.56 * seed_, iso); hot *= mix(1.0, mix(0.55, 1.0, min(live, 1.0)), smoothstep(0.0, 0.05, crack)); hot = mix(hot, hot * vec3(1.25, 0.86, 0.92) + vec3(0.05, 0.0, 0.01), alert * 0.6);
		hot *= clamp(1.0 + 1.35 * lamp + 0.5 * (dot(m_, V) - dot(n, V)), 0.35, 1.9);      // 段だけだと浅いくぼみが消えるので、傾きに合わせて明るさも続けて変える
		hot = mix(hot, leak * vec3(0.35, 0.80, 0.95) * mix(0.7, 1.1, live), sheet * (1.0 - frost)); hot += mix(vec3(0.03, 0.30, 0.38), vec3(0.10, 0.46, 0.52), near_) * (floor(glow * 3.0 + 0.4) / 3.0) * mix(0.45, 1.0, live) * s;      // ひびの底の光が、まわりの結晶へにじむ
		hot = mix(hot, vec3(0.50, 0.84, 0.92) * (0.42 + 0.75 * f), clamp(frost * 0.75 + chipped * 0.34, 0.0, 0.85));
		hot = mix(hot, vec3(0.005, 0.055, 0.12) + vec3(0.02, 0.24, 0.34) * smoothstep(-0.05, 0.32, lamp), max(pit, slit) * 0.92); hot = mix(hot, leak * vec3(0.16, 0.74, 0.95), pit * wall * wall * mix(0.45, 0.95, near_)); hot += vec3(0.42, 0.55, 0.58) * smoothstep(0.24, 0.46, lamp) * (1.0 - max(pit, slit));      // 光の当たる側の縁だけ、白く光る
		hot = mix(hot, leak * vec3(0.62, 0.92, 1.0), hair * (0.30 + 0.25 * sin(rp.x * 11.0 + rp.y * 8.0 + rp.z * 13.0))); hot = mix(hot, min(leak * mix(0.92, 1.25, live) + 0.10 * near_, vec3(1.0)), line); hot = mix(hot, vec3(1.0), heat);
		ALBEDO = mix(hot, vec3(1.0), flash);
	} else {
		// 飛んでいる。割れた瞬間は、芯の光を背にして暗く、切り口だけが熱い。小さい物から先に冷める
		float rough = 0.0; vec3 m = n; float spark = 0.0;
		if (kind == 1) {      // 割れ口: 起点のそばは鏡のように平らで、離れるほど波が立ち、縁は荒れる
			float r = length(cut_); vec3 g = texture(grain, cut_ * 1.1 + seed_).rgb; g.xy -= 0.5; rough = smoothstep(0.12, 0.60, r) * (0.35 + 0.65 * step(0.4, fract(seed_ * 7.3))); float wave = cos(r * (19.0 + 8.0 * seed_) + seed_ * 40.0 + 5.0 * g.x) * smoothstep(0.02, 0.20, r) * (1.0 - 0.5 * rough);
			m = normalize(n - lift(vec2(dFdx(r), dFdy(r)) * wave * 0.42 + (g.x * vec2(dFdx(cut_.x), dFdy(cut_.x)) + g.y * vec2(dFdx(cut_.y), dFdy(cut_.y))) * (0.16 + 0.62 * rough), X, Y) * far_); spark = g.z * rough;
		} else if (kind == 0) { vec4 R = textureLod(relief, fold(normalize(rp)), clamp(log2(px / 0.0042), 0.0, 6.0)); vec3 G = frame * (R.rgb * 2.0 - 1.0); m = normalize(n + lift(vec2(dot(G, rX), dot(G, rY)), X, Y) * far_ * 1.15); spark = R.a * 0.6; vec4 q = look(rp); spark = max(spark, 0.7 * (1.0 - smoothstep(0.004, 0.009 + px, q.b * 0.10)) * step(q.a, 0.95)); }
		float cool = smoothstep(0.02, kind > 1 ? 0.30 : 0.22 + 0.30 * seed_, age); float k = -0.45 * m.x + 0.72 * m.y + 0.42 * m.z + 0.18 * (seed_ - 0.5); float dk = dot(m - n, vec3(-0.45, 0.72, 0.42)); k -= dk * 0.45; float soft = kind == 1 ? 0.05 : 0.02; float rim = 1.0 - abs(dot(m, V)); vec3 T = refract(-V, m, 0.72); float deep_ = fract(dot(T, vec3(2.1, 3.3, 1.7)) + seed_);      // 中で折れ曲がった光の筋
		vec3 c = mix(vec3(0.012, 0.10, 0.22), vec3(0.02, 0.27, 0.47), smoothstep(-0.20 - soft, -0.20 + soft, k)); c = mix(c, vec3(0.08, 0.52, 0.76), smoothstep(0.28 - soft, 0.28 + soft, k)); c = mix(c, vec3(0.36, 0.80, 0.95), smoothstep(0.62 - soft, 0.62 + soft, k)); c = mix(c, vec3(0.80, 0.97, 1.0), smoothstep(0.86 - soft, 0.86 + soft, k)); c *= clamp(1.0 + 1.5 * dk, 0.4, 1.8); c = mix(c, vec3(0.45, 0.86, 1.0), 0.65 * smoothstep(0.66, 0.70, rim));
		if (kind < 2) { c = mix(c, c * 1.5 + vec3(0.02, 0.10, 0.13), smoothstep(0.62, 0.66, deep_) * (1.0 - smoothstep(0.84, 0.88, deep_)) * 0.7); c *= mix(1.12, 0.78, smoothstep(0.0, 0.28, edge)); }      // 透ける物は、縁ほど明るい
		float ax_ = dot(normalize(own + vec3(1e-5)), frame[2]) - 0.35 * (length(own) - 1.0); float tone = 0.42 + 0.33 * step(0.10, ax_) + 0.45 * step(0.62, ax_); float burst = 1.0 - smoothstep(0.05, 0.26, age); float core_ = smoothstep(1.45, 0.55, length(rp)); if (kind == 1) c = mix(c, vec3(0.34, 0.66, 0.78), 0.10) * (0.88 + 0.30 * spark) * mix(vec3(0.34, 0.62, 0.80), vec3(1.28), core_) * mix(vec3(0.42, 0.62, 0.80), vec3(1.0), clamp((tone - 0.42) / 0.78, 0.0, 1.0));      // 断面は、すりガラスのようにくもる
		if (kind == 0) { float f = dot(m, V) + 0.10 * rn.y; vec3 deep = ramp(f, vec3(0.010, 0.13, 0.26), vec3(0.02, 0.27, 0.46), vec3(0.05, 0.45, 0.66), vec3(0.20, 0.70, 0.86)) * clamp(1.0 + 1.3 * dk, 0.5, 1.6); float gl = smoothstep(0.90, 0.94, dot(reflect(-V, normalize(mix(n, m, 0.08))), vec3(-0.45, 0.72, 0.53))); c = mix(deep, mix(deep * 0.62, c * vec3(0.30, 0.50, 0.70), 0.45), smoothstep(0.0, 0.35, age)); c = mix(c, vec3(0.40, 0.86, 1.0), spark * 0.28); c = mix(c, vec3(0.50, 0.90, 1.0), gl * 0.7); }      // 付いていた時の塗りから、続けて変える
		else { vec3 h = mix(vec3(0.07, 0.46, 0.74), vec3(0.32, 0.84, 1.0), smoothstep(-0.32, -0.12, k)); h = mix(h, vec3(0.62, 0.95, 1.0), smoothstep(0.42, 0.62, k)); h *= (0.88 + 0.30 * spark) * mix(vec3(0.10, 0.32, 0.56), vec3(1.22 + 1.5 * burst), core_) * mix(vec3(0.45, 0.65, 0.82), vec3(1.0), clamp((tone - 0.42) / 0.78, 0.0, 1.0)); c = mix(h * clamp(1.0 + 1.3 * dk, 0.55, 1.6), c, cool); }      // 割れた瞬間は中の光を含んで明るい。面の向きの差は残す
		if (kind < 2) c = mix(c, mix(vec3(1.0), vec3(0.58, 0.92, 1.0), cool), (kind == 0 ? 0.70 : 0.50) * mix(0.45, 1.0, clamp((tone - 0.42) / 0.78, 0.0, 1.0)) * (1.0 - smoothstep(0.008 - px, 0.008 + px, edge)));      // 縁の光
		if (kind == 4) c = mix(vec3(0.05, 0.34, 0.50), vec3(0.85, 1.0, 1.0), smoothstep(0.10, 0.60, k)) * (1.0 - 0.6 * smoothstep(1.3, 1.9, age));      // 最後まで舞う、細かいきらめき
		ALBEDO = mix(c, vec3(1.0), flash);
	}
}
