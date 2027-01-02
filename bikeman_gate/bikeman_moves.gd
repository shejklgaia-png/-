extends RefCounted
## バイシクルスター戦の時計と技。共通の戦闘の物理コマからだけ進める。
## 流れ: 先に主翼(真下の長い1本)を壊す。壊れると低く落ち、太い基部に届く。基部を壊すと撃破。
## 個性: ①主翼で床まで突き刺すと、抜けるまで動けない ②主翼の耐久が半分で床に星を描く。線は真ん中を通らず、最後に真ん中へ刺す
##       ③主翼が無くなると、床についた腕を軸にして、重い基部をハンマーのように振る
## 姿勢の値の意味は bikeman_actor.gd の REST。
const Actor = preload("res://bikeman_gate/bikeman_actor.gd")
const Fx = preload("res://bikeman_gate/bikeman_fx.gd")
const Tuning = preload("res://bikeman_gate/bikeman_tuning.gd")
const Body = preload("res://bikeman_gate/bikeman_body.gd")
const Chase = preload("res://scripts/sera_shield_chase.gd")
const NAMES := Tuning.MOVES
const COUNT := 15
const WING := [1, 2, 3, 4, 5, 6, 7, 8, 9]      # 主翼がある間の技
const BASE := [10, 11, 12, 13, 14, 15]           # 主翼が無くなった後の技
const SLAM := 1.70                 # 縦振りの、始まりから当たりまで
const GRIP := 0.62                 # 両手をつく時の、真ん中から片手まで
const STAR := 9
const SIDES := {"L": 1.0, "R": -1.0}
const LINK := 0.30
const SERA := 0.29
const KEEP := Vector2(4.2, 6.6)    # 待つ間の間合い(機体の中心から)
const REST := Actor.REST
const STAR_WIDE := 6.4             # 星の先から中心まで
const DASH := 0.66                 # 星の線1本の秒
const PIVOT := 0.36                # 星の先で向きを変える秒
const LANCE_LEAD := 0.86           # 槍突きの、始まりから当たりまで

var id := 0
var phase := "stopped"             # stopped / entry / idle / attack / hurt / fall / leave
var clip := "待機"
var clip_time := 0.0
var wing := 1.0                    # 主翼の耐久の残り(割合)
var base := 1.0                    # 基部の耐久の残り
var low := false                   # 主翼が無くなって、低い所で戦っている
var furious := false
var frozen := false                # 技デバッグで止めている
var again := 0                     # 技デバッグで、くり返す技
var automatic := true
var slack := 0.0                   # 隙の残り秒
var solid := true
var alerts: Array[Dictionary] = []
var hits: Array[Dictionary] = []
var jolts: Array[Array] = []
var leaps := 0
var chart := {}
var fx: Fx
var chase := Chase.new()
var side_wish := 0.0               # 撮影と技デバッグで、左右を決める

var _root: Node3D
var _actor: Actor
var _rng := RandomNumberGenerator.new()
var _val := REST.duplicate()
var _tween := {}
var _rate := {}
var _val_was := {}
var _events: Array = []
var _next_event := 0
var _strikes: Array[Dictionary] = []
var _length := 0.0
var _brew := Vector2.ZERO          # 溜めの始まりと終わり。ここを少し引き延ばして、毎回同じ長さにしない
var _brew_rate := 1.0
var _track := {}
var _slide := {}
var _chasing := {}                 # 相手へ寄り続ける動き {speed, until}
var _blade := {}
var _blade_last: Array = []
var _stuck := false
var _pin := Vector3.ZERO
var _hold := 0.0
var _hold_goal := 0.0
var _hold_rate := 20.0
var _scarring := false
var _velocity := Vector3.ZERO
var _speed := Vector3.ZERO
var _last_at := Vector3.ZERO
var _push := Vector3.ZERO
var _sway := {"leg": [Vector2.ZERO, Vector2.ZERO], "top": [Vector2.ZERO, Vector2.ZERO], "hull": [Vector2.ZERO, Vector2.ZERO]}
var _sway_share := 1.0
var _home := REST.duplicate()      # 何もしていない時の値。主翼が無くなると低くなる
var _windup := 0.0                 # 溜めが終わる時刻
var _opened := INF                 # 隙に入った時刻
var _halt := Vector2(INF, INF)     # 終わりの停止の、始まりと終わり
var _still := 0.0                  # 1 で、揺れも待機の動きも止める
var _firm := 0.0                   # 1 で、しなりを止める。打つ間は、ねらった所へまっすぐ当てる
var _square := 0.0                 # 1 で、待機の形で斜めになっている車体を正面へ向ける(主翼の技の間)
var _arc := {}                     # 基部が回る道。いつ相手の所を通るかを読むのに使う
var _swing_was := Vector2.ZERO
var _drag := Vector2.ZERO
var _yaw_rate := 0.0
var _carried := false
var _want := Vector3.ZERO
var _turn := 0.0
var _orbit := 1.0
var _orbit_swap := 0.0
var _stride := 0.0
var _wait := 0.0
var _hug := 0.0
var _astern := 0.0
var _far := 0.0
var _recent: Array[int] = []
var _forced := 0
var _player := Vector3.ZERO
var _player_last := Vector3.INF
var _run := Vector3.ZERO
var _spot := Vector3.ZERO
var _way := Vector3.BACK
var _side := 1.0
var _seq := 0
var _since_star := 0.0
var _starred := false
var _star := {}
var _look := Vector2.ZERO
var _tip_was := Vector3.ZERO
var _hull := Vector3.ZERO           # 車体の中心(世界)
var _follow := 3.0
var _axle := ""                     # 軸にしている手。手のひらの真ん中で、床の上を回る
var _over := false                 # 決着した(試行の道具が見る)


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    fx = Fx.new()
    fx.name = "BikemanFx"
    world.add_child(fx)
    _rng.randomize()


func seed_with(n: int) -> void:
    _rng.seed = n
    fx.seed_with(n)


static func name_of(n: int) -> String:
    return NAMES.get(n, "")


func title() -> String:
    return ("追撃 " if chase.live else "") + clip if phase == "attack" else ("降下" if phase == "entry" else "")


func arriving() -> bool:
    return phase == "entry" or phase == "stopped"


func height() -> float:
    return _hull.y


func stop() -> void:
    phase = "stopped"
    if fx != null:
        fx.quiet()


# --- 場所 ---------------------------------------------------------------

static func _flat(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)


func ground() -> Transform3D:
    return Transform3D(Basis(Vector3.UP, _root.rotation.y), _flat(_root.global_position))


func hub() -> Vector3:
    return ground().origin


func _gap(p: Vector3) -> float:
    return maxf(0.0, _flat(p - hub()).length() - Body.REACH)


## 機体の前から見た相手の角度(度)。左が+
func _bearing(p: Vector3) -> float:
    var off := ground().affine_inverse() * _flat(p)
    return rad_to_deg(atan2(off.x, off.z))


func _ahead() -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)


func _to_player() -> Vector3:
    var off := _flat(_player - _root.global_position)
    return off.normalized() if off.length() > 0.05 else _ahead()


# --- 値と列 -------------------------------------------------------------

func _to(key: String, goal: float, dur: float, ease := "io") -> void:
    _tween[key] = [_val[key], goal, 0.0, maxf(dur, 0.001), ease, float(_rate.get(key, 0.0))]


func _pose(goals: Dictionary, dur: float, ease := "io") -> void:
    for key: String in goals:
        _to(key, goals[key], dur, ease)


## 両腕を同じ形に。a 横へ上げる f 前へ回す e ひじ k ひじの向き
func _arms(w: float, a: float, f: float, e: float, k: float, dur: float, ease := "io", g := 0.0) -> void:
    for s: String in SIDES:
        _arm(s, w, a, f, e, k, dur, ease, 0.0, 0.0, g)


func _arm(s: String, w: float, a: float, f: float, e: float, k: float, dur: float, ease := "io", h := 0.0, t := 0.0, g := 0.0) -> void:
    _pose({"w" + s: w, "a" + s: a, "f" + s: f, "e" + s: e, "k" + s: k, "h" + s: h, "t" + s: t, "g" + s: g}, dur, ease)


static func _curve(u: float, ease: String) -> float:
    match ease:
        "in": return u * u * u * (4.0 - 3.0 * u)
        "out": return 1.0 - pow(1.0 - u, 3.0) * (1.0 + 3.0 * u)
        "fall": return pow(u, 2.4)
        "back":
            var v := u * u * (2.0 - u) - 1.0
            return 1.0 + v * v * (2.4 * v + 1.4)
        "swing":                                          # ゆっくり動き出し、真ん中で一番速く、長く流れる
            var g := 1.0 - pow(1.0 - u, 1.25)
            return g * g * g * (g * (6.0 * g - 15.0) + 10.0)
        "sink":                                           # ゆっくり深く沈み続ける。終わりでも止まらず、次へつながる
            return 0.5 * (1.0 - pow(1.0 - u, 2.4)) + 0.5 * u
        "heave":                                          # 重い物を持ち上げる。止まらずに、後ほど速い
            return 0.22 * u + 0.78 * pow(u, 2.6) * (2.6 - 1.6 * u)
        "swell":                                          # 止まらずに速くなり、やわらかく収まる
            return 0.24 * u + 0.76 * u * u * (3.0 - 2.0 * u)
        "snap":                                           # 一気に振り抜き、わずかに行き過ぎて、ぴたりと止まる
            return pow(u / 0.86, 2.1) * 1.016 if u < 0.86 else 1.0 + 0.016 * (1.0 - smoothstep(0.86, 1.0, u))
        "lin":
            var e := 0.16
            if u < e: return u * u / (2.0 * e * (1.0 - e))
            if u > 1.0 - e: return 1.0 - (1.0 - u) * (1.0 - u) / (2.0 * e * (1.0 - e))
            return (u - e * 0.5) / (1.0 - e)
    return u * u * (3.0 - 2.0 * u)


static func _carry(speed: float, t: float, dur: float) -> float:
    var d := minf(dur, 0.35)
    return speed * t * pow(1.0 - t / d, 2.0) if t < d else 0.0


func _at(t: float, what: Callable) -> void:
    _events.append([t, what])


func _will(t: float, until: float, kind: String, more := {}) -> void:
    var s := {"t": t, "until": until, "kind": kind, "n": _strikes.size()}
    s.merge(more)
    _strikes.append(s)


func _clear_act() -> void:
    _events = []
    _strikes = []
    _next_event = 0
    _brew = Vector2.ZERO
    _brew_rate = 1.0
    _track = {}
    _slide = {}
    _chasing = {}
    _blade = {}
    _star = {}
    _want = Vector3.ZERO
    slack = 0.0
    _opened = INF
    _axle = ""
    _halt = Vector2(INF, INF)
    _arc = {}
    solid = true
    _stuck = false
    _let_go(0.35)
    _scarring = false
    fx.scar_end()
    fx.grind(0.0)
    chase.live = false


func _begin(n: int) -> void:
    _clear_act()
    id = n
    phase = "attack"
    clip = name_of(n)
    clip_time = 0.0
    _seq += 1
    chart[clip] = int(chart.get(clip, 0)) + 1
    _side = side_wish if side_wish != 0.0 else (1.0 if _rng.randf() < 0.5 else -1.0)
    call(["", "_m_stab", "_m_lance", "_m_sweep", "_m_top", "_m_heel", "_m_flip", "_m_comet", "_m_claws", "_m_star",
        "_m_swing", "_m_slam", "_m_both", "_m_chain", "_m_drop", "_m_ram"][n])
    _sort()
    _windup = maxf(0.05, float(_strikes[0].t) - 0.28) if not _strikes.is_empty() else 0.0
    _opened = INF
    if _brew.y > 0.0 and _rng.randf() < 0.6:
        var long := _brew.y - _brew.x
        _brew_rate = long / (long + Tuning.feint * _rng.randf())


