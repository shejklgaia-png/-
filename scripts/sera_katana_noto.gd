extends RefCounted
## 刀の納刀。攻撃の終わりから、血振るい → 右肘を下へ曲げて柄を高く構え、切っ先を斜め後ろ下の鞘へ
## → 鞘が迎えに行く → 刀と鞘を一緒に引き寄せながら納め切る、までを1つの戻り動作として見せる。
## 鞘は左前腕の留め金 → 腕(Katana_l2) → 玉継手 → 台車 → レール → 鞘(Katana_l3) の順につながったまま動く。
## 玉継手は鞘の開きと、刃の向きに合わせる鞘の返しを受け持つ。
const Table = preload("res://assets/sera_katana_noto_v01.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const Fit = preload("res://scripts/sera_katana_fit.gd")
const Room = preload("res://scripts/sera_katana_room.gd")
const SplitJoints = preload("res://scripts/sera_split_joints.gd")
const PartTuning = preload("res://scripts/sera_part_tuning.gd")
const F1Arms = preload("res://scripts/sera_katana_noto_f1.gd")
const CLIPS := ["Katana_noto1", "Katana_noto2", "Katana_noto_iai", "Katana_noto_iai_back", "Katana_noto_heavy"]
## 刀を抜いたまま終わる技と、そこからつなぐ納刀。イアイの前と左右の派生は、技の中で納め終えている
const AFTER := {"Melee_katana": 0, "Melee_katana2": 1, "Claw_0_IAI_1": 2, "Claw_0_IAI_2": 2, "Claw_0_IAI_B": 3,
    "Claw_0_KHEAVY_1": 4, "Claw_0_KHEAVY_2": 4, "Claw_0_KHEAVY_3": 4, "Claw_0_KHEAVY_F": 4, "Claw_0_KHEAVY_F2": 4}
const STRIDE := 174
const FADE := 0.05
const COMBO_FADE := 0.09
## コンボの握りから納刀の握りへ、手の中で持ち直すコマ数
const REGRIP := 14.0
const TO_WAIT := 0.22
## 腕の先の玉継手の中心。鞘(Katana_l3)の座標での位置と、腕(Katana_l2)の座標での位置
const HUB := Vector3(0.4260906, 0.26, -0.182)
const HUB_ON_ARM := Vector3(0.4328996, 0.013, -0.018323)
const TRAVEL := 0.96
const SAYA := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(-0.8255, 0.247, -0.104))

var rig: Node3D
var bank: PackedByteArray
var column := {}
var joints := {}
var _names := {}
var carriages: Array[Node3D] = []
## 納刀の途中で次の攻撃へ移った時、抜いたままの刀で斬り始める
var held := false
## 「カチャリ」。はばきが鯉口に触れる「カ」から始まり、CLICK_LEAD コマ後の「チャ」で鍔が鞘口に着く
const CLICK_SOUND := "res://assets/sera_katana_noto_click_v02.wav"
const CLICK_LEAD := 4
var click_audio: AudioStreamPlayer
var _ringing := false
var _rung_at := 0.0

func install(owner_rig: Node3D) -> bool:
    rig = owner_rig
    bank = Marshalls.base64_to_raw(Table.DATA).decompress(Table.SIZE, FileAccess.COMPRESSION_GZIP)
    if bank.size() != Table.SIZE or Table.SIZE % STRIDE != 0 or CLIPS.size() != Table.HEADS.size():
        return false
    for uid: String in rig.bones:
        var bone: Node3D = rig.bones[uid]
        var at := Table.BONES.find(String(bone.name))
        if at >= 0:
            column[uid] = at * 8
            joints[String(bone.name)] = bone
            _names[String(bone.name)] = uid
    if column.size() != Table.BONES.size():
        return false
    for part in (joints["Katana_r_nukimi"] as Node3D).get_children():
        if part.has_meta("wr03_part") and String(part.get_meta("wr03_part")) == "Blade":
            _mounted = (part as Node3D).transform
    for part in (joints["Katana_l3"] as Node3D).get_children():
        if part.has_meta("wr03_part") and String(part.get_meta("wr03_part")) == "Carriage":
            carriages.append(part)
    if ResourceLoader.exists(CLICK_SOUND):
        click_audio = AudioStreamPlayer.new()
        click_audio.name = "KatanaNotoClick"
        click_audio.stream = load(CLICK_SOUND)
        click_audio.volume_db = -9.0
        rig.add_child(click_audio)
    for i in CLIPS.size():
        rig.animations[CLIPS[i]] = {"length": (Table.COUNT - 1) / Table.FPS, "looped": false,
            "last_key_time": (Table.COUNT - 1) / Table.FPS, "tracks": {}, "noto": i}
    return true

