extends RefCounted
## この戦闘の時間割。共通の戦闘の物理コマからだけ進める。
## 傾いてから進む重い機体。機首を外へ振って砲を固め、銃身が回り切ってから、滑りながらなぎ払う。
const Actor = preload("res://gheli_gate/gheli_actor.gd")
const Fire = preload("res://gheli_gate/gheli_fire.gd")
const TITLES := {"Gatling_Sweep": "ガトリング掃射", "Arrive": "進入", "Gear_Up": "車輪の格納", "Gear_Down": "車輪の展開"}
const LINK := 0.28
const SERA_RADIUS := 0.29

## 掃射。時刻は動作の中の秒。予告は機体の横滑りと銃身の回り始め。向きは LOCK_AT で決まり、以後は追わない。
const LOCK_AT := 0.95
const SPIN_AT := 0.15
const SPIN_FULL := 1.10
const FIRE_FROM := 1.35
const FIRE_TO := 3.95
const REACH := 14.0
const BULLET := 0.12
## 1発ごとではなく、当たっている間 TICK 秒ごとに DAMAGE。1回の掃射で MAX_HITS まで。
const TICK := 0.11
const DAMAGE := 11.0
const MAX_HITS := 5
const RANGE := Vector2(4.2, 11.5)
const KEEP := Vector2(6.2, 8.6)
const REST := Vector2(1.1, 1.9)
## 飛び方。欲しい速さとの差で面を倒し(TILT で追いつく速さ)、倒した分だけ押される。
const TILT := 3.6
const PULL := 1.7
const PUSH := 5.0
## 墜落。最初の接地と、遅れて落ちる左の砲。
const CRASH_AT := 1.62
const DROP_AT := 3.37

var phase := "stopped"
var clip := "Arrive"
var clip_time := 0.0
var automatic := true
var fire: Fire
var barrel := 0.0

var _root: Node3D
var _actor: Actor
var _link := 1.0
var _wait := 0.0
var _close := 0.0
var _side := 1.0
var _drift := Vector3.ZERO
var _push := Vector3.ZERO
var _tilt := Vector2.ZERO
var _haze := 0.0
var _next_hit := 0.0
var _hits := 0
var _queue: Array[String] = []
var _landed := 0
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    fire = Fire.new()
    fire.name = "HeliGunfire"
    world.add_child(fire)
    _rng.randomize()


## 奥の空から機首を起こして入り、脚をしまい、砲を固めてから戦い始める
func begin() -> void:
    if phase == "stopped":
        fire.start_rotor()
        _root.position += _turned(_actor.travel("Arrive", 0.0))
        _play("Arrive")


func title() -> String:
    return TITLES.get(clip, "") if phase == "clip" or phase == "attack" else ""


func stop() -> void:
    phase = "stopped"
    _queue.clear()
    if fire != null:
        fire.quiet()


## 技デバッグ: 今の動きが終わりしだい、この動作を1回だけ出す
func select(names: Array[String]) -> void:
    if phase == "stopped" or phase == "fall":
        return
    automatic = false
    _queue = names.duplicate()
    _wait = 0.0


func set_automatic(on: bool) -> void:
    automatic = on
    _queue.clear()


## 当たる攻撃がこの後に残っているか。攻撃の後に歩いた間の払いを、回避にする合図
func menacing() -> bool:
    return phase == "attack" and clip_time < FIRE_TO


static func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)


func _show(next: String, time: float) -> void:
    if next != clip:
        _actor.capture_link()
        _link = 0.0
        clip = next
    clip_time = time


func _hover(rest: float) -> void:
    phase = "hover"
    _wait = rest
    _close = 0.0
    if _rng.randf() < 0.4:
        _side = -_side
    _show("Hover", 0.0)


func _play(next: String) -> void:
    phase = "attack" if next == "Gatling_Sweep" else "clip"
    _hits = 0
    _next_hit = 0.0
    _show(next, 0.0)


