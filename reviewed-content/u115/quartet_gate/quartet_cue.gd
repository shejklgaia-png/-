extends "res://kite_gate/kite_telegraph.gd"
## 床の合図に、内側が抜けた扇(刃の通る帯)を足したもの。


## side・low・high は arc() と同じ。矢じりは払い終わる側(low)に付く。
func band(at: Vector3, axis: Vector3, inner: float, outer: float, low: float, high: float) -> void:
    _start(at, axis)
    var way := func(a: float) -> Vector2: return Vector2(sin(a), cos(a))
    var prev: Vector2 = way.call(low)
    for i in range(1, 29):
        var next: Vector2 = way.call(lerpf(low, high, i / 28.0))
        _tri(prev * inner, prev * outer, next * outer, INK)
        _tri(prev * inner, next * outer, next * inner, INK)
        _strip(prev * inner, next * inner)
        _strip(prev * outer, next * outer)
        prev = next
    for edge: float in [low, high]:
        _strip(way.call(edge) * inner, way.call(edge) * outer)
    var mid := (inner + outer) * 0.5
    var size := (outer - inner) * 0.26
    for i in 4:
        var a := lerpf(high, low, (i + 0.8) / 4.0)
        var tip: Vector2 = way.call(a) * mid
        var along := Vector2(-cos(a), sin(a)) * size
        var out: Vector2 = way.call(a) * size
        _strip(tip - along + out, tip)
        _strip(tip - along - out, tip)
    _finish()
