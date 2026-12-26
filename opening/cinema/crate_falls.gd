## 10C-13Off, Crate alone. He hangs in the machine's hand with both claws held
## out to her, drops when she cuts him loose and comes down one tread first. He
## turns to her; the power goes before he has her face, and he stays the way he
## went out until she comes back from the fight. Times are seconds of the film.
## Points on him are right, up, ahead; "L" is the claw on his own right.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const Yard=preload("res://opening/cinema/haul_set.gd")
const HANGS:=71.374           # 10C
const LAST:=92.55             # 13R: haul_run.gd has him from here
const LAND:=143.523           # the first tread touches
const OUT:=148.62             # nothing on him moves any more
const YAW:=-167.395

static func owns(t:float)->bool:
    return t>=HANGS and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)

static func pose(cast,t:float)->void:
    var s:=clock(t)
    if s>=LAND:
        cast.partner.global_transform=_stands(s)
        # The links he lost stay where they lie in the yard.
        cast._shed_tread(C.skeleton(cast),S.remap(t))
    if s>=OUT:
        Yard.asleep(cast)
        return
    cast.partner.set_meta(&"staged_take",true)
    var body:Vector3=Keys.at(BODY,s)
    C.hull(cast,Keys.at(LEAN,s),body.x,body.y)
    var neck:Vector3=Keys.at(NECK,s)
    var rig:=C.skeleton(cast)
    C._bend(rig,"NeckYaw",Basis(Vector3.UP,deg_to_rad(neck.y))*Basis(Vector3.BACK,deg_to_rad(neck.z)))
    C._bend(rig,"NeckPitch",Basis(Vector3.RIGHT,deg_to_rad(neck.x)))
    var ear:Vector3=Keys.at(EARS,s)
    var drag:float=((Keys.at(NECK,s) as Vector3).x-(Keys.at(NECK,s-.10) as Vector3).x)*.35
    C.ears(cast,ear.x-drag,ear.y-drag)
    _claw(cast,"L",Keys.at(RIGHT_AT,s),Keys.at(RIGHT_WAY,s),Keys.at(RIGHT_OPEN,s),smoothstep(147.9,148.3,s))
    _claw(cast,"R",Keys.at(LEFT_AT,s),Keys.at(LEFT_WAY,s),Keys.at(LEFT_OPEN,s),smoothstep(147.9,148.3,s))

## Both treads flat on the slabs once he has come to rest on them: the right one
## first, then the left, then a short hop.
const TILT:=[[LAND,Vector3(-4.,.034,0.)],[143.560,Vector3(.6,.004,0.),"hit"],[143.622,Vector3(1.3,.020,0.)],[143.684,Vector3(-.5,.002,0.),"hit"],[143.730,Vector3(-.7,.005,0.)],[143.780,Vector3(0.,0.,0.),"hit"]]
static func _stands(s:float)->Transform3D:
    var rock:Vector3=Keys.at(TILT,s)
    return Transform3D(Basis(Vector3.UP,deg_to_rad(YAW))*Basis(Vector3.BACK,deg_to_rad(rock.x)),Vector3(1.5,rock.y,1.65))

# --- hull: lean, and Vector3(sink, push, 0) -----------------------------------------
const LEAN:=[[142.80,Vector3(0.,0.,0.)],[143.10,Vector3(-3.,0.,0.)],[LAND,Vector3(-2.,0.,0.)],[143.600,Vector3(6.5,0.,-.8),"hit"],[143.725,Vector3(-2.4,0.,.6)],[143.86,Vector3(1.6,0.,0.)],[144.02,Vector3(.4,0.,0.)],
    [144.24,Vector3(.4,0.,0.)],[144.58,Vector3(0.,-4.,-.3)],[145.35,Vector3(-1.2,-5.4,-.5)],[145.88,Vector3(-2.2,-6.,-.4)],[145.95,Vector3(.6,-5.4,-.6)],[146.14,Vector3(-2.4,-6.2,-.3)],[146.30,Vector3(-2.6,-6.2,-.3)],
    [146.37,Vector3(2.2,-4.2,.7),"hit"],[146.49,Vector3(-.8,-5.4,-.2)],[146.58,Vector3(-1.,-5.6,-.2)],[146.65,Vector3(2.8,-3.6,.9),"hit"],[146.82,Vector3(1.2,-4.4,.2)],[147.18,Vector3(-1.8,-6.6,-.4)],[147.42,Vector3(-2.,-6.8,-.4)],
    [147.58,Vector3(1.2,-5.,0.)],[147.74,Vector3(1.4,-4.8,0.)],[147.92,Vector3(2.4,-2.8,0.)],[148.04,Vector3(2.4,-2.6,0.)],[148.30,Vector3(0.,0.,0.)]]
