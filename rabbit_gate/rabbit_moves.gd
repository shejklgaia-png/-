extends RefCounted
## 光輪の兎と菱刃の兎の戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、いつ狙いを決め、いつ当たるかは rabbit_kinds.gd の表にある。
## 床に範囲は描かない。当たるのは、見えている前足・頭・刃・足・光輪が実際に触れた時だけ。
const Impact = preload("res://boss_motion/impact.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Jets = preload("res://quartet_gate/quartet_jets.gd")
const Actor = preload("res://rabbit_gate/rabbit_actor.gd")
const Kinds = preload("res://rabbit_gate/rabbit_kinds.gd")
const SERA_RADIUS := 0.29
const SERA_EYES := 1.35
const LINK := 0.26
## 宙にいる所から崩れる時は、ゆっくりつなぐ
const DROP_LINK := 0.5
## 走り出しと止まりにかける時間と、宙にいる間に走る向きを変える速さ
const EASE := 0.40
const STEER := 2.6
const HURRY := 1.7
## 足踏みを始める角度と、止める角度、足踏みを回す速さの幅
const TURN_FROM := 0.32
const TURN_TO := 0.10
const TURN_PACE := Vector2(0.8, 1.9)
## 光輪の輪の半径と太さ、輪をたどる点の数
const RING := 1.36
const RING_THICK := 0.17
const RING_POINTS := 12

var phase := "stopped"
var id := ""
var clip := "Idle"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 跳ぶ、駆け抜ける間。カメラは振り向かない
var passing := false
## 機体の壁を外している間
var ghost := false

var _kind: Dictionary = {}
var _root: Node3D
var _actor: Actor
var _impact := Impact.new()
var _slash := Slash.new()
var _jets: Jets
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _link_time := LINK
var _elapsed := 0.0
## 走りと足踏み(左が正)の混ざり具合、足の運びの進み(1周を1とする)、待機の時刻
var _run := 0.0
var _turn := 0.0
var _gait := 0.0
var _breath := 0.0
var _turning := false
var _chasing := false
## 近ければ跳び退くつもりか。休みに入るたびに決める
var _shy := false
var _hopped := false
var _aimed := false
## 踏み切った時に決めた、残りの向きのずれと、伸ばす距離
var _bend := 0.0
var _extra := 0.0
var _swung := PackedFloat32Array()
var _spent := PackedByteArray()
var _slide := 0.0
var _edges := {}
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor, kind: Dictionary) -> void:
    _root = target
    _actor = actor
    _kind = kind
    _slash.name = "RabbitSlash"
    _slash.keep = 4
    world.add_child(_slash)
    _impact.name = "RabbitImpact"
    Shots.under(_impact, actor.model)
    if kind.has("ports"):
        _jets = Jets.new(kind.ports)
        Shots.under(_jets, actor.model)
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


## 今の姿勢を機体へ反映する。
func pose() -> void:
    dirty = false
    var mix: Array = []
    if phase == "idle":
        # 待機に、走りと足踏みを混ざり具合の分だけ重ねる
        mix.append(["Idle", _breath * _actor.clip_length("Idle"), 1.0 - _run - absf(_turn)])
        mix.append(["Move", _gait * _actor.clip_length("Move"), _run])
        mix.append(["Turn" if _turn >= 0.0 else "TurnR", _gait * _actor.clip_length("Turn"), absf(_turn)])
    else:
        mix.append([clip, clip_time, 1.0])
    _actor.apply_pose(mix, link, _elapsed)
    if _jets != null:
        _jets.advance(_actor, _curve(_kind.jets[clip], clip_time) if phase in ["attack", "wake"] and _kind.jets.has(clip) else 0.0, _elapsed)
    _elapsed = 0.0


static func _curve(keys: Array, t: float) -> float:
    if t <= float(keys[0][0]):
        return keys[0][1]
    for i in range(1, keys.size()):
        if t < float(keys[i][0]):
            return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
    return keys.back()[1]


static func _during(m: Dictionary, key: String, t: float) -> bool:
    return m.has(key) and t >= m[key].x and t <= m[key].y


