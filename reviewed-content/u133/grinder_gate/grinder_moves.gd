extends RefCounted
## グラインダーの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は動作の列で、下の表が、いつ狙いを決め、どこへ届かせ、いつ当たるかを決める。
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Actor = preload("res://grinder_gate/grinder_actor.gd")
const SERA_RADIUS := 0.29
const SERA_EYES := 1.35
const LINK := 0.26
const TURN := 0.9
## 車輪が1回転して進む距離と、その間に前輪を切って曲がる角度
const STRIDE := 7.0372
const BEND := PI / 6.0
const CRUISE := 4.8
const REVERSE := 3.4
const DRIVE := 12.795
## ここまで近づいたら詰めない。これより近いと、後ろへ下がって間合いを作る
const NEAR := 6.6
const CLOSE := 4.6
## 走りながら、待ちながら、上体を相手へ向けられる角度と、砲で追える角度
const TWIST := 0.70
const TRACK := 0.52
## 回転する刃の中心(前腕から見た位置)と、歯先までの半径
const HUB := Vector3(0.0, -1.6, 0.0)
const TEETH := 1.34

## 時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  site  刃が届く所(動作の始まりの機体から見た x, z)。相手がここへ来る向きに車体を回す
##  aim   この時刻で向きと行き先が決まる / go 届く所を相手に合わせて余分に進む間 / step 余分に進める距離の幅
##  hit   刃が触れて当たる間 / fire 撃つ時刻と砲身と先読みの秒(3連射は、走れば外れる。最後の同時撃ちだけ行き先を読む) / lock 撃つ何秒前に狙いを止めるか / sweep 横へなぐ射撃
##  past  突進で相手を通り過ぎる距離 / far 突進で走る距離の範囲
##  damage 威力。砲は1発分、pair は左右同時の1組分
const MOVES := {
    "鋸のなぎ払い": {"clip": "SawSweep", "range": Vector2(0.0, 8.8), "weight": 1.2, "rest": 0.35,
        "site": Vector2(0.0, 5.7), "aim": 0.76, "go": Vector2(0.78, 1.26), "step": Vector2(-1.6, 2.9),
        "hit": Vector2(1.08, 1.40), "damage": 30},
    "鋸の振り下ろし": {"clip": "SawSlam", "range": Vector2(4.4, 9.4), "weight": 1.0, "rest": 0.4,
        "site": Vector2(0.0, 6.2), "aim": 0.96, "go": Vector2(0.98, 1.36), "step": Vector2(-1.4, 2.9),
        "hit": Vector2(1.24, 1.44), "damage": 38},
    "ドリフト斬り": {"clip": "DriftCut", "range": Vector2(6.4, 11.6), "weight": 1.1, "rest": 0.5,
        "site": Vector2(0.6, 8.9), "aim": 0.92, "go": Vector2(0.98, 1.50), "step": Vector2(-1.8, 2.6),
        "hit": Vector2(1.08, 1.86), "damage": 34},
    "双砲の3連射": {"clip": "TwinCannon", "range": Vector2(8.0, 27.0), "weight": 1.2, "rest": 0.5,
        "site": Vector2.ZERO, "aim": 0.72, "lock": 0.16, "fire": [[1.05, "A", 0.0], [1.42, "B", 0.0], [1.79, "A", 0.0], [2.32, "AB", 0.35]],
        "size": 0.26, "speed": 42.0, "blast": 0.85, "damage": 14, "pair": 26},
    "双砲の掃射": {"clip": "CannonSweep", "range": Vector2(6.0, 18.0), "weight": 0.9, "rest": 0.6,
        "site": Vector2.ZERO, "aim": 0.90, "sweep": true, "fire": [[1.05, "A"], [1.165, "B"], [1.28, "A"], [1.395, "B"],
        [1.51, "A"], [1.625, "B"], [1.74, "A"], [1.855, "B"], [1.97, "A"], [2.085, "B"], [2.20, "A"], [2.315, "B"], [2.43, "A"]],
        "size": 0.19, "speed": 48.0, "blast": 0.85, "damage": 12},
    "突進": {"clip": "RamReady", "range": Vector2(8.0, 40.0), "weight": 1.0, "rest": 0.6, "lead": 0.25,
        "site": Vector2.ZERO, "aim": 0.98, "past": 2.0, "far": Vector2(3.0, 28.0), "damage": 36},
}
## 重い所が床を打つ時刻と場所、土ぼこりの強さ、流れる向き(前が正)。強さ1以上は破片も飛ぶ
const STEPS := {
    "SawSweep": [[0.40, "Wheel_RL", 0.4, -0.4], [1.12, "Wheel_RL", 0.6, -0.6], [1.12, "Wheel_RR", 0.6, -0.6], [1.36, "Wheel_FR", 0.8, 0.2]],
    "SawSlam": [[1.385, "SawBlade", 2.0, 0.5], [1.40, "Wheel_FL", 0.7, 0.0], [1.40, "Wheel_FR", 0.7, 0.0], [1.56, "SawBlade", 0.7, -0.8], [1.74, "SawBlade", 0.7, -0.8],
        [1.92, "SawBlade", 0.7, -0.8], [2.10, "SawBlade", 0.6, -0.7], [2.28, "SawBlade", 0.5, -0.6], [2.43, "Wheel_RL", 0.5, 0.0], [2.79, "Wheel_RR", 0.5, 0.0], [3.03, "SawBlade", 1.2, 0.0]],
    "DriftCut": [[0.60, "Wheel_RL", 0.5, -0.9], [0.72, "Wheel_RR", 0.5, -0.9], [0.84, "Wheel_RL", 0.6, -0.9], [0.98, "Wheel_RR", 0.7, -1.0], [1.24, "Wheel_RL", 0.7, 0.0],
        [1.34, "Wheel_RR", 0.7, 0.0], [1.46, "Wheel_RL", 0.8, 0.0], [1.58, "Wheel_RR", 0.8, 0.0], [1.72, "Wheel_RL", 0.7, 0.0], [1.92, "Wheel_FL", 0.8, 0.0]],
    "TwinCannon": [[1.08, "Wheel_RR", 0.4, -0.6], [1.45, "Wheel_RR", 0.4, -0.6], [1.82, "Wheel_RR", 0.4, -0.6], [2.35, "Wheel_RL", 0.7, -0.9], [2.35, "Wheel_RR", 0.7, -0.9]],
    "RamReady": [[0.56, "Wheel_RL", 0.4, -0.9], [0.68, "Wheel_RR", 0.5, -0.9], [0.80, "Wheel_RL", 0.6, -0.9], [0.92, "Wheel_RR", 0.6, -0.9], [1.04, "Wheel_RL", 0.7, -1.0],
        [1.18, "Wheel_RR", 0.9, -1.0], [1.22, "Wheel_RL", 0.9, -1.0]],
    "Ram": [[0.14, "Wheel_RL", 0.4, 0.3], [0.41, "Wheel_RR", 0.4, 0.3]],
    "RamEnd": [[0.08, "Wheel_FL", 0.6, 1.0], [0.18, "Wheel_FR", 0.6, 1.0], [0.30, "Wheel_FL", 0.6, 1.0], [0.44, "Wheel_FR", 0.6, 0.8], [0.60, "Wheel_FL", 0.5, 0.6],
        [0.93, "Wheel_RL", 0.8, 0.0], [0.93, "Wheel_RR", 0.8, 0.0]],
    "Intro": [[3.57, "Wheel_RR", 0.4, 0.0], [5.03, "Wheel_FL", 0.8, 0.0], [5.03, "Wheel_FR", 0.8, 0.0]],
    "Hit": [[0.10, "Wheel_FL", 0.5, 0.0]],
    "Down": [[1.56, "SawBlade", 1.0, 0.0], [2.12, "Wheel_FL", 0.8, 0.0], [2.12, "Wheel_FR", 0.8, 0.0]],
}

