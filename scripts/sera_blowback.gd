extends RefCounted
## 強い攻撃を受けた時の「吹っ飛び」、シールドが切れた時の「ノックダウン」、規定回数まで受けた時の「倒れ込み」。
## 吹っ飛び: 後ろへ縦に3/4回転して、頭を敵の側にうつ伏せで叩きつけられてから立つ。ノックダウン: 仰け反って後ろへよろけ、片ひざをつき、少し止まってから立つ。
## 倒れ込み: 頭をゲームの画面の左へ向けて、体の縦の軸で約0.9回転し、うつ伏せに叩きつけられてから立つ。
## 表は標準機の姿勢。体つきの違う機体は、体のいちばん低い所の高さを表に合わせて床に着ける。
const Table := preload("res://assets/sera_blowback_data.gd")
const BLOW := "Blowback"
const KNOCK := "Knockdown"
const FALL := "Falldown"
const CLIPS := [BLOW, KNOCK, FALL]
const FPS := 60.0
const STRIDE := 158
## 横から受けた時に、体を攻撃の来た方へ向ける角度の上限と、敵の方へ戻し終えるコマ
const TURN_MOST := [PI, 1.3, PI]
const TURN_DONE := 9.0 # ノックダウンだけ
const KNEE_LEFT := 0.5
const SINK_MOST := 0.3
const SINK_SPEED := 1.8 # m/s
const SKIRT := 0.12
const FALL_MOST := 7.5 # m/s
const FLOOR_SEEN := -0.0335
const WAIST_ZERO := 1.246 # 表の腰のずれが0の時の、床から腰までの高さ
## 着いた足を床の1点に止めるために、足首を横へ動かす距離の上限 m
const HOLD_MOST := 0.6
const STEP_MOST := 0.45
## 立ち姿へ戻す時間
const TO_WAIT := 0.14

var rig: Node3D
var bank: PackedByteArray
var column := {}
var root := ""
var turn := 0.0
## 倒れ込みは、頭がゲームの画面の左を向くように、カメラの向きに合わせて倒れる(世界の角度)。起き上がる間に敵の方へ向き直るコマが FACE
var view := 0.0
const FACE := [46.0, 74.0]
const BLOW_FACE := [38.0, 62.0] # 吹っ飛びで、飛ばされた向きから、元の体の向きへ戻る間
var _way := Vector3.BACK # 飛ばされる向きと距離(世界)
var _from_yaw := 0.0 # 受けた時の機体の向き(世界)
var _off := 0.0 # 吹っ飛びの間、機体の向きから見た、見えている体の向き
var _stance := {} # 待機で立っている足の位置(機体から見て)
var _sink := 0.0
var _lock := {} # 着いている足 -> 床の上の位置
var _tips := {} # 頭、胴、腿の部品 -> 外側の点
var _shins := {} # ひざから下の部品 -> 外側の点
var _held := {"R": {}, "L": {}} # 手に持つ武器と盾 -> 外側の点
var _arms := {"R": {}, "L": {}} # 腕の部品(腕に作り付けの剣と、前腕に着ける武器や鞘も) -> 外側の点
var _sole := {"L": {}, "R": {}} # 足先の部品 -> 外側の点
var _queue: Array = []
var _worn := ""
var _from_y := 0.0
var _stand_waist := 0.9204 # 立っている時の、床から腰までの高さ
var _waist_y := NAN # 前のコマの腰の高さ
var _blend := 1.0

func install(owner_rig: Node3D) -> bool:
    rig = owner_rig
    bank = Marshalls.base64_to_raw(Table.DATA).decompress(Table.SIZE, FileAccess.COMPRESSION_GZIP)
    if bank.size() != Table.SIZE:
        return false
    for uid: String in rig.bones:
        var at := Table.BONES.find(String((rig.bones[uid] as Node3D).name))
        if at >= 0:
            column[uid] = at * 8
            if at == 0:
                root = uid
    if column.size() != Table.BONES.size():
        return false
    for i in CLIPS.size():
        var span := (int(Table.COUNTS[i]) - 1) / FPS
        rig.animations[CLIPS[i]] = {"length": span, "looped": false, "last_key_time": span, "tracks": {}, "blow": i}
    return true

func owns(uid: String) -> bool:
    return column.has(uid)

static func playing(clip: String) -> bool:
    return clip in CLIPS

static func seconds(clip: String) -> float:
    return (int(Table.COUNTS[CLIPS.find(clip)]) - 1) / FPS

