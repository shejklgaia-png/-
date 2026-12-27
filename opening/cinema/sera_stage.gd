## Sera's body for the hand-made takes, set from what each part is doing in the
## yard: where the pelvis is, which way the trunk leans, where both soles stand,
## what the eyes are on and what the hand has hold of. Angles are degrees in the
## frame she is facing: x bends forward, y turns to her left, z leans to her
## right. Nothing remembers the previous frame.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stops=preload("res://opening/cinema/joint_limits.gd")
const Run=preload("res://opening/cinema/run_cycle.gd")
const SOLE:=Run.SOLE
const TOE:=Run.TOE
const HEEL:=.196             # rear edge of the sole, the first contact of a walk

static func facing(yaw:float)->Basis:
    return Basis(Vector3.UP,deg_to_rad(yaw))

static func bend(way:Basis,lean:Vector3)->Basis:
    return way*Basis(Vector3.UP,deg_to_rad(lean.y))*Basis(Vector3.BACK,-deg_to_rad(lean.z))*Basis(Vector3.RIGHT,-deg_to_rad(lean.x))

static func bone(cast,name:StringName)->Node3D:
    return cast.bones[name] as Node3D

## Pelvis, abdomen and chest. Every lean is measured from upright, not from the
## part below it, so a bow can be read straight off the keys.
static func trunk(cast,hips:Vector3,yaw:float,waist:Vector3,torso:Vector3,chest:Vector3)->void:
    var way:=facing(yaw)
    cast.player.global_transform=Transform3D(way,Vector3(hips.x,0.,hips.z))
    cast.rig.transform=Transform3D.IDENTITY
    var pelvis:=bone(cast,&"Waist")
    pelvis.global_transform=Transform3D(bend(way,waist),hips)
    bone(cast,&"Torso").global_basis=bend(way,torso)
    bone(cast,&"Chest").global_basis=bend(way,chest)

## The same with the pelvis set by itself: a deep bow comes from the back while
## the seat stays level, a hard pull lays the whole of her back.
static func sit(cast,hips:Vector3,yaw:float,seat:Vector3,chest:Vector3)->void:
    trunk(cast,hips,yaw,seat,seat.lerp(chest,.62),chest)

## The neck shares the turn of the head; the head keeps inside its collar.
## She never tips it to a side: what she thinks of a thing is not to be read there.
static func head(cast,yaw:float,lean:Vector3)->void:
    var way:=facing(yaw)
    lean.z=0.
    var neck:=bone(cast,&"Neck")
    var face:=bone(cast,&"Head")
    neck.position=cast.Rig.D02_CHEST_TO_NECK
    face.position=cast.Rig.D02_NECK_TO_HEAD
    var collar:=bone(cast,&"Chest").global_basis.orthonormalized().get_rotation_quaternion()
    var aim:=bend(way,lean).get_rotation_quaternion()
    neck.global_basis=Basis(collar.slerp(aim,.42))*Basis(Vector3.RIGHT,cast.Rig.D02_NECK_ANGLE*.58)
    face.global_basis=Basis(aim)
    Stops.euler(face,Stops.HEAD_MIN,Stops.HEAD_MAX)

## Degrees that put the visor on a point, for the same frame as the leans.
static func toward(cast,yaw:float,point:Vector3)->Vector3:
    var v:=facing(yaw).inverse()*(point-bone(cast,&"Head").global_position)
    return Vector3(rad_to_deg(atan2(-v.y,Vector2(v.x,v.z).length())),rad_to_deg(atan2(-v.x,-v.z)),0.)

## A look that goes from one point to the next: rows of [s, point]. The head
## turns through the angle between them at one pace, however near a line drawn
## from the one to the other would come to the face.
static func gaze(cast,yaw:float,rows:Array,s:float)->Vector3:
    return Keys.at(rows.map(func(r):return [r[0],toward(cast,yaw,r[1])]+r.slice(2)),s)

## Ankle of a boot standing on its mark. peel: heel off the ground over the toe
## edge. strike: toe still up over the heel edge. Degrees, both positive.
static func planted(mark:Vector3,yaw:float,peel:=0.,strike:=0.)->Transform3D:
    var turned:=facing(yaw)
    var a:=-deg_to_rad(peel) if peel>0. else deg_to_rad(strike)
    var edge:=-TOE if peel>0. else HEEL
    var off:=Vector3(0.,SOLE,-edge)
    off=Basis(Vector3.RIGHT,a)*off+Vector3(0.,0.,edge)
    return Transform3D(turned*Basis(Vector3.RIGHT,a),Vector3(mark.x,S.FLOOR,mark.z)+turned*off)

## A boot turned on the ball of the foot, its heel carried round.
static func swivelled(mark:Vector3,yaw:float,by:float,peel:=0.)->Transform3D:
    var toe:=mark-facing(yaw).z*TOE
    return planted(toe+facing(yaw+by).z*TOE,yaw+by,peel)

