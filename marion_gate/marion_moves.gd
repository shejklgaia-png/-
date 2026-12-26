extends RefCounted
## マリオンの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、いつ当たるか、どの足が着いているかは marion_table.gd にある。
## 床に範囲は描かない。当たるのは、見えている手・袖・靴が実際に触れた時だけ。
const Impact = preload("res://boss_motion/impact.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Actor = preload("res://marion_gate/marion_actor.gd")
const Table = preload("res://marion_gate/marion_table.gd")
const SERA_RADIUS := 0.29
const LINK := 0.24
const DROP_LINK := 0.5
## 歩きの1周の中で、片足が床を離れる所。歩き出しと止まりは、ここから RAMP の間だけで混ぜる。着いている足は動かさない
const LIFTS := [0.13, 0.63]
const START := 0.63
const RAMP := 0.23
## 止まると決めてから、止まるまでに進む長さ(m)
const COAST := 0.8
## 歩きながら向きを変える速さ(着いている足を軸に回す)
const STEER := 1.2
## 遠く離れた相手を追う時に、足の運びを何倍まで速めるか
const HURRY := 1.6
## 足踏みを始める角度と、1回の足踏みの大きさ・速さの幅
const TURN_FROM := 0.26
const TURN_SIZE := Vector2(0.35, 1.0)
const TURN_PACE := Vector2(1.0, 1.7)
const TURN_LEAD := 0.9
## 足踏みの1周の中で、立つ足が替わる所
const TURN_SWAP := 0.36
## 真下と見なす距離
const UNDER := 0.6

var phase := "stopped"
var id := ""
## 始まる前から、膝をついた登場の最初の姿勢で待つ
var clip := "Intro"
var clip_time := 0.0
var link := 1.0
var dirty := true

var _root: Node3D
var _actor: Actor
var _impact := Impact.new()
var _slash := Slash.new()
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _link_time := LINK
## 歩きと足踏み(左が正)の混ざり具合、足の運びの進み(1周を1とする)、待機の時刻
var _run := 0.0
var _turn := 0.0
var _gait := 0.0
var _pace := 1.0
var _breath := 0.0
## 歩き出し(1)と止まり(-1)の途中か。始めた所と、床に固定する足
var _ease := 0
var _from := 0.0
var _held := ""
var _goal := Vector3.ZERO
var _swung := PackedFloat32Array()
var _spent := PackedByteArray()
var _edges := {}
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _slash.name = "MarionSlash"
    _slash.keep = 5
    _slash.strong = 0.30
    world.add_child(_slash)
    _impact.name = "MarionImpact"
    Shots.under(_impact, actor.model)
    _rng.randomize()


func begin() -> void:
    if phase == "stopped":
        phase = "wake"
        _show("Intro", 0.0)


func title() -> String:
    return "登場" if phase == "wake" else id


func stop() -> void:
    phase = "stopped"
    id = ""
    if _root != null:
        _slash.clear()


## 今の姿勢を機体へ反映する。
func pose() -> void:
    dirty = false
    var mix: Array = []
    var extra: Array = []
    if phase == "idle":
        mix.append(["Idle", _breath * _actor.clip_length("Idle"), 1.0 - _run])
        mix.append(["Walk", _gait * _actor.clip_length("Walk"), _run])
        if _turn != 0.0:
            var turn := "Turn" if _turn > 0.0 else "TurnR"
            extra = [turn, _gait * _actor.clip_length(turn), absf(_turn)]
    else:
        mix.append([clip, clip_time, 1.0])
    if _held.is_empty():
        _actor.apply_pose(mix, link, extra)
        _actor.position.y = 0.0
        _actor.clear_floor()
        return
    # 歩き出しと止まり、足踏みは、着いているつま先が動かず、床に沈みもしないように、機体の方を合わせる
    var toe := _floor(_actor.point(_held, Table.TOE))
    _actor.apply_pose(mix, link, extra)
    _move(toe - _floor(_actor.point(_held, Table.TOE)))
    _actor.position.y -= _actor.lowest(_held)
    # 運んでいる方の足は、混ぜている間に床より下を通ることがある
    _actor.clear_floor()


static func _during(m: Dictionary, key: String, t: float) -> bool:
    return m.has(key) and t >= m[key].x and t <= m[key].y


## よろけない間。手を糸で飛ばしている間に止めると、遠くの手が一瞬で戻って見える。
func steady() -> bool:
    return phase == "wake" or phase == "attack" and _during(_m, "steady", clip_time)


static func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)


