extends RefCounted
## パラディンの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、下の表が、いつ狙いを決め、いつ当たるかを決める。
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Actor = preload("res://paladin_gate/paladin_actor.gd")
const SERA_RADIUS := 0.29
const LINK := 0.24
## 宙にいる所から倒れる時は、ゆっくりつなぐ
const DROP_LINK := 0.5
const TURN := 2.0
## 足で歩く。動作の1周で進む距離がこの速さに合わせてあるので、実際の速さに比例して動作を流し、足を滑らせない
const WALK_SPEED := 2.05
const SIDE_SPEED := 1.09
const DRIFT := 4.0
## これより遠い相手へは歩いて寄り、近い相手には胸を向けたまま横へ回る
const FAR := 4.2
const NEAR := 1.5
const RUSH := 17.0
## 突きを止めて滑り、構え直すまでの距離。Thrust_End がこの分を進む
const SKID := 3.5
## 足元に張り付かれた時に、後ろへ跳んで間合いを取り直す(選ぶ割合)
const GLIDE_ODDS := 0.5
const CROWD := 1.9
const WAVE_SPEED := 20.0
const WAVE_HALF := 0.42
## 突きで当たる機体の前面(機体から見た箱)。剣は別に、握りから先までの線で調べる
const RAM := AABB(Vector3(-0.38, 0.0, -0.3), Vector3(0.76, 1.8, 1.05))
## 剣と、翼の刃の、半分の幅
const EDGE := 0.06
const WING_EDGE := 0.13
## 残光を1コマの間に刻む数。振りが速いので、刻まないと弧が角ばる
const GLOW_STEPS := 3

## 時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  aim   この時刻で向きと狙いが決まる / turn 2振り目の前に、向きを少しだけ直せる間
##  hits  剣や翼が実際に触れて当たる間。1つの間に1回だけ当たる
##  keep  踏み込みでこれより相手へ近づかない(握りは体の0.6m先、剣先は2.1m先を通る)
##  land  床に着く時刻 / stop 剣が落ちる所までの距離 / go 進んでよい距離の範囲 / blast 飛び散る床に巻き込まれる半径
##  wave  床の割れが走る距離(機体の中心から) / past 相手を通り過ぎる距離 / span 突き進む距離の範囲
##  shots 光弾ごとの [撃つ時刻, 撃つ翼, 相手の動きを読む割合]
const MOVES := {
    "二連斬り": {"clip": "Attack_Slash", "range": Vector2(1.2, 3.2), "weight": 1.3, "rest": 0.7, "lead": 0.12,
        "aim": 0.60, "turn": Vector2(0.82, 1.02), "hits": [Vector2(0.65, 0.79), Vector2(1.02, 1.24)], "keep": 1.25, "damage": 22},
    "薙ぎ払い": {"clip": "Attack_Sweep", "range": Vector2(1.7, 3.3), "weight": 1.2, "rest": 0.75, "lead": 0.12,
        "aim": 0.76, "hits": [Vector2(0.83, 1.00)], "keep": 1.25, "damage": 30},
    "飛翔叩きつけ": {"clip": "Attack_HeavySlam", "range": Vector2(2.9, 7.5), "weight": 1.1, "rest": 0.75, "lead": 0.25,
        "aim": 1.00, "hits": [Vector2(1.12, 1.26)], "land": 1.25, "stop": 2.0, "go": Vector2(0.4, 6.0), "blast": 0.7,
        "wave": 6.0, "damage": 38},
    "突進突き": {"clip": "Thrust_Ready", "range": Vector2(5.0, 40.0), "weight": 1.0, "rest": 0.6, "lead": 0.22,
        "aim": 0.82, "past": 2.2, "span": Vector2(6.0, 30.0), "damage": 34},
    "翼の光弾": {"clip": "Attack_WingShot", "range": Vector2(4.2, 26.0), "weight": 1.0, "rest": 0.6,
        "aim": 0.72, "damage": 15, "shots": [[0.95, "lamp_L", 0.0], [1.12, "lamp_R", 0.9], [1.29, "lamp_L", 0.0],
            [1.46, "lamp_R", 1.0], [1.63, "lamp_L", 0.5], [1.80, "lamp_R", 1.0]]},
    "翼刃の開放": {"clip": "Attack_WingBurst", "range": Vector2(0.0, 1.45), "weight": 0.9, "rest": 0.7,
        "aim": 0.70, "hits": [Vector2(0.72, 0.92)], "damage": 26},
}
## 足が床を踏む時刻と足、土ぼこりの強さ
const STEPS := {
    "Attack_Slash": [[0.77, "foot_R", 0.45], [1.60, "foot_L", 0.4]],
    "Attack_Sweep": [[0.97, "foot_R", 0.5]],
    "Attack_HeavySlam": [[0.36, "foot_L", 0.35], [1.25, "foot_L", 0.65]],
    "Thrust_Ready": [[0.90, "foot_R", 0.4]],
    "Thrust_End": [[0.17, "foot_R", 0.6]],
    "Attack_WingShot": [[0.76, "foot_R", 0.35]],
    "Back": [[0.44, "foot_R", 0.4]],
    "Intro": [[0.50, "foot_L", 0.7]],
    "Defeat": [[0.56, "foot_R", 0.4], [1.72, "foot_R", 0.45]],
}

