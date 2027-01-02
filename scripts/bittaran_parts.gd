extends "res://scripts/target_parts.gd"
const BOSS_SURFACE_WEAR = preload("res://scripts/sera_surface_wear.gd")
const BALANCE = preload("res://scripts/bittaran_balance.gd")
## Bittaran lock/hit presentation: BODY + HEAD + four true shin bones.
## Reuses the game's existing break gauges, damage and manual/auto locking.
## Never changes Blockbench bone names or the generic training-room target.
const SHIN_BONES: Dictionary = {
    "leg_fl": "FrontLowerLeg_L",
    "leg_fr": "FrontLowerLeg_R",
    "leg_rl": "RearLowerLeg_L",
    "leg_rr": "RearLowerLeg_R"
}
const LEG_ROOT_BONES: Dictionary = {
    "leg_fl": "FrontLeg_L",
    "leg_fr": "FrontLeg_R",
    "leg_rl": "RearLeg_L",
    "leg_rr": "RearLeg_R"
}
# Exact last articulated joint: use these visible meshes rather than
# the oversized shin camera/selection/combined-leg AABB for ground slam.
const FOOT_BONES: Dictionary = {
    "leg_fl": "FrontFoot_L", "leg_fr": "FrontFoot_R",
    "leg_rl": "RearFoot_L", "leg_rr": "RearFoot_R"
}
const SHIN_LABELS: Dictionary = {
    "leg_fl": "FRONT LEFT SHIN", "leg_fr": "FRONT RIGHT SHIN",
    "leg_rl": "REAR LEFT SHIN", "leg_rr": "REAR RIGHT SHIN"
}
const HIT_COLOR: Color = Color("#ff5772")
const HIT_EMISSION: Color = Color("#c52f43")
const BROKEN_STEEL: Color = Color("#252c34")
const BROKEN_GLOW: Color = Color("#b14322")
const DEATH_STEEL: Color = Color("#10141a")
const LOCK_VOLUME_EXPANSION: float = 1.15
## Bittaran SHIN-only AUTO/MANUAL selection volume: exactly twice the
## authored lower-leg mesh AABB, not the 3-bone leg or its physical collider.
const SHIN_SELECTION_VOLUME_SCALE: float = 2.0
# Shared WORLD-space permitted HEAD/LEG penetration: 20cm.
# Prefer lowering/folding the interfering leg; head motion is a last resort.
# Measured per oriented mesh element, not an AABB overlap volume.
const HEAD_LEG_ALLOWED_PENETRATION_METERS: float = 0.20
# A front/rear pair may overlap the same two horizontal lock rays.
# Hold the selected left/right shin until SERA clearly crosses the center.
const LATERAL_SHIN_LOCK_HYSTERESIS_METERS: float = 0.65
const MIN_SHIN_BOX: Vector3 = Vector3(0.52, 0.65, 0.52)
const MIN_BODY_BOX: Vector3 = Vector3(0.65, 0.55, 0.65)
# "body" is an explicit MANUAL selection. The legacy "" ID remains the
# AUTO/core fallback, so old SERA damage, saves and HUD still work.
const BODY_MANUAL_LOCK_ID: String = "body"
## 車体を上から見た四角（模型の座標、m）。z は前が正で、頭の中ほどまで。
const HULL_HALF: Vector2 = Vector2(0.95, 1.40)
const HULL_REAR: float = -1.28
const HULL_REACH: float = 2.0    # 車体の縁からこの距離までが、胴体を狙う間合い
const HULL_HOLD: float = 0.4     # 胴体を狙っている間だけ足す幅。境目で行き来しない
const SHIN_GIRTH: float = 1.0    # すねの太さの目安

var boss_model: Node3D
var collision_body: AnimatableBody3D
var bone_nodes: Dictionary = {}
var camera_areas: Dictionary = {}
## Standing mesh-space calibration, captured once after the IK rig is planted.
## Walking / step-lift / knockdown may change the rendered shin's Y, but the
## lock box height and dimensions remain fixed in WORLD coordinates.
var shin_selection_standing: Dictionary = {}
## Initial standing calibration validates the four-shin setup. Runtime
## selection uses the final IK shin positions, not this saved rig-local pose.
var lock_front_mid_local: Vector3 = Vector3.ZERO
var lock_rear_mid_local: Vector3 = Vector3.ZERO
var lock_halfway_initialized: bool = false
var combat_shapes: Dictionary = {}
## The leg that is off the floor for a blow. It strikes; it does not shove the
## player out of its own way while it is still being raised or laid across.
var passing_leg: String = ""
## Each authored HEAD mesh has its own convex physical shape. The old
## single, oversized world-axis-aligned head solid is not used.
var head_mesh_solids: Array[Dictionary] = []
var leg_depth_meshes: Dictionary = {}
var fx_meshes: Dictionary = {}
## 今のモデルの塗り(bittaran_skin.gd)。光と傷はここへ渡す。fx_meshes は、部品ごとに1つの材質だった前のモデル用。
var skin: RefCounted
const OPEN_LEG_GLOW: Color = Color("#ffae3b")
var open_leg_id: String = ""
var open_leg_power: float = 0.0
var fx_timers: Dictionary = {}
var fx_durations: Dictionary = {}
var installed: bool = false
var down_lock_enabled: bool = false
var head_support_leg_id: String = ""
const UNDER_HEAD_LEG_AUTO_PENALTY: float = 5.0
var death_visual_power: float = 0.0

# Bittaran swaps in its own head. The hidden training head stays where it was.
func _head_attach_y() -> float:
    return -0.44


func _ready() -> void:
    super._ready()
    # Bittaran-only tuning: preserve the training target's 100-point parts.
    for id in ["leg_fl", "leg_fr", "leg_rl", "leg_rr", "head"]:
        var part: Dictionary = parts[id]
        var maximum: float = BALANCE.part_integrity(id)
        part["max_integrity"] = maximum
        part["integrity"] = maximum
        parts[id] = part

