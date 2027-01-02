extends RefCounted
## 走りの自動計算。手本は本編のセラホワイトの走りそのもの（sera_auto_run_table.gd）。
## 腰の動きと、股・膝・足首の角度をそのまま写し、長さだけを機体の脚に合わせて縮め伸ばしする。
## 1歩の時間も脚の長さに比例させるので、写しただけで足は床に止まる。最後に、着いた足のわずかなずれだけを消す。
## 姿勢がすべて決まった後に apply() で腰と脚を書き、次の姿勢計算の前に restore() で外す。腕と胸は元の姿勢のまま。
const Table = preload("res://scripts/sera_auto_run_table.gd")
const Rules = preload("res://scripts/sera_hand_equipment_rules.gd")
const Run176 = preload("res://scripts/sera_r176_run.gd")
const FLOOR_Y := -0.0335
## 手本の機体の、腿とすねの合計、腰幅の半分、太さの割合
const MODEL_LEG := Table.LEG
const MODEL_HALF := Table.HALF
const MODEL_INNER := 0.156 # すねと靴の、内側への張り出し
const MODEL_TOE := 0.304
const MODEL_BULK := 0.427 # 手本の部品の体積の合計
## 重い機体で変える量（いちばん重い時）
const HEAVY_DUTY := 0.30 # 足1つが床に着いている割合
const HEAVY_FLOAT := 0.55 # 腰の跳ねを減らす割合
const HEAVY_SINK := 0.055 # 着地で沈む深さ（脚の長さの割合）
const HEAVY_LOW := 0.35 # 振り上げる足を低くする割合
const TURN_SECONDS := 0.16
const ENTER_SECONDS := 0.18
const LEAVE_SECONDS := 0.11
const KNEE_TURN := 15.0 # 膝の向きが回る速さの上限（ラジアン/秒）
const STRETCH := 0.24
const STEP_SECONDS := 0.10
const SINK_SPEED := 2.0 # 腰を下げる速さの上限（m/秒）
## 重なりをよけるために、手本から離れてよい量の上限
const WIDER_MOST := 0.05 # 足の幅（脚の長さの割合）
const KNEE_MOST := 6.0 # 膝の開き（度）
## 斜め後ろで足を開く量（m。脚の長さに比例）
## 手本の機体に、スタジオで付けてある手直し
const MODEL_HAND := {"knee": 25.0, "kick": 200.0, "toe_front": 13.0, "toe_back": -45.0}
const OWN := 0.5
## 2026-12-31 ユーザー決定「武装によって腹部方向を下半身の正面とする」。待機姿勢の腹部の向き（敵の方を0、右を正。セラホワイトで測った度）
const FRONT := {"": 20.0, "KATANA": 20.0, "GREAT": 40.0, "LONG": 45.0, "POLE": -19.0, "CLAW": 28.0, "TWIN": 26.0, "PILE": 28.0, "FIST": 32.0} # 長剣の腹は66度だが、腰は41度。左後ろがまっすぐになる45度で止める
## 種類が無い武器と、腕に作り付けの武器。ボイラーとウインチの腹は50度と48度だが、長剣と同じく45度で止める
const FRONT_OF := {"HMA": 27.0, "RAF": 23.0, "TAF": -3.0, "FUF": 30.0, "KMB": 45.0, "MKB": 45.0, "TWB": 26.0, "RBF": 21.0}
const RIGHT_EDGE := 90.0 # 前走りのままの角度。下半身の正面から測る
const LEFT_EDGE := 90.0 # 真横の左は、今の前走りをそのまま使う
const BACK_OUT := 45.0 # 後ろへ下がる時、腰は進む向きの真裏へ、敵から見て45度まで向く（剣と盾なら、左後ろがまっすぐ後ろになる）
const BACK_IN := 10.0 # 反対の側
const BACK_FOLLOW := 0.8
const EDGE_FRONT := 98.0 # これより前なら前走りへ戻る（敵から見た角度。真横は90）
const EDGE_BACK := 110.0 # これより後ろなら下がる
const BACK_LEAST := 128.0 # 後ろ走りで使う、下半身から見た角度のいちばん横寄り
const FRONT_TURN := 240.0 # 正面が移る速さ（度/秒）
const LONG_POWER := 0.5
const REAR_QUICK := 0.16
const OPEN_PACE := 7.0 # 開き方が変わる速さ（1秒あたり）
const TWIST_LIMIT := 55.0 # 胸と腰のねじれの上限。超えた分は胸が先に、残りを腰が戻る
const CHEST_GIVE := 35.0
const REAR_OVER := 0.05 # 斜め後ろで、床を離れた足がさらに流れてよい量（脚の長さの割合）
const LONG_TALL := 0.5
const REAR_ROOM := 0.75 # 画面で見た両足首の間を、靴の幅のこの割合より狭くしない
const LEFT_LANE := 0.03
const LEFT_LIGHT := 1.0
const LEFT_CALM := 0.3 # 真横の左で、1歩の時間を延ばす割合（重い機体）
const SHORT_LANE := 0.0028 # ねじれの上限で腰が回りきらない1度ごとに、足を外へ置く量（m、片足）
const LEFT_ARC := 0.04

static var enabled := true # 比べる時だけ切る

var rig: Node3D
var gear: RefCounted
var weight := 0.0
var _key := ""
var _legs: Array = [] # 左右それぞれ [腿, すね, 足]
var _waist: Node3D
var _torso: Node3D
var _saved := {}
var _last := {}
var _way := NAN # 進む向き。敵の方を0、右を正（度）
var _rel := NAN # 構えを基準にした、走行表を読む角度
var _stance := NAN # 構えを実空間へ戻す回転
var _edge := EDGE_BACK
var _reverse := false
var reverse_steer := NAN
var _forward := 1.0
var _pivot_time := 1.0
var _last_hip := NAN
var _base_leg := {}
var _tuned_leg := {}
var _base_knee := 0.0
var _psi := NAN # 下半身の正面の、今の向き
var _backing := false
var _back := NAN # 後ろ走りの腰の向きを使う割合

var _phi := NAN # 構えで決まる正面。持ち替えた時はなめらかに移る
var _seen_dir := Vector3.ZERO
# 長さから決まる値
var leg := MODEL_LEG
var half := MODEL_HALF
var wider := 0.0
var heavy := 0.0
var _rate := 1.0 / 0.56
var sole := [0.2, 0.2]
var toe := 0.3
var heel := 0.12
var knee_out := 0.0
var pitch := 1.0
var tall := 0.0
var own := {"lift": 0.0, "knee": 0.0, "kick": 0.0, "toe_front": 0.0, "toe_back": 0.0, "bob": 0.0, "knee_out": 0.0, "width": 0.0, "stride": 0.0}
var lanes := [0.0, 0.0] # 右後ろと左後ろで、足を外へ置く量（片足ぶん）
var _speed := 0.0
var _opens := [NAN, NAN, NAN]

func setup(owner_rig: Node3D, handler: RefCounted) -> void:
    rig = owner_rig
    gear = handler

func _gait(key_name: String) -> float:
    return gear.part_tuning.offset(key_name) if gear != null else 0.0

func ready() -> bool:
    return enabled and rig != null and gear != null

## 走りの時計の進む速さ（1周/秒）。手本の1周を、脚の長さの比で延ばす。
func rate(cadence: float) -> float:
    var at := fposmod(_rel if is_finite(_rel) else 0.0, 360.0) / 360.0 * Table.HEADINGS
    var i := int(at) % Table.HEADINGS
    var one := lerpf(Table.CYCLE[i], Table.CYCLE[(i + 1) % Table.HEADINGS], at - floorf(at)) * _long_time(leg / MODEL_LEG) * (1.0 - 0.18 * heavy)
    # 斜め後ろは、小股で速く刻む。大股のままだと、横へ開脚して跳ぶ形に見える
    var w := absf(_rel) if is_finite(_rel) else 0.0
    var slant := smoothstep(100.0, 128.0, w) * smoothstep(178.0, 158.0, w)
    one *= (1.0 - REAR_QUICK * slant) * (1.0 + float(own.stride) * 0.01 * (1.0 - slant)) * (1.0 + LEFT_CALM * heavy * _left_run())
    # 基準より速く走る時は、歩幅だけでなく歩調も上げる。歩幅だけだと、斜め後ろで開脚してしまう
    _rate = cadence / one * sqrt(maxf(1.0, _speed / Table.SPEED / maxf(cadence, 0.01)))
    _rate /= 1.0 + _gait("cycle") * _forward * 0.01
    # 後ろ半周のみ接地時間と歩幅を一緒に延ばす。横方向と前進は元の周期を保つ。
    if is_finite(_way):
        var gain := smoothstep(90.0, 130.0, absf(_way))
        _rate /= 1.0 + gain * (0.12 if _reverse else 0.25)
    return _rate

