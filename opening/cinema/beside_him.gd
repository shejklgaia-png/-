## 11A2R-12A. She comes in at a run, takes one long step and goes down on her
## right knee by him, and lets the girder fall. She looks at him and does not
## move. He gets no farther than half way round to her, and goes out. Then the
## machine: she takes the girder off the ground, gets up turning, and stands
## between the two. Times are seconds of the film. World coordinates, metres.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const CUT:=77.878             # 11A2R
const LAST:=S.END             # the battle takes her from here
const LETS_GO:=145.64         # the fist opens
const GRAB:=149.78            # and closes on it again
const UP:=149.82              # she starts to rise
const ALONE:=148.9315           # 11B
const GUARD:=152.88           # the girder is set

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)

# --- down beside him -------------------------------------------------------------
const YAW:=-105.
const D:=Vector3(-.05,.470,2.36)
const F:=Vector3(.965926,0.,.258819)     # the way she runs, and kneels
const R:=Vector3(-.258819,0.,.965926)    # her right
const LEFT:=Vector3(.6041,0.,2.1212)     # .57 ahead, .40 to her left
const BACK:=Vector3(-1.1970,0.,2.1976)   # the last boot of the run, 1.15 behind

## ahead of the place where she kneels, height
const RUN_IN:=[[144.10,-3.30,.850],[144.40,-2.47,.850],[144.63,-1.83,.846],[144.76,-1.46,.838],[144.90,-1.06,.822],[145.05,-.66,.792],[145.20,-.32,.742],[145.34,-.06,.682],
    [145.44,.045,.640],[145.54,.060,.585],[145.64,.030,.525],[145.78,0.,.464,"hit"],[145.98,0.,.472],[146.20,0.,.470],[149.36,0.,.470],[149.72,.004,.461],[UP,.004,.461]]

static var _dash:Footwork
static func dash()->Footwork:
    if _dash==null:
        var path:=RUN_IN.map(func(r):return [r[0],Vector3(D.x+F.x*r[1],r[2],D.z+F.z*r[1])]+r.slice(3))
        _dash=Footwork.new(path,[[144.30,YAW-7.],[144.76,YAW-4.],[145.20,YAW]],[[144.70,1.],[145.02,.35],[145.30,0.]],[
            ["L",144.36,144.67,{"at":D+F*-2.12-R*.16,"yaw":YAW-4.}],["R",144.00,144.31,{"at":D+F*-3.05+R*.16,"yaw":YAW-8.}],
            ["R",144.76,199.,{"at":BACK,"yaw":YAW,"strike":7.}],["L",145.34,199.,{"at":LEFT,"yaw":-90.,"strike":18.,"lift":.10,"slap":.09}]],.170)
        _dash.bob=.6
        _dash.sway=.6
    return _dash

# --- and up between them ---------------------------------------------------------
const WALK:=[[UP,Vector3(-.0461,.461,2.361)],[149.95,Vector3(-.030,.523,2.354)],[150.08,Vector3(.010,.625,2.342)],[150.21,Vector3(.070,.720,2.328)],[150.34,Vector3(.130,.784,2.308)],
    [150.48,Vector3(.168,.818,2.262)],[150.61,Vector3(.160,.832,2.150)],[150.76,Vector3(.130,.840,1.975)],[150.93,Vector3(.110,.846,1.740)],[151.12,Vector3(.120,.850,1.475)],
    [151.31,Vector3(.105,.852,1.215)],[151.52,Vector3(.060,.852,.935)],[151.73,Vector3(.030,.852,.680)],[151.94,Vector3(.015,.852,.445)],[152.16,Vector3(.008,.848,.225)],
    [152.38,Vector3(0.,.846,.075)],[152.60,Vector3(-.004,.850,.008)],[152.80,Vector3(-.008,.852,-.010)],[153.12,Vector3(-.002,.866,-.002)],[153.40,Vector3(0.,.868,0.)]]
const HEADING:=[[UP,YAW],[150.06,-103.],[150.24,-97.],[150.40,-86.],[150.59,-64.],[150.82,-40.],[151.01,-24.],[151.20,-13.],[151.40,-6.],[151.70,-1.],[152.10,0.]]
const STEP:=Vector3(.140,0.,2.490)       # where the leg she knelt on comes to stand
# The stance the battle opens on.
const FRONT:=Vector3(-.3603,0.,-.2672)
const REAR:=Vector3(.1696,0.,.3793)

