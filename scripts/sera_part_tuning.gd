extends RefCounted
## 頭・胴・腕・脚のパーツごとの動きの調整。
##
## 姿勢がすべて決まった後、二重関節の配分(split_joints)の直前に apply() で足し、
## 次の姿勢計算や姿勢の控えの前に restore() で外す。元の動き・IK・接地の計算には混ざらない。
## 調整は「どのパーツか」に付く。腕の調整は、その腕を付けた時だけ効く。
##
## 1件 = {"slot":"head"|"torso"|"arms"|"legs", "part":型式, "motion":動き, "weapon":右手武器, "torso":胴, "v":{…}}
## motion / weapon / torso は "*" で全部。motion は "carry" が待機・歩行・ブースト、"strike" が攻撃の全部の段。
## 腕だけは "shield":左手の盾 も付けられる。ないか "*" ならどの盾でも。両手の武器などで盾を構えていない時は効かない。
## 大剣の腕の "*" は、両手で構える動き(carry と大剣の攻撃・戻り)だけ。ガードや被弾は元から片手を離す。
## 動き: idle 待機 / run 歩行 / boost ブースト / step ステップ / jump ジャンプ / land 着地 / rush 突進 / guard ガード
##   / Damageknock 被弾 / Bash 盾殴り / 攻撃は動作名。脚だけは start 発進 / stop 停止 / turn その場の旋回 も分ける。
## 当てはまる件の値を足し合わせる。角度は度、長さは mm、% は元の量への増減。どれも 0 が「元のまま」。
##
## 脚
##   腰: waist 高さ(400 より上は直立に近づける) / waist_x 右へ / waist_z 前へ / bob 上下の動きの大きさ(%) / breath 息づかいの上下 / sway 支える足への寄り / ground 浮いた足を床へ近づける(%)
##       / lean 前傾 / side 右への傾き / hip 右への向き / bank 旋回で傾く量 / sink 沈み込み(%) / tilt 発進・停止の傾き(%)
##   足: lift 上げる高さ(%) / knee 前へ出した足の高さ / kick 後ろの足の高さ / front 前へ出す量(%) / back 後ろへ残す量(%)
##       / step 足の開きの大きさ(%) / split 前後の開き / width 間隔(片足) / reach 止まる足を前へ
##   ひざ: knee_max 曲がりの上限(150度からの差。負) / knee_min 曲がりの下限 / knee_out 外への開き
##   足首: toe 空中のつま先 / toe_front 前へ出した足 / toe_back 後ろの足 / heel 床の足のかかと上げ / toe_out つま先の開き / ankle_roll 足裏の外への傾き
##   速さ: time 長さ(%) / turn 向きを変える速さ(%)
## 腕(左右は L_ / R_): swing 前後 / open わきの開き / twist ひねり / elbow ひじの曲げ / elbow_max ひじの上限(160度からの差。負)
##   / wrist 手首の曲げ / wrist_side 手首の横 / wrist_twist 手首のひねり / hand_x,y,z 手の位置(外・上・前) / flare ひじの張り出し / amp 振りの大きさ(%)
## 両手持ちの大剣と斧とハンマー(weapon "GS"・"AXH"・"HMA" など。値は別々): hold 両手を柄に合わせ直す(0〜100) / grip_x,y,z 握る位置(胸から見て右・上・前) / blade_pitch,yaw,roll 剣先の上げ下げ・水平の向き・刃のひねり
##   / L_out,R_out ひじの張り出し。両手は柄から離れない。
## 長剣(weapon "LONG" は8種とも、"LSA" などはその1種だけ)も、値は大剣と同じ
## 両手のクロー(weapon "CLAW" は10種とも、"CLA" などはその1種だけ。part は "*"): claw_up 爪先を上へ / claw_out 爪先を外へ / claw_roll ひねり(左右は L_ / R_)
## 格闘腕(weapon "RBF"、part は "RBD"): 値はクローと同じ3つで、拳の向きが変わる
##   構えがクロー専用なので、どの腕でも同じ値を使い、剣や盾を持つ腕の値は足さない。爪先は床へ入れない。
## 胴: lean 前傾 / side 右への傾き / twist 右へのひねり / amp 体の動きの大きさ(%) / breath 息づかいで胸をそらす / shoulder_y,z 肩の高さ・前後
## 頭: nod 上へ向ける / turn 右へ向ける / tilt 右へかしげる / neck_y,z 首の高さ・前後
const Data = preload("res://assets/sera_part_tuning_data.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const JOINTS := ["Torso", "Chest", "Neck", "Head", "Waist", "Shoulder_L", "UpperArm_L", "Forearm_L", "Hand_L",
    "Shoulder_R", "UpperArm_R", "Forearm_R", "Hand_R"]
const CARRY := ["idle", "run", "boost"]
const SETTLE := 0.07
## 攻撃やステップは短いので、早く効かせる。
const QUICK := 0.03
const REACH_RESERVE := 0.010
const STRIDE_HALF := 0.35
const HINGE_BIAS := 0.06
const KNEE_TOP := 150.0
const ELBOW_TOP := 160.0
## 上限・下限の手前から、なめらかに効かせる幅(度)。
const KNEE_EASE := 8.0
## 腰をここより上げる・前後へ動かすと、直立に近づける計算へなめらかに替わる(m)。
## 宙にある足は腰についていき、歩行の腰は、歩き1周の着地を見て決めた一定の高さになる。
const TALL_FROM := 0.40
const TALL_FULL := 0.50
const TALL_MOST := 0.80
const FAR_FROM := 0.15
const FAR_FULL := 0.25
const FAR_MOST := 0.40
## 着地のうち、いちばん上げた時にも足を床へ着けておく割合。
const TALL_CONTACT := 0.4
const TALL_SETTLE := 0.22
const TALL_JOIN := 0.12
## 攻撃などの動きで、足を床へ届かせるために腰を下げてよい量。
const DEEP := 0.15
const TALL_FOLD := 125.0
const GAIT_BINS := 24
## 直立に近い時の、脚を伸ばしきる手前の余り。宙にある足は、もう少し曲げておく。
const TALL_RESERVE := 0.006
const TRAIL_REACH := 0.985
## 歩行で足が脚の長さより遠い時に、腰を引き下げてよい量(m)。残りは足を体の方へ寄せる。
const RUN_SINK := 0.03
## 歩行の一歩ごとに、腰の高さの調整が動いてよい速さ(m/秒)。前進はこの速さに届かない。
const RUN_PACE := 7.0
const BREATH := 3.2
## 足が床にあるとみなす高さと、完全に浮いたとみなす高さ(m)。
const PLANTED := 0.03
const RAISED := 0.12
const CYCLES := ["idle", "run", "boost"]
const LEG_PHASES := ["start", "stop", "turn"]
## 発進・停止・旋回の計算そのものが読む値。姿勢の側では使わない。
const TIMED := ["time", "sink", "tilt", "lift", "reach"]
const CLAW_KEYS := ["L_claw_up", "R_claw_up", "L_claw_out", "R_claw_out", "L_claw_roll", "R_claw_roll"]
const CLAW_FLOOR := 0.04
const TWO_HAND := ["hold", "grip_x", "grip_y", "grip_z", "blade_pitch", "blade_yaw", "blade_roll", "L_out", "R_out"]

var rig: Node3D
var equipment: RefCounted
var entries: Array = []
## 比べて見るために、調整だけを止める。
var muted := false
## 止めて直す時は、なじませずすぐ見せる。
var snap := false
var _now := {"head": {}, "torso": {}, "arms": {}, "legs": {}}
var _joints: Dictionary = {}
var _saved: Dictionary = {}
var _shown: Dictionary = {}
## 動かした骨の、元の位置と見せた位置。
var _moved: Dictionary = {}
## 調整前の姿勢の控え。繰り返す動きはその真ん中、ほかの動きは待機の姿を「大きさ」の基準にする。
var _middle: Dictionary = {}
var _stand: Dictionary = {}
var _middle_key := ""
var _middle_age := 0.0
var _soles: Dictionary = {}
var _skew: Dictionary = {}
var _breath := 0.0
## 歩き1周の、足の位置の控え(型式・動きごとに作り直す)。[時刻, 左の足, 右の足]。足は機体から見た股からの位置と、床からの高さ。
var _gait: Array = []
var _gait_key := ""
var _clock := 0.0
var _delta := 0.0
var _run_shift := INF
var _tall_shift := INF
var _tall_gap := 0.0
var _tall_motion := ""
var _waist_seat := Vector3.ZERO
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
    _picked.clear()


## 部位と型式の合う件だけを、並びのまま控える。1コマに何度も聞かれるので、毎回全部の件を読み直さない
var _picked: Dictionary = {}
var _picked_of: Array = []

