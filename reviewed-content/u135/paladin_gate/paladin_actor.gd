extends Node3D
## パラディンの機体。1本の骨格に剛体の部品が付き、動作はGLBの中の15種。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢と、動作が決める移動の道筋を持つ。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://paladin_gate/PALADIN.glb"
const CLIPS := ["Idle", "Walk", "Turn", "Back", "Attack_Slash", "Attack_Sweep", "Attack_HeavySlam",
    "Thrust_Ready", "Dash", "Thrust_End", "Attack_WingShot", "Attack_WingBurst", "Hit", "Defeat", "Intro"]
## 当たりと光を出す点。基準姿勢での位置(機体の座標)を、付いている骨と一緒に動かす
const POINTS := {
    "grip": ["Weapon_R", Vector3(-1.531, 3.775, -0.082)],
    "tip": ["Weapon_R", Vector3(-1.531, 3.775, 4.088)],
    "lamp_L": ["WingBlade_L", Vector3(2.236, 4.110, -1.820)],
    "lamp_R": ["WingBlade_R", Vector3(-2.236, 4.110, -1.820)],
    "wing_L0": ["WingMain_L", Vector3(1.12, 6.80, -0.75)], "wing_L1": ["WingBlade_L", Vector3(1.82, 5.35, -1.42)],
    "wing_L2": ["WingBlade_L", Vector3(2.86, 2.50, -2.44)],
    "wing_R0": ["WingMain_R", Vector3(-1.12, 6.80, -0.75)], "wing_R1": ["WingBlade_R", Vector3(-1.82, 5.35, -1.42)],
    "wing_R2": ["WingBlade_R", Vector3(-2.86, 2.50, -2.44)],
    "foot_L": ["Foot_L", Vector3(1.04, 0.0, 0.30)], "foot_R": ["Foot_R", Vector3(-1.04, 0.0, 0.30)],
}
## 全動作の姿勢が収まる箱。枠線は基準姿勢の箱で描く範囲を決めるので、広げないと伸ばした手足で切れる。
const POSE_BOX := AABB(Vector3(-7.2, -0.6, -7.2), Vector3(14.4, 14.6, 14.4))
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
    name = "PaladinActor"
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
            push_error("PALADIN: model lacks the clip " + clip)
            return false
    for key: String in POINTS:
        var bone := skeleton.find_bone(POINTS[key][0])
        if bone < 0:
            push_error("PALADIN: model lacks the bone " + String(POINTS[key][0]))
            return false
        _bones[key] = [bone, skeleton.get_bone_global_rest(bone).affine_inverse() * (POINTS[key][1] as Vector3)]
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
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


## 剣の握りと先、翼の灯りの位置(世界)。
func point(key: String) -> Vector3:
    return skeleton.global_transform * (skeleton.get_bone_global_pose(_bones[key][0]) * (_bones[key][1] as Vector3))
