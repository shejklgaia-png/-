## The yard after the battle, as the hauling takes find it: where Crate waits,
## where the two boards lie in the heap and how they stand once they are his
## seat. World coordinates, metres; the ground is at S.FLOOR.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const Board=preload("res://opening/cinema/recover_l_board.gd")
const Carry:Animation=preload("res://opening/cinema/clips/D02_Carry.tres")

# He waits with his treads on the ground, clear of the plate that is laid
# down behind him.
const CRATE:=Vector3(1.5568,0.,1.9037)
const CRATE_YAW:=-167.39
# The way from there on to the plate.
const ONTO:=Vector3(-.2548,0.,-1.1397)
const RISE:=.088

static func clock(t:float,cut:float)->float:
    return Beats.pace_time(t)-Beats.pace_time(cut)

# --- where things belong -------------------------------------------------------
const SEAT_LIP:=.007
## Crate in the frame that carries him, as the walking clip has him ride it.
static func nest(q:float)->Transform3D:
    var way:=NodePath("Settle")
    var off:=Carry.position_track_interpolate(Carry.find_track(way,Animation.TYPE_POSITION_3D),q)
    var turn:=Basis(Carry.rotation_track_interpolate(Carry.find_track(way,Animation.TYPE_ROTATION_3D),q))
    return Transform3D(turn*Basis(Vector3.UP,PI),Vector3(0.,.079+SEAT_LIP,.549)+off)

## Crate has run dry: chin on his chest, forearms lying on his treads, claws
## hanging over the front of them. jolt: how far a knock sways the head, in
## degrees down, to his left and to his right. ears: degrees they trail.
static func asleep(cast,jolt:=Vector3.ZERO,ears:=0.)->void:
    cast.partner.set_meta(&"staged_take",true)
    var rig:=C.skeleton(cast)
    C.hull(cast,Vector3.ZERO)
    C._bend(rig,"NeckYaw",Basis(Vector3.UP,deg_to_rad(-14.+jolt.y))*Basis(Vector3.BACK,deg_to_rad(-13.+jolt.z)))
    C._bend(rig,"NeckPitch",Basis(Vector3.RIGHT,deg_to_rad(minf(34.+jolt.x,37.))))
    C.ears(cast,14.+ears,16.+ears)
    var own:Transform3D=cast.partner.global_transform.orthonormalized()
    for row:Array in [["L",Vector3(.452,.460,.248),Vector3(-.03,-.40,.92),Vector3(.12,.90,.43)],["R",Vector3(-.455,.456,.250),Vector3(.05,-.40,.92),Vector3(-.24,.90,.36)]]:
        var way:=func(v:Vector3)->Vector3:return own.basis*Vector3(v.x,v.y,-v.z)
        var spot:Vector3=row[1]
        C.reach(cast,row[0],Transform3D(C.claw(way.call(row[2]),way.call(row[3])),own*Vector3(spot.x,spot.y,-spot.z)))
        C.pinch(cast,row[0],.075)

static func parked()->Transform3D:
    return Transform3D(Basis(Vector3.UP,deg_to_rad(CRATE_YAW)),CRATE+ONTO+Vector3.UP*RISE)

static var _seat:=Transform3D()
static var _seated:=false
## The two boards joined: where the frame stands until she takes it up.
static func seat()->Transform3D:
    if not _seated:
        _seat=parked()*nest(.4).affine_inverse()
        _seated=true
    return _seat

# --- the two boards ------------------------------------------------------------
static func deck_in_heap()->Transform3D:
    return _lying(Board.DECK_GRASP,Board.DECK_GRIP,Vector3(-12.,-26.,-1.))

static func back_in_heap()->Transform3D:
    return _lying(Board.BACK_GRASP,Board.BACK_GRIP,Vector3(-78.,38.,-4.))

static func _lying(point:Vector3,local:Vector3,turn:Vector3)->Transform3D:
    var face:=Basis.from_euler(turn*PI/180.)
    return Transform3D(face,point-face*local)

const TAIL:=Vector3(.4285,-.0355,-.045)    # rear end of a runner under the plate
## The plate with its rail held at a point and its tail on the ground.
## tilt: degrees the far side hangs lower.
static func dragged(rail:Vector3,yaw:float,tilt:=0.)->Transform3D:
    var r:=-deg_to_rad(tilt)
    var low:=minf((TAIL.x-Board.DECK_RAIL.x)*sin(r),(-TAIL.x-Board.DECK_RAIL.x)*sin(r))+(TAIL.y-Board.DECK_RAIL.y)*cos(r)
    var back:=TAIL.z-Board.DECK_RAIL.z
    var pitch:=atan2(-back,-low)-acos(clampf((rail.y-S.FLOOR)/Vector2(low,back).length(),-1.,1.))
    var turn:=Basis(Vector3.UP,deg_to_rad(yaw))*Basis(Vector3.RIGHT,-pitch)*Basis(Vector3.BACK,r)
    return Transform3D(turn,rail-turn*Board.DECK_RAIL)

# The tall panel. Lying, it rests on the lower edge of its back and she has it
# by the rail near its top; it is stood up over that same edge.
const HEEL_EDGE:=Vector3(0.,.028,-.161)
const HOOKED:=.0635           # that edge above the ground once it hangs on the plate
static func _leaning(yaw:float,up:float)->Basis:
    var x:=Basis(Vector3.UP,deg_to_rad(yaw)).x
    var ahead:=Basis(Vector3.UP,deg_to_rad(yaw)).z
    var a:=deg_to_rad(up)
    return Basis(x,Vector3.UP*sin(a)-ahead*cos(a),Vector3.UP*cos(a)+ahead*sin(a))

