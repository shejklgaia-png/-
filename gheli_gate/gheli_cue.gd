extends "res://kite_gate/kite_telegraph.gd"
## 掃射の合図。これから撃つ扇を床に出し、撃ち進む向きを矢印の列で示す。
const FIELD := Color(1.0, 0.18, 0.05, 0.20)


## 左(+X)の端から右の端へ撃つ
func fan(at: Vector3, axis: Vector3, radius: float, half: float) -> void:
    _start(at, axis)
    var prev := _spot(half, radius)
    for i in range(1, 25):
        var next := _spot(lerpf(half, -half, i / 24.0), radius)
        _tri(Vector2.ZERO, prev, next, FIELD)
        _strip(prev, next)
        prev = next
    _strip(_spot(half, 1.6), _spot(half, radius), LINE, 0.20)
    _strip(_spot(-half, 1.6), _spot(-half, radius))
    for ring: float in [3.6, 5.6, 7.6, 9.8, 12.2]:
        var gap := 0.95 / ring
        var a := half - 0.10
        while a > -half + 0.08:
            var tip := _spot(a - 0.26 / ring, ring)
            _strip(_spot(a, ring + 0.24), tip)
            _strip(_spot(a, ring - 0.24), tip)
            a -= gap
    _finish()


static func _spot(angle: float, radius: float) -> Vector2:
    return Vector2(sin(angle), cos(angle)) * radius
