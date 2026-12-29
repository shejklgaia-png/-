extends Node3D
## Visual-only model (R6 since v731; the joints, clips and contact points of R5
## are unchanged, so the script keeps its name). Attach directly below the +Z battle root, not under the
## legacy (-Z) rig. The parent owns world scale and heading; the GLB's floor
## is Y=0. A different stage level can be set with this node's position.y.
## No clock of its own: the presenter supplies elapsed seconds once per frame.
# Committed native scene generated from the approved GLB. The editor's
# local import cache is not distributed by GitSync and isn't a runtime prerequisite.
const SCENE: PackedScene = preload("res://models/bosses/bittaran_r6_runtime.scn")
const Weld := preload("res://scripts/sera_part_weld.gd")
const SOURCE_SHA256 := "5ad0e68822c9fbf572be180d90ed3d31ee01a3812da8a7060995d25e6ba3f3de"
# The trial changes the render mesh, not gameplay. Grounding and strike
# AABBs use the original R5 samples in the same animated joint spaces.
const STRIKE_REFERENCE := preload("res://models/bosses/bittaran_r5_strike_reference.res")
const LEG_SUFFIX := {"fl":"Front_L", "fr":"Front_R", "rl":"Rear_L", "rr":"Rear_R"}
const REPEATING := ["Idle", "Approach", "Turn", "Turn_R"]
const COVER_CLIP := "R5_CoverPreview"
const EYE_CLIP := "R2_EyeSweep"
# SERA is a capsule 2 m tall: axis 0.29..1.71 m, radius 0.29 m.
const PLAYER_LOW := 0.29
const PLAYER_HIGH := 1.71
const PLAYER_RADIUS := 0.29
# Steel around the two lower links, and the sole block, in model metres.
const LINK_RADIUS := {"shin_": 0.27, "hock_": 0.23}
const SOLE_LOW := Vector3(-0.51, -0.32, -0.52)
const SOLE_HIGH := Vector3(0.51, -0.085, 0.52)
var _model: Node3D
var _player: AnimationPlayer
var _markers: Dictionary = {}
var _rest: Dictionary = {}
var _points: Dictionary = {}
var _surface_owner: Dictionary = {}
# Eye, muzzle and marker lamps: [mesh, surface, authored material, own copy].
var _lamps: Array = []
var _power := 1.0
var _bounds_at: Dictionary = {}
var _bounds: Dictionary = {}
var _body: Node3D
var _base_body: Transform3D
var _biased_limb: Node3D
var _base_limb: Transform3D
var _biased := false
var _cover_rest := Vector3.ZERO
var _cover_open := Vector3.ZERO
var _cover_weight := 0.0
var _clip := ""
var _triangles := 0
var _ready_for_pose := false
var load_stage: String = "SCENE"
## Cannon attitude of the current clip, in hull space. The motor uses it
## whenever it is not aiming: level on the move, hanging when the hull is down.
var gun_pose := Transform3D.IDENTITY

func _ready() -> void:
    setup()