var phase := "stopped"
var id := ""
var clip := "Idle"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 突進で走っている間。車体の壁を外し、カメラは振り向かない
var passing := false

var _root: Node3D
var _actor: Actor
var _slash: Slash
var _shots: Shots
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _along := 0.0
var _aimed := false
var _spent := false
var _goal := Vector3.ZERO
var _run_left := 0.0
var _gait := 0.0
var _bend := 0.0
var _speed := 0.0
var _wrapped := false
var _elapsed := 0.0
var _edges := PackedVector3Array()
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _slash = Slash.new()
    _slash.name = "GrinderSlash"
    world.add_child(_slash)
    _shots = Shots.new()
    _shots.name = "GrinderShots"
    _shots.join(actor.model)
    _rng.randomize()


func begin() -> void:
    if phase == "stopped":
        phase = "wake"
        _show("Intro", 0.0)


func title() -> String:
    return id


func stop() -> void:
    phase = "stopped"
    id = ""
    passing = false
    if _slash != null:
        _slash.clear()
        _shots.clear()


func pose() -> void:
    dirty = false
    _actor.apply_pose(clip, clip_time, link, _wrapped, _elapsed)
    _wrapped = false
    _elapsed = 0.0


func in_ram() -> bool:
    return clip in ["RamReady", "Ram", "RamEnd"]


