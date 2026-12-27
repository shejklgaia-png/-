extends Node3D
## 半人半馬の騎士アリエスの機体。関節ごとの剛体メッシュで、動作はGLBの中にある。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢と、歩きと足踏みの混ぜ合わせ、相手へひねる腰と首、撃破で消える灯を持つ。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const Tread = preload("res://aries_gate/aries_tread.gd")
const MODEL := "res://aries_gate/ARIES.glb"
const BASE_CLIPS := ["Idle", "Walk", "Back", "TurnL", "TurnR", "Hit", "Intro", "Down"]
## 動作の上へ足す向きの分け方 [関節, 腰のひねりの分, 顔の向きの分]
const BENDS := [["Waist", 0.55, 0.0], ["Abdomen", 0.45, 0.0], ["Neck", 0.0, 0.4], ["Head", 0.0, 0.6]]
var model: Node3D
var joints := {}
var meshes: Array[MeshInstance3D] = []
## 動作の上へ足す、腰から上のひねり(左回り)と、顔の向き(x 左回り、y 下向き)
var twist := 0.0
var look := Vector2.ZERO
## 着いた蹄を床に留める係と、前に姿勢を反映してから進んだ秒数
var tread := Tread.new()
var elapsed := 0.0
var _names := {}
var _parts: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _source_pose: Array[Transform3D] = []
var _source_hoofs: Array[Transform3D] = []
var _player: AnimationPlayer
var _blended := 0.0
var _paths := {}
var _lamps: Array[BaseMaterial3D] = []
var _tints := PackedColorArray()
## ひねりと顔の向きを足す前の姿勢
var _bare: Array[Basis] = []


func load_model(clips: Array, anchor_height: float) -> bool:
    # PCKの更新ではGLBのまま（縮めてあることもある）届く。
    if not FileAccess.file_exists(MODEL):
        return false
    var parser := GLTFDocument.new()
    var state := GLTFState.new()
    if parser.append_from_buffer(GlbFile.bytes(MODEL), MODEL.get_base_dir(), state) != OK:
        return false
    # 振りの速い所が角ばらないよう、毎秒60コマで焼く。動かない関節の位置も残す(省くと、その関節が親の原点へ落ちる)
    model = parser.generate_scene(state, Travel.FPS, false, false) as Node3D
    if model == null:
        return false
    _paths = Travel.read(state)
    name = "AriesActor"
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
            push_error("ARIES: the model lacks the clip " + clip)
            return false
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    for row: Array in BENDS:
        if not joints.has(row[0]):
            push_error("ARIES: the model lacks the joint " + String(row[0]))
            return false
    return tread.setup(model, joints)


func clip_length(clip: String) -> float:
    return _player.get_animation(_names[clip]).length


## 動作がその時刻までに機体を進める量。x 左、y 左回り、z 前。
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths.get(clip, PackedFloat32Array()), time)


## mix は [動作, 時刻, 重み] の列。
func apply_pose(mix: Array, link: float) -> void:
    var total := 0.0
    var blend: Array[Transform3D] = []
    var hoofs: Array[Transform3D] = []
    for one: Array in mix:
        if one[2] <= 0.0:
            continue
        for i in _parts.size():
            _parts[i].transform = _rest[i]
        _player.play(_names[one[0]], 0.0)
        _player.seek(clampf(one[1], 0.0, clip_length(one[0]) - 0.0001), true, true)
        total += one[2]
        var step := tread.hoofs()
        if blend.is_empty():
            blend.resize(_parts.size())
            for i in _parts.size():
                blend[i] = _parts[i].transform
            hoofs = step
        else:
            for i in _parts.size():
                blend[i] = blend[i].interpolate_with(_parts[i].transform, one[2] / total)
            for i in hoofs.size():
                hoofs[i] = hoofs[i].interpolate_with(step[i], one[2] / total)
    if link >= 1.0:
        _source_pose.clear()
    elif not _source_pose.is_empty():
        var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
        _blended = maxf(_blended, link)
        for i in _parts.size():
            _source_pose[i] = _source_pose[i].interpolate_with(blend[i], share)
            blend[i] = _source_pose[i]
        for i in hoofs.size():
            _source_hoofs[i] = _source_hoofs[i].interpolate_with(hoofs[i], share)
            hoofs[i] = _source_hoofs[i]
    for i in _parts.size():
        _parts[i].transform = blend[i]
    tread.settle(hoofs, elapsed)
    elapsed = 0.0
    _bare.clear()
    for row: Array in BENDS:
        _bare.append(joints[row[0]].basis)
    for row: Array in BENDS:
        var turn := Vector2(twist * float(row[1]), 0.0) + look * float(row[2])
        if turn != Vector2.ZERO:
            _bend(row[0], turn)


## 機体から見て、関節を左へ x、下へ y 回す。
func _bend(joint: String, turn: Vector2) -> void:
    var node: Node3D = joints[joint]
    var frame := (global_transform.affine_inverse() * node.global_transform).basis.orthonormalized()
    var side := (frame * Vector3.RIGHT * Vector3(1.0, 0.0, 1.0)).normalized()
    var spin := Basis(Vector3.UP, turn.x) * Basis(side, turn.y)
    node.basis = node.basis * (frame.inverse() * spin * frame)


## 見えている姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    # 後から足したひねりと顔の向きは、つないだ後に足し直す
    for i in _bare.size():
        joints[BENDS[i][0]].basis = _bare[i]
    _source_pose.resize(_parts.size())
    for i in _parts.size():
        _source_pose[i] = _parts[i].transform
    _source_hoofs = tread.hoofs()
    tread.relink()


func point(joint: String, local: Vector3 = Vector3.ZERO) -> Vector3:
    return (joints[joint] as Node3D).global_transform * local


func whole(joint: String) -> Transform3D:
    return (joints[joint] as Node3D).global_transform


## 目と動力の灯の明るさ。撃破で消えていく。
func light(power: float) -> void:
    for i in _lamps.size():
        _lamps[i].emission_energy_multiplier = power
        _lamps[i].albedo_color = Color(_tints[i] * lerpf(0.22, 1.0, power), 1.0)
