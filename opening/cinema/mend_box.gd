## 03Box and 03EC. The lead is already in his left claw. He finds the welder in
## the box, works it loose, brings it round to the plug, turns the plug home and
## lays the tool in the dock on the ledge. Seconds run from the 03Box cut.
## Points and directions are his own: right, up from the ground, ahead.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const ROOT:=Vector3(-.2855,0.,-12.3737)
const YAW:=158.147
const GRIP:=Beats.BOX_GRIP
const CLOSE_VIEW:=3.52
const PLUGGED:=5.08
const TURNED:=5.40
const DOCKED:=6.96
const RELEASE:=Beats.BOX_RELEASE
# The claw on the ribbed grip: one digit on the rail, the pair underneath.
const HOLD:=Transform3D(Basis(Vector3.RIGHT,Vector3.DOWN,Vector3.FORWARD),Vector3(-.056,.0110,.285))
const HOLD_GAP:=.104
# The other claw behind the plug, in line with it.
const TAIL:=Vector3(-.18,0.,0.)
const PLUG_DEEP:=-.366
const PLUG_GAP:=.043
# His claw starts the bayonet turn from here and ends it at TWIST.
const OPEN:=72.
const TWIST:=40.

static func owns(t:float)->bool:
    return t>=S.BOX_CUT and t<S.BOX_END

static func clock(t:float)->float:
    return Beats.pace_time(t)-Beats.pace_time(S.BOX_CUT)

static func at(v:Vector3)->Vector3:
    return ROOT+way(v)

static func way(v:Vector3)->Vector3:
    return C.facing(YAW)*Vector3(v.x,v.y,-v.z)

static func along(axis:Vector3,up:Vector3)->Basis:
    var x:=way(axis).normalized()
    var y:=way(up).slide(x).normalized()
    return Basis(x,y,x.cross(y))

# Points that travel with the hull while both claws work under the chin.
const BENT:=Vector3(6.,0.,0.)
static func hull(v:Vector3)->Vector3:
    return C.carriage(ROOT,YAW,BENT,.004,.026)*v

static func hull_way(v:Vector3)->Vector3:
    return C.carriage(ROOT,YAW,BENT).basis*v

# --- the welder --------------------------------------------------------------
static var _iron:=[]
static func stowed()->Transform3D:
    var box:=Beats.box_mark(S.BOX_CUT)
    return Transform3D(box.basis,box.origin+Beats.box_side())*Beats.stowed_iron()

static func docked()->Transform3D:
    var x:=Beats.A_REST.normalized()
    var y:=Vector3.UP.slide(x).normalized()
    return Transform3D(Basis(x,y,x.cross(y)),Beats.A_DOCK)

static func iron(s:float)->Transform3D:
    if _iron.is_empty():
        var home:=stowed()
        var dock:=docked()
        var pull:=-home.basis.x
        var x:=hull_way(Vector3(.84,0.,.54)).normalized()
        var y:=hull_way(Vector3.UP)
        var held:=Basis(x,y,x.cross(y))
        var station:=hull(Vector3(.182,.612,.536))
        _iron=[
            [0.,home],[2.44,home],
            [2.62,Transform3D(home.basis,home.origin+pull*.012)],
            [2.74,Transform3D(home.basis,home.origin+pull*.009)],
            [3.02,Transform3D(along(Vector3(.50,-.84,.20),Vector3(.80,.50,-.20)),at(Vector3(.690,.715,.470)))],
            [3.46,Transform3D(along(Vector3(.80,-.42,.44),Vector3(.45,.88,-.05)),at(Vector3(.560,.680,.545)))],
            [3.82,Transform3D(along(Vector3(.83,-.18,.52),Vector3(.10,.98,-.02)),at(Vector3(.330,.640,.560)))],
            [4.12,Transform3D(held,station)],
            [4.92,Transform3D(held,station)],
            [PLUGGED,Transform3D(held,station+x*.007),"land"],
            [TURNED,Transform3D(held,station)],
            [5.88,Transform3D(held,station)],
            [6.18,Transform3D(held.slerp(dock.basis,.42),station.lerp(dock.origin,.40)+Vector3(0.,.040,0.)+way(Vector3(.03,0.,.010)))],
            [6.50,Transform3D(dock.basis,dock.origin+dock.basis.y*.074)],
            [6.66,Transform3D(dock.basis,dock.origin+dock.basis.y*.052)],
            [DOCKED,dock,"land"],
        ]
    return C.track(_iron,s)

