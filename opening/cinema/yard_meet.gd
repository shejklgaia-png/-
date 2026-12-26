## 03Reach-03C. He has come out for the plate and stretches a claw for it. Her
## boot comes down beside it: he freezes, follows the leg up to her face, draws
## the claw in and backs off. Then the torn leg gives under her, and that is
## what his eye drops to. Times are seconds of the film. World coordinates,
## metres; he faces +z, she faces him.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const CUT:=16.5
const LAST:=S.BACK_CASE_CUT
const STEP:=25.98            # her boot
const FACE:=28.36            # 03B
const GIVES:=27.62           # the leg
const LEG:=29.345            # 03C

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)

# --- her -------------------------------------------------------------------------
const LEFT:=Vector3(.766,0.,2.596)
const RIGHT:=Vector3(1.135,0.,3.025)
const HIPS:=[[25.00,Vector3(.350,.850,3.165)],[25.50,Vector3(.660,.842,3.175)],[25.96,Vector3(.875,.842,3.025)],[26.22,Vector3(.940,.832,2.915)],
    [26.48,Vector3(.985,.850,2.825)],[26.80,Vector3(.998,.874,2.795)],[GIVES,Vector3(.996,.872,2.795)],[27.76,Vector3(.962,.826,2.775)],[27.86,Vector3(.970,.828,2.785)],
    [28.12,Vector3(1.022,.862,2.815)],[28.36,Vector3(1.018,.866,2.812)],[29.70,Vector3(1.012,.868,2.808)],[30.20,Vector3(1.024,.864,2.814)],[31.00,Vector3(1.022,.866,2.812)]]
const TURN:=[[25.00,-88.],[25.50,-66.],[25.96,-24.],[26.30,-5.],[26.60,0.]]

static var _steps:Footwork
static func steps()->Footwork:
    if _steps==null:
        _steps=Footwork.new(HIPS,TURN,[[0.,0.]],[
            ["L",24.60,25.38,{"at":Vector3(.330,0.,2.995),"yaw":-90.,"peel":22.}],["R",25.20,26.04,{"at":Vector3(.700,0.,3.365),"yaw":-58.,"peel":24.,"pivot":26.}],
            ["L",STEP,99.,{"at":LEFT,"yaw":3.,"lift":.036}],["R",26.44,99.,{"at":RIGHT,"yaw":-7.,"strike":8.}]],.175)
        _steps.apart=.35
    return _steps

## The torn leg is eased while his eye is on it.
static func feet(s:float)->Array:
    var walk:=steps()
    var left:=walk.boot(s,"L")
    if s>29.0:left=Stage.boot([[29.72,LEFT,Vector3(3.,0.,0.)],[30.10,LEFT,Vector3(3.,5.,0.)],[30.50,LEFT,Vector3(3.,3.4,0.)]],s)
    return [left,walk.boot(s,"R"),""]

const SEAT:=[[25.0,Vector3(2.,0.,0.)],[26.05,Vector3(3.,0.,0.)],[26.30,Vector3(7.,0.,0.)],[26.60,Vector3(2.,0.,0.)],[27.10,Vector3(0.,0.,0.)],[GIVES,Vector3(0.,0.,0.)],
    [27.76,Vector3(7.,0.,-6.)],[27.88,Vector3(7.,0.,-5.)],[28.20,Vector3(1.,0.,4.)],[31.0,Vector3(1.,0.,4.)]]
const CHEST:=[[25.0,Vector3(6.,0.,0.)],[25.90,Vector3(9.,4.,0.)],[26.16,Vector3(3.,2.,0.)],[26.40,Vector3(-3.,-2.,0.)],[26.80,Vector3(1.,-3.,0.)],[27.20,Vector3(3.,-3.,0.)],[GIVES,Vector3(4.,-3.,0.)],
    [27.76,Vector3(21.,-8.,-9.)],[27.90,Vector3(20.,-8.,-7.)],[28.24,Vector3(8.,-4.,3.)],[29.4,Vector3(7.,-3.,2.)],[31.0,Vector3(7.,-3.,2.)]]
