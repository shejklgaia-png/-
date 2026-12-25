extends RefCounted
## パラディンの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、下の表が、いつ狙いを決め、いつ当たるかを決める。
const Cue = preload("res://quartet_gate/quartet_cue.gd")
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Actor = preload("res://paladin_gate/paladin_actor.gd")
const Light = preload("res://paladin_gate/paladin_light.gd")
const SERA_RADIUS := 0.29
const LINK := 0.24
## 宙にいる所から倒れる時は、ゆっくりつなぐ
const DROP_LINK := 0.5
const TURN := 1.5
## 足踏みは1周で30度、歩行は1周で3.2m。進む速さに合わせて動作を回す
const TURN_STEP := 0.5236
const WALK_STRIDE := 3.2
const WALK_SPEED := 2.6
const FAR := 6.0
const RUSH := 20.0
## 足元に張り付かれた時に、翼で後ろへ飛び退いて間合いを取り直す(速さ、秒、選ぶ割合)
const GLIDE := 13.0
const GLIDE_TIME := 0.9
const GLIDE_ODDS := 0.5
const WAVE_SPEED := 26.0
const RING_TIME := 0.22
## 突進で当たる範囲(機体から見た箱)。前の端は剣先
const RAM := AABB(Vector3(-1.5, 0.0, -1.2), Vector3(3.0, 3.4, 6.5))

## 時刻はすべて動作の中の秒。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  aim   この時刻で向きと狙いが決まり、床に合図が出る
##  hold  構えのまま溜める所(時刻、秒)
##  lit   当たる間 / again 2振り目が当たる間 / land 床に着く時刻
##  reach 届く距離 / inner 剣が頭上を通り、当たらない距離 / fan 当たる向きの範囲(左が+)
##  stop  剣が落ちる所までの距離 / go 進んでよい距離の範囲 / blast 円の半径 / wave 床の波が届く距離(機体の中心から)
##  wait  飛び出す時刻 / past 相手を通り過ぎる距離 / span 飛ぶ距離の範囲 / brake 止まるのにかける秒
##  shots 光弾ごとの [狙いを決める, 撃つ, 撃つ翼]
const MOVES := {
    "二連斬り": {"clip": "Attack_Slash", "range": Vector2(0.0, 6.0), "weight": 1.3, "rest": 0.7, "lead": 0.1,
        "aim": 0.30, "hold": Vector2(0.60, 0.45), "lit": Vector2(0.72, 0.93), "again": Vector2(1.30, 1.55),
        "reach": 5.6, "fan": Vector2(-1.15, 1.15), "damage": 22},
    "大薙ぎ": {"clip": "Attack_Sweep", "range": Vector2(3.4, 8.0), "weight": 1.2, "rest": 0.8,
        "aim": 0.34, "hold": Vector2(0.72, 0.62), "lit": Vector2(0.80, 1.10), "inner": 3.6, "reach": 7.8,
        "fan": Vector2(-1.55, 1.40), "damage": 30},
    "跳躍叩きつけ": {"clip": "Attack_HeavySlam", "range": Vector2(4.8, 15.0), "weight": 1.1, "rest": 0.8, "lead": 0.25,
        "aim": 0.40, "hold": Vector2(0.46, 0.34), "land": 1.40, "stop": 3.9, "go": Vector2(0.4, 11.5), "blast": 3.1,
        "wave": 12.5, "damage": 38},
    "突進突き": {"clip": "Dash", "range": Vector2(9.5, 40.0), "weight": 1.0, "rest": 0.7, "lead": 0.25,
        "aim": 0.50, "wait": 1.10, "past": 4.5, "span": Vector2(10.0, 32.0), "brake": 0.5, "damage": 34},
    "翼の光弾": {"clip": "Attack_WingShot", "range": Vector2(6.5, 26.0), "weight": 1.0, "rest": 0.7, "lead": 0.25,
        "aim": 1.95, "blast": 1.45, "damage": 15, "shots": [
            [0.60, 1.10, "lamp_L"], [0.80, 1.30, "lamp_R"], [1.00, 1.50, "lamp_L"],
            [1.20, 1.70, "lamp_R"], [1.40, 1.90, "lamp_L"], [1.60, 2.10, "lamp_R"]]},
    "翼の衝撃波": {"clip": "Attack_WingBurst", "range": Vector2(0.0, 4.6), "weight": 0.9, "rest": 0.8,
        "aim": 0.12, "hold": Vector2(0.60, 0.50), "land": 0.83, "reach": 5.8, "damage": 26},
}
## 跳躍で前へ進む割合(動作の中の秒、割合)
const LEAP := [Vector2(0.52, 0.0), Vector2(0.80, 0.20), Vector2(1.20, 0.72), Vector2(1.40, 1.0)]

