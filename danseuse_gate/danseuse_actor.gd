extends Node3D
## ダンスーズの機体。1本の骨格に剛体の部品が付き、動作はGLBの中の13種。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢だけを持つ。
const MODEL := "res://danseuse_gate/DANSEUSE.glb"
const CLIPS := ["Idle", "Walk", "Turn", "Dash", "Back", "Attack_Pirouette", "Attack_GrandJete",
    "Attack_AxeHeel", "Attack_RibbonSweep", "Attack_HandLance", "Hit", "Defeat", "Intro"]
const POINTS := ["shin_L", "tip_toe_L", "kneelink_R", "tip_toe_R", "forearm_R", "tip_hand_R"]
## 全動作の姿勢が収まる箱。枠線は基準姿勢の箱で描く範囲を決めるので、広げないと伸ばした手足で切れる。
const POSE_BOX := AABB(Vector3(-3.9, -0.3, -3.9), Vector3(7.8, 7.6, 7.8))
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
        _bones[bone] = skeleton.find_bone(bone)
        if _bones[bone] < 0:
            push_error("DANSEUSE: model lacks the bone " + bone)
            return false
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
