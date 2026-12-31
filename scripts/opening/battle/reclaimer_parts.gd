extends "res://scripts/target_parts.gd"
## Reuse the game's two-ray/nearest-entry selection and part damage rules.
## Markers are on moving GLB children; never turn a world-space AABB into
## the movement solid (in particular while the crawler turns).

const LocalSurface = preload("res://scripts/opening/reclaimer_surface.gd")
const WEAR = preload("res://scripts/sera_surface_wear.gd")
const ORDER := ["intake", "wing_l", "wing_r"]
# The sloping pickup tray reaches forward beyond the caterpillar tracks.
# Keep that centre projection separate so the two corners remain walkable.
const HULL := AABB(Vector3(-3.04, 0.0, -2.83), Vector3(6.08, 3.55, 6.08))
const RAMP := AABB(Vector3(-1.86, 0.0, -4.20), Vector3(3.72, 1.81, 1.40))
const LOCK_HULL := AABB(Vector3(-2.94, 0.0, -2.48), Vector3(5.88, 3.54, 5.61))

var machine: Node3D
var panels: Dictionary = {}
var _body: Array[MeshInstance3D] = []
var _flash: StandardMaterial3D
var _original_overlays: Dictionary = {}
var _body_tier := -1
var _flashing: Dictionary = {}


func _ready() -> void:
    # No training meshes. Markers belong to the same actor as in SCENE 12.
    _flash = StandardMaterial3D.new()
    _flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _flash.albedo_color = Color(0.88, 0.24, 0.06, 0.35)
    _flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    _flash.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED


func setup(actor: Node3D) -> bool:
    machine = actor
    _body_tier = -1
    _flashing.clear()
    for key: String in ["IntakeLock", "WingTipL", "WingTipR", "WingL", "WingR", "Platen"]:
        if not machine.find_child(key, true, false) is Node3D:
            return false
    _bind("intake", "回収口", "IntakeLock", "Platen", Vector3(2.95, 2.34, 2.14), 87.0, 0.06)
    _bind("wing_l", "かき寄せ板", "WingTipL", "WingL", Vector3(1.66, 1.87, 1.47), 53.0, 0.12)
    _bind("wing_r", "回収爪", "WingTipR", "WingR", Vector3(1.71, 1.88, 1.60), 53.0, 0.12)
    for piece: MeshInstance3D in machine.find_children("*", "MeshInstance3D", true, false):
        if not _original_overlays.has(piece):
            _body.append(piece)
    return true


func _bind(id: String, title: String, marker: String, assembly: String,
        bounds: Vector3, hp: float, defense: float) -> void:
    var unit := machine.find_child(assembly, true, false) as Node3D
    var point := machine.find_child(marker, true, false) as Node3D
    panels[id] = unit.find_children("*", "MeshInstance3D", true, false)
    # The high-model film dresses the machine; its new arms and scoop answer too.
    var worn: Dictionary = machine.get_meta(&"opening_worn_panels", {})
    panels[id].append_array(worn.get(id, []))
    for mesh: MeshInstance3D in panels[id]:
        _original_overlays[mesh] = mesh.material_overlay
    parts[id] = {"node": point, "aim": Vector3.ZERO, "size": bounds,
        "display": title, "integrity": hp, "max_integrity": hp,
        "defense": defense, "break_defense": defense,
        "hit_fx_remaining": 0.0, "hit_fx_duration": 0.145, "broken": false}


func get_part_local_aim(id: String) -> Vector3:
    # main.gd adds the physics-interpolated target translation once.
    return get_part_aim_world(id) - global_position


func get_part_aabb(id: String) -> AABB:
    if not has_part(id):
        return machine.global_transform * HULL
    return super.get_part_aabb(id)


func get_part_defense(id: String) -> float:
    if not has_part(id):
        return CORE_DEFENSE
    return float(parts[id].defense) if is_intact(id) else 0.0


func _camera_lock_body_volume_distance(origin: Vector3, destination: Vector3) -> float:
    var entry: Variant = LOCK_HULL.intersects_segment(
        machine.to_local(origin), machine.to_local(destination))
    if entry == null:
        return INF
    return origin.distance_squared_to(machine.to_global(entry))


func _camera_lock_part_volume_distance(origin: Vector3, destination: Vector3, id: String) -> float:
    if not is_targetable(id):
        return INF
    var bounds := get_part_aabb(id)
    var entry: Variant = bounds.grow(0.10).intersects_segment(origin, destination)
    return INF if entry == null else origin.distance_squared_to(entry)


func select_actor_parallel_lines_part(actor_origin: Vector3, body_center: Vector3) -> String:
    var rays := get_actor_parallel_lock_segments(actor_origin, body_center)
    var nearest := _parallel_lock_part_distance(rays, "")
    var best := ""
    for id: String in ORDER:
        var distance := _parallel_lock_part_distance(rays, id)
        if distance < nearest:
            best = id
            nearest = distance
    return best


func select_camera_front_part(view_camera: Camera3D, current: String) -> String:
    if has_part(current):
        return current
    if view_camera == null:
        return ""
    return select_actor_parallel_lines_part(view_camera.global_position, global_position)


func get_visible_part_ids(origin: Vector3, _core_box: AABB) -> Array[String]:
    var ids: Array[String] = []
    for id: String in ORDER:
        if has_part(id) and origin.distance_squared_to(get_part_aim_world(id)) > 0.000001:
            ids.append(id)
    return ids


func broken_leg_count() -> int:
    return 0


func apply_part_hit(id: String, raw_attack: float, raw_break: float) -> Dictionary:
    var result := super.apply_part_hit(id, raw_attack, raw_break)
    if parts.has(id):
        result.kind = "guide" if id != "intake" else "intake"
        var tier: int = WEAR.stage_from_hp(get_part_integrity(id), get_part_max_integrity(id))
        for mesh: MeshInstance3D in panels[id]:
            LocalSurface.set_mesh(mesh, tier)
    return result


func _set_part_hit_visual(id: String, ratio: float) -> void:
    var enabled := ratio > 0.0
    if _flashing.get(id) == enabled:
        return
    _flashing[id] = enabled
    for mesh: MeshInstance3D in panels[id]:
        mesh.material_overlay = _flash if ratio > 0.0 else _original_overlays.get(mesh)


func advance_part_hit_fx(delta: float) -> void:
    for id: String in ORDER:
        var hit: Dictionary = parts.get(id, {})
        if hit.is_empty() or hit.hit_fx_remaining <= 0.0:
            continue
        hit.hit_fx_remaining = maxf(0.0, hit.hit_fx_remaining - maxf(delta, 0.0))
        _set_part_hit_visual(id, hit.hit_fx_remaining / hit.hit_fx_duration)


func set_body_wear(hp: float, maximum: float) -> void:
    var tier: int = WEAR.stage_from_hp(hp, maximum)
    if _body_tier == tier:
        return
    _body_tier = tier
    for mesh: MeshInstance3D in _body:
        LocalSurface.set_mesh(mesh, tier)


func reset_parts() -> void:
    for id: String in ORDER:
        if not parts.has(id):
            continue
        parts[id].integrity = parts[id].max_integrity
        parts[id].broken = false
        parts[id].hit_fx_remaining = 0.0
        _set_part_hit_visual(id, 0.0)
        for mesh: MeshInstance3D in panels[id]:
            LocalSurface.set_mesh(mesh, 0)
    set_body_wear(1.0, 1.0)


func status_line() -> String:
    var values := PackedStringArray()
    for id: String in ORDER:
        values.append("%s %d" % [get_part_name(id), ceili(get_part_integrity(id))])
    return "  ".join(values)
