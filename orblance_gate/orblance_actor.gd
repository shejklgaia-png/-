extends Node3D
## オーブランスの機体。1本の骨格に剛体の部品が付き、動作はGLBの中の15種。+Z が正面、床は Y=0。
## 機体を進めるのは戦闘側で、ここは姿勢と、動作が決める移動の道筋と、灯りの強さを持つ。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://orblance_gate/ORBLANCE.glb"
const CLIPS := ["Idle", "Walk", "Turn", "Turn_R", "Back", "Attack_OrbCannon", "Attack_BeamLance", "Attack_JumpSlam",
    "Dash_Ready", "Dash", "Dash_End", "Dash_End_R", "Hit", "Defeat", "Intro_Boot"]
## 当たりを調べる点。基準姿勢での位置(機体の座標)を、付いている骨と一緒に動かす
const POINTS := {
    "elbow": ["forearm_R", Vector3(-1.634, 4.007, 0.124)], "tip": ["forearm_R", Vector3(-1.703, 2.091, 1.922)],
    "muzzle": ["forearm_L", Vector3(1.643, 2.657, 1.875)], "beak": ["chest", Vector3(0.0, 3.96, 1.20)], "hip": ["hips", Vector3(0.0, 3.64, -0.77)],
    "knee_L": ["shin_L", Vector3(0.989, 2.440, -0.058)], "knee_R": ["shin_R", Vector3(-0.989, 2.440, -0.058)],
    "hock_L": ["hock_L", Vector3(1.283, 1.287, -1.072)], "hock_R": ["hock_R", Vector3(-1.283, 1.287, -1.072)],
    "foot_L": ["foot_L", Vector3(1.503, 0.503, -0.370)], "foot_R": ["foot_R", Vector3(-1.503, 0.503, -0.370)],
    "claw_L": ["toe_L", Vector3(1.55, 0.12, 0.62)], "claw_R": ["toe_R", Vector3(-1.55, 0.12, 0.62)],
    "vent_L": ["pauldron_L", Vector3(1.75, 5.75, 0.10)], "vent_R": ["pauldron_R", Vector3(-1.75, 5.75, 0.10)],
}
## 全動作の姿勢が収まる箱。枠線は基準姿勢の箱で描く範囲を決めるので、広げないと跳躍や突進で切れる。
const POSE_BOX := AABB(Vector3(-6.5, -0.6, -6.5), Vector3(13.0, 11.6, 13.0))
## 前腕の曲げ軸(骨から見た向き)と、狙いの補正で曲げてよい角度
const LANCE_HINGE := Vector3(0.968148, -0.188964, -0.164264)
const GUN_HINGE := Vector3(0.941, 0.252, 0.221)
const AIM_LIMIT := 0.24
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
var _links: Array[Dictionary] = []
var _paths := {}
var _lamps: Array[Dictionary] = []
var _power := Vector2(1.0, 1.0)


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
    for key: String in POINTS:
        var bone := skeleton.find_bone(POINTS[key][0])
        if bone < 0:
            push_error("ORBLANCE: model lacks the bone " + String(POINTS[key][0]))
            return false
        _bones[key] = [bone, skeleton.get_bone_global_rest(bone).affine_inverse() * (POINTS[key][1] as Vector3)]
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


## 動作がその時刻までに機体を進める量。x 左、y 左回り、z 前。
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths.get(clip, PackedFloat32Array()), time)


## aim は狙いの上下の補正(ラジアン、+で下げる)。x が槍、y が砲。
func apply_pose(clip: String, time: float, link: float, aim: Vector2 = Vector2.ZERO) -> void:
    if _current != clip:
        _player.play(_names[clip], 0.0)
        _current = clip
    # 基準姿勢のままの骨は動作に入っていない。戻しておかないと、前の動作の曲げが残る。
    skeleton.reset_bone_poses()
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
    for arm: Array in [["elbow", LANCE_HINGE, aim.x], ["muzzle", GUN_HINGE, aim.y]]:
        if not is_zero_approx(arm[2]):
            var bone: int = _bones[arm[0]][0]
            skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone)
                * Quaternion((arm[1] as Vector3).normalized(), clampf(arm[2], -AIM_LIMIT, AIM_LIMIT)))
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


## 脚、槍、砲口、胸の先の位置(世界)。
func point(key: String) -> Vector3:
    return skeleton.global_transform * (skeleton.get_bone_global_pose(_bones[key][0]) * (_bones[key][1] as Vector3))


## 砲口。+Z が射線。
func muzzle(side: String) -> Transform3D:
    return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("muzzle_" + side))


## 灯りの強さ。x は機体全体(1 が普段、0 で消える)、y は砲の奥。
func set_lamps(power: Vector2) -> void:
    if power.is_equal_approx(_power):
        return
    _power = power
    if _lamps.is_empty():
        for mesh in meshes:
            for i in mesh.mesh.get_surface_count():
                var tint := mesh.get_active_material(i) as StandardMaterial3D
                if tint != null and tint.emission_enabled:
                    _lamps.append({"tint": tint, "albedo": tint.albedo_color, "energy": tint.emission_energy_multiplier, "core": tint.resource_name == "GlowCore"})
    for lamp in _lamps:
        var now := power.x * (power.y if lamp.core else 1.0)
        lamp.tint.albedo_color = Color(lamp.albedo * minf(now, 1.0), 1.0)
        lamp.tint.emission_energy_multiplier = lamp.energy * now