func _picks(slot: String, part: String) -> Array:
    if not is_same(_picked_of, entries):
        _picked_of = entries
        _picked.clear()
    var key := slot + "/" + part
    var known: Variant = _picked.get(key)
    if known == null:
        known = entries.filter(func(entry: Dictionary) -> bool: return entry.get("slot") == slot and entry.get("part") in ["*", part])
        _picked[key] = known
    return known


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
    if clip in [rig.STEP_RIGHT_CLIP, rig.STEP_LEFT_CLIP, rig.STEP_BACK_CLIP, rig.STEP_FORWARD_CLIP]:
        return "step"
    if clip == rig.JUMP_CLIP:
        return "land" if bool(rig.get("landing_pose_active")) or bool(rig.get("wait_to_run_landing_active")) else "jump"
    if clip == rig.MELEE_APPROACH_CLIP:
        return "rush"
    return clip


## 腕・胴・頭は、発進・停止を歩行、その場の旋回を待機に含める。攻撃の後の戻りは、行き先の待機に合わせる。
static func arm_motion(key: String) -> String:
    if key.begins_with("ComboRecovery") or key.begins_with("Katana_noto") or key.begins_with("Heavy_Return") or key.begins_with("Claw_Return") or key.begins_with("Hammer_Return"):
        return "idle"
    return {"start": "run", "stop": "run", "turn": "idle"}.get(key, key)


static func is_strike(motion: String) -> bool:
    return motion in ["melee1", "Melee2", "Melee3"] or motion.begins_with("Melee_katana") or motion.begins_with("Heavy_0") or motion.begins_with("Claw_0") or motion.begins_with("Hammer_0") \
        or motion.begins_with("Vespa")


## own: その動きだけに付けた件に限る。
func total(slot: String, motion: String, own := false) -> Dictionary:
    var result := {}
    if muted or entries.is_empty() or equipment == null:
        return result
    # コンボセットの武器は、専用の姿勢をそのまま使う
    if slot == "arms" and not HandRules.combo_for(String(equipment.call("current_for", "weapon_r"))).is_empty():
        return result
    # 納刀は、刀と鞘の位置から両腕を決める。手を放した後は待機の値へ戻す
    if slot == "arms" and rig.katana_noto.guides_arms():
        return result
    var claws := slot == "arms" and bool(equipment.call("claw_equipped"))
    # 槍は槍と盾の両腕を専用の構えと突きで決める。剣を振る腕に付けた値を足すと、両肩が上がる。
    var lance := slot == "arms" and motion not in ["guard", "Bash"] \
        and String(equipment.call("current_for", "weapon_r")) in HandRules.LANCES
    var held := String(equipment.call("current_for", "weapon_r"))
    # 「どのクローでも」は爪10種の値。格闘腕(RBF)とツインブレード腕(TWB)は爪ではないので、自分に付けた値だけを受ける。
    var shared := "" if claws and held not in HandRules.CLAWS else "CLAW" if claws else "*"
    var part := String(equipment.call("current_for", slot))
    for entry: Dictionary in _picks(slot, part):
        var scope := String(entry.get("motion", "*"))
        if scope != motion and (own or not (scope == "*" or scope == "carry" and motion in CARRY or scope == "strike" and is_strike(motion))):
            continue
        if scope == "*" and slot == "arms" and not _both_hands(motion):
            continue
        if lance and entry.get("weapon", "*") == "*":
            continue
        if entry.get("weapon", "*") not in [shared, held] and not (entry.get("weapon") == "LONG" and held in HandRules.LONGSWORDS) \
                and not (entry.get("weapon") == "LNC" and held in HandRules.LANCES):
            continue
        if entry.get("torso", "*") not in ["*", String(equipment.call("current_for", "torso"))]:
            continue
        if entry.get("shield", "*") != "*" and entry.get("shield") != _shield():
            continue
        var values: Dictionary = entry.get("v", {})
        for key in values:
            result[key] = float(result.get(key, 0.0)) + float(values[key])
    if claws:
        for key in result.keys():
            if key not in CLAW_KEYS or float(result[key]) == 0.0:
                result.erase(key)
        return result
    if slot == "arms":
        return _arm_values(result)
    return result


## 今ほんとうに構えている盾。両手の武器や左腕のない腕では、選んだ盾が控えに残っていても "" にする。
func _shield() -> String:
    var why: Dictionary = equipment.call("two_handed_blocker", "weapon_l")
    return String(equipment.call("current_for", "weapon_l")) if why.is_empty() else ""


func _both_hands(motion: String) -> bool:
    var weapon := String(equipment.call("current_for", "weapon_r"))
    if not HandRules.swings_greatsword(weapon):
        return true
    return motion in CARRY or motion.begins_with("Heavy_") or motion.begins_with("Hammer_") \
        or (weapon in HandRules.HAMMERS and motion in ["rush", "step", "jump", "land", "Kick_b", "Damageknock", "Blowback", "Knockdown", "Falldown"])


## 両手持ちではひじは柄から決まる。片手用と両手用の値を混ぜない。
func _arm_values(values: Dictionary) -> Dictionary:
    var both := HandRules.swings_greatsword(String(equipment.call("current_for", "weapon_r")))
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
    return total("legs", arm_motion(key))


## 発進・停止・旋回だけに付けた姿勢の値を、待機・歩行の値に重ねる。
func _legs_wanted() -> Dictionary:
    var result := _legs_target()
    var key := motion_key()
    if key in LEG_PHASES:
        var extra := total("legs", key, true)
        for name_key in extra:
            if name_key not in TIMED:
                result[name_key] = float(result.get(name_key, 0.0)) + float(extra[name_key])
    return result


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
    var next := target.duplicate() if snap else _blend(now, target, 1.0 - exp(-maxf(delta, 0.0) / (SETTLE if arm_motion(motion_key()) in CYCLES else QUICK)))
    for key in next.keys():
        if not target.has(key) and absf(float(next[key])) < 0.01:
            next.erase(key)
        elif target.has(key) and absf(float(next[key]) - float(target[key])) < 0.001:
            next[key] = float(target[key])
    _now[slot] = next
    return next


# ---- 足して、外す -------------------------------------------------------

func restore() -> void:
    if _saved.is_empty() and _moved.is_empty():
        return
    # ネクサスの立ち姿のように、後から別の姿勢へ書き換えられた骨には触らない。
    for bone: Node3D in _saved:
        if is_instance_valid(bone) and absf(bone.quaternion.dot(_shown.get(bone, bone.quaternion))) > 0.999999:
            bone.quaternion = _saved[bone]
    _saved.clear()
    _shown.clear()
    for bone: Node3D in _moved:
        if is_instance_valid(bone) and bone.position.distance_squared_to(_moved[bone][1]) < 1e-8:
            bone.position += (_moved[bone][0] as Vector3) - (_moved[bone][1] as Vector3)
    _moved.clear()


## 調整で動かす前の、骨の位置
func untuned_place(bone: Node3D) -> Vector3:
    return _moved[bone][0] if _moved.has(bone) else bone.position


func applied() -> bool:
    return not _saved.is_empty() or not _moved.is_empty()


func _keep(bone: Node3D) -> void:
    if not _saved.has(bone):
        _saved[bone] = bone.quaternion


func _keep_place(bone: Node3D) -> void:
    if not _moved.has(bone):
        _moved[bone] = [bone.position, bone.position]


func apply(delta: float) -> void:
    lifted = false
    if rig == null or equipment == null or bool(rig.get_meta("sera_screening_only", false)):
        return
    var idle := entries.is_empty()
    for slot in _now:
        idle = idle and (_now[slot] as Dictionary).is_empty()
    if idle:
        equipment.split_joints.plan_hips(delta)
        return
    restore()
    equipment.split_joints.plan_hips(delta)
    _watch_turn(delta)
    _watch_pose(delta)
    _clock += delta
    _delta = delta
    var motion := arm_motion(motion_key())
    var legs := _settle("legs", _legs_wanted() if ModularArmor.uses_standard_legs(String(equipment.call("current_for", "legs"))) else {}, delta)
    if not legs.is_empty():
        _present_legs(legs)
    var body := _settle("torso", total("torso", motion), delta)
    if not body.is_empty():
        _present_torso(body, motion)
    var face := _settle("head", total("head", motion), delta)
    if not face.is_empty():
        _present_head(face)
    var arms := _settle("arms", total("arms", motion), delta)
    if not arms.is_empty():
        if bool(equipment.call("claw_equipped")):
            _present_claws(arms)
        elif HandRules.swings_greatsword(String(equipment.call("current_for", "weapon_r"))):
            _present_two_hands(arms)
        else:
            _present_arms(arms, motion)
        if String(equipment.call("current_for", "arms")) == "C":
            var adapter: RefCounted = equipment.get("preview_arm_adapter")
            if adapter != null:
                adapter.call("restore_weapon_mounts")
                adapter.call("sample_pose", true)
                adapter.call("align_weapon_mounts")
    if not HandRules.swings_greatsword(String(equipment.call("current_for", "weapon_r"))) or not _both_hands(arm_motion(motion_key())):
        _clear_fist()
    _clear_floor()
    for bone: Node3D in _saved:
        _shown[bone] = bone.quaternion
    for bone: Node3D in _moved:
        _moved[bone][1] = bone.position


