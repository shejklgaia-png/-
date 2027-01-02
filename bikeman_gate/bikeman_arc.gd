extends "res://bikeman_gate/bikeman_moves.gd"
## 1つの技が、引きから振り抜きまで、画面いっぱいの1本の大きな軌道になる戦い方。
## 技は、形の表(key)の列で書く。体の場所と主翼の向きを同じ曲線でつなぐので、体の移動と振りが1つの動きになる。
## 引き(横、上へ) → 加速 → 一番速く伸び切った所で相手の場所を通る → 反対側まで振り抜く
## → 振った勢いに体ごと引っ張られて流れ、減速する(ここが隙) → 速さが残ったまま、次の引きへ。
## 止まって待つ時間は無い。流れの速さは勢いと摩擦で決まり、0にはならない。体の部品は、主翼、車体、腰、胸の順に遅れて追い付く。
const WIDE := 1                    # 大きな薙ぎ(線)
const SLAB := 2                    # 叩きつける横振り(面)
const AXE := 3                     # 空中からの縦の振り下ろし
const SNAKE := 4                   # 蛇行の連続斬り
const QUICK := 5                   # 素早い近距離の斬撃
const TITLES := {1: "大薙ぎ", 2: "叩きつけ", 3: "縦割り", 4: "蛇行斬り", 5: "近距離斬り"}
## key の並び: 秒, 横(振り抜く向きが+), 中心の高さ, 奥行き, 体の向き(相手の正面が0、振り抜く向きが+), 主翼の上げ(0が真下、90が水平、180が真上), 傾き(振り抜く向きが+), 上体の前後, 上体のひねり
const SLOT := 9
var vel := Vector3.ZERO
var script_runs: Array = []        # 撮影用。この順に出す
var stage := "流れ"                # 引き / 当たり / 振り抜き / 流れ
var lap := 0                       # 技の中の、何本目の軌道か
var _front := Vector3.BACK
var _mark := Vector3.ZERO          # 軌道の中心。打つ直前までは相手を追う
var _keys: Array = []
var _hits: Array = []              # 当たる時刻
var _flow := 1.0                   # 振り抜く向き(+1 は _flank の方)
var _rise := 0.0                   # 画面の引きに使う高さ
var _clock := 0.0
var _start: Array = []             # 技に入った時の、key の各列の速さ(毎秒)
var _now: Array = []               # 今の形(key の並び。秒は使わない)
var _speed_now: Array = []         # 今の形の速さ
var _tick := 0.0
var _drift := {}                   # 流れの決まり。空なら、表の通りに動く
var _lag := {"roll": [0.0, 0.0], "sp": [0.0, 0.0], "sy": [0.0, 0.0]}    # 遅れて追う部品の [今, 速さ]


func lift() -> float:
    return _rise


func begin() -> void:
    if phase != "stopped":
        return
    fx.start()
    _front = _flat(_root.global_position - _player).normalized()
    _mark = _player
    _last_at = _root.global_position
    phase = "idle"
    clip = "構え"
    _wait = 0.35
    _rim(0.1)
    for p: Array in [["lw", 1.0], ["tw", 0.0], ["y", -1.4], ["pitch", 14.0], ["lp", -40.0], ["sp", 20.0]]:
        _val[p[0]] = p[1]


func _settle(_dur: float) -> void:
    _rim(0.3)


func _rest_for(time: float) -> void:
    super._rest_for(time)
    clip = "構え"
    _wait = 0.02


func _finish() -> void:
    if automatic and phase == "attack" and not low:
        _begin_arc(_choose_next())        # 流れの速さのまま、次の引きへ。1コマも止めない
        clip_time = _tick
    else:
        _rest_for(1.0)


func _choose_next() -> int:
    if not script_runs.is_empty():
        return script_runs.pop_front()
    var n := _rng.randi_range(1, 4)
    return n + 1 if n >= id and id > 0 else n


