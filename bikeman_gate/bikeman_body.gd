extends "res://scripts/target_parts.gd"
## 狙えるのは1度に1つ。先に主翼、主翼が壊れたら、低く落ちた太い基部。
## 主翼に入った損傷は、全体の体力からも同じだけ減る。主翼の耐久は全体の体力の一部で、残りが基部の耐久。
const RenderOrder = preload("res://scripts/render_order_policy.gd")
const Tuning = preload("res://bikeman_gate/bikeman_tuning.gd")
const WING := "wing"
const BASE := "base"
const DEFENSE := 0.15
## 剣が届く円の半径。主翼は細いが、車体の真下まで入り込まない所で当てる
const REACH := 1.05
const REACH_LOW := 1.35
var broke := false                 # 今の一撃で主翼が壊れた。戦場が読んだら消す
var _actor: Node3D
var _aim := Vector3.ZERO
var _box := AABB()
var _meshes: Array[MeshInstance3D] = []
var _tint := StandardMaterial3D.new()
var _left := 0.0


func _ready() -> void:
    pass # 訓練用の的の部品は作らない。


func bind(meshes: Array[MeshInstance3D], actor: Node3D) -> void:
    _meshes = meshes
    _actor = actor
    _tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    _tint.render_priority = RenderOrder.PHYSICAL_TINTED_ARMOR
    _tint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    _tint.albedo_color = Color(1.0, 0.34, 0.16, 0.33)
    reset_parts()


## 今の的
func live_id() -> String:
    return WING if is_intact(WING) else BASE


func wing_share() -> float:
    return float(parts[WING].integrity) / maxf(1.0, float(parts[WING].max_integrity))


func base_share() -> float:
    return float(parts[BASE].integrity) / maxf(1.0, float(parts[BASE].max_integrity))


func sync_volume() -> void:
    var hull: Vector3 = _actor.hull_point()
    if live_id() == WING:
        var hip: Vector3 = _actor.hip_point()
        var tip: Vector3 = _actor.tip_point()
        # 斬るのは、主翼の真ん中より少し下。技で上がっている時は、付いて行く
        _aim = tip.lerp(hip, 0.42)
        var low := Vector3(minf(hip.x, tip.x), 0.0, minf(hip.z, tip.z)) - Vector3(0.5, 0.0, 0.5)
        var high := Vector3(maxf(hip.x, tip.x), maxf(hip.y, tip.y), maxf(hip.z, tip.z)) + Vector3(0.5, 0.2, 0.5)
        _box = AABB(low, high - low)
    else:
        _aim = Vector3(hull.x, clampf(hull.y, 1.0, 3.0), hull.z)
        _box = AABB(Vector3(hull.x - 1.5, 0.0, hull.z - 1.5), Vector3(3.0, hull.y + 1.3, 3.0))


func get_part_center(_id: String) -> Vector3:
    return _aim

func get_part_aabb(_id: String) -> AABB:
    return _box

func get_part_aim_world(_id: String) -> Vector3:
    return _aim

func get_part_local_aim(_id: String) -> Vector3:
    return _aim - global_position

func is_targetable(id: String) -> bool:
    return id == live_id()

func get_visible_part_ids(_origin: Vector3, _core_box: AABB) -> Array[String]:
    var ids: Array[String] = [live_id()]
    return ids

## 仮想プレイヤーの「初見の人」が、狙える所を聞く
func targets() -> Array:
    return [live_id()]

func select_camera_front_part(_view_camera: Camera3D, _current: String) -> String:
    return live_id()

func select_actor_parallel_lines_part(_origin: Vector3, _center: Vector3) -> String:
    return live_id()

func _camera_lock_body_volume_distance(a: Vector3, b: Vector3) -> float:
    return _camera_lock_part_volume_distance(a, b, "")

func _camera_lock_part_volume_distance(a: Vector3, b: Vector3, _id: String) -> float:
    var center := _box.get_center()
    var size := _box.size * CAMERA_LOCK_VOLUME_SCALE
    a.y = center.y
    b.y = center.y
    var hit: Variant = AABB(center - size * 0.5, size).intersects_segment(a, b)
    return INF if hit == null else a.distance_squared_to(hit as Vector3)

func get_part_defense(_id: String) -> float:
    return DEFENSE

func status_line() -> String:
    return ""

func apply_part_hit(id: String, raw_attack: float, _raw_break: float) -> Dictionary:
    var at := live_id()
    var damage := maxi(1, roundi(raw_attack * (1.0 - DEFENSE)))
    var p: Dictionary = parts[at]
    var taken := mini(damage, ceili(float(p.integrity)))
    p.integrity = maxf(0.0, float(p.integrity) - damage)
    var out := {"part": id, "body_damage": taken, "part_damage": float(taken), "broken": false, "kind": "", "broken_legs": 0}
    if p.integrity <= 0.0:
        p.broken = true
        if at == WING:
            broke = true
    return out

func trigger_part_hit_fx(_id: String, duration: float) -> void:
    _clear_tint()
    _left = duration * 0.6
    var wing := live_id() == WING
    for mesh in _meshes:
        # 斬られた所だけを明るくする
        if wing == (mesh == _actor.leg_mesh) and (wing or String(mesh.name).contains("Hull") or String(mesh.name).contains("Leg")):
            mesh.material_overlay = _tint

func advance_part_hit_fx(delta: float) -> void:
    if _left <= 0.0:
        return
    _left -= delta
    if _left <= 0.0:
        _clear_tint()

func _clear_tint() -> void:
    for mesh in _meshes:
        mesh.material_overlay = null

func reset_parts() -> void:
    _left = 0.0
    var wing := clampf(Tuning.leg_hp, 10.0, maxf(20.0, Tuning.boss_hp - 10.0))
    parts[WING] = {"node": _actor, "display": "主翼", "integrity": wing, "max_integrity": wing, "broken": false}
    var rest := maxf(10.0, Tuning.boss_hp - wing)
    parts[BASE] = {"node": _actor, "display": "基部", "integrity": rest, "max_integrity": rest, "broken": false}
    _clear_tint()
