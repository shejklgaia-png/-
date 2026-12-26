## 05A-06A2. The two of them under the old roof. She has an elbow on her knee
## and tries the mended ankle, once; he leans over to see; she sits up and looks
## out, and does not move again. He looks at her, then at the same rain. Then the ground carries something heavy. He hears it
## first and swings round, and she is up off the seat and turning after him.
## Times are seconds of the film. World coordinates, metres; they face +z.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const CUT:=35.
const LAST:=47.58            # 06B shows nothing but the machine
const FACE:=95.468           # 05B
const THUD:=99.70
const FAR:=Vector3(-1.2,3.5,14.)

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)

# --- her -------------------------------------------------------------------------
const HIPS:=[[90.6,Vector3(-1.440,.5835,-10.920)],[99.76,Vector3(-1.440,.5835,-10.920)],[99.95,Vector3(-1.436,.594,-10.880)],[100.12,Vector3(-1.420,.655,-10.775)],
    [100.30,Vector3(-1.385,.745,-10.600)],[100.48,Vector3(-1.330,.815,-10.430)],[100.72,Vector3(-1.270,.842,-10.240)],[101.04,Vector3(-1.225,.852,-10.170)],
    [101.36,Vector3(-1.160,.856,-10.160)],[101.70,Vector3(-1.155,.862,-10.150)],[102.05,Vector3(-1.155,.862,-10.145)],[102.45,Vector3(-1.160,.842,-10.020)],[102.93,Vector3(-1.160,.846,-10.010)]]
const TURN:=[[99.82,-173.],[100.10,-171.],[100.35,-156.],[100.72,-114.],[101.04,-66.],[101.36,-26.],[101.68,-4.],[101.95,1.]]
const RIGHT:=Vector3(-1.786,0.,-10.330)
const LEFT:=Vector3(-1.110,0.,-10.325)
const HEEL_AT:=Vector3(-1.085,0.,-10.340)      # the mended leg, out in front on its heel
const HEEL_YAW:=-162.
const TUCK:=99.76                              # and the heel dragged in under her

static var _steps:Footwork
static func steps()->Footwork:
    if _steps==null:
        _steps=Footwork.new(HIPS,TURN,[[0.,0.]],[
            ["R",80.,100.29,{"at":RIGHT,"yaw":-182.,"peel":14.,"pivot":22.,"still":true,"lift":.036}],["L",99.95,100.82,{"at":LEFT,"yaw":-144.,"peel":15.,"pivot":20.,"strike":0.,"lift":.036}],
            ["R",100.68,101.10,{"at":Vector3(-1.450,0.,-9.910),"yaw":-104.,"peel":19.,"pivot":40.,"lift":.040}],["L",101.04,101.46,{"at":Vector3(-1.405,0.,-10.375),"yaw":-50.,"peel":15.,"pivot":18.,"lift":.036}],
            ["R",101.36,102.08,{"at":Vector3(-.962,0.,-10.105),"yaw":-10.,"peel":-6.}],["L",101.70,199.,{"at":Vector3(-1.352,0.,-10.160),"yaw":6.}],
            ["R",102.42,199.,{"at":Vector3(-.965,0.,-9.850),"yaw":-6.,"strike":-8.}]],.175)
        _steps.apart=.41
    return _steps

const REAR:=.124             # the real back edge of her sole, behind the ankle
## A boot on its heel, the toe up by so many degrees.
static func _on_heel(mark:Vector3,yaw:float,up:float)->Transform3D:
    var turned:=Stage.facing(yaw)*Basis(Vector3.RIGHT,deg_to_rad(up))
    return Transform3D(turned,Vector3(mark.x,S.FLOOR,mark.z)+turned*Vector3(0.,Stage.SOLE,-REAR))

const FLEX:=[[90.6,24.],[91.55,24.],[91.92,40.],[92.40,22.],[99.70,22.],[99.88,7.],[99.95,0.,"hit"]]
static func feet(s:float)->Array:
    var walk:=steps()
    var left:=walk.boot(s,"L")
    if s<99.95:
        var home:=LEFT-Stage.facing(-144.)*Vector3(0.,0.,-REAR)
        left=_on_heel(HEEL_AT.lerp(home,smoothstep(TUCK,99.93,s)),lerpf(HEEL_YAW,-144.,smoothstep(TUCK,99.93,s)),Keys.at(FLEX,s))
    return [left,walk.boot(s,"R"),""]