## A boot set by hand: rows of [s, Vector3(x, lift, z), Vector3(yaw, peel, 0)].
## Between two rows with the same mark it stands there, turning over its toe
## edge or, with a negative peel, over its heel.
static func boot(rows:Array,s:float)->Transform3D:
    var at:Vector3=Keys.at(rows.map(func(r):return [r[0],r[1]]+r.slice(3)),s)
    var turn:Vector3=Keys.at(rows.map(func(r):return [r[0],r[2]]+r.slice(3)),s)
    var ankle:=planted(at,turn.x,maxf(0.,turn.y),maxf(0.,-turn.y))
    ankle.origin.y+=at.y
    return ankle

## How far the lowest corner of a part is under the ground.
static func _sunk(cast,part:String)->float:
    var known:Dictionary=cast.get_meta(&"stage_corners",{})
    if not known.has(part):
        known[part]=_corners(cast.rig.find_child(part,true,false) as Node3D)
        cast.set_meta(&"stage_corners",known)
    var node:=known[part][0] as Node3D
    var place:=node.global_transform
    var low:=INF
    for p:Vector3 in known[part][1]:low=minf(low,(place*p).y)
    return S.FLOOR-low

## The corners that can ever be the lowest one, in the part's own frame.
static func _corners(node:Node3D)->Array:
    var all:=PackedVector3Array()
    for mesh:MeshInstance3D in node.find_children("D02_legs__*","MeshInstance3D",true,false):    # what she wears
        var at:=node.global_transform.affine_inverse()*mesh.global_transform
        if mesh.mesh:all.append_array(at*mesh.mesh.get_faces())
    var kept:={}
    for i in 240:
        var y:=1.-(i+.5)/120.
        var way:=Vector3(sqrt(1.-y*y)*cos(i*2.399963),y,sqrt(1.-y*y)*sin(i*2.399963))
        var far:=Vector3.ZERO
        var most:=-INF
        for p in all:
            if p.dot(way)>most:
                most=p.dot(way)
                far=p
        kept[far]=true
    return [node,PackedVector3Array(kept.keys())]

## set_down: "L" or "R", the boot of the leg she kneels on. It stands behind her
## on its toe edge, past any pitch a step has, and nothing here corrects it.
static func _stand(cast,left:Transform3D,right:Transform3D,set_down:="")->void:
    var pelvis:=bone(cast,&"Waist").global_basis.orthonormalized()
    for chain:Array in cast.rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        var side:="R" if (chain[5] as Node3D).name==&"Foot_R" else "L"
        var goal:=right if side=="R" else left
        if side==set_down:Run.fit(cast,chain,goal,true)
        else:
            goal=_room(goal,Transform3D(pelvis,(chain[0] as Node3D).global_position))
            Run.fit(cast,chain,goal)
            # The rounded nose of the boot reaches lower than its toe edge.
            var under:=_sunk(cast,"Foot_"+side)-.005
            if under>0.:Run.fit(cast,chain,Transform3D(goal.basis,goal.origin+Vector3.UP*under))

## The same, and a knee that is set down lies on the ground, not in it: the
## pelvis comes up by what the kneecap would sink.
static func legs(cast,left:Transform3D,right:Transform3D,set_down:="")->void:
    _stand(cast,left,right,set_down)
    if set_down.is_empty():return
    for i in 2:
        var under:=_sunk(cast,"SPLIT_D02_Knee_"+set_down)-.002
        if under<=0.:return
        bone(cast,&"Waist").global_position.y+=under
        _stand(cast,left,right,set_down)

const THIGH:=.24624
const SHIN:=.56922
## Degrees by which a knee or a hip would pass its stop with the ankle here.
static func _tight(hip:Transform3D,ankle:Vector3)->float:
    var v:=hip.basis.inverse()*(ankle-hip.origin)
    var d:=v.length()
    var raised:=rad_to_deg(atan2(-v.z,-v.y)+acos(clampf((THIGH*THIGH+d*d-SHIN*SHIN)/(2.*THIGH*maxf(d,.001)),-1.,1.)))+8.13
    # Folded too far or raised too far, whichever is worse: one has to pass into
    # the other without a step, or the search stops where they meet.
    return maxf(raised-(Stops.HIP_SWING-1.),(Run.FOLD+.003-d)*400.)

static func _over_toe(flat:Basis,pitch:float,toe:Vector3)->Transform3D:
    var turned:=flat*Basis(Vector3.RIGHT,pitch)
    return Transform3D(turned,toe-turned*Vector3(0.,-SOLE,-TOE))