## 試作では、よろけで技を止めない
func interrupt() -> void:
    pass


func advance(dt: float, player: Vector3, _stunned: bool) -> void:
    super.advance(dt, player, false)


func _think(dt: float, _stunned: bool) -> void:
    _wait -= dt
    _want = Vector3.ZERO
    if _wait > 0.0 or not automatic:
        return
    _begin_arc(_choose_next())


func _flank() -> Vector3:
    return Vector3.UP.cross(_front)


func _begin_arc(n: int) -> void:
    var was_front := _front
    var was_flow := _flow
    _clear_act()
    _drift = {}
    id = n
    phase = "attack"
    clip = TITLES[n]
    clip_time = 0.0
    lap = 0
    _seq += 1
    # 今いる側から、反対側へ振り抜く。正面の向きは、今の場所が横へ45度に見える所に取る
    var off := _flat(_root.global_position - _player)
    _flow = -1.0 if off.dot(_flank()) > 0.0 else 1.0
    if side_wish != 0.0:
        _flow = side_wish
    _front = off.normalized().rotated(Vector3.UP, deg_to_rad(39.0 * _flow))
    _mark = _player
    _keys = [_now_key()]
    # 流れていた速さを、新しい向きの列に直して引き継ぐ
    _start = [0.0]
    if _speed_now.is_empty():
        for c in range(1, SLOT):
            _start.append(0.0)
    else:
        var old := Vector3.UP.cross(was_front) * float(_speed_now[1]) * was_flow + was_front * float(_speed_now[3])
        var turn := was_flow * _flow
        _start = [0.0, old.dot(_flank()) * _flow, _speed_now[2], old.dot(_front), float(_speed_now[4]) * turn, _speed_now[5], float(_speed_now[6]) * turn, _speed_now[7], float(_speed_now[8]) * turn]
    _hits = []
    call(["", "_a_wide", "_a_slab", "_a_axe", "_a_snake", "_a_quick"][n])
    _sort()
    _windup = float(_hits[0]) - 0.3
    _keys_tidy()


## 今の形を、表の1行に直す
func _now_key() -> Array:
    var off := _flat(_root.global_position - _mark)
    return [0.0, off.dot(_flank()) * _flow, HEIGHT_MID + float(_val.y), off.dot(_front), _yaw_to_key(_root.rotation.y + deg_to_rad(float(_val.yaw))),
        float(_val.lp) - float(_val.pitch) + 20.0, float(_val.roll) * _flow, float(_val.sp), float(_val.sy) * _flow]

const HEIGHT_MID := 4.74

func _yaw_to_key(yaw: float) -> float:
    return rad_to_deg(wrapf(yaw - atan2(-_front.x, -_front.z), -PI, PI)) * -_flow


## 向きは近い方へ回る。最初の行だけ、次の行に合わせて1回転ずらす
func _keys_tidy() -> void:
    var a: float = _keys[0][4]
    var b: float = _keys[1][4]
    _keys[0][4] = b + wrapf(a - b, -180.0, 180.0)


func _key(t: float, side: float, up: float, deep: float, yaw: float, swing: float, roll := 0.0, sp := 10.0, sy := 0.0) -> void:
    _keys.append([t, side, up, deep, yaw, swing, roll, sp, sy])


## 表の時刻 t の形。行き過ぎない滑らかな曲線でつなぐ
func _at_key(t: float) -> Array:
    var n := _keys.size()
    if t >= float(_keys[n - 1][0]):
        return _keys[n - 1]
    var i := 0
    while i < n - 2 and t >= float(_keys[i + 1][0]):
        i += 1
    var long := float(_keys[i + 1][0]) - float(_keys[i][0])
    var u := clampf((t - float(_keys[i][0])) / long, 0.0, 1.0)
    var out := [t]
    for c in range(1, SLOT):
        var m0 := _slope(i, c) * long
        var m1 := _slope(i + 1, c) * long
        var a := float(_keys[i][c])
        var b := float(_keys[i + 1][c])
        out.append((2.0 * u * u * u - 3.0 * u * u + 1.0) * a + (u * u * u - 2.0 * u * u + u) * m0 + (3.0 * u * u - 2.0 * u * u * u) * b + (u * u * u - u * u) * m1)
    return out