func _forward() -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)


func _show(next: String, time: float, blend: float = LINK) -> void:
    _held = ""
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
    _wait = pause
    _seek = 0.0
    _run = 0.0
    _turn = 0.0
    _breath = 0.0
    _ease = 0
    _edges.clear()
    _slash.clear()
    _show("Idle", 0.0)


# --- 選ぶ ----------------------------------------------------------------

func _range_to(goal: Vector3) -> float:
    return _floor(goal - _root.global_position).length()


## 相手の方への向きのずれ。
func _gap_to(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return angle_difference(_root.rotation.y, atan2(away.x, away.z))


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
## nearer は、これから止まるまでに縮まる分。
func _choose(player_pos: Vector3, nearer: float = 0.0) -> String:
    var total := 0.0
    var odds := {}
    for key: String in Table.MOVES:
        var m: Dictionary = Table.MOVES[key]
        # 走っている相手には、当たる頃の居場所までの距離で選ぶ
        var far := maxf(0.0, _range_to(player_pos + _player_run * float(m.lead)) - nearer)
        if far < m.range.x or far > m.range.y or far > UNDER and absf(_gap_to(player_pos)) > float(m.gap):
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.45, 0.8][mini(_recent.size() - ago, 3)]
        # 当てられる技がほかに無い時は、同じ技をもう一度出してもよい
        if _seek > 1.6:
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
    _m = Table.MOVES[key]
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()
    _show(_m.clip, 0.0)
    phase = "attack"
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


## 歩いて寄る、足踏みで向き直る。どちらも、始めと終わりの足の置き場が待機と同じになる所でだけ切り替える。
func _prowl(dt: float, player_pos: Vector3, chase: bool) -> void:
    var far := _range_to(player_pos)
    var gap := 0.0 if far < UNDER else _gap_to(player_pos)
    _held = ""
    if _gait >= 1.0:
        _turn = 0.0
        _gait = 0.0
    if _run <= 0.0 and _turn == 0.0:
        if absf(gap) > TURN_FROM:
            # 回り込む相手には、足踏みが終わる頃の居場所へ向く
            gap = _gap_to(player_pos + _player_run * TURN_LEAD)
            var side := "Turn" if gap > 0.0 else "TurnR"
            _turn = signf(gap) * clampf(absf(gap / _actor.travel(side, 99.0).y), TURN_SIZE.x, TURN_SIZE.y)
            _pace = clampf(absf(gap) * 1.6, TURN_PACE.x, TURN_PACE.y)
            _gait = 0.0
        elif chase and far > Table.NEAR + COAST:
            _gait = START
            _from = START
            _ease = 1
            _run = 0.0001
    if _run > 0.0:
        _stride(dt, player_pos, far, gap)
    elif _turn != 0.0:
        _shuffle(dt)
    _breath = fposmod(_breath + dt / _actor.clip_length("Idle"), 1.0)
    dirty = true


## 歩く。
func _stride(dt: float, player_pos: Vector3, far: float, gap: float) -> void:
    # 遠く離れた相手には、足の運びを速めて追う
    var step := dt * lerpf(1.0, HURRY, smoothstep(6.0, 13.0, far)) / _actor.clip_length("Walk")
    var foot := ""
    for row: Array in Table.STANCE:
        if _gait >= float(row[1]) and _gait <= float(row[2]):
            foot = row[0]
    for lift: float in LIFTS:
        # 片足が床を離れるたびに、止まるかどうかを決める
        if _ease == 0 and _gait < lift and _gait + step >= lift and (far - COAST < Table.NEAR or not _choose(player_pos, COAST).is_empty()):
            _ease = -1
            _from = lift
    _gait += step
    if not foot.is_empty():
        # 歩きながら曲がるのは、片足だけで立っている間に、その足を軸にする
        _swivel(_actor.point(foot), clampf(gap, -STEER * dt, STEER * dt) * _run)
    if _ease == 0:
        _move(_forward() * _actor.travel("Walk", 99.0).z * step)
    else:
        var u := clampf((_gait - _from) / RAMP, 0.0, 1.0)
        _run = maxf(0.0001, u) if _ease > 0 else 1.0 - u
        _held = "foot_L" if _from < 0.5 else "foot_R"
        if u >= 1.0:
            _ease = 0
    _gait = fposmod(_gait, 1.0)