func setup() -> bool:
    if _ready_for_pose:
        return true
    if _model != null:
        return false
    _model = SCENE.instantiate() as Node3D
    if _model == null:
        return false
    _model.name = "R5Model"
    add_child(_model)
    _player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
    if _player == null:
        var players := _model.find_children("*", "AnimationPlayer", true, false)
        if not players.is_empty():
            _player = players[0] as AnimationPlayer
    if _player == null:
        load_stage = "ANIM"
        push_error("R5 visual: missing imported animation player")
        return false
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    _player.stop()
    # The ink pass reads the drawn pose only at nodes that ask for interpolation
    # themselves. Without this the line runs ahead of a fast leg.
    for node in _model.find_children("*", "Node3D", true, false):
        if not node is MeshInstance3D:
            (node as Node3D).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    for label in ["Body", "Head", "EyePivot", "Dorsal", "R5_Cover"]:
        if not _bind(label):
            return false
    _body = marker("Body")
    _markers["body"] = _body
    _markers["head"] = marker("Head")
    _markers["eye"] = marker("EyePivot")
    _markers["dorsal"] = marker("Dorsal")
    _markers["cover"] = marker("R5_Cover")
    for id in LEG_SUFFIX:
        var code := str(id)
        var side := str(LEG_SUFFIX[id])
        var suffix := side.right(2)
        var prefix := side.left(side.length() - 2)
        var links := ["Leg", "LowerLeg", "Hock", "Foot"]
        var keys := ["hip_", "shin_", "hock_", "foot_"]
        for i in range(links.size()):
            var raw := prefix + str(links[i]) + suffix
            if not _bind(raw):
                return false
            _markers[str(keys[i]) + code] = marker(raw)
        _markers["leg_" + code] = marker("shin_" + code)
        var foot := marker("foot_" + code)
        var toe := Marker3D.new()
        toe.name = "R5Toe_" + code
        # Centre of the two true leading-edge vertices, in plantar space.
        toe.position = Vector3(-0.25727495 if code.ends_with("l") else 0.25727495,
            -0.21901999, 0.42054561 if code.begins_with("f") else -0.42054561)
        foot.add_child(toe)
        _markers["toe_" + code] = toe
        _surface_owner[toe] = foot
    _cover_rest = marker("cover").position
    _cover_open = _cover_rest
    if _player.has_animation(COVER_CLIP):
        var cover := _player.get_animation(COVER_CLIP)
        for track in range(cover.get_track_count()):
            if (cover.track_get_type(track) == Animation.TYPE_POSITION_3D
                    and str(cover.track_get_path(track)).ends_with("/R5_Cover")):
                _cover_open = cover.position_track_interpolate(track, cover.length * 0.5)
                break
    _add_telescopes()
    _ready_for_pose = true
    load_stage = "OK"
    _base_body = _body.transform
    return true

func _bind(label: String) -> bool:
    var joint := _model.find_child(label, true, false) as Node3D
    if joint == null:
        load_stage = label
        push_error("R5 visual: missing marker " + label)
        return false
    _markers[label] = joint
    _rest[joint] = joint.transform
    # No descendant search: a knee box must not absorb the hock or the foot.
    # Read vertex arrays only at attachment. Positions in this asset are
    # rigid. Using the actual samples avoids oversized rotated-box corners.
    var distinct := {}
    for child in joint.get_children():
        var part := child as MeshInstance3D
        if part == null or part.mesh == null:
            continue
        for surface in range(part.mesh.get_surface_count()):
            var arrays := part.mesh.surface_get_arrays(surface)
            var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var indexed: Variant = arrays[Mesh.ARRAY_INDEX]
            var count: int = verts.size() if indexed == null else indexed.size()
            _triangles += floori(count / 3.0)
            for v in verts:
                distinct[part.transform * v] = true
    var strike_points: Dictionary = STRIKE_REFERENCE.get_meta("points")
    _points[joint] = (strike_points[label] if strike_points.has(label)
        else PackedVector3Array(distinct.keys()))
    return true

func marker(label: String) -> Node3D:
    return _markers.get(label) as Node3D

func rest_rotation(label: String) -> Quaternion:
    var joint := marker(label)
    return (_rest[joint] as Transform3D).basis.get_rotation_quaternion() if _rest.has(joint) else Quaternion.IDENTITY

## 脚の伸縮。すねと足首側の2か所で、受け口から先が入れ子の筒ごと軸に沿って出る。
const TELESCOPE: PackedScene = preload("res://models/bosses/bittaran_r6_telescope.scn")
const SOCKETS := {"shin_": ["Shin", "hock_", "HockSocket"], "hock_": ["Hock", "foot_", "AnkleSocket"]}
var _telescopes := {}