## よろけない間。宙で止めると、その場で固まって見える。
func steady() -> bool:
    return phase == "wake" or phase == "hop" or phase == "attack" and _during(_m, "steady", clip_time)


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
    _shy = _rng.randf() < 0.3
    _seek = 0.0
    _run = 0.0
    _turn = 0.0
    _breath = 0.0
    _turning = false
    _chasing = false
    _edges.clear()
    _slash.clear()
    _show("Idle", 0.0)


# --- choosing -----------------------------------------------------------

func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


func _range_to(goal: Vector3) -> float:
    return _floor(goal - _root.global_position).length()


func _gap_to(goal: Vector3) -> float:
    return angle_difference(_root.rotation.y, _bearing(goal))


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    # 逃げていく相手には、届く頃の距離で選ぶ
    var far := _range_to(player_pos)
    far += maxf(0.0, _player_run.dot(_floor(player_pos - _root.global_position).normalized())) * 0.6
    var gap := absf(_gap_to(player_pos))
    var total := 0.0
    var odds := {}
    for key: String in _kind.moves:
        var m: Dictionary = _kind.moves[key]
        if far < m.range.x or far > m.range.y or gap > m.gap:
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.6, 1.0][mini(_recent.size() - ago, 3)]
        var w := float(m.weight) * again
        if w > 0.0:
            odds[key] = w
            total += w
    var roll := _rng.randf() * total
    for key: String in odds:
        roll -= odds[key]
        if roll <= 0.0:
            return key
    # 逃げ続ける相手や、回り込み続ける相手には、同じ技でも跳んで追う
    if _seek > 1.8:
        for key: String in _kind.moves:
            var m: Dictionary = _kind.moves[key]
            if m.has("air") and far >= m.range.x and far <= m.range.y and gap < 1.5:
                return key
    return ""


func _begin(key: String) -> void:
    id = key
    _m = _kind.moves[key]
    _remember(key)
    # 走りや足踏みの途中から構える時は、少し長くかけてつなぐ
    _show(_m.clip, 0.0, LINK if _run + absf(_turn) < 0.25 else 0.36)
    phase = "attack"
    _hopped = false
    _aimed = false
    _bend = 0.0
    _extra = 0.0
    _swung.resize(_m.get("pivots", []).size())
    _swung.fill(0.0)
    _spent.resize(_m.hits.size())
    _spent.fill(0)
    _edges.clear()
    _slash.clear()
    _actor.orbit = Vector2(1.0, 0.0)


func _remember(key: String) -> void:
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()


func _hop() -> void:
    # 跳び退いた後なら、前と同じ技をまた出してよい
    _remember("hop")
    phase = "hop"
    id = ""
    _hopped = true
    _show("Back", 0.0, 0.20)


# --- movement -----------------------------------------------------------

func _move(step: Vector3) -> void:
    _root.position.x += step.x
    _root.position.z += step.z


## 動作に書かれた道筋(動作の始まりの向きが基準)のとおりに機体を進める。
func _follow(t0: float, t: float) -> void:
    var a := _actor.travel(clip, t0)
    var b := _actor.travel(clip, t)
    _move(Vector3(b.x - a.x, 0.0, b.z - a.z).rotated(Vector3.UP, _root.rotation.y - a.y))
    _root.rotation.y += b.y - a.y