static func _curve(values: Array, frame: float) -> float:
    var at := clampf(frame, 0.0, values.size() - 1.0)
    var first := floori(at)
    return lerpf(float(values[first]), float(values[mini(first + 1, values.size() - 1)]), at - first)

## 0〜1。main.gd が、飛ばされる距離に掛ける
static func travelled(clip: String, share: float) -> float:
    var values: Array = Table.TRAVEL[CLIPS.find(clip)]
    return _curve(values, share * (values.size() - 1))

func begin(clip: String, from_side: float, distance: float) -> void:
    _way = (rig.get_parent() as Node3D).global_basis * Vector3(sin(from_side), 0.0, cos(from_side)) * distance
    turn = clampf(from_side, -TURN_MOST[CLIPS.find(clip)], TURN_MOST[CLIPS.find(clip)])
    var body := (rig.get_parent() as Node3D).global_basis.z
    _from_yaw = atan2(body.x, body.z)
    _off = 0.0
    _from_y = rig.position.y
    _blend = 0.0
    _lock.clear()
    _sink = 0.0
    _waist_y = _joint("Waist").global_position.y
    _legs.clear()
    # 始めから床に着いている足は、受ける前に立っていた所に止める
    for side: String in ["L", "R"]:
        if _planted(CLIPS.find(clip), side, 0.0) > 0.99:
            _lock[side] = _seen("Foot_" + side)

## 膝をつく時刻(秒)
static func knee(clip: String) -> float:
    return int(Table.KNEE[CLIPS.find(clip)]) / FPS

## 床に叩きつけられる時刻(秒)。叩きつけられない動きは INF
static func slam(clip: String) -> float:
    return int(Table.AIR[CLIPS.find(clip)]) / FPS if clip in [BLOW, FALL] else INF

func _offset(clip: int, frame: float) -> Array:
    var last := int(Table.COUNTS[clip]) - 1
    var at := clampf(frame, 0.0, last)
    var first := floori(at)
    var base := 0
    for i in clip:
        base += int(Table.COUNTS[i])
    return [(base + first) * STRIDE, (base + mini(first + 1, last)) * STRIDE, at - first]

## 見えている体の向き。機体は狙っている部位を向くので、飛ぶ向きとは最大で60度ほど違う。
## 吹っ飛びは飛ばされる向きに、倒れ込みは画面の左にそろえる。途中で機体の向きが変わっても、見えている体は回さない
func _yaw(clip: int, t: float) -> Quaternion:
    if clip == 1:
        return Quaternion(Vector3.UP, turn * (1.0 - smoothstep(0.0, TURN_DONE, t * FPS)))
    var to := turn if clip == 0 else wrapf(view - _from_yaw, -PI, PI)
    var back: Array = BLOW_FACE if clip == 0 else FACE
    var body := (rig.get_parent() as Node3D).global_basis.z
    _off += wrapf(_from_yaw + to * smoothstep(0.0, 7.0 if clip == 0 else 9.0, t * FPS) - atan2(body.x, body.z) - _off, -PI, PI)
    return Quaternion(Vector3.UP, _off * (1.0 - smoothstep(back[0], back[1], t * FPS)))

func rotation(uid: String, clip: int, t: float) -> Quaternion:
    var at := _offset(clip, t * FPS)
    var c: int = column[uid]
    var pair: Array[Quaternion] = []
    for i in 2:
        var o: int = at[i] + c
        pair.append(Quaternion(bank.decode_s16(o), bank.decode_s16(o + 2), bank.decode_s16(o + 4), bank.decode_s16(o + 6)).normalized())
    var q := pair[0].slerp(pair[1], at[2])
    return _yaw(clip, t) * q if uid == root else q

func offset(uid: String, clip: int, t: float) -> Vector3:
    if uid != root:
        return Vector3.ZERO
    var at := _offset(clip, t * FPS)
    var pair: Array[Vector3] = []
    for i in 2:
        var o: int = at[i] + 152
        pair.append(Vector3(bank.decode_s16(o), bank.decode_s16(o + 2), 0.0) * 0.0001)
    return pair[0].lerp(pair[1], at[2])

# ---- 床に合わせる ---------------------------------------------------------

