extends RefCounted
## Sole owner of this encounter's timeline, advanced only from the shared battle
## physics tick. The rig, cues and debug panel have no competing attack clock.
const Cue = preload("res://kite_gate/kite_telegraph.gd")
const Wind = preload("res://kite_gate/kite_wind.gd")
const Actor = preload("res://kite_gate/kite_actor.gd")
const DAMAGE := [0,22,26,19,30,23,27,24,25,22,30,25,31,23,33]
const RADII := [0.,0.46,0.55,0.55,1.32,0.62,0.7,0.7,0.67,1.18,0.8,0.53,0.75,0.42,0.25]
const PREP_LINK := 0.28
# End of the readable aiming beat, in original 60 Hz frames. Each closes
# before its lash, plant, flight pass or ground wave; 12 precedes wind at 109f.
const AIM_END := [0,31,36,28,42,57,65,19,28,22,41,54,98,41,34]
# Steering authority in degrees/sec, with a total cap for each wind-up.
# Light attacks turn more while bracing; damaged/skating poses turn less.
const AIM_RATE := [0.,62.,52.,46.,44.,66.,59.,43.,42.,29.,32.,41.,63.,32.0,49.0]
const AIM_LIMIT := [0.,32.,29.,25.,28.,38.,39.,21.,22.,11.,15.,27.,51.,15.0,24.0]
# Visual root correction only while finding the player, not while hitting.
# 0 = aim with orientation only (plant, stumble, or skid).
const AIM_SHIFT := [0.,.50,.28,.24,0.,.64,.58,.20,.18,0.,0.,0.,.46,0.0,0.28]
# Only the offscreen return pass of move 12 uses this clock window.
const RAM_FAST_FROM := 161.0
const RAM_FAST_TO := 188.0
const RAM_GUIDE_FROM := 149.0
const RAM_GUIDE_TO := 172.7
const RAM_SPEED := .75
const RAM_HITS := 15
const RAM_DURATION := 1.3 # First confirmed hit to last confirmed pulse.
const RAM_PULSE := RAM_DURATION / (RAM_HITS-1)
const RAM_HITSTOP := .05
const HOVER_LINK := 0.32
const HOVER_POSE := 12
const FLOAT_SPEED := 5.8
const FLOAT_ACCEL := 15.0
const FLOAT_BRAKE := 29.0
const FLOAT_BOX := Vector2(14.0,19.0)
const FLOAT_HOLD_RANGE := 6.8
const FLOAT_KEEP_OUT := 3.0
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
var hover_lean := Vector2.ZERO
var hover_flight := 0.0
var hover_drift := Vector2.ZERO
var hover_gaze := 0.0
var hover_visual_yaw := 0.0
var _parked_heading_gap := 0.0
# Presentation-only, evaluated on the existing movement clock.
# x=air weight, y=gather, z=check, w=idle suspension. No new action timers.
var hover_shape := Vector4.ZERO
var hover_forward_keel := 0.0
var hover_guard_stance := 0.0
var _stance_blend := 0.0
var hover_low_tuck := 0.0
var _suspension_fall := 0.0
var hover_tail := Vector2.ZERO
var _ribbon_speed := Vector3.ZERO
var _gather := 0.0
var _check := 0.0
var _orbit_age := 0.0
var _orbit_dir := 1.0
var _orbit_drive := 0.0
var _orbit_yaw := 0.0
var _float_velocity := Vector3.ZERO
var _attitude_velocity := Vector3.ZERO
var _lean_base := Vector2.ZERO
var _flight_base := 0.0
var _limb_base := Vector2.ZERO
var _tracked_player := Vector3.ZERO
var _tracked_velocity := Vector3.ZERO
var _has_track := false
var _arena_origin := Vector3.ZERO
var _float_local := Vector2.ZERO
var _hover_age := 0.0
var _hover_weight := 0.0
var _idle_link := 1.0
var _stage_descend := 0.0
var _aim_locked := false
var _aim_travel := 0.0
var _aim_used := 0.0
var _first_contact := Vector3.ZERO
var ram_travel := Vector3.ZERO
var _ram_guide_offset := Vector3.ZERO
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
    _arena_origin = _floor(floor_origin)
    for n in range(1, actor.clip_count()+1):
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
    if phase == "stopped" or n < 1 or n >= _clips.size() or _clips[n].is_empty():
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
    _float_velocity = Vector3.ZERO
    _tracked_velocity = Vector3.ZERO
    _has_track = false
    _orbit_age = 0.0
    _orbit_dir = -_orbit_dir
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
            eligible = [1,2,3,4,5,6,7,8,10,11,12,13,14]
        elif wings == 1:
            eligible = [1,4,6,9,11,13]
        else:
            eligible = [1,4,10,11,13]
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
    ram_travel = Vector3.ZERO
    _ram_guide_offset = Vector3.ZERO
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

