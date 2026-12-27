extends RefCounted
## 納刀(sera_katana_noto.gd)を、腕や胴を換装した機体へ合わせる計算。ノードに触れないので、裏の処理でも動かせる。
## 刀を通す線・右肘の向き・鞘の腕の形は標準機(セラホワイト)の納刀のまま保ち、両腕が届くように線ごと少し動かす。
## 座標はすべて胸の上。1つの要所につき、直す量 12 個を最小二乗で決める:
## 線の移動3・線の傾き3・台車の滑り・左前腕の向き3・鞘の腕の角・抜いた長さの詰め
const KEYS: Array[int] = [56, 62, 67, 72, 77, 82, 92, 104, 117, 126]
const N := 12
const SEC := Vector3(0.4260906, 0.26, -0.182) # 玉継手の中心(鞘の座標)
const HUB := Vector3(0.4328996, 0.013, -0.018323) # 玉継手の中心(鞘の腕の座標)
const SAYA_AT := Vector3(-0.8255, 0.247, -0.104)
const SAYA := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))
const MOUNT := Vector3(-0.1755, 0.0, 0.299) # 鞘の腕の付け根(前腕の座標)
const SHOULDER := Vector3(0.26434, 0.150373, 0.075978)
const FORE := 0.244333
const PALM := 0.269089
const ELBOW := 0.04842891

## 標準機の、ある1コマの形
class Ghost:
    var shoulder: Vector3
    var mouth: Vector3
    var saya: Basis
    var fore: Basis
    var fore_r: Basis
    var hand: Vector3
    var hand_turn: Basis
    var pole: Vector3
    var a1: float
    var slide: float
    var gap: float
    var bend: float
    var roll: float
    var upper: Basis
    var upper_r: Basis

## 換装した機体の寸法
class Body:
    var left: Vector3
    var right: Vector3
    var upper_l: float
    var upper_r: float
    var lower_r: float
    var grip: Vector3
    var room: Array = [] # 頭・胴・左脚を避ける分(sera_katana_room.gd)。要所ごとの [離す量, 向き, 鯉口からの距離, もとの鯉口, もとの線]
    var girdle: Array = [] # 体のひねりで肩が動く胴だけ。要所ごとの [左肩, 右肩]
    var hinge := false # 前腕の回りが肘の軸で決まる腕(F1)
    func at(key: int) -> Body:
        if girdle.is_empty():
            return self
        var b := Body.new()
        b.left = girdle[key][0]
        b.right = girdle[key][1]
        b.upper_l = upper_l
        b.upper_r = upper_r
        b.lower_r = lower_r
        b.grip = grip
        b.room = room
        b.hinge = hinge
        return b

class Pose:
    var saya: Basis
    var mouth: Vector3
    var hand: Vector3
    var hand_turn: Basis
    var elbow_r: Vector3
    var fore: Basis
    var a1: float
    var slide: float
    var case_turn: Basis
    var elbow: Vector3
    var length: float
    var bend: float
    var reach: float
    var wrist: float
    var tilt: float
    var a2: float
    var a3: float
    var flex: float
    var roll: float

static func rotation(v: Vector3) -> Basis:
    var angle := v.length()
    return Basis(v / angle, angle) if angle > 1e-7 else Basis.IDENTITY

## 二重関節で曲げた時の、上腕から見た前腕の付け根
static func elbow_at(bind: Vector3, near: Vector3, far: Vector3, share: float, turn: Quaternion, axis: Vector3) -> Vector3:
    var along := axis * Vector3(turn.x, turn.y, turn.z).dot(axis)
    var twist := Quaternion(along.x, along.y, along.z, turn.w)
    twist = twist.normalized() if twist.length_squared() > 1e-12 else Quaternion.IDENTITY
    var bend := (turn * twist.inverse()).normalized()
    if bend.w < 0.0:
        bend = -bend
    var first := Basis(Quaternion.IDENTITY.slerp(bend, share))
    return bind + near + first * (far - near) - Basis(turn) * far