## 1周の時間の比。脚が長い機体は、振り子と同じく長さの平方根で延ばす。長さのまま延ばすと、同じ速さでも大きく跳んで開いてしまう
static func _long_time(size: float) -> float:
    return size if size < 1.0 else pow(size, LONG_POWER)

func front_yaw() -> float:
    var hand := String(gear.call("current_for", "weapon_r"))
    if FRONT_OF.has(hand):
        return FRONT_OF[hand]
    if String(gear.call("current_for", "arms")) == Rules.VESPA_ARMS and bool(rig.call("_claw_equipped")):
        return 44.0
    return float(FRONT.get(Rules.weapon_class(hand), 20.0))

## 通常脚は前進・後退の切り替えに合わせて上体も追従。逆関節の2脚は従来どおり。
func edges() -> Array:
    var edge := EDGE_FRONT if gear != null and gear.current_for("legs") in ["SPK", "TAL"] else _edge
    return [edge, edge]

func _face(delta: float) -> void:
    var yaw_step := FRONT_TURN * delta * (1.0 + _gait("run_turn") * 0.01)
    var want := front_yaw()
    _phi = want if is_nan(_phi) else move_toward(_phi, want, yaw_step)
    var off := wrapf(_way - _phi, -180.0, 180.0)
    # 真横までは前走り、その先は敵を向いたまま下がる。境の近くで行き来しても、幅の内では入れ替えない
    if absf(_way) > EDGE_BACK:
        _backing = true
    elif absf(_way) < EDGE_FRONT:
        _backing = false
    var edge := EDGE_FRONT - 24.0 if _backing else EDGE_BACK + 2.0
    _edge = move_toward(_edge, edge, FRONT_TURN * delta) if is_finite(_psi) else edge
    # 左向きの構えで右へ走る時も、身体の前で脚を交差させず前走りを使う。
    # 真横では標準の剣盾と同じ相対角で手本を読む。胸との分担は _pose で決める。
    var right_limit := RIGHT_EDGE - 20.0 * smoothstep(0.0, 18.0, -_phi)
    var goal := _way - clampf(off, -LEFT_EDGE, right_limit)
    if _backing:
        # 腰は構えの向きのまま、進む向きの真裏へ少しだけ付いて回る。構えで胸が向いている側へは多め
        var side := -1.0 if _phi < -10.0 else 1.0
        var rest := wrapf(off + 180.0, -180.0, 180.0) * side
        goal = _phi + side * (minf(rest * BACK_FOLLOW, maxf(0.0, minf(BACK_OUT, absf(_phi) * 2.0 + 5.0) - absf(_phi))) if rest > 0.0 else -BACK_IN * tanh(-rest / 65.0))
        var lean := wrapf(_way - goal, -180.0, 180.0)
        if absf(lean) < BACK_LEAST:
            goal -= signf(lean) * (BACK_LEAST - absf(lean))
    _psi = goal if is_nan(_psi) else _psi + clampf(wrapf(goal - _psi, -180.0, 180.0), -yaw_step, yaw_step)

# 直進で作った脚の差分だけを、斜めまでの間に手本へ戻す。
# 装備別の補正、横・後退専用の調整、上体の設定は全方向で使う。
func _leg_frame(delta: float) -> void:
    if _reverse:
        _forward = 1.0
        _stance = 0.0
        _rel = _way
        return
    var amount := 1.0 - smoothstep(0.0, 45.0, absf(_way))
    _forward = amount if is_nan(_stance) else move_toward(_forward, amount, delta / TURN_SECONDS)
    # 左横の手本は武器を構えたまま横へ踏み出す。走るときは足先まで左へ向けるため、
    # 残りを正面寄りの手本で補う。前後の境目では元の構えに連続してつなぐ。
    var target := _psi * (1.0 - _forward)
    if not _backing and _way < 0.0:
        var face_left := smoothstep(12.0, 48.0, -_way) * smoothstep(111.0, 92.0, -_way)
        target = lerpf(target, minf(target, _way + 19.0), face_left)
    elif _backing:
        # 後退では、胸を敵に残したまま腰を後退軸に寄せる。
        var rear_axis := wrapf(_way + 180.0, -180.0, 180.0)
        target = lerpf(target, clampf(rear_axis, -32.0, 45.0), 0.60)
    _stance = target if is_nan(_stance) else move_toward(_stance, target, FRONT_TURN * delta)
    _rel = _way if _stance == 0.0 else wrapf(_way - _stance, -180.0, 180.0)
    for k in _base_leg:
        own[k] = lerpf(_base_leg[k], _tuned_leg[k], _forward)
    knee_out = _base_knee + _gait("knee_out") * _forward

func applied() -> bool:
    return not _saved.is_empty()

func restore() -> void:
    for bone: Node3D in _saved:
        if is_instance_valid(bone):
            bone.transform = _saved[bone]
    _saved.clear()

func _fresh_start() -> void:
    reverse_steer = NAN
    _psi = NAN
    _rel = NAN
    _stance = NAN
    _forward = 1.0
    _pivot_time = 1.0
    _last_hip = NAN
    _edge = EDGE_BACK
    _phi = NAN
    _back = NAN
    _backing = false
    _last_chest = NAN
    _give = 0.0
    _short = 0.0
    _sink = 0.0
    _speed = 0.0
    _opens = [NAN, NAN, NAN]
    _plant_yaw = [NAN, NAN]
    _yaw_offset = [0.0, 0.0]
    _shown.clear()
    _gap_time = 1.0
    _root_seen = Vector3.INF
    _last.clear()
    _bend = [NAN, NAN]
    _hinge = [Vector3.ZERO, Vector3.ZERO]
    _way = NAN
    _turn_room = 0.0
    _last_step = [Vector3.INF, Vector3.INF]
    _turn_scale = 0.0
    _turn_time = TURN_SECONDS
    _spot = [Vector3.INF, Vector3.INF]
    _off = [Vector3.ZERO, Vector3.ZERO]
    _hop = [0.0, 0.0]
    _seen = [Vector3.INF, Vector3.INF]
    _pace = [Vector3.ZERO, Vector3.ZERO]

## 組み替えた時に1回だけ、長さと太さを読む。
func measure() -> bool:
    var key := ""
    for slot in ["torso", "arms", "legs", "weapon_l", "weapon_r"]:
        key += str(gear.call("current_for", slot)) + "/"
    var soles: Dictionary = gear.call("get_active_flat_sole_offsets")
    if not soles.has("L") or not soles.has("R"):
        return false
    if key == _key:
        return true
    _key = key
    _waist = rig.get_node_or_null("Waist")
    if _waist == null:
        return false
    _torso = _waist.get_node_or_null("Torso")
    _legs.clear()
    for side in ["L", "R"]:
        var thigh: Node3D = _waist.get_node_or_null("Thigh_" + side)
        if thigh == null:
            return false
        var shin: Node3D = thigh.get_node_or_null("LowerLeg_" + side)
        _legs.append([thigh, shin, shin.get_node_or_null("Foot_" + side)])
    sole = [-float(soles.L), -float(soles.R)]
    leg = (_legs[0][1] as Node3D).position.length() + (_legs[0][2] as Node3D).position.length()
    half = absf((_legs[0][0] as Node3D).position.x)
    var thigh_box := _box(_legs[0][0], (_legs[0][1] as Node3D).position)
    var shin_box := _box(_legs[0][1], (_legs[0][2] as Node3D).position)
    var boot := _box(_legs[0][2], Vector3.ZERO)
    _sole_points.clear()
    for chain in _legs:
        _sole_points.append(_boot_points(chain[2]))
    toe = clampf(-boot[2], 0.12, 0.6)
    heel = clampf(boot[3], 0.04, 0.35)
    var thick: float = (thigh_box[4] + shin_box[4]) * 0.5
    # 腰幅の差は、足の幅にもそのまま足す。太い脚は、上限までさらに広げる
    var size := leg / MODEL_LEG
    var inner: float = maxf(shin_box[1], boot[1])
    wider = (half - MODEL_HALF * size) * 0.8
    wider += clampf(inner - MODEL_INNER * size - wider, 0.0, WIDER_MOST * leg)
    knee_out = clampf(rad_to_deg(atan2(thigh_box[1] - half + 0.01, 0.6 * (_legs[0][1] as Node3D).position.length())), 0.0, KNEE_MOST)
    # 重い機体ほど、足が床に着いている時間を長く、跳ねを低く、着地で深く沈める
    heavy = clampf((log(maxf(_bulk(), 0.01) / MODEL_BULK) - 0.6) / 1.2, 0.0, 1.0)
    heavy *= smoothstep(0.105, 0.145, thick / leg) # 羽や裾が大きいだけで脚の細い機体は、重く走らせない
    pitch = clampf(MODEL_TOE * size / toe, 0.55, 1.0) * (1.0 - 0.35 * heavy)
    var hand: Dictionary = gear.part_tuning.total("legs", "run")
    tall = clampf(float(hand.get("waist", 0.0)) * 0.0003, 0.0, 0.12)
    # スタジオで手直しした機体の癖。手本（セラホワイト）の手直しとの差を、割合を決めて足す
    for k: String in own:
        own[k] = 0.0
        for told: String in own:
            if hand.has(told):
                own[k] = (float(hand.get(k, 0.0)) - float(MODEL_HAND.get(k, 0.0))) * OWN
                break
    knee_out += maxf(0.0, float(own.knee_out))
    own.stride = clampf(((float(hand.get("front", 5.0)) + float(hand.get("back", 5.0))) * 0.5 - 5.0) * OWN, 0.0, 30.0) if hand.has("front") or hand.has("back") else 0.0
    # 何もしない時に残る両足首の間。51機を測って合わせた式で、足りない分だけ開く
    var gap := 0.239 * (half + wider) + 0.393 * leg - 0.082 * _long_time(size) * (1.0 - 0.18 * heavy) - 0.16
    var need: float = (float(boot[1]) - float(boot[0])) * REAR_ROOM + 0.02
    lanes = [clampf(need - gap - 0.09, 0.0, 0.2) * 0.5, clampf(need - gap, 0.0, 0.2) * 0.5]
    _measure_arms(thigh_box, shin_box, boot)
    # 装備ごとの計測が終わった時だけ共通の歩行設定を加える。
    _reverse = gear.current_for("legs") in ["SPK", "TAL"]
    _base_knee = knee_out
    _base_leg = own.duplicate()
    gear.part_tuning.apply_gait_height(own)
    for item in ["knee", "kick", "toe_front", "toe_back"]:
        own[item] += _gait(item)
    _tuned_leg = own.duplicate()
    knee_out += _gait("knee_out")
    return true

