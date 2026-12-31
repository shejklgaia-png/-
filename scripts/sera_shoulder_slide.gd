extends RefCounted
## 肩の3つの決まり。動きが書いた骨は変えず、sera_split_joints.gd の配分の前後に足し、次の姿勢の前に外す。見た目だけで、判定には使わない。
## 1. 肩アーマーは、胴体の左右の軸だけで回す。上腕を前後へ振った角度に従い、45度で緩く止まる。天面は横を向かない(2026-12-31 ユーザー指示)。
## 2. 引き出し。手が柄を正しく握る所まで、腕を伸ばしても届かない分だけ、腕の付け根(肩の骨)を胸から前・外・上へ出す。ガンプラの引き出し式の肩と同じ。
## 3. 握り直し。柄から離れた手を、剣を動かさずに柄へ戻す。
## 腕の機体が ROLL に無い時は、3つとも行わない(前の肩のまま)。肩の形は腕の装備で決まるので、混ぜた組でも腕の機体で決まる。
const Data = preload("res://assets/arm_turns.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")

## 肩アーマーを軸に付ける角度。腕を下ろした時に外側が下がる量(度)。動いている間は変わらない。
## 新しい機体は、頭と胸に当たらない角度を決めてから足す。まだ無い機体: ORG(上腕と頭に当たるので、前の肩のまま)
const ROLL := {
    "WHT": 0.0, "R07": 55.0, "AST": 31.0, "BAN": 0.0, "BEN": 26.0, "BLD": 37.64, "CRW": 0.0, "DME": 36.0, "DOM": 39.0, "FIN": 0.0, "FLR": 36.0, "GAI": 36.0,
    "HKG": 36.0, "HWK": 39.0, "IVR": 36.0, "KRG": 36.0, "MAR": 36.0, "MNO": 29.72, "NEON": 37.5, "OBS": 39.0, "PAK": 62.0, "RBA": 33.0, "RBC": 28.5, "RBH": 19.5,
    "RIN": 39.0, "RNG": 37.48, "S04": 0.0, "S13": 35.0, "SHR": 36.0, "SND": 39.0, "SOH": 36.0, "SPK": 33.63, "SUI": 36.0, "SWF": 39.0, "TIN": 0.0, "VAL": 39.0,
    "WHL": 40.01, "TAL": 34.87, "RBD": 22.5, "TWN": 36.0, "KAM": 36.0, "MAK": 36.0, "RAI": 31.7, "TAR": 27.3, "FUJ": 29.5, "D02": 0.0, "VSP": 0.0, "GRN": 25.0,
    "LPS": 55.0, "LNX": 36.0, "RBG": 24.5,
}
const LIGHT := {"WHT": 0.0, "D02": 0.0} # 通常版は肩の形がハイモデル版と違うので、角度も別。引き出しは、黒い関節の寸法が合わないので行わない
const NUDGE := {"DOM": 0.02, "OBS": 0.02, "MAK": 0.03, "TAL": 0.01, "SPK": 0.012, "SOH": 0.01, "RBD": 0.012, "GRN": 0.015, "LPS": 0.035, "LNX": 0.015, "RBG": 0.015} # 頭や胸、上腕に当たる機体だけ、軸の上で外へ寄せる量(m)
const FACE := {"RBG": 7.0, "LPS": -30.0} # 腕の軸のまわりに、付ける向きをずらす角度(度)。動いている間は変わらない
const LEAN := {"LPS": 40.0} # 付ける時に、外へ張り出した先を後ろへ向ける角度(度)。動いている間は変わらない。横へ長い形の張り出しを、前の肩と同じ向きに残す
const PIVOT := {"VSP": Vector3(0.0257, 0.0614, -0.0403)} # 胸の受けの軸で回す機体の、肩の骨から見た軸の場所（右、m）。受けが胸から離れない
const WHOLE := ["WHT", "D02", "FIN", "BAN", "TIN", "S04", "VSP"] # 肩の部品が1つで、肩ごと回す機体