# --- the plug: +x is its mouth, the lead leaves at the back ------------------
static var _plug:=[]
static func seat(s:float)->Transform3D:
    var tool:=iron(s)
    var turn:float=Keys.at([[PLUGGED+.06,OPEN],[TURNED,TWIST,"land"]],s)
    return Transform3D(tool.basis*Basis(Vector3.RIGHT,deg_to_rad(turn)),tool*TAIL)

static func _lead(axis:Vector3,point:Vector3)->Transform3D:
    return Transform3D(along(axis,Vector3.UP)*Basis(Vector3.RIGHT,deg_to_rad(OPEN)),at(point))

static func plug(s:float)->Transform3D:
    if s>=PLUGGED:return seat(s)
    if _plug.is_empty():
        var home:=seat(PLUGGED)
        var back:=-home.basis.x
        _plug=[
            [0.,_lead(Vector3(.34,.10,.93),Vector3(-.300,.575,.630))],
            [1.30,_lead(Vector3(.30,.04,.95),Vector3(-.312,.565,.622))],
            [2.90,_lead(Vector3(.34,.06,.93),Vector3(-.300,.575,.628))],
            [3.70,_lead(Vector3(.56,.02,.83),Vector3(-.200,.590,.600))],
            [4.44,Transform3D(home.basis,home.origin+back*.078+Vector3(0.,.010,0.))],
            [4.66,Transform3D(home.basis,home.origin+back*.066)],
            [4.80,Transform3D(home.basis,home.origin+back*.052)],
            [PLUGGED,home,"land"],
        ]
    return C.track(_plug,s)

# --- the claws ---------------------------------------------------------------
static func grasp(s:float)->Transform3D:
    return iron(s)*HOLD

static func pinch(s:float)->Transform3D:
    var p:=plug(s)
    return Transform3D(Basis(p.basis.z,-p.basis.y,p.basis.x),p*Vector3(PLUG_DEEP,0.,0.))

static func bare(point:Vector3,ahead:Vector3,over:Vector3)->Transform3D:
    return C.behind(at(point),C.claw(way(ahead),way(over)))

static var _right:=[]
static func right(s:float)->Transform3D:
    if s>=GRIP and s<RELEASE:return grasp(s)
    if _right.is_empty():
        var take:=grasp(GRIP)
        var leave:=grasp(RELEASE)
        _right=[
            [0.,bare(Vector3(.630,.690,.355),Vector3(.16,-.26,.95),Vector3(-.93,-.25,.12))],
            [.42,bare(Vector3(.650,.700,.362),Vector3(.18,-.28,.94),Vector3(-.92,-.28,.12))],
            [.98,bare(Vector3(.672,.668,.355),Vector3(.22,-.06,.97),Vector3(-.90,-.34,.20))],
            [1.52,Transform3D(take.basis,take.origin-take.basis.z*.105)],
            [1.66,Transform3D(take.basis,take.origin-take.basis.z*.100)],
            [2.04,take],
            [GRIP,take],
            [RELEASE,leave],
            [RELEASE+.20,leave],
            [RELEASE+.62,Transform3D(leave.basis,leave.origin-leave.basis.z*.112+Vector3(0.,.012,0.))],
            [8.31,bare(Vector3(.450,.690,.400),Vector3(-.10,-.16,.98),Vector3(-.40,-.90,-.10))],
        ]
    return C.track(_right,s)

static var _left:=[]
static func left(s:float)->Transform3D:
    if s<TURNED+.14:return pinch(s)
    if _left.is_empty():
        var leave:=pinch(TURNED+.14)
        _left=[
            [TURNED+.14,leave],
            [TURNED+.30,leave],
            [TURNED+.62,Transform3D(leave.basis,leave.origin-leave.basis.z*.105)],
            [6.70,bare(Vector3(-.400,.610,.560),Vector3(.12,-.06,.99),Vector3(.10,-1.,.0))],
            [8.31,bare(Vector3(-.420,.590,.550),Vector3(.10,-.10,.99),Vector3(.10,-1.,.0))],
        ]
    return C.track(_left,s)

const GAP_R:=[[0.,.125],[.60,.120],[1.45,.150],[2.04,.136],[GRIP,HOLD_GAP,"land"],[RELEASE,HOLD_GAP],[RELEASE+.24,.160],[8.10,.130]]
const GAP_L:=[[TURNED+.12,PLUG_GAP],[TURNED+.32,.110],[6.4,.105],[8.31,.085]]

