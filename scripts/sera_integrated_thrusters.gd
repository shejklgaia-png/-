extends RefCounted
## Shape is the single Modesta part; only these sockets change per loadout.
## All offsets are bone local and the rear surface is sampled on equip, not per frame.
const Rules = preload("res://scripts/sera_hand_equipment_rules.gd")
const Armor = preload("res://scripts/sera_modular_armor.gd")
const Flame = preload("res://scripts/back_thruster_fx.gd")
const SurfaceStyle = preload("res://scripts/sera_fullbody_material_preview.gd")
const NOZZLE_PATH := "res://models/modular/sera_compact_thruster_nozzle.glb"
const CHEST := "Waist/Torso/Chest"
const HEAD := CHEST + "/Neck/Head"

var emitters: Array[Node3D] = []
var mounts: Array[Node3D] = []
var flames: Array[ShaderMaterial] = []
var signature := ""
var strength := 0.0


func refresh(rig: Node3D, available: Dictionary, selected: Dictionary) -> void:
    var key := ""
    if Rules.booster_mount_blocked(selected):
        key = "%s/%s/%s/%s" % [selected["head"], selected["torso"], selected["arms"], selected["legs"]]
    if key == signature:
        return
    signature = key
    for mount in mounts:
        if is_instance_valid(mount):
            mount.hide()
            mount.queue_free()
    mounts.clear()
    emitters.clear()
    flames.clear()
    strength = 0.0
    if key.is_empty():
        return
    var authoring := Armor._load_scene(NOZZLE_PATH)
    if authoring == null:
        return
    # The central hair remains untouched. Most heads have little rear area;
    # use the two temples, one half-width nozzle per side.
    for side: String in ["L", "R"]:
        var frac := 0.16 if side == "L" else 0.84
        _at_first_surface(rig, available, selected, authoring, "head",
            [HEAD], Vector2(frac, 0.50), 0.48)
        _at_first_surface(rig, available, selected, authoring, "torso",
            [CHEST, "Waist/Torso"], Vector2(lerpf(0.12, 0.88, frac),
                0.40 if selected["torso"] == "NEON" else 0.29), 0.76)
        var upper := CHEST + "/Shoulder_" + side + "/UpperArm_" + side
        _at_first_surface(rig, available, selected, authoring, "arms",
            [upper, upper + "/Forearm_" + side, upper.get_base_dir()],
            Vector2(0.51, 0.49), 0.60)
        var thigh := "Waist/Thigh_" + side
        var shin_x := (0.40 if side == "L" else 0.60) if selected["legs"] == "NEON" else 0.50
        _at_first_surface(rig, available, selected, authoring, "legs",
            [thigh + "/LowerLeg_" + side, thigh, "Waist/Bird_Thigh_" + side + "/Bird_LowerLeg_" + side],
            Vector2(shin_x, 0.53), 0.67)
    authoring.free()


func _at_first_surface(rig: Node3D, available: Dictionary, selected: Dictionary,
        authoring: Node3D, slot: String, paths: Array, fraction: Vector2, nozzle_scale: float) -> void:
    var option: Dictionary = available.get(selected[slot], {})
    for path in paths:
        var bone := rig.get_node_or_null(NodePath(path)) as Node3D
        if bone == null:
            continue
        var seat := _rear_surface(bone, option.get(slot, []), fraction, nozzle_scale)
        if not seat.is_finite():
            continue
        var mount := Node3D.new()
        mount.name = "IntegratedNozzle_" + slot
        bone.add_child(mount)
        mount.position = seat
        mounts.append(mount)
        var body := authoring.duplicate() as Node3D
        body.scale = Vector3.ONE * nozzle_scale
        mount.add_child(body)
        for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
            mesh.set_meta("sera_graphics_outline_category", "part")
            mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            SurfaceStyle.apply_imported_character_surfaces(mesh)
        var emitter := Node3D.new()
        emitter.name = "CompactExhaust"
        emitter.set_meta("sera_no_view_edges", true)
        mount.add_child(emitter)
        emitter.position = Vector3(0, 0, 0.0242 * nozzle_scale)
        flames.append(Flame.attach_tube(emitter, 0.042 * nozzle_scale, 0.26 * nozzle_scale,
            Color(0.22, 0.65, 1.0, 0.73), 0.0, 8, 4))
        emitter.hide()
        emitters.append(emitter)
        return


func _rear_surface(bone: Node3D, pieces: Array, uv: Vector2, scale: float) -> Vector3:
    var triangles := PackedVector3Array()
    for item in pieces:
        var mesh := item as MeshInstance3D
        if not is_instance_valid(mesh) or mesh.mesh == null or mesh.get_parent() != bone:
            continue
        for point in mesh.mesh.get_faces():
            triangles.append(mesh.transform * point)
    if triangles.is_empty():
        return Vector3.INF
    var bounds := AABB(triangles[0], Vector3.ZERO)
    for p in triangles:
        bounds = bounds.expand(p)
    var center := bounds.position + bounds.size * Vector3(uv.x, uv.y, 1.0)
    var slack := Vector2(0.011, 0.009) * scale
    # Prefer a patch of surface over a protruding trim edge, and never add
    # a floating nozzle to a missing limb. Search only the same rear region.
    for offset: Vector2 in [Vector2.ZERO, Vector2(0, -0.11), Vector2(0, 0.13),
            Vector2(0.10 if uv.x < 0.5 else -0.10, 0), Vector2(0, -0.21)]:
        var anchor := center + Vector3(offset.x * bounds.size.x, offset.y * bounds.size.y, 0)
        var low := INF
        var high := -INF
        for d: Vector2 in [Vector2.ZERO, Vector2(-slack.x, 0), Vector2(slack.x, 0),
                Vector2(0, -slack.y), Vector2(0, slack.y)]:
            var best := -INF
            var start := anchor + Vector3(d.x, d.y, 0.020)
            for i in range(0, triangles.size(), 3):
                var hit: Variant = Geometry3D.ray_intersects_triangle(start, Vector3.FORWARD,
                    triangles[i], triangles[i + 1], triangles[i + 2])
                if hit is Vector3:
                    best = maxf(best, hit.z)
            low = minf(low, best)
            high = maxf(high, best)
        if is_finite(low) and high - low < 0.013 * scale + 0.003:
            anchor.z = low + 0.004 * scale
            return anchor
    return Vector3.INF


func update_exhaust(active: bool, delta: float) -> void:
    if emitters.is_empty():
        return
    strength = move_toward(strength, 1.0 if active else 0.0, delta * (22.0 if active else 7.0))
    for i in emitters.size():
        flames[i].set_shader_parameter("strength", strength)
        emitters[i].visible = strength > 0.002