## 走って寄る、足踏みで向き直る。混ざり具合はゆっくり変え、その分だけ機体を進めるので、着いた足は滑らない。
func _prowl(dt: float, player_pos: Vector3, chase: bool) -> void:
    var gap := _gap_to(player_pos)
    var far := _range_to(player_pos)
    var near := float(_kind.near)
    _chasing = chase and far > (near if _chasing else near + 1.2) and absf(gap) < (1.2 if _chasing else 0.7)
    _turning = not _chasing and absf(gap) > (TURN_TO if _turning else TURN_FROM)
    var run := 1.0 if _chasing else 0.0
    var turn := signf(gap) if _turning else 0.0
    # 走りと足踏み、右回りと左回りは、一度止まってから移る
    if _run > 0.0 and turn != 0.0 or _turn != 0.0 and run > 0.0 or turn * _turn < 0.0:
        turn = 0.0
        if _turn != 0.0:
            run = 0.0
    if _run == 0.0 and run > 0.0:
        _gait = _kind.start
    elif _turn == 0.0 and turn != 0.0 and _run == 0.0:
        _gait = 0.0
    var ease := dt / EASE
    _run = move_toward(_run, run, ease)
    _turn = move_toward(_turn, turn, ease)
    if _run > 0.0:
        # 遠く離れた相手には、足の運びを速めて追う
        var length := _actor.clip_length("Move") / lerpf(1.0, HURRY, smoothstep(9.0, 18.0, far))
        _gait = fposmod(_gait + dt / length, 1.0)
        for span: Vector2 in _kind.airy:
            if _gait >= span.x and _gait <= span.y:
                # 走りながら曲がるのは、足が全部床から離れている間だけ
                _root.rotation.y += clampf(gap, -STEER * dt, STEER * dt) * _run
        _move(_forward() * _actor.travel("Move", 99.0).z * _run * dt / length)
    elif _turn != 0.0:
        var pace := clampf(absf(gap) * 2.4, TURN_PACE.x, TURN_PACE.y)
        var turns := dt * pace / _actor.clip_length("Turn")
        _gait = fposmod(_gait + turns, 1.0)
        _root.rotation.y += _actor.travel("Turn", 99.0).y * _turn * turns
    _breath = fposmod(_breath + dt / _actor.clip_length("Idle"), 1.0)
    dirty = true


func _watch(dt: float, player_pos: Vector3) -> void:
    _elapsed += dt
    _actor.gaze = player_pos + Vector3.UP * SERA_EYES
    # 構えの間も相手を見る。踏み切ったら、動作の中の頭の動きに任せる
    var see := phase == "idle" or phase == "attack" and not _aimed
    _actor.gaze_weight = move_toward(_actor.gaze_weight, 1.0 if see else 0.0, dt * 3.5)


# --- attacks ------------------------------------------------------------

static func _within(t: float, span: Vector2) -> float:
    return smoothstep(span.x, span.y, t)


## 宙にいる間の進み具合(0〜1)。動作の前進に合わせ、踏み切りの直後だけ緩める。
func _flight(t: float) -> float:
    var air: Vector2 = _m.air
    var a := _actor.travel(clip, air.x).z
    var p := clampf((_actor.travel(clip, clampf(t, air.x, air.y)).z - a) / (_actor.travel(clip, air.y).z - a), 0.0, 1.0)
    return (p * p / 0.5 if p < 0.25 else p - 0.125) / 0.875


func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    var goal := player_pos + _player_run * float(_m.lead)
    if _m.has("chase"):
        # まっすぐ後ろへ逃げる分は余計に読む。横へ走れば避けられる
        var away := _floor(player_pos - _root.global_position).normalized()
        goal += away * maxf(0.0, _player_run.dot(away)) * (float(_m.chase) - float(_m.lead))
    if _m.has("air"):
        _advance_leap(t0, t, goal)
    else:
        _follow(t0, t)
        var pivots: Array = _m.get("pivots", [])
        for i in pivots.size():
            if t >= float(pivots[i][1]) and t0 <= float(pivots[i][2]):
                _pivot(i, pivots[i], goal, dt)
        if _m.has("ring") and not _aimed and t >= float(_m.ring.aim):
            _aimed = true
            var out: Vector2 = _m.ring.out
            var back := 2.2
            _actor.orbit = Vector2(clampf((_range_to(goal) + back) / (float(_m.ring.spot) + back), out.x, out.y), clampf(_gap_to(goal), -0.7, 0.7))
        elif not _aimed and t >= float(_m.hits[0].span.x) - 0.15:
            _aimed = not _m.has("ring")
    ghost = _during(_m, "ghost", t)
    passing = _during(_m, "through", t)
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## 踏み切る瞬間に、向きと距離が決まる。狙った先へまっすぐ跳びながら、着くまでに体をそちらへ回す。
func _advance_leap(t0: float, t: float, goal: Vector3) -> void:
    if not _aimed and t >= _m.air.x:
        _aimed = true
        if _m.has("off"):
            var across := _floor(goal - _root.global_position).normalized().cross(Vector3.UP)
            goal += across * float(_m.off) * (1.0 if _gap_to(goal) >= 0.0 else -1.0)
        var gap := _gap_to(goal)
        _bend = gap if absf(gap) < 1.6 else 0.0
        _extra = clampf(_range_to(goal) + _actor.travel(clip, t0).z - float(_m.spot), _m.reach.x, _m.reach.y)
    if not _aimed:
        _follow(t0, t)
        return
    var way := _forward().rotated(Vector3.UP, _bend * (1.0 - _within(t0, _m.spin)))
    _move(way * (_extra * (_flight(t) - _flight(t0)) + _actor.travel(clip, t).z - _actor.travel(clip, t0).z))
    _root.rotation.y += _bend * (_within(t, _m.spin) - _within(t0, _m.spin))


