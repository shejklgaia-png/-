## R313. Film time, not update count, drives the warning, turn, skid and
## recovery. Flight time of Sera's parallel run is kept on its R312 clock.
extends RefCounted
const S = preload("res://opening/cinema/score.gd")
const Beats = preload("res://opening/cinema/story_beats.gd")
const HIT := 62.56
const EDGE := 59.84
const EGRESS := 61.29
const R312_LENGTH := .993
const EXTRA := 1.44
const REAR_PHASE := .12222224
const CATCH := Vector3(1.595,0.,1.016)
const SCRAPE_YAW := -.247
const DRIVE_CUE := 50.715
const PICKUP_CUE := 68.25
# The same 09A impact marker remains at the repaired right-rear keeper.
# These are only distance and pace keys, never separate lateral keys.
# [normalized displayed time, fraction of straight distance, slope].
const DRIVE_XZ := [
    [.021747,0.,0.],
    [.097409,.078,1.35],
    [.175341,.200,1.39],
    [.395856,.695,.90],
    [.662736,.814,.52],
    [.792075,.874,.500],
    [.900967,.925,.70],
    [.987837,.99053,.820],
    [1.,1.,.775],
]
# Split the first recognition into gaze, a sideways chassis, and a
# permission to move only after the recycler finishes the outer box.
const WAIT_HEADING := PI-.074
const PROFILE_HEADING := 1.684
const THREAT_HEADING := .028
const CRATE_RESULT_END := 3.150
const TRACK_ARM := .388979

static func scan_clock(d:float)->float:
    return Beats.pace_time(d)-Beats.pace_time(47.58)

static func escape_clock(d:float)->float:
    if d>=EGRESS:return Beats.pace_time(d)-Beats.pace_time(EGRESS)
    # The insert covers the same action with more dwell, not 5 extra
    # Sera steps. Keep the approach, foot pins, entry, and 07C lane intact.
    if d>=EDGE:return -R312_LENGTH*(EGRESS-d)/(EGRESS-EDGE)
    return Beats.pace_time(d)-Beats.pace_time(EGRESS)+EXTRA

static func display_for_step(phase:float)->float:
    if phase>=0.:return Beats.pace_source(Beats.pace_time(EGRESS)+phase)
    if phase>=-R312_LENGTH:return EGRESS+phase*(EGRESS-EDGE)/R312_LENGTH
    return Beats.pace_source(Beats.pace_time(EGRESS)+phase-EXTRA)

static func vigil(r2:Node3D,brow:Node3D,d:float)->void:
    if d<39.015 or d>=50.78:return
    var at:=scan_clock(d)
    var listen:=S.edge(d,39.03,39.28)
    var glance:=22.*S.hold(d,39.31,39.64,39.99,40.38)
    glance-=26.*S.hold(d,40.11,40.54,41.03,41.42)
    glance+=13.*S.hold(d,41.34,41.65,42.00,42.34)
    glance-=24.*S.hold(d,42.06,42.59,43.98,44.62)
    var level:=7.4*listen+1.45*S.hold(d,39.12,39.25,39.32,39.55)
    level-=3.2*S.hold(d,40.16,40.58,41.08,41.60)
    var look:=threat_watch(d)
    var check:=S.hold(at,CRATE_RESULT_END+.037,3.30,3.475,3.76)
    # The head tracks the source through the whole back inspection.
    # Keep the lower collar clear and the visor steady during the pivot.
    var turn:=clampf(rad_to_deg(angle_difference(r2.rotation.y,THREAT_HEADING)),-96.,96.)
    var steady:=Vector3(lerpf(level,5.4+2.2*check,look),lerp_angle(deg_to_rad(glance),deg_to_rad(turn),look)*180./PI,0.)
    var w:=S.hold(d,39.015,39.26,50.644,50.795)
    brow.rotation_degrees=brow.rotation_degrees.lerp(steady,w)
    r2.rotation.x*=1.-w

static func threat_watch(d:float)->float:
    return S.hold(d,41.744,42.305,50.647,50.752)

static func seen_heading(d:float)->float:
    var at:=scan_clock(d)
    # Keep the right rear repair readable on the same visible flank.
    # The root follows the already turned visor, not the reverse.
    var profile:=lerpf(WAIT_HEADING,PROFILE_HEADING,S.edge(d,41.892,42.557))
    var brace:=lerpf(profile,THREAT_HEADING,S.edge(at,CRATE_RESULT_END+.018,3.765))
    return lerpf(brace,drive_yaw(),S.edge(d,50.650,50.770))

