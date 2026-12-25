## Deterministic contact choreography for the opening's prop and repair inserts.
extends RefCounted
const ReunionRun=preload("res://opening/cinema/reunion_run.gd")
const S=preload("res://opening/cinema/score.gd")
# Shots 04D, 04Pack and 04E share one monotone film clock. No release events:
# a direct seek, rewind and replay evaluate identical prop ownership.
const LOOK_UP:Animation=preload("res://opening/cinema/clips/R2_LookUp.tres")
const RELEASE:=34.105
const WALK_IN:=34.68
const REPACK:Animation=preload("res://opening/cinema/clips/R2_CarrierHoist.res")
const REPACK_SEC:=3.80
const REPACK_YAW:=1.116
const REPACK_STATION:=Vector3(-.093,0.,-10.917)
# Tracks 0-1 are metre offsets in the carrier frame; 2+ are local bone
# rotations. The same clock drives both claws, the load and the hook seat.
static func repack_seconds(t:float)->float:
    return REPACK_SEC*clampf(inverse_lerp(S.REPACK_CUT,WALK_IN,t),0.,1.)

static func repack_slide(t:float)->Vector3:
    if t<S.REPACK_CUT or t>=WALK_IN:return Vector3.ZERO
    return REPACK.position_track_interpolate(0,repack_seconds(t))

static func repack_case(t:float)->Transform3D:
    var mounted:=Transform3D(Basis(Vector3.UP,PI),Vector3(0.,CASE_WALL.y,CASE_WALL.z))
    if t<WALK_IN:
        mounted.origin+=REPACK.position_track_interpolate(1,repack_seconds(t))
    return mounted

const THROW_SEC:=1.212 # length of the recoil to neutral after placement
const WALK_SEC:=4.64
static func spent_time(t:float)->float:
    if t<WALK_IN:return clampf(inverse_lerp(RELEASE,WALK_IN,t),0.,1.)*THROW_SEC
    return THROW_SEC+clampf(inverse_lerp(WALK_IN,35.,t),0.,1.)*WALK_SEC
static func walk_source(seconds:float)->float:
    return lerpf(WALK_IN,35.,seconds/WALK_SEC)

const FIRST:=5.59
const SECOND:=6.07
const FLOOR_HIT:=6.58
const SEAL:=Vector3(.390,.413,2.33)
# One small scar and two differently-mounted scabs. Alignment cues are
# shared between the cast, the practicals, the camera and the sound sheet.
const SHIN_LOCK:=28.69
const GET_A:=29.27
const GET_B:=32.88
const LOCK_B:=32.35
const PANEL_TOOL_IN:=32.360
const PANEL_WELD:=32.367
const PANEL_END:=32.382
const PANEL_TOOL_OUT:=32.392
const TOOL_LENGTH:=.371
const BACK_CASE:Animation=preload("res://opening/cinema/clips/R2_BackCaseRelease.tres")
const CASE_BEGIN:=S.BACK_CASE_CUT
const CASE_LOOSE:=21.425
const CASE_WALL:=Vector3(-.142,.416,.745)
const CASE_HEIGHT:=CASE_WALL.y-S.FLOOR
const CASE_HOOK_YAW:=PI-.14
const CASE_HOOK_INLET:=.231
# Keep the distant static salvage castings; they no longer mark an actor position.
const HEAP_LEDGE:=Vector3(6.853,.597,-13.563)
const LEDGE_YAW:=2.35619
const OLD_HEAP:=Vector3(-.30,.015,-12.472)
const DUMP_SHIFT:=Vector3(6.55,.597,-1.20)
const HEAP:=OLD_HEAP+DUMP_SHIFT
const BOX_SIDE:=Vector3(.342,0.,.221)
# 03Box → 03EC: numeric track times are in projected seconds. One
# immutable animation owns the signal, the three pads and the SAME iron.
# Order: chassis / iron position, chassis / iron basis, then R2 bones.
const WELDER:Animation=preload("res://opening/cinema/clips/R2_BoxWelder.tres")
# R2 Field Direction • Blender, 60 fps. Tracks 0/2 use projected seconds.
# 1 is local box time and 3 follows the original canopy clock.
const FIELD_DIRECTION:Animation=preload("res://opening/cinema/clips/R2_FieldDirection.tres")
const BOX_GRIP:=2.26
const BOX_RELEASE:=7.23

static func box_take(t:float)->bool:
    return t>=S.BOX_CUT and t<S.BOX_END

static func box_seconds(t:float)->float:
    # All joints, both hands and the free tool read the same contact timeline.
    var elapsed:=clampf(pace_time(t)-pace_time(S.BOX_CUT),0.,WELDER.length)
    return FIELD_DIRECTION.position_track_interpolate(1,elapsed).x