static var _walk:Footwork
static func walk()->Footwork:
    if _walk==null:
        _walk=Footwork.new(WALK,HEADING,[[0.,0.]],[
            ["L",145.34,150.49,{"at":LEFT,"yaw":-90.,"peel":10.,"pivot":14.}],["R",150.46,150.80,{"at":STEP,"yaw":-78.,"strike":0.,"peel":20.,"pivot":18.}],
            ["L",150.84,151.20,{"at":Vector3(-.075,0.,1.640),"yaw":-16.,"strike":8.,"peel":24.,"pivot":6.}],["R",151.22,151.58,{"at":Vector3(.300,0.,1.070),"yaw":-12.,"strike":10.,"peel":26.,"arc":.09}],
            ["L",151.62,152.00,{"at":Vector3(-.165,0.,.540),"yaw":3.,"strike":10.,"peel":26.}],["R",152.04,199.,{"at":REAR,"yaw":-23.8,"strike":6.}],
            ["L",152.46,199.,{"at":FRONT,"yaw":-11.2,"strike":10.}]],.170)
        _walk.apart=.41
        _walk.sway=.8
        _walk.bob=.8
    return _walk

# Right boot: it goes over on to its toe under the long step and the knee comes
# down. Rising, she pushes off that toe, and draws the leg up only when her hips
# are high enough for it to pass under.
const DOWN:=Vector3(0.,.017,0.)
const RIGHT_BOOT:=[[144.99,BACK,Vector3(YAW,0.,0.)],[145.11,BACK,Vector3(YAW,11.,0.)],[145.22,BACK,Vector3(YAW,34.,0.)],[145.34,BACK,Vector3(YAW,62.,0.)],[145.50,BACK,Vector3(YAW,86.,0.)],[145.78,BACK+DOWN,Vector3(YAW,108.,0.),"hit"],
    [149.88,BACK+DOWN,Vector3(YAW,108.,0.)],[149.98,BACK+DOWN*.3,Vector3(YAW,100.,0.)],[150.08,BACK,Vector3(YAW,85.,0.)],[150.17,Vector3(-.958,.028,2.257),Vector3(-103.,66.,0.)],[150.24,Vector3(-.531,.026,2.355),Vector3(-98.,41.,0.)],
    [150.30,Vector3(-.229,.026,2.421),Vector3(-93.,20.,0.)],[150.37,Vector3(.036,.034,2.471),Vector3(-85.,8.,0.)],[150.46,STEP,Vector3(-78.,0.,0.)]]

static func way(s:float)->Footwork:
    return dash() if s<UP else walk()

static func feet(s:float)->Array:
    var by:=way(s)
    var down:=s>=144.99 and s<150.46
    return [by.boot(s,"L"),Stage.boot(RIGHT_BOOT,s) if down else by.boot(s,"R"),"R" if down else ""]

# --- her body --------------------------------------------------------------------
const SEAT:=[[144.60,Vector3(3.,0.,0.)],[145.10,Vector3(3.,0.,0.)],[145.34,Vector3(-2.,0.,5.)],[145.55,Vector3(-7.,0.,11.)],[145.78,Vector3(-11.,0.,16.)],[UP,Vector3(-11.,0.,16.)],
    [149.98,Vector3(-4.,0.,11.)],[150.20,Vector3(8.,0.,2.)],[150.42,Vector3(8.,0.,-2.)],[150.78,Vector3(3.,0.,0.)],[151.70,Vector3(1.,0.,0.)],[152.08,Vector3(1.,-4.,0.)],[152.50,Vector3(1.,-20.,0.)],[153.3,Vector3(0.,-20.,0.)]]
