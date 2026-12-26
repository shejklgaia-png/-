extends RefCounted
## 逆関節の二脚機5体の戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、いつ当たるか、どの足が着いているかは walker_kinds.gd の表にある。
## 床に範囲は描かない。当たるのは、見えている部品か弾が実際に触れた時と、砲弾がはじけたすぐ周りだけ。
const Impact = preload("res://boss_motion/impact.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Actor = preload("res://walker_gate/walker_actor.gd")
const Fire = preload("res://walker_gate/walker_fire.gd")
const SERA_RADIUS := 0.29
## 銃で狙う高さ
const CHEST := 0.95
const LINK := 0.24
const DROP_LINK := 0.5
## 歩き出しと止まりにかける時間と、歩きながら向きを変える速さ(着いている足を軸に回す)
const EASE := 0.40
const STEER := 1.5
const HURRY := 1.5
## 足踏みを始める角度と、止める角度、足踏みを回す速さの幅
const TURN_FROM := 0.26
const TURN_TO := 0.05
const TURN_PACE := Vector2(0.7, 1.7)
## 真下と見なす距離と、近すぎて下がり始める距離・下がり終える距離
const UNDER := 0.6
const CROWD := Vector2(1.3, 1.9)
## 胴で狙いを合わせる速さ。振ってよい角度は、胴や砲が脚に食い込まない範囲を機体ごとに測って kinds の twist に書いてある
const TWIST_RATE := Vector2(0.60, 0.30)
## 撃つ何秒前に狙いを止めるか
const HOLD := 0.22
## 砲身の向きから弾が外れてよい角度。胴を振れない機体の砲は、その分だけ広い
const SWERVE := {"slug": 0.09, "shell": 0.15, "stream": 0.12}
const STREAM_REACH := 24.0

var phase := "stopped"
var id := ""
var clip := "Idle"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 突っ込む、跳ぶ間。カメラは振り向かない
var passing := false
## 機体の壁を外している間
var ghost := false

var _kind: Dictionary = {}
var _root: Node3D
var _actor: Actor
var _impact := Impact.new()
var _slash := Slash.new()
var _fire: Fire
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _link_time := LINK
## 歩き(前が正、後退が負)と足踏み(左が正)の混ざり具合、足の運びの進み(1周を1とする)、待機の時刻
var _run := 0.0
var _turn := 0.0
var _gait := 0.0
var _breath := 0.0
var _turning := false
var _chasing := false
var _crowded := false
## 近ければ下がるつもりの残り秒
var _shy := 0.0
var _hop := -1
var _stretched := 0.0
var _goal := Vector3.ZERO
var _bend := 0.0
var _extra := 0.0
var _swung := PackedFloat32Array()
var _spent := PackedByteArray()
var _fired := 0
var _volleys := {}
var _next_burn := 0.0
var _burns := 0
var _edges := {}
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _slide := 0.0
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor, kind: Dictionary) -> void:
    _root = target
    _actor = actor
    _kind = kind
    _slash.name = "WalkerSlash"
    _slash.keep = 4
    _slash.strong = 0.30
    world.add_child(_slash)
    _impact.name = "WalkerImpact"
    Shots.under(_impact, actor.model)
    if not kind.arms.is_empty():
        _fire = Fire.new()
        _fire.setup(_impact, kind.arms)
        Shots.under(_fire, actor.model)
    _rng.randomize()


func begin() -> void:
    if phase == "stopped":
        phase = "wake"
        _show("Intro_Boot", 0.0)


func title() -> String:
    return "起動" if phase == "wake" else id


func stop() -> void:
    phase = "stopped"
    id = ""
    passing = false
    ghost = false
    if _root != null:
        _slash.clear()
        if _fire != null:
            _fire.quiet()


## 今の姿勢を機体へ反映する。
func pose() -> void:
    dirty = false
    var mix: Array = []
    if phase == "idle":
        # 待機に、歩きと足踏みを混ざり具合の分だけ重ねる
        mix.append(["Idle", _breath * _actor.clip_length("Idle"), 1.0 - absf(_run) - absf(_turn)])
        var walk := "Walk" if _run >= 0.0 else "Back"
        mix.append([walk, _gait * _actor.clip_length(walk), absf(_run)])
        var turn := "TurnL" if _turn >= 0.0 else "TurnR"
        mix.append([turn, _gait * _actor.clip_length(turn), absf(_turn)])
    else:
        mix.append([clip, clip_time, 1.0])
    _actor.apply_pose(mix, link)


