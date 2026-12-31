shader_type spatial;
// 渦に入った鉄片の縁取り。後ろの機体と見分けられるように、暗い線で囲む
render_mode unshaded, cull_front, shadows_disabled, world_vertex_coords;
#define RIM
#include "res://downburst_gate/downburst_scrap.gdshaderinc"
void fragment() {
	ALBEDO = vec3(0.075, 0.085, 0.10);
}