static func box_transform(channel:int,t:float)->Transform3D:
    var dock:=tool_dock(false)
    dock.origin.y=0.
    var at:=box_seconds(t)
    var axis:=Basis(WELDER.rotation_track_interpolate(channel+2,at))
    return dock*Transform3D(axis,WELDER.position_track_interpolate(channel,at))

static func stowed_iron()->Transform3D:
    # The first pose rides the bin, including its release, drop and rocking.
    # This offset is in bin space, not the wall, hero or helper shelf frame.
    var home:=Vector3(0.,S.FLOOR,-.216)+BOX_SIDE
    var axis:=Basis(WELDER.rotation_track_interpolate(3,0.))
    return Transform3D(axis,WELDER.position_track_interpolate(1,0.)-home)

const GATHER_KEYS:Animation=preload("res://opening/cinema/clips/R2_PickTrims.tres")
static func tray_wrist(t:float)->Transform3D:
    var at:=clampf(t-31.16,.0,.205)
    return Transform3D(Basis(GATHER_KEYS.rotation_track_interpolate(1,at)),GATHER_KEYS.position_track_interpolate(0,at))
const CHIP_LOAN:=Vector3(.113,0.,.171)
static func box_side()->Vector3:
    return tool_dock(false).basis*BOX_SIDE
static func case_drive(t:float)->Vector3:
    return BACK_CASE.position_track_interpolate(0,t-CASE_BEGIN)

static func case_body_basis()->Basis:
    return tool_dock(false).basis*Basis(Vector3.UP,-CASE_HOOK_YAW)

static func case_mount()->Transform3D:
    return Transform3D(Basis(Vector3.UP,CASE_HOOK_YAW),CASE_WALL)

static func box_mark(t:float)->Transform3D:
    var stand:=tool_dock(false)
    var rest:=stand*Transform3D(Basis.IDENTITY,Vector3(0.,S.FLOOR-A_DOCK.y,-.216))
    if t<CASE_LOOSE:
        rest.origin.y+=CASE_HEIGHT
        return rest
    # There is no rope, spring or hidden constraint. After the rolled
    # chassis clears the open hooks, the case falls to its old floor mark.
    var age:=pace_time(t)-pace_time(CASE_LOOSE)
    var duration:=sqrt(2.*CASE_HEIGHT/9.81)
    if age<duration:
        var arc:=clampf(age/duration,0.,1.)
        rest.origin.y+=CASE_HEIGHT-.5*9.81*age*age
        rest.basis=rest.basis*Basis(Vector3.RIGHT,.068*sin(PI*arc))
    else:
        var rock:=clampf((age-duration)/.16,0.,1.)
        rest.origin.y+=.010*sin(PI*rock)
    return rest

static func r2_drop(t:float)->Vector3:
    var case_site:=tool_dock(false)*Vector3(.0,-A_DOCK.y,-.216)
    var local:=Vector3(CASE_WALL.x,0.,CASE_WALL.z)
    return case_site+box_side()+case_body_basis()*(Vector3.FORWARD*case_drive(t).x-local)

const SERVICE_SPACE:=Vector3(.187,0.,.316)
const A_DOCK:=Vector3(-.940,.568,-12.043)
const B_DOCK:=Vector3(-1.211,0.68,-10.045)
const A_REST:=Vector3(-.87,-.475,-.12)
const B_REST:=Vector3(0.97866458,-0.170334,0.11489986)
const SHOP_HAND:Animation=preload("res://opening/cinema/clips/D02_WorkGrip.tres")
const PANEL_STAND:=Transform3D(Basis(Vector3(0.71984631,0.34202014,0.60402277),Vector3(-0.26200263,0.93969262,-0.21984631),Vector3(-0.64278761,0,0.76604444)),Vector3(-0.9,0.663,-10.156))
const PANEL_GRASP:=Transform3D(Basis(Vector3(0.80806442,0.58901595,-0.0095967943),Vector3(-0.53102005,0.72125408,-0.44475865),Vector3(-0.25504821,0.36448973,0.89559904)),Vector3(0.28258806,-0.13663632,-0.037920324))
const IRON_GRASP:=Transform3D(Basis(Vector3(0.2419219,0,-0.97029573),Vector3(-0.70962937,0.68199836,-0.17693047),Vector3(0.66174009,0.7313537,0.16499034)),Vector3(0.13,-0.103,0.038))
const PEN_IN_PALM:=Vector3(.77,.07,-.638)
const LOCK_PALM:=Basis(Vector3(.8253785,-.53102005,.19174992),Vector3(.32149325,.72125408,.61354270),Vector3(-.46410389,-.44475865,.76602697))
const A_PRESS:=Vector3(-1.302,.4472,-11.3261)
# Closed vent on the starboard rear quarter of the R2 body. Coordinates
# are in the scaled R2 model space, including the correction at its base.
const BACK_CENTRE:=Vector3(.171,.562,.426)
const BACK_RIM:=.54
const BACK_AIM:=-.534
const BACK_ROT:=BACK_AIM-BACK_RIM
const CRATE_SEAT:=Vector3(-.659,.562,-10.400)
static func back_root()->Vector3:
    return CRATE_SEAT-Basis(Vector3.UP,BACK_ROT)*BACK_CENTRE