func _sort() -> void:
    _events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _finish() -> void:
    _recent.push_front(id)
    if _recent.size() > 3:
        _recent.pop_back()
    _rest_for(0.8)


func _rest_for(time: float) -> void:
    _clear_act()
    phase = "idle"
    clip = "待機"
    id = 0
    _turn = deg_to_rad(_yaw_rate)
    _carried = true
    _wait = time * Tuning.rest * (Tuning.fury_rest if furious else 1.0) * _rng.randf_range(0.85, 1.25)
    _unwind()
    _settle(0.75)


func _settle(dur: float) -> void:
    _home = REST.duplicate()
    if low:
        _home.y = Tuning.low - Actor.HEIGHT
        _home.ls = 38.0
        _home.sp = 8.0
    for key: String in REST:
        if absf(float(_val[key]) - float(_home[key])) > 0.001 or _tween.has(key):
            _to(key, _home[key], dur)


## 何周も回した値を、同じ見た目の -180〜180 度へ戻し、体の向きは機体の向きへ移す
func _unwind() -> void:
    _root.rotation.y = wrapf(_root.rotation.y + deg_to_rad(float(_val.yaw)), -PI, PI)
    _val.yaw = 0.0
    _tween.erase("yaw")
    for key: String in ["pitch", "roll", "turn"]:
        var was := float(_val[key])
        _val[key] = wrapf(was, -180.0, 180.0)
        if _tween.has(key):
            for i in 2:
                _tween[key][i] += float(_val[key]) - was


func _face(rate: float, until: float, lead := 0.0) -> void:
    _track = {"rate": rate, "until": until, "lead": lead}


func _open(time: float) -> void:
    slack = time
    _opened = clip_time


## 技の時計の進み方。溜め、振り、隙のそれぞれに、調整の倍率を掛ける
func _warp(t: float) -> float:
    if id == 0:
        return 1.0
    if t >= _halt.x and t < _halt.y:
        return 1.0 / maxf(0.05, Tuning.move("gap", id) * Tuning.move("stop", id) * Tuning.stop)
    if t >= _opened:
        return 1.0 / maxf(0.05, Tuning.move("gap", id))
    var rate := Tuning.move("pace", id)
    if t < _windup:
        rate /= maxf(0.05, Tuning.move("wind", id))
        if _brew_rate < 1.0 and t > _brew.x and t < _brew.y:
            rate *= _brew_rate
    return rate


## その時刻までの、技の時計でない本当の秒
func _until(t: float) -> float:
    if t <= clip_time:
        return t - clip_time
    var left := 0.0
    var at := clip_time
    while at < t:
        var d := minf(1.0 / 60.0, t - at)
        left += d / _warp(at)
        at += d
    return left


## 攻撃の終わりの決め。t で伸び切った形のまま ぴたりと止まり、time 秒動かない。この間が反撃の時
func _stop_at(t: float, time: float) -> void:
    _at(t, func() -> void:
        _halt = Vector2(t, t + time)
        _open(time + 0.3)
        _rate.clear()
        _blade = {}
        _slide = {}
        _chasing = {}
        _track = {}
        _velocity = Vector3.ZERO)


## 両手を縁に戻す。上体がひねれても、手は縁に残る(bikeman_actor.gd の _grip_rim)
func _rim(dur: float) -> void:
    _arms(0.0, 40.0, 0.0, 30.0, 0.0, dur)


## 相手のまわりを deg 度だけ回り込み、間合いを far にする
func _orbit_to(deg: float, far: float, dur: float) -> void:
    var out := _flat(_root.global_position - _player)
    var room := out.length()
    out = out.normalized().rotated(Vector3.UP, deg_to_rad(deg))
    _glide(_flat(_player) + out * clampf(far, room - 2.4, room + 2.4), dur, "sink")


func _scar_from(t: float) -> void:
    _at(t, func() -> void:
        fx.scar_end()
        _scarring = true)


func _reach() -> float:
    return Tuning.move("reach", id)


func _glide(to: Vector3, dur: float, ease := "io") -> void:
    _slide = {"from": _flat(_root.global_position), "to": _flat(to), "age": 0.0, "dur": maxf(dur, 0.01), "ease": ease, "speed": _speed}


func _back_off(room: float, dur: float) -> void:
    var gap := _gap(_player)
    if gap < room:
        _glide(_root.global_position - _to_player() * (room - gap), dur, "io")


# --- 床に刺さる ---------------------------------------------------------

func _grip() -> void:
    _pin = _actor.tip_point()
    _hold = 1.0
    _hold_goal = 1.0


func _let_go(time: float) -> void:
    _hold_goal = 0.0
    _hold_rate = 1.0 / maxf(time, 0.01)


## 主翼が床へ刺さったまま止まる。揺れもあわてもせず、伸び切った形で time 秒。終わりに1度だけ深く沈み、静かに抜く
func _stick(t0: float, time: float) -> void:
    _stop_at(t0, time - 0.55)
    _at(t0, func() -> void:
        _grip()
        _stuck = true
        _tug(5.0, 0.0, 0.10, "out")
        _rim(0.16))
    _at(t0 + time - 0.55, func() -> void: _tug(15.0, 0.0, 0.52, "swell"))
    _at(t0 + time, func() -> void: _pluck())


## 刺さった脚はそのままに、体だけを傾ける
func _tug(pitch: float, roll: float, dur: float, ease := "io") -> void:
    var lean := float(_val.lp) - float(_val.pitch)
    var side := float(_val.lr) + float(_val.roll)
    _pose({"pitch": pitch + float(_star.get("lean", 0.0)), "roll": roll}, dur, ease)
    _pose({"lp": lean + pitch + float(_star.get("lean", 0.0)), "lr": side - roll}, dur, ease)


func _pluck() -> void:
    _stuck = false
    fx.pluck(_flat(_actor.tip_point()), -_ahead())
    _let_go(0.24)
    _pose({"tw": 0.0, "dig": 0.0, "y": 0.35, "pitch": -5.0, "roll": 0.0, "lp": -26.0, "lr": 0.0, "sp": 0.0, "sy": 0.0, "sr": 0.0, "ls": 0.0}, 0.55, "out")


# --- 技 -----------------------------------------------------------------
# どの技も、先に「何で当てるか / 伸び切った形 / 可動の限界」を書く。

## 1 突き下ろし。何で: 主脚の先で、真上から床まで刺す / 伸び切り: 車体から脚の先まで縦に一直線、両手は縁を押さえ込む / 限界: 脚は後ろへ70度(車体の底に当たる手前)
## 決め: 刺さったまま、縦一直線で止まる
func _m_stab() -> void:
    leaps += 1
    _length = 1.66 + 2.35 + 0.45
    _face(170.0, 1.3)
    _rim(0.2)
    # 脚をたたみながら深く沈み、その反動で高く上がる。上がりながら1回まわる
    _pose({"y": -1.25, "pitch": 12.0, "lw": 1.0, "lp": -46.0, "sp": 14.0, "sy": -22.0 * _side}, 0.42, "swell")
    _at(0.40, func() -> void:
        solid = false
        fx.touch(hub(), 0.8)
        fx.swish(0.8)
        _to("y", 3.1, 0.72, "out")
        _to("yaw", 360.0 * _side, 0.98, "swell")
        _pose({"pitch": 4.0, "lp": -62.0, "sp": -4.0, "ls": 14.0, "sy": 16.0 * _side}, 0.6, "swell")
        _chasing = {"speed": 6.6 * _reach(), "until": 1.32})
    _at(1.10, func() -> void: _pose({"y": 3.35, "lp": -72.0, "pitch": 10.0, "sy": 0.0, "sp": 12.0}, 0.34, "sink"))
    _at(1.32, func() -> void:
        _spot = _flat(_root.global_position) + _speed.limit_length(6.0) * 0.08 - _ahead() * 0.5
        _glide(_spot, 0.22))
    _at(1.46, func() -> void:
        fx.swish(1.3)
        _unwind()
        _pose({"lp": -18.0, "pitch": 0.0, "roll": 0.0, "ls": -16.0, "dig": 1.0}, 0.14, "in")
        _to("y", -0.14, 0.20, "fall")
        _to("sp", 20.0, 0.18)
        _blade = {"kind": "drop", "until": 1.67, "damage": 92.0})
    _at(1.66, func() -> void: _pierce(1.55, 92.0))
    _stick(1.665, 2.35)
    _at(3.0, func() -> void: solid = true)
    _brew = Vector2(0.5, 1.3)
    _will(1.62, 1.70, "drop")


## 床に刺さった瞬間。割れて跳ねる床が届く所まで当たる
func _pierce(reach: float, damage: float) -> void:
    reach *= _reach()
    var tip := _flat(_actor.tip_point())
    fx.stab(tip, reach)
    jolts.append([tip, 0.85])
    var off := _flat(_player - tip)
    if not _blade.has("spent") and off.length() <= reach + SERA:
        _hurt(damage, off if off.length() > 0.1 else _ahead(), true)
    _blade = {}


## 2 槍突き。何で: 主脚の先で、胸の高さをまっすぐ突く / 伸び切り: 車体を反らし、脚が前へ伸び切る / 限界: 脚は車体から前へ40度、残りは車体の反りで出す
## 決め: 突き切った形のまま止まる。上体は起こし、両手は縁
func _m_lance() -> void:
    _length = 2.75
    _face(190.0, 0.68)
    _rim(0.2)
    # 滑るように下がりながら、脚を後ろへ深く引く
    var room := clampf(5.6 - _flat(_player - _root.global_position).length(), 0.0, 2.6)
    _glide(_root.global_position - _to_player() * room + Vector3.UP.cross(_to_player()) * 0.9 * _side, 0.76, "sink")
    _to("tw", 1.0, 0.3)
    _pose({"tip": 0.14, "pitch": 20.0, "lw": 1.0, "lp": -52.0, "sp": 10.0, "sy": -20.0 * _side, "yaw": 20.0 * _side, "roll": -11.0 * _side}, 0.76, "sink")
    _lance_hit(0.74)
    var late := 0.94
    if furious and not chase.live:
        # 引き戻して、もう一度。2回目は深く踏み込む
        _at(1.04, func() -> void:
            _face(200.0, 1.50)
            _pose({"pitch": 20.0, "lp": -54.0, "tip": 0.14, "sy": 20.0 * _side, "yaw": -20.0 * _side, "roll": 11.0 * _side, "ls": 0.0, "sp": 10.0}, 0.50, "swell")
            _glide(_root.global_position - _to_player() * 1.9, 0.50, "swell"))
        _lance_hit(1.54)
        _will(1.66, 1.78, "lance")
        _length = 3.55
        late = 1.74
    _stop_at(late, 0.95)
    _at(late + 0.95, func() -> void: _pose({"pitch": 2.0, "lp": -20.0, "tip": 0.35, "sp": 0.0, "sy": 0.0, "ls": 0.0}, 0.8, "swell"))
    _brew = Vector2(0.1, 0.68)
    _will(LANCE_LEAD, 0.98, "lance")


func _lance_hit(t: float) -> void:
    _at(t, func() -> void:
        fx.swish(1.3)
        _way = _ahead()
        _pose({"pitch": -29.0, "lp": 39.0, "tip": 0.85, "sp": 14.0, "sy": 0.0, "yaw": 0.0, "roll": 0.0, "ls": 24.0}, 0.17, "snap")
        _glide(_root.global_position + _way * clampf(_gap(_player) - 1.1, 0.4, 5.2 * _reach()), 0.17, "fall"))
    _at(t + 0.07, func() -> void: _blade = {"kind": "lance", "until": t + 0.24, "damage": 76.0})


