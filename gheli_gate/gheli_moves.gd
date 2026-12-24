extends RefCounted
## この戦闘の時間割。共通の戦闘の物理コマからだけ進める。
## 浮遊しながら間合いを保ち、合図の後にガトリングでなぎ払う。
const Cue = preload("res://gheli_gate/gheli_cue.gd")
const Actor = preload("res://gheli_gate/gheli_actor.gd")
const Fire = preload("res://gheli_gate/gheli_fire.gd")
const TITLES := {"Gatling_Sweep": "ガトリング掃射", "Gear_Up": "車輪の格納", "Gear_Down": "車輪の展開"}
const LINK := 0.28
const SERA_RADIUS := 0.29

## 掃射。時刻は動作の中の秒。床の扇の合図は CUE_AT から撃ち始めまで。向きは LOCK_AT で決まり、以後は追わない。
const CUE_AT := 0.20
const LOCK_AT := 0.95
const SPIN_AT := 0.15
const SPIN_FULL := 1.10
const FIRE_FROM := 1.35
const FIRE_TO := 3.95
const FAN := 0.62
const REACH := 14.0
const BULLET := 0.12
## 1発ごとではなく、当たっている間 TICK 秒ごとに DAMAGE。1回の掃射で MAX_HITS まで。
const TICK := 0.11
const DAMAGE := 11.0
const MAX_HITS := 5
const RANGE := Vector2(4.2, 11.5)
const KEEP := Vector2(6.2, 8.6)
const REST := Vector2(1.1, 1.9)

var phase := "stopped"
var clip := "Gear_Up"
var clip_time := 0.0
var automatic := true
var fire: Fire
var barrel := 0.0

var _root: Node3D
var _actor: Actor
var _cue: Cue
var _link := 1.0
var _wait := 0.0
var _close := 0.0
var _side := 1.0
var _drift := Vector3.ZERO
var _tilt := Vector2.ZERO
var _wobble := 0.0
var _next_hit := 0.0
var _hits := 0
var _queue: Array[String] = []
var _landed := false
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _cue = Cue.new()
    _cue.name = "HeliGroundCue"
    world.add_child(_cue)
    fire = Fire.new()
    fire.name = "HeliGunfire"
    world.add_child(fire)
    _rng.randomize()


## 車輪を出して現れ、しまってから戦い始める
func begin() -> void:
    if phase == "stopped":
        fire.start_rotor()
        _play("Gear_Up")


func title() -> String:
    return TITLES.get(clip, "") if phase == "clip" or phase == "attack" else ""


func stop() -> void:
    phase = "stopped"
    _queue.clear()
    if _cue != null:
        _cue.hide()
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
    _cue.hide()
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


## 相手との間合いを KEEP に保ち、横へ回り込む。速さはゆっくり変わる。
func _fly(dt: float, player_pos: Vector3, pace: float) -> void:
    var away := _floor(player_pos - _root.global_position)
    var want := Vector3.ZERO
    var far := away.length()
    if pace > 0.0 and far > 0.05:
        var ahead := away / far
        if far > KEEP.y:
            want += ahead * minf(4.2, (far - KEEP.y) * 1.6)
        elif far < KEEP.x:
            want -= ahead * minf(4.4, (KEEP.x - far) * 1.9)
        want += ahead.cross(Vector3.UP) * _side * 1.9
    _drift = _drift.lerp(want * pace, 1.0 - exp(-dt * 2.6))
    _root.position.x += _drift.x * dt
    _root.position.z += _drift.z * dt


func _lean(dt: float) -> void:
    # 進む向きへ機体を傾ける。止まる時は逆へ起きる。
    var local := _drift.rotated(Vector3.UP, -_root.rotation.y)
    var goal := Vector2(local.z * 0.030, -local.x * 0.034)
    _tilt = _tilt.lerp(goal, 1.0 - exp(-dt * 4.0))
    _wobble = maxf(0.0, _wobble - dt)
    var shake := _wobble * _wobble * 1.5
    var beat := (0.75 - _wobble) * 21.0
    _actor.lean(_tilt.x - 0.16 * shake * cos(beat), _tilt.y + 0.17 * shake * sin(beat), 0.30 * shake)


func interrupt() -> void:
    if phase == "stopped" or phase == "fall":
        return
    _wobble = 0.75
    fire.cease()
    if phase == "clip":
        return # 車輪は途中で止めない
    _hover(0.55)


func fall() -> void:
    _queue.clear()
    _cue.hide()
    fire.cease()
    phase = "fall"
    _landed = false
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
            _face(player_pos, 1.1, dt)
            _fly(dt, player_pos, 0.0 if clip == "Gear_Down" else 0.35)
            if clip_time >= _actor.clip_length(clip):
                if not _queue.is_empty():
                    _play(_queue.pop_front())
                elif clip == "Gear_Down":
                    _play("Gear_Up")
                else:
                    _hover(0.7)
        "attack":
            clip_time += dt
            _fly(dt, player_pos, 0.0)
            spin_goal = 1.0 if clip_time >= SPIN_AT and clip_time < FIRE_TO + 0.05 else 0.0
            hit = _sweep(dt, player_pos, passing)
            if clip_time >= _actor.clip_length(clip):
                _hover(_rng.randf_range(REST.x, REST.y))
        "fall":
            _fly(dt, player_pos, 0.0)
            clip_time = minf(clip_time + dt, _actor.clip_length("Down"))
            _actor.rotor_speed = _curve([[0.0, 1.0], [0.35, 0.92], [1.5, 0.42], [2.3, 0.10], [2.85, 0.0]], clip_time)
            if clip_time >= 1.50 and not _landed:
                _landed = true
                fire.crash(_floor(_root.global_position))
            fire.smoke(_actor.body_point(), dt)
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
    if t >= CUE_AT and t < FIRE_FROM:
        if not _cue.visible:
            _cue.fan(_floor(_root.global_position), Vector3.BACK.rotated(Vector3.UP, _root.rotation.y), REACH, FAN)
        _cue.position.x = _root.global_position.x
        _cue.position.z = _root.global_position.z
        _cue.rotation.y = _root.rotation.y
        _cue.intensity((t - CUE_AT) / (FIRE_FROM - CUE_AT))
    elif _cue.visible:
        _cue.hide()
    if t < FIRE_FROM or t > FIRE_TO:
        fire.cease()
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
