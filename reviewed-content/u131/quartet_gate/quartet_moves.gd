extends RefCounted
## 白い大型機4体の戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、いつ狙いを決め、いつ当たるかは quartet_kinds.gd の表にある。
## 床に範囲は描かない。当たるのは、見えている刃・機体・弾・板切れが実際に触れた時だけ。
const Actor = preload("res://quartet_gate/quartet_actor.gd")
const Kinds = preload("res://quartet_gate/quartet_kinds.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Gale = preload("res://quartet_gate/quartet_gale.gd")
const Drones = preload("res://quartet_gate/quartet_drones.gd")
const Spikes = preload("res://quartet_gate/quartet_spikes.gd")
const Jets = preload("res://quartet_gate/quartet_jets.gd")
const SERA_RADIUS := 0.29
const LINK := 0.26
const TURN := 1.1
## 浮遊砲の光弾と、突っ込むのをやめて向きを決める早さ
const DART := {"size": 0.15, "speed": 26.0, "arc": 0.0, "blast": 0.35, "damage": 6}
const DIVE_LOCK := 0.06
const DIVE_TIME := 0.42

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
var _shots := Shots.new()
var _slash := Slash.new()
var _spikes := Spikes.new()
var _gale: Gale
var _jets: Jets
var _drones: Drones
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _beat := 0.0
var _side := 1.0
var _dt := 0.0
var _link_time := LINK
var _aimed := false
var _spent := false
var _hopped := false
## 狙う所。向きを決めた後は動かさない
var _mark := Vector3.ZERO
## 動作に書かれた前進に掛ける割合。踏み込みと突進の長さを相手に合わせる
var _stretch := 1.0
var _fired := 0
var _next_hit := 0.0
var _hits := 0
## 機体の速さと、今押している力
var _drift := Vector3.ZERO
var _thrust := Vector3.ZERO
var _edges: Array[PackedVector3Array] = []
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor, kind: Dictionary) -> void:
    _root = target
    _actor = actor
    _kind = kind
    world.add_child(_slash)
    _slash.keep = 4
    _shots.join(actor.model)
    Shots.under(_spikes, actor.model)
    if kind.has("drones"):
        _drones = Drones.new()
    if kind.has("ports"):
        _jets = Jets.new(kind.ports)
        Shots.under(_jets, actor.model)
    if kind.has("haze") or kind.moves.has("ファンの送風"):
        _gale = Gale.new()
        Shots.under(_gale, actor.model)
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
    if _root != null:
        _shots.clear()
        _slash.clear()
        _spikes.clear()
        if _gale != null:
            _gale.clear()


## よろけない間。走り抜ける途中で止めると、壁の中や画面の外で固まってしまう。
func steady() -> bool:
    return phase == "boot" or phase == "hop" or passing


static func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)


## 機体から見た位置(床の上)を、戦場の位置へ。
func _out(local: Vector3) -> Vector3:
    return _floor(_root.global_position) + local.rotated(Vector3.UP, _root.rotation.y)


func _show(next: String, time: float, blend: float = LINK) -> void:
    if next != clip:
        _actor.capture_link()
        link = 0.0
        _link_time = blend
        clip = next
    clip_time = time
    dirty = true


func _drop_effects() -> void:
    _slash.clear()
    _edges.clear()
    _spikes.recall()
    if _drones != null and _flock_out():
        _drones.recall(_actor)
    push = Vector3.ZERO


func _idle(pause: float) -> void:
    phase = "idle"
    _drop_effects()
    id = ""
    passing = false
    _wait = pause
    _seek = 0.0
    if _rng.randf() < 0.45:
        _side = -_side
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
    _stretch = 1.0
    _fired = 0
    _hits = 0
    _next_hit = 0.0
    _edges.clear()
    if _drones != null:
        _drones.begin(_player_last if _player_last.is_finite() else _out(Vector3(0.0, 0.0, Drones.MARK)))
    _show(_m.clip, 0.0)


# --- movement -----------------------------------------------------------

func _face(yaw: float, rate: float, dt: float) -> void:
    var gap := angle_difference(_root.rotation.y, yaw)
    _root.rotation.y += clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * rate, dt * rate)


