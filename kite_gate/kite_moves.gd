extends RefCounted
## KITE's entire attack clock. The host owns the player, camera, locks and HP.
## The XZ frame committed to the cue is also the frame used by contacts.
const Cue = preload("res://kite_gate/kite_telegraph.gd")
const LABELS := ["", "機首突き", "肩縁払い", "折り返し払い", "前方着地打ち",
    "変形発進", "低空直線通過", "二方向の折り返し", "着地払い", "よろけ着地", "地上三角滑走"]
const DAMAGE := [0, 22, 26, 19, 30, 0, 27, 24, 25, 22, 30]
const OPEN := [0.0, 1.20, 1.36, 1.58, 1.68, 2.20, 2.20, 2.20, 2.20, 2.95, 3.85]
const WHOLE := [1, 2, 5, 4, 3, 5, 1, 2, 5]
const DAMAGED := [1, 2, 5, 4, 5]
const GROUNDED := [1, 10, 4, 10]
const ARC_MIN := -0.47
const ARC_MAX := 2.20
const WING_MIN := 0.04
const WING_MAX := 2.30
const REACH := 2.59
const WING_REACH := 4.96
const JUMP_RADIUS := 2.03
const STUMBLE_RADIUS := 1.91
const PASS_WIDTH := 2.20 # Low chassis. Distal fins clear the player's head.
const SLIDE_WIDTH := 1.66
const SLIDE_REACH := 3.10
const NOSE := 2.55
const THRUST_NEAR := 1.70
const THRUST_FAR := 4.31
const THRUST_HALF := 0.65
const UP := Vector3.UP

var id := 0
var phase := "stopped"
var side := 1 # +X, anatomical left on this +Z facing rig
var passes := 0
var clip := "Transform"
var pose := 0.0
var link := 1.0
var roll := 0.0
var lift := 0.0
var yaw := 0.0
var pitch := 0.0
var lean := 0.0
var passing := false

var _root: Node3D
var _cue: Cue
var _camera: Camera3D
var _skip: Array[RID] = []
var _player := Vector3.ZERO
var _left := true
var _right := true
var _was_stunned := false
var _spent := false
var _step := 0
var _sortie := 0
var _second := false
var _want_return := false
var _want_sweep := false
var _time := 0.0
var _duration := 1.0
var _origin := Vector3.ZERO
var _axis := Vector3.BACK
var _lateral := Vector3.RIGHT
var _destination := Vector3.ZERO
var _travel := 0.0
var _return_axis := Vector3.BACK
var _return_yaw := 0.0
var _start_pose := 0.0
var _start_link := 1.0
var _start_lean := 0.0
var _start_lift := 0.0
var _start_roll := 0.0
var _start_yaw := 0.0
var _start_pitch := 0.0
var _start_clip := "Transform"
var _starting_lift := 0.0
var _starting_pitch := 0.0

func title() -> String:
    return LABELS[id]

func setup(world: Node3D, boss_root: Node3D) -> void:
    _root = boss_root
    _cue = Cue.new()
    world.add_child(_cue)
    _skip.clear()
    for n in _root.find_children("*", "CollisionObject3D", true, false):
        _skip.append((n as CollisionObject3D).get_rid())
    var player := world.get_node_or_null("Player") as CollisionObject3D
    if player != null:
        _skip.append(player.get_rid())
    reset()

func reset() -> void:
    _step = 0
    _sortie = 0
    passes = 0
    _left = true
    _right = true
    _was_stunned = false
    _approach()

func _state(next: String, seconds: float) -> void:
    _cue.hide()
    phase = next
    _duration = seconds
    _time = 0.0

func _approach() -> void:
    id = 0
    _second = false
    passing = false
    clip = "Transform"
    pose = 0.0
    link = 1.0
    yaw = 0.0
    roll = 0.0
    lean = 0.0
    pitch = 0.0
    lift = 0.0
    _state("approach", 0.52)

func stop() -> void:
    _spent = true
    if _cue != null:
        _state("stopped", 1.0)

func _capture() -> void:
    _start_clip = clip
    _start_pose = pose
    _start_link = link
    _start_lean = lean
    _start_lift = lift
    _start_roll = roll
    _start_yaw = yaw
    _start_pitch = pitch

func interrupt(left_alive: bool, right_alive: bool) -> void:
    if phase == "stopped":
        return
    if _left != left_alive or _right != right_alive:
        _step = 0
    _left = left_alive
    _right = right_alive
    _spent = true
    _want_return = false
    _want_sweep = false
    if phase == "recover":
        # Counter hits cannot shorten an existing opening. If the stagger
        # outlasts the opening, the AI waits for the host to release it.
        return
    _capture()
    id = 0
    # Safety descent has no cue or impact, even if a wing broke mid-pass.
    _state("flinch", 0.68 if passing else 0.42)