func _slope(i: int, c: int) -> float:
    if i == 0:
        return float(_start[c])
    if i == _keys.size() - 1:              # 振り抜きの終わりでは減速しない。減速は流れが受け持つ
        return (float(_keys[i][c]) - float(_keys[i - 1][c])) / (float(_keys[i][0]) - float(_keys[i - 1][0]))
    var h0 := float(_keys[i][0]) - float(_keys[i - 1][0])
    var h1 := float(_keys[i + 1][0]) - float(_keys[i][0])
    var d0 := (float(_keys[i][c]) - float(_keys[i - 1][c])) / h0
    var d1 := (float(_keys[i + 1][c]) - float(_keys[i][c])) / h1
    if d0 * d1 <= 0.0:
        return 0.0
    if float(_keys[i][0]) in _hits:        # 当たる瞬間が一番速い。そこまで加速し続ける
        return signf(d0) * minf(absf(d0) * 1.5, absf(d1) * 2.9)
    var w0 := 2.0 * h1 + h0
    var w1 := h1 + 2.0 * h0
    return (w0 + w1) / (w0 / d0 + w1 / d1)


# --- 毎コマ --------------------------------------------------------------

func _steer(dt: float, step: float) -> void:
    _clock += dt
    if low or phase in ["down", "fall", "leave"]:
        super._steer(dt, step)
        return
    if phase != "attack":
        vel = Vector3.ZERO
        return
    _firm = 1.0
    # 軌道の中心は、打つ0.3秒前まで相手を追う。その後は変えない
    var next := INF
    for h: float in _hits:
        if h > clip_time:
            next = h
            break
    if next < INF and next - clip_time > 0.30:
        _mark += (_player - _mark).limit_length(16.0 * step)
    var k: Array
    if _drift.is_empty():
        k = _at_key(clip_time)
        var a := _at_key(clip_time - 0.004)
        _speed_now = [0.0]
        for c in range(1, SLOT):
            _speed_now.append((float(k[c]) - float(a[c])) / 0.004)
    else:
        k = _flow_on(step)
    _now = k
    var was := _root.global_position
    var at := _mark + _flank() * float(k[1]) * _flow + _front * float(k[3])
    _root.global_position = Vector3(at.x, was.y, at.z)
    vel = (_root.global_position - was) / maxf(dt, 0.0001)
    _root.rotation.y = atan2(-_front.x, -_front.z) + deg_to_rad(float(k[4])) * -_flow
    _val.yaw = 0.0
    _val.y = float(k[2]) - HEIGHT_MID
    # 主翼の上げは、脚と車体の傾きで分け合う
    var share: float = clampf(float(k[5]) * 0.62 - 12.0, -58.0, 46.0)
    _val.lp = share
    _val.pitch = share + 20.0 - float(k[5])
    # 車体の傾き、腰と胸は、形の表を遅れて追い、行き過ぎてから戻る
    _val.roll = _late("roll", float(k[6]) * _flow, 13.0, 0.62, dt)
    _val.sp = _late("sp", float(k[7]), 10.5, 0.50, dt)
    _val.sy = _late("sy", float(k[8]) * _flow, 9.0, 0.46, dt)
    for key: String in ["yaw", "y", "lp", "pitch", "roll", "sp", "sy", "tw"]:
        _tween.erase(key)
    _val.tw = 0.0
    var tall := float(k[2]) + 2.2 + maxf(0.0, -cos(deg_to_rad(float(k[5])))) * 1.6 - 7.9
    _rise = lerpf(_rise, clampf(tall, -1.6, 1.3), 1.0 - exp(-dt * 5.0))
    if stage in ["当たり", "振り抜き"] or next - clip_time < 0.34 or stage == "流れ" and (_actor.tip_point() - _tip_was).length() > 14.0 * dt:
        fx.sweep(_actor.tip_point(), _actor.hip_point(), id == SLAB)
    if _actor.tip_point().y < 0.35 and vel.length() > 4.0:
        fx.drag(_actor.tip_point() * Vector3(1, 0, 1), dt)