## 欲しい速さとの差で先に機体を倒し、倒した分だけ押される。止まる時は逆へ起きる。
func _fly(dt: float, want: Vector3) -> void:
    var f: Dictionary = _kind.fly
    var need := ((want - _drift) * float(f.pull)).limit_length(float(f.push))
    _thrust = _thrust.lerp(need, 1.0 - exp(-dt * float(f.tilt)))
    _drift += _thrust * dt
    _root.position.x += _drift.x * dt
    _root.position.z += _drift.z * dt
    var force := (_thrust * float(f.lean) + _drift * 0.010).rotated(Vector3.UP, -_root.rotation.y)
    lean = lean.lerp(Vector2(force.z, force.x), 1.0 - exp(-dt * 7.0))


## 相手へ向き直り、技の間合いを作る。横への動き方が、機体ごとの性格になる。
func _roam(dt: float, player_pos: Vector3) -> void:
    var f: Dictionary = _kind.fly
    var away := _floor(player_pos - _root.global_position)
    var far := away.length()
    var ahead := away / maxf(0.01, far)
    var want := Vector3.ZERO
    _face(_bearing(player_pos), TURN, dt)
    _beat += dt
    if absf(angle_difference(_root.rotation.y, _bearing(player_pos))) < 0.9 and far > 0.3:
        if far > float(_kind.far):
            want = ahead * minf(float(f.speed), 0.8 + (far - float(_kind.far)) * 1.4)
        elif far < float(_kind.near):
            want = -ahead * minf(float(f.back), 0.6 + (float(_kind.near) - far) * 1.2)
        if fmod(_beat, float(f.beat.x)) < float(f.beat.y):
            want += Vector3.UP.cross(ahead) * _side * float(f.side)
    _fly(dt, want)
    # 前へ流れている間だけ、脚と腕を後ろへ流した姿勢にする
    var pace := _drift.dot(Vector3.BACK.rotated(Vector3.UP, _root.rotation.y))
    _loop("Move" if pace > (0.6 if clip == "Move" else 1.2) else "Idle", dt)


func _loop(next: String, step: float) -> void:
    _show(next, fposmod((clip_time if next == clip else 0.0) + step, _actor.clip_length(next)), 0.45)


## 動作に書かれた道筋の差だけ機体を進める。向きを決めた後の前進は、相手までの距離に合わせて伸び縮みさせる。
func _follow(t0: float, t: float) -> void:
    var a := _actor.travel(clip, t0)
    var b := _actor.travel(clip, t)
    var step := Vector3(b.x - a.x, 0.0, (b.z - a.z) * _stretch).rotated(Vector3.UP, _root.rotation.y - a.y)
    _root.position.x += step.x
    _root.position.z += step.z
    _root.rotation.y += b.y - a.y


## 相手を向いたまま、浮いて後ろへ離れる。当たりはない。
func _advance_hop(dt: float, player_pos: Vector3) -> void:
    var t := clip_time + dt
    if t < 0.20:
        _face(_bearing(player_pos), TURN, dt)
    _follow(clip_time, t)
    _fly(dt, Vector3.ZERO)
    _floor_dust(clip_time, t)
    if t >= _actor.clip_length(clip):
        _idle(0.25)
    else:
        _show(clip, t)


# --- attacks ------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    if _aimed and _m.has("top"):
        # 遠い相手への走りが速くなりすぎないよう、動作の時計を遅らせる
        var run := absf(_actor.travel(clip, t).z - _actor.travel(clip, t0).z) * _stretch
        t = t0 + dt * minf(1.0, float(_m.top) * dt / maxf(0.0001, run))
    if not _aimed:
        _mark = _floor(player_pos + _player_run * float(_m.get("lead", 0.0)))
        if t < float(_m.aim):
            _face(_bearing(_mark), float(_m.get("turn", 1.9)), dt)
        else:
            _aimed = true
            if _m.has("reach"):
                var span: Vector2 = _m.reach[1]
                _stretch = clampf(_range_to(_mark) + float(_m.reach[0]), span.x, span.y) / _actor.travel(clip, 99.0).z
    _follow(t0, t)
    _fly(dt, Vector3.ZERO)
    _floor_dust(t0, t)
    passing = _m.has("through") and t >= _m.through.x and t <= _m.through.y
    if _drones != null and id == "浮遊砲の斉射":
        for i in 4:
            if t < float(_m.dive[i]) - DIVE_LOCK:
                # 半分は、相手が走る先へ突っ込む
                _drones.chase(i, _floor(player_pos + _player_run * (0.30 if i % 2 == 1 else 0.0)), dt)
    if t < _actor.clip_length(clip):
        _show(clip, t)
    else:
        _idle(float(_m.rest))


