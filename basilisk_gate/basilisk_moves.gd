extends RefCounted
## 機械の蛇人バジリスクの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、いつ、どの部品が当たるかは basilisk_table.gd の表にある。
## 床に範囲は描かない。当たるのは、見えている剣・盾・尾が実際に触れた時だけ。
const Impact = preload("res://boss_motion/impact.gd")
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Actor = preload("res://basilisk_gate/basilisk_actor.gd")
const Table = preload("res://basilisk_gate/basilisk_table.gd")
const SERA_RADIUS := 0.29
const LINK := 0.24
const DROP_LINK := 0.5
## とぐろを解いて這い出す時間、向き直り始める時間、這いながら向きを変える速さ
const UNCOIL := 0.7
const TURN_EASE := 0.26
const STEER := 1.3
const HURRY := 1.45
## 向き直りを始める角度と、止める角度、回る速さの幅
const TURN_FROM := 0.24
const TURN_TO := 0.05
const TURN_PACE := Vector2(0.8, 2.1)
## 真下と見なす距離
const UNDER := 0.5
## 這って寄る時に止まる距離と、間を取り直す時に下がり終える距離
const NEAR := 3.3
const CLEAR := 4.6
## 技の後に、寄る・下がるを選ぶ割合と、続ける秒数
const STALK := 0.30
const STALK_TIME := Vector2(1.0, 1.9)
const SHY := 0.16
const SHY_TIME := 1.6
## 顔が相手を追う速さ
const GAZE := 2.4

var phase := "stopped"
var id := ""
var clip := "Idle"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 突っ込む間。カメラは振り向かない
var passing := false
## 機体の壁を外している間
var ghost := false

var _root: Node3D
var _actor: Actor
var _impact := Impact.new()
var _slash := Slash.new()
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _link_time := LINK
## 這い進み(前が正、後退が負)と向き直り(左が正)の混ざり具合、体の波の進み(1周を1とする)、待機の時刻
var _run := 0.0
var _turn := 0.0
var _gait := 0.0
var _breath := 0.0
var _turning := false
var _chasing := false
## 寄るつもりの残り秒と、下がるつもりの残り秒
var _stalk := 0.0
var _shy := 0.0
var _goal := Vector3.ZERO
var _extra := 0.0
var _swung := PackedFloat32Array()
var _spent := PackedByteArray()
var _edges := {}
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _slide := 0.0
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _slash.name = "BasiliskSlash"
    _slash.keep = 4
    _slash.strong = 0.30
    world.add_child(_slash)
    _impact.name = "BasiliskImpact"
    # 枠線の節に入れると、土ぼこりにも線が付く。機体の外に置く
    actor.add_child(_impact)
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
        # 待機に、這い進みと向き直りを混ざり具合の分だけ重ねる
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


## よろけない間。体を投げ出している間に止めると、その場で固まって見える。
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
    var roll := _rng.randf()
    _stalk = _rng.randf_range(STALK_TIME.x, STALK_TIME.y) if roll < STALK else 0.0
    _shy = SHY_TIME if roll > 1.0 - SHY else 0.0
    _seek = 0.0
    _run = 0.0
    _turn = 0.0
    _breath = 0.0
    _turning = false
    _chasing = false
    _edges.clear()
    _slash.clear()
    _show("Idle", 0.0)


# --- 選ぶ ----------------------------------------------------------------

func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


func _range_to(goal: Vector3) -> float:
    return _floor(goal - _root.global_position).length()


func _gap_to(goal: Vector3) -> float:
    return angle_difference(_root.rotation.y, _bearing(goal))


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var total := 0.0
    var odds := {}
    for key: String in Table.MOVES:
        var m: Dictionary = Table.MOVES[key]
        # 走っている相手には、当たる頃の居場所までの距離で選ぶ
        var far := _range_to(player_pos + _player_run * float(m.lead))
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
    _show(_m.clip, 0.0, LINK if absf(_run) + absf(_turn) < 0.25 else 0.45)
    phase = "attack"
    _extra = 0.0
    _goal = _player_last if _player_last.is_finite() else _root.global_position + _forward() * 4.0
    _swung.resize(_m.get("pivots", []).size())
    _swung.fill(0.0)
    _spent.resize(_m.hits.size())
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


## 這って寄る、下がる、とぐろごと向き直る。混ざり具合はゆっくり変え、その分だけ機体を進める。
## ready: 技を出したい時。とぐろを巻き直して構えるまで待つ
func _prowl(dt: float, player_pos: Vector3, chase: bool, ready: bool) -> void:
    var far := _range_to(player_pos)
    var gap := 0.0 if far < UNDER else _gap_to(player_pos)
    _chasing = not ready and chase and far > (NEAR if _chasing else NEAR + 0.7) and absf(gap) < (1.0 if _chasing else 0.5)
    var retreat := not ready and _shy > 0.0 and far < CLEAR and absf(gap) < 0.6
    _turning = not ready and not _chasing and not retreat and absf(gap) > (TURN_TO if _turning else TURN_FROM)
    var run := 1.0 if _chasing else -1.0 if retreat else 0.0
    var turn := signf(gap) if _turning else 0.0
    # 這い進みと後退と向き直りは、一度止まってから移る
    if run * _run < 0.0 or _run != 0.0 and turn != 0.0 or _turn != 0.0 and run != 0.0 or turn * _turn < 0.0:
        turn = 0.0
        if _turn != 0.0 or run * _run < 0.0:
            run = 0.0
    if _run == 0.0 and _turn == 0.0:
        _gait = 0.0
    _run = move_toward(_run, run, dt / UNCOIL)
    _turn = move_toward(_turn, turn, dt / TURN_EASE)
    if _run != 0.0:
        var walk := "Walk" if _run > 0.0 else "Back"
        # 遠く離れた相手には、波を速めて追う
        var length := _actor.clip_length(walk) / (lerpf(1.0, HURRY, smoothstep(7.0, 14.0, far)) if _run > 0.0 else 1.0)
        _gait = fposmod(_gait + dt / length, 1.0)
        if _run > 0.0:
            _root.rotation.y += clampf(gap, -STEER * dt, STEER * dt) * _run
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
    if t < float(_m.aim):
        # 構えている間だけ相手を読む。走っている相手は、当たる頃の居場所を狙う
        _goal = player_pos + _player_run * maxf(0.0, _due_at(t) - t) * 0.9
    _follow(t0, t)
    if _m.has("rush"):
        _stretch(t0, t)
    var pivots: Array = _m.get("pivots", [])
    for i in pivots.size():
        if t >= float(pivots[i][0]) and t0 <= float(pivots[i][1]):
            _pivot(i, pivots[i], dt)
    ghost = _during(_m, "ghost", t)
    passing = _during(_m, "through", t)
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## 次に当たる時刻。
func _due_at(t: float) -> float:
    for row: Dictionary in _m.hits:
        if t < row.span.x:
            return row.span.x + 0.05
    return t


