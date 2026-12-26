## 05A-06A2. The two of them under the old roof. She has an elbow on her knee
## and works the mended ankle; he leans over to see; she sits up, and they look
## out at the same rain. Then the ground carries something heavy. He hears it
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

const FLEX:=[[90.6,24.],[91.62,24.],[91.90,43.],[92.14,13.],[92.38,40.],[92.70,20.],[99.70,22.],[99.88,7.],[99.95,0.,"hit"]]
static func feet(s:float)->Array:
    var walk:=steps()
    var left:=walk.boot(s,"L")
    if s<99.95:
        var home:=LEFT-Stage.facing(-144.)*Vector3(0.,0.,-REAR)
        left=_on_heel(HEEL_AT.lerp(home,smoothstep(TUCK,99.93,s)),lerpf(HEEL_YAW,-144.,smoothstep(TUCK,99.93,s)),Keys.at(FLEX,s))
    return [left,walk.boot(s,"R"),""]

const SEAT:=[[90.6,Vector3(-14.,0.,0.)],[92.9,Vector3(-14.,0.,0.)],[93.6,Vector3(-12.,0.,0.)],[THUD,Vector3(-12.,0.,0.)],[99.95,Vector3(-11.,0.,0.)],[100.14,Vector3(-9.,0.,0.)],
    [100.32,Vector3(0.,0.,0.)],[100.55,Vector3(5.,0.,0.)],[101.0,Vector3(4.,0.,0.)],[101.7,Vector3(1.,0.,0.)],[102.1,Vector3(-1.,0.,0.)],[102.5,Vector3(4.,0.,0.)]]
const CHEST:=[[90.6,Vector3(24.,0.,0.)],[91.15,Vector3(27.,1.,0.)],[91.60,Vector3(30.,8.,-1.)],[92.55,Vector3(30.,8.,-1.)],[92.90,Vector3(26.,13.,0.)],[93.30,Vector3(15.,15.,1.)],[93.66,Vector3(6.,10.,1.)],
    [94.10,Vector3(3.,2.,0.)],[94.50,Vector3(4.6,0.,0.)],[THUD,Vector3(4.6,0.,0.)],[99.80,Vector3(9.,8.,0.)],[99.98,Vector3(34.,15.,0.)],[100.16,Vector3(43.,16.,0.)],[100.36,Vector3(34.,20.,-1.)],
    [100.62,Vector3(17.,25.,0.)],[101.0,Vector3(7.,24.,0.)],[101.36,Vector3(1.,15.,0.)],[101.72,Vector3(-4.,4.,0.)],[102.05,Vector3(-5.,0.,0.)],[102.42,Vector3(8.,-3.,0.)],[102.7,Vector3(6.,-3.,0.)]]
const THIGH:=Vector3(-1.754,.882,-10.733)      # her elbow on it, the forearm across

static func _her(cast,s:float)->void:
    var walk:=steps()
    var yaw:=walk.yaw_at(s)
    var up:=smoothstep(100.1,100.6,s)
    var sway:=walk.carriage(s,.5)
    var breath:=sin(TAU*s/3.2)
    var chest:Vector3=Keys.at(CHEST,s)+(sway[2] as Vector3)*up+Vector3((1.-up)*1.0*breath,0.,0.)
    Stage.sit(cast,walk.hips(s),yaw,Keys.at(SEAT,s)+(sway[0] as Vector3)*up,chest)
    var on:=feet(s)
    Stage.legs(cast,on[0],on[1],on[2])
    _arm(cast,s)
    Stage.head(cast,yaw,_look(cast,yaw,s))

const REACHES:=[[99.74,Vector3(16.,38.,122.)],[99.90,Vector3(-2.,41.,106.)],[100.10,Vector3(-20.,38.,66.)],[100.38,Vector3(-16.,37.,54.)],[100.66,Vector3(-12.,33.,44.)],[101.0,Vector3(6.,31.,58.)],[101.36,Vector3(22.,27.,76.)],[101.75,Vector3(27.,25.,81.)],
    [102.08,Vector3(27.,25.,81.)],[102.40,Vector3(46.,20.,96.)],[102.93,Vector3(43.,20.,95.)]]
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
    Stage.fingers(cast,Keys.at([[90.6,.1],[92.95,.1],[93.5,.6],[99.8,.6],[100.1,.2],[101.4,.4],[102.1,.4],[102.4,.8]],s))