func _flock_out() -> bool:
    return id == "浮遊砲の斉射" and clip_time > 0.30 and clip_time < 5.40


## 動作に合わせた、床の土ぼこりと破片。
func _floor_dust(t0: float, t: float) -> void:
    for c: Array in _kind.dust.get(clip, []):
        if t0 < float(c[0]) and t >= float(c[0]) and not (c.size() > 4 and _drones.astray()):
            var at := _out(Vector3(c[1].x, 0.0, c[1].y))
            if c.size() > 3 and c[3]:
                _shots.strike(at, c[2])
            else:
                _shots.dust(at, c[2])
    if _kind.get("skid", {}).has(clip):
        var s: Array = _kind.skid[clip]
        if t > float(s[0]) and t < float(s[1]) and int(t0 / 0.07) != int(t / 0.07):
            var step := _actor.travel(clip, t) - _actor.travel(clip, t0)
            var way := Vector3(step.x, 0.0, step.z).rotated(Vector3.UP, _root.rotation.y - _actor.travel(clip, t).y).normalized()
            for i in range(3, s.size()):
                _shots.dust(_out(Vector3(s[i].x, 0.0, s[i].y)), float(s[2]) * (1.0 - 0.6 * (t - float(s[0])) / (float(s[1]) - float(s[0]))), way * 0.6)


static func _curve(keys: Array, t: float) -> float:
    if t <= float(keys[0][0]):
        return keys[0][1]
    for i in range(1, keys.size()):
        if t < float(keys[i][0]):
            return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
    return keys.back()[1]


func _level(table: String, rest: float) -> float:
    var rows: Dictionary = _kind.get(table, {})
    return _curve(rows[clip], clip_time) if rows.has(clip) else rest


## 姿勢を反映した後に呼ぶ。砲と角を狙いへ向け、離れて動く部品と炎を置く。
func settle() -> void:
    if phase == "attack" and _m.has("lay"):
        var a: Vector4 = _m.lay
        var w := smoothstep(a.x, a.y, clip_time) * (1.0 - smoothstep(a.z, a.w, clip_time))
        for part: Array in _m.points:
            _actor.aim(part[0], part[1], _mark + Vector3.UP * float(_m.high), w, float(_m.limit))
    if _drones != null:
        for spot in _drones.settle(_actor, _root, _flock_out(), _drift, _dt):
            _shots.strike(_floor(spot), 0.6)
    for news in _spikes.advance(_actor, _dt):
        if news.has("stab"):
            _shots.strike(news.stab, 0.8, _floor(news.way) * 0.5)
    if _jets != null:
        _jets.advance(_actor, _level("jets", 0.0) if phase != "stopped" else 0.0, _dt)


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, radius: float) -> bool:
    var ends := Geometry3D.get_closest_points_between_segments(a, b, _player_last + Vector3.UP * 0.29, _player_last + Vector3.UP * 1.71)
    return ends[0].distance_squared_to(ends[1]) <= (radius + SERA_RADIUS) * (radius + SERA_RADIUS)


func _result(power: int, way: Vector3, soft: bool = false) -> Dictionary:
    var away := _floor(way).normalized()
    if away.is_zero_approx():
        away = Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)
    return {"damage": power, "direction": away, "soft": soft}


