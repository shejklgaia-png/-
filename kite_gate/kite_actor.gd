extends Node3D
## One manual mixer for KITE's performances: its own basics and the attacks. +Z is authored forward and the
## floor is Y=0. The host owns world motion; clips move only the machine itself and carry their path alongside
## ("ride": left, up, ahead in metres, "turn": left turn in radians).
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://kite_gate/KITE.glb"
const BANK := "res://kite_gate/kite_motion_bank.res"
const HZ := 60.0
## 傾ける中心の高さ(的の原点から)。宙に浮く時は腰を中心に傾く
const WAIST := 1.35
const CLIPS := ["浮遊待機", "Hit", "Transform_Back", "登場", "Down", "下半身破壊", "片翼折れ", "片翼折れ・右", "両翼折れ", "よろけ・前", "よろけ・横", "よろけ・横・右", "よろけ・着地",
    "よろけ・平手", "よろけ・平手・右", "よろけ・払い", "よろけ・転輪",
    "翼薙ぎ", "翼薙ぎ・右", "杭落とし", "二段蹴り", "通過斬り", "弧斬り", "弧斬り・右", "返し斬り", "逆落とし", "天鉤", "天鉤・空振り",
    "後ろ蹴り", "爪の連打", "離脱", "錐揉み・昇", "錐揉み・穿", "錐揉み・連", "錐揉み・穿・返", "錐揉み・連・返",
    "転輪爪", "平手落とし", "平手落とし・左", "床払い", "低い突進", "低い突進・左"]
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
const Look = preload("res://kite_gate/kite_look.gd")
var look: Look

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
        var bytes := GlbFile.bytes(MODEL)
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
        # 枠線は「明示的に ON の一番近い親」だけを補間して描く。この機体は関節そのものが面なので、
        # 1つずつ ON にして、面と枠線を同じ瞬間の姿勢にそろえる
        part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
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
    var f := clampf(time * HZ, 0.0, rows.size() - 1)
    var k := floori(f)
    return lerpf(rows[k], rows[mini(k + 1, rows.size() - 1)], f - k)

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

## 登場の間だけ、機体を的の場所から離して見せる
func apply_shift(shift: Vector3) -> void:
    model.position = Vector3(shift.x, model.position.y, shift.z)

## 移動の加減速で機体を傾ける。x 前へ、y 機体の右へ(ラジアン)
func lean(tilt: Vector2) -> void:
    basis = Basis.from_euler(Vector3(tilt.x, 0.0, tilt.y))
    position = Vector3.UP * WAIST - basis * (Vector3.UP * WAIST)

## 関節の部品を、まとめた1枚で描く見た目に替える
func dress(fine: bool = false) -> void:
    look = Look.dress(model, model, "hi" if fine or Look.fine else "low")
    for spare: String in joints:
        if spare.ends_with("_torn") or spare == "Core":
            (joints[spare] as Node3D).visible = false

## 発光部の明るさ。1 が元のまま、0 で消える
func lamp(level: float) -> void:
    if look != null:
        look.lamp(level)

## 壊れた部位の姿に替える。形は残り、割れて飛んだ装甲(_chip)の下から、骨組みと配線(_torn)が見える(tools/kite/broken.py)
const SPLIT := {"lower": ["Thigh_L", "Thigh_R", "Shin_L", "Shin_R", "Skirt_R"], "wing_l": ["Wing_L", "Flap_L"], "wing_r": ["Wing_R", "Flap_R"], "chest": []}
## 丸ごと外れる小さな板。胸の板だけは、下から炉が出る
const LOOSE := {"lower": ["Skirt_L", "Calf_L"], "wing_l": ["WingLight_L"], "wing_r": ["WingLight_R"], "chest": ["Collar"]}
func tear(what: String) -> void:
    for key: String in SPLIT[what]:
        crack(key)
    for key: String in LOOSE[what]:
        (joints[key] as Node3D).visible = false
    if what == "chest":
        (joints.Core as Node3D).visible = true

## 1つの部品の装甲だけを割る
func crack(key: String) -> void:
    (joints[key + "_chip"] as Node3D).visible = false
    if joints.has(key + "_torn"):
        (joints[key + "_torn"] as Node3D).visible = true
