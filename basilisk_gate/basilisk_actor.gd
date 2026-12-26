extends Node3D
## 機械の蛇人バジリスクの機体。関節ごとの剛体メッシュで、動作はGLBの中にある。+Z が正面、床は Y=0。
## 蛇体は腰から尾の先まで35節の鎖。動作を混ぜる間は、節の高さだけ元の動作の高さに合わせ直し、床から浮いたり埋まったりしないようにする。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://basilisk_gate/BASILISK.glb"
const BASE_CLIPS := ["Idle", "Walk", "Back", "TurnL", "TurnR", "Hit", "Intro_Boot", "Defeat"]
## 蛇体の節。腰に近い方から
const CHAIN := [["Rib_%02d", 10], ["Coil_%02d", 14], ["Tail_%02d", 10]]
const LAST := "TailTip"
const LAST_LENGTH := 0.2208
## 顔を相手へ向けてよい角度(左右, 上下)
const LOOK := Vector2(0.62, 0.30)
var model: Node3D
var joints := {}
var meshes: Array[MeshInstance3D] = []
## 動作の上へ足す顔の向き。x 左回り、y 下向き
var look := Vector2.ZERO
var _names := {}
var _parts: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _source_pose: Array[Transform3D] = []
var _source_heights := PackedFloat32Array()
var _player: AnimationPlayer
var _blended := 0.0
var _paths := {}
var _lamps: Array[BaseMaterial3D] = []
var _tints := PackedColorArray()
## 鎖の節の番号と長さ
var _chain := PackedInt32Array()
var _lengths := PackedFloat32Array()
var _hips := 0
## 顔の向きを足す前の、首と頭の姿勢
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
    name = "BasiliskActor"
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
    if _player == null or meshes.is_empty() or not _find_chain():
        return false
    for clip in _player.get_animation_list():
        _names[String(clip).trim_suffix("-loop")] = clip
        # 時刻はこちらで回す
        _player.get_animation(clip).loop_mode = Animation.LOOP_NONE
    for clip: String in BASE_CLIPS + clips:
        if not _names.has(clip):
            push_error("BASILISK: the model lacks the clip " + clip)
            return false
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    return true


func _find_chain() -> bool:
    var links: Array[String] = []
    for row: Array in CHAIN:
        for i in int(row[1]):
            links.append(String(row[0]) % (i + 1))
    links.append(LAST)
    for link: String in links + ["Hips", "Head", "Neck", "Rapier", "Shield"]:
        if not joints.has(link):
            push_error("BASILISK: the model lacks the joint " + link)
            return false
    _hips = _parts.find(joints["Hips"])
    for i in links.size():
        _chain.append(_parts.find(joints[links[i]]))
        _lengths.append((joints[links[i + 1]] as Node3D).position.length() if i + 1 < links.size() else LAST_LENGTH)
    return true


func clip_length(clip: String) -> float:
    return _player.get_animation(_names[clip]).length


## 動作がその時刻までに機体を進める量。x 左、y 左回り、z 前。
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths.get(clip, PackedFloat32Array()), time)


## 蛇体の節の高さ。最後の1つは尾の先。
func _heights(pose: Array[Transform3D]) -> PackedFloat32Array:
    var out := PackedFloat32Array()
    var at := pose[_hips]
    for i in _chain.size():
        at = at * pose[_chain[i]]
        out.append(at.origin.y)
    out.append(at.origin.y - at.basis.y.y * _lengths[-1])
    return out


