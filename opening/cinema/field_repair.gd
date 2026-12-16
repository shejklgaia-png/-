## Film-only, one R2 repair with two owners: the bearing guard stays on
## TrackR, the two-colour cotter travels on a specific shoe of Drive.
## S.remap(display) is used here and in the escape choreography.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const SHOE:="ShoeR00"
const HUB:="RearWheelR"
const BREAK_AT:=62.56
# Source clock for the continuous keeper take. No tread motion while
# the hand is on it; the same shoe carries the keeper out of this shot.
const REACH_IN:=32.35
const TAKE_IN:=32.495
const TAKE_OUT:=32.726
const GRASP:=32.53
const PRESS_START:=32.574
const SEAT:=32.654
const RELEASE:=32.704
const REACH_OUT:=32.842
# Center of the keeper's actual button face: .0207 + .006/2.
const HANDLE:=Vector3(.0237,0.,.002)
const KNUCKLE_CLEAR:=.00017
# The upper, camera-side gap between the fitted runner and its guide.
# Weld the tack across those two members, not to a different link or the loom.
const TACK_START:=33.075
const TACK_OUT:=33.635
const TACK_SIDE:=-.0381
const TACK_HEIGHT:=-.0047
const NOSE_CLEAR:=.024
const TACK_AXIS:=Vector3(-.38,.72,.58)
const TACK_ROLL:=2.5307274154
const REAR_PHASE:=.276
const FACE:=Vector3(-.503,.144223,.37892)
const LUG:=Vector3(-.541,.214,.424)
const END:=Vector3(-.575,.145,.480)
var anchor_position:=Vector3.ZERO
var cable_tip_position:=Vector3.ZERO
var shoe_position:=Vector3.ZERO
var root:Node3D
var guard:Node3D
var lock_pin:Node3D
var fastener:Node3D
var weld_tack:Node3D
var housing:Node3D
var legacy_bearing:Node3D
var edge_light:SpotLight3D
var shell:Node3D
var lines:Array[Node3D]=[]
var id_shoe:=-1
var id_hub:=-1

static func separation(t:float)->float:
    return S.edge(t,BREAK_AT,BREAK_AT+.19)

static func shoe_frame(actor:Node3D)->Transform3D:
    var rig:Skeleton3D=actor.get_meta("sera_crate_rig")
    var shoe:Transform3D=(rig.global_transform*rig.get_bone_global_pose(rig.find_bone(SHOE))).orthonormalized()
    return shoe.translated_local(Vector3(.1107,0.,0.))

static func keeper_local(t:float)->Transform3D:
    # Captive in the two guide ears, it can only slide along the axle.
    var seat:=S.edge(t,PRESS_START,SEAT)
    var gap:=.036*(1.-seat)
    return Transform3D(Basis.IDENTITY,Vector3(.004+gap,0.,0.))

static func handle_point(t:float,actor:Node3D)->Vector3:
    return shoe_frame(actor)*keeper_local(t)*HANDLE

static func tack_local(t:float)->Vector3:
    var u:=S.stride(t,Beats.B_WELD,Beats.B_END,.16)
    return Vector3(lerpf(.007,.013,u),TACK_HEIGHT,TACK_SIDE)

static func tack_point(t:float,actor:Node3D)->Vector3:
    return shoe_frame(actor)*tack_local(t)

static func tack_torch(t:float,actor:Node3D)->Transform3D:
    var axis:Vector3=shoe_frame(actor).basis*TACK_AXIS.normalized()
    var up:=Vector3.UP.slide(axis).normalized()
    var basis:=Basis(axis,up,axis.cross(up)).rotated(axis,TACK_ROLL)
    var standoff:=NOSE_CLEAR+.0045*(1.-S.edge(t,TACK_START,Beats.B_WELD))
    standoff+=.0012*S.edge(t,Beats.B_END,TACK_OUT)
    return Transform3D(basis,tack_point(t,actor)-axis*(standoff+Beats.TOOL_LENGTH))

