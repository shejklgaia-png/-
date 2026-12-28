## 09C-09D. In over the sill at a run; she plants and turns, and the wall stops
## her. Back to the steel, palm flat on it, she stands and waits for him. Nobody
## comes. She turns her face to the door, comes off the wall and looks out.
## Times are seconds of the film. World coordinates, metres. The box opens to
## -z; its near wall is on her right as she runs in.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const CUT:=62.202             # 09C
const LAST:=S.CRATE_SEEN      # 10A, through her eyes
const WALL:=122.55            # her back is on the steel
const STILL:=124.12           # she has waited long enough

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)

# --- where she goes --------------------------------------------------------------
const HIPS:=[[121.40,Vector3(-0.085,0.862,15.95)],[121.62,Vector3(-0.07,0.862,16.95)],[121.81,Vector3(-0.051,0.862,17.83)],[121.95,Vector3(-0.045,0.866,18.44)],[122.07,Vector3(-0.058,0.846,18.92)],
    [122.20,Vector3(-0.12,0.826,19.3)],[122.34,Vector3(-0.275,0.82,19.55)],[122.46,Vector3(-0.48,0.812,19.65)],[122.55,Vector3(-0.584,0.824,19.68)],[122.85,Vector3(-0.586,0.846,19.67)],
    [124.78,Vector3(-0.586,0.846,19.67)],[125.02,Vector3(-0.568,0.850,19.65)],[125.20,Vector3(-0.508,0.858,19.59)],[125.46,Vector3(-0.41,0.867,19.37)],[125.80,Vector3(-0.335,0.872,19.06)],
    [126.09,Vector3(-0.32,0.870,18.88)],[126.34,Vector3(-0.32,0.863,18.73)],[126.52,Vector3(-0.32,0.860,18.69)]]
const TURN:=[[121.40,180.],[121.98,181.],[122.14,196.],[122.30,232.],[122.44,258.],[122.56,270.],[124.80,270.],[125.02,278.],[125.20,296.],[125.46,331.],[125.76,351.],[126.05,361.],[126.36,362.]]
const GAIT:=[[121.40,1.],[122.05,1.],[122.24,.3],[122.40,0.]]

static var _steps:Footwork
static func steps()->Footwork:
    if _steps==null:
        _steps=Footwork.new(HIPS,TURN,GAIT,[
            ["L",121.45,121.625,{"at":Vector3(.125,0.,16.550),"yaw":180.}],["R",121.765,121.925,{"at":Vector3(-.228,0.,17.973),"yaw":181.}],
            ["L",122.07,122.42,{"at":Vector3(.095,0.,19.270),"yaw":190.,"strike":13.,"peel":24.,"pivot":58.,"roll":.26,"arc":.08}],["R",122.33,125.215,{"at":Vector3(-.330,0.,19.855),"yaw":252.,"strike":10.,"peel":24.,"pivot":44.,"roll":.30}],
            ["L",122.70,124.97,{"at":Vector3(-.215,0.,19.400),"yaw":288.,"strike":6.,"peel":18.}],["L",125.205,125.77,{"at":Vector3(-.565,0.,19.170),"yaw":326.,"strike":8.,"peel":22.,"pivot":26.,"roll":.32,"lift":.026}],
            ["R",125.68,199.,{"at":Vector3(-.015,0.,18.930),"yaw":347.,"arc":.06}],["L",126.12,199.,{"at":Vector3(-.500,0.,18.640),"yaw":364.,"strike":8.}]],.170)
        _steps.apart=.41
        _steps.bob=.6
        _steps.sway=.6
    return _steps

static func feet(s:float)->Array:
    return [steps().boot(s,"L"),steps().boot(s,"R")]

# --- her body --------------------------------------------------------------------
const SEAT:=[[121.60,Vector3(8.,0.,0.)],[121.95,Vector3(6.,0.,0.)],[122.10,Vector3(-2.,0.,-3.)],[122.30,Vector3(-7.,0.,-7.)],[122.46,Vector3(-9.,0.,-3.)],[WALL,Vector3(-9.,0.,0.)],
    [122.85,Vector3(-7.,0.,0.)],[124.78,Vector3(-7.,0.,0.)],[125.06,Vector3(-1.,0.,-2.)],[125.33,Vector3(6.,0.,0.)],[125.98,Vector3(6.,0.,0.)],[126.36,Vector3(9.,0.,1.)]]
