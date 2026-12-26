extends Node3D
## バイクマンの機体。待機モーションだけを繰り返す。+Z が正面、床は Y=0。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://bikeman_gate/BIKEMAN.glb"
const IDLE := "Idle"
var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var meshes: Array[MeshInstance3D] = []


func load_model(anchor_height: float) -> bool:
    # PCKの更新ではGLBのまま（縮めてあることもある）届く。取り込み済みの時だけ場面として読む。
    if FileAccess.file_exists(MODEL):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        if parser.append_from_buffer(GlbFile.bytes(MODEL), MODEL.get_base_dir(), state) == OK:
            model = parser.generate_scene(state, Travel.FPS) as Node3D
    if model == null and ResourceLoader.exists(MODEL, "PackedScene"):
        var scene := ResourceLoader.load(MODEL, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null:
        return false
    name = "BikemanActor"
    add_child(model)
    model.position.y = -anchor_height
    for node in model.find_children("*", "", true, false):
        if node is Skeleton3D:
            skeleton = node
        elif node is AnimationPlayer:
            player = node
        elif node is MeshInstance3D:
            # 枠線の複製も同じ骨で動かす。付けないと枠線だけ基準姿勢のまま残る。
            node.set_meta(&"sera_outline_share_skin", true)
            meshes.append(node)
    if skeleton == null or player == null or meshes.is_empty():
        return false
    for clip in player.get_animation_list():
        if String(clip).begins_with(IDLE):
            player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
            player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
            player.play(clip)
            player.advance(0.0)
            return true
    return false


func advance_idle(delta: float) -> void:
    player.advance(delta)


func bone_point(bone: String) -> Vector3:
    return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
