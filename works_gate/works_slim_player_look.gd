extends "res://works_gate/works_player_look.gd"
## 100万最適化版のセラホワイト(剣と盾こみ)。100万版の形から、画面で1画素に満たない細部だけを外した。動かし方は同じ。
const FINE := "res://works_gate/models/sera_white_slim.res"


static func dress(for_rig: Node3D, for_battle: Node) -> Node:
    return _wear_new(load("res://works_gate/works_slim_player_look.gd").new(), for_rig, for_battle)


func _book() -> String:
    return FINE


## 炎の筒。同じ太さと長さのまま、輪切りと節を2.1倍ずつにする
func _tube(wide: float, length: float, sides: int, rings: int, extras: bool) -> ArrayMesh:
    return super(wide, length, int(sides * 2.1), int(rings * 2.1), extras)


## 溝とねじは、形ではなく1枚の絵(トリムシート)の向きと濃さで描く
func _paint_of(optic: bool) -> Shader:
    var paint: Shader = preload("res://works_gate/works_trim_optic.gdshader") if optic else preload("res://works_gate/works_trim_join.gdshader")
    paint.set_default_texture_parameter(&"trim_sheet", preload("res://works_gate/models/trim_sheet.res"))
    return paint
