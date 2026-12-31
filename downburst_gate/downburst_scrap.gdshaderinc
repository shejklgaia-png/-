// 鉄片の動き。塗り(downburst_scrap.gdshader)と縁取り(downburst_scrap_rim.gdshader)が同じ計算を使う
uniform vec3 centre;            // 画面の中心(自機)の床
uniform float tile = 24.0;
uniform vec4 column[3];         // 渦の x z、始まってからの秒、崩れ始めてからの秒(-1 はまだ)
uniform vec3 shake;             // 震える所の x z と強さ
uniform float clock = 0.0;
const float GATHER = 1.16;      // 送風機が一回りして、風を投げるまで
const float TALL = 3.5;
varying mediump vec3 paint;
varying mediump vec3 norm;

mat3 turn(vec3 k, float a) {
	float c = cos(a); float s = sin(a); vec3 t = k * (1.0 - c);
	return mat3(vec3(t.x * k.x + c, t.x * k.y + s * k.z, t.x * k.z - s * k.y), vec3(t.y * k.x - s * k.z, t.y * k.y + c, t.y * k.z + s * k.x), vec3(t.z * k.x + s * k.y, t.z * k.y - s * k.x, t.z * k.z + c));
}
// 渦の中での場所。x まわりの角、y 半径、z 高さ。鉄片は3本のらせんのどれかに乗って昇り、らせんごと回る。
// 根元は細く、上ほど広い。大きい片は外側。根元ほど巻きが強いので、下ほど速く回る。上まで昇ると外へこぼれ、また吸い込まれる
vec3 ride(float t, float h, float h2, float size) {
	float rate = 0.17 + 0.09 * h2;
	float x = fract(max(0.0, t) * rate + fract(h * 7.13 + h2 * 3.77));
	float up = x < 0.84 ? x / 0.84 : 1.0 - (x - 0.84) / 0.16;
	float spill = smoothstep(0.78, 0.92, x) * (1.0 - smoothstep(0.94, 1.0, x));
	float r = 0.34 + 1.28 * pow(up, 1.35) + 0.42 * (size - 0.40) + 0.40 * spill;
	float strand = floor(fract(h * 13.7) * 3.0);
	float stray = (fract(h * 31.1 + h2 * 5.9) - 0.5) * (fract(h2 * 17.3) < 0.14 ? 2.4 : 0.52);
	return vec3(strand * 2.0944 + stray + 12.5 * up - 5.0 * up * up + 4.6 * t, r, 0.10 + (TALL - 0.3) * up);
}
void vertex() {
	float h = INSTANCE_CUSTOM.x;
	float h2 = INSTANCE_CUSTOM.w;
	float size = INSTANCE_CUSTOM.y;
	vec3 home = MODEL_MATRIX[3].xyz;
	vec3 local = VERTEX - home;
	vec3 face = normalize(NORMAL);
	mat3 pose = turn(vec3(0.0, 1.0, 0.0), INSTANCE_CUSTOM.z * 6.2832);
	vec3 at = home;
	float seen = 1.0;
	float slim = 1.0;
	int own = int(COLOR.r * 5.0 + 0.5) - 1;
	mat3 hug = pose;      // 渦の筒に沿わせた向き。長い辺を回る向きへ、少し上向きに
	vec3 lean = normalize(vec3(cos(h * 40.0), 0.25, sin(h * 40.0)));
	if (own < 0) {
		vec2 gap = mod(home.xz - centre.xz + 0.5 * tile, vec2(tile)) - 0.5 * tile;
		at = vec3(centre.x + gap.x, 0.0, centre.z + gap.y);
		seen = smoothstep(0.0, 2.5, 0.5 * tile - max(abs(gap.x), abs(gap.y)));
		float power = shake.z * (1.0 - smoothstep(4.0, 10.0, distance(at.xz, shake.xy)));
		float beat = clock * (38.0 + 17.0 * h) + h * 60.0;
		at.y += (0.10 + 0.12 * h2) * power * abs(sin(beat));
		pose = turn(lean, 0.5 * power * sin(beat)) * pose;
	} else {
		vec4 c = column[own];
		float t0 = 0.10 + 0.50 * COLOR.g + 0.12 * h;
		float t1 = t0 + 0.75 + 0.20 * h2;
		float end = c.w >= 0.0 ? c.z - c.w : c.z;
		vec3 spin = ride(end, h, h2, size);
		vec3 up = vec3(c.x + cos(spin.x) * spin.y, spin.z, c.y + sin(spin.x) * spin.y);
		// 上ほど、ゆっくり大きく揺れる
		up.xz += vec2(sin(end * 2.1 + h * 0.6), cos(end * 1.7)) * 0.30 * spin.z / TALL;
		float ca = cos(spin.x);
		float sa = sin(spin.x);
		float tip = 0.44 + 0.15 * sin(end * (3.0 + 4.0 * h2) + h * 20.0);
		vec3 along = vec3(-sa * cos(tip), sin(tip), ca * cos(tip));
		vec3 outward = normalize(vec3(ca, 0.22 * sin(end * (4.0 + 3.0 * h) + h2 * 20.0), sa));
		outward = normalize(outward - along * dot(outward, along));
		hug = mat3(along, outward, cross(along, outward));
		float tumble = (end - t0) * (5.0 + 6.0 * h2);
		if (COLOR.b > 0.5) {
			// 崩れる。回っていた勢いのまま外へばらけ、床の置き場所へ落ちる
			float fall = 0.55 + 0.22 * sqrt(up.y) + 0.15 * h;
			float k = clamp((c.w - 0.20 * h) / fall, 0.0, 1.0);
			at.xz = mix(up.xz, home.xz, 1.0 - pow(1.0 - k, 1.4));
			at.y = up.y * (1.0 - k * k) + 1.1 * k * (1.0 - k) + 0.16 * abs(sin(min(max(c.w - 0.20 * h - fall, 0.0) * 9.0, 3.1416)));
			pose = turn(lean, tumble * (1.0 - smoothstep(0.7, 1.0, k))) * pose;
			float hold = 1.0 - smoothstep(0.0, 0.35, k);
			slim = mix(1.0, mix(0.52, 1.0, smoothstep(0.1, 0.62, spin.z / TALL)), hold);
			pose = mat3(normalize(mix(pose[0], hug[0], hold)), normalize(mix(pose[1], hug[1], hold)), normalize(mix(pose[2], hug[2], hold)));
		} else {
			float now = c.z;
			float power = smoothstep(0.0, 0.18, now) * step(now, t0);
			float beat = now * (40.0 + 17.0 * h) + h * 60.0;
			float u = smoothstep(0.0, 1.0, clamp((now - t0) / (t1 - t0), 0.0, 1.0));
			// 床を引きずられ、跳ねながら渦の根元へ巻き込まれて、そのまま昇る
			vec2 off = home.xz - c.xy;
			float far = length(off);
			float a0 = atan(off.y, off.x);
			float a1 = spin.x;
			float ang = a1 + (mod(a0 - spin.x + 6.2832 * 40.0, 6.2832) - 6.2832) * (1.0 - u);
			float r = mix(far, spin.y, u * u * (1.6 - 0.6 * u));
			vec2 drag = c.xy + vec2(cos(ang), sin(ang)) * r;
			at.xz = now < t0 ? home.xz : drag;
			at.y = mix(0.22 * abs(sin((now - t0) * 17.0 + h * 9.0)) * step(t0, now) * (1.0 - u) + 0.20 * power * abs(sin(beat)), up.y, u * u * u);
			pose = turn(lean, 0.6 * power * sin(beat) + tumble * u + 1.2 * sin((now - t0) * 15.0) * (1.0 - u) * step(t0, now)) * pose;
			float hold = smoothstep(0.55, 1.0, u);
			slim = mix(1.0, mix(0.52, 1.0, smoothstep(0.1, 0.62, spin.z / TALL)), hold);
			pose = mat3(normalize(mix(pose[0], hug[0], hold)), normalize(mix(pose[1], hug[1], hold)), normalize(mix(pose[2], hug[2], hold)));
		}
	}
	vec3 shape = vec3(0.75 + 0.75 * h2, 1.0, 0.70 + 0.75 * h);
	// 渦の根元にいる間は小さく見せ、足元を細く締める
	if (own >= 0) slim *= mix(1.0, 0.62, smoothstep(0.7, 1.1, size));      // 大きい片は、渦の中では絞る
	vec3 grown = local * shape * size * slim;
#ifdef RIM
	// 縁取り。渦に入った鉄片だけ、外へ太らせて裏側を暗く塗る
	grown += normalize(vec3(sign(local.x), sign(local.y - 0.04) * 0.8, sign(local.z))) * 0.026 * (own < 0 ? 0.0 : 1.0);
#endif
	// カメラと自機の間に入った鉄片は小さくして、渦の中でも自機の姿を隠さない
	if (own >= 0) {
		vec3 sight = centre + vec3(0.0, 0.95, 0.0) - CAMERA_POSITION_WORLD;
		float reach = length(sight);
		sight /= reach;
		vec3 to = at - CAMERA_POSITION_WORLD;
		float deep = dot(to, sight);
		float off = length(to - sight * deep);
		seen *= mix(1.0, smoothstep(0.55, 1.35, off) * 0.88 + 0.12, 1.0 - smoothstep(reach - 0.5, reach + 0.1, deep));
	}
	VERTEX = at + pose * grown * max(seen, 0.001);
	norm = pose * (face / shape);
	// 暗い鉄。黒い鉄、灰色の鉄、赤黒い錆の3色で、送風機の橙とは離す。床では切り口も沈め、渦の中だけ切り口を光らせる
	float kind = fract(h2 * 9.7 + h * 2.3);
	vec3 tint = kind < 0.16 ? vec3(0.36, 0.25, 0.21) : (kind < 0.52 ? vec3(0.44, 0.48, 0.52) : vec3(0.28, 0.31, 0.35));
	float cut = 1.0 - smoothstep(0.3, 0.7, abs(face.y));
	paint = own < 0 ? mix(tint * (0.72 + 0.30 * h), vec3(0.55, 0.58, 0.60), cut * 0.55) : mix(tint * (1.45 + 0.50 * h), vec3(0.95, 0.97, 0.97), cut * 0.80);
}