const HAND_CLIP:=Vector3(.161,-.094,-.040)
const A_WELD:=29.77
const A_END:=30.25
const B_WELD:=33.15
const B_END:=33.57
const A_RELEASE:=31.16
const A_SLIDE:=Vector3(-.93,-.235,.276)
const B_SLIDE:=Vector3(.867,-.414,-.271)
const B_FLICK:=Vector3(.80884,.15615,.56692)
const EXCHANGE:Animation=preload("res://opening/cinema/clips/D02_Exchange.tres")
const LOW_COVER:Animation=preload("res://opening/cinema/clips/D02_LowCover.tres")
static func refuge_key(index:int,t:float)->Vector3:
    return LOW_COVER.position_track_interpolate(index,t)
const TRIM:Animation=preload("res://opening/cinema/clips/R2_HandTrim.tres")
static func trim_base()->Transform3D:
    var yaw:=Basis(Vector3.UP,.89)
    return Transform3D(yaw,Vector3(-.958,.0,-11.428)+yaw*Vector3(0.,0.,.432))
static func nip(index:int,t:float)->Vector3:
    return TRIM.position_track_interpolate(index,t)
static func trim_plate(t:float)->Transform3D:
    var angle:=nip(1,t)
    return trim_base()*Transform3D(Basis(Vector3.RIGHT,deg_to_rad(angle.x))*Basis(Vector3.BACK,deg_to_rad(angle.y)),nip(0,t))
const NUDGE:Animation=preload("res://opening/cinema/clips/D02_Nudge.tres")
const NOTICE:=Vector3(.651,0.,-10.84)
const NOTICE_YAW:=1.522
const GATHER:=Vector3(-.472,.0,-11.094)
static func signal_key(index:int,t:float)->Vector3:
    return NUDGE.position_track_interpolate(index,t)
static func among_scraps(t:float)->bool:
    return t>=31.160000 and t<31.55000
const GET_PLATE_A:=25.410
const GET_PLATE_B:=31.762
const SET_DOWN:=34.083
const KIT_CUT:=31.55

static func prop(path:NodePath,t:float)->Vector3:
    return EXCHANGE.position_track_interpolate(EXCHANGE.find_track(path,Animation.TYPE_POSITION_3D),t)

static func tilt(path:NodePath,t:float)->Basis:
    return Basis(EXCHANGE.rotation_track_interpolate(EXCHANGE.find_track(path,Animation.TYPE_ROTATION_3D),t))

static func tool_dock(b:bool)->Transform3D:
    var at:Vector3=B_DOCK if b else A_DOCK
    var u:Vector3=B_REST if b else A_REST
    var x:=u.slide(Vector3.UP).normalized()
    return Transform3D(Basis(x,Vector3.UP,x.cross(Vector3.UP)),at)

static func patch_a(t:float,shin:Transform3D)->Vector3:
    # Let the ceramic end ride the raised rivet, then skim the flatter lip.
    var y:=lerpf(-.297,-.349,S.stride(t,A_WELD,A_END,.18))
    var height:=.1701+.0079*(1.-S.edge(t,29.781,29.91))
    return shin*Vector3(-.050,y,-height)

static func patch_b(t:float)->Vector3:
    return CRATE_SEAT + Basis(Vector3.UP,BACK_AIM)*Vector3(-.082,.054-.104*S.stride(t,B_WELD,B_END,.18),.0220)

const TRIM_JAW:=.078
static func splice_location(t:float)->Vector3:
    var slide:=prop(NodePath("Mate"),t)
    return Vector3(-.006,-.002,lerpf(-.108,.027,slide.z))+Vector3(-.012,-.015,-.012)*(1.-S.edge(t,23.8,24.45))

# The copper lead comes out through the actual eyelet, hangs on world
# gravity, and is picked up before it is levelled over the blue socket.
static func loose_amber(t:float,shin:Basis)->Vector3:
    var gravity:Vector3=shin.orthonormalized().inverse()*Vector3.DOWN
    var free:=Vector3(.034,.048,-.098)+gravity*.192
    free.z=minf(free.z,-.065)
    var guide:=splice_location(t)
    var raised:=free.lerp(guide+Vector3(.0,.018,.0),S.edge(t,24.551,24.581))
    return raised.lerp(guide+Vector3(.0,-.009,.0),S.edge(t,24.581,24.617))

# The lower free end comes through its own eyelet and hangs separately.
# During the bench-side preparation the lower ferrule is already fed up
# into position; the subsequent precision jaw can therefore hold the copper.
static func lower_guide(t:float)->float:
    return S.edge(t,24.292,24.453)