## 表示中の姿勢で弾を撃ち、当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    var hits: Array[Dictionary] = []
    push = Vector3.ZERO
    _player_last = player_pos
    for s in _shots.advance(dt, player_pos):
        hits.append(_result(s.damage, s.push))
    if _gale != null:
        var struck := _gale.advance(dt, _touches)
        _next_hit -= dt
        if struck and _next_hit <= 0.0 and phase == "attack" and _m.type == "gale" and _hits < int(_m.most):
            _hits += 1
            _next_hit = float(_m.gap)
            hits.append(_result(_m.damage, player_pos - _root.global_position, true))
    if phase != "attack":
        return hits
    match _m.type:
        "body":
            _ram(player_pos, hits)
        "drones":
            _swarm(hits)
        "horns":
            _harpoon(player_pos, hits)
        "guns":
            if _fired < _m.shots.size() and clip_time >= float(_m.shots[_fired][0]):
                var shot: Array = _m.shots[_fired]
                _fired += 1
                _shoot(shot[1], _mark if _m.has("lay") else _floor(player_pos + _player_run * float(shot[2])))
        "gale":
            _blow(player_pos, dt)
    return hits


func _shoot(sides: Array, goal: Vector3) -> void:
    var from: Array[Vector3] = []
    var ways: Array[Vector3] = []
    for side: String in sides:
        var barrel: Array = Kinds.MUZZLES[side]
        from.append(_actor.point(barrel[0], barrel[1]))
        ways.append((_actor.whole(barrel[0]).basis * Kinds.CANNON_WAY).normalized())
    _shots.fire(from, ways, goal, _m.shell)


## 大角。2本が同時に飛び出し、床に刺さり、1本ずつ巻き戻される。
func _harpoon(player_pos: Vector3, hits: Array[Dictionary]) -> void:
    if _fired == 0 and clip_time >= float(_m.fire):
        _fired = 1
        _spikes.fire(_actor, _mark, _root.rotation.y)
        for part: String in Spikes.PARTS.values():
            _shots.burst(_actor.socket(part).origin, 0.75, _mark - _actor.socket(part).origin)
    for side: String in _m.pull:
        if clip_time >= float(_m.pull[side].x):
            _spikes.pull(side, _m.pull[side].y)
    if not _spent and _spikes.hit(_touches):
        _spent = true
        hits.append(_result(_m.damage, player_pos - _root.global_position))


## 刃や機体の線が、前のコマの位置から今の位置まで動く間に相手へ触れたか。速い動きがすり抜けないよう細かく刻む。
func _ram(player_pos: Vector3, hits: Array[Dictionary]) -> void:
    var span: Vector2 = _m.hits
    if clip_time < span.x or clip_time > span.y:
        _edges.clear()
        _slash.fade()
        return
    var before := _edges
    _edges = []
    var glow: Array[Vector3] = []
    for e: Array in _m.edges:
        _edges.append(PackedVector3Array([_actor.point(e[0], e[2]), _actor.point(e[0], e[3])]))
        if e[4]:
            # 残光は刃先の側だけに引く。刃の通った面をすべて光らせると、範囲の印に見えてしまう
            glow.append(_edges[-1][0].lerp(_edges[-1][1], 0.72))
            glow.append(_edges[-1][1])
    if not glow.is_empty():
        _slash.add(glow)
    if _spent or before.is_empty():
        return
    for s in 8:
        var u := (s + 1) / 8.0
        for k in _edges.size():
            if _touches(before[k][0].lerp(_edges[k][0], u), before[k][1].lerp(_edges[k][1], u), float(_m.edges[k][1])):
                _spent = true
                # 機体から離れる向きに、当たった所が動いた向きを足した方へ飛ばす
                hits.append(_result(_m.damage, _floor(player_pos - _root.global_position).normalized() + _floor(_edges[k][1] - before[k][1]).normalized()))
                return


## 浮遊砲。1機ずつ撃ち、間を置いて、機体ごと突っ込む。
func _swarm(hits: Array[Dictionary]) -> void:
    if _fired < 4 and clip_time >= float(_m.volley[_fired]):
        var nose := _drones.nose(_actor, _fired)
        var chest := _player_last + Vector3.UP
        var way := (chest - nose).normalized()
        # 胸を通り、その先の床ではじける
        _shots.fire([nose], [way], nose + way * (nose.y - 0.05) / maxf(0.15, -way.y), DART)
        _fired += 1
    for i in 4:
        var since := clip_time - float(_m.dive[i])
        if _drones.ram(_actor, i, since >= 0.0 and since <= DIVE_TIME, _touches):
            hits.append(_result(_m.damage, _drones.goals[i] - _root.global_position))