func fits(equipment: RefCounted) -> bool:
    if not HandRules.is_katana(String(equipment.call("current_for", "weapon_r"))):
        return false
    prepare(equipment)
    return _plain or (_plan != null and _plan.ready and _plan.sound)

# ---- 換装した機体への合わせ込み ------------------------------------------

## 1つの機体の組み合わせに合わせた答え
class Plan:
    var body: Fit.Body
    var xs: Array[PackedFloat64Array] = []
    var slopes: Array[PackedFloat64Array] = []
    var sound := false
    var ready := false
    var spent := 0
    var parts := [] # 避ける所。[一緒に避ける部位, 刀のどこを避けるか]
    func work(ghosts: Array) -> void:
        var began := Time.get_ticks_usec()
        for part: Array in parts:
            for limb: Array in part[0]:
                limb[0] = Room.points(limb[0])
        _avoid(ghosts)
        xs = Fit.solve(ghosts, body)
        # 線を動かすと当たり方も変わるので、解いた線でもう一度調べ、足りない分を足して解き直す
        for again in 2:
            if not _avoid(ghosts):
                break
            xs = Fit.solve(ghosts, body, xs)
        parts.clear()
        slopes = Fit.slopes(xs)
        sound = Fit.sound(xs, ghosts, body)
        spent = Time.get_ticks_usec() - began
    func _avoid(ghosts: Array) -> bool:
        var lines := Fit.lines(xs, ghosts, body).map(func(at: Array) -> Room.Line: return Room.Line.new(at[0], at[1]))
        var found := false
        for part: Array in parts:
            var room := Room.clear(part[0], lines, part[1])
            if not room.is_empty():
                body.room.append(room)
                found = true
        return found

## 線を合わせ始めるコマと、鞘に納めた後で待機の形へ返すコマ
const FIT_IN := [26.0, 54.0]
const FIT_OUT := [126.0, 162.0]
const HELD_AT := Vector3(0.105, -0.122, 0.068) # 標準機の手の中の刀
const GRIP := Vector3(0.013, 0.013, -0.039)
var _worn: Array = []
var _f1: F1Arms # F1の腕を付けている時だけ
var _settled_at := -1
var _plain := true # 標準機と同じ寸法なので、表のままでよい
var _plan: Plan
var _plans := {}
var _ghosts: Array = []
var _task := -1
var _solving: Plan

func _notification(what: int) -> void:
    if what == NOTIFICATION_PREDELETE and _task >= 0:
        WorkerThreadPool.wait_for_task_completion(_task)
        _task = -1

## 装備が変わったら、裏で答えを出しておく
func prepare(equipment: RefCounted) -> void:
    if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
        WorkerThreadPool.wait_for_task_completion(_task)
        _task = -1
        _solving.ready = true
        _solving = null
    var worn: Array = ["torso", "arms", "legs", "head"].map(func(slot: String) -> String: return String(equipment.call("current_for", slot)))
    if worn != _worn:
        _worn = worn
        _plan = null
        _plain = false
        _settled_at = Engine.get_process_frames() + 2 # 部品の座り直しが済んでから測る
    if _settled_at >= 0 and Engine.get_process_frames() >= _settled_at:
        _settled_at = -1
        var body := _measure(equipment)
        _plain = body == null
        if body != null:
            var key := "/".join(PackedStringArray(worn))
            if not _plans.has(key):
                _plans[key] = Plan.new()
                (_plans[key] as Plan).body = body
                (_plans[key] as Plan).parts = _obstacles()
            _plan = _plans[key]
    if _plan != null and not _plan.ready and _task < 0:
        if _ghosts.is_empty():
            for key in Fit.KEYS:
                _ghosts.append(_ghost_at(key))
        _solving = _plan
        _task = WorkerThreadPool.add_task(_plan.work.bind(_ghosts))