static func _during(m: Dictionary, key: String, t: float) -> bool:
    return m.has(key) and t >= m[key].x and t <= m[key].y


## よろけない間。踏み切って宙にいる間に止めると、その場で固まって見える。
func steady() -> bool:
    return phase == "wake" or phase == "attack" and _during(_m, "steady", clip_time)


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


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    ghost = false
    _wait = pause
    _shy = 1.6 if _rng.randf() < float(_kind.shy) else 0.0
    _seek = 0.0
    _run = 0.0
    _turn = 0.0
    _breath = 0.0
    _turning = false
    _chasing = false
    _edges.clear()
    _slash.clear()
    if _fire != null:
        _fire.cease()
    _show("Idle", 0.0)


# --- 選ぶ ----------------------------------------------------------------

func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


func _range_to(goal: Vector3) -> float:
    return _floor(goal - _root.global_position).length()


## 相手の方への向きのずれ。face は、その技が当たる側(正面からの角度)。
func _gap_to(goal: Vector3, face: float = 0.0) -> float:
    return angle_difference(_root.rotation.y + face, _bearing(goal))


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var total := 0.0
    var odds := {}
    for key: String in _kind.moves:
        var m: Dictionary = _kind.moves[key]
        # 走っている相手には、当たる頃の居場所までの距離で選ぶ
        var far := _range_to(player_pos + _player_run * float(m.lead))
        if far < m.range.x or far > m.range.y or far > UNDER and absf(_gap_to(player_pos, m.get("face", 0.0))) > float(m.gap):
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.45, 0.8][mini(_recent.size() - ago, 3)]
        # 当てられる技がほかに無い時は、同じ技をもう一度出してもよい。銃は、寄る時間を多めに取ってから
        if _seek > (3.0 if m.has("shots") or m.has("stream") else 1.6):
            again = maxf(again, 0.3)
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
    # 歩きや足踏みの途中から構える時は、少し長くかけてつなぐ
    _show(_m.clip, 0.0, LINK if absf(_run) + absf(_turn) < 0.25 else 0.34)
    phase = "attack"
    _hop = -1
    _stretched = 0.0
    _bend = 0.0
    _extra = 0.0
    _fired = 0
    _volleys = {}
    _next_burn = 0.0
    _burns = 0
    _swung.resize(_m.get("pivots", []).size())
    _swung.fill(0.0)
    _spent.resize(_m.get("hits", []).size())
    _spent.fill(0)
    _edges.clear()
    _slash.clear()


# --- 動く ----------------------------------------------------------------

func _move(step: Vector3) -> void:
    _root.position.x += step.x
    _root.position.z += step.z


## 動作に書かれた道筋(動作の始まりの向きが基準)のとおりに機体を進める。
func _follow(t0: float, t: float) -> void:
    var a := _actor.travel(clip, t0)
    var b := _actor.travel(clip, t)
    _move(Vector3(b.x - a.x, 0.0, b.z - a.z).rotated(Vector3.UP, _root.rotation.y - a.y))
    _root.rotation.y += b.y - a.y


## 着いている足を軸に回る。
func _swivel(hub: Vector3, step: float) -> void:
    var from := _floor(_root.global_position) - _floor(hub)
    _move(from.rotated(Vector3.UP, step) - from)
    _root.rotation.y += step