func setup_bittaran(model: Node3D, moving_body: AnimatableBody3D) -> bool:
    boss_model = model
    collision_body = moving_body
    installed = false
    down_lock_enabled = false
    death_visual_power = 0.0
    if model == null or moving_body == null or not model.is_inside_tree():
        return false
    bone_nodes.clear()
    for id in SHIN_BONES:
        bone_nodes[id] = model.find_child(str(SHIN_BONES[id]), true, false) as Node3D
        if bone_nodes[id] == null:
            push_error("Bittaran lock: missing shin " + str(SHIN_BONES[id]))
            return false
    bone_nodes["head"] = model.find_child("Head", true, false) as Node3D
    bone_nodes[""] = model.find_child("Body", true, false) as Node3D
    if bone_nodes["head"] == null or bone_nodes[""] == null:
        push_error("Bittaran lock: missing BODY/HEAD")
        return false

    # The training-room BoxMesh is hidden; replace its camera-only volumes
    # and movement solids with geometry measured from the real 14-bone rig.
    camera_areas.clear()
    shin_selection_standing.clear()
    lock_halfway_initialized = false
    for id in ["", "head", "leg_fl", "leg_fr", "leg_rl", "leg_rr"]:
        var anchor: Node3D = bone_nodes[id]
        var camera_area := Area3D.new()
        camera_area.name = "BittaranCameraLock_" + ("BODY" if id.is_empty() else id)
        camera_area.collision_layer = 0
        camera_area.collision_mask = 0
        camera_area.monitoring = false
        camera_area.monitorable = false
        var shape := CollisionShape3D.new()
        shape.name = "CameraOnlyBox"
        shape.shape = BoxShape3D.new()
        camera_area.add_child(shape)
        anchor.add_child(camera_area)
        camera_areas[id] = camera_area
        if id == "":
            core_camera_lock_area = camera_area
        else:
            var part: Dictionary = parts[id]
            part["camera_lock_area"] = camera_area
            part["display"] = "HEAD" if id == "head" else SHIN_LABELS[id]
            # The existing break gauge remains the shin's break gauge.
            parts[id] = part

    for child in moving_body.get_children():
        if child is CollisionShape3D:
            # Existing training-room geometry does not match the new robot.
            child.set_deferred("disabled", true)
            moving_body.remove_child(child)
            child.queue_free()
    combat_shapes.clear()
    head_mesh_solids.clear()
    for id in ["", "head", "leg_fl", "leg_fr", "leg_rl", "leg_rr"]:
        if id == "head":
            # The HEAD is a compound of actual Blockbench mesh pieces,
            # NOT one world-space box inflated by head yaw/pitch.
            if not _install_head_mesh_solids(moving_body):
                push_error("Bittaran: no valid HEAD mesh colliders")
                return false
            continue
        var solid := CollisionShape3D.new()
        solid.name = "BittaranSolid_" + ("BODY" if id.is_empty() else id)
        solid.shape = BoxShape3D.new()
        moving_body.add_child(solid)
        combat_shapes[id] = solid

    # Cache articulated mesh nodes once; IK changes only their transforms.
    leg_depth_meshes.clear()
    for id in LEG_ROOT_BONES:
        var limb: Node3D = model.find_child(
            str(LEG_ROOT_BONES[id]), true, false) as Node3D
        var meshes: Array[MeshInstance3D] = []
        if limb != null:
            _collect_head_meshes(limb, meshes)
        leg_depth_meshes[id] = meshes

    fx_meshes.clear()
    fx_timers.clear()
    fx_durations.clear()
    # BODY must not include the child head/leg bones.
    fx_meshes[""] = _material_records(bone_nodes[""], false)
    fx_meshes["head"] = _material_records(bone_nodes["head"], true)
    for id in SHIN_BONES:
        var root_leg: Node3D = model.find_child(str(LEG_ROOT_BONES[id]), true, false) as Node3D
        if root_leg == null:
            return false
        # Full leg flashes for a strike on the shin, including foot and knee.
        fx_meshes[id] = _material_records(root_leg, true)
    for id in fx_meshes:
        fx_timers[id] = 0.0
        fx_durations[id] = 0.145
    installed = true
    sync_bittaran_parts()
    _calibrate_front_rear_lock_midpoint()
    return lock_halfway_initialized

func _head_mesh_vertices(mesh: MeshInstance3D) -> PackedVector3Array:
    # The Blockbench renderer builds each visible element as an ArrayMesh.
    # Reuse those triangles; no separate approximate authoring geometry.
    var points := PackedVector3Array()
    if mesh == null or mesh.mesh == null:
        return points
    for surface in range(mesh.mesh.get_surface_count()):
        var arrays: Array = mesh.mesh.surface_get_arrays(surface)
        if arrays.size() > Mesh.ARRAY_VERTEX:
            var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            points.append_array(positions)
    return points


func _collect_head_meshes(node: Node3D,
        meshes: Array[MeshInstance3D]) -> void:
    for child in node.get_children():
        if child is MeshInstance3D:
            var mesh: MeshInstance3D = child as MeshInstance3D
            if mesh.mesh != null:
                meshes.append(mesh)
        elif child is Node3D and not child is Area3D:
            _collect_head_meshes(child as Node3D, meshes)


func _install_head_mesh_solids(body: AnimatableBody3D) -> bool:
    var head: Node3D = bone_nodes.get("head") as Node3D
    if head == null:
        return false
    var meshes: Array[MeshInstance3D] = []
    _collect_head_meshes(head, meshes)
    for mesh in meshes:
        var points: PackedVector3Array = _head_mesh_vertices(mesh)
        if points.is_empty():
            continue
        var solid := CollisionShape3D.new()
        solid.name = "BittaranSolid_head_mesh_" + str(head_mesh_solids.size())
        var local_offset := Transform3D.IDENTITY
        if points.size() >= 4:
            var convex := ConvexPolygonShape3D.new()
            convex.points = points
            convex.margin = 0.005
            solid.shape = convex
        else:
            # Rare planar/degenerate decorations still get a localized
            # physical box rather than restoring a huge all-head collider.
            var bounds: AABB = mesh.mesh.get_aabb()
            if not bounds.has_volume():
                continue
            var fallback := BoxShape3D.new()
            fallback.size = bounds.size
            solid.shape = fallback
            local_offset.origin = bounds.get_center()
        body.add_child(solid)
        solid.global_transform = mesh.global_transform * local_offset
        head_mesh_solids.append({
            "mesh": mesh,
            "solid": solid,
            "local_offset": local_offset,
            "triangles": points
        })
    if head_mesh_solids.is_empty():
        return false
    # Keep the legacy lookup key for other hit/lock consumers. Only the
    # HEAD solid itself is split; all existing shin/body shapes are intact.
    combat_shapes["head"] = head_mesh_solids[0]["solid"]
    return true


func get_head_mesh_blade_contact(from_world: Vector3,
        to_world: Vector3, blade_radius_world: float) -> Variant:
    # Segment tests are in each mesh's own pose/scale space. The broad
    # boss HEAD AABB (including large empty corners) is not a valid hit.
    # Grow only by the sword's existing thickness so near-edge strikes
    # stay forgiving without enlarging the enemy's visible head.
    var nearest: float = INF
    var contact: Variant = null
    var near_contact: Variant = null
    var near_distance: float = INF
    for record in head_mesh_solids:
        var mesh: MeshInstance3D = record["mesh"]
        if not is_instance_valid(mesh) or mesh.mesh == null:
            continue
        var scale: Vector3 = mesh.global_basis.get_scale().abs()
        var smallest_scale: float = maxf(
            minf(scale.x, minf(scale.y, scale.z)), 0.001)
        var source: AABB = mesh.mesh.get_aabb().grow(
            maxf(0.0, blade_radius_world) / smallest_scale)
        var local_a: Vector3 = mesh.to_local(from_world)
        var local_b: Vector3 = mesh.to_local(to_world)
        var local_hit: Variant = source.intersects_segment(local_a, local_b)
        if local_hit == null:
            continue
        # First take the exact rendered triangle if the sword crosses it.
        # The padded per-element box is only a near-miss assist for a
        # thick sword, never a giant AABB around the entire head.
        var triangles: PackedVector3Array = record["triangles"]
        for i in range(0, triangles.size() - 2, 3):
            var triangle_hit: Variant = Geometry3D.segment_intersects_triangle(
                local_a, local_b, triangles[i], triangles[i + 1],
                triangles[i + 2])
            if triangle_hit == null:
                continue
            var world_hit: Vector3 = mesh.to_global(triangle_hit)
            var distance: float = from_world.distance_squared_to(world_hit)
            if distance < nearest:
                nearest = distance
                contact = world_hit
        var assisted: Vector3 = mesh.to_global(local_hit)
        var assist_dist: float = from_world.distance_squared_to(assisted)
        if assist_dist < near_distance:
            near_distance = assist_dist
            near_contact = assisted
    return contact if contact != null else near_contact