func _approach_vector() -> Vector3:
    var v := _player - _root.position
    v.y = 0.0
    return v

func _visible(point: Vector3) -> bool:
    if _camera == null or _camera.is_position_behind(point):
        return false
    var span := _camera.get_viewport().get_visible_rect().size
    var screen := _camera.unproject_position(point) / span
    return screen.x > 0.025 and screen.x < 0.975 and screen.y > 0.04 and screen.y < 0.96

# The standard arena is a scrolling floor. Probe physical obstacles too, for
# encounters near solids. Exclude only the two combatants, not a whole layer.
func _clear(a: Vector3, b: Vector3, radius: float) -> bool:
    var d := Vector3(b.x-a.x, 0.0, b.z-a.z)
    if d.is_zero_approx():
        return true
    var normal := UP.cross(d.normalized()) * radius
    var space := _root.get_world_3d().direct_space_state
    for shift: Vector3 in [Vector3.ZERO, normal, -normal]:
        var p := Vector3(a.x,0.88,a.z)+shift
        if not space.intersect_ray(PhysicsRayQueryParameters3D.create(
                p, p+d, 0xffffffff, _skip)).is_empty():
            return false
    return true

func _readable(at: Vector3, axis: Vector3, width: float) -> bool:
    var exit := UP.cross(axis)*(width+0.50)
    var foot := Vector3(_player.x,0.0,_player.z)
    return _visible(at) and _visible(foot) and (
        _clear(foot,foot+exit,0.40) or _clear(foot,foot-exit,0.40))

func _sweep_exit(axis: Vector3, radius: float, swing_side: int) -> bool:
    # Back up past the rim or step towards the safe half-plane. Both
    # candidates must fit a normal walking budget, without BOOST or STEP.
    var rel := _approach_vector()
    var distance := rel.length()
    var away := rel.normalized()
    var retreat := maxf(0.0,radius+0.43-distance)
    if distance > 0.01 and retreat < 1.98 and _clear(_player,_player+away*retreat,0.4):
        return true
    var edge := WING_MIN if radius == WING_REACH else ARC_MIN
    var toward_safe := -UP.cross(axis.rotated(UP,swing_side*edge))*swing_side
    var shift := maxf(0.0,0.42-rel.dot(toward_safe))
    return shift < 2.72 and _clear(_player,_player+toward_safe*shift,0.4)

func _lock(at: Vector3, axis: Vector3, length: float) -> void:
    _origin = at
    _axis = axis
    _lateral = UP.cross(axis)
    _travel = length
    _destination = at + axis*length
    _root.rotation.y = atan2(axis.x, axis.z)
    _spent = false

