extends "res://scripts/bittaran_r5_visual.gd"
## 骨組み、動き、当たりの点は bittaran_r5_visual.gd のまま。灯りの強弱と、橙に灯る脚を、新しい形の材質にも伝える。
var look: RefCounted      # works_boss_skin.gd


func set_power(power: float) -> void:
    super.set_power(power)
    if look != null:
        look.set_power(clampf(power, 0.0, 6.0))


func set_open_leg(code: String, power: float) -> void:
    super.set_open_leg(code, power)
    if look != null:
        look.set_open(code, clampf(power, 0.0, 1.0))
