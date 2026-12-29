shader_type spatial;
// 撃破で飛び散る、割れた板。3段の平らな塗り。
render_mode unshaded, cull_back, shadows_disabled;
varying flat vec3 tone;
void vertex() {
    vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
    float key = dot(n, vec3(-0.4264, 0.7159, 0.5633));
    tone = COLOR.rgb * (key > 0.45 ? 1.0 : (key > -0.1 ? 0.78 : 0.55));
}
void fragment() {
    ALBEDO = tone;
}
