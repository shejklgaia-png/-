extends RefCounted
## Sole owner of this encounter's timeline, advanced only from the shared battle
## physics tick. The rig, cues and debug panel have no competing attack clock.
const Cue = preload("res://kite_gate/kite_telegraph.gd")
const Wind = preload("res://kite_gate/kite_wind.gd")
const Actor = preload("res://kite_gate/kite_actor.gd")
const DAMAGE := [0,22,26,19,30,23,27,24,25,22,30,25,31]
const RADII := [0.,0.46,0.55,0.55,1.32,0.62,0.7,0.7,0.67,1.18,0.8,0.53,0.75]
const PREP_LINK := 0.28
var id := 0
var framef := 0.0
var phase := "stopped"
var passing := false
var automatic := true
var dirty := true
var last_pose_id := 1
var pose_frame := 0.0
var link_alpha := 1.0
var queue_id := 0
var wind: Wind
var _actor: Actor
var _root: Node3D
var _cue: Cue
var _clips: Array[Dictionary] = [{}]
var _bag: Array[int] = []
var _rng := RandomNumberGenerator.new()
var _wait := 0.0
var _clock := 0.0
var _first := Vector3.ZERO
var _origin := Vector3.ZERO
var _bearing := 0.0
var _event := 0
var _last_id := 0
var _damaged := -1
var _end_frame := 0
var _fps := 60.0

func setup(world: Node3D, target: Node3D, actor: Actor, floor_origin: Vector3) -> void:
    _root = target
    _actor = actor
    for n in range(1, 13):
        _clips.append(actor.clip_info(n))
    _cue = Cue.new()
    world.add_child(_cue)
    wind = Wind.new()
    wind.name = "KiteIronScraps"
    world.add_child(wind)
    wind.prepare_arena(floor_origin)
    _rng.randomize()

func begin() -> void:
    if phase == "stopped":
        phase = "idle"
        _wait = 0.60

func title() -> String:
    return str(_clips[id].name) if id > 0 else ""

func clip_name(n: int) -> String:
    return str(_clips[n].name)

func select_attack(n: int) -> void:
    if phase == "stopped" or n < 1 or n > 12:
        return
    queue_id = n
    automatic = false
    # Latest selection wins, without cutting the current swing or issuing a
    # second competing attack. A pre-commit approach has no active hit volume.
    if phase == "stage" and id != n:
        _idle(0.0)

func set_automatic(value: bool) -> void:
    automatic = value
    queue_id = 0
    if not value and phase == "stage":
        _idle(0.0)

func _idle(pause: float) -> void:
    phase = "idle"
    passing = false
    id = 0
    _wait = pause
    _cue.hide()

func stop() -> void:
    if wind != null and id == 12:
        wind.end_rush()
    if _cue != null:
        _cue.hide()
    phase = "stopped"
    passing = false
    id = 0
    queue_id = 0
    _bag.clear()

func interrupt(_left: bool, _right: bool) -> void:
    if phase == "stopped":
        return
    if id == 12:
        wind.end_rush()
    _idle(0.48)

func _take_next(left: bool, right: bool) -> int:
    if queue_id > 0:
        var value := queue_id
        queue_id = 0
        return value
    if not automatic:
        return 0
    var wings := int(left) + int(right)
    if _bag.is_empty() or wings != _damaged:
        _bag.clear()
        # Authored one-/zero-wing reactions can be previewed manually at any
        # time. In an actual fight each appears only in its proper damage state.
        var eligible: Array
        if wings == 2:
            eligible = [1,2,3,4,5,6,7,8,11,12]
        elif wings == 1:
            eligible = [1,4,6,9,11]
        else:
            eligible = [1,4,10,11]
        _bag.assign(eligible)
        for i in range(_bag.size()-1,0,-1):
            var j := _rng.randi_range(0,i)
            var swap := _bag[i]
            _bag[i] = _bag[j]
            _bag[j] = swap
        if _bag.size() > 1 and _bag.back() == _last_id:
            var top := _bag[-1]
            _bag[-1] = _bag[0]
            _bag[0] = top
        _damaged = wings
    return _bag.pop_back()

func _begin_stage(n: int) -> void:
    id = n
    _last_id = id
    _event = 0
    _clock = 0
    framef = 0.0
    _first = _actor.root_at(id,0.0)
    _end_frame = int(_clips[id].frames) - 1
    _fps = float(_clips[id].fps)
    _actor.capture_link()
    last_pose_id = id
    pose_frame = 0.0
    link_alpha = 0.0
    phase = "stage"
    dirty = true

func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x,0,p.z)

func _point(p: Vector3) -> Vector3:
    return _origin + (p - _first).rotated(Vector3.UP,_bearing)

