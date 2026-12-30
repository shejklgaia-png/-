extends "res://works_gate/works_player_look.gd"
## 100万版のセラホワイト(剣と盾こみで10万三角形)。動かし方は20万版と同じ。
const FINE := "res://works_gate/models/sera_white_million.res"


static func dress(for_rig: Node3D, for_battle: Node) -> Node:
    return _wear_new(load("res://works_gate/works_million_player_look.gd").new(), for_rig, for_battle)


func _book() -> String:
    return FINE


## 炎の筒。同じ太さと長さのまま、輪切りと節を2.2倍ずつにする
func _tube(wide: float, length: float, sides: int, rings: int, extras: bool) -> ArrayMesh:
    return super(wide, length, int(sides * 2.1), int(rings * 2.1), extras)
