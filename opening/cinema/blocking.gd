## Physical staging. Everything is expressed in absolute seconds: no seek history.
extends RefCounted
const Pursuit=preload("res://opening/cinema/chase_motion.gd")
const Beats = preload("res://opening/cinema/story_beats.gd")
const S = preload("res://opening/cinema/score.gd")
const STRIDE=preload("res://opening/cinema/rescue_stride.gd")
# Absolute movie seconds are the same for the animated jump and the
# sampled ground contacts. The movement track is the actual player root.
const RESCUE_CLIP:Animation=preload("res://opening/cinema/clips/D02_Rescue.tres")
const FLIGHT:Animation=preload("res://opening/cinema/clips/D02_ArcFlight.tres")
const OUTRUN:Animation=preload("res://opening/cinema/clips/D02_DoorRush.tres")
const RESCUE_START:=74.50
const RETURN:Animation=preload("res://opening/cinema/clips/D02_Pursuit.tres")
const HURRY:Animation=preload("res://opening/cinema/clips/D02_Hurry.tres")
const HURRY_START:=77.53
const HURRY_END:=78.63
static func hurry_at(t:float)->bool:
    return t>=HURRY_START and t<HURRY_END

static func hurry_mark(t:float,path:NodePath)->Transform3D:
    var local:=clampf(t-HURRY_START,0.,HURRY.length)
    var position:=HURRY.position_track_interpolate(HURRY.find_track(path,Animation.TYPE_POSITION_3D),local)
    var turn:=HURRY.rotation_track_interpolate(HURRY.find_track(path,Animation.TYPE_ROTATION_3D),local)
    position.y=maxf(position.y,0.)
    return Transform3D(Basis(turn),position)

const LEAVE:Animation=preload("res://opening/cinema/clips/D02_Depart.tres")
static func spent_sample(path:NodePath,t:float)->Transform3D:
    var when:=Beats.spent_time(t)
    var j:=LEAVE.find_track(path,Animation.TYPE_ROTATION_3D)
    var i:=LEAVE.find_track(path,Animation.TYPE_POSITION_3D)
    var p:=LEAVE.position_track_interpolate(i,when) if i>=0 else Vector3.ZERO
    var q:=LEAVE.rotation_track_interpolate(j,when) if j>=0 else Quaternion.IDENTITY
    return Transform3D(Basis(q),p)

# Each touchdown is a native key. Load bearing feet remain stationary
# between keys; heel travel takes place only in the final swing window.
const SHELTER_GUIDE:Animation=preload("res://opening/cinema/clips/D02_Shelter.tres")

static func departure_foot(t:float,left:bool)->Transform3D:
    var path:=NodePath("LeftPin" if left else "RightPin")
    var now:=Beats.spent_time(t)
    var index:=LEAVE.find_track(path,Animation.TYPE_POSITION_3D)
    var rot:=LEAVE.find_track(path,Animation.TYPE_ROTATION_3D)
    var prior:=Transform3D.IDENTITY
    for j in LEAVE.track_get_key_count(index):
        var at:=LEAVE.track_get_key_time(index,j)
        var point:=Transform3D(Basis(LEAVE.rotation_track_interpolate(rot,at)),LEAVE.position_track_interpolate(index,at))
        if j>0 and now<at:
            var pivot:=at-Beats.THROW_SEC<1.55
            var time:=.318 if pivot else .436
            return _transfer(prior,point,1.-(at-now)/time,.074 if pivot else .103)
        prior=point
    return prior

const HOME := S.HOME
const DisplayProfile=preload("res://scripts/sera_display_profile.gd")
# Measured from the live tutorial rig in portrait. Runtime snapshot wins.
const CAMERA_POSE := Transform3D(Basis(Vector3(.978148,0,.207912), Vector3(.042729,.978653,-.201026), Vector3(-.203474,.205517,.957268)), Vector3(-2.494940,3.75,7.137771))
const CAMERA_FOV := 61.0
const IDLE := Vector3.ZERO
# Lengthen the lane from the blind cut after the fall. Move the whole
# hideout together and return to the unchanged pickup marks before TAKE.
const RUNOUT := 8.73
const SPRINT := 4.6714/3.
const LANE := RUNOUT+SPRINT
const FOUND:=Vector3(1.994,0.,.334)
const HIDE := Vector3(-.044,0.,9.37+LANE)
const PUSH := Vector3(.086,0.,8.082+LANE)
const BREAK := Vector3(-.054,0.,7.3566+SPRINT)
const LOAD := Vector3(-.27,0.,3.3452)
const BRACE := Vector3(-.44,0.,1.76)
const PEEK := Vector3(.035,0.,2.023)
const PEEK_YAW := -1.24
const TAKEOFF := Vector3(-.39,0.,3.18)

static func _travel(t: float, a: float, b: float, p: Vector3, q: Vector3) -> Vector3:
    return p.lerp(q, S.stride(t, a, b, .36))

# One .576-second flight cycle across 07D, 08B/C, 09A/B and the sill.
# The sound and both boots share this same continuous clock. No reset on a cut.
const FLEE:Animation=preload("res://opening/cinema/clips/D02_Urgency.tres")
const CYCLE:=.576
const EGRESS:=61.29
const ESCAPE_CUE:=50.63
const RUN_START:=Pursuit.DRIVE_CUE
const DRIVE:=.643
const TURN_LEFT_SEAT:=.305
const TURN_STEPS:Animation=preload("res://opening/cinema/clips/D02_TurnSteps.tres")

static func flee_time(d:float)->float:
    return Pursuit.escape_clock(d)
static func flee_display(phase:float)->float:
    return Pursuit.display_for_step(phase)

static func flee_launch()->float:
    return flee_time(RUN_START)

static func turn_clock(d:float)->float:
    return Beats.pace_time(d)-Beats.pace_time(ESCAPE_CUE)

static func first_escape_contact()->float:
    # This is the same absolute cycle boundary already used by Sound.
    # Negative odd phase: right foot; the next half-cycle is left.
    var step:=CYCLE*.5
    return ceilf((flee_launch()+.078)/step)*step

static func turn_first_contact()->float:
    return first_escape_contact()-flee_time(ESCAPE_CUE)

static func run_heading(d:float)->float:
    # Check the available lane with the head, then move over both feet.
    # The initial pivot follows the first new contact, not a single yaw ease.
    var e:=turn_clock(d)
    var seek:=.474*S.edge(e,.095,.319)
    var cross:=.827*S.edge(e,.157,.451)
    var face:=(PI-.11-.474-.827)*S.edge(e,.282,.736)
    return -(seek+cross+face)-.299*S.edge(d,61.87,62.88)

static func _original_run_pos(elapsed:float)->Vector3:
    if elapsed>=0.:return entry_path(EGRESS+elapsed)
    var full:float=-Pursuit.legacy_escape_clock(RUN_START)
    var a:=clampf(elapsed+full,0.,full)
    var u:float=(a*a/DRIVE*(.5+.55*pow(1.-a/DRIVE,2.)) if a<DRIVE else a-.5*DRIVE)/(full-.5*DRIVE)
    var start:=retreat(S.remap(RUN_START))
    # Start in the already established left lane and drive straight
    # toward the fixed camera. Merge only after the shot is behind her.
    start.x=lerpf(start.x,-.104,S.edge(a,2.915,full-.061))
    start.z=lerpf(start.z,3.12+LANE,u)
    return start

# Keep the old take through the rolling apron. After the escape cut,
# Sera takes the lane alongside Crate then the original approach resumes
# behind the close tread insert. Neither the belt nor its catch moves.
const PAIR_RETURN:=60.84
const PAIR_FRONT:=.64
const PAIR_LANE:=-.70
static var _pair_sera:Array[Vector3]=[]

static func _original_run_at(d:float)->Vector3:
    return _original_run_pos(Pursuit.legacy_escape_clock(d))

static func _original_run_velocity(d:float)->Vector3:
    var at:=Beats.original_pace_time(d)
    return (_original_run_at(Beats.original_pace_source(at+.001))
        -_original_run_at(Beats.original_pace_source(at-.001)))/.002

