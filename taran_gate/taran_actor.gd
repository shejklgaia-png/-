extends "res://walker_gate/walker_actor.gd"
## ビットタランのバージョン違いの機体。動作の上へ、砲や首だけの狙いを足し、最後に砲の基部(旋回台と伸縮柱)を砲へ届かせる。
const GunMount = preload("res://scripts/bittaran_gun_mount.gd")
## 砲の基部の倍率。0なら基部を持たない
var size := 0.0
## 関節ごとに足す向き。x 左回り(機体が傾いていても、床に垂直な軸で回す)、y 下向き
var turns := {}
## 最後に使った、関節の親から見た床に垂直な軸
var _axes := {}
var _mount := GunMount.new()


func _init() -> void:
    folder = "res://taran_gate/%s.glb"


func load_model(file: String, clips: Array, anchor_height: float) -> bool:
    if not super.load_model(file, clips, anchor_height):
        return false
    if size > 0.0 and not _mount.setup(joints["Body"], joints["Dorsal"], size):
        push_error("TARAN: the gun mount is incomplete in " + file)
        return false
    return true


func apply_pose(mix: Array, link: float) -> void:
    super.apply_pose(mix, link)
    for joint: String in turns:
        var part: Node3D = joints[joint]
        var by: Vector2 = turns[joint]
        var axis := (part.get_parent_node_3d().global_basis.inverse() * Vector3.UP).normalized()
        _axes[joint] = axis
        part.basis = Basis(axis, by.x) * part.basis * Basis(Vector3.RIGHT, by.y)
    _mount.solve()


func capture_link() -> void:
    super.capture_link()
    # 後から足した狙いは、つないだ後に足し直す
    for joint: String in turns:
        var i := _parts.find(joints[joint])
        var by: Vector2 = turns[joint]
        _source_pose[i].basis = Basis(_axes.get(joint, Vector3.UP), -by.x) * _source_pose[i].basis * Basis(Vector3.RIGHT, -by.y)