func _add_telescopes() -> void:
    var skins := {}
    for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
        for surface in part.mesh.get_surface_count():
            var skin := part.mesh.surface_get_material(surface)
            if skin != null:
                skins[skin.resource_name] = skin
    var kit := TELESCOPE.instantiate()
    for part: MeshInstance3D in kit.get_children():
        var mesh := part.mesh as ArrayMesh
        for surface in mesh.get_surface_count():
            mesh.surface_set_material(surface, skins.get(mesh.surface_get_name(surface)))
    for code in LEG_SUFFIX:
        _telescopes[code] = []
        for key in SOCKETS:
            var joint := marker(str(key) + str(code))
            var next := marker(str(SOCKETS[key][1]) + str(code))
            var rest: Vector3 = (_rest[next] as Transform3D).origin
            var holder := Node3D.new()
            holder.name = "Telescope"
            holder.basis = Basis(Quaternion(Vector3.UP, rest.normalized()))
            holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
            holder.visible = false
            joint.add_child(holder)
            var link := {"next": next, "rest": rest, "axis": rest.normalized(), "holder": holder, "out": 0.0, "socket": []}
            for stage in ["Gland", "StageA", "StageB"]:
                var tube := kit.get_node(str(SOCKETS[key][0]) + "_" + stage).duplicate() as MeshInstance3D
                tube.name = str(joint.name) + "__Telescope" + stage
                tube.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
                holder.add_child(tube)
                link[stage] = tube
            for child in joint.get_children():
                if child is MeshInstance3D and str(child.name).contains(str(SOCKETS[key][2])):
                    child.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
                    link["socket"].append([child, (child as Node3D).position])
            _telescopes[code].append(link)
    kit.free()


## 伸びていない骨組みへ戻す。筒と受け口の見た目は stretch_leg が動かす。
func rest_leg(code: String) -> void:
    for link in _telescopes[code]:
        (link["next"] as Node3D).position = link["rest"]


## 脚1本の伸びの合計（世界のm）。2か所が半分ずつ受け持つ。
func stretch_leg(code: String, metres: float) -> void:
    var each: float = maxf(metres, 0.0) * 0.5 / maxf(_body.global_basis.get_scale().y, 0.001)
    if each < 0.002:
        each = 0.0
    for link in _telescopes[code]:
        var axis: Vector3 = link["axis"]
        (link["next"] as Node3D).position = (link["rest"] as Vector3) + axis * each
        if link["out"] == each:
            continue
        var appears: bool = link["out"] == 0.0
        link["out"] = each
        for socket in link["socket"]:
            (socket[0] as Node3D).position = (socket[1] as Vector3) + axis * each
        (link["StageA"] as Node3D).position = Vector3.UP * each * 0.5
        (link["StageB"] as Node3D).position = Vector3.UP * each
        var holder: Node3D = link["holder"]
        holder.visible = each > 0.0
        if appears:
            holder.reset_physics_interpolation()


## 速い振りが1コマで相手を飛び越えないよう、前のコマの脚の位置を覚えておく。
var _trail := {}
func note_leg(code: String) -> void:
    var now: Array = [marker("shin_" + code).global_position, marker("hock_" + code).global_position,
        marker("foot_" + code).global_transform]
    var was: Dictionary = _trail.get(code, {})
    var frame: int = Engine.get_physics_frames()
    _trail[code] = {"now": now, "at": frame, "was": was["now"] if not was.is_empty() and int(was["at"]) == frame - 1 else now}


## Does the lower leg of this corner touch a person standing here? Links are
## measured as the round bars they are, the sole as its own turned block.
func touches(code: String, standing: Vector3, sole_only: bool = false, swept: bool = false) -> bool:
    if not _ready_for_pose or not is_inside_tree():
        return false
    var now: Array = [marker("shin_" + code).global_position, marker("hock_" + code).global_position,
        marker("foot_" + code).global_transform]
    var was: Array = now
    var parts: int = 1
    if swept and _trail.has(code):
        was = _trail[code]["was"]
        var gone: float = maxf((was[1] as Vector3).distance_to(now[1]), (was[2] as Transform3D).origin.distance_to((now[2] as Transform3D).origin))
        parts = clampi(ceili(gone / 0.3), 1, 24)
    for i in range(1, parts + 1):
        var u: float = float(i) / parts
        if _touches_at((was[0] as Vector3).lerp(now[0], u), (was[1] as Vector3).lerp(now[1], u),
                (was[2] as Transform3D).interpolate_with(now[2], u) if u < 1.0 else now[2], standing, sole_only):
            return true
    return false