func _ghost_at(frame: int) -> Fit.Ghost:
    var row := _row(1, frame)
    var q := func(label: String) -> Quaternion: return _turn(row + Table.BONES.find(label) * 8)
    return Fit.ghost(q.call("UpperArm_L"), q.call("Forearm_L"), q.call("Katana_l2"), q.call("Katana_l3"), _vector(row + 166, 0.00005),
        q.call("UpperArm_R"), q.call("Forearm_R"), q.call("Hand_R"), bank.decode_s16(row + 172) * 0.00005)

func _elbow_spec(side: String) -> Dictionary:
    var profile: Dictionary = SplitJoints.PROFILES.get(_worn[1], {}).get("elbow", {})
    var mirror := Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
    var bone: Node3D = joints["Forearm_" + side]
    return {"bind": (rig.equipment_handler.split_joints.source(bone) as Transform3D).origin, "near": profile.get("near", Vector3.ZERO) * mirror,
        "far": profile.get("far", Vector3.ZERO) * mirror, "share": profile["share"][0] if profile.has("share") else 0.5,
        "axis": (joints["Hand_" + side] as Node3D).position.normalized()}

func _reach_of(spec: Dictionary, turn: Quaternion) -> Vector3:
    return Fit.elbow_at(spec.bind, spec.near, spec.far, spec.share, turn, spec.axis)

func _uid(label: String) -> String:
    return _names[label]

## 胸から見た、上腕の付け根の座標系(肩の部品のつながりは胴によって違う)
func _pad(side: String) -> Transform3D:
    var chest: Node3D = joints["Chest"]
    var node := (joints["UpperArm_" + side] as Node3D).get_parent() as Node3D
    var frame := Transform3D.IDENTITY
    while node != null and node != chest:
        frame = node.transform * frame
        node = node.get_parent() as Node3D
    return frame.orthonormalized()

func _shoulder(side: String) -> Vector3:
    return _pad(side) * (joints["UpperArm_" + side] as Node3D).position

func _measure(equipment: RefCounted) -> Fit.Body:
    var body := Fit.Body.new()
    # 待機の姿勢の途中で測るので、肩の上げ下げと、微調整で動かした分は除く
    var pads: Array = ["L", "R"].map(func(side: String) -> Vector3:
        var upper: Node3D = joints["UpperArm_" + side]
        var tuning: RefCounted = equipment.get("part_tuning")
        return tuning.call("untuned_place", upper.get_parent()) + tuning.call("untuned_place", upper))
    body.left = pads[0]
    body.right = pads[1]
    var bent := _ghosts_bend()
    body.upper_l = _reach_of(_elbow_spec("L"), bent[0]).length()
    body.upper_r = _reach_of(_elbow_spec("R"), bent[1]).length()
    body.lower_r = (joints["Hand_R"] as Node3D).position.length()
    body.grip = equipment.call("katana_grip") - ModularArmor.RIGHT_GRIP
    var turns := []
    if equipment.get("r24_motion_active"):
        var poses: Array = Fit.KEYS.map(func(key: int) -> Array:
            return ["Torso", "Chest"].map(func(label: String) -> Quaternion: return turn(_uid(label), 1, key / Table.FPS)))
        var sway: Array = equipment.call("r24_shoulder_sway", poses)
        body.girdle = sway.map(func(by: Array) -> Array: return [body.left + by[0], body.right + by[1]])
        turns = sway.map(func(by: Array) -> Array: return [by[2], by[3]])
    _f1 = null
    if _worn[1] == "C" and equipment.get("preview_arm_adapter") != null:
        _f1 = F1Arms.new(self, equipment.get("preview_arm_adapter"))
        _f1.measure(body, turns)
    return null if _worn.all(func(id: String) -> bool: return id == "WHT") else body

## 頭・胴・左脚の、いま見えている部品の形と、要所ごとの置き場所
func _obstacles() -> Array:
    var pose := func(label: String, stage: int, key: int) -> Transform3D:
        return Transform3D(Basis(turn(_uid(label), stage, key / Table.FPS)), (joints[label] as Node3D).position)
    var head := []
    var chest := []
    var belly := []
    var limb := []
    for key in Fit.KEYS:
        head.append([pose.call("Neck", 1, key) * pose.call("Head", 1, key)])
        chest.append([Transform3D.IDENTITY])
        belly.append([(pose.call("Chest", 1, key) as Transform3D).affine_inverse()])
        limb.append([1, 2].map(func(stage: int) -> Transform3D:
            return (pose.call("Torso", stage, key) * pose.call("Chest", stage, key)).affine_inverse() * pose.call("Thigh_L", stage, key)))
    return [[[[_shape_of("Head", []), head], [_shape_of("Chest", ["Neck", "UpperArm_L", "UpperArm_R"]), chest], [_shape_of("Torso", ["Chest"]), belly]], Room.SWORD],
        [[[_shape_of("Thigh_L", ["LowerLeg_L"]), limb]], Room.SHEATH]]