const BODY:=[[LAND,Vector3.ZERO],[143.585,Vector3(.030,.010,0.),"hit"],[143.665,Vector3(-.006,-.006,0.)],[143.735,Vector3(.016,.002,0.),"hit"],[143.86,Vector3(.002,0.,0.)],[143.96,Vector3(.004,0.,0.)],[145.88,Vector3(0.,0.,0.)],[145.95,Vector3(.006,0.,0.)],[146.14,Vector3(0.,0.,0.)],
    [146.30,Vector3(0.,0.,0.)],[146.37,Vector3(.010,0.,0.),"hit"],[146.50,Vector3(.002,0.,0.)],[146.58,Vector3(.002,0.,0.)],[146.65,Vector3(.012,0.,0.),"hit"],[146.85,Vector3(.004,0.,0.)],[147.42,Vector3(.002,0.,0.)],[148.04,Vector3(.008,0.,0.)],[148.30,Vector3.ZERO]]

# --- the eye --------------------------------------------------------------------------
# x bows, y turns to his left, z tips to his right. She is on his right, farther
# round than the neck still goes: every try gets a little nearer and is thrown back.
const NECK:=[[132.70,Vector3(-2.,-18.,0.)],[137.0,Vector3(0.,-12.,0.)],[140.60,Vector3(-2.,-12.,0.)],[141.45,Vector3(-12.,-28.,-2.)],[142.70,Vector3(-13.,-30.,-2.)],[142.90,Vector3(4.,-22.,0.)],[142.99,Vector3(10.,-14.,3.),"hit"],[143.10,Vector3(-9.,-10.,-3.)],
    [LAND,Vector3(-10.,-8.,2.)],[143.625,Vector3(31.,-12.,-7.),"hit"],[143.785,Vector3(-3.,-9.,3.)],[143.94,Vector3(15.,-10.,-3.)],[144.10,Vector3(10.,-10.,-2.)],[144.26,Vector3(10.,-10.,-2.)],[144.44,Vector3(2.,-22.,-2.)],[144.62,Vector3(-3.,-32.,-3.)],
    [145.02,Vector3(-8.,-38.,-4.)],[145.40,Vector3(-8.,-38.,-4.)],[145.62,Vector3(-3.,-36.,-4.)],[145.88,Vector3(-7.,-41.,-4.)],[145.95,Vector3(6.,-36.,-7.),"hit"],[146.15,Vector3(-7.,-41.,-4.)],[146.30,Vector3(-8.,-41.,-4.)],
    [146.365,Vector3(11.,-29.,-12.),"hit"],[146.48,Vector3(-1.,-37.,-4.)],[146.58,Vector3(-2.,-38.,-4.)],[146.645,Vector3(15.,-25.,-13.),"hit"],[146.80,Vector3(11.,-28.,-10.)],[147.18,Vector3(-5.,-44.,-5.)],[147.42,Vector3(-6.,-45.,-5.)],
    [147.57,Vector3(8.,-37.,-8.)],[147.74,Vector3(9.,-36.,-8.)],[147.92,Vector3(21.,-26.,-11.)],[148.04,Vector3(22.,-25.,-11.)],[148.28,Vector3(36.,-15.,-14.),"hit"],[148.41,Vector3(32.5,-14.,-13.)],[148.54,Vector3(34.,-14.,-13.)]]
