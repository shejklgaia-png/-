## 13A-13Off, after the battle. She holds her ground, out of breath, and the
## girder is getting too heavy for the one arm. The machine turns away; she
## comes up out of the crouch and its point goes down to the slabs. When the
## yard is quiet she remembers who is behind her, lets the iron drop and is on
## her way to him. Times are seconds of the film. World coordinates, metres:
## she stands on the mark, he lies dark behind her on her right.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Beside=preload("res://opening/cinema/beside_him.gd")
const CUT:=S.END              # 13A
const LAST:=92.55             # 13R: haul_run.gd has her from here
const LETS_GO:=166.04
const FALL:=.29              # until the heavy end is on the slabs

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)

# --- where she stands --------------------------------------------------------------
const HIPS:=[[159.06,Vector3(0.,.730,0.)],[160.02,Vector3(0.,.728,0.)],[160.38,Vector3(.004,.714,-.004)],[160.70,Vector3(0.,.739,.002)],[161.10,Vector3(0.,.732,0.)],[161.70,Vector3(0.,.735,0.)],[162.90,Vector3(.004,.785,.016)],
    [163.35,Vector3(.008,.800,.026)],[164.60,Vector3(.012,.818,.036)],[165.76,Vector3(.012,.816,.036)],[166.10,Vector3(-.006,.814,.050)],[166.42,Vector3(-.006,.820,.115)],
    [166.72,Vector3(.028,.842,.270)],[167.06,Vector3(.098,.852,.550)],[167.35,Vector3(.270,.850,.815)],[167.60,Vector3(.460,.850,1.060)]]
const TURN:=[[166.08,0.],[166.36,-32.],[166.69,-90.],[167.04,-132.],[167.30,-139.]]
const GAIT:=[[166.74,0.],[167.10,.5],[167.40,1.]]

static var _steps:Footwork
static func steps()->Footwork:
    if _steps==null:
        _steps=Footwork.new(HIPS,TURN,GAIT,[
            ["R",-9.,166.11,{"at":Beside.REAR,"yaw":-23.8,"peel":16.}],["R",166.34,166.72,{"at":Vector3(.170,0.,.460),"yaw":-58.,"strike":0.,"peel":13.,"pivot":-10.,"roll":.20}],
            ["R",167.04,167.44,{"at":Vector3(.024,0.,.782),"yaw":-130.,"strike":2.}],["R",167.80,199.,{"at":Vector3(1.05,0.,1.62),"yaw":-138.}],
            ["L",-9.,166.32,{"at":Beside.FRONT,"yaw":-11.2,"peel":26.,"pivot":-14.,"roll":.17}],["L",166.68,167.05,{"at":Vector3(.050,0.,-.060),"yaw":-110.,"strike":2.,"peel":44.,"pivot":-22.,"roll":.26}],
            ["L",167.42,199.,{"at":Vector3(.642,0.,.992),"yaw":-134.,"strike":8.,"arc":-.05}]],.150)
        _steps.apart=.36
        _steps.bob=.6
        _steps.sway=.6
    return _steps

# --- her body ----------------------------------------------------------------------
const SEAT:=[[159.06,Vector3(2.,-20.,0.)],[161.70,Vector3(2.,-20.,0.)],[163.20,Vector3(0.,-14.,0.)],[164.60,Vector3(0.,-10.,1.)],[165.80,Vector3(0.,-10.,1.)],[LETS_GO,Vector3(1.,-13.,0.)],[166.26,Vector3(3.,-17.,-1.)],[166.50,Vector3(5.,-12.,-1.)],[166.80,Vector3(9.,-4.,0.)],[167.10,Vector3(10.,0.,0.)]]
const CHEST:=[[159.06,Vector3(17.,-29.,-3.)],[160.02,Vector3(17.,-29.,-3.)],[160.38,Vector3(23.,-26.,-5.)],[160.70,Vector3(12.,-30.,-1.)],[161.10,Vector3(16.,-29.,-3.)],[161.70,Vector3(15.,-29.,-3.)],[162.60,Vector3(10.,-24.,-2.)],
    [163.30,Vector3(8.,-19.,-1.)],[163.90,Vector3(8.,-16.,0.)],[164.60,Vector3(14.,-13.,2.)],[165.10,Vector3(13.,-13.,2.)],[165.52,Vector3(9.,-13.,1.)],[165.78,Vector3(9.,-13.,1.)],[LETS_GO,Vector3(10.,-19.,1.)],
    [166.24,Vector3(14.,-36.,3.)],[166.45,Vector3(17.,-32.,3.)],[166.70,Vector3(21.,-20.,2.)],[166.95,Vector3(23.,-8.,0.)],[167.20,Vector3(21.,-2.,0.)]]
