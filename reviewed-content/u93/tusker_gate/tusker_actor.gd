extends Node3D
## 六輪牙獣の機体。関節ごとの剛体メッシュで、動作はGLBの中の17種。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢と車輪の回転だけを持つ。
const MODEL := "res://tusker_gate/TUSKER.glb"
const CLIPS := ["Idle", "TruckIn", "TruckOut", "Cannon", "Claw", "ClawGrab", "Tusk",
    "ChargeReady", "Charge", "ChargeEnd", "Roar", "Hit", "Down"]
## 車輪の回転が動作の中に入っているもの
const ROLLING := ["ChargeReady", "Charge", "ChargeEnd"]
const WHEEL_RADIUS := 1.05
const WHEEL_SIDE := 1.86
var model: Node3D
var joints := {}
var meshes: Array[MeshInstance3D] = []
var _names := {}
var _parts: Array[Node3D] = []
var _source_pose: Array[Transform3D] = []
var _player: AnimationPlayer
var _current := ""
var _blended := 0.0
var _roll := {"L": 0.0, "R": 0.0}


func load_model(anchor_height: float) -> bool:
    # PCKの更新では生のGLBが届く。取り込み済みの時だけ場面として読む。
    if FileAccess.file_exists(MODEL):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        if parser.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), MODEL.get_base_dir(), state) == OK:
            model = parser.generate_scene(state) as Node3D
    if model == null and ResourceLoader.exists(MODEL, "PackedScene"):
        var scene := ResourceLoader.load(MODEL, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null:
        return false
    name = "TuskerActor"
    add_child(model)
    model.position.y = -anchor_height
    for node in model.find_children("*", "", true, false):
        if node is AnimationPlayer:
            _player = node
        elif node is Node3D:
            joints[String(node.name)] = node
            if node is MeshInstance3D:
                meshes.append(node)
            else:
                _parts.append(node)
    if _player == null or meshes.is_empty():
        return false
    for clip in _player.get_animation_list():
        _names[String(clip).trim_suffix("-loop")] = clip
    for clip: String in CLIPS:
        if not _names.has(clip):
            push_error("TUSKER: model lacks the clip " + clip)
            return false
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    return true


func clip_length(clip: String) -> float:
    return _player.get_animation(_names[clip]).length


func apply_pose(clip: String, time: float, link: float) -> void:
    if _current != clip:
        _player.play(_names[clip], 0.0)
        _current = clip
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
    if clip not in ROLLING:
        for wheel in ["R", "M", "F"]:
            for side in ["L", "R"]:
                (joints["Wheel_" + wheel + side] as Node3D).quaternion = Quaternion(Vector3.RIGHT, _roll[side])
    if _source_pose.is_empty():
        return
    if link >= 1.0:
        _source_pose.clear()
        return
    var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
    _blended = maxf(_blended, link)
    for i in _parts.size():
        _source_pose[i] = _source_pose[i].interpolate_with(_parts[i].transform, share)
        _parts[i].transform = _source_pose[i]


## 見えている姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    _source_pose.resize(_parts.size())
    for i in _parts.size():
        _source_pose[i] = _parts[i].transform


## 進んだ距離と向きの変化から、左右の車輪を回す。
func roll_wheels(ahead: float, turn: float) -> void:
    _roll.L = fposmod(_roll.L + (ahead - turn * WHEEL_SIDE) / WHEEL_RADIUS, TAU)
    _roll.R = fposmod(_roll.R + (ahead + turn * WHEEL_SIDE) / WHEEL_RADIUS, TAU)


func point(joint: String, local: Vector3 = Vector3.ZERO) -> Vector3:
    return (joints[joint] as Node3D).global_transform * local