const SEAT:=[[90.60,Vector3(-14.,0.,0.)],[92.90,Vector3(-14.,0.,0.)],[93.60,Vector3(-12.,0.,0.)],[THUD,Vector3(-12.,0.,0.)],[99.95,Vector3(-11.,0.,0.)],[100.14,Vector3(-9.,0.,0.)],
    [100.32,Vector3(0.,0.,0.)],[100.55,Vector3(5.,0.,0.)],[101.00,Vector3(4.,0.,0.)],[101.70,Vector3(2.,0.,0.)],[102.60,Vector3(3.,0.,0.)]]
const CHEST:=[[90.60,Vector3(24.,0.,0.)],[91.15,Vector3(27.,1.,0.)],[91.60,Vector3(30.,8.,-1.)],[92.55,Vector3(30.,8.,-1.)],[93.70,Vector3(5.,0.,0.)],[THUD,Vector3(5.,0.,0.)],[99.80,Vector3(9.,8.,0.)],
    [99.98,Vector3(34.,15.,0.)],[100.16,Vector3(43.,16.,0.)],[100.36,Vector3(34.,20.,-1.)],[100.62,Vector3(17.,25.,0.)],[101.00,Vector3(8.,22.,0.)],[101.72,Vector3(4.,3.,0.)],
    [102.05,Vector3(4.,0.,0.)],[102.60,Vector3(6.,-3.,0.)]]
const THIGH:=Vector3(-1.754,.882,-10.733)      # her elbow on it, the forearm across

static func _her(cast,s:float)->void:
    var walk:=steps()
    var yaw:=walk.yaw_at(s)
    var up:=smoothstep(100.1,100.6,s)
    var sway:=walk.carriage(s,.5)
    var chest:Vector3=Keys.at(CHEST,s)+(sway[2] as Vector3)*up
    Stage.sit(cast,walk.hips(s),yaw,Keys.at(SEAT,s)+(sway[0] as Vector3)*up,chest)
    var on:=feet(s)
    Stage.legs(cast,on[0],on[1],on[2])
    _arm(cast,s)
    Stage.head(cast,yaw,_look(cast,yaw,s))

const REACHES:=[[99.74,Vector3(16.,38.,122.)],[99.90,Vector3(-2.,41.,106.)],[100.10,Vector3(-20.,38.,66.)],[100.38,Vector3(-16.,37.,54.)],[100.66,Vector3(-10.,33.,46.)],[101.00,Vector3(0.,29.,44.)],
    [101.75,Vector3(8.,23.,40.)]]
static func _arm(cast,s:float)->void:
    if s<93.96:
        Stage.leant(cast,THIGH,Keys.at([[90.6,Vector3(.66,.10,.75)],[92.72,Vector3(.66,.10,.75)],[93.10,Vector3(.46,.34,.82)]],s),Keys.at([[90.6,-26.],[91.2,-34.],[92.72,-34.],[93.2,-10.]],s))
        if s>92.90:
            var from:=Stage.arm(cast)
            _on_knee(cast)
            Stage.ease_arm(cast,from,smoothstep(92.90,93.96,s))
    elif s<100.06:
        _on_knee(cast)
        if s>99.74:
            var held:=Stage.arm(cast)
            _free(cast,s)
            Stage.ease_arm(cast,held,smoothstep(99.74,99.92,s))
    else:_free(cast,s)
    Stage.fingers(cast,Keys.at([[90.6,.1],[92.95,.1],[93.5,.6],[99.8,.6],[100.1,.2]],s))

static func _on_knee(cast)->void:
    Stage.palm(cast,Vector3(-1.668,.737,-10.575),Vector3(-.03,.98,.19),Vector3(.12,-.2,.97))

static func _free(cast,s:float)->void:
    var a:Vector3=Keys.at(REACHES,s)
    Stage.loose(cast,a.x,a.y,a.z)

const SHIN:=Vector3(-1.120,.47,-10.42)
const MACHINE:=Vector3(.1,3.4,-20.8)
# While she turns the face is given as a heading: degrees in the world, and up.
const FACING:=[[99.72,Vector2(-173.,6.)],[99.80,Vector2(-160.,2.)],[99.98,Vector2(-112.,-4.)],[100.20,Vector2(-94.,-4.)],[100.36,Vector2(-88.,-3.)],[100.62,Vector2(-62.,3.)],[100.94,Vector2(-16.,9.)],[101.10,Vector2(-8.,11.)],[102.93,Vector2(-7.,12.)]]
static func _look(cast,yaw:float,s:float)->Vector3:
    if s<THUD+.02:return Stage.gaze(cast,yaw,[[90.6,Vector3(-1.4,.2,-6.5)],[91.10,Vector3(-1.4,.2,-6.5)],[91.52,SHIN],[92.62,SHIN],[93.50,FAR]],s)
    var rows:=FACING.map(func(r):return [r[0],Vector3(r[1].x,r[1].y,0.)])
    var to:Vector3=Keys.at(rows,s)
    var there:=Vector3(-to.y,to.x-yaw,0.)
    var here:=Stage.toward(cast,yaw,FAR)
    return here.lerp(there,smoothstep(THUD,THUD+.10,s))

