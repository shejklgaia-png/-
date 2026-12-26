extends RefCounted
## クアッドの当たりと狙いの箱。寸法は quad_asset.json、どの関節に付くかも同じ表に書いてある。
const BINDING := "res://quad_gate/quad_asset.json"
const PUBLIC_NAME := "クアッド  /  QUAD"


static func vector(a: Array) -> Vector3:
    return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func binding() -> Dictionary:
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BINDING))
    return parsed if parsed is Dictionary and parsed.has_all(["anchor_height", "volumes"]) else {}


static func resolve_anchor(model: Node3D, entry: Dictionary) -> Dictionary:
    var node := model.get_node_or_null(NodePath(str(entry.node))) as Node3D
    return {"node": node, "bone": -1} if node != null else {}


static func pose(a: Dictionary) -> Transform3D:
    return (a.node as Node3D).global_transform
