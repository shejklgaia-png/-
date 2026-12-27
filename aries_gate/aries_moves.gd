extends RefCounted
## 半人半馬の騎士アリエスの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## いつ、どの部品が当たるかは aries_table.gd の表にある。床に範囲は描かない。当たるのは、見えている剣・盾・角・蹄・尾が実際に触れた時だけ。
## 四本の蹄を滑らせないため、技の間は馬の体を回さず、腰から上のひねりで狙う。突進だけは、蹄が床から離れる瞬間に向きを直す。
const Impact = preload("res://boss_motion/impact.gd")
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Actor = preload("res://aries_gate/aries_actor.gd")
const Table = preload("res://aries_gate/aries_table.gd")
const SERA_RADIUS := 0.29
const LINK := 0.24
const DROP_LINK := 0.5
## 歩き出し、足踏みの始まりと終わりにかける時間、遠い相手を追う時の足の速さ
const EASE := 0.32
const HURRY := 1.5
## 向き直りを始める角度と、止める角度、足踏みを回す速さの幅
const TURN_FROM := 0.26
const TURN_TO := 0.06
const TURN_PACE := Vector2(0.8, 2.2)
## 歩いて寄る時に止まる距離と、間を取り直す時に下がり終える距離
const NEAR := 3.5
const CLEAR := 4.8
## 技の後に、歩いて寄る・下がるを選ぶ割合と、続ける秒数
const STALK := 0.28
const STALK_TIME := Vector2(0.9, 1.7)
const SHY := 0.16
const SHY_TIME := 1.6
## 向き直る時に、走る相手の何秒先を見るか(近い相手, 突進で届かせる遠い相手)
const AHEAD := Vector2(0.6, 1.6)
## 腰から上をひねってよい角度(右, 左)と速さ。右は、振った剣が自分の馬体に触れない所まで。突進の間に向きを直す速さと、直すのをやめる距離
const TWIST := Vector2(-0.34, 0.42)
const TWIST_RATE := 1.7
const STEER := 1.5
const COMMIT := 4.2
## 顔を相手へ向けてよい角度(左右, 上下)と速さ、相手の顔の高さ
const LOOK := Vector2(0.60, 0.28)
const GAZE := 2.2
const EYES := 1.6

var phase := "stopped"
var id := ""
var clip := "Idle"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 駆け抜ける間。カメラは振り向かない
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
## 歩き(前が正、後退が負)と足踏み(左が正)の混ざり具合、足の運びの進み(1周を1とする)、待機の時刻
var _run := 0.0
var _turn := 0.0
var _gait := 0.0
var _breath := 0.0
var _turning := false
var _chasing := false
## 寄るつもりの残り秒と、下がるつもりの残り秒
var _stalk := 0.0
var _shy := 0.0
## 次に出すと決めた技。足を止めてから構える
var _next := ""
var _goal := Vector3.ZERO
## 突進で走った周の数
var _laps := 0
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
    _slash.name = "AriesSlash"
    _slash.keep = 4
    _slash.strong = 0.32
    world.add_child(_slash)
    _impact.name = "AriesImpact"
    # 枠線の節に入れると、土ぼこりにも線が付く。機体の外に置く
    actor.add_child(_impact)
    _rng.randomize()


func begin() -> void:
    if phase == "stopped":
        phase = "wake"
        _show("Intro", 0.0)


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
        # 待機に、歩きと足踏みを混ざり具合の分だけ重ねる。歩きと足踏みは足の運びの順が同じなので、重ねたまま曲がれる
        mix.append(["Idle", _breath * _actor.clip_length("Idle"), 1.0 - absf(_run) - absf(_turn)])
        for row: Array in [["Walk" if _run >= 0.0 else "Back", absf(_run)], ["TurnL" if _turn >= 0.0 else "TurnR", absf(_turn)]]:
            mix.append([row[0], _gait * _actor.clip_length(row[0]), row[1]])
    else:
        mix.append([clip, clip_time, 1.0])
    # 歩きと足踏みの間は、足の運びの中でずれが戻る。止まってから残った分だけ踏み直す
    _actor.tread.still = phase in ["idle", "attack"] and _run == 0.0 and _turn == 0.0
    _actor.tread.loose.clear()
    for row: Array in Table.SCRAPE.get(clip, []):
        if clip_time >= float(row[1]) and clip_time <= float(row[2]):
            _actor.tread.loose[row[0]] = true
    # 駆けていた勢いで滑りながら崩れる間は、四本とも留めない
    _actor.tread.all_loose = phase == "fall" and _slide > 0.0
    _actor.apply_pose(mix, link)