const ARM:=[[26.02,Vector3(8.,24.,36.)],[26.30,Vector3(30.,27.,70.)],[26.60,Vector3(27.,24.,66.)],[27.10,Vector3(20.,23.,56.)],[GIVES,Vector3(18.,23.,54.)],[27.78,Vector3(-4.,42.,30.)],[27.92,Vector3(-2.,40.,34.)],[28.30,Vector3(16.,26.,48.)]]

static func _her(cast,s:float)->void:
    var walk:=steps()
    var yaw:=walk.yaw_at(s)
    var going:=1.-smoothstep(25.95,26.45,s)
    var b:=walk.beat(s)
    var bad:=smoothstep(.1,.95,-float(b.over))*going
    var sway:=walk.carriage(s,1.)
    var seat:Vector3=Keys.at(SEAT,s)+(sway[0] as Vector3)*going+Vector3(2.,0.,-1.5)*bad
    var chest:Vector3=Keys.at(CHEST,s)+(sway[2] as Vector3)*going+Vector3(5.,0.,-5.5)*bad
    chest.x+=(1.-going)*1.3*sin(TAU*s/1.7)
    Stage.sit(cast,walk.hips(s),yaw,seat,chest)
    var on:=feet(s)
    Stage.legs(cast,on[0],on[1],on[2])
    var free:=walk.pump(s)
    free.y=maxf(free.y,25.)
    free=free.lerp(Keys.at(ARM,s),smoothstep(25.95,26.20,s))
    free.x+=(1.-going)*.9*sin(TAU*s/1.7-.5)
    Stage.loose(cast,free.x,free.y,free.z)
    Stage.fingers(cast,.55*S.hold(s,26.08,26.30,26.75,27.30))
    Stage.head(cast,yaw,Stage.gaze(cast,yaw,[[25.0,PLATE],[25.86,PLATE],[26.16,HIS_FACE],[27.64,HIS_FACE],[27.80,Vector3(.74,.20,2.20)],[28.02,Vector3(.74,.20,2.20)],[28.28,HIS_FACE]],s))

const PLATE:=Vector3(1.21,0.,2.21)
const HIS_FACE:=Vector3(1.14,.86,1.60)
const HER_FACE:=Vector3(.98,1.46,2.62)
const SHIN:=Vector3(.850,.42,2.50)

# --- him -------------------------------------------------------------------------
const ROOT:=[[24.90,Vector3(1.150,0.,1.020)],[25.56,Vector3(1.156,0.,1.505)],[25.72,Vector3(1.156,0.,1.545)],[26.02,Vector3(1.156,0.,1.550)],[27.02,Vector3(1.156,0.,1.550)],
    [27.18,Vector3(1.156,0.,1.520),-1.],[27.74,Vector3(1.156,0.,1.330),-1.],[28.00,Vector3(1.156,0.,1.292),-1.],[28.36,Vector3(1.156,0.,1.285),-1.],[28.74,Vector3(1.156,0.,1.262)],[29.20,Vector3(1.156,0.,1.276)]]
# While the torn leg fills the frame he is out of the way of the lens.
const ASIDE:=[[29.0,Vector3(1.196,0.,1.080)]]
const HULL:=[[24.90,176.],[25.50,168.],[25.80,165.],[27.02,165.],[27.80,174.],[28.20,176.6]]
const SEES:=[[24.90,PLATE],[26.10,PLATE],[26.30,Vector3(.77,.10,2.60)],[26.46,Vector3(.77,.12,2.60)],[26.84,Vector3(.80,.75,2.62)],[27.10,HER_FACE],[28.52,HER_FACE],[28.84,SHIN],[31.0,SHIN]]
const LEAN:=[[24.90,Vector3(-3.,0.,0.)],[25.30,Vector3(-1.,0.,0.)],[25.62,Vector3(8.,0.,0.)],[25.74,Vector3(7.,2.,0.)],[26.02,Vector3(15.,5.,1.5)],[26.07,Vector3(15.,5.,1.5)],[26.16,Vector3(11.6,4.,1.)],[26.40,Vector3(12.4,4.,1.)],
    [26.62,Vector3(12.,4.,1.)],[27.04,Vector3(2.,2.,0.)],[27.22,Vector3(-1.,0.,0.)],[27.40,Vector3(-6.5,0.,0.)],[27.86,Vector3(-3.,0.,0.)],[28.06,Vector3(-5.6,0.,0.)],[28.40,Vector3(-4.,0.,0.)],[28.60,Vector3(-3.6,0.,0.)],
    [28.98,Vector3(4.4,2.,1.)],[29.40,Vector3(4.,2.,1.)],[31.0,Vector3(4.,2.,1.)]]
