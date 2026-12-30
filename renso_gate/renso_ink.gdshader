shader_type spatial;
// 輪郭線の番号の絵。works_gate/works_ink.gdshader と同じ物に、床より下を床の高さへつぶす1行を足した(刺さった子機や鋤の、埋まった先の線が床に透けないように)。
// UV.x = 部品の番号、UV.y = 関節の番号。関節の置き場所は、1つにつき3行の表で受け取る。閉じた形なので、裏の面は描かない。
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;
uniform int mesh_id_base = 1;
uniform bool use_part_ids = true;     // 番号が足りない時は、1枚で1つの番号
uniform float player_tag = 0.0;
uniform int role_code = 1;
uniform vec4 joint_rows[288];
varying flat vec3 encoded_id;

void vertex() {
    int k = int(UV.y + 0.5) * 3;
    vec4 at = vec4(VERTEX, 1.0);
    VERTEX = vec3(dot(joint_rows[k], at), dot(joint_rows[k + 1], at), dot(joint_rows[k + 2], at));
    VERTEX.y += max(0.0, -(MODEL_MATRIX * vec4(VERTEX, 1.0)).y);
    int index = ((mesh_id_base + (use_part_ids ? int(UV.x + 0.5) : 0)) * 1733) % 4096;
    encoded_id = vec3(float(index % 64) / 63.0, float(role_code) / 8.0 + player_tag, float((index / 64) % 64) / 63.0);
}

void fragment() {
    ALBEDO = encoded_id;
}