func _hover(dt: float, want: float, left: bool, right: bool,
        observed: Vector3 = Vector3.ZERO) -> void:
    _hover_age = fmod(_hover_age+dt,20.0)
    _hover_weight = move_toward(_hover_weight,want,dt/(0.36 if want>0.0 else PREP_LINK))
    var w := smoothstep(0.,1.,_hover_weight)
    var lost_both := not (left or right)
    # The new low suspension catches the loss before settling into the
    # damage pose. Never change the solid proxy, height or rig of a healthy
    # Kite. Fade the pose correction out on the original contact clock.
    _suspension_fall = move_toward(_suspension_fall,1.0,4.5*dt) if lost_both else 0.0
    var sink := smoothstep(0.,1.,_suspension_fall)
    var height := .79 if left and right else (.49 if not lost_both else lerpf(.49,.24,sink))
    hover_lift = (height + (.12 if left and right else .055)*sin(TAU*_hover_age/2.5))*w
    # The knee axes change with the original damaged landing pose. Hand
    # these joints back sooner than the falling chassis: visual only, no
    # changes to the shared vertical trajectory or to any contact timing.
    if lost_both:
        w = lerpf(w,w*w,sink)
    hover_low_tuck = .53*sink*w
    var port := 0.0 if left == right else (-0.043 if left else 0.043)
    _attitude_velocity = _attitude_velocity.lerp(observed,1.0-exp(-dt*10.0))
    var local := _attitude_velocity.rotated(Vector3.UP,-_root.rotation.y)
    _float_local = Vector2(local.x,local.z)
    var speed := _float_local.length()
    var heading := _float_local / maxf(0.001,speed)
    # Two readings of the SAME displacement. The chest responds first; the
    # knees/toes release later. Their difference shapes the launch or brake,
    # not the hit clock or the movement path.
    var fast_world := observed.limit_length(8.2)
    _ribbon_speed = _ribbon_speed.lerp(fast_world, 1.0-exp(-dt*6.3))
    var trailing := _ribbon_speed.rotated(Vector3.UP,-_root.rotation.y)
    var ribbon := Vector2(trailing.x,trailing.z)
    var mech := fast_world.rotated(Vector3.UP,-_root.rotation.y)
    var now := Vector2(mech.x,mech.z)
    var start := clampf((now-ribbon).dot(now.normalized())/1.75,0.0,1.0)
    var stop := clampf((ribbon-now).dot(ribbon.normalized())/2.10,0.0,1.0)
    _gather = lerpf(_gather,start,1.0-exp(-dt*(20.0 if start>_gather else 10.0)))
    _check = lerpf(_check,stop,1.0-exp(-dt*(18.0 if stop>_check else 12.0)))
    # A slow float already changes the line of the hips and feet; the old
    # dead band hid it until the chassis had visibly crossed the screen.
    var flight := .48*smoothstep(.10,2.40,speed)+.52*smoothstep(1.9,5.55,speed)
    # The quiet frontal guard is its own authored silhouette, not the
    # opening frame of a kick. Begin gathering as an orbit starts; do
    # not hold movement while the limbs crossfade. Invalid after contact.
    var stand := 0.0
    if phase=="idle" and left and right:
        stand=(1.-smoothstep(.35,3.25,speed))*(1.-.64*smoothstep(.02,.65,absf(_orbit_drive)))
    _stance_blend=move_toward(_stance_blend,stand,dt*(3.7 if stand>_stance_blend else 4.8))
    hover_guard_stance=_stance_blend*w
    # A lost wing is hidden; its opposite wing and the fixed collar
    # remain. Keep shoulder clearance in every damage state, then hand
    # the unmodified attack body back on its existing landing clock.
    hover_forward_keel=w
    var shield := 1.0 if left and right else (.73 if not lost_both else lerpf(.73,.53,sink))
    # Speed accent: keep the small initiating tilt, then break the line of
    # action much farther under the fixed head-wing silhouette at cruise.
    var accent := smoothstep(1.65,4.45,speed)
    var pitch := deg_to_rad(29.0)*flight*(.79+.21*heading.y)
    pitch += deg_to_rad(13.5)*accent*(.87+.13*heading.y)
    var counter := (ribbon-now).limit_length(3.0)/3.0
    var bank := -deg_to_rad(23.5)*heading.x*flight-deg_to_rad(10.5)*_orbit_drive
    bank -= deg_to_rad(11.5)*accent*heading.x + deg_to_rad(4.0)*accent*_orbit_drive
    bank += deg_to_rad(15.0)*counter.x*_check + port + .016*(1.-_stance_blend)*sin(TAU*_hover_age/4.)
    bank = clampf(bank,-.755,.755)
    hover_gaze = -_orbit_yaw*w
    _lean_base = _lean_base.move_toward(Vector2(pitch,bank),dt*3.7)
    _flight_base = move_toward(_flight_base,flight,dt*4.5)
    _limb_base = _limb_base.lerp(heading*flight,1.0-exp(-dt*13.0))
    hover_lean = _lean_base*w*shield
    hover_flight = _flight_base*w*shield
    hover_drift = _limb_base*w*shield
    hover_tail = (ribbon/4.6).limit_length(1.0)*w*shield
    var suspension := sin(TAU*_hover_age/2.5-.55)
    hover_shape = Vector4(w*shield,_gather*w*shield,_check*w*shield,suspension*w*shield)
    if want <= 0.0 and _hover_weight <= .00001:
        _stance_blend=0.
        hover_guard_stance=0.
        _attitude_velocity=Vector3.ZERO
        _ribbon_speed=Vector3.ZERO
        _limb_base=Vector2.ZERO
        _lean_base=Vector2.ZERO
        _flight_base=0.
        _gather=0.
        _check=0.
        _float_local=Vector2.ZERO
    dirty = true

