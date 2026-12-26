## R2: the shoulders and the two leads have one Blender clock.
extends RefCounted
const Acting=preload("res://opening/cinema/performance.gd")
const TAKE:Animation=preload("res://opening/cinema/clips/R2_BenchHands.res")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Box=preload("res://opening/cinema/mend_box.gd")
const Wire=preload("res://opening/cinema/mend_wire.gd")
const Weld=preload("res://opening/cinema/mend_weld.gd")
const S=preload("res://opening/cinema/score.gd")
static func pos(index:int,at:float)->Vector3:return TAKE.position_track_interpolate(index,at)
static func spin(index:int,at:float)->Quaternion:return TAKE.rotation_track_interpolate(index,at)
static func plus(rig:Skeleton3D,key:StringName,q:Quaternion)->void:
    var k:=rig.find_bone(key)
    rig.set_bone_pose_rotation(k,rig.get_bone_pose_rotation(k)*q)
static func search(t:float,rig:Skeleton3D)->void:
    var at:=Beats.pace_time(t)
    if at<35.54:
        plus(rig,"ShoulderJointL",spin(14,at))
        plus(rig,"NeckPitch",spin(15,at))
    plus(rig,"ShoulderJointR",spin(20,at))
static func tidy(t:float,rig:Skeleton3D)->void:
    if t<S.REAR_DAMAGE_VIEW:plus(rig,"NeckPitch",spin(19,Beats.pace_time(t)))
var extra:Node3D
var other_jaws:Array[Node3D]=[]
var other_tubes:Array[MeshInstance3D]=[]
var cord:Node3D
var boot:Node3D
var wire:Array[MeshInstance3D]=[]
var contact_led:MeshInstance3D
var lock:Array[Node3D]=[]
var collars:Array[MeshInstance3D]=[]
var sorting:Node3D
func build(art)->void:
    extra=art.fine_mount.duplicate()
    extra.name="R2UpperCrimp"
    art.pieces.add_child(extra)
    for finger in art.pad_tips:other_jaws.append(extra.get_child(finger.get_index()))
    for color:int in [0,2,10,3]:
        other_tubes.append(art._disc_at(art.pieces,Vector3.ZERO,Vector3.ONE,color))
    for i in 2:
        collars.append(art._disc_at(art.pieces,Vector3.ZERO,Vector3.ONE,3))
    cord=art._node("ReelPowerFeed")
    boot=art._node("LockingJack",cord)
    art._ferrule(boot,-.013,.006,.022,10)
    art._ferrule(boot,-.027,-.012,.041,3)
    art._ferrule(boot,-.074,-.026,.040,2)
    art._ferrule(boot,-.083,-.073,.043,4)
    art._ferrule(boot,-.126,-.081,.024,0)
    for i in 4:art._ferrule(boot,-.092-.009*i,-.087-.009*i,.032-.001*i,1)
    art._batch_practicals(boot)
    contact_led=art._disc_at(boot,Vector3(-.020,0.,0.),Vector3(.043,.006,.043),5)
    contact_led.rotation.z=PI*.5
    for i in 15:
        wire.append(art._disc_at(cord,Vector3.ZERO,Vector3.ONE,3 if i==0 or i==14 else 0))
    for side:float in [-1.,1.]:
        var latch:Node3D=art._node("DockJaw")
        art._box(latch,Vector3(.0,-.014,0),Vector3(.034,.068,.017),2)
        art._box(latch,Vector3(.0,.016,-.003*side),Vector3(.034,.021,.024),4)
        art._box(latch,Vector3(.0,.018,-.017*side),Vector3(.029,.015,.005),1)
        art._batch_practicals(latch)
        lock.append(latch)
    sorting=art._node("LooseSleeves",art.supply)
    for i in 3:
        art._ferrule(sorting,-.073+.045*i,-.039+.045*i,.073,[3,2,4][i])
        art._ferrule(sorting,-.04+.045*i,-.031+.045*i,.053,1)
    art._batch_practicals(sorting)

static func line_between(node:Node3D,first:Vector3,last:Vector3,dia:float)->void:
    var v:=last-first
    if v.length_squared()<.0000001:node.hide();return
    node.show()
    node.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,v.normalized())).scaled_local(Vector3(dia,v.length()+.001,dia)),(first+last)*.5)
