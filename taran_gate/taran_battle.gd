extends "res://walker_gate/walker_battle.gd"
## ビットタランのバージョン違い3機(アーセナル・セルペント・ホバー)の出撃先。進行は walker_gate と同じ物を使い、
## 機体、技の表、照射と噴射炎だけをここで差し替える。
const TaranActor = preload("res://taran_gate/taran_actor.gd")
const TaranMoves = preload("res://taran_gate/taran_moves.gd")
const TaranKinds = preload("res://taran_gate/taran_kinds.gd")


func _init() -> void:
    # 親が用意した空の機体は使わない
    _actor.free()
    _actor = TaranActor.new()
    _moves = TaranMoves.new()


func _find_spec() -> Dictionary:
    var spec: Dictionary = TaranKinds.KINDS.get(kind, {})
    if not spec.is_empty():
        (_actor as TaranActor).size = spec.mount
    return spec
