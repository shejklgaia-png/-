## Film-only, one R2 repair with two owners: the bearing guard stays on
## TrackR, the two-colour cotter travels on a specific shoe of Drive.
## S.remap(display) is used here and in the escape choreography.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const SHOE:="ShoeR00"
const HUB:="RearWheelR"
const BREAK_AT:=62.56
const REAR_PHASE:=.12222224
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
var housing:Node3D
var shell:Node3D
var lines:Array[Node3D]=[]
var id_shoe:=-1
var id_hub:=-1

static func separation(t:float)->float:
    return S.edge(t,BREAK_AT,BREAK_AT+.19)

func mount(a)->void:
    root=a._node("R2_FieldService_R")
    guard=a._node("RearWheelR_OpenBearing",root)
    lock_pin=a._node("ShoeR00_Cotter",root)
    fastener=a._node("ShoeR00_TemporaryStrap",lock_pin)
    housing=a._node("ServicePort",guard)
    shell=a._node("BearingHalfLatch",guard)
    # Bearing cap starts on the actual rear wheel face. Avoid placing the
    # broken outer loom in the moving tyre or in the tread return path.
    a._pipe(guard,Vector3.ZERO,Vector3(-.017,0.,0.),.104,0)
    a._pipe(guard,Vector3(-.017,0.,0.),Vector3(-.024,0.,0.),.072,2)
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
    # Shoe face is 110.7 mm outboard of its bone, 53.6 x 82.4 mm.
    # All additional metal stays between its two rolling boundaries.
    a._box(lock_pin,Vector3(.003,0.,0.),Vector3(.006,.040,.065),8)
    a._box(lock_pin,Vector3(.006,.0,.003),Vector3(.005,.012,.055),0,Vector3(.20,0.,0.))
    a._box(fastener,Vector3(.005,.0,.0),Vector3(.008,.042,.047),11)
    a._box(fastener,Vector3(.010,.0,.0),Vector3(.005,.018,.052),4,Vector3(-.34,0.,0.))
    for v:float in [-1.,1.]:
        a._pipe(fastener,Vector3(.011,0.,v*.016),Vector3(.016,0.,v*.016),.010,10)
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
    var shoe:Transform3D=(rig.global_transform*rig.get_bone_global_pose(id_shoe)).orthonormalized()
    lock_pin.global_transform=shoe.translated_local(Vector3(.1107,0.,0.))
    shoe_position=lock_pin.global_position
    var clamped:=S.edge(t,32.346,32.414)
    var open:=separation(t)
    var engaged:=clamped*(1.-open)
    fastener.position=Vector3(.004,.0,.0)
    fastener.rotation.x=-.91*(1.-engaged)
    fastener.visible=t<BREAK_AT+.14
    shell.position=Vector3(-.036,.0,0.)
    shell.rotation.x=-1.24*(1.-engaged)+.23*open
    # Two separate loose strands, restrained only where the bridge sits.
    # Once the latch gives way the free ends draw an arc past that lip.
    for j in 2:
        var side:float=-1. if j==0 else 1.
        var start:=Vector3(-.538,.195,-.105+FACE.z)+Vector3(.0,.0,.009*side)
        var free:=Vector3(-.561,.183,.451).lerp(END,open)+Vector3(-.004,.011,.009)*side
        var u:=maxf(.0,t-BREAK_AT)
        free+=open*Vector3(-.021*sin(17.*u),.022*sin(20.*u),.036*sin(14.*u))*exp(-2.5*u)
        var end:=free.lerp(LUG+Vector3(-.005,.014,.007*side),engaged)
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