## 3 薙ぎ。何で: 主脚の外側の縁で、床すれすれを大きく払う / 伸び切り: 脚が外へ62度で張ったまま、体ごと回り込んで通る / 限界: 脚は前へ46度、残りは車体の反り。上体は相手を向いたまま、腰だけがねじれる
## 決め: 払い抜いて背を向け、肩ごしに相手を見たまま止まる
func _m_sweep() -> void:
    _length = 3.35
    _face(120.0, 0.95)
    # 回り込みながら、深く沈んでいく
    _orbit_to(-34.0 * _side, 4.4, 0.98)
    _pose({"tw": 1.0, "lw": 1.0}, 0.34)
    _pose({"tip": 0.04, "lp": 42.0, "pitch": -12.0, "yaw": 118.0 * _side, "roll": 17.0 * _side, "sy": -30.0 * _side, "sp": 12.0, "sr": -8.0 * _side, "ls": 10.0}, 1.0, "sink")
    _rim(0.2)
    _scar_from(0.45)
    _at(0.98, func() -> void:
        _scarring = false
        fx.swish(0.9)
        _way = _ahead()
        _pose({"yaw": -96.0 * _side, "roll": -13.0 * _side, "sy": 32.0 * _side, "sr": 6.0 * _side}, 0.42, "snap")
        _pose({"lp": 46.0, "pitch": -17.0, "tip": 0.36}, 0.18)
        _glide(_root.global_position + _way * clampf(_gap(_player) - 0.9, 0.3, 2.6 * _reach()), 0.38, "io")
        _blade = {"kind": "sweep", "until": 1.34, "damage": 82.0, "dust": true})
    var late := 1.40
    if furious:
        # 止まりかけた所から、同じ向きへもう一周。今度は斜め上へ抜ける
        _at(1.48, func() -> void:
            _face(160.0, 1.9)
            _pose({"yaw": -190.0 * _side, "tip": 0.06, "lp": 46.0, "pitch": -19.0, "roll": 12.0 * _side, "sy": -14.0 * _side}, 0.42, "sink"))
        _at(1.90, func() -> void:
            fx.swish(1.0)
            _way = _ahead()
            _pose({"yaw": -456.0 * _side, "roll": -16.0 * _side, "sy": 32.0 * _side}, 0.44, "snap")
            _to("tip", 1.25, 0.40)
            _glide(_root.global_position + _way * clampf(_gap(_player) - 0.9, 0.0, 2.6 * _reach()), 0.38, "io")
            _blade = {"kind": "sweep", "until": 2.28, "damage": 82.0, "dust": true})
        _will(2.16, 2.30, "sweep")
        late = 2.35
        _length = 4.3
    _stop_at(late, 1.0)
    _at(late + 1.0, func() -> void:
        # 静かに起き上がりながら、向き直る
        _pose({"yaw": (-720.0 if furious else -360.0) * _side, "sy": 0.0, "sr": 0.0, "roll": 0.0}, 0.92, "swell")
        _pose({"lp": -18.0, "pitch": 2.0, "sp": 0.0, "tip": 0.3, "ls": 0.0}, 0.9))
    _brew = Vector2(0.2, 0.9)
    _will(1.20, 1.34, "sweep")


## 4 独楽。何で: 斜めに張った主脚で、体ごと回りながら寄って刻む / 伸び切り: 脚は外へ55度で張ったまま。高い所から低い所へ、回るほど速く / 限界: 3と同じ
## 決め: 脚の先を床へ打ち込み、低く構えて急に止まる
func _m_top() -> void:
    _length = 4.95
    _face(150.0, 0.7)
    _rim(0.2)
    _back_off(3.0, 0.8)
    _pose({"yaw": 84.0 * _side, "sy": -28.0 * _side, "y": 0.55, "lw": 1.0, "lp": -6.0, "pitch": 6.0, "roll": 8.0 * _side}, 0.86, "sink")
    _at(0.84, func() -> void:
        solid = false
        fx.swish(0.7)
        _to("yaw", (84.0 - 1190.0) * _side, 2.24, "swell")
        _to("sy", 10.0 * _side, 0.5)
        _pose({"tw": 1.0, "lp": 46.0, "pitch": -9.0}, 0.36)
        _to("tip", 1.20, 0.34)
        _to("roll", -10.0 * _side, 0.7)
        _chasing = {"speed": 3.8 * _reach(), "until": 2.90})
    _at(1.22, func() -> void: _to("tip", 0.16, 1.7, "swell"))
    _at(1.60, func() -> void: _to("roll", 9.0 * _side, 0.8))
    _at(1.20, func() -> void: _blade = {"kind": "spin", "until": 3.06, "damage": 54.0, "left": 2, "cool": 0.0, "dust": true})
    for i in 4:
        _at(1.3 + i * 0.45, func() -> void: fx.swish(0.75 + 0.1 * i))
    _at(2.84, func() -> void:
        _scarring = true
        fx.grind(1.0)
        _pose({"tip": -0.22, "lp": 42.0, "pitch": -9.0, "dig": 1.0, "roll": -4.0 * _side, "sy": 24.0 * _side}, 0.26))
    _at(3.10, func() -> void:
        _scarring = false
        fx.scar_end()
        fx.grind(0.0)
        solid = true
        fx.stab(_flat(_actor.tip_point()), 0.8, 0.5)
        jolts.append([_flat(_actor.tip_point()), 0.5]))
    _stick(3.11, 1.55)
    _brew = Vector2(0.1, 0.8)
    _will(1.24, 3.05, "spin")


## 5 踵落とし。何で: 前へ一回転し、頭の上から主脚の踵側で床まで打ち下ろす / 伸び切り: 車体を反らし、脚が前へ一直線に刺さる / 限界: 回る間は脚を後ろへ68度までたたみ、落とす時に伸ばす
## 決め: 打ち込んだ脚を前へ張ったまま止まる
func _m_heel() -> void:
    _length = 1.36 + 2.1 + 0.45
    _face(180.0, 0.98)
    _rim(0.2)
    _heel_roll(0.0, 0.0)
    _pose({"pitch": 16.0, "lw": 1.0, "lp": -30.0, "y": -0.75, "sp": 16.0, "roll": 8.0 * _side}, 0.36, "swell")
    var hit := 1.36
    if furious:
        # 1回目は刺さり切る前に引き抜いて、2回目へ回す
        _at(1.46, func() -> void:
            fx.pluck(_flat(_actor.tip_point()), -_ahead())
            _face(190.0, 2.15))
        _heel_roll(1.14, 360.0)
        hit = 2.50
        _length = hit + 2.1 + 0.45
        _will(2.46, 2.54, "heel")
    _stick(hit + 0.005, 2.1)
    _brew = Vector2(0.1, 0.9)
    _will(1.32, 1.40, "heel")


func _heel_roll(t0: float, turn: float) -> void:
    _at(t0 + 0.34, func() -> void:
        solid = false
        fx.swish(0.75)
        _to("tw", 0.0, 0.2)
        # 高く上がりながら、ゆっくり回り始める
        _to("y", 2.5, 0.60, "out")
        _pose({"pitch": turn + 186.0, "lp": -68.0, "sp": 22.0, "sy": 0.0, "roll": 0.0}, 0.76, "heave"))
    _at(t0 + 0.62, func() -> void:
        # 脚の先が相手の所へ落ちる位置まで寄る
        var far := _flat(_player - _root.global_position).length()
        _glide(_root.global_position + _to_player() * clampf(far - 3.15, -2.4, 4.6 * _reach()), 0.62, "io"))
    _at(t0 + 1.12, func() -> void:
        fx.swish(1.05)
        _pose({"pitch": turn + 320.0, "lp": -8.0, "sp": 20.0}, 0.24, "fall")
        _pose({"tip": -0.32, "dig": 1.0}, 0.01)
        _to("y", 3.1 - Actor.HEIGHT, 0.24, "fall")
        _blade = {"kind": "heel", "until": t0 + 1.40, "damage": 96.0})
    _at(t0 + 1.30, func() -> void: _to("tw", 1.0, 0.06))
    _at(t0 + 1.36, func() -> void:
        _split(96.0)
        _val.pitch = float(_val.pitch) - 360.0 - turn
        _rate.clear()
        _tween.erase("pitch"))
    _at(t0 + 1.9, func() -> void: solid = true)


## 床に打ち込んだ脚の線。脚の下に居れば当たる
func _split(damage: float) -> void:
    var tip := _flat(_actor.tip_point())
    fx.stab(tip, 1.1)
    jolts.append([tip, 1.0])
    var a := _flat(_actor.hip_point())
    var near := Geometry3D.get_closest_point_to_segment(_flat(_player), a, tip + (tip - a).normalized() * 0.5)
    if not _blade.has("spent") and near.distance_to(_flat(_player)) < 0.62 + SERA:
        _hurt(damage, (tip - a).normalized() + (_flat(_player) - near) * 1.5, true)
    _blade = {}


## 6 宙返り蹴り。何で: 後ろへ一回転しながら、主脚の先で足元から真上へ蹴り上げる / 伸び切り: 脚が前で水平を越える所で車体と一直線 / 限界: 脚は前へ38度、残りは車体の回転
## 決め: 一回転して片脚で降り、深く沈んだ形で止まる
func _m_flip() -> void:
    _length = 3.15
    _face(200.0, 0.62)
    _rim(0.2)
    _pose({"y": -1.20, "pitch": 26.0, "lw": 1.0, "lp": -48.0, "sp": 16.0, "sy": 16.0 * _side, "ls": 12.0}, 0.68, "sink")
    _at(0.66, func() -> void:
        solid = false
        fx.swish(1.15)
        _way = -_ahead()
        # 蹴り足が届く所まで、低く滑り込む
        _glide(_root.global_position + _ahead() * clampf(_gap(_player) - 1.7, -0.6, 2.4 * _reach()), 0.24, "io")
        _to("y", 2.2, 0.44, "out")
        _to("lp", 38.0, 0.18, "in")
        _to("pitch", -150.0, 0.34, "in")
        _pose({"sp": -8.0, "sy": 0.0}, 0.3)
        _blade = {"kind": "flip", "until": 1.00, "damage": 80.0}
        fx.scuff(hub() + _ahead() * 1.6, _ahead()))
    _at(0.98, func() -> void:
        _to("pitch", -352.0, 0.58, "swell")
        _pose({"lp": -28.0, "sp": 10.0, "ls": 0.0}, 0.5)
        _glide(_root.global_position + _way * 3.0, 0.62, "swell"))
    _at(1.20, func() -> void: _to("y", -0.95, 0.42, "fall"))
    _at(1.62, func() -> void:
        # 片脚で降りる。脚を前へ出し、腰を落とす
        solid = true
        _val.pitch = float(_val.pitch) + 360.0
        _tween.erase("pitch")
        fx.touch(_flat(_actor.tip_point()), 1.2)
        jolts.append([hub(), 0.4])
        _pose({"tw": 1.0, "tip": 0.0, "pitch": 14.0, "lp": 62.0, "sp": 20.0, "sy": -14.0 * _side, "y": -1.0}, 0.13, "out")
        _face(300.0, 1.76))
    _stop_at(1.78, 0.75)
    _at(2.53, func() -> void: _pose({"tw": 0.0, "y": 0.0, "pitch": 0.0, "lp": -20.0, "sp": 0.0, "sy": 0.0}, 0.62, "swell"))
    _brew = Vector2(0.1, 0.62)
    _will(0.82, 0.97, "flip")


