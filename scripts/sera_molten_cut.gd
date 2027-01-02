extends Node3D
## A confirmed hit opens one track per cutting hand. Only the displayed edge
## can extend it. This component never calls combat, damage or hit-stop code.
const ORDER = preload("res://scripts/render_order_policy.gd")
const PAINT = preload("res://shaders/sera_molten_cut.gdshader")
const POOL := 8
const SEGMENTS := 48
const LIFE := 2.4
const RADIUS := 0.068
const SAMPLE_STEP := 0.085
const EDGE_STEPS := 5

var _pool: Array[Cut] = []
var _next := 0
var _previous := {}
var _previous_time := -1.0


class Cut extends MultiMeshInstance3D:
    var anchor: Node3D
    var bind_pose: Transform3D
    var was_visible := false
    var paint: ShaderMaterial
    var volume: AABB
    var normal: Vector3
    var depth: float
    var hand: String
    var edge_index: int
    var shift := Vector3.ZERO
    var blade := PackedVector3Array()
    var clip_time := 0.0
    var until := 0.0
    var growing := false
    var age := 0.0
    var born := 0.0
    var last := Vector3.INF
    var distance := 0.0
    var count := 0
    var tail_start := Vector3.ZERO
    var tail_time := 0.0
    var tail_distance := 0.0


func _ready() -> void:
    name = "MoltenCuts"
    set_meta("sera_no_view_edges", true)
    var unit := BoxMesh.new()
    unit.size = Vector3.ONE
    for i in POOL:
        var cut := Cut.new()
        cut.top_level = true
        cut.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
        cut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        cut.visible = false
        cut.paint = ShaderMaterial.new()
        cut.paint.shader = PAINT
        cut.paint.render_priority = ORDER.ENERGY_OUT_WAVE
        cut.paint.set_shader_parameter("lifetime", LIFE)
        cut.material_override = cut.paint
        cut.multimesh = MultiMesh.new()
        cut.multimesh.transform_format = MultiMesh.TRANSFORM_3D
        cut.multimesh.use_custom_data = true
        cut.multimesh.mesh = unit
        cut.multimesh.instance_count = SEGMENTS
        cut.multimesh.visible_instance_count = 0
        add_child(cut)
        _pool.append(cut)


func finish_swing() -> void:
    _previous.clear()
    _previous_time = -1.0
    for cut in _pool:
        cut.growing = false


func clear_marks() -> void:
    finish_swing()
    for cut in _pool:
        cut.visible = false
        cut.anchor = null


func _lines(rig: Node3D, hand: String) -> PackedVector3Array:
    if hand.is_empty():
        return rig.call("get_blade_world_segment")
    return rig.call("get_claw_tip_lines", hand)


## Keep a single pose for the frame crossing the hit. No pre-hit mark.
func remember(rig: Node3D, clock: float, paired: bool) -> void:
    _previous_time = clock
    if paired:
        _previous["R"] = _lines(rig, "R")
        _previous["L"] = _lines(rig, "L")
    else:
        _previous[""] = _lines(rig, "")