## 装備が変わったら、部品の外側の点を少しずつ拾っておく。当たった瞬間に重くしない。
func prepare(equipment: RefCounted) -> void:
    if rig == null: # NEXUSに飾る機体は install() されず、吹っ飛びも出ない
        return
    var worn := ""
    for slot: String in SLOTS:
        worn += String(equipment.call("current_for", slot)) + "/"
    if worn != _worn:
        _worn = worn
        _tips.clear()
        _shins.clear()
        for side: String in ["L", "R"]:
            _held[side].clear()
            _arms[side].clear()
            _sole[side].clear()
        _queue.clear()
        _stance.clear()
        for slot: String in SLOTS:
            for piece in equipment.call("visible_meshes_for", slot):
                _queue.append([piece, slot])
    elif not _queue.is_empty() and _take(_queue.back(), TAKE_AT_ONCE):
        _queue.pop_back()
    if rig.current_clip == rig.WAIT_CLIP and rig.blending_for >= rig.blend_duration and rig.v107.turn_stage == 0:
        _stand_waist = _joint("Waist").global_position.y - FLOOR_SEEN
        for side: String in ["L", "R"]:
            _stance[side] = (rig.global_transform.affine_inverse() * _joint("Foot_" + side).global_position) * Vector3(1, 0, 1)

## 1コマに調べる頂点の数。大きな部品は何コマかに分ける
const TAKE_AT_ONCE := 500
const SLOTS := ["torso", "arms", "legs", "head", "weapon_r", "weapon_l"]

func _part_of(piece: Node) -> String:
    var above := piece.get_parent()
    while above != null and above != rig:
        if String(above.name) in Table.BONES:
            return String(above.name)
        above = above.get_parent()
    return ""

## entry = [部品, 装備の場所, 残りの頂点, いちばん外の点]。拾い終わったら true
func _take(entry: Array, budget: int) -> bool:
    var piece: Variant = entry[0]
    if not is_instance_valid(piece) or not piece is MeshInstance3D or (piece as MeshInstance3D).mesh == null:
        return true
    if entry.size() < 4:
        var points := PackedVector3Array()
        for surface in (piece as MeshInstance3D).mesh.get_surface_count():
            var arrays: Array = (piece as MeshInstance3D).mesh.surface_get_arrays(surface)
            if not arrays.is_empty() and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
                points.append_array(arrays[Mesh.ARRAY_VERTEX])
        entry.append_array([points, {}])
        if budget < points.size():
            return false
    var left: PackedVector3Array = entry[2]
    var best: Dictionary = entry[3]
    for point: Vector3 in left.slice(0, budget):
        for i in WAYS.size():
            var far := point.dot(WAYS[i])
            if not best.has(i) or far > best[i][0]:
                best[i] = [far, point]
    if left.size() > budget:
        entry[2] = left.slice(budget)
        return false
    var kept := PackedVector3Array()
    for i in best:
        if not kept.has(best[i][1]):
            kept.append(best[i][1])
    if kept.is_empty():
        return true
    var part := _part_of(piece)
    if String(entry[1]).begins_with("weapon"):
        if part in ["Hand_L", "Hand_R"]:
            _held[part.right(1)][piece] = kept
        elif part.right(2) in ["_L", "_R"]:
            _arms[part.right(1)][piece] = kept
        return true
    if String(entry[1]) == "arms" and part.right(2) in ["_L", "_R"]:
        _arms[part.right(1)][piece] = kept
        return true
    (_shins if part.begins_with("LowerLeg_") or part.begins_with("Foot_") else _tips)[piece] = kept
    if part.begins_with("Foot_"):
        _sole[part.right(1)][piece] = kept
    return true

static var WAYS := _ways()
static func _ways() -> PackedVector3Array:
    var out := PackedVector3Array()
    for x in [-1, 0, 1]:
        for y in [-1, 0, 1]:
            for z in [-1, 0, 1]:
                if x != 0 or y != 0 or z != 0:
                    out.append(Vector3(x, y, z).normalized())
    return out

func _lowest(tips: Dictionary) -> Vector3:
    var low := Vector3.INF
    for piece: Variant in tips:
        if not is_instance_valid(piece) or not (piece as Node3D).is_visible_in_tree():
            continue
        var place: Transform3D = (piece as Node3D).global_transform
        for point: Vector3 in tips[piece]:
            var at := place * point
            if at.y < low.y:
                low = at
    return low

func _drain() -> void:
    while not _queue.is_empty():
        _take(_queue.pop_back(), 0x7fffffff)

