extends "res://works_gate/works_stage.gd"
## 100万最適化版の白色工廠。100万版の形から、画面で1画素に満たない細部だけを外した。
## 遠い物ほど大きく外す。並べ方と、映らない物の外し方は同じ。
const FINE := "res://works_gate/models/stage_slim.res"


static func make(_battle: Node) -> Node3D:
    var stage: Node3D = load("res://works_gate/works_slim_stage.gd").new()
    stage.build(Areas.area("works"), 0)
    return stage


func _book() -> String:
    return FINE