## 機体の大きさ。胴・腕・脚の部品の、箱にした時の体積の合計（m3）
func _bulk() -> float:
    var sum := 0.0
    for name in ["Waist", "Torso", "Chest", "Shoulder_L", "Shoulder_R", "UpperArm_L", "UpperArm_R", "Forearm_L", "Forearm_R", "Thigh_L", "Thigh_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R"]:
        var bone: Node3D = rig.find_child(name, true, false)
        if bone == null:
            continue
        var low := Vector3.INF
        var high := -Vector3.INF
        var inv := bone.global_transform.affine_inverse()
        for mesh: MeshInstance3D in _meshes(bone):
            if str(mesh.get_meta("sera_equipment_slot", "")).begins_with("weapon") or str(mesh.get_meta("sera_equipment_slot", "")) == "booster":
                continue
            var box := inv * mesh.global_transform * mesh.mesh.get_aabb()
            low = low.min(box.position)
            high = high.max(box.end)
        if low.is_finite():
            sum += (high.x - low.x) * (high.y - low.y) * (high.z - low.z)
    return sum

## 骨の座標での広がり [x最小, x最大, z最小, z最大, 平均の太さ]。関節の近くを除いた胴の部分で測る。
func _box(bone: Node3D, along: Vector3) -> Array:
    var xs := PackedFloat32Array()
    var zs := PackedFloat32Array()
    var inv := bone.global_transform.affine_inverse()
    var length := along.length()
    for mesh: MeshInstance3D in _meshes(bone):
        var t := inv * mesh.global_transform
        for s in mesh.mesh.get_surface_count():
            var v: PackedVector3Array = mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
            for k in range(0, v.size(), maxi(1, v.size() / 200)):
                var p := t * v[k]
                if length > 0.01:
                    var u := p.dot(along) / (length * length)
                    if u < 0.12 or u > 0.9:
                        continue
                    p -= along * u
                xs.append(p.x)
                zs.append(p.z)
    if xs.size() < 8:
        return [-0.1, 0.1, -0.1, 0.1, 0.1]
    xs.sort()
    zs.sort()
    var lo := int(xs.size() * 0.03)
    var hi := xs.size() - 1 - lo
    return [xs[lo], xs[hi], zs[lo], zs[hi], (xs[hi] - xs[lo] + zs[hi] - zs[lo]) * 0.25]

# ---- 腕の開き -----------------------------------------------------------
## 腕（前腕と拳、片手の武器や盾）が、腰・腿・すねに入る分だけ、上腕を外へ開く。
## 走りの1周を32に分け、その機体で要った開きを覚えておき、前もってなめらかに開く。
const BINS := 32
const OPEN_MOST := 0.30
const OPEN_ROOM := 0.035
var _arms: Array = [] # 左右それぞれ [肩, 上腕, [[骨, 始点, 終点, 太さ], …], 前腕, 手]
var _guards: Array = [] # 当たる相手 [骨, 始点, 終点, 太さ, 押し出す強さ]
var _need := [PackedFloat32Array(), PackedFloat32Array()]
var _open := [0.0, 0.0]
var _arm_bulk := [0.0, 0.0]

func _capsule(bone: Node3D, box_from: Node3D, only := "") -> Array:
    var low := Vector3.INF
    var high := -Vector3.INF
    var inv := bone.global_transform.affine_inverse()
    var pts := PackedVector3Array()
    for mesh: MeshInstance3D in _meshes(box_from):
        var slot := str(mesh.get_meta("sera_equipment_slot", ""))
        if (slot.begins_with("weapon")) != (only == "weapon"):
            continue
        var t := inv * mesh.global_transform
        for k in mesh.mesh.get_surface_count():
            var v: PackedVector3Array = mesh.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]
            for n in range(0, v.size(), maxi(1, v.size() / 150)):
                var q := t * v[n]
                pts.append(q)
                low = low.min(q)
                high = high.max(q)
    if pts.size() < 8:
        return []
    var size := high - low
    var mid := (low + high) * 0.5
    var axis := size.max_axis_index()
    var thin: float = (size[(axis + 1) % 3] + size[(axis + 2) % 3]) * 0.25
    if only == "weapon": # 盾は平たいので、板の厚みでなく幅の側を太さにする
        thin = minf(minf(size[(axis + 1) % 3], size[(axis + 2) % 3]) * 0.5 + 0.03, 0.12)
    var span := Vector3.ZERO
    span[axis] = maxf(0.0, size[axis] * 0.5 - thin)
    return [bone, mid - span, mid + span, thin]

func _measure_arms(thigh_box: Array, shin_box: Array, boot: Array) -> void:
    _arms.clear()
    _guards.clear()
    var chest := _torso.get_node_or_null("Chest")
    var twohand := Rules.holds_shaft(String(gear.call("current_for", "weapon_r"))) or (bool(rig.call("_heavy_equipped")) and not bool(rig.call("_claw_equipped")))
    if chest == null or twohand:
        return
    for side in ["L", "R"]:
        var upper: Node3D = rig.find_child("UpperArm_" + side, true, false)
        var fore: Node3D = rig.find_child("Forearm_" + side, true, false)
        var hand: Node3D = rig.find_child("Hand_" + side, true, false)
        if upper == null or fore == null or hand == null:
            _arms.clear()
            return
        var parts := []
        for one: Array in [_capsule(fore, fore), _capsule(hand, hand), _capsule(hand, hand, "weapon")]:
            if not one.is_empty():
                parts.append(one)
        # 太い前腕と腿の組み合わせでは、通常の開きだけだと上腕が短く前腕が腿に残る。
        var fore_size := 0.0 if parts.is_empty() or parts[0][0] != fore else float(parts[0][3])
        _arm_bulk[_arms.size()] = smoothstep(0.30, 0.49, fore_size + float(thigh_box[4]) * 0.92) * smoothstep(0.11, 0.20, fore_size)
        _arms.append([upper.get_parent(), upper, parts, fore, hand])
    for leg_i in 2:
        var flip := 1.0 if leg_i == 0 else -1.0
        for k in 2:
            var b: Array = thigh_box if k == 0 else shin_box
            var bone: Node3D = _legs[leg_i][k]
            var next: Node3D = _legs[leg_i][k + 1]
            var middle := Vector3((float(b[0]) + float(b[1])) * 0.5 * flip, 0.0, (float(b[2]) + float(b[3])) * 0.5)
            _guards.append([bone, middle + next.position * 0.15, middle + next.position * 0.92, float(b[4]) * 0.92])
    for leg_i in 2: # 靴。盾の下の端が、振り上げた足に当たる
        var foot: Node3D = _legs[leg_i][2]
        var wide := (float(boot[1]) - float(boot[0])) * 0.5
        var mid := Vector3((float(boot[0]) + float(boot[1])) * 0.5 * (1.0 if leg_i == 0 else -1.0), -float(sole[leg_i]) * 0.55, 0.0)
        _guards.append([foot, mid + Vector3(0, 0, float(boot[2]) + wide), mid + Vector3(0, 0, float(boot[3]) - wide * 0.6), wide * 0.9])
    var hip := _capsule(_waist, _waist)
    if not hip.is_empty():
        hip[3] = minf(float(hip[3]), 0.16)
        _guards.append(hip)
    for i in 2:
        _need[i].resize(BINS)
        _need[i].fill(0.0)
        _open[i] = 0.0