## ばねで追う。damp が1より小さいので、少し行き過ぎて戻る
func _late(key: String, goal: float, rate: float, damp: float, dt: float) -> float:
    var x: float = _lag[key][0]
    var v: float = _lag[key][1]
    v += ((goal - x) * rate * rate - v * 2.0 * damp * rate) * dt
    x += v * dt
    _lag[key] = [x, v]
    return x


## 振り抜いた後の流れ。勢いは摩擦で落ち、近寄り過ぎず離れ過ぎずの輪へゆるく引かれて、相手のまわりへ回り込む
func _flow_on(dt: float) -> Array:
    var d := _drift
    var t := clip_time - float(d.t)
    dt = minf(dt, t)                       # 入った瞬間は、過ぎた分だけ進める
    var at := Vector2(float(_now[1]), float(_now[3]))
    var go := Vector2(float(_speed_now[1]), float(_speed_now[3]))
    var out := at.normalized()
    var far := at.length()
    var radial := go.dot(out)
    var round := go - out * radial
    # 回り込む速さは摩擦で落ち、最後はゆっくり漂う速さだけが残る
    var crawl := round.normalized() * float(d.crawl) if round.length() > 0.01 else Vector2(1, 0) * float(d.crawl)
    round = crawl + (round - crawl) * exp(-dt / float(d.slip))
    radial += ((float(d.far) - far) * 4.4 - radial * 2.9) * dt
    # 円に沿って曲がる
    var bend := round.length() / maxf(far, 1.0) * dt * signf(out.cross(round))
    at += (round + out * radial) * dt
    round = round.rotated(bend)
    out = at.normalized()
    go = round + out * radial
    var k := [0.0, at.x, 0.0, at.y, 0.0, 0.0, 0.0, 0.0, 0.0]
    var v := [0.0, go.x, 0.0, go.y, 0.0, 0.0, 0.0, 0.0, 0.0]
    # 主翼は回りながら遅くなり、流れていく先を指して体を引っ張る。相手から見て横に見えるので、どこを斬れるかが分かる
    # [列, 落ちつく形, 追う速さ, 行き過ぎ]。主翼は速く、車体の高さは遅く
    # 初めは勢いのまま回り、少しずつ落ちつく形へ引かれる
    var g := smoothstep(0.05, 0.75, t)
    # 高さと主翼の上げは、重さですぐ落ち始める。横の回りだけは、勢いのまま続く
    for row: Array in [[2, float(d.up) + float(d.get("rise", 0.0)) * t, float(d.get("fall", 1.9)), float(d.get("bob", 0.95)), 1.0], [4, float(d.yaw) + float(d.turn) * t, float(d.get("wheel", 1.5)), 1.15, g], [5, float(d.swing) + float(d.get("lift", 0.0)) * t, float(d.get("drop", 1.8)), float(d.get("sway", 0.90)), 1.0], [6, float(d.roll) + float(d.get("lean", 0.0)) * t, 2.4, 0.9, g], [7, float(d.sp), 2.4, 0.6, g], [8, float(d.sy), 2.1, 0.6, g]]:
        g = row[4]
        var c: int = row[0]
        var x := float(_now[c])
        var w := float(_speed_now[c])
        w += ((float(row[1]) - x) * float(row[2]) * float(row[2]) * g - w * lerpf(1.0 / float(d.get("spin", 0.34)), 2.0 * float(row[3]) * float(row[2]), g)) * dt
        k[c] = x + w * dt
        v[c] = w
    _speed_now = v
    return k