# 各技の予備動作・当たり・威力は固定し、装甲を失うほど次の技までの間を詰める。
var rest_scale := 1.0
var hold_attack := false
var phase := "stopped"
var id := ""
var clip := "Intro"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 宙から落ちる間と飛び抜けている間。車体の壁を外し、カメラは振り向かない
var passing := false

var _root: Node3D
var _actor: Actor
var _slash: Slash
var _shots: Shots
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _gait := 0.0
## 横へ回る速さと向き(1 で機体の左)
var _pace := 0.0
var _sway := 1.0
var _link_time := LINK
var _aimed := false
var _spent := false
## 今どの当たりの間にいるか。外にいる時は -1
var _swing := -1
var _crowded := false
## 動作に書かれた進みに掛ける割合。落ちる所までの距離を相手に合わせる
var _stretch := 1.0
var _run_left := 0.0
var _wave := -1.0
var _fired := 0
var _edges: Array[PackedVector3Array] = []
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _slash = Slash.new()
    _slash.name = "PaladinSlash"
    _slash.keep = GLOW_STEPS * 7
    _slash.strong = 0.6
    world.add_child(_slash)
    _shots = Shots.new()
    _shots.name = "PaladinShots"
    _shots.join(actor.model)
    _rng.randomize()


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
    if _slash != null:
        _drop_effects()
        _shots.clear()


## よろけない間。宙や突進の途中で止めると、その場で浮いたまま固まってしまう。
func steady() -> bool:
    return phase == "boot" or phase == "glide" or clip == "Dash" or clip == "Thrust_Ready" and clip_time > 0.88 \
        or clip == "Thrust_End" and clip_time < 0.36 or clip == "Attack_HeavySlam" and clip_time > 0.34 and clip_time < 1.27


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
    _slash.clear()
    _wave = -1.0
    _swing = -1
    _edges.clear()


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    _wait = pause
    _seek = 0.0
    _pace = 0.0
    _sway = 1.0 if _rng.randf() < 0.5 else -1.0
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
        # 翼は横まで届くので、脇に回られていても出せる
        if gap > (1.7 if key == "翼刃の開放" else 0.6):
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.45, 0.8][mini(_recent.size() - ago, 3)]
        # 足元では使える技が1つだけなので、間を置けば続けて出してよい
        if again <= 0.0 and distance < NEAR and _seek > 1.0:
            again = 0.5
        var w := float(m.weight) * again
        if key == "翼刃の開放" and gap > 0.9:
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
    _swing = -1
    _stretch = 1.0
    _fired = 0
    _show(_m.clip, 0.0)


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


## 相手へ向き直りながら、歩いて寄る・横へ回る・その場で向くを選び、技の間合いを作る。
func _walk(dt: float, player_pos: Vector3) -> void:
    var gap := absf(angle_difference(_root.rotation.y, _bearing(player_pos)))
    _face(_bearing(player_pos), TURN, dt)
    var distance := _floor(player_pos - _root.global_position).length()
    _gait = move_toward(_gait, WALK_SPEED if gap < 0.7 and distance > FAR else 0.0, DRIFT * dt)
    _drive(_gait * dt)
    var circling := _gait < 0.2 and gap < 0.35 and distance > NEAR and distance < FAR + 0.6 and link >= 1.0
    _pace = move_toward(_pace, SIDE_SPEED if circling else 0.0, 4.0 * dt)
    var side := _forward().cross(Vector3.DOWN) * _pace * _sway * dt
    _root.position += Vector3(side.x, 0.0, side.z)
    if _gait > 0.35:
        _loop("Walk", dt * maxf(0.45, _gait / WALK_SPEED))
    elif _pace > 0.15:
        _loop("Side" if _sway > 0.0 else "SideR", dt * maxf(0.45, _pace / SIDE_SPEED))
    else:
        _loop("Idle", dt)


