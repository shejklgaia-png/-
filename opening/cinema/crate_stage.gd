## Crate's body for the hand-made takes: where the treads stand, how the hull
## sinks and leans on them, what the eye is on, and where each claw is. Angles
## are degrees in his own frame: x bends forward, y turns to his left, z leans
## to his right. "L" is the arm on his own right, as the bones are named. The
## claws go where the work is; shoulder and elbow follow. Nothing is remembered
## between frames.
extends RefCounted
const Model=preload("res://scripts/sera_crate_model.gd")
const Rescue=preload("res://opening/cinema/rescue.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const SIZE:=Model.R2_SCALE*Rescue.CRATE_OPENING_SCALE
const LOOP:=Model.R2_TREAD_LOOP_METERS*SIZE
## The arm as it hangs in the drawing, in metres of the film: shoulder to elbow
## and elbow to wrist in the plane of the hinge, and how far the wrist stands
## outside the shoulder along that hinge.
const UPPER:=Vector3(0.,-.067424,.056588)
const UPPER_LEN:=.088024
const FORE:=Vector3(0.,-.038529,.244417)
const FORE_LEN:=.247435
const SIDE_STEP:=.105957
const REACH:=.3493
const EASE:=.012
const STRETCH:=.3435         # what he reaches for without locking the elbow
const PADS:=.2456            # wrist to the middle of the closed pads
const GAUGE:=.318            # centre line to the middle of either tread
const NECK_YAW:=62.
const NECK_DOWN:=11.
const NECK_UP:=-14.

## One place he stands at: points and directions are his own, right, up from the
## ground, ahead.
class Stand:
    var root:Vector3
    var yaw:float
    var turn:Basis
    func _init(where:Vector3,degrees:float)->void:
        root=where
        yaw=degrees
        turn=Basis(Vector3.UP,deg_to_rad(degrees))
    func way(v:Vector3)->Vector3:
        return turn*Vector3(v.x,v.y,-v.z)
    func at(v:Vector3)->Vector3:
        return root+way(v)
    ## x along an axis, y as near to up as that allows.
    func along(axis:Vector3,up:Vector3)->Basis:
        var x:=way(axis).normalized()
        var y:=way(up).slide(x).normalized()
        return Basis(x,y,x.cross(y))
    ## A thing lying at a point: its own x and y axes given.
    func set_down(point:Vector3,axis:Vector3,up:Vector3)->Transform3D:
        return Transform3D(along(axis,up),at(point))
    ## The wrist behind pads that meet at a point.
    func claw(point:Vector3,ahead:Vector3,over:Vector3,deep:=PADS)->Transform3D:
        var z:=way(ahead).normalized()
        var y:=way(over).slide(z).normalized()
        return Transform3D(Basis(y.cross(z),y,z),at(point)-z*deep)
    ## The wrist itself at a point.
    func wrist(point:Vector3,ahead:Vector3,over:Vector3)->Transform3D:
        return claw(point,ahead,over,0.)

## A channel read with its quick to-and-fro taken out: whatever turns round in
## less than half a second is mostly gone, a single move keeps its place.
static func calm(rows:Array,s:float,reach_by:=.10)->Vector3:
    if rows.size()<2:return Keys.at(rows,s)
    return (Keys.at(rows,s-reach_by) as Vector3)*.25+(Keys.at(rows,s) as Vector3)*.5+(Keys.at(rows,s+reach_by) as Vector3)*.25

static func _ears_at(sheet:Dictionary,s:float)->Vector3:
    return calm(sheet.ears,s,.16)*.62 if sheet.has("ears") else Vector3.ZERO

## Everything but the claws, from one sheet of keyed rows:
##   root [s, world x 0 z]   turn [s, degrees]
##   lean [s, hull lean]     body [s, Vector3(sink, push, 0)]
##   look [s, world point]   face [s, lean added to the look]
##   ears [s, Vector3(right, left, 0)]
##   links: metres of tread already run at the start, where a link has its place
static func play(cast,sheet:Dictionary,s:float)->void:
    cast.partner.set_meta(&"staged_take",true)
    place(cast,Keys.at(sheet.root,s),Keys.at(sheet.turn,s),rolled(sheet.root,s)+float(sheet.get("links",0.)))
    var body:Vector3=calm(sheet.body,s) if sheet.has("body") else Vector3.ZERO
    hull(cast,calm(sheet.lean,s) if sheet.has("lean") else Vector3.ZERO,body.x,body.y)
    var face:Vector3=calm(sheet.face,s) if sheet.has("face") else Vector3.ZERO
    head(cast,toward(cast,Keys.at(sheet.look,s))+face)
    var ear:=ear_plan(sheet,s)
    ears(cast,ear.x,ear.y)

## Where a sheet has his ears, right and left. The tips trail the head by a
## couple of frames.
static func ear_plan(sheet:Dictionary,s:float)->Vector3:
    var drag:=(_aim(sheet,s)-_aim(sheet,s-.10))*.35
    return _ears_at(sheet,s)-Vector3(drag.x,drag.x,0.)

## The same without the treads: something else decides where he stands. The head
## is keyed in the hull's own frame, turned towards a world point by some part.
##   see [s, lean of the head]   seek [s, 0..1]   look [s, world point]
static func act(cast,sheet:Dictionary,s:float)->void:
    cast.partner.set_meta(&"staged_take",true)
    var body:Vector3=calm(sheet.body,s) if sheet.has("body") else Vector3.ZERO
    hull(cast,calm(sheet.lean,s) if sheet.has("lean") else Vector3.ZERO,body.x,body.y)
    var see:=calm(sheet.see,s,.08)
    var w:float=Keys.at(sheet.seek,s) if sheet.has("seek") else 0.
    head(cast,see.lerp(toward(cast,Keys.at(sheet.look,s)),w) if w>0. else see)
    var ear:=_ears_at(sheet,s)
    var drag:float=(Keys.at(sheet.see,s)-Keys.at(sheet.see,s-.10)).x*.35
    ears(cast,ear.x-drag,ear.y-drag)

## One claw from where the wrist is and which way the pads point, right, up and
## ahead on the hull, so that it goes where the hull goes.
## under: the pads go down past the plumb line and the back of the claw goes over
## with them. Held to the sky it would spin half round in a frame there.
static func arm(cast,side:String,wrist_at:Vector3,pads:Vector3,gap:float,under:=false)->float:
    var out:=1. if side=="L" else -1.
    var dip:=atan2(-pads.y,pads.z) if under else 0.
    pinch(cast,side,gap)
    return reach(cast,side,mount(cast.partner)*Transform3D(claw(Vector3(pads.x,pads.y,-pads.z),Vector3(-.14*out,.98*cos(dip),-.98*sin(dip))),Vector3(wrist_at.x,wrist_at.y,-wrist_at.z)))

## Metres run by the tread on his own right alone, where it stands or hangs.
## Every other bone stays as it is, the shed links on the ground among them.
static func spin(cast,metres:float)->void:
    var rig:=skeleton(cast)
    var drive:AnimationPlayer=cast.partner_treads
    var kept:=[]
    for i in rig.get_bone_count():kept.append(rig.get_bone_pose(i))
    var phase:=fposmod(float(cast.partner.get_meta("sera_crate_tread_phase",0.))+metres/LOOP,1.)
    drive.seek(phase*drive.current_animation_length,true,true)
    var ids:=_own_right(rig)
    var run:=[]
    for id:int in ids:run.append(rig.get_bone_pose(id))
    for i:int in kept.size():rig.set_bone_pose(i,kept[i])
    for k:int in ids.size():rig.set_bone_pose(ids[k],run[k])

## Hand every bone a take may have moved back to its rest.
static func release(cast)->void:
    if not cast.partner.has_meta(&"staged_take"):return
    cast.partner.remove_meta(&"staged_take")
    var rig:=skeleton(cast)
    for bone in ["BodyRoot","NeckYaw","NeckPitch"]:_rest(rig,bone)
    for side in ["L","R"]:
        for bone in ["ShoulderJoint","ElbowJoint","WristJoint","ClawUpperA","ClawUpperB","ClawLower","AntennaHinge"]:_rest(rig,bone+side)
        # The film keeps his idle claws this far closed.
        for digit in [["ClawUpperA",2.],["ClawUpperB",2.],["ClawLower",-3.48]]:
            _bend(rig,digit[0]+side,Basis(Vector3.RIGHT,deg_to_rad(digit[1])))

static func _rest(rig:Skeleton3D,bone:String)->void:
    var id:=rig.find_bone(bone)
    if id>=0:rig.reset_bone_pose(id)

static func _aim(sheet:Dictionary,s:float)->Vector3:
    var root:Vector3=Keys.at(sheet.root,s)
    var v:Vector3=facing(Keys.at(sheet.turn,s)).inverse()*(Keys.at(sheet.look,s)-root-Vector3(0.,.88,0.))
    var lean:Vector3=Keys.at(sheet.lean,s) if sheet.has("lean") else Vector3.ZERO
    return Vector3(rad_to_deg(atan2(-v.y,Vector2(v.x,v.z).length())),0.,0.)+lean

## Metres of tread that went by up to s, forwards counted as positive.
static func rolled(rows:Array,s:float)->float:
    var total:=0.
    for i in range(1,rows.size()):
        if s<=rows[i-1][0]:break
        var a:Vector3=rows[i-1][1]
        var b:Vector3=rows[i][1] if s>=rows[i][0] else Keys.at(rows,s)
        total+=a.distance_to(b)*(float(rows[i][2]) if rows[i].size()>2 and not rows[i][2] is String else 1.)
    return total

## A wrist path: rows of [s, Transform3D].
static func track(rows:Array,s:float)->Transform3D:
    var spots:=[]
    var ways:=[]
    for r:Array in rows:
        var t:Transform3D=r[1]
        spots.append([r[0],t.origin]+r.slice(2,3))
        ways.append([r[0],t.basis]+r.slice(2,3))
    return Transform3D(Keys.turn(ways,s),Keys.at(spots,s))

static func skeleton(cast)->Skeleton3D:
    return cast.partner.get_meta("sera_crate_rig") as Skeleton3D

static func facing(yaw:float)->Basis:
    return Basis(Vector3.UP,deg_to_rad(yaw))

## Treads on the ground. rolled: metres run since any fixed mark, for the links.
## In a turn the outer side runs forward and the inner one back.
static func place(cast,root:Vector3,yaw:float,rolled:float)->void:
    cast.partner.global_transform=Transform3D(facing(yaw),root)
    var drive:AnimationPlayer=cast.partner_treads
    var rig:=skeleton(cast)
    var arc:=deg_to_rad(yaw)*GAUGE
    var side:=[]
    for id in _own_right(rig):side.append([id])
    drive.seek(fposmod((rolled+arc)/LOOP,1.)*drive.current_animation_length,true,true)
    for link:Array in side:link.append(rig.get_bone_pose(link[0]))
    var phase:=fposmod((rolled-arc)/LOOP,1.)
    cast.partner.set_meta("sera_crate_tread_phase",phase)
    drive.seek(phase*drive.current_animation_length,true,true)
    for link:Array in side:rig.set_bone_pose(link[0],link[1])

static func _own_right(rig:Skeleton3D)->Array:
    if not rig.has_meta(&"own_right_links"):
        var ids:=[]
        for i in rig.get_bone_count():
            var name:=rig.get_bone_name(i)
            if name.begins_with("ShoeL") or name.begins_with("TrackRoadRollerL") or name in ["RearWheelL","FrontWheelL","UpperRollerL"]:ids.append(i)
        rig.set_meta(&"own_right_links",ids)
    return rig.get_meta(&"own_right_links")

## The hull on its treads. sink: metres down; push: metres forward.
static func hull(cast,lean:Vector3,sink:=0.,push:=0.)->void:
    var rig:=skeleton(cast)
    var id:=rig.find_bone("BodyRoot")
    var rest:=rig.get_bone_rest(id)
    rig.set_bone_pose_position(id,rest.origin+Vector3(0.,-sink,push)/SIZE)
    rig.set_bone_pose_rotation(id,(rest.basis*_lean(lean)).get_rotation_quaternion())

## What is bolted to his back hangs from this: his standing frame, moved the way
## the hull is moved on its treads now.
static func mount(crate:Node3D)->Transform3D:
    var stand:=crate.global_transform.orthonormalized()
    if not crate.has_meta(&"staged_take"):return stand
    var rig:=crate.get_meta("sera_crate_rig") as Skeleton3D
    var id:=rig.find_bone("BodyRoot")
    return (rig.global_transform*rig.get_bone_global_pose(id)*rig.get_bone_global_rest(id).affine_inverse()*rig.global_transform.affine_inverse()*stand).orthonormalized()

## The same hull as a frame, without the actor: the world place of points given
## as right, up, ahead on the upright hull.
static func carriage(root:Vector3,yaw:float,lean:Vector3,sink:=0.,push:=0.)->Transform3D:
    var pivot:=Vector3(0.,.161028,-.013352)
    var rig:=Transform3D(facing(yaw)*Basis(Vector3.UP,PI),root)
    var turn:=_lean(lean)
    var moved:=rig*Transform3D(turn,pivot+Vector3(0.,-sink,push)-turn*pivot)
    return Transform3D(Basis(-moved.basis.x,moved.basis.y,moved.basis.z),moved.origin)

## In the rig +z is ahead and +x is his left.
static func _lean(a:Vector3)->Basis:
    return Basis(Vector3.UP,deg_to_rad(a.y))*Basis(Vector3.BACK,deg_to_rad(a.z))*Basis(Vector3.RIGHT,deg_to_rad(a.x))

static func head(cast,lean:Vector3)->void:
    var rig:=skeleton(cast)
    _bend(rig,"NeckYaw",Basis(Vector3.UP,deg_to_rad(_within(lean.y,-NECK_YAW,NECK_YAW)))*Basis(Vector3.BACK,deg_to_rad(clampf(lean.z,-9.,9.))))
    _bend(rig,"NeckPitch",Basis(Vector3.RIGHT,deg_to_rad(_within(lean.x,NECK_UP,NECK_DOWN))))

## An angle kept between its stops. The last few degrees before a stop go by
## slower and slower: a neck neither runs into one nor leaves it in one frame.
static func _within(a:float,least:float,most:float,soft:=6.)->float:
    if a>most-soft:return most if a>=most+soft else a-pow(a-most+soft,2.)/(4.*soft)
    if a<least+soft:return least if a<=least-soft else a+pow(least+soft-a,2.)/(4.*soft)
    return a

## The lean that puts the eye on a world point from the hull as it stands.
static func toward(cast,point:Vector3)->Vector3:
    var rig:=skeleton(cast)
    var id:=rig.find_bone("NeckYaw")
    var hull_way:=(rig.global_basis*rig.get_bone_global_pose(rig.get_bone_parent(id)).basis).orthonormalized()
    var eye:Vector3=rig.global_transform*(rig.get_bone_global_pose(id)*Vector3(0.,.10,0.))
    var v:=hull_way.inverse()*(point-eye)
    return Vector3(rad_to_deg(atan2(-v.y,Vector2(v.x,v.z).length())),rad_to_deg(atan2(v.x,v.z)),0.)

## Ears. Zero stands up; positive lays them back.
static func ears(cast,right:float,left:float)->void:
    var rig:=skeleton(cast)
    _bend(rig,"AntennaHingeL",Basis(Vector3.RIGHT,-deg_to_rad(right)))
    _bend(rig,"AntennaHingeR",Basis(Vector3.RIGHT,-deg_to_rad(left)))

static func _bend(rig:Skeleton3D,bone:String,turn:Basis)->void:
    var id:=rig.find_bone(bone)
    if id>=0:rig.set_bone_pose_rotation(id,(rig.get_bone_rest(id).basis*turn).get_rotation_quaternion())

## A point in his own frame: right, up from the ground, ahead.
static func spot(cast,at:Vector3)->Vector3:
    return cast.partner.global_position+cast.partner.global_basis.orthonormalized()*Vector3(at.x,at.y,-at.z)

static func way(cast,v:Vector3)->Vector3:
    return cast.partner.global_basis.orthonormalized()*Vector3(v.x,v.y,-v.z)

static func shoulder(cast,side:String)->Vector3:
    var rig:=skeleton(cast)
    return rig.global_transform*rig.get_bone_global_pose(rig.find_bone("ShoulderJoint"+side)).origin

static func wrist(cast,side:String)->Transform3D:
    var rig:=skeleton(cast)
    return (rig.global_transform*rig.get_bone_global_pose(rig.find_bone("WristJoint"+side))).orthonormalized()

## A claw frame from what it does: ahead is the way the pads point, over is the
## way the pair of upper digits lies from the single lower one.
static func claw(ahead:Vector3,over:Vector3)->Basis:
    var z:=ahead.normalized()
    var y:=over.slide(z).normalized()
    return Basis(y.cross(z),y,z)

## Where the wrist belongs for pads that close on a point.
static func behind(point:Vector3,frame:Basis,deep:=PADS)->Transform3D:
    return Transform3D(frame,point-frame.z*deep)

## He leans in, over treads that stay where they are, when a claw has further to
## go than the arm is long. goals: [side, wrist]. most: metres.
static func lean_in(cast,goals:Array,most:=.045)->void:
    var rig:=skeleton(cast)
    var ahead:=way(cast,Vector3(0.,0.,1.))
    var need:=0.
    for g:Array in goals:
        var ray:Vector3=(g[1] as Transform3D).origin-shoulder(cast,g[0])
        var far:=ray.dot(ahead)
        var short:=far-sqrt(maxf(.0004,STRETCH*STRETCH-ray.length_squared()+far*far))
        need+=pow((short+sqrt(short*short+.00012))*.5,2.)
    var id:=rig.find_bone("BodyRoot")
    rig.set_bone_pose_position(id,rig.get_bone_pose_position(id)+Vector3(0.,0.,most*tanh(sqrt(need)/most)/SIZE))

## Two rigid links to the wrist. The elbow stands out where the forearm lines
## up best with the claw; bias, in his own frame, pulls it elsewhere.
static func reach(cast,side:String,goal:Transform3D,bias:=Vector3.ZERO,w:=1.)->float:
    var pole:=way(cast,Vector3(.40 if side=="L" else -.40,-.10,0.)+bias)-goal.basis.z
    var rig:=skeleton(cast)
    var ids:=[rig.find_bone("ShoulderJoint"+side),rig.find_bone("ElbowJoint"+side),rig.find_bone("WristJoint"+side)]
    var kept:=[]
    if w<1.:
        for id in ids:kept.append(rig.get_bone_pose_rotation(id))
    var from:=shoulder(cast,side)
    var ray:=goal.origin-from
    var miss:=maxf(0.,ray.length()-REACH)
    # The elbow straightens over the last centimetre, not in one frame.
    var span:=clampf(ray.length(),.05,REACH)
    var near:=EASE-absf(ray.length()-REACH)
    if near>0.:span=minf(span,(REACH if ray.length()>REACH else ray.length())-near*near/(4.*EASE))
    var toward_goal:=ray.normalized()
    var bent:=pole.slide(toward_goal).normalized()
    # Both links move in one plane, and the wrist stands to the side of the
    # shoulder along the hinge that is square to it. Turn that plane until the
    # step and what is left of the way end at the goal.
    var step:=SIDE_STEP*(-1. if side=="L" else 1.)
    var tilt:=asin(clampf(step/span,-.95,.95))
    var square:=toward_goal.cross(bent).normalized()
    var hinge:=square*cos(tilt)+toward_goal*sin(tilt)
    var axis:=toward_goal*cos(tilt)-square*sin(tilt)
    span=clampf(span*cos(tilt),FORE_LEN-UPPER_LEN+.004,FORE_LEN+UPPER_LEN)
    var along:=(UPPER_LEN*UPPER_LEN-FORE_LEN*FORE_LEN+span*span)/(2.*span)
    var off:=sqrt(maxf(0.,UPPER_LEN*UPPER_LEN-along*along))
    var elbow:=axis*along+bent*off
    var fore:=(axis*span-elbow).normalized()
    var first:=_link(hinge,elbow.normalized())*_link(Vector3.RIGHT,UPPER.normalized()).inverse()
    var second:=_link(hinge,fore)*_link(Vector3.RIGHT,FORE.normalized()).inverse()
    _world(rig,ids[0],first)
    _world(rig,ids[1],second)
    _world(rig,ids[2],goal.basis)
    for i in kept.size():
        rig.set_bone_pose_rotation(ids[i],(kept[i] as Quaternion).slerp(rig.get_bone_pose_rotation(ids[i]),w))
    return miss

## A link lying along a direction, square to its hinge.
static func _link(hinge:Vector3,lies:Vector3)->Basis:
    return Basis(hinge,lies.cross(hinge),lies)

static func _world(rig:Skeleton3D,id:int,basis:Basis)->void:
    var parent:=(rig.global_basis*rig.get_bone_global_pose(rig.get_bone_parent(id)).basis).orthonormalized()
    rig.set_bone_pose_rotation(id,(parent.inverse()*basis).orthonormalized().get_rotation_quaternion())

## Claws that hold nothing: carried in front of him, a hand's breadth apart and
## never quite still. lift: metres; ready: 0 slack .. 1 open for work.
static func at_rest(cast,s:float,lift:=0.,ready:=0.)->void:
    var hung:=mount(cast.partner)
    var sway:=.006*sin(TAU*s/2.6)
    for side in ["L","R"]:
        var out:=1. if side=="L" else -1.
        var ahead:=Vector3(-.17*out,-.07+lift*2.2,-.98)
        reach(cast,side,hung*Transform3D(claw(ahead,Vector3(-.14*out,.98,0.)),Vector3(.459*out,.509+lift+sway*out,-.132)))
        pinch(cast,side,.088+.07*ready)

## Degrees a digit turns to bring its hooked tip this far from the middle of the
## claw: first the inner corner of the tip leads, then the outer one.
static func _shut(off:float)->float:
    var way_in:=.0578-off
    return minf(rad_to_deg(asin(clampf(way_in/.1574,-.5,.45)))-6.15,rad_to_deg(asin(clampf(way_in/.20955,-.5,.45)))-1.31)

## Pads this far apart, half on either side of the middle of the claw.
## slip: moves the closing line towards the upper pair.
static func pinch(cast,side:String,gap:float,slip:=0.)->void:
    var rig:=skeleton(cast)
    var up:=_shut(gap*.5+slip)
    var low:=_shut(gap*.5-slip)
    for digit in ["ClawUpperA","ClawUpperB"]:_bend(rig,digit+side,Basis(Vector3.RIGHT,deg_to_rad(up)))
    _bend(rig,"ClawLower"+side,Basis(Vector3.RIGHT,-deg_to_rad(low)))