func _pursue(dt: float) -> void:
    var plan: Array = WHOLE if _left and _right else (DAMAGED if _left or _right else GROUNDED)
    var next: int = plan[_step % plan.size()]
    var rel := _approach_vector()
    var distance := rel.length()
    var axis := rel.normalized() if distance > 0.001 else _root.basis.z
    var desired := atan2(axis.x,axis.z)
    var rate := 3.2 if _left and _right else 2.38
    _root.rotation.y = rotate_toward(_root.rotation.y,desired,dt*rate)
    var near := 2.48
    var far := 3.97
    if next == 2 or next == 3:
        near = 1.65
        far = 2.56
    elif next == 4:
        near = 2.65
        far = 5.65
    elif next == 5:
        near = 4.45
        far = 8.85
    elif next == 10:
        far = 4.60
    if distance < near or distance > far:
        # Both bursts can create spacing against a sustained ordinary RUN.
        var speed := 5.35 if distance > far else -5.62
        var to := _root.position + axis * (speed*dt)
        if _clear(_root.position,to,0.88):
            _root.position = to
            # Heel jets hold the rig slightly above the ground while closing.
            lift = move_toward(lift,0.10,dt)
            pitch = move_toward(pitch,signf(speed)*0.055,dt)
            return
        _step += 1
        _time = 0.0
        return
    lift = move_toward(lift,0.0,dt)
    pitch = move_toward(pitch,0.0,dt)
    if _time < _duration or absf(angle_difference(_root.rotation.y,desired)) > 0.10:
        return
    _starting_lift = lift
    _starting_pitch = pitch
    _step += 1
    _time = 0.0
    var run := 1.30
    var width := 0.85
    if next == 2 or next == 3:
        run = 0.0
        width = REACH
    elif next == 4:
        run = distance
        width = JUMP_RADIUS
    elif next == 5:
        run = distance+2.12
        width = PASS_WIDTH
    elif next == 10:
        run = minf(distance+0.55, SLIDE_REACH)
        width = SLIDE_WIDTH
    var clearance := run + (NOSE if next == 5 or next == 10 else 0.0)
    if not _readable(_root.position,axis,width) or not _clear(
            _root.position,_root.position+axis*clearance,width):
        return
    id = next
    side = (1 if _step%2 == 0 else -1) if _left and _right else (1 if _left else -1)
    _lock(_root.position,axis,run)
    passes = 0
    match id:
        1:
            clip = "Thrust"
            _state("windup",0.95)
            _cue.lane(_origin+_axis*THRUST_NEAR,_axis,THRUST_FAR-THRUST_NEAR,
                THRUST_HALF,THRUST_HALF,0.0)
        2, 3:
            _shoulder()
        4:
            clip = "Jump"
            _state("windup",1.00)
            _cue.arc(_destination,_axis,JUMP_RADIUS,1,0.0,TAU)
        5:
            _sortie += 1
            _want_return = _left and _right and _sortie%3 == 2
            _want_sweep = _left and _right and _sortie%3 == 0
            _state("windup",1.03)
            _cue.launch(_origin,_axis,_travel)
        10:
            clip = "Glide"
            _state("windup",1.19)
            _cue.lane(_origin,_axis,_travel,
                SLIDE_WIDTH,SLIDE_WIDTH,NOSE)

func _shoulder() -> void:
    if not _sweep_exit(_axis, REACH, side):
        _recover()
        return
    clip = "Sweep_L" if side == 1 else "Sweep_R"
    _state("windup",1.12 if not _second else 0.98)
    _cue.arc(_origin,_axis,REACH,side,ARC_MIN,ARC_MAX)

func _pass() -> void:
    if (not _left and not _right) or passes >= (2 if _left and _right else 1) or (
            not _readable(_origin,_axis,PASS_WIDTH) or not _visible(_origin-_root.position.y*UP)):
        _recover()
        return
    id = 6 if passes == 0 else 7
    _state("windup",1.40)
    _cue.lane(_origin-_axis*0.88,_axis,_travel+0.88,PASS_WIDTH,PASS_WIDTH,NOSE)

func _after_pass() -> void:
    _spent = true
    if not _left or not _right:
        side = -1 if _left else 1
        var drift := _lateral*(side*0.95)+_axis*0.54
        if _readable(_root.position,_axis,STUMBLE_RADIUS) and _visible(
                _root.position+drift-UP*_root.position.y) and _clear(
                _root.position,_root.position+drift,STUMBLE_RADIUS):
            id = 9
            _origin = _root.position
            _destination = _origin+drift
            _state("windup",1.10)
            _cue.arc(_destination,_axis,STUMBLE_RADIUS,1,0.0,TAU)
        else:
            _recover()
        return
    if _want_return and passes == 1:
        # Bank away on a short arc before acquiring a new axis. There is
        # no active volume here and no simultaneous second warning.
        _origin = _root.position
        _return_axis = _axis
        _return_yaw = _root.rotation.y
        var lateral_pos := _approach_vector().dot(_lateral)
        if absf(lateral_pos) > 0.10:
            side = -1 if lateral_pos > 0.0 else 1
        var offset := _lateral*(side*2.64)
        var apex := _origin+offset*0.5+_axis*1.32
        if _clear(_origin,apex,PASS_WIDTH) and _clear(apex,_origin+offset,PASS_WIDTH):
            id = 7
            _state("turn",1.08)
            return
    if _want_sweep and passes == 1 and _readable(_root.position,_axis,WING_REACH):
        id = 8
        _origin = _root.position
        _return_yaw = _root.rotation.y
        # Land broadside, keeping the opposite half-plane safe.
        var toward := _approach_vector().normalized()
        if toward.is_zero_approx():
            _recover()
            return
        _axis = toward.rotated(UP,-side*0.52)
        _lateral = UP.cross(_axis)
        if not _sweep_exit(_axis,WING_REACH,side):
            _recover()
            return
        _state("windup",1.30)
        _cue.arc(_origin,_axis,WING_REACH,side,WING_MIN,WING_MAX)
        return
    _recover()

