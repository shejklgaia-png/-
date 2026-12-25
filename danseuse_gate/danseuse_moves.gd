extends RefCounted
## ダンスーズの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、下の表が、いつ狙いを決め、いつ当たるかを決める。
const Cue = preload("res://quartet_gate/quartet_cue.gd")
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Actor = preload("res://danseuse_gate/danseuse_actor.gd")
const Light = preload("res://danseuse_gate/danseuse_light.gd")
const SERA_RADIUS := 0.29
const LINK := 0.24
## 宙にいる所から倒れる時は、ゆっくりつなぐ
const DROP_LINK := 0.5
const TURN := 1.9
## 足踏みは1周で30度、歩行は1周で2.59m、滑走は1周で14m(前)と8m(後ろ)。進む速さに合わせて動作を回す
const TURN_STEP := 0.5236
const WALK_STRIDE := 2.592
const WALK_SPEED := 2.9
const FAR := 5.2
const RUSH := 17.0
const RUSH_STRIDE := 14.0
const BACK_STRIDE := 8.0
## 足元に張り付かれた時に、後ろへ滑って間合いを取り直す(速さ、秒、選ぶ割合)
const GLIDE := 11.5
const GLIDE_TIME := 0.85
const GLIDE_ODDS := 0.6
## 帯が届く距離と、床を走る波の速さ
const BAND_REACH := 7.2
const BAND_LAG := 0.09
const LANCE_REACH := 2.3
const WAVE_SPEED := 24.0
## 滑走と、貫手の踏み込みで、体に当たる範囲(機体から見た箱)
const RAM := AABB(Vector3(-1.05, 0.0, -1.2), Vector3(2.1, 3.0, 2.7))
const DIVE := AABB(Vector3(-0.3, 0.0, -0.5), Vector3(1.4, 2.6, 2.3))

## 時刻はすべて動作の中の秒。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  aim   この時刻で向きと狙いが決まり、床に合図が出る
##  hold  構えのまま溜める所(時刻、秒)
##  lit   当たる間 / land 床に着く時刻 / turn 2回転目が始まる時刻
##  side  当たる所が機体の正面からどれだけ左へ寄るか / stop 当たる所までの距離 / go 進んでよい距離の範囲
##  reach 届く距離 / from 床の波が始まる所 / inner 帯が頭上を通り、当たらない距離 / fan 帯が当たる向きの範囲(左が+)
##  wait  滑り出す時刻 / past 相手を通り過ぎる距離 / span 滑る距離の範囲 / brake 止まるのにかける秒
const MOVES := {
    "回転蹴り": {"clip": "Attack_Pirouette", "range": Vector2(0.0, 4.0), "weight": 1.2, "rest": 0.7,
        "aim": 0.12, "hold": Vector2(0.36, 0.48), "lit": Vector2(0.60, 1.34), "turn": 0.98, "reach": 3.8, "damage": 20},
    "踵落とし": {"clip": "Attack_AxeHeel", "range": Vector2(0.0, 6.6), "weight": 1.0, "rest": 0.7, "lead": 0.15,
        "aim": 0.34, "hold": Vector2(0.72, 0.34), "lit": Vector2(0.885, 1.0), "land": 0.955, "from": 1.4, "reach": 7.4, "damage": 32},
    "貫手": {"clip": "Attack_HandLance", "range": Vector2(2.6, 8.0), "weight": 1.1, "rest": 0.6, "lead": 0.2,
        "aim": 0.12, "hold": Vector2(0.33, 0.42), "lit": Vector2(0.46, 0.74), "side": 0.85, "stop": 3.3, "go": Vector2(0.4, 4.5), "damage": 28},
    "リボン薙ぎ": {"clip": "Attack_RibbonSweep", "range": Vector2(3.6, 7.4), "weight": 1.2, "rest": 0.8,
        "aim": 0.16, "hold": Vector2(0.41, 0.46), "lit": Vector2(0.60, 0.98), "inner": 3.2, "fan": Vector2(-1.25, 0.80), "damage": 26},
    "跳躍つま先突き": {"clip": "Attack_GrandJete", "range": Vector2(4.6, 13.0), "weight": 1.0, "rest": 0.7, "lead": 0.25,
        "aim": 0.24, "hold": Vector2(0.31, 0.34), "land": 1.10, "stop": 0.5, "go": Vector2(1.5, 12.5), "blast": 2.7, "damage": 36},
    "滑走突進": {"clip": "Dash", "range": Vector2(8.5, 40.0), "weight": 1.0, "rest": 0.7, "lead": 0.25,
        "aim": 0.45, "wait": 1.0, "past": 5.0, "span": Vector2(9.0, 30.0), "brake": 0.5, "damage": 32},
}
## 前へ進む割合(動作の中の秒、割合)。モデルの動作に付いている移動量と同じ形
const LEAP := [Vector2(0.47, 0.0), Vector2(0.60, 0.2097), Vector2(0.86, 0.7097), Vector2(1.12, 1.0)]
const LUNGE := [Vector2(0.35, 0.0), Vector2(0.40, 0.20), Vector2(0.48, 0.72), Vector2(0.54, 1.0)]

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
var _cue: Cue
var _ring: Cue
var _slash: Slash
var _light: Light
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _gait := 0.0
var _clock := 0.0
var _hold := 0.0
var _link_time := LINK
var _aimed := false
var _spent := false
var _crowded := false
var _goal := Vector3.ZERO
var _travel := 0.0
var _run_left := 0.0
var _speed := 0.0
var _wave := -1.0
var _edge := PackedVector3Array()
var _swing: Array[Vector2] = []
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _cue = Cue.new()
    _cue.name = "DanseuseCue"
    world.add_child(_cue)
    _ring = Cue.new()
    _ring.name = "DanseuseShock"
    world.add_child(_ring)
    _slash = Slash.new()
    _slash.name = "DanseuseSlash"
    world.add_child(_slash)
    _light = Light.new()
    world.add_child(_light)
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
    if _cue != null:
        _drop_effects()
        _ring.hide()