## 技の表の「動作ごとの間」に、今の時刻が入っているか。
func _during(spans: Dictionary) -> bool:
    var span: Vector2 = spans.get(clip, Vector2(1.0, 0.0))
    return clip_time >= span.x and clip_time <= span.y


## よろけない間。体を投げ出している間に止めると、その場で固まって見える。
func steady() -> bool:
    return phase == "wake" or phase == "attack" and _during(_m.get("steady", {}))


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
    _next = ""
    _run = 0.0
    _turn = 0.0
    _breath = 0.0
    _turning = false
    _chasing = false
    _edges.clear()
    _slash.clear()
    _show("Idle", 0.0)


# --- 選ぶ ----------------------------------------------------------------

func _range_to(goal: Vector3) -> float:
    return _floor(goal - _root.global_position).length()


func _gap_to(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return 0.0 if away.length() < 0.5 else angle_difference(_root.rotation.y, atan2(away.x, away.z))


## 機体から見た相手の位置。x 左、z 前。
func _local(p: Vector3) -> Vector3:
    return _floor(p - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var total := 0.0
    var odds := {}
    # 足を止めるまでの秒数
    var halt := maxf(absf(_run), absf(_turn)) * EASE
    for key: String in Table.MOVES:
        var m: Dictionary = Table.MOVES[key]
        # 走っている相手には、当たる頃の居場所の距離と向きで選ぶ
        var spot := player_pos + _player_run * (float(m.lead) + halt)
        if m.has("areas"):
            var at := _local(spot)
            if not m.areas.any(func(area: Rect2) -> bool: return area.has_point(Vector2(at.x, at.z))):
                continue
        elif _range_to(spot) < m.range.x or _range_to(spot) > m.range.y or absf(_gap_to(spot)) > float(m.gap):
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.45, 0.8][mini(_recent.size() - ago, 3)]
        # 当てられる技がほかに無い時は、同じ技をもう一度出してもよい
        if _seek > 1.4:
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
    _laps = 0
    _goal = _player_last if _player_last.is_finite() else _root.global_position + _forward() * 4.0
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


## 歩いて寄る、曲がりながら追う、下がる、足踏みで向き直る。混ざり具合の分だけ機体を進めるので、着いた蹄は滑らない。
## ready: 技を出したい時。足を止めてから構える
func _prowl(dt: float, player_pos: Vector3, chase: bool, ready: bool) -> void:
    var far := _range_to(player_pos)
    # 走っている相手には、少し先の居場所へ向く
    var gap := _gap_to(player_pos + _player_run * lerpf(AHEAD.x, AHEAD.y, smoothstep(4.6, 6.5, far)))
    _chasing = not ready and chase and far > (NEAR if _chasing else NEAR + 0.8) and absf(gap) < (0.45 if _chasing else 0.2)
    var retreat := not ready and _shy > 0.0 and far < CLEAR and absf(gap) < 0.6
    _turning = not ready and not retreat and absf(gap) > (TURN_TO if _turning else TURN_FROM)
    var turn := signf(gap) * clampf(absf(gap) * 6.0, 0.35, 0.7 if _chasing else 1.0) if _turning else 0.0
    var run := 1.0 - absf(turn) if _chasing else -1.0 if retreat else 0.0
    var at := _local(player_pos)
    if not ready and absf(at.x) < Table.HALF.x + 0.25 and absf(at.z) < Table.HALF.z + 0.2:
        # 馬体の下に相手がいる時は、離れやすい方へ歩いて外へ出る
        run = 1.0 if at.z < 0.5 else -1.0
        turn = 0.0
    # 後退は足の運びの順が逆なので、一度止まってから移る
    if run < 0.0 and (_run > 0.0 or _turn != 0.0) or _run < 0.0 and (run > 0.0 or turn != 0.0):
        run = 0.0
        turn = 0.0
    if _run == 0.0 and _turn == 0.0:
        _gait = 0.0
    _run = move_toward(_run, run, dt / EASE)
    _turn = move_toward(_turn, turn, dt / EASE)
    if _run != 0.0 or _turn != 0.0:
        var walk := "Walk" if _run >= 0.0 else "Back"
        # 遠く離れた相手や、大きく回り込んだ相手には、足の運びを速める
        var pace := 1.0
        if _run >= 0.0:
            pace = lerpf(clampf(absf(gap) * 5.0, TURN_PACE.x, TURN_PACE.y), lerpf(1.0, HURRY, smoothstep(5.0, 10.0, far)), _run / (_run + absf(_turn)))
        var step := dt * pace / _actor.clip_length(walk)
        _gait = fposmod(_gait + step, 1.0)
        _root.rotation.y += _actor.travel("TurnL" if _turn >= 0.0 else "TurnR", 99.0).y * absf(_turn) * step
        _move(_forward() * _actor.travel(walk, 99.0).z * absf(_run) * step)
    _breath = fposmod(_breath + dt / _actor.clip_length("Idle"), 1.0)
    dirty = true


# --- 技 ------------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    for span: Vector2 in _m.get("aims", []):
        if t0 >= span.x and t <= span.y:
            # 構えている間だけ相手を読む。走っている相手は、当たる頃の居場所を狙う
            _goal = player_pos + _player_run * maxf(0.0, _due_at(t) - t)
    if _m.has("run"):
        # 横へ走る相手は少し控えめに先を読む。走る向きを変えるか、着く間際のステップで避けられる
        _goal = player_pos + _player_run * clampf(_range_to(player_pos) / 7.2, 0.0, 1.0) * 0.85
    var length := _actor.clip_length(clip)
    _follow(t0, minf(t, length))
    if _m.has("run") and t >= float(_m.run.from if clip == _m.clip else 0.0) and _range_to(_goal) > COMMIT:
        _veer(dt, t)
    if t < length:
        _show(clip, t)
    elif _m.has("run") and clip != _m.run.last:
        # まだ角が届かないなら、もう1周走る。走りの動作どうしは姿勢がつながっているので、混ぜずに続ける
        var more := _laps < int(_m.run.most) and absf(_gap_to(player_pos)) < 0.8 and _range_to(player_pos + _player_run * float(_m.run.flee)) > float(_m.run.reach)
        _laps += 1
        clip = _m.run.loop if more else _m.run.last
        clip_time = t - length
        _follow(0.0, clip_time)
        dirty = true
    else:
        _idle(float(_m.rest))
        return
    ghost = _during(_m.get("ghost", {}))
    passing = _during(_m.get("through", {}))


## 次に当たる時刻。
func _due_at(t: float) -> float:
    for row: Dictionary in _m.hits:
        var span: Vector2 = row.spans[_m.clip]
        if t < span.x:
            return span.x + 0.06
    return t


## 走りながら、蹄が1つだけ着いている間はその蹄を軸に、宙にいる間はその場で、相手の方へ向きを直す。
func _veer(dt: float, t: float) -> void:
    for row: Array in Table.LOOSE.get(clip, []):
        if t < float(row[0]) or t > float(row[1]):
            continue
        var step := clampf(_gap_to(_goal), -STEER * dt, STEER * dt)
        if not String(row[2]).is_empty():
            var from := _floor(_root.global_position - _actor.point(row[2]))
            _move(from.rotated(Vector3.UP, step) - from)
        _root.rotation.y += step
        return


## 腰から上のひねりと、顔の向き。構えの間は腰ごと相手へ向け、振り抜く間は止め、振り終えたら戻す。
func _aim(dt: float, player_pos: Vector3) -> void:
    var gap := _gap_to(player_pos)
    var want := 0.0
    var see := phase == "idle"
    if see:
        want = clampf(gap, TWIST.x, TWIST.y) * 0.7 if absf(gap) < 2.2 else 0.0
    elif phase == "attack" and _m.has("aims"):
        want = _actor.twist
        for span: Vector2 in _m.aims:
            if clip_time >= span.x and clip_time <= span.y:
                see = true
                # 踏み込んだ後の、腰の位置から見た向き
                var due := _due_at(clip_time) + 0.03
                var away := _floor(_goal - _actor.point("Waist")) - _forward() * (_actor.travel(clip, due).z - _actor.travel(clip, clip_time).z)
                want = clampf(angle_difference(_root.rotation.y, atan2(away.x, away.z)), TWIST.x, TWIST.y)
        if clip_time > float(_m.hits.back().spans[clip].y) + 0.25:
            want = 0.0
    _actor.twist += clampf((want - _actor.twist) * (1.0 - exp(-dt * 11.0)), -TWIST_RATE * dt, TWIST_RATE * dt)
    var face := Vector2.ZERO
    if see and absf(gap) < 2.2:
        var drop := _actor.point("Head").y - player_pos.y - EYES
        face = Vector2(gap - _actor.twist, atan2(drop, maxf(1.5, _range_to(player_pos))) * 0.6).clamp(-LOOK, LOOK)
    _actor.look = _actor.look.move_toward(face, GAZE * dt)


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
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    _impact.advance(dt)
    var found: Array[Dictionary] = []
    var glow: Array[Vector3] = []
    var rows: Array = _m.hits if phase == "attack" else []
    for k in rows.size():
        var row: Dictionary = rows[k]
        if not _during(row.spans):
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


## 撃破。駆けていた勢いで滑りながら崩れる。
func fall() -> void:
    var flung := steady() and phase == "attack"
    _slide = 5.0 if flung and _m.has("run") else 0.0
    phase = "fall"
    id = ""
    passing = true
    ghost = true
    _edges.clear()
    _slash.clear()
    _show("Down", 0.0, DROP_LINK if flung else LINK)


## 撃破の動作が終わるまでの秒数。
func fall_time() -> float:
    return _actor.clip_length("Down")


# --- 時計 ------------------------------------------------------------------

static func _curve(keys: Array, t: float) -> float:
    if t <= float(keys[0][0]):
        return keys[0][1]
    for i in range(1, keys.size()):
        if t < float(keys[i][0]):
            return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
    return keys.back()[1]


## 今進んでいる動作と、その中の時刻。歩きと足踏みは、混ざっている強い方の1周の中の時刻。
func _beat() -> Array:
    if phase != "idle":
        return [clip, clip_time]
    if maxf(absf(_run), absf(_turn)) < 0.3:
        return ["Idle", 0.0]
    if absf(_run) >= absf(_turn):
        return ["Walk" if _run > 0.0 else "Back", _gait]
    return ["TurnL" if _turn > 0.0 else "TurnR", _gait]


func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    _actor.elapsed += dt
    var from := _beat()
    _step(dt, player_pos, stunned)
    _aim(dt, player_pos)
    if phase == "fall":
        _impact.advance(dt)
        _actor.light(_curve(Table.BLACKOUT, clip_time))
    var until := _beat()
    # 動作が次へ移ったコマは、前の動作の終わりまでを数える
    var last := float(until[1]) if until[0] == from[0] and until[1] >= from[1] else INF
    for mark: Array in Table.DUST.get(from[0], []):
        if float(from[1]) < float(mark[0]) and last >= float(mark[0]) and (last != INF or float(mark[0]) <= float(from[1]) + dt * 1.5):
            var at := _floor(_actor.point(mark[1])) + Vector3.UP * 0.02
            var way := _forward() * float(mark[3])
            if float(mark[2]) >= 1.0:
                _impact.strike(at, mark[2], way)
            else:
                _impact.dust(at, mark[2], way)


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
        _slide = move_toward(_slide, 0.0, 9.0 * dt)
        _move(_forward() * _slide * dt)
        _show("Down", minf(clip_time + dt, _actor.clip_length("Down")))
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
        "idle":
            _hunt(dt, player_pos)
        "attack":
            _advance_attack(dt, player_pos)


func _hunt(dt: float, player_pos: Vector3) -> void:
    _wait -= dt
    if _wait <= 0.0 and _next.is_empty():
        _seek += dt
        _stalk = maxf(0.0, _stalk - dt)
        _shy = maxf(0.0, _shy - dt)
        var far := _range_to(player_pos)
        if (_stalk <= 0.0 or far < NEAR + 0.2) and (_shy <= 0.0 or far > CLEAR):
            _next = _choose(player_pos)
    _prowl(dt, player_pos, _wait <= 0.0, not _next.is_empty())
    if not _next.is_empty() and _run == 0.0 and _turn == 0.0:
        _begin(_next)
