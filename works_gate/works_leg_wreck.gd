extends "res://scripts/bittaran_leg_wreck.gd"
## 飛ぶ板とぶら下がる板を、新しい形の写しにする。飛び方と寝る向きは、元の板の箱で決まるまま。
const BossSkin := preload("res://works_gate/works_boss_skin.gd")


func _copy_plate(plate: MeshInstance3D, singed: float) -> Node3D:
    var mark := plate.get_node_or_null(NodePath(BossSkin.NAME)) as Node3D
    if mark == null:
        return super._copy_plate(plate, singed)
    var look: Dictionary = mark.get_meta(&"works_plate")
    var pivot := Node3D.new()
    var slot := Node3D.new()
    var piece := MeshInstance3D.new()
    piece.mesh = look.mesh
    piece.transform = mark.transform
    piece.material_override = _skin.loose_copy(look.paint, SOOT, singed)
    piece.set_meta(&"sera_id_parts", look.parts)
    slot.add_child(piece)
    pivot.add_child(slot)
    _plate_root.add_child(pivot)
    return pivot