## 繰り返す動作を進める。
func _loop(next: String, dt: float) -> void:
    _show(next, fposmod((clip_time if next == clip else 0.0) + dt, _actor.clip_length(next)), 0.34)


## 動作に書かれた道筋の差だけ機体を進める。踏み込みは、相手に keep より近づいた所で止める。
func _follow(t0: float, t: float, player_pos: Vector3 = Vector3.INF) -> void:
    var step := (_actor.travel(clip, t) - _actor.travel(clip, t0)).z * _stretch
    if step > 0.0 and _m.has("keep") and phase == "attack" and player_pos.is_finite():
        var away := _floor(player_pos - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)
        if absf(away.x) < 0.9 and away.z > 0.0:
            step = minf(step, maxf(0.0, away.z - float(_m.keep)))
    _drive(step)


## 剣先を相手に残したまま後ろへ跳び、低く着地して滑る。当たりはない。
func _advance_glide(dt: float, player_pos: Vector3) -> void:
    var t := clip_time + dt
    if t < 0.18:
        _face(_bearing(player_pos), TURN, dt)
    _follow(clip_time, t)
    if t >= _actor.clip_length(clip):
        _idle(0.2)
    else:
        _show(clip, t)


# --- attacks ------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    if clip == "Dash":
        _advance_run(dt)
        return
    var t0 := clip_time
    var t := t0 + dt
    var goal := player_pos + _player_run * float(_m.get("lead", 0.0))
    if not _aimed:
        if t < float(_m.aim):
            _face(_bearing(goal), 2.8, dt)
        else:
            _aimed = true
            _commit(_floor(goal))
    elif _m.has("turn") and t > _m.turn.x and t < _m.turn.y:
        _face(_bearing(goal), 1.4, dt)
    _follow(t0, t, player_pos)
    if id == "飛翔叩きつけ":
        passing = t > 0.36 and t < float(_m.land)
        if t0 < float(_m.land) and t >= float(_m.land):
            _stretch = 1.0
            _wave = float(_m.stop) + 0.4
            _shots.strike(_strike(), 0.8, _forward() * 0.5)
    elif clip == "Thrust_End":
        passing = t < 0.20
    if t < _actor.clip_length(clip):
        _show(clip, t)
    elif clip == "Thrust_Ready":
        _show("Dash", 0.0, 0.10)
    else:
        _crowded = _floor(player_pos - _root.global_position).length() < CROWD
        _idle(float(_m.rest) * rest_scale)


## 叩きつけた剣が落ちる所。
func _strike() -> Vector3:
    return _floor(_root.global_position) + _forward() * float(_m.stop)


## 向きと狙いが決まった瞬間。ここから先は変えない。
func _commit(goal: Vector3) -> void:
    var gap := (goal - _floor(_root.global_position)).length()
    match id:
        "飛翔叩きつけ":
            _stretch = clampf(gap - float(_m.stop), _m.go.x, _m.go.y) \
                / (_actor.travel(clip, float(_m.land)).z - _actor.travel(clip, clip_time).z)
        "突進突き":
            _run_left = clampf(gap + float(_m.past), _m.span.x, _m.span.y) - _actor.travel(clip, 99.0).z - SKID


## 剣を突き出したまま、床すれすれを飛び抜ける。
func _advance_run(dt: float) -> void:
    passing = true
    var step := minf(_run_left, RUSH * dt)
    _drive(step)
    _run_left -= step
    if _run_left <= 0.01:
        _show("Thrust_End", 0.0, 0.08)
    else:
        _loop("Dash", dt)


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