## 部品を足さずに引き出せる機体と、黒い関節(sera_shoulder_link.gd)を足した2機。腕と胴の両方がここにある時だけ、付け根が動く。
## ほかの機体は、前へ出すと付け根に隙間が開く
const DRAWN := ["WHT", "R07", "AST", "BEN", "DME", "DOM", "GAI", "GRN", "HKG", "HWK", "LPS", "MAR", "OBS", "RBA", "RBG", "RBH", "RIN", "S13", "SHR", "SND", "SOH", "SPK", "SWF", "VAL", "TAL", "FIN", "S04"]
const LINKED := ["WHT", "R07"] # 黒い関節は、この機体どうしの寸法で作ってある
## 出せる上限(m)。x=外、-x=内、y=上、z=前。人の肩甲骨の動き(約9cm)と、ガンプラの引き出しの割合(腕の長さの約2割)から外れない
const MOST := Vector3(0.03, 0.03, 0.10)
const LEAST := Vector3(-0.03, -0.01, 0.0)
const CARRY := 0.06 # 大剣で斬る間、武器と両手ごと肩を前へ出す量(m)
const EASE := Vector3(0.45, 0.6, 1.0) # 前へ出しやすく、横と上は控えめ
const FULL := 0.9985 # 腕の届く長さに対する、伸ばす上限(ひじの曲がり約6度)
const SOFT := 0.015 # 伸び切る手前のこの長さ(m)から、なだらかに出始める
const HILT := Vector2(-0.385, 0.0) # 剣から見た、手を置く所の範囲(m)。柄頭の球を握らない
const PUSH := 0.06 # 握り直しで縮んだ腕を、武器ごと戻す上限(m)
const REACH_TOP := 0.02 # 伸び切っていた腕を縮めない連撃では、腕の向きの上限(sera_arm_limits.gd の ENDS)が手を置く所までを、柄として扱う
const STEP := 1.5 # 付け根の速さの上限(m/秒)。1コマで2.5cmまで
const REGRIP := 0.9 # 握り直す分が変わる速さの上限(m/秒)。1コマで1.5cmまで
const NEAR := Vector2(0.085, 0.13) # 柄が手のひらから、ここまで離れていたら握り直す。ここから先は、離した手


static var enabled := true # 切ると、全機が前の肩に戻る(比べる時に使う)
## 今のコマで出した量(胸の座標、m)。黒い関節が読む
var out := {"R": Vector3.ZERO, "L": Vector3.ZERO}
var drawn := false
var _hold := {"R": Vector3.ZERO, "L": Vector3.ZERO}
var _next := {"R": Vector3.ZERO, "L": Vector3.ZERO}
var _was := {"R": Vector3.ZERO, "L": Vector3.ZERO}
var _now := {"R": Vector3.ZERO, "L": Vector3.ZERO}
var _tick := -9
var _delta := 1.0
var _lead := Vector3.ZERO # 胸の座標
var _source := {}

## この腕の肩を、新しい決まりで動かすか
static func moves(arms: String) -> bool:
    return enabled and ROLL.has(arms)

static func roll_of(arms: String) -> float:
    return float(ROLL[arms]) if full(arms) else float(LIGHT[arms])

## 引き出しまで行う形か。セラホワイトと破損外装は、測ったハイモデル版だけ
static func full(id: String) -> bool:
    return not ModularArmor.HIGH_SOURCES.has(id) or ModularArmor.is_high(id)

const SPOTS := {"WHT": [0.112, -0.061], "R07": [0.1445, -0.066]}
static func spot(arms: String, side: String) -> Vector3:
    var s := 1.0 if side == "R" else -1.0
    if SPOTS.has(arms):
        return Vector3(float(SPOTS[arms][0]) * s, SPOTS[arms][1], 0.0)
    var row: Array = Data.GRIPS.get(arms, [0.131, -0.052, 0.131, -0.052])
    var k := 0 if side == "R" else 2
    return Vector3(float(row[k]) * s, row[k + 1], 0.0)

## 手のひらから柄までのずれ(全体の座標)と、握っている重さ
static func gap(hand: Transform3D, sword: Transform3D, hold: Vector3, top := HILT.y) -> Array:
    var way := sword.basis.z.normalized()
    var palm := hand * hold
    var along := (palm - sword.origin).dot(way)
    var off := sword.origin + way * along - palm
    var mine := (1.0 - smoothstep(NEAR.x, NEAR.y, off.length())) * (1.0 - smoothstep(0.05, 0.12, maxf(HILT.x - along, along - top)))
    off += way * (clampf(along, HILT.x, top) - along)
    return [off, mine]