func _mesh_world_bounds(mesh: MeshInstance3D) -> AABB:
    var bounds: AABB = mesh.mesh.get_aabb()
    var first: Vector3 = mesh.to_global(bounds.get_endpoint(0))
    var low: Vector3 = first
    var high: Vector3 = first
    for i in range(1, 8):
        var p: Vector3 = mesh.to_global(bounds.get_endpoint(i))
        low = low.min(p)
        high = high.max(p)
    return AABB(low, high - low)


func _oriented_mesh_penetration_depth(a: MeshInstance3D,
        b: MeshInstance3D) -> float:
    # SAT minimum-translation penetration depth between oriented
    # individual mesh element bounds, in WORLD METERS. 3+3 face axes and
    # 9 cross axes prevent yaw/pitch from inflating the contact by an
    # axis-aligned hull's empty corner.
    if a == null or b == null or a.mesh == null or b.mesh == null:
        return 0.0
    if not _mesh_world_bounds(a).intersects(_mesh_world_bounds(b)):
        return 0.0
    var box_a: AABB = a.mesh.get_aabb()
    var box_b: AABB = b.mesh.get_aabb()
    var center_delta: Vector3 = b.to_global(box_b.get_center()) \
        - a.to_global(box_a.get_center())
    var basis_a: Basis = a.global_basis
    var basis_b: Basis = b.global_basis
    var half_a: Array[Vector3] = [
        basis_a.x * box_a.size.x * 0.5,
        basis_a.y * box_a.size.y * 0.5,
        basis_a.z * box_a.size.z * 0.5]
    var half_b: Array[Vector3] = [
        basis_b.x * box_b.size.x * 0.5,
        basis_b.y * box_b.size.y * 0.5,
        basis_b.z * box_b.size.z * 0.5]
    var axes: Array[Vector3] = [
        basis_a.x, basis_a.y, basis_a.z,
        basis_b.x, basis_b.y, basis_b.z]
    for edge_a in [basis_a.x, basis_a.y, basis_a.z]:
        for edge_b in [basis_b.x, basis_b.y, basis_b.z]:
            axes.append(edge_a.cross(edge_b))
    var minimum_depth: float = INF
    for raw_axis in axes:
        if raw_axis.length_squared() <= 0.0000001:
            continue
        var axis: Vector3 = raw_axis.normalized()
        var radius_a: float = (absf(half_a[0].dot(axis))
            + absf(half_a[1].dot(axis)) + absf(half_a[2].dot(axis)))
        var radius_b: float = (absf(half_b[0].dot(axis))
            + absf(half_b[1].dot(axis)) + absf(half_b[2].dot(axis)))
        var depth: float = (radius_a + radius_b
            - absf(center_delta.dot(axis)))
        if depth <= 0.0:
            return 0.0
        minimum_depth = minf(minimum_depth, depth)
    return 0.0 if minimum_depth == INF else minimum_depth


func get_head_leg_penetration_depth(id: String) -> float:
    # Maximum per-element penetration; depth is never summed across
    # overlapping armor plates (which would turn 10cm into a volume rule).
    if not installed or not leg_depth_meshes.has(id):
        return 0.0
    var maximum: float = 0.0
    var limb_meshes: Array = leg_depth_meshes[id]
    for record in head_mesh_solids:
        var head_mesh: MeshInstance3D = record["mesh"]
        if not is_instance_valid(head_mesh):
            continue
        for limb in limb_meshes:
            var leg_mesh: MeshInstance3D = limb as MeshInstance3D
            if not is_instance_valid(leg_mesh):
                continue
            maximum = maxf(maximum,
                _oriented_mesh_penetration_depth(head_mesh, leg_mesh))
    return maximum


func get_head_leg_penetration_depths() -> Dictionary:
    var result: Dictionary = {}
    for id in ["leg_fl", "leg_fr", "leg_rl", "leg_rr"]:
        result[id] = get_head_leg_penetration_depth(id)
    return result


func _material_records(root: Node3D, descend: bool) -> Array[Dictionary]:
    var records: Array[Dictionary] = []
    for child in root.get_children():
        if child is MeshInstance3D:
            var mesh_node: MeshInstance3D = child as MeshInstance3D
            var old: Material = mesh_node.material_override
            if old is StandardMaterial3D:
                var material: StandardMaterial3D = old.duplicate() as StandardMaterial3D
                mesh_node.material_override = material
                records.append({
                    "material": material, "albedo": material.albedo_color,
                    "emission_on": material.emission_enabled,
                    "emission": material.emission,
                    "energy": material.emission_energy_multiplier
                })
            elif old is ShaderMaterial:
                # Shared polygon shader is cloned PER hit part: a damaged
                # shin must never recolor another part or the full SERA rig.
                var shader_mat: ShaderMaterial = old.duplicate() as ShaderMaterial
                mesh_node.material_override = shader_mat
                var original_tint: Variant = shader_mat.get_shader_parameter("source_tint")
                var original_color: Color = (
                    original_tint if original_tint is Color else Color.WHITE)
                records.append({
                    "mesh": mesh_node, "material": shader_mat, "albedo": original_color,
                    "emission_on": false, "emission": Color.BLACK, "energy": 0.0
                })
        elif descend and child is Node3D and not child is Area3D:
            records.append_array(_material_records(child, true))
    return records

const NO_BOX := AABB(Vector3(INF, INF, INF), Vector3.ZERO)
var _box_meshes: Dictionary = {}     # 関節 -> その下の部品。関節に物が増えるか減るまで使い回す

