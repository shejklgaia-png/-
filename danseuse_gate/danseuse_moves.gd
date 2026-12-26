extends RefCounted
## ダンスーズの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、下の表が、いつ狙いを決め、いつ当たるかを決める。
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Impact = preload("res://boss_motion/impact.gd")
const Actor = preload("res://danseuse_gate/danseuse_actor.gd")
const SERA_RADIUS := 0.29
const LINK := 0.24
## 撃たれた衝撃は動作の最初の数コマにある。長くつなぐと消えてしまう
const JOLT := 0.10
## 宙にいる所から倒れる時は、ゆっくりつなぐ
const DROP_LINK := 0.5
const TURN := 1.9
## 足踏みは1周で75度、歩行は1周で3.6m。進む速さに合わせて動作を回す
const TURN_STEP := 1.309
const WALK_STRIDE := 3.6
const WALK_SPEED := 2.9
const FAR := 5.2
const RUSH := 17.0
## 滑走を止めて向き直るまでに滑る距離。Dash_End がこの分を進む
const SKID := 7.0
## 足元に張り付かれた時に、後ろへ跳んで間合いを取り直す(選ぶ割合)
const GLIDE_ODDS := 0.6
## 滑走で当たる機体の前面(機体から見た箱)。横へ流した脚は、関節をつないだ線で調べる
const RAM := AABB(Vector3(-0.7, 0.0, -0.6), Vector3(1.3, 2.6, 2.1))

## 時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  aim   この時刻で向きと狙いが決まる
##  hits  脚、指先、紐が実際に触れて当たる間。1つの間に1回だけ当たる / wide その太さの半分
##  stop  当てる所までの距離 / go 進んでよい距離の範囲。この2つで、動作に書かれた踏み込みを相手までの距離に合わせる
##  land  踵やつま先が床を打つ時刻、打つ骨、強さ
##  side  相手を右へどれだけ外して滑り抜けるか / past 相手を通り過ぎる距離 / span 滑る距離の範囲
const MOVES := {
    "回転蹴り": {"clip": "Attack_Pirouette", "range": Vector2(0.0, 3.8), "weight": 1.2, "rest": 0.4,
        "aim": 0.60, "hits": [Vector2(0.90, 1.24), Vector2(1.26, 1.70)], "wide": 0.13, "damage": 20},
    "踵落とし": {"clip": "Attack_AxeHeel", "range": Vector2(0.0, 5.4), "weight": 1.0, "rest": 0.4, "lead": 0.15,
        "aim": 0.95, "hits": [Vector2(1.07, 1.26)], "wide": 0.15, "stop": 2.3, "go": Vector2(0.0, 2.6),
        "land": [1.20, "foot_R", 0.9], "damage": 32},
    "貫手": {"clip": "Attack_HandLance", "range": Vector2(1.6, 7.0), "weight": 1.1, "rest": 0.35, "lead": 0.2,
        "aim": 0.80, "hits": [Vector2(0.86, 1.10)], "wide": 0.13, "stop": 2.2, "go": Vector2(0.0, 4.6), "damage": 28},
    "リボン薙ぎ": {"clip": "Attack_RibbonSweep", "range": Vector2(2.8, 6.2), "weight": 1.2, "rest": 0.4,
        "aim": 0.92, "hits": [Vector2(1.00, 1.34)], "wide": 0.08, "damage": 26},
    "跳躍つま先突き": {"clip": "Attack_GrandJete", "range": Vector2(4.0, 13.0), "weight": 1.0, "rest": 0.4, "lead": 0.25,
        "aim": 0.58, "hits": [Vector2(1.14, 1.40)], "wide": 0.17, "stop": 1.1, "go": Vector2(1.5, 12.5),
        "land": [1.335, "tip_toe_R", 0.8], "damage": 36},
    "滑走突進": {"clip": "Dash_Ready", "range": Vector2(8.5, 40.0), "weight": 1.0, "rest": 0.4, "lead": 0.25,
        "aim": 0.94, "wide": 0.14, "side": 1.6, "past": 6.0, "span": Vector2(9.5, 30.0), "damage": 32},
}
## 足が床を踏む時刻と足、土ぼこりの強さ
const STEPS := {
    "Attack_Pirouette": [[2.04, "tip_toe_R", 0.3]],
    "Attack_HandLance": [[0.33, "foot_R", 0.25], [1.05, "foot_R", 0.7]],
    "Attack_RibbonSweep": [[1.14, "foot_R", 0.5]],
    "Attack_GrandJete": [[0.65, "tip_toe_L", 0.5]],
    "Dash_Ready": [[1.03, "tip_toe_R", 0.7]],
    "Dash_End": [[0.20, "foot_L", 0.6], [0.36, "foot_L", 0.6], [0.60, "tip_toe_R", 0.5]],
    "Back": [[0.31, "tip_toe_L", 0.4], [0.86, "foot_L", 0.5]],
    "Defeat": [[3.14, "kneelink_L", 0.6]],
}