func _shape_of(label: String, but: Array) -> Array:
    var bone: Node3D = joints[label]
    var out := []
    for piece: MeshInstance3D in bone.find_children("*", "MeshInstance3D", true, false):
        if piece.mesh == null or not piece.is_visible_in_tree() \
                or but.any(func(other: String) -> bool: return (joints[other] as Node3D).is_ancestor_of(piece)):
            continue
        var place := Transform3D.IDENTITY
        var node: Node3D = piece
        while node != bone:
            place = node.transform * place
            node = node.get_parent() as Node3D
        out.append([place, piece.mesh.get_faces()])
    return out

func _ghosts_bend() -> Array:
    return [Quaternion(Vector3.UP, -1.6), Quaternion(Vector3.UP, 1.6)]

## いまの1コマを、この機体の腕に合わせ直す。関節の調整が済んだ後、二重関節へ配分する前に呼ぶ。
## 納めた後は、手を放した時の直し方(角の差)を薄めながら、待機の形へ返す
func conform() -> void:
    if rig == null:
        return
    _eased = 0.0
    _fit()
    if leads() and not _plain and rig.clip_time * Table.FPS < FIT_IN[1]:
        _off_floor()

## 血振るいの刃先が床へ入る機体(背の低い胴など)では、腕を曲げ直さず、肩からわずかに持ち上げる
func _off_floor() -> void:
    var line: float = (rig.get_parent() as Node3D).global_position.y + rig.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
    var low: Vector3 = rig.equipment_handler.part_tuning.edge_low()
    var need: float = PartTuning.soften(line + PartTuning.BLADE_GAP - low.y) if is_finite(low.y) else 0.0
    if need <= 0.0:
        return
    var upper: Node3D = joints["UpperArm_R"]
    var hand: Node3D = joints["Hand_R"]
    var pivot: Vector3 = upper.global_position if _f1 == null else _f1.shoulder("R")
    var out := low - pivot
    var lift := Basis(out.cross(Vector3.UP).normalized(), need / maxf(Vector2(out.x, out.z).length(), 0.5))
    if _f1 != null:
        _f1.lift("R", lift, lift * hand.global_basis.orthonormalized())
    else:
        upper.global_basis = lift * upper.global_basis

func _fit() -> void:
    if not rig.current_clip in CLIPS or rig.clip_time * Table.FPS < FIT_OUT[0]:
        _parting.clear()
    if _plan == null or not _plan.ready or not rig.current_clip in CLIPS:
        return
    var frame: float = rig.clip_time * Table.FPS
    var weight := smoothstep(FIT_IN[0], FIT_IN[1], frame) * (1.0 - smoothstep(FIT_OUT[0], FIT_OUT[1], frame))
    var stage: int = CLIPS.find(rig.current_clip)
    if _f1 != null:
        if weight > 0.0 or frame > FIT_OUT[0]:
            _f1.conform(stage, frame, weight, _plan)
        return
    if weight <= 0.0:
        if frame > FIT_OUT[0] and stays_on_hilt(stage):
            _follow_hilt(stage, frame)
        return
    var saya: Node3D = joints["Katana_l3"]
    var slide := _slide_of(saya)
    if frame <= FIT_OUT[0] or _parting.is_empty():
        var held_at := minf(frame, FIT_OUT[0])
        var goal := _aim(stage, held_at)
        # 装備の都合で開いてある腕も含めて、いまの角からの差で直す
        for label: String in MOVED:
            _parting[label] = (joints[label] as Node3D).quaternion.inverse() * (goal[label] as Quaternion)
        _parting["slide"] = goal["slide"] - slide
    for label: String in MOVED:
        var bone: Node3D = joints[label]
        bone.quaternion = (bone.quaternion * Quaternion.IDENTITY.slerp(_parting[label], weight)).normalized()
    # 鞘は玉継手につながったまま、台車の滑りだけを混ぜる
    slide += float(_parting["slide"]) * weight
    saya.position = Fit.HUB + Basis(saya.quaternion) * (Vector3(slide, 0, 0) - Fit.SEC)
    if frame > FIT_OUT[0] and stays_on_hilt(stage):
        _follow_hilt(stage, frame)