## ネクサスの展示は止まった姿勢を毎回書き直すので、外さずそのまま残す。
func bake_exhibit() -> void:
    restore()
    var arms := total("arms", "idle")
    if not arms.is_empty():
        _present_two_hands(arms)
    _saved.clear()
    _shown.clear()
    _moved.clear()


func _watch_turn(delta: float) -> void:
    var v107: RefCounted = rig.get("v107")
    if v107 == null or delta <= 0.0:
        return
    var yaw := float(v107.get("heading"))
    var rate := 0.0 if is_inf(_yaw_before) else wrapf(yaw - _yaw_before, -PI, PI) / delta
    _yaw_before = yaw
    _yaw_rate = lerpf(_yaw_rate, clampf(rate, -4.0, 4.0), 1.0 - exp(-delta / 0.12))


## 調整前の姿勢を見ておき、「大きさ」の基準(繰り返しの真ん中、待機の姿)を作る。
func _watch_pose(delta: float) -> void:
    if delta <= 0.0:
        return
    _breath = fmod(_breath + delta / BREATH, 1.0)
    var key := arm_motion(motion_key())
    var fresh := key != _middle_key
    _middle_key = key
    _middle_age = 0.0 if fresh else _middle_age + delta
    var follow := 1.0 if fresh else 1.0 - exp(-delta / 0.8)
    for joint in ["Torso", "Chest", "UpperArm_L", "UpperArm_R", "Forearm_L", "Forearm_R"]:
        if _joints.has(joint):
            var now: Quaternion = (_joints[joint] as Node3D).quaternion.normalized()
            _middle[joint] = now if fresh or not _middle.has(joint) else (_middle[joint] as Quaternion).slerp(now, follow).normalized()
    var hips := _hips()
    _middle["hips"] = hips if fresh or not _middle.has("hips") else (_middle.hips as Vector3).lerp(hips, follow)
    if key == "idle" and _middle_age > 0.25:
        _stand = _middle.duplicate()


## 腰の場所。機体の足元から見た右・上・後ろ。
func _hips() -> Vector3:
    var wearer := rig.get_parent_node_3d()
    if wearer == null or not _joints.has("Waist"):
        return Vector3.ZERO
    return rig.global_basis.orthonormalized().inverse() * ((_joints.Waist as Node3D).global_position - wearer.global_position)


## 「大きさ」の基準と、それをどれだけ信じるか。動きが始まった直後は真ん中がまだ分からない。
func _center(motion: String, joint: String) -> Array:
    if motion in CYCLES:
        return [_middle.get(joint), smoothstep(0.15, 0.9, _middle_age)]
    return [_stand.get(joint), 1.0]


func _scale_swing(motion: String, joint: String, amp: float) -> void:
    var center := _center(motion, joint)
    if amp == 0.0 or center[0] == null:
        return
    var bone: Node3D = _joints[joint]
    _keep(bone)
    var middle: Quaternion = center[0]
    var away := (middle.inverse() * bone.quaternion).normalized()
    if away.w < 0.0:
        away = -away
    var axis := Vector3(away.x, away.y, away.z)
    if axis.length_squared() < 1e-10:
        return
    var angle := 2.0 * atan2(axis.length(), away.w) * (1.0 + maxf(-1.0, amp * 0.01) * float(center[1]))
    bone.quaternion = (middle * Quaternion(axis.normalized(), clampf(angle, -PI * 0.9, PI * 0.9))).normalized()


## 機体から見た向きで骨を回す。
func _turn_bone(bone: Node3D, turn: Quaternion) -> void:
    _keep(bone)
    var frame := rig.global_basis.orthonormalized().get_rotation_quaternion()
    var above := bone.get_parent_node_3d().global_basis.orthonormalized().get_rotation_quaternion()
    bone.quaternion = (above.inverse() * frame * turn * frame.inverse() * above * bone.quaternion).normalized()


func _shift_bone(bone: Node3D, along: Vector3) -> void:
    if along == Vector3.ZERO:
        return
    _keep_place(bone)
    bone.global_position += rig.global_basis.orthonormalized() * along


# ---- 胴と頭 -------------------------------------------------------------

func _present_torso(v: Dictionary, motion: String) -> void:
    var head: Node3D = _joints.get("Head")
    var gaze := head.global_basis if head != null else Basis.IDENTITY
    var amp := float(v.get("amp", 0.0))
    for joint in ["Torso", "Chest"]:
        _scale_swing(motion, joint, amp)
    var turn := Quaternion(Vector3.UP, -deg_to_rad(float(v.get("twist", 0.0))) * 0.5) \
        * Quaternion(Vector3.RIGHT, deg_to_rad(float(v.get("breath", 0.0)) * (0.5 - 0.5 * sin(_breath * TAU)) - float(v.get("lean", 0.0))) * 0.5) \
        * Quaternion(Vector3.BACK, -deg_to_rad(float(v.get("side", 0.0))) * 0.5)
    if not turn.is_equal_approx(Quaternion.IDENTITY):
        # 腹と胸で半分ずつ曲げる。
        for joint in ["Torso", "Chest"]:
            _turn_bone(_joints[joint], turn)
    for side in ["L", "R"]:
        _shift_bone(_joints["Shoulder_" + side], Vector3(0.0, float(v.get("shoulder_y", 0.0)), -float(v.get("shoulder_z", 0.0))) * 0.001)
    if head != null:
        _keep(head)
        head.global_basis = gaze


func _present_head(v: Dictionary) -> void:
    if not _joints.has("Head") or not _joints.has("Neck"):
        return
    _shift_bone(_joints.Neck, Vector3(0.0, float(v.get("neck_y", 0.0)), -float(v.get("neck_z", 0.0))) * 0.001)
    var head: Node3D = _joints.Head
    _keep(head)
    head.quaternion = (head.quaternion * Quaternion(Vector3.UP, -deg_to_rad(float(v.get("turn", 0.0))))
        * Quaternion(Vector3.RIGHT, deg_to_rad(float(v.get("nod", 0.0))))
        * Quaternion(Vector3.BACK, -deg_to_rad(float(v.get("tilt", 0.0))))).normalized()


# ---- 腕 -----------------------------------------------------------------

func _present_arms(v: Dictionary, motion: String) -> void:
    for side: String in ["L", "R"]:
        var out := -1.0 if side == "L" else 1.0
        var value := func(key: String) -> float: return deg_to_rad(float(v.get(side + "_" + key, 0.0)))
        for joint in ["UpperArm_", "Forearm_"]:
            _scale_swing(motion, joint + side, float(v.get(side + "_amp", 0.0)))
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
        var most: float = deg_to_rad(ELBOW_TOP) + minf(0.0, value.call("elbow_max"))
        if elbow != 0.0 or most < deg_to_rad(ELBOW_TOP):
            _keep(fore)
            # 全機体で、ひじは上腕座標のYまわりに曲がる。まっすぐより反対へは曲げない。
            var axis := Vector3.UP * out
            var reach := (fore.quaternion * hand.position).normalized()
            var bend := atan2(axis.dot(Vector3(out, 0, 0).cross(reach)), Vector3(out, 0, 0).dot(reach))
            # 前腕が横へ振れていても、上腕と前腕のなす角がちょうど指定の度数だけ変わるように回す。
            var side_slope := maxf(0.05, sqrt(maxf(0.0, 1.0 - reach.y * reach.y)))
            var wanted := signf(bend) * acos(clampf(cos(bend) * side_slope, -1.0, 1.0)) + elbow
            var hinge := acos(clampf(cos(clampf(wanted, 0.0, maxf(deg_to_rad(160.0), absf(bend)) if most >= deg_to_rad(ELBOW_TOP) else most)) / side_slope, -1.0, 1.0))
            fore.quaternion = (Quaternion(axis, maxf(hinge, minf(bend, deg_to_rad(1.0))) - bend) * fore.quaternion).normalized()
        var wrist := Vector3(value.call("wrist_twist"), value.call("wrist") * out, value.call("wrist_side") * out)
        if wrist != Vector3.ZERO:
            _keep(hand)
            hand.quaternion = (hand.quaternion * Quaternion(Vector3.UP, wrist.y) * Quaternion(Vector3.BACK, wrist.z)
                * Quaternion(Vector3.RIGHT, wrist.x)).normalized()
        var reach_to := Vector3(float(v.get(side + "_hand_x", 0.0)) * out, float(v.get(side + "_hand_y", 0.0)), -float(v.get(side + "_hand_z", 0.0))) * 0.001
        if reach_to != Vector3.ZERO:
            for bone in [upper, fore, hand]:
                _keep(bone)
            var goal := _chain(side)
            goal.origin += reach_to
            _bend_to(side, [upper.quaternion, fore.quaternion, hand.quaternion], goal)
        var spread: float = value.call("flare")
        if spread != 0.0:
            for bone in [upper, hand]:
                _keep(bone)
            _swivel(side, spread * -out)


