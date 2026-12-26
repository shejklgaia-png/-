extends Node3D
## 光輪の兎と菱刃の兎の機体。関節ごとの剛体メッシュで、動作はGLBの中の11種。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢と、走りと足踏みの混ぜ合わせ、相手を見る首、撃破で消える灯、離れて飛ぶ光輪を持つ。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://rabbit_gate/%s.glb"
const BASE_CLIPS := ["Idle", "Move", "Turn", "TurnR", "Back", "Hit", "Intro_Boot", "Defeat"]
## 首と頭で相手を追える角度と、追う速さ
const LOOK_YAW := deg_to_rad(36.0)
const LOOK_PITCH := deg_to_rad(16.0)
const LOOK_RATE := 1.9
## 技の途中で止められた時、離れた光輪が背中へ戻るまでの秒数
const RECALL := 0.55
const FALL := 16.0
## 光輪が床へ伏せた時の、中心の高さ
const LYING := 0.20
var model: Node3D
var joints := {}
var meshes: Array[MeshInstance3D] = []
## 頭が見る所と、見る強さ。0なら動作の中の頭の動きのまま
var gaze := Vector3.ZERO
var gaze_weight := 0.0
## 光輪投げの道筋を相手へ合わせる。x 前後の伸び、y 左回りの角度
var orbit := Vector2(1.0, 0.0)
var _names := {}
var _parts: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _source_pose: Array[Transform3D] = []
var _player: AnimationPlayer
var _blended := 0.0
var _paths := {}
var _look := Vector2.ZERO
var _lamps: Array[BaseMaterial3D] = []
var _tints := PackedColorArray()
var _halo: Node3D
var _halo_rest := Vector3.ZERO
## 離れた光輪。"" 付いている、"recall" 戻る途中、"drop" 落ちて床に残る
var _stray := ""
var _stray_at := Transform3D.IDENTITY
var _stray_speed := Vector3.ZERO
var _stray_age := 0.0
var _halo_was := Vector3.INF
var _halo_run := Vector3.ZERO


func load_model(file: String, clips: Array, anchor_height: float) -> bool:
    var path := MODEL % file
    # PCKの更新ではGLBのまま（縮めてあることもある）届く。
    if not FileAccess.file_exists(path):
        return false
    var parser := GLTFDocument.new()
    var state := GLTFState.new()
    if parser.append_from_buffer(GlbFile.bytes(path), path.get_base_dir(), state) != OK:
        return false
    # 振りの速い所が角ばらないよう、毎秒60コマで焼く。動かない関節の位置も残す(省くと、その関節が親の原点へ落ちる)
    model = parser.generate_scene(state, Travel.FPS, false, false) as Node3D
    if model == null:
        return false
    _paths = Travel.read(state)
    name = "RabbitActor"
    add_child(model)
    model.position.y = -anchor_height
    for node in model.find_children("*", "", true, false):
        if node is AnimationPlayer:
            _player = node
        elif node is Node3D:
            joints[String(node.name)] = node
            if node is MeshInstance3D:
                meshes.append(node)
                for i in node.mesh.get_surface_count():
                    var paint := node.mesh.surface_get_material(i) as BaseMaterial3D
                    if paint != null and paint.emission_enabled and not paint in _lamps:
                        _lamps.append(paint)
                        _tints.append(paint.albedo_color)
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
    for clip: String in BASE_CLIPS + clips:
        if not _names.has(clip):
            push_error("RABBIT: model %s lacks the clip %s" % [file, clip])
            return false
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    _halo = joints.get("Halo")
    if _halo != null:
        # まだ場面に入っていないので、部品の親子をたどって求める
        var up: Node3D = _halo
        while up != model:
            _halo_rest = up.transform * _halo_rest
            up = up.get_parent()
    return true


func clip_length(clip: String) -> float:
    return _player.get_animation(_names[clip]).length


## 動作がその時刻までに機体を進める量。x 左、y 左回り、z 前。
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths.get(clip, PackedFloat32Array()), time)


## mix は [動作, 時刻, 重み] の列。
func apply_pose(mix: Array, link: float, dt: float) -> void:
    var total := 0.0
    var blend: Array[Transform3D] = []
    for one: Array in mix:
        if one[2] <= 0.0:
            continue
        for i in _parts.size():
            _parts[i].transform = _rest[i]
        _player.play(_names[one[0]], 0.0)
        _player.seek(clampf(one[1], 0.0, clip_length(one[0]) - 0.0001), true, true)
        total += one[2]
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
    _watch(dt)
    if _halo != null:
        _place_halo(dt)