func _stage(dt: float, player_pos: Vector3) -> void:
    var target_site: Vector3 = _floor(_clips[id].contacts[0].position) - _first
    var delta := _floor(player_pos - _root.global_position)
    var axis := delta.normalized() if delta.length_squared() > 0.00001 else Vector3.BACK.rotated(Vector3.UP,_root.rotation.y)
    var want := atan2(axis.x,axis.z) - atan2(target_site.x,target_site.z)
    _clock += dt
    var a := clampf(_clock/PREP_LINK,0,1)
    link_alpha = smoothstep(0,1,a)
    _root.rotation.y = rotate_toward(_root.rotation.y,want,dt*4.5)
    var ideal := _floor(player_pos) - axis*target_site.length()
    var pos := _floor(_root.global_position)
    var step := pos.move_toward(ideal,dt*8.7)
    _root.position.x = step.x
    _root.position.z = step.z
    dirty = true
    if _clock < PREP_LINK or (step.distance_to(ideal) > 0.22 or absf(angle_difference(_root.rotation.y,want)) > 0.06) and _clock < 3.3:
        return
    # Deliberately lock the attack space NOW; moving SERA later can evade.
    # No re-aim, teleport-to-player or second transform applied during playback.
    _origin = _floor(_root.global_position)
    _bearing = _root.rotation.y
    phase = "attack"
    link_alpha = 1.0
    _clock = 0.0
    if id == 12:
        var rush := _actor.root_at(12,175) - _actor.root_at(12,171)
        wind.begin_rush(rush.rotated(Vector3.UP,_bearing))
    else:
        _warn()

func _warn() -> void:
    if _event >= _clips[id].contacts.size():
        _cue.hide()
        return
    var p := _point(_clips[id].contacts[_event].position)
    _cue.arc(p,Vector3.BACK,RADII[id],1,0.,TAU)

func _hits_capsule(a: Vector3,b: Vector3,foot: Vector3,radius: float) -> bool:
    # The same 2 m standing SERA envelope used for the approved choreography.
    # Test the swept length in XYZ, not just its last frame.
    var low := foot + Vector3.UP*0.29
    var high := foot + Vector3.UP*1.71
    if a.distance_squared_to(b) < 0.0000001:
        return Geometry3D.get_closest_point_to_segment(a,low,high).distance_squared_to(a) <= radius*radius
    var ends := Geometry3D.get_closest_points_between_segments(a,b,low,high)
    return ends[0].distance_squared_to(ends[1]) <= radius*radius

func _contact(prevf: float, nextf: float, player_pos: Vector3) -> Dictionary:
    var contacts: Array = _clips[id].contacts
    if _event >= contacts.size():
        return {}
    var e: Dictionary = contacts[_event]
    var mark := float(e.get("framef",e.frame))
    var radius := float(RADII[id]) + 0.29
    var touched := false
    var lastf := mark
    if e.has("trace"):
        # Actual moving mesh vertex. On a large simulation tick, visit only
        # the crossed keyframe segments (at most six). Clip-local to world is
        # the exact same locked transform used for the animated model.
        var samples: PackedVector3Array = e.trace
        var firstf := int(e.trace_from_frame)
        lastf = float(firstf+samples.size()-1)
        if nextf < firstf:
            return {}
        var lo := clampf(prevf-firstf,0,samples.size()-1)
        var hi := clampf(nextf-firstf,0,samples.size()-1)
        while lo < hi:
            var k := floori(lo)
            var w := minf(hi,k+1)
            var a := samples[k].lerp(samples[k+1],lo-k)
            var b := samples[k].lerp(samples[k+1],w-k)
            if _hits_capsule(_point(a),_point(b),player_pos,radius):
                touched = true
                break
            lo = w
    elif e.has("start_position"):
        var startf := float(e.start_frame)
        if nextf < startf:
            return {}
        var src: Vector3 = e.start_position
        var dst: Vector3 = e.position
        var a := src.lerp(dst,clampf((prevf-startf)/(mark-startf),0,1))
        var b := src.lerp(dst,clampf((nextf-startf)/(mark-startf),0,1))
        touched = _hits_capsule(_point(a),_point(b),player_pos,radius)
    elif nextf >= mark:
        var point := _point(e.position)
        touched = _hits_capsule(point,point,player_pos,radius)
    if touched or nextf >= lastf:
        _event += 1
        if id != 12:
            _warn()
    if not touched:
        return {}
    var v := _floor(player_pos - _root.global_position).normalized()
    if v.is_zero_approx():
        v = Vector3.BACK.rotated(Vector3.UP,_bearing)
    return {"id":id,"damage":DAMAGE[id],"direction":v}

func advance(dt: float, player_pos: Vector3, left: bool, right: bool, stunned: bool) -> Dictionary:
    if phase == "stopped" or dt <= 0 or stunned:
        return {}
    if phase == "idle":
        if not automatic and queue_id == 0:
            return {}
        _wait -= dt
        if _wait <= 0.0:
            var n := _take_next(left,right)
            if n > 0:
                _begin_stage(n)
        return {}
    if phase == "stage":
        _stage(dt,player_pos)
        return {}
    if phase == "end":
        if id == 12:
            wind.end_rush()
        _idle(0.75)
        return {}
    var prevf := framef
    _clock += dt
    framef = minf(_end_frame,_clock*_fps)
    pose_frame = framef
    var p := _point(_actor.root_at(id,framef))
    _root.position.x = p.x
    _root.position.z = p.z
    passing = (id in [4,5,6,7,8,9,10,11,12])
    if id == 12:
        wind.sample_frame(framef)
    dirty = true
    var hit := _contact(prevf,framef,player_pos)
    if framef >= _end_frame:
        phase = "end"
    return hit