var phase := "stopped"
var id := ""
var clip := "Intro"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 跳んでいる間と滑り抜けている間。車体の壁を外し、カメラは振り向かない
var passing := false

var _root: Node3D
var _actor: Actor
var _slash: Slash
var _impact: Impact
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _gait := 0.0
var _link_time := LINK
var _aimed := false
var _spent := false
## 今どの当たりの間にいるか。外にいる時は -1
var _swing := -1
var _crowded := false
## 動作に書かれた進みに掛ける割合。跳躍の距離を相手に合わせる
var _stretch := 1.0
var _run_left := 0.0
## 踵やつま先が床を打った。次に姿勢を反映した所で、その足元に破片を出す
var _struck := false
var _edges: Array[PackedVector3Array] = []
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _slash = Slash.new()
    _slash.name = "DanseuseSlash"
    world.add_child(_slash)
    _impact = Impact.new()
    _impact.name = "DanseuseImpact"
    world.add_child(_impact)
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
        _impact.clear()


## よろけない間。宙や滑走の途中で止めると、その場で浮いたまま固まってしまう。
func steady() -> bool:
    return phase == "boot" or phase == "glide" or clip == "Dash" or clip == "Dash_Ready" and clip_time > 1.02 \
        or clip == "Dash_End" and clip_time < 0.62 or clip == "Attack_GrandJete" and clip_time > 0.60 and clip_time < 1.36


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
    _swing = -1
    _edges.clear()


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    _wait = pause
    _seek = 0.0
    _drop_effects()
    _show("Idle", 0.0, 0.3)


# --- choosing -----------------------------------------------------------

## 技を当てる機体の向き。滑走は相手を右脚の側へ外して抜ける。
func _heading(m: Dictionary, goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position).length()
    return _bearing(goal) + asin(clampf(float(m.get("side", 0.0)) / maxf(2.0, away), 0.0, 0.7))


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var distance := _floor(player_pos - _root.global_position).length()
    var total := 0.0
    var odds := {}
    for key: String in MOVES:
        var m: Dictionary = MOVES[key]
        if distance < m.range.x or distance > m.range.y:
            continue
        # 回転蹴りは全周に当たるので、背中に回られていても出せる
        if key != "回転蹴り" and absf(angle_difference(_root.rotation.y, _heading(m, player_pos))) > 0.6:
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.45, 0.8][mini(_recent.size() - ago, 3)]
        # 足元では使える技が2つだけなので、間を置けば続けて出してよい
        if again <= 0.0 and distance < 2.6 and _seek > 1.2:
            again = 0.5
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
    _m = MOVES[key]
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()
    phase = "attack"
    _aimed = false
    _spent = false
    _swing = -1
    _stretch = 1.0
    _struck = false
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