## 歩いて寄る、下がる、足踏みで向き直る。混ざり具合はゆっくり変え、その分だけ機体を進めるので、着いた足は滑らない。
func _prowl(dt: float, player_pos: Vector3, chase: bool) -> void:
    var far := _range_to(player_pos)
    # 股の下へ入られた時は、向きを追わずに下がって間を取る
    var gap := 0.0 if far < UNDER else _gap_to(player_pos)
    var near := float(_kind.near)
    _crowded = far < (CROWD.y if _crowded else CROWD.x)
    _shy = maxf(0.0, _shy - dt)
    _chasing = chase and far > (near if _chasing else near + 0.7) and absf(gap) < (1.0 if _chasing else 0.6)
    var retreat := (_crowded or _shy > 0.0 and far < float(_kind.close)) and absf(gap) < 0.6
    _turning = not _chasing and not retreat and absf(gap) > (TURN_TO if _turning else TURN_FROM)
    var run := 1.0 if _chasing else -1.0 if retreat else 0.0
    var turn := signf(gap) if _turning else 0.0
    # 歩きと後退と足踏みは、一度止まってから移る
    if run * _run < 0.0 or _run != 0.0 and turn != 0.0 or _turn != 0.0 and run != 0.0 or turn * _turn < 0.0:
        turn = 0.0
        if _turn != 0.0 or run * _run < 0.0:
            run = 0.0
    if _run == 0.0 and _turn == 0.0:
        _gait = 0.0
    var ease := dt / EASE
    _run = move_toward(_run, run, ease)
    _turn = move_toward(_turn, turn, ease)
    if _run != 0.0:
        var walk := "Walk" if _run > 0.0 else "Back"
        # 遠く離れた相手には、足の運びを速めて追う
        var length := _actor.clip_length(walk) / (lerpf(1.0, HURRY, smoothstep(6.0, 14.0, far)) if _run > 0.0 else 1.15)
        _gait = fposmod(_gait + dt / length, 1.0)
        for row: Array in _kind.stance[walk]:
            if _gait >= float(row[1]) and _gait <= float(row[2]):
                # 歩きながら曲がるのは、片足だけで立っている間に、その足を軸にする
                _swivel(_actor.point(row[0]), clampf(gap, -STEER * dt, STEER * dt) * absf(_run))
        _move(_forward() * _actor.travel(walk, 99.0).z * absf(_run) * dt / length)
    elif _turn != 0.0:
        var side := "TurnL" if _turn > 0.0 else "TurnR"
        var pace := clampf(absf(gap) * 2.6, TURN_PACE.x, TURN_PACE.y)
        var turns := dt * pace / _actor.clip_length(side)
        _gait = fposmod(_gait + turns, 1.0)
        _root.rotation.y += _actor.travel(side, 99.0).y * absf(_turn) * turns
    _breath = fposmod(_breath + dt / _actor.clip_length("Idle"), 1.0)
    dirty = true


# --- 技 ------------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    if _tracking(t):
        _goal = player_pos + _player_run * maxf(0.0, _due_at(t) - t) * 0.9
    if _m.has("air"):
        _advance_leap(t0, t)
    else:
        _follow(t0, t)
    var pivots: Array = _m.get("pivots", [])
    for i in pivots.size():
        if t >= float(pivots[i][1]) and t0 <= float(pivots[i][2]):
            _pivot(i, pivots[i], dt)
    ghost = _during(_m, "ghost", t)
    passing = _during(_m, "through", t)
    _aim_guns(dt, t)
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## 次に当たる(弾が出る)時刻。走っている相手は、その頃の居場所を狙う。
func _due_at(t: float) -> float:
    for s: Dictionary in _m.get("shots", []):
        if t < float(s.t):
            return float(s.t) + 0.10
    return maxf(float(_m.due), minf(t + 0.25, float(_m.aim) + 0.25))


## 構えている間だけ相手を読む。aim を過ぎたら、もう追わない。続けて撃つ技は、1発ごとに撃つ少し前まで読み直す。
func _tracking(t: float) -> bool:
    if _m.has("stream"):
        return t < float(_m.stream.span.y)
    for s: Dictionary in _m.get("shots", []):
        if t < float(s.t):
            return t < float(s.t) - HOLD
    return t < float(_m.aim)


