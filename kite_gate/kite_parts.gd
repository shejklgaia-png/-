extends "res://scripts/target_parts.gd"
## Persistent hinge IDs. The rig remains animated after a wing has been shed,
## so an existing combo can continue to aim at its socket through the link window.
const RenderOrder = preload("res://scripts/render_order_policy.gd")
const LEFT := "wing_l"
const RIGHT := "wing_r"
const WINGS := [LEFT, RIGHT]
const Tuning = preload("res://kite_gate/kite_tuning.gd")

var _chest: Node3D
var _pelvis: Node3D
var _feet: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _aims := {}
var _boxes: Dictionary = {}
var _impact_meshes: Dictionary = {"": [], LEFT: [], RIGHT: []}
var _impact_material := StandardMaterial3D.new()
var _flashing: String = ""
var _time_left := 0.0

func _ready() -> void:
    # Our anchors are the GLB nodes. Never install training-dummy geometry.
    pass

func bind(chest: Node3D, pelvis: Node3D, left: Node3D, right: Node3D,
        feet: Array[Node3D], knees: Array[Node3D], tips: Dictionary) -> void:
    _chest = chest
    _pelvis = pelvis
    _feet = feet
    _knees = knees
    # Aim a third of the way out along the wing: its hinge sits inside the chest.
    _aims = {LEFT: Vector3(tips.Wing_L) * 0.34, RIGHT: Vector3(tips.Wing_R) * 0.34}
    for id in WINGS:
        var wing := left if id == LEFT else right
        parts[id] = {"node": wing, "display": "WING L" if id == LEFT else "WING R",
            "integrity": Tuning.wing_hp, "max_integrity": Tuning.wing_hp, "broken": false}
    # A brief hit tint is confined to the struck module. Shared imported
    # materials and the opaque pass used for visible-ID outlines stay intact.
    _impact_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _impact_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    _impact_material.render_priority = RenderOrder.PHYSICAL_TINTED_ARMOR
    _impact_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    _impact_material.albedo_color = Color(1.0, 0.34, 0.16, 0.33)
    sync_volumes()

func register_mesh(mesh: MeshInstance3D) -> void:
    if mesh.material_overlay != null:
        return
    for id in WINGS:
        var wing: Node3D = parts[id].node
        if mesh == wing or wing.is_ancestor_of(mesh):
            _impact_meshes[id].append(mesh)
            return
    if mesh == _chest or _chest.is_ancestor_of(mesh):
        _impact_meshes[""].append(mesh)

func sync_volumes() -> void:
    # From the shins (or the folded knees, in flight) up to the chest.
    # No tall column from the ground into the sky during passes.
    var top := maxf(_chest.global_position.y, _pelvis.global_position.y) + 0.34
    var bottom := _pelvis.global_position.y - 0.34
    for foot in _feet:
        bottom = minf(bottom, foot.global_position.y)
    for knee in _knees:
        bottom = minf(bottom, knee.global_position.y - 0.12)
    var center := _pelvis.global_position.lerp(_chest.global_position, 0.53)
    center.y = (top + bottom) * 0.5
    var half := Vector3(0.86, (top - bottom) * 0.5, 0.91)
    var body := AABB(center - half, half * 2.0)
    # Nothing shrinks when KITE folds: the full-size legs lie behind the chest,
    # so the footprint has to reach both ends of the body.
    for end in [_chest.global_position, _pelvis.global_position]:
        end.y = center.y
        body = body.merge(AABB(end - Vector3(0.7, 0.0, 0.7), Vector3(1.4, 0.0, 1.4)))
    _boxes[""] = body
    for id in WINGS:
        # Include the lower attachment on the shoulder, not the distal foil.
        # Keep sampling this same socket even while it is the broken combo ID.
        var anchor := get_part_center(id)
        _boxes[id] = AABB(anchor - Vector3(0.66, 1.44, 0.74), Vector3(1.32, 1.77, 1.48))