func _touches_at(knee: Vector3, hock: Vector3, foot: Transform3D, standing: Vector3, sole_only: bool) -> bool:
    var low := standing + Vector3.UP * PLAYER_LOW
    var high := standing + Vector3.UP * PLAYER_HIGH
    var tall: float = _body.global_basis.get_scale().y
    if not sole_only:
        for link in [["shin_", knee, hock], ["hock_", hock, foot.origin]]:
            var near := Geometry3D.get_closest_points_between_segments(
                link[1], link[2], low, high)
            if near[0].distance_to(near[1]) <= PLAYER_RADIUS + float(LINK_RADIUS[link[0]]) * tall:
                return true
    var back := foot.affine_inverse()
    for i in 9:
        var p := back * low.lerp(high, i / 8.0)
        if p.distance_to(p.clamp(SOLE_LOW, SOLE_HIGH)) * tall <= PLAYER_RADIUS:
            return true
    return false

func clip_length(clip: String) -> float:
    if not _ready_for_pose or not _player.has_animation(clip):
        return 0.0
    return _player.get_animation(clip).length

func _clear_pose_bias() -> void:
    if _biased:
        _body.transform = _base_body
        if _biased_limb != null:
            _biased_limb.transform = _base_limb
        _biased_limb = null
        _biased = false

func show_pose(clip: String, time_sec: float) -> bool:
    if not _ready_for_pose or not is_finite(time_sec):
        return false
    var stationary := clip == "Wait"
    if not stationary and not _player.has_animation(clip):
        return false
    _clear_pose_bias()
    if clip != _clip:
        # Some importers discard constant tracks. The source Wait is the
        # literal bind pose. Clear stale channels on any clip switch;
        # leave the decorative cover layer untouched.
        if _clip == EYE_CLIP:
            marker("eye").transform = _rest[marker("eye")]
        if _clip == COVER_CLIP:
            marker("cover").position = _cover_rest
        if stationary or clip == COVER_CLIP or clip == EYE_CLIP:
            _player.stop(true)
            _body.transform = _rest[_body]
            for code in LEG_SUFFIX:
                for tag in ["hip_", "shin_", "hock_", "foot_"]:
                    var joint := marker(str(tag) + str(code))
                    joint.transform = _rest[joint]
        if not stationary:
            _player.play(clip, 0.0)
        _clip = clip
    # Restore bind locals before an absolute sample. Any unkeyed support
    # bone must not inherit the previous world-plant correction.
    for label in ["body", "head", "dorsal"]:
        marker(label).transform = _rest[marker(label)]
    for code in LEG_SUFFIX:
        for tag in ["hip_", "shin_", "hock_", "foot_"]:
            var joint := marker(str(tag) + str(code))
            joint.transform = _rest[joint]
    if not stationary:
        var seconds := maxf(0.0, time_sec)
        var duration := _player.current_animation_length
        if clip in REPEATING and duration > 0.0:
            seconds = fposmod(seconds, duration)
        else:
            seconds = minf(seconds, duration)
        _player.seek(seconds, true, true)
    # Godot imports the neutral cover translation on every leg clip, even
    # when the source GLB omitted it. Keep this cosmetic layer independent.
    if clip != COVER_CLIP:
        set_cover_preview(_cover_weight)
    _base_body = _body.transform
    return true

func set_pose_from_reference(rig: Node) -> bool:
    # Reuse only clock and motion identity, never the old joint transforms.
    if rig == null:
        return false
    return show_pose(str(rig.get("current_clip")), float(rig.get("elapsed")))

func set_aim(leg_id: String, body_yaw: float, shoulder_yaw: float, body_shift_world: Vector3) -> void:
    # Additive character torso and shoulder pose. Angles in radians, shift
    # in world units. Re-applying in the same frame never compounds the pose.
    if not _ready_for_pose or not is_inside_tree():
        return
    _clear_pose_bias()
    _body.transform = Transform3D(Basis(Vector3.UP, body_yaw) * _base_body.basis,
        _base_body.origin + _body.get_parent_node_3d().global_basis.inverse() * body_shift_world)
    _biased = true
    var code := leg_id.trim_prefix("leg_")
    if not LEG_SUFFIX.has(code) or is_zero_approx(shoulder_yaw):
        return
    _biased_limb = marker("hip_" + code)
    _base_limb = _biased_limb.transform
    var axis := (_body.global_basis.inverse() * Vector3.UP).normalized()
    _biased_limb.basis = Basis(axis, shoulder_yaw) * _base_limb.basis