const EARS:=[[132.70,Vector3(26.,28.,0.)],[141.45,Vector3(8.,14.,0.)],[142.70,Vector3(6.,12.,0.)],[142.99,Vector3(46.,48.,0.),"hit"],[143.12,Vector3(4.,6.,0.)],[LAND,Vector3(-4.,-2.,0.)],[143.62,Vector3(-38.,-34.,0.)],[143.76,Vector3(24.,22.,0.)],[143.90,Vector3(-4.,-2.,0.)],[144.05,Vector3(12.,13.,0.)],[144.28,Vector3(12.,14.,0.)],
    [144.42,Vector3(-12.,6.,0.)],[144.70,Vector3(-6.,4.,0.)],[145.40,Vector3(-8.,-2.,0.)],[145.88,Vector3(-6.,-2.,0.)],[145.95,Vector3(18.,16.,0.)],[146.14,Vector3(-8.,-3.,0.)],[146.30,Vector3(-8.,-3.,0.)],[146.36,Vector3(44.,42.,0.)],[146.49,Vector3(12.,15.,0.)],[146.58,Vector3(10.,12.,0.)],
    [146.64,Vector3(48.,46.,0.)],[146.84,Vector3(30.,32.,0.)],[147.18,Vector3(0.,4.,0.)],[147.42,Vector3(2.,6.,0.)],[147.62,Vector3(14.,16.,0.)],[147.80,Vector3(14.,16.,0.)],[148.02,Vector3(20.,22.,0.)],[148.30,Vector3(26.,28.,0.)],[148.52,Vector3(14.,16.,0.)]]

# --- the claws ------------------------------------------------------------------------
const RIGHT_AT:=[[132.70,Vector3(.465,.435,.302)],[142.70,Vector3(.465,.435,.302)],[142.99,Vector3(.462,.468,.284),"hit"],[143.14,Vector3(.490,.600,.250)],[LAND,Vector3(.505,.655,.220)],[143.612,Vector3(.456,.462,.262),"hit"],[143.690,Vector3(.464,.500,.256)],[143.770,Vector3(.453,.460,.250),"hit"],[144.30,Vector3(.452,.460,.248)],
    [144.60,Vector3(.468,.492,.264)],[145.35,Vector3(.478,.502,.264)],[145.88,Vector3(.542,.566,.276)],[145.95,Vector3(.536,.542,.276)],[146.16,Vector3(.562,.582,.268)],[146.30,Vector3(.566,.588,.266)],[146.37,Vector3(.530,.520,.268),"hit"],[146.50,Vector3(.546,.552,.268)],[146.58,Vector3(.546,.552,.268)],
    [146.66,Vector3(.512,.500,.268),"hit"],[146.84,Vector3(.516,.510,.268)],[147.20,Vector3(.560,.578,.272)],[147.42,Vector3(.566,.584,.270)],[147.58,Vector3(.540,.536,.274)],[147.74,Vector3(.536,.528,.272)],[147.90,Vector3(.492,.498,.262)],[148.06,Vector3(.462,.484,.250),"hit"],[148.16,Vector3(.454,.470,.248)],[148.30,Vector3(.452,.460,.248)]]
const RIGHT_WAY:=[[132.70,Vector3(-.10,-.10,.99)],[142.70,Vector3(-.10,-.10,.99)],[142.99,Vector3(-.16,-.20,.97)],[143.14,Vector3(.10,.40,.90)],[LAND,Vector3(.14,.56,.82)],[143.612,Vector3(-.04,-.34,.94),"hit"],[143.690,Vector3(-.04,-.12,.99)],[143.770,Vector3(-.03,-.42,.91),"hit"],[144.30,Vector3(-.03,-.40,.92)],
    [144.60,Vector3(.04,-.18,.98)],[145.35,Vector3(.16,-.10,.98)],[145.88,Vector3(.70,.06,.70)],[145.95,Vector3(.66,-.08,.74)],[146.16,Vector3(.82,.14,.55)],[146.30,Vector3(.84,.16,.52)],[146.37,Vector3(.64,-.24,.73),"hit"],[146.50,Vector3(.74,.02,.66)],[146.58,Vector3(.74,.02,.66)],
    [146.66,Vector3(.52,-.32,.79),"hit"],[146.84,Vector3(.54,-.24,.80)],[147.20,Vector3(.82,.12,.56)],[147.42,Vector3(.84,.14,.53)],[147.58,Vector3(.68,-.12,.72)],[147.74,Vector3(.64,-.16,.74)],[147.90,Vector3(.24,-.26,.93)],[148.06,Vector3(.02,-.34,.94),"hit"],[148.30,Vector3(-.03,-.40,.92)]]
