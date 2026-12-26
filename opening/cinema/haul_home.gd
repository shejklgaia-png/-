## 13Dock to 13Home. She backs into the frame, sits down into it until its
## sockets have her, and gets up with him. The first heave only rocks the frame
## on its near edge; the second one brings it off the ground, late and with a
## sway she has to step into. Then she carries him away, short in the step and
## wide in the stance. The frame goes first, the ribs belong to the frame and
## the rest of her hangs between them and her boots. Seconds run from the
## 13Dock cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Yard=preload("res://opening/cinema/haul_set.gd")
const CUT:=94.848
const LAST:=97.
const RISE:=1.6612           # 13Rise
const HOME:=4.1865           # 13Home
const HOOKED:=1.060          # the sockets have her
const TRY:=RISE+.20          # a first heave
const HEAVE:=RISE+.74        # the one that brings him up
const CLEAR:=.096            # metres the frame hangs off the ground

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Yard.clock(t,CUT)

# --- the frame -------------------------------------------------------------------
# Degrees it leans after her, about its near edge while that is on the ground.
const TILT:=[[TRY,0.],[TRY+.22,2.3],[TRY+.30,2.1],[TRY+.46,.15,"hit"],[HEAVE-.05,.15],[HEAVE+.26,3.2],[HEAVE+.70,4.9],[HEAVE+1.0,4.3],[HOME,4.6]]
const LIFT:=[[HEAVE+.14,0.],[HEAVE+.34,.022],[HEAVE+.62,.086],[HEAVE+.80,.106],[HEAVE+1.02,.092],[HOME,CLEAR]]
const NEAR_EDGE:=Vector3(0.,.028,-.16)

# Where her hips go over the ground, and how she is turned.
const PATH:=[[RISE,Vector3(1.0560,.79,-.3360)],[3.28,Vector3(1.0560,.79,-.3360)],[3.62,Vector3(1.036,.79,-.412)],[3.94,Vector3(.982,.79,-.553)],[4.26,Vector3(.906,.79,-.722)],
    [4.90,Vector3(.722,.79,-1.070)],[5.54,Vector3(.514,.79,-1.404)],[6.18,Vector3(.308,.79,-1.740)],[6.82,Vector3(.124,.79,-2.090)],[7.46,Vector3(-.030,.79,-2.458)],[8.10,Vector3(-.158,.79,-2.836)],[8.90,Vector3(-.288,.79,-3.312)]]
const START_YAW:=12.612
const TURN:=[[3.30,START_YAW],[4.20,15.5],[5.0,24.],[5.8,30.],[6.6,27.],[7.5,21.],[8.9,17.5]]
const PLANTS:=[["R",-9.,3.44,{"at":Vector3(1.292,0.,-.266),"yaw":7.}],["L",-9.,2.96,{"at":Vector3(.856,0.,-.228),"yaw":19.,"peel":10.}],["L",3.18,4.06,{"at":Vector3(.795,0.,-.362),"yaw":20.,"strike":4.}],
    ["R",3.86,4.70],["L",4.50,5.34],["R",5.14,5.98],["L",5.78,6.62],["R",6.42,7.26],["L",7.06,7.90],["R",7.70,8.54],["L",8.34,9.18],["R",8.98,9.9]]
static var _walk

static func steps()->Footwork:
    if _walk==null:
        var rows:=[]
        for row:Array in PLANTS:
            var more:Dictionary=row[3].duplicate() if row.size()>3 else {}
            more.merge({"peel":24.,"strike":7.,"lift":.045})
            rows.append([row[0],row[1],row[2],more])
        _walk=Footwork.new(PATH,TURN,[[0.,0.]],rows,.205)
        _walk.bob=.8
        _walk.sway=1.5
    return _walk

## A load that comes over the boot that carries it: +1 on the right one.
static func over(s:float)->float:
    if s<HEAVE+.34:return 0.
    var first:float=Keys.at([[HEAVE+.34,0.],[HEAVE+.58,.62],[HEAVE+.86,-.80],[HEAVE+1.06,-.55],[3.62,-.9]],s)
    return lerpf(first,float(steps().beat(s).over),smoothstep(3.44,3.70,s))