var phase := "stopped"
var id := ""
var clip := "Intro"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 跳んでいる間と飛び抜けている間。車体の壁を外し、カメラは振り向かない
var passing := false

var _root: Node3D
var _actor: Actor
var _cue: Cue
var _ring: Cue
var _path: Cue
var _slash: Slash
var _light: Light
var _shots: Shots
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _gait := 0.0
var _clock := 0.0
var _hold := 0.0
var _link_time := LINK
var _aimed := false
var _spent := false
var _second := false
var _crowded := false
var _goal := Vector3.ZERO
var _travel := 0.0
var _run_left := 0.0
var _speed := 0.0
var _wave := -1.0
var _burst := -1.0
var _marks: Array[Dictionary] = []
var _edge := PackedVector3Array()
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _cue = _floor_cue(world, "PaladinCue")
    _path = _floor_cue(world, "PaladinPath")
    _ring = _floor_cue(world, "PaladinShock")
    _slash = Slash.new()
    _slash.name = "PaladinSlash"
    world.add_child(_slash)
    _light = Light.new()
    world.add_child(_light)
    _shots = Shots.new()
    _shots.name = "PaladinShots"
    world.add_child(_shots)
    _rng.randomize()


func _floor_cue(world: Node3D, key: String) -> Cue:
    var cue := Cue.new()
    cue.name = key
    world.add_child(cue)
    return cue


func begin() -> void:
    if phase == "stopped":
        phase = "boot"
        _show("Intro", 0.0)


func title() -> String:
    return "起動" if phase == "boot" else id


func stop() -> void:
    phase = "stopped"
    id = ""
    passing = false
    if _cue != null:
        _drop_effects()
        _shots.clear()
        _ring.hide()


## よろけない間。宙や突進の途中で止めると、その場で浮いたまま固まってしまう。
func steady() -> bool:
    return phase == "boot" or phase == "glide" or clip == "Dash" or clip == "Attack_HeavySlam" and clip_time > 0.50 and clip_time < 1.44


static func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)


func _forward() -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)


func _show(next: String, time: float, blend: float = LINK) -> void:
    if next != clip:
        _actor.capture_link()
        link = 0.0
        _link_time = blend
        clip = next
    clip_time = time
    dirty = true


func _drop_effects() -> void:
    _cue.hide()
    _path.hide()
    _slash.clear()
    _light.clear()
    _wave = -1.0
    _burst = -1.0
    _edge.clear()
    # まだ撃っていない光弾の印だけを消す。飛んでいる弾はそのまま着弾する
    for mark in _marks:
        if not mark.fired:
            _shots.unmark(mark.cue)
    _marks.clear()


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    _wait = pause
    _seek = 0.0
    _speed = 0.0
    _drop_effects()
    _show("Idle", 0.0, 0.3)


# --- choosing -----------------------------------------------------------

## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var distance := _floor(player_pos - _root.global_position).length()
    var gap := absf(angle_difference(_root.rotation.y, _bearing(player_pos)))
    var total := 0.0
    var odds := {}
    for key: String in MOVES:
        var m: Dictionary = MOVES[key]
        if distance < m.range.x or distance > m.range.y:
            continue
        # 衝撃波は全周に当たるので、背中に回られていても出せる
        if key != "翼の衝撃波" and gap > 0.6:
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.45, 0.8][mini(_recent.size() - ago, 3)]
        # 足元では使える技が2つだけなので、間を置けば続けて出してよい
        if again <= 0.0 and distance < 3.4 and _seek > 1.2:
            again = 0.5
        var w := float(m.weight) * again
        if key == "翼の衝撃波" and gap > 1.2:
            w *= 2.5
        if w > 0.0:
            odds[key] = w
            total += w
    var roll := _rng.randf() * total
    for key: String in odds:
        roll -= odds[key]
        if roll <= 0.0:
            return key
    return ""


