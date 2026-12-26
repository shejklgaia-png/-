extends RefCounted
## クアッドの2つの型と、当たりと狙いの箱。寸法は quad_asset.json、どの関節に付くかも同じ表に書いてある。
const BINDING := "res://quad_gate/quad_asset.json"
## 型の違いは、形と動きのファイル、名前、回転砲の砲口までの長さだけ。関節の位置、箱、技、威力、耐久は共通。
const TYPES := {
    "QUAD": {"name": "クアッド  /  QUAD", "title": "QUAD", "model": "res://quad_gate/QUAD.glb", "rotary": 0.578},
    "QUAD_TYPE2": {"name": "クアッド type_2  /  QUAD TYPE 2", "title": "QUAD TYPE 2", "model": "res://quad_gate/QUAD_TYPE2.glb", "rotary": 0.95},
}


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