## 踏み切る瞬間ごとに、向きと距離が決まる。両足が床を離れている間だけ、道筋を伸び縮みさせる。
func _advance_leap(t0: float, t: float) -> void:
    var hops: Array = _m.air
    if _hop + 1 < hops.size() and t >= float(hops[_hop + 1].x):
        _hop += 1
        _bend = clampf(_gap_to(_goal, _m.get("face", 0.0)), -float(_m.bend), float(_m.bend))
        # 残りの跳びの長さで割り振る
        var left := 0.0
        for i in range(_hop, hops.size()):
            left += float(hops[i].y) - float(hops[i].x)
        var more := clampf(_range_to(_goal) + _actor.travel(clip, t0).z - float(_m.spot), float(_m.reach.x) - _stretched, float(_m.reach.y) - _stretched)
        _extra = more * (float(hops[_hop].y) - float(hops[_hop].x)) / left
        _stretched += _extra
    if _hop < 0 or t0 >= float(hops[_hop].y):
        _follow(t0, t)
        return
    var u0 := smoothstep(hops[_hop].x, hops[_hop].y, t0)
    var u := smoothstep(hops[_hop].x, hops[_hop].y, t)
    var way := _forward().rotated(Vector3.UP, _bend * (1.0 - u0))
    _move(way * (_extra * (u - u0) + _actor.travel(clip, t).z - _actor.travel(clip, t0).z))
    _root.rotation.y += _bend * (u - u0)


## 片足が浮いている間に、着いている足を軸にして(両足が浮いていれば体の下を軸に)、相手の方へ向きを直す。
func _pivot(i: int, row: Array, dt: float) -> void:
    var most := float(row[3])
    var span := float(row[2]) - float(row[1])
    var want := clampf(_gap_to(_goal, _m.get("face", 0.0)), -most - _swung[i], most - _swung[i])
    var step := clampf(want * (1.0 - exp(-dt * 14.0)), -most / span * dt * 1.6, most / span * dt * 1.6)
    _swivel(_actor.point(row[0]) if row[0] != "" else _root.global_position, step)
    _swung[i] += step


# --- 銃 ------------------------------------------------------------------

## 胴を少しだけ回して、次に撃つ砲を狙いの胸へ向ける。撃つ少し前に止める。
func _aim_guns(dt: float, t: float) -> void:
    var goal := Vector2.ZERO
    var twist: Vector2 = _kind.twist
    var shots: Array = _m.get("shots", [])
    if twist != Vector2.ZERO and not shots.is_empty() and shots[0].kind != "missile" and t < float(shots.back().t) + 0.05:
        var next: Dictionary = shots.back()
        for s: Dictionary in shots:
            if t < float(s.t):
                next = s
                break
        goal = _actor.aim
        if t > 0.25 and t < float(next.t) - HOLD * 0.5:
            var off := Vector2.ZERO
            for gun: Array in next.from:
                var at := _actor.whole(gun[0])
                var from := at * (gun[1] as Vector3)
                var way := (at.basis * (gun[2] as Vector3)).normalized()
                var to := _goal + Vector3.UP * CHEST - from
                off += Vector2(angle_difference(atan2(way.x, way.z), atan2(to.x, to.z)), atan2(-to.y, maxf(2.0, _floor(to).length())) - asin(clampf(-way.y, -1.0, 1.0)))
            goal = (_actor.aim + off / next.from.size()).clamp(-twist, twist)
    _actor.aim = Vector2(move_toward(_actor.aim.x, goal.x, TWIST_RATE.x * dt), move_toward(_actor.aim.y, goal.y, TWIST_RATE.y * dt))


## 砲口の位置と、砲身の向きから swerve 以内で狙いへ寄せた、弾の飛ぶ向き。
func _muzzle(gun: Array, goal: Vector3, swerve: float) -> Array:
    var at := _actor.whole(gun[0])
    var from := at * (gun[1] as Vector3)
    var way := (at.basis * (gun[2] as Vector3)).normalized()
    var want := (goal + Vector3.UP * CHEST - from).normalized()
    var off := way.angle_to(want)
    return [from, way.slerp(want, minf(1.0, swerve / off)) if off > 0.0001 else way]


## 連射の筋を、上下にだけ SWERVE 以内で相手の胸の高さへ寄せる。左右は砲身の向きのまま。
func _level(way: Vector3, from: Vector3) -> Vector3:
    var flat := _floor(way).normalized()
    var down := asin(clampf(-way.y, -1.0, 1.0))
    var want := atan2(from.y - CHEST, maxf(2.0, _floor(_goal - from).length()))
    down += clampf(want - down, -float(SWERVE["stream"]), float(SWERVE["stream"]))
    return flat * cos(down) + Vector3.DOWN * sin(down)


