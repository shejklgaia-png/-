## 07D-09B and 10A-10B. He runs at her side. The scrap takes his heel. He looks
## at it, pulls at it once with the tread he has left while she draws away, and
## the machine has him. When she sees him again he hangs in its hand; he turns
## his eye to her and holds out one claw. Times are seconds of the
## film. The chase and the crane decide where his treads are; the hull, the eye,
## the ears and the claws are his own.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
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
const FACE:=[[115.80,Vector3(-4.,0.,0.)],[116.10,Vector3(-4.,0.,0.)],[116.36,Vector3(7.,54.,0.)],[116.62,Vector3(7.,55.,0.)],[116.90,Vector3(-3.,0.,0.)],[118.40,Vector3(-2.,0.,0.)],
    [121.90,Vector3(0.,0.,0.)]]

# --- on the ground -----------------------------------------------------------------
const LEAN:=[[115.80,Vector3(-1.,0.,0.)],[116.40,Vector3(1.,0.,0.)],[HIT,Vector3(1.5,0.,0.)],[118.66,Vector3(8.,-3.,-0.6)],[118.96,Vector3(1.6,4.,-0.6)],[119.42,Vector3(2.4,5.,-0.8)],
    [119.66,Vector3(1.,-2.,0.4)],[120.06,Vector3(-5.4,-4.,0.8)],[120.40,Vector3(-5.,-4.,0.8)],[120.62,Vector3(2.,2.,-0.4)],[120.95,Vector3(-1.6,5.,-0.4)]]
const BODY:=[[115.80,Vector3(0.004,0.,0.)],[HIT,Vector3(0.004,0.,0.)],[118.66,Vector3(0.006,0.02,0.)],[118.96,Vector3(0.01,0.,0.)],[119.66,Vector3(0.01,0.,0.)],[120.06,Vector3(0.004,0.02,0.)],
    [120.40,Vector3(0.004,0.02,0.)],[120.70,Vector3(0.01,-0.01,0.)]]
const SEE:=[[115.80,Vector3(-2.,0.,0.)],[117.66,Vector3(-1.,0.,0.)],[117.96,Vector3(8.,40.,0.)],[118.30,Vector3(8.,42.,0.)],[HIT,Vector3(3.,10.,0.)],[118.70,Vector3(5.,4.,0.)],
    [119.08,Vector3(7.,54.,3.)],[119.40,Vector3(7.,55.,3.)],[119.62,Vector3(-3.,-10.,0.)],[120.44,Vector3(-3.,-10.,0.)],[120.78,Vector3(-14.,58.,-4.)],[120.95,Vector3(-14.,60.,-4.)]]
# From the moment he looks up he looks at her.
const SEEK:=[[119.42,0.],[119.62,1.],[120.44,1.],[120.60,0.]]
const HER:=[[119.2,Vector3(-.35,1.3,6.3)],[120.0,Vector3(-.15,1.3,9.6)],[120.6,Vector3(-.10,1.3,12.)]]
const EARS:=[[115.80,Vector3(38.,38.,0.)],[117.70,Vector3(38.,38.,0.)],[118.00,Vector3(20.,8.,0.)],[HIT,Vector3(24.,20.,0.)],[118.76,Vector3(32.,32.,0.)],[119.08,Vector3(10.,0.,0.)],
    [119.42,Vector3(10.,0.,0.)],[119.70,Vector3(-4.,-4.,0.)],[120.06,Vector3(36.,36.,0.)],[120.40,Vector3(36.,36.,0.)],[120.70,Vector3(0.,0.,0.)],[120.95,Vector3(36.,40.,0.)]]
## Degrees the one good tread swings him round the caught heel, and the metres
## it runs for that.
const LURCH:=[[118.9,0.],[119.68,0.],[120.10,8.],[120.40,8.5],[120.62,2.],[121.9,2.]]
const RUNS:=[[118.5,0.],[HIT,0.],[118.84,.46],[119.66,.50],[120.04,1.6],[120.40,2.9],[120.56,3.1],[121.9,3.1]]
const HEEL:=Vector3(-.362,0.,-.26)
# Wrist and the way of the pads on the hull: right, up, ahead; and how far open.
const RIGHT_AT:=[[115.80,Vector3(0.462,0.6,0.268)],[HIT,Vector3(0.462,0.61,0.268)],[118.68,Vector3(0.45,0.66,0.282)],[118.98,Vector3(0.464,0.57,0.264)],[119.66,Vector3(0.464,0.57,0.264)],
    [120.06,Vector3(0.43,0.68,0.29)],[120.42,Vector3(0.43,0.68,0.29)],[120.80,Vector3(0.448,0.59,0.24)]]
const RIGHT_WAY:=[[115.80,Vector3(-0.17,0.12,0.98)],[HIT,Vector3(-0.17,0.14,0.97)],[118.68,Vector3(-0.08,0.38,0.92)],[118.98,Vector3(-0.17,0.04,0.98)],[119.66,Vector3(-0.17,0.04,0.98)],
    [120.06,Vector3(0.05,0.32,0.94)],[120.42,Vector3(0.05,0.32,0.94)],[120.80,Vector3(-0.34,0.22,0.92)]]
