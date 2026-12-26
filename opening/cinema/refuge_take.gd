## 09C-09D. In over the sill at a run; she plants and turns, and the wall stops
## her. Back to the steel, palm flat on it, she blows. Then she hears what is
## missing. She looks to the door, comes off the wall, and goes to look out.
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
const STILL:=124.12           # she stops breathing to listen

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)

# --- where she goes --------------------------------------------------------------
const HIPS:=[[121.40,Vector3(-.085,.862,15.950)],[121.62,Vector3(-.070,.862,16.950)],[121.81,Vector3(-.051,.862,17.830)],[121.95,Vector3(-.045,.866,18.440)],
    [122.07,Vector3(-.058,.846,18.920)],[122.20,Vector3(-.120,.826,19.300)],[122.34,Vector3(-.275,.820,19.545)],[122.46,Vector3(-.480,.812,19.650)],[122.55,Vector3(-.584,.798,19.680)],
    [122.67,Vector3(-.570,.776,19.680)],[122.85,Vector3(-.584,.750,19.672)],[123.25,Vector3(-.588,.730,19.665)],[124.78,Vector3(-.588,.726,19.660)],
    [125.02,Vector3(-.570,.758,19.645)],[125.20,Vector3(-.508,.812,19.590)],[125.46,Vector3(-.410,.846,19.370)],[125.80,Vector3(-.335,.858,19.060)],[126.09,Vector3(-.320,.846,18.880)],
    [126.34,Vector3(-.320,.812,18.730)],[126.50,Vector3(-.320,.792,18.692)],[126.90,Vector3(-.320,.794,18.692)]]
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
    [122.68,Vector3(-5.,0.,0.)],[122.90,Vector3(-8.,0.,0.)],[124.78,Vector3(-8.,0.,0.)],[125.06,Vector3(-1.,0.,-2.)],[125.33,Vector3(6.,0.,0.)],[125.98,Vector3(6.,0.,0.)],[126.36,Vector3(9.,0.,1.)]]
const CHEST:=[[121.60,Vector3(22.,0.,0.)],[121.95,Vector3(19.,-6.,0.)],[122.10,Vector3(7.,14.,-6.)],[122.30,Vector3(-3.,16.,-12.)],[122.46,Vector3(-7.,7.,-5.)],[WALL,Vector3(-8.,1.,0.)],
    [122.68,Vector3(0.,-3.,1.)],[122.92,Vector3(-7.,-2.,1.)],[123.35,Vector3(-6.,-1.,1.)],[123.62,Vector3(-2.,-1.,1.)],[STILL,Vector3(-3.,0.,1.)],[124.30,Vector3(-4.,2.,0.)],[124.56,Vector3(-3.,12.,-1.)],
    [124.80,Vector3(-2.,13.,-1.)],[125.05,Vector3(12.,20.,-4.)],[125.33,Vector3(22.,14.,-1.)],[125.88,Vector3(18.,2.,0.)],[126.12,Vector3(24.,-4.,2.)],[126.40,Vector3(34.,-9.,4.)],[126.52,Vector3(34.,-9.,4.)],[126.68,Vector3(29.,-8.,3.)],[126.90,Vector3(29.,-8.,3.)]]
const HEAD:=[[121.60,Vector3(4.,0.,0.)],[121.98,Vector3(5.,4.,0.)],[122.16,Vector3(8.,22.,-3.)],[122.44,Vector3(5.,2.,0.)],[WALL,Vector3(1.,0.,0.)],[122.66,Vector3(13.,-2.,0.)],[122.90,Vector3(-12.,-5.,2.)],
    [123.34,Vector3(-11.,-6.,2.)],[123.66,Vector3(21.,-7.,3.)],[124.00,Vector3(19.,-6.,3.)],[STILL,Vector3(17.,-4.,2.)],[124.24,Vector3(-2.,4.,0.)],[124.34,Vector3(-2.,6.,0.)],[124.54,Vector3(1.,66.,-3.)],[124.88,Vector3(1.,68.,-3.)],
    [125.18,Vector3(3.,46.,-2.)],[125.53,Vector3(4.,16.,0.)],[125.98,Vector3(4.,2.,0.)],[126.24,Vector3(5.,17.,0.)],[126.38,Vector3(5.,15.,0.)],[126.50,Vector3(4.,-7.,0.)],[126.66,Vector3(0.,-8.,0.)],[126.90,Vector3(0.,-8.,0.)]]

## Hard breath: fast in, slow out. 0 empty .. 1 full.
static func _breath(s:float,period:float)->float:
    var u:=fposmod(s,period)/period
    return smoothstep(0.,.36,u)*(1.-smoothstep(.40,1.,u))

static func pose(cast,t:float)->void:
    var s:=clock(t)
    var step:=steps()
    var yaw:=step.yaw_at(s)
    var going:=1.-smoothstep(122.0,122.3,s)+smoothstep(125.13,125.43,s)*(1.-smoothstep(126.0,126.3,s))
    var sway:=step.carriage(s,.35*going)
    # Four great breaths against the wall, then none while she listens.
    var hard:=smoothstep(122.56,122.86,s)*(1.-smoothstep(STILL-.05,STILL+.10,s))
    var air:=_breath(s-122.62,lerpf(.62,.80,smoothstep(122.8,124.0,s)))*hard
    var hips:=step.hips(s)
    hips.y+=.010*air
    Stage.sit(cast,hips,yaw,Keys.at(SEAT,s)+(sway[0] as Vector3)*going,Keys.at(CHEST,s)+(sway[2] as Vector3)*going+Vector3(-5.5*air,0.,0.))
    var on:=feet(s)
    Stage.legs(cast,on[0],on[1])
    _arm(cast,s,step,air)
    Stage.head(cast,yaw,Keys.at(HEAD,s)+Vector3(3.*air,0.,0.))

# --- the arm ---------------------------------------------------------------------
# [swing, out, elbow]
const FREE:=[[121.60,Vector3(20.,26.,90.)],[121.98,Vector3(6.,27.,84.)],[122.16,Vector3(34.,42.,58.)],[122.32,Vector3(6.,46.,38.)],[122.46,Vector3(-34.,34.,36.)],
    [124.98,Vector3(-26.,38.,34.)],[125.20,Vector3(-16.,42.,38.)],[125.38,Vector3(8.,34.,60.)],[125.54,Vector3(22.,26.,74.)],[125.88,Vector3(10.,25.,70.)],[126.24,Vector3(20.,25.,82.)],[126.50,Vector3(24.,24.,84.)],[126.68,Vector3(33.,24.,88.)],[126.90,Vector3(33.,24.,88.)]]
const PRESSED:=[[122.30,0.],[122.48,1.],[125.00,1.],[125.20,0.]]
const SPOT:=Vector3(-.945,.665,20.070)
static func _arm(cast,s:float,step:Footwork,air:float)->void:
    var free:Vector3=Keys.at(FREE,s)
    var running:=1.-smoothstep(121.95,122.12,s)
    free=free.lerp(step.pump(s),running)
    Stage.loose(cast,free.x,free.y,free.z)
    var on:float=Keys.at(PRESSED,s)
    if on>0.:
        var held:=Stage.arm(cast)
        Stage.palm(cast,SPOT,Vector3.RIGHT,Vector3(0.,-.95,.30),lerpf(.10,0.,on))
        Stage.ease_arm(cast,held,on)
    Stage.fingers(cast,Keys.at([[122.05,0.],[122.25,1.],[123.3,1.],[123.8,.7],[124.78,.7],[124.98,1.],[125.28,.2],[126.50,.2],[126.68,.8]],s))