## 混ぜた姿勢の蛇体を、混ぜた高さへ置き直す。左右の曲がりは変えない。
## 立ち上がった節は向きを変えず、腰の高さで合わせる(真下を向いた節は、倒す側が決まらず向きが跳ねる)。床を這う節だけ傾きを直す。
func _settle(pose: Array[Transform3D], heights: PackedFloat32Array) -> void:
    for again in 2:
        var up := pose[_hips]
        var gap := 0.0
        var total := 0.0
        for i in _chain.size():
            var at := up * pose[_chain[i]]
            var slope := (heights[i + 1] - heights[i]) / _lengths[i]
            var share := 1.0 - smoothstep(0.35, 0.75, absf(slope))
            gap += (heights[i] - at.origin.y) * share
            total += share
            var way := -at.basis.y.normalized()
            var flat := Vector2(way.x, way.z).length()
            share *= smoothstep(0.02, 0.30, flat)
            if share > 0.0:
                if again > 0:
                    slope = clampf((heights[i + 1] - at.origin.y) / _lengths[i], slope - 0.25, slope + 0.25)
                var rise := clampf(lerpf(way.y, slope, share), -0.9999, 0.9999)
                var wide := sqrt(1.0 - rise * rise) / flat
                at.basis = Basis(Quaternion(way, Vector3(way.x * wide, rise, way.z * wide).normalized())) * at.basis
                pose[_chain[i]].basis = (up.basis.inverse() * at.basis).orthonormalized()
            up = at
        if again == 0 and total > 0.0:
            pose[_hips].origin.y += gap / total


func _read() -> Array[Transform3D]:
    var pose: Array[Transform3D] = []
    pose.resize(_parts.size())
    for i in _parts.size():
        pose[i] = _parts[i].transform
    return pose


## mix は [動作, 時刻, 重み] の列。
func apply_pose(mix: Array, link: float) -> void:
    var total := 0.0
    var blend: Array[Transform3D] = []
    var heights := PackedFloat32Array()
    var mixed := false
    for one: Array in mix:
        if one[2] <= 0.0:
            continue
        for i in _parts.size():
            _parts[i].transform = _rest[i]
        _player.play(_names[one[0]], 0.0)
        _player.seek(clampf(one[1], 0.0, clip_length(one[0]) - 0.0001), true, true)
        total += one[2]
        var pose := _read()
        var tall := _heights(pose)
        if blend.is_empty():
            blend = pose
            heights = tall
        else:
            mixed = true
            _mix(blend, heights, pose, tall, one[2] / total)
    if link >= 1.0:
        _source_pose.clear()
    elif not _source_pose.is_empty():
        mixed = true
        var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
        _blended = maxf(_blended, link)
        _mix(_source_pose, _source_heights, blend, heights, share)
        blend = _source_pose.duplicate()
        heights = _source_heights
    if mixed:
        _settle(blend, heights)
    for i in _parts.size():
        _parts[i].transform = blend[i]
    _bare = [joints["Neck"].basis, joints["Head"].basis]
    if look != Vector2.ZERO:
        _face("Neck", look * 0.4)
        _face("Head", look * 0.6)


static func _mix(into: Array[Transform3D], tall: PackedFloat32Array, pose: Array[Transform3D], other: PackedFloat32Array, share: float) -> void:
    for i in into.size():
        into[i] = into[i].interpolate_with(pose[i], share)
    for i in tall.size():
        tall[i] = lerpf(tall[i], other[i], share)


## 機体から見て、関節を左へ x、下へ y 回す。
func _face(joint: String, turn: Vector2) -> void:
    var node: Node3D = joints[joint]
    var frame := (global_transform.affine_inverse() * node.global_transform).basis.orthonormalized()
    var side := (frame * Vector3.RIGHT * Vector3(1.0, 0.0, 1.0)).normalized()
    var spin := Basis(Vector3.UP, turn.x) * Basis(side, turn.y)
    node.basis = node.basis * (frame.inverse() * spin * frame)


## 見えている姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    if not _bare.is_empty():
        # 後から足した顔の向きは、つないだ後に足し直す
        joints["Neck"].basis = _bare[0]
        joints["Head"].basis = _bare[1]
    _source_pose = _read()
    _source_heights = _heights(_source_pose)


func point(joint: String, local: Vector3 = Vector3.ZERO) -> Vector3:
    return (joints[joint] as Node3D).global_transform * local


func whole(joint: String) -> Transform3D:
    return (joints[joint] as Node3D).global_transform


## 目と角の灯の明るさ。撃破で消えていく。
func light(power: float) -> void:
    for i in _lamps.size():
        _lamps[i].emission_energy_multiplier = power
        _lamps[i].albedo_color = Color(_tints[i] * lerpf(0.22, 1.0, power), 1.0)