## Its rail held at a point, the edge on the ground ahead of it.
static func slid(rail:Vector3,yaw:float)->Transform3D:
    var arm:=Vector2(Board.BACK_RAIL.y-HEEL_EDGE.y,Board.BACK_RAIL.z-HEEL_EDGE.z)
    var up:=rad_to_deg(asin(clampf((rail.y-S.FLOOR)/arm.length(),-1.,1.))-atan2(arm.y,arm.x))
    var turn:=_leaning(yaw,up)
    return Transform3D(turn,rail-turn*Board.BACK_RAIL)

## Stood up behind the plate. up: degrees from lying to upright. lift: metres
## its edge is off the ground.
static func raised(up:float,lift:=0.)->Transform3D:
    var there:=seat()
    var edge:=there*HEEL_EDGE
    edge.y=S.FLOOR+lift
    var turn:=_leaning(rad_to_deg(there.basis.get_euler().y),up)
    return Transform3D(turn,edge-turn*HEEL_EDGE)

# Where her boots stand while she works at the heap: at the rail of the plate.
const LEFT:=Vector3(.362,0.,-.648)
const LEFT_YAW:=-24.
const RIGHT:=Vector3(.525,0.,-.180)
const RIGHT_YAW:=-28.

# --- her hand on a rail ----------------------------------------------------------
# With the fingers closed this far the rail lies against the palm and all four
# fingers are round it. Times are those of the finger clip.
const SLACK:=3.13
const OPEN:=3.24
const HELD:=3.3334
const ROD:=Vector3(.145,-.069,0.)
const ROD_WAY:=Vector3(.119145,0.,.992877)

## The hand closed over a rail. way: along it, from the thumb to the little
## finger. raise: degrees the knuckles stand above the line of the forearm.
static func on_rail(cast,point:Vector3,way:Vector3,raise:=8.)->Transform3D:
    var x:=(point-Stage.bone(cast,&"UpperArm_R").global_position).slide(way).normalized()
    x=Basis(way,deg_to_rad(raise))*x
    var inner:=Basis(Vector3(ROD_WAY.z,0.,-ROD_WAY.x),Vector3.UP,ROD_WAY)
    var hand:=Basis(x,way.cross(x),way)*inner.transposed()
    return Transform3D(hand,point-hand*ROD)

## Her arm on a rail, on its way to one or leaving it. off: metres the hand
## still is from its grip, back along the fingers and above. free: 0 has it ..
## 1 the arm is her own, at swing, out, elbow.
static func arm_to(cast,point:Vector3,way:Vector3,raise:float,off:Vector3,free:float,own:Vector3)->void:
    if free>0.:Stage.loose(cast,own.x,own.y,own.z)
    if free>=1.:return
    var rest:=Stage.arm(cast)
    var grip:=on_rail(cast,point,way,raise)
    grip.origin+=grip.basis*off
    Stage.hold(cast,grip)
    if free>0.:Stage.ease_arm(cast,rest,1.-free)

## A point given right, up, ahead in his own frame, however he stands.
static func on_him(cast,at:Vector3)->Vector3:
    return cast.partner.global_transform.orthonormalized()*Vector3(at.x,at.y,-at.z)

# What of her open hand can touch a face it lies on, in the frame of the hand.
const PALM:=[Vector3(-.02,-.04,.07),Vector3(-.02,-.04,-.07),Vector3(.115,-.055,-.125),Vector3(.11,-.04,.07),
    Vector3(.25,-.012,.07),Vector3(.29,-.02,.03),Vector3(.28,-.021,-.03),Vector3(.26,-.012,-.07)]

## Her open palm laid on a face of him. up: out of that face; way: how the
## fingers lie. off: metres the hand still is from it. A wrist bends back only
## so far: what it cannot give, the heel of the hand gives, off the face.
static func palm_on(cast,at:Vector3,up:Vector3,way:Vector3,off:float)->void:
    var own:Basis=cast.partner.global_basis.orthonormalized()
    var y:=(own*Vector3(up.x,up.y,-up.z)).normalized()
    var x:=(own*Vector3(way.x,way.y,-way.z)).slide(y).normalized()
    var spot:=on_him(cast,at)
    var grip:=Transform3D(Basis(x,y,x.cross(y)),spot+y*(.060+off*.6)-x*(.150+off*.8))
    for n in 3:
        Stage.hold(cast,grip)
        var hand:=Stage.bone(cast,&"Hand_R").global_transform.orthonormalized()
        var low:=INF
        for p:Vector3 in PALM:low=minf(low,(hand*p-spot).dot(y))
        grip.origin+=y*(off*.6-low)

## The arm is no longer than it is: what it cannot give, the hips give, along
## the ground.
const TAUT:=.494
static func leash(cast,wrist:Vector3,most:=TAUT)->void:
    var v:=wrist-Stage.bone(cast,&"UpperArm_R").global_position
    var flat:=Vector3(v.x,0.,v.z)
    var over:=flat.length()-sqrt(maxf(.0001,most*most-v.y*v.y))
    if over>0.:Stage.bone(cast,&"Waist").global_position+=flat.normalized()*over