# Parked guard faces SERA visually while the movement/aim root keeps its
# damped steering, orbit and authored contact alignment. A real glide keeps
# all of its existing tilt and asymmetrical silhouette.
func _square_parked_guard(player_pos: Vector3, observed: Vector3, authored_link: float) -> void:
    var toward := _floor(player_pos - _root.global_position)
    var parked := (1.0 - smoothstep(.06,.60,observed.length())) * (1.0 - authored_link)
    var weight := parked * hover_forward_keel
    var gap := angle_difference(_root.rotation.y,atan2(toward.x,toward.z)) if toward.length_squared() > .00001 else 0.0
    # Keep the same turn side when a backwards-starting clip links while the
    # player crosses the +/- PI seam. Full guard itself still faces the player.
    if authored_link > 0.0 and weight > 0.0:
        gap = _parked_heading_gap + angle_difference(_parked_heading_gap,gap)
    _parked_heading_gap = gap
    hover_visual_yaw = gap * weight
    hover_gaze *= 1.0 - parked
    hover_lean *= 1.0 - parked
    hover_guard_stance = lerpf(hover_guard_stance,hover_forward_keel,parked)

func _look_from_idle(dt: float, player_pos: Vector3, left: bool, right: bool) -> void:
    var delta := _floor(player_pos - _root.global_position)
    _orbit_age += dt
    var orbit := 0.0
    if automatic and _last_id > 0 and _wait > .24:
        var range_mix := 1.0-smoothstep(.85,2.5,absf(delta.length()-FLOAT_HOLD_RANGE))
        orbit = _orbit_dir * smoothstep(.025,.18,_orbit_age) * smoothstep(.24,.42,_wait) * range_mix
    _orbit_drive = lerpf(_orbit_drive,orbit,1.-exp(-dt*13.0))
    _orbit_yaw = lerpf(_orbit_yaw,deg_to_rad(9.0)*_orbit_drive,1.-exp(-dt*11.0))
    if delta.length_squared() > .30:
        var face := atan2(delta.x,delta.z)+_orbit_yaw
        var gap := angle_difference(_root.rotation.y,face)
        # Slow into the look, so moving SERA never causes a discrete snap.
        var turn := clampf(gap*(1.-exp(-dt*5.)), -dt*1.65, dt*1.65)
        _root.rotation.y += turn
    _idle_link = minf(1.,_idle_link+dt/HOVER_LINK)
    link_alpha = smoothstep(0.,1.,_idle_link)
    var before := _floor(_root.global_position)
    _float_idle(dt,_floor(player_pos),left,right)
    var observed := (_floor(_root.global_position)-before)/dt
    _hover(dt,1.0,left,right,observed)
    _square_parked_guard(player_pos,observed,0.0)