## 部品の箱を世界の向きで全部囲む箱。角を1つずつ集めるのと同じ答えで、1部品を1回の計算で済ませる。
func _grown_box(node: Node3D, descend: bool) -> AABB:
    var key: int = node.get_instance_id() * 2 + int(descend)
    var meshes: Variant = _box_meshes.get(key)
    if meshes == null:
        meshes = [] as Array[MeshInstance3D]
        _gather_box_meshes(node, descend, meshes)
        _box_meshes[key] = meshes
    var box := NO_BOX
    var first: bool = true
    for piece: MeshInstance3D in meshes:
        var mesh: Mesh = piece.mesh
        if mesh == null:
            continue
        var own: AABB = piece.global_transform * mesh.get_aabb()
        box = own if first else box.merge(own)
        first = false
    return box

func _gather_box_meshes(node: Node3D, descend: bool, meshes: Array[MeshInstance3D]) -> void:
    if not node.child_entered_tree.is_connected(_forget_box_meshes):
        node.child_entered_tree.connect(_forget_box_meshes)
        node.child_exiting_tree.connect(_forget_box_meshes)
    for child in node.get_children():
        if child is MeshInstance3D:
            meshes.append(child)
        elif descend and child is Node3D and not child is Area3D:
            _gather_box_meshes(child, true, meshes)

func _forget_box_meshes(_child: Node) -> void:
    _box_meshes.clear()

func _append_mesh_bounds(node: Node3D, bounds: Array[Vector3],
        descend: bool) -> void:
    for child in node.get_children():
        if child is MeshInstance3D:
            var mesh_node: MeshInstance3D = child as MeshInstance3D
            if mesh_node.mesh == null:
                continue
            var aabb: AABB = mesh_node.mesh.get_aabb()
            for corner in range(8):
                bounds.append(mesh_node.to_global(aabb.get_endpoint(corner)))
        elif descend and child is Node3D and not child is Area3D:
            _append_mesh_bounds(child, bounds, true)

func _normalize_boss_part(id: String) -> String:
    return "" if id == BODY_MANUAL_LOCK_ID else id

func set_down_lock_enabled(enabled: bool) -> void:
    # This is the actual IK fall/skid animation, not generic stagger or the
    # training-room part-break pause. Only a genuine collapse opens weakpoints.
    down_lock_enabled = enabled

func set_head_support_leg(id: String) -> void:
    # Selection penalty only: never disable the actual leg collision,
    # damage, weakpoint gauge, or explicit MANUAL selection.
    head_support_leg_id = id if id in LEG_IDS else ""


func _parallel_lock_part_distance(segments: PackedVector3Array,
        id: String) -> float:
    var distance: float = super._parallel_lock_part_distance(segments, id)
    if down_lock_enabled and id == head_support_leg_id and distance < INF:
        # During a fall the leg beneath the HEAD is an inferior AUTO
        # target even if its oversized selection box intersects first.
        return distance + UNDER_HEAD_LEG_AUTO_PENALTY
    return distance


## BODY and all four shins, broken or not, can be locked at any time
## (user request, 2026-12-28). HEAD only during the physical knockdown.
## _body_exposed is about the legacy "" fallback and the knockdown rays, not
## about whether the player may choose BODY.
func _body_exposed() -> bool:
    return down_lock_enabled or broken_leg_count() >= 4


func can_lock_boss_part(id: String) -> bool:
    if id == "head":
        return down_lock_enabled
    if id.is_empty():
        return _body_exposed()
    return id == BODY_MANUAL_LOCK_ID or id in LEG_IDS


func is_targetable(id: String) -> bool:
    if id == "head":
        return down_lock_enabled
    if id == BODY_MANUAL_LOCK_ID:
        return true
    if id.is_empty():
        return false # The legacy BODY has no ordinary part gauge.
    return super.is_targetable(id)


func has_part(id: String) -> bool:
    return id == BODY_MANUAL_LOCK_ID or super.has_part(id)


func get_visible_part_ids(origin: Vector3, core_box: AABB) -> Array[String]:
    var ids: Array[String] = super.get_visible_part_ids(origin, core_box)
    ids.append(BODY_MANUAL_LOCK_ID)
    return ids


func _camera_lock_body_volume_distance(origin: Vector3,
        destination: Vector3) -> float:
    if not _body_exposed():
        return INF
    return super._camera_lock_body_volume_distance(origin, destination)

func _camera_lock_part_volume_distance(origin: Vector3,
        destination: Vector3, id: String) -> float:
    if id == BODY_MANUAL_LOCK_ID:
        return _camera_lock_body_volume_distance(origin, destination)
    if not is_targetable(id):
        return INF
    return super._camera_lock_part_volume_distance(origin, destination, id)

## The mesh BODY center is used for the actual two horizontal lock
## lines. It does NOT imply an unbiased front-vs-rear selection: the former
## first-entry intersection ranking always preferred the nearer shin.
## Validate an initial front/rear axis. Runtime uses the final IK positions.
func _calibrate_front_rear_lock_midpoint() -> void:
    lock_halfway_initialized = false
    if boss_model == null or not installed:
        return
    for id in LEG_IDS:
        if not shin_selection_standing.has(id):
            return
    var fl: Vector3 = get_shin_selection_box("leg_fl").get_center()
    var fr: Vector3 = get_shin_selection_box("leg_fr").get_center()
    var rl: Vector3 = get_shin_selection_box("leg_rl").get_center()
    var rr: Vector3 = get_shin_selection_box("leg_rr").get_center()
    lock_front_mid_local = boss_model.to_local((fl + fr) * 0.5)
    lock_rear_mid_local = boss_model.to_local((rl + rr) * 0.5)
    var axis: Vector2 = Vector2(
        lock_front_mid_local.x - lock_rear_mid_local.x,
        lock_front_mid_local.z - lock_rear_mid_local.z)
    lock_halfway_initialized = axis.length_squared() > 0.0001
    if not lock_halfway_initialized:
        push_error("Bittaran: front/rear shin midpoint axis is degenerate")


func get_front_rear_lock_midpoint_world() -> Vector3:
    if boss_model == null or not lock_halfway_initialized:
        return Vector3.ZERO
    var mids: PackedVector3Array = _current_front_rear_lock_mids()
    return (mids[0] + mids[1]) * 0.5


func _current_front_rear_lock_mids() -> PackedVector3Array:
    # Planted feet lag chassis yaw. Use final IK shin X/Z, rather than
    # rotating the initial stance with the chassis. Selection-box Y stays
    # fixed by get_shin_selection_box and is ignored by the half-plane.
    var front: Vector3 = (get_shin_selection_box("leg_fl").get_center()
        + get_shin_selection_box("leg_fr").get_center()) * 0.5
    var rear: Vector3 = (get_shin_selection_box("leg_rl").get_center()
        + get_shin_selection_box("leg_rr").get_center()) * 0.5
    return PackedVector3Array([front, rear])