func begin(rig: Node3D, anchor: Node3D, box: AABB, source: Vector3,
        window: Vector2, side: String, middle: bool, thickness: float, contact: Vector3) -> void:
    if _pool.is_empty() or not is_instance_valid(anchor) or not anchor.is_inside_tree() or not box.has_volume():
        return
    var now := float(rig.call("get_clip_time"))
    var ids := get_viewport().get_node_or_null(
        "SeraIDOutlineLayer/SeraIDOutlineControl/SeraVisibleIDs") as SubViewport
    var mask := is_instance_valid(ids) and ids.render_target_update_mode != SubViewport.UPDATE_DISABLED
    var hands := ["R", "L"] if side == "RL" else ["R"] if side == "E" else [side]
    for hand: String in hands:
        var line := _lines(rig, hand)
        if line.size() < 2:
            continue
        # Claws use the middle finger. Never join another hand, sheath or pommel.
        var k := floori(line.size() / 4.0) * 2 if middle else 0
        if side == "E" and line.size() >= 4:
            var center := box.get_center()
            var head := Geometry3D.get_closest_point_to_segment(center, line[0], line[1])
            var tail := Geometry3D.get_closest_point_to_segment(center, line[2], line[3])
            if center.distance_squared_to(tail) < center.distance_squared_to(head):
                k = 2
        var prior: PackedVector3Array = _previous.get(hand, PackedVector3Array())
        var since := _previous_time
        if prior.size() != line.size() or since < 0.0 or since >= now:
            prior = line
            since = now
        var cut := _pool[_next]
        _next = (_next + 1) % POOL
        cut.anchor = anchor
        cut.was_visible = anchor.is_visible_in_tree()
        var origin := Transform3D(Basis.IDENTITY, box.get_center())
        cut.bind_pose = anchor.global_transform.orthonormalized().affine_inverse() * origin
        cut.global_transform = anchor.get_global_transform_interpolated().orthonormalized() * cut.bind_pose
        cut.volume = AABB(-box.size * 0.5, box.size)
        cut.custom_aabb = cut.volume.grow(0.25)
        var facing := (source - box.get_center()).slide(Vector3.UP)
        cut.normal = facing.normalized() if facing.length_squared() > 0.0001 else Vector3.BACK
        cut.depth = minf(1.55, box.size.dot(cut.normal.abs()) * 0.55 + 0.08)
        cut.hand = hand
        cut.edge_index = k
        cut.until = window.y
        cut.age = 0.0
        cut.born = 0.0
        cut.last = Vector3.INF
        cut.distance = 0.0
        cut.count = 0
        cut.growing = true
        cut.shift = Vector3.ZERO
        cut.visible = false
        cut.multimesh.visible_instance_count = 0
        cut.paint.set_shader_parameter("elapsed", 0.0)
        cut.paint.set_shader_parameter("stroke_length", 0.0)
        cut.paint.set_shader_parameter("mask_actors", mask)
        if mask:
            cut.paint.set_shader_parameter("visible_ids", ids.get_texture())
        var alpha := clampf((window.x - since) / maxf(0.000001, now - since), 0.0, 1.0)
        cut.blade = PackedVector3Array([prior[k].lerp(line[k], alpha) - origin.origin,
            prior[k + 1].lerp(line[k + 1], alpha) - origin.origin])
        cut.clip_time = lerpf(since, now, alpha)
        _sample(cut, line, now, thickness, true, contact)
        # If the whole contact was skipped in one frame, expose that measured
        # path during the first two stops. Live strokes have no playback delay.
        cut.paint.set_shader_parameter("fast_pass", not cut.growing and cut.distance > 0.12)
        cut.visible = cut.last.is_finite()


func advance(dt: float, rig: Node3D, striking: bool, thickness: float) -> void:
    for cut in _pool:
        if not cut.visible:
            continue
        cut.age += dt
        if cut.age - cut.born >= LIFE or not is_instance_valid(cut.anchor) \
                or not cut.anchor.is_inside_tree() or (cut.was_visible and not cut.anchor.is_visible_in_tree()):
            cut.visible = false
            cut.anchor = null
            continue
        # The source rig may be hidden behind a batched skin. Never parent
        # geometry to it or include the decal in the next contact volume.
        cut.global_transform = cut.anchor.get_global_transform_interpolated().orthonormalized() * cut.bind_pose
        cut.paint.set_shader_parameter("elapsed", cut.age)
        if not cut.growing:
            continue
        var clock := float(rig.call("get_clip_time"))
        if not striking or clock < cut.clip_time:
            cut.growing = false
        elif clock > cut.clip_time:
            _sample(cut, _lines(rig, cut.hand), clock, thickness, false)


