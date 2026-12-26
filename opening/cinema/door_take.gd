## 10Choice and 10CG. She starts for the door and stops short of it, lays her
## palm on its edge, hangs her head over it; then she looks up, sinks into her
## legs and shoves it aside. One fixed lens. Times are screen seconds from the
## first frame of 10Choice; the leaf itself keeps its own clock in rescue.gd.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Rescue=preload("res://opening/cinema/rescue.gd")
const IN:=S.RESCUE_DECIDE
const OUT:=71.374
const TOUCH:=1.80            # the palm is on the steel
const SHOVE:=3.42            # the leaf starts to run

const HIPS:=[[0.,Vector3(.000,.806,19.285)],[.14,Vector3(.004,.796,19.262)],[.62,Vector3(.024,.812,18.990)],
    [.82,Vector3(.026,.800,18.950)],[1.16,Vector3(.016,.788,18.985)],[1.36,Vector3(.012,.790,18.978)],
    [1.86,Vector3(.020,.805,18.842)],[2.10,Vector3(.026,.793,18.830)],[2.46,Vector3(.028,.770,18.842)],
    [2.74,Vector3(.028,.768,18.844)],[3.04,Vector3(.020,.802,18.822)],[3.36,Vector3(-.030,.744,18.826)],
    [3.44,Vector3(-.018,.754,18.808)],[3.58,Vector3(.054,.818,18.660)],[3.72,Vector3(.136,.876,18.510)]]
const WAIST:=[[0.,Vector3(6.,0.,0.)],[.14,Vector3(9.,-2.,0.)],[.55,Vector3(5.,6.,-1.)],[.84,Vector3(2.,6.,0.)],[1.18,Vector3(0.,3.,0.)],
    [1.38,Vector3(1.,3.,0.)],[1.86,Vector3(6.,8.,1.)],[2.46,Vector3(8.,9.,2.)],[2.74,Vector3(8.,9.,2.)],[3.04,Vector3(5.,8.,1.)],
    [3.36,Vector3(7.,14.,-4.)],[3.44,Vector3(7.,13.,-3.)],[3.58,Vector3(6.,3.,3.)],[3.72,Vector3(5.,-4.,4.)]]
const TORSO:=[[0.,Vector3(15.,0.,0.)],[.14,Vector3(20.,-3.,0.)],[.55,Vector3(14.,12.,-2.)],[.84,Vector3(9.,12.,0.)],[1.18,Vector3(6.,6.,1.)],
    [1.38,Vector3(8.,6.,1.)],[1.86,Vector3(18.,17.,2.)],[2.46,Vector3(24.,20.,4.)],[2.74,Vector3(24.,20.,4.)],[3.04,Vector3(16.,17.,2.)],
    [3.36,Vector3(26.,26.,-6.)],[3.44,Vector3(26.,24.,-5.)],[3.58,Vector3(18.,4.,5.)],[3.72,Vector3(16.,-9.,8.)]]
const CHEST:=[[0.,Vector3(24.,0.,0.)],[.14,Vector3(31.,-4.,0.)],[.55,Vector3(23.,19.,-3.)],[.84,Vector3(15.,19.,0.)],[1.18,Vector3(9.,10.,1.)],
    [1.38,Vector3(13.,10.,1.)],[1.86,Vector3(28.,27.,3.)],[2.46,Vector3(36.,31.,6.)],[2.74,Vector3(36.,31.,6.)],[3.04,Vector3(23.,25.,3.)],
    [3.36,Vector3(37.,37.,-7.)],[3.44,Vector3(37.,35.,-6.)],[3.58,Vector3(29.,6.,6.)],[3.72,Vector3(28.,-13.,10.)]]
const HEAD:=[[0.,Vector3(4.,-6.,0.)],[.14,Vector3(6.,-6.,0.)],[.55,Vector3(0.,-5.,0.)],[1.10,Vector3(-2.,-5.,0.)],[1.34,Vector3(6.,-2.,1.)],
    [1.86,Vector3(26.,7.,3.)],[2.42,Vector3(47.,11.,5.)],[2.74,Vector3(48.,11.,5.)],[2.98,Vector3(8.,-2.,1.)],[3.08,Vector3(2.,-5.,0.)],
    [3.36,Vector3(5.,-6.,0.)],[3.72,Vector3(2.,-6.,-2.)]]
const PLANTS:=[["R",-9.,.16,{"at":Vector3(.232,0.,19.300),"yaw":-8.,"peel":12.}],
    ["R",.60,9.,{"at":Vector3(.311,0.,18.585),"yaw":-6.,"strike":9.,"lift":.040}],
    ["L",-9.,1.34,{"at":Vector3(-.255,0.,19.320),"yaw":0.,"peel":30.}],
    ["L",1.76,3.45,{"at":Vector3(-.198,0.,18.355),"yaw":3.,"strike":7.,"peel":5.,"lift":.045}],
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
    var breath:=Keys.settle(s,.86,.9,1.1,.8)
    Stage.trunk(cast,step.hips(s),0.,Keys.at(WAIST,s),Keys.at(TORSO,s),(Keys.at(CHEST,s) as Vector3)+Vector3(breath,0.,0.))
    Stage.head(cast,0.,Keys.at(HEAD,s))
    step.legs(cast,s)
    _arm(cast,t,s)

const REACH:=[[.08,Vector3(.474,.802,19.190)],[.38,Vector3(.430,.940,18.780)],[.72,Vector3(.372,1.060,18.480)],[.86,Vector3(.374,1.062,18.474)],
    [1.18,Vector3(.300,.985,18.690)],[1.36,Vector3(.298,.980,18.692)],[1.60,Vector3(.345,1.058,18.425)],[TOUCH,Vector3(.381,1.078,18.270)]]
const LIFT:=[[0.,-30.],[.38,0.],[.72,12.],[.86,13.],[1.18,24.],[1.36,24.],[TOUCH,-18.],[SHOVE,-18.],[3.72,-6.]]
# The elbow hangs until the palm has to face the steel.
const ELBOW:=[[.38,Vector3(.80,-.42,.30)],[1.36,Vector3(.80,-.48,.30)],[1.58,Vector3(.96,.30,.16)],[1.78,Vector3(.34,1.,.10)]]
const FREE:=[[.30,1.],[.72,.55],[.86,.55],[1.18,1.],[1.38,1.],[1.72,0.]]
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
    var w:=S.edge(s,.08,.42)
    if w<1.:Stage.ease_arm(cast,rest,w)
    _fingers(cast,s)

const OPEN:=[[.12,0.],[.62,.90],[.84,.80],[1.16,.0],[1.38,.0],[1.70,1.],[2.10,.92],[3.30,.92],[3.42,1.]]
static func _fingers(cast,s:float)->void:
    if not is_instance_valid(cast.kneel_hand):cast._relax_plate(71.109)
    if not is_instance_valid(cast.kneel_hand) or cast.palm_open.is_empty():return
    var i:=roundi(16.*float(Keys.at(OPEN,s)))
    cast.kneel_hand.mesh=cast.palm_open[i-1] if i>0 else cast.norm_mesh
