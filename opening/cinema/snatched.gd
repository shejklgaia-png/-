## 07D-09B and 10A-10B. He runs at her side. The scrap takes his heel, he fights
## for it on one tread while she draws away, and the machine has him. When she
## sees him again he hangs in its hand, and sees her. Times are seconds of the
## film. The chase and the crane decide where his treads are; the hull, the eye,
## the ears and the claws are his own.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const Chase=preload("res://opening/cinema/chase_motion.gd")
const EscapeRun=preload("res://opening/cinema/escape_run.gd")
const Door=preload("res://opening/cinema/door_take.gd")
const CUT:=51.255             # 07D
const SNAG:=59.84             # 09A, from up behind him
const OVERHEAD:=61.29         # 09B, from over the box
const ALONE:=62.202           # 09C: she is in the box, he is out of sight
const SEEN:=S.CRATE_SEEN      # 10A
const LAST:=70.74             # 10Choice
const HIT:=118.572            # the bank has his heel

static func owns(t:float)->bool:
    return (t>=CUT and t<ALONE) or (t>=SEEN and t<LAST)

static func clock(t:float)->float:
    return Beats.pace_time(t)

static func pose(cast,t:float)->void:
    var s:=clock(t)
    if t<ALONE:
        EscapeRun.pose(cast,t)
        Stage.head(cast,180.,Keys.at(FACE,s))
        _run(cast,t,s)
        return
    Door.pose(cast,Door.IN)
    held(cast,s)

## She finds him beside her once, and he her.
const FACE:=[[115.80,Vector3(-4.,0.,0.)],[116.10,Vector3(-4.,0.,0.)],[116.32,Vector3(7.,54.,-3.)],[116.62,Vector3(7.,55.,-3.)],[116.86,Vector3(-3.,-2.,0.)],[117.60,Vector3(-3.,0.,0.)],[118.40,Vector3(-2.,0.,0.)],[121.90,Vector3(0.,0.,0.)]]

# --- on the ground -----------------------------------------------------------------
const LEAN:=[[115.80,Vector3(-1.,0.,0.)],[116.40,Vector3(1.,0.,0.)],[117.90,Vector3(1.,0.,0.)],[118.14,Vector3(2.5,-3.,1.)],[118.46,Vector3(5.,-3.,1.4)],[HIT,Vector3(4.,0.,0.)],
    [118.645,Vector3(12.,-5.,-1.)],[118.80,Vector3(-3.5,3.,.8)],[118.94,Vector3(2.,1.,-.4)],[119.06,Vector3(2.,6.,-1.)],[119.36,Vector3(3.,6.,-1.)],[119.52,Vector3(1.,-2.,.4)],[119.60,Vector3(3.,-2.,.4)],
    [119.74,Vector3(-4.6,-3.,.6)],[119.86,Vector3(-3.6,-3.,.6)],[119.97,Vector3(5.,0.,-.4)],[120.08,Vector3(3.,-1.,0.)],[120.24,Vector3(-6.,-4.,.8)],[120.40,Vector3(-4.8,-4.,.8)],[120.51,Vector3(7.,0.,-.6)],[120.62,Vector3(4.,2.,-.6)],[120.76,Vector3(-3.,6.,-.4)],[120.95,Vector3(-2.,6.,-.4)]]
const BODY:=[[115.80,Vector3(.004,0.,0.)],[118.46,Vector3(.004,0.,0.)],[HIT,Vector3(.004,0.,0.)],[118.645,Vector3(.004,.030,0.)],[118.80,Vector3(.012,-.012,0.)],[118.94,Vector3(.010,0.,0.)],[119.60,Vector3(.010,-.004,0.)],[119.74,Vector3(.004,.016,0.)],
    [119.97,Vector3(.014,-.006,0.)],[120.08,Vector3(.012,-.006,0.)],[120.24,Vector3(.002,.022,0.)],[120.51,Vector3(.014,-.006,0.)],[120.76,Vector3(.008,-.012,0.)],[120.95,Vector3(.010,-.016,0.)]]
const SEE:=[[115.80,Vector3(-2.,0.,0.)],[116.26,Vector3(-2.,0.,0.)],[116.44,Vector3(-6.,-60.,0.)],[116.76,Vector3(-6.,-60.,0.)],[116.96,Vector3(0.,2.,0.)],[117.74,Vector3(0.,0.,0.)],[117.96,Vector3(9.,40.,-3.)],[118.24,Vector3(9.,46.,-3.)],[118.42,Vector3(3.,10.,0.)],[HIT,Vector3(3.,8.,0.)],
    [118.66,Vector3(11.,2.,5.)],[118.81,Vector3(-9.,6.,-4.)],[118.93,Vector3(2.,20.,0.)],[119.07,Vector3(7.,54.,3.)],[119.34,Vector3(7.,55.,3.)],[119.50,Vector3(-3.,-12.,0.)],[120.44,Vector3(-3.,-10.,0.)],[120.54,Vector3(8.,0.,0.)],[120.62,Vector3(3.,8.,0.)],[120.76,Vector3(-14.,60.,-5.)],[120.95,Vector3(-14.,61.,-5.)]]
