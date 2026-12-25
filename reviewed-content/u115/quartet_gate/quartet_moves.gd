extends RefCounted
## 白い大型機4体の戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、quartet_kinds.gd の表が、いつ狙いを決め、いつ当たるかを決める。
const Cue = preload("res://quartet_gate/quartet_cue.gd")
const Actor = preload("res://quartet_gate/quartet_actor.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Gale = preload("res://quartet_gate/quartet_gale.gd")
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const SERA_RADIUS := 0.29
const LINK := 0.26
const TURN := 1.25
## 進む動作は1周で6m進む。遅く進む時は、その分だけ動作もゆっくり回す
const MOVE_STRIDE := 6.0
const MOVE_SPEED := 3.0
const BACK_SPEED := 1.8
## 足元に張り付かれた時に、浮いて間合いを取り直す後退(速さ、秒)
const HOP_BACK := 13.0
const HOP_TIME := 0.85
const HOP_LEAN := -0.16

var phase := "stopped"
var id := ""
var clip := "Intro_Boot"
var clip_time := 0.0
var link := 1.0
var lean := Vector2.ZERO
var dirty := true
## 走り抜けている間。車体の壁を外し、カメラは振り向かない
var passing := false
## 風に押される速さ(床の上)。戦闘側が相手を動かす
var push := Vector3.ZERO

var _kind: Dictionary = {}
var _root: Node3D
var _actor: Actor
var _cue: Cue
var _shots: Shots
var _gale: Gale
var _slash: Slash
var _m: Dictionary = {}
var _t0 := 0.0
var _wait := 0.0
var _hold := 0.0
var _seek := 0.0
var _gait := 0.0
var _clock := 0.0
var _link_time := LINK
var _aimed := false
var _spent := false
var _hopped := false
var _run_left := 0.0
var _speed := 0.0
var _slide := 0.0
## 狙いを決めた弾。撃つ前は fired が偽
var _marks: Array[Dictionary] = []
var _edges: Array[Vector3] = []
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor, kind: Dictionary) -> void:
    _root = target
    _actor = actor
    _kind = kind
    _cue = Cue.new()
    _cue.name = "QuartetLane"
    world.add_child(_cue)
    _shots = Shots.new()
    world.add_child(_shots)
    _gale = Gale.new()
    world.add_child(_gale)
    _slash = Slash.new()
    world.add_child(_slash)
    _rng.randomize()


func begin() -> void:
    if phase == "stopped":
        phase = "boot"
        _show("Intro_Boot", 0.0)


func title() -> String:
    return "起動" if phase == "boot" else id


func stop() -> void:
    phase = "stopped"
    id = ""
    passing = false
    push = Vector3.ZERO
    if _shots != null:
        _shots.clear()
        _marks.clear()
        _cue.hide()
        _gale.hide()
        _slash.clear()


## よろけない間。走り抜ける途中で止めると、壁の中や画面の外で固まってしまう。
func steady() -> bool:
    return phase == "boot" or phase == "hop" or passing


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


func _drop_cues() -> void:
    for mark in _marks:
        if not mark.fired:
            _shots.unmark(mark.cue)
    _marks.clear()
    _cue.hide()
    _gale.hide()
    _slash.clear()
    push = Vector3.ZERO


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    _wait = pause
    _seek = 0.0
    _speed = 0.0
    _drop_cues()
    _show("Idle", 0.0, 0.34)


# --- choosing -----------------------------------------------------------

func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


func _range_to(goal: Vector3) -> float:
    return _floor(goal - _root.global_position).length()


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出しにくくする。
func _choose(player_pos: Vector3) -> String:
    var distance := _range_to(player_pos)
    if absf(angle_difference(_root.rotation.y, _bearing(player_pos))) > 0.7:
        return ""
    var total := 0.0
    var odds := {}
    for key: String in _kind.moves:
        var m: Dictionary = _kind.moves[key]
        if distance < m.range.x or distance > m.range.y:
            continue
        # 技は2つなので、同じ技が3回は続かないようにする
        var again := 1.0
        if not _recent.is_empty() and _recent.back() == key:
            again = 0.0 if _recent.size() > 1 and _recent[-2] == key and _seek < 1.6 else 0.35
        var w := float(m.weight) * again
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
    _m = _kind.moves[key]
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()
    phase = "attack"
    _aimed = false
    _spent = false
    _hopped = false
    _hold = float((_m.wait as Vector2).y) if _m.has("wait") else 0.0
    _speed = 0.0
    _slide = 0.0
    _t0 = 0.0
    _marks.clear()
    _edges.clear()
    _show(_m.clip, 0.0)