## 2本の線分の、いちばん近い点どうし
static func _near(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> PackedVector3Array:
    return Geometry3D.get_closest_points_between_segments(a, b, c, d)

func _open_arms(delta: float, phase: float) -> void:
    if _arms.is_empty():
        return
    var side_way := rig.global_basis.orthonormalized().x
    for i in 2:
        var arm: Array = _arms[i]
        var upper: Node3D = arm[1]
        var pivot := upper.global_position
        var outward := side_way * (-1.0 if i == 0 else 1.0)
        var want := 0.0
        var look := (Engine.get_process_frames() + i) % 2 == 0 # 当たりを調べるのは、左右を1コマおき
        for part: Array in arm[2] if look else []:
            var pt: Transform3D = (part[0] as Node3D).global_transform
            var a: Vector3 = pt * (part[1] as Vector3)
            var b: Vector3 = pt * (part[2] as Vector3)
            for guard: Array in _guards:
                var gt: Transform3D = (guard[0] as Node3D).global_transform
                var pair := _near(a, b, gt * (guard[1] as Vector3), gt * (guard[2] as Vector3))
                var deep := float(part[3]) + float(guard[3]) + OPEN_ROOM - pair[0].distance_to(pair[1])
                if deep > 0.0:
                    var way := (pair[0] - pair[1]).normalized()
                    var arm_long := maxf(0.2, (pair[0] - pivot).length())
                    # 外へ開いて離れる速さ。真上から押す向きなら、開いても離れにくい
                    var gain := clampf(way.dot((outward + Vector3.UP * 0.6).normalized()), 0.3, 1.0)
                    want = maxf(want, deep / (arm_long * gain))
        var wide: float = _arm_bulk[i]
        want = clampf(want, wide * wide * 0.84, OPEN_MOST + wide * 0.62)
        var bin := int(fposmod(phase, 1.0) * BINS) % BINS
        var need: PackedFloat32Array = _need[i]
        if look:
            for k in [bin, (bin + 1) % BINS]:
                need[k] = want if want > need[k] else lerpf(need[k], want, 0.2)
        var goal := 0.0
        for k in range(-3, 6):
            goal = maxf(goal, need[(bin + k + BINS) % BINS] * (1.0 - 0.06 * absf(k)))
        _need[i] = need
        _open[i] = lerpf(_open[i], goal, 1.0 - exp(-delta / (0.045 if goal > float(_open[i]) else 0.12)))
        if float(_open[i]) < 0.002:
            continue
        # 肩当ては従来の上限を保ち、大きい腕に必要な残りを上腕で開く
        var axis := outward.cross(Vector3.UP).normalized()
        var pad_turn := minf(OPEN_MOST, _open[i]) * 0.5
        var half_turn := Basis(axis, pad_turn)
        var shoulder: Node3D = arm[0]
        var keep := shoulder.global_transform
        shoulder.global_transform = Transform3D(half_turn * keep.basis, pivot + half_turn * (keep.origin - pivot))
        upper.global_basis = Basis(axis, float(_open[i]) - pad_turn) * upper.global_basis
        # 胸の前で腕が水平に折れ、手が腿に残る場合は、肘の曲げを保ったまま上腕の長軸で拳を上向きに逃がす。
        var clearance := wide * smoothstep(0.0, 0.27, float(_open[i]) - OPEN_MOST)
        if clearance > 0.001:
            var fore: Node3D = arm[3]
            var hand: Node3D = arm[4]
            var yaw := -1.0 if i == 1 else 1.0
            upper.global_basis = Basis(Vector3.UP, yaw * clearance * 0.99) * upper.global_basis
            var along := (fore.global_position - pivot).normalized()
            var v := hand.global_position - fore.global_position
            var radial := v - along * v.dot(along)
            var top := Vector3.UP - along * along.y
            if radial.length() > 0.04 and top.length() > 0.2:
                var lift := radial.signed_angle_to(top.normalized(), along)
                var height := clampf((pivot.y + 0.21 - fore.global_position.y - v.dot(along) * along.y) / (radial.length() * top.length()), -1.0, 1.0)
                var roll := clampf(absf(lift) - acos(height), 0.0, 1.18) * signf(lift) * clearance * smoothstep(PI, 2.6, absf(lift))
                upper.global_basis = Basis(along, roll) * upper.global_basis
                # 肘が背中側に回った時は、上げた前腕を胸の外側に戻す。
                var rear := along.dot(rig.global_basis.z.normalized())
                var settle := clearance * smoothstep(0.72, 0.90, rear) * 0.24
                upper.global_basis = Basis(axis, -settle) * upper.global_basis

const JOINTS := ["Waist", "Torso", "Chest", "Neck", "Head", "Thigh_L", "Thigh_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R",
    "Shoulder_L", "Shoulder_R", "UpperArm_L", "UpperArm_R", "Forearm_L", "Forearm_R", "Hand_L", "Hand_R"]
func _meshes(node: Node) -> Array:
    var out := []
    for child in node.get_children():
        if child.is_queued_for_deletion() or String(child.name) in JOINTS or (child is Node3D and not child.visible):
            continue
        if child is MeshInstance3D and child.mesh is ArrayMesh:
            out.append(child)
        out.append_array(_meshes(child))
    return out

static var _data := PackedByteArray()
var _row := PackedFloat32Array()
## 向き（度）と位相の1行を、まわりの4行から作る
func _read(way: float, phase: float) -> void:
    if _data.is_empty():
        _data = Marshalls.base64_to_raw(Table.DATA).decompress(Table.BYTES, FileAccess.COMPRESSION_DEFLATE)
    var h := fposmod(way, 360.0) / 360.0 * Table.HEADINGS
    var p := fposmod(phase, 1.0) * Table.PHASES
    var h0 := int(h) % Table.HEADINGS
    var p0 := int(p) % Table.PHASES
    var u := h - floorf(h)
    var v := p - floorf(p)
    var at := [h0 * Table.PHASES + p0, h0 * Table.PHASES + (p0 + 1) % Table.PHASES,
        (h0 + 1) % Table.HEADINGS * Table.PHASES + p0, (h0 + 1) % Table.HEADINGS * Table.PHASES + (p0 + 1) % Table.PHASES]
    var w := [(1.0 - u) * (1.0 - v), (1.0 - u) * v, u * (1.0 - v), u * v]
    _row.resize(Table.ROW)
    _row.fill(0.0)
    for q: int in [3, 13, 23]: # 四元数は符号をそろえてから混ぜる
        for k in range(1, 4):
            var dot := 0.0
            for j in 4:
                dot += float(_data.decode_s16((int(at[0]) * Table.ROW + q + j) * 2)) * _data.decode_s16((int(at[k]) * Table.ROW + q + j) * 2)
            for j in 4:
                _row[q + j] += _data.decode_s16((int(at[k]) * Table.ROW + q + j) * 2) * float(w[k]) * (1.0 if dot >= 0.0 else -1.0)
        for j in 4:
            _row[q + j] += _data.decode_s16((int(at[0]) * Table.ROW + q + j) * 2) * float(w[0])
    for i: int in [0, 1, 2, 7, 8, 9, 10, 11, 12, 17, 18, 19, 20, 21, 22]:
        for k in 4:
            _row[i] += _data.decode_s16((int(at[k]) * Table.ROW + i) * 2) * float(w[k]) / Table.SCALE

func _left_run() -> float:
    return 0.0 if is_nan(_opens[2]) else float(_opens[2])

# 靴の傾きごとに、床に最初に触れる頂点を使う。装備変更時に足首座標へ移して重複を除く。
var _sole_points: Array[PackedVector3Array] = []

func _boot_points(ankle: Node3D) -> PackedVector3Array:
    var points := {}
    for part: MeshInstance3D in _meshes(ankle):
        var local := part.transform
        if part.get_parent() != ankle:
            # 可動つま先は、床に合わせた中立角で測る。
            local.origin += part.get_parent_node_3d().position
        for vertex: Vector3 in gear.foot_vertex_cache.get(part.get_instance_id(), PackedVector3Array()):
            points[local * vertex] = true
    return PackedVector3Array(points.keys())

var _plant_yaw := [NAN, NAN]
var _yaw_offset := [0.0, 0.0]

func _sole_depth(i: int, angle: Basis) -> float:
    var down := -Vector3(angle.x.y, angle.y.y, angle.z.y)
    var depth := 0.0
    for vertex: Vector3 in _sole_points[i]:
        depth = maxf(depth, down.dot(vertex))
    return depth if depth > 0.0 else float(sole[i])

## 重い機体は、足ごとに位相をずらして読み、床に着いている間を引き延ばす
var _duty := [0.2, 0.2] # 手本で床に着いている長さ
var _long := [0.2, 0.2] # この機体での長さ
var _along_u := [0.0, 0.0] # 着いてからの位相
func _compose(way: float, clock: float) -> void:
    _read(way, clock)
    var duty_change := _gait("duty") * _forward
    for i in 2:
        var land := _round_phase(Table.LAND[i], way)
        _duty[i] = maxf(0.05, _round_pick(Table.DUTY[i], way))
        # 真横の左の前走りだけは、重い機体も足を床に留めすぎない。宙の時間が詰まり、すねが1コマで大きく回ってしまう
        _long[i] = lerpf(_duty[i], maxf(_duty[i], HEAVY_DUTY), heavy * (1.0 - LEFT_LIGHT * _left_run()))
        if duty_change != 0.0:
            # 着地の中心を動かさず、支持時間に合わせて足の軌道を読み替える。
            _long[i] = clampf(float(_long[i]) * (1.0 + duty_change * 0.01), 0.04, 0.49)
        _along_u[i] = fposmod(clock - land + (float(_long[i]) - float(_duty[i])) * 0.5, 1.0)
    if heavy <= 0.0 and duty_change == 0.0:
        return
    var whole := _row.duplicate()
    for i in 2:
        var land := _round_phase(Table.LAND[i], way)
        var duty: float = _duty[i]
        var longer: float = _long[i]
        var u: float = _along_u[i]
        var v := u * duty / longer if u < longer else duty + (u - longer) * (1.0 - duty) / (1.0 - longer)
        _read(way, land + v)
        # 足首は床からの高さで写し、腰からの高さは今の腰に合わせる
        for k in range(7 + 10 * i, 17 + 10 * i):
            whole[k] = _row[k]
        whole[8 + 10 * i] += _row[1] - whole[1]
    # 跳ねを低くし、足が着くたびに沈む
    var mean := _hip_mean(way)
    var pulse := 0.0
    for i in 2:
        var since := fposmod(clock - _round_phase(Table.LAND[i], way), 1.0)
        pulse = maxf(pulse, smoothstep(0.0, 0.09, since) * (1.0 - smoothstep(0.12, 0.34, since)))
    var height := mean + (whole[1] - mean) * (1.0 - HEAVY_FLOAT * heavy) - HEAVY_SINK * heavy * pulse - 0.030 * heavy
    for i in 2:
        whole[8 + 10 * i] += whole[1] - height
    whole[1] = height
    _row = whole

static var _means := []
func _hip_mean(way: float) -> float:
    if _means.is_empty():
        for h in Table.HEADINGS:
            var sum := 0.0
            for p in Table.PHASES:
                sum += _data.decode_s16(((h * Table.PHASES + p) * Table.ROW + 1) * 2) / Table.SCALE
            _means.append(sum / Table.PHASES)
    return _round_pick(_means, way)

static func _round_phase(table: Array, way: float) -> float:
    var h := fposmod(way, 360.0) / 360.0 * table.size()
    var i := int(h) % table.size()
    var a: float = table[i]
    return a + wrapf(float(table[(i + 1) % table.size()]) - a, -0.5, 0.5) * (h - floorf(h))

## 急に向きを変えた時は、途中の向きを通さず、直前の姿勢から新しい動きに短い時間で移る
var _shown := PackedFloat32Array()
var _turn_time := TURN_SECONDS
var _gap_row := PackedFloat32Array()
var _gap_time := 1.0
func _bridge(jumped: bool, delta: float) -> void:
    for q: int in [3, 13, 23]:
        var size := sqrt(_row[q] * _row[q] + _row[q + 1] * _row[q + 1] + _row[q + 2] * _row[q + 2] + _row[q + 3] * _row[q + 3])
        var flip := 1.0
        if _shown.size() == Table.ROW and _row[q] * _shown[q] + _row[q + 1] * _shown[q + 1] + _row[q + 2] * _shown[q + 2] + _row[q + 3] * _shown[q + 3] < 0.0:
            flip = -1.0
        for k in 4:
            _row[q + k] *= flip / maxf(size, 0.0001)
    if jumped and _shown.size() == Table.ROW:
        _gap_row = _shown.duplicate()
        # 旧姿勢との差を毎コマの新しい脚運びに足すと、切り返しで
        # 左右の振れが重なる。直前の姿勢と現在の姿勢の間だけを使う。
        _gap_time = 0.0
    if _gap_time < _turn_time:
        _gap_time += delta
        var left := 1.0 - smoothstep(0.0, _turn_time, _gap_time)
        for q: int in [3, 13, 23]:
            var dot := 0.0
            for j in 4:
                dot += _gap_row[q + j] * _row[q + j]
            if dot < 0.0:
                for j in 4:
                    _row[q + j] *= -1.0
        for i in Table.ROW:
            _row[i] = lerpf(_row[i], _gap_row[i], left)
    _shown = _row.duplicate()

func _vec(i: int) -> Vector3:
    return Vector3(_row[i], _row[i + 1], _row[i + 2])

func _quat(i: int) -> Quaternion:
    return Quaternion(_row[i], _row[i + 1], _row[i + 2], _row[i + 3]).normalized()

static func _round_pick(table: Array, way: float) -> float:
    var h := fposmod(way, 360.0) / 360.0 * table.size()
    var i := int(h) % table.size()
    return lerpf(table[i], table[(i + 1) % table.size()], h - floorf(h))

func apply(delta: float, active: bool, velocity: Vector3, clock: float) -> void:
    if not ready():
        return
    gear.split_joints.restore() # 前のコマの2軸の膝が、骨の位置に残っている
    if not measure():
        weight = 0.0
        return
    var speed := Vector2(velocity.x, velocity.z).length()
    active = active and speed > 0.25
    var before := weight
    weight = move_toward(weight, 1.0 if active else 0.0, delta / (ENTER_SECONDS if active else LEAVE_SECONDS))
    if weight <= 0.0:
        _fresh_start()
        return
    if before <= 0.0:
        _fresh_start()
    var bones: Array = [_waist, _torso]
    for l in _legs:
        bones.append_array(l)
    for arm: Array in _arms:
        bones.append(arm[0])
        bones.append(arm[1])
    var under := {}
    for bone: Node3D in bones:
        under[bone] = bone.transform
        _saved[bone] = bone.transform
    if active:
        _pose(delta, velocity, speed, clock)
        for bone: Node3D in bones:
            _last[bone] = bone.transform
    var mix := smoothstep(0.0, 1.0, weight)
    if mix < 1.0 and not _last.is_empty():
        for bone: Node3D in bones:
            var from: Transform3D = under[bone]
            var to: Transform3D = _last[bone]
            bone.transform = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), mix)).scaled_local(from.basis.get_scale()), from.origin.lerp(to.origin, mix))
        # 発進・停止時は補間後に靴が下がる。通常移動中だけ沈んだ分を表示用の腰で戻す。
        var walking: bool = (rig.current_clip == rig.WAIT_CLIP or rig.current_clip in rig.RUN_CLIPS) and not (
            rig.step_playback or rig.combat_playback or rig.guard_playback or rig.jump_playback or rig.damage_playback)
        if active or walking:
            var floor_y := rig.get_parent_node_3d().global_position.y + FLOOR_Y
            var raise_by := 0.0
            for i in 2:
                var foot: Node3D = _legs[i][2]
                raise_by = maxf(raise_by, floor_y + _sole_depth(i, foot.global_basis) - foot.global_position.y)
            _waist.global_position += Vector3.UP * raise_by