static func _planted(clip: int, side: String, frame: float) -> float:
    var most := 0.0
    for span: Array in Table.PLANT[clip][side]:
        most = maxf(most, smoothstep(span[0], span[1], frame) * (1.0 - smoothstep(span[2], span[3], frame)))
    return most

## 二重関節の前に、床に着くはずの足と、手に持つ物の高さを直す
func conform(clip: String, clip_time: float, floor_y: float, delta: float) -> void:
    _drain()
    var at := CLIPS.find(clip)
    var low := _bottom(at, clip_time * FPS)
    if not is_finite(low):
        return
    # この後の ground() と同じ高さに置いた時の、床の位置
    var line := low - _curve(Table.CLEAR[at], clip_time * FPS)
    var below := low - _curve(Table.CLEAR[at], clip_time * FPS) - (floor_y + rig.global_position.y - _height(at, clip_time * FPS, low, floor_y)) # 宙にいる間の、床までの余り
    var moves := {}
    var sink := 0.0
    # 宙から片足で着く時は、着く方の足で立つ。まだ宙にある方の長い足が先に床へ触れて、体を持ち上げないようにする
    var free := ""
    for side: String in ["L", "R"]:
        var other := "R" if side == "L" else "L"
        if clip_time * FPS < float(Table.AIR[at]) + 8.0 and int(Table.AIR[at]) > 0 and _planted(at, side, clip_time * FPS) > 0.0 and _planted(at, other, clip_time * FPS) < 1.0:
            var stood := minf(_lowest(_sole[side]).y, _lowest(_tips).y + SKIRT) - _curve(Table.CLEAR[at], clip_time * FPS)
            if is_finite(stood) and stood > line:
                line = lerpf(line, stood, _planted(at, side, clip_time * FPS) * (1.0 - _planted(at, other, clip_time * FPS)))
                free = other
    for side: String in ["L", "R"]:
        var weight := _planted(at, side, clip_time * FPS)
        if is_finite(_lowest(_sole[side]).y):
            var step_to := _step_to(at, side, clip_time * FPS)
            var up := (line - _lowest(_sole[side]).y) * weight
            if side == free:
                up = maxf(up, line - _lowest(_sole[side]).y)
            var move := step_to + _held_back(at, side, clip_time * FPS, step_to) + Vector3.UP * up
            moves[side] = [move, weight]
            sink = maxf(sink, _short(side, move) * weight)
    # 脚を伸ばし切っても届かない時は、もう片方の脚も曲げて、腰を下げる
    _sink = move_toward(_sink, minf(sink, SINK_MOST), SINK_SPEED * delta)
    sink = _sink
    line += sink
    for side: String in moves:
        _plant(side, moves[side][0] + Vector3.UP * sink * moves[side][1])
    # 宙で逆さになっている間は、腕や手首を曲げてまで床から離さない。着地へ向けて少しずつ離す
    line -= maxf(0.0, below)
    var land := float(Table.AIR[at])
    var loose := 1.0 - (smoothstep(land - 5.0, land, clip_time * FPS) if clip == BLOW else smoothstep(land - 12.0, land - 5.0, clip_time * FPS)) if land > 0.0 else 0.0
    # 軸で回っている間は、腕が次々に床の側を通る。よけると腕が跳ねるので、落ちる手前までよけない
    var spare := (0.12 if clip == BLOW else 2.0) * loose
    var reach := smoothstep(3.0, 9.0, clip_time * FPS) * (1.0 - smoothstep(land - 2.0, land + 6.0, clip_time * FPS)) if clip == FALL else 0.0
    # 先に落ちる右の側は、剣を床へ向けない姿勢を表が持っている。叩きつけの後からよける
    var late := 2.0 * (1.0 - smoothstep(land - 1.0, land + 4.0, clip_time * FPS)) if clip == FALL else spare
    for side: String in ["R", "L"]:
        var room := late if side == "R" else spare
        if reach > 0.0 and side == "L": # 盾のある側だけ
            _tuck(side, line, reach, smoothstep(land - 10.0, land - 5.0, clip_time * FPS))
        _raise_arm(side, _arms[side], line - room)
        if _is_long(side):
            _lift(side, line + 0.01 - room)
        else:
            _raise_arm(side, _held[side], line + 0.01 - room)
    # 床をよける向きが入れかわる時に、腕を跳ねさせない
    if land > 0.0:
        _slow(["UpperArm_R", "Forearm_R", "Hand_R", "UpperArm_L", "Forearm_L", "Hand_L"], ARM_MOST, delta)

