extends "res://walker_gate/walker_actor.gd"
## 重装二脚「ブルワーク」の機体。姿勢のつなぎ方は walker_actor.gd と同じ。
## GLBの読み込みも親のまま(boss_motion/glb_file.gd を使うので、更新の中で縮めたGLBも読める)。
## ここで足すのは、砲の狙い(腰で左右、胴と砲の台と砲で上下)と、撃ったミサイルを弾の側へ渡すこと。
const TUBES := ["Missile1_L", "Missile2_L", "Missile3_L", "Missile4_L", "Missile1_R", "Missile2_R", "Missile3_R", "Missile4_R"]
## ミサイルの筒の向き(ポッドの中で)と、撃った後に筒の奥で待つ深さ
const TUBE := Vector3(0.0, 0.2313, 0.9729)
const DEEP := 0.50
## 動作の上へ足す砲の狙い。x 左回り、y 下向き
var tilt := Vector2.ZERO
## 下向きの狙いを、胴・砲の台・砲へ分ける割合。足が砲や胴に食い込まない割合を、動作ごとに測って決めてある
var share := Vector3(0.5, 0.3, 0.2)
var _index := {}
## 狙いを足す前の姿勢。次の動作へつなぐ時は、こちらから始める
var _plain := {}


func _init() -> void:
    folder = "res://bulwark_gate/%s.glb"


func load_model(file: String, clips: Array, anchor_height: float) -> bool:
    if not super.load_model(file, clips, anchor_height):
        return false
    joints["Body"] = joints["Waist"]
    for i in _parts.size():
        _index[String(_parts[i].name)] = i
    return true


func apply_pose(mix: Array, link: float) -> void:
    super.apply_pose(mix, link)
    for tube: String in TUBES:
        # 飛び出した後は、見えている弾(bulwark_fire.gd)が引き継ぐ。機体の側の1本は筒の奥へ戻す
        var i: int = _index[tube]
        if (_parts[i].position - _rest[i].origin).dot(TUBE) > 0.02:
            _parts[i].position = _rest[i].origin - TUBE * DEEP
    _plain.clear()
    if tilt == Vector2.ZERO:
        return
    _add("Waist", Basis(Vector3.UP, tilt.x), Basis.IDENTITY)
    _add("Torso", Basis.IDENTITY, Basis(Vector3.RIGHT, tilt.y * share.x))
    _add("Head", Basis.IDENTITY, Basis(Vector3.RIGHT, -tilt.y * share.x))
    _add("GunDrum", Basis.IDENTITY, Basis(Vector3.RIGHT, tilt.y * share.y))
    for gun: String in ["Gun_L", "Gun_R"]:
        _add(gun, Basis.IDENTITY, Basis(Vector3.RIGHT, tilt.y * share.z))


func _add(joint: String, before: Basis, after: Basis) -> void:
    var i: int = _index[joint]
    _plain[i] = _parts[i].transform
    _parts[i].basis = before * _parts[i].basis * after


func capture_link() -> void:
    super.capture_link()
    for i: int in _plain:
        _source_pose[i] = _plain[i]