## 7 彗星突き。何で: 離れた所から、主脚の先を槍にして体ごと斜めに飛び込む / 伸び切り: 車体から脚の先まで斜めの一直線 / 限界: 脚は車体から前へ16度
## 決め: 斜めに刺さったまま止まる
func _m_comet() -> void:
    _length = 1.62 + 2.2 + 0.45
    _face(190.0, 1.24)
    solid = false
    _rim(0.2)
    # 大きく下がりながら高く上がり、そのまま弓なりに反っていく
    var room := maxf(0.0, 9.4 - _flat(_player - _root.global_position).length())
    _glide(_root.global_position - _to_player() * room + Vector3.UP.cross(_to_player()) * 1.6 * _side, 1.22, "sink")
    _pose({"y": -0.7, "pitch": 16.0, "lw": 1.0, "lp": -40.0, "sp": 12.0, "roll": 14.0 * _side}, 0.34, "swell")
    _at(0.32, func() -> void:
        _to("y", 2.9, 0.86, "out")
        _pose({"pitch": -44.0, "lp": 18.0, "sp": 6.0, "roll": 0.0}, 0.94, "swell"))
    _at(1.24, func() -> void:
        fx.swish(1.15)
        _way = _ahead()
        var far := clampf(_flat(_player - _root.global_position).dot(_way), 4.0, 13.0 * _reach())
        _spot = _flat(_player)
        _glide(_root.global_position + _way * (far + 0.5 - 4.4), 0.37, "fall")
        _pose({"pitch": -36.0, "lp": 2.0, "sp": 14.0, "tip": -0.34, "dig": 1.0}, 0.3)
        _to("tw", 1.0, 0.36, "fall")
        _blade = {"kind": "comet", "until": 1.63, "damage": 90.0})
    _at(1.61, func() -> void:
        var spent := _blade.has("spent")
        _blade = {"spent": true} if spent else _blade
        _pierce(0.95, 90.0))
    _stick(1.615, 2.2)
    _at(2.2, func() -> void: solid = true)
    _brew = Vector2(0.3, 1.2)
    _will(1.48, 1.62, "comet")


## 8 爪の連打。何で: 開いた手の爪で、手のひら側を相手へ向けて横へ引っかく / 伸び切り: 胸をひねって、真横へ伸ばした腕が相手へ一直線 / 限界: 腕は胸に対して横へ水平まで、前へは45度まで。主脚は尾のように後ろへ
## 決め: 最後の腕を振り抜いた先に伸ばしたまま止まる
func _m_claws() -> void:
    _length = 3.1
    _face(190.0, 0.80)
    _pose({"y": -2.40, "pitch": 18.0, "lw": 1.0, "lp": -92.0, "sp": 22.0, "ls": 26.0}, 0.72, "sink")
    var first := "L" if _side > 0.0 else "R"
    var second := "R" if _side > 0.0 else "L"
    _claw_wind(first, 0.72)
    _claw(0.84, first, true, false)
    _claw(1.32, second, false, not furious)
    if furious:
        _claw(1.80, first, false, true)
        _length = 3.58
    var late := (1.80 if furious else 1.32) + 0.26
    _stop_at(late, 0.85)
    _at(late + 0.85, func() -> void:
        _pose({"y": -0.4, "pitch": 4.0, "sp": 6.0, "sy": 0.0, "sr": 0.0, "yaw": 0.0, "lp": -30.0, "ls": 0.0}, 0.75, "swell")
        _rim(0.7))
    _brew = Vector2(0.1, 0.78)


## ひじを背中側の外へ張って引く。胴は逆へ曲げ、胸は引いた側へひねる。もう片方の手は縁に残す
func _claw_wind(s: String, dur: float) -> void:
    var side: float = SIDES[s]
    _pose({"sy": 46.0 * side, "sr": 2.0 * side, "yaw": 18.0 * side}, dur, "sink")
    _arm(s, 1.0, 34.0, -52.0, 96.0, -60.0, dur, "sink", 30.0, 60.0, 1.0)


func _claw_rest(s: String, dur: float) -> void:
    _arm(s, 0.0, 40.0, 0.0, 30.0, 0.0, dur)


func _claw(t0: float, s: String, first: bool, last: bool) -> void:
    var side: float = SIDES[s]
    var other := "R" if s == "L" else "L"
    if not first:
        _at(t0 - 0.28, func() -> void:
            _face(200.0, t0 - 0.06)
            _claw_wind(s, 0.24))
    _at(t0 - 0.06, func() -> void:
        # 腰と胸が先に回り、ひじ、手の順に遅れて伸びる。打つ腕と逆の横へ踏み込み、腕が画面を横切る所で当てる
        _pose({"sy": -56.0 * side, "sr": 16.0 * side, "yaw": -24.0 * side}, 0.24, "snap" if last else "io")
        _arm(s, 1.0, 84.0, 30.0, 112.0, -30.0, 0.24, "io", 30.0, 60.0, 1.0)
        var beside := Vector3.UP.cross(_ahead()) * side * 0.75
        _glide(_root.global_position + _ahead() * clampf(_gap(_player) - 0.7, -0.4, 3.0 * _reach()) + beside * 0.6, 0.26, "io"))
    _at(t0 + 0.03, func() -> void:
        fx.swish(1.45)
        _to("e" + s, 3.0, 0.12, "in")
        _to("h" + s, 0.0, 0.15, "in")
        _to("k" + s, 0.0, 0.1))
    _at(t0 + 0.08, func() -> void: _blade = {"kind": "claw", "hand": s, "until": t0 + 0.24, "damage": 46.0, "push": -side})
    if not last:
        _at(t0 + 0.20, func() -> void: _claw_rest(s, 0.34))
    _will(t0 + 0.14, t0 + 0.24, "claw")


## 9 星(体力が半分で必ず1回)。何で: 主脚の先で床を削りながら、5本の直線で駆け抜ける。最後は星の真ん中へ1と同じ突き下ろし / 伸び切り: 脚が進む先の床へ55度で張る / 限界: 2と同じ
func _m_star() -> void:
    _since_star = 0.0
    leaps += 1
    var c := _flat(_player)
    var out := _flat(_root.global_position) - c
    var from := atan2(out.x, out.z)
    var corners: Array[Vector3] = []
    for i in 6:
        corners.append(c + Vector3.BACK.rotated(Vector3.UP, from + TAU * 2.0 * i / 5.0 * _side) * STAR_WIDE * _reach())
    _star = {"center": c, "corners": corners, "leg": -1}
    solid = false
    _face(220.0, 1.0)
    _glide(corners[0], 1.10, "io")
    _pose({"y": 1.1, "pitch": -12.0, "lw": 1.0, "lp": -26.0, "sp": -14.0, "ls": 20.0}, 0.55, "out")
    _rim(0.2)
    _at(0.70, func() -> void:
        # 最初の線へ向き、脚の先を床へ下ろす
        _aim_at(corners[1], 0.42)
        _pose({"pitch": -12.0, "lp": 30.0, "tip": 0.03, "sp": 12.0, "ls": 0.0}, 0.46)
        _to("tw", 1.0, 0.46, "in")
        _to("sy", 0.0, 0.46))
    var t := 1.30
    for i in 5:
        _at(t, func() -> void:
            _star.leg = i
            fx.swish(1.0)
            fx.grind(1.0)
            _scarring = true
            fx.scar_end()
            _way = (corners[i + 1] - corners[i]).normalized()
            _glide(corners[i + 1], DASH * 0.94, "swell")
            _pose({"pitch": -24.0, "lp": 34.0, "roll": 0.0}, 0.2)
            _blade = {"kind": "star", "until": t + DASH + 0.02, "damage": 72.0})
        _will(t, t + DASH, "star", {"leg": i})
        if i < 4:
            _at(t + DASH - 0.04, func() -> void:
                # 脚の先を軸に、コンパスのように向きを返す
                fx.grind(0.0)
                _blade = {}
                _aim_at(corners[i + 2], PIVOT + 0.02)
                _pose({"pitch": -6.0, "lp": 26.0, "roll": 18.0 * _side}, PIVOT * 0.6, "out"))
        t += DASH + PIVOT
    t -= PIVOT
    _at(t, func() -> void:
        _blade = {}
        _scarring = false
        fx.scar_end()
        fx.grind(0.0)
        _star.leg = 5
        _unwind()
        _to("tw", 0.0, 0.3)
        _pose({"y": 3.3, "pitch": 8.0, "lp": -66.0, "sp": 4.0, "ls": 14.0, "roll": 0.0}, 0.80, "out")
        _spot = c
        _face(200.0, t + 0.8)
        _glide(c, 0.92, "io"))
    _at(t + 1.00, func() -> void:
        fx.swish(1.25)
        _pose({"lp": 1.0, "pitch": 0.0, "ls": -16.0, "dig": 1.0}, 0.16, "in")
        _to("y", -0.20, 0.24, "fall")
        _to("sp", 20.0, 0.2)
        _arms(0.0, 40.0, 0.0, 30.0, 0.0, 0.17, "in")
        _blade = {"kind": "drop", "until": t + 1.26, "damage": 110.0})
    _at(t + 1.24, func() -> void:
        _pierce(1.55, 110.0)
        jolts.append([_spot, 1.0]))
    _stick(t + 1.245, 3.6)
    _at(t + 2.4, func() -> void: solid = true)
    _will(t + 1.20, t + 1.28, "drop")
    _length = t + 1.245 + 3.6 + 0.45


## 体の向きを、その点へ向ける。近い方へ回る
func _aim_at(to: Vector3, dur: float) -> void:
    _track = {}
    var off := _flat(to - (_slide.to if not _slide.is_empty() else _root.global_position))
    var now := _root.rotation.y + deg_to_rad(float(_val.yaw))
    _to("yaw", float(_val.yaw) + rad_to_deg(angle_difference(now, atan2(off.x, off.z))), dur, "io")


# --- 主翼が無くなった後の技 -----------------------------------------------

## 主翼が壊れた。まっすぐ落ち、片手を床について受け止める。しばらく動かず、顔だけを上げて相手を見る
func lose_wing() -> void:
    _clear_act()
    chase.drop()
    _unwind()
    low = true
    furious = false
    alerts.clear()
    phase = "down"
    clip = "主翼破壊"
    id = 0
    clip_time = 0.0
    _length = 0.62 + Tuning.down_time
    var loose := _actor.loose_leg()
    var at := _actor.leg_transform()
    _actor.lose_leg()
    fx.drop_wing(loose, at, _to_player())
    fx.sparks(_actor.hip_point(), 26)
    solid = false
    var near := "L" if _side > 0.0 else "R"
    _rim(0.2)
    _pose({"tw": 0.0, "aw": 0.0, "pitch": -5.0, "roll": 4.0 * _side, "turn": 0.0, "sp": 4.0, "sy": 0.0, "sr": 0.0, "hp": 0.0, "x": 0.0, "z": 0.0, "look": 1.0, "ls": 24.0}, 0.16, "out")
    _at(0.12, func() -> void:
        _pose({"y": 1.36 - Actor.HEIGHT, "pitch": 9.0, "roll": -7.0 * _side}, 0.46, "fall")
        _to("fl", 1.0, 0.46, "fall")
        _pose({"ls": 46.0}, 0.4))
    _at(0.58, func() -> void:
        fx.fall(_flat(_actor.hull_point()), Vector2(1.9, 2.1), 1.0)
        jolts.append([_flat(_root.global_position), 1.1])
        for key: String in ["y", "pitch", "roll"]:
            _rate[key] = 0.0
        _open(Tuning.down_time - 0.5)
        _stuck = true
        # 上体を深く折って勢いを受け、片手を床へ
        var front := _ahead()
        _actor.plants[near] = [_flat(_root.global_position) + front * 1.35 + Vector3.UP.cross(front) * float(SIDES[near]) * 0.75, front]
        _pose({"sp": 72.0, "sy": -10.0 * _side, "hp": 14.0, "pitch": 29.0, "roll": -10.0 * _side}, 0.24, "out")
        _to("look", 0.0, 0.2)
        _to("i" + near, 1.0, 0.22, "io"))
    _at(0.84, func() -> void:
        fx.touch(_actor.plants[near][0], 0.8)
        solid = true
        _velocity = Vector3.ZERO
        _halt = Vector2(0.84, _length - 1.35))
    # 止まったまま、顔だけを上げる
    _at(maxf(1.3, _length - 2.1), func() -> void: _pose({"look": 1.0, "hp": -14.0}, 0.7, "swell"))
    _at(_length - 1.25, func() -> void:
        _stuck = false
        _to("i" + near, 0.0, 0.5)
        _pose({"y": Tuning.low - Actor.HEIGHT, "fl": 0.0, "roll": 0.0, "pitch": 0.0, "sp": 8.0, "sy": 0.0, "hp": 0.0, "look": 1.0, "ls": 38.0}, 1.15, "swell"))
    _sort()


