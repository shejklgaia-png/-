extends "res://scripts/target_parts.gd"
const Contract = preload("res://quad_gate/quad_contract.gd")
const RenderOrder = preload("res://scripts/render_order_policy.gd")
signal leg_broken(id: String)
var volumes := {}
var solids := {}
var flash_left := 0.0
var hud_cue := ""
var sturdy := {}                    # 部位の丈夫さを、戦闘ごとに変える {部位: 倍率}
var _orange: StandardMaterial3D
var _lit: Array[MeshInstance3D] = []
const LABELS := {"head":"HEAD","leg_fl":"FRONT L","leg_fr":"FRONT R","leg_rl":"REAR L","leg_rr":"REAR R"}

func _ready() -> void:
    pass # Never construct the training dummy, even for a single frame.

func install(model: Node3D, physical: AnimatableBody3D, b: Dictionary, tuning: RefCounted = null) -> void:
    for id in b.volumes:
        var src: Dictionary = b.volumes[id]
        var anchor: Dictionary = Contract.resolve_anchor(model, src)
        anchor.center = Contract.vector(src.center)
        anchor.size = Contract.vector(src["size"])
        volumes[id] = anchor
        var shape := CollisionShape3D.new()
        var box := BoxShape3D.new()
        shape.shape = box
        physical.add_child(shape)
        solids[id] = shape
        if id == "": continue
        var hp := 180.0 if id == "head" else 100.0
        if tuning != null:
            hp = tuning.active("head" if id == "head" else "leg", hp)
        hp *= float(sturdy.get(id, 1.0))
        parts[id] = {"display":LABELS[id], "integrity":hp, "max_integrity":hp, "broken":false, "defense":0.10}
    sync_volumes()

func sync_volumes() -> void:
    for id in volumes:
        var a: Dictionary = volumes[id]
        var x := Contract.pose(a)
        var shape: CollisionShape3D = solids[id]
        var box := shape.shape as BoxShape3D
        var size: Vector3 = a.size * x.basis.get_scale().abs()
        if not box.size.is_equal_approx(size): box.size = size
        shape.global_transform = Transform3D(x.basis.orthonormalized(), x * a.center)

## その点から、体の箱までの近さ。
func gap_to(p: Vector3) -> float:
    var best := INF
    for shape: CollisionShape3D in solids.values():
        var half := (shape.shape as BoxShape3D).size * 0.5
        var at := shape.global_transform.affine_inverse() * p
        best = minf(best, at.distance_to(at.clamp(-half, half)))
    return best

## 共通のカウンターの橙色(gheli_gate/gheli_body.gd と同じ重ね塗り)。付く部位は main.gd の _light_counter が決める
func show_counter(ids: Array) -> void:
    if _orange == null:
        _orange = StandardMaterial3D.new()
        _orange.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        _orange.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        _orange.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
        _orange.render_priority = RenderOrder.PHYSICAL_TINTED_ARMOR
        _orange.albedo_color = Color(1.0, 0.62, 0.21, 0.32)
    for mesh in _lit:
        mesh.material_overlay = null
    _lit.clear()
    for id: String in ids:
        var node: Node3D = volumes[id].node
        for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", id != "", false):
            _lit.append(mesh)
    for mesh in _lit:
        mesh.material_overlay = _orange

func get_part_aabb(id: String) -> AABB:
    var a: Dictionary = volumes.get(id, volumes[""])
    var size: Vector3 = a.size
    return Contract.pose(a) * AABB(a.center - size * 0.5, size)

func get_part_center(id: String) -> Vector3:
    var a: Dictionary = volumes.get(id, volumes[""])
    return Contract.pose(a) * a.center

func get_part_aim_world(id: String) -> Vector3:
    return get_part_center(id)

func get_part_local_aim(id: String) -> Vector3:
    # Shared camera adds a WORLD-space delta to its interpolated root sample.
    return get_part_center(id) - global_position

func _distance_to_volume(p: Vector3, q: Vector3, id: String) -> float:
    var a: Dictionary = volumes[id]
    var x := Contract.pose(a)
    var inv := x.affine_inverse()
    var size: Vector3 = a.size * CAMERA_LOCK_VOLUME_SCALE
    var hit: Variant = AABB(a.center - size * 0.5, size).intersects_segment(inv * p, inv * q)
    if hit == null: return INF
    return p.distance_squared_to(x * (hit as Vector3))

func _camera_lock_body_volume_distance(p: Vector3, q: Vector3) -> float:
    return _distance_to_volume(p, q, "") if volumes.has("") else INF

func _camera_lock_part_volume_distance(p: Vector3, q: Vector3, id: String) -> float:
    return _distance_to_volume(p, q, id) if volumes.has(id) else INF

func get_part_defense(id: String) -> float:
    return 0.10 if parts.has(id) else 0.15

func apply_part_hit(id: String, raw_attack: float, raw_break: float) -> Dictionary:
    var out := {"part":id,"body_damage":maxi(1, roundi(raw_attack * (1.0-get_part_defense(id)))),"part_damage":0.0,"broken":false,"kind":"","broken_legs":broken_leg_count()}
    if not parts.has(id) or bool(parts[id].broken): return out
    var p: Dictionary = parts[id]
    var old := float(p.integrity)
    p.integrity = maxf(0.0, old - raw_break)
    out.part_damage = old - float(p.integrity)
    if float(p.integrity) == 0.0:
        p.broken = true
        out.broken = true
        out.kind = "head" if id == "head" else "leg"
        out.broken_legs = broken_leg_count()
        if out.kind == "leg": leg_broken.emit(id)
    return out

func trigger_part_hit_fx(id: String, duration: float) -> void:
    # Shared hit burst and damage number already render at the actual contact.
    # Do not disturb the authored GLB's pivots or mutate its shared materials.
    flash_left = duration
    hud_cue = get_part_name(id)

func advance_part_hit_fx(delta: float) -> void:
    flash_left = maxf(0.0, flash_left - delta)

func reset_parts() -> void:
    for id in parts:
        parts[id].integrity = parts[id].max_integrity
        parts[id].broken = false
