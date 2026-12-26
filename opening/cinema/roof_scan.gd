## 07B-07C. The machine's light goes over the scrap, then Crate, then her. She
## gives ground two steps at a time and keeps her face to it. He turns to face
## the thing and backs up to her. The light finds her: she stands in it as she
## stood. She looks at him once, and they turn and run. Times are seconds of the film. World coordinates.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const EscapeRun=preload("res://opening/cinema/escape_run.gd")
const CUT:=47.58
const LAST:=Beats.PAIR_FROM   # 07D: side by side at a run
const RUN:=EscapeRun.TURNED   # the first boot of the sprint, her left

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)

# --- her -------------------------------------------------------------------------
const HIPS:=[[104.00,Vector3(-1.16,0.85,-10.01)],[105.92,Vector3(-1.16,0.85,-10.01)],[106.45,Vector3(-1.19,0.852,-9.79)],[107.02,Vector3(-1.215,0.846,-9.54)],[107.30,Vector3(-1.21,0.85,-9.515)],
    [108.50,Vector3(-1.215,0.85,-9.51)],[109.08,Vector3(-1.24,0.85,-9.27)],[109.62,Vector3(-1.25,0.846,-9.03)],[109.95,Vector3(-1.252,0.848,-8.975)],[110.50,Vector3(-1.252,0.848,-8.965)],
    [111.02,Vector3(-1.25,0.846,-8.76)],[111.42,Vector3(-1.25,0.846,-8.69)],[111.70,Vector3(-1.25,0.822,-8.65)],[112.08,Vector3(-1.225,0.814,-8.43)],[112.36,Vector3(-1.155,0.836,-8.18)],
    [RUN,Vector3(-1.13,0.846,-7.9)],[112.80,Vector3(-1.131,0.846,-7.576)]]
const TURN:=[[104.00,-3.],[106.60,-3.],[107.25,-10.],[108.40,-10.],[109.20,-3.],[111.10,0.],[111.60,-4.],[111.85,-37.],[112.03,-77.],[112.17,-105.],[112.34,-134.],[RUN,-167.],[112.84,-180.]]
const GAIT:=[[0.,0.]]

static var _steps:Footwork
static func steps()->Footwork:
    if _steps==null:
        _steps=Footwork.new(HIPS,TURN,GAIT,[
            ["L",90.,106.02,{"at":Vector3(-1.352,0.,-10.160),"yaw":6.,"peel":-7.,"still":true}],["R",90.,106.62,{"at":Vector3(-.965,0.,-9.850),"yaw":-6.,"peel":-7.,"still":true}],
            ["L",106.40,108.72,{"at":Vector3(-1.415,0.,-9.660),"yaw":7.,"peel":-7.,"strike":-10.,"lift":.036}],["R",106.98,109.22,{"at":Vector3(-1.020,0.,-9.390),"yaw":-15.,"peel":-7.,"strike":-10.,"lift":.036}],
            ["L",109.08,110.60,{"at":Vector3(-1.440,0.,-9.130),"yaw":8.,"peel":-7.,"strike":-10.,"lift":.036}],["R",109.58,111.68,{"at":Vector3(-1.060,0.,-8.800),"yaw":-14.,"peel":10.,"strike":-10.,"lift":.036}],
            ["L",111.00,112.06,{"at":Vector3(-1.385,0.,-8.480),"yaw":4.,"peel":30.,"strike":-9.,"lift":.030,"pivot":-66.,"roll":.40}],
            ["R",112.04,112.72,{"at":Vector3(-1.560,0.,-7.980),"yaw":-76.,"peel":31.,"strike":-25.,"slap":.5,"pivot":-96.,"roll":.64,"lift":.04}],
            ["L",RUN,199.,{"at":Vector3(-.942,0.,-7.760),"yaw":-180.,"strike":-6.,"lift":.10,"arc":.075}]],.175)
        _steps.apart=.40
    return _steps