func _begin(key: String) -> void:
    id = key
    _m = MOVES[key]
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()
    phase = "attack"
    _aimed = false
    _spent = false
    _second = false
    _clock = 0.0
    _speed = 0.0
    _travel = 0.0
    _hold = float(_m.hold.y) if _m.has("hold") else 0.0
    _show(_m.clip, 0.0, 0.36 if key == "突進突き" else LINK)


# --- movement -----------------------------------------------------------

func _face(yaw: float, rate: float, dt: float) -> float:
    var gap := angle_difference(_root.rotation.y, yaw)
    var turn := clampf(gap * (1.0 - exp(-dt * 8.0)), -dt * rate, dt * rate)
    _root.rotation.y += turn
    return turn / dt


func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


func _drive(step: float) -> void:
    var p := _root.global_position + _forward() * step
    _root.position.x = p.x
    _root.position.z = p.z


## 相手へ向き直りながら、歩く・足踏みで回るを選び、技の間合いを作る。
func _walk(dt: float, player_pos: Vector3) -> void:
    var gap := absf(angle_difference(_root.rotation.y, _bearing(player_pos)))
    var turning := _face(_bearing(player_pos), TURN, dt)
    var distance := _floor(player_pos - _root.global_position).length()
    _gait = move_toward(_gait, WALK_SPEED if gap < 0.7 and distance > FAR else 0.0, 8.0 * dt)
    _drive(_gait * dt)
    if _gait > 0.35:
        _loop("Walk", dt * _gait / WALK_STRIDE)
    elif absf(turning) > 0.25 or clip == "Turn" and absf(turning) > 0.08:
        # 左へ回る足踏みを、右へ回る時は逆に進める
        _loop("Turn", dt * signf(turning) * clampf(absf(turning), 0.4, TURN) / TURN_STEP)
    else:
        _loop("Idle", dt / _actor.clip_length("Idle"))


## 繰り返す動作を、1周を1とした量だけ進める。
func _loop(next: String, turns: float) -> void:
    var length := _actor.clip_length(next)
    _show(next, fposmod((clip_time if next == clip else 0.0) + turns * length, length), 0.26)


## 相手を向いたまま、翼で低く浮いて後ろへ飛び退く。当たりはない。
func _advance_glide(dt: float, player_pos: Vector3) -> void:
    _clock += dt
    var u := clampf((_clock - 0.10) / GLIDE_TIME, 0.0, 1.0)
    var step := GLIDE * sin(PI * sqrt(u)) * dt
    _loop("Back", dt / _actor.clip_length("Back"))
    _face(_bearing(player_pos), TURN, dt)
    _drive(-step)
    if u >= 1.0:
        _idle(0.2)


# --- attacks ------------------------------------------------------------

static func _share(path: Array, t: float) -> float:
    for i in range(1, path.size()):
        if t < path[i].x:
            return lerpf(path[i - 1].y, path[i].y, maxf(0.0, (t - path[i - 1].x) / (path[i].x - path[i - 1].x)))
    return 1.0


func _advance_attack(dt: float, player_pos: Vector3) -> void:
    if id == "突進突き":
        _advance_rush(dt, player_pos)
        return
    var t0 := clip_time
    var step := dt
    if _hold > 0.0 and t0 >= float(_m.hold.x):
        # 構えのまま、わずかに動き続ける
        _hold -= dt
        step = dt * 0.08
    var t := t0 + step
    var goal := player_pos + _player_run * float(_m.get("lead", 0.0))
    if t < float(_m.aim):
        _face(_bearing(goal), 1.6 if id == "翼の光弾" else 2.2, dt)
    elif not _aimed:
        _aimed = true
        _goal = _floor(goal)
        _commit()
    match id:
        "翼の光弾":
            for i in range(_marks.size(), _m.shots.size()):
                if t < float(_m.shots[i][0]):
                    break
                _marks.append({"at": _floor(goal), "cue": _shots.mark(_floor(goal), _m.blast), "fired": false})
        "跳躍叩きつけ":
            _drive(_travel * (_share(LEAP, t) - _share(LEAP, t0)))
            passing = t > 0.56 and t < float(_m.land)
            if t0 < float(_m.land) and t >= float(_m.land):
                _wave = float(_m.stop)
                _ring.shock(_strike(), _m.blast)
        "翼の衝撃波":
            if t0 < float(_m.land) and t >= float(_m.land):
                _burst = 0.0
    if t >= _actor.clip_length(clip):
        _crowded = _floor(player_pos - _root.global_position).length() < 4.0
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## 叩きつけた剣が落ちる所。
func _strike() -> Vector3:
    return _floor(_root.global_position) + _forward() * float(_m.stop)


