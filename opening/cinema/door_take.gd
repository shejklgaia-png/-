## 10Choice and 10CG. Two steps to the door, her palm on its edge. She looks at
## him past the steel and does not move. Then she sinks into her legs and shoves
## it aside. One fixed lens. Times are screen seconds from the first frame of
## 10Choice; the leaf itself keeps its own clock in rescue.gd.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Rescue=preload("res://opening/cinema/rescue.gd")
const IN:=S.RESCUE_DECIDE
const OUT:=71.374
const TOUCH:=1.30            # the palm is on the steel
const SHOVE:=3.42            # the leaf starts to run

const HIPS:=[[0.00,Vector3(0.,0.862,19.29)],[0.30,Vector3(0.01,0.858,19.15)],[0.72,Vector3(0.022,0.864,18.96)],[1.12,Vector3(0.026,0.862,18.850)],[1.40,Vector3(0.026,0.856,18.818)],
    [2.96,Vector3(0.026,0.856,18.818)],[3.34,Vector3(-0.03,0.812,18.83)],[3.44,Vector3(-0.018,0.818,18.81)],[3.58,Vector3(0.054,0.850,18.66)],[3.72,Vector3(0.136,0.876,18.51)]]
const WAIST:=[[0.00,Vector3(6.,0.,0.)],[0.50,Vector3(5.,4.,0.)],[1.30,Vector3(4.,7.,0.)],[2.96,Vector3(4.,7.,0.)],[3.34,Vector3(7.,14.,-4.)],[3.44,Vector3(7.,13.,-3.)],[3.58,Vector3(6.,3.,3.)],
    [3.72,Vector3(5.,-4.,4.)]]
const TORSO:=[[0.00,Vector3(15.,0.,0.)],[0.50,Vector3(13.,8.,0.)],[1.30,Vector3(11.,14.,0.)],[2.96,Vector3(11.,14.,0.)],[3.34,Vector3(25.,26.,-6.)],[3.44,Vector3(26.,24.,-5.)],[3.58,Vector3(18.,4.,5.)],
    [3.72,Vector3(16.,-9.,8.)]]
const CHEST:=[[0.00,Vector3(24.,0.,0.)],[0.50,Vector3(20.,12.,0.)],[1.30,Vector3(17.,21.,0.)],[2.96,Vector3(17.,21.,0.)],[3.34,Vector3(36.,37.,-7.)],[3.44,Vector3(37.,35.,-6.)],[3.58,Vector3(29.,6.,6.)],
    [3.72,Vector3(28.,-13.,10.)]]
const HEAD:=[[0.00,Vector3(2.,-6.,0.)],[1.30,Vector3(1.,-6.,0.)],[2.96,Vector3(1.,-6.,0.)],[3.36,Vector3(5.,-6.,0.)],[3.72,Vector3(2.,-6.,0.)]]
const PAD:=Quaternion(-.05329,-.01420,.06004,.99667)
const PLANTS:=[["R",-9.,.10,{"at":Vector3(.232,0.,19.300),"yaw":-8.,"peel":12.}],
    ["R",.52,9.,{"at":Vector3(.311,0.,18.585),"yaw":-6.,"strike":9.,"lift":.040}],
    ["L",-9.,.62,{"at":Vector3(-.255,0.,19.320),"yaw":0.,"peel":26.}],
    ["L",1.12,3.45,{"at":Vector3(-.198,0.,18.465),"yaw":3.,"strike":7.,"peel":5.,"lift":.045}],
    ["L",3.72,9.,{"at":Vector3(-.202,0.,17.985),"yaw":2.,"strike":4.,"lift":.085}]]
static var _steps

static func steps()->Footwork:
    if _steps==null:
        _steps=Footwork.new(HIPS,[[0.,0.]],[[0.,0.]],PLANTS)
        _steps.bob=0.
        _steps.sway=0.
    return _steps

static func owns(t:float)->bool:
    return t>=IN and t<OUT

static func seconds(t:float)->float:
    return Beats.pace_time(t)-Beats.pace_time(IN)

## Where the roots of the fingers meet the end of the leaf. The wrist stays on
## her side of the steel: only the fingers and the upper palm are laid along it.
static func edge(t:float)->Vector3:
    return Vector3(Rescue.door_x(t),1.030,18.120)
const LAID:=.158
const THICK:=.069

static func pose(cast,t:float)->void:
    var s:=seconds(t)
    var step:=steps()
    Stage.trunk(cast,step.hips(s),0.,Keys.at(WAIST,s),Keys.at(TORSO,s),Keys.at(CHEST,s))
    Stage.head(cast,0.,Keys.at(HEAD,s))
    # The pad stays on its shoulder: an older take still moves it by itself.
    Stage.bone(cast,&"Shoulder_R").quaternion=PAD.normalized()
    step.legs(cast,s)
    _arm(cast,t,s)

const REACH:=[[0.30,Vector3(0.474,0.802,19.05)],[0.70,Vector3(0.4,0.93,18.66)],[1.05,Vector3(0.372,1.05,18.39)],[TOUCH,Vector3(0.381,1.078,18.27)]]
const LIFT:=[[.20,-30.],[.80,0.],[TOUCH,-18.],[SHOVE,-18.],[3.72,-6.]]
# The elbow hangs until the palm has to face the steel.
const ELBOW:=[[0.40,Vector3(0.8,-0.42,0.3)],[0.90,Vector3(0.96,0.3,0.16)],[1.24,Vector3(0.34,1.,0.1)]]
const FREE:=[[.40,1.],[1.20,0.]]
static func _arm(cast,t:float,s:float)->void:
    Stage.loose(cast,10.,27.,40.)
    var rest:=Stage.arm(cast)
    var lift:float=Keys.at(LIFT,s)
    var turn:float=Keys.at([[SHOVE,0.],[3.72,34.]],s)
    var fingers:=Vector3(sin(deg_to_rad(turn))*cos(deg_to_rad(lift)),sin(deg_to_rad(lift)),-cos(deg_to_rad(turn))*cos(deg_to_rad(lift)))
    var palm:=Vector3.RIGHT.slide(fingers).normalized()
    var hand:=Basis(fingers,-palm,fingers.cross(-palm))
    var held:=edge(t)-fingers*LAID-palm*THICK
    var at:Vector3=held if s>=TOUCH else Keys.at(REACH,s)
    Stage.hand(cast,Transform3D(hand,at),Keys.at(ELBOW,s),1.,Keys.at(FREE,s))
    var w:=S.edge(s,.20,.74)
    if w<1.:Stage.ease_arm(cast,rest,w)
    _fingers(cast,s)

const OPEN:=[[.40,0.],[1.10,1.],[1.50,.92],[3.30,.92],[3.42,1.]]
static func _fingers(cast,s:float)->void:
    if not is_instance_valid(cast.kneel_hand):cast._relax_plate(71.109)
    if not is_instance_valid(cast.kneel_hand) or cast.palm_open.is_empty():return
    var i:=roundi(16.*float(Keys.at(OPEN,s)))
    cast.kneel_hand.mesh=cast.palm_open[i-1] if i>0 else cast.norm_mesh
