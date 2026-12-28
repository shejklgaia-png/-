## 03F and 03FS. A long-nosed clamp in each claw: he takes the two loose ends in
## the wound, brings them face to face, presses them together, tugs once, lets
## the lower one go and feeds the joint into the shin. Seconds run from the 03F
## cut. Points are in the wound: right, up, inward.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const Aperture=preload("res://opening/cinema/d02_aperture.gd")
const LAST:=24.9
# He stands to the side of the tool box for the two leads, and square to the
# wound when he feeds the joint in.
const YAW:=112.
const ROOT:=Vector3(-.597,0.,-11.698)
const YAW_IN:=124.
const ROOT_IN:=Vector3(-.669,0.,-12.060)
const ROLL_IN:=.14
# He looks over his own claws; the chin has to stay off them.
const OVER:=Vector3(0.,.17,0.)
# Wrist to the tips of the jaws, straight through the closed claw.
const LONG:=.54
const SHAFT:=.040
# Where each clamp sits on its lead, seen from the end of the lead.
const ON_UPPER:=Vector3(0.,.033,0.)
const ON_LOWER:=Vector3(0.,-.030,0.)
const LOOSE_UPPER:=Vector3(.024,-.039,-.139)
const LOOSE_LOWER:=Vector3(-.029,-.131,-.141)
const JOINT:=Vector3(-.006,-.011,-.135)
const SEATED:=Vector3(-.006,-.011,.026)
const TAKE_UPPER:=.56
const TAKE_LOWER:=.90
const MATED:=2.20
const LET_LOWER:=2.46
const CLOSE:=2.8112
const HOME:=4.16
const LET_UPPER:=4.36

static func owns(t:float)->bool:
    return t>=S.BOX_END and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)-Beats.pace_time(S.BOX_END)

static func wound(cast)->Transform3D:
    return cast.shin_frame()*Transform3D(Basis.IDENTITY,Aperture.WOUND)

static func _nose(turn:Vector3)->Vector3:
    return (Basis(Vector3.UP,deg_to_rad(turn.y))*Basis(Vector3.RIGHT,deg_to_rad(turn.x))).z

# x: down on the work, y: in from the side.
const TURN_UPPER:=[[0.,Vector3(20.,-61.,0.)],[1.60,Vector3(20.,-58.,0.)]]
const TURN_IN:=[[CLOSE,Vector3(24.,-34.,0.)],[3.60,Vector3(21.,-26.,0.)]]
const TURN_LOWER:=[[0.,Vector3(29.,27.,0.)],[1.40,Vector3(29.,24.,0.)]]


static var _tips:={}
static func tip(s:float,upper:bool)->Vector3:
    if _tips.is_empty():
        var u:=_nose(TURN_UPPER[0][1])
        var d:=_nose(TURN_LOWER[0][1])
        var take:=LOOSE_UPPER+ON_UPPER
        var grab:=LOOSE_LOWER+ON_LOWER
        var high:=JOINT+ON_UPPER
        var low:=JOINT+ON_LOWER
        var out:=_nose(TURN_IN[1][1])
        var home:=SEATED+ON_UPPER
        _tips[true]=[
            [0.,take-u*.082+Vector3(.010,.022,0.)],[.34,take-u*.020+Vector3(.002,.003,0.)],[.42,take-u*.018],[TAKE_UPPER,take,"land"],[.80,take],
            [1.34,high+Vector3(0.,.047,0.)],[1.60,high+Vector3(0.,.044,0.)],[1.94,high+Vector3(0.,.013,0.)],[2.02,high+Vector3(0.,.011,0.)],[MATED,high,"land"],
            [2.30,high],[2.42,high+Vector3(0.,.002,-.010)],[2.56,high],[3.02,high],
            [3.52,Vector3(-.006,.022,-.044)],[3.70,Vector3(-.006,.022,-.022)],[3.84,Vector3(-.006,.022,-.024)],[HOME,home,"land"],
            [LET_UPPER+.10,home],[4.72,home-out*.050],[5.04,home-out*.170]]
        _tips[false]=[
            [0.,grab-d*.120+Vector3(0.,-.010,0.)],[.56,grab-d*.034],[.70,grab-d*.030],[TAKE_LOWER,grab,"land"],[1.10,grab],
            [1.58,low+Vector3(0.,-.018,0.)],[1.94,low+Vector3(0.,-.004,0.)],[2.02,low+Vector3(0.,-.003,0.)],[MATED,low,"land"],
            [2.30,low],[2.42,low+Vector3(0.,.002,-.010)],[2.56,low],[2.61,low],[2.82,low-d*.055]]
    return Keys.at(_tips[upper],s)

const OPEN_UPPER:=[[.38,0.],[TAKE_UPPER,.55],[TAKE_UPPER+.12,1.,"land"],[LET_UPPER,1.],[LET_UPPER+.14,0.]]
const OPEN_LOWER:=[[.66,0.],[TAKE_LOWER,.55],[TAKE_LOWER+.12,1.,"land"],[LET_LOWER,1.],[LET_LOWER+.14,0.]]
## 1 with the jaws shut on the lead.
static func shut(s:float,upper:bool)->float:
    return Keys.at(OPEN_UPPER if upper else OPEN_LOWER,s)

## The end of each lead: hanging, in the clamp, then part of the joint.
static func upper_end(s:float)->Vector3:
    if s<TAKE_UPPER+.06:return LOOSE_UPPER
    return tip(s,true)-ON_UPPER if s<LET_UPPER else SEATED

