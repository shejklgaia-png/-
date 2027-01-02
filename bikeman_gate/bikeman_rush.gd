extends "res://bikeman_gate/bikeman_moves.gd"
## 走り回る戦い方。立ち止まらず、相手の前を高速で走り続け、走りの軌道の中から技を出して、また走りへ戻る。
## 軌道: 回転(円を描き、2周目で寄って斬る) / 蛇行(左右へ振れながら迫り、前を横切って斬る) / 空中(跳んで弧を描き、平たい側で叩きつける)
## 近距離: 走り込んで急に止まり、2回斬って離れる。当てられるのは、止まった所と、近距離の技の前後。
## 体は、進む向きを向き、曲がる時は内側へ倒し、加速で前へ、減速で後ろへ傾く。
const CRUISE := 18.0               # ふだんの走り(毎秒m)
const BURST := 26.0                # 走り込み
const TURN := 88.0                 # 曲がる力(毎秒毎秒m)。速いほど大きく回る
const PUSH := 46.0                 # 加速と、曲がる前の減速
const LOOK := 4.6                  # 軌道の上の、何m先を追うか
const LOOP := 1
const WEAVE := 2
const CUT := 3
const AIR := 4
const TITLES := {1: "回転", 2: "蛇行", 3: "走り込み斬り", 4: "空中"}
var vel := Vector3.ZERO            # 走りの速さ
var script_runs: Array = []        # 撮影用。この順に出す
var log_runs: Array = []           # [秒, 技]
var _force := Vector3.ZERO         # 今の加速
var _front := Vector3.BACK         # 相手から見て、走り回る側
var _course := Callable()          # 軌道。u → 床の点(_mark が元)
var _eye := Vector3.BACK           # 見ている向き
var _u := 0.0                      # 軌道の上の、追っている所
var _fast := CRUISE                # 出したい速さ
var _sight := LOOK
var _mark := Vector3.ZERO          # 軌道の元。相手を少し遅れて追う
var _gates: Array = []             # [時刻, 進んでよいか]。そこで技の時計を待たせる
var _riding := true
var _grip_turn := 0.0              # 体の向きを、進む向き(0)から相手の向き(1)へ
var _fly := 0.0                    # 跳んでいる残りの秒
var _clock := 0.0


func lift() -> float:
    return maxf(0.0, float(_val.y) - 0.5)


func begin() -> void:
    if phase != "stopped":
        return
    fx.start()
    # 遠くの横から走り込んで来る
    _front = _flat(_root.global_position - _player).normalized()
    _last_at = _root.global_position
    phase = "idle"
    clip = "走り"
    _wait = 1.5
    _val.lw = 1.0
    vel = Vector3.UP.cross(_front) * CRUISE
    _mark = _player
    _roam()


func _settle(_dur: float) -> void:
    _rim(0.3)
    _pose({"tw": 0.0, "dig": 0.0, "hp": 0.0, "look": 1.0, "ls": 0.0, "sr": 0.0, "lr": 0.0}, 0.35)


func _rest_for(time: float) -> void:
    super._rest_for(time)
    clip = "走り"
    _riding = true
    _wait = 0.9 * time
    _roam()


func _finish() -> void:
    _rest_for(1.0)


func _think(dt: float, _stunned: bool) -> void:
    _wait -= dt
    _want = Vector3.ZERO
    _grip_turn = move_toward(_grip_turn, 0.0, dt * 4.0)
    if _wait > 0.0 or not automatic:
        return
    if not script_runs.is_empty():
        _begin_run(script_runs.pop_front())
    else:
        _begin_run(_rng.randi_range(1, 4))


## ふだんの走り。相手の前で、大きな8の字を描き続ける
func _roam() -> void:
    var off := _flat(_root.global_position - _mark)
    var way := 1.0 if vel.dot(_flank()) > 0.0 else -1.0
    var from := asin(clampf(off.dot(_flank()) * way / 10.5, -1.0, 1.0))
    _go(func(u: float) -> Vector3:
        var a := from + u * 0.09
        return _mark + _front * (10.0 + 4.0 * sin(a * 2.0)) + _flank() * 10.5 * sin(a) * way, CRUISE)