func _float_idle(dt: float, player_pos: Vector3, left: bool, right: bool) -> void:
    var pos := _floor(_root.global_position)
    var to_player := player_pos-pos
    var distance := to_player.length()
    var forward := to_player/distance if distance > .001 else Vector3.BACK.rotated(Vector3.UP,_root.rotation.y)
    var side := Vector3.UP.cross(forward)
    var player_velocity := (player_pos-_tracked_player)/dt if _has_track else Vector3.ZERO
    _tracked_player = player_pos
    _has_track = true
    _tracked_velocity = _tracked_velocity.lerp(player_velocity.limit_length(12.0),1.-exp(-dt*7.0))
    var ready_to_attack := automatic or queue_id > 0
    var brake := ready_to_attack and _wait < .24
    var radial := (distance-FLOAT_HOLD_RANGE)
    var request := Vector3.ZERO
    if not brake:
        if absf(radial)>.42:
            request += forward * signf(radial) * (absf(radial)-.42)*2.7
        # Re-evaluate the tangent around SERA each tick; this is a curved
        # orbit, not the ordinary parallel sidestep from player motion.
        var orbit_speed := 4.5*_orbit_drive
        request += side*orbit_speed
        request += forward * orbit_speed*orbit_speed/maxf(distance,3.0)*.15
        var tangent_speed := _tracked_velocity.dot(side)
        if absf(tangent_speed)>.35:
            request += side * tangent_speed*.72
    var cap := FLOAT_SPEED * (1.0 if left and right else (.84 if left or right else .68))
    request = request.limit_length(cap)
    # Soften the approach to the edge before integrating. Use ray-to-brake
    # distance per axis, not clamping after a full-speed step.
    var rel := pos-_arena_origin
    request.x = _safe_float_axis(request.x,rel.x,FLOAT_BOX.x)
    request.z = _safe_float_axis(request.z,rel.z,FLOAT_BOX.y)
    _float_velocity = _float_velocity.move_toward(request,dt*(FLOAT_BRAKE if brake or request.length_squared() < _float_velocity.length_squared() else FLOAT_ACCEL))
    if _float_velocity.length_squared()<.0004:
        _float_velocity = Vector3.ZERO
    var step := _float_velocity*dt
    # Movement owned by idle cannot push or sweep through SERA. If an
    # authored attack ends inside the band, only separating motion remains.
    var inward := step.dot(forward)
    if inward > 0.0:
        step -= forward*maxf(0.0,inward-maxf(0.0,distance-FLOAT_KEEP_OUT))
    # An attack may already be outside idle bounds. Do not snap it inward.
    var target := pos+step
    target.x = clampf(target.x,minf(pos.x,_arena_origin.x-FLOAT_BOX.x),maxf(pos.x,_arena_origin.x+FLOAT_BOX.x))
    target.z = clampf(target.z,minf(pos.z,_arena_origin.z-FLOAT_BOX.y),maxf(pos.z,_arena_origin.z+FLOAT_BOX.y))
    _root.position.x = target.x
    _root.position.z = target.z
    _float_velocity = (target-pos)/dt

