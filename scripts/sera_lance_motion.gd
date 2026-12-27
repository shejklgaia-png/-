extends RefCounted
## 槍（WR28・WR71〜WR74）の仮の動き。連撃三段と接近・戻りは姿勢だけを差し替え、長さ・当たり・受付の時刻と
## 移動は共通の三段のまま。待機・走行・ブーストでは右腕で槍を脇に抱え、穂先を体の揺れから切り離す。
const Data = preload("res://assets/sera_lance_keys.gd")
const SETS := preload("res://scripts/sera_hand_equipment_rules.gd").LANCES
const RETURNS := {"ComboRecovery1": "melee1", "ComboRecovery2": "Melee2", "ComboRecovery3": "Melee3"}
## The weapon lags the body and the shield closes first.
const LAG := {"UpperArm_R": 0.12, "Forearm_R": 0.16, "Hand_R": 0.20, "Shoulder_R": 0.10, "Head": 0.0}
## 握りから穂先まで（Hand_R から見た位置、m）。
const TIP := Vector3(0.08085, -0.049, -1.77)
const FLOOR_Y := -0.0335
const FLOOR_GAP := 0.07
const SWAY_DEG := 1.6
## 被弾では体が一気に折れる。槍と盾は数コマで抱え直し、膝へ振り下ろさない。
const HIT_TIME := 0.05
## 三段の後、空中の高さから床へ着くまでの秒数。約0.4mの落下と同じ長さ。
const LANDING := 0.28
## 表にない腕は、標準の機体の構えを使う。
const COMMON_ARMS := "WHT"
var _bank: Dictionary = {}
## 戻りの元の動き。終わりの左腕が機体ごとに違うので、腕の型式ごとに作って控える。
var _sources: Dictionary = {}
var _uids: Dictionary = {}
var _returns: Dictionary = {}
var _weight := 0.0
var _mix := {"run": 0.0, "strafe": 0.0, "left": 0.0, "boost": 0.0, "air": 0.0, "hit": 0.0}
var _clock := 0.0

func install(raw_clips: Dictionary, bones: Dictionary) -> void:
    _bank.clear()
    _sources.clear()
    _returns.clear()
    var uid_for := {}
    for uid in bones:
        uid_for[str((bones[uid] as Node3D).name)] = uid
    for clip: String in Data.CLIPS:
        if raw_clips.has(clip):
            _bank[clip] = _strike(raw_clips[clip], clip, uid_for)
    for clip: String in RETURNS:
        if raw_clips.has(clip) and _bank.has(RETURNS[clip]):
            _sources[clip] = raw_clips[clip]
            _bank[clip] = {}
    _uids = uid_for

func owns(clip: String, weapon: String) -> bool:
    return weapon in SETS and _bank.has(clip)

func resolve(clip: String, weapon: String, arms := COMMON_ARMS) -> Dictionary:
    if not owns(clip, weapon):
        return {}
    if not RETURNS.has(clip):
        return _bank[clip]
    var key := clip + "/" + arms
    if not _returns.has(key):
        _returns[key] = _return(_sources[clip], _bank[RETURNS[clip]], _uids, _rest(arms))
    return _returns[key]


static func _rest(arms: String) -> Array:
    return Data.SHIELD_IDLE.get(arms, Data.SHIELD_IDLE[COMMON_ARMS])

static func _floats(text: String) -> PackedFloat32Array:
    return Marshalls.base64_to_raw(text).to_float32_array()

func _strike(source: Dictionary, clip: String, uid_for: Dictionary) -> Dictionary:
    var result := source.duplicate()
    var tracks: Dictionary = (source["tracks"] as Dictionary).duplicate()
    for joint: String in Data.CLIPS[clip]:
        if not uid_for.has(joint):
            continue
        var keys := _floats(Data.CLIPS[clip][joint])
        var rotation: Array = []
        for i in range(0, keys.size(), 5):
            rotation.append({"time": keys[i], "quaternion": Quaternion(keys[i+1], keys[i+2], keys[i+3], keys[i+4]).normalized()})
        var channels := {"rotation": rotation}
        if joint == "Waist":
            var rows := _floats(Data.WAIST[clip])
            var position: Array = []
            for i in range(0, rows.size(), 4):
                position.append({"time": rows[i], "value": Vector3(rows[i+1], rows[i+2], rows[i+3])})
            channels["position"] = position
        tracks[uid_for[joint]] = channels
    result["tracks"] = tracks
    return result