static func _hung(s:float)->Transform3D:
    var seat:=Yard.seat()
    var edge:=seat*NEAR_EDGE
    var x:=seat.basis.x
    var tilt:=Basis(x,-deg_to_rad(Keys.at(TILT,s) if s>TRY else 0.))
    return Transform3D(tilt,edge-tilt*edge)*seat

## The frame, and with it Crate and the whole of her back.
static func frame(s:float)->Transform3D:
    if s<=TRY:
        var knock:=.0045*(smoothstep(HOOKED-.02,HOOKED+.04,s)-smoothstep(HOOKED+.10,HOOKED+.34,s))
        return Transform3D(Basis.IDENTITY,Stage.facing(START_YAW).z*knock)*Yard.seat()
    var hung:=_hung(s)
    if s<=HEAVE+.14:return hung
    var step:=steps()
    var lift:float=Keys.at(LIFT,s)
    var free:=smoothstep(0.,.05,lift)
    var yaw:=step.yaw_at(s)-START_YAW
    var side:=over(s)
    var here:Vector3=Keys.at(PATH,s)
    var from:Vector3=PATH[0][1]
    var lead:=float(step.beat(s).lead)*smoothstep(3.5,3.9,s)
    var turn:=Basis(Vector3.UP,deg_to_rad(yaw-1.3*lead))
    # It swings about the hips, late, and goes up and down with the step.
    var pivot:=Vector3(from.x,0.,from.z)
    var way:=Stage.facing(step.yaw_at(s))
    var beat:=float(step.beat(s).step)
    var ride:=.011*cos(TAU*(beat-.16))*smoothstep(3.6,4.2,s)
    var go:=Vector3(here.x,lift+ride,here.z)+way.x*.034*side*free
    turn=Basis(way.z,-deg_to_rad(1.7*side*free))*turn
    return Transform3D(turn,go-turn*pivot)*hung

# --- her -------------------------------------------------------------------------
# While she looks for the sockets: metres right, up and short of them, degrees.
const SEEK:=[[0.,Vector3(.012,.010,.128)],[.30,Vector3(.013,.009,.086)],[.56,Vector3(.009,.006,.046)],[.72,Vector3(-.004,.005,.041)],[.88,Vector3(0.,.003,.034)],[HOOKED,Vector3.ZERO,"hit"]]
const SEEK_TURN:=[[0.,Vector3(4.,-2.,1.)],[.40,Vector3(5.,-1.2,1.5)],[.70,Vector3(2.,.8,-.6)],[HOOKED,Vector3.ZERO,"hit"]]
const RIBS:=Transform3D(Basis(Vector3(1.,0.,0.),Vector3(0.,0.897283847,0.441454050),Vector3(0.,-0.441453990,0.897283966)),Vector3(-0.016003573,-1.144251862,0.066232754))

## Where the frame wants her ribs.
static func ribs(s:float)->Transform3D:
    var at:=frame(s)*RIBS.affine_inverse()
    if s<HOOKED:
        var off:Vector3=Keys.at(SEEK,s)
        var tip:Vector3=Keys.at(SEEK_TURN,s)
        var way:=Stage.facing(START_YAW)
        at=Transform3D(Stage.bend(way,tip)*way.inverse()*at.basis,at.origin+way*Vector3(off.x,off.y,-off.z))
    return at