static func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)


func _forward() -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)


func _show(next: String, time: float) -> void:
    if next != clip:
        _actor.capture_link()
        link = 0.0
        clip = next
    clip_time = time
    dirty = true


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    _wait = pause
    _seek = 0.0
    _speed = 0.0
    _slash.clear()
    _show("Idle", 0.0)


# --- choosing -----------------------------------------------------------

## 刃の届く所が相手に重なる車体の向き。
func _heading(m: Dictionary, goal: Vector3, from: Vector3) -> float:
    var away := _floor(goal - from)
    return atan2(away.x, away.z) - asin(clampf(m.site.x / maxf(0.5, away.length()), -0.6, 0.6))


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var distance := _floor(player_pos - _root.global_position).length()
    var total := 0.0
    var odds := {}
    for key: String in MOVES:
        var m: Dictionary = MOVES[key]
        if distance < m.range.x or distance > m.range.y:
            continue
        if key != "突進" and absf(angle_difference(_root.rotation.y, _heading(m, player_pos, _root.global_position))) > 0.55:
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.45, 0.8][mini(_recent.size() - ago, 3)]
        var w := float(m.weight) * again
        if w > 0.0:
            odds[key] = w
            total += w
    var roll := _rng.randf() * total
    for key: String in odds:
        roll -= odds[key]
        if roll <= 0.0:
            return key
    # 後ろや横へ回り込まれ続けたら、走って間合いを取り直す
    return "突進" if _seek > 2.6 else ""


func _begin(key: String) -> void:
    id = key
    _m = MOVES[key]
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()
    phase = "attack"
    _aimed = false
    _spent = false
    _along = 0.0
    _edges.clear()
    _show(_m.clip, 0.0)


# --- movement -----------------------------------------------------------

## 構えの間だけ、その場で向きを合わせる。
func _face(yaw: float, rate: float, dt: float) -> void:
    var gap := angle_difference(_root.rotation.y, yaw)
    var turn := clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * rate, dt * rate)
    _root.rotation.y += turn
    _actor.roll_wheels(0.0, turn)


func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


func _move(step: Vector3) -> void:
    _root.position.x += step.x
    _root.position.z += step.z


## 止まり切るまで、残った勢いで重く流れる。
func _coast(dt: float, brake: float) -> void:
    _speed = move_toward(_speed, 0.0, brake * dt)
    _move(_forward() * _speed * dt)
    _actor.roll_wheels(_speed * dt, 0.0)


