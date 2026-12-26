extends Node3D
## ガトリングヘリの機体。動作はGLBに焼いたものを時刻で引く。+Zが正面、床はY=0。
## 回り続けるローターと銃身だけは動作から切り離し、ここで回す。動作が替わっても回転が途切れない。
const MODEL := "res://gheli_gate/GATLING_HELI.glb"
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const CLIPS := ["Hover", "Gatling_Sweep", "Arrive", "Gear_Up", "Gear_Down", "Hit", "Down"]
const ROTORS := ["MainRotor", "TailRotor"]
const BARRELS := {"Barrel_L": 1.0, "Barrel_R": -1.0}
## 胴の中心の高さ(床から)。飛ぶ向きへの傾きは、ここを軸にする。
const PIVOT := 3.0
var model: Node3D
var joints := {}
var meshes: Array[MeshInstance3D] = []
var rotor_speed := 1.0
var _parts: Array[Node3D] = []
var _source: Array[Transform3D] = []
var _player: AnimationPlayer
var _names := {}
var _rotor_track := {}
var _barrel_rest := {}
## 動作に書かれていない部品は、前の動作の姿勢を残さず元の位置へ戻す
var _rest: Array[Transform3D] = []
var _rotor_time := 0.0
var _barrel_angle := 0.0
var _anchor := 0.0
var _paths := {}
var _disc := Basis.IDENTITY
var _current := ""
var _blended := 0.0


func load_model(anchor_height: float) -> bool:
    # PCKの更新ではGLBのまま（縮めてあることもある）届く。取り込み済みの時だけ場面として読む。
    if FileAccess.file_exists(MODEL):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        if parser.append_from_buffer(GlbFile.bytes(MODEL), MODEL.get_base_dir(), state) == OK:
            model = parser.generate_scene(state, Travel.FPS) as Node3D
            _paths = Travel.read(state)
    if model == null and ResourceLoader.exists(MODEL, "PackedScene"):
        var scene := ResourceLoader.load(MODEL, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null:
        return false
    name = "HeliAttitude"
    add_child(model)
    _anchor = anchor_height
    model.position.y = -anchor_height
    for node in model.find_children("*", "", true, false):
        if node is AnimationPlayer:
            _player = node
        elif node is MeshInstance3D:
            meshes.append(node)
        elif node is Node3D:
            joints[String(node.name)] = node
    if _player == null or meshes.is_empty():
        return false
    for part in ROTORS + BARRELS.keys() + ["Body", "Muzzle_L", "Muzzle_R"]:
        if not joints.has(part):
            push_error("GATLING HELI rig lacks " + part)
            return false
    for clip in _player.get_animation_list():
        for wanted: String in CLIPS:
            if String(clip).trim_suffix("-loop") == wanted:
                _names[wanted] = clip
    if _names.size() != CLIPS.size():
        push_error("GATLING HELI lacks a motion")
        return false
    for part: String in BARRELS:
        _barrel_rest[part] = (joints[part] as Node3D).transform
    var free_spin: Array = ROTORS + BARRELS.keys()
    for wanted: String in CLIPS:
        var animation := _player.get_animation(_names[wanted])
        for i in animation.get_track_count():
            var leaf := String(animation.track_get_path(i)).get_file().get_slice(":", 0)
            if leaf in free_spin and animation.track_get_type(i) == Animation.TYPE_ROTATION_3D:
                if wanted == "Hover" and leaf in ROTORS:
                    _rotor_track[leaf] = i
                animation.track_set_enabled(i, false)
    for part: String in joints:
        if not part in free_spin:
            _parts.append(joints[part])
            _rest.append((joints[part] as Node3D).transform)
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    apply_pose("Arrive", 0.0, 1.0)
    spin(0.0, 0.0)
    return _rotor_track.size() == ROTORS.size()


func clip_length(clip: String) -> float:
    return _player.get_animation(_names[clip]).length


## 動作に付いている移動。x:左 y:左回り(ラジアン) z:前
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths[clip], time) if _paths.has(clip) else Vector3.ZERO


func apply_pose(clip: String, time: float, link: float) -> void:
    if _current != clip:
        _player.play(_names[clip], 0.0)
        _current = clip
    for i in _parts.size():
        _parts[i].transform = _rest[i]
    for part: String in BARRELS:
        (joints[part] as Node3D).position = (_barrel_rest[part] as Transform3D).origin
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
    if _source.is_empty():
        return
    if link >= 1.0:
        _source.clear()
        return
    var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
    _blended = maxf(_blended, link)
    for i in _parts.size():
        _source[i] = _source[i].interpolate_with(_parts[i].transform, share)
        _parts[i].transform = _source[i]


## 今見えている姿勢を覚える。次の apply_pose() はここから寄せていく。
func capture_link() -> void:
    _blended = 0.0
    _source.resize(_parts.size())
    for i in _parts.size():
        _source[i] = _parts[i].transform


## barrel は銃身の速さ(1で毎秒4回転)
func spin(delta: float, barrel: float) -> void:
    var base := _player.get_animation(_names["Hover"])
    _rotor_time = fposmod(_rotor_time + delta * rotor_speed, base.length)
    for part: String in _rotor_track:
        (joints[part] as Node3D).quaternion = base.rotation_track_interpolate(_rotor_track[part], _rotor_time)
    var mast := joints["MainRotor"] as Node3D
    mast.basis = _disc * mast.basis
    _barrel_angle = fposmod(_barrel_angle + delta * barrel * TAU * 4.0, TAU)
    for part: String in BARRELS:
        (joints[part] as Node3D).basis = (_barrel_rest[part] as Transform3D).basis * Basis(Vector3.BACK, _barrel_angle * float(BARRELS[part]))


## 飛ぶ向きへの傾きと、よろけの揺れ。x:機首下げ z:横の傾き(ラジアン)
func lean(pitch: float, roll: float, drop: float) -> void:
    var tilt := Basis.from_euler(Vector3(pitch, 0.0, roll))
    var pivot := Vector3.UP * (PIVOT - _anchor)
    transform = Transform3D(tilt, pivot - tilt * pivot + Vector3.DOWN * drop)


## 胴に対する回転翼の面の傾き(ラジアン)
func disc(pitch: float, roll: float) -> void:
    _disc = Basis.from_euler(Vector3(clampf(pitch, -0.14, 0.14), 0.0, clampf(roll, -0.14, 0.14)))


func muzzle(side: String) -> Transform3D:
    return (joints["Muzzle_" + side] as Node3D).global_transform


func body_point() -> Vector3:
    return (joints["Body"] as Node3D).global_position


func tail_point() -> Vector3:
    return (joints["TailRotor"] as Node3D).global_position