static func run_pos(elapsed:float)->Vector3:
    var d:=flee_display(elapsed)
    if d<=Beats.PAIR_FROM or d>=PAIR_RETURN:return _original_run_at(d)
    if _pair_sera.is_empty():
        var start:=_original_run_at(Beats.PAIR_FROM)
        var start_velocity:=_original_run_velocity(Beats.PAIR_FROM)
        var crate_start:=Pursuit.original_drive(Beats.PAIR_FROM)
        var crate_start_velocity:=Pursuit.original_drive_velocity(Beats.PAIR_FROM)
        var crate_end:=Pursuit.original_drive(Beats.PAIR_TO)
        var cr:=Pursuit.original_drive_velocity(Beats.PAIR_TO)
        _pair_sera=[Vector3(start.x,0.,start.z-crate_start.z),
            Vector3(start_velocity.x,0.,start_velocity.z-crate_start_velocity.z),
            Vector3(PAIR_LANE,0.,crate_end.z+PAIR_FRONT),Vector3(0.,0.,cr.z),
            _original_run_at(PAIR_RETURN),_original_run_velocity(PAIR_RETURN)]
    if d<=Beats.PAIR_TO:
        # Eyes share the same forward mark; close the old .73 m lead
        # without forcing the mechanical tracks to step with Sera's feet.
        var span:=Beats.pair_clock()
        var dt:=span.y-span.x-Beats.PAIR_TRIM
        var elapsed_pair:=Beats.pace_time(d)-span.x
        var lane:=Pursuit.follow_curve(Vector3(_pair_sera[0].x,0.,0.),
            Vector3(PAIR_LANE,0.,0.),Vector3(_pair_sera[1].x,0.,0.),Vector3.ZERO,
            elapsed_pair/dt,dt)
        # Absorb the existing speed difference at the head of the cut.
        # Once alongside, match Crate's speed instead of drifting past.
        var settle:=.56
        var lead:=Pursuit.follow_curve(Vector3(0.,0.,_pair_sera[0].z),Vector3(0.,0.,PAIR_FRONT),
            Vector3(0.,0.,_pair_sera[1].z),Vector3.ZERO,minf(elapsed_pair/settle,1.),settle)
        lane.z=Pursuit.drive(d).z+lead.z
        return lane
    # Hidden while the right-rear tread is in frame. Rejoin before the
    # old right-foot pin of 09B so the entry never inherits a new anchor.
    var exit:=Beats.pace_time(Beats.PAIR_TO)
    var seconds:=Beats.pace_time(PAIR_RETURN)-exit
    return Pursuit.follow_curve(_pair_sera[2],_pair_sera[4],_pair_sera[3],_pair_sera[5],
        (Beats.pace_time(d)-exit)/seconds,seconds)

static func _chase(t:float)->Vector3:
    var d:=S.remap(t,true)
    var e:=turn_clock(d)
    var mark:=run_pos(flee_time(d))
    # Load the fixed right foot before picking up the left; then transfer
    # over the planted toe and keep accelerating on the original lane.
    mark+=Vector3(.103,.0,.028)*S.hold(e,.003,.181,.259,.487)
    mark+=Vector3(.038,.0,-.019)*S.hold(e,.246,.418,.541,.835)
    return mark

static func sprint_pin(elapsed:float,left:bool)->Vector3:
    var since:=elapsed-flee_launch()
    if since<.158:
        return _station(retreat(S.remap(RUN_START)),-PI+.11,left,.287,.206).origin
    var phase:=S.edge(since,.04,.53)
    var width:=.195 if left else -.19
    var mark:=run_pos(elapsed)+Vector3(width,0.,lerpf(.088,.314,phase))
    # Last right-foot placement is the threshold mark, not a new step.
    if not left and elapsed>.854 and elapsed<.887:
        return Vector3(-.228,0.,7.686+LANE)
    mark.y=0.
    return mark

static func _run_boot(d:float,left:bool)->Transform3D:
    var epoch:=flee_time(d)
    var phase:=fposmod(epoch-(0. if left else CYCLE*.5),CYCLE)
    var at:=epoch-phase
    var idx:=FLEE.find_track(NodePath("FlightPath"),Animation.TYPE_POSITION_3D)
    var guide:=FLEE.position_track_interpolate(idx,phase)
    var load:=S.edge(epoch-flee_launch(),-.03,.4)
    var tip:=sprint_pin(at,left).lerp(sprint_pin(at+CYCLE,left),guide.z)
    tip.y=guide.y*load
    var yaw:=-PI+.11*(1.-S.edge(d,60.95,61.45))
    return Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,deg_to_rad(guide.x*load)),tip)

static func _turn_swing(a:Transform3D,b:Transform3D,e:float,release:float,seat:float,arc:Vector3,lift:float,guide:NodePath=^"ReachStride")->Transform3D:
    var u:=clampf(inverse_lerp(release,seat,e),0.,1.)
    # The take moves the free boot. The anchored contacts keep their
    # original time and exact world seat, including the forefoot pivot.
    var position:=TURN_STEPS.find_track(guide,Animation.TYPE_POSITION_3D)
    var rotation:=TURN_STEPS.find_track(guide,Animation.TYPE_ROTATION_3D)
    var k:=TURN_STEPS.position_track_interpolate(position,u)
    var pose:=a.interpolate_with(b,clampf(k.x,0.,1.))
    pose.origin+=arc*maxf(0.,k.z)
    pose.origin.y+=lift*maxf(0.,k.y)
    pose.basis*=Basis(TURN_STEPS.rotation_track_interpolate(rotation,u))
    return pose

static func _turn_left_plant(e:float,origin:Vector3)->Transform3D:
    var pin:=Transform3D(Basis(Vector3.UP,-1.096),origin+Vector3(-.128,0.,-.325))
    # Rotate around a point on the real sole rather than skating its
    # ankle across the deck. D02's flat sole runs from Z=-.332 to +.123.
    var toe:=Vector3(.068,0.,-.090)
    var ground:=pin*toe
    var yield_to_lane:=S.edge(e,.323,.722)
    pin.basis=Basis(Vector3.UP,lerpf(-1.096,-PI+.171,yield_to_lane))
    pin.origin=ground-pin.basis*toe
    return pin

static func _turn_right_plant(e:float,old:Transform3D)->Transform3D:
    # First support makes a smaller forefoot pivot as the left foot
    # catches the turn. Its toe stays put until the weight has transferred.
    var toe:=Vector3(-.028,0.,-.153)
    var turn:=Basis(Vector3.UP,lerpf(-.11,-.728,S.edge(e,.197,.333)))
    return Transform3D(turn,old*toe-turn*toe)

static func _native_plant(elapsed:float,left:bool)->Transform3D:
    return Transform3D(Basis(Vector3.UP,-PI+.11),sprint_pin(elapsed,left))

static func flight_step(d:float,left:bool)->Transform3D:
    var first:=turn_first_contact()
    var e:=turn_clock(d)
    var h:=CYCLE*.5
    var first_epoch:=first_escape_contact()
    var origin:=retreat_destination()
    var old:=_station(origin,0.,left,.237,.12)
    # Protect the short take-off from the old HighKnee transition. Each
    # new transfer arrives at the exact corresponding native world pin.
    if left:
        if e<TURN_LEFT_SEAT:
            return _turn_swing(old,_turn_left_plant(TURN_LEFT_SEAT,origin),e,.054,TURN_LEFT_SEAT,Vector3(-.054,0.,-.026),.075,^"TurnLead")
        var push:=_turn_left_plant(minf(e,.749),origin)
        var l1:=_native_plant(first_epoch+h,true)
        if e<first+h:return _turn_swing(push,l1,e,.749,first+h,Vector3(.075,0.,-.015),.136,^"PushOff")
        var l2:=_native_plant(first_epoch+3.*h,true)
        if e<first+3.*h:return _turn_swing(l1,l2,e,first+h+.129,first+3.*h,Vector3(.035,0.,0.),.151)
        var l3:=_native_plant(first_epoch+5.*h,true)
        if e<first+5.*h:return _turn_swing(l2,l3,e,first+3.*h+.110,first+5.*h,Vector3(.022,0.,0.),.185)
    else:
        var r1:=_native_plant(first_epoch,false)
        if e<.333:return _turn_right_plant(e,old)
        if e<first:return _turn_swing(_turn_right_plant(.333,old),r1,e,.333,first,Vector3(-.108,0.,.241),.105,^"PushOff")
        var r2:=_native_plant(first_epoch+2.*h,false)
        if e<first+2.*h:return _turn_swing(r1,r2,e,first+.207,first+2.*h,Vector3(-.033,0.,0.),.149)
        var r3:=_native_plant(first_epoch+4.*h,false)
        if e<first+4.*h:return _turn_swing(r2,r3,e,first+2.*h+.114,first+4.*h,Vector3(-.022,0.,0.),.178)
        var r4:=_native_plant(first_epoch+6.*h,false)
        if e<first+6.*h:return _turn_swing(r3,r4,e,first+4.*h+.105,first+6.*h,Vector3(-.018,0.,0.),.205)
    return _run_boot(d,left)

# One continuous acceleration: leave the sliding panel under load, then
# kick into the run. Pass the iron at peak speed; brake only in front of R05.
static func _dash(t:float)->float:
    var a:=clampf(t-71.51,0.,.52)
    var b:=clampf(t-72.03,0.,.90)
    var c:=clampf(t-72.93,0.,.84)
    var d:=clampf(t-73.77,0.,.83)
    var e:=clampf(t-74.60,0.,.42)
    var burst:=sin(PI*c/.84)
    var lane:=RUNOUT*clampf((t-72.03)/.52,0.,1.)
    lane+=SPRINT*S.stride(t,72.93,73.68,.19)
    return lane+.465*a*a/.52+.93*b+c*(.93+.88*c/.84)+.10*burst*burst+2.69*(d+e-.5*e*e/.42)

static func jump_phase(t:float)->float:
    return clampf(inverse_lerp(S.JUMP_START,S.JUMP_END,t),0.,1.)

static func jump_height(t:float)->float:
    var u:=jump_phase(t)
    return .57*4.*u*(1.-u)*S.edge(u,0.,.078)

# Container approach is a single path in screen seconds. Each foot has
# its own fixed world-space land and release dates; the pelvis does not
# retime the boots by normalized gait distance.
const ENTRY_L := [[61.29,61.40,3.475],[61.67,61.80,5.382],[62.01,62.115,7.01],
    [62.425,62.565,8.754],[62.942,63.00,9.874]]