## 剣や翼の線が、前のコマの位置から今の位置まで動く間に相手へ触れたか。速い振りがすり抜けないよう細かく刻む。
func _swept(parts: Array[PackedVector3Array], foot: Vector3, radius: float) -> bool:
    var before := _edges
    _edges = parts
    if before.size() != parts.size():
        before = parts
    for s in 8:
        var u := (s + 1) / 8.0
        for k in parts.size():
            for i in parts[k].size() - 1:
                if _touches(before[k][i].lerp(parts[k][i], u), before[k][i + 1].lerp(parts[k][i + 1], u), foot, radius + SERA_RADIUS):
                    return true
    return false


func _result(player_pos: Vector3, along: Vector3 = Vector3.ZERO) -> Dictionary:
    _spent = true
    # 機体から離れる向きに、刃が動いた向きを足した方へ飛ばす
    var push := (_floor(player_pos - _root.global_position).normalized() + _floor(along).normalized()).normalized()
    return {"damage": _m.damage, "direction": push if not push.is_zero_approx() else _forward()}


## 表示中の姿勢で当たりを調べ、残光を剣と翼に合わせる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    var hits: Array[Dictionary] = []
    for s in _shots.advance(dt, player_pos):
        hits.append({"damage": s.damage, "direction": s.push})
    if phase != "attack":
        return hits
    var hit := {}
    match id:
        "飛翔叩きつけ":
            hit = _slam(player_pos, dt)
        "突進突き":
            hit = _pierce(player_pos)
        "翼の光弾":
            _shoot(player_pos)
        _:
            hit = _cut(player_pos)
    if not hit.is_empty():
        hits.append(hit)
    return hits


## 今が当たる間か。次の間に入ったら、もう一度当たるようにする。
func _open() -> bool:
    var now := -1
    for i in _m.hits.size():
        if clip_time >= _m.hits[i].x and clip_time <= _m.hits[i].y:
            now = i
    if now != _swing:
        _swing = now
        _edges.clear()
        if now >= 0:
            _spent = false
    if now < 0:
        _fade()
    return now >= 0


## 刃の残光。前のコマの向きから今の向きへ、刃の根元を中心に弧で刻んで足す。判定の前に呼ぶ。
func _glow(parts: Array[PackedVector3Array]) -> void:
    var before := _edges if _edges.size() == parts.size() else parts
    for s in GLOW_STEPS:
        var u := (s + 1.0) / GLOW_STEPS
        var ends: Array[Vector3] = []
        for k in parts.size():
            var n := parts[k].size()
            var old := before[k][n - 1] - before[k][n - 2]
            var now := parts[k][n - 1] - parts[k][n - 2]
            var root := before[k][n - 2].lerp(parts[k][n - 2], u)
            var tip := root + old.normalized().slerp(now.normalized(), u) * lerpf(old.length(), now.length(), u)
            ends.append_array([root.lerp(tip, 0.45), tip])
        _slash.add(ends)


func _fade() -> void:
    for s in GLOW_STEPS:
        _slash.fade()


## 剣、または両方の翼の刃が、相手に触れたか。
func _cut(player_pos: Vector3) -> Dictionary:
    if not _open():
        return {}
    var parts: Array[PackedVector3Array] = []
    var wide := EDGE
    if id == "翼刃の開放":
        wide = WING_EDGE
        for side in ["L", "R"]:
            var line := PackedVector3Array([_actor.point("wing_%s0" % side), _actor.point("wing_%s1" % side), _actor.point("wing_%s2" % side)])
            parts.append(line)
    else:
        var line := PackedVector3Array([_actor.point("grip"), _actor.point("tip")])
        parts.append(line)
    _glow(parts)
    var along := Vector3.ZERO if _edges.is_empty() or parts.size() > 1 else parts[0][1] - _edges[0][1]
    if _swept(parts, player_pos, wide) and not _spent:
        return _result(player_pos, along)
    return {}