static func loose_blue(t:float,shin:Basis)->Vector3:
    var gravity:=shin.orthonormalized().inverse()*Vector3.DOWN
    var free:=Vector3(-.047,-.049,-.101)+gravity*.164
    free.z=minf(free.z,-.067)
    return free.lerp(splice_location(t)+Vector3(0.,-.009,0.),lower_guide(t))

static func blue_tail_up(t:float,shin:Basis)->Vector3:
    var up:=shin.orthonormalized().inverse()*Vector3.UP
    var seat:=lower_guide(t)
    var arc:=up.rotated(Vector3.RIGHT,PI*seat)
    return arc.slerp(Vector3.DOWN,S.edge(seat,.78,1.)).normalized()

static func amber_tail_up(t:float,shin:Basis)->Vector3:
    return (shin.orthonormalized().inverse()*Vector3.UP).lerp(Vector3.UP,S.edge(t,24.551,24.581)).normalized()

static func wire_tip(t:float,shin:Basis)->Vector3:
    return loose_amber(t,shin)+amber_tail_up(t,shin)*.031

static func jaw_path(t:float,shin:Transform3D)->Vector3:
    if t>=31.16:
        var settle:=S.edge(t,31.246,31.309)
        var nudge:=CHIP_LOAN.lerp(Vector3(.184,.002,.135),settle)
        nudge.y-=.004*S.hold(t,31.220,31.224,31.235,31.255)
        return prop(NodePath("Recover"),t)+(tool_dock(false).basis*nudge if t<31.345 else Vector3.ZERO)
    if box_take(t):return box_transform(1,t).origin
    if t<25.08:
        var place:=shin*Vector3(.008,-.319,-.1586)
        var hand:=place+shin.basis*(wire_tip(t,shin.basis)-Vector3.BACK*TRIM_JAW)
        return prop(NodePath("Junk"),t).lerp(hand,S.edge(t,24.289,24.418)).lerp(prop(NodePath("Offer"),t),S.edge(t,24.904,25.08))
    if t<28.11:return prop(NodePath("Offer"),t)+Vector3.UP*.051*S.edge(t,27.88,28.11)
    var travel:=S.edge(t,28.11,SHIN_LOCK)
    var p:=Vector3(-1.002,.538,-11.421).lerp(A_PRESS,travel)
    p.y+=.051*S.hold(t,27.88,28.11,28.308,28.568)
    var away:=S.edge(t,28.79,29.15)
    p=p.lerp(A_DOCK+Vector3(0.,.112,.014),away)
    p=p.lerp(A_DOCK,S.edge(t,29.12,GET_A))
    p=p.lerp(A_DOCK+Vector3(.018,.147,.006),S.edge(t,29.32,29.51))
    p=p.lerp(patch_a(t,shin)-A_SLIDE.normalized()*TOOL_LENGTH,S.edge(t,29.48,A_WELD))
    p=p.lerp(A_DOCK+Vector3(.01,.132,.05),S.edge(t,A_END,30.77))
    return p.lerp(A_DOCK,S.edge(t,30.72,A_RELEASE))

static func grip_path(t:float)->Vector3:
    if t>=33.85:return prop(NodePath("RestTool"),t)
    var p:=prop(NodePath("Palm"),t)
    p=p.lerp(CRATE_SEAT-HAND_CLIP,S.edge(t,31.93,LOCK_B))
    p=p.lerp(B_DOCK+Vector3(.003,.173,-.013),S.edge(t,32.44,32.76))
    p=p.lerp(B_DOCK,S.edge(t,32.74,GET_B))
    p=p.lerp(B_DOCK+Vector3(.015,.115,-.026),S.edge(t,32.91,33.025))
    p=p.lerp(patch_b(t)-B_SLIDE.normalized()*TOOL_LENGTH,S.edge(t,32.992,B_WELD))
    p=p.lerp(Vector3(-1.011,.801,-10.186),S.edge(t,B_END,33.85))
    return p

static func kit_axis(t:float,first:bool)->Vector3:
    if first:
        return A_REST.normalized().slerp(A_SLIDE.normalized(),S.hold(t,29.45,29.735,30.30,30.74))
    var dir:=B_REST.normalized().slerp(B_SLIDE.normalized(),S.hold(t,32.975,33.135,33.60,33.84))
    return dir