static func _soft(x: float) -> float:
    # x が負なら0、正なら x に近づく、角の無い線
    return 0.0 if x <= -SOFT else x if x >= SOFT else (x + SOFT) * (x + SOFT) / (4.0 * SOFT)

func apply(nodes: Dictionary, source: Dictionary, arms: String, torso: String, held: Array, share: float, reach := false, stretch := 0.0) -> void:
    drawn = arms in DRAWN and torso in DRAWN and full(torso) and (arms == torso or not (arms in LINKED or torso in LINKED))
    _source = source
    out = {"R": Vector3.ZERO, "L": Vector3.ZERO}
    # 同じコマで何度呼ばれても、前のコマから数える
    var tick := Engine.get_process_frames()
    if tick != _tick:
        _delta = (nodes["Chest"] as Node3D).get_process_delta_time() if tick - _tick <= 2 else 1.0
        _hold = _next.duplicate()
        _was = _now.duplicate()
        _tick = tick
    _lead = Vector3(0.0, 0.0, -(CARRY if drawn else 0.0) * smoothstep(0.0, 1.0, share))
    var sword := held[0] as Node3D if not held.is_empty() else null
    var kept := sword.global_transform if sword != null else Transform3D.IDENTITY
    for side: String in ["R", "L"]:
        # 当てる腕を伸ばし切る間は、握り直しで縮む分だけ、武器ごと先へ送る。もう片方の手は、送った武器を握る
        kept.origin += _one(nodes, source, side, arms, sword, kept, reach, stretch if side == "R" else 0.0)
    if sword != null:
        if not source.has(sword):
            source[sword] = sword.transform
        sword.global_transform = Transform3D(kept.basis, kept.origin + (nodes["Chest"] as Node3D).global_basis.orthonormalized() * _lead)

func _one(nodes: Dictionary, source: Dictionary, side: String, arms: String, sword: Node3D, kept: Transform3D, reach: bool, stretch: float) -> Vector3:
    var s := 1.0 if side == "R" else -1.0
    var shoulder: Node3D = nodes["Shoulder_" + side]
    var upper: Node3D = nodes["UpperArm_" + side]
    var fore: Node3D = nodes["Forearm_" + side]
    var hand: Node3D = nodes["Hand_" + side]
    var chest := (shoulder.get_parent() as Node3D).global_transform.orthonormalized()
    var inv := chest.affine_inverse()
    var U := (inv * upper.global_transform).orthonormalized()
    var F := (inv * fore.global_transform).orthonormalized()
    var H := (inv * hand.global_transform).orthonormalized()
    var a := U.origin.distance_to(F.origin)
    var b := F.origin.distance_to(H.origin)
    if a < 0.01 or b < 0.01:
        return Vector3.ZERO
    var goal := H.origin
    if sword != null:
        var to := gap(chest * H, kept, spot(arms, side), REACH_TOP if reach else HILT.y)
        # 直す分は手から見た向きで持ち、少しずつ変える。手を離す技で、離れていく剣を手が追わない
        var turn := (chest.basis * H.basis).orthonormalized()
        var fix: Vector3 = turn.inverse() * (to[0] as Vector3) * float(to[1])
        if _delta < 0.2:
            var from: Vector3 = _hold[side]
            fix = from + (fix - from).limit_length(REGRIP * _delta)
        _next[side] = fix
        goal += inv.basis * (turn * fix + chest.basis * _lead)
    var push := Vector3.ZERO
    if stretch > 0.0:
        var line := goal - _lead - U.origin
        push = line.normalized() * clampf((H.origin - U.origin).length() - line.length(), 0.0, PUSH) * stretch
        goal += push
    push = chest.basis * push
    # 届かない分だけ出す
    var full := (a + b) * FULL
    var way := (goal - _lead - U.origin)
    var need := _soft(way.length() - full)
    var move := Vector3.ZERO
    if need > 1e-5:
        var n := way.normalized()
        # 胸の座標は x=右、-z=前。右肩の外は +x
        var want := way.length() - need # 出した後の、肩から手までの長さ
        for i in 6:
            var now := goal - _lead - (U.origin + move)
            var left := now.length() - want
            if left < 1e-5:
                break
            n = now.normalized()
            var step := Vector3(n.x * EASE.x, n.y * EASE.y, n.z * EASE.z)
            move += step * (left / maxf(step.dot(n), 0.05))
            move = _fit(move, s)
    if _lead.z != 0.0:
        move = _fit(move + _lead, s)
    if move.length() < 1e-5 and goal.distance_to(H.origin) < 1e-5 and (_was[side] as Vector3).length() < 1e-5:
        _now[side] = Vector3.ZERO
        return push
    if _delta < 0.2:
        var last: Vector3 = _was[side]
        move = last + (move - last).limit_length(STEP * _delta)
    if not drawn:
        move = Vector3.ZERO
    _now[side] = move
    out[side] = Vector3(move.x * s, move.y, -move.z)
    for node: Node3D in [shoulder, upper, fore, hand]:
        if not source.has(node):
            source[node] = node.transform
    shoulder.position += move
    var root := U.origin + move
    var at := goal - root
    way = at.normalized()
    var far := clampf(at.length(), absf(a - b) + 0.01, (a + b) * 0.9995)
    var pole := F.origin - U.origin
    pole -= way * pole.dot(way)
    if pole.length_squared() < 1e-8:
        pole = H.basis.y
        pole -= way * pole.dot(way)
    pole = pole.normalized()
    var deep := (far * far + a * a - b * b) / (2.0 * far)
    var joint := way * deep + pole * sqrt(maxf(a * a - deep * deep, 0.0))
    var fold := (way * far - joint).normalized()
    var old_up := (F.origin - U.origin).normalized()
    var new_up := joint.normalized()
    var arm := Basis(Quaternion(old_up, new_up)) * U.basis
    # 前腕は、手の向きを変えずに向け直す。元の、手首の側のひねりは残す
    var old_fore := (H.origin - F.origin).normalized()
    var bone := Basis(Quaternion(old_fore, fold)) * F.basis
    var size_u := upper.basis.get_scale()
    upper.basis = (shoulder.basis.orthonormalized().inverse() * arm).scaled_local(size_u)
    fore.basis = arm.inverse() * bone
    hand.basis = bone.inverse() * H.basis
    return push