static func wrist(art,right:bool)->Transform3D:
    var rig:=art.cast.partner.get_meta("sera_crate_rig") as Skeleton3D
    return (rig.global_transform*rig.get_bone_global_pose(rig.find_bone("WristJointR" if right else "WristJointL"))).orthonormalized()
## The two clamps, held through the middle of the closed claws.
func jaws(art,active:bool,take:float)->void:
    art.fine_mount.visible=active
    extra.visible=active
    if not active:
        for n in other_tubes:n.hide()
        for n in collars:n.hide()
        for n in art.cylinders:n.hide()
        return
    for i in 2:
        var frame:=wrist(art,i==1)
        var pad:Node3D=art.fine_mount if i==0 else extra
        pad.global_transform=frame.translated_local(Vector3(0.,0.,Wire.LONG-.078))
        var group:Array=art.cylinders if i==0 else other_tubes
        var tips:Array=art.pad_tips if i==0 else other_jaws
        var cuts:=[.215,.285,.362,.418,Wire.LONG-.076]
        for j in 4:line_between(group[j],frame*Vector3(0.,0.,cuts[j]),frame*Vector3(0.,0.,cuts[j+1]),[.038,Wire.SHAFT,.030,.021][j])
        line_between(collars[i],frame*Vector3(0.,0.,.352),frame*Vector3(0.,0.,.372),.044)
        var span:=lerpf(.024,.01465,Wire.shut(take,i==1))
        for j in 2:tips[j].position=Vector3(span*(-1. if j==0 else 1.),0.,0.)

func power(art,t:float)->void:
    var at:=Beats.pace_time(t)
    var visible:bool=art.supply.visible and t>=S.BOX_CUT and t<62.56
    cord.visible=visible
    sorting.visible=t>=S.BOX_CUT and t<Beats.KIT_CUT
    for node in lock:node.visible=visible and (t<Beats.KIT_CUT or t>=Beats.SET_DOWN)
    if not visible:return
    var station:Transform3D=art.case_a.global_transform
    var pose:Transform3D=art.welder.global_transform
    var boxed:=Box.owns(t)
    var take:=Box.clock(t)
    boot.global_transform=Box.plug(take) if boxed else pose.translated_local(Box.TAIL)
    contact_led.visible=(not boxed or take>=Box.TURNED) and t<Beats.SET_DOWN
    var aim:=boot.global_basis.orthonormalized()
    var first:Vector3=art.supply.to_global(Vector3(-.29,.279,-.11))
    var end:=boot.to_global(Vector3(-.123,0.,0.))
    var prev:=first
    var low:=Vector3.DOWN*minf(.23,.47*first.distance_to(end))
    var entry:Vector3=first-art.supply.global_basis.x*.15+low
    # While the claw is behind the plug the lead drops out between its digits.
    var held:=1.-S.edge(take,Box.TURNED+.34,Box.TURNED+.96) if boxed else 0.
    var leave:=end-aim.x*lerpf(.128,.030,held)+aim.z*.260*held+low*(1.-.80*held)
    for i in 15:
        var pt:=first.bezier_interpolate(entry,leave,end,(i+1)/15.)
        line_between(wire[i],prev,pt,.018 if (i==0 or i==14) else .014)
        prev=pt
    if t>=Beats.SET_DOWN:
        var gap:=Acting.clamp_gap(at)
        for i in 2:
            lock[i].global_transform=pose.translated_local(Vector3(.116,-.016,gap if i==0 else -gap))
    if t<Beats.KIT_CUT:
        var seated:=S.edge(take,Box.DOCKED-.04,Box.DOCKED+.24) if boxed else 1.
        if Weld.owns(t):seated=1.-S.edge(Weld.clock(t),Weld.FREE-.26,Weld.FREE+.02)+S.edge(Weld.clock(t),Weld.HOME-.05,Weld.HOME+.22)
        var dock:=station.basis*Basis(Vector3.BACK,-.495)
        for i in 2:
            var side:=1. if i==0 else -1.
            # The jaws are hinged at the foot. Open, they lie out of the way.
            var fold:=Basis(Vector3.RIGHT,side*lerpf(1.62,0.,seated))
            lock[i].global_transform=Transform3D(dock*fold,station.origin+dock*(Vector3(.116,-.064,side*.055)+fold*Vector3(0.,.048,0.)))
        var roll:=S.edge(at,33.79,34.34)
        sorting.position=Vector3(-.076+.12*roll,.345-.04*roll,.09-.043*roll)
        sorting.rotation=Vector3(1.1*roll,.7,.21-.18*roll)