## 表示中の姿勢の砲口から撃つ。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func _shoot(dt: float, player_pos: Vector3, evading: bool, found: Array[Dictionary]) -> void:
    if phase == "attack":
        var shots: Array = _m.get("shots", [])
        while _fired < shots.size() and clip_time >= float(shots[_fired].t):
            var s: Dictionary = shots[_fired]
            _fired += 1
            var volley: Dictionary = _volleys.get_or_add(s.volley, {})
            var shot := {"damage": s.damage, "speed": s.get("speed", 0.0), "blast": s.get("blast", 0.0), "volley": volley}
            for gun: Array in s.from:
                var aim := _muzzle(gun, _goal, SWERVE.get(s.kind, 0.0))
                match s.kind:
                    "slug":
                        _fire.slug(aim[0], aim[1], shot)
                    "shell":
                        _fire.shell(aim[0], aim[1], shot)
                    "missile":
                        var at := _actor.whole(gun[0])
                        shot.merge({"flight": s.flight, "lock": s.lock})
                        _fire.missile(at * (gun[1] as Vector3), (at.basis * (gun[2] as Vector3)).normalized(), s.side, shot)
        var stream: Dictionary = _m.get("stream", {})
        if not stream.is_empty() and clip_time >= float(stream.span.x) and clip_time <= float(stream.span.y):
            for i in stream.guns.size():
                var gun: Array = stream.guns[i]
                var at := _actor.whole(gun[0])
                var from := at * (gun[1] as Vector3)
                var way := _level((at.basis * (gun[2] as Vector3)).normalized(), from)
                var struck := not evading and _touches(from, from + way * STREAM_REACH, player_pos, SERA_RADIUS + 0.12)
                # 当たった弾は、そこで止まって見える
                _fire.stream(str(i), from, way, stream.rate, _floor(player_pos - from).length() - 0.25 if struck else STREAM_REACH, dt)
                if struck and clip_time >= _next_burn and _burns < int(stream.most):
                    _next_burn = clip_time + float(stream.tick)
                    _burns += 1
                    found.append({"damage": stream.damage, "direction": _floor(way).normalized()})
        else:
            _fire.cease()
    else:
        _fire.cease()
    found.append_array(_fire.advance(dt, player_pos, _player_run))


# --- 当たり ----------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var ends := Geometry3D.get_closest_points_between_segments(a, b, foot + Vector3.UP * 0.29, foot + Vector3.UP * 1.71)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


## 当たる部品に沿う線(2点で1本)と、その太さ。
func _lines(parts: Array) -> Array:
    var lines := PackedVector3Array()
    var wide := PackedFloat32Array()
    for part: String in parts:
        var at := _actor.whole(part)
        for row: Array in _kind.limbs[part]:
            lines.append(at * (row[0] as Vector3))
            lines.append(at * (row[1] as Vector3))
            wide.append(row[2])
    return [lines, wide]


## 前のコマの位置から今の位置まで動く間に触れた線の番号。速い振りがすり抜けないよう、間を細かく刻む。
func _swept(before: PackedVector3Array, lines: PackedVector3Array, wide: PackedFloat32Array, foot: Vector3) -> int:
    for s in 5:
        var u := (s + 1) / 5.0
        for i in wide.size():
            if _touches(before[i * 2].lerp(lines[i * 2], u), before[i * 2 + 1].lerp(lines[i * 2 + 1], u), foot, wide[i] + SERA_RADIUS):
                return i
    return -1


## 表示中の姿勢の部品と弾で当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
## evading: 自機がステップなどで弾の筋をくぐっている
func contact(player_pos: Vector3, dt: float, evading: bool) -> Array[Dictionary]:
    _impact.advance(dt)
    var found: Array[Dictionary] = []
    var glow: Array[Vector3] = []
    var rows: Array = _m.get("hits", []) if phase == "attack" else []
    for k in rows.size():
        var row: Dictionary = rows[k]
        if not _during(row, "span", clip_time):
            _edges.erase(k)
            continue
        var now := _lines(row.parts)
        var before: PackedVector3Array = _edges.get(k, now[0])
        _edges[k] = now[0]
        if row.has("trail"):
            for tip: Array in row.trail:
                glow.append(_actor.point(tip[0], tip[1]))
                glow.append(_actor.point(tip[0], tip[2]))
        var i := _swept(before, now[0], now[1], player_pos) if _spent[k] == 0 else -1
        if i < 0:
            continue
        _spent[k] = 1
        # 機体から離れる向きに、当たった部品が動いた向きを足した方へ飛ばす
        var push := (_floor(player_pos - _root.global_position).normalized() + _floor(now[0][i * 2 + 1] - before[i * 2 + 1]).normalized()).normalized()
        found.append({"damage": row.damage, "direction": push if not push.is_zero_approx() else _forward()})
    if glow.is_empty():
        _slash.fade()
    else:
        _slash.add(glow)
    if _fire != null:
        _shoot(dt, player_pos, evading, found)
    return found