const CHEST:=[[121.60,Vector3(22.,0.,0.)],[121.95,Vector3(19.,-6.,0.)],[122.10,Vector3(7.,14.,-6.)],[122.30,Vector3(-3.,16.,-12.)],[122.46,Vector3(-7.,7.,-5.)],[WALL,Vector3(-8.,1.,0.)],
    [122.85,Vector3(-5.,0.,0.)],[STILL,Vector3(-5.,0.,0.)],[124.58,Vector3(-4.,11.,0.)],[124.80,Vector3(-3.,13.,-1.)],[125.05,Vector3(10.,19.,-3.)],[125.33,Vector3(20.,14.,-1.)],
    [125.88,Vector3(18.,2.,0.)],[126.12,Vector3(23.,-4.,2.)],[126.44,Vector3(30.,-8.,3.)]]
const HEAD:=[[121.60,Vector3(4.,0.,0.)],[121.98,Vector3(5.,4.,0.)],[122.16,Vector3(6.,20.,0.)],[122.44,Vector3(3.,2.,0.)],[WALL,Vector3(0.,0.,0.)],[STILL,Vector3(0.,0.,0.)],[124.50,Vector3(1.,66.,0.)],
    [124.88,Vector3(1.,68.,0.)],[125.18,Vector3(3.,46.,0.)],[125.53,Vector3(4.,16.,0.)],[125.98,Vector3(4.,2.,0.)],[126.44,Vector3(1.,-8.,0.)]]

static func pose(cast,t:float)->void:
    var s:=clock(t)
    var step:=steps()
    var yaw:=step.yaw_at(s)
    var going:=1.-smoothstep(122.0,122.3,s)+smoothstep(125.13,125.43,s)*(1.-smoothstep(126.0,126.3,s))
    var sway:=step.carriage(s,.35*going)
    Stage.sit(cast,step.hips(s),yaw,Keys.at(SEAT,s)+(sway[0] as Vector3)*going,Keys.at(CHEST,s)+(sway[2] as Vector3)*going)
    var on:=feet(s)
    Stage.legs(cast,on[0],on[1])
    _arm(cast,s,step)
    Stage.head(cast,yaw,Keys.at(HEAD,s))

# --- the arm ---------------------------------------------------------------------
# [swing, out, elbow]
const FREE:=[[121.60,Vector3(20.,26.,90.)],[121.98,Vector3(6.,27.,84.)],[122.16,Vector3(34.,42.,58.)],[122.32,Vector3(6.,46.,38.)],[122.46,Vector3(-34.,34.,36.)],[124.98,Vector3(-26.,38.,34.)],
    [125.20,Vector3(-16.,42.,38.)],[125.50,Vector3(6.,30.,50.)],[125.88,Vector3(8.,25.,48.)],[126.50,Vector3(16.,24.,60.)]]
const PRESSED:=[[122.30,0.],[122.48,1.],[125.00,1.],[125.20,0.]]
const SPOT:=Vector3(-.945,.741,20.070)
static func _arm(cast,s:float,step:Footwork)->void:
    var free:Vector3=Keys.at(FREE,s)
    var running:=1.-smoothstep(121.95,122.12,s)
    free=free.lerp(step.pump(s),running)
    Stage.loose(cast,free.x,free.y,free.z)
    var on:float=Keys.at(PRESSED,s)
    if on>0.:
        var held:=Stage.arm(cast)
        Stage.palm(cast,SPOT,Vector3.RIGHT,Vector3(0.,-.95,.30),lerpf(.10,0.,on))
        Stage.ease_arm(cast,held,on)
    Stage.fingers(cast,Keys.at([[122.05,0.],[122.25,1.],[123.3,1.],[123.8,.7],[124.78,.7],[124.98,1.],[125.28,.2]],s))
