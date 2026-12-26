extends Node3D
## ダンスーズの機体。1本の骨格に剛体の部品が付き、動作はGLBの中の16種。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢と、動作が決める移動の道筋を持つ。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://danseuse_gate/DANSEUSE.glb"
const CLIPS := ["Idle", "Walk", "Turn", "TurnR", "Back", "Attack_Pirouette", "Attack_AxeHeel", "Attack_HandLance",
    "Attack_RibbonSweep", "Attack_GrandJete", "Dash_Ready", "Dash", "Dash_End", "Hit", "Defeat", "Intro"]
## 当たりと残光に使う関節
const POINTS := ["thigh_R", "kneelink_R", "foot_R", "tip_toe_R", "foot_L", "tip_toe_L", "kneelink_L", "forearm_R", "hand_R", "tip_hand_R"]
## 頭から背中へ渡る2本の紐の芯。[基準姿勢での位置, 骨, 重み, 残りを受け持つ骨]。描かれる紐と同じ重みで動く
const CABLES := [
    [[Vector3(-0.08, 5.59, -0.64), "head", 0.80, "ribbon_up1"], [Vector3(-0.10, 5.52, -1.03), "head", 0.16, "ribbon_up1"],
        [Vector3(-0.14, 5.16, -1.23), "ribbon_up1", 0.61, "ribbon_up2"], [Vector3(-0.17, 4.96, -1.40), "ribbon_up1", 0.26, "ribbon_up2"],
        [Vector3(-0.19, 4.89, -1.52), "ribbon_up1", 0.08, "ribbon_up2"], [Vector3(-0.20, 4.80, -1.62), "ribbon_up2", 0.92, "ribbon_up3"],
        [Vector3(-0.23, 4.54, -1.69), "ribbon_up2", 0.60, "ribbon_up3"], [Vector3(-0.24, 4.27, -1.39), "ribbon_up2", 0.12, "ribbon_up3"],
        [Vector3(-0.20, 4.25, -0.99), "chest", 0.42, "ribbon_up3"], [Vector3(-0.16, 4.35, -0.59), "chest", 0.97, "ribbon_up3"]],
    [[Vector3(-0.10, 5.28, -0.50), "head", 0.89, "ribbon_lo1"], [Vector3(0.01, 5.18, -0.85), "head", 0.06, "ribbon_lo1"],
        [Vector3(0.09, 5.05, -1.07), "ribbon_lo1", 0.59, "ribbon_lo2"], [Vector3(0.16, 4.91, -1.28), "ribbon_lo1", 0.14, "ribbon_lo2"],
        [Vector3(0.19, 4.82, -1.36), "ribbon_lo2", 0.92, "ribbon_lo3"], [Vector3(0.22, 4.56, -1.34), "ribbon_lo2", 0.50, "ribbon_lo3"],
        [Vector3(0.20, 4.46, -1.10), "ribbon_lo2", 0.08, "ribbon_lo3"], [Vector3(0.18, 4.42, -0.84), "chest", 0.38, "ribbon_lo3"],
        [Vector3(0.15, 4.41, -0.58), "chest", 0.86, "ribbon_lo3"]],
]
## 全動作の姿勢が収まる箱。枠線は基準姿勢の箱で描く範囲を決めるので、広げないと伸ばした手足と紐で切れる。
const POSE_BOX := AABB(Vector3(-7.0, -0.6, -7.0), Vector3(14.0, 10.6, 14.0))
var model: Node3D
var skeleton: Skeleton3D
var meshes: Array[MeshInstance3D] = []
var _names := {}
var _bones := {}
var _player: AnimationPlayer
var _current := ""
var _turns: Array[Quaternion] = []
var _shifts: Array[Vector3] = []
var _blended := 0.0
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
    name = "DanseuseActor"
    add_child(model)
    model.position.y = -anchor_height
    for node in model.find_children("*", "", true, false):
        if node is Skeleton3D:
            skeleton = node
        elif node is AnimationPlayer:
            _player = node
        elif node is MeshInstance3D:
            # 枠線の複製も同じ骨で動かす。付けないと枠線だけ基準姿勢のまま残る。
            node.set_meta(&"sera_outline_share_skin", true)
            _widen(node)
            meshes.append(node)
    if skeleton == null or _player == null or meshes.is_empty():
        return false
    for clip in _player.get_animation_list():
        _names[String(clip).trim_suffix("-loop")] = clip
    for clip: String in CLIPS:
        if not _names.has(clip):
            push_error("DANSEUSE: model lacks the clip " + clip)
            return false
    for bone: String in POINTS:
        if not _find(bone):
            return false
    for line: Array in CABLES:
        for knot: Array in line:
            if not _find(knot[1]) or not _find(knot[3]):
                return false
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    return true


func _find(bone: String) -> bool:
    _bones[bone] = skeleton.find_bone(bone)
    if _bones[bone] < 0:
        push_error("DANSEUSE: model lacks the bone " + bone)
        return false
    return true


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


func apply_pose(clip: String, time: float, link: float) -> void:
    if _current != clip:
        _player.play(_names[clip], 0.0)
        _current = clip
    # 基準姿勢のままの骨は動作に入っていない。戻しておかないと、前の動作の曲げが残る。
    skeleton.reset_bone_poses()
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
    if _turns.is_empty():
        return
    if link >= 1.0:
        _turns.clear()
        _shifts.clear()
        return
    var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
    _blended = maxf(_blended, link)
    for i in _turns.size():
        _turns[i] = _turns[i].slerp(skeleton.get_bone_pose_rotation(i), share)
        _shifts[i] = _shifts[i].lerp(skeleton.get_bone_pose_position(i), share)
        skeleton.set_bone_pose_rotation(i, _turns[i])
        skeleton.set_bone_pose_position(i, _shifts[i])


## 見えている姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    var count := skeleton.get_bone_count()
    _turns.resize(count)
    _shifts.resize(count)
    for i in count:
        _turns[i] = skeleton.get_bone_pose_rotation(i)
        _shifts[i] = skeleton.get_bone_pose_position(i)


## つま先・指先・関節の位置(世界)。
func point(bone: String) -> Vector3:
    return skeleton.global_transform * skeleton.get_bone_global_pose(_bones[bone]).origin


## 紐の芯を、頭の側から背中の側へたどった点(世界)。0 が上の紐、1 が下の紐。
func cable(which: int) -> PackedVector3Array:
    var line := PackedVector3Array()
    for knot: Array in CABLES[which]:
        line.append(skeleton.global_transform * (_carried(_bones[knot[1]], knot[0]) * float(knot[2]) + _carried(_bones[knot[3]], knot[0]) * (1.0 - float(knot[2]))))
    return line


func _carried(bone: int, rest: Vector3) -> Vector3:
    return skeleton.get_bone_global_pose(bone) * (skeleton.get_bone_global_rest(bone).affine_inverse() * rest)
