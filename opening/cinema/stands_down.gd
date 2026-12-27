## 13A-13Off, after the battle. She holds her ground and does not move. The
## machine turns away; she comes up out of the crouch and lets the point of the
## girder down on the slabs. When the yard is quiet she looks round to the one
## behind her, lets go of the iron and is on her way to him. Times are seconds of the film. World coordinates, metres:
## she stands on the mark and he lies dark where he fell, seven metres off behind
## her right shoulder: the fight has carried her that far down the yard. Her own
## tables count from the mark; MARK is where it is.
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
const MARK:=Vector3(-4.9,0.,-.55)

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)

# --- where she stands --------------------------------------------------------------
const HIPS:=[[159.06,Vector3(0.,.730,0.)],[161.70,Vector3(0.,.730,0.)],[162.90,Vector3(.004,.785,.016)],
    [163.35,Vector3(.008,.800,.026)],[164.60,Vector3(.012,.818,.036)],[165.76,Vector3(.012,.816,.036)],[166.10,Vector3(-.006,.814,.050)],[166.42,Vector3(-.006,.820,.115)],
    [166.72,Vector3(.030,.842,.290)],[167.06,Vector3(.160,.852,.550)],[167.35,Vector3(.420,.850,.740)],[167.60,Vector3(.700,.850,.870)]]
const TURN:=[[166.08,0.],[166.36,-28.],[166.69,-80.],[167.04,-112.],[167.30,-116.]]
const GAIT:=[[166.74,0.],[167.10,.5],[167.40,1.]]

static var _steps:Footwork
static func steps()->Footwork:
    if _steps==null:
        _steps=Footwork.new(HIPS,TURN,GAIT,[
            ["R",-9.,166.11,{"at":Beside.REAR,"yaw":-23.8,"peel":16.}],["R",166.34,166.72,{"at":Vector3(.170,0.,.460),"yaw":-58.,"strike":0.,"peel":13.,"pivot":-10.,"roll":.20}],
            ["R",167.04,167.44,{"at":Vector3(.230,0.,.800),"yaw":-110.,"strike":2.}],["R",167.80,199.,{"at":Vector3(1.450,0.,1.350),"yaw":-115.}],
            ["L",-9.,166.32,{"at":Beside.FRONT,"yaw":-11.2,"peel":15.,"pivot":-14.,"roll":.20}],["L",166.68,167.05,{"at":Vector3(.130,0.,.030),"yaw":-98.,"strike":2.,"peel":44.,"pivot":-22.,"roll":.26}],
            ["L",167.42,199.,{"at":Vector3(.835,0.,.766),"yaw":-113.,"strike":8.,"arc":-.05}]],.150)
        _steps.apart=.36
        _steps.bob=.6
        _steps.sway=.6
    return _steps

# --- her body ----------------------------------------------------------------------
const SEAT:=[[159.06,Vector3(2.,-20.,0.)],[161.70,Vector3(2.,-20.,0.)],[163.20,Vector3(0.,-14.,0.)],[164.60,Vector3(0.,-10.,1.)],[165.80,Vector3(0.,-10.,1.)],[LETS_GO,Vector3(1.,-13.,0.)],[166.26,Vector3(3.,-17.,-1.)],[166.50,Vector3(5.,-12.,-1.)],[166.80,Vector3(9.,-4.,0.)],[167.10,Vector3(10.,0.,0.)]]
const CHEST:=[[159.06,Vector3(17.,-29.,-3.)],[161.70,Vector3(17.,-29.,-3.)],[162.60,Vector3(11.,-24.,-2.)],[163.30,Vector3(8.,-19.,-1.)],[164.60,Vector3(8.,-13.,1.)],[165.78,Vector3(8.,-13.,1.)],
    [LETS_GO,Vector3(10.,-19.,1.)],[166.24,Vector3(14.,-36.,3.)],[166.45,Vector3(17.,-32.,3.)],[166.70,Vector3(21.,-20.,2.)],[166.95,Vector3(23.,-8.,0.)],[167.20,Vector3(21.,-2.,0.)]]
const HEAD:=[[159.06,Vector3(-2.,1.,0.)],[161.70,Vector3(-2.,1.,0.)],[163.35,Vector3(-1.,-3.,0.)],[165.76,Vector3(-1.,-4.,0.)]]
const HIM:=Vector3(6.43,.70,2.57)