## コンボの構えへ戻る納刀は、鳴った後も手を柄から離さない
func stays_on_hilt(stage: int) -> bool:
    return Table.TAILS[stage] > 0

## 鞘に納まった刀の柄を、標準機と同じ握りで持つ右手
func _hold_hilt(g: Fit.Ghost, case_turn: Basis, mouth: Vector3, grip: Vector3) -> Fit.Pose:
    var turned := case_turn * Fit.SAYA * g.saya.transposed()
    var p := Fit.Pose.new()
    p.hand_turn = turned * g.hand_turn
    p.hand = mouth + turned * (g.hand - g.mouth) - p.hand_turn * grip
    return p

## イアイの構えへ沈む間は、手を柄から離さない。鞘の動いた先へ、標準機と同じ握りのまま右手を付いて行かせる
func _follow_hilt(stage: int, frame: float) -> void:
    var g := _shape(stage, frame)
    var body := _frame_body()
    var spec := _elbow_spec("L")
    var part := func(label: String) -> Basis: return Basis((joints[label] as Node3D).quaternion)
    var upper: Basis = _pad("L").basis * part.call("UpperArm_L")
    var fore: Basis = upper * part.call("Forearm_L")
    var carry: Basis = fore * part.call("Katana_l2")
    var case_turn: Basis = carry * part.call("Katana_l3")
    var mouth: Vector3 = body.left + upper * _reach_of(spec, (joints["Forearm_L"] as Node3D).quaternion) + fore * Fit.MOUNT \
        + carry * (joints["Katana_l3"] as Node3D).position + case_turn * Fit.SAYA_AT
    var p := _hold_hilt(g, case_turn, mouth, body.grip)
    var goal := {}
    for again in 3:
        Fit.lead_right(p, g, body)
        _place_right(p, g, body, goal)
    for label: String in goal:
        (joints[label] as Node3D).quaternion = (goal[label] as Basis).get_rotation_quaternion()

const MOVED := ["UpperArm_L", "Forearm_L", "Katana_l2", "Katana_l3", "UpperArm_R", "Forearm_R", "Hand_R"]
var _parting := {} # 直す量(角の差)。手を放した後は、最後の値を薄めていく
var _eased := 0.0 # 腕の短い機体で、抜いた刀を鞘口へ近づけた長さ

func _shape(stage: int, frame: float) -> Fit.Ghost:
    var t := frame / Table.FPS
    var at := func(label: String) -> Quaternion: return turn(_uid(label), stage, t)
    return Fit.ghost(at.call("UpperArm_L"), at.call("Forearm_L"), at.call("Katana_l2"), at.call("Katana_l3"), _between(stage, t, 166, 0.00005),
        at.call("UpperArm_R"), at.call("Forearm_R"), at.call("Hand_R"), gap(stage, t))

## いまのコマの寸法。肩の位置は、胴によって動く
func _frame_body() -> Fit.Body:
    var body := Fit.Body.new()
    body.left = _shoulder("L")
    body.right = _shoulder("R")
    body.grip = _plan.body.grip
    body.lower_r = (joints["Hand_R"] as Node3D).position.length()
    body.upper_l = _plan.body.upper_l
    body.upper_r = _plan.body.upper_r
    return body

## 決まった手と肘から、右腕の関節の向きを出す。二重関節の肘は曲げるほど付け根がずれるので、長さも測り直す
func _place_right(p: Fit.Pose, g: Fit.Ghost, body: Fit.Body, goal: Dictionary) -> void:
    var palm: Vector3 = (joints["Hand_R"] as Node3D).position
    var spec := _elbow_spec("R")
    var fore := Basis(Quaternion((g.fore_r * palm).normalized(), (p.hand - p.elbow_r).normalized())) * g.fore_r
    var upper := _upper(p.elbow_r - body.right, fore, 1.0, spec, g.upper_r)
    body.upper_r = _reach_of(spec, (upper.transposed() * fore).get_rotation_quaternion()).length()
    goal["UpperArm_R"] = _pad("R").basis.transposed() * upper
    goal["Forearm_R"] = upper.transposed() * fore
    goal["Hand_R"] = fore.transposed() * p.hand_turn

