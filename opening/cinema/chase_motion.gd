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

# World marks outside the shared run remain on their original clock.
static func legacy_escape_clock(d:float)->float:
    if d>=EGRESS:return Beats.original_pace_time(d)-Beats.original_pace_time(EGRESS)
    if d>=EDGE:return -R312_LENGTH*(EGRESS-d)/(EGRESS-EDGE)
    return Beats.original_pace_time(d)-Beats.original_pace_time(EGRESS)+EXTRA

static func display_for_step(phase:float)->float:
    if phase>=0.:return Beats.pace_source(Beats.pace_time(EGRESS)+phase)
    if phase>=-R312_LENGTH:return EGRESS+phase*(EGRESS-EDGE)/R312_LENGTH
    return Beats.pace_source(Beats.pace_time(EGRESS)+phase-EXTRA)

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

static func original_drive(d:float)->Vector3:
    var start:=Beats.original_pace_time(DRIVE_CUE)
    var end:=Beats.original_pace_time(S.remap(HIT,true))
    var u:=clampf(inverse_lerp(start,end,Beats.original_pace_time(d)),0.,1.)
    return drive_origin().lerp(CATCH,_drive_ratio(u))

static func original_drive_velocity(d:float)->Vector3:
    var at:=Beats.original_pace_time(d)
    return (original_drive(Beats.original_pace_source(at+.001))
        -original_drive(Beats.original_pace_source(at-.001)))/.002

static func follow_curve(a:Vector3,b:Vector3,va:Vector3,vb:Vector3,u:float,seconds:float)->Vector3:
    var u2:=u*u
    var u3:=u2*u
    return a*(2.*u3-3.*u2+1.)+b*(-2.*u3+3.*u2)+((u3-2.*u2+u)*va+(u3-u2)*vb)*seconds

# Beside Sera at a run, half a length behind; she draws ahead before the
# scrap. [display time, z, m/s]. The tread insert stays on its own mark.
const PAIR_ROAD:=[[Beats.PAIR_FROM,-5.75,3.0],[Beats.PAIR_TO,-.40,2.75]]

static func drive(d:float)->Vector3:
    if d<=Beats.PAIR_FROM or d>=EDGE:return original_drive(d)
    var a:Array=PAIR_ROAD[0]
    var b:Array=PAIR_ROAD[1]
    if d>=Beats.PAIR_TO:
        a=b
        b=[EDGE,original_drive(EDGE).z,original_drive_velocity(EDGE).z]
    var from:=Beats.pace_time(a[0])
    var dt:=Beats.pace_time(b[0])-from
    var road:=follow_curve(Vector3(0.,0.,a[1]),Vector3(0.,0.,b[1]),Vector3(0.,0.,a[2]),Vector3(0.,0.,b[2]),(Beats.pace_time(d)-from)/dt,dt)
    road.x=original_drive(d).x
    return road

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

static func pull_back(_d:float)->Dictionary:
    # Seat the running gear and the entire ejection path in one portrait frame.
    # A fixed camera preserves the direction of the three separate landings.
    return {"eye":Vector3(4.93,3.12,-1.65),"aim":Vector3(1.98,.42,.425),"fov":68.5}
