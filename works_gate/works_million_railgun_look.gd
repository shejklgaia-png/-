extends "res://works_gate/works_railgun_look.gd"
## 100万版の砲の光。太さ、長さ、時間は20万版と同じ。筒と帯と球の分け方だけを細かくする。


static func dress(gun: Node3D) -> void:
    if gun != null:
        _fit(load("res://works_gate/works_million_railgun_look.gd").new(), gun)


func _rod(wide: float, sides: int, rings: int) -> ArrayMesh:
    return super(wide, int(sides * 2.5), maxi(int(rings * 2.5), 8))


func _bands(count: int, steps: int) -> ArrayMesh:
    return super(count, steps * 5)


func _ball(sides: int, rings: int) -> Mesh:
    return super(int(sides * 2.4), int(rings * 2.4))