## クローの手首。甲の向きが構えごとに違うので、骨の軸ではなく、見た目の上下・左右で爪先の向きを変える。
func _present_claws(v: Dictionary) -> void:
    var claws: RefCounted = rig.get("claw_arms")
    var floor_y: float = rig.get_parent_node_3d().global_position.y + rig.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y + CLAW_FLOOR
    for side: String in ["L", "R"]:
        var out := -1.0 if side == "L" else 1.0
        var up := deg_to_rad(float(v.get(side + "_claw_up", 0.0)))
        var away := deg_to_rad(float(v.get(side + "_claw_out", 0.0)))
        var roll := deg_to_rad(float(v.get(side + "_claw_roll", 0.0)))
        if up == 0.0 and away == 0.0 and roll == 0.0:
            continue
        var hand: Node3D = _joints["Hand_" + side]
        var seat := (_joints["Forearm_" + side] as Node3D).global_basis.orthonormalized()
        var from := hand.quaternion
        var basis := seat * Basis(from)
        var point := (basis * Vector3(out, 0.0, 0.0)).normalized()
        var level := point.cross(Vector3.UP)
        var turn := Quaternion(Vector3.UP, -out * away)
        # 真上や真下を向いている時は上下の軸が決まらない。その手前から弱めて、向きが跳ねないようにする。
        if level.length() > 0.0001:
            turn = turn * Quaternion(level.normalized(), up * smoothstep(0.0, 0.25, level.length()))
        turn = turn * Quaternion(point, roll * out)
        var goal := (seat.inverse() * Basis(turn) * basis).orthonormalized().get_rotation_quaternion()
        _keep(hand)
        if claws == null or _claw_low(claws, side) < floor_y:
            hand.quaternion = goal
            continue
        hand.quaternion = goal
        if _claw_low(claws, side) >= floor_y:
            continue
        var near := 0.0
        var far := 1.0
        for i in 7:
            var middle := (near + far) * 0.5
            hand.quaternion = from.slerp(goal, middle)
            if _claw_low(claws, side) < floor_y:
                far = middle
            else:
                near = middle
        hand.quaternion = from.slerp(goal, near)
    _align_arm_blades(claws)


## 前腕と一体の剣は手首で曲がらないので、手首に足した分を肩とひじへ移す。
func _align_arm_blades(claws: RefCounted) -> void:
    if claws == null or not HandRules.is_arm_blade(String(claws.get("worn"))):
        return
    for side: String in ["L", "R"]:
        for joint in ["UpperArm_", "Forearm_", "Hand_"]:
            _keep(_joints[joint + side])
    claws.call("align_blades")


func _claw_low(claws: RefCounted, side: String) -> float:
    var low := INF
    for point: Vector3 in claws.call("tip_lines", side):
        low = minf(low, point.y)
    return low


## 両手を柄に付けたまま、握る位置・剣の角度・ひじの張り出しを変える。
## 肩幅は胴と腕の組で変わるので、手の位置は胸から決め、両ひじをその都度解き直す。
func _present_two_hands(v: Dictionary) -> void:
    var heavy: RefCounted = rig.get("heavy_sword")
    if heavy == null or not is_instance_valid(heavy.get("sword")):
        return
    # F1の手は後から柄へ合わせてある。標準の腕の姿勢に戻してから読む(ハンマーだけ)。
    equipment.call("release_f1_hammer_hands")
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
    var edge: Vector3 = (hand_r.basis * blade.transform.basis * (heavy.tip - heavy.base)).normalized()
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
        heavy.set("short_by", hand_r * palm + move - basis_r * palm - _chain("R").origin)
        _face_hand("R", basis_r)
        _face_hand("L", Basis(turn) * hand_l.basis)
    # 肩幅が広い組では、一度では右手が寄りきらない。
    for i in 2:
        heavy.call("fit_grasp", 1.0)
    _aim_height(heavy, blade)
    for side: String in ["L", "R"]:
        _resolve_elbow(side, before.slice(0, 3) if side == "L" else before.slice(3, 6))
        var lift := deg_to_rad(float(v.get(side + "_out", 0.0))) * (1.0 if side == "L" else -1.0)
        if lift != 0.0:
            _swivel(side, lift)
    var weight := clampf(float(v.get("hold", 100.0)) * 0.01, 0.0, 1.0)
    if weight < 0.999:
        for i in limbs.size():
            limbs[i].quaternion = (before[i] as Quaternion).slerp(limbs[i].quaternion, weight)


## 体の大きさが違う機体で、横に振る高さと、床の手前で止まる高さを合わせる(ハンマーだけ)。両手は柄から離さない。
func _aim_height(heavy: RefCounted, blade: Node3D) -> void:
    var goal: float = heavy.call("aim_goal", rig, _chain("R"))
    if is_nan(goal):
        return
    var up: Vector3 = (_joints["Chest"] as Node3D).global_basis.orthonormalized().inverse() * Vector3.UP
    var palm: Vector3 = heavy.get("grip")
    # 両手を柄へ寄せると握りが少し戻るので、残りをもう一度直す。
    for i in 3:
        var hand := _chain("R")
        var drop: Vector2 = heavy.call("aim_drop", rig, hand, goal)
        if drop == Vector2.ZERO:
            return
        var edge: Vector3 = (hand.basis * blade.transform.basis * (heavy.tip - heavy.base)).normalized()
        var axis: Vector3 = edge.cross(up)
        if axis.length_squared() < 0.0001:
            return
        var tilt := Basis(axis.normalized(), -drop.y)
        var basis_l := tilt * _chain("L").basis
        heavy.call("_reach", "R", hand * palm - up * drop.x - tilt * hand.basis * palm, 1.0)
        _face_hand("R", tilt * hand.basis)
        _face_hand("L", basis_l)
        for k in 2:
            heavy.call("fit_grasp", 1.0)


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
    _bend_to(side, was, _chain(side))