const RIGHT_OPEN:=[[115.80,.11],[HIT,.11],[118.70,.16],[119.0,.10],[119.7,.10],[120.06,.18],[120.42,.18],[120.80,.05]]
const LEFT_AT:=[[115.80,Vector3(-0.462,0.6,0.268)],[HIT,Vector3(-0.462,0.61,0.268)],[118.68,Vector3(-0.45,0.66,0.282)],[118.92,Vector3(-0.48,0.56,0.25)],[119.18,Vector3(-0.752,0.505,0.07)],
    [119.40,Vector3(-0.756,0.498,0.062)],[119.66,Vector3(-0.47,0.58,0.262)],[120.06,Vector3(-0.442,0.665,0.288)],[120.42,Vector3(-0.442,0.665,0.288)],[120.80,Vector3(-0.448,0.6,0.24)]]
const LEFT_WAY:=[[115.80,Vector3(0.17,0.12,0.98)],[HIT,Vector3(0.17,0.14,0.97)],[118.68,Vector3(0.08,0.38,0.92)],[118.92,Vector3(0.,0.,1.)],[119.18,Vector3(-0.1,-0.9,-0.24)],[119.40,Vector3(-0.08,-0.9,-0.3)],
    [119.66,Vector3(0.1,0.06,0.98)],[120.06,Vector3(0.09,0.26,0.96)],[120.42,Vector3(0.09,0.26,0.96)],[120.80,Vector3(0.34,0.22,0.92)]]
const LEFT_OPEN:=[[115.80,.11],[HIT,.11],[118.70,.16],[118.92,.10],[119.16,.17],[119.40,.12],[119.7,.10],[120.06,.17],[120.42,.17],[120.80,.05]]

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
    var shake:=Vector3(.2*sin(TAU*s*2.6),0.,.3*sin(TAU*s*2.1+.7))*fast
    C.act(cast,{"lean":LEAN.map(func(r:Array)->Array:return [r[0],r[1]+shake]),"body":BODY,"see":SEE,"seek":SEEK,"look":HER,"ears":EARS},s)
    C.arm(cast,"L",Keys.at(RIGHT_AT,s),Keys.at(RIGHT_WAY,s),Keys.at(RIGHT_OPEN,s))
    C.arm(cast,"R",Keys.at(LEFT_AT,s),Keys.at(LEFT_WAY,s),Keys.at(LEFT_OPEN,s),true)

# --- in its hand -------------------------------------------------------------------
const UP_SEE:=[[126.70,Vector3(7.,-20.,2.)],[126.95,Vector3(6.,-16.,2.)],[127.45,Vector3(0.,4.,0.)],[127.85,Vector3(2.,-14.,0.)]]
# The jaw on his right would cover the eye if he turned to her altogether.
const UP_SEEK:=[[127.35,0.],[127.75,.45],[129.10,.45]]
const HER_EYE:=Vector3(0.,1.30,18.3)
const UP_EARS:=[[126.70,Vector3(38.,30.,0.)],[127.30,Vector3(30.,28.,0.)],[127.80,Vector3(-12.,-12.,0.)],[128.60,Vector3(-4.,-4.,0.)],[129.10,Vector3(22.,24.,0.)]]
const UP_RUNS:=[[126.70,0.],[127.30,.95],[127.90,1.60],[128.40,1.80]]
const HANG:=Vector3(.468,.455,.288)
const HOLD_OUT:=[[127.80,0.],[128.24,1.],[129.10,1.]]
const GRASP:=[[127.6,.10],[127.90,.10],[128.24,.19]]
## 10A-10B: his treads run down on the air, his eye finds her, and one claw goes
## out to her and stays there.
static func held(cast,s:float)->void:
    C.spin(cast,Keys.at(UP_RUNS,s))
    C.act(cast,{"see":UP_SEE,"seek":UP_SEEK,"look":[[0.,HER_EYE]],"ears":UP_EARS},s)
    var hung:=C.mount(cast.partner)
    for side in ["L","R"]:
        var out:=1. if side=="L" else -1.
        var at:=Vector3(HANG.x*out,HANG.y,HANG.z)
        var to:=Vector3(-.10*out,-.14,.96).normalized()
        var w:float=Keys.at(HOLD_OUT,s) if side=="R" else 0.
        if w>0.:
            at=at.lerp(Vector3(-.420,.485,.300),w)
            var v:=hung.basis.inverse()*(HER_EYE+Vector3(0.,1.2,0.)-hung*Vector3(at.x,at.y,-at.z))
            to=to.slerp(Vector3(v.x,v.y,-v.z).normalized(),w).normalized()
        C.arm(cast,side,at,to,Keys.at(GRASP,s) if side=="R" else .10)