## 床に着いている足を軸にして、相手の方へ踏み込む向きを直す。
func _pivot(i: int, row: Array, goal: Vector3, dt: float) -> void:
    var span := float(row[2]) - float(row[1])
    var want := clampf(_gap_to(goal), -float(row[3]) - _swung[i], float(row[3]) - _swung[i])
    var step := clampf(want * (1.0 - exp(-dt * 14.0)), -float(row[3]) / span * dt * 1.5, float(row[3]) / span * dt * 1.5)
    var hub := _floor(_actor.point(row[0]))
    var from := _floor(_root.global_position) - hub
    _move(from.rotated(Vector3.UP, step) - from)
    _root.rotation.y += step
    _swung[i] += step


func _advance_hop(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    _follow(t0, t)
    # 跳んでいる間に、相手の方へ向き直る
    if t > 0.42 and t < 0.80:
        _root.rotation.y += clampf(_gap_to(player_pos), -1.8 * dt, 1.8 * dt)
    if t >= _actor.clip_length(clip):
        _idle(0.10)
    else:
        _show(clip, t)


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var ends := Geometry3D.get_closest_points_between_segments(a, b, foot + Vector3.UP * 0.29, foot + Vector3.UP * 1.71)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


## 当たる部品に沿う線(2点で1本)と、その太さ。
func _lines(edges: Array) -> Array:
    var lines := PackedVector3Array()
    var wide := PackedFloat32Array()
    for word: String in edges:
        var rows: Array = []
        var sides := ""
        match word:
            "head":
                rows = Kinds.HALO_HEAD
            "bust":
                rows = Kinds.BLADE_BUST
            "ring":
                var at := _actor.whole("Halo")
                for k in RING_POINTS:
                    for n: int in [k, k + 1]:
                        var turn := TAU * n / RING_POINTS
                        lines.append(at * (Vector3(cos(turn), sin(turn), 0.0) * RING))
                    wide.append(RING_THICK)
            _:
                rows = Kinds.LIMB[word.get_slice(":", 0)]
                sides = word.get_slice(":", 1)
        if sides.is_empty():
            for one: Array in rows:
                lines.append_array([_actor.point(one[0], one[1]), _actor.point(one[0], one[2])])
                wide.append(one[3])
        for side in sides:
            var flip := Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
            for one: Array in rows:
                lines.append_array([_actor.point(one[0] + "_" + side, one[1] * flip), _actor.point(one[0] + "_" + side, one[2] * flip)])
                wide.append(one[3])
    return [lines, wide]


## 前のコマの位置から今の位置まで動く間に触れた線の番号。速い振りがすり抜けないよう、間を細かく刻む。
func _swept(before: PackedVector3Array, lines: PackedVector3Array, wide: PackedFloat32Array, foot: Vector3) -> int:
    for s in 6:
        var u := (s + 1) / 6.0
        for i in wide.size():
            if _touches(before[i * 2].lerp(lines[i * 2], u), before[i * 2 + 1].lerp(lines[i * 2 + 1], u), foot, wide[i] + SERA_RADIUS):
                return i
    return -1


## 表示中の姿勢の部品で当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    _impact.advance(dt)
    var found: Array[Dictionary] = []
    var glow: Array[Vector3] = []
    var rows: Array = _m.hits if phase == "attack" else []
    for k in rows.size():
        var row: Dictionary = rows[k]
        if not _during(row, "span", clip_time):
            _edges.erase(k)
            continue
        var now := _lines(row.edges)
        var before: PackedVector3Array = _edges.get(k, now[0])
        _edges[k] = now[0]
        _trail(row.edges, now[0], glow)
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
    return found


## 残光は、刃の先の側と、光輪の外側の縁だけに引く。
func _trail(edges: Array, lines: PackedVector3Array, glow: Array[Vector3]) -> void:
    var word: String = edges[0]
    if word.begins_with("blade:"):
        for i in word.get_slice(":", 1).length():
            # 1本の腕につき、刃・前腕・手の順ではなく、語ごとに並ぶ。刃は最初の語なので先頭から続く
            glow.append(lines[i * 2].lerp(lines[i * 2 + 1], 0.70))
            glow.append(lines[i * 2 + 1])
    elif word == "ring":
        var at := _actor.whole("Halo")
        var side := at.basis.orthonormalized().inverse() * _forward().cross(Vector3.UP)
        side = Vector3(side.x, side.y, 0.0).normalized()
        for way: float in [-1.0, 1.0]:
            glow.append(at * (side * way * 1.18))
            glow.append(at * (side * way * 1.50))


# --- being hit ----------------------------------------------------------

## よろけ。起動中、宙にいる間、駆け抜ける間は受け付けない。飛んでいる光輪は背中へ戻る。
func interrupt() -> void:
    if phase in ["stopped", "fall"] or steady():
        return
    phase = "hurt"
    id = ""
    passing = false
    ghost = false
    _edges.clear()
    _slash.clear()
    _actor.recall_halo()
    clip = ""
    _show("Hit", 0.0, 0.16)


## 撃破。走っていた勢いで滑りながら崩れる。飛んでいる光輪はその場で落ちる。
func fall() -> void:
    var air := steady() and phase != "wake"
    _slide = 6.0 if air and phase == "attack" else 0.0
    _actor.drop_halo()
    phase = "fall"
    id = ""
    passing = true
    ghost = true
    _edges.clear()
    _slash.clear()
    _show("Defeat", 0.0, DROP_LINK if air else LINK)


## 撃破の動作が終わるまでの秒数。
func fall_time() -> float:
    return _actor.clip_length("Defeat")


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    var gait := "" if phase != "idle" else "Move" if _run > 0.5 else "Turn" if _turn > 0.5 else "TurnR" if _turn < -0.5 else ""
    var before := gait if not gait.is_empty() else clip
    var from := _gait * _actor.clip_length(gait) if not gait.is_empty() else clip_time
    _step(dt, player_pos, stunned)
    _watch(dt, player_pos)
    if phase == "fall":
        _impact.advance(dt)
        _actor.light(_curve(_kind.blackout, clip_time))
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


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
        _slide = move_toward(_slide, 0.0, 13.0 * dt)
        _move(_forward() * _slide * dt)
        _show("Defeat", minf(clip_time + dt, _actor.clip_length("Defeat")))
        return
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    if stunned and phase not in ["hurt", "wake"] and not steady():
        return
    match phase:
        "wake", "hurt":
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.35)
        "hop":
            _advance_hop(dt, player_pos)
        "idle":
            _wait -= dt
            _prowl(dt, player_pos, _wait <= 0.0)
            if _wait <= 0.0:
                _seek += dt
                _decide(player_pos)
        "attack":
            _advance_attack(dt, player_pos)


func _decide(player_pos: Vector3) -> void:
    if _range_to(player_pos) < float(_kind.close) and absf(_gap_to(player_pos)) < 1.2 and (_seek > 1.2 or _shy and not _hopped):
        # 足元に張り付かれたら、跳び退いて間合いを取り直す。続けて跳ぶのは、出せる技がしばらく無い時だけ
        _hop()
        return
    var next := _choose(player_pos)
    if not next.is_empty():
        _begin(next)
