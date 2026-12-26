## 02A-02C. She makes for the steel and goes down behind it with her shoulder
## against it while the machine drives by on the other side. Only her head
## moves, after the sound. When it has gone she comes up out of the kneel turning, and limps back
## for the plate. Times are seconds of the film. World coordinates, metres.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Find=preload("res://opening/cinema/yard_find.gd")
const FROM:=Find.LAST
const CUT:=16.5                        # 03Reach
const UP:=21.15                        # she starts to rise

static func owns(t:float)->bool:
    return clock(t)>=FROM and t<CUT

static func clock(t:float)->float:
    return Beats.pace_time(t)

# --- to the steel ----------------------------------------------------------------
const HIDE_YAW:=66.
const HIDE:=Vector3(-1.850,.470,2.235)
const LEFT:=Vector3(-2.527,0.,2.404)
const TOE_AT:=Vector3(-.7345,0.,2.557)
const LAST_RIGHT:=Vector3(-1.380,0.,2.290)
const HIPS:=[[FROM,Vector3(-0.2,0.858,2.745)],[12.90,Vector3(-0.215,0.836,2.752)],[13.22,Vector3(-0.345,0.824,2.762)],[13.56,Vector3(-0.62,0.818,2.718)],[13.90,Vector3(-0.965,0.814,2.632)],
    [14.22,Vector3(-1.34,0.812,2.505)],[14.60,Vector3(-1.85,0.758,2.335)],[14.82,Vector3(-1.965,0.665,2.275)],[15.06,Vector3(-1.925,0.545,2.245)],[15.30,Vector3(-1.865,0.466,2.235)],[15.60,HIDE],
    [UP,Vector3(-1.85,0.472,2.235)]]
const FACING:=[[FROM,Find.KNEEL_YAW],[12.90,4.],[13.18,29.],[13.52,57.],[13.90,70.],[14.30,73.],[14.80,71.],[15.30,HIDE_YAW]]

static var _dash:Footwork
static func dash()->Footwork:
    if _dash==null:
        _dash=Footwork.new(HIPS,FACING,[[0.,0.]],[
            ["L",5.20,12.92,{"at":Find.LEFT,"yaw":12.,"peel":16.,"pivot":8.}],["R",11.8,13.22,{"at":Find.RIGHT_STAND,"yaw":-7.,"peel":24.,"pivot":24.}],
            ["L",13.22,13.56,{"at":Vector3(-.610,0.,2.930),"yaw":46.,"lift":.040,"strike":5.,"peel":20.}],["R",13.54,13.90,{"yaw":66.,"lift":.040,"strike":6.,"peel":20.}],
            ["L",13.88,14.22,{"yaw":76.,"lift":.040,"strike":6.,"peel":18.}],["R",14.20,99.,{"at":LAST_RIGHT,"yaw":74.,"lift":.040,"strike":6.}],
            ["L",14.66,99.,{"at":LEFT,"yaw":82.}]],.175)
        _dash.apart=.35
        _dash.sway=.6
        _dash.bob=.5
    return _dash

# --- and back --------------------------------------------------------------------
const WALK:=[[UP,Vector3(-1.850,.476,2.235)],[21.38,Vector3(-1.885,.570,2.240)],[21.55,Vector3(-1.920,.670,2.252)],[21.72,Vector3(-1.950,.750,2.270)],
    [21.90,Vector3(-1.945,.800,2.285)],[22.30,Vector3(-1.800,.836,2.290)],[22.68,Vector3(-1.660,.846,2.330)],[23.06,Vector3(-1.405,.852,2.395)],
    [23.46,Vector3(-1.110,.858,2.520)],[24.04,Vector3(-.750,.848,2.710)],[24.50,Vector3(-.460,.858,2.870)],[25.20,Vector3(-.020,.848,3.060)]]
const HEADING:=[[UP,HIDE_YAW],[21.88,64.],[22.30,22.],[22.68,-24.],[23.06,-68.],[23.46,-104.],[23.90,-118.],[25.20,-114.]]
const STEP:=Vector3(-1.625,0.,2.225)        # where the leg she knelt on comes to stand

