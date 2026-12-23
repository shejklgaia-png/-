extends RefCounted
## Sole owner of this encounter's timeline, advanced only from the shared battle
## physics tick. Every attack is assembled from beats of KITE's own ten clips.
const Cue = preload("res://kite_gate/kite_telegraph.gd")
const Wind = preload("res://kite_gate/kite_wind.gd")
const Actor = preload("res://kite_gate/kite_actor.gd")
const CLAW := 1
const CHARGE := 2
const BANK := 3
const DOUBLE := 4
const NAMES := ["", "左爪", "錐もみ突進", "旋回通過", "旋回から突進"]
const DAMAGE := {"strike": 26, "dash": 28, "bank": 24}
const RADIUS := {"strike": 0.55, "dash": 0.80, "bank": 0.85}
const LANE_HALF := {"dash": 1.10, "bank": 1.45}
const SERA_RADIUS := 0.29
const LINK := 0.26
const WALK_CLIP_SPEED := 1.14
const WALK_SPEED := 2.2
# The claw lands here from the root, once the lunge has been spent.
const CLAW_SITE := Vector3(1.20, 0.0, 0.62)
const LUNGE := 1.35
const LUNGE_MAX := 2.60
const PASS_BEYOND := 4.6
const PASS_MIN := 6.5
const PASS_MAX := 14.0
const SWAY := 1.0
const FLOOR_CLEAR := 0.24

var id := 0
var phase := "stopped"
var passing := false
var trailing := false
var airborne := false
var dirty := true
var clip := "Idle"
var clip_time := 0.0
var link := 1.0
var lift := 0.0
var wind: Wind

var _root: Node3D
var _actor: Actor
var _cue: Cue
var _beats: Array[Dictionary] = []
var _beat := -1
var _t := 0.0
var _wait := 0.0
var _stage_t := 0.0
var _morph := 0.0
var _lift_from := 0.0
var _start := Vector3.ZERO
var _yaw := 0.0
var _travel := 0.0
var _struck := false
var _last_center := Vector3.ZERO
var _has_center := false
var _bag: Array[int] = []
var _wings := -1
var _last_id := 0
var _rng := RandomNumberGenerator.new()

func setup(world: Node3D, target: Node3D, actor: Actor, floor_origin: Vector3) -> void:
    _root = target
    _actor = actor
    _cue = Cue.new()
    world.add_child(_cue)
    wind = Wind.new()
    wind.name = "KiteIronScraps"
    world.add_child(wind)
    wind.prepare_arena(floor_origin)
    _rng.randomize()

func begin() -> void:
    if phase == "stopped":
        _idle(0.60)

func title() -> String:
    return NAMES[id]

func stop() -> void:
    if _cue != null:
        _cue.hide()
    phase = "stopped"
    id = 0
    passing = false
    trailing = false
    airborne = false
    _beats.clear()
    _bag.clear()

func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)

func _show(next: String, time: float) -> void:
    if next != clip:
        _actor.capture_link()
        link = 0.0
        clip = next
    clip_time = time
    dirty = true

func _ease_link(dt: float) -> void:
    if link < 1.0:
        link = minf(1.0, link + dt / LINK)

func _idle(pause: float) -> void:
    phase = "idle"
    id = 0
    passing = false
    trailing = false
    airborne = false
    _morph = 0.0
    lift = 0.0
    _wait = pause
    _beats.clear()
    _cue.hide()
    _show("Idle", 0.0)

# --- choosing -----------------------------------------------------------

func _take_next(left: bool, right: bool) -> int:
    var wings := int(left) + int(right)
    if _bag.is_empty() or wings != _wings:
        # One wing still carries a straight pass. None: the machine is grounded.
        var eligible: Array = [CLAW, CHARGE, BANK, CLAW, DOUBLE] if wings == 2 else ([CLAW, CHARGE, CLAW] if wings == 1 else [CLAW])
        _bag.assign(eligible)
        for i in range(_bag.size() - 1, 0, -1):
            var j := _rng.randi_range(0, i)
            var swap := _bag[i]
            _bag[i] = _bag[j]
            _bag[j] = swap
        if _bag.back() == _last_id:
            _bag.reverse()
        _wings = wings
    return _bag.pop_back()