## 新しい軌道へ乗る
func _go(course: Callable, speed: float, look := LOOK) -> void:
    _course = course
    _u = 0.0
    _fast = speed
    _sight = look
    _riding = true


## 軌道の to までの残り(秒)
func _eta(to: float) -> float:
    var at := _root.global_position
    var all := 0.0
    for i in 13:
        var next: Vector3 = _course.call(lerpf(_u, to, i / 12.0))
        all += _flat(next - at).length()
        at = next
    return all / maxf(vel.length(), 8.0)


## 斬り始める時か。軌道の to の所まで、あと0.48秒
func _due(to: float) -> bool:
    return _flat(_root.global_position - _player).length() < 9.5 and _eta(to) < 0.48 or _u > to + 2.0


## 技の時計を t で待たせる。when が真になったら進める
func _hold_until(t: float, when: Callable) -> void:
    _gates.append([t, when])


func _flank() -> Vector3:
    return Vector3.UP.cross(_front)


func _begin_run(n: int) -> void:
    _clear_act()
    id = n
    phase = "attack"
    clip = TITLES[n]
    clip_time = 0.0
    _seq += 1
    _riding = true
    log_runs.append([_clock, n])
    # 今走っている向きのまま入る
    _side = 1.0 if vel.dot(_flank()) > 0.0 else -1.0
    call(["", "_r_loop", "_r_weave", "_r_cut", "_r_air"][n])
    _sort()
    _windup = 0.0


# --- 走り ---------------------------------------------------------------

func _steer(dt: float, step: float) -> void:
    _clock += dt
    if low or phase in ["down", "fall", "leave"]:
        super._steer(dt, step)
        return
    var off := _flat(_root.global_position - _player)
    # 走り回る側は、ゆっくりとしか変えない。画面が回り続けないように
    var gap := rad_to_deg(angle_difference(atan2(_front.x, _front.z), atan2(off.x, off.z)))
    if absf(gap) > 60.0 and off.length() > 4.0:
        _front = _front.rotated(Vector3.UP, deg_to_rad(signf(gap) * 50.0 * dt))
    _mark = _mark.lerp(_player, 1.0 - exp(-dt * 7.0))
    var was := vel
    if _fly > 0.0:
        # 跳んでいる間は、落ちる所へちょうど着く速さ
        vel = _flat(_spot - _root.global_position) / maxf(_fly, dt)
        vel = was + (vel - was).limit_length(240.0 * dt)
        _fly -= dt
    elif _riding and _course.is_valid():
        var aim := Vector3.ZERO
        for i in 200:
            aim = _flat((_course.call(_u) as Vector3) - _root.global_position)
            if aim.length() >= _sight:
                break
            _u += 0.06
        var v := vel.length()
        var go := vel / v if v > 0.5 else aim.normalized()
        var off_way := go.signed_angle_to(aim.normalized(), Vector3.UP)
        # 曲がりがきつい時は手前で落とし、抜けたら踏む
        var wish := lerpf(_fast, _fast * 0.58, smoothstep(0.45, 1.7, absf(off_way)))
        v = move_toward(v, wish, PUSH * dt)
        var most := TURN / maxf(v, 6.0) * dt
        vel = go.rotated(Vector3.UP, clampf(off_way * (1.0 - exp(-dt * 16.0)), -most, most)) * v
    else:
        # 床をこすって止まる
        vel = vel.move_toward(Vector3.ZERO, 82.0 * dt)
    _root.global_position += vel * dt
    var skid := _riding and _fly <= 0.0 and absf(float(_val.roll)) > 46.0 and vel.length() > 10.0
    if skid or not _riding and vel.length() > 3.0:
        fx.drag(_root.global_position * Vector3(1, 0, 1), dt)
    _force = _force.lerp((vel - was) / dt, 1.0 - exp(-dt * 12.0))
    var face := _root.rotation.y
    var fast := clampf(vel.length() / 6.0, 0.0, 1.0)
    var go := atan2(vel.x, vel.z) if fast > 0.05 else face
    if _fly <= 0.0 or _fly > 0.35:
        _eye = _to_player()        # 落ちる直前は、向きも変えない
    var to := _eye
    var goal := lerp_angle(go, atan2(to.x, to.z), _grip_turn)
    var turn := angle_difference(face, goal)
    _root.rotation.y += clampf(turn * (1.0 - exp(-dt * 14.0)), -12.0 * dt, 12.0 * dt) * maxf(fast, _grip_turn)
    _ride_pose(dt)


