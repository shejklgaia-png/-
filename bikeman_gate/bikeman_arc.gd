extends "res://bikeman_gate/bikeman_moves.gd"
## 1つの技が、引きから振り抜きまで、画面いっぱいの1本の大きな軌道になる戦い方。
## 技は、形の表(key)の列で書く。体の場所と主翼の向きを同じ曲線でつなぐので、体の移動と振りが1つの動きになる。
## 引き(遠く、横、上へ) → 加速 → 一番速く伸び切った所で相手の場所を通る → 反対側まで振り抜いて止まる → その形から次の引きへ。
## 攻撃につながらない移動は作らない。当てられるのは、止まった所と、近距離の技の前後。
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
var stage := "止まる"              # 引き / 当たり / 振り抜き / 止まる
var lap := 0                       # 技の中の、何本目の軌道か
var _front := Vector3.BACK
var _mark := Vector3.ZERO          # 軌道の中心。打つ直前までは相手を追う
var _keys: Array = []
var _hits: Array = []              # 当たる時刻
var _flow := 1.0                   # 振り抜く向き(+1 は _flank の方)
var _rise := 0.0                   # 画面の引きに使う高さ
var _clock := 0.0
var _ending := 0.0                 # 振り抜いて止まる時刻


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
    _rest_for(1.0)


func _think(dt: float, _stunned: bool) -> void:
    _wait -= dt
    _want = Vector3.ZERO
    stage = "止まる"
    if _wait > 0.0 or not automatic:
        return
    _begin_arc(script_runs.pop_front() if not script_runs.is_empty() else _rng.randi_range(1, 5))


func _flank() -> Vector3:
    return Vector3.UP.cross(_front)


func _begin_arc(n: int) -> void:
    _clear_act()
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
    if i == 0 or i == _keys.size() - 1:
        return 0.0
    var h0 := float(_keys[i][0]) - float(_keys[i - 1][0])
    var h1 := float(_keys[i + 1][0]) - float(_keys[i][0])
    var d0 := (float(_keys[i][c]) - float(_keys[i - 1][c])) / h0
    var d1 := (float(_keys[i + 1][c]) - float(_keys[i][c])) / h1
    if d0 * d1 <= 0.0:
        return 0.0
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
        _mark += (_player - _mark).limit_length(16.0 * dt)
    var k := _at_key(clip_time)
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
    _val.roll = float(k[6]) * _flow
    _val.sp = float(k[7])
    _val.sy = float(k[8]) * _flow
    for key: String in ["yaw", "y", "lp", "pitch", "roll", "sp", "sy", "tw"]:
        _tween.erase(key)
    _val.tw = 0.0
    var tall := float(k[2]) + 2.2 + maxf(0.0, -cos(deg_to_rad(float(k[5])))) * 1.6 - 7.9
    _rise = lerpf(_rise, clampf(tall, -1.6, 1.3), 1.0 - exp(-dt * 5.0))
    if stage in ["当たり", "振り抜き"] or next - clip_time < 0.34:
        fx.sweep(_actor.tip_point(), _actor.hip_point(), id == SLAB)
    if stage != "止まる" and _actor.tip_point().y < 0.35 and vel.length() > 4.0:
        fx.drag(_actor.tip_point() * Vector3(1, 0, 1), dt)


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


## 振り抜いた形で止まる。次の技は、この形から引き始める
func _freeze(t: float, time: float) -> void:
    _at(t, func() -> void: stage = "止まる")
    _stop_at(t, time)
    _length = t + time


# --- 技 -----------------------------------------------------------------

## 1 大薙ぎ(線)。横の奥まで体ごと引き、主翼を水平に伸ばしたまま、画面の端から端まで薙ぎ抜く
func _a_wide() -> void:
    _pull(0.0)
    _key(0.38, -6.0, 3.2, 6.6, -62.0, 24.0, 4.0, 36.0, -16.0)          # 一度沈めて、主翼を床すれすれから後ろへ引き上げる
    _key(0.80, -8.2, 5.5, 8.6, -128.0, 130.0, -38.0, 24.0, -50.0)
    _key(0.98, -8.8, 5.9, 8.8, -138.0, 140.0, -42.0, 28.0, -58.0)
    _key(1.32, 0.0, 2.5, 3.9, 0.0, 80.0, 24.0, 2.0, 20.0)
    _key(1.62, 4.9, 4.3, 4.9, 112.0, 118.0, 36.0, 8.0, 48.0)
    _key(1.84, 5.6, 4.9, 5.6, 132.0, 132.0, 32.0, 12.0, 54.0)
    _hit(1.32, "line", 64.0)
    _freeze(1.84, 0.8)


