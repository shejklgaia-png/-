## 10C-13Off, Crate alone. He hangs in the machine's hand with both claws held
## out to her, drops when she cuts him loose and comes down one tread first. He
## turns to her, once; the visor sputters, the power goes before he has her
## face, and he stays the way he went out until she comes back from the fight. Times are seconds of the film.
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
## first, then the left.
const TILT:=[[LAND,Vector3(-4.,.034,0.)],[143.560,Vector3(.6,.004,0.),"hit"],[143.640,Vector3(.9,.012,0.)],[143.730,Vector3(0.,0.,0.),"hit"]]
static func _stands(s:float)->Transform3D:
    var rock:Vector3=Keys.at(TILT,s)
    return Transform3D(Basis(Vector3.UP,deg_to_rad(YAW))*Basis(Vector3.BACK,deg_to_rad(rock.x)),Vector3(1.5,rock.y,1.65))

# --- hull: lean, and Vector3(sink, push, 0) -----------------------------------------
const LEAN:=[[142.80,Vector3(0.,0.,0.)],[143.10,Vector3(-3.,0.,0.)],[LAND,Vector3(-2.,0.,0.)],[143.60,Vector3(6.5,0.,-0.6),"hit"],[143.90,Vector3(0.6,0.,0.)],[144.34,Vector3(0.4,0.,0.)],
    [145.10,Vector3(-1.8,-5.6,-0.4)],[147.36,Vector3(-1.8,-5.6,-0.4)],[148.26,Vector3(0.,0.,0.)]]
const BODY:=[[143.523,Vector3(0.,0.,0.)],[143.585,Vector3(0.03,0.01,0.),"hit"],[143.88,Vector3(0.003,0.,0.)],[145.10,Vector3(0.,0.,0.)],[147.36,Vector3(0.,0.,0.)],[148.10,Vector3(0.006,0.,0.)],
    [148.30,Vector3(0.,0.,0.)]]

# --- the eye --------------------------------------------------------------------------
# x bows, y turns to his left, z tips to his right. She is on his right, farther
# round than the neck still goes: he gets most of the way and stays there.
const NECK:=[[132.70,Vector3(-2.,-18.,0.)],[137.00,Vector3(0.,-12.,0.)],[140.60,Vector3(-2.,-12.,0.)],[141.45,Vector3(-12.,-28.,-2.)],[142.70,Vector3(-13.,-30.,-2.)],[142.90,Vector3(4.,-22.,0.)],
    [142.99,Vector3(10.,-14.,2.),"hit"],[143.14,Vector3(-9.,-10.,-2.)],[LAND,Vector3(-10.,-8.,1.)],[143.625,Vector3(27.,-12.,-4.),"hit"],[143.92,Vector3(9.,-10.,-2.)],
    [144.34,Vector3(9.,-10.,-2.)],[145.10,Vector3(-7.,-41.,-4.)],[146.30,Vector3(-7.,-41.,-4.)],[146.37,Vector3(1.,-37.,-6.),"hit"],[146.70,Vector3(-6.,-41.,-4.)],[147.36,Vector3(-6.,-41.,-4.)],
    [148.28,Vector3(35.,-14.,-13.),"hit"],[148.42,Vector3(33.,-14.,-13.)],[148.56,Vector3(34.,-14.,-13.)]]
const EARS:=[[132.70,Vector3(26.,28.,0.)],[141.45,Vector3(8.,14.,0.)],[142.70,Vector3(6.,12.,0.)],[142.99,Vector3(40.,42.,0.),"hit"],[143.16,Vector3(2.,4.,0.)],[LAND,Vector3(-4.,-2.,0.)],
    [143.62,Vector3(-26.,-22.,0.)],[143.90,Vector3(12.,13.,0.)],[144.34,Vector3(12.,14.,0.)],[145.00,Vector3(-8.,1.,0.)],[146.30,Vector3(-8.,1.,0.)],[146.37,Vector3(20.,22.,0.)],
    [146.75,Vector3(-2.,4.,0.)],[147.36,Vector3(0.,5.,0.)],[148.24,Vector3(22.,24.,0.)],[148.52,Vector3(14.,16.,0.)]]

