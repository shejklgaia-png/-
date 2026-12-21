extends RefCounted
## Sole owner of this encounter's timeline, advanced only from the shared battle
## physics tick. The rig, cues and debug panel have no competing attack clock.
const Cue = preload("res://kite_gate/kite_telegraph.gd")
const Wind = preload("res://kite_gate/kite_wind.gd")
const Actor = preload("res://kite_gate/kite_actor.gd")
const DAMAGE := [0,22,26,19,30,23,27,24,25,22,30,25,31]
const RADII := [0.,0.46,0.55,0.55,1.32,0.62,0.7,0.7,0.67,1.18,0.8,0.53,0.75]
const PREP_LINK := 0.28
# End of the readable aiming beat, in original 60 Hz frames. Each closes
# before its lash, plant, flight pass or ground wave; 12 precedes wind at 109f.
const AIM_END := [0,31,36,28,42,57,65,19,28,22,41,54,98]
# Steering authority in degrees/sec, with a total cap for each wind-up.
# Light attacks turn more while bracing; damaged/skating poses turn less.
const AIM_RATE := [0.,62.,52.,46.,44.,66.,59.,43.,42.,29.,32.,41.,63.]
const AIM_LIMIT := [0.,32.,29.,25.,28.,38.,39.,21.,22.,11.,15.,27.,51.]
# Visual root correction only while finding the player, not while hitting.
# 0 = aim with orientation only (plant, stumble, or skid).
const AIM_SHIFT := [0.,.50,.28,.24,0.,.64,.58,.20,.18,0.,0.,0.,.46]
const HOVER_LINK := 0.32
const HOVER_POSE := 12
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
var hover_lift := 0.0
var hover_roll := 0.0
var _hover_age := 0.0
var _hover_weight := 0.0
var _idle_link := 1.0
var _stage_descend := 0.0
var _aim_locked := false
var _aim_travel := 0.0
var _aim_used := 0.0
var _first_contact := Vector3.ZERO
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
        _idle(0.60)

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
    _aim_locked = false
    _actor.capture_link()
    last_pose_id = HOVER_POSE
    pose_frame = 0.0
    link_alpha = 0.0
    _idle_link = 0.0
    dirty = true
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
    _first_contact = _clips[id].contacts[0].position
    _aim_locked = false
    _aim_travel = 0.0
    _aim_used = 0.0
    _stage_descend = 0.0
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

func aim_lock_frame(n: int) -> int:
    return AIM_END[n] if n >= 1 and n < AIM_END.size() else 0

func _hover(dt: float, want: float, left: bool, right: bool) -> void:
    _hover_age = fmod(_hover_age+dt,20.0)
    _hover_weight = move_toward(_hover_weight,want,dt/(0.36 if want>0.0 else PREP_LINK))
    var w := smoothstep(0.,1.,_hover_weight)
    var height := .79 if left and right else (.49 if left or right else .24)
    hover_lift = (height + (.12 if left and right else .055)*sin(TAU*_hover_age/2.5))*w
    var port := 0.0 if left == right else (-0.043 if left else 0.043)
    hover_roll = (port+.024*sin(TAU*_hover_age/4.0))*w
    dirty = true

func _look_from_idle(dt: float, player_pos: Vector3, left: bool, right: bool) -> void:
    var delta := _floor(player_pos - _root.global_position)
    if delta.length_squared() > .30:
        var face := atan2(delta.x,delta.z)
        var gap := angle_difference(_root.rotation.y,face)
        # Slow into the look, so moving SERA never causes a discrete snap.
        var turn := clampf(gap*(1.-exp(-dt*5.)), -dt*1.65, dt*1.65)
        _root.rotation.y += turn
    _idle_link = minf(1.,_idle_link+dt/HOVER_LINK)
    link_alpha = smoothstep(0.,1.,_idle_link)
    _hover(dt,1.0,left,right)