## 2 叩きつけ(面)。斜め上の奥へ大きく担ぎ上げ、平たい側で上から横へ叩き潰し、床を削って反対側まで引きずる
func _a_slab() -> void:
    _pull(0.0)
    _key(0.38, -5.4, 3.0, 6.2, -46.0, 30.0, 6.0, 38.0, -10.0)
    _key(0.96, -6.8, 6.1, 8.0, -92.0, 150.0, -24.0, -10.0, -34.0)
    _key(1.14, -7.3, 6.5, 8.2, -102.0, 158.0, -28.0, -14.0, -42.0)
    _key(1.50, -0.4, 2.9, 3.9, -4.0, 62.0, 18.0, 28.0, 10.0)
    _key(1.84, 4.6, 2.6, 4.6, 84.0, 64.0, 26.0, 34.0, 34.0)
    _key(2.04, 5.1, 2.6, 5.0, 94.0, 64.0, 24.0, 38.0, 38.0)
    _hit(1.50, "face", 96.0, "pass", 0.08, 0.16)
    _at(1.50, func() -> void:
        _press_mark()
        fx.grind(1.0))
    _at(1.95, func() -> void: fx.grind(0.0))
    _freeze(2.04, 1.2)


## 3 縦割り。画面の上まで引き上げ、主翼を真上へ伸ばし、縦の大きな弧で振り下ろして、床をえぐって横へ抜ける
func _a_axe() -> void:
    _pull(0.0)
    _key(0.34, -5.0, 2.5, 7.6, -40.0, 20.0, -14.0, 34.0)
    _key(0.96, -3.6, 7.4, 7.0, -24.0, 196.0, -14.0, -16.0, -10.0)
    _key(1.14, -3.3, 7.8, 7.0, -22.0, 206.0, -14.0, -22.0, -12.0)
    _key(1.50, -0.2, 3.7, 3.5, 0.0, 54.0, 4.0, 28.0)
    _key(1.68, 1.9, 3.6, 4.0, 24.0, -46.0, 12.0, 20.0, 8.0)
    _key(1.92, 4.3, 3.3, 5.0, 46.0, -116.0, 16.0, -8.0, 18.0)          # 床をくぐった主翼が、背中の上まで抜ける
    _key(2.10, 4.8, 3.4, 5.3, 52.0, -128.0, 14.0, -12.0, 22.0)
    _hit(1.50, "line", 104.0, "press", 0.10, 0.07)
    _at(1.50, func() -> void:
        fx.slam(_actor.tip_point() * Vector3(1, 0, 1), 1.0)
        jolts.append([_actor.tip_point() * Vector3(1, 0, 1), 1.0]))
    _freeze(2.10, 1.25)


## 4 蛇行斬り。左右へ大きく切り返し、その1回ずつが斬撃になる。高さは、中、下、上
func _a_snake() -> void:
    _pull(0.0)
    _key(0.32, -5.8, 3.2, 6.4, -60.0, 28.0, 4.0, 34.0, -14.0)
    _key(0.68, -7.6, 4.0, 8.4, -116.0, 104.0, -36.0, 22.0, -44.0)
    _key(0.99, 0.0, 2.6, 4.0, 0.0, 82.0, 26.0, 6.0, 12.0)
    _pull(1.08)
    _key(1.32, 5.8, 5.0, 6.0, 112.0, 130.0, 38.0, 6.0, 44.0)
    _key(1.64, 0.0, 2.3, 3.8, 0.0, 68.0, -26.0, 20.0, -10.0)
    _pull(1.76)
    _key(2.00, -6.0, 2.5, 6.0, -116.0, 62.0, -36.0, 30.0, -44.0)
    _key(2.34, 0.0, 2.6, 3.8, 0.0, 80.0, 28.0, 8.0, 14.0)
    _key(2.64, 4.8, 4.8, 4.8, 104.0, 128.0, 36.0, -4.0, 46.0)
    _key(2.84, 5.3, 5.2, 5.2, 118.0, 138.0, 32.0, -8.0, 52.0)
    for t: float in [0.99, 1.64, 2.34]:
        _hit(t, "line", 48.0, "pass", 0.09, 0.09)
    _freeze(2.84, 1.0)


## 5 近距離斬り。短く引いて、飛び込みながら2回。軌道は短く、速い
func _a_quick() -> void:
    _pull(0.0)
    _key(0.30, -4.4, 3.1, 6.6, -84.0, 74.0, -18.0, 24.0, -34.0)
    _key(0.52, 0.3, 2.7, 3.7, 0.0, 78.0, 14.0, 10.0, 10.0)
    _key(0.72, 2.8, 2.9, 4.2, 82.0, 84.0, 18.0, 12.0, 36.0)
    _pull(0.66)
    _key(0.94, -0.4, 2.5, 3.6, 0.0, 74.0, -14.0, 14.0, -8.0)
    _key(1.16, -3.2, 3.3, 4.4, -84.0, 92.0, -18.0, 10.0, -38.0)
    _hit(0.52, "line", 40.0, "cut", 0.08, 0.06)
    _hit(0.94, "line", 40.0, "cut", 0.08, 0.06)
    _freeze(1.16, 0.6)


## 平たい側が床を打った時の見た目だけ(当たりは _blade が持つ)
func _press_mark() -> void:
    var a := _flat(_actor.hip_point())
    var b := _flat(_actor.tip_point())
    fx.press((a + b) * 0.5, (b - a).normalized())
    jolts.append([(a + b) * 0.5, 1.2])


func _play(dt: float) -> void:
    chase.drop()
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


func interrupt() -> void:
    pass