## 走りの姿勢。速さと加速から決める。技が動かしている値には触らない
func _ride_pose(dt: float) -> void:
    if vel.length() > 12.0 and _fly <= 0.0:
        fx.slip(_actor.tip_point(), clampf((vel.length() - 12.0) / 8.0, 0.0, 1.0))
    if not _riding and _fly <= 0.0:
        return                     # 止まっている間は、技が決めた形のまま
    var body := Basis(Vector3.UP, -_root.rotation.y)
    var f := body * _force
    var fast := clampf(vel.length() / CRUISE, 0.0, 1.3)
    var bank := clampf(rad_to_deg(atan(-f.x / 21.0)), -58.0, 58.0)
    var nose := clampf(f.z * 0.55, -30.0, 16.0)
    var goals := {"roll": bank, "pitch": 4.0 + 20.0 * fast + nose, "sp": 8.0 + 20.0 * fast, "sr": bank * -0.25, "sy": bank * -0.30,
        "lp": -18.0 - 34.0 * fast + maxf(0.0, -nose) * 1.7, "y": -0.30 - 1.05 * fast, "lt": 0.0, "lw": 1.0}
    for key: String in goals:
        if not _tween.has(key):
            _val[key] = lerpf(_val[key], goals[key], 1.0 - exp(-dt * 11.0))


## 止まる。体を相手へ向け、横滑りで床を削る
func _brake(t: float) -> void:
    _at(t, func() -> void:
        _riding = false
        _scarring = true
        fx.grind(1.0)
        var w := create_turn())
    _at(t + 0.30, func() -> void:
        _scarring = false
        fx.grind(0.0)
        fx.scar_end())


func create_turn() -> int:
    _grip_turn = 1.0
    return 0


# --- 技 -----------------------------------------------------------------

## 縁で斬る。体ごと1回転し、主翼を横へ張って通り抜ける。t で当たる
func _spin_cut(t: float, damage: float) -> void:
    _at(t - 0.34, func() -> void:
        # 斬る側と逆へ体をひねり、主翼を後ろへ引く
        _pose({"yaw": 58.0 * _side, "lp": -62.0, "sp": 26.0, "y": -1.55}, 0.20, "out")
        _to("lt", 90.0, 0.24))
    _at(t - 0.13, func() -> void:
        fx.swish(1.35)
        _to("yaw", -302.0 * _side, 0.34, "io")
        _pose({"lp": 44.0, "pitch": -14.0}, 0.12, "in")
        _pose({"tip": 0.95, "tw": 1.0}, 0.12)
        _blade = {"kind": "pass", "cut": "line", "until": t + 0.20, "damage": damage})
    _at(t + 0.22, func() -> void:
        _to("tw", 0.0, 0.2)
        _to("yaw", -360.0 * _side, 0.22, "out"))
    _at(t + 0.46, func() -> void: _unwind())
    _will(t - 0.06, t + 0.16, "pass")


## 1 回転。相手の前で円を描く。2周目で円が寄って来て、一番近い所で斬って抜け、床を削って止まる
func _r_loop() -> void:
    var off := _flat(_root.global_position - (_mark + _front * 11.8))
    var from := atan2(off.dot(_flank()), off.dot(_front))     # 円の上の、今の角度
    var way := 1.0 if off.cross(vel).y > 0.0 else -1.0
    var hit := fposmod((PI - from) * way, TAU)                # 円の一番手前まで
    if hit < 2.2:
        hit += TAU
    if hit < 6.0:
        hit += TAU
    _side = -way
    var course := func(u: float) -> Vector3:
        var near := smoothstep(hit - 5.0, hit - 1.4, u)
        var a := from + way * minf(u, hit + 1.1)
        var r := lerpf(7.8, 6.6, near)
        var out := (_front * cos(a) + _flank() * sin(a)) * r
        var on := (_flank() * cos(a) - _front * sin(a)) * way * maxf(0.0, u - hit - 1.1) * 7.0
        return _mark + _front * lerpf(11.8, 10.0, near) + out + on
    _go(course, 21.0)
    _hold_until(0.2, _due.bind(hit))
    _spin_cut(0.62, 62.0)
    _brake(0.74)
    # 主翼を前へ突いて床を削り、後ろへ反って止まる。上体は横を向いたまま
    _at(0.84, func() -> void:
        _pose({"pitch": -24.0, "lp": 30.0, "roll": 24.0 * _side, "sp": 34.0, "sy": -40.0 * _side, "sr": -16.0 * _side, "lt": 0.0}, 0.26, "out")
        _pose({"tw": 1.0, "tip": 0.0}, 0.20))
    _stop_at(1.10, 1.5)
    _leave(2.6)
    _length = 3.0