static func pose(cast,t:float)->void:
    var s:=clock(t)
    var by:=steps()
    var yaw:=by.yaw_at(s)
    var going:=smoothstep(166.75,167.20,s)
    var sway:=by.carriage(s,.7)
    Stage.sit(cast,by.hips(s),yaw,Keys.at(SEAT,s)+(sway[0] as Vector3)*going,Keys.at(CHEST,s)+(sway[2] as Vector3)*going)
    by.legs(cast,s)
    _arm(cast,s)
    var look:Vector3=Keys.at(HEAD,s)
    Stage.head(cast,yaw,look.lerp(Stage.toward(cast,yaw,HIM),smoothstep(165.68,166.03,s)))
    # The same seat in the fist as all through the battle, or where it fell.
    var fist:=(Stage.bone(cast,&"Hand_R")).global_transform.orthonormalized()
    if s>=LETS_GO:fist=_falls(s)
    elif s>STANDS-.5:fist=fist.interpolate_with(_held(s),smoothstep(STANDS-.5,STANDS-.05,s))
    cast.tool.global_transform=fist*Transform3D(Basis.IDENTITY,Beside.SEATED)
    # The whole of it stands on the mark.
    var iron:Transform3D=cast.tool.global_transform.translated(MARK)
    cast.player.global_position+=MARK
    cast.tool.global_transform=iron
    cast.tracked_grip=iron*cast.BLADE_GRIP
    cast.grip_world=Stage.bone(cast,&"Hand_R").to_global(cast.GRIP)

# --- the girder ---------------------------------------------------------------------
# Wrist right, up, back of the mark. It stays where it is; then it goes down.
const AT:=[[159.06,Vector3(0.51,0.95,0.13)],[161.70,Vector3(0.51,0.95,0.13)],[162.50,Vector3(0.52,0.905,0.04)],[163.10,Vector3(0.535,0.87,0.03)],[163.90,Vector3(0.53,0.85,0.05)],
    [STANDS,Vector3(0.52,0.84,0.072),"hit"],[165.84,Vector3(0.52,0.84,0.072)],[LETS_GO,Vector3(0.542,0.842,0.074),"hit"]]
const ALONG:=[[159.06,Vector3(0.04,0.82,-0.57)],[161.70,Vector3(0.04,0.82,-0.57)],[162.50,Vector3(0.08,0.42,-0.9)],[163.10,Vector3(0.06,0.05,-0.99)],[163.90,Vector3(0.01,-0.17,-0.98)],
    [165.84,Vector3(0.,-0.17,-0.98)],[LETS_GO,Vector3(-0.018,-0.17,-0.98),"hit"]]
# How the hand has to lie round it for the wrist to give it that line.
const FINGERS:=[[159.06,Vector3(0.98,-0.12,-0.11)],[161.70,Vector3(0.98,-0.12,-0.11)],[162.50,Vector3(0.79,-0.58,-0.2)],[163.10,Vector3(0.77,-0.64,0.05)],[163.90,Vector3(0.55,-0.8,0.2)],
    [STANDS,Vector3(0.47,-0.82,0.34)]]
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

static func _held(s:float)->Transform3D:
    var at:Vector3=Keys.at(AT,s)
    var along:=(Keys.at(ALONG,s) as Vector3).normalized()
    var fingers:Vector3=Keys.at(FINGERS,s)
    var down:=smoothstep(STANDS-.86,STANDS,s)
    if down>0.:
        var stood:=_standing(at,Vector3(along.x,0.,along.z).normalized(),fingers)
        along=along.slerp(-stood.basis.z,down).normalized()
    return Beside._fist(at,along,fingers)

## Out of her hand. The point stays where it stood, the heavy end comes down on
## the edge of a flange and the section flops over on its face. Her turn has
## taken it a little way along with it.
static func _falls(s:float)->Transform3D:
    var from:=_held(LETS_GO)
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

static func _arm(cast,s:float)->void:
    if s<LETS_GO:
        Stage.hold(cast,_held(s))
        Stage.fingers(cast,.7*smoothstep(LETS_GO-.05,LETS_GO,s))
        return
    # Rid of the weight the arm goes with the turn.
    Stage.hold(cast,_held(LETS_GO))
    var kept:=Stage.arm(cast)
    var swing:Vector3=Keys.at([[LETS_GO+.02,Vector3(8.,40.,52.)],[166.34,Vector3(6.,38.,50.)],[166.62,Vector3(-2.,30.,56.)],[166.95,Vector3(2.,27.,72.)]],s)
    swing=swing.lerp(steps().pump(s),smoothstep(166.90,167.25,s))
    Stage.loose(cast,swing.x,swing.y,swing.z)
    Stage.ease_arm(cast,kept,smoothstep(LETS_GO,LETS_GO+.24,s))
    Stage.fingers(cast,lerpf(.7,.95,smoothstep(LETS_GO,LETS_GO+.04,s))*(1.-smoothstep(166.30,166.75,s)))