func _begin(n: int) -> void:
    id = n
    _last_id = n
    _beats.clear()
    airborne = false
    if n == CLAW:
        phase = "stage"
        _stage_t = 0.0
        return
    var charge_lift := FLOOR_CLEAR - _actor.clip_low("Flight_Charge", 0.4, 1.2)
    var bank_lift := FLOOR_CLEAR - _actor.clip_low("Flight_Bank", 0.0, 2.4)
    _beats.append({"clip": "Transform", "from": 0.0, "to": 2.0, "time": 1.70, "aim": 1.5, "morph": 1.0})
    if n != CHARGE:
        _beats.append({"clip": "Flight_Idle", "from": 0.0, "to": 0.55, "time": 0.55, "aim": 2.2, "lift": bank_lift, "lock": "bank"})
        _beats.append({"clip": "Flight_Idle", "from": 0.55, "to": 1.0, "time": 0.50, "lift": bank_lift})
        _beats.append({"clip": "Flight_Bank", "from": 0.0, "to": 2.4, "time": 1.75, "lift": bank_lift, "pass": "bank"})
    if n != BANK:
        var turn := n == DOUBLE
        _beats.append({"clip": "Flight_Idle", "from": 0.0, "to": 0.95 if turn else 0.55, "time": 0.95 if turn else 0.55, "aim": 4.0 if turn else 2.2, "lift": charge_lift, "lock": "dash"})
        _beats.append({"clip": "Flight_Charge", "from": 0.0, "to": 0.45, "time": 0.52, "lift": charge_lift})
        _beats.append({"clip": "Flight_Charge", "from": 0.45, "to": 1.6, "time": 1.15, "lift": charge_lift, "pass": "dash"})
    _beats.append({"clip": "Transform_Back", "from": 0.0, "to": 2.0, "time": 1.60, "lift": 0.0, "morph": 0.0})
    phase = "attack"
    _start_beats()

func _next_beat() -> void:
    _beat += 1
    _t = 0.0
    _struck = false
    _has_center = false
    _lift_from = lift
    _start = _floor(_root.global_position)
    _yaw = _root.rotation.y
    trailing = false
    airborne = false

func _start_beats() -> void:
    _beat = -1
    _next_beat()

# --- movement -----------------------------------------------------------

func _face(player_pos: Vector3, rate: float, dt: float, offset: float = 0.0) -> float:
    var delta := _floor(player_pos - _root.global_position)
    if delta.length_squared() < 0.30:
        return 0.0
    var want := atan2(delta.x, delta.z) - offset
    # Ease into the look, so a moving SERA never causes a discrete snap.
    var gap := angle_difference(_root.rotation.y, want)
    _root.rotation.y += clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * rate, dt * rate)
    return absf(angle_difference(_root.rotation.y, want))

func _claw_offset(lunge: float) -> float:
    return atan2(CLAW_SITE.x, CLAW_SITE.z + lunge)

func _stage(dt: float, player_pos: Vector3, left: bool, right: bool) -> void:
    _stage_t += dt
    var reach := Vector2(CLAW_SITE.x, CLAW_SITE.z + LUNGE).length()
    var away := _floor(player_pos - _root.global_position)
    var gap := away.length() - reach
    var error := _face(player_pos, 2.6, dt, _claw_offset(LUNGE))
    if gap > 0.25:
        var step := minf(gap, WALK_SPEED * dt)
        _root.position += away.normalized() * step
        var length := _actor.clip_length("Walk")
        _show("Walk", fmod((clip_time if clip == "Walk" else 0.0) + dt * WALK_SPEED / WALK_CLIP_SPEED, length))
    else:
        _show("Idle", fmod((clip_time if clip == "Idle" else 0.0) + dt, _actor.clip_length("Idle")))
    _ease_link(dt)
    if _stage_t > 2.6 and gap > LUNGE_MAX - LUNGE and (left or right):
        # SERA keeps walking away: fly after them instead of trudging on.
        _begin(CHARGE)
        return
    if (gap <= 0.40 and error < 0.16) or _stage_t > 6.0:
        _beats.assign([
            {"clip": "Claw", "from": 0.0, "to": 0.378, "time": 0.64, "aim": 2.0, "lock": "strike"},
            {"clip": "Claw", "from": 0.378, "to": 0.70, "time": 0.32, "pass": "strike"},
            {"clip": "Claw", "from": 0.70, "to": 1.40, "time": 0.82},
        ])
        phase = "attack"
        _start_beats()

func _lock(kind: String, player_pos: Vector3) -> void:
    _yaw = _root.rotation.y
    _start = _floor(_root.global_position)
    var axis := Vector3.BACK.rotated(Vector3.UP, _yaw)
    var away := _floor(player_pos) - _start
    if kind == "strike":
        _travel = clampf(away.dot(axis) - CLAW_SITE.z, 0.30, LUNGE_MAX)
        _cue.arc(_start + (CLAW_SITE + Vector3.BACK * _travel).rotated(Vector3.UP, _yaw), axis, RADIUS.strike + 0.25, 1, 0.0, TAU)
        return
    _travel = clampf(away.dot(axis) + PASS_BEYOND, PASS_MIN, PASS_MAX)
    _cue.lane(_start, axis, _travel, LANE_HALF[kind], LANE_HALF[kind], 0.9)