## 動作に書かれた道筋(動作の始まりの向きが基準)に、相手へ届かせる分を足して、車体を進める。
func _follow(t0: float, t: float, dt: float) -> void:
    var a := _actor.travel(clip, t0)
    var b := _actor.travel(clip, t)
    var step := Vector3(b.x - a.x, 0.0, b.z - a.z)
    if _m.has("go"):
        var extra := _along * (smoothstep(_m.go.x, _m.go.y, t) - smoothstep(_m.go.x, _m.go.y, t0))
        step.z += extra
        _actor.roll_wheels(extra, 0.0)
    _move(step.rotated(Vector3.UP, _root.rotation.y - a.y))
    _root.rotation.y += b.y - a.y
    _speed = step.z / dt


## 車として動く。遠ければ前輪を切って寄り、近すぎれば下がり、向きが大きくずれたらその場で回る。
func _prowl(dt: float, player_pos: Vector3, chase: bool) -> void:
    var gap := angle_difference(_root.rotation.y, _bearing(player_pos))
    var far := _floor(player_pos - _root.global_position).length()
    var want := 0.0
    if chase and absf(gap) < (0.95 if _gait > 0.3 else 0.6) and far > NEAR:
        want = CRUISE
    elif chase and far < CLOSE and absf(gap) < 1.0:
        want = -REVERSE
    _gait = move_toward(_gait, want, (6.0 if want == 0.0 else 4.0) * dt)
    if absf(_gait) > 0.25:
        var step := _gait * dt
        _bend = move_toward(_bend, clampf(gap * 4.0, -1.0, 1.0) if _gait > 0.0 else 0.0, 3.0 * dt)
        var turn := _bend * BEND / STRIDE * step
        _root.rotation.y += turn * 0.5
        _move(_forward() * step)
        _root.rotation.y += turn * 0.5
        _loop("Back" if _gait < 0.0 else ("SteerL" if _bend > 0.0 else "SteerR") if absf(_bend) > (0.35 if clip.begins_with("Steer") else 0.6) else "Drive", absf(step) / STRIDE)
        return
    _bend = 0.0
    var turning := clip in ["TurnL", "TurnR"]
    if absf(gap) > (0.10 if turning else 0.26):
        var next := "TurnL" if gap > 0.0 else "TurnR"
        var t0 := clip_time if clip == next else 0.0
        var whole := _actor.travel(next, _actor.clip_length(next)).y
        var again := _loop(next, dt / _actor.clip_length(next) * clampf(absf(gap) * 2.6, 0.5, 1.9 if chase else 1.1))
        _root.rotation.y += _actor.travel(next, clip_time).y - _actor.travel(next, t0).y + (whole if again else 0.0)
    else:
        _loop("Idle", dt / _actor.clip_length("Idle"))


## 繰り返す動作を、1周を1とした量だけ進める。走る動作どうしは、車輪の角度をそろえてつなぐ。
## 戻り値は、頭へ戻ったか。描画までに2コマ進むこともあるので、_wrapped は姿勢を反映するまで残す。
func _loop(next: String, turns: float) -> bool:
    var length := _actor.clip_length(next)
    var from := 0.0
    if next == clip or next in ["Drive", "SteerL", "SteerR"] and clip in ["Drive", "SteerL", "SteerR"]:
        from = clip_time / _actor.clip_length(clip) * length
    var to := from + turns * length
    _wrapped = _wrapped or to >= length
    _show(next, fposmod(to, length))
    return to >= length


# --- watching -----------------------------------------------------------