static func _fit(move: Vector3, s: float) -> Vector3:
    return Vector3(clampf(move.x * s, LEAST.x, MOST.x) * s, clampf(move.y, LEAST.y, MOST.y), -clampf(-move.z, LEAST.z, MOST.z))

const STOP := 45.0 # ここで緩く止める(度)。先は上腕だけが動く
const STOPS := {"LNX": 90.0, "RBG": 35.0} # 90度は、45度で止めると上腕が肩アーマーを突き抜ける機体。35度は、構えた時に肩の裏が前から見える機体
## 普段(構え、走り、ガード、回避)は、腕を振っても肩アーマーは立てたまま。攻撃の間だけ、上腕に従って回す(2026-12-31 ユーザー指示「肩は基本的にしっかり立たせて」)。
const DODGE := {"RBD": 1.0, "S13": 1.0, "LPS": 1.0, "GRN": 1.0, "MAK": 1.0} # 回避で腕を大きく振り、立てたままだと腕が肩アーマーへ入る機体だけ、回避の間も従わせる割合
const WAKE := 0.18 # 攻撃に入って、従い始めるまでの秒数
const REST := 0.35 # 攻撃の後、立つまでの秒数
const FREE := 0.45 # 止まる角度のこの割合までは、上腕とぴったり同じに回る
const TURN := deg_to_rad(22.0) # 上腕を追う角度の、1コマの上限
const STOP_TURN := deg_to_rad(12.0) # 止めた後の角度の、1コマの上限
const BLIND := Vector2(0.12, 0.35) # 腕が真横へ近いほど、前後の角度が決まらない。この範囲で回す速さを0へ落とす
const SWITCH := deg_to_rad(50.0) # 前の解き方を離れるのに要る差
var stopped := {"R": 0.0, "L": 0.0} # 止めた後の角度。測る道具が読む
var _turn_next := {}
var _awake := 0.0 # 上腕に従う重さ(0〜1)
var _turn_was := {}
var striking := false # 攻撃の動きの間。戻りは含まない
var dodging := false # 回避の間
var _turn_tick := -9