## 頭は、動作の中の向きに足して相手を追う。首と頭で半分ずつ回す。
func _watch(dt: float) -> void:
    var neck: Node3D = joints["Neck"]
    var head: Node3D = joints["Head"]
    var goal := Vector2.ZERO
    if gaze_weight > 0.0:
        var to := model.global_transform.affine_inverse() * gaze - model.global_transform.affine_inverse() * neck.global_position
        var yaw := atan2(to.x, to.z)
        # 真後ろに回られた時に端から端へ振らないよう、今いる側の端で待つ
        if absf(yaw) > PI * 0.75:
            yaw = LOOK_YAW if _look.x >= 0.0 else -LOOK_YAW
        var pitch := atan2(-to.y, maxf(1.0, Vector2(to.x, to.z).length()))
        goal = Vector2(clampf(yaw, -LOOK_YAW, LOOK_YAW), clampf(pitch * 0.4, -LOOK_PITCH, LOOK_PITCH)) * gaze_weight
    _look += ((goal - _look) * (1.0 - exp(-dt * 6.0))).limit_length(dt * LOOK_RATE)
    var half := _half_look()
    neck.quaternion = half * neck.quaternion
    head.quaternion = half * head.quaternion


func _half_look() -> Quaternion:
    return Quaternion(Vector3.UP, _look.x * 0.5) * Quaternion(Vector3.RIGHT, _look.y * 0.5)


## 見えている姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    _source_pose.resize(_parts.size())
    var back := Basis(_half_look().inverse())
    for i in _parts.size():
        _source_pose[i] = _parts[i].transform
        # 後から足した首の向きは、つないだ後に足し直す
        if _parts[i] == joints["Neck"] or _parts[i] == joints["Head"]:
            _source_pose[i].basis = back * _source_pose[i].basis


func point(joint: String, local: Vector3 = Vector3.ZERO) -> Vector3:
    return (joints[joint] as Node3D).global_transform * local


func whole(joint: String) -> Transform3D:
    return (joints[joint] as Node3D).global_transform


# --- 光輪 ----------------------------------------------------------------

## 背中からどれだけ離れているか。
func halo_away() -> float:
    if _halo == null:
        return 0.0
    var at := model.global_transform.affine_inverse() * _halo.global_position
    return Vector2(at.x - _halo_rest.x, at.z - _halo_rest.z).length()


## 飛んでいる光輪を、その場から背中へ戻す。
func recall_halo() -> void:
    if _halo != null and _stray.is_empty() and halo_away() > 1.2:
        _stray = "recall"
        _stray_at = _halo.global_transform
        _stray_age = 0.0


## 支えを失った光輪が、飛んでいた勢いのまま落ちて床に伏せる。
func drop_halo() -> void:
    if _halo != null and _stray != "drop" and halo_away() > 1.2:
        _stray = "drop"
        _stray_at = _halo.global_transform.orthonormalized()
        _stray_speed = _halo_run.limit_length(9.0)
        _stray_age = 0.0


func _place_halo(dt: float) -> void:
    match _stray:
        "":
            if orbit != Vector2(1.0, 0.0):
                # 動作の中の輪の道筋を、機体から見て前後に伸び縮みさせ、相手の方へ回す
                var at := model.global_transform.affine_inverse() * _halo.global_transform
                var ahead := at.origin.z - _halo_rest.z
                var turn := Basis(Vector3.UP, orbit.y * smoothstep(0.2, 3.0, Vector2(at.origin.x, ahead).length()))
                at.origin.z = _halo_rest.z + ahead * (orbit.x if ahead > 0.0 else 1.0)
                _halo.global_transform = model.global_transform * Transform3D(turn * at.basis, turn * at.origin)
        "recall":
            _stray_age += dt
            var u := smoothstep(0.0, RECALL, _stray_age)
            if u >= 1.0:
                _stray = ""
            else:
                var home := _halo.global_transform
                var at := _stray_at.orthonormalized().interpolate_with(home.orthonormalized(), u)
                at.origin += Vector3.UP * sin(u * PI) * 0.8
                _halo.global_transform = at
        "drop":
            _stray_age += dt
            _stray_speed += Vector3.DOWN * FALL * dt
            _stray_at.origin += _stray_speed * dt
            if _stray_at.origin.y < LYING:
                _stray_at.origin.y = LYING
                _stray_speed = Vector3(_stray_speed.x * exp(-dt * 5.0), -_stray_speed.y * 0.22 if _stray_speed.y < -1.0 else 0.0, _stray_speed.z * exp(-dt * 5.0))
            # 輪の軸(部品のZ)を、近い方の鉛直へ寝かせる
            var axis := _stray_at.basis.z
            var down := Vector3.UP if axis.y >= 0.0 else Vector3.DOWN
            var lean := axis.angle_to(down)
            if lean > 0.001:
                _stray_at.basis = Basis(axis.cross(down).normalized(), minf(lean, dt * 3.2)) * _stray_at.basis
            _halo.global_transform = _stray_at
    if dt > 0.0:
        var now := _halo.global_position
        if _halo_was.is_finite():
            _halo_run = (now - _halo_was) / dt
        _halo_was = now


## 目と動力の灯の明るさ。撃破で消えていく。
func light(power: float) -> void:
    for i in _lamps.size():
        _lamps[i].emission_energy_multiplier = power
        _lamps[i].albedo_color = Color(_tints[i] * lerpf(0.22, 1.0, power), 1.0)