# --- the claws ------------------------------------------------------------------------
const RIGHT_AT:=[[132.70,Vector3(0.465,0.435,0.302)],[142.70,Vector3(0.465,0.435,0.302)],[142.99,Vector3(0.462,0.468,0.284),"hit"],[143.16,Vector3(0.49,0.6,0.25)],[LAND,Vector3(0.505,0.655,0.22)],
    [143.612,Vector3(0.456,0.462,0.262),"hit"],[143.70,Vector3(0.458,0.478,0.256)],[143.80,Vector3(0.453,0.46,0.25)],[144.80,Vector3(0.452,0.46,0.248)],[145.72,Vector3(0.562,0.582,0.268)],
    [147.42,Vector3(0.562,0.582,0.268)],[148.10,Vector3(0.462,0.484,0.25),"hit"],[148.30,Vector3(0.452,0.46,0.248)]]
const RIGHT_WAY:=[[132.70,Vector3(-0.1,-0.1,0.99)],[142.70,Vector3(-0.1,-0.1,0.99)],[142.99,Vector3(-0.16,-0.2,0.97)],[143.16,Vector3(0.1,0.4,0.9)],[LAND,Vector3(0.14,0.56,0.82)],
    [143.612,Vector3(-0.04,-0.34,0.94),"hit"],[143.80,Vector3(-0.03,-0.4,0.92)],[144.80,Vector3(-0.03,-0.4,0.92)],[145.72,Vector3(0.82,0.14,0.55)],[147.42,Vector3(0.82,0.14,0.55)],
    [148.10,Vector3(0.02,-0.34,0.94),"hit"],[148.30,Vector3(-0.03,-0.4,0.92)]]
const RIGHT_OPEN:=[[132.70,.13],[142.70,.13],[142.90,.05],[143.14,.17],[LAND,.18],[143.62,.07],[143.80,.075],[144.80,.075],[145.72,.16],[147.42,.16],[148.10,.075]]
const LEFT_AT:=[[132.70,Vector3(-0.43,0.478,0.298)],[142.70,Vector3(-0.43,0.478,0.298)],[142.99,Vector3(-0.462,0.468,0.284),"hit"],[143.16,Vector3(-0.49,0.6,0.25)],[LAND,Vector3(-0.505,0.655,0.22)],
    [143.632,Vector3(-0.46,0.458,0.262),"hit"],[143.72,Vector3(-0.461,0.474,0.256)],[143.82,Vector3(-0.455,0.456,0.25)]]
const LEFT_WAY:=[[132.70,Vector3(0.1,0.05,0.99)],[142.70,Vector3(0.1,0.05,0.99)],[142.99,Vector3(0.16,-0.2,0.97)],[143.16,Vector3(-0.1,0.4,0.9)],[LAND,Vector3(-0.14,0.56,0.82)],
    [143.632,Vector3(0.04,-0.34,0.94),"hit"],[143.82,Vector3(0.05,-0.4,0.92)]]
const LEFT_OPEN:=[[132.70,.14],[142.70,.14],[142.90,.05],[143.14,.17],[LAND,.18],[143.64,.07],[143.82,.075]]

## slack: 0 he carries it, 1 it lies where it fell.
static func _claw(cast,side:String,at:Vector3,ahead:Vector3,gap:float,slack:float)->void:
    var out:=1. if side=="L" else -1.
    var over:=Vector3(-.14*out,.98,0.).lerp(Vector3(.12,.90,.43) if side=="L" else Vector3(-.24,.90,.36),slack)
    C.reach(cast,side,C.mount(cast.partner)*Transform3D(C.claw(Vector3(ahead.x,ahead.y,-ahead.z),Vector3(over.x,over.y,-over.z)),Vector3(at.x,at.y,-at.z)))
    C.pinch(cast,side,gap)