## 深くたたんだ脚は、足が腰の近くを通る時に腿の向きが急に入れかわる。1コマに回る角度に上限をつける
const LEG_MOST := deg_to_rad(38.0) * FPS # rad/s
const ARM_MOST := deg_to_rad(27.0) * FPS
const FOLDED := ["DME", "SOH", "TAL"]
var _legs := {}
func _calm(clip: int, delta: float) -> void:
    if int(Table.AIR[clip]) == 0 and not String(rig.call("get_equipment_selection", "legs")) in FOLDED:
        return
    _slow(["Thigh_L", "LowerLeg_L", "Foot_L", "Thigh_R", "LowerLeg_R", "Foot_R"], LEG_MOST, delta)

func _slow(parts: Array, most: float, delta: float) -> void:
    for part: String in parts:
        var bone := _joint(part)
        var size := bone.scale
        var now := bone.basis.get_rotation_quaternion()
        if _legs.has(part):
            var far := (_legs[part] as Quaternion).angle_to(now)
            if far > most * delta and delta > 0.0:
                now = (_legs[part] as Quaternion).slerp(now, most * delta / far)
                bone.basis = Basis(now).scaled_local(size)
        _legs[part] = now

## 床に着ける高さ。腕と武器は数えない(長い腕で体が浮かないように、腕の方を持ち上げる)。
## 足で立っている間は、長い腰の飾りが少し床へ入るのを許し、足を着ける
func _bottom(clip: int, frame: float) -> float:
    return minf(_lowest(_shins).y, _lowest(_tips).y + SKIRT * maxf(_planted(clip, "L", frame), _planted(clip, "R", frame)))

## 体の軸で回る間、軸から離れた左腕や盾は床を通る。腰の高さに収まるまで、頭の側へ寄せる
func _tuck(side: String, line: float, weight: float, falling: float) -> void:
    var waist := _joint("Waist")
    var spine := waist.global_basis.y.normalized()
    var upper := _joint("UpperArm_" + side)
    var room := maxf(0.62, waist.global_position.y - line) - 0.04
    for i in 3:
        var most := room
        var tip := Vector3.INF
        for tips: Dictionary in [_arms[side], _held[side]]:
            for piece: Variant in tips:
                if not is_instance_valid(piece) or not (piece as Node3D).is_visible_in_tree():
                    continue
                var place: Transform3D = (piece as Node3D).global_transform
                for point: Vector3 in tips[piece]:
                    var from := place * point - waist.global_position
                    var away := (from - spine * from.dot(spine)).length()
                    if away > most:
                        most = away
                        tip = place * point
        if not is_finite(tip.y):
            return
        var out := tip - upper.global_position
        var turned := out.cross(spine)
        if turned.length() < 0.01:
            return
        var wide := (out - spine * out.dot(spine)).length()
        var by := acos(clampf((wide - most + room) / out.length(), 0.0, 1.0)) - atan2(out.dot(spine), wide)
        if by <= 0.0:
            return
        # 落ちる手前からは、床の側にある腕だけを寄せる
        var under := smoothstep(-0.2, 0.4, -(out - spine * out.dot(spine)).normalized().y)
        upper.global_basis = Basis(turned.normalized(), minf(by, 0.9) * weight * lerpf(1.0, under, falling)) * upper.global_basis

## 腕が床へ入ったら、肩から持ち上げる
func _raise_arm(side: String, tips: Dictionary, line: float) -> void:
    var upper := _joint("UpperArm_" + side)
    # 真下へ下げた腕は、体の外へ開く
    var open := _joint("Chest").global_basis.x.normalized() * (0.15 if side == "R" else -0.15)
    for i in 3:
        var low := _lowest(tips)
        var need := line - low.y
        if not is_finite(low.y) or need <= 0.0:
            return
        var out := low - upper.global_position + open
        upper.global_basis = Basis(out.cross(Vector3.UP).normalized(), minf(0.7, atan2(need, maxf(0.15, Vector2(out.x, out.z).length())))) * upper.global_basis

## 画面に見えている位置。機体の親は、物理の刻みの間をなめらかに動いて描かれる
func _seen(joint: String) -> Vector3:
    return _joint(joint).global_position + _drawn()

func _drawn() -> Vector3:
    var body := rig.get_parent() as Node3D
    return body.get_global_transform_interpolated().origin - body.global_position