const BODY:=[[24.90,Vector3(0.,0.,0.)],[25.60,Vector3(.004,0.,0.)],[26.02,Vector3(.026,.060,0.)],[26.07,Vector3(.026,.060,0.)],[26.16,Vector3(.018,.046,0.)],[26.62,Vector3(.018,.048,0.)],[27.10,Vector3(-.004,.006,0.)],[27.40,Vector3(.006,-.012,0.)],[28.0,Vector3(0.,0.,0.)],[28.60,Vector3(0.,0.,0.)],[29.0,Vector3(.004,.022,0.)]]
const EARS:=[[24.90,Vector3(3.,4.,0.)],[25.60,Vector3(-5.,-4.,0.)],[26.04,Vector3(4.,4.,0.)],[26.12,Vector3(-15.,-15.,0.)],[26.60,Vector3(-12.,-11.,0.)],[27.0,Vector3(4.,2.,0.)],[27.36,Vector3(27.,25.,0.)],[27.72,Vector3(24.,21.,0.)],[27.84,Vector3(2.,0.,0.)],
    [28.30,Vector3(10.,7.,0.)],[28.60,Vector3(7.,5.,0.)],[28.86,Vector3(-9.,-7.,0.)],[29.20,Vector3(15.,14.,0.)],[29.8,Vector3(19.,18.,0.)]]

## The claw that goes out, seen from him: where its wrist is, right, up, ahead,
## and which way the pads point. It is the one on his own left.
const WRIST:=[[25.10,Vector3(-.455,.545,.262)],[25.44,Vector3(-.450,.560,.290)],[25.74,Vector3(-.425,.520,.392)],[26.02,Vector3(-.385,.430,.446)],[26.07,Vector3(-.385,.430,.446)],[26.14,Vector3(-.392,.470,.424)],[26.62,Vector3(-.392,.462,.426)],
    [26.98,Vector3(-.420,.520,.350)],[27.34,Vector3(-.452,.575,.236)],[27.80,Vector3(-.455,.545,.258)]]
const POINTS:=[[25.10,Vector3(.17,-.08,.98)],[25.44,Vector3(.18,-.16,.97)],[25.74,Vector3(.28,-.50,.82)],[26.02,Vector3(.34,-.74,.60)],[26.07,Vector3(.34,-.74,.60)],[26.14,Vector3(.33,-.66,.68)],[26.62,Vector3(.33,-.68,.66)],
    [26.98,Vector3(.24,-.34,.91)],[27.34,Vector3(.16,.06,.98)],[27.80,Vector3(.17,-.07,.98)]]
const GAP:=[[25.10,.095],[25.50,.12],[25.90,.205],[26.62,.205],[27.10,.10],[27.5,.080]]

static func _him(cast,s:float)->void:
    C.play(cast,{"root":ROOT if s<LEG else ASIDE,"turn":HULL,"look":SEES,"lean":LEAN,"body":BODY,"ears":EARS},s)
    # The other one keeps clear of the tread as the hull dips.
    C.at_rest(cast,s,Keys.at([[25.0,.02],[25.40,.04],[26.02,.115],[26.62,.10],[27.10,.04],[27.40,.05],[28.0,.02],[28.7,.02],[29.0,.05]],s),0.)
    if s<27.80:
        var shake:=.0035*sin(TAU*s*6.1)*S.hold(s,26.10,26.16,26.60,26.80)
        var w:Vector3=Keys.at(WRIST,s)
        C.reach(cast,"R",Transform3D(C.claw(C.way(cast,Keys.at(POINTS,s)),C.way(cast,Vector3(.14,.86,.50))),C.spot(cast,w+Vector3(0.,shake,0.))),Vector3.ZERO,1.-smoothstep(27.34,27.80,s))
        C.pinch(cast,"R",Keys.at(GAP,s))

static func pose(cast,t:float)->void:
    var s:=clock(t)
    _him(cast,s)
    _her(cast,s)
