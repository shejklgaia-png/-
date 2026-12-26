## 07B-07C. The machine's light goes over the scrap, then Crate, then her. She
## has been giving ground a step at a time; while it is on him she holds out her
## hand for him to come. He turns to face the thing and backs up to her. The
## light finds her, she hides her eyes, sees what it wants, looks at him once,
## and they turn and run. Times are seconds of the film. World coordinates.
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
const HIPS:=[[104.,Vector3(-1.160,.850,-10.010)],[105.92,Vector3(-1.160,.850,-10.005)],[106.45,Vector3(-1.190,.852,-9.790)],[107.02,Vector3(-1.215,.846,-9.540)],[107.30,Vector3(-1.205,.850,-9.520)],
    [108.50,Vector3(-1.215,.850,-9.510)],[109.08,Vector3(-1.240,.850,-9.270)],[109.62,Vector3(-1.250,.846,-9.030)],[109.90,Vector3(-1.255,.822,-8.985)],[110.50,Vector3(-1.255,.828,-8.965)],
    [111.02,Vector3(-1.250,.846,-8.760)],[111.42,Vector3(-1.250,.848,-8.690)],[111.70,Vector3(-1.250,.822,-8.650)],[112.08,Vector3(-1.225,.814,-8.430)],[112.36,Vector3(-1.155,.836,-8.180)],
    [RUN,Vector3(-1.130,.846,-7.900)],[112.80,Vector3(-1.131,.846,-7.576)]]
const TURN:=[[104.,-3.],[106.6,-3.],[107.25,-14.],[108.40,-14.],[109.0,-5.],[109.74,-2.],[109.98,5.],[110.6,4.],[111.1,0.],[111.60,-4.],[111.85,-37.],[112.03,-77.],[112.17,-105.],[112.34,-134.],[RUN,-167.],[112.84,-180.]]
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

const SEAT:=[[104.,Vector3(3.,0.,0.)],[107.1,Vector3(0.,0.,0.)],[108.5,Vector3(0.,0.,0.)],[109.6,Vector3(0.,0.,0.)],[109.90,Vector3(7.,0.,0.)],[110.5,Vector3(6.,0.,0.)],[111.1,Vector3(1.,0.,0.)],[111.70,Vector3(4.,0.,0.)],[112.06,Vector3(5.,0.,-2.)],[112.36,Vector3(11.,0.,-1.)],[RUN,Vector3(14.,-6.,0.)]]
const CHEST:=[[104.,Vector3(8.,-3.,0.)],[105.5,Vector3(8.,-7.,0.)],[106.2,Vector3(9.,-7.,0.)],[107.02,Vector3(7.,-6.,0.)],[107.42,Vector3(14.,-15.,4.)],[107.78,Vector3(9.,-10.,2.)],[108.06,Vector3(14.,-15.,4.)],[108.36,Vector3(13.,-14.,3.)],[108.95,Vector3(6.,-4.,0.)],
    [109.72,Vector3(4.,-1.,0.)],[109.92,Vector3(17.,25.,-5.)],[110.36,Vector3(14.,24.,-4.)],[110.62,Vector3(11.,21.,-3.)],[111.02,Vector3(4.,3.,0.)],[111.24,Vector3(4.,-15.,0.)],[111.44,Vector3(5.,-15.,0.)],[111.70,Vector3(17.,-22.,3.)],[111.95,Vector3(24.,-24.,6.)],
    [112.18,Vector3(28.,-20.,5.)],[112.40,Vector3(31.,-6.,1.)],[RUN,Vector3(33.,12.,0.)]]
# [swing, out, elbow]
const REACHES:=[[104.,Vector3(41.,20.,95.)],[106.9,Vector3(39.,20.,94.)],[107.04,Vector3(40.,22.,94.)],[107.40,Vector3(76.,35.,15.)],[107.54,Vector3(76.,35.,15.)],[107.80,Vector3(60.,27.,72.)],[108.06,Vector3(75.,34.,18.)],[108.34,Vector3(74.,33.,22.)],[108.90,Vector3(40.,22.,88.)],
    [109.70,Vector3(38.,19.,95.)],[110.95,Vector3(40.,18.,98.)],[111.48,Vector3(38.,18.,96.)],[111.74,Vector3(28.,24.,92.)],[112.02,Vector3(-24.,31.,86.)],[112.20,Vector3(-32.,30.,84.)],[112.42,Vector3(4.,27.,96.)],[RUN,Vector3(34.,24.,101.)]]
const SHIELD:=[[109.71,0.],[109.90,1.],[110.40,1.],[110.88,0.]]

static func feet(s:float)->Array:
    return [steps().boot(s,"L"),steps().boot(s,"R")]