static var _walk:Footwork
static func walk()->Footwork:
    if _walk==null:
        # Round to her right in small steps, the torn leg never long alone.
        _walk=Footwork.new(WALK,HEADING,[[0.,0.]],[
            ["L",14.66,21.90,{"at":LEFT,"yaw":82.,"peel":-9.}],["R",21.92,22.36,{"at":STEP,"yaw":42.,"strike":0.,"peel":18.,"pivot":0.}],
            ["L",22.30,22.72,{"at":Vector3(-2.075,0.,2.300),"yaw":0.,"peel":18.,"pivot":-15.}],["R",22.68,23.12,{"at":Vector3(-1.330,0.,2.575),"yaw":-46.,"peel":18.,"pivot":-6.}],
            ["L",23.06,23.54,{"at":Vector3(-1.345,0.,2.095),"yaw":-88.,"peel":24.}],["R",23.46,24.16,{"yaw":-118.,"peel":24.}],
            ["L",24.04,24.62,{"yaw":-117.,"lift":.036,"peel":24.}],["R",24.50,25.32,{"yaw":-120.,"peel":24.}],
            ["L",25.20,25.78,{"yaw":-113.,"lift":.036,"peel":24.}]],.175)
        _walk.apart=.35
        _walk.sway=1.
    return _walk

# Right boot: at the steel it goes back on to its toe and the knee comes down.
# Rising, she draws it up under her again and sets it flat, turned out.
const RIGHT_BOOT:=[[14.46,LAST_RIGHT,Vector3(74.,0.,0.)],[14.57,Vector3(-1.350,.030,2.302),Vector3(74.,12.,0.)],[14.70,Vector3(-1.120,.062,2.395),Vector3(73.,34.,0.)],[14.86,Vector3(-.900,.056,2.485),Vector3(70.,62.,0.)],
    [15.04,TOE_AT,Vector3(HIDE_YAW,84.,0.),"hit"],[15.30,TOE_AT+Vector3(0.,.017,0.),Vector3(HIDE_YAW,108.,0.)],[21.34,TOE_AT+Vector3(0.,.017,0.),Vector3(HIDE_YAW,108.,0.)],
    [21.50,Vector3(-.840,.030,2.520),Vector3(64.,92.,0.)],[21.62,Vector3(-1.120,.018,2.435),Vector3(60.,60.,0.)],[21.74,Vector3(-1.420,.020,2.325),Vector3(50.,26.,0.)],
    [21.84,Vector3(-1.580,.012,2.250),Vector3(44.,8.,0.)],[21.92,STEP,Vector3(42.,0.,0.)]]

static func feet(s:float)->Array:
    var by:=dash() if s<UP else walk()
    var down:=s>=14.46 and s<21.92
    return [by.boot(s,"L"),Stage.boot(RIGHT_BOOT,s) if down else by.boot(s,"R"),"R" if down else ""]

# --- her body --------------------------------------------------------------------
const SEAT:=[[FROM,Vector3(2.,0.,0.)],[12.95,Vector3(8.,0.,-2.)],[13.40,Vector3(6.,0.,0.)],[14.20,Vector3(4.,0.,0.)],[14.56,Vector3(2.,0.,4.)],[14.80,Vector3(0.,0.,9.)],[15.05,Vector3(-6.,0.,13.)],
    [15.30,Vector3(-11.,0.,16.)],[UP,Vector3(-10.5,0.,15.5)],[21.45,Vector3(2.,0.,8.)],[21.70,Vector3(9.,0.,2.)],[22.05,Vector3(4.,0.,0.)],[22.50,Vector3.ZERO]]
const CHEST:=[[FROM,Vector3(6.,-26.5,0.)],[12.86,Vector3(9.,-12.,0.)],[13.10,Vector3(16.,8.,-3.)],[13.40,Vector3(18.,6.,-3.)],[14.20,Vector3(18.,2.,0.)],[14.56,Vector3(22.,-4.,3.)],
    [14.85,Vector3(32.,-8.,6.)],[15.30,Vector3(38.,-8.,5.)],[15.70,Vector3(34.,-8.,4.)],[UP,Vector3(34.,-8.,4.)],[21.45,Vector3(36.,-15.,2.)],[21.75,Vector3(28.,-17.,-2.)],
    [22.10,Vector3(13.,-13.,0.)],[22.60,Vector3(6.,-4.,0.)],[23.10,Vector3(6.,0.,0.)]]