func _face(at: Vector3, rate: float, dt: float) -> void:
    var away := _floor(at - _root.global_position)
    if away.length_squared() < 0.30:
        return
    var gap := angle_difference(_root.rotation.y, atan2(away.x, away.z))
    _root.rotation.y += clampf(gap * (1.0 - exp(-dt * 6.0)), -dt * rate, dt * rate)


## 相手との間合いを KEEP に保ち、横へ回り込む。先に傾き、遅れて機体が進む。止まる時は逆へ起きる。
func _fly(dt: float, player_pos: Vector3, pace: float) -> void:
    var away := _floor(player_pos - _root.global_position)
    var want := Vector3.ZERO
    var far := away.length()
    if pace > 0.0 and far > 0.05:
        var ahead := away / far
        if far > KEEP.y:
            want += ahead * minf(4.4, (far - KEEP.y) * 1.6)
        elif far < KEEP.x:
            want -= ahead * minf(4.4, (KEEP.x - far) * 1.9)
        want += ahead.cross(Vector3.UP) * _side * 2.1
    var need := ((want * pace - _drift) * PULL).limit_length(PUSH)
    _push = _push.lerp(need, 1.0 - exp(-dt * TILT))
    _drift += _push * dt
    _root.position.x += _drift.x * dt
    _root.position.z += _drift.z * dt


func _lean(dt: float) -> void:
    var push := _push.rotated(Vector3.UP, -_root.rotation.y)
    var drift := _drift.rotated(Vector3.UP, -_root.rotation.y)
    var goal := Vector2(push.z * 0.055 + drift.z * 0.010, -push.x * 0.060 - drift.x * 0.010)
    # 回転翼の面が先に倒れ、胴はその下で遅れて従う
    _actor.disc(goal.x - _tilt.x, goal.y - _tilt.y)
    _tilt = _tilt.lerp(goal, 1.0 - exp(-dt * 5.0))
    _actor.lean(_tilt.x, _tilt.y, 0.0)


static func _way(yaw: float) -> Basis:
    return Basis(Vector3.UP, yaw)


func _turned(step: Vector3) -> Vector3:
    return _way(_root.rotation.y) * Vector3(step.x, 0.0, step.z)


## 動作に付いている横滑りを、機体の位置へ移す
func _slide(before: float) -> void:
    _root.position += _turned(_actor.travel(clip, clip_time) - _actor.travel(clip, before))


func interrupt() -> void:
    if phase == "stopped" or phase == "fall" or clip == "Arrive":
        return
    fire.cease()
    if phase == "clip":
        return # 車輪は途中で止めない
    phase = "hurt"
    _show("Hit", 0.0)


func fall() -> void:
    _queue.clear()
    fire.cease()
    phase = "fall"
    _landed = 0
    _show("Down", 0.0)


## 自機が倒れた時。車輪を出して引き上げる。
func stand_down() -> void:
    _queue.clear()
    automatic = false
    fire.cease()
    if phase != "clip":
        _play("Gear_Down")


# --- 時計 ---------------------------------------------------------------

