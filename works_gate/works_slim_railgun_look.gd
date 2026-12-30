extends "res://works_gate/works_railgun_look.gd"
## 100万最適化版の砲の光。太さ、長さ、時間は同じ。輪切りの数は、輪郭のずれが半画素に収まる所まで。


static func dress(gun: Node3D) -> void:
    if gun != null:
        _fit(load("res://works_gate/works_slim_railgun_look.gd").new(), gun)


func _rod(wide: float, sides: int, rings: int) -> ArrayMesh:
    return super(wide, int(sides * 2.4), 1 if rings == 1 else int(rings * 1.5))


func _bands(count: int, steps: int) -> ArrayMesh:
    return super(count, steps * 2)


func _ball(sides: int, rings: int) -> Mesh:
    return super(int(sides * 2.2), int(rings * 1.8))
