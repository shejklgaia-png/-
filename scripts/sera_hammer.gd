extends "res://scripts/sera_wr05.gd"
## 両手のハンマー。大剣と同じ全身姿勢の経路に、ハンマー専用の動きの表を渡す。
## 1段目は追尾接近の姿勢から始まり、3段目が終わるまで両足を床に着けない。着地は戻りだけ。
const Poses = preload("res://assets/hammer/poses.gd")
const SETS := HandRules.HAMMERS
const STRIKES := ["Hammer_01", "Hammer_02", "Hammer_03"]
# 大きな頭が足や床に当たらないよう、この動きの間も両手の構えのまま持つ
const HELD := ["Step_R", "Step_L", "Backstep", "Frontstep", "Jump", "Kick_b", "Damageknock", "Blowback", "Knockdown", "Falldown"]
const BACKS := ["Hammer_Return_01", "Hammer_Return_02", "Hammer_Return_03"]
const FPS := 60.0
# 打撃面の、先の縁と手元の縁(ハンマーの座標)。当たり判定と軌跡に使う
const FACE_TIP := Vector3(0.0, -0.45, 1.33)
const FACE_BASE := Vector3(0.0, -0.45, 0.73)
# 右手と左手が握る場所(ハンマーの座標)。黒い握りの中で、柄の端が体に当たりにくい所
const RIGHT_HOLD := Vector3(0.0, 0.0, -0.10)
const LEFT_HOLD := Vector3(0.0, 0.0, -0.335)
# 噴射口の位置(先の側と手元の側)と、段ごとの噴射の始まりと終わり(コマ)
const NOZZLES := [Vector3(0.0, 0.49, 1.3577), Vector3(0.0, 0.49, 0.7097)]
const BURN := [Vector2(3.0, 17.0), Vector2(5.0, 22.0), Vector2(30.0, 43.0)]
const BURN_LENGTH := [1.0, 1.0, 1.35]
static var bank := PackedByteArray()
var rest := 0.0 # 待機に入ってからの秒
var beat := 0.0 # 攻撃の段の中の、いまのコマ
var phase := -1 # いまの段。攻撃の本体でない時は -1
var _rise := 0.0
var _long_arms := false
var short_by := Vector3.ZERO # 標準の右腕では届かない分(胸の座標)。F1の腕だけが、ここまで伸ばす
var _fresh := true

static func is_hammer(set_id: String) -> bool:
    return set_id in SETS

func install(bones: Dictionary, register: Callable) -> void:
    if bank.is_empty():
        bank = Marshalls.base64_to_raw(Poses.FRAMES)
    for uid in bones:
        var bone: Node3D = bones[uid]
        var label := String(bone.name)
        var col := Poses.JOINTS.find(label.trim_prefix("Bird_"))
        if col < 0 or label == "Sword" or (joints.has(label) and not label.begins_with("Bird_")):
            continue
        columns[uid] = col * 8
        if label.begins_with("Bird_"):
            continue
        joints[label] = bone
        if label in LEG_JOINTS:
            _legs[col * 8] = true
        if label in ARM_NAMES:
            arm_columns[uid] = col * 8
    if not joints.has("Hand_R"):
        return
    for set_id: String in SETS:
        var asset := load_mesh("res://models/modular/%s_Blade.glb" % set_id)
        if asset == null:
            push_warning("Missing hammer: " + set_id)
            continue
        _add_blade(set_id, set_id + "_Blade", asset, register)
    if blades.is_empty():
        return
    sword = blades.values()[0]
    tip = FACE_TIP
    base = FACE_BASE
    sample(0.0)
    mount("WHT")

func select(set_id: String) -> void:
    short_by = Vector3.ZERO
    var next: MeshInstance3D = blades.get(set_id)
    if next == null or next == sword:
        return
    stop_jets()
    next.transform = sword.transform
    sword = next

func install_clips(clips: Dictionary) -> void:
    for i in STRIKES.size():
        var seconds := float(Poses.LENGTH[i]) / FPS
        clips[STRIKES[i]] = {"length": seconds, "last_key_time": seconds, "looped": false, "tracks": {}, "heavy_stage": i}
        seconds = float(Poses.TOTAL[i] - Poses.LENGTH[i]) / FPS
        clips[BACKS[i]] = {"length": seconds, "last_key_time": seconds, "looped": false, "tracks": {}, "heavy_return": i}

func _seek(row: float) -> void:
    row = clampf(row, 0.0, float(Poses.COUNT - 1))
    a = floori(row) * Poses.STRIDE
    b = mini(ceili(row), Poses.COUNT - 1) * Poses.STRIDE
    weight = row - floorf(row)
    landing_mix = -1.0
    return_progress = -1.0

func sample(f: float) -> void:
    frame = f
    phase = -1
    _fresh = true
    _seek(f)

# 待機のゆれ。0秒は構えそのものなので、攻撃の戻りとつながる。最後の行の次は、最初の行へ戻す
func sample_idle() -> void:
    sample(0.0)
    var row := fposmod(rest * Poses.IDLE_FPS, float(Poses.IDLE_LENGTH))
    _seek(float(Poses.IDLE) + row)
    if floori(row) == Poses.IDLE_LENGTH - 1:
        b = Poses.IDLE * Poses.STRIDE

