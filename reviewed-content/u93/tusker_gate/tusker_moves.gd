extends RefCounted
## 六輪牙獣の戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は動作の列で、下の表が、いつ狙いを決め、どこまで車体が進み、いつ当たるかを決める。
const Cue = preload("res://kite_gate/kite_telegraph.gd")
const Actor = preload("res://tusker_gate/tusker_actor.gd")
const SERA_RADIUS := 0.29
const LINK := 0.26
const TURN := 1.4
const CREEP := 2.6
const DRIVE := 10.89
## 動作の中の爪先と牙の先(関節から見た位置)
const CLAW_TIP := Vector3(-0.504, -1.462, 0.0)
const TUSK_TIP := Vector3(0.0, -1.013, 0.351)
const SHELL_SPEED := 46.0
const BLAST := 2.0
## 突進で当たる幅。畳んだ腕までを含む(+X=機体の左)
const RAM := AABB(Vector3(-4.7, 0.0, -1.5), Vector3(10.1, 3.2, 7.1))

## 時刻はすべて動作の中の秒。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  site  打点(機体から見た x, z)。相手がここへ来る向きに車体を回す
##  aim   この時刻で向きと行き先が決まり、床に合図が出る     go 車体が進む時間     step 進める距離の幅
##  hold  [時刻, 秒数] 振り出す前の溜め。合図を見てから避ける間になる
##  hit   [開始, 終了, 部位, 半径, 威力]
const MOVES := {
    "爪の薙ぎ払い": {"clip": "Claw", "range": Vector2(6.8, 13.0), "weight": 1.2, "rest": 0.8,
        "site": Vector2(3.2, 9.4), "aim": 0.60, "hold": [0.66, 0.12], "go": Vector2(0.70, 1.0), "step": Vector2(-2.6, 3.4), "cue": 2.0,
        "hit": [0.92, 1.14, "claw", 0.45, 30]},
    "爪の突き": {"clip": "ClawGrab", "range": Vector2(7.4, 15.0), "weight": 1.0, "rest": 0.9,
        "site": Vector2(4.1, 10.0), "aim": 0.50, "hold": [0.56, 0.30], "go": Vector2(0.60, 0.88), "step": Vector2(-2.4, 5.0), "cue": -1.5,
        "hit": [0.76, 0.98, "claw", 0.45, 28]},
    "牙の突き上げ": {"clip": "Tusk", "range": Vector2(0.0, 9.0), "weight": 1.3, "rest": 0.7,
        "site": Vector2(0.0, 6.0), "aim": 0.46, "hold": [0.57, 0.42], "go": Vector2(0.60, 0.84), "step": Vector2(-0.8, 3.0), "cue": -1.3,
        "hit": [0.64, 0.90, "tusk", 0.50, 26]},
    "砲撃": {"clip": "Cannon", "range": Vector2(11.0, 27.0), "weight": 1.1, "rest": 0.9, "lead": 0.35,
        "site": Vector2(-3.48, 9.42), "slope": 0.131, "aim": 0.72, "fire": 1.25, "damage": 32},
    "突進": {"clip": "TruckIn", "range": Vector2(9.0, 40.0), "weight": 1.0, "rest": 1.0, "lead": 0.25,
        "site": Vector2.ZERO, "aim": 0.42, "past": 3.0, "far": Vector2(9.0, 30.0), "damage": 36},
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
var _cue: Cue
var _spot: Cue
var _ring: Cue
var _shell: MeshInstance3D
var _flash: MeshInstance3D
var _flash_left := 0.0
var _shell_to := Vector3.INF
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _from := Vector3.ZERO
var _along := 0.0
var _aimed := false
var _spent := false
var _held := 0.0
var _run_left := 0.0
var _speed := 0.0
var _edges: Array[Vector3] = []
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    var cues: Array[Cue] = []
    for key in ["TuskerCue", "TuskerShellCue", "TuskerShock"]:
        var cue := Cue.new()
        cue.name = key
        world.add_child(cue)
        cues.append(cue)
    _cue = cues[0]
    _spot = cues[1]
    _ring = cues[2]
    _shell = _ball("TuskerShell", 0.34, Color(1.0, 0.72, 0.30))
    _shell.scale.z = 2.2
    _flash = _ball("TuskerFlash", 1.0, Color(1.0, 0.80, 0.45))
    world.add_child(_shell)
    world.add_child(_flash)
    _rng.randomize()


func _ball(key: String, radius: float, tint: Color) -> MeshInstance3D:
    var ball := SphereMesh.new()
    ball.radius = radius
    ball.height = radius * 2.0
    ball.radial_segments = 16
    ball.rings = 8
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.albedo_color = tint
    ball.material = glow
    var node := MeshInstance3D.new()
    node.name = key
    node.mesh = ball
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.hide()
    return node


func begin() -> void:
    if phase == "stopped":
        phase = "roar"
        _show("Roar", 0.0)


func title() -> String:
    return id


func stop() -> void:
    phase = "stopped"
    id = ""
    passing = false
    _clear_shot()
    if _cue != null:
        _cue.hide()
        _ring.hide()


func in_truck() -> bool:
    return clip in ["TruckIn", "ChargeReady", "Charge", "ChargeEnd", "TruckOut"]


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
    _cue.hide()
    _show("Idle", 0.0)


# --- choosing -----------------------------------------------------------

## 打点が相手に重なる車体の向き。
func _heading(m: Dictionary, goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    var far := maxf(0.5, away.length())
    var side: float = m.site.x + float(m.get("slope", 0.0)) * (far - m.site.y)
    return atan2(away.x, away.z) - asin(clampf(side / far, -0.6, 0.6))


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var distance := _floor(player_pos - _root.global_position).length()
    var total := 0.0
    var odds := {}
    for key: String in MOVES:
        var m: Dictionary = MOVES[key]
        if distance < m.range.x or distance > m.range.y:
            continue
        if key != "突進" and absf(angle_difference(_root.rotation.y, _heading(m, player_pos))) > 0.55:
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
    return "突進" if _seek > 3.0 else ""


func _begin(key: String) -> void:
    id = key
    _m = MOVES[key]
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()
    phase = "attack"
    _aimed = false
    _spent = false
    _held = 0.0
    _edges.clear()
    _show(_m.clip, 0.0)


# --- movement -----------------------------------------------------------

func _face(yaw: float, rate: float, dt: float) -> void:
    var gap := angle_difference(_root.rotation.y, yaw)
    var turn := clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * rate, dt * rate)
    _root.rotation.y += turn
    _actor.roll_wheels(0.0, turn)


func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


func _drive(step: float, roll: bool = true) -> void:
    var p := _root.global_position + _forward() * step
    _root.position.x = p.x
    _root.position.z = p.z
    if roll:
        _actor.roll_wheels(step, 0.0)


func _seek_player(dt: float, player_pos: Vector3) -> void:
    _seek += dt
    _face(_bearing(player_pos), TURN, dt)
    var distance := _floor(player_pos - _root.global_position).length()
    if distance > 8.0 and absf(angle_difference(_root.rotation.y, _bearing(player_pos))) < 0.6:
        _drive(minf(distance - 8.0, CREEP * dt))
    _show("Idle", fmod(clip_time + dt, _actor.clip_length("Idle")))
    var next := _choose(player_pos)
    if not next.is_empty():
        _begin(next)


# --- attacks ------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> Dictionary:
    if id == "突進":
        return _advance_charge(dt, player_pos)
    var t0 := clip_time
    var t := t0 + dt
    if _m.has("hold") and t >= float(_m.hold[0]) and _held < float(_m.hold[1]):
        # 完全には止めず、わずかに沈み続ける
        _held += dt
        t = t0 + dt * 0.08
    var goal := player_pos + _player_run * float(_m.get("lead", 0.0))
    if t < float(_m.aim):
        _face(_heading(_m, goal), TURN, dt)
    elif not _aimed:
        _aimed = true
        _from = _floor(_root.global_position)
        if _m.has("fire"):
            _shell_to = _floor(goal)
            _spot.arc(_shell_to, _forward(), BLAST, 1, 0.0, TAU)
        else:
            var local := _floor(goal - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)
            _along = clampf(local.z - _m.site.y, _m.step.x, _m.step.y)
            var at := _from + Vector3(_m.site.x, 0.0, _m.site.y + _along).rotated(Vector3.UP, _root.rotation.y)
            var size := float(_m.cue)
            if size > 0.0:
                _cue.arc(at, _forward(), size, 1, 0.0, TAU)
            else:
                _cue.lane(at - _forward() * 3.0, _forward(), 3.6, -size, -size, 0.8)
    if _aimed and _m.has("go"):
        var u0 := smoothstep(_m.go.x, _m.go.y, t0)
        _drive(_along * (smoothstep(_m.go.x, _m.go.y, t) - u0))
    if _m.has("fire") and t0 < float(_m.fire) and t >= float(_m.fire):
        _shoot()
    if _m.has("hit") and t > float(_m.hit[1]):
        _cue.hide()
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    else:
        _show(clip, t)
    return {}


## 変形 → 空転 → 走る → 止まる → 戻る。向きは空転の途中で決まる。
func _advance_charge(dt: float, player_pos: Vector3) -> Dictionary:
    var t := clip_time + dt
    var length := _actor.clip_length(clip)
    match clip:
        "TruckIn", "ChargeReady":
            if clip == "TruckIn" or t < float(_m.aim):
                _face(_bearing(player_pos + _player_run * float(_m.lead)), 1.8, dt)
            elif not _aimed:
                _aimed = true
                var away := _floor(player_pos - _root.global_position)
                _run_left = clampf(away.dot(_forward()) + float(_m.past), _m.far.x, _m.far.y)
                _cue.lane(_floor(_root.global_position), _forward(), _run_left + 5.6, RAM.end.x, -RAM.position.x, 1.2)
            if t >= length:
                _show("ChargeReady" if clip == "TruckIn" else "Charge", t - length)
                if clip == "Charge":
                    passing = true
                    _speed = DRIVE
                return {}
        "Charge":
            var step := minf(_run_left, DRIVE * dt)
            _drive(step, false)
            _run_left -= step
            if _run_left <= 0.0:
                _show("ChargeEnd", 0.0)
                return {}
            _show(clip, fmod(t, length))
            return {}
        "ChargeEnd":
            _speed = DRIVE * maxf(0.0, 1.0 - t / length)
            _drive(_speed * dt, false)
            if _speed < 3.0:
                _cue.hide()
            if t >= length:
                passing = false
                _speed = 0.0
                _show("TruckOut", 0.0)
                return {}
        "TruckOut":
            _face(_bearing(player_pos), 0.7, dt)
            if t >= length:
                _idle(float(_m.rest))
                return {}
    _show(clip, t)
    return {}


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


func _result(power: int, player_pos: Vector3, from: Vector3) -> Dictionary:
    var push := _floor(player_pos - from).normalized()
    return {"damage": power, "direction": push if not push.is_zero_approx() else _forward()}


## 表示中の姿勢の爪・牙・車体で当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3) -> Dictionary:
    if phase != "attack" or _spent:
        return {}
    if id == "突進":
        if clip != "Charge" and not (clip == "ChargeEnd" and _speed > 3.0):
            return {}
        var p := _floor(player_pos - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)
        p.y = player_pos.y
        if RAM.grow(SERA_RADIUS).has_point(p):
            _spent = true
            return _result(_m.damage, player_pos, _root.global_position)
        return {}
    if not _m.has("hit") or clip_time < float(_m.hit[0]) - 0.03:
        return {}
    var now: Array[Vector3] = []
    if _m.hit[2] == "claw":
        for key in ["A", "B", "C"]:
            now.append(_actor.point("Claw%s1_L" % key))
            now.append(_actor.point("Claw%s2_L" % key, CLAW_TIP))
        now.append(_actor.point("ClawGrip_L"))
        now.append(_actor.point("Wrist_L"))
    else:
        for key in ["Tusk_L", "Tusk_R"]:
            now.append(_actor.point(key))
            now.append(_actor.point(key, TUSK_TIP))
        now.append(now[1])
        now.append(now[3])
    var before := _edges
    _edges = now
    if before.size() != now.size() or clip_time > float(_m.hit[1]):
        return {}
    # 速い振りがすり抜けないよう、前のコマとの間を細かく刻む
    for s in 8:
        var u := (s + 1) / 8.0
        for i in range(0, now.size(), 2):
            if _touches(before[i].lerp(now[i], u), before[i + 1].lerp(now[i + 1], u), player_pos,
                    float(_m.hit[3]) + SERA_RADIUS):
                _spent = true
                return _result(_m.hit[4], player_pos, _root.global_position)
    return {}


# --- cannon -------------------------------------------------------------

func _shoot() -> void:
    var muzzle := _actor.point("Muzzle_R")
    _shell.global_position = muzzle
    _shell.show()
    _shell.look_at(_shell_to + Vector3.UP * 0.9)
    _shell.reset_physics_interpolation()
    _burst(muzzle, 1.1)


func _burst(at: Vector3, size: float) -> void:
    _flash.global_position = at
    _flash.set_meta(&"size", size)
    _flash_left = 0.16
    _flash.scale = Vector3.ONE * size * 0.5
    _flash.show()
    _flash.reset_physics_interpolation()


func _clear_shot() -> void:
    _shell_to = Vector3.INF
    if _shell != null:
        _shell.hide()
        _flash.hide()
        _spot.hide()


func _advance_shell(dt: float, player_pos: Vector3) -> Dictionary:
    if _flash_left > 0.0:
        _flash_left -= dt
        _flash.scale = Vector3.ONE * float(_flash.get_meta(&"size")) * maxf(0.05, sin(PI * clampf(_flash_left / 0.16, 0.0, 1.0) * 0.5))
        if _flash_left <= 0.0:
            _flash.hide()
    if not _shell.visible:
        return {}
    var goal := _shell_to + Vector3.UP * 0.9
    var a := _shell.global_position
    var b := a.move_toward(goal, SHELL_SPEED * dt)
    _shell.global_position = b
    var struck := _touches(a, b, player_pos, 0.34 + SERA_RADIUS)
    if not struck and b.distance_squared_to(goal) > 0.0001:
        return {}
    _shell.hide()
    _spot.hide()
    _shell_to = Vector3.INF
    _burst(b, 1.7)
    _ring.shock(_floor(b), BLAST)
    if struck or player_pos.y < 1.2 and _floor(player_pos).distance_to(_floor(b)) <= BLAST + 0.10:
        return _result(MOVES["砲撃"].damage, player_pos, a)
    return {}


# --- being hit ----------------------------------------------------------

## よろけ。変形中と突進中は受け付けない。
func interrupt() -> void:
    if phase == "stopped" or phase == "fall" or in_truck():
        return
    phase = "hurt"
    id = ""
    passing = false
    _cue.hide()
    if not _shell.visible:
        _spot.hide()
    clip = ""
    _show("Hit", 0.0)


## 撃破。トラック形態なら、急いで戻ってから崩れ落ちる。
func fall() -> void:
    phase = "fall"
    id = ""
    passing = true
    _clear_shot()
    _cue.hide()
    if clip == "TruckIn":
        _show("TruckOut", (1.0 - clip_time / _actor.clip_length("TruckIn")) * _actor.clip_length("TruckOut"))
    elif clip in ["ChargeReady", "Charge", "ChargeEnd"]:
        _show("TruckOut", 0.0)
    elif clip != "TruckOut":
        _show("Down", 0.0)


## 撃破の動作が終わるまでの秒数の目安。
func fall_time() -> float:
    return _actor.clip_length("Down") + (_actor.clip_length("TruckOut") / 2.4 if in_truck() else 0.0)


func _advance_fall(dt: float) -> void:
    _speed = move_toward(_speed, 0.0, 16.0 * dt)
    _drive(_speed * dt)
    if clip == "TruckOut":
        var t := clip_time + dt * 2.4
        if t >= _actor.clip_length(clip):
            _show("Down", 0.0)
        else:
            _show(clip, t)
    else:
        _show("Down", minf(clip_time + dt, _actor.clip_length("Down")))


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> Dictionary:
    if phase == "stopped" or dt <= 0.0:
        return {}
    if link < 1.0:
        link = minf(1.0, link + dt / LINK)
    _ring.advance_shock(dt)
    if phase == "fall":
        _advance_fall(dt)
        return {}
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    var hit := _advance_shell(dt, player_pos)
    if stunned and phase != "hurt" and not in_truck():
        return hit
    match phase:
        "roar", "hurt":
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.4)
        "idle":
            _wait -= dt
            if _wait <= 0.0:
                _seek_player(dt, player_pos)
            else:
                _face(_bearing(player_pos), TURN * 0.7, dt)
                _show("Idle", fmod(clip_time + dt, _actor.clip_length("Idle")))
        "attack":
            _advance_attack(dt, player_pos)
    return hit
