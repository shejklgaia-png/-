extends RefCounted
## 腕・脚のパーツごとの動きの調整。
##
## 姿勢がすべて決まった後、二重関節の配分(split_joints)の直前に apply() で足し、
## 次の姿勢計算や姿勢の控えの前に restore() で外す。元の動き・IK・接地の計算には混ざらない。
## 調整は「どのパーツか」に付く。腕の調整は、その腕を付けた時だけ効く。
##
## 1件 = {"slot":"arms"|"legs", "part":型式, "motion":動き, "weapon":右手武器, "torso":胴, "v":{…}}
## motion / weapon / torso は "*" で全部。腕の motion "carry" は待機・歩行・ブースト。
## 大剣の "*" は、両手で構える動き(carry と大剣の攻撃・戻り)だけ。ガードや被弾は元から片手を離す。
## 脚の motion は idle 待機 / run 歩行 / start 発進 / stop 停止 / turn その場の旋回。
## 当てはまる件の値を足し合わせる。
## 腕の値(度。左右は L_ / R_): swing 前後 / open わきの開き / twist ひねり / elbow ひじの曲げ
##   / wrist 手首の曲げ / wrist_side 手首の横 / wrist_twist 手首のひねり
## 両手持ちの大剣(weapon "GS"): hold 両手を柄に合わせ直す(0〜100) / grip_x,y,z 握る位置(mm、胸から見て右・上・前) / blade_pitch,yaw,roll 剣先の上げ下げ・水平の向き・刃のひねり(度)
##   / L_out,R_out ひじの張り出し(度)。両手は柄から離れない。
## 脚の値: waist 腰の高さ(mm) / lean 前傾(度) / width 足の間隔(mm、片足) / split 前後の開き(mm)
##   / lift 足を上げる高さ(%) / knee もも上げ(mm) / kick 後ろの蹴り上げ(mm) / toe 空中のつま先(度)
##   / front 前へ出す量(%) / back 後ろへ残す量(%) / time 長さ(%) / sink 沈み込み(%) / tilt 発進・停止の傾き(%)
##   / reach 止まる足を前へ出す距離(mm) / turn 向きを変える速さ(%) / bank 旋回で傾く量(度)
const Data = preload("res://assets/sera_part_tuning_data.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")
const JOINTS := ["Chest", "Neck", "Head", "Waist", "Shoulder_L", "UpperArm_L", "Forearm_L", "Hand_L",
    "Shoulder_R", "UpperArm_R", "Forearm_R", "Hand_R"]
const CARRY := ["idle", "run", "boost"]
const SETTLE := 0.07
const REACH_RESERVE := 0.010
const STRIDE_HALF := 0.35
const HINGE_BIAS := 0.06
const TWO_HAND := ["hold", "grip_x", "grip_y", "grip_z", "blade_pitch", "blade_yaw", "blade_roll", "L_out", "R_out"]

var rig: Node3D
var equipment: RefCounted
var entries: Array = []
## 比べて見るために、調整だけを止める。
var muted := false
## 止めて直す時は、なじませずすぐ見せる。
var snap := false
var _now := {"arms": {}, "legs": {}}
var _joints: Dictionary = {}
var _saved: Dictionary = {}
var _shown: Dictionary = {}
var _waist_shift := Vector3.ZERO
var _waist_shown := Vector3.ZERO
## 画面に出す前に付け直しが要る(1コマの途中で外した)。
var lifted := false
var _yaw_before := INF
var _yaw_rate := 0.0


func setup(owner_rig: Node3D, handler: RefCounted) -> void:
    rig = owner_rig
    equipment = handler
    entries = Data.ENTRIES
    _joints.clear()
    var bones: Dictionary = rig.get("bones")
    for uid in bones:
        var bone: Node3D = bones[uid]
        if String(bone.name) in JOINTS and not _joints.has(String(bone.name)):
            _joints[String(bone.name)] = bone


func set_entries(list: Array) -> void:
    restore()
    entries = list


# ---- どの調整が効くか ---------------------------------------------------