func _lockable_shin_pair(origin: Vector3) -> Array[String]:
    ## Exactly one shared boundary halfway between *both* front shins
    ## and *both* rear shins. Crossing it from either direction is equally
    ## immediate. Both directions use the same final, visible shin pose.
    if boss_model == null or not lock_halfway_initialized:
        return ["leg_fl", "leg_fr"]
    var mids: PackedVector3Array = _current_front_rear_lock_mids()
    var middle: Vector3 = (mids[0] + mids[1]) * 0.5
    var front_axis: Vector2 = Vector2(
        mids[0].x - mids[1].x, mids[0].z - mids[1].z)
    var relative: Vector2 = Vector2(
        origin.x - middle.x, origin.z - middle.z)
    if relative.dot(front_axis) >= 0.0:
        return ["leg_fl", "leg_fr"]
    return ["leg_rl", "leg_rr"]


func _nearest_lockable_shin(origin: Vector3, _body_center: Vector3) -> String:
    ## After the two-line test misses, keep the same front/rear half-plane;
    ## selecting a deep back leg due to depth/Y would skew the switch point.
    var pair: Array[String] = _lockable_shin_pair(origin)
    var best_id: String = pair[0]
    var best_score: float = INF
    for id in pair:
        var box: AABB = get_shin_selection_box(id)
        var aim: Vector3 = box.get_center()
        var delta: Vector2 = Vector2(aim.x - origin.x, aim.z - origin.z)
        var score: float = delta.length_squared()
        if score < best_score:
            best_score = score
            best_id = id
    return best_id


## The Bittaran-only two-line lock scan aims at the actual BODY mesh AABB
## center, not the target Node3D's pivot/root. Only X/Z of that mesh center
## matter: Y at both endpoints stays SERA's Y, so both beams are horizontal
## even during crouch, walk bob, and a leg-break tumble.
## Reuse the shared +/-0.25m perpendicular spacing and debug visualization.
func get_actor_parallel_lock_segments(actor_origin: Vector3,
        body_center: Vector3) -> PackedVector3Array:
    var real_center: Vector3 = (
        get_body_hit_aabb().get_center() if installed else body_center)
    var horizontal_target := Vector3(
        real_center.x, actor_origin.y, real_center.z)
    return super.get_actor_parallel_lock_segments(
        actor_origin, horizontal_target)


## 自動の狙いは立つ場所で決まる。脚の間へ踏み込み、どの脚より車体が近ければ胴体。
## それ以外は近い方の脚で、壊れていても選ぶ。holding は、今すでに胴体を狙っているか。
func _hull_is_nearest(origin: Vector3, holding: bool) -> bool:
    if boss_model == null or not installed:
        return false
    var hull: Vector3 = boss_model.to_local(origin)
    var wide: float = maxf(absf(boss_model.global_basis.get_scale().x), 0.001)
    var near := Vector2(clampf(hull.x, -HULL_HALF.x, HULL_HALF.x), clampf(hull.z, HULL_REAR, HULL_HALF.y))
    var gap: float = Vector2(hull.x, hull.z).distance_to(near) * wide
    if gap > (HULL_REACH + HULL_HOLD if holding else HULL_REACH):
        return false
    for id in LEG_IDS:
        var shin: Vector3 = get_shin_selection_box(id).get_center()
        var away: float = Vector2(shin.x - origin.x, shin.z - origin.z).length() - SHIN_GIRTH
        if away < gap - (HULL_HOLD if holding else 0.0):
            return false
    return true


func select_actor_parallel_lines_part(origin: Vector3,
        body_center: Vector3) -> String:
    if down_lock_enabled:
        return super.select_actor_parallel_lines_part(origin, body_center)
    if _hull_is_nearest(origin, false):
        return BODY_MANUAL_LOCK_ID
    var segments: PackedVector3Array = get_actor_parallel_lock_segments(
        origin, body_center)
    var best_score: float = INF
    var result: String = ""
    # Compare only the two shins on the front/rear side of the *midpoint*.
    # The old all-four min-ray-entry distance biased near/far transition.
    for id in _lockable_shin_pair(origin):
        var score: float = _parallel_lock_part_distance(segments, id)
        if score < best_score:
            best_score = score
            result = id
    if not result.is_empty():
        return result
    return _nearest_lockable_shin(origin, body_center)

func select_stable_actor_parallel_lines_part(origin: Vector3,
        body_center: Vector3, previous_id: String) -> String:
    # AUTO-only left/right ownership. Preserve the exact midpoint rule for
    # front/rear switching; this policy operates ONLY inside that pair.
    # Both enlarged shin boxes can pass both rays directly in front of the
    # boss. Comparing first-intersection distances then alternates left/right
    # whenever either grounded shin moves a few centimetres.
    if down_lock_enabled:
        return select_actor_parallel_lines_part(origin, body_center)
    if _hull_is_nearest(origin, previous_id == BODY_MANUAL_LOCK_ID):
        return BODY_MANUAL_LOCK_ID
    var pair: Array[String] = _lockable_shin_pair(origin)
    var first: String = pair[0]
    var second: String = pair[1]
    var first_center: Vector3 = get_shin_selection_box(first).get_center()
    var second_center: Vector3 = get_shin_selection_box(second).get_center()
    var lateral_axis := Vector2(
        first_center.x - second_center.x, first_center.z - second_center.z)
    if lateral_axis.length_squared() < 0.0001:
        return select_actor_parallel_lines_part(origin, body_center)
    lateral_axis = lateral_axis.normalized()
    var midpoint: Vector3 = (first_center + second_center) * 0.5
    var relative := Vector2(origin.x - midpoint.x, origin.z - midpoint.z)
    var side_meters: float = relative.dot(lateral_axis)
    # A currently locked shin wins the central ambiguity corridor. No
    # timer/debounce: crossing 0.65m into the other side switches THIS tick.
    if previous_id == first and side_meters >= -LATERAL_SHIN_LOCK_HYSTERESIS_METERS:
        return first
    if previous_id == second and side_meters <= LATERAL_SHIN_LOCK_HYSTERESIS_METERS:
        return second
    # No previous lock (spawn), or a decisive crossover: one deterministic
    # side, rather than frame-to-frame ray-entry-distance competition.
    var preferred: String = first if side_meters >= 0.0 else second
    var alternate: String = second if preferred == first else first
    var rays: PackedVector3Array = get_actor_parallel_lock_segments(
        origin, body_center)
    if _parallel_lock_part_distance(rays, preferred) < INF:
        return preferred
    if _parallel_lock_part_distance(rays, alternate) < INF:
        return alternate
    # As with the existing selector, keep a nearest fallback where neither
    # oversized shin intersects both rays (e.g. almost side-on).
    return preferred


