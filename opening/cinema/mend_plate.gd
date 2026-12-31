## 04A, 04AC and 04B. He draws the blank out of the box, bites two edges off it
## and sets what is left into the shin. The blank has one path; the claws hold
## it by its faces, turn it with a flick of the wrist, and carry it in by its
## upper and lower rims. Seconds run from each cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const Patient=preload("res://opening/cinema/sera_stage.gd")
const Aperture=preload("res://opening/cinema/d02_aperture.gd")
const DRAW:=24.9
const TRIM:=26.147
const FIT:=28.
const LAST:=28.915

static func owns(t:float)->bool:
    return t>=DRAW and t<LAST

static func clock(t:float)->float:
    var cut:=DRAW if t<TRIM else (TRIM if t<FIT else FIT)
    return Beats.pace_time(t)-Beats.pace_time(cut)

static var _paths:={}
## The finer claw has one broad upper jaw that hid the pinch from this lens. The
## high-model film leans the sheet back toward him, so both tips and the rim show.
static var lean:=0.:
    set(value):
        if value!=lean:_paths.clear()
        lean=value
static func _kept(name:StringName,make:Callable)->Variant:
    if not _paths.has(name):_paths[name]=make.call()
    return _paths[name]

# --- 04A: out of the box -----------------------------------------------------
const TAKE:=.76
static func at_box()->C.Stand:
    return _kept(&"box",func()->C.Stand:return C.Stand.new(Vector3(-.361,0.,-11.349),94.3))

## Its slot in the box.
const STORED:=Transform3D(Basis(Vector3(-.995953,0.,-.089879),Vector3.UP,Vector3(.089879,0.,-.995953)),Vector3(-.018,.478,.066))
## Standing on edge between the parts, its upper rim proud of the side grip.
static func stored()->Transform3D:
    return Beats.box_mark(24.95)*STORED

static func _pluck()->Transform3D:
    var home:=stored()
    var z:=Vector3(-.79,-.60,-.10).normalized()
    var y:=home.basis.z.slide(z).normalized()
    return Transform3D(Basis(y.cross(z),y,z),home*Vector3(.040,.070,0.)-z*.250)

static func _right_a(s:float)->Transform3D:
    var rows:Array=_kept(&"pluck",func()->Array:
        var take:=_pluck()
        var b:=at_box()
        return [[0.,b.wrist(Vector3(.500,.660,.185),Vector3(-.12,-.24,.96),Vector3(-.97,-.10,-.10))],
            [.44,Transform3D(take.basis,take.origin-take.basis.z*.070+Vector3(0.,.012,0.))],[.54,Transform3D(take.basis,take.origin-take.basis.z*.058+Vector3(0.,.004,0.))],[TAKE,take,"land"],
            [TAKE+.10,take],[TAKE+.22,Transform3D(take.basis,take.origin+Vector3(.016,.026,.004))],
            [TAKE+.48,b.wrist(Vector3(.485,.720,.175),Vector3(-.22,-.42,.88),Vector3(-.95,0.,-.22))],
            [1.48,b.wrist(Vector3(.420,.655,.185),Vector3(-.46,-.10,.88),Vector3(-.88,-.05,-.46))]])
    return C.track(rows,s)

static func _drawn(s:float)->Transform3D:
    return _right_a(s)*_pluck().affine_inverse()*stored()

# --- 04AC: two edges off -----------------------------------------------------
static func at_shears()->C.Stand:
    return _kept(&"shears",func()->C.Stand:return C.Stand.new(Vector3(-.622,0.,-11.156),51.))

const CLOSER:=.060           # what he rolls up to the sheet he has laid there
const CUT_A:=.933
const CUT_B:=2.025
const HELD:=Vector3(.066,.019,0.)
## The blank lies flat in front of the chest. Its x is to his right at first and
## it is turned a quarter to his left for the second bite.
static func _turned(s:float)->float:
    return Keys.at([[1.14,0.],[1.27,-5.],[1.58,82.],[1.72,79.],[2.38,79.],[2.51,83.],[2.90,21.],[3.06,24.]],s)