## 2 蛇行。左右へ鋭く切り返しながら迫り、最後は前を横切って斬る
func _r_weave() -> void:
    var legs := 4
    var deep := [24.5, 19.2, 13.9, 8.6, 3.2]                       # 折り返す所の、相手からの遠さ
    var wide := [3.0, 6.6, 6.8, 6.4, 0.0]                          # 左右への振れ
    var first := _side
    var course := func(u: float) -> Vector3:
        var n := u / 10.0
        var i := clampi(int(n), 0, legs)
        var at := func(k: int) -> Vector3:
            var way := first if k % 2 == 0 else -first
            if k > legs:                                        # 前を横切って、そのまま横へ抜ける
                return _mark + _front * 5.0 - _flank() * way * 12.0
            return _mark + _front * deep[k] + _flank() * wide[k] * way
        return (at.call(i) as Vector3).lerp(at.call(i + 1), n - i)
    _go(course, 23.0, 3.0)
    _hold_until(0.2, _due.bind(legs * 10.0))
    _side = first                                               # 横切る向きへ振る
    _spin_cut(0.62, 62.0)
    _length = 1.5


## 3 走り込み斬り。まっすぐ走り込んで急に止まり、縁で2回斬って、横へ離れる
func _r_cut() -> void:
    _go(func(u: float) -> Vector3:
        # いったん奥の正面へ回り込み、そこから一直線
        return _mark + _front * maxf(1.0, 17.0 - u) + _flank() * 7.0 * _side * clampf(1.0 - u / 9.0, 0.0, 1.0), BURST)
    _hold_until(1.59, func() -> bool: return _flat(_root.global_position - _player).length() < 7.3)
    clip_time = 1.4
    _brake(1.60)
    _at(1.60, func() -> void:
        # 止まりながら、片側へ深くひねる
        _pose({"yaw": 74.0 * _side, "roll": 14.0 * _side, "pitch": -12.0, "lp": 42.0, "sy": -40.0 * _side, "sp": 14.0}, 0.34, "swell")
        _pose({"tw": 1.0, "tip": 1.7, "lt": 90.0}, 0.30))
    _slash(2.06, 74.0, -78.0, 1.7, 0.35)
    _at(2.30, func() -> void: _pose({"yaw": -96.0 * _side, "roll": -12.0 * _side, "tip": 0.25}, 0.20, "sink"))
    _slash(2.60, -96.0, 70.0, 0.25, 1.9)
    _stop_at(2.72, 0.62)
    _leave(3.34)
    _length = 3.95


## 止まった所から、横の奥へ一気に走り去る
func _leave(t: float) -> void:
    _at(t, func() -> void:
        _grip_turn = 0.0
        _pose({"yaw": 0.0, "sy": 0.0, "dig": 0.0, "y": -0.9}, 0.30)
        _to("tw", 0.0, 0.07)
        var off := _flat(_root.global_position - _mark)
        var go := 1.0 if off.dot(_flank()) > 0.0 else -1.0
        vel = (_front * 0.7 + _flank() * go).normalized() * 10.0
        var at := _root.global_position
        _go(func(u: float) -> Vector3: return at + (_front * 0.55 + _flank() * go).normalized() * u, 24.0))