const ENTRY_R := [[61.13,61.30,2.834],[61.49,61.615,4.480],[61.84,61.96,6.188],
    [62.17,62.27,7.686],[62.645,63.00,9.035]]
const ENTRY_BODY := [[61.29,3.12,4.96],[61.78,5.499,4.845],[62.22,7.62,4.367],[62.51,8.725,3.14],
    [62.73,9.18,1.75],[62.96,9.37,0.]]

const COVER:Animation=preload("res://opening/cinema/clips/D02_Cover.tres")
static func turn_mark(d:float,left:bool)->Transform3D:
    var path:=NodePath("Stage_L") if left else NodePath("Stage_R")
    var pos:=COVER.find_track(path,Animation.TYPE_POSITION_3D)
    var rot:=COVER.find_track(path,Animation.TYPE_ROTATION_3D)
    var e:=clampf(d-61.29,0.,8.75)
    var at:=COVER.position_track_interpolate(pos,e)
    at.y=maxf(0.,at.y)
    return Transform3D(Basis(COVER.rotation_track_interpolate(rot,e)),HIDE+at)

# The in-place pivot is a continuous take with the lean at the sill.
# PortalStage keys are offsets from HIDE; the boot pins stay in stage space.
static func threshold_pose(d:float)->Transform3D:
    var track:=NodePath("PortalStage")
    var e:=clampf(d-61.29,0.,8.75)
    var rot:=COVER.find_track(track,Animation.TYPE_ROTATION_3D)
    var pos:=COVER.find_track(track,Animation.TYPE_POSITION_3D)
    var delta:=COVER.position_track_interpolate(pos,e)
    return Transform3D(Basis(COVER.rotation_track_interpolate(rot,e)),HIDE+delta)

static func entry_time(t:float)->bool:
    var d:=S.remap(t,true)
    return d>=50.638 and d<70.04

static func entry_path(d:float)->Vector3:
    var z:float=ENTRY_BODY[0][1]
    for i in range(1,ENTRY_BODY.size()):
        var a:Array=ENTRY_BODY[i-1]
        var b:Array=ENTRY_BODY[i]
        if d>b[0]:
            z=b[1]
            continue
        var dt:float=b[0]-a[0]
        var u:=clampf((d-a[0])/dt,0.,1.)
        var u2:=u*u
        z=(2.*u2*u-3.*u2+1.)*a[1]+(u2*u-2.*u2+u)*dt*a[2]+(-2.*u2*u+3.*u2)*b[1]+(u2*u-u2)*dt*b[2]
        break
    var hop:=S.hold(d,62.259,62.331,62.348,62.428)
    return Vector3(lerpf(-.104,HIDE.x,S.edge(d,61.30,62.36)),.016*hop,z+LANE)

static func entry_stride(d:float)->float:
    # Upper-body counter swing follows footsteps at .288 s spacing, then
    # rides the final longer threshold transfer rather than restarting.
    return sin(TAU*(d-61.29)/CYCLE)*S.hold(d,61.28,61.43,62.16,62.37)

static func entry_foot(d:float,left:bool,wait:Transform3D)->Transform3D:
    if d<62.135:return flight_step(d,left)
    if d>62.99:return threshold_step(d,left,wait)
    var e:=d-EGRESS
    var path:=NodePath("BridgeL" if left else "BridgeR")
    var p:=COVER.position_track_interpolate(COVER.find_track(path,Animation.TYPE_POSITION_3D),e)
    var rx:=Vector3(.176 if left else -.228,p.y,p.x+LANE)
    var near_anchor:=Transform3D(Basis(Vector3.UP,-PI+.06)*Basis(Vector3.RIGHT,deg_to_rad(-p.z)),rx)
    var land:=threshold_step(63.,left,wait)
    var u:=S.edge(e,1.259 if left else 1.115,1.65 if left else 1.34)
    near_anchor.origin.x=lerpf(rx.x,land.origin.x,u)
    near_anchor.basis=near_anchor.basis.slerp(land.basis,u)
    if d>62.941:return land
    return flight_step(d,left).interpolate_with(near_anchor,S.edge(e,.845,.932))

static func threshold_step(d:float,left:bool,wait:Transform3D)->Transform3D:
    var row:Array=ENTRY_L if left else ENTRY_R
    var base:=Basis(Vector3.UP,PI+(.033 if left else -.03))
    var x:=.206 if left else -.228
    var final:=turn_mark(61.29,left)
    if left:final=Transform3D(Basis(Vector3.UP,deg_to_rad(-163.)),HIDE+Vector3(.342,0.,.504))
    var a:=Transform3D(base,Vector3(x,0.,row[0][2]+LANE))
    for i in range(1,row.size()):
        var p:Array=row[i-1]
        var q:Array=row[i]
        var last:=i==row.size()-1
        var b:=final if last else Transform3D(base,Vector3(x,0.,q[2]+LANE))
        if d<=p[1]:return a
        if d<q[0]:
            var u:=clampf((d-p[1])/(q[0]-p[1]),0.,1.)
            var step:=a.interpolate_with(b,S.edge(u,0.,1.))
            var lift:=.164 if (i==3 and left) else (.221 if last and not left else (.225 if last else .210))
            step.origin.y+=lift*pow(sin(PI*u),1.42)
            step.basis=step.basis*Basis(Vector3.RIGHT,-.58*sin(TAU*u)*sin(PI*u))
            return step
        a=b
    return a

static func _air_segment(a:Vector3,b:Vector3,va:Vector3,vb:Vector3,u:float,dt:float)->Vector3:
    var u2:=u*u
    return (2.*u2*u-3.*u2+1.)*a+(u2*u-2.*u2+u)*dt*va+(-2.*u2*u+3.*u2)*b+(u2*u-u2)*dt*vb

# Freeze each boot in world space from touchdown until release. These
# eight short backward steps use the existing sound editorial markers.
# The pelvis passes each support foot; it does not follow the boot out.
# [release, touchdown in display seconds, L first flag, z from start, lift]
const RETREAT_FEET:=[[47.095,47.35,false,.465,.073],[47.372,47.59,true,.718,.081],
    [47.636,47.97,false,1.080,.087],[48.035,48.31,true,1.362,.075],
    [48.441,48.824,false,1.837,.073],[48.918,49.294,true,2.087,.069],
    [49.39,49.707,false,2.652,.077],[49.822,50.12,true,2.298,.063]]

static func retreat_destination()->Vector3:
    # Identical to R313.1's launch point at remap(RUN_START).
    var length:=2.307+.306*S.stride(S.remap(RUN_START),51.94,52.74,.224)
    return Vector3(-1.278,0.,-11.+length)

static func retreat_weight(d:float)->Vector3:
    var wave:=Vector3.ZERO
    for i:int in RETREAT_FEET.size():
        var r:Array=RETREAT_FEET[i]
        var side:=1. if bool(r[2]) else -1.
        # Sink onto the supporting side before the free foot leaves,
        # then cushion the next toe-to-flat transfer.
        wave.x+=side*S.hold(d,r[0]-.04,r[0]+.055,r[1]-.058,r[1]+.102)
        wave.y+=S.hold(d,r[1]-.032,r[1]+.022,r[1]+.05,r[1]+.115)
    wave.z=S.hold(d,47.022,47.255,50.125,50.57)
    return wave

static func retreat(t:float)->Vector3:
    var d:=S.remap(t,true)
    var start:=Vector3(-1.45,0.,-11.)
    var finish:=retreat_destination()
    # The support-to-support curve has no deliberate freeze in midstep.
    # Brake before the last foot collects, not at every editorial cue.
    var mark:=start.lerp(finish,S.stride(d,47.066,50.301,.332))
    mark.x-=.081*S.hold(d,47.74,49.104,49.664,50.31)
    mark.x+=.031*retreat_weight(d).x
    return mark

static func backstep(t:float,left:bool)->Transform3D:
    var d:=S.remap(t,true)
    var stop:=_station(Vector3(-1.45,0.,-11.),0.,left)
    for i:int in RETREAT_FEET.size():
        var r:Array=RETREAT_FEET[i]
        if bool(r[2])!=left:continue
        if d<=r[0]:return stop
        var at:=retreat(S.remap(float(r[1])))
        at.x-=.031*retreat_weight(float(r[1])).x
        if i==6 or i==7:at=retreat_destination()
        var dest:=_station(at,0.,left,.237,.12)
        if i<6:dest.origin.z=-11.+float(r[3])
        if d<r[1]:
            var u:=inverse_lerp(float(r[0]),float(r[1]),d)
            var boot:=_transfer(stop,dest,u,float(r[4]))
            # A low swing with toe first, pressing flat as it receives
            # load. Orient the boot around its real ankle, not the hip.
            boot.basis*=Basis(Vector3.RIGHT,.082*sin(TAU*u)*sin(PI*u))
            return boot
        stop=dest
    return stop

