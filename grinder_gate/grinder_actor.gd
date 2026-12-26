extends Node3D
## グラインダーの機体。関節ごとの剛体メッシュで、動作はGLBの中の18種。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢と車輪の回転、レールの上の目、腰の旋回を持つ。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://grinder_gate/GRINDER.glb"
const CLIPS := ["Idle", "Drive", "Back", "SteerL", "SteerR", "TurnL", "TurnR", "SawSweep", "SawSlam", "DriftCut",
    "TwinCannon", "CannonSweep", "RamReady", "Ram", "RamEnd", "Intro", "Hit", "Down"]
const WHEELS := ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]
const WHEEL_RADIUS := 1.12
const WHEEL_SIDE := 1.484
## 目が止まっている所(レールの中央からの角度)と、レールの端
const EYE_REST := deg_to_rad(37.0)
const EYE_END := deg_to_rad(53.0)
const LENS_YAW := deg_to_rad(20.0)
const LENS_PITCH := deg_to_rad(16.0)
var model: Node3D
var joints := {}
var meshes: Array[MeshInstance3D] = []
## 腰を動作より余分に回す角度。戦闘側が決める
var twist := 0.0
## 目が見る所と、見る強さ。0なら動作の中の目の動きのまま
var gaze := Vector3.ZERO
var gaze_weight := 0.0
var _names := {}
var _parts: Array[Node3D] = []
var _source_pose: Array[Transform3D] = []
var _player: AnimationPlayer
var _current := ""
var _blended := 0.0
var _roll := {}
var _seen := {}
var _step := {}
var _paths := {}
var _twisted := 0.0
var _eye := 0.0
var _lens := Vector2.ZERO
var _rail := Quaternion.IDENTITY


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
    name = "GrinderActor"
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
            if not String(node.name) in WHEELS:
                _parts.append(node)
    if _player == null or meshes.is_empty():
        return false
    for clip in _player.get_animation_list():
        _names[String(clip).trim_suffix("-loop")] = clip
        # 時刻はこちらで回す。繰り返しのままだと、終わりの1コマが頭の姿勢と混ざって車輪が戻る
        _player.get_animation(clip).loop_mode = Animation.LOOP_NONE
    for clip: String in CLIPS:
        if not _names.has(clip):
            push_error("GRINDER: model lacks the clip " + clip)
            return false
    for wheel: String in WHEELS:
        _roll[wheel] = 0.0
        _step[wheel] = 0.0
    _rail = (joints["EyeRail"] as Node3D).quaternion
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    return true


func clip_length(clip: String) -> float:
    return _player.get_animation(_names[clip]).length


## 動作がその時刻までに機体を進める量。x 左、y 左回り、z 前。
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths.get(clip, PackedFloat32Array()), time)


## wrapped は、繰り返す動作が頭へ戻ったコマ。dt は目を動かす速さに使う。
func apply_pose(clip: String, time: float, link: float, wrapped: bool, dt: float) -> void:
    var changed := _current != clip
    if changed:
        _player.play(_names[clip], 0.0)
        _current = clip
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
    # 車輪は、見えている角度から続けて回す。動作の中の空転や急停止も、回った分だけ足す
    for wheel: String in WHEELS:
        var node: Node3D = joints[wheel]
        var now := 2.0 * atan2(node.quaternion.x, node.quaternion.w)
        if changed:
            _step[wheel] = 0.0
        elif not wrapped:
            _step[wheel] = angle_difference(_seen[wheel], now)
        _seen[wheel] = now
        _roll[wheel] = fposmod(_roll[wheel] + _step[wheel], TAU)
        node.quaternion = Quaternion(Vector3.RIGHT, _roll[wheel])
    if link >= 1.0:
        _source_pose.clear()
    elif not _source_pose.is_empty():
        var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
        _blended = maxf(_blended, link)
        for i in _parts.size():
            _source_pose[i] = _source_pose[i].interpolate_with(_parts[i].transform, share)
            _parts[i].transform = _source_pose[i]
    _twisted = twist
    var turret: Node3D = joints["Turret"]
    turret.quaternion = turret.quaternion * Quaternion(Vector3.UP, twist)
    _look(dt)


## 目はレールの上を走って相手を追い、レールで足りない分だけ瞳を向ける。
func _look(dt: float) -> void:
    var rail: Node3D = joints["EyeRail"]
    var ball: Node3D = joints["EyeBall"]
    var shown := (_rail.inverse() * rail.quaternion).normalized()
    var from := 2.0 * atan2(shown.y, shown.w) + EYE_REST
    if gaze_weight <= 0.0:
        _eye = from
        _lens = Vector2.ZERO
        return
    var to := _rail.inverse() * ((rail.get_parent() as Node3D).global_transform.affine_inverse() * gaze - rail.position)
    var bearing := atan2(to.x, to.z)
    # 真後ろに回られた時に端から端へ跳ばないよう、今いる側の端で待つ
    if absf(bearing) > PI * 0.75:
        bearing = EYE_END if _eye >= 0.0 else -EYE_END
    var goal := clampf(bearing, -EYE_END, EYE_END)
    _eye += clampf((goal - _eye) * (1.0 - exp(-dt * 11.0)), -dt * 5.5, dt * 5.5)
    var lens := Vector2(clampf(bearing - _eye, -LENS_YAW, LENS_YAW), clampf(atan2(-to.y, maxf(0.5, Vector2(to.x, to.z).length() - 1.4)), -LENS_PITCH, LENS_PITCH))
    _lens = _lens.lerp(lens, 1.0 - exp(-dt * 14.0))
    var out := Quaternion(Vector3.UP, EYE_REST)
    rail.quaternion = _rail * Quaternion(Vector3.UP, lerpf(from, _eye, gaze_weight) - EYE_REST)
    ball.quaternion = ball.quaternion.slerp(Quaternion(Vector3.UP, _lens.x) * out * Quaternion(Vector3.RIGHT, _lens.y) * out.inverse(), gaze_weight)


## 見えている姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    _source_pose.resize(_parts.size())
    for i in _parts.size():
        _source_pose[i] = _parts[i].transform
        if _parts[i] == joints["Turret"]:
            # 余分に回した分は、つないだ後に足し直す
            _source_pose[i].basis = _source_pose[i].basis * Basis(Vector3.UP, -_twisted)


## 動作の外で進んだ距離と向きの変化から、左右の車輪を回す。
func roll_wheels(ahead: float, turn: float) -> void:
    for wheel: String in WHEELS:
        var side := -WHEEL_SIDE if wheel.ends_with("L") else WHEEL_SIDE
        _roll[wheel] = fposmod(_roll[wheel] + (ahead + turn * side) / WHEEL_RADIUS, TAU)


func point(joint: String, local: Vector3 = Vector3.ZERO) -> Vector3:
    return (joints[joint] as Node3D).global_transform * local