## 相手へ向き直りながら、歩く・足踏みで回るを選び、技の間合いを作る。
func _walk(dt: float, player_pos: Vector3) -> void:
    var gap := absf(angle_difference(_root.rotation.y, _bearing(player_pos)))
    var turning := _face(_bearing(player_pos), TURN, dt)
    var distance := _floor(player_pos - _root.global_position).length()
    _gait = move_toward(_gait, WALK_SPEED if gap < 0.7 and distance > FAR else 0.0, 8.0 * dt)
    _drive(_gait * dt)
    if _gait > 0.35:
        _loop("Walk", dt * _gait / WALK_STRIDE)
    elif absf(turning) > 0.25 or (clip == "Turn" or clip == "TurnR") and absf(turning) > 0.08:
        _loop("Turn" if turning > 0.0 else "TurnR", dt * clampf(absf(turning), 0.4, TURN) / TURN_STEP)
    else:
        _loop("Idle", dt / _actor.clip_length("Idle"))


## 繰り返す動作を、1周を1とした量だけ進める。
func _loop(next: String, turns: float) -> void:
    var length := _actor.clip_length(next)
    _show(next, fposmod((clip_time if next == clip else 0.0) + turns * length, length), 0.26)


## 動作に書かれた道筋の差だけ機体を進める。向き直りながら滑って止まる道筋は、横のずれと向きも含む。
func _follow(t0: float, t: float) -> void:
    var a := _actor.travel(clip, t0)
    var b := _actor.travel(clip, t)
    var step := Vector3(b.x - a.x, 0.0, b.z - a.z).rotated(Vector3.UP, _root.rotation.y - a.y) * _stretch
    _root.position.x += step.x
    _root.position.z += step.z
    _root.rotation.y += b.y - a.y


## 相手を向いたまま、両足で踏み切って後ろへ跳び、片足で柔らかく降りる。当たりはない。
func _advance_glide(dt: float, player_pos: Vector3) -> void:
    var t := clip_time + dt
    if t < 0.24:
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
    if not _aimed:
        var goal := player_pos + _player_run * float(_m.get("lead", 0.0))
        if t < float(_m.aim):
            _face(_heading(_m, goal), 2.6, dt)
        else:
            _aimed = true
            _commit(_floor(goal))
    _follow(t0, t)
    if id == "跳躍つま先突き":
        passing = t > 0.68 and t < 1.30
    elif id == "貫手":
        passing = t > 0.84 and t < 1.06
    elif clip == "Dash_End":
        passing = t < 0.46
    if _m.has("land") and t0 < float(_m.land[0]) and t >= float(_m.land[0]):
        _struck = true
    if t < _actor.clip_length(clip):
        _show(clip, t)
    elif clip == "Dash_Ready":
        _show("Dash", 0.0, 0.10)
    else:
        _crowded = _floor(player_pos - _root.global_position).length() < 3.4
        _idle(float(_m.rest))


## 向きと狙いが決まった瞬間。ここから先は変えない。
func _commit(goal: Vector3) -> void:
    var gap := (goal - _floor(_root.global_position)).length()
    if id == "滑走突進":
        _run_left = clampf(gap + float(_m.past), _m.span.x, _m.span.y) - _actor.travel("Dash_Ready", 99.0).z - SKID
    elif _m.has("stop"):
        _stretch = clampf(gap - float(_m.stop), _m.go.x, _m.go.y) / _actor.travel(clip, 99.0).z


## 片脚の車輪で床を滑り抜ける。もう片方の脚は、右後ろへ流したまま。
func _advance_run(dt: float) -> void:
    passing = true
    var step := minf(_run_left, RUSH * dt)
    _drive(step)
    _run_left -= step
    if _run_left <= 0.01:
        _show("Dash_End", 0.0, 0.08)
    else:
        _loop("Dash", dt / _actor.clip_length("Dash"))


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


## 脚、指先、紐の線が、前のコマの位置から今の位置まで動く間に相手へ触れたか。速い振りがすり抜けないよう細かく刻む。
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