func _return(source: Dictionary, strike: Dictionary, uid_for: Dictionary, rest: Array) -> Dictionary:
    var result := source.duplicate()
    var tracks: Dictionary = (source["tracks"] as Dictionary).duplicate()
    var length := float(source["length"])
    var count := ceili(length * 60.0)
    # 戻りの終わりは、槍を抱えた待機の両腕。胸の向きを除いて置く。
    var stand := Quaternion.IDENTITY
    for joint: String in ["Waist", "Torso", "Chest"]:
        var rows: Array = (source["tracks"] as Dictionary).get(uid_for.get(joint, ""), {}).get("rotation", [])
        if not rows.is_empty():
            stand = stand * (rows.back()["quaternion"] as Quaternion)
    var held := {"Shoulder_R": Quaternion.IDENTITY, "UpperArm_R": stand.inverse() * (Data.CARRY["idle"][0] as Quaternion),
        "Forearm_R": Data.CARRY["idle"][1], "Hand_R": Data.CARRY["idle"][2],
        "Shoulder_L": Quaternion.IDENTITY, "UpperArm_L": stand.inverse() * (rest[0] as Quaternion),
        "Forearm_L": rest[1], "Hand_L": rest[2]}
    for joint: String in Data.CLIPS["melee1"]:
        if not uid_for.has(joint):
            continue
        var uid: String = uid_for[joint]
        var from: Dictionary = (strike["tracks"] as Dictionary)[uid]
        var to: Dictionary = (source["tracks"] as Dictionary).get(uid, {})
        if (to.get("rotation", []) as Array).is_empty():
            continue
        var a: Quaternion = from["rotation"].back()["quaternion"]
        var b: Quaternion = to["rotation"].back()["quaternion"]
        if held.has(joint):
            b = held[joint]
        var lag := float(LAG.get(joint, 0.05))
        var rotation: Array = []
        for i in count + 1:
            var t := minf(i / 60.0, length)
            rotation.append({"time": t, "quaternion": a.slerp(b, smoothstep(lag, 1.0, t / length)).normalized()})
        var channels := {"rotation": rotation}
        if from.has("position") and not (to.get("position", []) as Array).is_empty():
            var start: Vector3 = from["position"].back()["value"]
            var stop: Vector3 = to["position"].back()["value"]
            var position: Array = []
            for i in count + 1:
                var t := minf(i / 60.0, length)
                position.append({"time": t, "value": start.lerp(stop, smoothstep(0.0, 1.0, t / length))})
            channels["position"] = position
        tracks[uid] = channels
    result["tracks"] = tracks
    return result