func _safe_float_axis(speed: float, coordinate: float, half: float) -> float:
    if absf(speed)<.00001:
        return 0.0
    var limit := maxf(0.0,half-signf(speed)*coordinate)
    return signf(speed)*minf(absf(speed),sqrt(2.0*FLOAT_BRAKE*limit))

func _stage(dt: float, player_pos: Vector3, left: bool, right: bool) -> void:
    var target_site := _floor(_first_contact) - _first
    var delta := _floor(player_pos - _root.global_position)
    var axis := delta.normalized() if delta.length_squared() > 0.00001 else Vector3.BACK.rotated(Vector3.UP,_root.rotation.y)
    var want := atan2(axis.x,axis.z) - atan2(target_site.x,target_site.z)
    _clock += dt
    _orbit_drive *= exp(-dt*13.0)
    _orbit_yaw *= exp(-dt*11.0)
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
    var observed := (step-pos)/dt
    _hover(dt,0.0 if _stage_descend > 0.0 else 1.0,left,right,observed)
    _square_parked_guard(player_pos,observed,link_alpha)
    if _stage_descend < PREP_LINK or _hover_weight > 0.001:
        return
    _origin = _floor(_root.global_position)
    _bearing = _root.rotation.y
    phase = "attack"
    hover_visual_yaw = 0.0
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

func _guide_ram_return(dt: float, player_pos: Vector3) -> void:
    # Keep the authored cue and original wind lock. Steer the return path
    # separately, without shifting the player's collision or extending the
    # hit window. Release it just before the first usual wing sweep hit.
    var target_at_sweep := _floor(_point(_first_contact)) - _ram_guide_offset
    var desired := (_floor(player_pos) - target_at_sweep).limit_length(4.8)
    var window := smoothstep(RAM_GUIDE_FROM,RAM_GUIDE_FROM+8.0,framef)
    var next := _ram_guide_offset.move_toward(desired,9.0*dt*window)
    _origin += next - _ram_guide_offset
    _ram_guide_offset = next

func follow_ram_capture(goal: Vector3, dt: float) -> void:
    # Use the original encounter root, but don't consume source frames while
    # the hit chain owns the carry. Pulse freezes simply don't call this.
    var next := _floor(_root.global_position).move_toward(_floor(goal),5.8*dt)
    _root.position.x = next.x
    _root.position.z = next.z
    dirty = true

func release_ram_capture() -> void:
    # Rebase remaining fly-away to the actual carried position, without
    # warping to the location of the original single hit.
    _origin = _floor(_root.global_position)-(_actor.root_at(id,framef)-_first).rotated(Vector3.UP,_bearing)
    pose_frame = framef
    dirty = true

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
    var v := ram_travel if id == 12 else _floor(player_pos - _root.global_position).normalized()
    if v.is_zero_approx():
        v = Vector3.BACK.rotated(Vector3.UP,_bearing)
    return {"id":id,"damage":DAMAGE[id],"direction":v}