func motion_key() -> String:
    var clip := String(rig.get("current_clip"))
    var v107: RefCounted = rig.get("v107")
    if clip in rig.RUN_CLIPS:
        if v107 != null and int(v107.get("transition")) == 1:
            return "start"
        if v107 != null and int(v107.get("transition")) == 2:
            return "stop"
        return "run"
    if clip == rig.WAIT_CLIP:
        return "turn" if v107 != null and int(v107.get("turn_stage")) != 0 else "idle"
    if clip in rig.BOOST_CLIPS:
        return "boost"
    if clip in [rig.GUARD_CLIP, rig.GUARD_REACTION_CLIP]:
        return "guard"
    return clip


## 腕は、発進・停止を歩行、その場の旋回を待機に含める。
static func arm_motion(key: String) -> String:
    return {"start": "run", "stop": "run", "turn": "idle"}.get(key, key)


func total(slot: String, motion: String) -> Dictionary:
    var result := {}
    if muted or entries.is_empty() or equipment == null:
        return result
    var part := String(equipment.call("current_for", slot))
    for entry: Dictionary in entries:
        if entry.get("slot") != slot or entry.get("part") != part:
            continue
        var scope := String(entry.get("motion", "*"))
        if scope not in ["*", motion] and not (scope == "carry" and motion in CARRY):
            continue
        if scope == "*" and slot == "arms" and not _both_hands(motion):
            continue
        if entry.get("weapon", "*") not in ["*", String(equipment.call("current_for", "weapon_r"))]:
            continue
        if entry.get("torso", "*") not in ["*", String(equipment.call("current_for", "torso"))]:
            continue
        var values: Dictionary = entry.get("v", {})
        for key in values:
            result[key] = float(result.get(key, 0.0)) + float(values[key])
    if slot == "arms":
        return _arm_values(result)
    return result


func _both_hands(motion: String) -> bool:
    if String(equipment.call("current_for", "weapon_r")) != "GS":
        return true
    return motion in CARRY or motion.begins_with("Heavy_")


## 両手持ちではひじは柄から決まる。片手用と両手用の値を混ぜない。
func _arm_values(values: Dictionary) -> Dictionary:
    var both := String(equipment.call("current_for", "weapon_r")) == "GS"
    var result := {}
    for key in values:
        if (key in TWO_HAND) == both and float(values[key]) != 0.0:
            result[key] = values[key]
    if both and not result.is_empty():
        result["hold"] = 100.0
    return result


## 発進・停止・旋回・歩幅の計算が読む倍率。調整がなければ必ず 1.0 を返す。
func ratio(motion: String, key: String) -> float:
    if muted or entries.is_empty():
        return 1.0
    return clampf(1.0 + float(total("legs", motion).get(key, 0.0)) * 0.01, 0.2, 3.0)


func amount(motion: String, key: String) -> float:
    if muted or entries.is_empty():
        return 0.0
    return float(total("legs", motion).get(key, 0.0))


## 歩幅を変えたぶん歩調を合わせ、地面に着いた足が滑らないようにする。
func stride_mean() -> float:
    return (ratio("run", "front") + ratio("run", "back")) * 0.5


func _legs_target() -> Dictionary:
    var key := motion_key()
    if key == "start" or key == "stop":
        # 待機と歩行の間をつなぐ。沈み込みなどは発進・停止の計算の中で効く。
        var v107: RefCounted = rig.get("v107")
        var u: float = float(v107.get("transition_time")) / (v107.START_SECONDS if key == "start" else v107.STOP_SECONDS)
        var mix := smoothstep(0.0, 1.0, clampf(u, 0.0, 1.0))
        return _blend(total("legs", "idle"), total("legs", "run"), mix if key == "start" else 1.0 - mix)
    if key in ["turn", "idle"]:
        return total("legs", "idle")
    return total("legs", "run") if key == "run" else {}