## 標準機の関節の角から、その形を胸の座標で組み立てる
static func ghost(upper: Quaternion, fore: Quaternion, arm: Quaternion, case_turn: Quaternion, case_at: Vector3,
        upper_r: Quaternion, fore_r: Quaternion, hand_r: Quaternion, gap: float) -> Ghost:
    var g := Ghost.new()
    g.upper = Basis(upper)
    g.shoulder = SHOULDER * Vector3(-1, 1, 1)
    var elbow := g.shoulder + g.upper * elbow_at(Vector3(-FORE, 0, 0), Vector3(ELBOW, 0, 0), Vector3.ZERO, 0.5, fore, Vector3.LEFT)
    g.fore = g.upper * Basis(fore)
    var carry := g.fore * Basis(arm)
    var turn := carry * Basis(case_turn)
    g.a1 = 2.0 * atan2(arm.y, arm.w)
    g.slide = SEC.x - (Transform3D(Basis(case_turn), case_at).affine_inverse() * HUB).x
    g.saya = turn * SAYA
    g.mouth = elbow + g.fore * MOUNT + carry * case_at + turn * SAYA_AT
    g.upper_r = Basis(upper_r)
    g.pole = SHOULDER + g.upper_r * elbow_at(Vector3(FORE, 0, 0), Vector3(-ELBOW, 0, 0), Vector3.ZERO, 0.5, fore_r, Vector3.RIGHT)
    g.fore_r = g.upper_r * Basis(fore_r)
    g.hand = g.pole + g.fore_r.x * PALM
    g.hand_turn = g.fore_r * Basis(hand_r)
    g.gap = gap
    var way := (elbow - g.shoulder).normalized()
    g.roll = _roll(way, g.fore)
    var body := Body.new()
    body.left = g.shoulder
    body.right = SHOULDER
    body.upper_l = FORE
    body.upper_r = FORE
    body.lower_r = PALM
    g.bend = pose(PackedFloat64Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]), g, body).bend
    return g

static func _roll(way: Vector3, fore: Basis) -> float:
    var hinge := way.cross(-fore.x)
    return atan2(fore.y.cross(hinge).dot(fore.x), fore.y.dot(hinge))

static func pose(x: PackedFloat64Array, g: Ghost, b: Body) -> Pose:
    var p := Pose.new()
    var turn := rotation(Vector3(x[3], x[4], x[5]))
    p.saya = turn * g.saya
    p.mouth = g.mouth + Vector3(x[0], x[1], x[2])
    p.hand_turn = turn * g.hand_turn
    p.hand = p.mouth + turn * (g.hand - g.mouth) - p.hand_turn * b.grip - p.saya.z * x[11]
    lead_right(p, g, b)
    # 左腕。鞘から、台車・玉継手・鞘の腕・前腕の順に肘まで戻る
    p.fore = rotation(Vector3(x[7], x[8], x[9])) * g.fore
    p.a1 = g.a1 + x[10]
    p.slide = g.slide + x[6]
    p.case_turn = p.saya * SAYA.transposed()
    var carry := p.fore * Basis(Vector3.UP, p.a1)
    var hub := p.mouth - p.case_turn * (SAYA_AT - SEC) - p.case_turn.x * p.slide
    p.elbow = hub - p.fore * MOUNT - carry * HUB
    var upper := p.elbow - b.left
    p.length = upper.length()
    var joint := carry.transposed() * p.case_turn
    p.tilt = asin(clampf(joint.x.y, -1.0, 1.0))
    p.a2 = atan2(-joint.x.z, joint.x.x)
    p.a3 = atan2(-joint.z.y, joint.y.y)
    p.flex = upper.angle_to(-p.fore.x)
    p.roll = _roll(upper / maxf(p.length, 0.001), p.fore)
    return p

## 右手の位置と向きから、右肘を決める。肘は、標準機と同じ側へ出す
static func lead_right(p: Pose, g: Ghost, b: Body) -> void:
    var arm := p.hand - b.right
    var far := maxf(arm.length(), 0.001)
    var ahead := arm / far
    p.reach = far / (b.upper_r + b.lower_r)
    p.bend = PI - acos(clampf((b.upper_r * b.upper_r + b.lower_r * b.lower_r - far * far) / (2.0 * b.upper_r * b.lower_r), -0.9999, 0.9999))
    var side := g.pole - (SHOULDER + g.hand) * 0.5
    side = (side - ahead * ahead.dot(side)).normalized()
    var c := clampf((b.upper_r * b.upper_r + far * far - b.lower_r * b.lower_r) / (2.0 * b.upper_r * far), -1.0, 1.0)
    p.elbow_r = b.right + (ahead * c + side * sqrt(1.0 - c * c)) * b.upper_r
    p.wrist = (p.hand - p.elbow_r).angle_to(p.hand_turn.x)

static func _over(v: float, low: float, high: float) -> float:
    return maxf(low - v, 0.0) + maxf(v - high, 0.0)

