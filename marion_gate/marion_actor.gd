extends Node3D
## マリオンの機体。1本の骨格に硬い部品が付き、頭から両手へ渡る糸だけが伸び縮みする。動作はGLBの中の13種。
## +Z が正面、床は Y=0。機体を進めるのは戦闘側で、ここは姿勢、歩きと足踏みの混ぜ合わせ、撃破で消える灯を持つ。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://marion_gate/MARION.glb"
const CLIPS := ["Idle", "Walk", "Turn", "TurnR", "Back", "Attack_Drop", "Attack_Reap", "Attack_Clap", "Attack_Heel",
    "Attack_Cast", "Hit", "Intro", "Defeat"]
## 全動作の糸が収まる箱。枠線は基準姿勢の箱で描く範囲を決めるので、広げないと、飛ばした手へ伸びる糸が切れる。
const POSE_BOX := AABB(Vector3(-7.0, -0.6, -7.0), Vector3(14.0, 11.0, 19.0))
var model: Node3D
var skeleton: Skeleton3D
var meshes: Array[MeshInstance3D] = []
var _names := {}
var _bones := {}
var _player: AnimationPlayer
var _turns: Array[Quaternion] = []
var _shifts: Array[Vector3] = []
var _blended := 0.0
var _paths := {}
## 足踏みの最初の姿勢。待機の上へ、ここからの変化だけを足す
var _first := {}
## 靴の、床に触れうる角の点(足の骨から見た位置)
var _soles := {"L": PackedVector3Array(), "R": PackedVector3Array()}
var _lamps: Array[BaseMaterial3D] = []
var _tints := PackedColorArray()


func load_model(anchor_height: float) -> bool:
    # PCKの更新ではGLBのまま（縮めてあることもある）届く。
    if not FileAccess.file_exists(MODEL):
        return false
    var parser := GLTFDocument.new()
    var state := GLTFState.new()
    if parser.append_from_buffer(GlbFile.bytes(MODEL), MODEL.get_base_dir(), state) != OK:
        return false
    # 振りの速い所が角ばらないよう、毎秒60コマで焼く。動かない骨の位置も残す
    model = parser.generate_scene(state, Travel.FPS, false, false) as Node3D
    if model == null:
        return false
    _paths = Travel.read(state)
    name = "MarionActor"
    add_child(model)
    model.position.y = -anchor_height
    for node in model.find_children("*", "", true, false):
        if node is Skeleton3D:
            skeleton = node
            # 骨は物理の1コマごとに動く。骨に付いた部品だけを描画の間で補うと、糸と枠線から遅れて見える
            skeleton.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
        elif node is AnimationPlayer:
            _player = node
        elif node is MeshInstance3D:
            meshes.append(node)
            if node.skin != null:
                # 糸の枠線の複製も同じ骨で動かす。付けないと枠線だけ基準姿勢のまま残る
                node.set_meta(&"sera_outline_share_skin", true)
                _widen(node)
            for i in node.mesh.get_surface_count():
                var paint := node.mesh.surface_get_material(i) as BaseMaterial3D
                if paint != null and paint.emission_enabled and not paint in _lamps:
                    _lamps.append(paint)
                    _tints.append(paint.albedo_color)
    if skeleton == null or _player == null or meshes.is_empty():
        return false
    for clip in _player.get_animation_list():
        _names[String(clip).trim_suffix("-loop")] = clip
        # 時刻はこちらで回す
        _player.get_animation(clip).loop_mode = Animation.LOOP_NONE
    for clip: String in CLIPS:
        if not _names.has(clip):
            push_error("MARION: model lacks the clip " + clip)
            return false
    for i in skeleton.get_bone_count():
        _bones[skeleton.get_bone_name(i)] = i
    _read_soles()
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    return true


## 靴の外側の点だけを残す。どの向きに傾いても、いちばん低い所はこの中にある
func _read_soles() -> void:
    for side: String in _soles:
        var points := PackedVector3Array()
        for mesh in meshes:
            var holder := mesh.get_parent() as BoneAttachment3D
            if holder == null or holder.bone_name != "foot_" + side:
                continue
            for i in mesh.mesh.get_surface_count():
                points.append_array(mesh.transform * (mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
        var kept := {}
        for x in range(-2, 3):
            for z in range(-3, 4):
                for y in [-3.0, -1.0]:
                    var way := Vector3(x, y, z)
                    var best := Vector3.ZERO
                    var most := -INF
                    for one in points:
                        if way.dot(one) > most:
                            most = way.dot(one)
                            best = one
                    kept[best] = true
        _soles[side] = PackedVector3Array(kept.keys())


func _widen(node: MeshInstance3D) -> void:
    var mesh := node.mesh as ArrayMesh
    if mesh == null:
        return
    var surfaces: Array = mesh.get("_surfaces")
    for surface in surfaces:
        surface["aabb"] = POSE_BOX
    mesh.set("_surfaces", surfaces)


func clip_length(clip: String) -> float:
    return _player.get_animation(_names[clip]).length


## 動作がその時刻までに機体を進める量。x 左、y 左回り、z 前。
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths.get(clip, PackedFloat32Array()), time)


func _seek(clip: String, time: float) -> void:
    # 基準姿勢のままの骨は動作に入っていない。戻しておかないと、前の動作の曲げが残る
    skeleton.reset_bone_poses()
    _player.play(_names[clip], 0.0)
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)