static func _her(cast,s:float)->void:
    var walk:=steps()
    var yaw:=walk.yaw_at(s)
    var sway:=walk.carriage(s,.4*(1.-smoothstep(111.6,111.9,s)))
    var breath:=sin(TAU*s/1.9)
    var chest:Vector3=Keys.at(CHEST,s)+(sway[2] as Vector3)+Vector3(.9*breath*(1.-smoothstep(111.4,111.7,s)),0.,0.)
    var hips:=walk.hips(s)
    if s>RUN:
        var run:=EscapeRun.bolt().at(s)
        hips=Vector3(run.x,hips.y,run.z)
    Stage.sit(cast,hips,yaw,Keys.at(SEAT,s)+(sway[0] as Vector3),chest)
    var on:=feet(s)
    Stage.legs(cast,on[0],on[1])
    var a:Vector3=Keys.at(REACHES,s)
    Stage.loose(cast,a.x,a.y,a.z)
    var cover:float=Keys.at(SHIELD,s)
    if cover>0.:
        var held:=Stage.arm(cast)
        _shield(cast)
        Stage.ease_arm(cast,held,cover)
    Stage.fingers(cast,Keys.at([[104.,.7],[107.05,.7],[107.35,1.],[107.80,.75],[108.06,1.],[108.4,.9],[108.9,.5],[109.7,.5],[109.9,1.],[110.6,1.],[111.0,.3],[111.8,.1]],s))
    Stage.head(cast,yaw,_look(cast,yaw,s))
    _keep(cast,s)

## The forearm up before the visor, the elbow out ahead of the ribs.
static func _shield(cast)->void:
    var ribs:Basis=(cast.bones.Chest as Node3D).global_basis.orthonormalized()
    var shoulder:Vector3=(cast.bones.UpperArm_R as Node3D).global_position
    Stage.leant(cast,shoulder+ribs*(Vector3(-.02,.38,-.92).normalized()*.2415),ribs*Vector3(-.50,.68,-.54),0.)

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
const BIN:=Vector3(2.45,.45,-12.45)
const HIM:=Vector3(.26,.95,-11.10)
# Out of the turn the face is given as a heading in the world, and up.
const FACING:=[[111.02,Vector2(-4.,9.)],[111.22,Vector2(-64.,-3.)],[111.46,Vector2(-66.,-3.)],[111.72,Vector2(-62.,-2.)],[111.95,Vector2(-104.,0.)],[112.20,Vector2(-152.,2.)],[112.42,Vector2(-176.,4.)],[RUN,Vector2(-182.,4.)],[113.4,Vector2(-181.,5.)]]
static func _look(cast,yaw:float,s:float)->Vector3:
    var lean:=Stage.gaze(cast,yaw,[[104.,EYE_OF_IT],[105.20,EYE_OF_IT],[105.52,BIN],[106.26,BIN],[106.90,HIM],[108.42,HIM],[108.86,EYE_OF_IT],[115.,EYE_OF_IT]],s)
    # The glare: the face goes away from it and down, then looks past the arm.
    var hide:float=Keys.at([[109.72,0.],[109.90,1.],[110.36,1.],[110.60,.45],[110.84,0.]],s)
    lean+=Vector3(-11.,38.,0.)*hide
    if s<111.02:return lean
    var rows:=FACING.map(func(r):return [r[0],Vector3(r[1].x,r[1].y,0.)])
    var to:Vector3=Keys.at(rows,s)
    return lean.lerp(Vector3(-to.y,to.x-yaw,0.),smoothstep(111.02,111.10,s))

# --- him -------------------------------------------------------------------------
const ROOT:=[[104.,Vector3(.320,0.,-11.120)],[108.76,Vector3(.320,0.,-11.120)],[109.36,Vector3(.318,0.,-10.750),-1.],[109.52,Vector3(.316,0.,-10.700),-1.],[110.60,Vector3(.270,0.,-9.560),-1.],[111.40,Vector3(.232,0.,-8.700),-1.],[111.84,Vector3(.218,0.,-8.420),-1.],
    [112.56,Vector3(.218,0.,-8.420)],[112.86,Vector3(.246,0.,-8.200)],[113.20,Vector3(.347,0.,-7.480)],[113.60,Vector3(.516,0.,-6.320)],[114.00,Vector3(.712,0.,-5.000)],[115.00,Vector3(1.208,0.,-1.620)],[115.90,Vector3(1.665,0.,1.500)]]