func _bank(t: float) -> void:
    var turn := side*PI*t
    _root.position = _origin + _return_axis*(1.32*sin(PI*t)) + _lateral*(1.32*side*(1.0-cos(turn)))
    _root.rotation.y = _return_yaw + turn
    roll = -side*0.29*sin(PI*t)
    lift = 0.25 + 0.53*sin(PI*t)
    if t < 1.0:
        return
    var rel := _approach_vector()
    var axis := rel.normalized()
    # Second entry must be visibly different, close enough to punish, and
    # within banking range. An obscured or lost approach ends the sortie.
    if rel.length() < 3.0 or rel.length() > 8.5 or absf(axis.dot(_return_axis)) > 0.95 or (
            axis.dot(_root.basis.z) < 0.23 or not _clear(_root.position,
            _root.position+axis*(rel.length()+2.12+NOSE),PASS_WIDTH)):
        _recover()
        return
    _return_yaw = _root.rotation.y
    _lock(_root.position,axis,rel.length()+2.12)
    _root.rotation.y = _return_yaw
    _pass()

func _wind(t: float) -> void:
    _cue.intensity(t)
    var s := smoothstep(0.0,1.0,t)
    if not _second and id in [1,2,3,4,5,10]:
        var blend := 1.0-smoothstep(0.0,0.16,t)
        lift = _starting_lift*blend
        pitch = _starting_pitch*blend
    match id:
        1, 2, 3:
            if _second:
                pose = 0.4
                link = lerpf(0.34,1.0,s)
            else:
                pose = 0.4*t
            if id != 1:
                lean = -side*0.12*s
        4:
            pose = 0.25*t
        5:
            pose = t
            passing = t > 0.52
            lift += 0.25*smoothstep(0.52,1.0,t)
            roll = (0.19 if not _right else (-0.19 if not _left else 0.0))*smoothstep(0.6,1.0,t)
        7:
            _root.rotation.y = lerp_angle(_return_yaw, atan2(_axis.x,_axis.z),smoothstep(0.0,0.65,t))
        8:
            _root.rotation.y = lerp_angle(_return_yaw, atan2(_axis.x,_axis.z),s)
            roll = -side*0.21*s
            lift = lerpf(0.25,0.10,s)+0.30*sin(PI*t)
        9:
            # The broken side drops first, with a slower yaw and a broad drift.
            roll = -side*lerpf(0.19,0.29,s)
            yaw = -side*0.55*s
            lift = 0.25+0.20*sin(PI*t)
            _root.position = _origin.lerp(_destination,0.63*s)
        10:
            pose = t
    if t < 1.0:
        return
    if id == 5:
        _pass()
        return
    if not _visible(_root.position) or not _visible(Vector3(_player.x,0.0,_player.z)):
        _recover()
        return
    _spent = false
    var active := 0.29
    match id:
        2, 3: active = 0.39
        4:
            passing = true
            active = 0.63
        6, 7:
            passes += 1
            active = _travel/15.5
        8: active = 0.49
        9: active = 0.31
        10:
            passing = true
            active = 0.47
    # Keep the exact same floor silhouette during the strike.
    phase = "strike"
    _time = 0.0
    _duration = active

func _hit(direction: Vector3) -> Dictionary:
    if _spent:
        return {}
    _spent = true
    if not _visible(_root.position) or not _visible(_player+UP*0.75):
        return {}
    return {"id":id,"damage":float(DAMAGE[id]),"stagger":1.0,
        "direction":_axis if direction.is_zero_approx() else direction.normalized()}

