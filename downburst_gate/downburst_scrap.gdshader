shader_type spatial;
// 床に散らばる鉄片と、鉄片が集まってできる渦。動きは全部ここで計算する(downburst_scrap.gd は、始まりと終わりの時だけ値を書く)。
// 行列の原点 = 床での置き場所。INSTANCE_CUSTOM = x 散らし、y 大きさ、z 向き、w 2つ目の散らし
// COLOR = r 係の渦(0 なし、0.2 0.4 0.6)、g 集まる順番(0 近い〜1 遠い)、b 1 なら崩れて落ちている
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;
#include "res://downburst_gate/downburst_scrap.gdshaderinc"
void fragment() {
	vec3 n = normalize(norm);
	if (!FRONT_FACING) n = -n;
	float lit = dot(n, normalize(vec3(-0.35, 0.85, 0.40)));
	ALBEDO = paint * (lit > 0.35 ? 1.0 : (lit > -0.25 ? 0.66 : 0.42));
}
