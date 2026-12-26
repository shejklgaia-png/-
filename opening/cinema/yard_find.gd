## 01A-02A. Sera comes in off the yard on a bad leg, goes down on one knee at
## the box and wipes the plate that lies on it. The ground shakes and the wet
## plate slides away from under her hand. She gets up and listens. Times are
## seconds of the film. World coordinates, metres.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Box=preload("res://opening/cinema/yard_box.gd")
const JOLT:=Box.JOLT
const JOLT3:=Box.JOLT3
const LAST:=12.60                      # yard_hide.gd goes on from this pose

static func owns(t:float)->bool:
    return clock(t)<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)

# --- the way in ------------------------------------------------------------------
# The left leg is the torn one: she is off it again in half the time she gives
# the right, and comes down past it harder.
const LEFT:=Vector3(-.473,0.,2.347)
const RIGHT:=Vector3(.158,0.,3.215)
const KNEEL_YAW:=-2.
const HIPS:=[[-.50,Vector3(0.,.848,6.15)],[.24,Vector3(0.,.838,5.79)],[.74,Vector3(0.,.850,5.43)],[1.48,Vector3(0.,.838,5.07)],
    [1.98,Vector3(0.,.850,4.71)],[2.72,Vector3(0.,.838,4.35)],[3.22,Vector3(0.,.850,3.99)],[3.96,Vector3(-.005,.838,3.63)],
    [4.46,Vector3(-.02,.846,3.27)],[5.20,Vector3(-.092,.776,2.842)],[5.46,Vector3(-.112,.738,2.862)],[5.84,Vector3(-.112,.630,2.900)],
    [6.15,Vector3(-.100,.530,2.930)],[6.42,Vector3(-.090,.462,2.940),"hit"],[6.58,Vector3(-.090,.476,2.935)],[6.85,Vector3(-.090,.470,2.935)],
    [8.31,Vector3(-.090,.470,2.935)],[8.42,Vector3(-.102,.480,2.948)],[8.55,Vector3(-.078,.466,2.932)],[8.92,Vector3(-.074,.468,2.932)],
    [9.34,Vector3(-.080,.474,2.932)],[10.10,Vector3(-.082,.473,2.933)],[10.62,Vector3(-.082,.472,2.938)],[10.86,Vector3(-.100,.480,2.940)],
    [11.10,Vector3(-.130,.532,2.910)],[11.24,Vector3(-.158,.612,2.885)],[11.40,Vector3(-.188,.696,2.830)],[11.72,Vector3(-.200,.800,2.745)],[12.04,Vector3(-.190,.858,2.755)],
    [12.12,Vector3(-.190,.858,2.755)],[12.22,Vector3(-.182,.826,2.800)],[12.42,Vector3(-.142,.836,2.940)],[12.54,Vector3(-.120,.846,2.985)],[LAST,Vector3(-.120,.846,2.985)]]
const FACING:=[[4.80,0.],[6.30,KNEEL_YAW]]

static var _steps:Footwork
static func steps()->Footwork:
    if _steps==null:
        _steps=Footwork.new(HIPS,FACING,[[0.,0.]],[
            ["R",-1.40,-.32,{"at":Vector3(.172,0.,6.36),"yaw":-3.}],["L",-.96,-.36,{"at":Vector3(-.172,0.,6.30),"yaw":3.}],
            ["R",-.30,.40,{"at":Vector3(.172,0.,6.00),"yaw":-3.}],["L",.24,.88,{"at":Vector3(-.175,0.,5.58),"yaw":3.,"lift":.036,"peel":24.}],
            ["R",.74,1.64,{"at":Vector3(.170,0.,5.28),"yaw":-3.}],["L",1.48,2.12,{"at":Vector3(-.175,0.,4.86),"yaw":3.,"lift":.036,"peel":24.}],
            ["R",1.98,2.88,{"at":Vector3(.170,0.,4.56),"yaw":-3.}],["L",2.72,3.36,{"at":Vector3(-.175,0.,4.14),"yaw":3.,"lift":.036,"peel":24.}],
            ["R",3.22,4.12,{"at":Vector3(.170,0.,3.84),"yaw":-3.}],["L",3.96,4.60,{"at":Vector3(-.185,0.,3.42),"yaw":3.,"lift":.036,"peel":24.}],
            ["R",4.46,99.,{"at":RIGHT,"yaw":-3.}],["L",5.20,12.16,{"at":LEFT,"yaw":12.,"peel":-7.}],["L",12.46,99.,{"at":LEFT_STAND,"yaw":3.,"strike":-8.}]],.172)
        _steps.apart=.35
        _steps.sway=1.1
    return _steps