static func _blend(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
    var result := {}
    for key in a:
        result[key] = lerpf(float(a[key]), float(b.get(key, 0.0)), w)
    for key in b:
        if not a.has(key):
            result[key] = float(b[key]) * w
    return result


func _settle(slot: String, target: Dictionary, delta: float) -> Dictionary:
    var now: Dictionary = _now[slot]
    if now.is_empty() and target.is_empty():
        return now
    var next := target.duplicate() if snap else _blend(now, target, 1.0 - exp(-maxf(delta, 0.0) / SETTLE))
    for key in next.keys():
        if not target.has(key) and absf(float(next[key])) < 0.01:
            next.erase(key)
        elif target.has(key) and absf(float(next[key]) - float(target[key])) < 0.001:
            next[key] = float(target[key])
    _now[slot] = next
    return next


# ---- 足して、外す -------------------------------------------------------

func restore() -> void:
    if _saved.is_empty():
        return
    # ネクサスの立ち姿のように、後から別の姿勢へ書き換えられた骨には触らない。
    for bone: Node3D in _saved:
        if is_instance_valid(bone) and absf(bone.quaternion.dot(_shown.get(bone, bone.quaternion))) > 0.999999:
            bone.quaternion = _saved[bone]
    _saved.clear()
    _shown.clear()
    if _waist_shift != Vector3.ZERO and _joints.has("Waist"):
        var waist: Node3D = _joints.Waist
        if waist.position.distance_squared_to(_waist_shown) < 1e-8:
            waist.position -= _waist_shift
    _waist_shift = Vector3.ZERO


func applied() -> bool:
    return not _saved.is_empty()


func _keep(bone: Node3D) -> void:
    if not _saved.has(bone):
        _saved[bone] = bone.quaternion


func apply(delta: float) -> void:
    lifted = false
    if rig == null or equipment == null or bool(rig.get_meta("sera_screening_only", false)):
        return
    if entries.is_empty() and (_now.arms as Dictionary).is_empty() and (_now.legs as Dictionary).is_empty():
        return
    restore()
    _watch_turn(delta)
    var legs := _settle("legs", _legs_target() if ModularArmor.uses_standard_legs(String(equipment.call("current_for", "legs"))) else {}, delta)
    if not legs.is_empty():
        _present_legs(legs)
    var arms := _settle("arms", total("arms", arm_motion(motion_key())), delta)
    if not arms.is_empty():
        if String(equipment.call("current_for", "weapon_r")) == "GS":
            _present_two_hands(arms)
        else:
            _present_arms(arms)
        if String(equipment.call("current_for", "arms")) == "C":
            var adapter: RefCounted = equipment.get("preview_arm_adapter")
            if adapter != null:
                adapter.call("restore_weapon_mounts")
                adapter.call("sample_pose", true)
                adapter.call("align_weapon_mounts")
    for bone: Node3D in _saved:
        _shown[bone] = bone.quaternion
    if _joints.has("Waist"):
        _waist_shown = (_joints.Waist as Node3D).position


## ネクサスの展示は止まった姿勢を毎回書き直すので、外さずそのまま残す。
func bake_exhibit() -> void:
    restore()
    var arms := total("arms", "idle")
    if not arms.is_empty():
        _present_two_hands(arms)
    _saved.clear()
    _shown.clear()


func _watch_turn(delta: float) -> void:
    var v107: RefCounted = rig.get("v107")
    if v107 == null or delta <= 0.0:
        return
    var yaw := float(v107.get("heading"))
    var rate := 0.0 if is_inf(_yaw_before) else wrapf(yaw - _yaw_before, -PI, PI) / delta
    _yaw_before = yaw
    _yaw_rate = lerpf(_yaw_rate, clampf(rate, -4.0, 4.0), 1.0 - exp(-delta / 0.12))


# ---- 腕 -----------------------------------------------------------------

func _present_arms(v: Dictionary) -> void:
    for side: String in ["L", "R"]:
        var out := -1.0 if side == "L" else 1.0
        var value := func(key: String) -> float: return deg_to_rad(float(v.get(side + "_" + key, 0.0)))
        var shoulder: Node3D = _joints["Shoulder_" + side]
        var upper: Node3D = _joints["UpperArm_" + side]
        var fore: Node3D = _joints["Forearm_" + side]
        var hand: Node3D = _joints["Hand_" + side]
        var swing: float = value.call("swing")
        var open: float = value.call("open")
        var twist: float = value.call("twist")
        if swing != 0.0 or open != 0.0 or twist != 0.0:
            _keep(upper)
            # 前後と開きは胸の向き、ひねりは上腕の長軸(X)まわり。
            var turn := Quaternion(Vector3.RIGHT, swing) * Quaternion(Vector3.BACK, open * out)
            var seat := shoulder.quaternion
            upper.quaternion = (seat.inverse() * turn * seat * upper.quaternion * Quaternion(Vector3.RIGHT, twist)).normalized()
        var elbow: float = value.call("elbow")
        if elbow != 0.0:
            _keep(fore)
            # 全機体で、ひじは上腕座標のYまわりに曲がる。まっすぐより反対へは曲げない。
            var axis := Vector3.UP * out
            var reach := (fore.quaternion * hand.position).normalized()
            var bend := atan2(axis.dot(Vector3(out, 0, 0).cross(reach)), Vector3(out, 0, 0).dot(reach))
            # 前腕が横へ振れていても、上腕と前腕のなす角がちょうど指定の度数だけ変わるように回す。
            var side_slope := maxf(0.05, sqrt(maxf(0.0, 1.0 - reach.y * reach.y)))
            var wanted := signf(bend) * acos(clampf(cos(bend) * side_slope, -1.0, 1.0)) + elbow
            var hinge := acos(clampf(cos(clampf(wanted, 0.0, maxf(deg_to_rad(160.0), absf(bend)))) / side_slope, -1.0, 1.0))
            fore.quaternion = (Quaternion(axis, maxf(hinge, minf(bend, deg_to_rad(1.0))) - bend) * fore.quaternion).normalized()
        var wrist := Vector3(value.call("wrist_twist"), value.call("wrist") * out, value.call("wrist_side") * out)
        if wrist != Vector3.ZERO:
            _keep(hand)
            hand.quaternion = (hand.quaternion * Quaternion(Vector3.UP, wrist.y) * Quaternion(Vector3.BACK, wrist.z)
                * Quaternion(Vector3.RIGHT, wrist.x)).normalized()


## 両手を柄に付けたまま、握る位置・剣の角度・ひじの張り出しを変える。
## 肩幅は胴と腕の組で変わるので、手の位置は胸から決め、両ひじをその都度解き直す。
func _present_two_hands(v: Dictionary) -> void:
    var heavy: RefCounted = rig.get("heavy_sword")
    if heavy == null or not is_instance_valid(heavy.get("sword")):
        return
    var limbs: Array[Node3D] = []
    for side: String in ["L", "R"]:
        for joint in ["UpperArm_", "Forearm_", "Hand_"]:
            limbs.append(_joints[joint + side])
            _keep(_joints[joint + side])
    var before: Array = limbs.map(func(bone: Node3D) -> Quaternion: return bone.quaternion)
    var hand_r := _chain("R")
    var hand_l := _chain("L")
    # 剣先の上げ下げ・水平の向き・刃のひねりは、いまの刃の向きを基準にする。
    var blade: Node3D = heavy.get("sword")
    var edge: Vector3 = (hand_r.basis * blade.transform.basis * (heavy.TIP - heavy.BASE)).normalized()
    var level: Vector3 = edge.cross(Vector3.UP)
    var turn: Quaternion = Quaternion(Vector3.UP, deg_to_rad(float(v.get("blade_yaw", 0.0))))
    if level.length_squared() > 0.0001:
        turn = turn * Quaternion(level.normalized(), deg_to_rad(float(v.get("blade_pitch", 0.0))))
    turn = (turn * Quaternion(edge, deg_to_rad(float(v.get("blade_roll", 0.0))))).normalized()
    var move := Vector3(float(v.get("grip_x", 0.0)), float(v.get("grip_y", 0.0)), -float(v.get("grip_z", 0.0))) * 0.001
    if move != Vector3.ZERO or not turn.is_equal_approx(Quaternion.IDENTITY):
        var palm: Vector3 = heavy.get("grip")
        var basis_r := Basis(turn) * hand_r.basis
        heavy.call("_reach", "R", hand_r * palm + move - basis_r * palm, 1.0)
        _face_hand("R", basis_r)
        _face_hand("L", Basis(turn) * hand_l.basis)
    # 肩幅が広い組では、一度では右手が寄りきらない。
    for i in 2:
        heavy.call("fit_grasp", 1.0)
    for side: String in ["L", "R"]:
        _resolve_elbow(side, before.slice(0, 3) if side == "L" else before.slice(3, 6))
        var lift := deg_to_rad(float(v.get(side + "_out", 0.0))) * (1.0 if side == "L" else -1.0)
        if lift != 0.0:
            _swivel(side, lift)
    var weight := clampf(float(v.get("hold", 100.0)) * 0.01, 0.0, 1.0)
    if weight < 0.999:
        for i in limbs.size():
            limbs[i].quaternion = (before[i] as Quaternion).slerp(limbs[i].quaternion, weight)


func _chain(side: String) -> Transform3D:
    return (_joints["Shoulder_" + side] as Node3D).transform * (_joints["UpperArm_" + side] as Node3D).transform \
        * (_joints["Forearm_" + side] as Node3D).transform * (_joints["Hand_" + side] as Node3D).transform


func _face_hand(side: String, basis: Basis) -> void:
    var above := (_joints["Shoulder_" + side] as Node3D).transform.basis * (_joints["UpperArm_" + side] as Node3D).transform.basis \
        * (_joints["Forearm_" + side] as Node3D).transform.basis
    (_joints["Hand_" + side] as Node3D).quaternion = (above.inverse() * basis).orthonormalized().get_rotation_quaternion()


## 手の行き先はそのままに、ひじを解き直す。腕が伸び切った姿勢から手を寄せると
## ひじの曲がる向きが裏返ることがあるので、元の腕の形ごと新しい手首の方へ向けてから折る。
func _resolve_elbow(side: String, was: Array) -> void:
    var shoulder: Node3D = _joints["Shoulder_" + side]
    var upper: Node3D = _joints["UpperArm_" + side]
    var fore: Node3D = _joints["Forearm_" + side]
    var hand: Node3D = _joints["Hand_" + side]
    var goal := _chain(side)
    var solved := [upper.quaternion, fore.quaternion, hand.quaternion]
    upper.quaternion = was[0]
    fore.quaternion = was[1]
    hand.quaternion = was[2]
    var u := shoulder.transform * upper.transform
    var e := u * fore.transform
    var h := e * hand.transform
    if goal.origin.distance_squared_to(h.origin) < 0.000001:
        _face_hand(side, goal.basis)
        return
    var from := (h.origin - u.origin).normalized()
    var to := (goal.origin - u.origin).normalized()
    # 伸び切った腕では、ひじの点が線の反対側へ揺れる。蝶番の向き(上腕のZ側へ折れる)を足して決める。
    var pole := ((e.origin - u.origin).slide(from) + u.basis.z.normalized().slide(from) * HINGE_BIAS).normalized()
    if pole.is_zero_approx() or from.dot(to) < -0.999:
        upper.quaternion = solved[0]
        fore.quaternion = solved[1]
        hand.quaternion = solved[2]
        return
    var turn := Quaternion(from, to)
    var l1 := e.origin.distance_to(u.origin)
    var l2 := h.origin.distance_to(e.origin)
    var d := clampf(goal.origin.distance_to(u.origin), absf(l1 - l2) + 0.001, l1 + l2 - 0.0002)
    var along := (d * d + l1 * l1 - l2 * l2) / (2.0 * d)
    var elbow := u.origin + to * along + turn * pole * sqrt(maxf(0.0, l1 * l1 - along * along))
    var ub := Basis(Quaternion(turn * (e.origin - u.origin).normalized(), (elbow - u.origin).normalized()) * turn) * u.basis
    var eb := Basis(Quaternion(turn * (h.origin - e.origin).normalized(), (u.origin + to * d - elbow).normalized()) * turn) * e.basis
    upper.quaternion = (shoulder.basis.inverse() * ub).orthonormalized().get_rotation_quaternion()
    fore.quaternion = (ub.inverse() * eb).orthonormalized().get_rotation_quaternion()
    _face_hand(side, goal.basis)


## 手首の位置と向きを変えずに、肩と手首を結ぶ線のまわりでひじを回す。
func _swivel(side: String, angle: float) -> void:
    var shoulder: Node3D = _joints["Shoulder_" + side]
    var upper: Node3D = _joints["UpperArm_" + side]
    var hand := _chain(side)
    var root := shoulder.transform * upper.position
    var axis := hand.origin - root
    if axis.length_squared() < 0.0001:
        return
    var seat := shoulder.quaternion
    upper.quaternion = (seat.inverse() * Quaternion(axis.normalized(), angle) * seat * upper.quaternion).normalized()
    _face_hand(side, hand.basis)


# ---- 脚 -----------------------------------------------------------------

func _present_legs(v: Dictionary) -> void:
    var waist: Node3D = _joints.get("Waist")
    var soles: Dictionary = equipment.call("get_active_flat_sole_offsets")
    var wearer := rig.get_parent_node_3d()
    if waist == null or wearer == null or absf(wearer.global_position.y) > 0.05 or not soles.has("L") or not soles.has("R"):
        return
    var chains: Array[Array] = []
    for chain: Array in rig.get("_leg_hinge_constraints"):
        if not bool(chain[6]) and is_instance_valid(chain[5]):
            chains.append(chain)
    if chains.size() != 2:
        return
    var frame := rig.global_basis.orthonormalized()
    var v107: RefCounted = rig.get("v107")
    var speed: Vector3 = v107.get("velocity") if v107 != null else Vector3.ZERO
    var travel := Vector3(speed.x, 0.0, speed.z).normalized() if speed.length_squared() > 0.01 else -frame.z
    var running := motion_key() == "run"
    var floor_y: float = rig.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
    var goals: Array[Transform3D] = []
    var swings: Array[float] = []
    for chain in chains:
        var foot: Node3D = chain[5]
        var left := foot.name == &"Foot_L"
        var goal := foot.global_transform
        var ground := floor_y - float(soles["L" if left else "R"])
        var gap := maxf(0.0, goal.origin.y - ground)
        var along := (goal.origin - waist.global_position).dot(travel)
        if running:
            var raised := smoothstep(0.03, 0.12, gap)
            var rise := gap * float(v.get("lift", 0.0)) * 0.01
            rise += raised * 0.001 * (float(v.get("knee", 0.0)) * smoothstep(0.0, 0.22, along)
                + float(v.get("kick", 0.0)) * smoothstep(0.0, 0.22, -along))
            goal.origin.y = maxf(ground + minf(gap, 0.004), goal.origin.y + rise)
        else:
            goal.origin -= frame.z * float(v.get("split", 0.0)) * 0.001 * (1.0 if along > 0.0 else -1.0)
        goal.origin += frame.x * float(v.get("width", 0.0)) * 0.001 * (-1.0 if left else 1.0)
        goals.append(goal)
        swings.append(smoothstep(0.03, 0.12, maxf(0.0, goal.origin.y - ground)))
    var head: Node3D = _joints.get("Head")
    var gaze := head.global_basis if head != null else Basis.IDENTITY
    _keep(waist)
    var lean := deg_to_rad(float(v.get("lean", 0.0)))
    var bank := deg_to_rad(float(v.get("bank", 0.0))) * clampf(_yaw_rate / 3.2, -1.0, 1.0) if running else 0.0
    if lean != 0.0 or bank != 0.0:
        var side := Vector3.UP.cross(travel)
        var hold := waist.global_basis
        waist.global_basis = Basis(Quaternion(side.normalized(), lean)) * Basis(Quaternion(travel, -bank)) * hold
        if head != null:
            _keep(head)
            head.global_basis = gaze
    _lift_waist(waist, chains, goals, float(v.get("waist", 0.0)) * 0.001)
    var toe := deg_to_rad(float(v.get("toe", 0.0)))
    for i in 2:
        _solve_leg(chains[i], goals[i])
        var foot: Node3D = chains[i][5]
        if toe != 0.0:
            foot.quaternion = (foot.quaternion * Quaternion(Vector3.RIGHT, toe * swings[i])).normalized()


## 腰を動かす。足が届かなくなる高さの手前で、なめらかに止める。
func _lift_waist(waist: Node3D, chains: Array[Array], goals: Array[Transform3D], wanted: float) -> void:
    var room := INF
    for i in 2:
        var hip: Node3D = chains[i][0]
        var offset := goals[i].origin - hip.global_position
        var reach := _leg_length(chains[i]) - REACH_RESERVE
        room = minf(room, offset.y + sqrt(maxf(0.0, reach * reach - offset.x * offset.x - offset.z * offset.z)))
    var shift := wanted
    if wanted > 0.0:
        shift = 0.0 if room <= 0.0 else wanted * tanh(room / wanted)
    elif room < 0.0:
        shift = minf(wanted, room)
    if shift == 0.0:
        return
    var before := waist.position
    waist.global_position.y += shift
    _waist_shift = waist.position - before


func _leg_length(chain: Array) -> float:
    var knee: Node3D = chain[1]
    var foot: Node3D = chain[5]
    return (knee.position.length() + (knee.scale * foot.position).length()) * rig.global_basis.y.length()


## 本編と同じ蝶番の膝・ひねりなしの腿で解く。骨の長さは変えない。靴の向きは保つ。
func _solve_leg(chain: Array, goal: Transform3D) -> void:
    var thigh: Node3D = chain[0]
    var knee: Node3D = chain[1]
    var foot: Node3D = chain[5]
    for bone in [thigh, knee, foot]:
        _keep(bone)
    var reach := _leg_length(chain) - REACH_RESERVE * 0.5
    goal.origin = thigh.global_position + (goal.origin - thigh.global_position).limit_length(reach)
    var delta := ((chain[2] as Quaternion).inverse() * thigh.quaternion).normalized()
    var swing: Quaternion = (delta * (rig.call("_leg_axis_twist", delta, chain[4]) as Quaternion).inverse()).normalized()
    var bend: Quaternion = rig.call("_leg_axis_twist", ((chain[3] as Quaternion).inverse() * knee.quaternion).normalized(), Vector3.RIGHT)
    rig.call("_fit_hinge_ankle_goal", chain, goal, swing, bend)
    foot.global_basis = goal.basis


# ---- 編集ページ用の読み取り ---------------------------------------------

func readout() -> Dictionary:
    var result := {}
    for side: String in ["L", "R"]:
        var fore: Node3D = _joints["Forearm_" + side]
        var hand: Node3D = _joints["Hand_" + side]
        var upper: Node3D = _joints["UpperArm_" + side]
        # 軸が2本あるひじ・ひざは骨の原点がずれるので、部品の長軸の向きどうしで測る。
        var along := upper.global_basis * Vector3(-1.0 if side == "L" else 1.0, 0.0, 0.0)
        result["elbow_" + side] = rad_to_deg(along.angle_to(fore.global_basis * hand.position))
    for chain: Array in rig.get("_leg_hinge_constraints"):
        if bool(chain[6]) or not is_instance_valid(chain[5]):
            continue
        var side := "L" if chain[5].name == &"Foot_L" else "R"
        var ankle: Vector3 = chain[5].global_position
        result["knee_" + side] = rad_to_deg((chain[0].global_basis * (chain[4] as Vector3)).angle_to(chain[1].global_basis * chain[5].position))
        var soles: Dictionary = equipment.call("get_active_flat_sole_offsets")
        result["gap_" + side] = (ankle.y + float(soles.get(side, 0.0)) - rig.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y) * 1000.0
        result["foot_" + side] = [ankle.x, ankle.y, ankle.z]
    result["waist"] = (_joints.Waist as Node3D).global_position.y * 1000.0
    return result