## Where the leg has no room for this boot: a standing one turns over its own
## toe edge, the heel lower for a folded knee and higher for a long stride. A
## free one also passes closer to the ground and later under the hip. Each of
## these begins from nothing where the one before it is used up, and begins to
## give before the stop is reached, so that no boot is ever in one place now and
## in another a frame later.
const NEAR_FOLD:=9.          # what _tight counts, and metres for a long stride
const NEAR_END:=.014
static func _room(goal:Transform3D,hip:Transform3D)->Transform3D:
    var past:=func(t:Transform3D)->float:return t.origin.distance_to(hip.origin)-Run.EXTEND+.004
    var tight:=func(t:Transform3D)->float:return _tight(hip,t.origin)
    var long:float=past.call(goal)
    var fold:float=tight.call(goal)
    if long<=-NEAR_END and fold<=-NEAR_FOLD:return goal
    var frame:=goal.basis.orthonormalized()
    var a:=asin(clampf(-frame.z.y,-1.,1.))
    var flat:=frame*Basis(Vector3.RIGHT,-a)
    var toe:=goal.origin+frame*Vector3(0.,-SOLE,-TOE)
    var heel:=goal.origin+frame*Vector3(0.,-SOLE,HEEL)
    if long>-NEAR_END:
        # The higher the toe already is, the less of this is left to do.
        var near:=.95*(1.-smoothstep(S.FLOOR+.010,S.FLOOR+.060,toe.y))
        return _reach(func(u:float)->Transform3D:return _over_toe(flat,a-near*u,toe),past,_give(long,NEAR_END))
    var aim:=_give(fold,NEAR_FOLD)
    var clear:=maxf(0.,minf(toe.y,heel.y)-S.FLOOR-.004)
    var result:=goal
    if a<0.:result=_reach(func(u:float)->Transform3D:return _over_toe(flat,a*(1.-u),toe),tight,aim)
    var low:=result
    if tight.call(low)>aim+.01:result=_reach(func(u:float)->Transform3D:return Transform3D(low.basis,low.origin+Vector3.DOWN*clear*u),tight,aim)
    var late:=result
    if tight.call(late)>aim+.01:result=_reach(func(u:float)->Transform3D:return Transform3D(late.basis,late.origin+flat.z*minf(.30,clear*4.)*u),tight,aim)
    return result

## How near a stop a joint may still be when it would go there, or past it, at
## x: up to the last stretch as it is, and never beyond.
static func _give(x:float,stretch:float)->float:
    if x<=-stretch:return x
    return 0. if x>=stretch else x-pow(x+stretch,2.)/(4.*stretch)

## The least change along one correction that brings the joint to aim, or as much
## of it as helps.
static func _reach(way:Callable,over:Callable,aim:=0.)->Transform3D:
    var near:=0.
    var best:=0.
    var least:float=over.call(way.call(0.))
    if least<=aim:return way.call(0.)
    for n in range(1,9):
        var u:=n/8.
        var now:float=over.call(way.call(u))
        if now<=aim:
            var far:=u
            for i in 12:
                var mid:=(near+far)*.5
                if over.call(way.call(mid))<=aim:far=mid
                else:near=mid
            return way.call(far)
        if now<least:
            least=now
            best=u
        near=u
    # Nothing satisfies it: the closest there is, found to a hair.
    var from:=maxf(0.,best-.125)
    var to:=minf(1.,best+.125)
    for i in 12:
        var one:=lerpf(from,to,1./3.)
        var two:=lerpf(from,to,2./3.)
        if float(over.call(way.call(one)))<float(over.call(way.call(two))):to=two
        else:from=one
    return way.call((from+to)*.5)

## grip: transform of the hand itself. pole: where the elbow points.
## free lets the wrist fall back into line with the forearm.
static func hand(cast,grip:Transform3D,pole:Vector3,w:=1.,free:=0.,roll:=Stops.WRIST_ROLL)->void:
    cast._wrist(grip.origin,grip.basis.orthonormalized(),pole,w,free)
    Stops.arm(cast.bones,roll)

## A hand that has hold of something: the elbow goes where the forearm need not
## twist to meet it.
static func hold(cast,grip:Transform3D,free:=0.)->void:
    var ray:=grip.origin-bone(cast,&"UpperArm_R").global_position
    hand(cast,grip,ray.cross(grip.basis.y),1.,free)

# What of her open hand can touch a face it lies on, in the frame of the hand.
const PALM:=[Vector3(-.02,-.04,.07),Vector3(-.02,-.04,-.07),Vector3(.115,-.055,-.125),Vector3(.11,-.04,.07),
    Vector3(.25,-.012,.07),Vector3(.29,-.02,.03),Vector3(.28,-.021,-.03),Vector3(.26,-.012,-.07)]