## 向きと狙いが決まった瞬間。ここから先は変えない。
func _commit() -> void:
    var here := _floor(_root.global_position)
    match id:
        "二連斬り":
            _cue.arc(here, _forward(), _m.reach, 1, _m.fan.x, _m.fan.y)
        "大薙ぎ":
            _cue.band(here, _forward(), _m.inner, _m.reach, _m.fan.y, _m.fan.x)
        "跳躍叩きつけ":
            _travel = clampf((_goal - here).length() - float(_m.stop), _m.go.x, _m.go.y)
            var strike := here + _forward() * (_travel + float(_m.stop))
            _cue.arc(strike, _forward(), _m.blast, 1, 0.0, TAU)
            _path.lane(strike + _forward() * float(_m.blast), _forward(), float(_m.wave) - float(_m.stop) - float(_m.blast),
                Light.WAVE_HALF, Light.WAVE_HALF, 0.7)
        "翼の衝撃波":
            _cue.arc(here, _forward(), _m.reach, 1, 0.0, TAU)


## 低く構えて浮く → 剣を突き出して飛び抜ける → 止まる。
func _advance_rush(dt: float, player_pos: Vector3) -> void:
    _clock += dt
    _loop("Dash", dt / _actor.clip_length("Dash"))
    if _clock < float(_m.aim):
        _face(_bearing(player_pos + _player_run * float(_m.lead)), 2.0, dt)
        return
    if not _aimed:
        _aimed = true
        var away := _floor(player_pos - _root.global_position)
        _run_left = clampf(away.dot(_forward()) + float(_m.past), _m.span.x, _m.span.y)
        _cue.lane(_floor(_root.global_position), _forward(), _run_left + RAM.end.z - 0.9, RAM.end.x, -RAM.position.x, 1.2)
    if _clock < float(_m.wait):
        # 飛び出す前に、わずかに身を引く
        _drive(-1.4 * dt * sin(PI * clampf((_clock - float(_m.aim)) / (float(_m.wait) - float(_m.aim)), 0.0, 1.0)))
        return
    passing = true
    # 止まるのに要る距離を残して減速する
    var stop: float = RUSH * float(_m.brake) * 0.5
    _speed = move_toward(_speed, RUSH, 80.0 * dt) if _run_left > stop else maxf(0.0, RUSH * sqrt(maxf(0.0, _run_left / stop)))
    var step := minf(_run_left, _speed * dt)
    _drive(step)
    _run_left -= step
    if _run_left <= 0.05:
        _idle(float(_m.rest))


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


## 折れ線が、前のコマの位置から今の位置まで動く間に相手へ触れたか。速い振りがすり抜けないよう細かく刻む。
func _swept(line: PackedVector3Array, foot: Vector3, radius: float) -> bool:
    var before := _edge
    _edge = line
    if before.size() != line.size():
        before = line
    for s in 8:
        var u := (s + 1) / 8.0
        for i in line.size() - 1:
            if _touches(before[i].lerp(line[i], u), before[i + 1].lerp(line[i + 1], u), foot, radius + SERA_RADIUS):
                return true
    return false


func _result(player_pos: Vector3, from: Vector3) -> Dictionary:
    _spent = true
    var push := _floor(player_pos - from).normalized()
    return {"damage": _m.damage, "direction": push if not push.is_zero_approx() else _forward()}


## 表示中の姿勢で当たりを調べ、光を剣と翼に合わせる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    var hits: Array[Dictionary] = []
    for s in _shots.advance(dt):
        if player_pos.y < 1.2 and _floor(player_pos).distance_to(_floor(s.goal)) <= float(s.blast) + 0.10:
            var push := _floor(player_pos - s.goal).normalized()
            hits.append({"damage": s.damage, "direction": push if not push.is_zero_approx() else _forward()})
    if phase != "attack":
        return hits
    var hit := {}
    match id:
        "二連斬り":
            hit = _cut(player_pos)
        "大薙ぎ":
            hit = _mow(player_pos)
        "跳躍叩きつけ":
            hit = _slam(player_pos, dt)
        "突進突き":
            if not _spent and passing and _speed > 5.0 and _bumps(RAM, player_pos):
                hit = _result(player_pos, _root.global_position)
        "翼の光弾":
            for i in _marks.size():
                if not _marks[i].fired and clip_time >= float(_m.shots[i][1]):
                    _fire(i)
        "翼の衝撃波":
            hit = _spread(player_pos, dt)
    if not hit.is_empty():
        hits.append(hit)
    return hits


