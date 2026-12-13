extends Node3D
## Visual-only R5. Attach directly below the +Z battle root, not under the
## legacy (-Z) rig. The parent owns world scale and heading; the GLB's floor
## is Y=0. A different stage level can be set with this node's position.y.
## No clock of its own: the presenter supplies elapsed seconds once per frame.
# Committed native scene generated from the approved GLB. The editor's
# local import cache is not distributed by GitSync and isn't a runtime prerequisite.
const SCENE: PackedScene = preload("res://models/bosses/bittaran_r5_runtime.scn")
const SOURCE_SHA256 := "8a621352eb2235f3ce4874df3b25ffcc079fc57cc7a88d88bb7ac99fe6fecea3"
# The trial changes the render mesh, not gameplay. Grounding and strike
# AABBs use the original R5 samples in the same animated joint spaces.
const STRIKE_REFERENCE := preload("res://models/bosses/bittaran_r5_strike_reference.res")
const LEG_SUFFIX := {"fl":"Front_L", "fr":"Front_R", "rl":"Rear_L", "rr":"Rear_R"}
const REPEATING := ["Idle", "Approach", "Turn", "Turn_R"]
const COVER_CLIP := "R5_CoverPreview"
const EYE_CLIP := "R2_EyeSweep"
var _model: Node3D
var _player: AnimationPlayer
var _markers: Dictionary = {}
var _rest: Dictionary = {}
var _points: Dictionary = {}
var _surface_owner: Dictionary = {}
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
    var stationary := clip == "Idle" or clip == "Wait"
    if not stationary and not _player.has_animation(clip):
        return false
    _clear_pose_bias()
    if clip != _clip:
        # Some importers discard constant tracks. The source Wait and Idle
        # are literal bind poses. Clear stale channels on any clip switch;
        # leave externally owned head and decorative cover layers untouched.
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
    _body.transform = _rest[_body]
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

func import_summary() -> Dictionary:
    if not _ready_for_pose:
        return {}
    return {"source_sha256": SOURCE_SHA256, "triangles": _triangles,
        "clips": _player.get_animation_list(), "pivots": _rest.size(),
        "forward": "+Z", "manual_pose": true}