## 足の置き場所の直し。表は真後ろへ飛ぶ時の足取りなので、飛ぶ向きと距離の違いと、機体ごとの立ち方に合わせる
func _step_to(clip: int, side: String, frame: float) -> Vector3:
    var body := rig.get_parent() as Node3D
    var gone := _curve(Table.TRAVEL[clip], frame)
    var spans: Array = Table.PLANT[clip][side]
    var foothold := _foothold(clip, spans[0])
    for i in range(1, spans.size()):
        foothold = lerpf(foothold, _foothold(clip, spans[i]), smoothstep(float(spans[i - 1][2]), float(spans[i][1]), frame))
    var shift := (_way - body.global_basis * (Basis(_yaw(clip, frame / FPS)) * Vector3.BACK * float(Table.REACH[clip]))) * (foothold - gone)
    if float(spans[0][0]) > 0.0:
        shift *= smoothstep(float(spans[0][1]) - 10.0, float(spans[0][1]), frame) # 宙にいる間の足は、表のまま
    shift = shift.limit_length(STEP_MOST)
    var last := smoothstep(float(spans[-2][2]), float(spans[-1][1]), frame)
    if last > 0.0 and _stance.has(side):
        var stand: Vector3 = body.global_position + body.global_basis * _stance[side] + _way * (1.0 - gone)
        var there := stand - _joint("Foot_" + side).global_position
        there.y = 0.0
        shift = shift.lerp(there.limit_length(STEP_MOST), last)
    return shift

## その足場に立つ間の、真ん中の時の進み(0〜1)
func _foothold(clip: int, span: Array) -> float:
    if float(span[0]) < 0.0:
        return 0.0
    return _curve(Table.TRAVEL[clip], (float(span[1]) + float(span[2])) * 0.5)

## 床に着いた足が滑らないように、着いた所へ戻す分。離した足は、次に着くまでの間に少しずつ放す
func _held_back(clip: int, side: String, frame: float, step_to: Vector3) -> Vector3:
    var now := _seen("Foot_" + side) + step_to
    # 描かれる位置は、速く動いている間だけ少し遅れる。止まった時の位置に着ける
    var late := _drawn()
    late.y = 0.0
    var spans: Array = Table.PLANT[clip][side]
    for i in spans.size():
        var span: Array = spans[i]
        if frame < float(span[0]):
            break
        if frame < float(span[1]):
            _lock.erase(side)
            return -late * smoothstep(float(span[0]), float(span[1]), frame)
        var next := float(spans[i + 1][0]) if i + 1 < spans.size() else 9999.0
        if frame >= next:
            continue
        if not _lock.has(side):
            _lock[side] = now - late
        var back: Vector3 = _lock[side] - now
        back.y = 0.0
        if back.length() > HOLD_MOST:
            _lock[side] = now
            return Vector3.ZERO
        return back * (1.0 - smoothstep(float(span[2]), next, frame))
    return Vector3.ZERO

## 腰から足首までが、ひざを少し残して伸ばしても足りない長さ
func _short(side: String, move: Vector3) -> float:
    var hip := _joint("Thigh_" + side).global_position
    var knee_at := _joint("LowerLeg_" + side).global_position
    var ankle := _joint("Foot_" + side).global_position
    var a := hip.distance_to(knee_at)
    var b := knee_at.distance_to(ankle)
    var goal := ankle + move
    var reach := sqrt(a * a + b * b + 2.0 * a * b * cos(KNEE_LEFT))
    var out := Vector2(goal.x - hip.x, goal.z - hip.z).length()
    return maxf(0.0, hip.y - goal.y - sqrt(maxf(0.0, reach * reach - out * out)))

## 足首を動かす。ひざは曲げ伸ばしの1軸だけ、足の裏の向きは変えない
func _plant(side: String, move: Vector3) -> void:
    if move.length() < 0.001:
        return
    var thigh := _joint("Thigh_" + side)
    var shin := _joint("LowerLeg_" + side)
    var foot := _joint("Foot_" + side)
    var sole := foot.global_basis
    var hip := thigh.global_position
    var goal := foot.global_position + move
    var hinge := shin.global_basis.x
    for i in 3:
        var knee_at := shin.global_position
        var axis := shin.global_basis.x.normalized()
        var across := (foot.global_position - hip).dot(axis)
        var a := (knee_at - hip).slide(axis)
        var b := (foot.global_position - knee_at).slide(axis)
        var far := goal.distance_squared_to(hip) - across * across
        var now := a.signed_angle_to(b, axis)
        var want := acos(clampf((far - a.length_squared() - b.length_squared()) / (2.0 * a.length() * b.length()), -0.9, 0.999))
        shin.global_basis = Basis(axis, -want - now) * shin.global_basis
        var reach := (foot.global_position - hip).normalized()
        # ひざの軸の向きを保つ。足が腰の近くへ来ても、腿が長軸で裏返らない
        var toward := (goal - hip).normalized()
        thigh.global_basis = _leg(toward, hinge) * _leg(reach, shin.global_basis.x).transposed() * thigh.global_basis
    foot.global_basis = sole