## よろけない間。宙や滑走の途中で止めると、その場で浮いたまま固まってしまう。
func steady() -> bool:
    return phase == "boot" or phase == "glide" or clip == "Dash" or clip == "Attack_GrandJete" and clip_time > 0.40 and clip_time < 1.16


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
    _slash.clear()
    _light.clear()
    _wave = -1.0
    _edge.clear()
    _swing.clear()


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

## 当たる所が相手に重なる機体の向き。
func _heading(m: Dictionary, goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z) - asin(clampf(float(m.get("side", 0.0)) / maxf(1.2, away.length()), -0.7, 0.7))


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
    _clock = 0.0
    _speed = 0.0
    _travel = 0.0
    _hold = float(_m.hold.y) if _m.has("hold") else 0.0
    _show(_m.clip, 0.0, 0.34 if key == "滑走突進" else LINK)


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


## 相手を向いたまま、踵の車輪で後ろへ滑る。当たりはない。
func _advance_glide(dt: float, player_pos: Vector3) -> void:
    _clock += dt
    var u := clampf((_clock - 0.10) / GLIDE_TIME, 0.0, 1.0)
    var step := GLIDE * sin(PI * sqrt(u)) * dt
    _loop("Back", step / BACK_STRIDE)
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
    if id == "滑走突進":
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
        _face(_heading(_m, goal), 2.6, dt)
    elif not _aimed:
        _aimed = true
        _goal = _floor(goal)
        _commit()
    if id == "跳躍つま先突き" or id == "貫手":
        var path := LEAP if id == "跳躍つま先突き" else LUNGE
        _drive(_travel * (_share(path, t) - _share(path, t0)))
        passing = t > 0.50 and t < float(_m.land) if id == "跳躍つま先突き" else t > 0.36 and t < 0.55
    if _m.has("land") and t0 < float(_m.land) and t >= float(_m.land):
        if id == "踵落とし":
            _wave = float(_m.from)
            _ring.shock(_floor(_root.global_position) + _forward() * float(_m.from), 1.1)
        else:
            _ring.shock(_floor(_root.global_position) + _forward() * float(_m.stop), _m.blast)
    if t >= _actor.clip_length(clip):
        _crowded = _floor(player_pos - _root.global_position).length() < 3.4
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## 向きと狙いが決まった瞬間。ここから先は変えない。
func _commit() -> void:
    var here := _floor(_root.global_position)
    var away := (_goal - here).length()
    match id:
        "回転蹴り":
            _cue.arc(here, _forward(), _m.reach, 1, 0.0, TAU)
        "踵落とし":
            _cue.lane(here, _forward(), _m.reach, Light.WAVE_HALF, Light.WAVE_HALF, 0.8)
        "貫手":
            _travel = clampf(away - float(_m.stop), _m.go.x, _m.go.y)
            _cue.lane(here + _forward().cross(Vector3.DOWN) * float(_m.side), _forward(), _travel + 4.0, 0.8, 1.3, 0.9)
        "リボン薙ぎ":
            _cue.band(here, _forward(), _m.inner, BAND_REACH, _m.fan.y, _m.fan.x)
        "跳躍つま先突き":
            _travel = clampf(away - float(_m.stop), _m.go.x, _m.go.y)
            _cue.arc(here + _forward() * (_travel + float(_m.stop)), _forward(), _m.blast, 1, 0.0, TAU)