func _sample(cut: Cut, line: PackedVector3Array, clock: float, thickness: float,
        first: bool, contact := Vector3.INF) -> void:
    var k := cut.edge_index
    if line.size() < k + 2:
        cut.growing = false
        return
    # Sample both objects at the same simulation time. Interpolate only the display.
    var inv := (cut.anchor.global_transform.orthonormalized() * cut.bind_pose).affine_inverse()
    var fraction := clampf((cut.until - cut.clip_time) / maxf(0.000001, clock - cut.clip_time), 0.0, 1.0)
    var a := cut.blade[0]
    var b := cut.blade[1]
    var c := a.lerp(inv * line[k] + cut.shift, fraction)
    var d := b.lerp(inv * line[k + 1] + cut.shift, fraction)
    var steps := clampi(ceili(maxf(a.distance_to(c), b.distance_to(d)) / SAMPLE_STEP), 1, 24)
    var bounds := cut.volume.grow(thickness)
    var start := cut.born
    var prev := 0.0
    for i in range(0 if first else 1, steps + 1):
        var f := float(i) / steps
        var p: Variant = bounds.intersects_segment(a.lerp(c, f), b.lerp(d, f))
        # Refine entry and exit within the sampled frame, including a complete
        # pass through a small part between two rendered poses.
        if (p != null) != cut.last.is_finite() and i > 0:
            var lo := prev
            var hi := f
            var edge: Vector3 = p if p != null else cut.last
            for j in EDGE_STEPS:
                var mid := (lo + hi) * 0.5
                var q: Variant = bounds.intersects_segment(a.lerp(c, mid), b.lerp(d, mid))
                if q != null:
                    edge = q
                if (q != null) == (p != null):
                    hi = mid
                else:
                    lo = mid
            _append(cut, edge, lerpf(start, cut.age, hi))
            if p == null:
                cut.growing = false
                return
        if p != null and (i == 0 or i == steps or not cut.last.is_finite()):
            _append(cut, p, cut.age if i == steps else start)
        prev = f
    if first and not cut.last.is_finite():
        # Distance-based combo and assist hits can be confirmed with a gap.
        # Carry the smallest initial offset with this edge only, never across hits.
        var point := inv * contact if contact.is_finite() else Vector3.ZERO
        var near := Geometry3D.get_closest_point_to_segment(point, c, d)
        if not contact.is_finite():
            point = near
        cut.shift = point.clamp(cut.volume.position, cut.volume.end) - near
        c += cut.shift
        d += cut.shift
        _append(cut, near + cut.shift, cut.age)
    cut.blade[0] = c
    cut.blade[1] = d
    cut.clip_time = clock
    if clock >= cut.until:
        cut.growing = false


## Extend to the near face even if the root of a long blade is inside
## the box. The depth/ID samples decide where the actual plate is.
func _front(cut: Cut, p: Vector3) -> float:
    var n := cut.normal
    var room := cut.volume.end - p * n.sign()
    var step_x := room.x / absf(n.x) if absf(n.x) > 0.0001 else INF
    var step_z := room.z / absf(n.z) if absf(n.z) > 0.0001 else INF
    return p.dot(n) + minf(step_x, step_z)


func _append(cut: Cut, hit: Vector3, at: float) -> void:
    var p := hit.clamp(cut.volume.position, cut.volume.end)
    var origin := cut.last if cut.last.is_finite() else p
    # Keep the final contact even on high-refresh devices. Extend the final
    # segment in place once the pool for this stroke fills.
    if cut.count >= SEGMENTS:
        origin = cut.tail_start
    var axis := (p - origin).slide(cut.normal)
    var span := axis.length()
    if span < 0.001 and cut.last.is_finite():
        return
    var x := axis / span if span >= 0.001 else Vector3.UP
    var y := cut.normal.cross(x)
    var middle := (p + origin) * 0.5
    var front := maxf(_front(cut, p), _front(cut, origin)) + 0.055
    var pos := middle.slide(cut.normal) + cut.normal * (front - 0.5 * cut.depth)
    var basis := Basis(x * (span + RADIUS * 2.0), y * (RADIUS * 2.0), cut.normal * cut.depth)
    var slot := mini(cut.count, SEGMENTS - 1)
    if cut.count >= SEGMENTS:
        cut.born = cut.tail_time
        cut.distance = cut.tail_distance
    elif cut.count == SEGMENTS - 1:
        cut.tail_start = origin
        cut.tail_time = cut.born
        cut.tail_distance = cut.distance
    cut.multimesh.set_instance_transform(slot, Transform3D(basis, pos))
    cut.multimesh.set_instance_custom_data(slot, Color(cut.born, at, cut.distance, span))
    cut.distance += span
    cut.last = p
    cut.born = at
    if span > 0.0:
        cut.count = mini(cut.count + 1, SEGMENTS)
    cut.multimesh.visible_instance_count = maxi(1, cut.count)
    cut.paint.set_shader_parameter("stroke_length", cut.distance)