static func _leg(reach: Vector3, hinge: Vector3) -> Basis:
    var side := hinge.slide(reach).normalized()
    return Basis(side, reach, side.cross(reach))

## 手から先へ長い武器か。盾や爪は手のまわりにあるので、手首ではなく腕ごと上げる
func _is_long(side: String) -> bool:
    var hand := _joint("Hand_" + side).global_position
    for piece: Variant in _held[side]:
        if is_instance_valid(piece) and (piece as Node3D).is_visible_in_tree():
            var place: Transform3D = (piece as Node3D).global_transform
            for point: Vector3 in _held[side][piece]:
                if (place * point).distance_to(hand) > 0.75:
                    return true
    return false

## 剣先が床へ入る時は、手首から持ち上げる
func _lift(side: String, line: float) -> void:
    if _held[side].is_empty():
        return
    var hand := _joint("Hand_" + side)
    var most := 1.1
    for i in 3:
        var low := _lowest(_held[side])
        var need := line - low.y
        if not is_finite(low.y) or need <= 0.0 or most <= 0.0:
            return
        var out := low - hand.global_position
        var flat := Vector2(out.x, out.z).length()
        if out.length() < 0.45: # 柄の端は、手首を回すと剣先が下がるので、腕ごと上げる
            _raise_arm(side, _held[side], line)
            return
        var turn_by := minf(most, atan2(need, flat))
        most -= turn_by
        hand.global_basis = Basis(out.cross(Vector3.UP).normalized(), turn_by) * hand.global_basis

func _joint(name: String) -> Node3D:
    if _joints.is_empty():
        for uid: String in column:
            _joints[String((rig.bones[uid] as Node3D).name)] = rig.bones[uid]
    return _joints[name]
var _joints := {}

## 飛んでいる途中で力尽きた時に、今の姿勢のまま床へ下ろす
func stand(floor_y: float) -> void:
    _drain()
    var low := minf(_lowest(_shins).y, _lowest(_tips).y) - rig.global_position.y
    if is_finite(low):
        rig.position.y = floor_y - low

func ground(clip: String, clip_time: float, floor_y: float, delta: float) -> void:
    var at := CLIPS.find(clip)
    _calm(at, delta)
    var low := _bottom(at, clip_time * FPS)
    if not is_finite(low):
        return
    _blend = minf(1.0, _blend + delta / 0.05)
    var wanted := lerpf(_from_y, _height(at, clip_time * FPS, low, floor_y), _blend)
    var waist := _joint("Waist").global_position.y - rig.position.y
    if clip_time * FPS < float(Table.AIR[at]) + 12.0 and int(Table.AIR[at]) > 0 and is_finite(_waist_y): # 宙にいる間は、体の下の端が入れかわっても腰の高さを跳ばさない
        wanted = clampf(wanted + waist, _waist_y - FALL_MOST * delta, _waist_y + FALL_MOST * delta) - waist
    rig.position.y = wanted
    _waist_y = wanted + waist

## 機体を置く高さ。床にいる間は、いちばん低い所を床に合わせる。宙にいる間は、腰が表の高さ(背丈の比)を通る
func _height(clip: int, frame: float, low: float, floor_y: float) -> float:
    var on_floor := floor_y + _curve(Table.CLEAR[clip], frame) + rig.global_position.y - low
    var land := float(Table.AIR[clip])
    if frame >= land:
        return on_floor
    var tall := (offset(root, clip, frame / FPS).y + WAIST_ZERO) * _stand_waist / 0.9204
    var flown := floor_y + tall - _joint("Waist").global_position.y + rig.global_position.y
    return maxf(on_floor, lerpf(flown, on_floor, smoothstep(land - 4.0, land, frame)))