## 100万最適化版。脚の間へ向かう時は胴、横から脚へ向かう時は進路上のすね。
## 手前と奥の脚の境界には、左右の判定とは別に両側25cmの維持幅を持たせる。
func approach_shin_or_hull(origin: Vector3, motion: Vector3,
        previous: String, current: String) -> String:
    if not installed or down_lock_enabled or (current not in LEG_IDS and current != BODY_MANUAL_LOCK_ID):
        return current
    if not motion.is_zero_approx():
        var to_body := (get_part_aim_world(BODY_MANUAL_LOCK_ID) - origin).slide(Vector3.UP)
        if to_body.dot(motion) > 0.0 and to_body.cross(motion).length() < 0.7 \
                and to_body.length() < 4.1 and _hull_is_nearest(origin + motion * 0.45, false):
            return BODY_MANUAL_LOCK_ID
        # 胴や別の脚を狙っていても、進路上の手前のすねに移れるようにする。
        # 脚が重なる時は奥を選ばない。破損したすねも引き続き斬れる。
        var directed := ""
        var nearest := 4.2
        for id: String in LEG_IDS:
            var toward := (get_shin_selection_box(id).get_center() - origin).slide(Vector3.UP)
            var gap := toward.length()
            var score := gap - (0.18 if id == previous else 0.0)
            if gap > 4.2 or score >= nearest or toward.normalized().dot(motion) < 0.85 \
                    or toward.cross(motion).length() > 0.95:
                continue
            if gap > to_body.length() and to_body.normalized().dot(motion) > 0.85:
                continue
            directed = id
            nearest = score
        if not directed.is_empty():
            return directed
    elif previous in LEG_IDS and current == BODY_MANUAL_LOCK_ID:
        # 胴の維持幅を外れた直後に指を離しても、近くのすねを取り落とさない。
        var shin := (get_shin_selection_box(previous).get_center() - origin).slide(Vector3.UP)
        if shin.length() < 3.2 and not _hull_is_nearest(origin + shin.normalized() * 0.35, false):
            return previous
    if current == BODY_MANUAL_LOCK_ID:
        return current

    if previous not in LEG_IDS or previous == current:
        return current
    var old_gap := (get_shin_selection_box(previous).get_center() - origin).slide(Vector3.UP).length()
    var new_gap := (get_shin_selection_box(current).get_center() - origin).slide(Vector3.UP).length()
    if old_gap <= 3.8 and old_gap + 0.35 < new_gap:
        return previous
    if motion.is_zero_approx() and old_gap < 3.2 and old_gap <= new_gap + 0.3:
        return previous
    if current.begins_with("leg_f") != previous.begins_with("leg_f"):
        var mids := _current_front_rear_lock_mids()
        var axis := (mids[0] - mids[1]).slide(Vector3.UP).normalized()
        var offset_from_middle := origin - (mids[0] + mids[1]) * 0.5
        if not axis.is_zero_approx() and absf(offset_from_middle.dot(axis)) < 0.25:
            return previous
    return current


func select_actor_center_line_part(origin: Vector3,
        body_center: Vector3) -> String:
    if down_lock_enabled:
        return super.select_actor_center_line_part(origin, body_center)
    return _nearest_lockable_shin(origin, body_center)

func select_camera_front_part(view_camera: Camera3D,
        current: String) -> String:
    var result: String = super.select_camera_front_part(view_camera, current)
    if not down_lock_enabled and (result.is_empty() or result == "head"
            or result == BODY_MANUAL_LOCK_ID):
        return _nearest_lockable_shin(
            view_camera.global_position if view_camera != null
            else global_position + Vector3(0, 0, 10), get_body_hit_aabb().get_center())
    return result

func _bounds(id: String) -> AABB:
    id = _normalize_boss_part(id)
    if not installed or not bone_nodes.has(id):
        return AABB(Vector3(-0.4, 0.0, -0.4), Vector3(0.8, 0.8, 0.8))
    # A shin lock follows the lower bone and its foot, not the whole leg.
    var box: AABB = _grown_box(bone_nodes[id], id.begins_with("leg_"))
    if box == NO_BOX:
        return AABB(bone_nodes[id].global_position - Vector3.ONE * 0.4,
            Vector3.ONE * 0.8)
    var minimum: Vector3 = box.position
    var maximum: Vector3 = box.end
    var size: Vector3 = maximum - minimum
    var minimum_size: Vector3 = MIN_BODY_BOX if id.is_empty() or id == "head" else MIN_SHIN_BOX
    size = size.max(minimum_size)
    var center: Vector3 = (maximum + minimum) * 0.5
    return AABB(center - size * 0.5, size)

## Bounding box of the SHIN's mesh only. The authored Foot is a child of the
## lower-leg joint and must not inflate a box intended for the shin itself.
func _shin_mesh_bounds(id: String) -> AABB:
    if not SHIN_BONES.has(id) or not bone_nodes.has(id):
        return AABB()
    var box: AABB = _grown_box(bone_nodes[id], false)
    return _bounds(id) if box == NO_BOX else box

func get_shin_selection_box(id: String) -> AABB:
    ## Read-only world-space volume for lock diagnostics and tests. This
    ## deliberately differs from get_part_aabb(), which stays melee-sized.
    if not SHIN_BONES.has(id):
        return AABB()
    if not shin_selection_standing.has(id):
        return AABB()
    var standing: Dictionary = shin_selection_standing[id]
    var box: AABB = _shin_mesh_bounds(id)
    var current: Vector3 = box.get_center()
    var locked_center := Vector3(current.x, float(standing["world_y"]), current.z)
    var scaled_size: Vector3 = standing["box_size"]
    return AABB(locked_center - scaled_size * 0.5, scaled_size)

func get_head_swing_aabb() -> AABB:
    # The neck/root is integrated into the body and can have overlapping
    # world-AABB bounds even at the untouched Blockbench bind pose. Only
    # the front, articulated nose/face portion sweeps into the four legs.
    var head: Node3D = bone_nodes.get("head") as Node3D
    if head == null:
        return AABB()
    var vertices: Array[Vector3] = []
    _append_mesh_bounds(head, vertices, false)
    if vertices.is_empty():
        return AABB()
    var nearest: float = INF
    var furthest: float = -INF
    for world in vertices:
        var depth: float = -head.to_local(world).z
        nearest = minf(nearest, depth)
        furthest = maxf(furthest, depth)
    var threshold: float = lerpf(nearest, furthest, 0.55)
    var filtered: Array[Vector3] = []
    for world in vertices:
        if -head.to_local(world).z >= threshold:
            filtered.append(world)
    if filtered.is_empty():
        return AABB()
    var low: Vector3 = filtered[0]
    var high: Vector3 = filtered[0]
    for p in filtered:
        low = low.min(p)
        high = high.max(p)
    return AABB(low, high - low)


func get_leg_visual_aabb(id: String) -> AABB:
    # Full upper/lower/foot mesh bound for HEAD swing clearance, not the
    # shin-only AUTO hitbox or the larger lock-selection Area3D.
    if not installed or not LEG_ROOT_BONES.has(id):
        return AABB()
    var root_leg: Node3D = boss_model.find_child(
        str(LEG_ROOT_BONES[id]), true, false) as Node3D
    if root_leg == null:
        return AABB()
    var points: Array[Vector3] = []
    _append_mesh_bounds(root_leg, points, true)
    if points.is_empty():
        return AABB()
    var low: Vector3 = points[0]
    var high: Vector3 = points[0]
    for p in points:
        low = low.min(p)
        high = high.max(p)
    return AABB(low, high - low)