# The crane, scrap plate and lens use one authored contact clock (Blender).
const ARRIVAL:Animation=preload("res://opening/cinema/clips/D02_Arrival.res")
static func arrival_pose(cast,wall:float)->void:
    var f:=wall*30.
    if f>=266. and f<=408.:
        cast.bones.Head.global_basis=Basis(ARRIVAL.rotation_track_interpolate(2,wall))
    if f>=374. and f<=420.:
        cast.bones.Thigh_R.quaternion=ARRIVAL.rotation_track_interpolate(3,wall)
        cast.bones.LowerLeg_R.quaternion=ARRIVAL.rotation_track_interpolate(4,wall)
        cast.bones.Foot_R.quaternion=ARRIVAL.rotation_track_interpolate(5,wall)
    elif f>=772. and f<=795.:
        cast.bones.Thigh_L.quaternion=ARRIVAL.rotation_track_interpolate(6,wall)
        cast.bones.LowerLeg_L.quaternion=ARRIVAL.rotation_track_interpolate(7,wall)
        cast.bones.Foot_L.quaternion=ARRIVAL.rotation_track_interpolate(8,wall)

static func approach_level(t:float)->float:
    if t<4.91 or t>14.68:return 0.
    var wall:=pace_time(t)
    var rise:=.11*smoothstep(6.45,6.76,wall)+.89*smoothstep(6.45,17.04,wall)
    return rise*(1.-smoothstep(17.04,21.21,wall))

# Contact accents are keyed in Blender, independently of the audio envelope.
static func shake(t:float)->Vector3:
    if t<4.91 or (t>14.68 and t<38.95) or t>44.55:return Vector3.ZERO
    if t<14.69:return ARRIVAL.position_track_interpolate(0,pace_time(t))
    return FIELD_DIRECTION.position_track_interpolate(0,pace_time(t))

# Contact hull of the actual laminate corners and the bent wire tip
# (Art._spindle and Art._setpieces), for the limited angles in this shot.
const SEAL_CONTACT_POINTS:= [
    Vector3(-.1585,-.0195,-.1465), Vector3(-.1585,-.0195,.1465),
    Vector3(.0905,-.0195,-.1465), Vector3(.1455,-.0195,-.0865),
    Vector3(.1455,-.0195,.1465), Vector3(.1665,.0161,-.1058)
]
static func support_y(basis:Basis)->float:
    var low:=INF
    for p:Vector3 in SEAL_CONTACT_POINTS:
        low=minf(low,(basis*p).y)
    return low

# This single prop is sampled in projected seconds: the slow edit around the
# first vibration cannot elongate the fall or its rebound. There is no
# mutable physics state to warm up when seeking to the encounter later on.
static func seal_pose(t:float)->Transform3D:
    if t>=6.8:
        return Transform3D(Basis(Vector3.UP,1.053),Vector3(1.21,S.FLOOR+.0195,2.211))
    var now:=pace_time(t)-pace_time(5.)
    var release:=2.521
    var impact:=pace_time(FLOOR_HIT)-pace_time(5.)
    var angle:=Vector3(0.,.18,0.)
    var x:=0.
    var z:=0.
    var height:=.3835
    if now<release:
        # The loose plate rocks on the same impacts as the crane vibration.
        # Its support point and the existing fall remain tied to this tabletop.
        var rocking:=ARRIVAL.position_track_interpolate(1,pace_time(t))
        var creep:=S.edge(now,.395,2.219)
        x+=.024*creep
        z+=.011*creep
        var slip:=S.edge(now,1.815,2.194)
        var shove:=pow(clampf(inverse_lerp(2.25,release,now),0.,1.),2.)
        x+=.144*slip+.160*shove
        z-=.016*slip+.024*shove
        angle+=rocking+Vector3(.082*slip,.175*slip,-.248*S.edge(now,2.29,release))
    else:
        # Clear the lip before releasing the remaining contact. At this
        # scale the floor is about 0.42 m below the table: ~0.29 s of fall.
        var air:=clampf((now-release)/(impact-release),0.,1.)
        var slide_time:=maxf(0.,now-impact)
        var braking:=clampf(slide_time/.285,0.,1.)
        var floor_drag:=braking*(2.-braking)
        x=.328+.338*air+.154*floor_drag
        z=-.040-.052*air-.027*floor_drag
        height=lerpf(.3835,S.FLOOR,air*air)
        angle=Vector3(lerpf(.082,-.37,air),lerpf(.355,.94,air),lerpf(-.248,-.70,air))
        if slide_time>0.:
            # The corner hits first. Most of the energy goes away on
            # impact; the opposite corner slaps down instead of a second hop.
            var flop:=S.edge(slide_time,0.,.132)
            var rebound:=clampf(slide_time/.112,0.,1.)
            height+=.012*4.*rebound*(1.-rebound)
            var clink:=sin(TAU*slide_time/.116)*S.hold(slide_time,.08,.113,.163,.221)
            angle=Vector3(-.37*(1.-flop)-.027*clink,.94+.113*floor_drag,-.70*(1.-flop)+.044*clink)
    var basis:=Basis.from_euler(angle)
    return Transform3D(basis,Vector3(SEAL.x+x,height-support_y(basis),SEAL.z+z))