static func player(t: float) -> Vector3:
    if Beats.among_scraps(t):return Beats.NOTICE
    if t>=31.55 and t<Beats.WALK_IN:
        return Vector3(-1.392,.0,-10.752)+Vector3(.092,.0,-.028)*S.edge(t,34.316,Beats.WALK_IN)
    if t>=71.087456 and t<72.141334:return OUTRUN.position_track_interpolate(0,t-71.087456)
    if t>=74.293922 and t<77.21667:
        return FLIGHT.position_track_interpolate(0,t-74.293922)+STRIDE.offset(t)
    if t>=Beats.WALK_IN and t<35.:return spent_sample(NodePath("."),t).origin
    if t < 8: return _travel(t,.3,5.1, Vector3(0,0,5.9),Vector3(0,0,3))
    if t < 14.55: return _travel(t,8.62,10.48,Vector3(0,0,3),Vector3(-2.08,0,2.25))
    if 26.385<=t and t<28.:return Vector3(-1.665,0.,-10.974)
    if 20.85<=t and t<28.:return Vector3(-1.5,0.,-10.97)
    if t < 25:
        # Skirt the audience side of the workbench; anchor each stride on this arc.
        var progress:=S.stride(t,14.7,17.36,.36)
        return Vector3(-2.08,0,2.25).lerp(Vector3(-1,0,2.422)+FOUND,progress)+Vector3.BACK*.966*sin(PI*progress)
    if t < 28: return _travel(t,25,27.83,Vector3(-1.5,0,-8.25),Vector3(-1.5,0,-10.97))
    if t < 35: return Vector3(-1.5,0,-10.97)+Vector3(.2,0,.19)*S.edge(t,30.6,32.1)
    if t < S.remap(ESCAPE_CUE):return retreat(t)
    if t < 63.95:return _chase(t)
    if S.remap(t,true)<62.97:return entry_path(S.remap(t,true))
    if S.remap(t,true)<70.04:return threshold_pose(S.remap(t,true)).origin
    if t < 71.51: return _travel(t,70.55,71.51,HIDE,PUSH)
    if t>=72.03 and t<S.JUMP_START:
        return RETURN.position_track_interpolate(0,t-72.03)+STRIDE.offset(t)
    if t < 75.02:
        var p:=PUSH
        p.z-=_dash(t)
        if t>=74.33:
            var u:=inverse_lerp(74.33,75.02,t)
            var za:=Vector3(0.,0.,PUSH.z-_dash(74.33))
            p.z=_air_segment(za,Vector3(0.,0.,LOAD.z),Vector3(0.,0.,-2.69),Vector3.ZERO,u,.69).z
        p.x=lerpf(PUSH.x,BREAK.x,S.edge(t,71.51,72.55))
        p.x=lerpf(p.x,.119,S.edge(t,72.73,73.79))
        p.x=lerpf(p.x,LOAD.x,S.edge(t,74.15,75.02))
        return p
    if t < S.JUMP_START:return LOAD.lerp(TAKEOFF,S.stride(t,75.81,S.JUMP_START,.12))
    if t < S.JUMP_END:
        var track:=RESCUE_CLIP.find_track(NodePath("."),Animation.TYPE_POSITION_3D)
        return RESCUE_CLIP.position_track_interpolate(track,t-RESCUE_START)
    if hurry_at(t):return hurry_mark(t,NodePath(".")).origin
    if t < 78.63:return _travel(t,77.53,78.63,BRACE,PEEK)
    if t < 80.69:return PEEK
    if t < S.END:return PEEK.lerp(IDLE,S.stride(t,80.69,82.70,.21))
    return S.REUNION if t>=93.50 else IDLE

static func heading(t: float) -> float:
    if t>=Beats.WALK_IN and t<35.:return spent_sample(NodePath("."),t).basis.get_euler().y
    if Beats.among_scraps(t):return Beats.NOTICE_YAW
    if 20.85<=t and t<28.38:return -.81
    if t < 25:
        return 1.13*S.hold(t,8.33,8.94,10.1,10.8)-2.07*S.hold(t,14.18,14.91,15.40,17.30)
    if t < 35: return -.81*S.edge(t,27.05,28.38)-.79*S.edge(t,30.66,31.98)
    if t < S.remap(ESCAPE_CUE): return (PI-.049)*(1.-S.edge(t,42.581,43.946))
    if t < 65.5:
        var d:=S.remap(t,true)
        if d<61.29:return run_heading(d)
        return -(PI-.11)-.299*S.edge(t,64.76,65.46)
    if t < 70.55:
        var display := S.remap(t,true)
        return threshold_pose(display).basis.get_euler().y if display<70.04 else -.05
    if hurry_at(t):return hurry_mark(t,NodePath(".")).basis.get_euler().y
    if t>=77.53 and t<S.END:
        return lerpf(-.55,PEEK_YAW,S.edge(t,77.53,78.52))*(1.-S.edge(t,80.71,81.54))
    if t < 79.37:
        return -.05*(1.-S.edge(t,71.,71.84))-.078*S.hold(t,72.46,73.05,73.35,73.79)-.19*S.hold(t,74.58,75.02,77.53,78.37)-.36*S.hold(t,75.64,76.18,77.53,78.37)
    if t < 89:return 0.
    return -2.8*S.edge(t,89.11,90.01)+1.11*S.edge(t,92.88,93.69)

# in, out, travelled metres, complete cycles, boot lift, native bank mix.
# A fixed-speed V107 sprint produced 70 cm foot lifts at a limp. Distances
# still drive its torso and weight transfer, but support feet now lock in world
# space. The same rows drive contact sounds in the sound editor.
const PATHS := [
    [.3,5.1,2.9,3,.112,.27], [8.62,10.48,2.23,2,.177,.57],
    [14.7,17.36,3.78,4,.114,.38],
    [70.55,71.51,1.295,1,.165,.58], [71.51,72.55,.7254+RUNOUT,8,.323,.82,.285],
    [72.55,75.02,4.6714+SPRINT,4,.374,.92,.28], [75.81,S.JUMP_START,.1952,1,.060,.46]
]
# Start and finish each move *inside* double support, including the
# trailing boot. The sound editor uses the same landing phase.
const SUPPORT := .515
const LEFT_START := .013

static func span(t:float)->Array:
    # The cut can remap to 63.94999999999 on a direct seek.
    if absf(t-63.95)<1e-8:t=63.95
    for row in PATHS:
        if t >= row[0] and t < row[1]:return row
    return []

static func pairing(t: float) -> Vector2:
    var row:=span(t)
    if row.is_empty():return Vector2.ZERO
    var a:float=row[0]
    var b:float=row[1]
    if a==71.51 or a==72.55:
        return Vector2(_dash(t)-(.7254+RUNOUT if a==72.55 else 0.),S.hold(t,71.51,71.98,74.68,75.02))
    if a==54.:return Vector2(float(row[2])*S.stride(t,a,b,.15),S.hold(t,a,a+.24,b-.34,b))
    if row.size()>6:return Vector2(float(row[2])*S.stride(t,a,b,.24),S.hold(t,a,a+.21,b-.26,b))
    return Vector2(float(row[2])*S.stride(t,a,b,.36), S.hold(t,a,a+.29,b-.34,b))

# Analytic inverse of S.stride, so a support pin is identical when playing
# forwards, backwards, at low frame rates or from a direct timecode.
static func at_distance(row:Array,metres:float,ramp:float=.36)->float:
    var a:float=row[0]
    var b:float=row[1]
    if a==71.51 or a==72.55:
        var target:=metres+(.7254+RUNOUT if a==72.55 else 0.)
        var lo:=a
        var hi:=b
        for _i in 18:
            var mid:=(lo+hi)*.5
            if _dash(mid)<target:lo=mid
            else:hi=mid
        return (lo+hi)*.5
    if a==54.:ramp=.15
    if row.size()>6:ramp=.24
    var x:=clampf(metres/float(row[2]),0.,1.)*(b-a-ramp)
    if x<.5*ramp:return a+sqrt(2.*x*ramp)
    if x>b-a-1.5*ramp:return b-sqrt(maxf(0.,2.*(b-a-ramp-x)*ramp))
    return a+x+.5*ramp

# Rigid, horizontal boot frames (ankle marker + heading). Support yaw is
# sampled ONCE at the planting point, never from the moving shin. The same
# station either side of a run keeps its first/last foot planted at rest.
static func _station(at:Vector3,yaw:float,left:bool,lead:=.16,trail:=.21)->Transform3D:
    var facing:=Basis(Vector3.UP,yaw)
    var offset:=Vector3(-.228,0.,-lead) if left else Vector3(.228,0.,trail)
    return Transform3D(facing*Basis(Vector3.UP,.045 if left else -.11),at+facing*offset)