func mount(a)->void:
    root=a._node("R2_FieldService_R")
    guard=a._node("RearWheelR_OpenBearing",root)
    lock_pin=a._node("ShoeR00_Cotter",root)
    fastener=a._node("ShoeR00_TemporaryStrap",lock_pin)
    housing=a._node("ServicePort",guard)
    shell=a._node("BearingHalfLatch",guard)
    # Bearing cap starts on the actual rear wheel face. Avoid placing the
    # broken outer loom in the moving tyre or in the tread return path.
    legacy_bearing=a._node("LegacyClosedCap",guard)
    a._pipe(legacy_bearing,Vector3.ZERO,Vector3(-.017,0.,0.),.104,0)
    a._pipe(legacy_bearing,Vector3(-.017,0.,0.),Vector3(-.024,0.,0.),.072,2)
    a._pipe(guard,Vector3(-.024,0.,0.),Vector3(-.030,0.,0.),.038,8)
    a._box(guard,Vector3(-.020,.022,-.065),Vector3(.023,.030,.082),2,Vector3(.31,0.,0.))
    a._box(housing,Vector3(-.019,.036,-.105),Vector3(.034,.062,.046),0)
    a._box(housing,Vector3(-.035,.036,-.105),Vector3(.012,.045,.040),8)
    a._box(housing,Vector3(-.032,.044,.028),Vector3(.020,.059,.035),1,Vector3(.48,0.,0.))
    a._box(housing,LUG-FACE,Vector3(.026,.028,.033),10)
    a._box(housing,LUG-FACE+Vector3(-.012,.008,0.),Vector3(.006,.018,.024),0)
    # The broken lip has a hinged, mismatched spare bridge; it never
    # grows an intact new cover over the whole wheel.
    a._box(shell,Vector3(-.005,.031,.018),Vector3(.019,.085,.047),11,Vector3(.55,0.,0.))
    a._box(shell,Vector3(-.016,.040,.025),Vector3(.008,.019,.052),4,Vector3(.55,0.,0.))
    a._box(shell,Vector3(-.018,.011,.005),Vector3(.006,.014,.043),10,Vector3(.55,0.,0.))
    a._pipe(shell,Vector3(.008,0.,0.),Vector3(-.026,0.,0.),.024,10)
    # A shoe plate, two bolt ears and the keeper remain separate. The
    # outboard pocket is open, so the pin does not pass through solid mesh.
    for v:float in [-1.,1.]:
        a._box(lock_pin,Vector3(.012,.0,v*.046),Vector3(.008,.044,.012),8)
        a._box(lock_pin,Vector3(.014,.013,v*.046),Vector3(.007,.012,.014),2)
        a._box(lock_pin,Vector3(.014,-.013,v*.046),Vector3(.007,.012,.014),2)
    a._box(lock_pin,Vector3(.009,.026,0.),Vector3(.006,.008,.046),0)
    a._box(fastener,Vector3(.006,.0,.0),Vector3(.008,.039,.041),11)
    a._box(fastener,Vector3(.013,.0,.002),Vector3(.008,.018,.044),4,Vector3(-.095,0.,0.))
    a._box(fastener,Vector3(.0207,.0,.002),Vector3(.006,.018,.028),4)
    for v:float in [-1.,1.]:
        a._pipe(fastener,Vector3(.002,0.,v*.013),Vector3(.017,0.,v*.013),.010,10)
    # Guide rails leave a narrow running clearance at each captive runner.
    a._box(lock_pin,Vector3(.024,.0,.041),Vector3(.036,.009,.005),10)
    a._box(lock_pin,Vector3(.024,.0,-.041),Vector3(.036,.009,.005),10)
    # The keeper's two captive runners start between the rails, never clear of them.
    for v:float in [-1.,1.]:
        a._box(fastener,Vector3(.004,.0,v*.0347),Vector3(.012,.008,.006),8)
    weld_tack=a._node("ShoeR00_RunnerTack",lock_pin)
    weld_tack.position=Vector3(.007,TACK_HEIGHT,TACK_SIDE)
    a._box(weld_tack,Vector3(.003,-.0008,0.),Vector3(.008,.0020,.0026),12,Vector3(0.,.14,0.))
    weld_tack.visible=false
    # A short rake from the work-light side makes the near rail and button
    # read before any arc. Never lift the exposure of the whole yard.
    edge_light=SpotLight3D.new()
    edge_light.name="ShoeR00_ServiceRake"
    edge_light.light_color=Color("f0d7ab")
    edge_light.light_energy=.86
    edge_light.spot_range=.68
    edge_light.spot_angle=17.5
    edge_light.spot_angle_attenuation=.7
    edge_light.spot_attenuation=.58
    edge_light.visible=false
    root.add_child(edge_light)
    for j in 2:
        for k in 10:
            lines.append(a._disc_at(root,Vector3.ZERO,Vector3.ONE,(16 if k==9 else (3 if j else 4)) if k%4!=1 else 0))
    for g in [housing,shell,fastener]:a._batch_practicals(g)
    var rig:Skeleton3D=a.cast.partner.get_meta("sera_crate_rig")
    id_shoe=rig.find_bone(SHOE)
    id_hub=rig.find_bone(HUB)
    assert(id_shoe>=0 and id_hub>=0)