static func hand_goal(t:float)->Vector3:
    var reach:=S.edge(t,4.98,5.50)
    return Vector3(.326,.92,2.70).lerp(Vector3(.357,.724,2.619),reach)

# Sera deliberately slides the ring back; its motion is tied to the
# hand, not to the focus change. Crate receives it on the other side.
static func offer_position(t:float)->Vector3:
    var from:=Vector3(-.719,.428,1.449)
    var to:=Vector3(-.79,.428,.956)
    # Short accelerating push, then a much longer friction-limited slide.
    var press:=clampf((t-22.84)/.27,0.,1.)
    var glide:=clampf((t-23.11)/.62,0.,1.)
    var point:=from.lerp(to,(.27*press*press+.62*glide*(2.-glide))/.89)
    # Drift onto the keyed corner beneath the waiting R2 pincer.
    return point+Vector3(-.044,0.,.006)*S.edge(t,23.13,23.73)

# Extra dwell on readable actions, not a global slow motion multiplier.
# Source seconds stay stable for IK, props, camera cues and the live handoff.
# [authored start, authored end, new real duration]; omitted spans keep 1×.
const DWELL := [
    [1.64,3.87,3.50],
    [4.81,5.51,1.53], [5.51,5.59,.70], [5.59,6.58,.99],
    [6.58,7.10,1.18], [7.10,8.0,1.15], [8.0,8.30,.61],
    [8.30,8.57,1.00], [8.57,8.83,.36], [8.83,10.60,2.08],
    [10.60,11.68,1.40], [12.30,14.35,3.09],
    # Keep the full 02C length; use the freed hold time for ordinary
    # walking, not for the low preparation. Do not retime the authored contacts.
    [14.5,14.61,.27], [14.61,14.78,.34],
    [14.78,14.94,.29], [14.94,15.07,.30], [15.07,16.29,2.75333333333333],
    [16.5,17.176,1.21], [17.176,17.8,.918], [17.80,19.48,2.02], [20.10,20.85,1.03], [21.33,22.58,1.53], [22.98,23.04,.10], [23.04,23.43,2.11],[23.43,23.784,2.30],[23.784,24.077,2.02],[24.077,24.294,1.03],[24.294,24.488,1.03], [24.488,24.551,.716],[24.551,24.618,1.155],[24.618,24.675,.86],[24.675,24.764,1.11],[24.764,24.856,.92], [24.856,25.11,.535],
    [26.147,26.385,.26],
    [26.41,26.962,1.16],[26.962,27.369,.58],[27.369,27.75,1.08],
    [28.,28.69,1.94], [28.69,28.79,.43], [28.79,29.27,1.04],
    [29.27,29.32,.22], [29.32,29.77,1.03], [29.77,30.25,1.02],
    [30.25,30.38,.38],[30.38,31.05,.94], [31.05,31.16,.37],[31.16,31.338,3.25],[31.338,31.345,.10],[31.345,S.REAR_DAMAGE_VIEW,.43],
    [S.REAR_DAMAGE_VIEW,S.REAR_VIEW_END,1.38],[31.431,31.55,3.71],
    # Single 12.74-second workbench take. Every movement is visible, including
    # both trips to the stand, the tread pivot and the cold push on the keeper.
    [31.55,31.93,1.19],
    [31.93,32.35,1.0],
    [32.35,32.355,0.45],
    [32.355,32.36,0.53],
    [32.36,32.367,1.11],
    [32.367,32.382,1.36],
    [32.382,32.392,0.42],
    [32.392,32.495,1.4],
    [32.495,32.53,0.31],
    [32.53,32.574,0.19],
    [32.574,32.654,0.5],
    [32.654,32.704,0.24],
    [32.704,32.726,0.1],
    [32.726,33.075,0.31],
    [33.075,33.15,0.21],
    [33.15,33.57,1.54],
    [33.57,33.635,0.35],
    [33.635,34.083,1.15],
    [34.083,34.237,0.38],
    [34.237,34.38,.44],[34.38,S.REPACK_CUT,1.15866666666667],[S.REPACK_CUT,WALK_IN,REPACK_SEC],
    [WALK_IN,35.,WALK_SEC],
    [36.30,38.94,3.55], [39.45,41.88,3.55],
    [42.25,43.82,2.31], [44.55,47.58,2.12],
    [47.58,49.28,2.42], [49.28,50.06,2.965], [50.06,50.63,1.61],
    [50.63,51.216,3.78], [51.216,51.78,.65], [51.78,54.54,1.604], [54.54,56.74,1.166],
    [56.74,59.84,1.525], [59.84,61.29,2.433], [63.11,63.82,1.90], [64.407,64.61,.307],[64.61,64.81,.32],[64.81,65.13,.389],
    [65.29,65.52,.411],
    # The approach and closure happen out of sight, behind the perspective cut.
    # The first readable POV picks up the already-secured, rising load.
    [65.52,S.CRATE_SEEN,0.], [S.CRATE_SEEN,S.CRATE_SEEN_CLOSE,.93],
    [S.CRATE_SEEN_CLOSE,S.RESCUE_DECIDE,1.31],
    # One locked view holds the face through the hesitation, then reads
    # the reaching fingers and pressure on the real edge before the slide.
    [S.RESCUE_DECIDE,70.94,.96], [70.94,S.RESCUE_DOOR_INSERT,.58],
    [S.RESCUE_DOOR_INSERT,71.162,.22], [71.162,71.218,.31], [71.218,71.247,.39],
    # The fingers finish closing before the first sliding-door key. Give
    # that deliberate pressure a visible beat; don't slow the actual slide.
    [71.247,71.265,.61], [71.265,71.374,.28],
    [71.374,71.53,.26], [71.53,71.83,.40], [71.83,72.03,.21], [72.03,72.087,.18],
    # Establish the salvage on the pavement, then finish its lift in the same fixed shot.
    [72.087,72.132,.38], [72.132,72.181,.44], [72.181,72.218,.38], [72.218,72.289,.50],
    # Four distinct failures close up the gaps. Let the sustained flame read
    # over the next step, not as another spark. Keep the authored F/X dates.
    [72.289,72.313,.320], [72.313,72.401,.733], [72.401,72.467,.595], [72.467,72.516,.487],
    [72.516,S.BOOST_LIGHT,.403],
    # Keep the first igniting pulse sharp; sustained thrust and its first
    # planted stride play through the same view for two real seconds.
    [S.BOOST_LIGHT,S.BOOST_RUN_CUT,S.BOOST_RUN_CUT-S.BOOST_LIGHT],
    [S.BOOST_RUN_CUT,75.19,.52], [75.19,S.RESCUE_PUSH_VIEW,.62],
    [S.RESCUE_FLOAT_CUT,S.RESCUE_SWING_CUT,S.RESCUE_FLOAT_SECONDS],
    # Swing, release and drop stay on a single real-time slope.
    # Give the subsequent failed rise room, not the instant of separation.
    [S.CRATE_LAND,77.70,.78], [77.70,77.878,.33],
    [77.878,78.42,.87],
    # The failed lift, the electrical fault and the final dark gap are distinct
    # beats. A live pose continues while Sera waits for a reply that won't come.
    [78.42,78.818,.63], [78.818,79.145,.60], [79.145,79.60,.69], [79.60,80.169,.88],
    [80.169,80.47,.63], [80.47,80.70,.41], [80.70,81.38,1.20], [81.38,82.25,1.25], [82.25,82.84,.58],
    [87.94,88.78,1.37],
    # Guard, collector's decision, exit, decaying offscreen vibration.
    [89.,89.76,2.04],[89.76,90.64,2.12],[90.64,90.667,.126692307692308],
    # Four seconds alone. Do not compress the release. Cut to the running take.
    [90.667,91.55,1.76],[91.55,92.17,1.0],[92.17,92.55,1.24],[ReunionRun.CUT,ReunionRun.LOOK,ReunionRun.PLAYED_SECONDS],[93.92,94.158,1.296546511627927],[94.158,94.264,.977453488372073],[94.264,94.266875969,1.87],
    # The two resistance windows retain the same authoring keys and shape;
    # the reader sees the braced hold, scrape, clearing, and moving weight.
    [94.266875969,94.267467441860,.756944771857728],[94.267467441860,94.267657364,.333055228142272],
    [94.267657364,94.267721395349,.220143694268334],[94.267721395349,94.267885271,.409856305731666],
    [94.267885271,94.268525581,1.45],[94.268525581,94.270207752,2.21],[94.270207752,94.271325581,1.029999518066196],[94.271325581,94.273506977,1.310000481933804],
    [94.273506977,94.273897674,.72],[94.273897674,94.274136434,.55],
    [94.274136434,94.274798450,1.42],[94.274798450,94.275992248,1.72],[94.275992248,94.278,2.15],[94.278,94.44,1.05],
    # Last tread settles, then a deliberate pickup → lift → thread → cinch.
    # All board and dock transforms remain on the authored story clock.
    [94.440,94.602,1.180],
    # Keep the authored tie and dock keys, and hold the finished knot for
    # the full 2.50s already used in the recovered screening.
    [94.602,94.625,.416789727056302],[94.625,94.682,.873064796675832],
    [94.682,94.706,.337819041929845],[94.706,94.752,.807255892403785],
    [94.752,94.792,.594912494619311],[94.792,94.806,.192190305379443],
    [94.806,94.848,2.50],
    [94.848000000,94.865000000,0.280000000000000],[94.865000000,94.931000000,0.670000000000000],[94.931000000,95.140000000,0.611646919431289],[95.14,95.73,1.678],[95.73,96.84,4.713],[96.84,97.,.92]
]

