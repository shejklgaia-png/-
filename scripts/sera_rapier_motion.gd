extends RefCounted
## レイピア（WR34・WR35・WR60）の動き。追尾接近と三段（突き・払い・貫き）と戻りは姿勢だけを差し替え、
## 長さ・当たり・受付の時刻と移動は共通の三段のまま。待機や走行では右腕だけを決め、体は共通の動きを使う。
const Data = preload("res://assets/sera_rapier_keys.gd")
const LanceData = preload("res://assets/sera_lance_keys.gd")
const RETURNS := {"ComboRecovery1": "melee1", "ComboRecovery2": "Melee2", "ComboRecovery3": "Melee3"}
## 戻りでは腰と脚が先に着き、剣は最後に収まる。
const LAG := {"Shoulder_R": 0.10, "UpperArm_R": 0.10, "Forearm_R": 0.16, "Hand_R": 0.22, "Head": 0.0}
## 剣の付け根から見た刃元と剣先（m）。
const BASE := Vector3(0.0, 0.26, 0.60)
const TIP := Vector3(0.0, 0.26, -0.534)
const FLOOR_Y := -0.0335
const FLOOR_GAP := 0.06
const SWAY_DEG := 1.3
const HIT_TIME := 0.05
const LANDING := 0.28
## 腕の振りのうち、肩の関節（肩当て）が受け持つ割合。残りとねじりは上腕が持つ。
const SHOULDER_SHARE := 0.38
## 打点をそろえる。突きの2段は伸び始めてから剣先をこの高さへ合わせ、払いは肩の高さの差だけ腕を傾ける（m、床から）。
const THRUST_FROM := {"melee1": 0.10, "Melee3": 0.30}
const THRUST_LOW := 1.46
const THRUST_HIGH := 1.52
const STRIKE_SHOULDER := 1.62
const STRIKE_SPREAD := 0.08
const STRIKE_REACH := 1.7
const STRIKE_REACH_TALL := 1.2
const LEVEL_MAX := 0.42
const LEVEL_IN := 6.0
const LEVEL_OUT := 1.8
var _bank: Dictionary = {}
var _weight := 0.0
var _mix := {"run": 0.0, "strafe": 0.0, "left": 0.0, "boost": 0.0, "air": 0.0, "hit": 0.0}
var _clock := 0.0
var _level := 0.0

func install(raw_clips: Dictionary, bones: Dictionary) -> void:
    _bank.clear()
    var uid_for := {}
    for uid in bones:
        uid_for[str((bones[uid] as Node3D).name)] = uid
    for clip: String in Data.CLIPS:
        if raw_clips.has(clip):
            _bank[clip] = _strike(raw_clips[clip], clip, uid_for)
    for clip: String in RETURNS:
        if raw_clips.has(clip) and _bank.has(RETURNS[clip]):
            _bank[clip] = _return(raw_clips[clip], _bank[RETURNS[clip]], uid_for, clip == "ComboRecovery3")

func has_clip(clip: String) -> bool:
    return _bank.has(clip)

func resolve(clip: String) -> Dictionary:
    return _bank[clip]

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

func _return(source: Dictionary, strike: Dictionary, uid_for: Dictionary, flick: bool) -> Dictionary:
    var result := source.duplicate()
    var tracks: Dictionary = (source["tracks"] as Dictionary).duplicate()
    var length := float(source["length"])
    var count := ceili(length * 60.0)
    # 戻りの終わりは待機の右腕。胸の向きを除いて置く。
    var stand := Quaternion.IDENTITY
    for joint: String in ["Waist", "Torso", "Chest"]:
        var rows: Array = (source["tracks"] as Dictionary).get(uid_for.get(joint, ""), {}).get("rotation", [])
        if not rows.is_empty():
            stand = stand * (rows.back()["quaternion"] as Quaternion)
    var held := {}
    var low := {}
    var arm := ["UpperArm_R", "Forearm_R", "Hand_R"]
    for i in 3:
        held[arm[i]] = (stand.inverse() if i == 0 else Quaternion.IDENTITY) * (Data.CARRY["idle"][i] as Quaternion)
        low[arm[i]] = (stand.inverse() if i == 0 else Quaternion.IDENTITY) * (Data.FLICK[i] as Quaternion)
    for goal: Dictionary in [held, low]:
        var lead := _lead(goal["UpperArm_R"], Vector3.RIGHT)
        goal["UpperArm_R"] = lead.inverse() * (goal["UpperArm_R"] as Quaternion)
        goal["Shoulder_R"] = lead
    for joint: String in Data.CLIPS["melee1"]:
        if not uid_for.has(joint):
            continue
        var uid: String = uid_for[joint]
        var from: Dictionary = (strike["tracks"] as Dictionary)[uid]
        var to: Dictionary = (source["tracks"] as Dictionary).get(uid, {})
        if (to.get("rotation", []) as Array).is_empty():
            continue
        var a: Quaternion = from["rotation"].back()["quaternion"]
        var b: Quaternion = held.get(joint, to["rotation"].back()["quaternion"])
        var lag := float(LAG.get(joint, 0.04))
        var rotation: Array = []
        for i in count + 1:
            var t := minf(i / 60.0, length)
            var u := t / length
            var q := a.slerp(b, smoothstep(lag, 1.0, u))
            if flick and low.has(joint):
                # 剣を低く払い、振り切ったところで一拍おいて収める。
                q = a.slerp(low[joint], smoothstep(lag, 0.52, u)).slerp(b, smoothstep(0.60, 1.0, u))
            rotation.append({"time": t, "quaternion": q.normalized()})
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