static func _stance(t:float,left:bool,route:RefCounted,wait:Transform3D)->Transform3D:
    if t<8.:return _station(player(t),0.,left)
    if t<10.:return _station(player(8.62),1.03,left)
    if t<14.:
        var pin:=player(10.48)+Vector3(-.216 if left else .216,0.,.168 if left else .168)
        return Transform3D(Basis(Vector3.UP,.04 if left else -.06),pin)
    if t<17.:return _station(player(14.7),-1.84,left)
    if t>=22.94 and t<25.:return _station(player(t),0.,left,.066,.247)
    if t<25.:return _station(player(t),-.42 if t<17.52 and not left else 0.,left)
    if t<27.:return _station(player(25.),0.,left,.292)
    if t<30.6:return _station(player(28.38),0. if not left and t<27.9 else -.81,left)
    if t<35.:return _station(player(32.1),-1.6,left)
    if t<42.:return _station(player(35.),PI-.049,left,.314,-.121)
    if t<51.6:return _station(player(45.),0.,left)
    if t<53.:return _station(player(52.67),0.,left)
    if t<60.:return _station(player(54.),heading(54.),left,.308,.21)
    if t==63.95:return _station(_chase(t),heading(t),left,.118,.137)
    if t<65.:return _station(Vector3(.03,0.,4.91),-(PI-.11)-.299*S.edge(64.47,63.97,64.57),left,.352,.228)
    if t<66.:return _station(HIDE,heading(65.5),left,-.232,.342)
    if t<70.40:return _station(HIDE,-.24,left,.264,.248)
    if t<71.:return _station(HIDE,-.05,left,.326,.209)
    if t<72.:return _station(PUSH,0.,left,.243,.214)
    if t<74.:return _station(BREAK,0.,left,.112,.244)
    if t<S.JUMP_START:return _station(LOAD,-.19,left,.22,.267)
    if is_equal_approx(t,S.JUMP_START):
        var boot:=_station(TAKEOFF,heading(t),left,.22,.19)
        if not left:boot.origin.x+=.083
        return boot
    if t<77.65:return _station(BRACE,-.52,left,.234,.243)
    if t<82.:return _station(BRACE,0.,left,.16,.327)
    if t<89.5:return wait
    if t>=93.38:return _station(S.REUNION,-1.69,left,.16,.268)
    var start:Transform3D=route.transform_at(89.69) if route else Transform3D(Basis(Vector3.UP,heading(89.69)),IDLE)
    return _station(start.origin,start.basis.get_euler().y,left,.265,.21)

static func _pin(row:Array,m:float,left:bool,route:RefCounted,wait:Transform3D)->Transform3D:
    var length:float=row[2]
    var period:=length/float(row[3])
    if m<.3*period:return _stance(row[0],left,route,wait)
    if m>length-.3*period:return _stance(row[1],left,route,wait)
    var time:=at_distance(row,m)
    var frame:=Transform3D(Basis(Vector3.UP,heading(time)),player(time))
    if row[0]==54.:frame=Transform3D(Basis(Vector3.UP,-(PI-.11)-.299*S.edge(time,63.97,64.57)),_chase(time))
    var lateral:=-.193 if left else .193
    if row.size()>6:lateral*=1.26 if row[0]>=72.55 and row[0]<75.02 else (1.15 if row[0]==71.51 else .82)
    var pin:=frame*Vector3(lateral,0.,.012)
    # Keep the loaded rear boot behind the pelvis during the moving scoop.
    # This offset is keyed once at placement, not added per pose.
    if float(row[0])==72.55 and not left and pin.z>4.98 and pin.z<5.10:pin.z+=.345
    return Transform3D(frame.basis*Basis(Vector3.UP,.045 if left else -.06),pin)

static func _transfer(a:Transform3D,b:Transform3D,u:float,lift:float)->Transform3D:
    if u<=0.:return a
    if u>=1.:return b
    # Unweight before advancing and settle only after the horizontal move.
    var frame:=a.interpolate_with(b,smoothstep(0.,1.,u))
    frame.origin.y=lift*pow(maxf(0.,sin(PI*u)),1.23)
    return frame

# Half a cycle separates feet. Short loaded windows leave a real flight
# between supports. Both ends of each dash still match the waiting stance.
static func _bound(row:Array,m:float,left:bool,wait:Transform3D)->Transform3D:
    var cycles:=float(row[3])
    var period:=float(row[2])/cycles
    var half:=float(row[6])*.5
    var ph:=m/period
    var lead:=0. if left else .5
    var c:=floorf(ph+lead+half)-lead
    var a:=maxf(0.,c+half)
    var b:=minf(cycles,c+1.-half)
    var from:=_pin(row,c*period,left,null,wait)
    if ph<=a or a>=b:return from
    var to:=_pin(row,(c+1.)*period,left,null,wait)
    var u:=clampf((ph-a)/(b-a),0.,1.)
    var frame:=from.interpolate_with(to,smoothstep(.065,.92,u))
    var lift:=float(row[4])*(.76 if c<0. or c+1.>cycles else 1.)
    frame.origin.y=lift*pow(maxf(0.,sin(PI*u)),1.16)*(1.+.155*sin(TAU*u))
    if float(row[0])==71.51:
        # Bring the heel underneath the hip before the foot passes.
        frame.origin.z+=.114*sin(TAU*u)*sin(PI*u)
        frame.basis*=Basis(Vector3.RIGHT,-.38*S.hold(u,.03,.25,.51,.91))
    return frame

static func foot_frame(row:Array,metres:float,left:bool,route:RefCounted,wait:Transform3D)->Transform3D:
    if row.size()>6:return _bound(row,metres,left,wait)
    var period:=float(row[2])/float(row[3])
    var offset:=LEFT_START+(0. if left else .5)
    var phase:=metres/period+offset
    var anchor:=(floorf(phase)+.5*SUPPORT-offset)*period
    var p:=_pin(row,anchor,left,route,wait)
    var u:=(fposmod(phase,1.)-SUPPORT)/(1.-SUPPORT)
    if u<=0.:return p
    return _transfer(p,_pin(row,anchor+period,left,route,wait),u,float(row[4]))

# Minor weight shifts do not move the feet along with the pelvis. Larger
# changes of stance are authored as alternating transfers between fixed frames.
static func _shift(t:float,a:float,b:float,first:bool,p:Transform3D,q:Transform3D,lift:=.064)->Transform3D:
    var u:=clampf(inverse_lerp(a,b,t)*2.-(0. if first else 1.),0.,1.)
    return _transfer(p,q,u,lift)