## 表示中の姿勢で当たりを調べ、残光を脚と紐に合わせる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    var hits: Array[Dictionary] = []
    _impact.advance(dt)
    if phase != "attack":
        return hits
    if _struck:
        _struck = false
        _impact.strike(_actor.point(_m.land[1]), float(_m.land[2]), _forward() * 0.5)
    var hit := _pass(player_pos) if id == "滑走突進" else _cut(player_pos)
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
        _slash.fade()
    return now >= 0


## 技で使う部分の線。脚は腿からつま先、腕は肘から指先、薙ぎは2本の紐の芯。
func _parts() -> Array[PackedVector3Array]:
    match id:
        "貫手":
            return [PackedVector3Array([_actor.point("forearm_R"), _actor.point("hand_R"), _actor.point("tip_hand_R")])]
        "リボン薙ぎ":
            return [_actor.cable(0), _actor.cable(1)]
    return [PackedVector3Array([_actor.point("thigh_R"), _actor.point("kneelink_R"), _actor.point("foot_R"), _actor.point("tip_toe_R")])]


## 残光は、つま先、指先、紐の曲がり目の、いちばん速い所にだけ細く引く。
func _glow(parts: Array[PackedVector3Array]) -> void:
    if id == "リボン薙ぎ":
        _slash.add([parts[0][3].lerp(parts[0][4], 0.5), parts[0][5], parts[1][2].lerp(parts[1][3], 0.75), parts[1][4]])
    else:
        var last := parts[0].size() - 1
        _slash.add([parts[0][last - 1], parts[0][last]])


## 蹴り、突き、薙ぎ。動いた線が相手に触れたか。
func _cut(player_pos: Vector3) -> Dictionary:
    if not _open():
        return {}
    var parts := _parts()
    _glow(parts)
    var along := Vector3.ZERO
    if not _edges.is_empty():
        var tip := parts[0].size() / 2 if id == "リボン薙ぎ" else parts[0].size() - 1
        along = parts[0][tip] - _edges[0][tip]
    if _swept(parts, player_pos, float(_m.wide)) and not _spent:
        return _result(player_pos, along)
    return {}


## 滑走。右後ろへ流した脚と、滑り込む機体。
func _pass(player_pos: Vector3) -> Dictionary:
    if clip != "Dash" and not (clip == "Dash_Ready" and clip_time > 1.10) and not (clip == "Dash_End" and clip_time < 0.34):
        _slash.fade()
        _edges.clear()
        return {}
    var parts := _parts()
    _glow(parts)
    if (_swept(parts, player_pos, float(_m.wide)) or _bumps(RAM, player_pos)) and not _spent:
        return _result(player_pos, _forward())
    return {}


func _bumps(box: AABB, player_pos: Vector3) -> bool:
    var p := _floor(player_pos - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)
    p.y = player_pos.y
    return box.grow(SERA_RADIUS).has_point(p)


# --- being hit ----------------------------------------------------------

## よろけ。起動中、跳躍の空中、滑走と飛び退きの間は受け付けない。
func interrupt() -> void:
    if phase == "stopped" or phase == "fall" or steady():
        return
    phase = "hurt"
    id = ""
    passing = false
    _gait = 0.0
    _drop_effects()
    clip = ""
    _show("Hit", 0.0, JOLT)


## 撃破。宙にいる時は、降りながら崩れ落ちる。
func fall() -> void:
    var high := clip == "Dash" or clip == "Back" or clip == "Attack_GrandJete" and passing
    _run_left = 1.6 if clip == "Dash" else 0.0
    phase = "fall"
    id = ""
    passing = true
    _drop_effects()
    _show("Defeat", 0.0, DROP_LINK if high else JOLT)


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
                _impact.dust(_actor.point(foot[1]), foot[2])


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
        # 滑走の途中で倒れた時は、勢いを残して前へ崩れる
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
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.35)
        "idle":
            _wait -= dt
            _walk(dt, player_pos)
            if _wait <= 0.0:
                if _crowded:
                    _crowded = false
                    if _floor(player_pos - _root.global_position).length() < 3.4 and _rng.randf() < GLIDE_ODDS:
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
