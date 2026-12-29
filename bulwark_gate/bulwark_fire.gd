extends "res://walker_gate/walker_fire.gd"
## ブルワークの弾。飛び方と見た目は walker_fire.gd と同じ。
## ミサイルは2発で1組。先の組は今いる所、次の組は走って行く先へ、交互に落とす。
## まっすぐ走り続けても、立ち止まっても、全部は当たらないようにするため。
var salvo := 0


func setup(impact: Impact, arms: Array) -> void:
    super.setup(impact, arms)
    _voice("step", _make_shot(0.6, 46.0, 15.0, 0.07), -13.0)


func missile(at: Vector3, way: Vector3, side: float, shot: Dictionary) -> void:
    shot["ahead"] = (salvo >> 1) % 2 == 1
    salvo += 1
    super.missile(at, way, side, shot)


func _steer(s: Dictionary, player_pos: Vector3, player_run: Vector3, dt: float) -> void:
    super._steer(s, player_pos, player_run if s.ahead else Vector3.ZERO, dt)


## 足が床に着いた音。heavy は踏みつけと、倒れた時
func thud(heavy: bool) -> void:
    _voices["blast" if heavy else "step"].play()