## t で当たる。from から until まで主翼に当たりがある
func _hit(t: float, cut: String, damage: float, kind := "pass", before := 0.10, after := 0.10) -> void:
    _hits.append(t)
    _at(t - 0.30, func() -> void: fx.swish(1.25 if cut == "line" else 0.7))
    _at(t - before, func() -> void:
        stage = "当たり"
        _blade = {"kind": kind, "cut": cut, "until": t + after, "damage": damage})
    _at(t + after, func() -> void: stage = "振り抜き")
    _will(t - 0.04, t + after * 0.7, kind)


func _pull(t: float) -> void:
    _at(t, func() -> void:
        stage = "引き"
        lap += 1)


## t から、振った勢いで流れる。long 秒たつと、その速さのまま次の引きへ入る
## wheel は体が回っていく力。turn、lift、lean、rise は、流れの間ずっと続く回り、主翼の上げ、傾き、浮きの速さ(毎秒)。カメラが追うので、体の回りが無いと画面では止まって見える
## slip 勢いが落ちるまでの秒 / crawl 底の速さ / far 落ちつく間合い / up 中心の高さ / yaw 相手の方を0とした体の向き / swing 主翼の上げ
func _sail(t: float, long: float, form: Dictionary) -> void:
    _at(t, func() -> void:
        stage = "流れ"
        _blade = {}
        _drift = form.duplicate()
        _drift["t"] = t
        _now = _at_key(t)
        _open(long))
    _length = t + long


# --- 技 -----------------------------------------------------------------

## 1 大薙ぎ(線)。横の上へ体ごと引き、主翼を伸ばしたまま、画面の端から端まで薙ぎ抜く
func _a_wide() -> void:
    _pull(0.0)
    _key(0.40, -6.4, 4.1, 4.8, -123.4, 88.0, -18.6, 28.2, -35.1)        # 流れの終わりで外へ回った主翼を、そのまま引き上げる
    _key(0.94, -8.2, 5.3, 5.2, -116.0, 124.0, -36.0, 22.0, -50.0)
    _key(1.12, -8.7, 5.8, 5.4, -122.0, 140.0, -42.0, 26.0, -60.0)
    _key(1.45, 0.0, 2.5, 3.9, 0.0, 80.0, 26.0, 2.0, 20.0)
    _key(1.64, 3.7, 3.2, 4.1, 46.0, 96.0, 36.0, 6.0, 42.0)
    _key(1.84, 6.2, 3.6, 5.2, 74.0, 102.0, 40.0, 8.0, 50.0)
    _hit(1.45, "line", 64.0)
    # 主翼に引っ張られて横へ大きく流れ、相手のまわりへ回り込みながら沈む
    _sail(1.84, 1.22, {"slip": 0.56, "crawl": 1.9, "far": 7.0, "up": 1.9, "rise": 0.35, "yaw": 72.0, "turn": 62.0, "swing": 40.0, "lift": 26.0, "roll": 16.0, "lean": -46.0, "sp": 26.0, "sy": -6.0})