static func _bear(cast,s:float)->void:
    var step:=steps()
    var yaw:=step.yaw_at(s)
    var goal:=ribs(s)
    var lean:float=rad_to_deg(acos(clampf(goal.basis.y.normalized().dot(Vector3.UP),-1.,1.)))
    var low:=1.-smoothstep(HEAVE+.2,HEAVE+.8,s)
    var lead:=float(step.beat(s).lead)*smoothstep(3.5,3.9,s)
    var side:=over(s)
    var seat:=Vector3(lerpf(9.,3.,low),4.*lead,-2.4*side)
    Stage.trunk(cast,Vector3(0.,.8,0.),yaw,seat,Vector3(lerpf(seat.x,lean,.56),-1.*lead,0.),Vector3(lean,0.,0.))
    var chest:=Stage.bone(cast,&"Chest")
    chest.global_basis=goal.basis.orthonormalized()
    var hips:=Stage.bone(cast,&"Waist")
    hips.global_position+=goal.origin-chest.global_position
    var at:=hips.global_position
    var kept:=[]
    for name:StringName in [&"Waist",&"Torso",&"Chest"]:kept.append(Stage.bone(cast,name).global_transform)
    cast.player.global_transform=Transform3D(Stage.facing(yaw),Vector3(at.x,0.,at.z))
    for i in 3:Stage.bone(cast,[&"Waist",&"Torso",&"Chest"][i]).global_transform=kept[i]
    var way:=Stage.facing(yaw)
    var look:=func(ahead:float,up:float,right:=0.)->Vector3:return Vector3(at.x,0.,at.z)+way*Vector3(right,up,-ahead)
    Stage.head(cast,yaw,Stage.gaze(cast,yaw,[[RISE,look.call(1.5,.55)],[TRY,look.call(1.2,.30)],[HEAVE,look.call(1.3,.35)],[HEAVE+.7,look.call(2.6,1.0)],[HOME,look.call(4.,1.0)],[6.2,look.call(4.,1.0)],[6.9,look.call(4.,.9)]],s))
    step.legs(cast,s)
    var strain:=smoothstep(TRY,TRY+.2,s)*(1.-smoothstep(TRY+.24,TRY+.44,s))+smoothstep(HEAVE,HEAVE+.2,s)*(1.-smoothstep(HEAVE+.6,HEAVE+.9,s))
    var arm:Vector3=Keys.at([[0.,Vector3(20.,24.,34.)],[HOOKED,Vector3(14.,26.,30.)],[RISE,Vector3(20.,25.,36.)],[TRY,Vector3(23.,25.,40.)],[TRY+.24,Vector3(9.,33.,62.)],[TRY+.50,Vector3(21.,26.,44.)],[HEAVE,Vector3(24.,25.,42.)],[HEAVE+.36,Vector3(6.,34.,74.)],[HEAVE+.76,Vector3(2.,46.,58.)],[3.36,Vector3(10.,32.,46.)],[3.9,Vector3(6.,26.,38.)]],s)
    arm+=Vector3(-15.*lead,4.*absf(side),7.*absf(lead))*smoothstep(3.5,3.9,s)
    Stage.loose(cast,arm.x+1.2*sin(s*67.)*strain,arm.y,arm.z)
    Stage.fingers(cast,0.)

## How the walk throws the sleeper's head.
static func jolt(s:float)->Vector3:
    var w:=Vector3(1.6,0.,1.2)*Keys.settle(s,HOOKED,1.,.46,.24)
    w+=Vector3(2.4,0.,-2.)*Keys.settle(s,TRY+.42,1.,.46,.26)
    w+=Vector3(-3.,2.5,0.)*Keys.settle(s,HEAVE+.30,1.,.80,.42)
    for side:String in ["L","R"]:
        for r:Dictionary in steps().feet[side]:
            if float(r.down)>0. and s>float(r.down):w+=Vector3(2.2,0.,1.6 if side=="R" else -1.6)*Keys.settle(s,float(r.down)+.02,1.,.52,.22)
    w.z+=-2.6*over(s-.12)
    return w

static func pose(cast,t:float)->void:
    var s:=clock(t)
    var j:=jolt(s)
    Yard.asleep(cast,j,.8*absf(j.z)+1.5*absf(j.x))
    _bear(cast,s)
    cast.grip_world=Stage.bone(cast,&"Hand_R").to_global(cast.GRIP)