## 突っ込む間だけ、走る長さを相手までの距離に合わせて伸び縮みさせる。
func _stretch(t0: float, t: float) -> void:
    var span: Vector2 = _m.rush
    if t < span.x or t0 > span.y:
        return
    if t0 < span.x:
        _extra = clampf(_range_to(_goal) + _actor.travel(clip, t0).z - float(_m.spot), _m.reach.x, _m.reach.y)
    _move(_forward() * _extra * (smoothstep(span.x, span.y, t) - smoothstep(span.x, span.y, t0)))


## とぐろごと滑って、相手の方へ向きを直す。
func _pivot(i: int, row: Array, dt: float) -> void:
    var most := float(row[2])
    var span := float(row[1]) - float(row[0])
    var want := clampf(_gap_to(_goal), -most - _swung[i], most - _swung[i])
    var step := clampf(want * (1.0 - exp(-dt * 12.0)), -most / span * dt * 1.6, most / span * dt * 1.6)
    _root.rotation.y += step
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
    for s in 6:
        var u := (s + 1) / 6.0
        for i in wide.size():
            if _touches(before[i * 2].lerp(lines[i * 2], u), before[i * 2 + 1].lerp(lines[i * 2 + 1], u), foot, wide[i] + SERA_RADIUS):
                return i
    return -1


## 表示中の姿勢の部品で当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float, _evading: bool) -> Array[Dictionary]:
    _impact.advance(dt)
    var found: Array[Dictionary] = []
    var glow: Array[Vector3] = []
    var rows: Array = _m.hits if phase == "attack" else []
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
    return found


# --- よろけと撃破 ------------------------------------------------------------

## よろけ。起動中と、体を投げ出している間は受け付けない。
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
    _show("Hit", 0.0, 0.16)


## 撃破。突っ込んでいた勢いで少し滑りながら崩れる。
func fall() -> void:
    var flung := steady() and phase == "attack"
    _slide = 3.0 if flung and _m.has("rush") else 0.0
    phase = "fall"
    id = ""
    passing = true
    ghost = true
    _edges.clear()
    _slash.clear()
    _show("Defeat", 0.0, DROP_LINK if flung else LINK)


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
    var before := clip
    var from := clip_time
    _step(dt, player_pos, stunned)
    _gaze(dt, player_pos)
    if phase == "fall":
        _impact.advance(dt)
        _actor.light(_curve(Table.BLACKOUT, clip_time))
    var until := clip_time if clip == before and clip_time >= from else INF
    for mark: Array in Table.DUST.get(before, []):
        if from < float(mark[0]) and until >= float(mark[0]):
            var at := _floor(_actor.point(mark[1], mark[4])) + Vector3.UP * 0.02
            var way := _forward() * float(mark[3])
            if float(mark[2]) >= 1.0:
                _impact.strike(at, mark[2], way)
            else:
                _impact.dust(at, mark[2], way)


## 構えていない間は、顔だけ相手を追う。技の間は動作のままに戻す。
func _gaze(dt: float, player_pos: Vector3) -> void:
    var want := Vector2.ZERO
    if phase == "idle" and _range_to(player_pos) > UNDER:
        want = Vector2(_gap_to(player_pos), 0.0).clamp(-Actor.LOOK, Actor.LOOK)
    _actor.look = Vector2(move_toward(_actor.look.x, want.x, GAZE * dt), move_toward(_actor.look.y, want.y, GAZE * dt))


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
        _slide = move_toward(_slide, 0.0, 7.0 * dt)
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
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.30)
        "idle":
            _hunt(dt, player_pos)
        "attack":
            _advance_attack(dt, player_pos)


func _hunt(dt: float, player_pos: Vector3) -> void:
    _wait -= dt
    var next := ""
    if _wait <= 0.0:
        _seek += dt
        _stalk = maxf(0.0, _stalk - dt)
        _shy = maxf(0.0, _shy - dt)
        var far := _range_to(player_pos)
        if (_stalk <= 0.0 or far < NEAR + 0.2) and (_shy <= 0.0 or far > CLEAR or far < 1.3):
            next = _choose(player_pos)
    _prowl(dt, player_pos, _wait <= 0.0, not next.is_empty())
    # 這っている途中なら、とぐろを巻き直してから構える
    if not next.is_empty() and _run == 0.0 and _turn == 0.0:
        _begin(next)