# Right boot: back on to its toe, knee to the ground, and up again beside the
# other one.
const TOE_AT:=Vector3(.030,0.,4.090)
const RIGHT_STAND:=Vector3(.065,0.,3.105)
const LEFT_STAND:=Vector3(-.300,0.,2.955)     # half a step back when it shakes again
const RIGHT_BOOT:=[[5.24,RIGHT,Vector3(-3.,0.,0.)],[5.36,Vector3(.150,.030,3.400),Vector3(-3.,4.,0.)],[5.52,Vector3(.112,.058,3.680),Vector3(-3.,34.,0.)],[5.69,Vector3(.066,.056,3.950),Vector3(-3.,64.,0.)],
    [5.86,TOE_AT,Vector3(KNEEL_YAW,82.,0.),"hit"],[6.42,TOE_AT+Vector3(0.,.017,0.),Vector3(KNEEL_YAW,108.,0.)],[11.04,TOE_AT+Vector3(0.,.017,0.),Vector3(KNEEL_YAW,108.,0.)],
    [11.24,TOE_AT,Vector3(KNEEL_YAW,86.,0.)],[11.46,Vector3(.060,.060,3.700),Vector3(-3.,58.,0.)],[11.64,Vector3(.075,.045,3.320),Vector3(-5.,14.,0.)],
    [11.80,RIGHT_STAND,Vector3(-7.,-9.,0.),"hit"],[11.90,RIGHT_STAND,Vector3(-7.,0.,0.)]]

static func feet(s:float)->Array:
    var walk:=steps()
    var down:=s>=5.24
    return [walk.boot(s,"L"),Stage.boot(RIGHT_BOOT,s) if down else walk.boot(s,"R"),"R" if down and s<11.64 else ""]

# --- her hand --------------------------------------------------------------------
# On the plate: where the middle of the palm lies, seen from the plate's middle.
const FACE:=.047
const RUB:=[[6.52,Vector3(-.030,0.,.050)],[6.92,Vector3(.045,0.,.020)],[7.34,Vector3(-.050,0.,.045)],[7.80,Vector3(.040,0.,.010)],
    [8.16,Vector3(-.015,0.,.040)],[JOLT,Vector3(-.015,0.,.040)],[8.46,Vector3(-.035,0.,.050)],[JOLT3,Vector3(-.050,0.,.050)]]
const OFF:=[[5.90,.30],[6.22,.13],[6.52,0.,"hit"],[JOLT,0.],[8.40,.055],[8.53,0.,"hit"],[JOLT3,0.]]

static func _hand(cast,s:float)->void:
    if s<5.70 or s>=11.05:
        _own(cast,s)
        Stage.fingers(cast,0.)
        return
    _own(cast,s)
    var rest:=Stage.arm(cast)
    var open:=smoothstep(5.75,6.15,s)*(1.-smoothstep(10.55,11.0,s))
    if s<8.86:
        var there:=Box.plate(minf(s,JOLT3))
        var rub:Vector3=Keys.at(RUB,s)
        Stage.palm(cast,there*Vector3(rub.x,FACE,rub.z),there.basis.y,Vector3(.10,0.,-1.),Keys.at(OFF,s))
        Stage.ease_arm(cast,rest,smoothstep(5.80,6.36,s))
    else:
        # It runs out from under the palm: the hand drops on the lid, goes after
        # it, and stays out there.
        var from:=Box.plate(JOLT3)*Vector3(-.045,FACE,.050)
        var at:Vector3=Keys.at([[8.86,from],[9.02,from+Vector3(.025,0.,-.004)],[9.09,Vector3(.450,Box.LID+.006,2.440),"hit"],[9.16,Vector3(.475,Box.LID+.012,2.435)],
            [9.38,Vector3(.735,.455,2.390)],[9.75,Vector3(.725,.440,2.400)],[10.40,Vector3(.700,.452,2.410)]],s)
        var way:Vector3=Keys.at([[8.86,Vector3(.10,0.,-1.)],[9.16,Vector3(.16,0.,-1.)],[9.38,Vector3(.66,-.06,-.75)],[10.40,Vector3(.60,-.10,-.80)]],s)
        Stage.palm(cast,at,Vector3.UP,way,0.)
        Stage.ease_arm(cast,rest,1.-smoothstep(10.50,11.05,s))
    Stage.fingers(cast,open)

## The arm when it has nothing to do.
static func _own(cast,s:float)->void:
    var way:=steps()
    var free:=way.pump(s)*Vector3(.75,1.,1.)+Vector3(0.,2.5,0.)
    free=free.lerp(Vector3(26.,22.,52.),smoothstep(5.05,5.70,s))
    if s>10.2:free=Keys.at([[10.2,Vector3(48.,20.,52.)],[11.05,Vector3(30.,22.,60.)],[11.42,Vector3(26.,26.,62.)],[11.85,Vector3(8.,23.,34.)],
        [12.12,Vector3(6.,22.,28.)],[12.22,Vector3(14.,29.,58.)],[LAST,Vector3(10.,25.,46.)]],s)
    Stage.loose(cast,free.x,free.y,free.z)

