shader_type spatial;
// 輪郭線の番号の絵。1枚にまとめた部品(sera_part_weld.gd)を、部品ごとに別の番号で塗る。番号の付け方は sera_scene_visible_id_multi_open と同じ。
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform int mesh_id_base = 1;
uniform bool use_part_ids = true;     // 番号が足りない時は、1枚で1つの番号
uniform float player_tag = 0.0;
uniform int role_code = 1;
varying vec3 encoded_id;

void vertex() {
    int index = ((mesh_id_base + (use_part_ids ? int(UV.x + 0.5) : 0)) * 1733) % 4096;
    encoded_id = vec3(float(index % 64) / 63.0, float(role_code) / 8.0 + player_tag, float((index / 64) % 64) / 63.0);
}

void fragment() {
    ALBEDO = encoded_id;
}