## 2 叩きつけ(面)。斜め上へ大きく担ぎ上げ、平たい側で上から横へ叩き潰し、床を削って反対側まで引きずる
func _a_slab() -> void:
    _pull(0.0)
    _key(0.40, -5.8, 4.2, 4.8, -105.9, 102.1, -8.6, 15.6, -22.8)
    _key(0.98, -7.2, 5.9, 5.4, -96.0, 148.0, -26.0, -8.0, -34.0)
    _key(1.20, -7.6, 6.4, 5.6, -100.0, 158.0, -30.0, -14.0, -42.0)
    _key(1.56, -0.4, 2.9, 3.9, -4.0, 62.0, 18.0, 30.0, 10.0)
    _key(1.78, 3.2, 2.6, 4.2, 40.0, 63.0, 26.0, 36.0, 28.0)
    _key(2.02, 5.6, 2.55, 4.9, 64.0, 62.0, 24.0, 38.0, 34.0)
    _hit(1.56, "face", 96.0, "pass", 0.08, 0.16)
    _at(1.56, func() -> void:
        _press_mark()
        fx.grind(1.0))
    _at(2.60, func() -> void: fx.grind(0.0))
    # 床を引きずる主翼がブレーキになり、体が主翼の上へのしかかるように重く落ちる。減速の終わりに、主翼が床から剥がれて次の引きへ浮く
    _sail(2.02, 1.20, {"slip": 0.52, "crawl": 2.6, "far": 6.4, "up": 2.0, "rise": 0.8, "yaw": 120.0, "turn": 88.0, "swing": 44.0, "lift": 62.0, "drop": 2.6, "wheel": 3.4, "roll": 22.0, "lean": -70.0, "sp": 26.0, "sy": -26.0, "spin": 1.10})


## 3 縦割り。画面の上まで引き上げ、主翼を真上へ伸ばし、縦の大きな弧で振り下ろして、床をくぐって背中の上まで抜ける
func _a_axe() -> void:
    _pull(0.0)
    _key(0.36, -4.2, 4.4, 5.0, -65.0, 103.2, -11.5, 15.8, -3.8)
    _key(1.00, -3.8, 7.2, 5.6, -34.0, 190.0, -14.0, -14.0, -10.0)
    _key(1.20, -3.4, 7.7, 5.8, -28.0, 206.0, -14.0, -22.0, -12.0)
    _key(1.56, -0.2, 3.7, 3.5, 0.0, 54.0, 4.0, 28.0)
    _key(1.74, 2.2, 3.3, 3.8, 24.0, -46.0, 12.0, 20.0, 8.0)
    _key(1.98, 5.0, 3.9, 4.0, 46.0, -112.0, 16.0, -6.0, 18.0)          # 床をくぐった主翼が、背中の上まで抜ける
    _hit(1.56, "line", 104.0, "press", 0.10, 0.07)
    _at(1.56, func() -> void:
        fx.slam(_actor.tip_point() * Vector3(1, 0, 1), 1.0)
        jolts.append([_actor.tip_point() * Vector3(1, 0, 1), 1.0]))
    # 沈んだ反動で浮き上がり、背中の主翼が振り子のように落ちて戻る間に、ゆっくり降りてくる
    _sail(1.98, 1.15, {"slip": 0.55, "crawl": 1.8, "far": 6.4, "up": 2.8, "fall": 2.5, "bob": 0.60, "yaw": 52.0, "turn": 20.0, "swing": 74.0, "drop": 2.1, "sway": 0.80, "roll": 38.0, "sp": 26.0, "sy": 10.0})


## 4 蛇行斬り。左右へ大きく切り返し、その1回ずつが斬撃になる。高さは、中、下、上
func _a_snake() -> void:
    _pull(0.0)
    _key(0.36, -6.2, 3.7, 4.8, -121.0, 86.0, -18.6, 28.2, -31.1)
    _key(0.80, -7.8, 4.4, 5.4, -116.0, 112.0, -36.0, 22.0, -46.0)
    _key(1.12, 0.0, 2.6, 4.0, 0.0, 82.0, 26.0, 6.0, 12.0)
    _pull(1.24)
    _key(1.48, 5.8, 4.8, 4.8, 112.0, 128.0, 38.0, 6.0, 44.0)
    _key(1.80, 0.0, 2.3, 3.8, 0.0, 68.0, -26.0, 20.0, -10.0)
    _pull(1.92)
    _key(2.16, -6.0, 2.6, 4.8, -116.0, 64.0, -36.0, 30.0, -44.0)
    _key(2.50, 0.0, 2.6, 3.8, 0.0, 80.0, 28.0, 8.0, 14.0)
    _key(2.70, 3.9, 3.7, 4.2, 48.0, 106.0, 40.0, 2.0, 42.0)
    _key(2.92, 6.9, 4.3, 5.4, 78.0, 118.0, 46.0, 0.0, 50.0)
    for t: float in [1.12, 1.80, 2.50]:
        _hit(t, "line", 48.0, "pass", 0.09, 0.09)
    # 最後の切り返しの勢いで外へ膨らみ、深く倒したまま大きな弧で曲がってくる
    _sail(2.92, 1.25, {"slip": 0.66, "crawl": 2.4, "far": 6.9, "up": 2.1, "rise": 0.3, "yaw": 74.0, "turn": 56.0, "swing": 46.0, "lift": 18.0, "roll": 6.0, "lean": -44.0, "sp": 22.0, "sy": -10.0})