## 足りない分を並べたもの。二乗の和をいちばん小さくする
static func _miss(x: PackedFloat64Array, g: Ghost, b: Body, key: int, near: PackedFloat64Array, hold: float) -> PackedFloat64Array:
    var p := pose(x, g, b)
    var r := PackedFloat64Array([x[0] * 3.0, x[1] * 3.0, x[2] * 3.0, x[3] * 4.0, x[4] * 4.0, x[5] * 4.0,
        x[6] * 0.6, x[7], x[8], x[9], x[10] * 0.5,
        (p.length - b.upper_l) * 60.0, _over(p.reach, 0.0, 0.955) * 60.0, _over(p.bend, minf(1.05, g.bend - 0.1), 2.0) * 2.5,
        _over(p.wrist, 0.0, 1.1) * 6.0, _over(p.tilt, -0.12, 0.12) * 20.0, p.tilt * 0.7, _over(p.a1, -1.55, 1.0) * 20.0,
        _over(p.a2, 0.1, 1.5) * 20.0, _over(p.a3, -1.62, 1.62) * 20.0, _over(p.slide, 0.004, 0.952) * 50.0,
        _over(p.flex, 0.12, 2.3) * 20.0, wrapf(p.roll - PI, -PI, PI) * 12.0 if b.hinge else _over(wrapf(p.roll - g.roll, -PI, PI), -0.35, 0.35) * 4.0,
        x[11] * (1.5 if g.gap > 1.2 else 60.0), _over(x[11], 0.0, 0.14) * 60.0])
    for part: Array in b.room:
        var away: Array = part[key]
        if away[0] > 0.0:
            r.append(maxf(float(away[0]) - (p.mouth - away[3] + (p.saya.z - away[4]) * float(away[2])).dot(away[1]), 0.0) * 30.0)
    if hold > 0.0:
        for i in N:
            r.append((x[i] - near[i]) * hold)
    return r

static func _sum(r: PackedFloat64Array) -> float:
    var total := 0.0
    for v in r:
        total += v * v
    return total

static func _descend(x: PackedFloat64Array, g: Ghost, b: Body, key: int, near: PackedFloat64Array, hold: float, rounds: int) -> PackedFloat64Array:
    const STEP := 0.001
    var damp := 0.01
    var r := _miss(x, g, b, key, near, hold)
    var cost := _sum(r)
    var idle := 0
    for turn in rounds:
        if cost < 1e-6:
            break
        var slope: Array[PackedFloat64Array] = []
        for j in N:
            var moved := x.duplicate()
            moved[j] += STEP
            var s := _miss(moved, g, b, key, near, hold)
            for k in s.size():
                s[k] = (s[k] - r[k]) / STEP
            slope.append(s)
        var a: Array[PackedFloat64Array] = []
        var size := r.size()
        for i in N:
            var line := PackedFloat64Array()
            line.resize(N + 1)
            a.append(line)
        for i in N:
            var si := slope[i]
            for j in range(i, N):
                var sj := slope[j]
                var v := 0.0
                for k in size:
                    v += si[k] * sj[k]
                a[i][j] = v
                a[j][i] = v
            var w := 0.0
            for k in size:
                w += si[k] * r[k]
            a[i][N] = -w
        var better := false
        for attempt in 6:
            var dx := _solve(a, damp)
            var y := x.duplicate()
            for i in N:
                y[i] += dx[i]
            var ry := _miss(y, g, b, key, near, hold)
            var cy := _sum(ry)
            if cy < cost:
                better = cost - cy > maxf(1e-4, cost * 0.002)
                x = y
                r = ry
                cost = cy
                damp = maxf(damp / 5.0, 1e-6)
                break
            damp *= 6.0
        idle = 0 if better else idle + 1
        if idle >= 2:
            break
    return x

static func _solve(source: Array[PackedFloat64Array], damp: float) -> PackedFloat64Array:
    var a: Array[PackedFloat64Array] = []
    for i in N:
        var line := source[i].duplicate()
        line[i] += damp
        a.append(line)
    for i in N:
        var pivot := a[i]
        for j in range(i + 1, N):
            var row := a[j]
            var f := row[i] / pivot[i]
            if f == 0.0:
                continue
            for k in range(i, N + 1):
                row[k] -= f * pivot[k]
            a[j] = row
    var out := PackedFloat64Array()
    out.resize(N)
    for i in range(N - 1, -1, -1):
        var v := a[i][N]
        for k in range(i + 1, N):
            v -= a[i][k] * out[k]
        out[i] = v / a[i][i]
    return out

## 要所ごとの、鯉口の座標の置き場所と抜いた長さ
static func lines(xs: Array[PackedFloat64Array], ghosts: Array, b: Body) -> Array:
    var out := []
    for k in KEYS.size():
        if xs.is_empty():
            var g: Ghost = ghosts[k]
            out.append([Transform3D(g.saya, g.mouth), g.gap])
        else:
            var p := pose(xs[k], ghosts[k], b.at(k))
            out.append([Transform3D(p.saya, p.mouth), (ghosts[k] as Ghost).gap - xs[k][11]])
    return out