## passing: 自機がステップなどで弾の線をくぐっている
func advance(dt: float, player_pos: Vector3, stunned: bool, passing: bool) -> Dictionary:
    if phase == "stopped" or dt <= 0.0:
        return {}
    var hit := {}
    _link = minf(1.0, _link + dt / LINK)
    var spin_goal := 0.0
    match phase:
        "hover":
            clip_time = fmod(clip_time + dt, _actor.clip_length("Hover"))
            _face(player_pos, 1.5, dt)
            _fly(dt, player_pos, 0.0 if stunned else 1.0)
            if not stunned:
                _decide(dt, player_pos)
        "clip":
            clip_time += dt
            _slide(clip_time - dt)
            if clip != "Arrive" or clip_time > 2.0:
                _face(player_pos, 1.1, dt)
            _fly(dt, player_pos, 0.0)
            if clip_time >= _actor.clip_length(clip):
                if not _queue.is_empty():
                    _play(_queue.pop_front())
                elif clip == "Gear_Down":
                    _play("Gear_Up")
                else:
                    _hover(0.7)
        "hurt":
            clip_time += dt
            _fly(dt, player_pos, 0.0)
            if clip_time >= _actor.clip_length("Hit") and not stunned:
                _hover(0.45)
        "attack":
            clip_time += dt
            _slide(clip_time - dt)
            _fly(dt, player_pos, 0.0)
            spin_goal = 1.0 if clip_time >= SPIN_AT and clip_time < FIRE_TO + 0.05 else 0.0
            hit = _sweep(dt, player_pos, passing)
            if clip_time >= _actor.clip_length(clip):
                _hover(_rng.randf_range(REST.x, REST.y))
        "fall":
            _fly(dt, player_pos, 0.0)
            clip_time = minf(clip_time + dt, _actor.clip_length("Down"))
            _actor.rotor_speed = _curve([[0.0, 1.0], [0.4, 0.92], [1.5, 0.50], [1.8, 0.28], [2.9, 0.0]], clip_time)
            if clip_time >= CRASH_AT and _landed == 0:
                _landed = 1
                fire.crash(_floor(_root.global_position))
            elif clip_time >= DROP_AT and _landed == 1:
                _landed = 2
                fire.thump(_floor(_actor.muzzle("L").origin))
            fire.smoke(_actor.tail_point() if _landed == 0 else _actor.body_point(), dt)
    # 回し始めは重く、止まる時は惰性で
    barrel = move_toward(barrel, spin_goal, dt / ((SPIN_FULL - SPIN_AT) if spin_goal > barrel else 1.2))
    _actor.apply_pose(clip, clip_time, _link)
    _actor.spin(dt, barrel)
    _lean(dt)
    fire.advance(dt, barrel, _actor.rotor_speed)
    return hit


func _decide(dt: float, player_pos: Vector3) -> void:
    _wait -= dt
    if not _queue.is_empty():
        if _wait <= 0.0:
            _play(_queue.pop_front())
        return
    if _wait > 0.0 or not automatic:
        return
    var far := _floor(player_pos - _root.global_position).length()
    _close += dt
    # 近すぎる時は下がってから撃つ。張り付かれたままなら、そのまま撃つ。
    if far <= RANGE.y and (far >= RANGE.x or _close > 2.2):
        _play("Gatling_Sweep")


func _sweep(dt: float, player_pos: Vector3, passing: bool) -> Dictionary:
    var t := clip_time
    if t < LOCK_AT:
        _face(player_pos, 2.0, dt)
    if t < FIRE_FROM or t > FIRE_TO:
        fire.cease()
        # 撃ち終えた銃身から、熱い煙だけが上がる
        if t > FIRE_TO and t < FIRE_TO + 1.1:
            fire.haze([_actor.muzzle("L").origin, _actor.muzzle("R").origin], dt)
        return {}
    var result := {}
    for side: String in ["L", "R"]:
        var at := _actor.muzzle(side)
        var axis := at.basis.z.normalized()
        var struck := not passing and _touches(at.origin, at.origin + axis * REACH, player_pos)
        # 当たった弾は、そこで止まって見える
        fire.shoot(side, at, dt, REACH, _floor(player_pos - at.origin).length() - 0.25 if struck else REACH)
        if struck and t >= _next_hit and _hits < MAX_HITS and result.is_empty():
            _next_hit = t + TICK
            _hits += 1
            result = {"damage": DAMAGE, "direction": _floor(axis).normalized()}
    return result


func _touches(a: Vector3, b: Vector3, foot: Vector3) -> bool:
    var ends := Geometry3D.get_closest_points_between_segments(a, b, foot + Vector3.UP * 0.29, foot + Vector3.UP * 1.71)
    return ends[0].distance_to(ends[1]) <= SERA_RADIUS + BULLET


static func _curve(keys: Array, t: float) -> float:
    if t <= float(keys[0][0]):
        return keys[0][1]
    for i in range(1, keys.size()):
        if t < float(keys[i][0]):
            return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
    return keys.back()[1]