## 標準機の1コマから、この機体の腕の角を出す
func _aim(stage: int, frame: float) -> Dictionary:
    var g := _shape(stage, frame)
    var body := _frame_body()
    var left := _elbow_spec("L")
    var x := Fit.at(frame, _plan.xs, _plan.slopes)
    var p: Fit.Pose
    var upper := Basis.IDENTITY
    var out := {}
    for again in 3:
        p = Fit.close(x, g, body)
        upper = _upper(p.elbow - body.left, p.fore, -1.0, left, g.upper)
        body.upper_l = _reach_of(left, (upper.transposed() * p.fore).get_rotation_quaternion()).length()
        _place_right(p, g, body, out)
    var carry := Basis(Vector3.UP, p.a1)
    _eased = x[11]
    out["UpperArm_L"] = _pad("L").basis.transposed() * upper
    out["Forearm_L"] = upper.transposed() * p.fore
    out["Katana_l2"] = carry
    out["Katana_l3"] = (p.fore * carry).transposed() * p.case_turn
    for label: String in out:
        out[label] = (out[label] as Basis).get_rotation_quaternion()
    out["slide"] = p.slide
    return out

func _slide_of(saya: Node3D) -> float:
    return Fit.SEC.x - (Transform3D(Basis(saya.quaternion), saya.position).affine_inverse() * Fit.HUB).x

func guides_arms() -> bool:
    return leads() and rig.clip_time * Table.FPS < FIT_OUT[0]

## 納刀の間は、肘を曲げた時の手の位置を納刀の側で決める
func leads() -> bool:
    return rig != null and rig.current_clip in CLIPS

## 肘の軸(上腕のY)を、上腕と前腕の作る面に直角に置いた上腕の向き
## 腕が伸び切りに近い所では、標準機の上腕の向きに寄せて、軸が裏返らないようにする
func _upper(way: Vector3, fore: Basis, side: float, spec: Dictionary, model: Basis) -> Basis:
    var along := way.normalized()
    var near := Quaternion((model.x * side).normalized(), along) * model.y
    var hinge := along.cross(fore.x * side) * side + near * 0.05
    hinge = (hinge - along * along.dot(hinge)).normalized()
    var turn := Basis(along * side, hinge, (along * side).cross(hinge)).orthonormalized()
    for again in 3:
        var tip := turn * _reach_of(spec, (turn.transposed() * fore).get_rotation_quaternion())
        turn = Basis(Quaternion(tip.normalized(), along)) * turn
    return turn

func _row(stage: int, frame: int) -> int:
    return ((Table.HEADS[stage] if frame < Table.HEAD else Table.TAILS[stage]) + frame) * STRIDE

func _vector(at: int, unit: float) -> Vector3:
    return Vector3(bank.decode_s16(at), bank.decode_s16(at + 2), bank.decode_s16(at + 4)) * unit

func _turn(at: int) -> Quaternion:
    return Quaternion(bank.decode_s16(at), bank.decode_s16(at + 2), bank.decode_s16(at + 4), bank.decode_s16(at + 6)).normalized()

func owns(uid: String) -> bool:
    return column.has(uid)

func turn(uid: String, stage: int, t: float) -> Quaternion:
    var frame := clampf(t * Table.FPS, 0.0, Table.COUNT - 1.0)
    var first := floori(frame)
    var at: int = column[uid]
    return _turn(_row(stage, first) + at).slerp(_turn(_row(stage, mini(first + 1, Table.COUNT - 1)) + at), frame - first)

func _between(stage: int, t: float, offset: int, unit: float) -> Vector3:
    var frame := clampf(t * Table.FPS, 0.0, Table.COUNT - 1.0)
    var first := floori(frame)
    return _vector(_row(stage, first) + offset, unit).lerp(_vector(_row(stage, mini(first + 1, Table.COUNT - 1)) + offset, unit), frame - first)

## 基準位置からの移動量
func offset(uid: String, stage: int, t: float) -> Vector3:
    var bone: Node3D = rig.bones[uid]
    if bone == joints["Waist"]:
        return _between(stage, t, 160, 0.0001) - (rig.bind_positions[uid] as Vector3)
    if bone == joints["Katana_l3"]:
        return _between(stage, t, 166, 0.00005) - (rig.bind_positions[uid] as Vector3)
    if bone == joints["Katana_r_nukimi"]:
        return HELD_AT - (rig.bind_positions[uid] as Vector3)
    return Vector3.ZERO