## mix は [動作, 時刻, 重み] の列。extra は、その動作の最初の姿勢からの変化だけを重みの分だけ足すもの(足踏み)。
func apply_pose(mix: Array, link: float, extra: Array = []) -> void:
    var count := skeleton.get_bone_count()
    var turns: Array[Quaternion] = []
    var shifts: Array[Vector3] = []
    var total := 0.0
    for one: Array in mix:
        if one[2] <= 0.0:
            continue
        _seek(one[0], one[1])
        total += one[2]
        if turns.is_empty():
            turns.resize(count)
            shifts.resize(count)
            for i in count:
                turns[i] = skeleton.get_bone_pose_rotation(i)
                shifts[i] = skeleton.get_bone_pose_position(i)
        else:
            var share: float = one[2] / total
            for i in count:
                turns[i] = turns[i].slerp(skeleton.get_bone_pose_rotation(i), share)
                shifts[i] = shifts[i].lerp(skeleton.get_bone_pose_position(i), share)
    if not extra.is_empty():
        if not _first.has(extra[0]):
            _seek(extra[0], 0.0)
            var start: Array[Transform3D] = []
            for i in count:
                start.append(Transform3D(Basis(skeleton.get_bone_pose_rotation(i)), skeleton.get_bone_pose_position(i)))
            _first[extra[0]] = start
        _seek(extra[0], extra[1])
        for i in count:
            var from: Transform3D = _first[extra[0]][i]
            var change := from.basis.get_rotation_quaternion().inverse() * skeleton.get_bone_pose_rotation(i)
            turns[i] = turns[i] * Quaternion.IDENTITY.slerp(change.normalized(), extra[2])
            shifts[i] += (skeleton.get_bone_pose_position(i) - from.origin) * float(extra[2])
    if link >= 1.0:
        _turns.clear()
        _shifts.clear()
    elif not _turns.is_empty():
        var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
        _blended = maxf(_blended, link)
        for i in count:
            _turns[i] = _turns[i].slerp(turns[i], share)
            _shifts[i] = _shifts[i].lerp(shifts[i], share)
            turns[i] = _turns[i]
            shifts[i] = _shifts[i]
    for i in count:
        skeleton.set_bone_pose_rotation(i, turns[i])
        skeleton.set_bone_pose_position(i, shifts[i])


## 靴のいちばん低い所の高さ。
func lowest(foot: String) -> float:
    var at := whole(foot)
    var low := INF
    for one: Vector3 in _soles[foot.right(1)]:
        low = minf(low, (at * one).y)
    return low


## 動作をつなぐ途中で靴が床(Y=0)より下へ行く時に、沈んだ分だけ膝を曲げて足首を上げる。靴の向きは変えない。
func clear_floor() -> void:
    var world := skeleton.global_transform
    var hips := skeleton.get_bone_global_pose(_bones["hips"])
    for side: String in _soles:
        var thigh := hips * _local("thigh_" + side)
        var knee := _local("knee_" + side)
        var shin := _local("shin_" + side)
        var foot := _local("foot_" + side)
        var ankle := thigh * knee * shin * foot
        var low := INF
        for one: Vector3 in _soles[side]:
            low = minf(low, (world * (ankle * one)).y)
        if low > -0.002:
            continue
        var goal := ankle.origin + world.basis.inverse() * Vector3(0.0, -low, 0.0)
        var upper := (knee * shin).origin.length()
        var lower := foot.origin.length()
        for i in 2:
            var far := (thigh * knee * shin * foot).origin.distance_to(thigh.origin)
            var near := minf(goal.distance_to(thigh.origin), upper + lower - 0.001)
            var more := (_corner(upper, lower, far) - _corner(upper, lower, near)) * 0.5
            knee.basis = knee.basis * Basis(Vector3.RIGHT, more)
            shin.basis = shin.basis * Basis(Vector3.RIGHT, more)
            var from := (thigh * knee * shin * foot).origin - thigh.origin
            thigh.basis = Basis(Quaternion(from.normalized(), (goal - thigh.origin).normalized())) * thigh.basis
        foot.basis = (thigh * knee * shin).basis.inverse() * ankle.basis
        _turn_bone("thigh_" + side, hips.basis.inverse() * thigh.basis)
        _turn_bone("knee_" + side, knee.basis)
        _turn_bone("shin_" + side, shin.basis)
        _turn_bone("foot_" + side, foot.basis)


## 2辺の長さと、向かいの辺の長さから、間の角度。
static func _corner(a: float, b: float, c: float) -> float:
    return acos(clampf((a * a + b * b - c * c) / (2.0 * a * b), -1.0, 1.0))


func _local(bone: String) -> Transform3D:
    return skeleton.get_bone_pose(_bones[bone])


func _turn_bone(bone: String, to: Basis) -> void:
    skeleton.set_bone_pose_rotation(_bones[bone], to.get_rotation_quaternion())


## 見えている姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    var count := skeleton.get_bone_count()
    _turns.resize(count)
    _shifts.resize(count)
    for i in count:
        _turns[i] = skeleton.get_bone_pose_rotation(i)
        _shifts[i] = skeleton.get_bone_pose_position(i)


func whole(bone: String) -> Transform3D:
    return skeleton.global_transform * skeleton.get_bone_global_pose(_bones[bone])


func point(bone: String, local: Vector3 = Vector3.ZERO) -> Vector3:
    return whole(bone) * local


## 目と動力の灯の明るさ。撃破で消えていく。
func light(power: float) -> void:
    for i in _lamps.size():
        _lamps[i].emission_energy_multiplier = power
        _lamps[i].albedo_color = Color(_tints[i] * lerpf(0.22, 1.0, power), 1.0)