func _bend_to(side: String, was: Array, goal: Transform3D) -> void:
    var shoulder: Node3D = _joints["Shoulder_" + side]
    var upper: Node3D = _joints["UpperArm_" + side]
    var fore: Node3D = _joints["Forearm_" + side]
    var hand: Node3D = _joints["Hand_" + side]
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
    var motion := motion_key()
    if waist == null or wearer == null or (absf(wearer.global_position.y) > 0.05 and motion != "jump") or not soles.has("L") or not soles.has("R"):
        return
    var chains: Array[Array] = []
    for chain: Array in rig.get("_leg_hinge_constraints"):
        if not bool(chain[6]) and is_instance_valid(chain[5]):
            chains.append(chain)
    if chains.size() != 2:
        return
    var val := func(key: String) -> float: return float(v.get(key, 0.0))
    var frame := rig.global_basis.orthonormalized()
    var v107: RefCounted = rig.get("v107")
    var speed: Vector3 = v107.get("velocity") if v107 != null else Vector3.ZERO
    var running := motion == "run"
    # 待機・旋回・発進・停止は、足の高さを本編の計算に任せる。ほかの動きは足を上げる値も効く。
    var acting := not running and arm_motion(motion) not in ["idle", "run"]
    var travel := Vector3(speed.x, 0.0, speed.z).normalized() if not acting and speed.length_squared() > 0.01 else -frame.z
    var floor_y: float = rig.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
    var goals: Array[Transform3D] = []
    var gaps: Array[float] = []
    for chain in chains:
        var foot: Node3D = chain[5]
        goals.append(foot.global_transform)
        gaps.append(maxf(0.0, foot.global_position.y - floor_y + float(soles["L" if foot.name == &"Foot_L" else "R"])))
    var middle := (goals[0].origin + goals[1].origin) * 0.5
    var hips := waist.global_position
    var lowest := minf(gaps[0], gaps[1]) if acting else 0.0
    # 体ごと下ろす: 浮いた動きの足を床へ近づける。
    var drop := 0.0
    if val.call("ground") != 0.0 and motion != "jump":
        drop = maxf(0.0, minf(_sole_y(chains[0], goals[0]), _sole_y(chains[1], goals[1])) - floor_y) * clampf(val.call("ground") * 0.01, 0.0, 1.0)
    # 上下・左右の動きの大きさ。両足が浮いている間は、足も一緒に動かす。
    var center := _center(arm_motion(motion), "hips")
    var sway := Vector3(0.0, val.call("breath") * 0.0005 * (sin(_breath * TAU) - 1.0), 0.0)
    if center[0] != null:
        sway.y += (_hips() - (center[0] as Vector3)).y * val.call("bob") * 0.01 * float(center[1])
    var float_free := smoothstep(PLANTED, RAISED, minf(gaps[0], gaps[1]))
    var swings: Array[float] = []
    var sides: Array[float] = []
    for i in 2:
        var foot: Node3D = chains[i][5]
        var left := foot.name == &"Foot_L"
        var goal := goals[i]
        var before_y := _sole_y(chains[i], goal)
        var ground := floor_y - float(soles["L" if left else "R"])
        var along := (goal.origin - hips).dot(travel)
        # 前の足か後ろの足か(1〜-1)。並んだ時は 0 を通るので、入れ替わっても跳ねない。
        var order := clampf((goals[i].origin - goals[1 - i].origin).dot(travel) / 0.16, -1.0, 1.0)
        if running or acting:
            var gap := gaps[i] - lowest
            var raised := smoothstep(PLANTED, RAISED, gap)
            var rise: float = gap * val.call("lift") * 0.01
            rise += raised * 0.001 * (val.call("knee") * smoothstep(0.0, 0.22, along) + val.call("kick") * smoothstep(0.0, 0.22, -along))
            goal.origin.y = maxf(ground + minf(gaps[i], 0.004), goal.origin.y + rise)
        if not running:
            goal.origin -= frame.z * val.call("split") * 0.001 * (order if acting else 1.0 if along > 0.0 else -1.0)
        if val.call("step") != 0.0:
            var spread := goals[i].origin - middle
            goal.origin += Vector3(spread.x, 0.0, spread.z) * maxf(-1.0, val.call("step") * 0.01)
        goal.origin += frame.x * val.call("width") * 0.001 * (-1.0 if left else 1.0)
        goal.origin += Vector3.UP * (sway.y * float_free - drop)
        var swing := smoothstep(PLANTED, RAISED, maxf(0.0, goal.origin.y - ground))
        swings.append(swing)
        sides.append(-1.0 if left else 1.0)
        # 足首。向きは足そのものから見た上げ下げ・開き・傾き。
        var pitch: float = val.call("toe") * swing + swing * (val.call("toe_front") * smoothstep(0.0, 0.22, along) + val.call("toe_back") * smoothstep(0.0, 0.22, -along))
        var heel: float = val.call("heel") * (1.0 - swing) * (0.5 - 0.5 * order)
        var out: float = val.call("toe_out")
        var roll: float = val.call("ankle_roll")
        if pitch != 0.0 or heel != 0.0 or out != 0.0 or roll != 0.0:
            goal.basis = Basis(Vector3.UP, -deg_to_rad(out) * sides[i]) * goal.basis * Basis(Vector3.RIGHT, deg_to_rad(pitch - heel)) \
                * Basis(Vector3.BACK, deg_to_rad(roll) * sides[i])
        # 傾けたり下ろしたりしたぶん、床へ沈まないように上げる。
        goal.origin.y += maxf(minf(floor_y, before_y) - _sole_y(chains[i], goal), 0.0)
        goals[i] = goal
    var head: Node3D = _joints.get("Head")
    var gaze := head.global_basis if head != null else Basis.IDENTITY
    _keep(waist)
    _keep_place(waist)
    var lean: float = deg_to_rad(val.call("lean"))
    var bank: float = deg_to_rad(val.call("bank")) * clampf(_yaw_rate / 3.2, -1.0, 1.0) if running else 0.0
    var tip: float = deg_to_rad(val.call("side"))
    var hip: float = deg_to_rad(val.call("hip"))
    if lean != 0.0 or bank != 0.0 or tip != 0.0 or hip != 0.0:
        var side := Vector3.UP.cross(travel)
        var hold := waist.global_basis
        waist.global_basis = Basis(Quaternion(side.normalized(), lean)) * Basis(Quaternion(travel, -bank)) \
            * Basis(Quaternion(-frame.z, tip)) * Basis(Quaternion(Vector3.UP, -hip)) * hold
        if head != null:
            _keep(head)
            head.global_basis = gaze
    _waist_seat = waist.global_position
    waist.global_position += frame * (Vector3(val.call("waist_x"), 0.0, -val.call("waist_z")) * 0.001) + Vector3.UP * (sway.y * float_free - drop)
    # 床にある足の方へ、体重を乗せる。
    waist.global_position += frame.x * val.call("sway") * 0.001 * (sides[0] * (1.0 - swings[0]) + sides[1] * (1.0 - swings[1]))
    var most: float = KNEE_TOP + minf(0.0, val.call("knee_max"))
    var least: float = maxf(0.0, val.call("knee_min"))
    var wanted: float = val.call("waist") * 0.001 + sway.y * (1.0 - float_free)
    var high: float = val.call("waist") * 0.001
    var far: float = absf(val.call("waist_z") * 0.001)
    var tall := maxf(smoothstep(TALL_FROM, TALL_FULL, high), smoothstep(FAR_FROM, FAR_FULL, far))
    if tall > 0.0001:
        var keep := lerpf(1.0, TALL_CONTACT, maxf(smoothstep(TALL_FROM, TALL_MOST, high), smoothstep(FAR_FROM, FAR_MOST, far)))
        _stand_tall(waist, chains, goals, gaps, wanted, tall, keep, least, floor_y, motion, acting)
        # 重い機体の構え(sera_split_joints の _rise。R07)も腰を上げるが、脚が伸びきると急に切れて腰が跳ねる。直立に近づける時は効かせない。
        var joints: RefCounted = equipment.get("split_joints")
        if joints != null:
            joints.set("_last_lift", lerpf(maxf(float(joints.get("_last_lift")), 0.0), 0.0, tall))
    else:
        _tall_shift = INF
        var shift := _waist_shift(chains, goals, wanted)
        # 横歩きで足が急に遠くなっても、腰は急に落とさない。届かない分は _limit_knees が足を寄せる。
        if running and _run_shift != INF and not snap:
            shift = clampf(shift, _run_shift - RUN_PACE * _delta, _run_shift + RUN_PACE * _delta)
        _run_shift = shift if running else INF
        waist.global_position.y += shift
    # 股と足首が近づきすぎると足の向きが裏返るので、上限は調整がなくても守る。
    _limit_knees(waist, chains, goals, swings, most, least, floor_y, running)
    for i in 2:
        _solve_leg(chains[i], goals[i])
        if val.call("knee_out") != 0.0:
            _open_knee(chains[i], deg_to_rad(val.call("knee_out")) * sides[i])


## 足裏(つま先とかかと)のうち、いちばん低い所の高さ。
func _sole_y(chain: Array, goal: Transform3D) -> float:
    var result := INF
    for point: Vector3 in _sole_points(chain[5]):
        result = minf(result, (goal * point).y)
    return result