static func _pivot(s:float)->Vector3:
    return Keys.at([[0.,Vector3(.070,.576,.478)],[.46,Vector3(.052,.554,.476)],[.84,Vector3(.040,.549,.474)],[CUT_A,Vector3(.038,.545,.473)],[CUT_A+.12,Vector3(.052,.554,.477),"land"],[1.16,Vector3(.052,.560,.478)],
        [1.36,Vector3(.062,.570,.450)],[1.66,Vector3(.050,.556,.430)],[1.92,Vector3(.046,.550,.430)],[CUT_B,Vector3(.044,.546,.429)],[CUT_B+.12,Vector3(.058,.555,.430),"land"],[2.40,Vector3(.072,.560,.392)],
        [2.86,Vector3(.086,.570,.428)],[3.36,Vector3(.088,.566,.456)]],s)

static func trimmed(s:float)->Transform3D:
    var b:=at_shears()
    var a:=deg_to_rad(_turned(s))
    var tip:Vector3=Keys.at([[0.,Vector3(-.20,.98,-.10)],[.50,Vector3(0.,1.,0.)],[2.50,Vector3(0.,1.,0.)],[2.92,Vector3(-.10,.95,-.30)],[3.36,Vector3(-.16,.95,-.26)]],s)
    tip.z-=lean*Keys.at([[0.,.30],[.50,1.],[.95,1.],[1.30,.45],[2.50,.45],[2.92,.40],[3.36,.35]],s)
    # The face with the marks is up: z of the sheet points at the ground.
    var up:=b.way(tip).normalized()
    var x:=b.way(Vector3(cos(a),0.,sin(a))).slide(up).normalized()
    var frame:=Basis(x,(-up).cross(x),-up)
    return Transform3D(frame,b.at(_pivot(s))-frame*HELD)

static func _right_b(s:float)->Transform3D:
    var b:=at_shears()
    var plate:=trimmed(s)
    var a:=deg_to_rad(Keys.at([[0.,50.],[1.14,51.],[1.27,47.],[1.58,75.],[2.38,74.],[2.51,78.],[2.94,54.],[3.36,52.]],s))
    var up:=-plate.basis.z
    var z:=b.way(Vector3(-sin(a),0.,cos(a))).slide(up).normalized()
    return Transform3D(Basis(up.cross(z),up,z),plate*HELD-z*.250)

static func _bite(first:bool)->Transform3D:
    var b:=at_shears()
    var plate:=trimmed(CUT_A if first else CUT_B)
    var a:=deg_to_rad(56. if first else 62.)
    var up:=-plate.basis.z
    var z:=b.way(Vector3(sin(a),0.,cos(a))).slide(up).normalized()
    return Transform3D(Basis(up.cross(z),up,z),plate*(Vector3(-.074,-.016,0.) if first else Vector3(.014,-.096,0.))-z*.256)

static func _left_b(s:float)->Transform3D:
    var rows:Array=_kept(&"bites",func()->Array:
        var b:=at_shears()
        var one:=_bite(true)
        var two:=_bite(false)
        return [[0.,b.wrist(Vector3(-.400,.500,.265),Vector3(.60,.02,.80),Vector3.UP)],[.30,b.wrist(Vector3(-.400,.515,.275),Vector3(.66,.04,.75),Vector3.UP)],
            [.72,Transform3D(one.basis,one.origin-one.basis.z*.020)],[.80,one],[CUT_A,Transform3D(one.basis,one.origin+Vector3(0.,-.004,0.))],[CUT_A+.12,Transform3D(one.basis,one.origin-one.basis.z*.020+Vector3(0.,-.022,0.)),"land"],
            [1.30,b.wrist(Vector3(-.430,.500,.265),Vector3(.74,.02,.68),Vector3.UP)],[1.56,b.wrist(Vector3(-.430,.515,.255),Vector3(.82,.03,.57),Vector3.UP)],
            [1.84,Transform3D(two.basis,two.origin-two.basis.z*.018)],[1.90,two],[CUT_B,Transform3D(two.basis,two.origin+Vector3(0.,-.004,0.))],[CUT_B+.12,Transform3D(two.basis,two.origin-two.basis.z*.020+Vector3(0.,-.022,0.)),"land"],
            [2.46,b.wrist(Vector3(-.440,.490,.255),Vector3(.50,-.06,.86),Vector3.UP)],[3.36,b.wrist(Vector3(-.450,.480,.245),Vector3(.36,-.10,.93),Vector3.UP)]])
    return C.track(rows,s)