## 低く構える → 踵の車輪で滑り抜ける → 止まる。
func _advance_rush(dt: float, player_pos: Vector3) -> void:
    _clock += dt
    if _clock < float(_m.aim):
        _loop("Dash", dt * 0.4)
        _face(_bearing(player_pos + _player_run * float(_m.lead)), 2.4, dt)
        return
    if not _aimed:
        _aimed = true
        var away := _floor(player_pos - _root.global_position)
        _run_left = clampf(away.dot(_forward()) + float(_m.past), _m.span.x, _m.span.y)
        _cue.lane(_floor(_root.global_position), _forward(), _run_left + 1.2, RAM.end.x, -RAM.position.x, 1.0)
    if _clock < float(_m.wait):
        # 飛び出す前に、わずかに身を引く
        _loop("Dash", dt * 0.4)
        _drive(-1.1 * dt * sin(PI * clampf((_clock - float(_m.aim)) / (float(_m.wait) - float(_m.aim)), 0.0, 1.0)))
        return
    passing = true
    # 止まるのに要る距離を残して減速する
    var stop: float = RUSH * float(_m.brake) * 0.5
    _speed = move_toward(_speed, RUSH, 70.0 * dt) if _run_left > stop else maxf(0.0, RUSH * sqrt(maxf(0.0, _run_left / stop)))
    var step := minf(_run_left, _speed * dt)
    _loop("Dash", maxf(step / RUSH_STRIDE, dt * 0.4))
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
    for s in 6:
        var u := (s + 1) / 6.0
        for i in line.size() - 1:
            if _touches(before[i].lerp(line[i], u), before[i + 1].lerp(line[i + 1], u), foot, radius + SERA_RADIUS):
                return true
    return false


func _result(player_pos: Vector3, from: Vector3) -> Dictionary:
    _spent = true
    var push := _floor(player_pos - from).normalized()
    return {"damage": _m.damage, "direction": push if not push.is_zero_approx() else _forward()}


## 表示中の姿勢で当たりを調べ、光を手足に合わせる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Dictionary:
    if phase != "attack":
        return {}
    match id:
        "回転蹴り":
            return _spin(player_pos)
        "踵落とし":
            return _drop_heel(player_pos, dt)
        "貫手":
            return _thrust(player_pos)
        "リボン薙ぎ":
            return _sweep(player_pos)
        "跳躍つま先突き":
            if clip_time >= float(_m.land) and not _spent:
                _spent = true
                _cue.hide()
                var at := _root.global_position + _forward() * float(_m.stop)
                if player_pos.y < 1.0 and _floor(player_pos - at).length() <= float(_m.blast) + 0.10:
                    return _result(player_pos, at)
        "滑走突進":
            if not _spent and passing and _speed > 5.0:
                if _bumps(RAM, player_pos):
                    return _result(player_pos, _root.global_position)
    return {}


func _bumps(box: AABB, player_pos: Vector3) -> bool:
    var p := _floor(player_pos - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)
    p.y = player_pos.y
    return box.grow(SERA_RADIUS).has_point(p)


## 回転蹴り。つま先と、脚の下に引く光の刃。2回転のそれぞれで1回ずつ当たる。
func _spin(player_pos: Vector3) -> Dictionary:
    if clip_time < _m.lit.x or clip_time > _m.lit.y:
        _edge.clear()
        _slash.fade()
        if clip_time > _m.lit.y:
            _cue.hide()
        return {}
    var toe := _actor.point("tip_toe_R")
    var knee := _actor.point("kneelink_R")
    var axis := _actor.point("tip_toe_L")
    var out := _floor(toe - axis).normalized()
    var root := _floor(axis) + out * 0.55 + Vector3.UP * minf(1.25, knee.y)
    var tip := toe + out * 0.12
    var second := clip_time >= float(_m.turn)
    if second and not _m.has("again"):
        _m = _m.duplicate()
        _m["again"] = true
        _spent = false
    _slash.add([root, tip])
    if _swept([root, tip], player_pos, 0.14) and not _spent:
        return _result(player_pos, axis)
    return {}