const ACTING_CLOCK := {
    1: [Vector3(0,0,1.5295343),Vector3(15,19,0.911962),Vector3(32,31,0.5445705),Vector3(43,36,0.7385752),Vector3(52,52,1.2730109),Vector3(60,60,1.4766839),Vector3(67,79,1.8343874),Vector3(85,102,1.4361643),Vector3(95,118,1.7150794)],
    2: [Vector3(0,0,1.3375),Vector3(20,23,0.9462025),Vector3(36,36,0.6121076),Vector3(48,42,0.8076923),Vector3(56,56,1.2962963),Vector3(68,68,1.2969432),Vector3(78,86,1.6478873),Vector3(94,110,1.4444444),Vector3(104,124,1.3615385)],
    3: [Vector3(0,0,1.6838384),Vector3(18,23,0.7432978),Vector3(33,31,0.5438813),Vector3(51,41,0.9190372),Vector3(61,61,1.3404255),Vector3(72,72,1.2038217),Vector3(82,87,0.4988453),Vector3(96,91,0.4988453),Vector3(106,106,1.2),Vector3(116,116,1.2942743),Vector3(130,143,1.6758621),Vector3(140,158,1.3214286)],
    4: [Vector3(0,0,1.5727273),Vector3(20,26,0.9369369),Vector3(42,42,0.6094715),Vector3(57,50,0.8590604),Vector3(66,66,1.3105802),Vector3(81,81,1.281407),Vector3(91,98,1.6584528),Vector3(104,119,1.4761132),Vector3(112,130,1.2834249)],
    5: [Vector3(0,0,1.3418682),Vector3(18,24,1.3245823),Vector3(37,49,0.1107374),Vector3(54,50,0.1202823),Vector3(65,64,0.9144197),Vector3(84,77,1.0432913),Vector3(93,93,1.2863188),Vector3(103,103,1.2863188),Vector3(112,119,1.509434),Vector3(118,127,1.1555556)],
    6: [Vector3(0,0,1.0),Vector3(18,18,1.0),Vector3(58,58,1.0),Vector3(65,65,0.8142857),Vector3(77,73,0.8888889),Vector3(89,89,1.137931),Vector3(99,99,1.1454545),Vector3(119,127,1.0966636),Vector3(132,139,1.1926849),Vector3(144,159,1.6287616),Vector3(161,186,1.5422583)],
    7: [Vector3(0,0,1.0),Vector3(18,18,1.0),Vector3(80,80,1.0),Vector3(91,91,1.0),Vector3(99,99,0.6048387),Vector3(111,104,0.5850234),Vector3(124,117,1.3663366),Vector3(135,140,0.8273381),Vector3(149,147,0.722408),Vector3(159,159,1.0909091),Vector3(169,169,1.2186996),Vector3(186,197,1.6810846),Vector3(200,221,1.7446462)],
    8: [Vector3(0,0,1.367004),Vector3(19,24,1.1476616),Vector3(39,45,0.493841),Vector3(54,50,0.5115641),Vector3(68,65,1.2784091),Vector3(74,74,1.220339),Vector3(84,84,1.3263158),Vector3(95,106,1.6858006),Vector3(117,137,1.0151515)],
    9: [Vector3(0,0,1.533749),Vector3(17,22,1.0245368),Vector3(31,34,0.547744),Vector3(46,40,0.6096457),Vector3(62,61,1.194177),Vector3(71,71,1.0544815),Vector3(82,82,1.3611533),Vector3(94,108,1.062367),Vector3(117,123,0.8866656),Vector3(137,150,1.0349493),Vector3(151,162,1.0486278),Vector3(181,206,1.4471496),Vector3(209,246,1.6632444),Vector3(217,261,1.9742063)],
    10: [Vector3(0,0,1.6592904),Vector3(17,23,0.9444662),Vector3(35,36,0.5838323),Vector3(47,42,0.7615385),Vector3(57,57,1.2),Vector3(67,67,1.3060217),Vector3(78,88,1.74306),Vector3(97,118,1.3698565)],
    11: [Vector3(0,0,1.654095),Vector3(23,32,1.087556),Vector3(43,50,0.504),Vector3(63,57,0.5645824),Vector3(82,84,1.4598149),Vector3(100,111,1.060351),Vector3(117,125,0.4391009),Vector3(130,129,0.4990548),Vector3(139,139,1.0552764),Vector3(151,151,1.2385321),Vector3(166,176,1.7053364),Vector3(186,211,1.797619)],
    12: [Vector3(0,0,1.0),Vector3(12,12,1.0),Vector3(20,20,1.0),Vector3(36,36,1.0),Vector3(44,44,0.5172414),Vector3(56,48,0.4827586),Vector3(71,62,1.1787415),Vector3(82,79,1.4280714),Vector3(91,91,1.1320755),Vector3(97,97,1.0),Vector3(98,98,1.0),Vector3(204,204,1.0)],
    13: [Vector3(0,0,1.4811391),Vector3(18,23,1.0420562),Vector3(35,38,0.5016181),Vector3(49,43,0.6311475),Vector3(57,57,1.2912621),Vector3(68,68,1.2886248),Vector3(80,90,1.5084202),Vector3(95,109,1.4559387),Vector3(104,124,1.8166667)],
    14: [Vector3(0,0,1.6332926),Vector3(14,18,0.8287623),Vector3(27,26,0.6259898),Vector3(38,33,0.9361126),Vector3(46,46,1.2061856),Vector3(50,50,1.0),Vector3(70,70,1.0),Vector3(111,111,1.0),Vector3(123,123,1.0),Vector3(128,128,1.0),Vector3(138,138,1.0),Vector3(148,148,1.2),Vector3(158,163,1.4743474),Vector3(176,189,1.4087302)],
}