const HULL:=[[104.,92.],[108.22,92.],[108.38,86.],[108.62,34.],[108.80,1.],[108.94,-3.],[109.12,1.],[111.84,1.],[112.06,1.],[112.20,12.],[112.50,104.],[112.76,176.],[112.92,192.],[113.10,188.3]]
const SEES:=[[104.,-70.],[106.84,-70.],[106.97,-44.],[107.32,-42.],[107.56,-66.],[107.72,-66.],[107.96,36.],[108.22,38.],[108.40,-20.],[108.60,-40.],[108.86,-6.],[109.4,0.],[110.98,2.],[111.16,56.],[111.44,58.],[111.64,8.],[112.02,10.],[112.18,42.],[112.56,40.],[112.84,8.],[113.1,0.]]
const EYE:=[[104.,1.18],[106.84,1.20],[106.97,.62],[107.32,.66],[107.56,1.16],[107.72,1.16],[107.96,1.10],[108.22,1.10],[108.86,1.24],[110.98,1.24],[111.16,1.06],[111.44,1.06],[111.64,1.22],[112.2,1.04],[113.1,1.0]]
const LEAN:=[[104.,Vector3(0.,-8.,-2.)],[106.84,Vector3(0.,-8.,-2.)],[106.98,Vector3(-2.0,3.,.2)],[107.30,Vector3(-1.8,3.,.2)],[107.56,Vector3(0.,-7.,-1.)],[107.72,Vector3(0.,-7.,-1.)],[107.98,Vector3(0.,6.,1.)],[108.20,Vector3(0.,6.,1.)],[108.36,Vector3(1.,-8.,-3.)],[108.70,Vector3(1.,-7.,-3.4)],
    [108.92,Vector3(3.4,2.,1.6)],[109.10,Vector3(2.4,0.,0.)],[109.42,Vector3(3.2,0.,0.)],[109.60,Vector3(4.4,0.,0.)],[111.30,Vector3(3.6,0.,0.)],[111.80,Vector3(-2.6,0.,0.)],[112.04,Vector3(.6,0.,0.)],[112.24,Vector3(0.,5.,-1.4)],[112.66,Vector3(-1.,4.,-1.)],[112.90,Vector3(-4.6,-1.,.5)],[113.24,Vector3(-3.6,0.,0.)],[113.9,Vector3(-1.2,0.,0.)]]
const BODY:=[[104.,Vector3(.012,0.,0.)],[106.84,Vector3(.012,0.,0.)],[106.98,Vector3(.016,-.010,0.)],[107.32,Vector3(.014,-.008,0.)],[107.60,Vector3(.012,0.,0.)],[108.2,Vector3(.004,0.,0.)],[108.80,Vector3(.010,0.,0.)],[108.96,Vector3(-.004,.010,0.)],[109.2,Vector3(.004,.006,0.)],
    [111.7,Vector3(.004,0.,0.)],[111.88,Vector3(.020,-.010,0.)],[112.2,Vector3(.010,0.,0.)],[112.84,Vector3(.010,-.012,0.)],[113.3,Vector3(.004,0.,0.)]]
const EARS:=[[104.,Vector3(32.,32.,0.)],[106.86,Vector3(30.,30.,0.)],[106.98,Vector3(47.,47.,0.)],[107.34,Vector3(44.,44.,0.)],[107.62,Vector3(26.,30.,0.)],[107.80,Vector3(20.,8.,0.)],[107.98,Vector3(-8.,-12.,0.)],[108.22,Vector3(-6.,-8.,0.)],[108.50,Vector3(18.,18.,0.)],[108.86,Vector3(-10.,-10.,0.)],
    [109.3,Vector3(10.,10.,0.)],[111.0,Vector3(14.,14.,0.)],[111.18,Vector3(0.,-10.,0.)],[111.44,Vector3(4.,-6.,0.)],[111.7,Vector3(24.,24.,0.)],[112.3,Vector3(30.,30.,0.)],[113.0,Vector3(42.,42.,0.)],[114.5,Vector3(38.,38.,0.)]]
const LIFT:=[[104.,.09],[106.86,.08],[107.0,.12],[107.34,.12],[107.7,.06],[108.22,.05],[108.80,.11],[108.94,.17],[111.4,.16],[111.9,.10],[112.3,.06],[113.0,.10]]
const OPEN:=[[104.,.4],[107.0,.1],[107.6,.4],[108.4,.3],[108.92,1.],[111.4,1.],[112.2,.3]]

static func _him(cast,s:float)->void:
    var root:Vector3=Keys.at(ROOT,s)
    var see:Vector3=root+C.facing(float(Keys.at(HULL,s))+float(Keys.at(SEES,s)))*Vector3(0.,0.,-1.1)
    see.y=Keys.at(EYE,s)
    # Caught in the light he shivers; at speed the slabs shake him.
    var lit:=smoothstep(106.94,107.02,s)*(1.-smoothstep(107.3,107.7,s))
    var fast:=smoothstep(112.8,113.3,s)
    var shake:=Vector3(.35*sin(TAU*s*8.6),0.,.5*sin(TAU*s*7.4+.8))*lit+Vector3(.5*sin(TAU*s*3.9),0.,.7*sin(TAU*s*3.1+.7))*fast
    var lean:Vector3=Keys.at(LEAN,s)
    C.play(cast,{"root":ROOT,"turn":HULL,"look":[[0.,see]],"lean":[[0.,lean+shake]],"body":BODY,"ears":EARS},s)
    C.at_rest(cast,s,Keys.at(LIFT,s),Keys.at(OPEN,s))

static func pose(cast,t:float)->void:
    var s:=clock(t)
    _him(cast,s)
    _her(cast,s)