# From the moment he looks up he looks at her.
const SEEK:=[[119.36,0.],[119.50,1.],[120.42,1.],[120.52,0.]]
const HER:=[[119.2,Vector3(-.35,1.3,6.3)],[120.0,Vector3(-.15,1.3,9.6)],[120.6,Vector3(-.10,1.3,12.)]]
const EARS:=[[115.80,Vector3(38.,38.,0.)],[116.26,Vector3(40.,40.,0.)],[116.44,Vector3(20.,36.,0.)],[116.76,Vector3(22.,36.,0.)],[117.0,Vector3(40.,40.,0.)],[117.80,Vector3(40.,40.,0.)],[117.98,Vector3(24.,6.,0.)],[118.40,Vector3(20.,8.,0.)],[HIT,Vector3(26.,26.,0.)],
    [118.66,Vector3(-38.,-38.,0.)],[118.82,Vector3(34.,34.,0.)],[118.98,Vector3(6.,2.,0.)],[119.34,Vector3(18.,-8.,0.)],[119.52,Vector3(-6.,-6.,0.)],[119.60,Vector3(10.,10.,0.)],[119.76,Vector3(34.,34.,0.)],[119.97,Vector3(8.,8.,0.)],[120.24,Vector3(40.,40.,0.)],[120.50,Vector3(24.,24.,0.)],
    [120.58,Vector3(-14.,-14.,0.)],[120.70,Vector3(-10.,-12.,0.)],[120.82,Vector3(40.,44.,0.)],[120.95,Vector3(46.,50.,0.)]]
## Degrees the one good tread swings him round the caught heel, and the metres
## it runs for that.
const LURCH:=[[118.9,0.],[119.58,0.],[119.74,5.5],[119.86,6.],[119.99,.5],[120.08,.5],[120.26,9.],[120.40,10.],[120.54,2.],[121.9,2.]]
const RUNS:=[[118.5,0.],[HIT,0.],[118.82,.46],[118.98,.52],[119.56,.52],[119.84,1.36],[119.94,1.44],[120.04,1.44],[120.40,3.0],[120.52,3.1],[121.9,3.1]]
const HEEL:=Vector3(-.362,0.,-.26)
# Wrist and the way of the pads on the hull: right, up, ahead; and how far open.
const RIGHT_AT:=[[115.80,Vector3(.462,.600,.268)],[118.00,Vector3(.462,.600,.268)],[118.30,Vector3(.462,.640,.262)],[HIT,Vector3(.462,.630,.262)],[118.65,Vector3(.440,.700,.290)],[118.81,Vector3(.475,.520,.250)],[118.98,Vector3(.464,.560,.264)],[119.52,Vector3(.464,.560,.264)],
    [119.74,Vector3(.452,.640,.286)],[119.97,Vector3(.468,.530,.262)],[120.08,Vector3(.466,.560,.266)],[120.26,Vector3(.420,.690,.290)],[120.40,Vector3(.420,.690,.290)],[120.53,Vector3(.470,.520,.262)],[120.80,Vector3(.448,.590,.240)],[120.95,Vector3(.446,.590,.236)]]
const RIGHT_WAY:=[[115.80,Vector3(-.17,.12,.98)],[118.00,Vector3(-.17,.12,.98)],[118.30,Vector3(-.10,.26,.96)],[HIT,Vector3(-.10,.24,.96)],[118.65,Vector3(-.05,.62,.78)],[118.81,Vector3(-.12,-.22,.97)],[118.98,Vector3(-.17,.02,.98)],[119.52,Vector3(-.17,.02,.98)],
    [119.74,Vector3(-.06,.30,.95)],[119.97,Vector3(-.12,-.16,.98)],[120.08,Vector3(-.12,.04,.98)],[120.26,Vector3(.06,.34,.94)],[120.40,Vector3(.06,.32,.94)],[120.53,Vector3(-.10,-.20,.97)],[120.80,Vector3(-.34,.22,.92)],[120.95,Vector3(-.36,.24,.92)]]