# 07D and 08C are one continuous shared run. Remove exactly four cycles
# of the .576 s chase take so the protected roof and sill pins keep phase.
# The original clock still owns the fixed roof, approach and tread impact.
const PAIR_FROM:=51.255
const PAIR_TO:=58.361
const PAIR_TRIM:=2.304
static var _pair_clock:=Vector2(-1.,-1.)

static func pair_clock()->Vector2:
    if _pair_clock.x<0.:_pair_clock=Vector2(original_pace_time(PAIR_FROM),original_pace_time(PAIR_TO))
    return _pair_clock

# Existing performance clips were keyed to screening seconds before the
# salvage recut. Keep a single conversion from the story clock for them.
# Rows are story in, story out, change in screening seconds.
const HOME_TRIMS:=[
    [94.158,94.264,.40],[94.264,94.266875969,-.55],
    [94.267467441860,94.267657364,.09],[94.267657364,94.267721395349,.06],
    [94.271325581,94.273506977,-.70],[94.275992248,94.278,.30],
    [94.278,94.440,.20],[94.440,94.602,.20]
]

static func home_take_time(t:float)->float:
    var v:=performance_time(t)
    if t<94.158 or t>=94.602:return v
    for r:Array in HOME_TRIMS:
        if t<=r[0]:break
        v-=float(r[2])*clampf(inverse_lerp(r[0],r[1],t),0.,1.)
    return v