# --- her body --------------------------------------------------------------------
const SEAT:=[[4.70,Vector3.ZERO],[5.40,Vector3(6.,0.,2.)],[5.84,Vector3(2.,0.,8.)],[6.15,Vector3(-6.,0.,13.)],[6.42,Vector3(-11.,0.,16.)],[JOLT,Vector3(-11.,0.,16.)],
    [8.95,Vector3(-11.,-2.,16.)],[9.36,Vector3(-11.,-3.,16.)],[10.40,Vector3(-11.,-3.,16.)],[10.86,Vector3(-10.,-2.,16.)],[11.10,Vector3(-6.,0.,12.)],[11.24,Vector3(0.,0.,8.)],
    [11.42,Vector3(7.,0.,3.)],[11.80,Vector3(7.,0.,0.)],[12.08,Vector3(2.,0.,0.)],[12.22,Vector3(6.,0.,0.)],[LAST,Vector3(3.,0.,0.)]]
const CHEST:=[[4.70,Vector3.ZERO],[5.30,Vector3(15.,-6.3,1.)],[5.84,Vector3(31.,-12.5,0.)],[6.30,Vector3(42.,-20.,3.)],[6.52,Vector3(44.,-22.,5.)],
    [6.92,Vector3(45.,-27.,6.)],[7.34,Vector3(43.,-18.,2.)],[7.80,Vector3(45.,-26.,6.)],[8.16,Vector3(43.,-21.,3.)],[JOLT,Vector3(43.,-21.,3.)],
    [8.41,Vector3(36.,-18.,0.)],[8.54,Vector3(45.,-25.,6.)],[JOLT3,Vector3(45.,-25.,6.)],[8.96,Vector3(45.,-27.,8.)],[9.08,Vector3(45.,-29.,9.)],[9.36,Vector3(43.,-46.,15.)],
    [9.80,Vector3(42.,-45.,14.)],[10.40,Vector3(40.,-42.,12.)],[10.62,Vector3(36.,-39.,8.)],[10.86,Vector3(20.,-32.,1.)],[11.10,Vector3(34.,-20.5,-3.)],
    [11.42,Vector3(35.,-18.5,-4.)],[11.80,Vector3(17.,-23.5,0.)],[12.08,Vector3(6.,-27.5,0.)],[12.22,Vector3(14.,-25.5,0.)],[LAST,Vector3(8.,-26.5,0.)]]

static func pose(cast,t:float)->void:
    var s:=clock(t)
    var walk:=steps()
    var yaw:=walk.yaw_at(s)
    var going:=1.-smoothstep(4.75,5.45,s)
    var b:=walk.beat(s)
    var bad:=smoothstep(.1,.95,-float(b.over))*going
    var sway:=walk.carriage(s,1.)
    var seat:Vector3=Keys.at(SEAT,s)+(sway[0] as Vector3)*going+Vector3(2.,0.,-1.5)*bad
    var chest:Vector3=Keys.at(CHEST,s)+(sway[2] as Vector3+Vector3(7.,0.,0.))*going+Vector3(5.,0.,-5.5)*bad
    chest+=Vector3(1.0,0.,0.)*sin(TAU*s/3.1)
    var hips:=walk.hips(s)
    hips.y-=.010*bad
    Stage.sit(cast,hips,yaw,seat,chest)
    var on:=feet(s)
    Stage.legs(cast,on[0],on[1],on[2])
    _hand(cast,s)
    Stage.head(cast,yaw,_look(cast,yaw,s))

const NOISE:=Vector3(9.,2.4,-7.)       # where it comes from
static func _look(cast,yaw:float,s:float)->Vector3:
    var on:=Box.plate(s).origin
    var from:=Stage.bone(cast,&"Head").global_position
    var ahead:=from+Vector3(.10,-.95,-1.9)
    var look:=Stage.gaze(cast,yaw,[[2.90,ahead],[3.55,Vector3(.30,.55,2.2)],[6.0,on],[10.36,on],[10.54,on],[10.86,Vector3(5.2,1.6,-4.4)],
        [11.30,Vector3(6.0,1.9,-6.)],[11.80,NOISE]],s)
    look.x+=3.2*sin(TAU*s/1.24)*(1.-smoothstep(4.2,4.9,s))
    look.x+=5.*Keys.settle(s,JOLT,1.,.24,.10)+7.*(smoothstep(12.12,12.21,s)-smoothstep(12.24,12.60,s))
    return look

## What the lens of 01C is set on. It comes up with her, but late and less, so
## that she is seen to rise.
static func lens(s:float)->Vector3:
    return Keys.at([[10.37,Vector3(.120,.955,2.830)],[10.70,Vector3(.115,.958,2.830)],[11.15,Vector3(.000,1.020,2.745)],
        [11.63,Vector3(-.070,1.205,2.610)],[11.90,Vector3(-.080,1.270,2.610)]],s)
