shader_type spatial;
// 破られた壁の穴。板1枚で、壁の厚みと外の空を奥行きどおりに見せる。crack=ひびから漏れる光, open=穴
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float crack = 0.0; uniform float open = 0.0; uniform float seed = 0.0; uniform float size = 2.5; uniform float power = 1.0;
uniform vec3 sky : source_color = vec3(0.86, 0.70, 0.52); uniform vec3 low : source_color = vec3(0.62, 0.47, 0.36); uniform vec3 steel : source_color = vec3(0.075, 0.085, 0.10);
varying vec3 at; varying vec3 dir;
float hash(float n) { return fract(sin(n * 12.9898 + seed * 7.13) * 43758.5453); }
float edge(vec2 p) { float k = (atan(p.y, p.x) / 6.2831853 + 0.5) * 13.0; float i = floor(k); return size * mix(0.74 + 0.36 * hash(i), 0.74 + 0.36 * hash(mod(i + 1.0, 13.0)), fract(k)); }
void vertex() { at = VERTEX; dir = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec2 p = at.xy; float r = length(p); float e = edge(p); vec3 c;
	if (open < 0.5) {
		float k = (atan(p.y, p.x) / 6.2831853 + 0.5) * 13.0 + 0.35 * sin(r * 3.1 + seed); float i = floor(k + 0.5); float w = abs(k - i) * r * 0.48; float l = size * (0.35 + 0.75 * hash(i + 40.0)) * crack;
		float ring = abs(r - size * 0.42 * (0.8 + 0.4 * hash(floor(k)))); float on = max(step(w, 0.085 * (1.0 - r / max(l, 0.01))), step(ring, 0.045) * step(0.55, crack) * step(0.45, hash(floor(k) + 9.0)));
		if (on < 0.5 || r > l && ring > 0.045) discard;
		c = mix(sky, vec3(1.0), 0.45) * (0.5 + 0.9 * crack);
	} else {
		if (r > e) discard;
		vec3 d = normalize(dir); vec2 k = d.xy / max(-d.z, 0.10);
		c = mix(low, sky, smoothstep(-0.30, 0.40, d.y)); c = mix(c, vec3(1.0, 0.93, 0.80), 0.55 * exp(-6.0 * dot(d.xy - vec2(0.12, 0.16), d.xy - vec2(0.12, 0.16))));
		vec2 o = p + k * 9.0; float g = min(abs(o.x * 0.9 + o.y * 0.45 + 1.2), abs(o.x * 0.9 + o.y * 0.45 - 0.7)); float x = abs(fract(o.y * 0.42 + abs(o.x * 0.9 + o.y * 0.45 - -0.25) * 0.36) - 0.5);      // 外に立つクレーンの骨組みの影
		if (g < 0.15 || (x < 0.035 && o.x * 0.9 + o.y * 0.45 > -1.2 && o.x * 0.9 + o.y * 0.45 < 0.7)) c = mix(c, vec3(0.40, 0.31, 0.26), 0.55);
		for (int i = 3; i > 0; i--) {      // 壁の厚み。3枚の裂けた層が、奥へ行くほど小さい穴になる
			vec2 q = p + k * float(i) * 0.75; float w = edge(q * mat2(vec2(cos(float(i)), sin(float(i))), vec2(-sin(float(i)), cos(float(i))))) * (1.0 - 0.055 * float(i)) - length(q);
			if (w < 0.0) c = steel * (2.6 - 0.5 * float(i)) * (0.75 + 0.5 * step(0.5, fract(atan(q.y, q.x) * 3.0))); else if (w < 0.06) c = mix(steel * 6.0, sky, 0.25);
		}
		if (e - r < 0.06) c = steel * 6.5;
		c *= power;
	}
	ALBEDO = c;
}