## 手をつく場所を決める。ahead は機体から前へ、wide は左右の手の開き。片手の時は one に "L" か "R"
func _set_hands(ahead: float, one := "") -> void:
    var front := _ahead()
    var left := Vector3.UP.cross(front)
    _actor.pivot = _flat(_root.global_position) + front * ahead
    for s: String in SIDES:
        var out: float = SIDES[s]
        if one == "":
            _actor.plants[s] = [_actor.pivot + left * out * GRIP, (front + left * out * 0.35).normalized()]
        elif one == s:
            _actor.plants[s] = [_actor.pivot, front]


func _slap(s := "") -> void:
    for side: String in SIDES:
        if s == "" or s == side:
            fx.touch(_actor.plants[side][0], 0.9)
    fx.thump(0.7)


## 腰を折って前へ倒れ、両手を縁からそのまま床へ下ろす。t0 + 0.48 で手がつく
func _bow_down(t0: float, ahead: float) -> void:
    _at(t0, func() -> void:
        _follow = 3.0
        _rim(0.15)
        _pose({"pitch": 64.0, "sp": 46.0, "ls": 30.0}, 0.56, "swell")
        _to("y", 2.05 - Actor.HEIGHT, 0.5))
    _at(t0 + 0.18, func() -> void:
        _set_hands(ahead)
        _pose({"iL": 1.0, "iR": 1.0}, 0.30, "io")
        _pose({"ax": 0.0, "ay": 1.50, "az": -0.60}, 0.01))
    _at(t0 + 0.48, func() -> void:
        _slap()
        _to("aw", 1.0, 0.16))


## 手を離し、落ちた基部を土台にして、静かに上体を起こす。手はそのまま縁へ戻る
func _sit_up(dur: float) -> void:
    _axle = ""
    _arc = {}
    _scarring = false
    _pose({"fl": 0.0, "lu": 0.0}, dur * 0.8)
    fx.grind(0.0)
    _follow = 9.0
    _val.pitch = wrapf(_val.pitch, -180.0, 180.0)
    _val.turn = wrapf(_val.turn, -180.0, 180.0)
    for key: String in ["pitch", "turn", "x", "z", "y"]:
        _tween.erase(key)
    _val.x = 0.0
    _val.z = 0.0
    _val.y = _hull.y - Actor.HEIGHT + 0.1
    _rim(0.2)
    _pose({"iL": 0.0, "iR": 0.0}, minf(0.7, dur * 0.7))
    _pose({"aw": 0.0}, dur * 0.7)
    _pose({"pitch": 2.0, "roll": 0.0, "turn": 0.0, "sp": 10.0, "sy": 0.0, "sr": 0.0, "y": Tuning.low - Actor.HEIGHT, "ls": 38.0}, dur, "swell")


## 10 横振り。何で: 太い基部の底で、床についた片手を軸に、体ごと横へ振り抜く / 伸び切り: 手、腕、胴、基部の底までが横に一直線 / 限界: 腰のひねりは34度まで。軸の手は床の1点に留める
## 決め: 相手の前を通り過ぎた所で、基部が床へ食い込み、横一直線のまま止まる
func _m_swing() -> void:
    _length = 4.4
    _swing_part(Tuning.swing_wide - 130.0, 0.70, "snap")
    _at(1.86, func() -> void: _to("fl", 1.0, 0.14, "in"))
    _at(1.99, func() -> void:
        fx.fall(_flat(_hull), Vector2(1.5, 1.5), 0.35)
        fx.thump(0.8)
        fx.grind(0.0)
        jolts.append([_flat(_hull), 0.9])
        _scarring = false)
    _stop_at(2.02, 1.3)
    _at(3.32, func() -> void: _sit_up(1.0))
    _at(3.6, func() -> void: solid = true)
    _brew = Vector2(0.55, 1.25)


## 沈みながら片手をつき、基部を遠くまで引き続けて、1.32 から振る。to は止まる向き(度)
func _swing_part(to: float, dur: float, ease: String) -> void:
    var hand := "L" if _side > 0.0 else "R"
    _face(150.0, 0.42)
    _back_off(2.4, 0.45)
    # 腰から先に沈み、軸になる肩を落とす。手は縁から、そのまま床へ
    _pose({"y": Tuning.low - Actor.HEIGHT + 0.06, "pitch": 30.0, "roll": 15.0 * _side, "sp": 26.0, "sy": 16.0 * _side, "ls": 30.0}, 0.34, "swell")
    _rim(0.15)
    _at(0.24, func() -> void:
        _set_hands(clampf(_flat(_player - _root.global_position).length() - 4.3 * _reach(), 1.4, 3.1 * _reach()), hand)
        _to("i" + hand, 1.0, 0.30, "io")
        _pose({"ax": 0.0, "ay": 1.84, "az": -1.30}, 0.01))
    _at(0.26, func() -> void: _pose({"pitch": 72.0, "sp": 30.0, "sy": 20.0 * _side, "y": 1.75 - Actor.HEIGHT}, 0.30, "swell"))
    _at(0.54, func() -> void:
        _slap(hand)
        _axle = hand
        solid = false
        _scarring = true
        fx.grind(0.6)
        _to("lu", _side, 0.4)
        _pose({"aw": 1.0, "roll": 0.0, "pitch": 82.0, "sp": 10.0, "sy": 12.0 * _side}, 0.36)
        # ここから振り始めまで、止まらずに引き続ける
        _pose({"yaw": -100.0 * _side, "turn": -78.0 * _side}, 0.80, "swell")
        _pose({"ay": 1.50, "az": -1.60}, 0.80, "sink"))
    _arc = {"t": 1.32, "dur": dur, "from": -100.0, "to": to, "ease": ease}
    _at(1.32, func() -> void:
        fx.swish(0.5)
        fx.grind(1.0)
        _to("yaw", to * _side, dur, ease)
        _pose({"pitch": 90.0, "sy": 0.0, "sp": 0.0, "ay": 1.72, "az": -1.58}, 0.34)
        _blade = {"kind": "base", "until": 1.32 + dur * (0.86 if ease == "snap" else 1.0), "damage": 92.0})
    _at(1.55, func() -> void: fx.swish(0.45))
    _will(1.84, 1.32 + dur * 0.86, "swing")


## 11 縦振り。何で: 太い基部の背と底で、逆立ちを越えて前の床へ叩きつける / 伸び切り: 逆立ちで手から基部まで縦に一直線、当たる時は腰から底まで伸び切って前へ / 限界: 腰の反りは30度まで。両手は床の点に留める
## 決め: 叩きつけた形のまま、床に基部をめり込ませて止まる
func _m_slam() -> void:
    _length = 4.45
    _face(170.0, 0.45)
    _slam_part(0.0)
    _stop_at(SLAM + 0.10, 1.5)
    _at(SLAM + 1.60, func() -> void: _sit_up(1.0))
    _brew = Vector2(0.45, 1.1)


## t0 + SLAM で当たる
func _slam_part(t0: float) -> void:
    _bow_down(t0, 2.15)
    _at(t0 + 0.02, func() -> void:
        # 手の前 slam_far に落ちるので、そこが相手の所に来るように寄る
        var far := _flat(_player - _root.global_position).length()
        _glide(_root.global_position + _to_player() * clampf(far - 2.15 - Tuning.slam_far, -2.6, 2.4 * _reach()), 0.46, "io"))
    _slam_up(t0 + 0.50)


## 両手をついた勢いのまま、止まらずに基部を持ち上げて落とす。t0 + 1.20 で当たる
func _slam_up(t0: float) -> void:
    _at(t0, func() -> void:
        solid = false
        _scarring = true
        # 重い基部が床を離れるまではゆっくり、離れてからは速く
        _pose({"pitch": 186.0, "ls": 12.0}, 0.94, "heave")
        _pose({"ay": 1.30, "az": -0.62}, 0.30, "sink")
        _to("sp", 4.0, 0.86, "swell"))
    _at(t0 + 0.30, func() -> void:
        _scarring = false
        fx.swish(0.6)
        _pose({"ay": 1.95, "az": 0.02}, 0.58, "swell"))
    _at(t0 + 0.94, func() -> void: _pose({"pitch": 200.0, "az": 0.12, "sp": -8.0}, 0.10, "lin"))
    _at(t0 + 1.03, func() -> void:
        fx.swish(0.5)
        _pose({"pitch": 280.0, "ay": 1.50, "az": Tuning.slam_far - 2.2}, 0.17, "fall")
        _pose({"sp": 2.0, "fl": 1.0}, 0.17, "fall")
        _blade = {"kind": "base", "until": t0 + 1.22, "damage": 118.0})
    _at(t0 + 1.20, func() -> void: _crash(2.1, 118.0))
    _will(t0 + 1.14, t0 + 1.24, "slam")


## 基部が床を叩いた
func _crash(reach: float, damage: float) -> void:
    reach *= _reach()
    var at := _flat(_hull)
    fx.slam(at, reach)
    jolts.append([at, 1.25])
    var off := _flat(_player - at)
    if not _blade.has("spent") and off.length() <= reach + SERA:
        _hurt(damage, off if off.length() > 0.1 else _ahead(), true)
    _blade = {}
    for key: String in ["pitch", "ay", "az", "sp"]:
        _rate[key] = 0.0
    _pose({"fl": 1.0, "pitch": 279.0, "sp": 0.0}, 0.09, "out")


## 12 横から縦。何で: 10で一周した勢いのまま、両手に替えて11へつなぐ / 伸び切り: 10と11と同じ / 限界: 10と11と同じ
## 決め: 11と同じ。横の終わりでは止まらない
func _m_both() -> void:
    _length = 5.9
    _swing_part(345.0, 0.96, "swing")
    var hand := "L" if _side > 0.0 else "R"
    var free := "R" if _side > 0.0 else "L"
    _at(2.06, func() -> void:
        # 一周して後ろへ戻る所で、腹を下へ向け、もう片方の手もつく
        var turn := rad_to_deg(angle_difference(_root.rotation.y, atan2(_player.x - _actor.pivot.x, _player.z - _actor.pivot.z)))
        var goal := turn + 360.0 * _side
        if (goal - float(_val.yaw)) * _side < 20.0:
            goal += 360.0 * _side
        _to("yaw", goal, 0.50, "out")
        _pose({"turn": 0.0, "pitch": 78.0, "sp": 24.0, "ay": 1.50, "az": -0.60}, 0.46, "swell")
        var front := Vector3.BACK.rotated(Vector3.UP, _root.rotation.y + deg_to_rad(goal))
        var left := Vector3.UP.cross(front)
        # 軸の手はそのまま。もう片方は、その横へ
        var side: float = SIDES[free]
        _actor.plants[free] = [_flat(_actor.plants[hand][0]) + left * side * GRIP * 2.0, front]
        _to("ax", side * GRIP, 0.46)
        _to("i" + free, 1.0, 0.36, "io"))
    _at(2.42, func() -> void: _slap(free))
    _slam_up(2.46)
    _stop_at(3.76, 1.25)
    _at(5.01, func() -> void: _sit_up(0.9))
    _brew = Vector2(0.55, 1.25)