## 角の無い止め。手前から効き始め、止まる角度を超えない
static func ease_stop(angle: float, stop: float) -> float:
    var free := stop * FREE
    var past := absf(angle) - free
    if past <= 0.0:
        return angle
    return signf(angle) * (stop - (stop - free) * exp(-past / (stop - free)))

func hinge_pad(nodes: Dictionary, side: String, pad: Node3D, arms: String) -> void:
    if pad == null:
        return
    if not _source.has(pad):
        _source[pad] = pad.transform
    var tick := Engine.get_process_frames()
    if tick != _turn_tick:
        _turn_was = _turn_next.duplicate() if tick - _turn_tick <= 2 else {}
        _turn_next = {}
        var goal := 1.0 if striking else float(DODGE.get(arms, 0.0)) if dodging else 0.0
        _awake = move_toward(_awake, goal, _delta / (WAKE if goal > _awake else REST)) if tick - _turn_tick <= 2 else goal
        _turn_tick = tick
    var s := 1.0 if side == "R" else -1.0
    var chest := (nodes["Chest"] as Node3D).global_basis.orthonormalized()
    var upper := nodes["UpperArm_" + side] as Node3D
    var arm := (chest.inverse() * upper.global_basis.orthonormalized() * Vector3(s, 0.0, 0.0)).normalized()
    var flat := Vector2(-arm.z, -arm.y).length()
    # 同じ腕の向きは「前後へ振って少し開く」と「反対へ振って大きく開く」の2通りで作れる。無理の小さい方を選ぶ
    var one := atan2(-arm.z, -arm.y)
    var side_open := asin(clampf(arm.x * s, -1.0, 1.0))
    var two := wrapf(one + PI, -PI, PI)
    var cost := absf(one) + absf(side_open)
    var cost_two := absf(two) + PI - absf(side_open)
    if side_open < 0.0:
        cost_two = INF # 体の内側へ回した腕は、開いた形では作れない
    if _turn_was.has(side):
        var held: float = _turn_was[side]
        if absf(angle_difference(held, one)) < absf(angle_difference(held, two)):
            cost -= SWITCH
        else:
            cost_two -= SWITCH
    var want := one if cost <= cost_two else two
    var now := want
    if _turn_was.has(side) and _delta < 0.2:
        var from: float = _turn_was[side]
        now = from + clampf(angle_difference(from, want), -TURN, TURN) * smoothstep(BLIND.x, BLIND.y, flat)
    now = wrapf(now, -PI * 0.75, PI * 1.25) # 真上は前から回した扱い。後ろへは下げた腕の135度まで
    _turn_next[side] = now
    # 止めた後の角度も、1コマの回りを抑える。腕が真上から後ろへ抜けた時に、前の止めから後ろの止めへ跳ばない
    var turned := ease_stop(now, deg_to_rad(float(STOPS.get(arms, STOP)))) * smoothstep(0.0, 1.0, _awake)
    if _turn_was.has(side + "stop") and _delta < 0.2:
        var last: float = _turn_was[side + "stop"]
        turned = last + clampf(turned - last, -STOP_TURN, STOP_TURN)
    _turn_next[side + "stop"] = turned
    stopped[side] = turned
    var clear := 0.020 if arms in ["WHT", "D02"] else float(NUDGE.get(arms, 0.0))
    var at := upper.global_position + chest * Vector3(s * clear, 0.0, 0.0)
    var way := chest * Basis(Vector3.RIGHT, turned) * Basis(Vector3.BACK, -s * deg_to_rad(roll_of(arms))) * Basis(Vector3.UP, s * deg_to_rad(float(LEAN.get(arms, 0.0)))) * Basis(Vector3.RIGHT, deg_to_rad(float(FACE.get(arms, 0.0))))
    if PIVOT.has(arms):
        var hub := (PIVOT[arms] as Vector3) * Vector3(s, 1.0, 1.0)
        pad.global_transform = Transform3D(way, (nodes["Shoulder_" + side] as Node3D).global_transform.orthonormalized() * hub - way * hub)
        return
    pad.global_transform = Transform3D(way, at)
