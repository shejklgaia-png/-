## 10C-10D. Out through the door, then from the picked-up iron to the take-off.
##
## The run covers real ground at real speed, so the yard is longer than the
## original marks: the pelvis, the camera and the hoist group share one offset
## while these shots last. s is Beats.performance_time (the choice beat apart).
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Run=preload("res://opening/cinema/run_cycle.gd")
const Iron=preload("res://opening/cinema/iron_carry.gd")

const ON:=134.940            # the right boot under the iron is already loaded
const PLANT:=140.546         # left touchdown that carries the jump
const RELEASE:=140.805       # its toe lets go
const JOIN:=140.950          # back on the original flight arc
const START_Z:=14.489
const JOIN_Z:=3.956          # original pelvis at JOIN
const EXIT_IN:=132.670
const EXIT_END:=133.431

static var _tracks:={}

## Iron in hand: drive out of the pick-up, hold a sprint through the misfires,
## stretch it when the jets catch, gather over two steps and plant.
static func armed()->Run.Track:
    if not _tracks.has(&"armed"):
        # Long strides and few of them: one can count her steps.
        var track:=Run.Track.new([[ON,2.18,0.],[135.34,4.5,1.338],[137.669,4.5,1.338],[138.02,6.9,1.608],
            [140.08,6.9,1.608],[140.44,5.,1.94],[140.58,4.4,1.94],[140.70,3.8,1.34],[JOIN,3.9,1.34]],START_Z,.123)
        track.steady=.55
        track.side_keys=[[ON,-.02],[135.65,-.07],[137.67,-.19],[139.67,-.29],[140.40,-.36],[141.2,-.37]]
        # The last sole is set well ahead, so the whole leg can push. The one
        # before it leaves in time to fold and come through under her.
        track.prints={0:Vector2(.195,14.504),17:Vector2(-.530,track.at(PLANT).z-.43)}
        track.holds={16:140.452,17:RELEASE}
        _tracks[&"armed"]=track
    return _tracks[&"armed"]

## The left sole is already on the sill; the push off the door becomes speed.
static func leaving()->Run.Track:
    if not _tracks.has(&"leaving"):
        var track:=Run.Track.new([[EXIT_IN,1.1,1.0],[132.86,2.2,1.02],[133.10,3.4,1.42],[133.27,3.6,0.],[EXIT_END,3.6,0.]],18.232,.52)
        track.side_keys=[[EXIT_IN,.028],[132.95,.02],[EXIT_END,.05]]
        track.prints={0:Vector2(.311,18.578),1:Vector2(-.204,17.983)}
        track.holds={1:133.005}
        _tracks[&"leaving"]=track
    return _tracks[&"leaving"]

## The same exit seen from the side: the sill step has already been taken.
static func off_the_sill()->Run.Track:
    if not _tracks.has(&"sill"):
        var track:=Run.Track.new([[132.780,3.3,1.35],[132.925,4.3,1.55],[133.10,4.5,0.],[EXIT_END,4.5,0.]],17.831,.790)
        track.side_keys=[[132.78,.0],[EXIT_END,-.03]]
        track.prints={1:Vector2(-.205,17.982),2:Vector2(.180,16.925)}
        track.holds={1:132.868}
        _tracks[&"sill"]=track
    return _tracks[&"sill"]

## Extra run-up needed before the original jump.
static func offset()->float:
    return armed().at(JOIN).z-JOIN_Z

## [display time, right boot]. side_view: the exit filmed across the yard.
static func touchdowns(side_view:=false)->Array:
    var result:=[]
    _count(result,off_the_sill() if side_view else leaving(),2,EXIT_END)
    _count(result,armed(),1,PLANT+.05)
    return result

static func _count(result:Array,track:Run.Track,from:int,until:float)->void:
    for half in range(from,40):
        if track.turn(until)<half*.5:break
        result.append([Beats.pace_source(track.when(half*.5,until)+Beats.DECISION_TIME),half%2==0])

## Display-time spans whose footfalls come from touchdowns().
static func counted(t:float)->bool:
    var s:=Beats.performance_time(t)
    return s>132.60 and s<EXIT_END or s>ON-.18 and s<JOIN

static func running(s:float)->bool:
    return s>=ON and s<JOIN

static func exit(cast,s:float)->void:
    if s<=EXIT_IN or s>=EXIT_END:return
    var track:=leaving()
    var w:=S.edge(s,EXIT_IN,132.80)
    _carry(cast,lerpf(cast.bones.Waist.global_position.z,track.at(s).z,w))
    Run.body(cast,track,s,w)
    Run.legs(cast,track,s,w)
    # The palm leaves the door, the elbow leads back and joins the pump.
    Run.arm(cast,track,s,true,S.edge(s,132.70,132.93))
    Run.arm(cast,track,s,false,S.edge(s,132.70,132.93))
    Run.look(cast,0.,-.10,.85*w)

static func away(cast,s:float)->void:
    if s<=132.78 or s>=EXIT_END:return
    var track:=off_the_sill()
    var w:=S.edge(s,132.78,132.90)
    _carry(cast,lerpf(cast.bones.Waist.global_position.z,track.at(s).z,w))
    Run.body(cast,track,s,w)
    Run.legs(cast,track,s,w)
    Run.arm(cast,track,s,true,w)
    Run.arm(cast,track,s,false,w)
    Run.look(cast,-.02,-.12,w)

static func _carry(cast,z:float)->float:
    var by:float=z-cast.bones.Waist.global_position.z
    cast.player.global_position.z+=by
    return by

