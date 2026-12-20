## R2: the shoulders and the two leads have one Blender clock.
extends RefCounted
const Acting=preload("res://opening/cinema/performance.gd")
const TAKE:Animation=preload("res://opening/cinema/clips/R2_BenchHands.res")
const Beats=preload("res://opening/cinema/story_beats.gd")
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
static func splice(cast,rig:Skeleton3D,t:float)->void:
    var at:=Beats.pace_time(t)
    cast.partner.global_transform=Transform3D(Basis(Vector3.UP,2.254965),pos(5,at))
    cast.partner_treads.seek(.187*cast.partner_treads.current_animation_length,true,true)
    for j:int in [6,10]:
        for k:int in range(j,j+3):
            var idx:=rig.find_bone(TAKE.track_get_path(k).get_name(0))
            rig.set_bone_pose_rotation(idx,rig.get_bone_rest(idx).basis.get_rotation_quaternion()*spin(k,at))
        var pressure:=pos(j+3,at)
        var side:="L" if j==6 else "R"
        for digit in ["ClawUpperA","ClawUpperB"]:cast._joint_local(rig,digit+side,Vector3.RIGHT,pressure.x)
        cast._joint_local(rig,"ClawLower"+side,Vector3.RIGHT,pressure.y)
var extra:Node3D
var other_jaws:Array[Node3D]=[]
var other_tubes:Array[MeshInstance3D]=[]
var cord:Node3D
var boot:Node3D
var feeder:Node3D
var wire:Array[MeshInstance3D]=[]
var supply_tubes:Array[MeshInstance3D]=[]
var contact_led:MeshInstance3D
var lock:Array[Node3D]=[]
var collars:Array[MeshInstance3D]=[]
var sorting:Node3D
var fingers:Array[Node3D]=[]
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
    feeder=art._node("PlugManipulator",cord)
    for i in 5:supply_tubes.append(art._disc_at(feeder,Vector3.ZERO,Vector3.ONE,[0,2,3,1,2][i]))
    for side:float in [-1.,1.]:
        var finger:Node3D=art._node("LockTong",feeder)
        fingers.append(finger)
        art._box(finger,Vector3(0.,-.011*side,-.017),Vector3(.025,.012,.055),2)
        art._box(finger,Vector3(0.,-.004*side,.006),Vector3(.024,.016,.023),4)
        art._box(finger,Vector3(0.,-.014*side,.006),Vector3(.021,.005,.021),0)
        art._box(finger,Vector3(0.,-.017*side,-.041),Vector3(.020,.025,.021),1)
        art._batch_practicals(finger)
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
func jaws(art,active:bool,at:float)->void:
    art.fine_mount.visible=active
    extra.visible=active
    if not active:
        for n in other_tubes:n.hide()
        for n in collars:n.hide()
        for n in art.cylinders:n.hide()
        return
    var scar:Node3D=art.scar_shin
    var normal:=scar.global_basis.orthonormalized()
    var pinch:=pos(2,at)
    for i in 2:
        var frame:=wrist(art,i==1)
        var pad:Node3D=art.fine_mount if i==0 else extra
        var start:=frame*Vector3(.0,.0,.146)
        var end:=scar.to_global(pos(3+i,at))
        var tilt:float=(-.46 if i else .46)*(1.-S.edge(at,44.40,45.07))
        var tool:=normal*Basis(Vector3.UP,tilt)
        var socket:=end-tool.z*.078
        pad.global_transform=Transform3D(tool,socket)
        var group:Array=art.cylinders if i==0 else other_tubes
        var tips:Array=art.pad_tips if i==0 else other_jaws
        for j in 4:line_between(group[j],start.lerp(socket,j*.25),start.lerp(socket,(j+1)*.25),.040-.0064*j)
        line_between(collars[i],start.lerp(socket,.69),start.lerp(socket,.718),.032)
        var span:=lerpf(.024,.01465,pinch[i])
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
    var tip:=pose*Vector3(-.18,0.,0.)
    var status:=pos(17,at)
    var ready:=1. if t>=Beats.KIT_CUT else status.y
    var supply:Node3D=art.supply
    var jack:Vector3=tip
    if at<38.12:jack=(station*pos(16,at)).lerp(tip,ready)
    var aim:=station.basis*Basis(Vector3.BACK,-.202)
    if ready>.999:aim=pose.basis
    elif ready>.001:aim=aim.slerp(pose.basis,ready)
    boot.global_transform=Transform3D(aim,jack)
    contact_led.visible=ready>.98 and t<Beats.SET_DOWN
    var first:Vector3=supply.to_global(Vector3(-.29,.279,-.11))
    var end:=boot.to_global(Vector3(-.123,0.,0.))
    var prev:=first
    var low:=Vector3.DOWN*minf(.23,.47*first.distance_to(end))
    var entry:=first-supply.global_basis.x*.15+low
    var leave:=end-aim.x*.128+low
    for i in 15:
        var pt:=first.bezier_interpolate(entry,leave,end,(i+1)/15.)
        line_between(wire[i],prev,pt,.018 if (i==0 or i==14) else .014)
        prev=pt
    feeder.visible=at>35.58 and at<39.76
    if feeder.visible:
        var base:=wrist(art,true)*Vector3(0.,0.,.146)
        var to:=boot.to_global(Vector3(-.055,0.,0.))+station.basis*pos(18,at)
        var extend:=S.hold(at,35.58,36.17,39.00,39.76)
        to=base.lerp(to,extend)
        var z:=(to-base).slide(aim.x).normalized()
        if z.length_squared()<.001:z=aim.z
        var basis:=Basis(aim.x,z.cross(aim.x).normalized(),z)
        for i in 2:
            var side:=1. if i==0 else -1.
            var half_gap:=lerpf(.061,.0365,status.x)
            fingers[i].global_transform=Transform3D(basis,to+basis.y*side*half_gap-basis.z*.006)
        var back:=to-z*.046
        for i in 5:line_between(supply_tubes[i],base.lerp(back,i*.2),base.lerp(back,(i+1)*.2),.046-.005*i)
    if t>=Beats.SET_DOWN:
        var gap:=Acting.clamp_gap(at)
        for i in 2:
            lock[i].global_transform=pose.translated_local(Vector3(.116,-.016,gap if i==0 else -gap))
    if t<Beats.KIT_CUT:
        var seated:=status.z*(1.-S.edge(t,29.21,29.27)+S.edge(t,30.99,31.09))
        var dock:=station.basis*Basis(Vector3.BACK,-.495)
        for i in 2:
            var side:=1. if i==0 else -1.
            lock[i].global_transform=Transform3D(dock,station.origin+dock*Vector3(.116,-.016,side*lerpf(.085,.055,seated)))
        var roll:=S.edge(at,33.79,34.34)
        sorting.position=Vector3(-.076+.12*roll,.345-.04*roll,.09-.043*roll)
        sorting.rotation=Vector3(1.1*roll,.7,.21-.18*roll)