func _pose(delta: float, velocity: Vector3, speed: float, clock: float) -> void:
    _speed = lerpf(_speed, speed, 1.0 - exp(-delta / 0.10))
    var body := rig.get_parent_node_3d()
    # 通常脚は実際の水平移動を機体基準へ変換。逆関節2種は既存の向きを使う。
    var dir := Vector3(velocity.x, 0.0, velocity.z) / speed
    var local: Vector2 = rig.run_direction_smoothed
    var way := rad_to_deg(atan2(local.x, local.y))
    var front := dir.rotated(Vector3.UP, deg_to_rad(way)).normalized()
    if not _reverse:
        front = -body.global_basis.z
        front.y = 0.0
        front = front.normalized()
        way = rad_to_deg(dir.signed_angle_to(front, Vector3.UP))
    var frame := Basis(front.cross(Vector3.UP), Vector3.UP, -front)
    var turned := is_finite(_way) and dir.angle_to(_seen_dir) > deg_to_rad(4.0)
    _seen_dir = dir
    if _root_seen.is_finite() and _root_seen.distance_to(rig.global_position) > 0.5: # 場所を移された時は、足の止め直し
        _spot = [Vector3.INF, Vector3.INF]
        _off = [Vector3.ZERO, Vector3.ZERO]
        _seen = [Vector3.INF, Vector3.INF]
        _last_step = [Vector3.INF, Vector3.INF]
        _bend = [NAN, NAN]
        turned = false
    _root_seen = rig.global_position
    # 方向の選択を遅らせず、急な切り返しだけ直前の表示姿勢から補間する。
    var turn_ratio := 1.0 + _gait("run_turn") * 0.01
    var far := wrapf(way - _way, -180.0, 180.0) if is_finite(_way) else 0.0
    var jumped := absf(far) > 30.0
    _way = way
    _step_time = delta
    var was_backing := _backing
    _face(delta)
    # 方向を連続して回しても、横走りと後退の境目では手本の脚の向きが大きく変わる。
    # この一歩だけ腰の下へ足を寄せ、片脚を振り切ってから向き直るのを防ぐ。
    if _reverse or jumped:
        _pivot_time = 1.0
    elif is_finite(_stance) and was_backing != _backing:
        _pivot_time = 0.0
    _pivot_time = minf(1.0, _pivot_time + delta * turn_ratio / (TURN_SECONDS * 2.0))
    var pivot := smoothstep(0.0, 0.32, _pivot_time) * smoothstep(1.0, 0.57, _pivot_time)
    # v1027と同じく手本を構え基準で読み、腰・膝・足首をまとめて同じ角度だけ回す。
    _leg_frame(delta)
    if _stance != 0.0:
        frame = Basis(Vector3.UP, -deg_to_rad(_stance)) * frame
    _compose(_rel, clock)
    if jumped:
        _turn_time = (TURN_SECONDS + 0.035 * smoothstep(110.0, 165.0, absf(far))) / turn_ratio
    _bridge(jumped, delta)
    if jumped:
        # 切り返しの初速は旧姿勢で既に引き継いだ。前の遊脚の速度をもう一度足さない。
        _pace = [Vector3.ZERO, Vector3.ZERO]
        _turn_scale = smoothstep(30.0, 140.0, absf(far))
        _turn_room = 1.0
    else:
        _turn_room = move_toward(_turn_room, 0.0, delta / (_turn_time + STEP_SECONDS))
    var size := leg / MODEL_LEG
    var floor_y := body.global_position.y + FLOOR_Y
    var root := rig.global_position
    # 腰。高さは床の足首から測り、両足の靴底の厚みを足す
    var hip_c := _vec(0) * leg
    var hips := Vector3(root.x, floor_y + (float(sole[0]) + float(sole[1])) * 0.5, root.z) + frame * hip_c
    # 武器の構えで変わる、腰と胸の分け合いの差
    # 脚が長い機体は、同じ速さなら小股で済む。その分だけ膝を伸ばして高く走る
    # スタジオで腰を高くしてある機体は、大きい方を使う
    hips.y += maxf(leg * LONG_TALL * maxf(0.0, 1.0 - _long_time(size) / size * sqrt(maxf(1.0, speed / Table.SPEED))), tall) + 0.03 * heavy * leg
    hips.y += (_row[1] - _hip_mean(_rel)) * leg * float(own.bob) * 0.01
    if pivot > 0.0:
        hips.y = lerpf(hips.y, floor_y + (float(sole[0]) + float(sole[1])) * 0.5 + 0.80 * leg, pivot * 0.85)
    var hip_q := Basis(_quat(3))
    var basis := frame * hip_q
    # 斜め後ろ。構えのぶん右を向いた腰を敵の正面へ戻し、足を開き、振る足を外へ回す（本編で9体に入れた直しと同じ）
    # 向きを急に変えた時に、開き方と腰の向きを1コマで切り替えない
    var opens := [smoothstep(108.0, 128.0, _rel) * smoothstep(176.0, 158.0, _rel), smoothstep(-108.0, -128.0, _rel) * smoothstep(-176.0, -158.0, _rel),
        smoothstep(-78.0, -88.0, _rel) * smoothstep(-104.0, -94.0, _rel)]
    for i in 3:
        _opens[i] = opens[i] if is_nan(_opens[i]) else move_toward(_opens[i], opens[i], delta * OPEN_PACE)
    var rear: float = _opens[0] + _opens[1]
    var left: float = _opens[2]
    var narrow := maxf(0.0, -wider) # 腰幅の狭い脚は、開く所では手本の幅まで戻す
    var ahead := frame.inverse() * basis * Vector3.FORWARD
    var facing := rad_to_deg(atan2(ahead.x, -ahead.z)) # 右向きが正
    var straight := _psi if _reverse else 0.0 # 後退時の腰は武器の構えに合わせる
    # 横から後ろへ急に変えても、腰は1コマで回さない
    var back_goal := Run176.rear(_way) if _reverse else smoothstep(95.0, 118.0, absf(_rel))
    _back = back_goal if is_nan(_back) else move_toward(_back, back_goal, delta / TURN_SECONDS)
    var back := _back if _reverse else smoothstep(0.0, 1.0, _back)
    var chest := frame.inverse() * (_torso.get_node("Chest") as Node3D).global_basis * Vector3.FORWARD
    var chest_yaw := rad_to_deg(atan2(chest.x, -chest.z))
    straight = facing + clampf(wrapf(straight - facing, -180.0, 180.0), -60.0, 60.0)
    var open := Basis(Vector3.UP, -deg_to_rad(straight - facing) * back)
    basis = open * basis
    var hip_yaw := facing + (straight - facing) * back
    var over_twist := wrapf(hip_yaw - chest_yaw, -180.0, 180.0)
    var spare := maxf(0.0, absf(over_twist) - lerpf(TWIST_LIMIT, 35.0, back)) * signf(over_twist)
    var right_run := smoothstep(0.0, 18.0, -_phi) * smoothstep(40.0, 70.0, _rel) * (1.0 - back)
    var share := CHEST_GIVE + 24.0 * right_run
    _give = lerpf(_give, clampf(spare, -share, share), 1.0 - exp(-_step_time / 0.05))
    # 切り返しで上体の手本が替わる瞬間も、直前の胸の向きから連続して追う。
    var next_chest := chest_yaw + _give + _stance
    if is_finite(_last_chest) and delta > 0.0:
        var step := 720.0 * turn_ratio * delta
        var change := wrapf(next_chest - _last_chest, -180.0, 180.0)
        next_chest = _last_chest + clampf(change, -step, step)
    _last_chest = wrapf(next_chest, -180.0, 180.0)
    next_chest -= _stance
    var give := wrapf(next_chest - chest_yaw, -180.0, 180.0)
    var delta_yaw := wrapf(hip_yaw - next_chest, -180.0, 180.0)
    var short := signf(delta_yaw) * maxf(0.0, absf(delta_yaw) - lerpf(TWIST_LIMIT, 35.0, back))
    # 腰のねじれを戻した角度は、長柄の足先・膝も一緒に戻す。
    var follow := Basis(Vector3.UP, deg_to_rad(short) * right_run)
    basis = Basis(Vector3.UP, deg_to_rad(short)) * basis
    # 踏み替え中、手本の切り替わりと構えの旋回が重なった時は、腰・膝・足先を一緒に追従させる。
    var hip_now := hip_yaw - short + _stance
    if pivot > 0.0 and is_finite(_last_hip) and delta > 0.0:
        var limit := 480.0 * delta * turn_ratio
        var step := wrapf(hip_now - _last_hip, -180.0, 180.0)
        var adjust := clampf(step, -limit, limit) - step
        var twist := wrapf(hip_yaw - short - next_chest, -180.0, 180.0)
        var room := lerpf(TWIST_LIMIT, 35.0, back)
        adjust = clampf(twist + adjust, -room, room) - twist
        var slow := Basis(Vector3.UP, -deg_to_rad(adjust))
        basis = slow * basis
        # 足首の位置にも回転を掛け、腰だけが遅れて左右の足が交差するのを防ぐ。
        follow = slow * follow
        hip_now += adjust
    _last_hip = wrapf(hip_now, -180.0, 180.0)
    _short = lerpf(_short, absf(short) * SHORT_LANE, 1.0 - exp(-_step_time / 0.08))
    var side := basis.x
    side.y = 0.0
    side = side.normalized()
    var middle := ((_legs[0][0] as Node3D).position + (_legs[1][0] as Node3D).position) * 0.5
    var keep := Basis(Vector3.UP, -deg_to_rad(give)) * _torso.global_basis
    # 足の前後の振れは、必ず 速さ×時間。ふつうの速さなら 1 で、手本のまま
    var reach := speed / (_rate * Table.SPEED * _round_pick(Table.CYCLE, _rel) * size)
    var travel := dir
    var span := _gait("rear_span") * _forward * 0.01
    var rear_bend := _gait("rear_bend") * _forward
    var front_bend := _gait("front_bend") * _forward
    var goals := []
    var spread := _gait("width") + absf(sin(deg_to_rad(_way))) * _gait("side_width")
    spread += smoothstep(95.0, 150.0, absf(_way)) * _gait("rear_width")
    var extra_arc := _gait("arc")
    var extra_reach := _gait("reach") * _forward
    var toe_yaw := _gait("toe_out")
    var clearance_mm := _gait("clearance")
    var landing := 0.0
    var drop := 0.0
    var guard := smoothstep(0.0, 0.50, _turn_room) * smoothstep(1.16, 0.89, _turn_room) * _turn_scale
    for i in 2:
        var sgn := -1.0 if i == 0 else 1.0
        var o := 7 + 10 * i
        var ankle := _vec(o)
        var lift := maxf(0.0, (ankle.y + _row[1]) * leg) * lerpf(1.0, clampf(reach, 0.3, 1.0), 0.6) * (1.0 - HEAVY_LOW * heavy)
        var point := frame * (ankle * leg)
        var along := point.dot(travel)
        # 床に着いている間に進む長さは、必ず 速さ×時間。手本との差を、着く所と離れる所へ半分ずつ足し、宙で戻す
        var mid := _round_pick(Table.MID[i], _rel) * leg
        var less := minf(reach, 1.0)
        var step_long := speed / _rate * float(_long[i])
        var step_model := Table.SPEED * _round_pick(Table.CYCLE, _rel) * float(_duty[i]) * size * less
        var u: float = _along_u[i]
        var long: float = _long[i]
        var push := (step_long - step_model) * 0.5
        push *= 1.0 - 2.0 * u / long if u < long else -1.0 + 2.0 * smoothstep(0.0, 1.0, (u - long) / (1.0 - long))
        # 床を離れた後と着く前に、着く幅の外へ振り出す分だけを、なめらかに詰める。床に着いている間は触らない
        var dev := (along - mid) * less + push
        var over := absf(dev) - step_long * 0.5
        if over > 0.0:
            var room := REAR_OVER * leg
            dev -= signf(dev) * (over - room * (1.0 - exp(-over / room))) * rear
        point += travel * (mid + dev - along)
        var swing := smoothstep(0.02, 0.12, lift)
        var fore := smoothstep(-0.25, 0.25, dev / leg) # 1で前へ出した足、0で後ろに残した足
        lift = maxf(lift * 0.4, lift * (1.0 + float(own.lift) * 0.01) + swing * 0.001 * lerpf(float(own.kick), float(own.knee), fore))
        point = follow * point
        point += Vector3(hips.x, 0.0, hips.z) + side * sgn * (wider + float(own.width) * 0.001 * (1.0 - rear) + narrow * (rear + left) + (LEFT_LANE + _short + LEFT_ARC * swing) * left * _long_time(size) + float(lanes[0]) * float(_opens[0]) + float(lanes[1]) * float(_opens[1]))
        if spread != 0.0 or extra_arc != 0.0 or extra_reach != 0.0:
            point += (travel * extra_reach + side * sgn * (spread + swing * extra_arc)) * 0.001
        point.y = 0.0
        point = _hold(i, point, lift, turned, delta)
        if pivot > 0.0:
            var center := Vector3(hips.x, 0.0, hips.z) + side * sgn * clampf(half + 0.085 * leg, 0.265 * leg, 0.34 * leg)
            point = point.lerp(center, 0.72 * pivot)
            var lane_gap := 0.17 * leg - (point - hips).dot(side) * sgn
            point += side * sgn * maxf(0.0, lane_gap) * smoothstep(0.0, 0.45, pivot)
        if _turn_room > 0.0:
            # 足を置き直す間は、左右の脚が腰の正中線をまたがないようにする。
            var lane := clampf(half + 0.085 * leg, 0.265 * leg, 0.34 * leg)
            var along_side := (point - hips).dot(side) * sgn
            point += side * sgn * (clampf(along_side, lane, lane + 0.045 * leg) - along_side) * guard
        var ground: float = floor_y + float(sole[i])
        var foot := follow * open * frame * Basis(_quat(o + 6))
        # 長い靴と重い機体は、振る足のつま先の上げ下げを小さくする
        var flat := Basis(Vector3.UP, atan2(-foot.x.z, foot.x.x))
        foot = Basis(flat.get_rotation_quaternion().slerp(foot.get_rotation_quaternion(), pitch * (1.0 - back * 0.34)))
        foot = foot * Basis(Vector3.RIGHT, deg_to_rad(lerpf(float(own.toe_back), float(own.toe_front), fore)) * swing)
        if toe_yaw != 0.0:
            foot = Basis(Vector3.UP, -sgn * deg_to_rad(toe_yaw)) * foot
        if pivot > 0.0:
            # 小さな踏み替えで踵を上げすぎると、靴底に押された膝が反対側へ抜ける。
            foot = foot.slerp(flat, 0.78 * pivot)
        # 足首が高くても、靴が傾くとつま先は接地しうる。離地後は靴底を基準に弧を確保する。
        var step_phase := clampf((u - long) / maxf(0.01, 1.0 - long), 0.0, 1.0)
        var arc := smoothstep(0.0, 0.18, step_phase) * smoothstep(1.0, 0.82, step_phase)
        var clearance := minf(0.055 * leg, 0.052) * arc * smoothstep(0.002, 0.032, lift)
        clearance = maxf(clearance, 0.024 * smoothstep(0.006, 0.072, lift))
        # 接地中に足首まわりで靴が滑らないよう、後退時は着地の向きを残し、離地後に徐々に戻す。
        var yaw := atan2(-foot.x.z, foot.x.x)
        if lift > 0.028 or back < 0.1 or turned:
            _plant_yaw[i] = NAN
        elif is_nan(_plant_yaw[i]) and lift < 0.014:
            _plant_yaw[i] = yaw
        var drift := 0.0
        if is_finite(_plant_yaw[i]):
            drift = clampf(wrapf(float(_plant_yaw[i]) - yaw, -PI, PI), -0.38, 0.38) * back
        _yaw_offset[i] = move_toward(float(_yaw_offset[i]), drift, delta * 6.0)
        foot = Basis(Vector3.UP, float(_yaw_offset[i])) * foot
        if clearance_mm != 0.0:
            lift = maxf(0.0, lift + clearance_mm * arc * 0.001)
            clearance = maxf(0.0, clearance + clearance_mm * arc * 0.001)
        var sole_floor := floor_y + _sole_depth(i, foot)
        point.y = maxf(ground + lift, sole_floor + maxf(clearance, float(_hop[i])))
        var air_edit := arc * smoothstep(0.008, 0.070, point.y - sole_floor)
        if span != 0.0 and dev < 0.0:
            point += travel * (dev * span * air_edit * smoothstep(0.0, 0.15, -dev / leg))
        if pivot > 0.0:
            point.y = lerpf(point.y, minf(point.y, maxf(sole_floor + 0.04 * leg, hips.y - 0.64 * leg)), pivot)
        if _turn_room > 0.0:
            point.y = lerpf(point.y, minf(point.y, maxf(sole_floor + 0.04 * leg, hips.y - 0.61 * leg)), guard)
            # 踏み替えの途中で腰の回転と足運びが重なっても、一瞬で足を振り抜かない。
            var last: Vector3 = _last_step[i]
            if last.is_finite() and delta > 0.0:
                point = point.lerp(last.move_toward(point, leg * 25.0 * delta), _turn_scale)
                point.y = maxf(point.y, sole_floor)
        _last_step[i] = point
        var local_v := _vec(o + 3)
        var from := Vector3(sgn * MODEL_HALF / MODEL_LEG, 0.0, 0.0)
        var whole := ankle - hip_q * from
        var hinge := local_v.cross(whole - local_v)
        if hinge.dot(hip_q.x) < 0.0:
            hinge = -hinge
        hinge = hinge.normalized() if hinge.length() > 0.004 else hip_q.x
        var hinge_dir := follow * open * frame * hinge
        if pivot > 0.0:
            hinge_dir = hinge_dir.lerp(basis.x, pivot)
        if _turn_room > 0.0:
            hinge_dir = hinge_dir.lerp(basis.x, smoothstep(0.0, 0.7, _turn_room) * _turn_scale)
        goals.append([point, point.y - ground, foot, hinge_dir, air_edit * lerpf(rear_bend, front_bend, fore), sole_floor])
        landing = maxf(landing, 1.0 - smoothstep(0.0, long * 0.5, absf(u - long * 0.5)))
    var sway := _gait("sway")
    if sway != 0.0:
        hips += side * (0.001 * sway * sin(TAU * clock))
    hips.y += 0.001 * (_gait("waist") * _forward - _gait("sink") * landing)
    # 足の目標を固定した後で骨盤と上体を一緒に動かし、股関節から解き直す。
    var axis_edit: bool = gear.part_tuning.axis_change()
    if axis_edit:
        var change: Transform3D = gear.part_tuning.axis_pose(front, _forward)
        hips += change.origin
        basis = change.basis * basis
        keep = change.basis * keep
    var leg_id: String = gear.current_for("legs")
    var reverse_legs: bool = leg_id in ["SPK", "TAL"] and not gear.part_tuning.muted and gear.part_tuning.motion_key() == "run" and gear.split_joints.has_method("plan")

    if reverse_legs:
        gear.split_joints.planned_leg = leg_id
        var bounce := cos(TAU * 2.0 * (float(_along_u[0]) - 0.5 * float(_long[0])))
        hips.y = floor_y + float(sole[0]) + leg * ((0.84 if leg_id == "SPK" else 0.80) - 0.025 * bounce * (1.0 + float(own.bob) * 0.01))
        hips.y += 0.001 * (_gait("waist") - _gait("sink") * landing)
        hips.y += 0.001 * _gait("spk_waist" if leg_id == "SPK" else "tal_waist")
        gear.split_joints.plan(self, goals, hips, basis, middle, speed, dir, spread)
    # 着いた足が届く高さまで、腰を下げる
    for i in 2:
        var hip_at: Vector3 = hips + basis * ((_legs[i][0] as Node3D).position - middle)
        var to: Vector3 = goals[i][0] - hip_at
        var most := leg * 0.99
        var flat := Vector2(to.x, to.z).length()
        var near_ground := 1.0 - smoothstep(0.01, 0.13, float(goals[i][1]))
        drop = maxf(drop, near_ground * (-to.y - sqrt(maxf(0.01, most * most - flat * flat))))
    # 向きを急に変えた時に、残った足へ引かれて腰が1コマで落ちないよう、速さに上限を付ける
    _sink = move_toward(_sink, lerpf(_sink, maxf(0.0, drop), 1.0 - exp(-delta / 0.03)), SINK_SPEED * delta)
    hips.y -= _sink
    _waist.global_transform = Transform3D(basis.scaled_local(_waist.global_basis.get_scale()), hips - basis * middle)
    _torso.global_basis = keep
    for i in 2:
        _solve(i, goals[i][0], basis, goals[i][3], goals[i][2], right_run)
        if goals[i][4] != 0.0:
            gear.part_tuning.swing_knee(_legs[i][2], goals[i][4], goals[i][5])
    _open_arms(delta, clock)