static func _on_knee(cast)->void:
    Stage.palm(cast,Vector3(-1.668,.737,-10.575),Vector3(-.03,.98,.19),Vector3(.12,-.2,.97))

static func _free(cast,s:float)->void:
    var a:Vector3=Keys.at(REACHES,s)
    Stage.loose(cast,a.x,a.y,a.z)

const SHIN:=Vector3(-1.120,.47,-10.42)
const HIS_FACE:=Vector3(.10,.93,-10.98)
const MACHINE:=Vector3(.1,3.4,-20.8)
# While she turns the face is given as a heading: degrees in the world, and up.
const FACING:=[[99.72,Vector2(-173.,6.)],[99.80,Vector2(-160.,2.)],[99.98,Vector2(-112.,-4.)],[100.20,Vector2(-94.,-4.)],[100.36,Vector2(-88.,-3.)],[100.62,Vector2(-62.,3.)],[100.94,Vector2(-16.,9.)],[101.10,Vector2(-8.,11.)],[102.93,Vector2(-7.,12.)]]
static func _look(cast,yaw:float,s:float)->Vector3:
    if s<THUD+.02:return Stage.gaze(cast,yaw,[[90.6,Vector3(-1.4,.2,-6.5)],[91.10,Vector3(-1.4,.2,-6.5)],[91.52,SHIN],[92.62,SHIN],[92.96,HIS_FACE],[93.16,HIS_FACE],[93.62,HIS_FACE],[94.16,FAR],[95.6,FAR],[THUD,FAR]],s)+Vector3(Keys.at([[93.10,0.],[93.24,9.],[93.44,0.]],s),0.,0.)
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
const SEES:=[[90.6,-3.],[91.14,-3.],[91.42,-40.],[91.80,-45.],[92.50,-45.],[92.74,-58.],[93.66,-58.],[93.92,-16.],[94.24,0.],[95.60,1.],[96.40,4.],[97.96,-2.],[98.36,-8.],[99.06,-8.],[99.24,-14.],[99.50,-44.],[99.66,-58.],[99.92,-68.],
    [101.90,-72.],[102.16,30.],[102.44,33.],[102.78,-64.],[102.93,-70.]]
const EYE:=[[90.6,1.04],[91.14,1.04],[91.44,.58],[91.85,.42],[92.50,.42],[92.76,1.12],[93.66,1.12],[94.0,1.05],[95.6,1.02],[96.4,1.00],[97.96,1.02],[98.30,1.08],[99.06,1.08],[99.5,1.12],[99.9,1.18],[101.90,1.18],[102.16,1.25],[102.44,1.25],[102.80,1.18]]
const LEAN:=[[90.6,Vector3(.4,0.,0.)],[91.20,Vector3(.4,0.,0.)],[91.50,Vector3(2.5,-3.,1.)],[91.92,Vector3(7.6,-8.,3.)],[92.50,Vector3(7.6,-8.,3.)],[92.78,Vector3(1.5,-9.,-2.5)],[93.10,Vector3(0.,-9.,-3.)],[93.24,Vector3(3.2,-9.,-3.)],[93.44,Vector3(-1.2,-9.,-2.)],
    [93.70,Vector3(0.,-7.,-1.)],[94.30,Vector3(-.4,0.,0.)],[94.80,Vector3(1.2,0.,0.)],[97.96,Vector3(1.,0.,0.)],[98.20,Vector3(-1.6,0.,1.)],[99.06,Vector3(-1.2,0.,1.4)],[99.22,Vector3(3.4,-2.,0.)],[99.50,Vector3(2.,-7.,.4)],[99.72,Vector3(1.,-9.,1.4)],
    [100.10,Vector3(0.,-9.,2.0)],[100.36,Vector3(-1.,-8.,-2.)],[100.60,Vector3(0.,-8.,.4)],[101.0,Vector3(0.,-8.,-2.)],[101.90,Vector3(0.,-8.,-2.6)],[102.20,Vector3(-1.4,1.,-1.)],[102.44,Vector3(-1.4,1.,-1.)],[102.80,Vector3(0.,-8.,-3.2)]]