func set_cover_preview(weight: float) -> void:
    # Independent decorative channel, not a second play() on the leg player.
    if _ready_for_pose:
        _cover_weight = clampf(weight, 0.0, 1.0)
        marker("cover").position = _cover_rest.lerp(_cover_open, _cover_weight)

func render_world_box(label: String) -> AABB:
    var joint := marker(label)
    if joint == null or not joint.is_inside_tree():
        return AABB()
    joint = _surface_owner.get(joint, joint) as Node3D
    # A world-transform cache also invalidates on direct marker adjustment,
    # parent movement and set_aim, independent of the order of battle hooks.
    var pose := joint.global_transform
    if _bounds_at.has(joint) and _bounds_at[joint] == pose:
        return _bounds[joint]
    var local: PackedVector3Array = _points[joint]
    if local.is_empty():
        return AABB()
    var world: PackedVector3Array = pose * local
    var box := AABB(world[0], Vector3.ZERO)
    for p in world:
        box = box.expand(p)
    _bounds[joint] = box
    _bounds_at[joint] = pose
    return box

## 空を切って開いた脚の灯り。床には何も描かない。0で消える。
var _open_leg := ""
var _open_skin: StandardMaterial3D
func set_open_leg(code: String, power: float) -> void:
    if code != _open_leg:
        _paint_leg(_open_leg, null)
        _open_leg = code
        if _open_skin == null:
            _open_skin = StandardMaterial3D.new()
            _open_skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            _open_skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            _open_skin.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
        _paint_leg(code, _open_skin)
    if code != "":
        _open_skin.albedo_color = Color(1.0, 0.52, 0.10, clampf(power, 0.0, 1.0) * 0.52)

func _paint_leg(code: String, skin: Material) -> void:
    if code == "": return
    for key in ["shin_", "hock_", "foot_"]:
        for child in marker(key + code).get_children():
            if child is MeshInstance3D:
                var whole := Weld.drawn_for(child)
                (whole if whole != null else child as MeshInstance3D).material_overlay = skin
    for link in _telescopes[code]:
        for stage in ["Gland", "StageA", "StageB"]:
            (link[stage] as MeshInstance3D).material_overlay = skin

## 灯の消えた脚（"fl" など）。壊れた見た目(bittaran_leg_wreck.gd)が受け持つ間、下は触らない。
var dark_legs := {}

## 1 = running, 0 = the eye and every lamp are out. Only the defeat uses it.
func set_power(power: float) -> void:
    power = clampf(power, 0.0, 6.0)
    if is_equal_approx(power, _power):
        return
    _power = power
    gather_lamps()
    for lamp in _lamps:
        var part := lamp[0] as MeshInstance3D
        if dark_legs.has(lamp[4]):
            continue
        var lit := lamp[2] as StandardMaterial3D
        if is_equal_approx(power, 1.0):
            part.set_surface_override_material(lamp[1], null)
            continue
        var own := lamp[3] as StandardMaterial3D
        own.albedo_color = Color(0.13, 0.14, 0.16).lerp(lit.albedo_color, minf(power, 1.0)) if power <= 1.0 else lit.albedo_color.lerp(Color.WHITE, minf((power - 1.0) * 0.2, 0.8))
        own.emission_energy_multiplier = lit.emission_energy_multiplier * power
        part.set_surface_override_material(lamp[1], own)


func gather_lamps() -> void:
    if _lamps.is_empty():
        _find_lamps(_model)


func _find_lamps(node: Node) -> void:
    var part := node as MeshInstance3D
    if part != null and part.mesh != null:
        for surface in range(part.mesh.get_surface_count()):
            var lit := part.get_active_material(surface) as StandardMaterial3D
            if lit != null and lit.emission_enabled:
                _lamps.append([part, surface, lit, lit.duplicate(), _leg_of(part)])
    for child in node.get_children():
        _find_lamps(child)


func _leg_of(part: Node) -> String:
    for code in LEG_SUFFIX:
        if marker("hip_" + code).is_ancestor_of(part):
            return code
    return ""


func import_summary() -> Dictionary:
    if not _ready_for_pose:
        return {}
    return {"source_sha256": SOURCE_SHA256, "triangles": _triangles,
        "clips": _player.get_animation_list(), "pivots": _rest.size(),
        "forward": "+Z", "manual_pose": true}