## 待機・走行・ブーストの両腕。盾の腕は、待機だけ腕の型式(arms)ごとの構えにする。書き込みは元の動きの後、接地や装備合わせの前。
## lance が false のとき（アストラ機がほかの武器と盾を持つとき）は、盾の腕と、被弾の右腕だけを決める。
## kind は "idle" / "run" / "strafe"（右・後ろ） / "left"（左） / "boost" / "air"（ジャンプ・ステップ） / "hit"（被弾）、それ以外の動きでは空。settled は戻りの直後で、もう構え終えている。
func carry(rig: Node3D, joints: Dictionary, kind: String, settled: bool, delta: float, lance := true, arms := COMMON_ARMS) -> void:
    if kind.is_empty():
        _weight = 1.0 if settled else 0.0
        for key: String in _mix:
            _mix[key] = 0.0
        return
    _clock = fposmod(_clock + delta, 3.6)
    _weight = move_toward(_weight, 1.0, delta / (HIT_TIME if kind == "hit" else 0.16))
    for key: String in _mix:
        _mix[key] = move_toward(float(_mix[key]), 1.0 if key == kind else 0.0, delta / (HIT_TIME if kind == "hit" else 0.20))
    var chest: Node3D = (joints["Shoulder_R"] as Node3D).get_parent_node_3d()
    var level := (rig.global_basis.orthonormalized().inverse() * chest.global_basis.orthonormalized()).inverse().get_rotation_quaternion()
    # 体が沈むときに穂先もわずかに沈む。揺れは小さく、周期は待機と同じ。
    var sway := Quaternion(Vector3.RIGHT, deg_to_rad(SWAY_DEG * sin(_clock / 3.6 * TAU)))
    var weight := smoothstep(0.0, 1.0, _weight)
    var goal: Array[Quaternion] = []
    for i in 3:
        var q: Quaternion = Data.CARRY["idle"][i]
        for key: String in _mix:
            q = q.slerp(Data.CARRY[key][i], smoothstep(0.0, 1.0, float(_mix[key])))
        goal.append(q)
    if lance:
        _turn(joints["Shoulder_R"], Quaternion.IDENTITY, weight)
        _turn(joints["UpperArm_R"], level * sway * goal[0], weight)
        _turn(joints["Forearm_R"], goal[1], weight)
        _turn(joints["Hand_R"], goal[2], weight)
    elif float(_mix["hit"]) > 0.0:
        var part := smoothstep(0.0, 1.0, float(_mix["hit"])) * weight
        _turn(joints["Shoulder_R"], Quaternion.IDENTITY, part)
        _turn(joints["UpperArm_R"], level * Data.CARRY["hit_other"][0], part)
        _turn(joints["Forearm_R"], Data.CARRY["hit_other"][1], part)
        _turn(joints["Hand_R"], Data.CARRY["hit_other"][2], part)
    # 走る間は盾も左前に構えたままにする。腕を振ると、膝が盾の裏へ入る。
    var share := 0.0
    var hold: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY]
    for key: String in _mix:
        var part := smoothstep(0.0, 1.0, float(_mix[key]))
        if part <= 0.0:
            continue
        for i in 3:
            var q: Quaternion = Data.SHIELD_CARRY[key][i]
            hold[i] = q if share <= 0.0 else hold[i].slerp(q, part / (share + part))
        share += part
    share = minf(share, 1.0)
    if lance:
        # 槍を持つ待機では、盾を体の正面から左前へ開き、肘を外へ張る。走る・跳ぶ時は、ここから上の構えへ移る。
        var rest := _rest(arms)
        for i in 3:
            hold[i] = (rest[i] as Quaternion).slerp(hold[i], share)
        share = 1.0
    if share <= 0.0:
        return
    share *= weight
    _turn(joints["Shoulder_L"], Quaternion.IDENTITY, share)
    _turn(joints["UpperArm_L"], level * sway * hold[0], share)
    _turn(joints["Forearm_L"], hold[1], share)
    _turn(joints["Hand_L"], hold[2], share)


## 当たりと突きの光に使う、鍔の先から穂先までの線（ワールド座標）。
func segment(hand: Node3D) -> PackedVector3Array:
    return PackedVector3Array([hand.to_global(Vector3(TIP.x, TIP.y, -0.34)), hand.to_global(TIP)])


## 穂先が床へ入る姿勢では、手首で槍を起こす。床から離れていれば何もしない。
func keep_off_floor(hand: Node3D, ground: float) -> void:
    var tip := hand.to_global(TIP)
    var short := ground + FLOOR_Y + FLOOR_GAP - tip.y
    if short <= 0.0:
        return
    var arm := tip - hand.global_position
    var axis := arm.cross(Vector3.UP)
    if axis.length_squared() < 0.0001:
        return
    var length := arm.length()
    var angle := asin(clampf((arm.y + short) / length, -1.0, 1.0)) - asin(clampf(arm.y / length, -1.0, 1.0))
    hand.global_basis = Basis(axis.normalized(), minf(angle, 0.9)) * hand.global_basis


static func _turn(joint: Node3D, goal: Quaternion, weight: float) -> void:
    joint.quaternion = joint.quaternion.slerp(goal.normalized(), weight).normalized()