## 13 連続縦振り(基部の耐久が半分から)。何で: 11を、起き上がる勢いのまま3回続ける / 伸び切り: 11と同じ / 限界: 11と同じ
## 決め: 1回目と2回目は一瞬だけ、3回目で長く止まる
func _m_chain() -> void:
    _face(170.0, 0.45)
    _slam_part(0.0)
    var t := SLAM
    for i in 2:
        _at(t + 0.26, func() -> void:
            # 落ちた基部を支えに、上体を前へ投げ出す
            _sit_up(0.40)
            _face(260.0, t + 0.70))
        _slam_again(t + 0.42)
        t += 0.42 + 1.60
    _stop_at(t + 0.10, 1.7)
    _at(t + 1.80, func() -> void: _sit_up(1.0))
    _length = t + 2.9
    _brew = Vector2(0.45, 1.1)


## t0+1.60 で当たる
func _slam_again(t0: float) -> void:
    _at(t0, func() -> void:
        _pose({"pitch": 62.0, "sp": 46.0, "y": 2.05 - Actor.HEIGHT}, 0.34, "swell")
        _to("aw", 0.0, 0.10)
        _rim(0.2)
        var far := _flat(_player - _root.global_position).length()
        _glide(_root.global_position + _to_player() * clampf(far - 2.15 - Tuning.slam_far, -1.0, 2.2 * _reach()), 0.32, "io"))
    _at(t0 + 0.14, func() -> void:
        _set_hands(2.15)
        _follow = 3.0
        _pose({"iL": 1.0, "iR": 1.0}, 0.22, "io")
        _pose({"ax": 0.0, "ay": 1.50, "az": -0.60}, 0.01))
    _at(t0 + 0.37, func() -> void:
        _slap()
        _to("aw", 1.0, 0.14))
    _slam_up(t0 + 0.40)


## 14 跳ね落ち(張り付き対策)。何で: 沈んだ反動で高く跳び、太い基部の底で真下を踏む / 伸び切り: 落ちる時、頭から底まで縦に一直線 / 限界: 跳ぶ高さは車体の中心で4.6m
## 決め: 基部をめり込ませ、両手を縁に置いたまま止まる
func _m_drop() -> void:
    leaps += 1
    _length = 3.55
    _face(150.0, 0.5)
    _rim(0.2)
    _pose({"pitch": 7.0, "sp": 26.0, "sy": -20.0 * _side, "ls": 44.0, "yaw": -14.0 * _side}, 0.60, "sink")
    _to("fl", 1.0, 0.5, "swell")
    _at(0.58, func() -> void:
        solid = false
        fx.touch(_flat(_actor.hull_point()), 1.5)
        fx.swish(0.7)
        _to("fl", 0.0, 0.1)
        _to("y", 4.6 - Actor.HEIGHT, 0.60, "out")
        _to("yaw", 360.0 * _side, 0.80, "swell")
        _pose({"pitch": -6.0, "sp": -2.0, "sy": 10.0 * _side, "ls": 10.0}, 0.4, "swell")
        _chasing = {"speed": 4.2 * _reach(), "until": 1.28})
    _at(1.16, func() -> void: _pose({"sy": 0.0, "sp": 8.0}, 0.16))
    _at(1.30, func() -> void:
        _spot = _flat(_root.global_position)
        _pose({"y": 1.36 - Actor.HEIGHT, "pitch": 0.0, "sp": 4.0}, 0.17, "fall")
        _to("fl", 1.0, 0.17, "in")
        _blade = {"kind": "base", "until": 1.48, "damage": 96.0})
    _at(1.47, func() -> void:
        _unwind()
        var at := _flat(_hull)
        fx.slam(at, 2.2 * _reach())
        jolts.append([at, 1.2])
        var off := _flat(_player - at)
        if not _blade.has("spent") and off.length() <= 2.2 * _reach() + SERA:
            _hurt(96.0, off if off.length() > 0.1 else _ahead(), true)
        _blade = {}
        _pose({"sp": 36.0, "sy": 16.0 * _side, "pitch": 9.0, "roll": -6.0 * _side, "ls": 50.0}, 0.10, "out"))
    _stop_at(1.57, 1.1)
    _at(2.0, func() -> void: solid = true)
    _at(2.67, func() -> void: _pose({"y": Tuning.low - Actor.HEIGHT, "fl": 0.0, "sp": 6.0, "sy": 0.0, "roll": 0.0, "pitch": 0.0, "ls": 38.0}, 0.8, "swell"))
    _brew = Vector2(0.1, 0.55)
    _will(1.43, 1.50, "land")


## 15 振り出し。何で: 両手で床をつかみ、腕で一気に引いて、太い基部を腕の間から前へ撃ち出す。船首で当てる / 伸び切り: 胴と基部が前へ一直線 / 限界: 上体の反りは15度まで。手は引き切るまで床の点に留める
## 決め: 船首を床に立てて急に止まる
func _m_ram() -> void:
    _length = 3.35
    _face(170.0, 0.80)
    _rim(0.2)
    _back_off(3.2, 0.5)
    _pose({"pitch": 54.0, "sp": 54.0, "y": 1.60 - Actor.HEIGHT, "ls": 20.0}, 0.42, "swell")
    _at(0.20, func() -> void:
        # 手は左右へ広くつく。基部は、その間を通る
        var front := _ahead()
        var left := Vector3.UP.cross(front)
        for s: String in SIDES:
            _actor.plants[s] = [_flat(_root.global_position) + front * 1.25 + left * float(SIDES[s]) * 1.2, (front + left * float(SIDES[s]) * 0.5).normalized()]
        _pose({"iL": 1.0, "iR": 1.0}, 0.30, "io"))
    _at(0.50, func() -> void:
        _slap()
        # 弓を引くように、止まらずに後ろへ下がり続ける
        _glide(_root.global_position - _ahead() * 0.45, 0.48, "sink")
        _pose({"pitch": 58.0, "sp": 56.0}, 0.48, "sink")
        _scarring = true)
    _at(0.96, func() -> void:
        solid = false
        fx.swish(0.6)
        fx.grind(1.0)
        _way = _ahead()
        var far := clampf(_flat(_player - _root.global_position).dot(_way) + 0.2, 3.4, 7.4 * _reach())
        _glide(_root.global_position + _way * far, 0.48, "fall")
        _pose({"pitch": -16.0, "sp": 2.0, "ls": 44.0}, 0.34, "io"))
    _at(1.14, func() -> void: _blade = {"kind": "base", "until": 1.47, "damage": 92.0})
    _at(1.40, func() -> void:
        _pose({"pitch": 34.0, "sp": 4.0, "roll": 7.0 * _side}, 0.14, "out")
        _to("fl", 1.0, 0.1))
    _at(1.47, func() -> void:
        fx.fall(_flat(_hull) + _way * 1.2, Vector2(1.3, 1.1), 0.35)
        fx.thump(0.7)
        fx.grind(0.0)
        _scarring = false
        jolts.append([_flat(_hull), 0.8]))
    _stop_at(1.54, 1.05)
    _at(1.95, func() -> void: solid = true)
    _at(2.59, func() -> void: _pose({"pitch": 0.0, "roll": 0.0, "sp": 8.0, "fl": 0.0, "ls": 38.0}, 0.7, "swell"))
    _brew = Vector2(0.5, 0.94)
    _will(1.26, 1.47, "ram")


# --- 当たり -------------------------------------------------------------

func _hurt(damage: float, way: Vector3, blow: bool) -> void:
    var push := _flat(way)
    hits.append({"damage": damage * Tuning.move("hurt", id) * (Tuning.chase_power if chase.live else 1.0), "direction": push.normalized() if push.length() > 0.01 else _ahead(), "blow": blow, "tag": clip})


func _touch(a: Vector3, b: Vector3, radius: float) -> bool:
    var ends := Geometry3D.get_closest_points_between_segments(a, b, _player + Vector3.UP * 0.29, _player + Vector3.UP * 1.71)
    return ends[0].distance_to(ends[1]) <= radius


## 当てるのは脚と手そのもの。速いので、前のコマとの間も3つに分けて調べる
func _advance_blade(dt: float) -> void:
    var now: Array = [_actor.hip_point(), _actor.tip_point()]
    var kind := str(_blade.get("kind", ""))
    if kind == "base":
        now = [_actor.hull_point(), _actor.keel_point()]
    elif kind == "claw":
        var s: String = _blade.hand
        now = [_actor.bone_point("forearm_" + s), _actor.hand_point(s)]
    if _blade.is_empty() or kind == "":
        _blade_last = []
        return
    if clip_time > float(_blade.until):
        _blade = {}
        _blade_last = []
        return
    _blade["cool"] = maxf(0.0, float(_blade.get("cool", 0.0)) - dt)
    var was: Array = _blade_last if not _blade_last.is_empty() else now
    _blade_last = now
    if _blade.has("spent") or float(_blade.cool) > 0.0:
        return
    var wide := SERA + (0.20 if kind == "claw" else 1.22 if kind == "base" else 0.32 if _blade.get("cut", "") == "face" else 0.15)
    for i in 3:
        var u := (i + 1) / 3.0
        var a: Vector3 = (was[0] as Vector3).lerp(now[0], u)
        var b: Vector3 = (was[1] as Vector3).lerp(now[1], u)
        if not _touch(a, b, wide):
            continue
        var out := _flat(_player - hub()).normalized()
        var moved := _flat((now[1] as Vector3) - (was[1] as Vector3))
        if kind in ["lance", "comet", "star"] or kind == "base" and id == 15:
            moved = _way
            out = _flat(_player - a).normalized()
        _hurt(_blade.damage, out + (moved.normalized() if moved.length() > 0.02 else Vector3.ZERO), true)
        _blade["left"] = int(_blade.get("left", 1)) - 1
        _blade["cool"] = 0.6
        if int(_blade.left) <= 0:
            _blade["spent"] = true
        return


# --- 選ぶ ---------------------------------------------------------------

func _choices() -> Array:
    var off := absf(_bearing(_player))
    var gap := _gap(_player)
    var out: Array = []
    if low:
        if gap < 1.6:
            out.append([14, 0.9 + 0.5 * minf(maxf(_hug, _astern), 3.0)])
        if gap < 5.0:
            out.append([10, 1.15])
            out.append([12, 0.7])
        if off < 85.0:
            out.append([11, 1.5])
            if gap > 1.0:
                out.append([15, 1.1 + 0.4 * minf(_far, 2.0)])
            if furious:
                out.append([13, 1.3])
        return out if not out.is_empty() else [[11, 1.0]]
    if off < 80.0:
        if gap < 2.2:
            out.append([8, 1.4])
            out.append([6, 1.1 + 0.3 * minf(_hug, 3.0)])
        if gap < 4.6:
            out.append([3, 1.1])
            out.append([5, 1.1])
        if gap > 0.5 and gap < 5.2:
            out.append([2, 1.3])
        if gap > 2.4:
            out.append([7, 1.2 + 0.4 * minf(_far, 3.0)])
    if gap < 5.5:
        out.append([4, 0.7 + (0.9 if off > 80.0 else 0.0)])
    if gap < 6.5:
        out.append([1, 0.9 + 0.5 * minf(maxf(_hug, _astern), 3.0)])
    if out.is_empty():
        out.append([7, 1.0])
    return out


func _choose() -> bool:
    var bag := _choices()
    var total := 0.0
    for c: Array in bag:
        var w := float(c[1])
        if not _recent.is_empty() and _recent[0] == c[0]:
            w = 0.0
        elif c[0] in _recent:
            w *= 0.35
        w *= Tuning.move("odds", c[0])
        c[1] = w
        total += w
    if total <= 0.0:
        return false
    var roll := _rng.randf() * total
    for c: Array in bag:
        roll -= float(c[1])
        if roll <= 0.0 and float(c[1]) > 0.0:
            _begin(c[0])
            return true
    return false


