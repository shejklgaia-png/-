extends Node3D
## ラストエイプの機体。関節ごとの剛体メッシュで、動作はGLBの中の17種。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢と、歩きと足踏みの混ぜ合わせ、腰のひねり、相手を見張る首を持つ。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const Plant = preload("res://rustape_gate/rustape_plant.gd")
const MODEL := "res://rustape_gate/RUSTAPE.glb"
const CLIPS := ["Idle", "Walk", "Back", "Turn", "TurnR", "Attack_Punch", "Attack_Sweep", "Attack_Slam", "Attack_SlamL",
    "Attack_SlamR", "Attack_Leap", "Charge_Ready", "Charge", "Charge_End", "Intro", "Hit", "Defeat"]
## 首と頭で相手を追える角度と、追う速さ
const LOOK_YAW := deg_to_rad(40.0)
const LOOK_PITCH := deg_to_rad(14.0)
const LOOK_RATE := 1.7
var model: Node3D
var joints := {}
var meshes: Array[MeshInstance3D] = []
## 腰から上を、足を動かさずに回す角度。戦闘側が決める
var twist := 0.0
## 頭が見る所と、見る強さ。0なら動作の中の頭の動きのまま
var gaze := Vector3.ZERO
var gaze_weight := 0.0
## 床に着いたこぶしと足をその場に留めるか。制動で滑る間は、戦闘側が切る
var grip := false
var _plant := Plant.new()
var _names := {}
var _parts: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _source_pose: Array[Transform3D] = []
var _player: AnimationPlayer
var _blended := 0.0
var _paths := {}
var _twisted := 0.0
var _look := Vector2.ZERO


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
    name = "RustApeActor"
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
            _parts.append(node)
            _rest.append(node.transform)
    if _player == null or meshes.is_empty():
        return false
    for clip in _player.get_animation_list():
        _names[String(clip).trim_suffix("-loop")] = clip
        # 時刻はこちらで回す
        _player.get_animation(clip).loop_mode = Animation.LOOP_NONE
    for clip: String in CLIPS:
        if not _names.has(clip):
            push_error("RUST APE: model lacks the clip " + clip)
            return false
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    _plant.setup(model, joints)
    # この3つで、ひじは伸ばしきった所から曲げきった所まで通る
    for clip: String in ["Attack_SlamL", "Attack_SlamR", "Walk"]:
        for f in int(clip_length(clip) * 30.0):
            _seek(clip, f / 30.0)
            _plant.learn()
    _plant.sort()
    for i in _parts.size():
        _parts[i].transform = _rest[i]
    return true


func _seek(clip: String, time: float) -> void:
    _player.play(_names[clip], 0.0)
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)


func clip_length(clip: String) -> float:
    return _player.get_animation(_names[clip]).length


## 動作がその時刻までに機体を進める量。x 左、y 左回り、z 前。
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths.get(clip, PackedFloat32Array()), time)


## mix は [動作, 時刻, 重み] の列。歩きと足踏みは、手足の着く順がそろっているので、混ぜても足が滑らない。
func apply_pose(mix: Array, link: float, dt: float) -> void:
    var total := 0.0
    var blend: Array[Transform3D] = []
    var grounded := [0.0, 0.0, 0.0, 0.0]
    var walking := false
    for one: Array in mix:
        if one[2] <= 0.0:
            continue
        for i in _parts.size():
            _parts[i].transform = _rest[i]
        _seek(one[0], one[1])
        total += one[2]
        if grip:
            var down := _plant.touching()
            for i in grounded.size():
                grounded[i] += down[i] * one[2]
            walking = walking or one[0] in ["Walk", "Back", "Turn", "TurnR"] and one[2] > 0.3
        if blend.is_empty():
            blend.resize(_parts.size())
            for i in _parts.size():
                blend[i] = _parts[i].transform
        else:
            for i in _parts.size():
                blend[i] = blend[i].interpolate_with(_parts[i].transform, one[2] / total)
    if link >= 1.0:
        _source_pose.clear()
    elif not _source_pose.is_empty():
        var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
        _blended = maxf(_blended, link)
        for i in _parts.size():
            _source_pose[i] = _source_pose[i].interpolate_with(blend[i], share)
            blend[i] = _source_pose[i]
    for i in _parts.size():
        _parts[i].transform = blend[i]
    # ひねりは床と垂直な軸で回す。腰が前へ傾いていても、上体が横へ倒れない
    _twisted = twist
    var hips := (joints["Hips"] as Node3D).quaternion
    var waist: Node3D = joints["Waist"]
    waist.quaternion = hips.inverse() * Quaternion(Vector3.UP, twist) * hips * waist.quaternion
    for i in grounded.size():
        grounded[i] /= maxf(total, 0.0001)
    _plant.apply(grounded, link, grip, walking, dt)
    _watch(dt)


## 頭は、動作の中の向きに足して相手を追う。首と頭で半分ずつ回す。
func _watch(dt: float) -> void:
    var neck: Node3D = joints["Neck"]
    var head: Node3D = joints["Head"]
    var goal := Vector2.ZERO
    if gaze_weight > 0.0:
        var to := (neck.get_parent() as Node3D).global_transform.affine_inverse() * gaze - neck.position
        var yaw := atan2(to.x, to.z)
        # 真後ろに回られた時に端から端へ振らないよう、今いる側の端で待つ
        if absf(yaw) > PI * 0.75:
            yaw = LOOK_YAW if _look.x >= 0.0 else -LOOK_YAW
        var pitch := atan2(-to.y, maxf(1.0, Vector2(to.x, to.z).length()))
        goal = Vector2(clampf(yaw, -LOOK_YAW, LOOK_YAW), clampf(pitch * 0.4, -LOOK_PITCH, LOOK_PITCH)) * gaze_weight
    _look += ((goal - _look) * (1.0 - exp(-dt * 6.0))).limit_length(dt * LOOK_RATE)
    var half := Quaternion(Vector3.UP, _look.x * 0.5) * Quaternion(Vector3.RIGHT, _look.y * 0.5)
    neck.quaternion = half * neck.quaternion
    head.quaternion = half * head.quaternion


## 見えている姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    _plant.rebase()
    _source_pose.resize(_parts.size())
    var hips := (joints["Hips"] as Node3D).quaternion
    var half := Quaternion(Vector3.UP, _look.x * 0.5) * Quaternion(Vector3.RIGHT, _look.y * 0.5)
    for i in _parts.size():
        _source_pose[i] = _parts[i].transform
        # 後から足したひねりと首の向きは、つないだ後に足し直す
        if _parts[i] == joints["Waist"]:
            _source_pose[i].basis = Basis(hips.inverse() * Quaternion(Vector3.UP, -_twisted) * hips) * _source_pose[i].basis
        elif _parts[i] == joints["Neck"] or _parts[i] == joints["Head"]:
            _source_pose[i].basis = Basis(half.inverse()) * _source_pose[i].basis


func point(joint: String, local: Vector3 = Vector3.ZERO) -> Vector3:
    return (joints[joint] as Node3D).global_transform * local