# --- movement -----------------------------------------------------------

func _face(yaw: float, rate: float, dt: float) -> float:
    var gap := angle_difference(_root.rotation.y, yaw)
    var turn := clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * rate, dt * rate)
    _root.rotation.y += turn
    return turn / dt


func _drive(step: float) -> void:
    var p := _root.global_position + _forward() * step
    _root.position.x = p.x
    _root.position.z = p.z


func _tilt(goal: Vector2, dt: float) -> void:
    lean = lean.lerp(goal, 1.0 - exp(-dt * 8.0))
    if lean.length_squared() < 0.000004:
        lean = Vector2.ZERO


## 浮いたまま相手へ向き直り、進む・下がるを選んで、技の間合いを作る。
func _roam(dt: float, player_pos: Vector3) -> void:
    var gap := absf(angle_difference(_root.rotation.y, _bearing(player_pos)))
    var turning := _face(_bearing(player_pos), TURN, dt)
    var distance := _range_to(player_pos)
    var want := 0.0
    if gap < 0.7:
        if distance > float(_kind.far):
            want = MOVE_SPEED
        elif distance < float(_kind.near):
            want = -BACK_SPEED
    _gait = move_toward(_gait, want, 7.0 * dt)
    _drive(_gait * dt)
    _tilt(Vector2(minf(0.0, _gait) * 0.05, turning * 0.05), dt)
    if _gait > 0.35:
        _loop("Move", dt * _gait / MOVE_STRIDE * _actor.clip_length("Move"))
    else:
        _loop("Idle", dt)


func _loop(next: String, step: float) -> void:
    _show(next, fposmod((clip_time if next == clip else 0.0) + step, _actor.clip_length(next)), 0.34)


## 相手を向いたまま、浮いて後ろへ離れる。当たりはない。
func _hop() -> void:
    phase = "hop"
    _hopped = true
    _clock = 0.0
    _gait = 0.0


func _advance_hop(dt: float, player_pos: Vector3) -> void:
    _clock += dt
    _loop("Idle", dt)
    _face(_bearing(player_pos), TURN, dt)
    var u := clampf((_clock - 0.12) / HOP_TIME, 0.0, 1.0)
    var pace := sin(PI * sqrt(u))
    _tilt(Vector2(HOP_LEAN * pace, 0.0), dt)
    _drive(-HOP_BACK * pace * dt)
    if u >= 1.0:
        _idle(0.25)


# --- attacks ------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    _tilt(Vector2.ZERO, dt)
    var goal := player_pos + _player_run * float(_m.lead)
    _t0 = clip_time
    var t := _t0 + dt
    if _hold > 0.0 and t >= float(_m.wait.x):
        # 構えを保つ。相手が合図を見てから避ける時間になる
        _hold -= dt
        t = maxf(_t0, float(_m.wait.x))
    for span: Vector2 in _m.face:
        if t >= span.x and t < span.y:
            _face(_bearing(goal), 1.7, dt)
    match _m.type:
        "shots":
            for i in range(_marks.size(), _m.shots.size()):
                if t < float(_m.shots[i][0]):
                    break
                _take_aim(_m.shots[i], goal)
        "rush":
            t = _advance_rush(t, dt, player_pos)
        "sweep":
            _advance_sweep(t, player_pos)
        "gale":
            if t >= float(_m.lock) and not _aimed:
                _aimed = true
                _cue.arc(_floor(_root.global_position), _forward(), _m.radius, 1, -float(_m.half), float(_m.half))
            if t > float(_m.lit.y):
                _cue.hide()
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## 1発の落ちる所を決めて、床に円を出す。ここから先は変えない。
func _take_aim(shot: Array, goal: Vector3) -> void:
    var off: Vector2 = shot[3]
    var at := _floor(goal) + Vector3(off.x, 0.0, off.y).rotated(Vector3.UP, _root.rotation.y)
    _marks.append({"at": at, "cue": _shots.mark(at, shot[4]), "fired": false})