const CHEST:=[[144.60,Vector3(8.,0.,0.)],[145.16,Vector3(17.,2.,0.)],[145.42,Vector3(32.,2.,6.)],[LETS_GO,Vector3(42.,6.,10.)],[145.82,Vector3(40.,14.,7.)],[146.24,Vector3(30.,26.,3.)],
    [149.10,Vector3(30.,26.,3.)],[149.36,Vector3(29.,22.,4.)],[149.74,Vector3(53.,-10.,16.)],[UP,Vector3(53.,-10.,16.)],[150.00,Vector3(45.,6.,9.)],[150.20,Vector3(35.,24.,-2.)],
    [150.44,Vector3(22.,24.,-4.)],[150.76,Vector3(12.,11.,-1.)],[151.20,Vector3(9.,1.,0.)],[151.70,Vector3(9.,-3.,0.)],[152.08,Vector3(11.,-12.,-1.)],[152.52,Vector3(17.,-32.,-3.)],
    [GUARD,Vector3(17.5,-31.,-2.8)],[153.30,Vector3(14.8,-29.7,-2.6)]]

static func pose(cast,t:float)->void:
    var s:=clock(t)
    if s>=GUARD:
        _guard(cast,s)
    else:
        var by:=way(s)
        var yaw:=by.yaw_at(s)
        var going:=(1.-smoothstep(145.05,145.40,s))*.62+smoothstep(150.55,151.05,s)*(1.-smoothstep(151.9,152.45,s))
        var sway:=by.carriage(s)
        Stage.sit(cast,by.hips(s),yaw,Keys.at(SEAT,s)+(sway[0] as Vector3)*going,Keys.at(CHEST,s)+(sway[2] as Vector3)*going)
        var on:=feet(s)
        Stage.legs(cast,on[0],on[1],on[2])
        _arm(cast,s)
        Stage.head(cast,yaw,_look(cast,yaw,s))

# --- the girder ------------------------------------------------------------------
const SEATED:=Vector3(.134,-.36925,-1.)  # where the tool sits in her fist
## A fist round the grip. at: the wrist; along: where the point goes; down: the
## way the fingers lie round it, which is the way of the forearm.
static func _fist(at:Vector3,along:Vector3,down:Vector3)->Transform3D:
    var z:=-along.normalized()
    var x:=down.slide(z).normalized()
    return Transform3D(Basis(x,z.cross(x),z),at)

static func _here(s:float)->Transform3D:
    var by:=way(s)
    return Transform3D(Stage.facing(by.yaw_at(s)),by.ground(s))

# Right, up, back of the hips. At the run it hangs by her side, point ahead.
const RUN_AT:=[[144.60,Vector3(.560,.880,-.04)],[144.85,Vector3(.565,.860,-.10)],[145.10,Vector3(.580,.820,-.06)],[145.34,Vector3(.600,.740,.00)]]
const RUN_ALONG:=[[144.60,Vector3(.10,.02,-1.)],[144.85,Vector3(.12,.08,-1.)],[145.10,Vector3(.24,.06,-1.)],[145.34,Vector3(.46,-.01,-1.)]]
const LIES_AT:=Vector3(-.1241,.3605,2.9458)     # the wrist that has hold of it there: .08 ahead, .585 to her right
const LIES_ALONG:=Vector3(.642788,0.,.766044)   # turned out from her, clear of him
const DROP:=.16                                 # metres it falls out of the fist
const FALL:=.18                                 # and the time that takes
const TAKES:=.12                                # from the closed fist to her full weight on it
const LET_GO:=Quaternion(0.61456,-0.70781,-0.17376,0.30189)   # how the fist has it then
const CARRY_AT:=[[GRAB,Vector3(.585,.3605,-.080)],[149.93,Vector3(.575,.435,-.085)],[150.00,Vector3(.580,.535,-.105)],[150.08,Vector3(.575,.640,-.145)],[150.16,Vector3(.565,.750,-.195)],[150.24,Vector3(.555,.860,-.240)],[150.36,Vector3(.540,.995,-.285)],[150.84,Vector3(.530,1.085,-.280)],[151.70,Vector3(.530,1.095,-.250)],[152.0,Vector3(.520,1.080,-.200)]]
const CARRY_ALONG:=[[GRAB,Vector3(.574,0.,-.819)],[149.93,Vector3(.570,.05,-.820)],[150.00,Vector3(.550,.18,-.820)],[150.08,Vector3(.500,.42,-.800)],[150.16,Vector3(.400,.75,-.700)],[150.24,Vector3(.270,.96,-.500)],[150.36,Vector3(.120,1.,-.260)],[150.84,Vector3(.100,1.,-.160)],[151.70,Vector3(.080,1.,-.220)],[152.0,Vector3(.100,1.,-.400)]]
const CARRY_DOWN:=[[GRAB,Vector3(0.,-1.,0.)],[150.00,Vector3(0.,-1.,-.25)],[150.08,Vector3(0.,-.85,-.50)],[150.16,Vector3(0.,-.60,-.80)],[150.24,Vector3(0.,-.35,-1.)],[150.36,Vector3(0.,-.1,-1.)],[152.0,Vector3(0.,-.1,-1.)]]

