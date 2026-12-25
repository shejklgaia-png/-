extends "res://scripts/target_parts.gd"
## 壊せる部位のない機体の的。箱は脚の広がりに合わせ、機体の向きと一緒に回す。
## 腕・角・刃・砲は高い所にあり、下をくぐれる。剣が当たるのは脚と腰。
const RenderOrder = preload("res://scripts/render_order_policy.gd")
const AIM := Vector3(0.0, 3.5, 0.3)
const DEFENSE := 0.15
const PATCH := 1.0
var half := Vector3(2.0, 2.2, 1.2)
var _ground := Transform3D.IDENTITY
var _meshes: Array[MeshInstance3D] = []
var _tint := StandardMaterial3D.new()
var _left := 0.0


func _ready() -> void:
    pass # 訓練用の的の部品は作らない。


func bind(meshes: Array[MeshInstance3D]) -> void:
    _meshes = meshes
    _tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    _tint.render_priority = RenderOrder.PHYSICAL_TINTED_ARMOR
    _tint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    _tint.albedo_color = Color(1.0, 0.34, 0.16, 0.33)


func sync_volume(ground: Vector3, yaw: float) -> void:
    _ground = Transform3D(Basis(Vector3.UP, yaw), ground)


## 機体の側面までの水平距離。
func distance_to(pos: Vector3) -> float:
    var p := _ground.affine_inverse() * pos
    return Vector2(maxf(0.0, absf(p.x) - half.x), maxf(0.0, absf(p.z) - half.z)).length()


## 相手にいちばん近い機体の面に接する、軸の揃った箱。共通の剣と拳の判定はこの形で調べる。
func box_near(pos: Vector3) -> AABB:
    var p := _ground.affine_inverse() * pos
    var edge := Vector3(clampf(p.x, -half.x, half.x), 0.0, clampf(p.z, -half.z, half.z))
    var out := Vector3(p.x - edge.x, 0.0, p.z - edge.z)
    if out.length_squared() < 0.0001:
        # 機体の中にいる時は、いちばん浅い面へ出す
        if half.x - absf(p.x) < half.z - absf(p.z):
            out = Vector3(1.0 if p.x >= 0.0 else -1.0, 0.0, 0.0)
            edge.x = half.x * out.x
        else:
            out = Vector3(0.0, 0.0, 1.0 if p.z >= 0.0 else -1.0)
            edge.z = half.z * out.z
    out = _ground.basis * out.normalized()
    var center := _ground * edge - out * (absf(out.x) + absf(out.z)) * PATCH
    return AABB(center - Vector3(PATCH, 0.0, PATCH), Vector3(2.0 * PATCH, 2.0 * half.y, 2.0 * PATCH))


func get_part_center(_id: String) -> Vector3:
    return _ground * AIM

func get_part_aabb(_id: String) -> AABB:
    return _ground * AABB(Vector3(-half.x, 0.0, -half.z), 2.0 * half)

func get_part_aim_world(_id: String) -> Vector3:
    return _ground * AIM

func get_part_local_aim(_id: String) -> Vector3:
    return _ground * AIM - global_position

func get_visible_part_ids(_origin: Vector3, _core_box: AABB) -> Array[String]:
    return []

func select_camera_front_part(_view_camera: Camera3D, _current: String) -> String:
    return ""

func select_actor_parallel_lines_part(_origin: Vector3, _center: Vector3) -> String:
    return ""

func get_part_defense(_id: String) -> float:
    return DEFENSE

func status_line() -> String:
    return ""

func apply_part_hit(id: String, raw_attack: float, _raw_break: float) -> Dictionary:
    return {"part": id, "body_damage": maxi(1, roundi(raw_attack * (1.0 - DEFENSE))),
        "part_damage": 0.0, "broken": false, "kind": "", "broken_legs": 0}

func trigger_part_hit_fx(_id: String, duration: float) -> void:
    _left = duration * 0.6
    for mesh in _meshes:
        mesh.material_overlay = _tint

func advance_part_hit_fx(delta: float) -> void:
    if _left <= 0.0:
        return
    _left -= delta
    if _left <= 0.0:
        reset_parts()

func reset_parts() -> void:
    _left = 0.0
    for mesh in _meshes:
        mesh.material_overlay = null