static func pose(cast,t:float)->void:
    var s:=clock(t)
    var way:=dash() if s<UP else walk()
    var yaw:=way.yaw_at(s)
    var going:=smoothstep(12.9,13.3,s)*(1.-smoothstep(14.4,14.9,s))+smoothstep(22.0,22.7,s)
    var b:=way.beat(s)
    var bad:=smoothstep(.1,.95,-float(b.over))*smoothstep(22.3,22.9,s)
    var sway:=way.carriage(s,1.)
    var seat:Vector3=Keys.at(SEAT,s)+(sway[0] as Vector3)*going+Vector3(2.,0.,-1.5)*bad
    var chest:Vector3=Keys.at(CHEST,s)+(sway[2] as Vector3)*going+Vector3(5.,0.,-5.5)*bad
    var hips:=way.hips(s)
    hips.y-=.010*bad
    Stage.sit(cast,hips,yaw,seat,chest)
    var on:=feet(s)
    Stage.legs(cast,on[0],on[1],on[2])
    _hand(cast,s,way)
    Stage.head(cast,yaw,_look(cast,yaw,s))

# --- the arm ---------------------------------------------------------------------
# Down there it hangs beside the thigh.
const ARM:=[[FROM,Vector3(8.,22.,32.)],[13.00,Vector3(4.,24.,54.)],[14.30,Vector3(8.,22.,60.)],[14.62,Vector3(24.,18.,56.)],[15.00,Vector3(31.,18.,42.)],[15.40,Vector3(32.,18.,34.)],
    [UP,Vector3(32.,18.,34.)],[21.50,Vector3(26.,18.,42.)],[21.72,Vector3(17.,21.,48.)],[21.92,Vector3(8.,27.,46.)],[22.35,Vector3(11.,31.,48.)],[22.75,Vector3(12.,32.,48.)],
    [23.15,Vector3(8.,28.,40.)]]
static func _hand(cast,s:float,way:Footwork)->void:
    var free:Vector3=Keys.at(ARM,s)
    free=free.lerp(way.pump(s),smoothstep(13.0,13.35,s)*(1.-smoothstep(14.05,14.45,s))+smoothstep(22.8,23.5,s))
    if s>23.:free.y=maxf(free.y,25.)
    Stage.loose(cast,free.x,free.y,free.z)
    Stage.fingers(cast,0.)

# --- her eyes --------------------------------------------------------------------
const STEEL:=Vector3(-2.10,1.05,2.05)
const PLATE:=Vector3(1.21,0.,2.21)
static func _look(cast,yaw:float,s:float)->Vector3:
    var ahead:=Stage.gaze(cast,yaw,[[FROM,Find.NOISE],[13.02,STEEL],[13.55,Vector3(-3.3,.80,2.00)],[14.40,Vector3(-2.75,.20,1.85)]],s)
    # From her right, along the steel, to her left: at the pace it drives.
    var down:Vector3=Keys.at([[14.90,Vector3(24.,-14.,0.)],[15.55,Vector3(8.,-46.,0.)],[16.60,Vector3(7.,-45.,0.)],[19.60,Vector3(1.,-8.,0.)],[20.80,Vector3(1.,-8.,0.)],[21.25,Vector3(6.,-52.,0.)],
    [21.60,Vector3(8.,-58.,0.)]],s)
    var look:=ahead.lerp(down,smoothstep(14.40,14.90,s))
    var back:=Stage.gaze(cast,yaw,[[21.9,PLATE],[25.2,PLATE]],s) if s>21.3 else Vector3.ZERO
    if s>21.3:look=look.lerp(back,smoothstep(21.55,22.35,s))
    return look

## What the camera behind her is set on while she runs for it.
static func chase(s:float)->Vector3:
    return Keys.at([[13.30,Vector3(-.500,1.190,2.760)],[13.90,Vector3(-1.060,1.120,2.660)],[14.35,Vector3(-1.480,1.020,2.560)],[14.90,Vector3(-1.780,.920,2.520)],[15.60,Vector3(-1.780,.880,2.500)]],s)

## The way she goes without the rocking of the steps, for the camera beside her.
static func trail(s:float)->Vector3:
    var p:Vector3=Keys.at(WALK,s)
    return Vector3(p.x,0.,p.z)
