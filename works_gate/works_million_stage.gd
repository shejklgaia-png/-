extends "res://works_gate/works_stage.gd"
## 100万版の白色工廠(映る範囲で45万三角形)。並べ方と、映らない物の外し方は20万版と同じ。
const FINE := "res://works_gate/models/stage_million.res"


static func make(_battle: Node) -> Node3D:
    var stage: Node3D = load("res://works_gate/works_million_stage.gd").new()
    stage.build(Areas.area("works"), 0)
    return stage


func _book() -> String:
    return FINE
