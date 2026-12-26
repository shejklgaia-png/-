extends Node3D
## 六輪牙獣の機体。関節ごとの剛体メッシュで、動作はGLBの中の21種。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢と車輪の回転、動作が決める移動の道筋を持つ。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://tusker_gate/TUSKER.glb"
const CLIPS := ["Idle", "TurnL", "TurnR", "Creep", "TruckIn", "TruckOut", "Cannon", "Claw", "ClawGrab", "ClawGrab_Miss",
    "Tusk", "ChargeReady", "Charge", "ChargeEnd", "Roar", "Hit", "Down"]
## 車輪の空転や急停止が動作の中に入っているもの。それまでに回った角度に足して見せる
const ROLLING := ["ChargeReady", "Charge", "ChargeEnd"]
const WHEEL_RADIUS := 1.04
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
var _paths := {}


func load_model(anchor_height: float) -> bool:
    # PCKの更新ではGLBのまま（縮めてあることもある）届く。取り込み済みの時だけ場面として読む。
    if FileAccess.file_exists(MODEL):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        if parser.append_from_buffer(GlbFile.bytes(MODEL), MODEL.get_base_dir(), state) == OK:
            # 振りの速い所が角ばらないよう、毎秒60コマで焼く
            model = parser.generate_scene(state, Travel.FPS) as Node3D
            _paths = Travel.read(state)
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
                continue
            # 枠線は、描画の補間を明示した節ごとに位置を読む。関節にも指定しないと、速い振りで線だけが先へずれる
            node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
            if not String(node.name).begins_with("Wheel_"):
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


## 動作がその時刻までに機体を進める量。x 左、y 左回り、z 前。
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths.get(clip, PackedFloat32Array()), time)


func apply_pose(clip: String, time: float, link: float) -> void:
    if _current != clip:
        # 車輪は、見えている角度から続けて回す
        if _current in ROLLING:
            for side: String in _roll:
                _roll[side] = _wheel_angle(joints["Wheel_M" + side])
        _player.play(_names[clip], 0.0)
        _current = clip
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
    for wheel in ["R", "M", "F"]:
        for side: String in _roll:
            var node: Node3D = joints["Wheel_" + wheel + side]
            node.quaternion = Quaternion(Vector3.RIGHT, float(_roll[side]) + (_wheel_angle(node) if clip in ROLLING else 0.0))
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


static func _wheel_angle(wheel: Node3D) -> float:
    return 2.0 * atan2(wheel.quaternion.x, wheel.quaternion.w)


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