## Her open palm laid on a face. spot: a point of it, up: out of it, way: how
## the fingers lie. off: metres the hand still is from it. A wrist bends back
## only so far: what it cannot give, the heel of the hand gives, off the face.
static func palm(cast,spot:Vector3,up:Vector3,way:Vector3,off:=0.)->void:
    var y:=up.normalized()
    var x:=way.slide(y).normalized()
    var grip:=Transform3D(Basis(x,y,x.cross(y)),spot+y*(.060+off*.6)-x*(.150+off*.8))
    for n in 3:
        hold(cast,grip)
        var there:=bone(cast,&"Hand_R").global_transform.orthonormalized()
        var low:=INF
        for p:Vector3 in PALM:low=minf(low,(there*p-spot).dot(y))
        grip.origin+=y*(off*.6-low)

## An arm that holds nothing. swing: degrees forward from hanging, out: away from
## the ribs, elbow: fold, turn: palm. Measured from the chest.
static func loose(cast,swing:float,out:float,elbow:float,turn:=0.,wrist:=0.)->void:
    var chest:=bone(cast,&"Chest").global_basis.orthonormalized()
    var a:=deg_to_rad(swing)
    var b:=deg_to_rad(out)
    var c:=deg_to_rad(swing+elbow)
    var upper:=chest*Vector3(sin(b),-cos(b)*cos(a),-cos(b)*sin(a))
    var inward:=b-deg_to_rad(elbow)*.16
    var fore:=chest*Vector3(sin(inward),-cos(inward)*cos(c),-cos(inward)*sin(c))
    var pole:=upper.cross(fore)
    if pole.length_squared()<.0001:pole=chest.x
    pole=pole.normalized()
    var first:=Basis(upper,pole,upper.cross(pole)).orthonormalized()
    var second:=Basis(fore,pole,fore.cross(pole)).orthonormalized()
    bone(cast,&"UpperArm_R").global_basis=first
    bone(cast,&"Forearm_R").global_basis=second
    bone(cast,&"Hand_R").global_basis=second*Basis(Vector3.RIGHT,deg_to_rad(turn))*Basis(Vector3.UP,deg_to_rad(wrist))
    Stops.arm(cast.bones)

## An arm whose elbow is set down on something. elbow: where the joint belongs,
## way: how the forearm lies, wrist: how far the hand hangs from its line.
static func leant(cast,elbow:Vector3,way:Vector3,wrist:=0.)->void:
    var upper:=(elbow-bone(cast,&"UpperArm_R").global_position).normalized()
    var fore:=way.normalized()
    var pole:=upper.cross(fore).normalized()
    var second:=Basis(fore,pole,fore.cross(pole)).orthonormalized()
    bone(cast,&"UpperArm_R").global_basis=Basis(upper,pole,upper.cross(pole)).orthonormalized()
    bone(cast,&"Forearm_R").global_basis=second
    bone(cast,&"Hand_R").global_basis=second*Basis(Vector3.UP,deg_to_rad(wrist))
    Stops.arm(cast.bones)

## The drawn hands, from the fist-soft rest (0) to the open palm (1).
static func fingers(cast,open:float)->void:
    if not is_instance_valid(cast.kneel_hand):cast._relax_plate(71.109)
    if not is_instance_valid(cast.kneel_hand) or cast.palm_open.is_empty():return
    var i:=clampi(roundi(16.*open),0,cast.palm_open.size())
    cast.kneel_hand.mesh=cast.palm_open[i-1] if i>0 else cast.norm_mesh

static func arm(cast)->Array:
    var kept:=[]
    for name:StringName in [&"UpperArm_R",&"Forearm_R",&"Hand_R"]:kept.append(bone(cast,name).global_basis.orthonormalized().get_rotation_quaternion())
    return kept

## The one who is being mended stands as she stood, with the arm clear of the
## hip, and does not stir.
static func patient(cast,out:float)->void:
    var way:=facing(rad_to_deg((bone(cast,&"Waist").global_basis.orthonormalized()).get_euler().y))
    var upper:=bone(cast,&"UpperArm_R")
    upper.global_basis=Basis(way.z,deg_to_rad(out))*upper.global_basis
    Stops.arm(cast.bones)

## Joint by joint from one arm to the arm that is set now. The hand goes from
## its bend in the one wrist to its bend in the other, never past the stop.
static func ease_arm(cast,from:Array,w:float)->void:
    var to:=arm(cast)
    var upper:=(from[0] as Quaternion).slerp(to[0],w)
    var fore:=(from[1] as Quaternion).slerp(to[1],w)
    var wrist:=((from[1] as Quaternion).inverse()*(from[2] as Quaternion)).slerp((to[1] as Quaternion).inverse()*(to[2] as Quaternion),w)
    bone(cast,&"UpperArm_R").global_basis=Basis(upper)
    bone(cast,&"Forearm_R").global_basis=Basis(fore)
    bone(cast,&"Hand_R").global_basis=Basis(fore*wrist)
    Stops.arm(cast.bones)
