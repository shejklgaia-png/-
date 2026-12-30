extends "res://works_gate/works_million_ground_fx.gd"
## 100万最適化版の土煙、破片。土煙の輪郭は画面で数十画素の丸なので、100万版の分け方のまま残す。
## 減らすのは、まわりのこぶに隠れる中央のこぶと、破片の割れ口の段だけ。


func _lump(kit: SurfaceTool, hub: Vector3, size: float, sides: int, last: float) -> void:
    if sides <= 9:
        super(kit, hub, size, sides, last)
        return
    kit.set_uv(Vector2(hub.x, hub.y))
    kit.set_uv2(Vector2(hub.z, last))
    for i in 14:
        var a := _around(i, 14, 0.72)
        var b := _around(i + 1, 14, 0.72)
        var c := _around(i + 1, 14, 1.0)
        var d := _around(i, 14, 1.0)
        for v: Vector3 in [Vector3(0, 0, 1), a, b, a, d, c, a, c, b]:
            kit.set_normal(v)
            kit.add_vertex(hub + v * size)


func _steps() -> Array:
    return [[0.0, 0.0], [0.45, 0.0], [0.90, 0.02], [1.0, 0.07]]