## その場の斬撃。t で相手の正面を通る
func _slash(t: float, _from: float, to: float, _high: float, tip: float) -> void:
    _at(t - 0.10, func() -> void:
        fx.swish(1.5)
        var near := _flat(_player - _root.global_position).length()
        vel = _to_player() * clampf((near - 3.6) * 7.0, -4.0, 14.0)
        _to("yaw", to * _side, 0.19, "snap")
        _pose({"tip": tip, "roll": signf(to) * 12.0 * _side}, 0.17)
        _blade = {"kind": "cut", "cut": "line", "until": t + 0.08, "damage": 46.0})
    _will(t - 0.03, t + 0.06, "cut")


## 4 空中。遠くで踏み切り、体をひねりながら高い弧を描いて、平たい側で床ごと叩きつける
func _r_air() -> void:
    var jump := 0.46
    var hit := jump + 0.98
    _go(func(u: float) -> Vector3:
        return _mark + _front * maxf(4.0, 24.0 - u) + _flank() * 9.0 * _side * clampf(1.0 - u / 12.0, 0.0, 1.0), 23.0)
    _hold_until(0.2, func() -> bool: return _flat(_root.global_position - _mark).length() < 24.5 and vel.dot(_front) < -4.0)
    _at(jump - 0.24, func() -> void: _pose({"y": -2.0, "pitch": 30.0, "sp": 34.0}, 0.22, "out"))
    _at(jump, func() -> void:
        fx.touch(hub(), 1.4)
        fx.swish(0.8)
        solid = false
        _fly = hit - jump
        _to("y", 4.8, 0.60, "out")
        _pose({"roll": 360.0 * _side, "pitch": -10.0, "lp": -40.0, "sp": 10.0}, 0.74, "io")
        _to("lt", 90.0, 0.5))
    _at(jump + 0.30, func() -> void: _grip_turn = 1.0)
    _at(hit - 0.34, func() -> void:
        _val.roll = float(_val.roll) - 360.0 * _side
        _tween.erase("roll")
        _pose({"roll": 0.0, "pitch": -62.0, "lp": 46.0, "sp": -6.0}, 0.17))
    _at(hit - 0.17, func() -> void:
        fx.swish(0.7)
        _pose({"pitch": -14.0, "lp": 46.0, "sp": 26.0}, 0.17, "fall")
        _to("y", -2.55, 0.17, "fall")
        _to("dig", 1.0, 0.1)
        _blade = {"kind": "press", "cut": "face", "until": hit, "damage": 104.0})
    _at(hit, func() -> void:
        _fly = 0.0
        _riding = false
        vel = Vector3.ZERO
        _press(104.0)
        _pose({"sp": 34.0, "pitch": -12.0}, 0.10, "out"))
    _stop_at(hit + 0.10, 1.7)
    _at(hit + 0.5, func() -> void: solid = true)
    _leave(hit + 1.8)
    # 落ちる所。跳んでいる間は追い、最後の0.35秒は変えない
    _each = func() -> void:
        if clip_time < hit - 0.35:
            _spot = _player + _flat(_root.global_position - _player).normalized() * 3.3
    _will(hit - 0.05, hit + 0.04, "press")
    _length = hit + 2.2


## 平たい側が床を打つ。当たるのは、主翼の根元から先までの細長い帯
func _press(damage: float) -> void:
    var a := _flat(_actor.hip_point())
    var b := _flat(_actor.tip_point())
    var way := (b - a).normalized()
    var mid := (a + b) * 0.5 + way * 0.3
    fx.press(mid, way)
    jolts.append([mid, 1.2])
    var off := _flat(_player - mid)
    if absf(off.dot(way)) < 2.6 + SERA and absf(off.dot(way.cross(Vector3.UP))) < 1.0 + SERA and not _blade.has("spent"):
        _hurt(damage, off if off.length() > 0.1 else way, true)
    _blade = {}


# --- 毎コマ --------------------------------------------------------------

var _each := Callable()

func _clear_act() -> void:
    super._clear_act()
    _each = Callable()
    _gates.clear()
    _fly = 0.0


func _play(dt: float) -> void:
    chase.drop()                   # 盾を割った後の追撃は、試作ではまだ使わない
    if phase == "attack":
        for g: Array in _gates:
            if clip_time < g[0] and clip_time + dt >= g[0] and not g[1].call():
                clip_time = g[0] - dt - 0.0001
    if _each.is_valid() and phase == "attack":
        _each.call()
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