var _last_step := [Vector3.INF, Vector3.INF]
var _turn_scale := 0.0
var _turn_room := 0.0 # 急な切り返し直後だけ使う踏み替えの残り割合
var _root_seen := Vector3.INF
var _sink := 0.0
var _last_chest := NAN
var _give := 0.0
var _short := 0.0
var _step_time := 0.0
var _bend := [NAN, NAN]
var _hinge := [Vector3.ZERO, Vector3.ZERO]
var _spot := [Vector3.INF, Vector3.INF]
var _off := [Vector3.ZERO, Vector3.ZERO]
var _hop := [0.0, 0.0]
var _free := [0.0, 0.0]
var _seen := [Vector3.INF, Vector3.INF]
var _pace := [Vector3.ZERO, Vector3.ZERO]
## 着いた足は床の同じ所に留め、向きや走り方が変わった分のずれは、足が宙にある間に消す。離れすぎたら軽く上げて踏み替える。
func _hold(i: int, point: Vector3, lift: float, turned: bool, delta: float) -> Vector3:
    var off: Vector3 = _off[i]
    var spot: Vector3 = _spot[i]
    _free[i] = maxf(0.0, float(_free[i]) - delta)
    var seen: Vector3 = _seen[i]
    if seen.is_finite() and delta > 0.0:
        if turned: # 進む向きが急に変わった。足の行き先の跳びを、ずれとして受ける
            off += seen + (_pace[i] as Vector3) * delta - point
        else:
            _pace[i] = (point - seen) / delta
    _seen[i] = point
    if lift < 0.006 and float(_free[i]) <= 0.0:
        if not spot.is_finite():
            spot = point + off
            _spot[i] = spot
        off = spot - point
        off.y = 0.0
        if off.length() > STRETCH * leg:
            _free[i] = STEP_SECONDS
    if lift >= 0.006 or float(_free[i]) > 0.0:
        _spot[i] = Vector3.INF
        var left := off.length()
        if left > 0.0001:
            off *= maxf(left * exp(-delta / (0.030 if float(_free[i]) > 0.0 else 0.060)), left - 9.0 * delta) / left
    _off[i] = off
    _hop[i] = lerpf(_hop[i], 0.055 * smoothstep(0.02, 0.12, off.length()) if not (_spot[i] as Vector3).is_finite() else 0.0, 1.0 - exp(-delta / 0.022))
    return point + off