func _bumps(box: AABB, player_pos: Vector3) -> bool:
    var p := _floor(player_pos - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)
    p.y = player_pos.y
    return box.grow(SERA_RADIUS).has_point(p)


## 床の合図の扇の中にいるか。振り始めと振り終わりの剣は、合図の外では当てない。
func _within(player_pos: Vector3) -> bool:
    if _floor(player_pos - _root.global_position).length() < float(_m.get("inner", 0.0)) - 0.10:
        return false
    var side := angle_difference(_root.rotation.y, _bearing(player_pos))
    return side > float(_m.fan.x) - 0.06 and side < float(_m.fan.y) + 0.06


## 二連斬り。剣の下に引く光の面ごと、右上から左下、左から右へ払う。1振りごとに1回ずつ当たる。
func _cut(player_pos: Vector3) -> Dictionary:
    var first: bool = clip_time >= _m.lit.x and clip_time <= _m.lit.y
    var later: bool = clip_time >= _m.again.x and clip_time <= _m.again.y
    if not first and not later:
        _edge.clear()
        _slash.fade()
        if clip_time > _m.again.y:
            _cue.hide()
        return {}
    if later and not _second:
        _second = true
        _spent = false
    var here := _floor(_root.global_position)
    var tip := _actor.point("tip")
    var out := _floor(tip - here).normalized()
    var root := here + out * 1.0 + Vector3.UP * 1.15
    var end := here + out * float(_m.reach) + Vector3.UP * clampf(tip.y, 0.6, 1.9)
    _slash.add([root, end, _actor.point("grip").lerp(tip, 0.4), tip])
    if _swept([root, end], player_pos, 0.10) and _within(player_pos) and not _spent:
        return _result(player_pos, here)
    return {}


## 大薙ぎ。剣と、剣先から水平に伸びる光の刃。懐では剣が頭上を通る。
func _mow(player_pos: Vector3) -> Dictionary:
    if clip_time < float(_m.hold.x) or clip_time > float(_m.lit.y) + 0.14:
        _light.clear()
        _slash.fade()
        _edge.clear()
        return {}
    var here := _floor(_root.global_position)
    var grip := _actor.point("grip")
    var tip := _actor.point("tip")
    var out := _floor(tip - here).normalized()
    var open := smoothstep(float(_m.lit.x) - 0.10, float(_m.lit.x) + 0.03, clip_time) * (1.0 - smoothstep(float(_m.lit.y), float(_m.lit.y) + 0.14, clip_time))
    var far := lerpf(_floor(tip - here).length() + 0.05, float(_m.reach), open)
    var end := here + out * far + Vector3.UP * lerpf(tip.y, 1.0, open)
    _light.blade([grip.lerp(tip, 0.25), tip, end])
    if clip_time < _m.lit.x or clip_time > _m.lit.y:
        _slash.fade()
        if clip_time > _m.lit.y:
            _cue.hide()
            _edge.clear()
        return {}
    _slash.add([grip.lerp(tip, 0.55), end])
    if _swept([grip, tip, end], player_pos, 0.14) and _within(player_pos) and not _spent:
        return _result(player_pos, here)
    return {}