const RIGHT_OPEN:=[[115.80,.11],[118.0,.11],[118.24,.17],[118.65,.18],[118.9,.10],[119.6,.09],[119.76,.16],[119.97,.10],[120.10,.12],[120.26,.19],[120.40,.19],[120.55,.10],[120.80,.05]]
const LEFT_AT:=[[115.80,Vector3(-.462,.600,.268)],[117.90,Vector3(-.462,.600,.268)],[118.20,Vector3(-.462,.660,.262)],[HIT,Vector3(-.462,.640,.262)],[118.65,Vector3(-.440,.700,.290)],[118.81,Vector3(-.475,.520,.250)],[118.94,Vector3(-.480,.560,.250)],[119.16,Vector3(-.752,.505,.070)],[119.32,Vector3(-.758,.495,.060)],
    [119.54,Vector3(-.470,.580,.262)],[119.74,Vector3(-.452,.640,.286)],[119.97,Vector3(-.468,.530,.262)],[120.08,Vector3(-.466,.560,.266)],[120.26,Vector3(-.440,.660,.286)],[120.40,Vector3(-.440,.660,.286)],[120.53,Vector3(-.470,.520,.262)],[120.80,Vector3(-.448,.600,.240)],[120.95,Vector3(-.446,.600,.236)]]
const LEFT_WAY:=[[115.80,Vector3(.17,.12,.98)],[117.90,Vector3(.17,.12,.98)],[118.20,Vector3(-.06,.24,.96)],[HIT,Vector3(-.04,.24,.96)],[118.65,Vector3(.05,.62,.78)],[118.81,Vector3(.12,-.22,.97)],[118.94,Vector3(0.,0.,1.)],[119.16,Vector3(-.10,-.90,-.24)],[119.32,Vector3(-.08,-.90,-.30)],
    [119.54,Vector3(.10,.06,.98)],[119.74,Vector3(.06,.30,.95)],[119.97,Vector3(.12,-.16,.98)],[120.08,Vector3(.12,.04,.98)],[120.26,Vector3(.10,.24,.96)],[120.40,Vector3(.10,.24,.96)],[120.53,Vector3(.10,-.20,.97)],[120.80,Vector3(.34,.22,.92)],[120.95,Vector3(.36,.24,.92)]]
const LEFT_OPEN:=[[115.80,.11],[117.9,.11],[118.16,.18],[118.65,.18],[118.9,.10],[119.14,.17],[119.30,.12],[119.5,.09],[119.76,.16],[119.97,.10],[120.10,.12],[120.26,.17],[120.40,.17],[120.55,.10],[120.80,.05]]

static func _run(cast,t:float,s:float)->void:
    var stand:Transform3D=cast.partner.global_transform
    if s<HIT:
        # Both treads flat on the slabs: it is the hull that rides on them. He
        # starts a hand's breadth clear of the scoop behind him.
        var ahead:Vector3=-stand.basis.z
        cast.partner.global_transform=Transform3D(Basis(Vector3.UP,atan2(-ahead.x,-ahead.z)),Vector3(stand.origin.x,0.,stand.origin.z+.39*(1.-smoothstep(116.4,117.7,s))))
    else:
        var swung:float=Keys.at(LURCH,s)
        if swung>0.:
            var heel:=stand*Vector3(HEEL.x,0.,-HEEL.z)
            cast.partner.global_transform=Transform3D(Basis(Vector3.UP,deg_to_rad(swung)),heel)*Transform3D(Basis.IDENTITY,-heel)*stand
        # The shed links stay where they lie on the ground.
        cast._shed_tread(C.skeleton(cast),S.remap(t))
        C.spin(cast,Keys.at(RUNS,s))
    var fast:=1.-smoothstep(118.1,118.5,s)
    var shake:=Vector3(.5*sin(TAU*s*3.9),0.,.7*sin(TAU*s*3.1+.7))*fast
    # One tread tearing at the slab shakes him harder than two on it.
    var fight:=smoothstep(119.58,119.68,s)*(1.-smoothstep(119.84,119.94,s))+smoothstep(120.08,120.18,s)*(1.-smoothstep(120.38,120.48,s))
    shake+=Vector3(.6*sin(TAU*s*13.),0.,.8*sin(TAU*s*11.+.5))*fight
    var flap:=4.*sin(TAU*s*6.7)*fast
    C.act(cast,{"lean":LEAN.map(func(r:Array)->Array:return [r[0],r[1]+shake]),"body":BODY,"see":SEE,"seek":SEEK,"look":HER,"ears":EARS.map(func(r:Array)->Array:return [r[0],r[1]+Vector3(flap,-flap*.8,0.)])},s)
    var bob:=Vector3(0.,.010*sin(TAU*s*3.9+.6),0.)*fast
    C.arm(cast,"L",Keys.at(RIGHT_AT,s)+bob,Keys.at(RIGHT_WAY,s),Keys.at(RIGHT_OPEN,s))
    C.arm(cast,"R",Keys.at(LEFT_AT,s)-bob,Keys.at(LEFT_WAY,s),Keys.at(LEFT_OPEN,s))