const BITE_A:=[[0.,.110],[.66,.120],[.80,.012,"land"],[CUT_A-.02,.008],[CUT_A,.000],[CUT_A+.16,.004],[1.34,.100]]
const BITE_B:=[[1.34,.100],[1.80,.112],[1.90,.012,"land"],[CUT_B-.02,.008],[CUT_B,.000],[CUT_B+.16,.004],[2.46,.090],[3.36,.080]]

# --- 04B: into the shin ------------------------------------------------------
const TOUCH:=1.46
const LOCK:=1.94
const LET_GO:=2.18
static func at_shin()->C.Stand:
    return _kept(&"shin",func()->C.Stand:return C.Stand.new(Vector3(-.438,0.,-10.788),118.))

static func seat(cast)->Transform3D:
    var shin:Transform3D=cast.shin_frame()
    return Transform3D(shin.basis.orthonormalized(),shin*Aperture.WOUND)

static func fitted(cast,s:float)->Transform3D:
    var at:=seat(cast)
    if s>=LOCK:return at
    # Offsets in the wound: right, up, inward. The lower rim lands first.
    var off:Vector3=Keys.at([[0.,Vector3(.060,.190,-.362)],[.30,Vector3(.058,.190,-.352)],[.92,Vector3(.010,.060,-.140)],[1.16,Vector3(.002,.010,-.048)],[1.30,Vector3(-.001,.008,-.040)],[TOUCH,Vector3(0.,.001,-.0135),"land"],[1.58,Vector3(0.,0.,-.0135)],[LOCK,Vector3.ZERO,"land"]],s)
    var lean:Vector3=Keys.at([[0.,Vector3(-24.,14.,-10.)],[.92,Vector3(-14.,6.,-5.)],[1.20,Vector3(-9.,2.,3.)],[1.34,Vector3(-9.,0.,0.)],[TOUCH,Vector3(-8.5,0.,0.)],[1.58,Vector3(-8.5,0.,0.)],[LOCK,Vector3.ZERO,"land"]],s)
    var way:=at.basis*Basis(Vector3.UP,deg_to_rad(lean.y))*Basis(Vector3.RIGHT,deg_to_rad(lean.x))*Basis(Vector3.BACK,deg_to_rad(lean.z))
    return Transform3D(way,at.origin+at.basis*off)

# Between the pads by its upper and lower rims, the pair underneath. The arm
# comes past the outside of the tread, so he stands to the left of the wound.
const RIMS:=.160
static func _hold_rims()->Transform3D:
    var way:=Basis(Vector3.RIGHT,deg_to_rad(13.))*Basis(Vector3.BACK,PI)
    return Transform3D(way,Vector3(.004,.004,0.)-way.z*.256)

static func _right_c(cast,s:float)->Transform3D:
    if s<LET_GO:return fitted(cast,s)*_hold_rims()
    var leave:=seat(cast)*_hold_rims()
    var b:=at_shin()
    return C.track([[LET_GO,leave],[LET_GO+.08,leave],[2.64,Transform3D(leave.basis,leave.origin-leave.basis.z*.200+b.way(Vector3(.03,.02,0.)))]],s)

## The whole path of the sheet, for whoever draws it.
static func plate(cast,t:float)->Transform3D:
    var s:=clock(t)
    if t<TRIM:return _drawn(s) if s>=TAKE+.10 else stored()
    if t<FIT:return trimmed(s)
    return fitted(cast,s)