## 踵落とし。落ちてくる脚と、着いた所から床を走る波。
func _drop_heel(player_pos: Vector3, dt: float) -> Dictionary:
    if clip_time >= _m.lit.x and clip_time <= _m.lit.y:
        var shin := _actor.point("kneelink_R")
        var toe := _actor.point("tip_toe_R")
        _slash.add([shin.lerp(toe, 0.35), toe])
        if _swept([shin, toe], player_pos, 0.18) and not _spent:
            return _result(player_pos, _root.global_position)
    else:
        _slash.fade()
    if _wave < 0.0:
        return {}
    var here := _floor(_root.global_position)
    var back := _wave
    _wave = minf(_wave + WAVE_SPEED * dt, _m.reach)
    var fade := 1.0 - smoothstep(float(_m.reach) - 1.6, float(_m.reach), _wave)
    _light.wave(here + _forward() * _wave, _forward(), fade)
    if _wave >= float(_m.reach):
        _wave = -1.0
        _cue.hide()
        _light.clear()
    var p := _floor(player_pos - here).rotated(Vector3.UP, -_root.rotation.y)
    if not _spent and player_pos.y < 0.9 and absf(p.x) <= Light.WAVE_HALF + 0.12 and p.z >= back - 0.5 and p.z <= maxf(back, _wave) + 0.35:
        return _result(player_pos, here)
    return {}


## 貫手。跳び込む体と、突き出す間だけ指先から伸びる光の槍。
func _thrust(player_pos: Vector3) -> Dictionary:
    if passing and not _spent and _bumps(DIVE, player_pos):
        return _result(player_pos, _root.global_position)
    if clip_time < _m.lit.x or clip_time > _m.lit.y:
        _edge.clear()
        _light.clear()
        if clip_time > _m.lit.y:
            _cue.hide()
        return {}
    var elbow := _actor.point("forearm_R")
    var hand := _actor.point("tip_hand_R")
    var grown := smoothstep(_m.lit.x, float(_m.lit.x) + 0.07, clip_time) * (1.0 - smoothstep(float(_m.lit.y) - 0.10, _m.lit.y, clip_time))
    var tip := hand + (hand - elbow).normalized() * LANCE_REACH * grown
    _light.lance(hand.lerp(elbow, 0.12), tip)
    if _swept([elbow, tip], player_pos, 0.16) and grown > 0.3 and not _spent:
        return _result(player_pos, _root.global_position)
    return {}


## リボン薙ぎ。指先から垂れて床の近くを流れる光の帯。先ほど遅れて付いてくる。
func _sweep(player_pos: Vector3) -> Dictionary:
    if clip_time < float(_m.hold.x) or clip_time > float(_m.lit.y) + 0.16:
        _light.clear()
        _edge.clear()
        _swing.clear()
        return {}
    var here := _floor(_root.global_position)
    var hand := _actor.point("tip_hand_R")
    var arm := _floor(hand - here)
    var angle := atan2(arm.x, arm.z)
    if not _swing.is_empty():
        angle = _swing[-1].y + angle_difference(_swing[-1].y, angle)
    _swing.append(Vector2(clip_time, angle))
    while _swing.size() > 2 and _swing[1].x < clip_time - BAND_LAG:
        _swing.pop_front()
    var open := smoothstep(float(_m.lit.x) - 0.08, float(_m.lit.x) + 0.04, clip_time) * (1.0 - smoothstep(float(_m.lit.y), float(_m.lit.y) + 0.16, clip_time))
    if open < 0.02:
        _light.clear()
        return {}
    var line := PackedVector3Array()
    for i in Light.BANDS + 1:
        var u := float(i) / Light.BANDS
        var a := _swing_at(clip_time - BAND_LAG * u * u)
        var far := lerpf(arm.length(), BAND_REACH, u * open)
        var high := lerpf(hand.y, 1.0 + 0.16 * sin(u * 10.0 - clip_time * 24.0), smoothstep(0.05, 0.42, u))
        line.append(here + Vector3(sin(a) * far, high, cos(a) * far))
    _light.band(line, clip_time)
    if clip_time > _m.lit.y:
        _cue.hide()
        _edge.clear()
        return {}
    # 振り始めと振り終わりの帯は、合図の扇より外では当てない
    var side := angle_difference(_root.rotation.y, _bearing(player_pos))
    var within: bool = side > float(_m.fan.x) - 0.08 and side < float(_m.fan.y) + 0.08
    if clip_time >= _m.lit.x and _swept(line, player_pos, 0.16) and within and not _spent:
        return _result(player_pos, here)
    return {}


func _swing_at(t: float) -> float:
    for i in range(_swing.size() - 1, 0, -1):
        if t >= _swing[i - 1].x:
            return lerpf(_swing[i - 1].y, _swing[i].y, clampf(inverse_lerp(_swing[i - 1].x, _swing[i].x, t), 0.0, 1.0))
    return _swing[0].y


# --- being hit ----------------------------------------------------------

## よろけ。起動中、跳躍の空中、滑走の間は受け付けない。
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
    var high := clip == "Dash" or clip == "Attack_GrandJete"
    phase = "fall"
    id = ""
    passing = true
    _drop_effects()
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
                    if _floor(player_pos - _root.global_position).length() < 3.4 and _rng.randf() < GLIDE_ODDS:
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
