extends "res://scripts/target_parts.gd"
## 的は、胴と、左右のガトリング砲。砲は壊せる。壊れても撃ち続けるが、弾の一部が逸れる。
const RenderOrder = preload("res://scripts/render_order_policy.gd")
const Tuning = preload("res://gheli_gate/gheli_tuning.gd")
const DEFENSE := 0.15
const GUNS := {"gun_l": "L", "gun_r": "R"}
## 機体の中心(根元から少し前)と、当たりの半径
const AHEAD := 0.30
const REACH := 1.75
var _box := AABB()
var _aim := Vector3.ZERO
var _meshes: Array[MeshInstance3D] = []
var _tint := StandardMaterial3D.new()
var _left := 0.0
var broke := ""                    # 今の一撃で壊れた砲。戦場が読んだら空にする
var _actor: Node3D
var _boxes := {}
var _own := {}
var _orange: StandardMaterial3D
var _lit_guns := []
var _sooty := ShaderMaterial.new()


func _ready() -> void:
    pass # 訓練用の的の部品は作らない。


func bind(meshes: Array[MeshInstance3D]) -> void:
    _meshes = meshes
    _tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    _tint.render_priority = RenderOrder.PHYSICAL_TINTED_ARMOR
    _tint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    _tint.albedo_color = Color(1.0, 0.34, 0.16, 0.33)
    _orange = _tint.duplicate() as StandardMaterial3D
    _orange.albedo_color = Color(1.0, 0.62, 0.21, 0.32)


func arm(actor: Node3D) -> void:
    _actor = actor
    _sooty.shader = preload("res://gheli_gate/gheli_scorch.gdshader")
    _sooty.render_priority = RenderOrder.PHYSICAL_TINTED_ARMOR
    for id: String in GUNS:
        _own[id] = actor.gun_meshes(GUNS[id])
        parts[id] = {"node": actor.joints["Gun_" + str(GUNS[id])], "display": "GATLING " + str(GUNS[id]),
            "integrity": Tuning.gun_hp, "max_integrity": Tuning.gun_hp, "broken": false}


func sync_volume(hub: Vector3, low: float, hull: Vector3) -> void:
    _aim = Vector3(hub.x, hull.y - 0.35, hub.z)
    _box = AABB(Vector3(hub.x - REACH, low, hub.z - REACH), Vector3(REACH * 2.0, hull.y + 0.5 - low, REACH * 2.0))
    for id: String in GUNS:
        var at: Vector3 = _actor.gun_point(GUNS[id])
        _boxes[id] = AABB(Vector3(at.x - 0.9, minf(at.y - 0.6, 1.0), at.z - 0.9), Vector3(1.8, 1.4 + maxf(0.0, at.y - 1.6), 1.8))


func get_part_center(id: String) -> Vector3:
    return _actor.gun_point(GUNS[id]) if GUNS.has(id) else _aim

func get_part_aabb(id: String) -> AABB:
    return _boxes.get(id, _box)

func get_part_aim_world(id: String) -> Vector3:
    return get_part_center(id)

func get_part_local_aim(id: String) -> Vector3:
    return get_part_center(id) - global_position

func is_targetable(id: String) -> bool:
    return is_intact(id)

func get_visible_part_ids(_origin: Vector3, _core_box: AABB) -> Array[String]:
    var ids: Array[String] = []
    for id: String in GUNS:
        if is_intact(id):
            ids.append(id)
    return ids

func select_camera_front_part(_view_camera: Camera3D, current: String) -> String:
    return current if is_intact(current) else ""

## ロックは戦場が角度だけで選ぶ(gheli_battle.gd の _acquire_stable_camera_part)
func select_actor_parallel_lines_part(_origin: Vector3, _center: Vector3) -> String:
    return ""

func _camera_lock_body_volume_distance(a: Vector3, b: Vector3) -> float:
    return _camera_lock_part_volume_distance(a, b, "")

func _camera_lock_part_volume_distance(a: Vector3, b: Vector3, id: String) -> float:
    if not id.is_empty() and not is_intact(id):
        return INF
    var box := get_part_aabb(id)
    var center := box.get_center()
    var size := box.size * CAMERA_LOCK_VOLUME_SCALE
    a.y = center.y
    b.y = center.y
    var hit: Variant = AABB(center - size * 0.5, size).intersects_segment(a, b)
    return INF if hit == null else a.distance_squared_to(hit as Vector3)

func get_part_defense(_id: String) -> float:
    return DEFENSE

func status_line() -> String:
    return ""

## 砲に入った損傷は、本体の体力にも同じだけ入る。壊れた時のよろけや、追加の損傷は無い
func apply_part_hit(id: String, raw_attack: float, raw_break: float) -> Dictionary:
    var result := {"part": id, "body_damage": maxi(1, roundi(raw_attack * (1.0 - DEFENSE))),
        "part_damage": 0.0, "broken": false, "kind": "", "broken_legs": 0}
    if not is_intact(id):
        return result
    var p: Dictionary = parts[id]
    var before := float(p.integrity)
    p.integrity = maxf(0.0, before - maxf(0.0, raw_break))
    result.part_damage = before - float(p.integrity)
    if p.integrity <= 0.0:
        p.broken = true
        broke = id
    return result

## 斬られた所だけを、一瞬明るくする
func trigger_part_hit_fx(id: String, duration: float) -> void:
    _clear_tint()
    _left = duration * 0.6
    for mesh: MeshInstance3D in (_own[id] if _own.has(id) else _meshes):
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
    _paint_guns()


func _paint_guns() -> void:
    for id: String in _own:
        if not is_intact(id):              # 壊れた砲は、焦げと割れ目が残る
            for mesh: MeshInstance3D in _own[id]:
                mesh.material_overlay = _sooty
        else:
            for mesh: MeshInstance3D in _own[id]:
                if mesh.material_overlay != _tint:
                    mesh.material_overlay = _orange if id in _lit_guns else null

func reset_parts() -> void:
    _lit_guns = []
    _left = 0.0
    for id: String in GUNS:
        if parts.has(id):
            parts[id].integrity = Tuning.gun_hp
            parts[id].broken = false
    _clear_tint()


func show_counter(ids: Array) -> void:
    _lit_guns = ids
    _paint_guns()