## 飛翔叩きつけ。落ちてくる剣と、剣が割った床、そこから前へ走る割れ。どれか1回だけ当たる。
func _slam(player_pos: Vector3, dt: float) -> Dictionary:
    var here := _floor(_root.global_position)
    if _open():
        var line := PackedVector3Array([_actor.point("grip"), _actor.point("tip")])
        _glow([line])
        if _swept([line], player_pos, EDGE) and not _spent:
            return _result(player_pos)
    if _wave < 0.0:
        return {}
    var p := _floor(player_pos - here).rotated(Vector3.UP, -_root.rotation.y)
    if is_equal_approx(_wave, float(_m.stop) + 0.4) and not _spent and player_pos.y < 0.9 \
            and Vector2(p.x, p.z - clampf(p.z, float(_m.stop) - 0.4, float(_m.stop) + 0.3)).length() < float(_m.blast):
        return _result(player_pos)
    var back := _wave
    _wave = minf(_wave + WAVE_SPEED * dt, _m.wave)
    # 割れが進んだ所の床をはね上げる
    if floorf(_wave / 0.6) > floorf(back / 0.6):
        _shots.strike(here + _forward() * _wave, 0.32, _forward() * 0.6)
    var struck: bool = not _spent and player_pos.y < 1.2 and absf(p.x) <= WAVE_HALF and p.z >= back - 0.3 and p.z <= _wave + 0.3
    if _wave >= float(_m.wave):
        _wave = -1.0
    return _result(player_pos) if struck else {}


## 突き。突き出した剣と、その後ろから来る機体。
func _pierce(player_pos: Vector3) -> Dictionary:
    if clip != "Dash" and not (clip == "Thrust_Ready" and clip_time > 0.94) and not (clip == "Thrust_End" and clip_time < 0.16):
        _fade()
        _edges.clear()
        return {}
    var line := PackedVector3Array([_actor.point("grip"), _actor.point("tip")])
    if (_swept([line], player_pos, EDGE) or _bumps(RAM, player_pos)) and not _spent:
        return _result(player_pos, _forward())
    return {}


func _bumps(box: AABB, player_pos: Vector3) -> bool:
    var p := _floor(player_pos - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)
    p.y = player_pos.y
    return box.grow(SERA_RADIUS).has_point(p)


## 翼の灯りから、光弾を1つずつ撃つ。止まっている相手と走り続ける相手の、どちらにも当たるよう狙いを散らす。
func _shoot(player_pos: Vector3) -> void:
    if _fired >= _m.shots.size() or clip_time < float(_m.shots[_fired][0]):
        return
    var shot: Array = _m.shots[_fired]
    _fired += 1
    var from: Array[Vector3] = [_actor.point(shot[1])]
    var ways: Array[Vector3] = [_forward()]
    var time := from[0].distance_to(player_pos) / 24.0
    _shots.fire(from, ways, _floor(player_pos + _player_run * time * float(shot[2])), {"size": 0.15, "speed": 24.0, "arc": 0.10,
        "blast": 0.6, "damage": _m.damage})


# --- being hit ----------------------------------------------------------

## よろけ。起動中、宙にいる間、突進と後ろへ滑る間は受け付けない。
func interrupt() -> void:
    if phase == "stopped" or phase == "fall" or steady():
        return
    phase = "hurt"
    id = ""
    passing = false
    _stretch = 1.0
    _gait = 0.0
    _drop_effects()
    clip = ""
    _show("Hit", 0.0)


## 撃破。宙にいる時は、降りながら崩れ落ちる。
func fall() -> void:
    var high := clip == "Dash" or clip == "Back" or clip == "Attack_HeavySlam" and passing
    _run_left = 0.9 if clip == "Dash" else 0.0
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
    var before := clip
    var from := clip_time
    _step(dt, player_pos, stunned)
    if clip == before:
        for foot: Array in STEPS.get(clip, []):
            if from < float(foot[0]) and clip_time >= float(foot[0]):
                _shots.dust(_actor.point(foot[1]), foot[2])


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
        # 突進の途中で倒れた時は、勢いを残して前へ崩れる
        var slide := _run_left * minf(1.0, dt * 5.0)
        _run_left -= slide
        _drive(slide)
        _show("Defeat", minf(clip_time + dt, _actor.clip_length("Defeat")))
        return
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    if stunned and phase != "hurt" and not steady():
        return
    match phase:
        "boot", "hurt":
            _follow(clip_time, clip_time + dt)
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.35)
        "idle":
            # 震えの間は現在の技や着地を最後まで通し、次の攻撃を始めない。
            if hold_attack:
                _wait = 0.0
                _loop("Idle", dt)
                return
            _wait -= dt
            _walk(dt, player_pos)
            if _wait <= 0.0:
                if _crowded:
                    _crowded = false
                    if _floor(player_pos - _root.global_position).length() < CROWD and _rng.randf() < GLIDE_ODDS:
                        phase = "glide"
                        _stretch = 1.0
                        _gait = 0.0
                        _show("Back", 0.0)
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