const SEAT:=[[104.00,Vector3(3.,0.,0.)],[107.10,Vector3(1.,0.,0.)],[111.10,Vector3(1.,0.,0.)],[111.70,Vector3(4.,0.,0.)],[112.06,Vector3(5.,0.,-2.)],[112.36,Vector3(11.,0.,-1.)],[RUN,Vector3(14.,-6.,0.)]]
const CHEST:=[[104.00,Vector3(6.,-3.,0.)],[106.90,Vector3(6.,-3.,0.)],[107.50,Vector3(6.,-8.,0.)],[108.40,Vector3(6.,-8.,0.)],[109.10,Vector3(5.,-2.,0.)],[111.02,Vector3(5.,0.,0.)],
    [111.26,Vector3(4.,-14.,0.)],[111.44,Vector3(5.,-15.,0.)],[111.70,Vector3(17.,-22.,3.)],[111.95,Vector3(24.,-24.,5.)],[112.18,Vector3(28.,-20.,4.)],[112.40,Vector3(31.,-6.,1.)],
    [RUN,Vector3(33.,12.,0.)]]
# [swing, out, elbow]
const REACHES:=[[104.00,Vector3(8.,23.,40.)],[111.48,Vector3(8.,23.,42.)],[111.74,Vector3(2.,27.,62.)],[112.02,Vector3(-24.,31.,86.)],[112.20,Vector3(-32.,30.,84.)],[112.42,Vector3(4.,27.,96.)],
    [RUN,Vector3(34.,24.,101.)]]

static func feet(s:float)->Array:
    return [steps().boot(s,"L"),steps().boot(s,"R")]

static func _her(cast,s:float)->void:
    var walk:=steps()
    var yaw:=walk.yaw_at(s)
    var sway:=walk.carriage(s,.4*(1.-smoothstep(111.6,111.9,s)))
    var chest:Vector3=Keys.at(CHEST,s)+(sway[2] as Vector3)
    var hips:=walk.hips(s)
    if s>RUN:
        var run:=EscapeRun.bolt().at(s)
        hips=Vector3(run.x,hips.y,run.z)
    Stage.sit(cast,hips,yaw,Keys.at(SEAT,s)+(sway[0] as Vector3),chest)
    var on:=feet(s)
    Stage.legs(cast,on[0],on[1])
    var a:Vector3=Keys.at(REACHES,s)
    Stage.loose(cast,a.x,a.y,a.z)
    Stage.fingers(cast,.2)
    Stage.head(cast,yaw,_look(cast,yaw,s))
    _keep(cast,s)

## The machine's eye follows the ground she covers, not every sway of her hips.
const TRACKED:=[[104.,Vector3(-1.19,0.,-9.95)],[106.2,Vector3(-1.19,0.,-9.92)],[107.2,Vector3(-1.21,0.,-9.52)],[108.6,Vector3(-1.215,0.,-9.47)],[109.7,Vector3(-1.25,0.,-9.02)],[110.5,Vector3(-1.252,0.,-8.95)],[111.1,Vector3(-1.250,0.,-8.76)],[111.7,Vector3(-1.250,0.,-8.70)]]
static func _keep(cast,s:float)->void:
    var w:=1.-smoothstep(111.60,112.02,s)
    if w<=0.:return
    var kept:Transform3D=cast.rig.global_transform
    var there:Vector3=cast.player.global_position
    cast.player.global_position=there.lerp(Keys.at(TRACKED,s),w)
    cast.rig.global_transform=kept

const EYE_OF_IT:=Vector3(.1,3.3,-20.)
const HIM:=Vector3(.26,.95,-11.10)
# Out of the turn the face is given as a heading in the world, and up.
const FACING:=[[111.02,Vector2(-4.,9.)],[111.22,Vector2(-64.,-3.)],[111.46,Vector2(-66.,-3.)],[111.72,Vector2(-62.,-2.)],[111.95,Vector2(-104.,0.)],[112.20,Vector2(-152.,2.)],[112.42,Vector2(-176.,4.)],[RUN,Vector2(-182.,4.)],[113.4,Vector2(-181.,5.)]]
static func _look(cast,yaw:float,s:float)->Vector3:
    var lean:=Stage.gaze(cast,yaw,[[104.,EYE_OF_IT],[106.40,EYE_OF_IT],[106.95,HIM],[108.42,HIM],[108.95,EYE_OF_IT]],s)
    if s<111.02:return lean
    var rows:=FACING.map(func(r):return [r[0],Vector3(r[1].x,r[1].y,0.)])
    var to:Vector3=Keys.at(rows,s)
    return lean.lerp(Vector3(-to.y,to.x-yaw,0.),smoothstep(111.02,111.10,s))