func sample(t:float,a)->void:
    var actor:Node3D=a.cast.partner
    root.visible=actor.visible and t>=16.5
    if not root.visible:return
    var rig:Skeleton3D=actor.get_meta("sera_crate_rig")
    var carrier:Transform3D=actor.global_transform.orthonormalized()
    var hub:Vector3=rig.global_transform*rig.get_bone_global_pose(id_hub).origin
    guard.global_transform=Transform3D(carrier.basis,hub+carrier.basis*Vector3(-.114,0.,0.))
    anchor_position=guard.to_global(LUG-FACE)
    lock_pin.global_transform=shoe_frame(actor)
    shoe_position=lock_pin.global_position
    edge_light.visible=(t>=TAKE_IN and t<TAKE_OUT) or (t>=TACK_START and t<TACK_OUT)
    if edge_light.visible:
        var work:Vector3=lock_pin.to_global(Vector3(.018,.004,-.011))
        edge_light.global_position=work+Vector3(.235,.238,-.252)
        edge_light.look_at(work,Vector3.UP)
    var open:=separation(t)
    var keeper:=keeper_local(t)
    if t>=PRESS_START and t<SEAT:
        var palm:Node3D=a.cast.bones.Hand_R
        # Captive axial guide: the knuckle can press the keeper, but the
        # part cannot follow the hand outward, roll or leave its shoe.
        var knuckle:Vector3=lock_pin.to_local(palm.to_global(a.cast.KEEPER_GRIP))
        keeper.origin.x=clampf(knuckle.x-HANDLE.x-KNUCKLE_CLEAR,.004,.040)
    if open>0.:
        keeper.basis=Basis(Vector3.RIGHT,-.91*open)
    fastener.transform=keeper
    fastener.visible=t<BREAK_AT+.14
    var heat:=S.edge(t,Beats.B_WELD,Beats.B_END)
    weld_tack.visible=heat>.001 and t<BREAK_AT
    weld_tack.scale.x=maxf(heat,.001)
    # The loom housing is not repaired by the one keeper. Its torn
    # cover stays peeled back, with both real ends exposed before impact.
    shell.position=Vector3(-.036,.0,0.)
    shell.rotation.x=-1.24+.23*open
    # The keeper never grips these strands. At impact the free ends
    # are shaken out past the bearing lip; they were not welded together.
    for j in 2:
        var side:float=-1. if j==0 else 1.
        var start:=Vector3(-.538,.195,-.105+FACE.z)+Vector3(.0,.0,.009*side)
        var free:=Vector3(-.561,.183,.451).lerp(END,open)+Vector3(-.004,.011,.009)*side
        var u:=maxf(.0,t-BREAK_AT)
        free+=open*Vector3(-.021*sin(17.*u),.022*sin(20.*u),.036*sin(14.*u))*exp(-2.5*u)
        var end:=free
        var prev:=start
        for k in 10:
            var v:=float(k+1)*.1
            var p:=start.lerp(end,v)+Vector3(-.028-.01*side,.041+.012*side-.026*open,.014)*sin(v*PI)
            var axis:=p-prev
            var width:=.011 if k!=9 else .006
            var rot:=Basis(Quaternion(Vector3.UP,axis.normalized()))
            lines[10*j+k].global_transform=carrier*Transform3D(rot.scaled_local(Vector3(width,axis.length()+.001,width)),(prev+p)*.5)
            prev=p
        if j==0:cable_tip_position=carrier*end