func sample_still(label: String) -> void:
    sample(0.0)
    rest = 0.0
    _seek(float(Poses.STILLS[label]))

# 待機・走行・ブーストは構えが違うので、いま見えている腕と握りから持ち替える
const SHIFT_SECONDS := 0.24
var _shift := 1.0
var _shift_arms := {}
var _shift_mount := Transform3D.IDENTITY

func begin_shift() -> void:
    _shift = 0.0
    _shift_mount = sword.transform
    _shift_arms.clear()
    for label in ARM_NAMES:
        _shift_arms[joints[label]] = (joints[label] as Node3D).quaternion

# 持ち替えの進み具合を返す。握りも同じ割合で動かす
func shift(delta: float) -> float:
    if _shift >= 1.0:
        return 1.0
    _shift = minf(_shift + delta / SHIFT_SECONDS, 1.0)
    var mix := smoothstep(0.0, 1.0, _shift)
    sword.transform = _shift_mount.interpolate_with(sword.transform, mix)
    return mix

func shifted(joint: Node3D, target: Quaternion) -> Quaternion:
    if _shift >= 1.0 or not _shift_arms.has(joint):
        return target
    return (_shift_arms[joint] as Quaternion).slerp(target, smoothstep(0.0, 1.0, _shift))

# 攻撃の途中から走り出しても、腕は作ってある戻りの動きを続ける。戻りきってから、走る構えへ移る
const SETTLE_SPEED := 1.4
var settling := -1
var _settle_clock := 0.0

func begin_settle(clip: String, seconds: float) -> void:
    settling = STRIKES.find(clip)
    _settle_clock = 0.0
    if settling < 0:
        settling = BACKS.find(clip)
        _settle_clock = seconds

func settle(delta: float) -> bool:
    _settle_clock += delta * SETTLE_SPEED
    var past := _settle_clock * FPS
    if past >= float(Poses.TOTAL[settling] - Poses.LENGTH[settling]):
        settling = -1
        begin_shift()
        return false
    sample(0.0)
    _seek(float(Poses.START[settling] + Poses.LENGTH[settling]) + past)
    return true

func sample_stage(stage: int, seconds: float) -> void:
    rest = 0.0
    if stage != phase:
        # 次の段を遅く押した時も、いま見えている高さから続ける
        phase = stage
        _fresh = true
    beat = clampf(seconds * FPS, 0.0, float(Poses.LENGTH[stage]))
    _seek(float(Poses.START[stage]) + beat)
    frame = 1.0 + beat

func sample_return(stage: int, seconds: float) -> void:
    rest = 0.0
    phase = -1
    beat = clampf(float(Poses.LENGTH[stage]) + seconds * FPS, 0.0, float(Poses.TOTAL[stage]))
    _seek(float(Poses.START[stage]) + beat)
    frame = 1.0 + beat

func _quat(k: int) -> Quaternion:
    return Quaternion(bank.decode_s16(k), bank.decode_s16(k + 2),
        bank.decode_s16(k + 4), bank.decode_s16(k + 6)).normalized()

func _delta(k: int) -> Vector3:
    return Vector3(bank.decode_s16(k), bank.decode_s16(k + 2), bank.decode_s16(k + 4)) / 32767.0

func _scalar(offset: int) -> float:
    return lerpf(bank.decode_s16(a + offset), bank.decode_s16(b + offset), weight) * 0.001

func waist() -> Vector3:
    return _delta(a + 160).lerp(_delta(b + 160), weight)

func shoulder_offset(_bone: Node3D) -> Vector3:
    return Vector3.ZERO

# 靴底と床のすき間
func clearance() -> float:
    return _scalar(166)

# 作った動きの中での、体の上下
func lift() -> float:
    return _scalar(168)

# 空中では、体の上下は作ったとおりに動かし、脚の長さが違う機体で出る高さの差だけをゆっくり追わせる。
# 床に近いほど足の裏へ正確に合わせる。target は足の裏から決めた高さ、ground は靴底が床に触れる高さ
func ease_height(last: float, target: float, ground: float, delta: float) -> float:
    var rise := lift()
    if _fresh:
        _rise = rise
        _fresh = false
    var gap := maxf(0.0, clearance()) # 着地の直前に、作った動きのほうが先に床へ届く時がある
    var pace := lerpf(40.0, 5.0, smoothstep(0.0, 0.16, gap))
    var drift := lerpf(last - _rise, target - rise, 1.0 - exp(-pace * delta))
    _rise = rise
    return maxf(drift + rise, ground + minf(gap, 0.12))

# 振り切りで槌の頭が床へ入る機体では、握りを上げて床の手前で止める。的の高さへ合わせるのは sera_strike_aim.gd
const AIM_SHIFT := 0.25
const AIM_TILT := 0.42
const FLOOR_Y := -0.0335
const FLOOR_SPARE := 0.03
# 槌の頭の中心と、打撃の向きの半分の長さ、丸い胴の半径
const HEAD := Vector3(0.0, 0.0, 1.034)
const HEAD_HALF := 0.49
const HEAD_ROUND := 0.455