func gap(stage: int, t: float) -> float:
    var frame := clampf(t * Table.FPS, 0.0, Table.COUNT - 1.0)
    var first := floori(frame)
    return lerpf(bank.decode_s16(_row(stage, first) + 172), bank.decode_s16(_row(stage, mini(first + 1, Table.COUNT - 1)) + 172), frame - first) * 0.00005

## 技の終わりに右手が持っている刀を、そのまま引き継ぐ
func take_over(stage: int) -> void:
    _regrip = false
    if stage >= 2:
        var blade: MeshInstance3D = rig.twin_arms.held_blade()
        if blade != null:
            _taken = (joints["Hand_R"] as Node3D).global_transform.affine_inverse() * blade.global_transform * _mounted.affine_inverse()
            _regrip = true

## 相手が急に動いても、納刀の足場ごと一度に向き直らないよう、機体の向きだけを少し遅らせて追う
const TURN := 11.0
var _faced := 0.0
var _lag := 0.0
var _lag_speed := 0.0
func turn_lag(delta: float) -> float:
    var yaw: float = (rig.get_parent() as Node3D).global_rotation.y
    if rig.clip_time <= delta * 1.5:
        _lag = rig.rotation.y
        _lag_speed = 0.0
    else:
        _lag = wrapf(_lag + _faced - yaw, -PI, PI)
    _faced = yaw
    var pull := -TURN * TURN * _lag - 2.0 * TURN * _lag_speed
    _lag_speed += pull * minf(delta, 0.05)
    _lag += _lag_speed * minf(delta, 0.05)
    return _lag

## 納刀から別の動作へ移る時。ヘビィも、納めた後は納めた構えで待つ
func part_ways() -> void:
    rig.twin_arms.stowed = CLIPS.find(rig.current_clip) == CLIPS.size() - 1 and not drawn(rig.clip_time)
    rig.twin_arms.rest = 0.0

var _regrip := false
var _taken := Transform3D.IDENTITY

func drawn(t: float) -> bool:
    return t < Table.CLICK / Table.FPS - 0.00001

func landed(t: float) -> bool:
    return t >= Table.LAND / Table.FPS

## 納め切る前に別の動作へ移った時は、鳴り始めた音も止める
func _ring() -> void:
    var closing: bool = rig.current_clip in CLIPS and rig.clip_time >= (Table.CLICK - CLICK_LEAD) / Table.FPS - 0.00001
    if closing != _ringing and click_audio != null and click_audio.is_inside_tree():
        if closing:
            click_audio.play()
        elif drawn(_rung_at):
            click_audio.stop()
    _ringing = closing
    if closing:
        _rung_at = rig.clip_time

## 関節をすべて決めた後に、台車を腕の先へ置き、刀身を鞘の軸へそろえる
func settle() -> void:
    if rig == null: # 展示の機体。鞘も台車も、もとの位置のまま
        return
    prepare(rig.equipment_handler)
    _ring()
    if carriages.is_empty() and not rig.current_clip in CLIPS:
        return
    var saya: Node3D = joints["Katana_l3"]
    var slide := clampf(HUB.x - (saya.transform.affine_inverse() * HUB_ON_ARM).x, 0.0, TRAVEL)
    for carriage in carriages:
        carriage.position = Vector3(-slide, 0.0, 0.0)
    if rig.current_clip in CLIPS:
        var t: float = rig.clip_time
        var frame := t * Table.FPS
        rig.twin_arms.hide_katana()
        if _regrip and frame < REGRIP:
            var hilt: Node3D = joints["Katana_r_nukimi"]
            hilt.transform = _taken.interpolate_with(hilt.transform, smoothstep(0.0, REGRIP, frame))
        if frame >= Table.ALIGN and drawn(t):
            var stage: int = CLIPS.find(rig.current_clip)
            var blade: Node3D = joints["Katana_r_nukimi"]
            var pulled := gap(stage, t) - _eased
            var target := saya.global_transform * SAYA * Transform3D(Basis.IDENTITY, Vector3(Table.LIFT * pow(clampf(pulled / 0.35, 0.0, 1.0), 1.5), 0, pulled)) * _mounted.affine_inverse()
            blade.global_transform = target
var _mounted := Transform3D.IDENTITY
