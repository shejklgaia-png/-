extends "res://works_gate/works_stage.gd"
## 100万最適化版の白色工廠。100万版の形から、画面で1画素に満たない細部だけを外した。
## 遠い物ほど大きく外す。並べ方と、映らない物の外し方は同じ。
const FINE := "res://works_gate/models/stage_slim.res"


var _furnace_air := true


static func make(battle: Node) -> Node3D:
    var stage: Node3D = load("res://works_gate/works_slim_stage.gd").new()
    stage._furnace_air = battle.battle_lighting
    stage.build(Areas.area("works"), 0)
    return stage


func _book() -> String:
    return FINE

# ハイの遠景用材質も複製前に設定。低解像度の濃度データを共用する。
func _behind() -> ShaderMaterial:
    if not _furnace_air:
        return super._behind()
    for surface: ShaderMaterial in [_look, _move]:
        surface.set_shader_parameter(&"furnace_air", true)
        surface.set_shader_parameter(&"grit", preload("res://works_gate/works_grit.res"))
    var skyline := super._behind()
    skyline.shader = preload("res://works_gate/works_slim_sky.gdshader")
    skyline.set_shader_parameter(&"furnace_air", true)
    skyline.set_shader_parameter(&"grit", preload("res://works_gate/works_grit.res"))
    return skyline