static func before_dash(d:float)->Vector3:
    var at:=scan_clock(d)
    # Do not drift through the scanner's close-up. A short tentative
    # reverse, then a longer draw back before the commitment to run.
    var give:=.384*S.stride(at,3.722,4.362,.235)
    give+=2.317*S.stride(at,4.395,6.775,.323)
    return Vector3(.32-.102*S.edge(at,4.018,6.56),0.,-11.12+give)

static func drive_origin()->Vector3:
    return before_dash(DRIVE_CUE)

static func drive_yaw()->float:
    var line:=CATCH-drive_origin()
    return PI+atan2(line.x,line.z)

static func _drive_ratio(u:float)->float:
    if u<=DRIVE_XZ[0][0]:return 0.
    for i:int in range(1,DRIVE_XZ.size()):
        var a:Array=DRIVE_XZ[i-1]
        var b:Array=DRIVE_XZ[i]
        if u>b[0]:continue
        var width:float=b[0]-a[0]
        var k:float=(u-a[0])/width
        var k2:=k*k
        var k3:=k2*k
        return (2.*k3-3.*k2+1.)*float(a[1])+(k3-2.*k2+k)*width*float(a[2])+(-2.*k3+3.*k2)*float(b[1])+(k3-k2)*width*float(b[2])
    return 1.

static func drive(d:float)->Vector3:
    var start:=Beats.pace_time(DRIVE_CUE)
    var end:=Beats.pace_time(S.remap(HIT,true))
    var u:=clampf(inverse_lerp(start,end,Beats.pace_time(d)),0.,1.)
    return drive_origin().lerp(CATCH,_drive_ratio(u))

static func skid_heading(t:float)->float:
    if t<HIT:
        # The nose does not steer round the bank. Over the close insert,
        # the loaded outer heel is deflected onto the same keeper mark.
        return lerpf(drive_yaw(),PI+SCRAPE_YAW,S.edge(t,62.50,HIT))
    return PI+SCRAPE_YAW+.184*S.edge(t,HIT,HIT+.13)+.283*S.edge(t,HIT+.21,68.41)

static func creep(t:float)->Vector3:
    # The catch can change direction, not teleport. One unbroken leg out
    # of the snag: first momentum, then the weaker remaining drive. There
    # is no horizontal flutter, second turn or pause before the grab.
    var thrust:=.235*S.stride(t,HIT,HIT+.171,.051)
    var crawl:=.765*S.stride(t,HIT+.015,S.remap(PICKUP_CUE),.225)
    return CATCH.lerp(S.HOME,thrust+crawl)

static func hit_marker()->Vector3:
    return CATCH+Basis(Vector3.UP,SCRAPE_YAW)*Vector3(.4997,.13551,-.52956)

static func shake(d:float)->Vector3:
    # Angular shake keeps the camera centre bolted down. The two short
    # impulses come from the take-up and the feet of the actual canopy.
    var e:=Beats.pace_time(d)-Beats.pace_time(50.63)
    var near:=S.edge(e,.25,3.83)
    var contact:=1.956
    var a:=S.edge(e,.005,.052)*(.092+.606*near*near)
    for cue in [[.012,.79,.49],[contact,1.054,.39],[contact+.083,.664,.31],[2.926,.328,.30],[3.729,.41,.17]]:
        var u:float=(e-cue[0])/cue[2]
        if u>=0. and u<1.:a+=cue[1]*S.edge(u,0.,.075)*(1.-u)*(1.-u)
    var p:=TAU*e
    return (PI/180.)*a*Vector3(.76*sin(8.16*p+.241)+.24*sin(11.6*p),.36*sin(6.4*p+1.22)+.17*cos(10.777*p),.21*cos(5.77*p+1.13))

static func pull_back(d:float)->Dictionary:
    var t:=S.remap(d)
    var mark:=creep(maxf(t,HIT))
    if t<HIT:mark=drive(d)
    var q:=S.edge(t,63.115,63.928)
    var axle:=mark+Basis(Vector3.UP,skid_heading(t)-PI)*Vector3(.486,.177,-.395)
    var at:=axle.lerp(mark+Vector3(.133,.532,-.059),q)
    var eye:=axle+Vector3(.959,.272,-.578).lerp(Vector3(2.338,.641,-1.241),q)
    return {"eye":eye,"aim":at,"fov":lerpf(49.,49.9,q)}