## 足を前後・左右に傾けた時に床へ当たる点を、足の形から一度だけ拾う。足の骨から見た位置。
func _sole_points(foot: Node3D) -> Array:
    var set_id := String(equipment.call("current_for", "legs"))
    var side := "L" if foot.name == &"Foot_L" else "R"
    if not _soles.has(set_id + side):
        var skin := PackedVector3Array()
        for piece: MeshInstance3D in ((equipment.get("foot_meshes") as Dictionary).get(set_id, {}) as Dictionary).get(side, []):
            if piece.mesh == null:
                continue
            var seat := piece.transform
            var above := piece.get_parent_node_3d()
            while above != null and above != foot:
                # つま先の関節は、曲げる前の形で測る。
                seat = (Transform3D(Basis.IDENTITY, above.position) if String(above.name).begins_with("SPLIT_") else above.transform) * seat
                above = above.get_parent_node_3d()
            for surface in piece.mesh.get_surface_count():
                skin.append_array(seat * (piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
        if skin.is_empty():
            var low := float((equipment.call("get_active_flat_sole_offsets") as Dictionary).get(side, -0.1))
            for x in [-0.06, 0.06]:
                for z in [-0.16, 0.08]:
                    skin.append(Vector3(x, low, z))
        var points := {}
        for pitch in range(-75, 76, 5):
            for roll in range(-20, 21, 10):
                var down := Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Basis(Vector3.BACK, deg_to_rad(roll)) * Vector3.DOWN
                var most := -INF
                var tip := Vector3.ZERO
                for point in skin:
                    var depth := down.dot(point)
                    if depth > most:
                        most = depth
                        tip = point
                points[tip] = true
        _soles[set_id + side] = points.keys()
    return _soles[set_id + side]


## 腰を動かす。足が届かなくなる高さの手前で、なめらかに止める。
func _lift_waist(waist: Node3D, chains: Array[Array], goals: Array[Transform3D], wanted: float) -> void:
    waist.global_position.y += _waist_shift(chains, goals, wanted)


func _waist_shift(chains: Array[Array], goals: Array[Transform3D], wanted: float) -> float:
    var room := INF
    for i in 2:
        room = minf(room, _room(goals[i].origin - (chains[i][0] as Node3D).global_position, _leg_length(chains[i]) - REACH_RESERVE))
    # 足が横に遠すぎて届かない時に、腰が落ち込まないようにする。
    room = maxf(room, -0.15)
    return _tanh_reach(wanted, room)


static func _tanh_reach(wanted: float, room: float) -> float:
    if wanted > 0.0:
        return 0.0 if room <= 0.0 else wanted * tanh(room / wanted)
    return minf(wanted, room)


## 足が届いたまま、腰をあとどれだけ上げられるか。
static func _room(offset: Vector3, reach: float) -> float:
    return offset.y + sqrt(maxf(0.0, reach * reach - offset.x * offset.x - offset.z * offset.z))


## 直立に近づける。腰の高さは床に着く足だけで決め、宙にある足と、届かない足は腰へ引き寄せる。
func _stand_tall(waist: Node3D, chains: Array[Array], goals: Array[Transform3D], gaps: Array[float], wanted: float, tall: float, keep: float, least: float, floor_y: float, motion: String, acting: bool) -> void:
    var reaches: Array[float] = [0.0, 0.0]
    var airs: Array[float] = [0.0, 0.0]
    for i in 2:
        # ひざを伸ばしきると _limit_knees が腰を引き下げるので、その手前で止める。
        reaches[i] = minf(_leg_length(chains[i]) - TALL_RESERVE, _bend_reach(chains[i], least + KNEE_EASE))
        airs[i] = 0.0 if acting else smoothstep(PLANTED, RAISED, gaps[i])
    var shift := 0.0
    if motion == "run":
        shift = _gait_shift(waist, chains, goals, gaps, reaches, wanted, keep)
    else:
        var room := INF
        for i in 2:
            var offset := goals[i].origin - (chains[i][0] as Node3D).global_position
            var free := _room(offset, reaches[i])
            if airs[i] > 0.0:
                # 宙にある足は腰を止めない。まっすぐ立った高さまで上げてよい。
                free = lerpf(free, maxf(free, offset.y - (goals[i].origin.y - floor_y - _sole_drop(chains[i])) + reaches[i]), airs[i])
            room = minf(room, free)
        # 立っている時だけは、両足を床に着けたまま深く沈んでよい。動いている時に沈むと、足をたたみきれず床へ入る。
        # 宙を飛んでいる間は、足のために腰を下げない。
        var deep := -_fold_room(chains, goals) if motion == "idle" else -DEEP * (1.0 - smoothstep(PLANTED, RAISED, minf(gaps[0], gaps[1]))) if acting else -0.06
        shift = _tall_reach(wanted, maxf(room, deep))
    # 腰が跳ねないようになじませる。攻撃などの短い動きは、動きが替わった時の差だけを少しずつなくす。
    var plain := _waist_shift(chains, goals, wanted)
    if snap:
        _tall_shift = shift
        _tall_gap = 0.0
    elif _tall_shift == INF:
        _tall_shift = plain
        _tall_gap = plain - shift
    elif acting:
        if motion != _tall_motion:
            _tall_gap = _tall_shift - shift
        _tall_gap *= exp(-_delta / TALL_JOIN)
        _tall_shift = shift + _tall_gap
    else:
        _tall_shift = lerpf(shift, _tall_shift, exp(-_delta / TALL_SETTLE))
    _tall_motion = motion
    waist.global_position.y += lerpf(plain, _tall_shift, tall)
    for i in 2:
        var hip: Vector3 = (chains[i][0] as Node3D).global_position
        var to := goals[i].origin - hip
        var far := to.length()
        var most := reaches[i] * TRAIL_REACH
        if (motion == "idle" or acting) and far > reaches[i]:
            # 立っている時や攻撃で届かない足は、床からの高さを変えずに、体の方へ寄せる。
            var down := clampf(to.y, -0.98 * reaches[i], 0.98 * reaches[i])
            var flat := Vector3(to.x, 0.0, to.z)
            var near := flat.limit_length(sqrt(reaches[i] * reaches[i] - down * down)) + Vector3.UP * down
            goals[i].origin = hip + to.lerp(near, tall)
            continue
        var held := lerpf(minf(far, reaches[i]), far / pow(1.0 + pow(far / most, 24.0), 1.0 / 24.0), airs[i])
        goals[i].origin = hip + to * lerpf(1.0, held / maxf(far, 0.001), tall)


## 近い方の足のひざが曲がりきる(TALL_FOLD 度)まで、腰をあとどれだけ下げられるか。
func _fold_room(chains: Array[Array], goals: Array[Transform3D]) -> float:
    var room := 0.5
    for i in 2:
        var to := goals[i].origin - (chains[i][0] as Node3D).global_position
        var least := _bend_reach(chains[i], TALL_FOLD)
        room = minf(room, -to.y - sqrt(maxf(0.0, least * least - to.x * to.x - to.z * to.z)))
    return maxf(room, 0.0)


## 上限のすぐ手前まで使いきる、なめらかな頭打ち。
static func _tall_reach(wanted: float, room: float) -> float:
    if wanted <= 0.0 or room <= 0.0:
        return minf(wanted, room)
    return wanted / pow(1.0 + pow(wanted / room, 6.0), 1.0 / 6.0)


func _sole_drop(chain: Array) -> float:
    return -float((equipment.call("get_active_flat_sole_offsets") as Dictionary).get("L" if chain[5].name == &"Foot_L" else "R", 0.0))


## 歩き1周の足の位置を控えて、腰をどれだけ上げるかを1つに決める。一歩ごとに腰が上下しない。
## keep は、足を床へ着けておくコマの割合。残りは、着く直前と離れた直後の、腰から遠い所。
func _gait_shift(waist: Node3D, chains: Array[Array], goals: Array[Transform3D], gaps: Array[float], reaches: Array[float], wanted: float, keep: float) -> float:
    var frame := rig.global_basis.orthonormalized()
    var key := String(equipment.call("current_for", "legs"))
    if _gait_key != key or _gait.size() != GAIT_BINS:
        _gait_key = key
        _gait.resize(GAIT_BINS)
        _gait.fill(null)
    # 腰の前後・左右を除いて控える。止めたまま値を動かしても、すぐ効く。
    var push := waist.global_position - _waist_seat
    push.y = 0.0
    var row := [_clock]
    for i in 2:
        row.append(frame.inverse() * (goals[i].origin - (chains[i][0] as Node3D).global_position + push))
        row.append(gaps[i])
    # 歩行の clip_time は、1周で1増える。
    _gait[floori(fposmod(float(rig.get("clip_time")), 1.0) * GAIT_BINS) % GAIT_BINS] = row
    var bins := _gait.filter(func(bin: Variant) -> bool: return bin != null and _clock - float(bin[0]) < 2.0)
    var back := frame.inverse() * push
    var room := INF
    var most := INF
    for i in 2:
        var low := INF
        for bin: Array in bins:
            low = minf(low, bin[2 + 2 * i])
        var rooms := PackedFloat32Array()
        for bin: Array in bins:
            if float(bin[2 + 2 * i]) <= maxf(PLANTED, low + 0.02):
                rooms.append(_room((bin[1 + 2 * i] as Vector3) - back, reaches[i]))
        rooms.sort()
        room = minf(room, rooms[_share(rooms.size(), keep)])
        most = minf(most, rooms[_share(rooms.size(), TALL_CONTACT)])
    # つまみを上げて腰が下がることがないように、一歩ごとに動く時(400mmまで)の平均より下げない。
    var mean := 0.0
    for bin: Array in bins:
        var near := INF
        for i in 2:
            near = minf(near, _room((bin[1 + 2 * i] as Vector3) - back, reaches[i]))
        mean += _tanh_reach(wanted, maxf(near, -0.15)) / bins.size()
    return maxf(_tall_reach(wanted, maxf(room, -0.06)), minf(mean, _tall_reach(wanted, maxf(most, -0.06))))


static func _share(count: int, keep: float) -> int:
    return clampi(floori(count * (1.0 - keep)), 0, maxi(0, count - 2))


## ひざの曲がりの上限・下限。床の足は腰の高さで、浮いた足は足の位置で守る。
func _limit_knees(waist: Node3D, chains: Array[Array], goals: Array[Transform3D], swings: Array[float], most: float, least: float, floor_y: float, running: bool) -> void:
    var lift := 0.0
    var fall := 0.0
    for i in 2:
        var hip: Vector3 = (chains[i][0] as Node3D).global_position
        var to := goals[i].origin - hip
        var length := _knee_reach(chains[i], to.length(), most, least)
        var flat := Vector2(to.x, to.z).length()
        var need := (sqrt(maxf(0.0, length * length - flat * flat)) + to.y) * (1.0 - swings[i])
        lift = maxf(lift, need)
        fall = minf(fall, need)
    if lift > 0.0:
        _lift_waist(waist, chains, goals, lift)
    elif fall < 0.0:
        # 横歩きで歩幅が脚の長さを超えると、腰が足の高さまで落ちて震える。少しだけ下げて、残りは足を寄せる。
        waist.global_position.y += fall if not running else -RUN_SINK * tanh(-fall / RUN_SINK)
    for i in 2 if running and fall < 0.0 else 0:
        var to := goals[i].origin - (chains[i][0] as Node3D).global_position
        var length := _knee_reach(chains[i], to.length(), most, least)
        if to.length() > length:
            var near := Vector3(to.x, 0.0, to.z).limit_length(sqrt(maxf(0.0, length * length - to.y * to.y))) + Vector3.UP * to.y
            goals[i].origin += (near - to) * (1.0 - swings[i])
    for i in 2:
        var hip: Vector3 = (chains[i][0] as Node3D).global_position
        var to := goals[i].origin - hip
        var length := _knee_reach(chains[i], to.length(), most, least)
        var push := to.normalized() * (length - to.length()) * swings[i]
        var under := _sole_y(chains[i], goals[i])
        if push.y < 0.0 and under + push.y < floor_y:
            push *= clampf((under - floor_y) / -push.y, 0.0, 1.0)
        goals[i].origin += push
    # 床があって足を下げきれない分は、腰を上げて守る。
    lift = 0.0
    for i in 2:
        var hip: Vector3 = (chains[i][0] as Node3D).global_position
        var to := goals[i].origin - hip
        var length := _knee_reach(chains[i], to.length(), most, 0.0)
        if length > to.length() and to.y < 0.0:
            var flat := Vector2(to.x, to.z).length()
            lift = maxf(lift, sqrt(maxf(0.0, length * length - flat * flat)) + to.y)
    if lift > 0.0:
        _lift_waist(waist, chains, goals, lift)


## ひざの角度(画面に出す角度)が bend 度の時の、股から足首までの距離。
func _bend_reach(chain: Array, bend: float) -> float:
    var size := rig.global_basis.y.length()
    var a: float = (chain[1] as Node3D).position.length() * size
    var b: float = ((chain[1] as Node3D).scale * (chain[5] as Node3D).position).length() * size
    var skew: float = _skew.get(String(equipment.call("current_for", "legs")) + String(chain[5].name), 0.0)
    return sqrt(maxf(0.0, a * a + b * b + 2.0 * a * b * cos(deg_to_rad(clampf(bend - skew, 0.0, 179.0)))))


## いまの股から足首までの距離を、ひざの角度が範囲に収まる距離へ直す。
func _knee_reach(chain: Array, distance: float, most: float, least: float) -> float:
    var knee: Node3D = chain[1]
    var foot: Node3D = chain[5]
    var size := rig.global_basis.y.length()
    var upper := knee.position * size
    var lower := knee.scale * foot.position * size
    var a := upper.length()
    var b := lower.length()
    # 「股からひざ」は腿の長軸から少しずれている。画面に出す角度(腿の長軸から測る)に直して比べる。
    # ずれは脚の型式ごとに一定なので、よく曲がった姿勢で一度だけ測る。
    var tag := String(equipment.call("current_for", "legs")) + String(foot.name)
    if not _skew.has(tag):
        var now := (foot.global_position - (chain[0] as Node3D).global_position).length()
        var plain := rad_to_deg(acos(clampf((now * now - a * a - b * b) / (2.0 * a * b), -1.0, 1.0)))
        if plain > 25.0 and plain < 130.0:
            _skew[tag] = rad_to_deg(((chain[0] as Node3D).global_basis * (chain[4] as Vector3)).angle_to(knee.global_basis * foot.position)) - plain
    var skew: float = _skew.get(tag, 0.0)
    var bend := rad_to_deg(acos(clampf((distance * distance - a * a - b * b) / (2.0 * a * b), -1.0, 1.0))) + skew
    var fixed := bend - _ease(bend - most) + _ease(least - bend)
    if absf(fixed - bend) < 0.0001:
        return distance
    var angle := deg_to_rad(clampf(fixed - skew, 0.0, 179.0))
    return sqrt(maxf(0.0, a * a + b * b + 2.0 * a * b * cos(angle)))


static func _ease(over: float) -> float:
    if over <= -KNEE_EASE:
        return 0.0
    return over if over >= KNEE_EASE else (over + KNEE_EASE) * (over + KNEE_EASE) / (4.0 * KNEE_EASE)


## 股と足首を結ぶ線のまわりで、ひざだけを外へ開く。足首の位置と向きは変えない。
func _open_knee(chain: Array, angle: float) -> void:
    var thigh: Node3D = chain[0]
    var foot: Node3D = chain[5]
    var hold := foot.global_basis
    var axis := foot.global_position - thigh.global_position
    if axis.length_squared() < 0.0001:
        return
    thigh.global_basis = Basis(axis.normalized(), angle) * thigh.global_basis
    foot.global_basis = hold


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
        # 腕の向きから見て、爪先が上へ何度ずれているか。
        if bool(equipment.call("claw_equipped")):
            var arm_line := (fore.global_basis * hand.position).normalized()
            var claw_line := (hand.global_basis * Vector3(-1.0 if side == "L" else 1.0, 0.0, 0.0)).normalized()
            result["claw_" + side] = rad_to_deg(asin(clampf(claw_line.y, -1.0, 1.0)) - asin(clampf(arm_line.y, -1.0, 1.0)))
    for chain: Array in rig.get("_leg_hinge_constraints"):
        if bool(chain[6]) or not is_instance_valid(chain[5]):
            continue
        var side := "L" if chain[5].name == &"Foot_L" else "R"
        var ankle: Vector3 = chain[5].global_position
        result["knee_" + side] = rad_to_deg((chain[0].global_basis * (chain[4] as Vector3)).angle_to(chain[1].global_basis * chain[5].position))
        var soles: Dictionary = equipment.call("get_active_flat_sole_offsets")
        result["gap_" + side] = (ankle.y + float(soles.get(side, 0.0)) - rig.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y) * 1000.0
        result["foot_" + side] = [ankle.x, ankle.y, ankle.z]
        result["sole_" + side] = (_sole_y(chain, chain[5].global_transform) - rig.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y) * 1000.0
        result["toe_" + side] = rad_to_deg(asin(clampf((chain[5].global_basis.orthonormalized() * Vector3.FORWARD).y, -1.0, 1.0)))
    result["waist"] = (_joints.Waist as Node3D).global_position.y * 1000.0
    return result


# ---- 廃材機5体の刃と床 ---------------------------------------------------

## 肩の低い胴、短い脚、長い腕では、標準の角度のまま振ると刃が床へ入る。入る分だけ手を上げ、残りは手首を起こす。
const BLADE_GAP := 0.015
const BLADE_EASE := 0.045
const BLADE_HAND := 0.30
const BLADE_TURN := 50.0
## これより高い刃は、詳しく測らない。
const BLADE_NEAR := 0.4
var _edge: Array = []
var _edge_key := ""


## 右手の武器の外側の点。武器を替えた時に一度だけ拾う。[部品, 部品から見た位置の並び]
func _edges() -> Array:
    var weapon := String(equipment.call("current_for", "weapon_r"))
    if weapon == _edge_key and not _edge.is_empty() and _edge.all(func(e: Array) -> bool: return is_instance_valid(e[0])):
        return _edge
    _edge_key = weapon
    _edge = []
    var pieces: Array = (equipment.get("katana_drawn_meshes") as Array).filter(func(m: MeshInstance3D) -> bool: return m.get_meta("sera_equipment_set", "") == weapon) if HandRules.is_katana(weapon) else rig.find_children("*", "MeshInstance3D", true, false).filter(
        func(m: MeshInstance3D) -> bool: return m.is_visible_in_tree() and m.get_meta("sera_equipment_slot", "") == "weapon_r")
    for piece: MeshInstance3D in pieces:
        if piece.mesh != null:
            _edge.append([piece, piece.mesh.create_convex_shape(true, false).points])
    return _edge


func edge_low() -> Vector3:
    var low := Vector3.UP * INF
    for e: Array in _edges():
        var piece: MeshInstance3D = e[0]
        if not piece.is_visible_in_tree(): # 刀は、鞘に納めている間は見えない。
            continue
        var seat := piece.global_transform
        for point: Vector3 in e[1]:
            var at := seat * point
            if at.y < low.y:
                low = at
    return low


## 刃のいちばん低い点と手首。二重関節の配分と腰の高さまで済んだ、画面に出る姿勢で測る。
func _edge_shown() -> Array:
    return equipment.split_joints.probe(func() -> Array: return [edge_low(), (_joints["Hand_R"] as Node3D).global_position])


func _clear_floor() -> void:
    var parts := ["arms", "torso", "legs"].map(func(slot: String) -> String: return String(equipment.call("current_for", slot)))
    var weapon := String(equipment.call("current_for", "weapon_r"))
    if weapon == "NONE" or not parts.any(func(id: String) -> bool: return ModularArmor.Scrap.has(id)):
        return
    if HandRules.is_arm_blade(weapon):
        _clear_arm_blades()
    if bool(equipment.call("claw_equipped")):
        return
    var both := HandRules.swings_greatsword(weapon) and _both_hands(arm_motion(motion_key()))
    if both and weapon in HandRules.HAMMERS and arm_motion(motion_key()).begins_with("Hammer_"): # 振る間の槌の頭の高さは _aim_height が決めている。
        return
    var line: float = rig.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y + BLADE_GAP
    if edge_low().y > line + BLADE_NEAR:
        return
    var seen := _edge_shown()
    var need := soften(line - (seen[0] as Vector3).y)
    if need <= 0.0:
        return
    var target: float = (seen[0] as Vector3).y + need
    if both: # 両手を柄に付けたまま、剣先だけを起こす。槌は、頭を起こすと柄の端が下がるので起こさない。
        if weapon not in HandRules.HAMMERS:
            for step in 3:
                var pitch := _edge_pitch(seen, target - (seen[0] as Vector3).y)
                if pitch <= 0.001:
                    break
                _present_two_hands({"blade_pitch": rad_to_deg(minf(pitch, deg_to_rad(BLADE_TURN)))})
                seen = _edge_shown()
        for step in 3: # 残りは両手ごと上げる。
            var rest := minf(target - (seen[0] as Vector3).y, BLADE_HAND)
            if rest <= 0.002:
                return
            var rise: Vector3 = (_joints["Chest"] as Node3D).global_basis.orthonormalized().inverse() * Vector3.UP * rest * 1000.0
            _present_two_hands({"grip_x": rise.x, "grip_y": rise.y, "grip_z": -rise.z})
            seen = _edge_shown()
        return
    var hand: Node3D = _joints["Hand_R"]
    var bones := [_joints["UpperArm_R"], _joints["Forearm_R"], hand]
    for bone: Node3D in bones:
        _keep(bone)
    var chest := (_joints["Shoulder_R"] as Node3D).get_parent_node_3d()
    var goal := _chain("R")
    goal.origin += chest.global_basis.inverse() * Vector3.UP * minf(need * 0.5, BLADE_HAND)
    _bend_to("R", bones.map(func(bone: Node3D) -> Quaternion: return bone.quaternion), goal)
    # 手を上げて足りない分は手首を起こす。いちばん低い点が刃の別の角へ移るので、測り直しながら詰める。
    var spare := deg_to_rad(BLADE_TURN)
    for step in 4:
        seen = _edge_shown()
        var angle := minf(_edge_pitch(seen, target - (seen[0] as Vector3).y), spare)
        if angle <= 0.0002:
            break
        spare -= angle
        var level := ((seen[0] - seen[1]) as Vector3).cross(Vector3.UP).normalized()
        var seat := (_joints["Forearm_R"] as Node3D).global_basis.orthonormalized()
        hand.quaternion = (seat.inverse() * Basis(Quaternion(level, angle)) * seat * Basis(hand.quaternion)).orthonormalized().get_rotation_quaternion()
    # 刃が真下を向いて通る間は手首では起こせない。残りはもう一度手を上げる。
    for step in 2:
        var rest := minf(target - (_edge_shown()[0] as Vector3).y, BLADE_HAND)
        if rest <= 0.001:
            return
        goal = _chain("R")
        goal.origin += chest.global_basis.inverse() * Vector3.UP * rest
        _bend_to("R", bones.map(func(bone: Node3D) -> Quaternion: return bone.quaternion), goal)


## 腕に作り付けの剣（双剣機の腕）。剣先が床へ入る分、手の向きを変えずに、左右それぞれの手を上げる。
func _clear_arm_blades() -> void:
    var claws: RefCounted = rig.get("claw_arms")
    var line: float = rig.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y + BLADE_GAP
    for side: String in ["R", "L"]:
        if claws == null or _claw_low(claws, side) > line + BLADE_NEAR:
            continue
        var low: float = equipment.split_joints.probe(_claw_low.bind(claws, side))
        var need := soften(line - low)
        if need > 0.0:
            _raise_hand(side, low + need, _claw_low.bind(claws, side))
    _align_arm_blades(claws)


## 低い所が target の高さになるまで、手の向きを変えずに手を上げる。
func _raise_hand(side: String, target: float, lowest: Callable) -> void:
    var bones := [_joints["UpperArm_" + side], _joints["Forearm_" + side], _joints["Hand_" + side]]
    for bone: Node3D in bones:
        _keep(bone)
    var chest := (_joints["Shoulder_" + side] as Node3D).get_parent_node_3d()
    for step in 4:
        var need := target - float(equipment.split_joints.probe(lowest))
        if need <= 0.001:
            return
        var goal := _chain(side)
        goal.origin += chest.global_basis.inverse() * Vector3.UP * need
        _bend_to(side, bones.map(func(bone: Node3D) -> Quaternion: return bone.quaternion), goal)


## 左手の外側の点。釜胴機の腕は、左手の先に大きなペンチが付いている。
var _fist: Array = []
var _fist_key := ""


func _fist_low() -> float:
    var low := INF
    for e: Array in _fist:
        var seat := (e[0] as MeshInstance3D).global_transform
        for point: Vector3 in e[1]:
            low = minf(low, (seat * point).y)
    return low


## 廃材機の腕だけ。左手の先が床へ入る分、左手を上げる。
func _clear_fist() -> void:
    var arms := String(equipment.call("current_for", "arms"))
    if not ModularArmor.Scrap.has(arms):
        return
    if arms != _fist_key or _fist.is_empty() or not _fist.all(func(e: Array) -> bool: return is_instance_valid(e[0])):
        _fist_key = arms
        _fist = []
        for piece: MeshInstance3D in rig.find_children("*Hand_L*", "MeshInstance3D", true, false):
            if piece.mesh != null and piece.is_visible_in_tree() and piece.get_meta("sera_equipment_slot", "") == "arms":
                _fist.append([piece, piece.mesh.create_convex_shape(true, false).points])
    var line: float = rig.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y + BLADE_GAP
    if _fist.is_empty() or _fist_low() > line + BLADE_NEAR:
        return
    var low: float = equipment.split_joints.probe(_fist_low)
    var need := soften(line - low)
    if need <= 0.0:
        return
    var target := low + need
    var bones := [_joints["UpperArm_L"], _joints["Forearm_L"], _joints["Hand_L"]]
    for bone: Node3D in bones:
        _keep(bone)
    var chest := (_joints["Shoulder_L"] as Node3D).get_parent_node_3d()
    for step in 3:
        var goal := _chain("L")
        goal.origin += chest.global_basis.inverse() * Vector3.UP * need
        _bend_to("L", bones.map(func(bone: Node3D) -> Quaternion: return bone.quaternion), goal)
        need = target - float(equipment.split_joints.probe(_fist_low))
        if need <= 0.001:
            return


## いちばん低い点を rest だけ上げるのに要る、手首まわりの角度(ラジアン)。
## 真下を向いた刃は起こす向きが決まらないので、その手前から弱める。
static func _edge_pitch(seen: Array, rest: float) -> float:
    var reach: Vector3 = seen[0] - seen[1]
    var far := reach.length()
    var level := reach.cross(Vector3.UP).length()
    if rest <= 0.001 or level < 0.001:
        return 0.0
    var angle := asin(clampf((reach.y + rest) / far, -1.0, 1.0)) - asin(clampf(reach.y / far, -1.0, 1.0))
    return maxf(angle, 0.0) * smoothstep(0.0, 0.25, level / far)


## 床へ近づく手前から、なめらかに効かせる。
static func soften(need: float) -> float:
    if need >= BLADE_EASE:
        return need
    return pow(maxf(need + BLADE_EASE, 0.0), 2.0) / (4.0 * BLADE_EASE)
