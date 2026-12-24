extends Node3D
## オーブランスの機体。1本の骨格に剛体の部品が付き、動作はGLBの中の10種。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢だけを持つ。
const MODEL := "res://orblance_gate/ORBLANCE.glb"
const CLIPS := ["Idle", "Walk", "Turn", "Dash", "Attack_OrbCannon", "Attack_BeamLance",
    "Attack_JumpSlam", "Hit", "Defeat", "Intro_Boot"]
## 全動作の姿勢が収まる箱。枠線は基準姿勢の箱で描く範囲を決めるので、広げないと跳躍や突進で切れる。
const POSE_BOX := AABB(Vector3(-4.3, -0.3, -4.3), Vector3(8.6, 10.8, 8.6))
## 右前腕の曲げ軸(骨から見た向き)と、狙いの補正で曲げてよい角度
const LANCE_HINGE := Vector3(0.968148, -0.188964, -0.164264)
const LANCE_LIMIT := 0.24
var model: Node3D
var skeleton: Skeleton3D
var meshes: Array[MeshInstance3D] = []
var _names := {}
var _player: AnimationPlayer
var _current := ""
var _turns: Array[Quaternion] = []
var _shifts: Array[Vector3] = []
var _blended := 0.0
var _links: Array[Dictionary] = []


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
    name = "OrblanceActor"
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
            push_error("ORBLANCE: model lacks the clip " + clip)
            return false
    for side in ["L", "R"]:
        for place in ["in", "out"]:
            var barrel := skeleton.find_bone("knee_cyl_%s_%s" % [place, side])
            var rod := skeleton.find_bone("knee_rod_%s_%s" % [place, side])
            if barrel < 0 or rod < 0:
                push_error("ORBLANCE: model lacks a knee cylinder")
                return false
            for pair in [[barrel, rod], [rod, barrel]]:
                var parent := skeleton.get_bone_parent(pair[0])
                var other := skeleton.get_bone_global_rest(parent).affine_inverse() * skeleton.get_bone_global_rest(pair[1]).origin
                _links.append({"bone": pair[0], "parent": parent, "to": pair[1], "to_parent": skeleton.get_bone_parent(pair[1]),
                    "along": (other - skeleton.get_bone_rest(pair[0]).origin).normalized()})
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


## pitch はビームの上下の補正(ラジアン、+で下げる)。
func apply_pose(clip: String, time: float, link: float, pitch: float = 0.0) -> void:
    if _current != clip:
        _player.play(_names[clip], 0.0)
        _current = clip
    # 基準姿勢のままの骨は動作に入っていない。戻しておかないと、前の動作の曲げが残る。
    skeleton.reset_bone_poses()
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
    if not is_zero_approx(pitch):
        var arm := skeleton.find_bone("forearm_R")
        skeleton.set_bone_pose_rotation(arm, skeleton.get_bone_pose_rotation(arm)
            * Quaternion(LANCE_HINGE, clampf(pitch, -LANCE_LIMIT, LANCE_LIMIT)))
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
    _aim_cylinders()


## 動作の間をつなぐ姿勢では、膝シリンダーの筒とロッドを互いの付け根へ向け直す。
func _aim_cylinders() -> void:
    for link in _links:
        var other := skeleton.get_bone_global_pose(link.to_parent) * skeleton.get_bone_pose_position(link.to)
        var away := skeleton.get_bone_global_pose(link.parent).affine_inverse() * other - skeleton.get_bone_pose_position(link.bone)
        skeleton.set_bone_pose_rotation(link.bone, Quaternion(link.along, away.normalized())
            * skeleton.get_bone_rest(link.bone).basis.get_rotation_quaternion())


## 見えている姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    var count := skeleton.get_bone_count()
    _turns.resize(count)
    _shifts.resize(count)
    for i in count:
        _turns[i] = skeleton.get_bone_pose_rotation(i)
        _shifts[i] = skeleton.get_bone_pose_position(i)


## 砲口。+Z が射線。
func muzzle(side: String) -> Transform3D:
    return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("muzzle_" + side))