func _append_component_visual_boxes(node: Node3D,
        boxes: Array[AABB]) -> void:
    # A full leg AABB contains large EMPTY corners between the bent upper
    # limb, shin and foot. Component boxes prevent the head from treating
    # that empty space as solid when it starts tracking during stand-up.
    for child in node.get_children():
        if child is MeshInstance3D:
            var piece: MeshInstance3D = child as MeshInstance3D
            if piece.mesh == null:
                continue
            var source: AABB = piece.mesh.get_aabb()
            var first: Vector3 = piece.to_global(source.get_endpoint(0))
            var low: Vector3 = first
            var high: Vector3 = first
            for i in range(1, 8):
                var corner: Vector3 = piece.to_global(source.get_endpoint(i))
                low = low.min(corner)
                high = high.max(corner)
            boxes.append(AABB(low, high - low))
        elif child is Node3D and not child is Area3D:
            _append_component_visual_boxes(child as Node3D, boxes)


func get_leg_visual_mesh_boxes(id: String) -> Array[AABB]:
    # Read-only real mesh-component bounds, never the oversized camera-lock
    # volume. Includes every upper arm, lower arm and foot mesh.
    var boxes: Array[AABB] = []
    if not installed or not LEG_ROOT_BONES.has(id):
        return boxes
    var root_leg: Node3D = boss_model.find_child(
        str(LEG_ROOT_BONES[id]), true, false) as Node3D
    if root_leg != null:
        _append_component_visual_boxes(root_leg, boxes)
    return boxes


## Bounds of the actual rendered foot mesh, after authored
## animation and ground IK. Excludes lower/upper shin and lock boxes.
func get_leg_foot_world_aabb(id: String) -> AABB:
    if not installed or not FOOT_BONES.has(id):
        return AABB()
    var bone: Node3D = boss_model.find_child(
        str(FOOT_BONES[id]), true, false) as Node3D
    if bone == null:
        return AABB()
    var boxes: Array[AABB] = []
    _append_component_visual_boxes(bone, boxes)
    if boxes.is_empty():
        return AABB()
    var bounds: AABB = boxes[0]
    for i in range(1, boxes.size()):
        bounds = bounds.merge(boxes[i])
    return bounds


## Attack collision starts at the shin/lower limb and includes its foot.
## Upper-arm, torso, head and camera/lock volumes are NEVER damaging
## melee shapes, even if their broad mesh bounds cross the player.
func get_leg_attack_mesh_boxes(id: String) -> Array[AABB]:
    var boxes: Array[AABB] = []
    if not installed or not SHIN_BONES.has(id):
        return boxes
    var lower: Node3D = bone_nodes.get(id, null) as Node3D
    if lower != null:
        _append_component_visual_boxes(lower, boxes)
    return boxes


func get_body_hit_aabb() -> AABB:
    return _bounds("")

func cut_anchor(id: String, body: Node3D) -> Node3D:
    return bone_nodes.get(_normalize_boss_part(id), body) as Node3D

func get_part_center(id: String) -> Vector3:
    id = _normalize_boss_part(id)
    if not installed or not bone_nodes.has(id):
        return super.get_part_center(id)
    return _bounds(id).get_center()

func get_part_aim_world(id: String) -> Vector3:
    id = _normalize_boss_part(id)
    if not installed or not bone_nodes.has(id):
        return super.get_part_aim_world(id)
    return _bounds(id).get_center()

func get_part_local_aim(id: String) -> Vector3:
    id = _normalize_boss_part(id)
    if not installed or not bone_nodes.has(id):
        return super.get_part_local_aim(id)
    return _bounds(id).get_center() - boss_model.get_parent().global_position

func get_part_aabb(id: String) -> AABB:
    id = _normalize_boss_part(id)
    if not installed or not bone_nodes.has(id):
        return super.get_part_aabb(id)
    return _bounds(id)

func _camera_center_line_part_distance(camera_origin: Vector3,
        body_center: Vector3, id: String) -> float:
    return _camera_lock_part_volume_distance(camera_origin, body_center, id)

func _camera_center_line_body_distance(camera_origin: Vector3,
        body_center: Vector3) -> float:
    return _camera_lock_body_volume_distance(camera_origin, body_center)

func sync_bittaran_parts() -> void:
    if not installed:
        return
    for id in camera_areas:
        var bounds: AABB = _bounds(id)
        var area: Area3D = camera_areas[id]
        # Only the four shin lock-selection volumes are enlarged/fixed-height.
        # The head and BODY retain their previous collision-independent 1.15x
        # selection boxes; all actual attack/body colliders remain unchanged.
        var lock_center: Vector3 = bounds.get_center()
        var lock_size: Vector3 = bounds.size * LOCK_VOLUME_EXPANSION
        if SHIN_BONES.has(id):
            if not shin_selection_standing.has(id):
                var authored_shin: AABB = _shin_mesh_bounds(id)
                shin_selection_standing[id] = {
                    "world_y": authored_shin.get_center().y,
                    "box_size": authored_shin.size * SHIN_SELECTION_VOLUME_SCALE
                }
            var selection_box: AABB = get_shin_selection_box(id)
            lock_center = selection_box.get_center()
            lock_size = selection_box.size
        # Area3D is camera/lock math only: zero collision layers and masks.
        # World-space identity cancels rotation and inherited 2x boss scale.
        area.global_transform = Transform3D(Basis.IDENTITY, lock_center)
        var collision: CollisionShape3D = area.get_node("CameraOnlyBox")
        var box: BoxShape3D = collision.shape
        box.size = lock_size
        if id == "head":
            # Every convex/element collider follows the authored HEAD mesh
            # orientation, including the pitch when falling and yaw when
            # tracking SERA. No changes to head/knee animation logic.
            for record in head_mesh_solids:
                var solid: CollisionShape3D = record["solid"]
                var piece: MeshInstance3D = record["mesh"]
                var offset: Transform3D = record["local_offset"]
                solid.set_deferred("global_transform",
                    piece.global_transform * offset)
            continue
        var physical: CollisionShape3D = combat_shapes[id]
        var box_solid: BoxShape3D = physical.shape
        box_solid.size = bounds.size
        var passes: bool = id == passing_leg and not passing_leg.is_empty()
        if physical.disabled != passes:
            physical.set_deferred("disabled", passes)
        # Nodes live under a 2x parent; the global basis cancels that scale
        # to preserve a true world-space AABB instead of scaling twice.
        physical.set_deferred("global_transform",
            Transform3D(Basis.IDENTITY, bounds.get_center()))

func get_part_name(id: String) -> String:
    return "BODY" if id == BODY_MANUAL_LOCK_ID else super.get_part_name(id)

func get_part_integrity(id: String) -> float:
    if id == BODY_MANUAL_LOCK_ID:
        var battle: Node = get_parent().get_parent().get_parent()
        return float(battle.get("target_hp")) if battle != null else 0.0
    return super.get_part_integrity(id)