## 5 近距離斬り。短く引いて、飛び込みながら2回。軌道は短く、速い
func _a_quick() -> void:
    _pull(0.0)
    _key(0.38, -2.9, 3.0, 4.5, -62.0, 81.7, -5.8, 18.7, -17.3)
    _key(0.72, 0.3, 2.7, 3.7, 0.0, 78.0, 14.0, 10.0, 10.0)
    _key(0.92, 2.8, 2.9, 4.0, 82.0, 84.0, 18.0, 12.0, 36.0)
    _pull(0.86)
    _key(1.18, -0.4, 2.5, 3.6, 0.0, 74.0, -14.0, 14.0, -8.0)
    _key(1.38, -3.4, 2.9, 4.1, -58.0, 86.0, -20.0, 10.0, -36.0)
    _hit(0.72, "line", 40.0, "cut", 0.08, 0.06)
    _hit(1.18, "line", 40.0, "cut", 0.08, 0.06)
    # 2回目の勢いで短く流れ、すぐ次へ
    _sail(1.38, 0.80, {"slip": 0.40, "crawl": 2.4, "far": 6.0, "up": 2.4, "yaw": -92.0, "turn": -16.0, "swing": 60.0, "roll": 10.0, "sp": 20.0, "sy": 6.0, "spin": 0.22})


## 平たい側が床を打った時の見た目だけ(当たりは _blade が持つ)
func _press_mark() -> void:
    var a := _flat(_actor.hip_point())
    var b := _flat(_actor.tip_point())
    fx.press((a + b) * 0.5, (b - a).normalized())
    jolts.append([(a + b) * 0.5, 1.2])


func _play(dt: float) -> void:
    chase.drop()
    _tick = dt
    super._play(dt)
    _twist_blade(dt)


## 打つ間、主翼の縁か平たい側を、本当に進んでいる向きへ合わせる
var _mid_was := Vector3.INF
var cut_angle := 0.0               # 縁と進む向きのずれ(0で縁、90で平たい側)

func _twist_blade(dt: float) -> void:
    var mid := _actor.tip_point().lerp(_actor.hip_point(), 0.3)
    if _mid_was.is_finite() and dt > 0.0 and _blade.has("cut"):
        var b := _actor.wing_basis(true)
        var go := (mid - _mid_was) / dt
        go -= b.y * go.dot(b.y)
        if go.length() > 6.0:
            var need := rad_to_deg(atan2(go.dot(b.x), go.dot(b.z))) + (90.0 if _blade.cut == "face" else 0.0)
            var gap := wrapf(need - float(_val.lt), -90.0, 90.0)
            _tween.erase("lt")
            _val.lt = float(_val.lt) + gap * (1.0 - exp(-dt * 45.0))
            var now := _actor.wing_basis()
            cut_angle = rad_to_deg(acos(clampf(absf(go.normalized().dot(now.z)), 0.0, 1.0)))
    _mid_was = mid