## 目は相手を見続け、上体は相手の方へ向く。砲を使う間は、砲身の線が相手を通るように腰を回す。
func _watch(dt: float, player_pos: Vector3) -> void:
    _elapsed += dt
    _actor.gaze = player_pos + Vector3.UP * SERA_EYES
    _actor.gaze_weight = move_toward(_actor.gaze_weight, 1.0 if phase in ["idle", "attack"] else 0.0, dt * 4.0)
    var goal := 0.0
    var ease := 5.0
    var rate := 1.8
    if phase == "idle":
        goal = clampf(angle_difference(_root.rotation.y, _bearing(player_pos)), -TWIST, TWIST)
        ease = 3.0
        rate = 1.2
    elif phase == "attack" and _m.has("fire"):
        if clip_time < 0.55:
            goal = _actor.twist * 0.9
        elif _m.has("sweep"):
            goal = _actor.twist if _aimed else _gun_twist(player_pos, "")
        elif clip_time > float(_m.fire.back()[0]):
            goal = _actor.twist if clip_time < 2.62 else 0.0
        else:
            goal = _actor.twist
            for shot: Array in _m.fire:
                if clip_time < float(shot[0]):
                    if clip_time < float(shot[0]) - float(_m.lock):
                        _goal = _floor(player_pos + _player_run * float(shot[2]))
                        goal = _gun_twist(_goal, shot[1])
                    break
            ease = 14.0
    _actor.twist += clampf((goal - _actor.twist) * (1.0 - exp(-dt * ease)), -dt * rate, dt * rate)


## 砲身の線が goal を通る腰の角度。barrel が空なら、車体の正面が相手を向く角度。
func _gun_twist(goal: Vector3, barrel: String) -> float:
    if barrel.is_empty():
        return clampf(angle_difference(_root.rotation.y, _bearing(goal)), -TRACK, TRACK)
    var hub := _actor.point("Turret")
    var muzzle := (_actor.point("Muzzle_A") + _actor.point("Muzzle_B")) * 0.5 if barrel == "AB" else _actor.point("Muzzle_" + barrel)
    var way := _floor(muzzle - _actor.point("Barrel_" + barrel[0]) if barrel != "AB" else muzzle - (_actor.point("Barrel_A") + _actor.point("Barrel_B")) * 0.5).normalized()
    var side := _floor(muzzle - hub).dot(Vector3(way.z, 0.0, -way.x))
    var away := _floor(goal - hub)
    var bearing := atan2(away.x, away.z) - asin(clampf(side / maxf(1.0, away.length()), -0.7, 0.7))
    return clampf(_actor.twist + angle_difference(atan2(way.x, way.z), bearing), -TRACK, TRACK)