# --- よろけと撃破 ------------------------------------------------------------

## よろけ。起動中と、踏み切って宙にいる間は受け付けない。
func interrupt() -> void:
    if phase in ["stopped", "fall"] or steady():
        return
    phase = "hurt"
    id = ""
    passing = false
    ghost = false
    _edges.clear()
    _slash.clear()
    clip = ""
    _show("Hit", 0.0, 0.14)


## 撃破。突っ込んでいた勢いで少し滑りながら崩れる。
func fall() -> void:
    var air := steady() and phase == "attack"
    _slide = 4.0 if air else 0.0
    phase = "fall"
    id = ""
    passing = true
    ghost = true
    _edges.clear()
    _slash.clear()
    if _fire != null:
        _fire.clear()
    _show("Defeat", 0.0, DROP_LINK if air else LINK)


## 撃破の動作が終わるまでの秒数。
func fall_time() -> float:
    return _actor.clip_length("Defeat")


# --- 時計 ------------------------------------------------------------------

static func _curve(keys: Array, t: float) -> float:
    if t <= float(keys[0][0]):
        return keys[0][1]
    for i in range(1, keys.size()):
        if t < float(keys[i][0]):
            return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
    return keys.back()[1]


func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    var gait := _gait_clip()
    var before := gait if not gait.is_empty() else clip
    var from := _gait * _actor.clip_length(gait) if not gait.is_empty() else clip_time
    _step(dt, player_pos, stunned)
    if phase != "attack":
        _actor.aim = Vector2(move_toward(_actor.aim.x, 0.0, TWIST_RATE.x * dt), move_toward(_actor.aim.y, 0.0, TWIST_RATE.y * dt))
    if phase == "fall":
        _impact.advance(dt)
        _actor.light(_curve(_kind.blackout, clip_time))
        if _fire != null:
            _fire.settle(dt)
    var until := clip_time if clip == before and clip_time >= from else INF
    if not gait.is_empty():
        until = _gait * _actor.clip_length(gait)
        if until < from:
            from = -0.001
    for mark: Array in _kind.steps.get(before, []):
        if from < float(mark[0]) and until >= float(mark[0]) and float(mark[0]) <= _actor.clip_length(before):
            var at := _actor.point(mark[1])
            var way := _forward() * float(mark[3])
            if float(mark[2]) >= 1.0:
                _impact.strike(at, mark[2], way)
            else:
                _impact.dust(at, mark[2], way)


## 足を運んでいる時の動作の名前。混ざり具合が半分に満たない間は、足音を立てない。
func _gait_clip() -> String:
    if phase != "idle":
        return ""
    if absf(_run) > 0.5:
        return "Walk" if _run > 0.0 else "Back"
    if absf(_turn) > 0.5:
        return "TurnL" if _turn > 0.0 else "TurnR"
    return ""


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
        _slide = move_toward(_slide, 0.0, 9.0 * dt)
        _move(_forward() * _slide * dt)
        _show("Defeat", minf(clip_time + dt, _actor.clip_length("Defeat")))
        return
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    if stunned and phase not in ["hurt", "wake"] and not steady():
        return
    match phase:
        "wake":
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.35)
        "hurt":
            _follow(clip_time, clip_time + dt)
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.30)
        "idle":
            _wait -= dt
            _prowl(dt, player_pos, _wait <= 0.0)
            if _wait <= 0.0:
                _seek += dt
                if _shy <= 0.0 or _run == 0.0:
                    _decide(player_pos)
        "attack":
            _advance_attack(dt, player_pos)


func _decide(player_pos: Vector3) -> void:
    var next := _choose(player_pos)
    if not next.is_empty():
        _begin(next)