const HEAD:=[[159.06,Vector3(-2.,1.,0.)],[160.02,Vector3(-1.,1.,0.)],[160.38,Vector3(6.,0.,-2.)],[160.70,Vector3(-4.,1.,0.)],[161.40,Vector3(-3.,1.,0.)],[162.40,Vector3(-3.,-1.,0.)],[163.35,Vector3(-3.,-3.,0.)],
    [164.10,Vector3(-3.,-3.,0.)],[164.70,Vector3(13.,-5.,3.)],[165.12,Vector3(12.,-5.,3.)],[165.46,Vector3(1.,-4.,0.)],[165.76,Vector3(1.,-6.,0.)]]
const HIM:=Vector3(1.53,.70,2.02)

## Out of breath, and slowly getting it back.
static func _air(s:float)->float:
    var hard:=1.-.55*smoothstep(162.,165.4,s)
    return Beside._breath(s-159.0,lerpf(1.02,1.42,smoothstep(161.,165.,s)))*hard*(1.-smoothstep(165.40,165.60,s))

static func pose(cast,t:float)->void:
    var s:=clock(t)
    var by:=steps()
    var yaw:=by.yaw_at(s)
    var going:=smoothstep(166.75,167.20,s)
    var sway:=by.carriage(s,.7)
    var air:=_air(s)
    var hips:=by.hips(s)
    hips.y+=.008*air
    Stage.sit(cast,hips,yaw,Keys.at(SEAT,s)+(sway[0] as Vector3)*going,Keys.at(CHEST,s)+(sway[2] as Vector3)*going+Vector3(-4.6*air,0.,0.))
    by.legs(cast,s)
    _arm(cast,s,air)
    var look:Vector3=Keys.at(HEAD,s)+Vector3(2.4*air,0.,0.)
    Stage.head(cast,yaw,look.lerp(Stage.toward(cast,yaw,HIM),smoothstep(165.68,166.03,s)))
    # The same seat in the fist as all through the battle, or where it fell.
    var fist:=(Stage.bone(cast,&"Hand_R")).global_transform.orthonormalized()
    if s>=LETS_GO:fist=_falls(s)
    elif s>STANDS-.5:fist=fist.interpolate_with(_held(s,air),smoothstep(STANDS-.5,STANDS-.05,s))
    cast.tool.global_transform=fist*Transform3D(Basis.IDENTITY,Beside.SEATED)
    cast.tracked_grip=cast.tool.global_transform*cast.BLADE_GRIP
    cast.grip_world=Stage.bone(cast,&"Hand_R").to_global(cast.GRIP)

# --- the girder ---------------------------------------------------------------------
# Wrist right, up, back of the mark. It sinks, she hauls it up; then it goes down.
const AT:=[[159.06,Vector3(.510,.950,.130)],[160.02,Vector3(.508,.942,.125)],[160.38,Vector3(.512,.885,.070)],[160.70,Vector3(.512,.972,.138)],[161.10,Vector3(.510,.953,.130)],[161.70,Vector3(.510,.948,.125)],[162.50,Vector3(.520,.905,.040)],
    [163.10,Vector3(.535,.870,.030)],[163.90,Vector3(.530,.850,.050)],[STANDS,Vector3(.520,.840,.072),"hit"],[165.84,Vector3(.520,.840,.072)],[LETS_GO,Vector3(.542,.842,.074),"hit"]]
const ALONG:=[[159.06,Vector3(.04,.82,-.57)],[160.02,Vector3(.04,.79,-.61)],[160.38,Vector3(.08,.62,-.78)],[160.70,Vector3(.03,.87,-.49)],[161.10,Vector3(.04,.82,-.57)],[161.70,Vector3(.04,.80,-.60)],[162.50,Vector3(.08,.42,-.90)],
    [163.10,Vector3(.06,.05,-.99)],[163.90,Vector3(.01,-.17,-.98)],[165.84,Vector3(0.,-.17,-.98)],[LETS_GO,Vector3(-.018,-.17,-.98),"hit"]]
# How the hand has to lie round it for the wrist to give it that line.
const FINGERS:=[[159.06,Vector3(.98,-.12,-.11)],[160.02,Vector3(.98,-.12,-.11)],[160.38,Vector3(.90,-.40,-.20)],[160.70,Vector3(.98,-.12,-.11)],[161.70,Vector3(.98,-.14,-.11)],[162.50,Vector3(.79,-.58,-.20)],[163.10,Vector3(.77,-.64,.05)],
    [163.90,Vector3(.55,-.80,.20)],[STANDS,Vector3(.47,-.82,.34)]]
const STANDS:=164.56          # its point is on the slabs
const LONG:=1.52              # from the wrist to its point
const HEEL:=.202              # and to where the section begins
# The corners of its section, across the fist.
const CORNERS:=[Vector3(.3725,-.0331,0.),Vector3(.3939,-.0569,0.),Vector3(.1681,-.2171,0.),Vector3(.1895,-.2409,0.),
    Vector3(.2465,.1059,0.),Vector3(.2679,.0821,0.),Vector3(.0421,-.0781,0.),Vector3(.0635,-.1019,0.)]
