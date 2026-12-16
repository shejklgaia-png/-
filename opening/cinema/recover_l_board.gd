## Carry-only recovery: board and intact right arm have separate authored
## marks. The fixed prop coordinates and original post-load gauge are shared.
extends RefCounted

const S=preload("res://opening/cinema/score.gd")
const IN:=94.264
const MATCH:=94.2744
const ASSEMBLED:=94.278
const HANDOVER:=94.44
const DECK_GRIP:=Vector3(-.669,.485,1.025)
const UPRIGHT_GRIP:=Vector3(-.674,.768,.318)

# The chipped deck is dragged flat out of the pile; the upright skin
# starts leaning against the same junk, then rolls clear before insertion.
# [progress, rod-frame position in metres, rotation in degrees].
const BED:=[
    [0.,Vector3(.084,.133,-.552),Vector3(0.,-12.,0.)],
    [.135,Vector3(.084,.133,-.552),Vector3(0.,-12.,0.)],
    [.190,Vector3(.044,.128,-.496),Vector3(-4.,-9.,0.)],
    [.340,Vector3(.013,.082,-.113),Vector3(-2.,-2.,0.)],
    [.410,Vector3.ZERO,Vector3.ZERO],
]
const BACK:=[
    [0.,Vector3(.106,.215,-.468),Vector3(38.,-11.,-4.)],
    [.649,Vector3(.106,.215,-.468),Vector3(38.,-11.,-4.)],
    [.717,Vector3(.078,.221,-.416),Vector3(29.,-8.,-3.)],
    [.815,Vector3(.028,.156,-.208),Vector3(13.,-4.,-2.)],
    [.907,Vector3(0.,.115,0.),Vector3.ZERO],
    [1.,Vector3.ZERO,Vector3.ZERO],
]
const BODY:=[
    [0.,Vector3(.260,0.,.836)],
    [.125,Vector3(.300,0.,.790)],
    [.265,Vector3(.268,0.,.935)],
    [.405,Vector3(.350,0.,1.121)],
    [.560,Vector3(.343,0.,.835)],
    [.676,Vector3(.373,0.,.729)],
    [.867,Vector3(.335,0.,.652)],
    [1.,Vector3(.306,0.,.690)],
]
const SUB_L:=[Vector3(.285,0.,.604),Vector3(.341,0.,.713),Vector3(.258,0.,.515)]
const SUB_R:=[Vector3(.118,0.,1.139),Vector3(.097,0.,1.359),Vector3(.058,0.,1.023)]

static func phase(t:float)->float:
    return clampf(inverse_lerp(IN,ASSEMBLED,t),0.,1.)

static func panel(track:Array,u:float)->Transform3D:
    for i in range(1,track.size()):
        if u>float(track[i][0]):continue
        var a:Array=track[i-1]
        var b:Array=track[i]
        var f:=S.edge(u,float(a[0]),float(b[0]))
        var r:Vector3=(a[2] as Vector3).lerp(b[2],f)*PI/180.
        return Transform3D(Basis.from_euler(r),(a[1] as Vector3).lerp(b[1],f))
    return Transform3D.IDENTITY

static func body(u:float)->Vector3:
    for i in range(1,BODY.size()):
        if u>float(BODY[i][0]):continue
        return (BODY[i-1][1] as Vector3).lerp(BODY[i][1],S.edge(u,float(BODY[i-1][0]),float(BODY[i][0])))
    return BODY.back()[1]

static func step(a:Vector3,b:Vector3,u:float,start:float,land:float,height:float)->Vector3:
    var f:=S.edge(u,start,land)
    return a.lerp(b,f)+Vector3.UP*(sin(PI*f)*height)

static func foot(u:float,side:String)->Vector3:
    if side=="L":
        if u<.41:return step(SUB_L[0],SUB_L[1],u,.260,.407,.050)
        return step(SUB_L[1],SUB_L[2],u,.570,.709,.068)
    if u<.41:return step(SUB_R[0],SUB_R[1],u,.095,.251,.069)
    return step(SUB_R[1],SUB_R[2],u,.436,.562,.057)