# C1 monotone Hermite source-time sampling. One clock for silhouette and
# gameplay: no independent collision / locomotion / trail / damage clocks.
func _acting_frame(raw: float) -> float:
    if id == 12 and raw >= 98.0: return raw
    var row: Array = ACTING_CLOCK[id]
    for k in range(1,row.size()):
        var b: Vector3 = row[k]
        if raw <= b.x:
            var a: Vector3 = row[k-1]
            var w := b.x-a.x
            var u := clampf((raw-a.x)/w,0.,1.)
            var v := 1.-u
            return a.y*v*v*(1.+2.*u)+b.y*u*u*(3.-2.*u)+w*u*v*(a.z*v-b.z*u)
    var end: Vector3 = row.back()
    return end.y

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
    var frame_rate := RAM_SPEED if id == 12 and prevf >= RAM_FAST_FROM and prevf < RAM_FAST_TO else 1.0
    _clock += dt*frame_rate
    framef = minf(_end_frame,_acting_frame(_clock*_fps))
    pose_frame = framef
    if not _aim_locked:
        _guide_windup(minf(dt,maxf(0.,float(AIM_END[id])-prevf)/_fps),prevf,framef,player_pos)
    if id == 12 and framef >= RAM_GUIDE_FROM and framef <= RAM_GUIDE_TO:
        _guide_ram_return(dt,player_pos)
    var p := _point(_actor.root_at(id,framef))
    if id == 12:
        var from := _floor(p-_root.global_position)
        if from.length_squared()>.000001:
            ram_travel = from.normalized()
    _root.position.x = p.x
    _root.position.z = p.z
    passing = (id in [4,5,6,7,8,9,10,11,12,13,14])
    if id == 12 and _aim_locked:
        wind.sample_frame(framef)
    dirty = true
    var hit := _contact(prevf,framef,player_pos) if _aim_locked else {}
    if framef >= _end_frame:
        phase = "end"
    return hit
