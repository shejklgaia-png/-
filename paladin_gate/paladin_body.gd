extends "res://scripts/target_parts.gd"
## 本体の接触範囲は従来通り。攻撃のロックだけを独立した3組の装甲に分ける。
const LockManagement = preload("res://scripts/sera_lock_management.gd")
const RenderOrder = preload("res://scripts/render_order_policy.gd")
const HALF := Vector3(0.42, 1.25, 0.36)
const AIM := Vector3(0.0, 1.45, 0.0)
const DEFENSE := 0.15
const PATCH := 0.3
const ARMOR := {"back": "背面ユニット", "skirt": "スカートアーマー", "arms": "腕部装甲"}
const INTEGRITY := 90.0
var broken_count := 0
var _arm_side := 1.0
var _ground := Transform3D.IDENTITY
var _meshes: Array[MeshInstance3D] = []
var _tint := StandardMaterial3D.new()
var _left := 0.0


func _ready() -> void:
    reset_parts()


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
    return Vector2(maxf(0.0, absf(p.x) - HALF.x), maxf(0.0, absf(p.z) - HALF.z)).length()


## 相手にいちばん近い機体の面に接する、軸の揃った箱。共通の剣と拳の判定はこの形で調べる。
func box_near(pos: Vector3) -> AABB:
    var p := _ground.affine_inverse() * pos
    var edge := Vector3(clampf(p.x, -HALF.x, HALF.x), 0.0, clampf(p.z, -HALF.z, HALF.z))
    var out := Vector3(p.x - edge.x, 0.0, p.z - edge.z)
    if out.length_squared() < 0.0001:
        # 機体の中にいる時は、いちばん浅い面へ出す
        if HALF.x - absf(p.x) < HALF.z - absf(p.z):
            out = Vector3(1.0 if p.x >= 0.0 else -1.0, 0.0, 0.0)
            edge.x = HALF.x * out.x
        else:
            out = Vector3(0.0, 0.0, 1.0 if p.z >= 0.0 else -1.0)
            edge.z = HALF.z * out.z
    out = _ground.basis * out.normalized()
    var center := _ground * edge - out * (absf(out.x) + absf(out.z)) * PATCH
    return AABB(center - Vector3(PATCH, 0.0, PATCH), Vector3(2.0 * PATCH, 2.0 * HALF.y, 2.0 * PATCH))


func get_part_center(id: String) -> Vector3:
    match id:
        "back": return _ground * Vector3(0.0, 1.84, -0.30)
        "skirt": return _ground * Vector3(0.0, 1.18, 0.20)
        "arms": return _ground * Vector3(0.40 * _arm_side, 1.71, 0.0)
    return _ground * AIM


func get_part_aabb(id: String) -> AABB:
    # 片腕への命中で左右共通の耐久を削る。剣や翼の先には判定を置かない。
    var extent := HALF
    match id:
        "back": extent = Vector3(0.40, 0.66, 0.29)
        "skirt": extent = Vector3(0.48, 0.49, 0.32)
        "arms": extent = Vector3(0.29, 0.58, 0.36)
        _: return _ground * AABB(Vector3(-HALF.x, 0.0, -HALF.z), 2.0 * HALF)
    return Transform3D(_ground.basis, get_part_center(id)) * AABB(-extent, 2.0 * extent)


func get_part_aim_world(id: String) -> Vector3:
    return get_part_center(id)


func get_part_local_aim(id: String) -> Vector3:
    return get_part_center(id) - global_position


func is_targetable(id: String) -> bool:
    return is_intact(id)


func get_visible_part_ids(origin: Vector3, _core_box: AABB) -> Array[String]:
    var ids: Array[String] = []
    _choose_arm(origin)
    for id: String in ARMOR:
        if is_intact(id):
            ids.append(id)
    return ids


func _choose_arm(origin: Vector3) -> void:
    _arm_side = 1.0 if (_ground.affine_inverse() * origin).x >= 0.0 else -1.0


func select_camera_front_part(view: Camera3D, _current: String) -> String:
    return select_actor_parallel_lines_part(view.global_position, global_position) if view != null else ""


func select_actor_parallel_lines_part(origin: Vector3, _center: Vector3) -> String:
    # 共通の flank と同じ方位区分。破壊済みの方向では本体に戻し、他の部位へ吸わせない。
    var angle := LockManagement.bearing(_ground, origin)
    var id := "arms"
    if absf(angle) < 40.0:
        id = "skirt"
    elif absf(angle) >= 140.0:
        id = "back"
    else:
        _arm_side = 1.0 if angle > 0.0 else -1.0
    return id if is_intact(id) else ""


func get_part_defense(_id: String) -> float:
    return DEFENSE


func status_line() -> String:
    return "装甲  %d / %d" % [ARMOR.size() - broken_count, ARMOR.size()]


func broken_leg_count() -> int:
    return 0


func apply_part_hit(id: String, raw_attack: float, raw_break: float) -> Dictionary:
    var damage := 0.0
    var newly_broken := false
    # コンボ中は壊したIDが保持される。追撃は本体HPだけを削る。
    if is_intact(id):
        var part: Dictionary = parts[id]
        damage = clampf(raw_break, 0.0, float(part.integrity))
        part.integrity = float(part.integrity) - damage
        if part.integrity <= 0.0:
            part.broken = true
            broken_count += 1
            newly_broken = true
    return {"part": id, "body_damage": maxi(1, roundi(raw_attack * (1.0 - DEFENSE))),
        "part_damage": damage, "broken": newly_broken, "kind": "armor", "broken_legs": 0}


func trigger_part_hit_fx(_id: String, duration: float) -> void:
    _left = duration * 0.6
    for mesh in _meshes:
        mesh.material_overlay = _tint


func advance_part_hit_fx(delta: float) -> void:
    if _left <= 0.0:
        return
    _left -= delta
    if _left <= 0.0:
        _clear_tint()


func _clear_tint() -> void:
    _left = 0.0
    for mesh in _meshes:
        mesh.material_overlay = null


func reset_parts() -> void:
    _clear_tint()
    broken_count = 0
    for id: String in ARMOR:
        parts[id] = {"display": ARMOR[id], "integrity": INTEGRITY, "max_integrity": INTEGRITY,
            "broken": false}
