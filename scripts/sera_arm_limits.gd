extends RefCounted
## 手首と前腕を、人の範囲に収める。武器の位置と向き、肩、握る場所は動かさない。
## 動きが書いた骨の回転は変えず、sera_split_joints.gd の配分の直前に足して、次の姿勢の前に外す。
## 大剣と長剣は、表（柄まわり、肘、斜めの握り、柄を持つ重さ）を時刻で読む。
## ノーマルは機体ごとの assets/arm_turns.gd、ヘヴィ・フロウ・ロイヤルは全機で共通の assets/arm_turns_combo.gd。
## 表の無い武器の空いた手は、手首の折れだけを戻す。
const Data = preload("res://assets/arm_turns.gd")
const Combos = preload("res://assets/arm_turns_combo.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const GRIP := Vector3(0.131, -0.052, 0.0) # 手首から見た、握った物の中心
const TILT := deg_to_rad(22.0) # 柄が指先の側へ傾いて握られている、いつもの角度
const FREE := deg_to_rad(50.0) # 空いた手の、手首の折れの上限
const TWIST := deg_to_rad(75.0) # 空いた手の、前腕のねじれの上限
const RATE := 60.0 # 表の1秒あたりの数
const FOLLOW := 0.045 # 表の切り替わりをなだらかにする時間(秒)
const REACH := ["ROYAL"] # 伸び切っていた腕を縮めない連撃。大剣は、新しい動きに合わせて足す
const NEAR := Vector2(0.075, 0.13) # 柄が手のひらの中心からここまで離れるまでは、持っている手。ここから先は、離した手(m)
const ROLL := deg_to_rad(2400.0) # 上腕に足すひねりの速さの上限(1秒あたり)
const SLIDE := 0.12 # 柄に沿って手をずらす上限(m)
const LONG := Vector2(0.86, 0.95) # 腕の伸び(届く長さとの比)がこの間から上なら、縮めない
const ENDS := Vector2(-0.40, 0.02) # ずらした後も、手のひらはこの間に置く(m)

var _now := {}
var _clock := 0
static var _opened: Dictionary = {}

func apply(rig: Node3D, nodes: Dictionary, source: Dictionary, weapon: String, arms: String, held: Array) -> void:
    var tables: Variant = null
    var stance: Array = []
    var own: Array = [{}, {}]
    if HandRules.weapon_class(weapon) in ["GREAT", "LONG"] and Data.TURNS.has(arms):
        var combo := HandRules.combo_for(weapon)
        if combo == "":
            tables = Data.TURNS[arms]
        else:
            tables = Combos.TURNS.get(combo)
            stance = (Data.STANCES.get(arms, {}) as Dictionary).get(combo, [])
            own = (Combos.OWN.get(arms, {}) as Dictionary).get(combo, own)
    var free_left: bool = weapon in ["PBA", "PBB", "PBC", "PBD", "PBE", "PBF"]
    if tables == null and not free_left:
        _now.clear()
        return
    var ticks := Time.get_ticks_usec()
    var span := minf((ticks - _clock) * 0.000001, 0.1)
    var pull := 1.0 - exp(-span / FOLLOW)
    _clock = ticks
    var clip := String(rig.get("current_clip"))
    for side: String in ["R", "L"]:
        if tables == null and side == "R":
            continue
        var goal := Vector4(0.0, 0.0, 0.0, 0.0)
        if tables != null:
            goal = _read(tables[0 if side == "R" else 1], own[0 if side == "R" else 1], clip, float(rig.get("clip_time")), stance[0 if side == "R" else 1] if not stance.is_empty() else [])
        var turn: Vector4 = _now.get(side, goal)
        turn = turn.lerp(goal, 1.0 if rig.has_meta(&"arm_limits_exact") else pull)
        _now[side] = turn
        var spot: Array = Data.GRIPS.get(arms, [GRIP.x, GRIP.y, GRIP.x, GRIP.y])
        var k := 0 if side == "R" else 2
        var hold := Vector3(spot[k] * (1.0 if side == "R" else -1.0), spot[k+1], 0.0)
        if held.is_empty() or not HandRules.combo_for(weapon) in REACH:
            _now.erase("aim" + side)
            _now.erase("roll" + side)
            _turn(nodes, source, side, turn, hold, held)
            continue
        var aim := _aim(nodes["UpperArm_" + side], nodes["Forearm_" + side], nodes["Hand_" + side], _now.get("aim" + side, Vector3.ZERO))
        _now["aim" + side] = aim
        var to := _seat(nodes["Hand_" + side], held[0], hold)
        _turn(nodes, source, side, turn, hold, held, aim, to.x, to.y, 0.0 if rig.has_meta(&"arm_limits_exact") else ROLL * span)

## 肘を張る向き。腕が伸び切って決まらないコマは、前のコマの向きを使う（使わないと、肘が1コマで反対へ飛ぶ）
static func _aim(upper: Node3D, fore: Node3D, hand: Node3D, last: Vector3) -> Vector3:
    var up := upper.transform.basis.orthonormalized()
    var elbow := up * fore.position
    var way := (elbow + up * fore.transform.basis.orthonormalized() * hand.position).normalized()
    var off := elbow - way * elbow.dot(way)
    last -= way * last.dot(way)
    if last.length_squared() < 1e-6:
        return off.normalized()
    return last.normalized().lerp(off.normalized(), smoothstep(0.02, 0.08, off.length())).normalized()

## 柄のどこを握っているか(剣から見た場所、m)と、握っている重さ
static func _seat(hand: Node3D, sword: Node3D, hold: Vector3) -> Vector2:
    var way := sword.global_basis.z.normalized()
    var palm := hand.global_transform.orthonormalized() * hold
    var along := (palm - sword.global_position).dot(way)
    var gap := (sword.global_position + way * along - palm).length()
    return Vector2(along, (1.0 - smoothstep(NEAR.x, NEAR.y, gap)) * (1.0 - smoothstep(0.12, 0.18, absf(along - clampf(along, ENDS.x + 0.06, ENDS.y - 0.04)))))

## 機体だけの表は、読み込みを軽くするため、値に130を足した1バイトずつの文字で持つ（重さは10倍）。使う時に戻す
static func _open(text: String) -> Array:
    if not _opened.has(text):
        var raw := Marshalls.base64_to_raw(text); var row := []
        for i in raw.size():
            row.append((raw[i] - 130) * (0.1 if i % 4 == 3 else 1.0))
        _opened[text] = row
    return _opened[text]

static func _read(table: Dictionary, own: Dictionary, clip: String, t: float, stance: Array) -> Vector4:
    if clip.begins_with("Claw_0_"):
        clip = clip.trim_prefix("Claw_0_")
    elif clip.begins_with("Claw_Return_"):
        clip = "<" + clip.trim_prefix("Claw_Return_")
    if own.has(clip):
        table = {clip: _open(own[clip])}
    if not table.has(clip):
        # ヘヴィとフロウの構えは、機体ごとに待機、走り、ブーストの3つ
        var h: Array = table.hold if stance.is_empty() else stance[1 if clip.begins_with("run") else 2 if clip.begins_with("Boost") else 0]
        return Vector4(h[0], h[1], h[2], 1.0)
    var row: Array = table[clip]
    var last := row.size() / 4 - 1
    var at := clampf(t * RATE, 0.0, last)
    var a := int(at) * 4
    var b := mini(int(at) + 1, last) * 4
    return Vector4(row[a], row[a+1], row[a+2], row[a+3]).lerp(Vector4(row[b], row[b+1], row[b+2], row[b+3]), at - int(at))

## 柄のまわりと斜めに、part の割合だけ回した手の向き
static func _held(basis: Basis, turn: Vector4, part: float, s: float, shaft: Vector3) -> Basis:
    return basis * Basis(shaft, deg_to_rad(turn.x * part) * s) * Basis(Vector3(0, 1, 0), deg_to_rad(turn.z * part) * s)

func _turn(nodes: Dictionary, source: Dictionary, side: String, turn: Vector4, hold: Vector3, held: Array, aim := Vector3.ZERO, seat := 0.0, mine := 0.0, room := 0.0) -> void:
    var upper: Node3D = nodes["UpperArm_" + side]
    var fore: Node3D = nodes["Forearm_" + side]
    var hand: Node3D = nodes["Hand_" + side]
    var s := 1.0 if side == "R" else -1.0
    var root := upper.transform
    root.basis = root.basis.orthonormalized()
    var elbow := root * fore.transform
    elbow.basis = elbow.basis.orthonormalized()
    var wrist := elbow * hand.transform
    wrist.basis = wrist.basis.orthonormalized()
    var grip := wrist * hold
    # 手から見た柄の軸。剣が手から離れている間は、いつもの握りの傾きを使う
    var shaft := Vector3(-sin(TILT) * s, 0.0, cos(TILT))
    if not held.is_empty() and turn.w > 0.5:
        var now: Vector3 = (hand.global_basis.orthonormalized().inverse() * (held[0] as Node3D).global_basis.z).normalized()
        if absf(now.z) > 0.5:
            shaft = now * signf(now.z)
    var short := fore.position.length()
    var long := hand.position.length()
    # 握りの中心を動かさずに、手を柄のまわりと斜めに回す。腕が伸び切る所では、届く所まで回し方を減らす
    var reach := clampf((wrist.origin - root.origin).length(), (short + long) * 0.995, (short + long) * 0.9999)
    var part := 1.0
    if (grip - _held(wrist.basis, turn, 1.0, s, shaft) * hold - root.origin).length() > reach:
        part = 0.0
        for i in range(1, 7):
            var more := part + pow(0.5, i)
            if (grip - _held(wrist.basis, turn, more, s, shaft) * hold - root.origin).length() <= reach:
                part = more
    var basis := _held(wrist.basis, turn, part, s, shaft)
    var at := grip - basis * hold - root.origin
    # 伸び切っていた腕は縮めない（当たる瞬間に肘が曲がると弱く見える）
    var span := (wrist.origin - root.origin).length()
    var least := minf(span * smoothstep(LONG.x, LONG.y, span / (short + long)), reach) if aim != Vector3.ZERO else 0.0
    if mine > 0.0 and (at.length() > reach or at.length() < least):
        # 届かない所と、伸び切っていた腕が縮む所は、柄に沿って持ち替える
        var rail := (upper.get_parent() as Node3D).global_basis.orthonormalized().inverse() * (held[0] as Node3D).global_basis.z.normalized()
        var near := at.dot(rail)
        var want := clampf(at.length(), least, reach)
        var slide := -near + (-1.0 if near < 0.0 else 1.0) * sqrt(maxf(near * near - at.length_squared() + want * want, 0.0))
        at += rail * clampf(slide, clampf(ENDS.x - seat, -SLIDE, 0.0), clampf(ENDS.y - seat, 0.0, SLIDE)) * minf(absf(near) / 0.05, 1.0) * mine
    var way := at.normalized()
    var far := clampf(at.length(), least, reach)
    at = way * far
    var pole := aim if aim != Vector3.ZERO else elbow.origin - root.origin
    pole = (pole - way * pole.dot(way))
    if pole.length_squared() < 1e-10:
        return
    pole = pole.normalized().rotated(way, deg_to_rad(turn.y) * s)
    var deep := (far * far + short * short - long * long) / (2.0 * far)
    var joint := way * deep + pole * sqrt(maxf(short * short - deep * deep, 0.0))
    var fold := (at - joint).normalized()
    # 空いた手は、手首の折れと前腕のねじれを戻す
    var tip := basis.x * s
    var bent := tip.angle_to(fold)
    var over := maxf(bent - FREE, 0.0) * (1.0 - turn.w)
    if over > 0.001:
        basis = Basis(tip.cross(fold).normalized(), over) * basis
        tip = basis.x * s
    var plane := joint.normalized().cross(fold)
    if turn.w < 1.0 and plane.length() > 0.1:
        var back := (Quaternion(tip, fold) * basis.y)
        var spun := (plane.normalized() * s).signed_angle_to(back, fold)
        var extra := (absf(spun) - TWIST) * signf(spun)
        if absf(spun) > TWIST:
            basis = Basis(fold, -extra * (1.0 - turn.w) * smoothstep(0.1, 0.3, plane.length())) * basis
    # 上腕: 肘へ向け直し、曲げる軸を肘の曲がる向きへ合わせる
    var old_up := (elbow.origin - root.origin).normalized()
    var new_up := joint.normalized()
    var arm := Basis(Quaternion(old_up, new_up)) * root.basis
    var old_n := old_up.cross(elbow.basis.x * s)
    var new_n := new_up.cross(fold)
    var roll := 0.0
    if old_n.length() > 0.02 and new_n.length() > 0.02:
        var carried := Quaternion(old_up, new_up) * old_n.normalized()
        roll = carried.signed_angle_to(new_n.normalized(), new_up) * smoothstep(0.05, 0.3, minf(old_n.length(), new_n.length()))
    # 腕が伸び切る所では、ひねりの向きが1コマで裏返る。肩当てが跳ねないように、足すひねりの速さに上限を付ける
    if room > 0.0:
        var was: float = _now.get("roll" + side, roll)
        roll = was + clampf(wrapf(roll - was, -PI, PI), -room, room)
        _now["roll" + side] = wrapf(roll, -PI, PI)
    arm = Basis(new_up, roll) * arm
    # 前腕: 手首へ向け、ひねりは手の甲に合わせる（元の、手首の側のひねりは残す）
    var level := Basis(Quaternion((wrist.basis.x * s).normalized(), (elbow.basis.x * s).normalized())) * wrist.basis
    var keep := level.y.signed_angle_to(elbow.basis.y, elbow.basis.x)
    var line := Basis(Quaternion((basis.x * s).normalized(), fold)) * basis
    var bone := Basis(line.x.normalized(), keep) * line
    var carry: Array = []
    var pieces := held if side == "R" else [] # 剣は右手に付いているので、右手を回した分を戻す
    for piece: Node3D in pieces:
        carry.append(piece.global_transform)
    for node: Node3D in [upper, fore, hand] + pieces:
        if not source.has(node):
            source[node] = node.transform
    upper.basis = arm
    fore.basis = arm.transposed() * bone
    hand.basis = bone.transposed() * basis
    for i in carry.size():
        pieces[i].global_transform = carry[i]