## 跳躍叩きつけ。剣が落ちた所の円と、そこから前へ走る波。どちらか1回だけ当たる。
func _slam(player_pos: Vector3, dt: float) -> Dictionary:
    if clip_time > 1.18 and clip_time < float(_m.land) + 0.02:
        _slash.add([_actor.point("grip").lerp(_actor.point("tip"), 0.3), _actor.point("tip")])
    else:
        _slash.fade()
    if _wave < 0.0:
        return {}
    var here := _floor(_root.global_position)
    if _cue.visible:
        _cue.hide()
        if not _spent and player_pos.y < 1.0 and _floor(player_pos - _strike()).length() <= float(_m.blast) + 0.10:
            return _result(player_pos, _strike())
    var back := _wave
    _wave = minf(_wave + WAVE_SPEED * dt, _m.wave)
    _light.wave(here + _forward() * _wave, _forward(), 1.0 - smoothstep(float(_m.wave) - 1.8, float(_m.wave), _wave))
    var p := _floor(player_pos - here).rotated(Vector3.UP, -_root.rotation.y)
    var struck: bool = not _spent and player_pos.y < 1.2 and absf(p.x) <= Light.WAVE_HALF + 0.12 and p.z >= back - 0.5 and p.z <= _wave + 0.35
    if _wave >= float(_m.wave):
        _wave = -1.0
        _path.hide()
        _light.clear()
    return _result(player_pos, here) if struck else {}


## 翼の衝撃波。足元から外へ広がる輪が、通り過ぎる時に当たる。
func _spread(player_pos: Vector3, dt: float) -> Dictionary:
    if _burst < 0.0:
        return {}
    var here := _floor(_root.global_position)
    var back := _reach_of(_burst)
    _burst += dt
    var now := _reach_of(_burst)
    var fade := 1.0 - smoothstep(RING_TIME, RING_TIME + 0.16, _burst)
    _light.ring(here, now, fade)
    if _burst > RING_TIME + 0.16:
        _burst = -1.0
        _cue.hide()
        _light.clear()
    var gap := _floor(player_pos - here).length()
    if not _spent and player_pos.y < 1.4 and gap <= now + 0.10 and gap >= back - 1.0 and _burst > 0.0:
        return _result(player_pos, here)
    return {}


func _reach_of(age: float) -> float:
    var u := clampf(age / RING_TIME, 0.0, 1.0)
    return lerpf(0.8, float(_m.reach), 1.0 - (1.0 - u) * (1.0 - u))


## 翼の灯りから、床の円へ光弾を1つ飛ばす。
func _fire(i: int) -> void:
    _marks[i].fired = true
    var from: Array[Vector3] = [_actor.point(_m.shots[i][2])]
    var ways: Array[Vector3] = [(_forward() * 0.4 + Vector3.UP).normalized()]
    _shots.fire(from, ways, _marks[i].at, {"size": 0.26, "speed": 26.0, "arc": 0.45,
        "blast": _m.blast, "damage": _m.damage, "cue": _marks[i].cue})


# --- being hit ----------------------------------------------------------

## よろけ。起動中、跳躍の空中、突進と飛び退きの間は受け付けない。
func interrupt() -> void:
    if phase == "stopped" or phase == "fall" or steady():
        return
    phase = "hurt"
    id = ""
    passing = false
    _gait = 0.0
    _drop_effects()
    clip = ""
    _show("Hit", 0.0)


## 撃破。宙にいる時は、降りながら崩れ落ちる。
func fall() -> void:
    var high := clip == "Dash" or clip == "Back" or clip == "Attack_HeavySlam" and passing
    phase = "fall"
    id = ""
    passing = true
    _drop_effects()
    _shots.clear()
    _show("Defeat", 0.0, DROP_LINK if high else LINK)


## 撃破の動作が終わるまでの秒数の目安。
func fall_time() -> float:
    return _actor.clip_length("Defeat")


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    _ring.advance_shock(dt)
    if phase == "fall":
        _speed = move_toward(_speed, 0.0, 30.0 * dt)
        _drive(_speed * dt)
        _show("Defeat", minf(clip_time + dt, _actor.clip_length("Defeat")))
        return
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    if stunned and phase != "hurt" and not steady():
        return
    match phase:
        "boot", "hurt":
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.35)
        "idle":
            _wait -= dt
            _walk(dt, player_pos)
            if _wait <= 0.0:
                if _crowded:
                    _crowded = false
                    if _floor(player_pos - _root.global_position).length() < 4.0 and _rng.randf() < GLIDE_ODDS:
                        phase = "glide"
                        _clock = 0.0
                        _gait = 0.0
                        _show("Back", 0.0, 0.26)
                        return
                _seek += dt
                var next := _choose(player_pos)
                if not next.is_empty():
                    _gait = 0.0
                    _begin(next)
        "glide":
            _advance_glide(dt, player_pos)
        "attack":
            _advance_attack(dt, player_pos)