func _stage(dt: float, player_pos: Vector3, left: bool, right: bool) -> void:
    var target_site := _floor(_first_contact) - _first
    var delta := _floor(player_pos - _root.global_position)
    var axis := delta.normalized() if delta.length_squared() > 0.00001 else Vector3.BACK.rotated(Vector3.UP,_root.rotation.y)
    var want := atan2(axis.x,axis.z) - atan2(target_site.x,target_site.z)
    _clock += dt
    _root.rotation.y = rotate_toward(_root.rotation.y,want,dt*4.25)
    var ideal := _floor(player_pos) - axis*target_site.length()
    var pos := _floor(_root.global_position)
    var step := pos.move_toward(ideal,dt*8.2)
    _root.position.x = step.x
    _root.position.z = step.z
    if _stage_descend > 0.0 or _clock > 2.65 or (_clock >= .14 and step.distance_to(ideal) <= .28 and absf(angle_difference(_root.rotation.y,want)) <= .12):
        _stage_descend = minf(PREP_LINK,_stage_descend+dt)
    # Ease out of the hovering posture only as its authored first pose takes
    # over. A stage that is still crossing the arena doesn't skate on its feet.
    link_alpha = smoothstep(0.,1.,_stage_descend/PREP_LINK)
    _hover(dt,0.0 if _stage_descend > 0.0 else 1.0,left,right)
    if _stage_descend < PREP_LINK or _hover_weight > 0.001:
        return
    _origin = _floor(_root.global_position)
    _bearing = _root.rotation.y
    phase = "attack"
    link_alpha = 1.0
    _clock = 0.0

func _guide_windup(dt: float, previous: float, now: float, player_pos: Vector3) -> void:
    var limit := float(AIM_END[id])
    var current := _actor.root_at(id,previous) - _first
    var point := _floor(_first_contact) - _first
    var reach := point-current
    var current_world := _origin + current.rotated(Vector3.UP,_bearing)
    var local_goal := _floor(player_pos)-current_world
    var gate := 1.0 - smoothstep(limit*.63,limit,previous)
    if reach.length_squared() > .04 and local_goal.length_squared() > .36:
        var direct := atan2(local_goal.x,local_goal.z) - atan2(reach.x,reach.z)
        var speed := minf(deg_to_rad(AIM_RATE[id])*dt*gate,deg_to_rad(AIM_LIMIT[id])-_aim_used)
        var yaw := clampf(angle_difference(_bearing,direct),-maxf(0.,speed),maxf(0.,speed))
        _aim_used += absf(yaw)
        _bearing += yaw
        # Pivot about the currently rendered actor, not the distant original
        # clip origin. Otherwise the spiral would visually jump sideways.
        _origin = current_world-current.rotated(Vector3.UP,_bearing)
    var shift := float(AIM_SHIFT[id])
    var step := minf(maxf(0.,shift-_aim_travel),dt*shift*2.4*gate)
    if step > 0.0001:
        var move := (_floor(player_pos)-_floor(_point(_first_contact))).limit_length(step)
        _origin += move
        _aim_travel += move.length()
    _root.rotation.y = _bearing
    if now >= limit:
        _aim_locked = true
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
        _look_from_idle(dt,player_pos,left,right)
        if not automatic and queue_id == 0:
            return {}
        _wait -= dt
        if _wait <= 0.0:
            var n := _take_next(left,right)
            if n > 0:
                _begin_stage(n)
        return {}
    if phase == "stage":
        _stage(dt,player_pos,left,right)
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
    if not _aim_locked:
        _guide_windup(minf(dt,maxf(0.,float(AIM_END[id])-prevf)/_fps),prevf,framef,player_pos)
    var p := _point(_actor.root_at(id,framef))
    _root.position.x = p.x
    _root.position.z = p.z
    passing = (id in [4,5,6,7,8,9,10,11,12])
    if id == 12 and _aim_locked:
        wind.sample_frame(framef)
    dirty = true
    var hit := _contact(prevf,framef,player_pos) if _aim_locked else {}
    if framef >= _end_frame:
        phase = "end"
    return hit