# --- him -------------------------------------------------------------------------
const HERE:=Vector3(.320,0.,-11.120)
const HULL:=[[90.6,176.],[91.30,176.],[91.50,171.],[91.88,157.],[93.74,157.],[93.94,161.],[94.36,176.6],[94.60,176.],[99.50,176.],[99.64,171.],[99.92,126.],[100.16,94.],[100.34,82.5],[100.54,84.]]
# Where the eye is turned: degrees to his left of straight ahead, and a height
# at arm's length.
const SEES:=[[90.60,-3.],[91.14,-3.],[91.60,-45.],[92.60,-45.],[92.95,-58.],[94.10,-58.],[94.60,0.],[97.96,0.],[98.36,-8.],[99.10,-8.],[99.50,-44.],[99.92,-68.],[102.93,-70.]]
const EYE:=[[90.60,1.04],[91.14,1.04],[91.66,0.42],[92.60,0.42],[92.98,1.12],[94.10,1.12],[94.60,1.03],[97.96,1.03],[98.36,1.08],[99.06,1.08],[99.90,1.18]]
const LEAN:=[[90.60,Vector3(0.4,0.,0.)],[91.20,Vector3(0.4,0.,0.)],[91.92,Vector3(7.2,-8.,2.)],[92.55,Vector3(7.2,-8.,2.)],[93.05,Vector3(0.,-8.,-1.)],[94.10,Vector3(0.,-7.,-1.)],
    [94.70,Vector3(0.6,0.,0.)],[99.10,Vector3(0.6,0.,0.)],[99.60,Vector3(2.,-7.,0.4)],[100.10,Vector3(0.,-8.,0.6)],[102.93,Vector3(0.,-8.,-2.)]]
const BODY:=[[90.60,Vector3.ZERO],[91.90,Vector3(0.004,0.01,0.)],[92.50,Vector3(0.004,0.01,0.)],[93.10,Vector3.ZERO],[99.10,Vector3.ZERO],[99.60,Vector3(0.006,0.,0.)],[101.00,Vector3(0.012,0.,0.)]]
const TILT:=[[90.60,Vector3.ZERO]]
const EARS:=[[90.60,Vector3(9.,8.,0.)],[91.20,Vector3(8.,8.,0.)],[91.70,Vector3(-6.,-5.,0.)],[94.00,Vector3(-6.,-5.,0.)],[94.80,Vector3(9.,8.,0.)],[97.98,Vector3(10.,9.,0.)],[98.30,Vector3(-14.,-14.,0.)],
    [99.00,Vector3(-12.,-12.,0.)],[99.50,Vector3(32.,30.,0.)],[102.80,Vector3(33.,33.,0.)]]

static func _him(cast,s:float)->void:
    var see:Vector3=HERE+C.facing(float(Keys.at(HULL,s))+float(Keys.at(SEES,s)))*Vector3(0.,0.,-1.1)
    see.y=Keys.at(EYE,s)
    var calm:=1.-smoothstep(97.9,98.1,s)
    var lean:Vector3=Keys.at(LEAN,s)+Vector3(.5*sin(TAU*s/2.9)*calm,0.,0.)
    C.play(cast,{"root":[[0.,HERE]],"turn":HULL,"look":[[0.,see]],"lean":[[0.,lean]],"body":BODY,"face":TILT,"ears":EARS},s)
    C.at_rest(cast,s,Keys.at([[90.6,0.],[91.8,.03],[92.5,.03],[93.0,.05],[94.4,0.],[99.1,0.],[99.6,.05],[100.4,.06],[102.0,.06],[102.8,.08]],s),
        Keys.at([[92.7,0.],[92.9,.6],[93.5,.6],[94.0,0.],[100.2,0.],[100.6,.5]],s))

static func pose(cast,t:float)->void:
    var s:=clock(t)
    _him(cast,s)
    _her(cast,s)