## 足踏みを1回する。1回分の大きさは始める時に決める。
func _shuffle(dt: float) -> void:
    var side := "Turn" if _turn > 0.0 else "TurnR"
    var step := minf(dt * _pace / _actor.clip_length(side), 1.0 - _gait)
    _gait += step
    # 回る側の足から先に運ぶ。その間は反対の足、運び終えたら、その足で立つ
    _held = "foot_R" if (_turn > 0.0) == (_gait < TURN_SWAP) else "foot_L"
    _swivel(_actor.point(_held, Table.TOE), _actor.travel(side, 99.0).y * absf(_turn) * step)


# --- 技 ------------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    # 構えている間だけ相手を読む。aim を過ぎたら、もう追わない
    if t < float(_m.aim):
        _goal = player_pos + _player_run * maxf(0.0, float(_m.due) - t) * 0.9
    _follow(t0, t)
    var pivots: Array = _m.get("pivots", [])
    for i in pivots.size():
        if t >= float(pivots[i][1]) and t0 <= float(pivots[i][2]):
            _pivot(i, pivots[i], dt)
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## 片足が浮いている間に、着いている足を軸にして相手の方へ向きを直す。
func _pivot(i: int, row: Array, dt: float) -> void:
    var most := float(row[3])
    var span := float(row[2]) - float(row[1])
    var want := clampf(_gap_to(_goal) - float(_m.get("side", 0.0)), -most - _swung[i], most - _swung[i])
    var step := clampf(want * (1.0 - exp(-dt * 14.0)), -most / span * dt * 1.6, most / span * dt * 1.6)
    _swivel(_actor.point(row[0]), step)
    _swung[i] += step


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
        for row: Array in Table.LIMBS[part]:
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


## 表示中の姿勢の部品で当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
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
        for tip: Array in row.get("trail", []):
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
    return found


# --- よろけと撃破 ------------------------------------------------------------

## よろけ。登場中と、手を飛ばしている間は受け付けない。
func interrupt() -> void:
    if phase in ["stopped", "fall"] or steady():
        return
    phase = "hurt"
    id = ""
    _edges.clear()
    _slash.clear()
    clip = ""
    _show("Hit", 0.0, 0.14)


## 撃破。糸が切れて崩れる。
func fall() -> void:
    var away := steady() and phase == "attack"
    phase = "fall"
    id = ""
    _edges.clear()
    _slash.clear()
    _show("Defeat", 0.0, DROP_LINK if away else LINK)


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
    if phase == "fall":
        _impact.advance(dt)
        _actor.light(_curve(Table.BLACKOUT, clip_time))
    var until := clip_time if clip == before and clip_time >= from else INF
    if not gait.is_empty():
        until = _gait * _actor.clip_length(gait)
        if until < from:
            from = -0.001
    for mark: Array in Table.STEPS.get(before, []):
        if from < float(mark[0]) and until >= float(mark[0]) and float(mark[0]) <= _actor.clip_length(before):
            var at := _floor(_actor.point(mark[1]))
            if float(mark[2]) >= 1.0:
                _impact.strike(at, mark[2], _forward() * 0.35)
            else:
                _impact.dust(at, mark[2], _forward() * 0.2)


## 足を運んでいる時の動作の名前。混ざり具合が半分に満たない間は、足音を立てない。
func _gait_clip() -> String:
    if phase != "idle":
        return ""
    if _run > 0.5:
        return "Walk"
    if absf(_turn) > 0.5:
        return "Turn" if _turn > 0.0 else "TurnR"
    return ""


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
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
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.30)
        "idle":
            _wait -= dt
            if _wait <= 0.0:
                _seek += dt
                # 足の置き場が待機と同じ時だけ、技に移る
                if _run <= 0.0 and (_turn == 0.0 or _gait >= 1.0):
                    _decide(player_pos)
            if phase == "idle":
                _prowl(dt, player_pos, _wait <= 0.0)
        "attack":
            _advance_attack(dt, player_pos)


func _decide(player_pos: Vector3) -> void:
    var next := _choose(player_pos)
    if not next.is_empty():
        _begin(next)
