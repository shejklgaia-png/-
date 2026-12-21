extends Node3D
## Direct node animation; authored axes +Z forward, +Y up, +X machine left.
const MODEL := "res://kite_gate/KITE.glb"
const CLIPS := ["Transform", "Glide", "Thrust", "Sweep_L", "Sweep_R", "Jump", "Rest"]
const FRAME_ANCHORS := ["Nose", "Edge_L", "Edge_R", "Tip_L", "Tip_R",
    "Forearm_L", "Forearm_R", "Foot_L", "Foot_R", "Chest"]
var model: Node3D
var joints := {}
var markers: Array[Node3D] = []
var _animation: AnimationPlayer
var _bind := {}
var _sampled_clip := ""
var _sampled_ratio := -1.0
var _sweep_from := {}

func load_model(anchor_height: float) -> bool:
    # The in-app update carries the raw GLB. Editor/native exports can
    # instead resolve its imported PackedScene through the normal remap.
    if ResourceLoader.exists(MODEL, "PackedScene"):
        var scene := ResourceLoader.load(MODEL, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null and FileAccess.file_exists(MODEL):
        var gltf := GLTFDocument.new()
        var state := GLTFState.new()
        var data := FileAccess.get_file_as_bytes(MODEL)
        if not data.is_empty() and gltf.append_from_buffer(data, MODEL.get_base_dir(), state) == OK:
            model = gltf.generate_scene(state) as Node3D
    if model == null:
        return false
    # Parent immediately to keep failures and exits owned by the same actor.
    name = "KiteAttitude"
    model.position.y = -anchor_height
    add_child(model)
    for node in model.find_children("*", "AnimationPlayer", true, false):
        _animation = node as AnimationPlayer
        break
    if _animation == null:
        return false
    for clip in CLIPS:
        if not _animation.has_animation(clip):
            push_error("KITE missing animation: " + clip)
            return false
    for key in ["Wing_L", "Wing_R", "Pelvis", "Chest"]:
        var joint := model.find_child(key, true, false) as Node3D
        if joint == null:
            push_error("KITE missing joint: " + key)
            return false
        joints[key] = joint
    for key in FRAME_ANCHORS:
        var point := model.find_child(key, true, false) as Node3D
        if point != null:
            markers.append(point)
    _animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    for node in model.find_children("*", "Node3D", true, false):
        if not node is MeshInstance3D:
            _bind[node] = (node as Node3D).transform
    return true

func sample(clip: String, pose: float, angles: Vector3, offset: Vector3,
        link: float = 1.0) -> void:
    if clip.is_empty():
        clip = "Transform"
    var ratio := clampf(pose, 0.0, 1.0)
    # Link the first authored follow-through straight into the opposite
    # windup. Both are planted and crouched. Avoid passing through idle.
    if link < 1.0 and _sweep_from.is_empty():
        for node: Node3D in _bind:
            _sweep_from[node] = node.transform
    if clip != _sampled_clip or not _sweep_from.is_empty():
        # Static channels can be omitted by the exporter. Restore the exact
        # imported basis for every joint, without resetting visibility.
        for node: Node3D in _bind:
            node.transform = _bind[node]
        if clip != _sampled_clip:
            _animation.play(clip, 0.0)
        _sampled_clip = clip
        _sampled_ratio = -1.0
    if ratio != _sampled_ratio:
        _animation.seek(_animation.current_animation_length * ratio, true)
        _sampled_ratio = ratio
    if link < 1.0:
        for node: Node3D in _sweep_from:
            var from_pose: Transform3D = _sweep_from[node]
            node.transform = from_pose.interpolate_with(node.transform, link)
    elif not _sweep_from.is_empty():
        _sweep_from.clear()
    rotation = angles
    position = offset