## The fist on it, or the place of the fist while it falls and lies: the point
## comes down first and the grip end after it, on the corner of a flange, and it
## tips over outward on to its side. When she wants it again it has the grip up.
static func _lies(s:float)->Transform3D:
    var u:=(s-LETS_GO)/FALL
    var high:=DROP*(1.-u*u) if u<1. else .014*maxf(0.,1.-pow((s-LETS_GO-FALL-.05)/.05,2.))
    high=DROP if s<LETS_GO else high
    var tip:=minf(deg_to_rad(4.),high/1.52)
    var fist:=_fist(LIES_AT+Vector3.UP*high,LIES_ALONG*cos(tip)+Vector3.DOWN*sin(tip),Vector3.DOWN)
    if s<LETS_GO or s>=ALONE:return fist
    var over:float=Keys.at([[145.80,0.],[146.03,42.,"hit"],[146.10,38.5],[146.17,42.,"hit"]],s)
    var edge:=fist*Vector3(.394,-.033,0.)
    var roll:=Basis(LIES_ALONG,deg_to_rad(over))
    return Transform3D(roll*fist.basis,edge+roll*(fist.origin-edge))

static func _held(s:float)->Transform3D:
    if s<LETS_GO:
        var run:=_here(s)*_fist(Keys.at(RUN_AT,s),Keys.at(RUN_ALONG,s),Vector3(0.,-1.,-.16))
        return run.interpolate_with(_lies(LETS_GO-1.),smoothstep(145.22,LETS_GO,s))
    var up:=_here(s)*_fist(Keys.at(CARRY_AT,s),Keys.at(CARRY_ALONG,s),Keys.at(CARRY_DOWN,s))
    return _lies(s).interpolate_with(up,smoothstep(GRAB+.03,149.94,s))

## While it is out of her hand: where it is, or null.
static func girder(cast,t:float)->Variant:
    var s:=clock(t)
    if s<LETS_GO or s>=GRAB+TAKES or not owns(t):return null
    if s>=GRAB:
        # Her wrist does not turn all the way to it: it settles into the fist as it
        # comes off the ground, not in the frame in which the fingers close.
        var fist:=Stage.bone(cast,&"Hand_R").global_transform.orthonormalized()
        return (_lies(s)*Transform3D(Basis.IDENTITY,SEATED)).interpolate_with(fist*Transform3D(Basis.IDENTITY,SEATED),smoothstep(GRAB,GRAB+TAKES,s))
    var at:=_lies(s)
    # Her wrist gives out before the girder lies as it will: it falls the last
    # of the way round.
    at.basis=Basis(LET_GO.slerp(at.basis.get_rotation_quaternion(),smoothstep(LETS_GO,LETS_GO+FALL,s)))
    return at*Transform3D(Basis.IDENTITY,SEATED)

# --- the hand she has left --------------------------------------------------------
# It hangs from the shoulder, empty, until she wants the girder again.
const HANGS:=Vector3(14.,20.,26.)
const OPEN:=[[145.56,0.],[145.66,.55],[146.10,.25],[ALONE-.01,.25],[ALONE,.70],[149.60,.70],[149.72,.55],[GRAB,0.]]