## Root offset of a pass, in the locked heading.
func _path(kind: String, u: float) -> Vector3:
    if kind == "strike":
        return Vector3(0.0, 0.0, _travel * smoothstep(0.0, 0.62, u))
    # The bank weaves left, crosses the lane at mid-pass, then weaves right.
    var side := SWAY * sin(TAU * u) * smoothstep(0.0, 0.15, u) if kind == "bank" else 0.0
    return Vector3(side, 0.0, _travel * smoothstep(0.0, 1.0, u))

# --- contact ------------------------------------------------------------

func _hits_sera(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    # SERA's 2 m standing envelope against the swept path, in XYZ.
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    if a.distance_squared_to(b) < 0.0000001:
        return Geometry3D.get_closest_point_to_segment(a, low, high).distance_squared_to(a) <= radius * radius
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius

func _contact(kind: String, player_pos: Vector3) -> Dictionary:
    var local := _actor.clip_point(clip, clip_time, "claw" if kind == "strike" else "body")
    var center := _root.global_position * Vector3(1.0, 0.0, 1.0) + local.rotated(Vector3.UP, _root.rotation.y) + Vector3.UP * lift
    var from := _last_center if _has_center else center
    _last_center = center
    _has_center = true
    if _struck or not _hits_sera(from, center, player_pos, RADIUS[kind] + SERA_RADIUS):
        return {}
    _struck = true
    var push := _floor(player_pos - _root.global_position).normalized()
    if push.is_zero_approx():
        push = Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)
    return {"id": id, "damage": DAMAGE[kind], "direction": push}

# --- being hit ----------------------------------------------------------

func _recover_beats(quick: float) -> void:
    _beats.clear()
    if _morph > 0.03:
        # Unfold from however far the transformation had come.
        _beats.append({"clip": "Transform_Back", "from": 2.0 * (1.0 - _morph), "to": 2.0,
            "time": maxf(0.25, quick * _morph), "lift": 0.0, "morph": 0.0})

func interrupt() -> void:
    if phase == "stopped" or phase == "fall":
        return
    _recover_beats(0.85)
    _beats.append({"clip": "Hit", "from": 0.0, "to": 0.6667, "time": 0.6667, "lift": 0.0})
    _enter_reaction("hurt")

## The final performance. Advanced by the host after its physics has stopped.
func fall() -> void:
    _recover_beats(0.55)
    _beats.append({"clip": "Down", "from": 0.0, "to": 2.0, "time": 2.0, "lift": 0.0})
    _enter_reaction("fall")

func _enter_reaction(next: String) -> void:
    _cue.hide()
    phase = next
    id = 0
    passing = next == "fall" or _morph > 0.03
    # Re-link even when the same clip is already on screen.
    clip = ""
    _start_beats()

# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, left: bool, right: bool, stunned: bool) -> Dictionary:
    if phase == "stopped" or dt <= 0.0 or (stunned and phase != "hurt"):
        return {}
    if phase == "idle":
        _face(player_pos, 1.65, dt)
        _show("Idle", fmod(clip_time + dt, _actor.clip_length("Idle")))
        _ease_link(dt)
        _wait -= dt
        if _wait <= 0.0:
            _begin(_take_next(left, right))
        return {}
    if phase == "stage":
        _stage(dt, player_pos, left, right)
        return {}
    return _advance_beat(dt, player_pos)

func _advance_beat(dt: float, player_pos: Vector3) -> Dictionary:
    var b := _beats[_beat]
    _t += dt
    var u := clampf(_t / float(b.time), 0.0, 1.0)
    _show(b.clip, lerpf(b.from, b.to, u))
    _ease_link(dt)
    if b.has("lift"):
        # Down to the authored height before the feet unfold.
        lift = lerpf(_lift_from, b.lift, smoothstep(0.0, 0.62 if b.clip == "Transform_Back" else 1.0, u))
    if b.has("morph"):
        _morph = u if b.morph > 0.5 else 1.0 - float(clip_time) / 2.0
    if phase == "attack":
        passing = id != CLAW
    if b.has("aim"):
        _face(player_pos, b.aim, dt, _claw_offset(LUNGE) if id == CLAW else 0.0)
    var hit := {}
    if b.has("pass"):
        var kind: String = b["pass"]
        var p := _start + _path(kind, u).rotated(Vector3.UP, _yaw)
        _root.position.x = p.x
        _root.position.z = p.z
        trailing = true
        airborne = kind != "strike"
        hit = _contact(kind, player_pos)
        if u > 0.62:
            _cue.hide()
    if u >= 1.0:
        if b.has("lock"):
            _lock(b.lock, player_pos)
        if _beat + 1 < _beats.size():
            _next_beat()
        elif phase == "fall":
            phase = "stopped"
        else:
            _idle(0.85 if phase == "attack" else 0.35)
    return hit