func select_attack(n: int) -> void:
    _forced = n
    if phase == "idle":
        _wait = 0.0


func set_automatic(on: bool) -> void:
    automatic = on


func menacing() -> bool:
    for a in alerts:
        if float(a.eta) < 1.4:
            return true
    return false


func open_rate() -> float:
    if slack <= 0.0:
        return Tuning.shut
    return Tuning.bare * (Tuning.stuck if _stuck else 1.0)


## 今、当たっている所(技デバッグの表示)。[中心, 半径]
func live_volume() -> Array:
    if _blade.is_empty():
        return []
    match str(_blade.get("kind", "")):
        "base": return [[_actor.hull_point(), 1.22], [_actor.keel_point(), 1.22]]
        "claw": return [[_actor.hand_point(_blade.hand), 0.35]]
    return [[_actor.tip_point(), 0.3], [_actor.tip_point().lerp(_actor.hip_point(), 0.5), 0.3]]


func stuck() -> bool:
    return _stuck


## 盾が割れた。stun は自機が動けない秒
func crack(stun: float) -> void:
    if phase in ["idle", "attack"] and id != STAR and not low:
        chase.crack(stun, Tuning.mercy)


func interrupt() -> void:
    if phase in ["stopped", "fall", "entry"] or _stuck or id == STAR:
        return                                  # 刺さっている間と星の間は、よろけても形を崩さない
    _clear_act()
    chase.drop()
    _unwind()
    phase = "hurt"
    clip = "よろけ"
    id = 0
    clip_time = 0.0
    _length = 1.0
    # 手は縁から離さない。腰から押され、上体が遅れて折れ、ゆっくり戻る
    _rim(0.15)
    _velocity = -_to_player() * 3.4
    if low:
        _pose({"y": Tuning.low - Actor.HEIGHT + 0.05, "pitch": -12.0, "roll": 9.0 * _side, "turn": 0.0, "tw": 0.0, "aw": 0.0, "iL": 0.0, "iR": 0.0, "fl": 0.0, "lu": 0.0, "sp": 20.0, "sy": 18.0 * _side, "sr": 0.0, "hp": 8.0, "x": 0.0, "z": 0.0}, 0.20, "out")
        _at(0.34, func() -> void: _pose({"pitch": 3.0, "roll": 0.0, "sp": 12.0, "sy": 0.0, "hp": 0.0}, 0.6, "swell"))
        return
    _pose({"pitch": -15.0, "roll": 10.0 * _side, "y": -0.45, "tw": 0.0, "dig": 0.0, "lw": 1.0, "lp": 8.0, "lr": 0.0, "sp": 20.0, "sy": 18.0 * _side, "sr": 0.0, "hp": 8.0, "ls": 18.0, "x": 0.0, "z": 0.0}, 0.20, "out")
    _at(0.34, func() -> void: _pose({"pitch": 3.0, "roll": 0.0, "lp": -22.0, "sp": 6.0, "sy": 0.0, "hp": 0.0, "ls": 0.0, "y": -0.1}, 0.6, "swell"))


## 上から、両手を縁に置いたまま回りながら降りる。回りが収まるのと同時に脚の先が床に触れ、止まって、顔を上げる
func begin() -> void:
    if phase != "stopped":
        return
    fx.start()
    _last_at = _root.global_position
    phase = "entry"
    clip = "登場"
    clip_time = 0.0
    _length = 3.9
    solid = false
    _val.y = 9.5
    _val.lw = 1.0
    _val.lp = 0.0
    _val.yaw = 540.0
    _val.hp = 22.0
    _val.ls = -18.0
    _val.look = 0.0
    _to("y", 0.40, 1.9, "out")
    _to("yaw", 0.0, 2.26, "out")
    _to("sy", -24.0, 0.4)
    _at(1.5, func() -> void: _to("sy", 0.0, 0.7))
    _at(1.90, func() -> void:
        _to("tw", 1.0, 0.3)
        _to("tip", 0.0, 0.34, "in"))
    _at(2.24, func() -> void:
        fx.touch(_flat(_actor.tip_point()), 1.0)
        fx.swish(0.8)
        _pose({"pitch": 11.0, "lp": 11.0, "sp": 12.0, "hp": 26.0}, 0.16, "out")
        _halt = Vector2(2.3, 2.95))
    _at(2.95, func() -> void:
        # 顔だけが先に上がり、体が後から続く
        _pose({"look": 1.0, "hp": 0.0}, 0.45, "swell"))
    _at(3.15, func() -> void:
        _to("tw", 0.0, 0.5)
        _pose({"y": 0.0, "pitch": 0.0, "lp": REST.lp, "sp": 0.0, "ls": 0.0}, 0.9, "swell")
        _to("lw", 0.0, 0.9))


## 基部が壊れた。動きが止まり、力が抜けるように上体がゆっくり折れ、片手が縁から滑り落ちて、うつむいたまま止まる
func fall() -> void:
    _over = true
    _clear_act()
    chase.drop()
    alerts.clear()
    _unwind()
    if not low:
        low = true
        _actor.lose_leg()
    phase = "fall"
    clip = "撃破"
    clip_time = 0.0
    _length = 99.0
    _side = 1.0 if _bearing(_player) < 0.0 else -1.0
    var from := maxf(_hull.y, 1.4)
    _root.global_position = Vector3(_hull.x, _root.global_position.y, _hull.z)
    _val.x = 0.0
    _val.z = 0.0
    _val.y = from - Actor.HEIGHT
    fx.sparks(_hull, 24)
    jolts.append([_flat(_hull), 0.9])
    var off := "R" if _side > 0.0 else "L"
    _rim(0.3)
    _pose({"aw": 0.0, "iL": 0.0, "iR": 0.0, "tw": 0.0, "lu": 0.0}, 0.3)
    _pose({"pitch": -9.0, "roll": 8.0 * _side, "turn": 0.0, "sp": 12.0, "sy": 16.0 * _side, "sr": 0.0, "hp": 0.0, "ls": 40.0, "y": 1.50 - Actor.HEIGHT}, 0.24, "out")
    # 一度だけ、まっすぐ起き直ろうとする
    _at(0.34, func() -> void: _pose({"pitch": 0.0, "roll": 2.0 * _side, "sp": 0.0, "sy": 0.0, "look": 1.0}, 0.55, "swell"))
    _at(0.98, func() -> void:
        fx.sparks(_hull, 14)
        _to("look", 0.0, 0.8)
        _pose({"y": 1.36 - Actor.HEIGHT, "pitch": 9.0, "roll": -9.0 * _side}, 0.40, "fall")
        _to("fl", 1.0, 0.40, "fall"))
    _at(1.38, func() -> void:
        fx.fall(_flat(_hull), Vector2(1.7, 1.9), 0.7)
        jolts.append([_flat(_hull), 0.8])
        _pose({"sp": 34.0, "hp": 26.0, "sy": -8.0 * _side}, 0.9, "swell"))
    _at(1.85, func() -> void:
        # 片手が縁から滑り落ちる
        _arm(off, 1.0, 44.0, 62.0, 12.0, 0.0, 0.8, "swell", 0.0, 0.0, 0.2))
    _at(2.3, func() -> void:
        fx.sparks(_actor.bone_point("spine1"), 8)
        _pose({"sp": 62.0, "hp": 38.0, "sr": 9.0 * _side, "roll": -11.0 * _side, "a" + off: 66.0, "f" + off: 72.0}, 0.7, "in"))
    _at(3.02, func() -> void:
        fx.thump(0.8)
        _halt = Vector2(3.1, 99.0))
    _sort()


## 自機が倒れた時。脚を引いて、静かに見下ろす
func stand_down() -> void:
    _over = true
    _clear_act()
    chase.drop()
    _unwind()
    alerts.clear()
    automatic = false
    phase = "leave"
    clip_time = 0.0
    _length = 99.0
    _settle(1.0)


# --- 時計 ---------------------------------------------------------------

