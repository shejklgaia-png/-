extends Node3D
## 白い大型機4体(H・B・G・I)の機体。関節の階層に硬い部品が付く形で、骨(スキン)はない。
## 動作はGLBの中の7種。+Z が正面、床は Y=0。機体を進めるのは戦闘側で、ここは姿勢だけを持つ。
const MODEL := "res://quartet_gate/SERA_BOSS_%s.glb"
var model: Node3D
var meshes: Array[MeshInstance3D] = []
var _names := {}
var _player: AnimationPlayer
var _current := ""
var _joints: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _turns: Array[Quaternion] = []
var _shifts: Array[Vector3] = []
var _blended := 0.0
var _by_name := {}


func load_model(kind: String, clips: Array, anchor_height: float) -> bool:
    var path := MODEL % kind
    # PCKの更新では生のGLBが届く。取り込み済みの時だけ場面として読む。
    if FileAccess.file_exists(path):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        if parser.append_from_buffer(FileAccess.get_file_as_bytes(path), path.get_base_dir(), state) == OK:
            model = parser.generate_scene(state) as Node3D
    if model == null and ResourceLoader.exists(path, "PackedScene"):
        var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null:
        return false
    name = "QuartetActor"
    add_child(model)
    model.position.y = -anchor_height
    for node in model.find_children("*", "", true, false):
        if node is AnimationPlayer:
            _player = node
        elif node is MeshInstance3D:
            continue
        elif node is Node3D:
            _joints.append(node)
            _rest.append(node.transform)
            _by_name[String(node.name)] = node
    for joint in _joints:
        _merge(joint)
    if _player == null or meshes.is_empty() or not _by_name.has("Hips"):
        return false
    for clip in _player.get_animation_list():
        _names[String(clip).trim_suffix("-loop")] = clip
    for clip: String in clips:
        if not _names.has(clip):
            push_error("QUARTET: model %s lacks the clip %s" % [kind, clip])
            return false
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    return true


## 1つの関節に付いた部品を、材質ごとに1つの面へまとめる。部品どうしは動かないので見た目は同じで、描画の回数だけが減る。
func _merge(joint: Node3D) -> void:
    var parts: Array[MeshInstance3D] = []
    for child in joint.get_children():
        if child is MeshInstance3D:
            parts.append(child)
    if parts.is_empty():
        return
    var tools := {}
    for part in parts:
        for s in part.mesh.get_surface_count():
            var paint := part.get_active_material(s)
            if not tools.has(paint):
                tools[paint] = SurfaceTool.new()
            (tools[paint] as SurfaceTool).append_from(part.mesh, s, part.transform)
    var whole := ArrayMesh.new()
    for paint: Material in tools:
        var tool: SurfaceTool = tools[paint]
        tool.set_material(paint)
        tool.commit(whole)
    for part in parts:
        joint.remove_child(part)
        part.free()
    var body := MeshInstance3D.new()
    body.name = String(joint.name) + "_Body"
    body.mesh = whole
    joint.add_child(body)
    meshes.append(body)


func clip_length(clip: String) -> float:
    return _player.get_animation(_names[clip]).length


## lean は移動の向きへの傾き(ラジアン。x で前、y で左)。
func apply_pose(clip: String, time: float, link: float, lean: Vector2 = Vector2.ZERO) -> void:
    if _current != clip:
        _player.play(_names[clip], 0.0)
        _current = clip
    # 動作に入っていない関節は基準姿勢へ戻す。戻さないと、前の動作の曲げが残る。
    for i in _joints.size():
        _joints[i].transform = _rest[i]
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
    if not lean.is_zero_approx():
        var hips: Node3D = _by_name["Hips"]
        hips.quaternion = Quaternion.from_euler(Vector3(lean.x, 0.0, -lean.y)) * hips.quaternion
    if _turns.is_empty():
        return
    if link >= 1.0:
        _turns.clear()
        _shifts.clear()
        return
    var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
    _blended = maxf(_blended, link)
    for i in _joints.size():
        _turns[i] = _turns[i].slerp(_joints[i].quaternion, share)
        _shifts[i] = _shifts[i].lerp(_joints[i].position, share)
        _joints[i].quaternion = _turns[i]
        _joints[i].position = _shifts[i]


## 見えている姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    _turns.resize(_joints.size())
    _shifts.resize(_joints.size())
    for i in _joints.size():
        _turns[i] = _joints[i].quaternion
        _shifts[i] = _joints[i].position


## 部品の向き way(部品から見た向き)を goal へ寄せる。limit は動かしてよい角度。
func aim(part: String, way: Vector3, goal: Vector3, weight: float, limit: float = PI) -> void:
    var node: Node3D = _by_name.get(part)
    if node == null or weight <= 0.0:
        return
    var now := (node.global_basis * way).normalized()
    var want := (goal - node.global_position).normalized()
    var angle := now.angle_to(want)
    var axis := now.cross(want)
    if angle < 0.001 or axis.length_squared() < 0.000001:
        return
    var turn := Basis(axis.normalized(), minf(angle, limit) * weight)
    node.global_basis = turn * node.global_basis


## 部品に付いた点の、いまの位置。
func point(part: String, local: Vector3) -> Vector3:
    return (_by_name[part] as Node3D).global_transform * local
