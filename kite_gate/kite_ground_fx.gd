extends "res://scripts/bittaran_ground_fx.gd"
## カイトが床を打った時の土煙、破片、衝撃波。見た目の決まりは docs/agent/RULES_EFFECTS_ja.md、部品はビットタラン戦の物をそのまま使う。
## 足や拳の一点から広がるので、衝撃波の縁だけを丸くする。
func _init(wide: float, core: float) -> void:
    sole = Vector2(core, core)
    reach = Vector2(wide, wide)
    corner = wide

func strike(at: Vector3) -> void:
    emit_stomp(Transform3D(Basis(), at))

## 技の強い着地。当たりは無いので、白い縁は出さない
func thud(at: Vector3, size: float) -> void:
    emit_footstep(at, Vector2(0.55, 0.55) * size, 0.7 + 0.5 * size)

func dust(at: Vector3, size: float, way: Vector3) -> void:
    var middle := Vector3(at.x, 0.10, at.z)
    for i in ceili(5.0 * size):
        var stray := Vector3(_dice.randf_range(-0.4, 0.4), 0.0, _dice.randf_range(-0.4, 0.4)) * size
        _puff(middle + stray, way * _dice.randf_range(0.8, 2.6) + stray * 2.2, 0.15, _dice.randf_range(0.22, 0.46) * (0.6 + 0.5 * size), _dice.randf_range(0.34, 0.66))

## 壊れた所から立ちのぼる煙
func smoke(at: Vector3, size: float) -> void:
    for i in ceili(3.0 * size):
        var stray := Vector3(_dice.randf_range(-0.2, 0.2), _dice.randf_range(-0.1, 0.1), _dice.randf_range(-0.2, 0.2)) * size
        _puff(at + stray, Vector3.UP * _dice.randf_range(0.7, 1.6) + stray * 1.5, 0.15, _dice.randf_range(0.18, 0.34) * (0.6 + 0.5 * size), _dice.randf_range(0.5, 0.9))

func sweep(at: Vector3) -> void:
    _trace_sweep(at)

func end_sweep() -> void:
    _end_sweep()