const RIGHT_OPEN:=[[132.70,.13],[142.70,.13],[142.90,.05],[143.14,.17],[LAND,.18],[143.62,.07],[143.80,.075],[144.30,.075],[144.70,.09],[145.35,.10],[145.88,.16],[146.30,.17],[146.36,.04],[146.50,.11],[146.58,.11],[146.64,.04],[146.86,.06],[147.20,.15],[147.42,.15],[147.62,.10],[148.06,.075]]
const LEFT_AT:=[[132.70,Vector3(-.430,.478,.298)],[142.70,Vector3(-.430,.478,.298)],[142.99,Vector3(-.462,.468,.284),"hit"],[143.14,Vector3(-.490,.600,.250)],[LAND,Vector3(-.505,.655,.220)],[143.632,Vector3(-.460,.458,.262),"hit"],[143.712,Vector3(-.466,.492,.256)],[143.792,Vector3(-.456,.456,.252),"hit"],[144.30,Vector3(-.455,.456,.250)],
    [145.60,Vector3(-.455,.456,.250)],[145.90,Vector3(-.458,.474,.260)],[146.30,Vector3(-.458,.476,.260)],[146.37,Vector3(-.466,.512,.250)],[146.47,Vector3(-.456,.457,.252),"hit"],[146.59,Vector3(-.456,.457,.252)],[146.66,Vector3(-.464,.498,.250)],[146.76,Vector3(-.455,.456,.250),"hit"],[148.30,Vector3(-.455,.456,.250)]]
const LEFT_WAY:=[[132.70,Vector3(.10,.05,.99)],[142.70,Vector3(.10,.05,.99)],[142.99,Vector3(.16,-.20,.97)],[143.14,Vector3(-.10,.40,.90)],[LAND,Vector3(-.14,.56,.82)],[143.632,Vector3(.04,-.34,.94),"hit"],[143.712,Vector3(.04,-.12,.99)],[143.792,Vector3(.05,-.42,.91),"hit"],[144.30,Vector3(.05,-.40,.92)],
    [145.60,Vector3(.05,-.40,.92)],[145.90,Vector3(.08,-.24,.97)],[146.30,Vector3(.08,-.22,.97)],[146.37,Vector3(-.02,.02,1.)],[146.47,Vector3(.05,-.42,.91),"hit"],[146.59,Vector3(.05,-.42,.91)],[146.66,Vector3(-.02,-.08,1.)],[146.76,Vector3(.05,-.40,.92),"hit"],[148.30,Vector3(.05,-.40,.92)]]
const LEFT_OPEN:=[[132.70,.14],[142.70,.14],[142.90,.05],[143.14,.17],[LAND,.18],[143.64,.07],[143.82,.075],[145.60,.075],[145.90,.09],[146.30,.09],[146.36,.16],[146.47,.06],[146.59,.06],[146.65,.14],[146.76,.07],[147.2,.075]]

## slack: 0 he carries it, 1 it lies where it fell.
static func _claw(cast,side:String,at:Vector3,ahead:Vector3,gap:float,slack:float)->void:
    var out:=1. if side=="L" else -1.
    var over:=Vector3(-.14*out,.98,0.).lerp(Vector3(.12,.90,.43) if side=="L" else Vector3(-.24,.90,.36),slack)
    C.reach(cast,side,C.mount(cast.partner)*Transform3D(C.claw(Vector3(ahead.x,ahead.y,-ahead.z),Vector3(over.x,over.y,-over.z)),Vector3(at.x,at.y,-at.z)))
    C.pinch(cast,side,gap)