## 風。吸う間は少し引かれ、吐く間は押し戻される。どちらも、砂ぼこりが流れている所だけ。
func _blow(player_pos: Vector3, dt: float) -> void:
    var suck: Vector2 = _m.suck
    var blow: Vector2 = _m.blow
    var mouths: Array[Vector3] = []
    for fan: Array in Kinds.FANS:
        mouths.append(_actor.point(fan[0], fan[1]))
    var yaw := _root.rotation.y
    var middle := (mouths[0] + mouths[1]) * 0.5
    var away := _floor(player_pos - _root.global_position).normalized()
    var power := smoothstep(suck.x, suck.y, clip_time)
    if power > 0.0 and clip_time < suck.y + 0.06:
        _gale.draw_in(mouths, yaw, power, dt)
        push = -away * float(_m.draw) * power * Gale.inside(player_pos, middle, yaw)
    power = smoothstep(blow.x, blow.x + 0.12, clip_time) * (1.0 - smoothstep(blow.y - 0.15, blow.y + 0.10, clip_time))
    if power > 0.0:
        _gale.blow(mouths, yaw, power, clampf(_range_to(player_pos) + 2.5, 7.0, Gale.REACH), dt)
        # 風が届くまでの分だけ遅れて押される
        var late := smoothstep(0.0, 0.10, clip_time - blow.x - _range_to(player_pos) / Gale.SPEED)
        push = away * float(_m.push) * power * late * Gale.inside(player_pos, middle, yaw)


# --- being hit ----------------------------------------------------------

## よろけ。起動中、離れる途中、走り抜けている間は受け付けない。
func interrupt() -> void:
    if phase == "stopped" or phase == "fall" or steady():
        return
    phase = "hurt"
    _drop_effects()
    id = ""
    clip = ""
    _show("Hit", 0.0, 0.10)


func fall() -> void:
    phase = "fall"
    passing = true
    # 離れている浮遊砲はその場に落ち、刺さった角は抜けないまま残る
    _slash.clear()
    _edges.clear()
    push = Vector3.ZERO
    if _drones != null and (_flock_out() or _drones.astray()):
        _drones.drop(_actor)
    id = ""
    _show("Defeat", 0.0, 0.30)


## 撃破の動作が終わるまでの秒数。
func fall_time() -> float:
    return _actor.clip_length("Defeat")


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    _dt = dt
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    match phase:
        "boot", "hurt", "fall":
            var t := minf(clip_time + dt, _actor.clip_length(clip))
            _floor_dust(clip_time, t)
            _fly(dt, Vector3.ZERO)
            if phase == "fall":
                lean = lean.lerp(Vector2.ZERO, 1.0 - exp(-dt * 6.0))
                # 決着の後は、当たりを調べる側が呼ばれない
                _shots.advance(dt, Vector3.DOWN * 99.0)
                if _gale != null:
                    _gale.advance(dt, func(_a: Vector3, _b: Vector3, _r: float) -> bool: return false)
            _show(clip, t)
            if phase != "fall" and t >= _actor.clip_length(clip):
                _idle(0.4)
        "idle":
            if stunned:
                _fly(dt, Vector3.ZERO)
                _loop("Idle", dt)
            else:
                _wait -= dt
                _roam(dt, player_pos)
                if _wait <= 0.0:
                    _seek += dt
                    _decide(player_pos)
        "hop":
            _advance_hop(dt, player_pos)
        "attack":
            _advance_attack(dt, player_pos)
    if _kind.get("haze", {}).has(clip) and clip_time > _kind.haze[clip].x and clip_time < _kind.haze[clip].y and int(clip_time / 0.08) != int((clip_time - dt) / 0.08):
        for barrel: Array in Kinds.MUZZLES.values():
            _gale.vent(_actor.point(barrel[0], barrel[1]))


func _decide(player_pos: Vector3) -> void:
    if _range_to(player_pos) < float(_kind.hop) and not _hopped:
        # 足元に張り付かれたら、浮いて間合いを取り直す
        phase = "hop"
        _hopped = true
        _show("Back", 0.0)
        return
    var next := _choose(player_pos)
    if not next.is_empty():
        _begin(next)
    elif _seek > 1.4:
        _hopped = false