## 要所すべての直す量。前後の要所となめらかにつながるよう、行って戻ってを重ねて解く。from があれば、そこから解き直す
static func solve(ghosts: Array, b: Body, from_xs: Array[PackedFloat64Array] = []) -> Array[PackedFloat64Array]:
    const HOLD := 10.0
    var xs: Array[PackedFloat64Array] = []
    var zero := PackedFloat64Array()
    zero.resize(N)
    xs.assign(from_xs)
    for k in range(xs.size(), KEYS.size()):
        var from := xs[k - 1] if k > 0 else zero
        xs.append(_descend(from.duplicate(), ghosts[k], b.at(k), k, from, HOLD if k > 0 else 0.0, 12 if k > 0 else 25))
    var last := KEYS.size() - 1
    for back in [true, false, true, false] if from_xs.is_empty() else [false, true]:
        for step in range(1, KEYS.size()):
            var k: int = last - step if back else step
            var near := xs[1] if k == 0 else xs[last - 1]
            if k > 0 and k < last:
                near = xs[k - 1].duplicate()
                for i in N:
                    near[i] = (near[i] + xs[k + 1][i]) * 0.5
            xs[k] = _descend(xs[k], ghosts[k], b.at(k), k, near, HOLD, 6)
    return xs

## 届いていない組は、これまでの戻り方のままにする
static func sound(xs: Array[PackedFloat64Array], ghosts: Array, b: Body) -> bool:
    for k in KEYS.size():
        var p := pose(xs[k], ghosts[k], b.at(k))
        if absf(p.length - b.upper_l) > 0.03 or p.reach > 1.0 or p.slide < -0.03 or p.slide > 0.985:
            return false
    return true

## 要所の間をなめらかにつなぐ時の、要所での傾き(行き過ぎない3次)
static func slopes(xs: Array[PackedFloat64Array]) -> Array[PackedFloat64Array]:
    var out: Array[PackedFloat64Array] = []
    var last := KEYS.size() - 1
    for k in KEYS.size():
        var line := PackedFloat64Array()
        line.resize(N)
        if k > 0 and k < last:
            var h0 := float(KEYS[k] - KEYS[k - 1])
            var h1 := float(KEYS[k + 1] - KEYS[k])
            for i in N:
                var d0 := (xs[k][i] - xs[k - 1][i]) / h0
                var d1 := (xs[k + 1][i] - xs[k][i]) / h1
                if d0 * d1 > 0.0:
                    line[i] = 3.0 * (h0 + h1) / ((2.0 * h1 + h0) / d0 + (h1 + 2.0 * h0) / d1)
        out.append(line)
    return out

static func at(frame: float, xs: Array[PackedFloat64Array], tilt: Array[PackedFloat64Array]) -> PackedFloat64Array:
    if frame <= KEYS[0]:
        return xs[0].duplicate()
    for k in KEYS.size() - 1:
        if frame < KEYS[k + 1]:
            var h := float(KEYS[k + 1] - KEYS[k])
            var u := (frame - KEYS[k]) / h
            var out := PackedFloat64Array()
            out.resize(N)
            var u2 := u * u
            var u3 := u2 * u
            for i in N:
                out[i] = xs[k][i] * (2.0 * u3 - 3.0 * u2 + 1.0) + tilt[k][i] * h * (u3 - 2.0 * u2 + u) \
                    + xs[k + 1][i] * (3.0 * u2 - 2.0 * u3) + tilt[k + 1][i] * h * (u3 - u2)
            return out
    return xs[KEYS.size() - 1].duplicate()

## 左の上腕の長さがぴったり合うように、線の移動・台車・前腕の向きを少しずつ直す
static func close(x: PackedFloat64Array, g: Ghost, b: Body) -> Pose:
    var p := pose(x, g, b)
    for turn in 3:
        var miss := p.length - b.upper_l
        if absf(miss) < 0.00002:
            break
        var way := (p.elbow - b.left) / p.length
        var limb := p.fore * MOUNT + p.fore * (Basis(Vector3.UP, p.a1) * HUB)
        var gs := -way.dot(p.case_turn.x)
        var gt := -limb.cross(way)
        var room := p.slide if gs * miss > 0.0 else 0.955 - p.slide
        var ease := 1.6 * clampf(room / 0.03, 0.0, 1.0)
        var k := miss / (0.11 + ease * gs * gs + gt.length_squared())
        for i in 3:
            x[i] -= 0.11 * k * way[i]
            x[7 + i] -= k * gt[i]
        x[6] -= ease * k * gs
        p = pose(x, g, b)
    return p