# 槌の姿勢を、体の上下を含めた高さで見る
func _shown(rig: Node3D, hand: Transform3D) -> Transform3D:
    return rig.transform * rig.global_transform.affine_inverse() * (joints.Chest as Node3D).global_transform \
        * hand * sword.transform

func _face_height(rig: Node3D, hand: Transform3D) -> float:
    return (_shown(rig, hand) * FACE_TIP.lerp(FACE_BASE, 0.5)).y

# 打撃面を通したい高さ。直さない時は NAN
func aim_goal(rig: Node3D, hand: Transform3D) -> float:
    var held := _shown(rig, hand)
    var strike := absf(held.basis.y.normalized().y)
    var low := (held * HEAD).y - HEAD_HALF * strike - HEAD_ROUND * sqrt(maxf(0.0, 1.0 - strike * strike)) - FLOOR_Y
    return NAN if low >= FLOOR_SPARE else _face_height(rig, hand) + FLOOR_SPARE - low

# その高さにするために、握りを下げる量(x、m)と、足りない分だけ槌の頭を下へ傾ける角度(y、ラジアン)。上げる時は負
func aim_drop(rig: Node3D, hand: Transform3D, goal: float) -> Vector2:
    var over := _face_height(rig, hand) - goal
    if absf(over) < 0.004:
        return Vector2.ZERO
    var down := clampf(over * 0.5, -AIM_SHIFT, AIM_SHIFT)
    var slope := asin(clampf(_shown(rig, hand).basis.z.normalized().y, -1.0, 1.0))
    var level := asin(clampf(sin(slope) - (over - down) / (HEAD.z - RIGHT_HOLD.z), -1.0, 1.0))
    return Vector2(down, clampf(slope - level, -AIM_TILT, AIM_TILT))

func planted_weight() -> float:
    return 1.0

# F1の腕は標準の腕より長く、左手は f1_candidate_preview.gd が柄へ直接届かせる。右手を左へ寄せる調整はしない
func mount(arms: String) -> void:
    super(arms)
    _long_arms = arms == "C"

func fit_grasp(amount: float) -> void:
    if not _long_arms:
        super(amount)

# 左手は柄から離さない(大剣の左手の強さの表は、ハンマーの行では読まない)
func offhand_grasp_weight() -> float:
    return 1.0

# 右手は柄から離さない
func right_released() -> float:
    return 0.0

func _swing_from_shoulder() -> bool:
    return false

# 握る場所は動かない。0はハンマーの原点を右手のどこに置くか、6は左手のひら、12は左手が握る場所
func _grasp_sample(offset: int) -> Vector3:
    match offset:
        0: return RIGHT - sword.quaternion * RIGHT_HOLD
        6: return LEFT
        _: return LEFT_HOLD

# 指は構えの握りのまま
func finger_pose(side: String, digit: int) -> Transform3D:
    var at := _digit_offset(0, side, digit)
    return Transform3D(Basis(_digit_rotation(at)), _digit_position(at))

func finger_delta_angle(_side: String, _digit: int) -> float:
    return 0.0

func exhibit(arms: String) -> void:
    sample_still("nexus")
    for label in ARM_NAMES:
        (joints[label] as Node3D).quaternion = rotation(Poses.JOINTS.find(label) * 8)
    mount(arms)
    fit_grasp(1.0)

# 打撃面の反対側にある2つの噴射口から吹く。面を前へ押し出す向き
func _install_jets() -> void:
    _jets = Node3D.new()
    _jets.name = "HammerExhaust"
    for label in ["sera_no_view_edges", "sera_skip_common_id_outline", "FX_NO_OUTLINE"]:
        _jets.set_meta(label, true)
    sword.add_child(_jets)
    for place: Vector3 in NOZZLES:
        var nozzle := Node3D.new()
        nozzle.position = place
        nozzle.basis = Basis(Vector3.RIGHT, -PI * 0.5)
        _jets.add_child(nozzle)
        _flames.append(Exhaust.attach_tube(nozzle, 0.070, 0.80, Color("#2f9bffc8"), 0.0))
        _flames.append(Exhaust.attach_tube(nozzle, 0.038, 0.52, Color("#c9f3ffe0"), 2.1))

func present_jets(stage: int) -> void:
    if stage < 0:
        stop_jets()
        return
    var burn: Vector2 = BURN[stage]
    var strength := smoothstep(burn.x, burn.x + 3.0, beat) * (1.0 - smoothstep(burn.y, burn.y + 5.0, beat))
    if strength <= 0.0:
        stop_jets()
        return
    if not is_instance_valid(_jets):
        _install_jets()
    elif _jets.get_parent() != sword:
        _jets.reparent(sword, false)
    _jets.show()
    for nozzle: Node3D in _jets.get_children():
        nozzle.scale.z = BURN_LENGTH[stage] * (0.18 + 0.82 * strength)
    for flame in _flames:
        flame.set_shader_parameter("strength", strength)