const MIDDLE:=Vector3(.218,-.0675,0.)

static func _lowest(turned:Basis,ahead:float)->float:
    var low:=INF
    for c:Vector3 in CORNERS:low=minf(low,(turned*(c+Vector3(0.,0.,-ahead))).y)
    return low

## Pitched down until its point is on the slabs.
static func _standing(at:Vector3,flat:Vector3,fingers:Vector3)->Transform3D:
    var down:=.2
    var fist:=Transform3D.IDENTITY
    for i in 7:
        fist=Beside._fist(at,flat*cos(down)+Vector3.DOWN*sin(down),fingers)
        down=asin(clampf((at.y-S.FLOOR+_lowest(fist.basis,0.))/LONG,0.,.9))
    return fist

static func _held(s:float,air:float)->Transform3D:
    var at:Vector3=Keys.at(AT,s)
    var along:=(Keys.at(ALONG,s) as Vector3).normalized()
    var fingers:Vector3=Keys.at(FINGERS,s)
    # Its own weight on the wrist: it is never quite still until it stands.
    var free:=1.-smoothstep(STANDS-.36,STANDS,s)
    var down:=smoothstep(STANDS-.86,STANDS,s)
    at.y+=.012*air*free
    if down>0.:
        var stood:=_standing(at,Vector3(along.x,0.,along.z).normalized(),fingers)
        along=along.slerp(-stood.basis.z,down).normalized()
    along=Basis(Vector3.RIGHT,deg_to_rad((-2.4*air+1.3*sin(TAU*s/1.7))*free))*Basis(Vector3.BACK,deg_to_rad(1.1*sin(TAU*s/2.3)*free))*along
    return Beside._fist(at,along,fingers)

## Out of her hand. The point stays where it stood, the heavy end comes down on
## the edge of a flange and the section flops over on its face. Her turn has
## taken it a little way along with it.
static func _falls(s:float)->Transform3D:
    var from:=_held(LETS_GO,0.)
    var line:=-from.basis.z
    var way:=Vector3(line.x,0.,line.z).normalized()
    var steep:=asin(-line.y)
    var u:=(s-LETS_GO)/FALL
    var pitch:=steep*maxf(0.,1.-u*u)
    if u>1.:pitch=.030*maxf(0.,1.-pow((s-LETS_GO-FALL-.055)/.055,2.))
    var over:=Vector3.DOWN.slide(line).normalized().signed_angle_to(from.basis.x,-line)
    over=deg_to_rad(Keys.at([[LETS_GO,rad_to_deg(over)],[LETS_GO+.22,rad_to_deg(over)+3.],[LETS_GO+.44,48.,"hit"],[LETS_GO+.50,45.2],[LETS_GO+.57,48.,"hit"]],s))
    var stood:=from*(MIDDLE+Vector3(0.,0.,-LONG))
    way=way.rotated(Vector3.UP,deg_to_rad(5.)*(1.-pow(1.-clampf(u/1.25,0.,1.),2.)))
    line=way*cos(pitch)+Vector3.DOWN*sin(pitch)
    var fist:=Beside._fist(Vector3.ZERO,line,Vector3.DOWN.slide(line).normalized().rotated(line,-over))
    var tip:=fist.basis*(MIDDLE+Vector3(0.,0.,-LONG))
    fist.origin=Vector3(stood.x-tip.x,S.FLOOR-minf(_lowest(fist.basis,LONG),_lowest(fist.basis,HEEL)),stood.z-tip.z)
    return fist

static func _arm(cast,s:float,air:float)->void:
    if s<LETS_GO:
        Stage.hold(cast,_held(s,air))
        Stage.fingers(cast,.7*smoothstep(LETS_GO-.05,LETS_GO,s))
        return
    # Rid of the weight the arm springs up, and goes with the turn.
    Stage.hold(cast,_held(LETS_GO,0.))
    var kept:=Stage.arm(cast)
    var swing:Vector3=Keys.at([[LETS_GO+.02,Vector3(8.,40.,52.)],[166.34,Vector3(6.,38.,50.)],[166.62,Vector3(-2.,30.,56.)],[166.95,Vector3(2.,27.,72.)]],s)
    swing=swing.lerp(steps().pump(s),smoothstep(166.90,167.25,s))
    Stage.loose(cast,swing.x,swing.y,swing.z)
    Stage.ease_arm(cast,kept,smoothstep(LETS_GO,LETS_GO+.24,s))
    Stage.fingers(cast,lerpf(.7,.95,smoothstep(LETS_GO,LETS_GO+.04,s))*(1.-smoothstep(166.30,166.75,s)))