static func sheet(t:float)->Dictionary:
    if t<TRIM:
        var b:=at_box()
        var home:=stored()
        return {
            "root":[[0.,b.root]],"turn":[[0.,b.yaw],[1.10,b.yaw],[1.48,b.yaw+7.]],
            "lean":[[0.,Vector3(4.,-1.,0.)],[.44,Vector3(8.4,1.,.6)],[TAKE,Vector3(10.,2.,1.)],[TAKE+.12,Vector3(10.,2.,1.)],[TAKE+.22,Vector3(8.,1.,.8)],[1.48,Vector3(2.5,-2.,0.)]],
            "body":[[0.,Vector3(.004,.018,0.)],[TAKE,Vector3(.012,.046,0.)],[TAKE+.12,Vector3(.012,.046,0.)],[1.48,Vector3(0.,.006,0.)]],
            "look":[[0.,home*Vector3(0.,.34,0.)],[TAKE+.1,home*Vector3(0.,.36,0.)],[1.48,b.at(Vector3(.16,.84,.80))]],
            "face":[[0.,Vector3(0.,6.,-3.)],[TAKE,Vector3(-2.,10.,-7.)],[TAKE+.24,Vector3(-2.,8.,-6.)],[1.48,Vector3(0.,0.,-3.)]],
            "ears":[[0.,Vector3(3.,5.,0.)],[TAKE,Vector3(9.,10.,0.)],[TAKE+.24,Vector3(-3.,-1.,0.)],[1.48,Vector3(4.,4.,0.)]]}
    if t<FIT:
        var b:=at_shears()
        return {
            "root":[[0.,b.at(Vector3(0.,0.,CLOSER))]],"turn":[[0.,b.yaw]],
            "lean":[[0.,Vector3(2.,-2.,0.)],[.70,Vector3(4.,4.,-1.)],[CUT_A-.03,Vector3(5.4,5.,-1.6)],[CUT_A+.15,Vector3(1.2,0.,.6),"land"],[1.20,Vector3(2.,-1.,.4)],[1.44,Vector3(1.4,4.,-.6)],
                [1.84,Vector3(3.,2.,-1.)],[CUT_B-.03,Vector3(4.6,3.,-1.6)],[CUT_B+.15,Vector3(1.2,0.,.6),"land"],[2.46,Vector3(2.,-1.,.2)],[2.92,Vector3(1.,-5.,1.)],[3.36,Vector3(1.,-4.,.8)]],
            "body":[[0.,Vector3(0.,.024,0.)],[CUT_A-.03,Vector3(.010,.036,0.)],[CUT_A+.15,Vector3(-.004,.024,0.),"land"],[1.30,Vector3(.002,.026,0.)],[CUT_B-.03,Vector3(.010,.034,0.)],[CUT_B+.15,Vector3(-.004,.022,0.),"land"],[2.50,Vector3(.002,.026,0.)],[3.36,Vector3(0.,.026,0.)]],
            "look":[[0.,b.at(Vector3(.02,.80,1.0))],[.60,b.at(Vector3(-.06,.77,1.0))],[1.10,b.at(Vector3(-.03,.74,1.0))],[1.50,b.at(Vector3(.05,.80,1.0))],[1.90,b.at(Vector3(-.05,.77,1.0))],[2.40,b.at(Vector3(0.,.74,1.0))],[2.92,b.at(Vector3(.14,.82,1.0))],[3.36,b.at(Vector3(.12,.82,1.0))]],
            "face":[[0.,Vector3(0.,0.,0.)],[.80,Vector3(0.,0.,-4.)],[CUT_A+.15,Vector3(-2.,0.,1.)],[1.50,Vector3(0.,0.,3.)],[1.96,Vector3(0.,0.,-4.)],[CUT_B+.15,Vector3(-2.,0.,1.)],[2.92,Vector3(0.,0.,6.)],[3.16,Vector3(0.,0.,5.)],[3.36,Vector3(1.,0.,3.)]],
            "ears":[[0.,Vector3(3.,3.,0.)],[CUT_A-.03,Vector3(12.,13.,0.)],[CUT_A+.10,Vector3(-5.,-6.,0.)],[1.30,Vector3(3.,4.,0.)],[CUT_B-.03,Vector3(12.,13.,0.)],[CUT_B+.10,Vector3(-5.,-6.,0.)],[2.50,Vector3(3.,3.,0.)],[2.90,Vector3(-2.,6.,0.)],[3.36,Vector3(2.,3.,0.)]]}
    var b:=at_shin()
    var mark:=b.at(Vector3(.52,.62,.70))
    var back:=-b.way(Vector3(0.,0.,1.))
    return {
        "root":[[0.,b.root+back*.108],[.24,b.root+back*.106],[.86,b.root+back*.012],[1.12,b.root-back*.018],[1.36,b.root-back*.016],[LOCK,b.root],[LET_GO+.10,b.root],[2.64,b.root+back*.014,-1.]],
        "turn":[[0.,b.yaw+3.],[1.12,b.yaw]],
        "lean":[[0.,Vector3(4.,4.,1.)],[.30,Vector3(3.6,4.,1.)],[1.00,Vector3(6.4,4.,2.4)],[1.24,Vector3(5.8,4.,2.4)],[TOUCH,Vector3(6.6,5.,2.8)],[1.60,Vector3(6.4,5.5,2.8)],[LOCK,Vector3(8.4,8.,3.),"land"],[LET_GO+.06,Vector3(7.8,8.,2.8)],[2.64,Vector3(3.,1.,1.)]],
        "body":[[0.,Vector3(.004,.010,0.)],[1.12,Vector3(.014,.030,0.)],[LOCK,Vector3(.014,.040,0.),"land"],[LET_GO+.06,Vector3(.014,.038,0.)],[2.64,Vector3(.002,.010,0.)]],
        "look":[[0.,mark]],
        "face":[[0.,Vector3(0.,0.,-2.)],[1.10,Vector3(0.,0.,3.)],[1.34,Vector3(0.,0.,-4.)],[LOCK,Vector3(1.,0.,-5.)],[2.30,Vector3(-2.,0.,0.)],[2.64,Vector3(-3.,0.,4.)]],
        "ears":[[0.,Vector3(4.,4.,0.)],[1.30,Vector3(7.,8.,0.)],[LOCK,Vector3(14.,14.,0.)],[LOCK+.20,Vector3(-4.,-4.,0.)],[2.64,Vector3(3.,3.,0.)]]}