func get_part_max_integrity(id: String) -> float:
    return float(BALANCE.max_hp()) if id == BODY_MANUAL_LOCK_ID else super.get_part_max_integrity(id)

func get_part_defense(id: String) -> float:
    return super.get_part_defense("") if id == BODY_MANUAL_LOCK_ID else super.get_part_defense(id)

const BittaranTuning = preload("res://scripts/bittaran_tuning.gd")
func apply_part_hit(id: String, raw_attack: float, raw_break: float) -> Dictionary:
    # First apply the shared predictive shield + part armor logic.
    # Only BODY HP receives this boss scalar; break durability is separate.
    var was_broken: bool = _normalize_boss_part(id) in LEG_IDS and bool(parts[_normalize_boss_part(id)]["broken"])
    var result: Dictionary = super.apply_part_hit(
        _normalize_boss_part(id), raw_attack, raw_break)
    var attacked_part: String = str(result.get("part", ""))
    var rate: float = BALANCE.hp_multiplier(attacked_part)
    if BittaranTuning.on and was_broken:
        # 壊れた脚は、もう響かない。残った脚へ回る。4本とも壊せば、全身が無防備になる。
        rate = BittaranTuning.broken_rate if broken_leg_count() < 4 else BittaranTuning.open_rate
    elif BittaranTuning.on and broken_leg_count() >= 4 and not attacked_part.begins_with("leg_") and attacked_part != "head":
        rate = BittaranTuning.open_rate
    result["body_damage"] = maxi(1, roundi(float(result["body_damage"]) * rate))
    if BittaranTuning.on and bool(result.get("broken", false)) and attacked_part.begins_with("leg_"):
        result["body_damage"] = int(result["body_damage"]) + roundi(BittaranTuning.break_burst)
    if not attacked_part.is_empty() and parts.has(attacked_part):
        _set_wear_stage(attacked_part, BOSS_SURFACE_WEAR.stage_from_hp(
            float(parts[attacked_part]["integrity"]), float(parts[attacked_part]["max_integrity"])))
    return result

func _set_wear_stage(id: String, stage: int) -> void:
    if skin != null:
        skin.call("set_wear", id, stage)
    for record in fx_meshes.get(id, []):
        BOSS_SURFACE_WEAR.set_mesh(record.get("mesh") as MeshInstance3D, stage)

func set_body_wear(hp: float, maximum: float) -> void:
    _set_wear_stage("", BOSS_SURFACE_WEAR.stage_from_hp(hp, maximum))

func trigger_part_hit_fx(id: String, duration: float) -> void:
    id = _normalize_boss_part(id)
    if not fx_meshes.has(id):
        return
    if not id.is_empty():
        super.trigger_part_hit_fx(id, duration)
    fx_timers[id] = maxf(0.001, duration)
    fx_durations[id] = maxf(0.001, duration)

func _apply_boss_part_color(record: Dictionary, color: Color,
        emission_on: bool, glow: Color, strength: float) -> void:
    var material: Material = record["material"] as Material
    if material is ShaderMaterial:
        var styled: ShaderMaterial = material as ShaderMaterial
        styled.set_shader_parameter("source_tint", color)
        styled.set_shader_parameter("fx_emission",
            Vector3(glow.r, glow.g, glow.b) * (strength if emission_on else 0.0))
    elif material is StandardMaterial3D:
        var standard: StandardMaterial3D = material as StandardMaterial3D
        standard.albedo_color = color
        standard.emission_enabled = emission_on
        standard.emission = glow
        standard.emission_energy_multiplier = strength


func advance_part_hit_fx(delta: float) -> void:
    super.advance_part_hit_fx(delta)
    for id in fx_meshes:
        var remaining: float = maxf(0.0, float(fx_timers[id]) - maxf(0.0, delta))
        fx_timers[id] = remaining
        var power: float = remaining / maxf(float(fx_durations[id]), 0.001)
        if skin != null:
            skin.call("set_hit", id, power)
        var destroyed: bool = (not id.is_empty() and parts.has(id)
            and bool(parts[id]["broken"]))
        for record in fx_meshes[id]:
            var intact: Color = record["albedo"]
            var base: Color = intact.lerp(BROKEN_STEEL, 0.78) if destroyed else intact
            var tint: Color = base.lerp(HIT_COLOR, power * 0.8)
            var emission_on: bool = (destroyed or power > 0.0
                or bool(record["emission_on"]))
            var glow: Color = BROKEN_GLOW if destroyed else record["emission"]
            var glow_color: Color = glow.lerp(HIT_EMISSION, power)
            var energy: float = lerpf(
                0.18 if destroyed else float(record["energy"]), 0.52, power)
            if not open_leg_id.is_empty() and id == open_leg_id:
                # 盾にも機体にも当たらず床へ抜けた脚。装甲の合わせ目が開き、閉じるまで灯る。
                var open: float = sqrt(open_leg_power) * 0.5
                tint = tint.lerp(OPEN_LEG_GLOW, open * 0.30)
                glow_color = glow_color.lerp(OPEN_LEG_GLOW, open)
                energy = lerpf(energy, 0.55, open)
                emission_on = true
            _apply_boss_part_color(record, tint, emission_on, glow_color, energy)


func set_death_visual(power: float) -> void:
    # Preserve authored armor and shadows while switching to death tones.
    death_visual_power = clampf(power, 0.0, 1.0)
    if skin != null:
        skin.call("set_cold", death_visual_power)
    for id in fx_meshes:
        for record in fx_meshes[id]:
            var material: Material = record["material"] as Material
            var current: Color = record["albedo"]
            var old_glow: Color = record["emission"]
            var old_energy: float = float(record["energy"])
            if material is ShaderMaterial:
                var shader_mat: ShaderMaterial = material as ShaderMaterial
                var current_uniform: Variant = shader_mat.get_shader_parameter(
                    "source_tint")
                if current_uniform is Color:
                    current = current_uniform
            elif material is StandardMaterial3D:
                var native: StandardMaterial3D = material as StandardMaterial3D
                current = native.albedo_color
                old_glow = native.emission
                old_energy = native.emission_energy_multiplier
            var tint: Color = current.lerp(
                DEATH_STEEL, death_visual_power * 0.88)
            var glow: Color = old_glow.lerp(BROKEN_GLOW, death_visual_power)
            var strength: float = lerpf(old_energy, 0.24, death_visual_power)
            _apply_boss_part_color(record, tint,
                death_visual_power > 0.0 or bool(record["emission_on"]),
                glow, strength)

func reset_parts() -> void:
    down_lock_enabled = false
    head_support_leg_id = ""
    death_visual_power = 0.0
    if skin != null:
        skin.call("set_cold", 0.0)
    super.reset_parts()
    for id in fx_timers:
        fx_timers[id] = 0.0
        _set_wear_stage(id, 1)
    advance_part_hit_fx(0.0)