# Existing actor clips use their original projection seconds. Only the
# screening clock has the extended door hold. Absolute and cut-preview
# seeking use the same inverse. The retreat and the amber flare keep pace.
# She lowers her head on the door, takes one breath and goes.
const DOOR_SETTLE:=71.247
const DOOR_PRESS:=71.265
const DECISION_TIME:=.35
# The recorded takes were keyed with a three-second hold at the door.
const TAKE_DECISION:=3.0

# The clock of those takes. The bow and the look back up run at recorded
# speed; only the motionless middle of the hold is passed over.
static func clip_time(authored:float)->float:
    var now:=pace_time(authored)
    if authored<=DOOR_SETTLE:return now
    var since:=now-pace_time(DOOR_SETTLE)
    var hold:=pace_time(DOOR_PRESS)-pace_time(DOOR_SETTLE)
    return now+(TAKE_DECISION-DECISION_TIME)*clampf(inverse_lerp(.55,hold-.08,since),0.,1.)

static func pace_time(authored:float)->float:
    var take:=performance_time(authored)
    if authored<DOOR_SETTLE:return take
    if authored>=DOOR_PRESS:return take+DECISION_TIME
    return take+DECISION_TIME*inverse_lerp(DOOR_SETTLE,DOOR_PRESS,authored)

static func performance_time(authored:float)->float:
    var elapsed:=original_pace_time(authored)
    if authored<=PAIR_FROM:return elapsed
    if authored>=PAIR_TO:return elapsed-PAIR_TRIM
    var span:=pair_clock()
    return elapsed-PAIR_TRIM*inverse_lerp(span.x,span.y,elapsed)

static var _decision_clock:=Vector2(-1.,-1.)

static func pace_source(elapsed:float)->float:
    if _decision_clock.x<0.:
        _decision_clock=Vector2(performance_time(DOOR_SETTLE),performance_time(DOOR_PRESS)+DECISION_TIME)
    if elapsed>=_decision_clock.y:elapsed-=DECISION_TIME
    elif elapsed>_decision_clock.x:
        return lerpf(DOOR_SETTLE,DOOR_PRESS,inverse_lerp(_decision_clock.x,_decision_clock.y,elapsed))
    var span:=pair_clock()
    if elapsed<=span.x:return original_pace_source(elapsed)
    if elapsed>=span.y-PAIR_TRIM:return original_pace_source(elapsed+PAIR_TRIM)
    var u:=inverse_lerp(span.x,span.y-PAIR_TRIM,elapsed)
    return original_pace_source(lerpf(span.x,span.y,u))

static func original_pace_time(authored:float)->float:
    var elapsed:=authored
    for row in DWELL:
        var a:float=row[0]
        var b:float=row[1]
        if authored<=a: break
        elapsed+=(float(row[2])-(b-a))*clampf(inverse_lerp(a,b,authored),0.,1.)
    return elapsed

static func original_pace_source(elapsed:float)->float:
    var drift:=0.
    for row in DWELL:
        var a:float=row[0]
        var b:float=row[1]
        var real:float=row[2]
        if elapsed<=a+drift:return elapsed-drift
        if real>0. and elapsed<b+drift+real-(b-a):return lerpf(a,b,(elapsed-a-drift)/real)
        drift+=real-(b-a)
    return elapsed-drift