func get_part_center(id: String) -> Vector3:
    if has_part(id):
        var wing: Node3D = parts[id].node
        return wing.global_transform * (_aims[id] as Vector3)
    return (_boxes[""] as AABB).get_center()

func get_part_aabb(id: String) -> AABB:
    return _boxes.get(id, _boxes[""])

func get_part_aim_world(id: String) -> Vector3:
    return get_part_center(id)

func get_part_local_aim(id: String) -> Vector3:
    return get_part_center(id) - global_position

func is_targetable(id: String) -> bool:
    return is_intact(id)

func get_visible_part_ids(_origin: Vector3, _core_box: AABB) -> Array[String]:
    var ids: Array[String] = []
    for id in WINGS:
        if is_intact(id):
            ids.append(id)
    return ids

func select_camera_front_part(_view_camera: Camera3D, current: String) -> String:
    return current if is_intact(current) else ""

func _camera_lock_body_volume_distance(a: Vector3, b: Vector3) -> float:
    return _camera_lock_part_volume_distance(a, b, "")

func _camera_lock_part_volume_distance(a: Vector3, b: Vector3, id: String) -> float:
    if not id.is_empty() and not is_intact(id):
        return INF
    # Both horizontal rays must enter the same footprint. Height remains
    # relevant to actual weapon contact; SERA's walking input is planar.
    var box := get_part_aabb(id)
    var center := box.get_center()
    var size := box.size * CAMERA_LOCK_VOLUME_SCALE
    a.y = center.y
    b.y = center.y
    var hit: Variant = AABB(center - size * 0.5, size).intersects_segment(a, b)
    if hit == null:
        return INF
    return a.distance_squared_to(hit as Vector3)

func select_actor_parallel_lines_part(actor_origin: Vector3, body_center: Vector3) -> String:
    var segments := get_actor_parallel_lock_segments(actor_origin, body_center)
    var nearest := _parallel_lock_part_distance(segments, "")
    var selected := ""
    for id in WINGS:
        var distance := _parallel_lock_part_distance(segments, id)
        if distance < nearest:
            nearest = distance
            selected = id
    return selected

func get_part_defense(id: String) -> float:
    return 0.10 if is_intact(id) else 0.15

func apply_part_hit(id: String, raw_attack: float, raw_break: float) -> Dictionary:
    var result := {"part": id, "body_damage": maxi(1, roundi(raw_attack * (1.0 - get_part_defense(id)))),
        "part_damage": 0.0, "broken": false, "kind": "", "broken_legs": 0}
    if not is_intact(id):
        return result
    var p: Dictionary = parts[id]
    var before := float(p.integrity)
    p.integrity = maxf(0.0, before - maxf(0.0, raw_break))
    result.part_damage = before - float(p.integrity)
    if p.integrity <= 0.0:
        p.broken = true
        result.broken = true
        result.kind = "wing"
        (p.node as Node3D).hide()
    return result

func status_line() -> String:
    var left := str(ceili(get_part_integrity(LEFT))) if is_intact(LEFT) else "×"
    var right := str(ceili(get_part_integrity(RIGHT))) if is_intact(RIGHT) else "×"
    return "L  %s     R  %s" % [left, right]

func _clear_flash() -> void:
    if _time_left <= 0.0:
        return
    for mesh: MeshInstance3D in _impact_meshes[_flashing]:
        mesh.material_overlay = null
    _time_left = 0.0

func trigger_part_hit_fx(id: String, duration: float) -> void:
    _clear_flash()
    _flashing = id if is_intact(id) else ""
    _time_left = duration * 0.60
    for mesh: MeshInstance3D in _impact_meshes[_flashing]:
        mesh.material_overlay = _impact_material

func advance_part_hit_fx(delta: float) -> void:
    if delta >= _time_left:
        _clear_flash()
    else:
        _time_left -= delta

func reset_parts() -> void:
    _clear_flash()
    for id in WINGS:
        parts[id].integrity = Tuning.wing_hp
        parts[id].broken = false
        (parts[id].node as Node3D).show()
