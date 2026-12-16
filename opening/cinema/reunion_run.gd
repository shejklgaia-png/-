## R315, 13R. A single authored plate after an editorial ellipsis.
## No nav, distance-to-battle-origin or per-frame footstep generation.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const CUT:=S.REUNION_RUN_AT
const LOOK:=S.REUNION_LOOK_AT
const JOIN:=93.92+.078
const SERVICE_SHIFT:=.162
const SERVICE_ROOT:=Vector3(.475-SERVICE_SHIFT,0.,1.3)
const SERVICE_YAW:=deg_to_rad(-102.)
# D02's boot shells are wider than the pivots. Keep the final stance
# open until each foot actually lifts for the servicing move.
const LEFT_SERVICE_CLEARANCE:=Vector3(-.115,0.,-.105)
const RIGHT_SERVICE_CLEARANCE:=Vector3(0.,0.,.070)
const PLAYED_SECONDS:=2.28
# The shots and Foley use authored seconds. The slowing last two plants
# take longer; the weight stops here instead of performing a walk cycle.
const FOOTFALLS:=[
    [92.630,1.025,-20.4,"run"],
    [92.805,.951,-19.1,"run"],
    [92.980,1.017,-16.8,"run"],
    [93.155,.953,-14.5,"run"],
    [93.330,1.008,-13.7,"run"],
    [93.501,.958,-12.6,"walk"],
    [93.670,1.012,-16.9,"walk"],
]
# phase, planted ankle x/z, facing degrees, toe-off time, next-arc clearance.
# Contact times are taken from FOOTFALLS so cut edits cannot de-sync sound.
const RIGHT:=[
    [-1,Vector3(-3.87,0.,.620),-101.,92.585,.245],
    [1,Vector3(-2.145,0.,.88),-105.,92.932,.278],
    [3,Vector3(-.630,0.,1.176),-102.,93.281,.207],
    [5,Vector3(.261-SERVICE_SHIFT,0.,1.347)+RIGHT_SERVICE_CLEARANCE,-97.,100.,.0],
]
const LEFT:=[
    [-1,Vector3(-4.08,0.,.25),-104.,92.480,.280],
    [0,Vector3(-2.960,0.,.335),-109.,92.758,.284],
    [2,Vector3(-1.389,0.,.58),-105.,93.108,.234],
    [4,Vector3(.015,0.,.921),-106.,93.491,.092],
    [6,Vector3(.55-SERVICE_SHIFT,0.,1.09)+LEFT_SERVICE_CLEARANCE,-114.,100.,.0],
]
# Hermite format: authored source time, position, authored m/s.
# Closing speed is carried through the cut; the last mark has zero slope.
const TRAVEL:=[
    [92.55,Vector3(-3.61,0.,.412),Vector3(4.58,0.,.72)],
    [92.80,Vector3(-2.453,0.,.596),Vector3(4.64,0.,.775)],
    [93.06,Vector3(-1.291,0.,.809),Vector3(4.23,0.,.88)],
    [93.32,Vector3(-.324,0.,1.058),Vector3(2.985,0.,.925)],
    [93.49,Vector3(.107,0.,1.216),Vector3(1.80,0.,.62)],
    [93.710,SERVICE_ROOT,Vector3.ZERO],
]
static func body(t:float)->Vector3:
    if t<=CUT:return TRAVEL[0][1]
    for i:int in range(1,TRAVEL.size()):
        var a:Array=TRAVEL[i-1]
        var b:Array=TRAVEL[i]
        if t>b[0]:continue
        var length:float=b[0]-a[0]
        var u:float=(t-a[0])/length
        var p:Vector3=a[1]
        var v:=u*u
        var w:=v*u
        return (2.*w-3.*v+1.)*p+(w-2.*v+u)*length*a[2]+(-2.*w+3.*v)*b[1]+(w-v)*length*b[2]
    return SERVICE_ROOT

static func contact(row:Array)->float:
    var key:int=row[0]
    if key>=0:return FOOTFALLS[key][0]
    return CUT-.27

static func pin_at(row:Array)->Transform3D:
    return Transform3D(Basis(Vector3.UP,deg_to_rad(row[2])),row[1])

static func pin(t:float,left:bool)->Transform3D:
    var keys:=LEFT if left else RIGHT
    var active:Array=keys[0]
    for i:int in range(1,keys.size()):
        var next:Array=keys[i]
        var strike:=contact(next)
        if t>=strike:
            active=next
            continue
        var first:=pin_at(active)
        if t<=float(active[3]):return first
        var u:=clampf(inverse_lerp(active[3],strike,t),0.,1.)
        var blended:=first.interpolate_with(pin_at(next),smoothstep(0.,1.,u))
        # Pitch is left to the ankle solver. The arc unweights the heel
        # before it advances and closes at one immutable landing marker.
        blended.origin.y=float(active[4])*pow(sin(PI*u),1.17)
        return blended
    return pin_at(active)

static func gait(t:float)->float:
    return 1.-S.edge(t,93.265,93.67)

static func yaw(t:float)->float:
    return lerpf(-1.751,SERVICE_YAW,S.edge(t,93.29,93.71))

static func swing(t:float)->float:
    return cos((t-92.630)*PI/.175)