# --- attacks ------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    var goal := _floor(player_pos + _player_run * float(_m.get("lead", 0.0)))
    if not _aimed:
        var moved := _actor.travel(clip, t0)
        var base := _root.rotation.y - moved.y
        var start := _floor(_root.global_position) - Vector3(moved.x, 0.0, moved.z).rotated(Vector3.UP, base)
        if t < float(_m.aim):
            _face(_heading(_m, goal, start) + moved.y, TURN, dt)
        else:
            _aimed = true
            _goal = goal
            if _m.has("step"):
                _along = clampf((goal - start).rotated(Vector3.UP, -base).z - _m.site.y, _m.step.x, _m.step.y)
    _follow(t0, t, dt)
    for shot: Array in _m.get("fire", []):
        if t0 < float(shot[0]) and t >= float(shot[0]):
            _shoot(shot[1])
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## 下がって空転 → 走る → 急停止。向きは空転の途中で決まる。
func _advance_ram(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    var length := _actor.clip_length(clip)
    if clip == "Ram":
        var step := minf(_run_left, DRIVE * dt)
        _move(_forward() * step)
        _run_left -= step
        _speed = DRIVE
        if _run_left <= 0.0:
            _show("RamEnd", 0.0)
        else:
            _wrapped = _wrapped or t >= length
            _show(clip, fmod(t, length))
        return
    if clip == "RamReady" and t < float(_m.aim):
        _face(_bearing(player_pos + _player_run * float(_m.lead)), 1.7, dt)
    elif not _aimed:
        _aimed = true
        _run_left = clampf(_floor(player_pos - _root.global_position).dot(_forward()) + float(_m.past), _m.far.x, _m.far.y) \
            - (_actor.travel(clip, length).z - _actor.travel(clip, t0).z)
    _follow(t0, minf(t, length), dt)
    passing = clip == "RamEnd" and t < 1.0 or clip == "RamReady" and t > 1.18
    if t < length:
        _show(clip, t)
    elif clip == "RamReady":
        _show("Ram" if _run_left > 0.0 else "RamEnd", 0.0)
    else:
        _idle(float(_m.rest))


## 3連射は、狙いを止めた時に相手がいた所へ飛ぶ。掃射は、砲身が向いている先の床を順に打つ。
func _shoot(barrels: String) -> void:
    var from: Array[Vector3] = []
    var ways: Array[Vector3] = []
    for barrel in barrels:
        from.append(_actor.point("Muzzle_" + barrel))
        ways.append((from[-1] - _actor.point("Barrel_" + barrel)).normalized())
    var goal := _goal
    if _m.has("sweep"):
        var way := _floor(ways[0]).normalized()
        var out := _floor(from[0] - _root.global_position)
        var far := clampf(_floor(_goal - _root.global_position).length(), 5.0, 20.0)
        # 機体から far の円と、砲身の線が交わる所
        var along := out.dot(way)
        goal = _floor(from[0]) + way * (sqrt(maxf(0.0, along * along - out.length_squared() + far * far)) - along)
    var pair := barrels.length() > 1
    _shots.fire(from, ways, goal, {"size": _m.size, "speed": _m.speed, "arc": 0.10, "blast": _m.blast * (1.2 if pair else 1.0),
        "damage": _m.pair if pair else _m.damage})


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


## 太さを持った線の列(2点で1本)が、前のコマの位置から今の位置まで動く間に相手へ触れたか。
## 速い振りがすり抜けないよう、間を細かく刻む。
func _swept(lines: PackedVector3Array, wide: PackedFloat32Array, foot: Vector3) -> bool:
    var before := _edges if _edges.size() == lines.size() else lines
    _edges = lines
    for s in 8:
        var u := (s + 1) / 8.0
        for i in wide.size():
            if _touches(before[i * 2].lerp(lines[i * 2], u), before[i * 2 + 1].lerp(lines[i * 2 + 1], u), foot, wide[i] + SERA_RADIUS):
                return true
    return false


## 丸鋸の円盤(歯先から歯先までの線を5本)と、刃を支える前腕。
func _saw_lines() -> PackedVector3Array:
    var lines := PackedVector3Array([_actor.point("Elbow_L"), _actor.point("ForearmRoll_L", HUB)])
    for i in 5:
        var out := Vector3(sin(i * PI / 5.0), -cos(i * PI / 5.0), 0.0) * TEETH
        lines.append_array([_actor.point("ForearmRoll_L", HUB - out), _actor.point("ForearmRoll_L", HUB + out)])
    return lines


## 突進で当たるもの。丸鋸、前の鉄枠、車輪と車台。
func _ram_lines() -> PackedVector3Array:
    var lines := _saw_lines()
    lines.append_array([_actor.point("Chassis", Vector3(1.0, -0.2, 3.1)), _actor.point("Chassis", Vector3(-1.0, -0.2, 3.1)),
        _actor.point("Wheel_FL"), _actor.point("Wheel_FR"), _actor.point("Wheel_RL"), _actor.point("Wheel_RR"),
        _actor.point("Chassis", Vector3(0.0, 0.0, 2.6)), _actor.point("Chassis", Vector3(0.0, 0.0, -2.6))])
    return lines


func _result(player_pos: Vector3, along: Vector3) -> Dictionary:
    _spent = true
    # 機体から離れる向きに、当たった物が動いた向きを足した方へ飛ばす
    var push := (_floor(player_pos - _root.global_position).normalized() + _floor(along).normalized()).normalized()
    return {"damage": _m.damage, "direction": push if not push.is_zero_approx() else _forward()}


## 表示中の姿勢の刃と車体で当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    var hits: Array[Dictionary] = []
    for s in _shots.advance(dt, player_pos):
        hits.append({"damage": s.damage, "direction": s.push})
    if phase != "attack":
        return hits
    if id == "突進":
        if clip == "Ram" or clip == "RamReady" and clip_time > 1.20 or clip == "RamEnd" and clip_time < 0.62:
            if _swept(_ram_lines(), [0.35, 0.10, 0.10, 0.10, 0.10, 0.10, 0.6, 1.0, 1.0, 1.1], player_pos) and not _spent:
                hits.append(_result(player_pos, _forward()))
        return hits
    if not _m.has("hit") or clip_time < _m.hit.x or clip_time > _m.hit.y:
        _slash.fade()
        _edges.clear()
        return hits
    var last := _edges
    var lines := _saw_lines()
    _slash.add([_actor.point("ForearmRoll_L", HUB + Vector3.DOWN * TEETH * 0.55), _actor.point("ForearmRoll_L", HUB + Vector3.DOWN * TEETH)] as Array[Vector3])
    if _swept(lines, [0.35, 0.10, 0.10, 0.10, 0.10, 0.10], player_pos) and not _spent:
        hits.append(_result(player_pos, lines[1] - last[1] if last.size() > 1 else _forward()))
    return hits


# --- being hit ----------------------------------------------------------

## よろけ。起きる途中と突進の間は受け付けない。
func interrupt() -> void:
    if phase in ["stopped", "fall", "wake"] or in_ram():
        return
    phase = "hurt"
    id = ""
    passing = false
    _gait = 0.0
    _speed = clampf(_speed, -3.0, 5.0)
    _slash.clear()
    clip = ""
    _show("Hit", 0.0)


## 撃破。走っていた勢いで流れながら、力が抜けて崩れる。
func fall() -> void:
    phase = "fall"
    id = ""
    passing = true
    _slash.clear()
    _shots.clear()
    _speed = DRIVE if clip == "Ram" else clampf(_speed, -3.0, DRIVE)
    _show("Down", 0.0)


## 撃破の動作が終わるまでの秒数。
func fall_time() -> float:
    return _actor.clip_length("Down")


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / LINK)
    var before := clip
    var from := clip_time
    _step(dt, player_pos, stunned)
    _watch(dt, player_pos)
    if clip != before:
        return
    for mark: Array in STEPS.get(clip, []):
        if from < float(mark[0]) and clip_time >= float(mark[0]):
            var at := _actor.point(mark[1])
            var way := _forward() * float(mark[3])
            if float(mark[2]) >= 1.0:
                _shots.strike(at, mark[2], way)
            else:
                _shots.dust(at, mark[2], way)


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
        _coast(dt, 12.0)
        _show("Down", minf(clip_time + dt, _actor.clip_length("Down")))
        return
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    if stunned and phase not in ["hurt", "wake"] and not in_ram():
        if phase == "idle":
            _loop("Idle", dt / _actor.clip_length("Idle"))
        return
    match phase:
        "wake", "hurt":
            _coast(dt, 14.0)
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.4)
        "idle":
            _wait -= dt
            _prowl(dt, player_pos, _wait <= 0.0)
            if _wait <= 0.0:
                _seek += dt
                var next := _choose(player_pos)
                if not next.is_empty():
                    _begin(next)
        "attack":
            # 走っていた勢いは、構える間に消える
            _gait = move_toward(_gait, 0.0, 9.0 * dt)
            _move(_forward() * _gait * dt)
            _actor.roll_wheels(_gait * dt, 0.0)
            if id == "突進":
                _advance_ram(dt, player_pos)
            else:
                _advance_attack(dt, player_pos)