# --- him -------------------------------------------------------------------------
const ROOT:=[[104.,Vector3(.320,0.,-11.120)],[108.76,Vector3(.320,0.,-11.120)],[109.36,Vector3(.318,0.,-10.750),-1.],[109.52,Vector3(.316,0.,-10.700),-1.],[110.60,Vector3(.270,0.,-9.560),-1.],[111.40,Vector3(.232,0.,-8.700),-1.],[111.84,Vector3(.218,0.,-8.420),-1.],
    [112.56,Vector3(.218,0.,-8.420)],[112.86,Vector3(.246,0.,-8.200)],[113.20,Vector3(.347,0.,-7.480)],[113.60,Vector3(.516,0.,-6.320)],[114.00,Vector3(.712,0.,-5.000)],[115.00,Vector3(1.208,0.,-1.620)],[115.90,Vector3(1.665,0.,1.500)]]
const HULL:=[[104.,92.],[108.22,92.],[108.38,86.],[108.62,34.],[108.80,1.],[108.94,-3.],[109.12,1.],[111.84,1.],[112.06,1.],[112.20,12.],[112.50,104.],[112.76,176.],[112.92,192.],[113.10,188.3]]
const SEES:=[[104.00,-70.],[108.20,-70.],[108.60,-40.],[108.90,-2.],[110.98,2.],[111.24,56.],[111.80,50.],[112.18,42.],[112.56,40.],[112.84,8.],[113.10,0.]]
const EYE:=[[104.00,1.18],[108.22,1.18],[108.90,1.24],[110.98,1.24],[111.24,1.08],[112.20,1.04],[113.10,1.]]
const LEAN:=[[104.00,Vector3(0.,-8.,-2.)],[106.84,Vector3(0.,-8.,-2.)],[107.10,Vector3(-1.8,-6.,-1.)],[108.20,Vector3(-0.4,-7.,-2.)],[108.92,Vector3(2.2,1.,0.4)],[109.60,Vector3(3.4,0.,0.)],
    [111.30,Vector3(3.,0.,0.)],[111.86,Vector3(-1.6,0.,0.)],[112.24,Vector3(0.,4.,-1.)],[112.66,Vector3(-0.6,3.,-1.)],[112.92,Vector3(-3.6,-1.,0.4)],[113.90,Vector3(-1.2,0.,0.)]]
const BODY:=[[104.00,Vector3(0.012,0.,0.)],[108.20,Vector3(0.01,0.,0.)],[109.00,Vector3(0.004,0.004,0.)],[111.70,Vector3(0.004,0.,0.)],[111.92,Vector3(0.012,-0.006,0.)],[112.84,Vector3(0.008,-0.006,0.)],
    [113.30,Vector3(0.004,0.,0.)]]
const EARS:=[[104.00,Vector3(32.,32.,0.)],[106.86,Vector3(32.,32.,0.)],[107.10,Vector3(46.,46.,0.)],[108.20,Vector3(40.,40.,0.)],[108.90,Vector3(12.,12.,0.)],[111.00,Vector3(14.,14.,0.)],
    [111.30,Vector3(4.,-2.,0.)],[112.30,Vector3(30.,30.,0.)],[113.00,Vector3(42.,42.,0.)],[114.50,Vector3(38.,38.,0.)]]
const LIFT:=[[104.00,0.08],[108.20,0.08],[108.94,0.17],[111.40,0.16],[111.90,0.1],[112.30,0.06],[113.00,0.1]]
const OPEN:=[[104.00,0.4],[108.40,0.3],[108.92,1.],[111.40,1.],[112.20,0.3]]

static func _him(cast,s:float)->void:
    var root:Vector3=Keys.at(ROOT,s)
    var see:Vector3=root+C.facing(float(Keys.at(HULL,s))+float(Keys.at(SEES,s)))*Vector3(0.,0.,-1.1)
    see.y=Keys.at(EYE,s)
    # At speed the slabs shake him a little.
    var fast:=smoothstep(112.8,113.3,s)
    var shake:=Vector3(.2*sin(TAU*s*2.6),0.,.3*sin(TAU*s*2.1+.7))*fast
    var lean:Vector3=Keys.at(LEAN,s)
    C.play(cast,{"root":ROOT,"turn":HULL,"look":[[0.,see]],"lean":[[0.,lean+shake]],"body":BODY,"ears":EARS},s)
    C.at_rest(cast,s,Keys.at(LIFT,s),Keys.at(OPEN,s))

static func pose(cast,t:float)->void:
    var s:=clock(t)
    _him(cast,s)
    _her(cast,s)