static func rest_frame(t:float,left:bool,route:RefCounted,wait:Transform3D)->Transform3D:
    if Beats.among_scraps(t):return _station(Beats.NOTICE,Beats.NOTICE_YAW,left,-.109,.058)
    if t<.3:return _stance(.3,left,route,wait)
    if t<8.62:return _shift(t,7.98,8.62,left,_stance(5.1,left,route,wait),_stance(8.62,left,route,wait))
    if t<10.92:return _transfer(_stance(10.48,left,route,wait),_stance(10.92,left,route,wait),(t-10.48)/.44,0. if left else .059)
    if t<14.7:return _shift(t,14.20,14.7,not left,_stance(10.92,left,route,wait),_stance(14.7,left,route,wait))
    if 26.385<=t and t<28.:return _station(player(t),-.81,left)
    if 20.85<=t and t<28.28:return _stance(28.28,left,route,wait)
    if t<21.2:return _stance(17.36,left,route,wait)
    if t<25.:return _shift(t,21.2,22.56,left,_stance(18.24,left,route,wait),_stance(22.94,left,route,wait))
    if t<28.28:return _transfer(_stance(27.83,left,route,wait),_stance(28.28,left,route,wait),(t-27.83)/.45,0. if left else .059)
    if 31.55<=t and t<Beats.WALK_IN:return _station(Vector3(-1.30,.0,-10.78),-1.60,left,-.136,.216)
    if t>=Beats.WALK_IN and t<35.:return departure_foot(t,left)
    if t<35.:return _shift(t,30.63,32.04,not left,_stance(28.28,left,route,wait),_stance(32.1,left,route,wait))
    if t<S.remap(47.095):
        var wake:=_stance(35.,left,route,wait)
        var pivot:=_station(player(35.),1.608,left,.134,.153)
        if t<43.266:return _shift(t,42.62,43.266,left,wake,pivot,.089)
        return _shift(t,43.266,43.946,not left,pivot,_stance(45.,left,route,wait),.102)
    if t<53.24:return backstep(t,left)
    if t<54.:
        var recoil:=backstep(t,left)
        var pivot:=_station(player(53.58),-1.29,left,.092,.150)
        pivot.origin.z+=-.16 if left else .052
        pivot.origin.x+=.072 if left else -.065
        if t<53.57:return _shift(t,53.24,53.57,left,recoil,pivot,.142)
        return _shift(t,53.57,54.,not left,pivot,_stance(54.,left,route,wait),.092)
    if t<70.55:
        # Keep both feet down during the held breath. Step round after
        # the head has already turned; the lead boot carries the change.
        var d:=S.remap(t,true)
        var mid:=_station(HIDE,lerpf(heading(65.5),-.24,.5),left,.22,.286)
        if d<64.95:return _shift(d,64.52,64.95,left,_stance(65.5,left,route,wait),mid,.092)
        if d<65.41:return _shift(d,64.95,65.41,left,mid,_stance(67.78,left,route,wait),.089)
        return _shift(d,69.71,70.04,left,_stance(67.78,left,route,wait),_stance(70.55,left,route,wait))
    if t<75.81:return _stance(75.02,left,route,wait)
    if t < S.JUMP_END:
        var u:=jump_phase(t)
        var lead:=sin(PI*u)
        var liftoff:=_stance(S.JUMP_START,left,route,wait)
        var land:=_stance(S.JUMP_END,left,route,wait)
        var origin:=liftoff.interpolate_with(land,S.edge(u,0.,1.))
        var relative:=(liftoff.origin-TAKEOFF).lerp(land.origin-BRACE,S.edge(u,0.,1.))
        origin.origin=player(t)+relative
        origin.origin.y+=(.135 if left else .052)*lead*lead
        origin.origin.z+=(.155 if not left else -.095)*lead*lead
        if left:
            var free:=S.hold(t,76.41,76.58,76.73,76.90)
            origin.origin+=Vector3(-.058,-.047,.014)*free
        origin.origin.y+=.024*S.hold(t,76.12,76.136,76.17,76.225)
        # Both toes follow the jump heading. Push off slightly toe-down;
        # lead toe lifts in flight, trailing foot hangs lightly down.
        # Both recover to the ground plane before contact.
        var launch_toe:=-.21*S.hold(u,0.,.09,.16,.39)
        var air_toe:=(.16 if left else -.22)*S.hold(u,.12,.37,.58,.94)
        origin.basis=origin.basis.slerp(Basis(Vector3.UP,heading(t)),lead*lead)*Basis(Vector3.RIGHT,launch_toe+air_toe)
        return origin
    if hurry_at(t):return hurry_mark(t,NodePath("Touch_L") if left else NodePath("Touch_R"))
    if t < 82.84:
        var a:=_stance(S.JUMP_END,left,route,wait)
        var b:=_station(BRACE.lerp(PEEK,.50),-.98,left,.134,.118)
        var c:=_station(PEEK,PEEK_YAW,left,.018,.115)
        if t<78.04:return _shift(t,77.53,78.04,not left,a,b,.070)
        if t<78.62:return _shift(t,78.04,78.62,not left,b,c,.074)
        if t<80.62:return c
        # A short heel pivot frees the turn before the swing foot leaves.
        if not left:
            var heel:=Vector3(0.,0.,.123)
            var fixed:=c*heel
            c.basis=c.basis.slerp(Basis(Vector3.UP,-.655),S.edge(t,80.67,81.05))
            c.origin=fixed-c.basis*heel
        # Five alternating steps. The old paired stations asked one ankle
        # to stay 0.8 m behind the hip; its reach clamp folded the pelvis.
        if left:
            var l1:=Transform3D(Basis(Vector3.UP,-.37),Vector3(-.218,0.,1.42))
            var l2:=Transform3D(Basis(Vector3.UP,.035),Vector3(-.24,0.,.63))
            if t<81.01:return _transfer(c,l1,(t-80.62)/.39,.083)
            if t<81.815:return _transfer(l1,l2,(t-81.39)/.425,.088)
            return _transfer(l2,wait,(t-82.23)/.435,.079)
        var r1:=Transform3D(Basis(Vector3.UP,-.285),Vector3(.30,0.,1.10))
        if t<81.39:return _transfer(c,r1,(t-81.01)/.38,.081)
        return _transfer(r1,wait,(t-81.815)/.415,.080)
    if t<=89.05:return route.actor*wait if route else wait
    if t>=93.38:return _stance(t,left,route,wait)
    # Only the pre-cut turn uses these soles. After 13R the authored
    # contact tracks in ReunionRun own the actor, not this walk sampler.
    var first:Transform3D=route.actor*wait if route else wait
    first.origin.y=0.
    var last:=_stance(89.69,left,route,wait)
    var initial_yaw:float=route.actor.basis.get_euler().y if route else 0.
    var final_yaw:float=route.transform_at(89.69).basis.get_euler().y if route else heading(89.69)
    var turn:=angle_difference(initial_yaw,final_yaw)
    var lead:bool=left==(turn>0.)
    if absf(turn)<1.38:return _shift(t,89.05,89.63,lead,first,last,.09)
    var origin:Vector3=route.actor.origin if route else IDLE
    origin.y=0.
    var middle:=_station(origin,initial_yaw+.43*turn,left,.12,.135)
    if t<89.37:return _shift(t,89.05,89.37,lead,first,middle,.078)
    return _shift(t,89.37,89.63,lead,middle,last,.078)

# Prepare for the long thresholds gradually. These are timed loading beats,
# not per-frame offsets added to a free foot when it runs out of reach.
static func preload_step(t:float)->float:
    var crouch:=0. # D02 remains upright; no reply / assent beat.
    crouch+=.012*S.hold(t,53.81,54.22,63.91,64.22)
    crouch+=.035*S.hold(t,64.08,64.37,64.65,64.87)
    crouch+=.085*S.hold(t,64.69,64.93,65.06,65.31)
    crouch+=.036*S.hold(t,70.78,71.09,71.24,71.43)
    crouch+=.037*S.hold(t,89.07,89.32,89.73,90.03)
    return crouch

static func crate(t: float) -> Vector3:
    if Beats.among_scraps(t):return Beats.GATHER
    if t>=Beats.WALK_IN and t<35.:return spent_sample(NodePath("CrateRoot"),t).origin
    if S.BACK_CASE_CUT<=t and t<23.04:return Beats.r2_drop(t)
    if 23.04<=t and t<24.077:return Beats.HEAP_ACTOR
    if 24.077<=t and t<28.:return Beats.prop(NodePath("R2Path"),t)
    if t < 25:
        return FOUND+Vector3(-.895,0,.748)+Vector3(.057,0,.342)*S.edge(t,16.46,17.24)
    if t < 28: return _travel(t,25,27.83,Vector3(.28,0,-8.06),Vector3(.10,0,-11.19))
    if 31.14<=t and t<35.:return Vector3(-.39,0.,-11.041).lerp(Beats.back_root(),Beats.prop(NodePath("TurnBack"),t).x)
    if t < 35: return Vector3(.10,0,-11.19) + Vector3(-.712,0,.082)*S.hold(t,27.82,28.92,30.37,31.88) + Vector3(-.34,0,.32)*S.edge(t,30.50,31.88)
    if t < S.remap(RUN_START):return Pursuit.before_dash(S.remap(t,true))
    if t < Pursuit.HIT:return escape_crate(S.remap(t,true))
    if t < S.remap(Pursuit.PICKUP_CUE):return Pursuit.creep(t)
    return HOME

static func crate_origin_before_escape()->Vector3:
    return Pursuit.drive_origin()

static func escape_crate(d:float)->Vector3:
    return Pursuit.drive(d)

static func crate_heading(t: float) -> float:
    if Beats.among_scraps(t):return lerpf(1.57079633,TAU-1.360,Beats.signal_key(3,t).z)
    if t>=Beats.WALK_IN and t<35.:return spent_sample(NodePath("CrateRoot"),t).basis.get_euler().y
    if S.BACK_CASE_CUT<=t and t<23.04:return Beats.case_body_basis().get_euler().y
    if 23.04<=t and t<24.077:return Beats.HEAP_YAW
    if 24.29<=t and t<24.453:return 2.335
    if 24.453<=t and t<24.48:return Beats.tilt(NodePath("R2Yaw"),t).get_euler().y
    if 23.43<=t and t<24.48:
        var q:=Beats.tilt(NodePath("R2Yaw"),t).get_euler().y
        return lerp_angle(q,2.111+.224*S.edge(t,23.83,24.29),S.hold(t,23.22,23.447,24.337,24.48))
    if 20.85<=t and t<28.:return Beats.tilt(NodePath("R2Yaw"),t).get_euler().y
    if t < 25: return PI-.06-.25*S.hold(t,16.5,17.15,17.55,18.2)
    if 31.14<=t and t<35.:return lerpf(1.70,Beats.BACK_ROT,Beats.prop(NodePath("TurnBack"),t).y)
    if t < 35: return 1.84*S.edge(t,27.,28.33)-.51*S.edge(t,30.8,31.88)
    if t<S.remap(50.770):return Pursuit.seen_heading(S.remap(t,true))
    if t<68.41:return Pursuit.skid_heading(t)
    return PI + .22*S.hold(t,61.82,62.95,94.76,96.24) - 1.51*S.edge(t,94.82,96.42)

const BUCKLE:Animation=preload("res://opening/cinema/clips/D02_Buckle.tres")
static func buckle(t:float,id:String="Load")->Vector3:
    return BUCKLE.position_track_interpolate(BUCKLE.find_track(NodePath(id),Animation.TYPE_POSITION_3D),clampf(t-57.2,0.,2.2))

const COLLAPSE:=52.693
const FOLD:=4.244
static func buckle_time(t:float)->float:
    return 57.2+(t-COLLAPSE)*FOLD
const ROOF_RUN_IN:=50.63
const ROOF_CUT:=Beats.PAIR_FROM
const ROOF_RUN_FAR:=-19.
const ROOF_RUN_NEAR:=-10.1802
const ROOF_FORCE_Z:=-14.48
const ROOF_FORCE_SPEED:=1.08

static func roof_age(t:float)->float:
    if t<52.45:return -7.
    return (salvage(t).z-ROOF_FORCE_Z)*ROOF_FORCE_SPEED+.055

static func roof_z(age:float)->float:
    return ROOF_FORCE_Z+(age-.055)/ROOF_FORCE_SPEED