## 構える → 走り抜ける → 止まる。走る距離は狙いを決めた時に決まる。
func _advance_rush(t: float, dt: float, player_pos: Vector3) -> float:
    if t < float(_m.lock):
        return t
    if not _aimed:
        _aimed = true
        var away := _floor(player_pos - _root.global_position)
        _run_left = clampf(away.dot(_forward()) + float(_m.past), _m.span.x, _m.span.y)
        _cue.lane(_floor(_root.global_position), _forward(), _run_left + float(_m.front) - 1.0, _m.side, _m.side, 1.0)
    if t < float(_m.go) or _run_left <= 0.0:
        return t
    passing = true
    # 止まるのに要る距離を残して減速する
    var top := float(_m.speed)
    var brake := top * 0.24
    _speed = move_toward(_speed, top, 70.0 * dt) if _run_left > brake else maxf(0.6, top * sqrt(maxf(0.0, _run_left / brake)))
    var step := minf(_run_left, _speed * dt)
    _drive(step)
    _run_left -= step
    if _run_left <= 0.02:
        _run_left = 0.0
        passing = false
        _cue.hide()
    # 走っている間は、突き出した姿勢を保つ
    return minf(t, float(_m.hold.y)) if _run_left > brake else t


## 踏み込みながら払う。踏み込む長さは、刃の届く所に相手が来るように決める。
func _advance_sweep(t: float, player_pos: Vector3) -> void:
    if t >= float(_m.lock) and not _aimed:
        _aimed = true
        var most: Vector2 = _m.most
        _slide = clampf(_range_to(player_pos) - float(_m.reach), most.x, most.y)
        _cue.band(_floor(_root.global_position) + _forward() * _slide, _forward(), _m.band.x, _m.band.y, _m.arc.x, _m.arc.y)
    var go: Vector2 = _m.slide
    _drive(_slide * (smoothstep(go.x, go.y, t) - smoothstep(go.x, go.y, _t0)))
    if t > float(_m.lit.y):
        _cue.hide()


## 狙う部品を的へ向ける。姿勢を反映した後に呼ぶ。
func aim_parts() -> void:
    if phase != "attack" or not _m.has("aim") or _marks.is_empty() and _player_last == Vector3.INF:
        return
    var a: Dictionary = _m.aim
    var w := smoothstep(a.time.x, a.time.y, clip_time) * (1.0 - smoothstep(a.time.z, a.time.w, clip_time))
    if w <= 0.0:
        return
    for part: String in a.parts:
        var goal := _player_last
        for i in _marks.size():
            if (_m.shots[i][2] as Array).any(func(m: Array) -> bool: return m[0] == part):
                goal = _marks[i].at
                if not _marks[i].fired:
                    break
        _actor.aim(part, a.way, _floor(goal) + Vector3.UP * 0.4, w, a.limit)


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var ends := Geometry3D.get_closest_points_between_segments(a, b, foot + Vector3.UP * 0.29, foot + Vector3.UP * 1.71)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


func _result(power: int, player_pos: Vector3, from: Vector3, soft: bool = false) -> Dictionary:
    var away := _floor(player_pos - from).normalized()
    return {"damage": power, "direction": away if not away.is_zero_approx() else _forward(), "soft": soft}


func _local(p: Vector3) -> Vector3:
    var q := _floor(p - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)
    q.y = p.y
    return q


## 表示中の姿勢で弾を撃ち、当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3) -> Dictionary:
    push = Vector3.ZERO
    if phase != "attack":
        return {}
    match _m.type:
        "shots":
            for i in _marks.size():
                if not _marks[i].fired and clip_time >= float(_m.shots[i][1]):
                    _fire(i)
        "rush":
            if not _spent and passing and _speed > 5.0:
                var p := _local(player_pos)
                for box: AABB in _m.boxes:
                    if box.grow(SERA_RADIUS).has_point(p):
                        _spent = true
                        return _result(_m.damage, player_pos, _root.global_position)
        "sweep":
            return _sweep(player_pos)
        "gale":
            return _blow(player_pos)
    return {}


func _fire(i: int) -> void:
    _marks[i].fired = true
    var shot: Array = _m.shots[i]
    var from: Array[Vector3] = []
    var ways: Array[Vector3] = []
    for muzzle: Array in shot[2]:
        var tip := _actor.point(muzzle[0], muzzle[1])
        from.append(tip)
        ways.append((tip - _actor.point(muzzle[0], Vector3.ZERO)).normalized())
    _shots.fire(from, ways, _marks[i].at, {"size": _m.size, "speed": _m.speed, "arc": _m.arc,
        "blast": shot[4], "damage": shot[5], "cue": _marks[i].cue})