func _strike(prev: float, t: float) -> Dictionary:
    var result := {}
    var s := smoothstep(0.0,1.0,t)
    var last := smoothstep(0.0,1.0,prev)
    var rel := _player-_origin
    rel.y = 0.0
    var x := rel.dot(_lateral)
    var z := rel.dot(_axis)
    match id:
        1:
            pose = 0.4 + 0.28*t
            _root.position = _origin.lerp(_destination,s)
            # f20 → f34: the tip extends 2.124 → 2.774 m relative to
            # the chassis. Move the active slice with that tip, not the feet.
            if absf(x) <= THRUST_HALF and _player.y < 2.10 and (
                    z >= THRUST_NEAR+last*1.95 and z <= lerpf(2.36,THRUST_FAR,s)):
                result = _hit(_axis)
        2, 3, 8:
            var wing := id == 8
            var low := WING_MIN if wing else ARC_MIN
            var high := WING_MAX if wing else ARC_MAX
            var r := WING_REACH if wing else REACH
            if wing:
                yaw = side*(low-high)*s
                roll = -side*0.21
            else:
                pose = 0.4+0.28*t
                # GLB shoulder sweeps 126 to 28 degrees. Root follow-through
                # adds 55 degrees, bringing the actual ridge past the center.
                yaw = -side*0.96*s
                lean = -side*0.12*(1.0-s)
            var angle := atan2(x*side,z)
            if angle >= low and angle <= high and rel.length() <= r and _player.y < 2.25 and (
                    angle >= lerpf(high,low,s)-0.23 and angle <= lerpf(high,low,last)+0.23):
                result = _hit(rel)
        4, 9:
            if id == 4:
                pose = 0.25+0.50*t
                lift = 1.54*4.0*t*(1.0-t)
                _root.position = _origin.lerp(_destination,s)
            else:
                pose = 1.0-0.83*t
                lift = 0.25*(1.0-s)
                roll = -side*0.29*(1.0-s)
                yaw = -side*0.55*(1.0-s)
                _root.position = _origin.lerp(_destination,0.63+0.37*s)
            var radial := _approach_vector()
            if t >= 1.0 and _player.y < 0.52 and radial.length() <= (JUMP_RADIUS if id == 4 else STUMBLE_RADIUS):
                result = _hit(radial)
        6, 7, 10:
            var slide := id == 10
            var width := SLIDE_WIDTH if slide else PASS_WIDTH
            var rear := 0.0 if slide else 0.88
            var front := NOSE*(1.0-absf(x)/width)
            _root.position = _origin.lerp(_destination,s if slide else t)
            if absf(x) <= width and _player.y < (1.46 if slide else 2.16) and (
                    z >= (last if slide else prev)*_travel-rear and z <= (s if slide else t)*_travel+front):
                result = _hit(_axis)
    if t >= 1.0:
        if id == 3 and not _second:
            _second = true
            _state("return_hold",0.30)
        elif id == 6 or id == 7:
            _after_pass()
        else:
            _recover()
    return result

func _recover() -> void:
    _spent = true
    passing = false
    _capture()
    var duration: float = OPEN[id]
    if id >= 5 and _left != _right:
        duration = OPEN[9]
    _state("recover",duration)

func _settle(t: float) -> void:
    var s := smoothstep(0.0,1.0,t)
    clip = _start_clip
    var end := 1.0 if clip in ["Jump","Thrust","Sweep_L","Sweep_R"] and _start_pose > 0.4 else 0.0
    pose = lerpf(_start_pose,end,t)
    link = lerpf(_start_link,1.0,s)
    lean = _start_lean*(1.0-s)
    roll = _start_roll*(1.0-s)
    pitch = _start_pitch*(1.0-s)
    yaw = _start_yaw*(1.0-s)
    lift = _start_lift*(1.0-s)

func _recover_pose(t: float) -> void:
    # Do not chase, turn or attack through this window. On a crash, hold the
    # arm supports first. Keep the remaining socket low until late recovery.
    var delay := 1.0 if id == 10 else 0.0
    var settle := 0.60 if id >= 5 else 0.40
    if _time <= delay+settle:
        _settle(clampf((_time-delay)/settle,0.0,1.0))
    elif id >= 4:
        clip = "Rest"
        pose = clampf(minf((_time-delay-settle)/0.32,(_duration-_time)/0.40),0.0,1.0)
    else:
        _settle(1.0)
    if t >= 1.0 and not _was_stunned:
        _approach()

func advance(delta: float, player: Vector3, camera: Camera3D, left_alive: bool,
        right_alive: bool, stunned: bool) -> Dictionary:
    if phase == "stopped" or delta <= 0.0:
        return {}
    _camera = camera
    _player = player
    if left_alive != _left or right_alive != _right or (
            stunned and not _was_stunned and phase != "flinch"):
        interrupt(left_alive,right_alive)
    _was_stunned = stunned
    var prev := minf(1.0,_time/_duration)
    _time += delta
    var t := minf(1.0,_time/_duration)
    match phase:
        "flinch":
            _settle(t)
            if t >= 1.0 and not stunned:
                _approach()
        "approach":
            _pursue(delta)
        "turn":
            _bank(t)
        "windup":
            _wind(t)
        "strike":
            return _strike(prev,t)
        "return_hold":
            clip = "Sweep_R" if side == 1 else "Sweep_L"
            pose = 0.4
            link = 0.34*smoothstep(0.0,1.0,t)
            yaw = -side*0.96*(1.0-smoothstep(0.0,1.0,t))
            if t >= 1.0:
                side = -side
                _shoulder()
        "recover":
            _recover_pose(t)
    return {}
