extends RefCounted
## 近接攻撃の狙い補正。標的との高低差と向きに合わせ、刃が標的の中ほどを通るように、胸と武器の腕を傾ける。
##
## 元の動きのままで当たるなら 0 度。外れる時だけ、当たる中で一番小さい角度を足す。機体・武器・標的の組み合わせごとの値は持たない。
## assets/sera_strike_aim_data.gd に各攻撃の構え（胸・肩・手の道すじ）があり、今の肩の高さと腕の長さを当てて、当たりの時間の刃の道すじを先読みする。
## 攻撃の動きを作り直した時は tools/strike_aim/bake.gd で表を作り直す。
##
## 姿勢と調整(sera_part_tuning.gd)がすべて決まった後、二重関節の配分の直前に present() で足し、次の姿勢計算の前に restore() で外す。
const Data = preload("res://assets/sera_strike_aim_data.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
## 刃を通す範囲は、標的の箱の端からこれだけ内側（高さの割合と、その上限 m）。
const INSET := 0.28
const INSET_MAX := 0.35
## 踏み込みで詰まる分、箱を手前へ延ばして先読みする（m）。遠くても、機体の CLOSE 手前までは来るとみなす。
const NEAR := 0.35
const CLOSE := 1.5
## 傾ける上限（度）[上へ, 下へ]と、左右。両手で握る武器は、握りを保つため胸から上だけで向ける。
const ARM_MAX := [46.0, 34.0]
const BODY_MAX := [26.0, 20.0]
const SIDE_MAX := 16.0
## 傾きのうち胸が受け持つ割合。残りは武器の腕。
const CHEST := 0.28
const STEP := 3.0
## 傾け始めと戻しの速さ（秒）。2段でならし、動き出しも滑らかにする。
const IN_TIME := 0.022
const OUT_TIME := 0.05
const FLOOR := 0.05
## 刃が床へ入る時は、床の上へ出るまで、肩・手・刃先の線を保ったまま起こす。床の高さと、空けるすき間(m)、起こす上限(度)、戻す速さ(秒)。
const GROUND := -0.0335
const SPARE := 0.04
const LIFT_MAX := 18.0
const LIFT_FADE := 0.06
const CHAIN := ["Chest", "Head", "UpperArm_R", "Forearm_R", "Hand_R", "UpperArm_L", "Forearm_L", "Hand_L"]

var muted := false
## この後、腰と一緒に体が上がる量(sera_split_joints.gd の hip_rise)。
var raised := Vector3.ZERO
## いまの傾き（上へ, 左へ。ラジアン）。
var turn := Vector2.ZERO
## 床を避けて起こしている角度（ラジアン）と、その軸。
var lift := 0.0
var _lift_axis := Vector3.RIGHT
## 傾けた後の処理(二重関節の配分など)で、武器の低い点がさらに下がった量(m)。1コマ前の値。
var sunk := 0.0
var _lead := Vector2.ZERO
var _box := AABB()
var _live := false
var _joints: Dictionary = {}
var _saved: Dictionary = {}
var _shown: Dictionary = {}
var _tracks: Dictionary = {}


func setup(bones: Dictionary) -> void:
    _joints.clear()
    for uid in bones:
        var bone: Node3D = bones[uid]
        if String(bone.name) in CHAIN and not _joints.has(String(bone.name)):
            _joints[String(bone.name)] = bone


## 狙っている箱（ロックした部位。なければ本体）。物理の1コマごとに受け取る。
func set_box(box: AABB, live: bool) -> void:
    _box = box
    _live = live


func applied() -> bool:
    return not _saved.is_empty()


func restore() -> void:
    for bone: Node3D in _saved:
        if is_instance_valid(bone) and absf(bone.quaternion.dot(_shown[bone])) > 0.999999:
            bone.quaternion = _saved[bone]
    _saved.clear()
    _shown.clear()


## weapon は右手の武器、arms は腕、side は振っている手。blade は今の刃（手元, 先）、wearer は機体の置き場所。
func present(clip: String, time: float, striking: bool, weapon: String, arms: String, side: String, blade: PackedVector3Array, wearer: Node3D, delta: float, beyond := 0.0, low := Vector3.INF) -> void:
    restore()
    # コンボセットの動きは、体の高さで合わせる（sera_arms.gd）。足りない高さだけ、握りと腕の線を保ったまま胸ごと傾ける
    var combo := not HandRules.combo_for(weapon).is_empty()
    var both := combo or HandRules.swings_greatsword(weapon)
    var key := key_for(clip, weapon, arms)
    var wanted := Vector2.ZERO
    var ahead := false
    if combo:
        if striking and _live and not muted and beyond != 0.0:
            ahead = true
            var from := (_joints["Chest"] as Node3D).global_position
            var away := maxf(CLOSE, Vector2(_box.get_center().x - from.x, _box.get_center().z - from.z).length())
            wanted.x = clampf(atan2(beyond, away), -deg_to_rad(BODY_MAX[1]), deg_to_rad(BODY_MAX[0]))
    elif striking and _live and not muted and blade.size() == 2 and Data.CLIPS.has(key):
        var spec: Array = Data.CLIPS[key]
        ahead = time <= float(spec[1])
        if ahead:
            wanted = _solve(key, time, both, side, blade, wearer)
    var ease := 1.0 - exp(-maxf(delta, 0.0) / (IN_TIME if ahead else OUT_TIME))
    _lead = _lead.lerp(wanted, ease)
    turn = turn.lerp(_lead, ease)
    if turn.length_squared() < 0.0000001:
        turn = Vector2.ZERO
    var facing := wearer.global_basis.orthonormalized()
    var chest: Node3D = _joints["Chest"]
    _clear_floor(low, both, side, facing, wearer.global_position.y, delta)
    if turn == Vector2.ZERO and lift == 0.0:
        return
    var head: Node3D = _joints["Head"]
    var gaze := head.global_basis
    var share := 1.0 if both else CHEST
    _keep(chest)
    _keep(head)
    chest.global_basis = Basis(_lift_axis, lift * share) * _tilt(facing, turn * share) * chest.global_basis
    if not both:
        for arm: String in (["R", "L"] if HandRules.is_claw(weapon) else [side]):
            var upper: Node3D = _joints["UpperArm_" + arm]
            _keep(upper)
            upper.global_basis = Basis(_lift_axis, lift * (1.0 - share)) * _tilt(facing, turn * (1.0 - share)) * upper.global_basis
    # 顔は標的を見たまま。
    head.global_basis = gaze
    for bone: Node3D in _saved:
        bone.quaternion = bone.quaternion.normalized()
        _shown[bone] = bone.quaternion


## 武器の一番低い点 low が床へ入る分だけ、起こす角度を決める。床から離れたら、なだらかに戻す。
func _clear_floor(low: Vector3, both: bool, side: String, facing: Basis, stand: float, delta: float) -> void:
    lift *= exp(-maxf(delta, 0.0) / LIFT_FADE)
    if lift < 0.0005:
        lift = 0.0
    if muted:
        lift = 0.0
    if muted or not low.is_finite():
        return
    var share := 1.0 if both else CHEST
    var pivot := (_joints["Chest"] as Node3D).global_position
    var shoulder := pivot if both else (_joints["UpperArm_" + side] as Node3D).global_position
    var arm := _tilt(facing, turn) * (low - shoulder)
    shoulder = _tilt(facing, turn * share) * (shoulder - pivot)
    var goal := minf(stand, 0.0) + GROUND + SPARE - pivot.y - raised.y + clampf(sunk, 0.0, 0.12)
    if (shoulder + arm).y >= goal:
        return
    var away := (shoulder + arm) * Vector3(1, 0, 1)
    if away.length_squared() < 0.01:
        return
    var axis := away.normalized().cross(Vector3.UP)
    var least := 0.0
    var most := deg_to_rad(LIFT_MAX)
    for _i in 10:
        var angle := (least + most) * 0.5
        if (Basis(axis, angle * share) * shoulder + Basis(axis, angle) * arm).y >= goal:
            most = angle
        else:
            least = angle
    if most > lift:
        lift = most
        _lift_axis = axis


static func key_for(clip: String, weapon: String, arms: String) -> String:
    if HandRules.is_fist(weapon):
        return "FST/" + clip
    var table := "F1/" if arms == "C" else ""
    if weapon in HandRules.LANCES:
        return table + "LNC/" + clip
    if weapon in ["RPA", "RPB", "RPC"]:
        return table + "RP/" + clip
    return table + clip


func _keep(bone: Node3D) -> void:
    if not _saved.has(bone):
        _saved[bone] = bone.quaternion


static func _tilt(facing: Basis, angle: Vector2) -> Basis:
    return Basis(Vector3.UP, angle.y) * Basis(facing.x, angle.x)


# ---- 先読み -------------------------------------------------------------

## 1コマ = [胸, 肩, 手の位置, 手の向き]。機体の足元から見た値。
func _track(key: String) -> Array:
    if not _tracks.has(key):
        var rows := Marshalls.base64_to_raw(Data.CLIPS[key][2]).to_float32_array()
        var frames: Array = []
        for i in range(0, rows.size(), 13):
            frames.append([Vector3(rows[i], rows[i+1], rows[i+2]), Vector3(rows[i+3], rows[i+4], rows[i+5]),
                Vector3(rows[i+6], rows[i+7], rows[i+8]), Quaternion(rows[i+9], rows[i+10], rows[i+11], rows[i+12]).normalized()])
        _tracks[key] = frames
    return _tracks[key]


static func _frame(track: Array, time: float) -> Array:
    var at := clampf(time * Data.RATE, 0.0, track.size() - 1.0)
    var i := mini(int(at), track.size() - 2)
    var mix := at - i
    var a: Array = track[i]
    var b: Array = track[i + 1]
    return [(a[0] as Vector3).lerp(b[0], mix), (a[1] as Vector3).lerp(b[1], mix), (a[2] as Vector3).lerp(b[2], mix), (a[3] as Quaternion).slerp(b[3], mix)]


func _solve(key: String, time: float, both: bool, side: String, blade: PackedVector3Array, wearer: Node3D) -> Vector2:
    var spec: Array = Data.CLIPS[key]
    var track := _track(key)
    var place := Transform3D(wearer.global_basis.orthonormalized(), wearer.global_position)
    var back := place.affine_inverse()
    var hand: Node3D = _joints["Hand_" + side]
    var upper: Node3D = _joints["UpperArm_" + side]
    var fore: Node3D = _joints["Forearm_" + side]
    var grip := Transform3D(hand.global_basis.orthonormalized(), hand.global_position).affine_inverse()
    var edge := [grip * blade[0], grip * blade[1]]
    var now := _frame(track, time)
    # 今の機体と、表を作った機体との差。
    var chest_off: Vector3 = back * (_joints["Chest"] as Node3D).global_position + raised - now[0]
    var arm_off: Vector3 = back * upper.global_position + raised - now[1]
    var reach: float = (upper.global_position.distance_to(fore.global_position) + fore.global_position.distance_to(hand.global_position)) / float(Data.ARMS.get(key.get_slice("/", 0) + "/", Data.ARMS[""]))
    var settled := smoothstep(float(spec[0]) - 0.07, float(spec[0]), time)
    var expected: Vector3 = now[1] + arm_off + ((now[2] as Vector3) - now[1]) * reach
    var hand_off := (back * hand.global_position + raised - expected) * settled
    # 当たりの時間の刃の道すじ。
    var from := float(spec[0])
    var to := float(spec[1])
    var path: Array = []
    var count := 7
    for i in count:
        var f := _frame(track, lerpf(from, to, i / (count - 1.0)))
        var shoulder: Vector3 = f[1] + arm_off
        var grasp: Vector3 = shoulder + ((f[2] as Vector3) - f[1]) * reach + hand_off
        var hold := Basis(f[3] as Quaternion)
        path.append([(f[0] as Vector3) + chest_off, shoulder, grasp + hold * (edge[0] as Vector3), grasp + hold * (edge[1] as Vector3)])
    var share := 1.0 if both else CHEST
    var most: Array = BODY_MAX if both else ARM_MAX
    var ground := FLOOR - maxf(place.origin.y, 0.0)
    var core := _core(place, back, INSET)
    var yaw := _side(path, core)
    var found := _lean(path, core, yaw, share, most, ground)
    if found == INF:
        # 中ほどへ通せない時は、端でも当てる。
        core = _core(place, back, 0.0)
        found = _lean(path, core, yaw, share, most, ground)
    if found == INF:
        # 届かない（遠い、高すぎる）時は、標的の中心へ向けるだけ。
        var middle: Array = path[count / 2]
        var line: Vector3 = (middle[3] as Vector3) - middle[1]
        var aim := core.get_center() - (middle[1] as Vector3)
        found = clampf(atan2(aim.y, Vector2(aim.x, aim.z).length()) - atan2(line.y, Vector2(line.x, line.z).length()), -deg_to_rad(most[1]) * 0.5, deg_to_rad(most[0]) * 0.7)
    return Vector2(found, yaw)


## 刃が標的の横をすり抜ける時だけ、向きを左右へ寄せる。
static func _side(path: Array, core: AABB) -> float:
    var least := INF
    var most := -INF
    var reach := 0.0
    for row: Array in path:
        var tip: Vector3 = row[3]
        if tip.z < -0.6:
            least = minf(least, minf(tip.x, (row[2] as Vector3).x))
            most = maxf(most, maxf(tip.x, (row[2] as Vector3).x))
            reach = maxf(reach, -tip.z)
    var miss := maxf(core.position.x - most, 0.0) - maxf(least - core.end.x, 0.0)
    if reach <= 0.0 or miss == 0.0:
        return 0.0
    return clampf(-atan(miss / reach), -deg_to_rad(SIDE_MAX), deg_to_rad(SIDE_MAX))


## 刃が箱を通る、一番小さい上下の傾き。なければ INF。
static func _lean(path: Array, core: AABB, yaw: float, share: float, most: Array, ground: float) -> float:
    if _passes(path, core, Vector2(0.0, yaw), share, ground):
        return 0.0
    var best := INF
    for way in 2:
        var sense := 1.0 if way == 0 else -1.0
        var limit := minf(deg_to_rad(most[way]), absf(best))
        var last := 0.0
        while last < limit - 0.0001:
            var angle := minf(last + deg_to_rad(STEP), limit)
            if _passes(path, core, Vector2(sense * angle, yaw), share, ground):
                # 当たり始める角度まで詰めて、コマごとの段をなくす。
                for _i in 5:
                    var middle := (last + angle) * 0.5
                    if _passes(path, core, Vector2(sense * middle, yaw), share, ground):
                        angle = middle
                    else:
                        last = middle
                best = sense * angle
                break
            last = angle
    return best


## 標的の箱を機体から見た向きに直し、端を内側へ寄せ、手前へ延ばす。
func _core(place: Transform3D, back: Transform3D, inset: float) -> AABB:
    var middle := back * _box.get_center()
    var half := _box.size * 0.5
    var x := place.basis.x
    var z := place.basis.z
    var wide := absf(x.x) * half.x + absf(x.z) * half.z
    var deep := absf(z.x) * half.x + absf(z.z) * half.z
    var tall := half.y - minf(half.y * 2.0 * inset, INSET_MAX)
    wide -= minf(wide * inset, INSET_MAX)
    var front := middle.z - deep
    return AABB(Vector3(middle.x - wide, middle.y - tall, front), Vector3(wide * 2.0, tall * 2.0, maxf(middle.z + deep + NEAR, -CLOSE) - front))


static func _passes(path: Array, core: AABB, angle: Vector2, share: float, ground: float) -> bool:
    var part := _tilt(Basis.IDENTITY, angle * share)
    var whole := _tilt(Basis.IDENTITY, angle)
    var hit := false
    var last_base := Vector3.ZERO
    var last_tip := Vector3.ZERO
    for i in path.size():
        var row: Array = path[i]
        var pivot: Vector3 = (row[0] as Vector3) + part * ((row[1] as Vector3) - row[0])
        var base: Vector3 = pivot + whole * ((row[2] as Vector3) - row[1])
        var tip: Vector3 = pivot + whole * ((row[3] as Vector3) - row[1])
        if angle.x < 0.0 and tip.y < ground and tip.y < (row[3] as Vector3).y - 0.01:
            return hit
        if not hit:
            hit = core.intersects_segment(base, tip) != null
            if not hit and i > 0:
                hit = core.intersects_segment(last_tip, tip) != null or core.intersects_segment((last_base + last_tip) * 0.5, (base + tip) * 0.5) != null
        last_base = base
        last_tip = tip
    return hit