## 待機・走行・ブーストなどの右腕と、走る間の盾の腕。kind は槍と同じ。
func carry(rig: Node3D, joints: Dictionary, kind: String, settled: bool, delta: float) -> void:
    if kind.is_empty():
        _weight = 1.0 if settled else 0.0
        for key: String in _mix:
            _mix[key] = 0.0
        return
    _clock = fposmod(_clock + delta, 3.6)
    _weight = move_toward(_weight, 1.0, delta / (HIT_TIME if kind == "hit" else 0.16))
    for key: String in _mix:
        _mix[key] = move_toward(float(_mix[key]), 1.0 if key == kind else 0.0, delta / (HIT_TIME if kind == "hit" else 0.22))
    var chest: Node3D = (joints["Shoulder_R"] as Node3D).get_parent_node_3d()
    var level := (rig.global_basis.orthonormalized().inverse() * chest.global_basis.orthonormalized()).inverse().get_rotation_quaternion()
    var sway := Quaternion(Vector3.RIGHT, deg_to_rad(SWAY_DEG * sin(_clock / 3.6 * TAU)))
    var weight := smoothstep(0.0, 1.0, _weight)
    var goal: Array[Quaternion] = []
    for i in 3:
        var q: Quaternion = Data.CARRY["idle"][i]
        for key: String in _mix:
            q = q.slerp(Data.CARRY[key][i], smoothstep(0.0, 1.0, float(_mix[key])))
        goal.append(q)
    _raise(joints["Shoulder_R"], joints["UpperArm_R"], level * sway * goal[0], Vector3.RIGHT, weight)
    _turn(joints["Forearm_R"], goal[1], weight)
    _turn(joints["Hand_R"], goal[2], weight)
    # 走る間、盾は左前に構えたままにする。腕は振らない。
    var share := 0.0
    var hold: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY]
    for key: String in _mix:
        var part := smoothstep(0.0, 1.0, float(_mix[key]))
        if part <= 0.0:
            continue
        for i in 3:
            var q: Quaternion = LanceData.SHIELD_CARRY[key][i]
            hold[i] = q if share <= 0.0 else hold[i].slerp(q, part / (share + part))
        share += part
    if share <= 0.0:
        return
    share = minf(share, 1.0) * weight
    _raise(joints["Shoulder_L"], joints["UpperArm_L"], level * sway * hold[0], Vector3.LEFT, share)
    _turn(joints["Forearm_L"], hold[1], share)
    _turn(joints["Hand_L"], hold[2], share)


## 当たりと光に使う、刃元から剣先までの線（ワールド座標）。
func segment(mount: Node3D) -> PackedVector3Array:
    return PackedVector3Array([mount.to_global(BASE), mount.to_global(TIP)])


## 背の高い機体は少し下へ、低い機体は少し上へ突く。姿勢を置いた後、毎コマ呼ぶ。
func level(joints: Dictionary, mount: Node3D, clip: String, time: float, ground: float, delta: float) -> void:
    var upper := joints["UpperArm_R"] as Node3D
    var line := mount.to_global(TIP) - upper.global_position
    var height := upper.global_position.y - ground
    var goal := 0.0
    if THRUST_FROM.has(clip) and time >= float(THRUST_FROM[clip]):
        var tip := height + line.y
        goal = _pitch(clampf(tip, THRUST_LOW, THRUST_HIGH) - height, line.length()) - _pitch(line.y, line.length())
    elif clip in RETURNS.values():
        var short := STRIKE_SHOULDER - height
        short = signf(short) * maxf(absf(short) - STRIKE_SPREAD, 0.0)
        goal = atan(short / (STRIKE_REACH if short > 0.0 else STRIKE_REACH_TALL))
    var striking := clip in RETURNS.values()
    _level = move_toward(_level, clampf(goal, -LEVEL_MAX, LEVEL_MAX), delta * (LEVEL_IN if striking else LEVEL_OUT))
    var axis := line.cross(Vector3.UP)
    if absf(_level) < 0.0001 or axis.length_squared() < 0.01:
        return
    upper.global_basis = Basis(axis.normalized(), _level) * upper.global_basis


static func _pitch(rise: float, length: float) -> float:
    return asin(clampf(rise / maxf(length, 0.01), -1.0, 1.0))


## 剣先が床へ入る姿勢では、手首で剣を起こす。床から離れていれば何もしない。
func keep_off_floor(hand: Node3D, mount: Node3D, ground: float) -> void:
    var tip := mount.to_global(TIP)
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


## 腕の向きに連れて肩の関節が動く分。bone は腕の骨の向き。
static func _lead(arm: Quaternion, bone: Vector3) -> Quaternion:
    var aim := arm.normalized() * bone
    var axis := bone.cross(aim)
    if axis.length_squared() < 0.000001:
        return Quaternion.IDENTITY
    return Quaternion(axis.normalized(), bone.angle_to(aim) * SHOULDER_SHARE)


## 肩から先の向きを、肩の関節と上腕に分けて置く。
static func _raise(shoulder: Node3D, upper: Node3D, goal: Quaternion, bone: Vector3, weight: float) -> void:
    var arm := (shoulder.quaternion * upper.quaternion).normalized().slerp(goal.normalized(), weight)
    shoulder.quaternion = shoulder.quaternion.slerp(_lead(goal, bone), weight).normalized()
    upper.quaternion = (shoulder.quaternion.inverse() * arm).normalized()


static func _turn(joint: Node3D, goal: Quaternion, weight: float) -> void:
    joint.quaternion = joint.quaternion.slerp(goal.normalized(), weight).normalized()
