extends Node3D
## 白い大型機4体(H・B・G・I)の機体。関節の階層に硬い部品が付く形で、骨(スキン)はない。
## +Z が正面、床は Y=0。機体を進めるのは戦闘側で、ここは姿勢と、動作が決める移動の道筋を持つ。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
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
var _paths := {}
## 動作の外でも動かし続ける部品の、動かす前の姿勢 [回転, 位置]。次の動作へは、ここからつなぐ
var _plain := {}


func load_model(kind: String, clips: Array, anchor_height: float) -> bool:
    var path := MODEL % kind
    # PCKの更新ではGLBのまま（縮めてあることもある）届く。取り込み済みの時だけ場面として読む。
    if FileAccess.file_exists(path):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        if parser.append_from_buffer(GlbFile.bytes(path), path.get_base_dir(), state) == OK:
            # 振りの速い所が角ばらないよう、毎秒60コマで焼く
            model = parser.generate_scene(state, Travel.FPS) as Node3D
            _paths = Travel.read(state)
    if model == null and ResourceLoader.exists(path, "PackedScene"):
        var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null:
        return false
    name = "QuartetActor"
    add_child(model)
    # 姿勢はコマごとに決めるので、描画の補間はしない。枠線はいまの姿勢で描かれるため、補間すると速い振りで面だけが遅れてずれる
    model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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


## 動作の中のその時刻までに進んだ量。x 左、y 左回り(ラジアン)、z 前。
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths[clip], time) if _paths.has(clip) else Vector3.ZERO


## lean は推力の向きへの傾き(ラジアン。x で前、y で左)。
func apply_pose(clip: String, time: float, link: float, lean: Vector2 = Vector2.ZERO) -> void:
    _plain.clear()
    if _current != clip:
        _player.play(_names[clip], 0.0)
        _current = clip
    # 動作に入っていない関節は基準姿勢へ戻す。戻さないと、前の動作の曲げが残る。
    for i in _joints.size():
        _joints[i].transform = _rest[i]
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
    if not _turns.is_empty():
        _blend(link)
    if not lean.is_zero_approx():
        var hips: Node3D = _by_name["Hips"]
        _note(hips)
        hips.quaternion = Quaternion.from_euler(Vector3(lean.x, 0.0, -lean.y)) * hips.quaternion


func _blend(link: float) -> void:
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


## いまの姿勢を控える。次の apply_pose() はそこから滑らかにつなぐ。
func capture_link() -> void:
    _blended = 0.0
    _turns.resize(_joints.size())
    _shifts.resize(_joints.size())
    for i in _joints.size():
        var node := _joints[i]
        var kept: Array = _plain.get(node, [node.quaternion, node.position])
        _turns[i] = kept[0]
        _shifts[i] = kept[1]


func _note(node: Node3D) -> void:
    if not _plain.has(node):
        _plain[node] = [node.quaternion, node.position]


## 部品の向き way(部品から見た向き)を goal へ寄せる。limit は動かしてよい角度。
func aim(part: String, way: Vector3, goal: Vector3, weight: float, limit: float = PI) -> void:
    var node: Node3D = _by_name[part]
    var now := (node.global_basis * way).normalized()
    var want := (goal - node.global_position).normalized()
    var angle := now.angle_to(want)
    var axis := now.cross(want)
    if weight > 0.0 and angle > 0.001 and axis.length_squared() > 0.000001:
        node.global_basis = Basis(axis.normalized(), minf(angle, limit) * weight) * node.global_basis


## 本体から離れて動く部品(浮遊砲、飛んだ角)を、床の上の位置と向きで置く。
func place(part: String, at: Transform3D) -> void:
    var node: Node3D = _by_name[part]
    _note(node)
    node.global_transform = at


func whole(part: String) -> Transform3D:
    return (_by_name[part] as Node3D).global_transform


## 床の影を落とす中心。傾いたり倒れたりして機体が横へずれても、影が離れない。
func middle() -> Vector3:
    var sum := Vector3.ZERO
    for part: String in ["Hips", "Chest", "Shin_L", "Shin_R"]:
        sum += whole(part).origin
    return sum / 4.0


## 部品が収まる所。動作の中で部品が飛んでいる間も、付け根の側から求める。
func socket(part: String) -> Transform3D:
    var node: Node3D = _by_name[part]
    return (node.get_parent() as Node3D).global_transform * _rest[_joints.find(node)]


## 部品に付いた点の、いまの位置。
func point(part: String, local: Vector3) -> Vector3:
    return (_by_name[part] as Node3D).global_transform * local