static func pose(cast,t:float)->void:
    var s:=clock(t)
    C.play(cast,sheet(t),s)
    if t<TRIM:
        C.lean_in(cast,[["L",_right_a(s)]])
        C.reach(cast,"L",_right_a(s),Vector3(1.4,-.9,0.))
        C.pinch(cast,"L",Keys.at([[0.,.100],[.44,.086],[TAKE,.060],[TAKE+.10,.010,"land"]],s))
        _idle(cast,s,0.)
    elif t<FIT:
        C.lean_in(cast,[["L",_right_b(s)],["R",_left_b(s)]])
        C.reach(cast,"L",_right_b(s),Vector3(.9,-.3,0.))
        C.reach(cast,"R",_left_b(s),Vector3(-.9,-.3,0.))
        # A looser grip while the sheet swings round between the pads.
        C.pinch(cast,"L",.010+.016*(S.hold(s,1.20,1.30,1.52,1.66)+S.hold(s,2.42,2.54,2.84,2.98)))
        C.pinch(cast,"R",Keys.at(BITE_A if s<1.34 else BITE_B,s))
    else:
        C.lean_in(cast,[["L",_right_c(cast,s)]])
        C.reach(cast,"L",_right_c(cast,s))
        C.pinch(cast,"L",Keys.at([[LET_GO,RIMS],[LET_GO+.16,RIMS+.026],[2.64,.150]],s))
        _idle(cast,s,1.)
        Patient.patient(cast,8.)

## The other claw while it has nothing to do.
static func _idle(cast,s:float,busy:float)->void:
    var sway:=.006*sin(TAU*s/2.6)
    C.arm(cast,"R",Vector3(-.455,.500+sway+.02*busy,.150),Vector3(.20,-.12+sway*2.,.97),.085)