func advance(dt: float, player: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if frozen:
        _foresee()
        return
    if _player_last.is_finite():
        _run = _run.lerp((_flat(player - _player_last) / dt).limit_length(5.0), 1.0 - exp(-dt * 9.0))
    _player_last = player
    _player = player
    var gap := _gap(player)
    _hug = _hug + dt if gap < 1.5 else maxf(0.0, _hug - dt * 1.5)
    _astern = _astern + dt if absf(_bearing(player)) > 95.0 else maxf(0.0, _astern - dt * 3.0)
    _far = _far + dt if gap > 5.0 else maxf(0.0, _far - dt * 2.0)
    _since_star += dt
    chase.tick(dt)
    var pace := Tuning.tempo * (Tuning.fury_tempo if furious else 1.0) if phase == "attack" and not _stuck else 1.0
    var step := dt * pace
    match phase:
        "idle":
            _think(dt, stunned)
        "attack":
            if stunned and not _stuck and id != STAR:
                step = 0.0
            else:
                step *= _warp(clip_time)
                slack = maxf(0.0, slack - step)
                _play(step)
        "entry", "hurt", "fall", "leave", "down":
            slack = maxf(0.0, slack - dt)
            _play(dt)
    if phase == "attack" and not _stuck and id != STAR and _blade.is_empty() and chase.spent(_strikes, clip_time):
        _rest_for(0.0)
    _advance_values(step)
    _steer(dt, step)
    for key: String in REST:
        var now := float(_val[key])
        _rate[key] = clampf((now - float(_val_was.get(key, now))) / dt, -2000.0, 2000.0)
        _val_was[key] = now
    _hold = move_toward(_hold, _hold_goal, dt * _hold_rate)
    if _axle != "":
        _actor.plants[_axle][1] = Vector3.BACK.rotated(Vector3.UP, _root.rotation.y + deg_to_rad(float(_val.yaw)))
    var calm := clip_time >= _halt.x and clip_time < _halt.y
    _still = lerpf(_still, 1.0 if calm else 0.0, 1.0 - exp(-dt * (30.0 if calm else 5.0)))
    _firm = lerpf(_firm, 0.0 if _blade.is_empty() else 1.0, 1.0 - exp(-dt * (5.0 if _blade.is_empty() else 32.0)))
    _square = lerpf(_square, 1.0 if phase == "attack" and not low else 0.0, 1.0 - exp(-dt * 5.0))
    _sway_on(dt)
    _actor.pose(dt * (1.0 - _still), _dressed(dt), _pin, smoothstep(0.0, 1.0, _hold))
    var tip := _actor.tip_point()
    _hull = _actor.hull_point()
    if id == 15 and clip_time > 0.98 and _actor.pulled > 0.0 and float(_val.iL) >= 1.0 and not _tween.has("iL"):
        # 引き切って腕が伸びた所で、手を離して後ろへ流す
        _pose({"iL": 0.0, "iR": 0.0}, 0.26, "io")
    if phase == "attack":
        _advance_blade(step)
        if not _blade.is_empty() and str(_blade.get("kind", "")) != "claw":
            if str(_blade.kind) != "base":
                fx.wake(tip, (tip - _actor.hip_point()).normalized(), str(_blade.get("cut", "")) == "face")
        elif not _blade.is_empty():
            var hand: String = _blade.hand
            fx.wake(_actor.hand_point(hand), (_actor.hand_point(hand) - _actor.bone_point("forearm_" + hand)).normalized())
    if _scarring and low:
        var keel := _actor.keel_point()
        if keel.y < 1.1:
            fx.drag(keel, dt)
    elif _scarring and tip.y < 0.22:
        fx.scar(tip)
    if phase == "fall" and clip_time > 2.5:
        fx.smoke(_hull, dt)
    fx.advance(dt, (tip - _tip_was).length() / dt if not low else _speed.length())
    _tip_was = tip
    _foresee()


func _play(dt: float) -> void:
    clip_time += dt
    while _next_event < _events.size() and clip_time >= float(_events[_next_event][0]):
        _next_event += 1
        (_events[_next_event - 1][1] as Callable).call()
    if clip_time >= _length:
        match phase:
            "attack": _finish()
            "entry": _rest_for(0.5)
            "hurt": _rest_for(0.35)
            "down": _rest_for(0.6)


func _advance_values(dt: float) -> void:
    for key: String in _tween.keys():
        var w: Array = _tween[key]
        w[2] = minf(float(w[2]) + dt, w[3])
        _val[key] = lerpf(w[0], w[1], _curve(float(w[2]) / float(w[3]), w[4])) + _carry(w[5], w[2], w[3])
        if w[2] >= w[3]:
            _tween.erase(key)


## 勢いで遅れて振れる分。脚、上体、車体を、それぞれ重さの違う振り子にする
func _sway_on(dt: float) -> void:
    var speed := _flat(_root.global_position - _last_at) / dt
    _speed = speed.limit_length(18.0)
    _last_at = _root.global_position
    var back := Basis(Vector3.UP, -_root.rotation.y - deg_to_rad(float(_val.yaw)))
    var was := _push
    _push = _push.lerp(speed.limit_length(14.0), 1.0 - exp(-dt * 9.0))
    var gain := back * ((_push - was) / dt).limit_length(28.0)
    var pull := Vector2(gain.z, gain.x)
    # 重い基部は、上体の回りに遅れて付いてくる。回る速さが上がる間、腰が逆へしなる
    var now := Vector2(_rate.get("pitch", 0.0), _rate.get("yaw", 0.0))
    var surge := ((now - _swing_was) / dt).limit_length(4200.0)
    _swing_was = now
    var bend := surge * 0.011 * Tuning.lag if low and float(_val.aw) > 0.2 else Vector2.ZERO
    bend *= 1.0 - clampf(float(_val.fl), 0.0, 1.0)
    _drag = _drag.lerp(bend.limit_length(34.0), 1.0 - exp(-dt * 11.0))
    _sway_share = move_toward(_sway_share, 1.0 if phase in ["idle", "hurt", "entry"] else 0.55, dt * 2.0)
    for row: Array in [["leg", 26.0, 4.2, 20.0], ["top", 60.0, 9.0, 24.0], ["hull", 34.0, 8.0, 16.0]]:
        var at: Vector2 = _sway[row[0]][0]
        var go: Vector2 = _sway[row[0]][1]
        go += (-at * float(row[1]) - go * float(row[2]) + pull * float(row[3])) * dt
        at += go * dt
        _sway[row[0]] = [at.limit_length(18.0), go]


func _dressed(dt: float) -> Dictionary:
    var v := _val.duplicate()
    var k := _sway_share * (1.0 - _hold) * (1.0 - maxf(_still, _firm))
    var leg: Vector2 = _sway.leg[0]
    var top: Vector2 = _sway.top[0]
    var hull: Vector2 = _sway.hull[0]
    v["lag_p"] = -leg.x * k
    v["lag_r"] = -leg.y * k
    v["square"] = _square
    v.sp += -top.x * 0.6 * k
    v.sr += top.y * 0.6 * k
    v.sp += _drag.x * (1.0 - _still)
    v.sy += _drag.y * (1.0 - _still)
    v.pitch += hull.x * 0.8 * k
    v.roll += -hull.y * 0.8 * k
    # 顔は相手を追う。首の限界は左右46度
    var off := ground().affine_inverse() * (_player + Vector3.UP * 1.2)
    var share := clampf(float(v.look), 0.0, 1.0)
    var yaw := rad_to_deg(atan2(off.x, off.z)) - wrapf(float(v.yaw) + float(v.sy), -180.0, 180.0)
    yaw = wrapf(yaw, -180.0, 180.0)
    var goal := Vector2(clampf(yaw, -46.0, 46.0) if absf(yaw) < 120.0 else 0.0, clampf(14.0 - wrapf(float(v.pitch), -180.0, 180.0) * 0.6 - float(v.sp) * 0.7, -40.0, 30.0)) * share
    _look = _look.lerp(goal, 1.0 - exp(-dt * 7.0))
    v.hy += _look.x
    v.hp += _look.y
    return v


func _swing(gap: float, rate: float, dt: float) -> void:
    _yaw_rate = move_toward(_yaw_rate, clampf(gap * 5.0, -rate, rate), 700.0 * dt)
    _root.rotation.y += deg_to_rad(_yaw_rate) * dt


func _steer(dt: float, step: float) -> void:
    if float(_val.aw) > 0.5:
        # 手を軸に回っている間。機体の場所は、基部を少し遅れて追う(カメラが振り回されないように)
        _slide = {}
        _chasing = {}
        _velocity = Vector3.ZERO
        var was := _root.global_position
        _root.global_position = was.lerp(Vector3(_hull.x, was.y, _hull.z), 1.0 - exp(-dt * _follow))
        return
    if phase == "attack" and not _track.is_empty() and clip_time < float(_track.until):
        _swing(_bearing(_player + _run * float(_track.lead)), _track.rate, step)
    elif phase != "idle" and step > 0.0:
        _swing(0.0, 400.0, step)
    if not _chasing.is_empty() and step > 0.0:
        if clip_time >= float(_chasing.until):
            _velocity = _speed
            _chasing = {}
        else:
            var off := _flat(_player + _run * 0.10 - _root.global_position)
            _chasing["go"] = minf(float(_chasing.get("go", 0.0)) + 22.0 * dt, _chasing.speed)
            _root.global_position += (off * 6.0).limit_length(_chasing.go) * step
    elif not _slide.is_empty() and step > 0.0:
        _slide.age = minf(float(_slide.age) + step, _slide.dur)
        var at: Vector3 = (_slide.from as Vector3).lerp(_slide.to, _curve(float(_slide.age) / float(_slide.dur), _slide.ease))
        at += (_slide.speed as Vector3) * _carry(1.0, _slide.age, _slide.dur)
        _root.global_position.x = at.x
        _root.global_position.z = at.z
        if _slide.age >= _slide.dur:
            _slide = {}
            _velocity = Vector3.ZERO
    elif phase == "idle":
        if _carried:
            _velocity = _speed.limit_length(6.0)
            _carried = false
        _velocity = _velocity.lerp(_want, 1.0 - exp(-dt * 5.5))
        _root.global_position += _velocity * dt
        _root.rotation.y += _turn * dt
        _yaw_rate = rad_to_deg(_turn)
    elif phase != "entry":
        _velocity *= exp(-dt * 4.0)
        if _hold <= 0.0:
            _root.global_position += _velocity * dt


func _think(dt: float, stunned: bool) -> void:
    if stunned:
        _want = Vector3.ZERO
        _turn = 0.0
        return
    _wait -= dt
    var off := _flat(_player - _root.global_position)
    var far := off.length()
    var out := off.normalized()
    var turn := _bearing(_player)
    _turn = move_toward(_turn, clampf(deg_to_rad(turn) * 2.6, -1.7, 1.7) if absf(turn) > 3.0 else 0.0, dt * 5.0)
    if chase.on:
        if chase.missed(LANCE_LEAD / Tuning.tempo) or far > 16.0:
            chase.drop()
        else:
            # 槍の届く所まで寄って待つ
            _want = out * clampf((far - 4.2) * 3.0, -3.0, 6.5)
            if chase.ready(LANCE_LEAD / Tuning.tempo):
                chase.go()
                _begin_chase()
            return
    _orbit_swap -= dt
    if _orbit_swap <= 0.0:
        _orbit_swap = _rng.randf_range(1.6, 3.6)
        _orbit = 1.0 if _rng.randf() < 0.5 else -1.0
    # 止まって見てから、すっと大きく流れて、また止まる
    _stride += dt
    var beat := 1.9 if not furious else 1.5
    var push := pow(sin(PI * clampf(fposmod(_stride, beat) / (beat * 0.62), 0.0, 1.0)), 2.0)
    _want = Vector3.UP.cross(out) * _orbit * 6.2 * push
    if far > KEEP.y:
        _want += out * minf(6.0, (far - KEEP.y) * 1.6)
    elif far < KEEP.x:
        _want -= out * minf(2.8, (KEEP.x - far) * 1.8)
    if _wait > 0.0:
        return
    if _forced != 0 or again != 0:
        var n := _forced if _forced != 0 else again
        _forced = 0
        if (n in BASE) == low:
            _begin(n)
        return
    if not automatic or far > 15.0:
        return
    if not low and wing <= Tuning.fury and _since_star > (0.0 if not _starred else 34.0) and Tuning.move("odds", STAR) > 0.0:
        if not _starred or _rng.randf() < 0.4:
            _starred = true
            furious = true
            _begin(STAR)
            return
    if low and not furious and base <= Tuning.fury:
        furious = true
    if not _choose():
        _wait = 0.2


func _begin_chase() -> void:
    _clear_act()
    chase.live = true
    id = 2
    phase = "attack"
    clip = name_of(2)
    clip_time = 0.0
    _seq += 1
    chart[clip] = int(chart.get(clip, 0)) + 1
    _side = 1.0 if _rng.randf() < 0.5 else -1.0
    _m_lance()
    _sort()
    _windup = float(_strikes[0].t) - 0.28
    _opened = INF


## 横振りの基部が、相手の向きを通る時刻
func _sweep_time() -> float:
    if _arc.is_empty():
        return INF
    var out := _flat(_player - _actor.pivot)
    var hull := _flat(_hull - _actor.pivot)
    var gone := float(_val.yaw) * _side
    var ahead := fposmod(rad_to_deg(atan2(out.x, out.z) - atan2(hull.x, hull.z)) * _side, 360.0) - 18.0
    if clip_time < float(_arc.t):
        ahead += gone - float(_arc.from)         # まだ引いている途中。引き切った所から数える
        gone = _arc.from
    var goal := (gone + maxf(ahead, 0.0) - float(_arc.from)) / (float(_arc.to) - float(_arc.from))
    if goal > 1.0:
        return INF
    var u := 0.0
    while u < 1.0 and _curve(u, _arc.ease) < goal:
        u += 0.02
    return float(_arc.t) + float(_arc.dur) * u


func _foresee() -> void:
    alerts.clear()
    if phase != "attack":
        return
    var pace := Tuning.tempo * (Tuning.fury_tempo if furious else 1.0)
    for s in _strikes:
        if clip_time >= float(s.until):
            continue
        var left := _until(s.t)
        var a := {"kind": s.kind, "eta": left / pace, "end": _until(s.until) / pace, "key": "%s/%d/%d" % [clip, _seq, s.n], "at": ground().origin, "way": _ahead()}
        if s.kind == "drop" and (clip_time > 1.2 or id == STAR):
            a.at = _spot if id != STAR else _star.center
        elif s.kind == "swing" and not _arc.is_empty():
            a.at = _flat(_actor.pivot)
            var when := _sweep_time()
            if when < clip_time or is_inf(when):
                continue                         # もう通り過ぎたか、回り切っても届かない向き
            a.eta = _until(when) / pace
            a.end = a.eta + 0.12
        elif s.kind == "star":
            var from: Vector3 = _star.corners[s.leg]
            a.way = ((_star.corners[s.leg + 1] as Vector3) - from).normalized()
            # 自分のそばを通るまでの秒
            var along := clampf((_flat(_player) - from).dot(a.way) / (from.distance_to(_star.corners[s.leg + 1])), 0.0, 1.0)
            a.eta = (left + along * DASH - 0.16) / pace
            a.at = from
            a["center"] = _star.center
        alerts.append(a)
    alerts.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.eta < y.eta)
