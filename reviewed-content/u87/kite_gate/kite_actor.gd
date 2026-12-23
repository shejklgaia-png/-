extends Node3D
## One manual mixer for KITE's performances: its own basics and the 14 attacks. +Z is authored forward and the
## floor is Y=0. The host owns world motion; clips move only the machine itself.
const MODEL := "res://kite_gate/KITE.glb"
const BANK := "res://kite_gate/kite_motion_bank.res"
const HZ := 60.0
const CLIPS := ["Idle", "Walk", "Hit", "Down", "Transform_Back",
    "浮遊・斜閃", "浮遊・銀弧", "浮遊・交差双閃", "前方着地打ち", "変形発進", "低空直線通過", "二方向の折り返し",
    "着地払い", "よろけ着地", "地上突進", "キリモミ・銀鷹", "螺旋上昇から低空突入", "サイドスライド",
    "天鉤・反転落とし", "天鉤・空振り"]
var model: Node3D
var joints := {}
var tips := {}
var markers: Array[Node3D] = []
var _parts: Array[Node3D] = []
var _source_pose: Array[Transform3D] = []
var _player: AnimationPlayer
var _bank: AnimationLibrary
var _infos: Dictionary
var _current := ""
var _time := -1.0
var _linked_last := false
var _blended := 0.0
var _floor_y := 0.0
var _lift := 0.0

func load_model(anchor_height: float) -> bool:
    if model != null:
        return false
    _bank = load(BANK) as AnimationLibrary
    if _bank == null:
        push_error("KITE motion bank is missing")
        return false
    for clip in CLIPS:
        if not _bank.has_animation(clip):
            push_error("KITE motion bank lacks " + clip)
            return false
    _infos = _bank.get_meta("clips")
    # PCK updates supply the raw GLB. Its own animations are never created:
    # the bank keeps every track, so no pose leaks from one clip to the next.
    if FileAccess.file_exists(MODEL):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        state.create_animations = false
        var bytes := FileAccess.get_file_as_bytes(MODEL)
        if parser.append_from_buffer(bytes, MODEL.get_base_dir(), state) == OK:
            model = parser.generate_scene(state) as Node3D
    if model == null and ResourceLoader.exists(MODEL, "PackedScene"):
        var scene := ResourceLoader.load(MODEL, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null:
        push_error("KITE model is missing")
        return false
    name = "KiteAttitude"
    add_child(model)
    for old in model.find_children("*", "AnimationPlayer", true, false):
        old.free()
    _floor_y = -anchor_height
    model.position.y = _floor_y
    var body := model.find_child("Body", true, false) as Node3D
    if body == null:
        push_error("KITE rig has no Body")
        return false
    _parts.append(body)
    for node in body.find_children("*", "Node3D", true, false):
        _parts.append(node as Node3D)
    for part in _parts:
        joints[String(part.name)] = part
    tips = _bank.get_meta("markers")
    for part_name: String in tips:
        if not joints.has(part_name):
            push_error("KITE rig does not contain " + part_name)
            return false
        var anchor := Marker3D.new()
        (joints[part_name] as Node3D).add_child(anchor)
        anchor.position = tips[part_name]
        markers.append(anchor)
    _player = AnimationPlayer.new()
    _player.name = "KiteMotion"
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    model.add_child(_player)
    _player.root_node = NodePath("..")
    return _player.add_animation_library(&"", _bank) == OK

func clip_length(clip: String) -> float:
    return float(_infos[clip].length)

## Baked 60 Hz path of one striking point, in model metres. Attacks only.
func clip_point(clip: String, time: float, key: String) -> Vector3:
    var points: PackedVector3Array = _infos[clip][key]
    var f := clampf(time * HZ, 0.0, points.size() - 1)
    var k := floori(f)
    return points[k].lerp(points[mini(k + 1, points.size() - 1)], f - k)

func clip_value(clip: String, time: float, key: String) -> float:
    var rows: PackedFloat32Array = _infos[clip][key]
    return rows[clampi(roundi(time * HZ), 0, rows.size() - 1)]

func apply_pose(clip: String, time: float, link: float = 1.0) -> void:
    if _player == null:
        return
    var t := clampf(time, 0.0, clip_length(clip) - 0.0001)
    if _current != clip or not is_equal_approx(t, _time) or _linked_last:
        if _current != clip:
            _player.play(StringName(clip), 0.0)
            _current = clip
        _player.seek(t, true, true)
        _time = t
        _linked_last = false
    if _source_pose.is_empty():
        return
    if link >= 1.0:
        _source_pose.clear()
        return
    # 見えている姿勢から少しずつ寄せる。元の姿勢を固定して混ぜると、逆さからの戻りで回る向きが途中で裏返る
    var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
    _blended = maxf(_blended, link)
    for i in _parts.size():
        _source_pose[i] = _source_pose[i].interpolate_with(_parts[i].transform, share)
        _parts[i].transform = _source_pose[i]
    _linked_last = true

## Remember the visible pose; the next apply_pose() eases out of it.
func capture_link() -> void:
    _blended = 0.0
    _source_pose.resize(_parts.size())
    for i in _parts.size():
        _source_pose[i] = _parts[i].transform

func apply_lift(lift: float) -> void:
    if not is_equal_approx(lift, _lift):
        _lift = lift
        model.position.y = _floor_y + lift

func set_broken_wings(left: bool, right: bool) -> void:
    (joints.Wing_L as Node3D).visible = not left
    (joints.Wing_R as Node3D).visible = not right
