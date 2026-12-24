extends "res://scripts/target_parts.gd"
## 壊せる部位のない、胴だけの的。箱は両腕の砲から胴の中ほどまで。
const RenderOrder = preload("res://scripts/render_order_policy.gd")
const DEFENSE := 0.15
## 機体の中心(根元から少し前)と、当たりの半径
const AHEAD := 0.30
const REACH := 1.75
var _box := AABB()
var _aim := Vector3.ZERO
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


func sync_volume(hub: Vector3, low: float, hull: Vector3) -> void:
    _aim = Vector3(hub.x, hull.y - 0.35, hub.z)
    _box = AABB(Vector3(hub.x - REACH, low, hub.z - REACH), Vector3(REACH * 2.0, hull.y + 0.5 - low, REACH * 2.0))


func get_part_center(_id: String) -> Vector3:
    return _aim

func get_part_aabb(_id: String) -> AABB:
    return _box

func get_part_aim_world(_id: String) -> Vector3:
    return _aim

func get_part_local_aim(_id: String) -> Vector3:
    return _aim - global_position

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