static func salvage(t: float) -> Vector3:
    if t < 16.5: return Vector3(9.-37.8*S.stride(t,8.12,16.5,.36),0.,-7.)
    if t < 52.45: return _travel(t,41.22,52.45,Vector3(0,0,-27),Vector3(0,0,ROOF_RUN_FAR))
    var projected:=Beats.pace_time(S.remap(t,true))
    var start:=Beats.pace_time(ROOF_RUN_IN)
    var cut:=Beats.pace_time(ROOF_CUT)
    if projected<=cut:
        # Measured in projected seconds, not in the compressed key clock.
        # No ease, stop, camera zoom or artificial last-frame lunge.
        return Vector3(0.,0.,lerpf(ROOF_RUN_FAR,ROOF_RUN_NEAR,clampf(inverse_lerp(start,cut,projected),0.,1.)))
    var front_room:float=S.MACHINE.z-ROOF_RUN_NEAR
    var reach:float=(ROOF_RUN_NEAR-ROOF_RUN_FAR)/(cut-start)
    return Vector3(0.,0.,ROOF_RUN_NEAR+front_room*(1.-exp(-(projected-cut)*reach/front_room)))

static func camera(t: float, after: bool, combat_camera: Dictionary, offsets: Dictionary) -> Dictionary:
    var i := S.shot_index(t,after)
    var key := S.SHOTS[i] as Array
    var end_t := float(S.SHOTS[i+1][0]) if i+1 < S.SHOTS.size() else S.OUT
    var u := S.edge(t,key[0],end_t)
    if key[1] == 8: u = (t-float(key[0]))/(end_t-float(key[0]))
    # The small ring is already moving before the mechanical hand retracts.
    if key[2] == "03B":u=0.
    if key[2] == "03C":u=S.edge(t,19.71,20.76)
    if key[2] == "06B":
        # Rise over the lintel and end the move on the optic. Never dolly
        # backwards across the same vista to introduce the scan again.
        var linear:=clampf((t-44.55)/3.03,0.,1.)
        u=lerpf(linear,S.edge(t,44.55,47.58),.53)
    # Compose rescue shots against display seconds. The original retime
    # remains in force for the machinery, debris and the preceding chase.
    var d:=t
    # Rise only with the small intake, then park and let Sera turn away.
    # A display-time key, intentionally independent of body/door tracking.
    if key[2] == "09C":u=S.edge(d,63.945,64.228)
    # Close on D02 alone over the existing 0.6% / 1.30 s hold.
    if key[2] == "11AJ":u=S.edge(d,S.RESCUE_FLOAT_CUT,S.RESCUE_SWING_CUT)
    if key[2] == "11A1":u=S.edge(d,S.CRATE_RELEASE_VIEW,S.CRATE_LAND-.11)
    if key[2] == "11A2":u=S.edge(d,77.65,78.28)
    if key[2] == "11A3":u=S.edge(d,78.45,80.03)
    if key[2] == "11B":u=S.edge(d,80.53,82.98)
    t=S.remap(t)
    var eye := (key[4] as Vector3).lerp(key[6],u)
    var aim := (key[5] as Vector3).lerp(key[7],u)
    var fov := float(key[8])
    if key[2]=="05B":
        aim.x+=.011
        fov=44.8
    if key[2]=="06A":
        # The last glance and the head-led turn need a profile, not a
        # lens looking into the back of the actor from its old front.
        eye=Vector3(1.59,1.36,-14.01)
        aim=Vector3(-.414,.756,-11.13)
        fov=49.8
    if key[2] in ["03DR","03D"]:
        var back:=Beats.case_body_basis()
        var box:=Beats.box_mark(23.04).origin+Beats.box_side()
        if key[2]=="03DR":
            # The gap between back and box stays on the bright side of the
            # rear three-quarter; landing keeps the full box in the frame.
            eye=box+back*Vector3(1.38,1.04,1.50)
            aim=box+back*Vector3(-.071,.50,-.392)
        else:
            eye=box+back*Vector3(1.97,1.29,.63)
            aim=box+back*Vector3(-.041,.49,-.48)
    if key[2] == "01B":
        # Tabletop insert: leave the reaction shot to 01C. Begin low
        # enough to cut below the collar while holding both parts of the reach.
        var follow:=S.edge(t,6.22,6.69)
        eye=Vector3(1.43,.825,1.64).lerp(Vector3(1.76,.71,1.49),follow)
        aim=Vector3(.45,.447,2.43).lerp(Vector3(1.28,.145,2.20),follow)
        fov=lerpf(46.,52.,follow)
    if key[2] == "02A" and t<8.69:
        # Shoulder-level profile stays until the eyes settle; then cut to escape.
        eye=Vector3(-1.39,1.54,2.10)
        aim=Vector3(-.01,1.57,2.92)
        fov=39.
    elif key[2]=="02A":
        var transfer:=S.hold(t,8.60,8.74,9.01,9.31)
        aim.x+=.17*transfer
        fov+=2.8*transfer
    if key[2]=="02C":
        var walk_on:=S.edge(t,15.032,16.488)
        var path:=SHELTER_GUIDE.position_track_interpolate(0,t-9.72)
        var station:=Vector3(-1.775,0.,2.827)
        var center:=station.lerp(path,S.edge(t,15.038,15.48))
        eye=center+Vector3(1.23,.984,2.938).lerp(Vector3(1.975,1.308,2.294),walk_on)
        aim=center+Vector3(-.034+.071*walk_on,.924+.123*walk_on,-.068+.225*walk_on)
        fov=47.
    if key[2]=="03F":
        eye=Vector3(-2.116,.663,-12.215)
        aim=Vector3(-1.232,.385,-11.456)
        fov=46.3
    if key[2]=="03FS":
        # Match the splice on the first frame, then frame the same lead
        # seating in the aperture rather than let it enter from off-screen.
        aim=Vector3(-1.305,.423,-11.411).lerp(Vector3(-1.369,.433,-11.356),S.edge(t,24.679,24.801))
        fov=42.7
    if key[2] == "04B":
        # Start on the exposed surface. Keep the resting tool below frame
        # until the latch seats and R2 deliberately opens the clamp.
        eye=Vector3(-1.554,.809,-12.311)
        aim=Vector3(-1.175,.480,-11.384).lerp(Vector3(-1.273,.465,-11.371),S.edge(t,28.19,28.76))
        var carry:=1.-S.edge(t,28.112,28.698)
        eye+=Beats.SERVICE_SPACE+Vector3(.066,.062,-.154)*carry
        aim+=Beats.SERVICE_SPACE+Vector3(.075,.041,.00)*carry
        fov=45.4+2.75*carry
    if key[2] == "04BR":
        var away:=S.hold(t,29.38,29.8,30.29,30.91)
        eye=Vector3(-1.447,.991,-13.083).lerp(Vector3(-1.602,.941,-12.552),away)
        aim=Vector3(-1.084,.433,-11.787).lerp(Vector3(-1.225,.454,-11.434),away)
        eye+=Beats.SERVICE_SPACE*away
        aim+=Beats.SERVICE_SPACE*away
        fov=47.-3.*away
    if key[2]=="10C":
        eye=Vector3(-.825,1.496,20.748)
        aim=Vector3(.401,.955,17.746)
        fov=68.9
    if key[2] in ["09B","09C"]:
        eye.z+=LANE
        aim.z+=LANE
    if key[2]=="09D":
        # Side-on, from inside the aperture. Keep the actual door edge as
        # a foreground cue. The feet never cross the sill before 10C.
        eye.z+=LANE
        aim.z+=LANE
    if key[2] == "10A" or key[2] == "10B":
        # One continuous first-person take. Look to the empty left track,
        # back across the sill, overshoot the sensor and settle. A small
        # optical push starts only once the missing partner has been found.
        var check:=S.edge(d,65.54,66.09)
        var scan:=S.edge(d,66.23,66.94)
        var settle:=S.edge(d,66.86,67.18)
        var hoist:=S.edge(d,68.86,70.61)
        var spring:=S.edge(d,70.14,71.14)
        eye=Vector3(-.08,1.26,8.98)+Vector3(-.05,-.061,-.04)*check+Vector3(.158,.151,-.21)*scan+Vector3(-.068,.14,-.44)*spring
        eye+=Vector3(.009*sin(d*5.),.008*sin(d*4.2),.012*sin(d*3.6))
        aim=Vector3(-.608,.91,1.73)+Vector3(-.322,-.43,.38)*check+Vector3(2.67,.27,-.46)*scan+Vector3(-.24,.04,0.)*settle
        aim.y+=.22*S.edge(d,67.92,68.59)+.57*hoist
        aim+=Vector3(.021*sin(d*4.4),.013*cos(d*5.),0.)
        # Place the subjective lens just ahead of the eye, not in the
        # helmet. Keep the original head scan and the distant point of aim.
        eye.z+=LANE-.936
        # Discover the load already held; hold the rising gap between its
        # tracks and the yard in the first view, then isolate the two grips.
        fov=18.8-.9*S.edge(d,S.CRATE_SEEN,S.CRATE_SEEN_CLOSE)
        aim.y+=.10+.14*hoist
        aim.x-=.10
        if key[2]=="10B":
            fov=13.4+.6*S.edge(d,S.CRATE_SEEN_CLOSE,70.65)
            aim.y+=.06+.12*hoist
            aim.x-=.035
    if key[2] == "08D":
        var middle:=crate(t)
        # Let the bank enter on the leading side, with enough room to
        # read the pile and the repaired runner together before the cut.
        var close:=S.edge(d,58.361,59.84)
        eye=middle+Vector3(5.217,1.541,-.326).lerp(Vector3(4.374,1.214,-.442),close)
        aim=middle+Vector3(.581,.544,.595).lerp(Vector3(.420,.471,.329),close)
        fov=57.5
    if key[2]=="09A":
        var detail:=Pursuit.pull_back(d)
        eye=detail.eye
        aim=detail.aim
        fov=detail.fov
    if key[2]=="10CX":
        var rail:=player(t)
        # Neck/booster first, then let the same shot breathe far enough to
        # show the long leading boot and thrust moving her along the yard.
        var widen:=S.edge(t,72.721,73.214)
        eye=rail+Vector3(1.237,1.501,.614).lerp(Vector3(3.35,1.306,1.31),widen)
        aim=rail+Vector3(.024,1.184,-.211).lerp(Vector3(-.053,.963,-.22),widen)
        var rail_right:=(aim-eye).cross(Vector3.UP).normalized()
        aim-=rail_right*.203*widen
        fov=lerpf(55.,67.,widen)
    if key[2]=="10D":
        # Orbit the camera, never steer the runner to compensate for it.
        var m:=S.stride(t,72.806,75.958,.295)
        var arc:=lerpf(-1.043,2.777,m)
        var hero:=player(t)
        var drop:=S.edge(t,75.27,76.154)
        var rad:=4.863+1.94*pow(2.*m-1.,2.)+1.03*S.hold(t,74.408,75.17,75.746,76.15)
        eye=hero+Vector3(rad*cos(arc),.685-.355*drop,rad*sin(arc))
        aim=hero+Vector3(0.,.902+.607*drop,-.171)+Vector3(sin(arc),0.,-cos(arc))*(.688-1.198*m+.475*S.hold(t,74.50,75.03,75.68,76.180)) + Vector3(.40,0.,-.365)*drop
        # Ease into the same side of the trajectory as the fixed strike.
        # Do not make the camera lead a world-space correction to the run.
        var bank_in:=.31*S.edge(t,74.889,76.031)
        eye=eye.lerp(Vector3(-4.773,.768,.774),bank_in)
        aim=aim.lerp(Vector3(.342,2.444,2.576),bank_in)
        # Keep the rear toe inside the portrait plate without raising the eye.
        aim.z+=.175*S.edge(t,76.066,76.098)
        # Keep the same ground-level eye during the push; only its aim rises.
        if t>=S.RESCUE_PUSH_VIEW:eye.y-=hero.y*(1.-bank_in)
        fov=lerpf(56.1,56.8,bank_in)
        # Read the run against a closer, lower rail before the launch.
        fov-=8.3*(1.-S.edge(t,75.146,75.848))
        # On the extra rise, keep the trailing boot inside the original low angle.
        # Do not alter the push off or lift the camera off the ground.
        var boot_room:=S.edge(d,S.RESCUE_AIR_FRAMING_START,76.278)
        aim.z+=.48*boot_room
        fov+=2.9*boot_room
        # Follow the extra final rise without lifting the low eye.
        var late_room:=S.edge(d,76.3433365,76.406)
        aim.z+=.12*late_room
        fov+=2.4*late_room
        # Keep the extended stride inside 9:16 without changing the path.
        var early:=(.096+.117*(1.-S.edge(t,72.84,73.61)))*(1.-S.edge(t,73.817,74.254))
        var plant:=S.hold(t,75.414,75.775,76.10,76.268)
        fov+=3.85*plant
        var right:=(aim-eye).cross(Vector3.UP).normalized()
        aim+=right*eye.distance_to(aim)*(-early+.015*plant)*1.125*tan(deg_to_rad(fov)*.5)
    if key[2] == "07C":
        # Actual frontal camera, fixed until the machine fills the frame.
        # Both escape lanes pass either side of the optical centre.
        # Keep the last filling frame on the apron exterior, not through the
        # near plane into the body. The camera stays fixed; travel is unchanged.
        eye=Vector3(-.535,.128,-5.83)
        aim=Vector3(-.275,2.10,-16.83)
        fov=74.6
    if key[2] in ["07D","08C"]:
        # One dolly from the shielded apron to the first track insert.
        # Both actors retain their full silhouette in portrait; 08C
        # is an editorial marker, not a cut to a different lens.
        var pair:=(_chase(t)+crate(t))*.5
        var angle:=S.edge(d,Beats.PAIR_FROM,Beats.PAIR_TO)
        eye=pair+Vector3(1.011,1.09,5.96).lerp(Vector3(1.63,.95,5.67),angle)
        aim=pair+Vector3(.032,.87,-.018)
        fov=64.75
    if key[2] == "11A2":
        # Same fixed frame for the last part of the fall, the first tread
        # contact, and the delayed head/arm drop; no following camera motion.
        pass
    if key[2] == "11A":
        # Keep the ground-level strike eye fixed. Only open the frame once
        # the kick starts so the suspended load and the far tip stay visible.
        var reveal:=S.edge(d,S.RESCUE_HIT,76.672)
        var across:=(aim-eye).cross(Vector3.UP).normalized()
        aim-=across*.43*reveal
        fov+=2.9*reveal
    if key[2] == "11A1":
        # Keep the hit side and the full outgoing swing on the same plate.
        aim.y-=.47*S.edge(d,76.695,S.CRATE_LAND)
        fov-=5.2*(1.-u)

    var live := combat_camera.get("transform",CAMERA_POSE) as Transform3D
    var live_fov := float(combat_camera.get("fov",CAMERA_FOV))
    # Compose all shots on the 720 × 1280 plate. On long screens extend the
    # vertical view, preserving the width between both cast members instead
    # of trimming either actor. The game snapshot is already device-adjusted.
    var factor:=float(combat_camera.get("view_height_factor",1.))
    var reference_fov:=DisplayProfile.reframe_vertical_fov(live_fov,factor,1.) if not is_equal_approx(factor,1.) else live_fov
    if key[1] == 12:
        # Right-to-back orbit. Linear position interpolation would cross the actor.
        var begin := key[4] as Vector3
        var d0 := Vector2(begin.x,begin.z).length()
        var d1 := Vector2(live.origin.x,live.origin.z).length()
        var a0 := atan2(begin.x,begin.z)
        var a1 := atan2(live.origin.x,live.origin.z)
        var orbit := S.edge(t,83.,87.98)
        var angle := lerpf(a0,a1,orbit)
        var radius := lerpf(d0,d1,orbit)
        eye = Vector3(sin(angle)*radius,lerpf(begin.y,live.origin.y,S.edge(t,83.20,88.00)),cos(angle)*radius)
        aim = (key[5] as Vector3).lerp(Vector3(0,1.1,0),S.edge(t,83.,85.4))
        fov = lerpf(fov,reference_fov,S.edge(t,84.22,88.00))
    var edit: Dictionary = offsets.get("07D" if key[2]=="08C" else key[2],{})
    eye += edit.get("eye",Vector3.ZERO) as Vector3
    aim += edit.get("aim",Vector3.ZERO) as Vector3
    fov = clampf(fov+float(edit.get("fov",0.)),10.8 if key[2] in ["10A","10B"] else 25.,80.)
    var tremor:=Beats.shake(t)
    if key[2] in ["05B","06A","06A2"]:
        var pressure:=.27*S.edge(d,39.015,39.21)+.73*S.edge(d,39.7,42.21)
        var beat:=Beats.pace_time(d)*45.
        var pulse:=pressure*(.38+.62*absf(cos(beat*.079)))
        # Moving the eye alone is almost cancelled at the focal plane.
        # Let the head feel the same approaching force as the view.
        var bump:=Vector3(.009*sin(beat*.87),.024*cos(beat),.0004*sin(beat*.58))*pulse
        eye+=bump
        aim+=bump*(.45 if key[2]=="05B" else .33)
    var fixed_pod:bool=key[2] in ["05A","05B","06A","06A2","06B","07B","07C","08B","08B2","09B","09C","09D","10Choice","10CG","10C","10CR","10CX","10D","11AJ","11A","11A2","13R"]
    if not fixed_pod:
        eye+=tremor
        aim+=tremor*.24
    var shake := .016*S.hold(t,42.,44.44,51.28,54.)
    shake += .032*S.hold(t,54.,54.66,62.,62.56)+.073*S.hold(t,57.94,58.07,58.18,58.63)
    shake += .046*S.hold(t,62.49,62.64,62.7,63.18)
    if not fixed_pod and key[2]!="09A":eye += Vector3(sin(t*34.),cos(t*39.1),sin(t*20.7))*shake
    var tr := Transform3D(Basis.looking_at(aim-eye),eye)
    if key[2]=="07C":tr.basis*=Basis.from_euler(Pursuit.shake(d))
    if key[2]=="09A":
        var dent:=maxf(0.,Beats.pace_time(d)-Beats.pace_time(59.90))
        tr.basis*=Basis.from_euler(Vector3(sin(dent*58.),.53*sin(dent*39.),.24*sin(dent*50.))*.018*exp(-8.4*dent))
    if key[1] == 12: tr.basis = tr.basis.slerp(live.basis.orthonormalized(),S.edge(t,85.62,88.00))
    if not is_equal_approx(factor,1.):fov=DisplayProfile.reframe_vertical_fov(fov,1.,factor)
    if key[1] == 12 and t >= 88.78:
        tr = live
        fov = live_fov
    return {"transform":tr,"fov":fov,"shot":i,"aim":aim}