static func lower_end(s:float)->Vector3:
    if s<TAKE_LOWER+.06:return LOOSE_LOWER
    if s<LET_LOWER:return tip(s,false)-ON_LOWER
    return upper_end(s)

static func mated(s:float)->float:
    return S.edge(s,2.02,MATED+.02)

static func wrist(cast,s:float,upper:bool)->Transform3D:
    if not upper and s>=CLOSE:
        # By the closer cut the lower claw has gone back to his side.
        return Transform3D(C.claw(C.way(cast,Vector3(.10,.22,.97)),C.way(cast,Vector3.UP)),C.spot(cast,Vector3(.47,.52,.20)))
    var at:=wound(cast)
    var turn:Vector3=Keys.at((TURN_IN if s>=CLOSE else TURN_UPPER) if upper else TURN_LOWER,s)
    var way:=at.basis.orthonormalized()*Basis(Vector3.UP,deg_to_rad(turn.y))*Basis(Vector3.RIGHT,deg_to_rad(turn.x))
    return Transform3D(way,at*tip(s,upper)-way.z*LONG)

## The tool box is pushed clear of his treads while he is at the wound.
static func aside(t:float)->Vector3:
    if not owns(t):return Vector3.ZERO
    return Vector3(-.262,0.,-.372) if clock(t)<CLOSE else Vector3(-.80,0.,-.30)

static func sheet(cast,s:float)->Dictionary:
    var at:=wound(cast)
    if s>=CLOSE:
        var ahead:=C.facing(YAW_IN)*Vector3.FORWARD*ROLL_IN
        return {
            "root":[[2.96,ROOT_IN],[3.52,ROOT_IN+ahead*.55],[3.84,ROOT_IN+ahead*.68],[HOME+.04,ROOT_IN+ahead],[4.62,ROOT_IN+ahead],[5.04,ROOT_IN+ahead*.60,-1.]],
            "turn":[[0.,YAW_IN]],
            "lean":[[CLOSE,Vector3(7.,-2.,0.)],[3.20,Vector3(7.2,-1.6,-.4)],[3.70,Vector3(8.4,-1.,-1.)],[3.84,Vector3(8.,-1.,-1.)],[HOME,Vector3(9.8,0.,-1.4),"land"],[4.60,Vector3(8.6,0.,-1.)],[5.04,Vector3(4.,1.,0.)]],
            "body":[[CLOSE,Vector3(.004,.026,0.)],[HOME,Vector3(.012,.040,0.)],[5.04,Vector3(.002,.012,0.)]],
            "look":[[CLOSE,at*JOINT+OVER],[HOME,at*SEATED+OVER]],
            "face":[[CLOSE,Vector3(0.,0.,2.)],[3.40,Vector3(0.,0.,-4.)],[HOME,Vector3(1.,0.,-5.)],[5.04,Vector3(-2.,0.,0.)]],
            "ears":[[CLOSE,Vector3(5.,6.,0.)],[HOME,Vector3(13.,14.,0.)],[HOME+.2,Vector3(-4.,-4.,0.)],[5.04,Vector3(2.,2.,0.)]],
        }
    return {
        "root":[[0.,ROOT]],
        "turn":[[0.,YAW]],
        "lean":[[0.,Vector3(2.5,-2.,0.)],[TAKE_UPPER,Vector3(4.6,1.5,-.6)],[TAKE_LOWER,Vector3(6.4,1.,3.4)],[1.10,Vector3(6.2,1.,3.)],[1.56,Vector3(3.6,0.,.5)],[1.94,Vector3(4.2,0.,0.)],[MATED,Vector3(5.2,0.,0.),"land"],
            [2.42,Vector3(3.2,0.,0.)],[2.81,Vector3(4.,1.5,-.5)]],
        "body":[[0.,Vector3(.004,.010,0.)],[1.0,Vector3(.008,.024,0.)],[MATED,Vector3(.010,.030,0.)],[2.6,Vector3(.006,.022,0.)]],
        "look":[[0.,at*LOOSE_UPPER+OVER],[.62,at*LOOSE_UPPER+OVER],[.84,at*LOOSE_LOWER+OVER],[1.12,at*LOOSE_LOWER+OVER],[1.44,at*JOINT+OVER]],
        "face":[[0.,Vector3(0.,0.,2.)],[TAKE_UPPER,Vector3(0.,0.,3.)],[1.10,Vector3(0.,0.,-3.)],[1.60,Vector3(0.,0.,4.)],[MATED,Vector3(1.,0.,5.)],[2.42,Vector3(-2.,0.,2.)],[2.81,Vector3(0.,0.,2.)]],
        "ears":[[0.,Vector3(4.,6.,0.)],[TAKE_UPPER,Vector3(8.,9.,0.)],[1.6,Vector3(4.,5.,0.)],[MATED,Vector3(14.,13.,0.)],[MATED+.18,Vector3(-3.,-2.,0.)],[2.81,Vector3(4.,5.,0.)]],
    }

static func pose(cast,t:float)->void:
    var s:=clock(t)
    C.play(cast,sheet(cast,s),s)
    var goals:=[["L",wrist(cast,s,false)],["R",wrist(cast,s,true)]]
    C.lean_in(cast,goals)
    for g:Array in goals:C.reach(cast,g[0],g[1])
    for side in ["L","R"]:C.pinch(cast,side,SHAFT)