## 股、膝、足首を、足の行き先から決める。膝は体の前を向き、長さは変えない。
func _solve(i: int, goal: Vector3, hip_basis: Basis, axis: Vector3, foot_basis: Basis, right_run: float) -> void:
    var thigh: Node3D = _legs[i][0]
    var shin: Node3D = _legs[i][1]
    var foot: Node3D = _legs[i][2]
    var sgn := -1.0 if i == 0 else 1.0
    var t := shin.position
    var s := foot.position
    var at := thigh.global_position
    var v := goal - at
    var lt := t.length()
    var ls := s.length()
    var far := lt + ls
    var d := clampf(v.length(), maxf(absf(lt - ls) + 0.02, far * 0.36), far * 0.997)
    var a := t.y * s.y + t.z * s.z
    var b := t.z * s.y - t.y * s.z
    var c := clampf((d * d - lt * lt - ls * ls - 2.0 * t.x * s.x) / (2.0 * sqrt(a * a + b * b)), -1.0, 1.0)
    var bend := atan2(b, a) - acos(c)
    # 左構えで右に進むとき、遊脚を伸ばし切る直前に膝が跳ねないようにする。
    # 曲げる側と着地には制限をかけず、接地点は維持する。
    if right_run > 0.0 and is_finite(_bend[i]) and _step_time > 0.0:
        var air := smoothstep(0.012, 0.04, goal.y - rig.get_parent_node_3d().global_position.y - FLOOR_Y - float(sole[i]))
        var limit := float(_bend[i]) + deg_to_rad(1800.0) * _step_time
        bend = lerpf(bend, minf(bend, limit), air * right_run)
    _bend[i] = bend
    var end := t + Quaternion(Vector3.RIGHT, bend) * s
    axis = Basis(Vector3.UP, -sgn * deg_to_rad(knee_out)) * axis
    var e := end.normalized()
    var lx := (Vector3.RIGHT - e * e.x).normalized()
    var local := Basis(e, lx, e.cross(lx))
    var vh := v.normalized()
    # 膝の向き。脚が横へ伸びて向きが決まりにくい時に、1コマで回り込ませない
    var wx := (axis - vh * axis.dot(vh)).normalized()
    var seen: Vector3 = hip_basis * (_hinge[i] as Vector3)
    seen -= vh * seen.dot(vh)
    if seen.length_squared() > 0.01:
        var round_by := seen.signed_angle_to(wx, vh)
        var most := KNEE_TURN * _step_time
        if absf(round_by) > most:
            wx = seen.normalized().rotated(vh, clampf(round_by, -most, most))
    if _turn_room > 0.0:
        var neutral := hip_basis.x.slide(vh).normalized()
        var ang := neutral.signed_angle_to(wx, vh) * sgn
        var min_angle := deg_to_rad(9.0)
        if ang < min_angle:
            wx = wx.rotated(vh, sgn * (min_angle - ang) * smoothstep(0.0, 0.5, _turn_room) * _turn_scale)
    if _pivot_time < 1.0:
        var center := hip_basis.x.slide(vh).normalized()
        var share := smoothstep(0.0, 0.30, _pivot_time) * smoothstep(1.0, 0.64, _pivot_time)
        wx = wx.rotated(vh, wx.signed_angle_to(center, vh) * share)
    _hinge[i] = hip_basis.inverse() * wx
    var world := Basis(vh, wx, vh.cross(wx))
    thigh.global_basis = world * local.transposed()
    shin.quaternion = Quaternion(Vector3.RIGHT, bend)
    foot.global_basis = foot_basis