static func _arm(cast,s:float)->void:
    if s<LETS_GO+.02 or s>=GRAB:
        Stage.hold(cast,_held(s))
        if s>151.9:_guard_arm(cast,smoothstep(151.92,152.64,s))
    else:
        Stage.loose(cast,HANGS.x,HANGS.y,HANGS.z)
        # The girder has tipped over on to its side before the hand comes down.
        var on:=(1.-smoothstep(145.86,146.40,s))
        # From the cut to the machine her hand is on its way to the girder.
        if s>=ALONE:on=lerpf(.60,1.,smoothstep(ALONE,GRAB-.10,s))
        if on>0.:
            # Away from the grip and back on to it: up the outside of it.
            var out:=Stage.arm(cast)
            var clear:=smoothstep(LETS_GO+.02,145.84,s) if s<147. else 1.-smoothstep(149.56,GRAB-.02,s)
            var fist:=_lies(maxf(s,LETS_GO)) if s>147. else _lies(LETS_GO-1.)
            fist.origin+=fist.basis.y*.10*clear+Vector3.UP*.16*clear
            Stage.hold(cast,fist)
            Stage.ease_arm(cast,out,on)
    Stage.fingers(cast,Keys.at(OPEN,s))

# The arm as the battle has it, each joint in the one above it.
const GUARD_ARM:=[Quaternion(-.08725,-.12461,-.56690,.80962),Quaternion(0.,.48099,0.,.87673),Quaternion(-.03507,-.14710,-.05642,.98689)]
const GUARD_HEAD:=[Quaternion(-.22495,0.,0.,.97437),Quaternion(.30658,.22466,.06677,.92254)]
static func _guard_arm(cast,w:float)->void:
    var i:=0
    for name:StringName in [&"UpperArm_R",&"Forearm_R",&"Hand_R"]:
        var node:=Stage.bone(cast,name)
        var set_to:=(GUARD_ARM[i] as Quaternion).normalized()
        node.quaternion=node.basis.orthonormalized().get_rotation_quaternion().slerp(set_to,w)
        i+=1

# --- 12A, in the stance -----------------------------------------------------------
# She settles into it and is still, eyes on the machine. At the last she sinks
# to the height the battle opens on.
const SHIFT:=[[GUARD,Vector3(-.0075,.8545,-.0092)],[153.30,Vector3(-.002,.866,-.002)],[156.50,Vector3(-.002,.866,-.002)],[157.50,Vector3(0.,.870,0.)]]
const TRUNK:=[[GUARD,Vector3(17.5,-31.,-2.8)],[153.30,Vector3(14.8,-29.7,-2.6)]]
const HEAD:=[[152.20,Vector3(1.,4.,0.)],[152.68,Vector3(7.,-1.,.4)],[153.3,Vector3(4.5,-2.7,.4)]]

static func _guard(cast,s:float)->void:
    var hips:Vector3=Keys.at(SHIFT,s)
    # The battle has a straighter back and a lower neck: she comes to it slowly.
    var level:=smoothstep(156.5,157.5,s)
    var seat:=Vector3(0.,-20.,0.)
    var chest:Vector3=Keys.at(TRUNK,s)
    Stage.trunk(cast,hips,0.,seat,seat.lerp(chest,.62*(1.-level)),chest)
    Stage.legs(cast,walk().boot(s,"L"),walk().boot(s,"R"))
    _guard_arm(cast,1.)
    Stage.fingers(cast,0.)
    Stage.head(cast,0.,Keys.at(HEAD,s))
    var i:=0
    for name:StringName in [&"Neck",&"Head"]:
        var node:=Stage.bone(cast,name)
        node.quaternion=node.basis.orthonormalized().get_rotation_quaternion().slerp((GUARD_HEAD[i] as Quaternion).normalized(),level)
        i+=1

# --- her eyes ---------------------------------------------------------------------
const MACHINE:=Vector3(0.,3.30,-10.)
const FACE:=[[144.6,Vector3(1.42,.86,1.74)],[145.6,Vector3(1.29,.86,1.97)],[147.6,Vector3(1.29,.84,1.97)],[148.34,Vector3(1.47,.66,2.03)]]
static func _look(cast,yaw:float,s:float)->Vector3:
    # His face, down with it, and then the machine.
    var look:=Stage.gaze(cast,yaw,FACE,s)
    var there:=Stage.toward(cast,yaw,MACHINE)
    if there.y<-20.:there.y+=360.
    look=look.lerp(there,smoothstep(149.04,149.36,s))
    # Down at what she takes hold of, and up again.
    var iron:=Stage.toward(cast,yaw,Vector3(.10,.30,3.10))
    look=look.lerp(iron,smoothstep(149.42,149.76,s)*(1.-smoothstep(149.82,150.18,s))*.62)
    return look.lerp(Keys.at(HEAD,s),smoothstep(152.0,152.6,s))
