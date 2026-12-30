extends "res://works_gate/works_boss_skin.gd"
## 100万最適化版のビットタラン。100万版の形から、画面で1画素に満たない細部だけを外した。塗りと傷の付き方は同じ。
const FINE := "res://works_gate/models/bittaran_slim.res"


func _book() -> String:
    return FINE


## 溝とねじは、形ではなく1枚の絵(トリムシート)の向きと濃さで描く
func _paint_of(optic: bool) -> Shader:
    var paint: Shader = preload("res://works_gate/works_trim_optic.gdshader") if optic else preload("res://works_gate/works_trim_join.gdshader")
    paint.set_default_texture_parameter(&"trim_sheet", preload("res://works_gate/models/trim_sheet.res"))
    return paint
