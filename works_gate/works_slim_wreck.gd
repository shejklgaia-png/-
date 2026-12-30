extends "res://works_gate/works_leg_wreck.gd"
## 破壊時の破片を追う。複数の板が同じコマで跳ねたら一番強いものを使う。
signal detail_sound(cue: String, db: float, pitch: float)
var _contact := 0.0


func _process(delta: float) -> void:
    _contact = 0.0
    for code: String in CODES:
        if bool(_broken.get(code, false)) and float(_next_spark[code]) <= delta and (_smoke[code] as CPUParticles3D).emitting:
            detail_sound.emit("spark", -22.0, 0.93 if code.ends_with("l") else 1.12)
    super._process(delta)
    if _contact > 0.0:
        var strength := clampf(_contact / 8.0, 0.0, 1.0)
        detail_sound.emit("plate", lerpf(-23.0, -15.0, strength), lerpf(1.23, 0.87, strength))


func _move_plate(piece: Dictionary, delta: float) -> bool:
    var falling := not bool(piece["down"])
    var velocity: Vector3 = piece["speed"]
    var expired := super._move_plate(piece, delta)
    var after: Vector3 = piece["speed"]
    if falling and (bool(piece["down"]) or (velocity.y < 0.0 and after.y > 0.0)):
        _contact = maxf(_contact, absf(velocity.y))
    return expired