func _sweep(player_pos: Vector3) -> Dictionary:
    if clip_time < float(_m.lit.x) or clip_time > float(_m.lit.y):
        _edges.clear()
        _slash.fade()
        return {}
    var before := _edges
    _edges = []
    for blade: Array in _m.blades:
        _edges.append(_actor.point(blade[0], blade[1]))
        var tip := _actor.point(blade[0], blade[2])
        _edges.append(tip + (tip - _edges.back()).normalized() * float(_m.edge))
    _slash.add(_edges)
    if _spent or before.is_empty():
        return {}
    # 床の帯の外へは当てない
    var p := _local(player_pos)
    var angle := atan2(p.x, p.z)
    var far := Vector2(p.x, p.z).length()
    if far < float(_m.band.x) or far > float(_m.band.y) + 0.10 or angle < float(_m.arc.x) or angle > float(_m.arc.y):
        return {}
    for i in range(0, _edges.size(), 2):
        # 速い払いがすり抜けないよう、前のコマとの間を細かく刻む
        for s in 8:
            var u := (s + 1) / 8.0
            if _touches(before[i].lerp(_edges[i], u), before[i + 1].lerp(_edges[i + 1], u), player_pos, 0.16 + SERA_RADIUS):
                _spent = true
                return _result(_m.damage, player_pos, _root.global_position)
    return {}


## 風。扇の中にいる間は押され、決めた時刻ごとに少しずつ削られる。
func _blow(player_pos: Vector3) -> Dictionary:
    var lit: Vector2 = _m.lit
    var power := smoothstep(lit.x, lit.x + 0.25, clip_time) * (1.0 - smoothstep(lit.y - 0.2, lit.y, clip_time))
    var from: Array[Vector3] = []
    for fan: Array in _m.fans:
        from.append(_actor.point(fan[0], fan[1]))
    _gale.blow(from, _floor(_root.global_position), _root.rotation.y, _m.radius, _m.half, power, clip_time)
    if power <= 0.0:
        return {}
    var p := _local(player_pos)
    if Vector2(p.x, p.z).length() > float(_m.radius) + 0.10 or absf(atan2(p.x, p.z)) > float(_m.half):
        return {}
    push = _floor(player_pos - _root.global_position).normalized() * float(_m.push) * power
    for tick: float in _m.ticks:
        if _t0 < tick and clip_time >= tick:
            return _result(_m.damage, player_pos, _root.global_position, true)
    return {}


# --- being hit ----------------------------------------------------------

## よろけ。起動中、離れる途中、走り抜けている間は受け付けない。
func interrupt() -> void:
    if phase == "stopped" or phase == "fall" or steady():
        return
    phase = "hurt"
    id = ""
    _gait = 0.0
    _drop_cues()
    clip = ""
    _show("Hit", 0.0)


func fall() -> void:
    phase = "fall"
    id = ""
    passing = true
    _drop_cues()
    _shots.clear()
    _show("Defeat", 0.0, 0.4)


## 撃破の動作が終わるまでの秒数。
func fall_time() -> float:
    return _actor.clip_length("Defeat")


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> Array[Dictionary]:
    var hits: Array[Dictionary] = []
    if phase == "stopped" or dt <= 0.0:
        return hits
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    if phase == "fall":
        _speed = move_toward(_speed, 0.0, 30.0 * dt)
        _drive(_speed * dt)
        _tilt(Vector2.ZERO, dt)
        _show("Defeat", minf(clip_time + dt, _actor.clip_length("Defeat")))
        return hits
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    for s in _shots.advance(dt):
        if player_pos.y < 1.2 and _floor(player_pos).distance_to(_floor(s.goal)) <= float(s.blast) + 0.10:
            hits.append(_result(s.damage, player_pos, _root.global_position))
    if stunned and phase == "idle":
        _tilt(Vector2.ZERO, dt)
        _loop("Idle", dt)
        return hits
    match phase:
        "boot", "hurt":
            _tilt(Vector2.ZERO, dt)
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.4)
        "idle":
            _wait -= dt
            _roam(dt, player_pos)
            if _wait <= 0.0:
                _seek += dt
                if _range_to(player_pos) < float(_kind.hop) and not _hopped:
                    _hop()
                    return hits
                var next := _choose(player_pos)
                if not next.is_empty():
                    _gait = 0.0
                    _begin(next)
                elif _seek > 1.4:
                    _hopped = false
        "hop":
            _advance_hop(dt, player_pos)
        "attack":
            _advance_attack(dt, player_pos)
    return hits
