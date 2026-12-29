extends "res://taran_gate/taran_actor.gd"
## エイ型の飛行機「スティングレイ」の機体。姿勢のつなぎ方は親と同じ。目のライトだけをここで足す。
const Eyes = preload("res://stingray_gate/stingray_eyes.gd")
var _eyes: Array[ShaderMaterial] = []


func _init() -> void:
    folder = "res://stingray_gate/%s.glb"


## 共通の塗りを付け終わった後に、戦闘側が呼ぶ。
func open_eyes() -> void:
    _eyes = Eyes.attach(model)


func light(power: float) -> void:
    super.light(power)
    for paint in _eyes:
        paint.set_shader_parameter("power", power)


## 動作の中で体が向いている、床の上の向き(機体の正面から左回り)。立ち上がっていて決まらない時は0。
func facing() -> float:
    var z := (joints["Body"] as Node3D).global_basis.z * global_basis.orthonormalized()
    return atan2(z.x, z.z) if Vector2(z.x, z.z).length() > 0.3 else 0.0


## 見えている姿勢はそのままで、体の向きの分を機体の側へ渡す。呼ぶ側が、機体を by だけ回しておく。
## 体の関節だけで戻す。上の関節で戻すと、つなぐ間に両方が半回転ずつ回って、1回転してしまう。
func give_turn(by: float) -> void:
    var body: Node3D = joints["Body"]
    var above := (global_transform.affine_inverse() * body.get_parent_node_3d().global_transform)
    body.transform = above.affine_inverse() * Transform3D(Basis(Vector3.UP, -by), Vector3.ZERO) * above * body.transform
