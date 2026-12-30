shader_type spatial;
// 建屋と床の塗り。明るさは世界の向きだけで決め、カメラの上下で床の明るさが段で跳ねないようにする。
// UV.x = 塗りの番号。広場(暗い青灰)と上の床(土色)を、色でも見分ける。
render_mode unshaded, cull_back, shadows_disabled;
uniform vec3 tones[64];
uniform float lamps[64];
uniform vec3 tint = vec3(1.02, 1.03, 1.07);
varying vec3 wn;
varying flat vec4 pigment;
void vertex() {
    int m = int(UV.x + 0.5);
    wn = mat3(MODEL_MATRIX) * NORMAL;
    pigment = vec4(tones[m], lamps[m]);
}
void fragment() {
    vec3 n = normalize(wn);
    float side = dot(n, vec3(0.36, 0.30, 0.88));
    float s = n.y > 0.62 ? 1.0 : (n.y < -0.4 ? 0.50 : (side > 0.42 ? 0.86 : (side > -0.2 ? 0.72 : 0.60)));
    ALBEDO = pigment.a > 0.5 ? pigment.rgb : clamp(pigment.rgb * tint * s, vec3(0.0), vec3(1.0));
}