static func sheet()->Dictionary:
    return {
        "root":[[0.,ROOT]],
        "turn":[[0.,YAW]],
        "lean":[[0.,Vector3(5.5,-2.,.4)],[.60,Vector3(6.,-4.,.6)],[1.52,Vector3(5.,-7.,.9)],[2.04,Vector3(7.,-8.,1.1)],[2.44,Vector3(7.,-8.,1.1)],
            [2.62,Vector3(4.5,-7.,.6)],[2.76,Vector3(5.2,-7.,.8)],[3.10,Vector3(1.5,-5.,.6)],[3.60,Vector3(3.,-2.,0.)],[4.16,BENT],
            [4.90,BENT],[PLUGGED,BENT+Vector3(.5,.5,.2),"land"],[TURNED,BENT+Vector3(0.,-.3,-.3)],[5.88,BENT],[6.18,Vector3(3.6,-2.,.4)],[6.50,Vector3(5.2,-4.,1.)],
            [DOCKED,Vector3(6.6,-4.5,1.3)],[7.50,Vector3(5.8,-3.5,1.)],[8.31,Vector3(3.5,2.,0.)]],
        "body":[[0.,Vector3(.004,.010,0.)],[2.04,Vector3(.010,.024,0.)],[2.44,Vector3(.012,.024,0.)],[2.70,Vector3(.004,.010,0.)],[3.30,Vector3(.0,.006,0.)],
            [4.16,Vector3(.004,.026,0.)],[5.80,Vector3(.004,.026,0.)],[DOCKED,Vector3(.010,.022,0.)],[8.31,Vector3(.004,.010,0.)]],
        "look":[[0.,at(Vector3(.30,.40,.95))],[.24,at(Vector3(.34,.40,.95))],[.62,at(Vector3(.70,.50,1.00))],[2.44,at(Vector3(.68,.52,1.00))],[3.10,at(Vector3(.62,.66,1.00))],
            [3.70,at(Vector3(.26,.78,1.10))],[4.05,at(Vector3(.05,.82,1.10))],[5.62,at(Vector3(.05,.82,1.10))],[6.10,at(Vector3(.40,.96,1.10))],[6.62,at(Vector3(.60,.60,1.0))],[7.34,at(Vector3(.60,.46,.98))],
            [7.80,at(Vector3(-.02,.42,1.10))],[8.31,at(Vector3(-.08,.42,1.10))]],
        "face":[[0.,Vector3(0.,0.,0.)],[.62,Vector3(0.,0.,2.5)],[1.52,Vector3(0.,0.,4.)],[2.44,Vector3(0.,0.,3.)],[2.66,Vector3(-2.,0.,4.)],[3.10,Vector3(-2.,0.,1.)],
            [4.20,Vector3(0.,0.,-3.)],[4.90,Vector3(1.,0.,-4.)],[5.36,Vector3(0.,0.,-2.)],[5.52,Vector3(3.,0.,-1.)],[5.70,Vector3(-1.,0.,0.)],[6.50,Vector3(0.,0.,2.)],[8.31,Vector3.ZERO]],
        "ears":[[0.,Vector3(9.,7.,0.)],[.42,Vector3(9.,7.,0.)],[.60,Vector3(-3.,-2.,0.)],[1.30,Vector3(2.,4.,0.)],[2.44,Vector3(4.,6.,0.)],[2.64,Vector3(16.,14.,0.)],
            [3.04,Vector3(-4.,-2.,0.)],[3.60,Vector3(3.,4.,0.)],[4.80,Vector3(9.,11.,0.)],[TURNED,Vector3(10.,12.,0.)],[TURNED+.16,Vector3(-6.,-5.,0.)],[6.10,Vector3(3.,3.,0.)],
            [7.20,Vector3(6.,8.,0.)],[8.31,Vector3(2.,1.,0.)]],
    }

static func pose(cast,t:float)->void:
    var s:=clock(t)
    C.play(cast,sheet(),s)
    C.lean_in(cast,[["L",right(s)],["R",left(s)]])
    C.reach(cast,"L",right(s))
    C.reach(cast,"R",left(s))
    C.pinch(cast,"L",Keys.at(GAP_R,s))
    C.pinch(cast,"R",Keys.at(GAP_L,s))