const BODY:=[[90.6,Vector3.ZERO],[91.9,Vector3(.004,.010,0.)],[92.5,Vector3(.004,.010,0.)],[93.06,Vector3(-.004,0.,0.)],[93.24,Vector3(.014,0.,0.)],[93.44,Vector3(-.010,0.,0.)],[93.64,Vector3.ZERO],[94.8,Vector3(.010,0.,0.)],[97.96,Vector3(.008,0.,0.)],[98.20,Vector3(-.008,0.,0.)],
    [99.06,Vector3(-.006,0.,0.)],[99.22,Vector3(.014,0.,0.)],[99.6,Vector3(.004,0.,0.)],[100.3,Vector3(.002,0.,0.)],[100.9,Vector3(.012,0.,0.)],[102.0,Vector3(.012,0.,0.)],[102.2,Vector3(.004,0.,0.)],[102.8,Vector3(.016,0.,0.)]]
const TILT:=[[90.6,Vector3.ZERO],[91.9,Vector3(0.,0.,4.)],[92.5,Vector3(0.,0.,4.)],[92.80,Vector3(0.,0.,-6.)],[93.6,Vector3(0.,0.,-6.)],[94.2,Vector3.ZERO],[95.88,Vector3.ZERO],[96.20,Vector3(0.,0.,5.)],[96.90,Vector3(0.,0.,5.)],[97.5,Vector3.ZERO],[97.98,Vector3.ZERO],[98.3,Vector3(0.,0.,-5.)],[99.06,Vector3(0.,0.,-5.)],[99.3,Vector3.ZERO]]
const EARS:=[[90.6,Vector3(9.,8.,0.)],[91.2,Vector3(8.,8.,0.)],[91.50,Vector3(-8.,-6.,0.)],[92.5,Vector3(-6.,-5.,0.)],[92.76,Vector3(-14.,-14.,0.)],[93.6,Vector3(-10.,-9.,0.)],[94.4,Vector3(9.,8.,0.)],[95.80,Vector3(10.,9.,0.)],[95.90,Vector3(10.,-16.,0.)],[96.06,Vector3(9.,6.,0.)],
    [96.6,Vector3(8.,9.,0.)],[97.98,Vector3(10.,9.,0.)],[98.08,Vector3(-12.,-12.,0.)],[98.34,Vector3(-9.,-11.,0.)],[98.60,Vector3(24.,-12.,0.)],[99.04,Vector3(22.,-10.,0.)],[99.16,Vector3(34.,32.,0.)],[99.6,Vector3(30.,28.,0.)],[100.0,Vector3(33.,31.,0.)],[101.0,Vector3(30.,30.,0.)],
    [101.9,Vector3(29.,29.,0.)],[102.2,Vector3(16.,16.,0.)],[102.5,Vector3(18.,18.,0.)],[102.8,Vector3(34.,34.,0.)]]

static func _him(cast,s:float)->void:
    var see:Vector3=HERE+C.facing(float(Keys.at(HULL,s))+float(Keys.at(SEES,s)))*Vector3(0.,0.,-1.1)
    see.y=Keys.at(EYE,s)
    var calm:=1.-smoothstep(97.9,98.1,s)
    var lean:Vector3=Keys.at(LEAN,s)+Vector3(.5*sin(TAU*s/2.9)*calm,0.,0.)
    C.play(cast,{"root":[[0.,HERE]],"turn":HULL,"look":[[0.,see]],"lean":[[0.,lean]],"body":BODY,"face":TILT,"ears":EARS},s)
    C.at_rest(cast,s,Keys.at([[90.6,0.],[91.8,.03],[92.5,.03],[93.0,.05],[94.4,0.],[99.1,0.],[99.6,.05],[100.4,.06],[102.0,.06],[102.8,.09]],s),
        Keys.at([[92.7,0.],[92.9,.6],[93.5,.6],[94.0,0.],[100.2,0.],[100.6,.5]],s))

static func pose(cast,t:float)->void:
    var s:=clock(t)
    _him(cast,s)
    _her(cast,s)