# --- in its hand -------------------------------------------------------------------
const UP_SEE:=[[126.70,Vector3(9.,-30.,4.)],[126.80,Vector3(9.,-26.,4.)],[126.97,Vector3(10.,30.,-5.)],[127.14,Vector3(9.,-24.,4.)],[127.30,Vector3(-4.,8.,0.)],[127.42,Vector3(-5.,16.,-3.)],[127.60,Vector3(2.,-14.,0.)],[129.10,Vector3(2.,-14.,0.)]]
# The jaw on his right would cover the eye if he turned to her altogether.
const UP_SEEK:=[[127.42,0.],[127.60,.45],[129.10,.45]]
const HER_EYE:=Vector3(0.,1.30,18.3)
const UP_FACE:=[[127.6,0.],[128.40,0.],[128.62,5.],[129.10,5.]]
const UP_EARS:=[[126.70,Vector3(50.,16.,0.)],[126.85,Vector3(46.,20.,0.)],[127.00,Vector3(14.,48.,0.)],[127.16,Vector3(48.,18.,0.)],[127.32,Vector3(20.,24.,0.)],[127.50,Vector3(26.,26.,0.)],[127.68,Vector3(-12.,-12.,0.)],[128.30,Vector3(-6.,-8.,0.)],[128.60,Vector3(-2.,-2.,0.)],[128.86,Vector3(26.,28.,0.)],[129.10,Vector3(40.,42.,0.)]]
const UP_RUNS:=[[126.70,0.],[126.80,.16],[127.30,1.25],[127.46,1.40],[127.54,1.50],[127.80,2.02],[128.05,2.16],[129.1,2.2]]
const HANG:=Vector3(.468,.455,.288)
const HOLD_OUT:=[[127.90,0.],[128.22,1.],[128.74,1.],[129.10,.80]]
const ALSO_OUT:=[[128.10,0.],[128.44,1.],[128.80,1.],[129.10,.55]]
const GRASP:=[[127.6,.10],[127.98,.10],[128.22,.20],[128.36,.20],[128.46,.05],[128.58,.19],[128.70,.05],[128.84,.18],[129.1,.14]]
const GRASP_TOO:=[[127.6,.10],[128.16,.10],[128.46,.13],[128.74,.13],[128.90,.07],[129.1,.08]]

## 10A-10B: he runs on the air, looks up at what has him, finds her, and holds
## out one claw and then the other.
static func held(cast,s:float)->void:
    C.spin(cast,Keys.at(UP_RUNS,s))
    var see:=UP_SEE.map(func(r:Array)->Array:return [r[0],r[1]+Vector3(0.,0.,Keys.at(UP_FACE,s))])
    C.act(cast,{"see":see,"seek":UP_SEEK,"look":[[0.,HER_EYE]],"ears":UP_EARS},s)
    var wild:=1.-smoothstep(127.36,127.62,s)
    var beat:=TAU*(s-126.7)*2.9
    var hung:=C.mount(cast.partner)
    for side in ["L","R"]:
        var out:=1. if side=="L" else -1.
        var stroke:=sin(beat+(0. if side=="L" else PI))
        var at:=Vector3(HANG.x*out,HANG.y+.012*stroke*wild,HANG.z+.022*cos(beat+(0. if side=="L" else PI))*wild)
        var to:=Vector3(-.10*out,-.14+.28*stroke*wild,.96).normalized()
        var w:float=Keys.at(HOLD_OUT if side=="R" else ALSO_OUT,s)
        var gap:float=lerpf(Keys.at(GRASP if side=="R" else GRASP_TOO,s),.12+.05*stroke,wild)
        if w>0.:
            var far:=Vector3(.462,.412,.318) if side=="L" else Vector3(-.420,.485,.300)
            at=at.lerp(far,w)
            # The one under the jaw has to stay below its lip.
            var v:=hung.basis.inverse()*(HER_EYE+Vector3(0.,-5.4 if side=="L" else 1.2,0.)-hung*Vector3(at.x,at.y,-at.z))
            to=to.slerp(Vector3(v.x,v.y,-v.z).normalized(),w).normalized()
        C.arm(cast,side,at,to,gap)