# --- the lens beside her ----------------------------------------------------------
const FOLLOW:=135.129        # 10CX
const PROFILE:=139.650       # 10D
## 10CX: behind her right shoulder and well clear of it, at her own even pace,
## with none of the rocking of her steps. All of her is in the picture, the two
## jets on her back and the hand they are after. When they catch she draws away.
## 10D: from the side, low, square to the lane, to the take-off; the lens stops
## there and only looks up after her.
static func lens(t:float,mark:=0.)->Dictionary:
    var s:=Beats.performance_time(t)
    var track:=armed()
    if s<PROFILE:
        var rail:=Vector3(-.12,0.,track.at(s).z+mark)
        var lost:=.95*S.edge(s,137.62,139.30)
        var eye:=rail+Vector3(1.25,1.50,3.60+lost)
        return {"eye":eye,"aim":rail+Vector3(.50,.92,0.),"fov":58.}
    var stops:=RELEASE-.12
    var u:=clampf(s-stops,0.,.5)
    var z:=track.at(minf(s,stops)).z-track.speed(stops)*(u-u*u)
    var rail:=Vector3(-.32,0.,z+mark)
    var up:=S.edge(s,RELEASE-.03,RELEASE+.42)
    return {"eye":rail+Vector3(5.05,.62,-.30),"aim":rail+Vector3(0.,1.00+1.15*up,-.62),"fov":57.}

## Returns how far this frame stands from the original marks.
## mark: where the pick-up itself was staged.
static func charge(cast,s:float,mark:float=0.)->float:
    var track:=armed()
    var old:=(cast.bones.Waist as Node3D).global_position
    var settle:=S.edge(s,RELEASE-.03,JOIN)
    var way:=lerpf(track.at(s).z+mark,old.z+offset()+mark,settle)
    var shift:=way-old.z
    _carry(cast,way)
    var into:=S.edge(s,ON,ON+.13)
    var iron:=[]
    # The pick-up and the upswing keep their world attitude.
    for name:StringName in [&"UpperArm_R",&"Forearm_R",&"Hand_R"]:
        iron.append((cast.bones[name] as Node3D).global_basis)
    var w:=into*(1.-S.edge(s,PLANT+.13,JOIN))
    var marked:=_Shifted.new(track,mark)
    var hips:Node3D=cast.bones.Waist
    Run.body(cast,marked,s,w,-14.*S.edge(s,PLANT+.11,RELEASE+.03))
    if s>GATHER:hips.global_position.y=lerpf(hips.global_position.y,lerpf(_push(s),old.y,S.edge(s,140.925,JOIN)),S.edge(s,GATHER,PLANT-.04))
    var i:=0
    for name:StringName in [&"UpperArm_R",&"Forearm_R",&"Hand_R"]:
        (cast.bones[name] as Node3D).global_basis=iron[i]
        i+=1
    Iron.hold(cast,marked,s)
    # The free knee drives up with the push instead of looking for the ground.
    var drive:=S.edge(s,PLANT+.09,RELEASE+.01)
    _legs(cast,marked,s,into,1.-S.edge(s,RELEASE,JOIN),drive)
    Run.arm(cast,marked,s,false,w)
    return shift

## Pelvis height over the last step: it stays low, loads the planted sole, then
## one push into the arc.
const GATHER:=140.37
const PUSH:=[[140.33,.850],[GATHER,.850],[140.45,.880],[140.50,.889],[PLANT,.877],[140.61,.826],[140.665,.800],[140.735,.850],[RELEASE,1.000],[140.87,1.268],[JOIN,1.789],[141.02,2.30]]

static func _push(s:float)->float:
    for i in range(PUSH.size()-1):
        if s>PUSH[i+1][0] and i<PUSH.size()-2:continue
        var a:Array=PUSH[i]
        var b:Array=PUSH[i+1]
        var before:Array=PUSH[maxi(i-1,0)]
        var beyond:Array=PUSH[mini(i+2,PUSH.size()-1)]
        var h:float=b[0]-a[0]
        return cubic_interpolate_in_time(a[1],b[1],before[1],beyond[1],clampf((s-a[0])/h,0.,1.),h,float(before[0])-float(a[0]) if i>0 else -h,float(beyond[0])-float(a[0]))
    return PUSH.back()[1]

## The run's own boots until the toe lets go, then joint by joint into flight.
static func _legs(cast,track,s:float,into:float,keep:float,knee:float)->void:
    if keep<=0.:return
    if keep>=1.:
        Run.legs(cast,track,s,into,knee)
        return
    var joints:=[]
    var flight:=[]
    for chain:Array in cast.rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        for part:Node3D in [chain[0],chain[1],chain[5]]:
            joints.append(part)
            flight.append(part.quaternion)
    Run.legs(cast,track,s,1.,knee)
    for i in joints.size():
        joints[i].quaternion=(flight[i] as Quaternion).slerp(joints[i].quaternion,keep)

## The same course from another starting mark.
class _Shifted:
    var track
    var by:float
    func _init(source,offset_z:float)->void:
        track=source
        by=offset_z
    func at(s:float)->Vector3:return track.at(s)+Vector3(0.,0.,by)
    func yaw(s:float)->float:return track.yaw(s)
    func turn(s:float)->float:return track.turn(s)
    func speed(s:float)->float:return track.speed(s)
    func style(s:float)->Dictionary:return track.style(s)
    func when(aim:float,near:float)->float:return track.when(aim,near)
    func plant(half:int,g:Dictionary)->float:return track.plant(half,g)
    func mark(half:int,s:float)->Vector3:return track.mark(half,s)+Vector3(0.,0.,by)
