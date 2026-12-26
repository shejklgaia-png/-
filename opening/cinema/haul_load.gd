## 13Deck to 13Bind. The seat is made; she goes round to him and lays her hand
## on his shoulder. Then she has her weight behind it: his treads are already up
## on the edge of the plate, one more shove rocks him over it, and he rolls the
## rest of the way by himself until his back meets the panel. She lashes him to
## it with her one hand and the whole of her back, and tries the frame once
## more by its rail before she trusts it. Seconds run from the 13Deck cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Yard=preload("res://opening/cinema/haul_set.gd")
const Board=preload("res://opening/cinema/recover_l_board.gd")
const CUT:=94.278
const LAST:=94.848
const SEAT:=1.050            # 13Seat
const TIE:=2.230             # 13Tie
const BIND:=5.452            # 13Bind
const TOUCH:=.850            # her hand is on him
const OVER:=SEAT+.500        # he rocks over the edge
const HOME:=SEAT+1.000       # his back is against the panel

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Yard.clock(t,CUT)

# --- Crate -----------------------------------------------------------------------
# Metres he has gone back. The first heave falls into the cut.
const BACK:=[[SEAT,.285],[SEAT+.20,.345],[SEAT+.38,.480],[OVER,.655],[SEAT+.64,.830],[SEAT+.80,.990],[SEAT+.92,1.105],[HOME,1.1685,"hit"]]
# Degrees his nose hangs, by the metres he has gone: up the edge with the rear
# wheels, over it with his middle, down flat.
const NOSE:=[[.0,0.],[.149,8.],[.30,10.5],[.48,12.],[.545,11.5],[.66,-1.8,"hit"],[.76,.5],[.86,0.]]
const RISE:=[[.0,0.],[.149,.028],[.30,.040],[.48,.052],[.545,.065],[.66,.088,"hit"]]

## [where he stands, metres of tread run]
static func crate(s:float)->Array:
    if s<SEAT:return [Transform3D(Stage.facing(Yard.CRATE_YAW),Yard.CRATE),0.]
    var gone:float=Keys.at(BACK,s)
    if s>=HOME:return [give(s)*Yard.parked(),Yard.ONTO.length()]
    var root:=Yard.CRATE+Yard.ONTO.normalized()*gone
    root.y=Keys.at(RISE,gone)
    return [Transform3D(Stage.facing(Yard.CRATE_YAW)*Basis(Vector3.RIGHT,-deg_to_rad(Keys.at(NOSE,gone))),root),gone]

## How his head is thrown: down, to his left and to his right.
static func jolt(s:float)->Vector3:
    var w:=Vector3.ZERO
    w+=Vector3(2.2,0.,-3.)*Keys.settle(s,TOUCH,1.,.55,.28)
    w+=Vector3(-3.,4.,6.)*Keys.settle(s,OVER,1.,.46,.26)
    w+=Vector3(3.,-5.,-7.)*Keys.settle(s,HOME,1.,.50,.30)
    w+=Vector3(1.6,1.5,2.2)*Keys.settle(s,FIRST+.12,1.,.46,.24)
    w+=Vector3(3.,2.5,4.)*Keys.settle(s,SECOND+.12,1.,.50,.30)
    w+=Vector3(1.2,0.,-1.6)*Keys.settle(s,PULLS[0],1.,.44,.24)
    w+=Vector3(2.,1.,-2.6)*Keys.settle(s,PULLS[1],1.,.48,.30)
    return w

# --- the walk over ---------------------------------------------------------------
const GO:=[[-.10,Vector3(.200,.846,1.405)],[0.,Vector3(.222,.850,1.505)],[.16,Vector3(.262,.852,1.655)],[.32,Vector3(.312,.846,1.780)],[.50,Vector3(.366,.830,1.872)],
    [.68,Vector3(.398,.808,1.915)],[.85,Vector3(.410,.792,1.930)],[SEAT,Vector3(.414,.785,1.934)]]
const GO_TURN:=[[0.,-150.],[.32,-128.],[.60,-102.],[.85,-94.],[SEAT,-92.]]
const GO_FEET:=[["R",-9.,-.12,{"at":Vector3(-.010,0.,1.330),"yaw":-152.}],["L",-9.,.16,{"at":Vector3(.415,0.,1.470),"yaw":-148.,"pivot":-20.}],
    ["R",.18,.46,{"at":Vector3(.130,0.,1.870),"yaw":-136.}],["L",.44,9.,{"at":Vector3(.505,0.,1.735),"yaw":-104.}],
    ["R",.74,9.,{"at":Vector3(.395,0.,2.135),"yaw":-96.,"lift":.045,"arc":.05}]]
static var _go

static func over_there()->Footwork:
    if _go==null:_go=Footwork.new(GO,GO_TURN,[[0.,0.]],GO_FEET,.190)
    return _go

# On his right shoulder: right, up, ahead in his own frame.
const PAD:=Vector3(.462,.708,-.080)
const PAD_UP:=Vector3(.05,.97,.22)
const PAD_WAY:=Vector3(-.95,0.,-.30)       # how her fingers lie across it

static func _to_him(cast,s:float)->void:
    var step:=over_there()
    var yaw:=step.yaw_at(s)
    var ride:=step.carriage(s)
    var bow:Vector3=Keys.at([[.26,Vector3.ZERO],[.60,Vector3(21.,8.,2.)],[TOUCH,Vector3(43.,14.,4.)],[SEAT,Vector3(47.,15.,5.)]],s)
    Stage.trunk(cast,step.hips(s),yaw,ride[0]+bow*.28,ride[1]+bow*.70,ride[2]+bow)
    Stage.head(cast,yaw,Stage.gaze(cast,yaw,[[0.,Vector3(1.52,.84,2.18)]],s))
    step.legs(cast,s)
    var own:=step.pump(s).lerp(Vector3(34.,24.,66.),smoothstep(.22,.56,s))
    Stage.loose(cast,own.x,own.y,own.z)
    var w:=smoothstep(.38,.74,s)
    if w>0.:
        var from:=Stage.arm(cast)
        Yard.palm_on(cast,PAD,PAD_UP,PAD_WAY,Keys.at([[.38,.26],[TOUCH,0.,"hit"]],s))
        Stage.ease_arm(cast,from,w)
    Stage.fingers(cast,.8*smoothstep(.5,.85,s))

# --- the shove --------------------------------------------------------------------
const DRIVE:=[[SEAT-.10,Vector3(.812,.735,2.676)],[SEAT,Vector3(.800,.730,2.620)],[SEAT+.20,Vector3(.778,.724,2.525)],[SEAT+.38,Vector3(.742,.736,2.362)],[OVER,Vector3(.712,.752,2.215)],
    [SEAT+.66,Vector3(.690,.780,2.110)],[SEAT+.86,Vector3(.674,.808,2.045)],[SEAT+1.18,Vector3(.668,.828,2.025)]]
const DRIVE_TURN:=[[SEAT,6.],[OVER,9.],[SEAT+.80,4.],[SEAT+1.18,-3.]]
const DRIVE_FEET:=[["R",-9.,SEAT+.24,{"at":Vector3(.955,0.,3.190),"yaw":2.,"peel":46.}],["L",-9.,SEAT+.58,{"at":Vector3(.560,0.,2.730),"yaw":12.,"peel":40.}],
    ["R",SEAT+.50,9.,{"at":Vector3(.888,0.,2.200),"yaw":0.,"lift":.05}],["L",SEAT+.88,9.,{"at":Vector3(.475,0.,1.985),"yaw":12.,"lift":.05}]]
static var _drive

static func shove()->Footwork:
    if _drive==null:
        _drive=Footwork.new(DRIVE,DRIVE_TURN,[[0.,0.]],DRIVE_FEET,.190)
        _drive.bob=.3
    return _drive

const PUSH:=Vector3(.448,.694,-.030)
const PUSH_WAY:=Vector3(-.30,0.,-.95)
static func _shove(cast,s:float)->void:
    var step:=shove()
    var yaw:=step.yaw_at(s)
    var seat:Vector3=Keys.at([[SEAT,Vector3(13.,3.,0.)],[SEAT+.20,Vector3(16.,4.,0.)],[OVER,Vector3(13.,5.,0.)],[SEAT+.80,Vector3(6.,1.,0.)],[SEAT+1.18,Vector3(2.,0.,0.)]],s)
    var lean:Vector3=Keys.at([[SEAT,Vector3(47.,8.,0.)],[SEAT+.20,Vector3(54.,12.,1.)],[SEAT+.38,Vector3(54.,18.,1.)],[OVER,Vector3(50.,24.,0.)],[SEAT+.64,Vector3(39.,22.,0.)],[SEAT+.88,Vector3(18.,8.,0.)],[SEAT+1.18,Vector3(9.,1.,0.)]],s)
    Stage.sit(cast,step.hips(s),yaw,seat,lean)
    Stage.head(cast,yaw,Stage.gaze(cast,yaw,[[SEAT,Yard.on_him(cast,Vector3(.1,.8,.1))]],s))
    step.legs(cast,s)
    var own:Vector3=Keys.at([[OVER,Vector3(76.,20.,34.)],[OVER+.22,Vector3(46.,22.,78.)],[OVER+.42,Vector3(24.,22.,72.)],[SEAT+1.18,Vector3(9.,20.,38.)]],s)
    Stage.loose(cast,own.x,own.y,own.z)
    var w:=1.-smoothstep(OVER-.09,OVER+.20,s)
    if w>0.:
        var from:=Stage.arm(cast)
        Yard.palm_on(cast,PUSH,PAD_UP,PUSH_WAY,Keys.at([[OVER-.13,0.],[OVER-.02,.08],[OVER+.08,.17],[OVER+.20,.30]],s))
        Stage.ease_arm(cast,from,w)
    Stage.fingers(cast,.85-.6*smoothstep(OVER+.1,SEAT+1.,s))

# --- the lashing ---------------------------------------------------------------------
# Her own back and elbow hide the hand. Twice it goes in, round and under, and
# twice she draws the turn home: first with the arm, then with all her weight.
const FIRST:=TIE+1.02
const SECOND:=TIE+2.26
const TO_KNOT:=-100.
const KNEEL:=[[TIE,Vector3(0.046,.790,.420)],[TIE+.46,Vector3(0.034,.794,.436)],[TIE+.92,Vector3(0.060,.782,.424)],[FIRST,Vector3(0.060,.780,.424)],[FIRST+.27,Vector3(-0.012,.768,.406)],
    [FIRST+.46,Vector3(-0.020,.764,.404)],[TIE+1.86,Vector3(0.048,.790,.424)],[TIE+2.16,Vector3(0.064,.780,.428)],[SECOND,Vector3(0.064,.778,.428)],[SECOND+.30,Vector3(-0.058,.752,.400)],
    [SECOND+.56,Vector3(-0.070,.747,.397)],[BIND,Vector3(-0.040,.780,.402)]]
const AT_IT:=[["L",-9.,99.,{"at":Vector3(0.098,0.,.225),"yaw":-96.}],["R",-9.,TIE+1.74,{"at":Vector3(-0.067,0.,.632),"yaw":-112.,"peel":16.}],
    ["R",TIE+1.98,99.,{"at":Vector3(-0.170,0.,.622),"yaw":-116.,"lift":.03,"strike":3.}]]
const BACK_BENT:=[[TIE,Vector3(33.,6.,2.)],[TIE+.24,Vector3(37.,11.,5.)],[TIE+.48,Vector3(30.,3.,-3.)],[TIE+.74,Vector3(37.,9.,2.)],[FIRST,Vector3(38.,12.,4.)],[FIRST+.27,Vector3(16.,-12.,7.),"hit"],
    [FIRST+.46,Vector3(13.,-15.,8.)],[TIE+1.76,Vector3(34.,8.,-1.)],[TIE+2.02,Vector3(33.,2.,-4.)],[SECOND,Vector3(41.,14.,4.)],[SECOND+.30,Vector3(4.,-17.,9.),"hit"],[SECOND+.56,Vector3(0.,-20.,10.)],[BIND,Vector3(12.,-8.,4.)]]
# Her arm: forward, away from the ribs, elbow.
const WORKS:=[[TIE,Vector3(48.,17.,62.)],[TIE+.20,Vector3(60.,12.,38.)],[TIE+.42,Vector3(42.,27.,84.)],[TIE+.62,Vector3(54.,20.,54.)],[TIE+.82,Vector3(62.,11.,34.)],[FIRST,Vector3(60.,12.,36.)],
    [FIRST+.27,Vector3(-14.,23.,100.),"hit"],[FIRST+.46,Vector3(-19.,24.,104.)],[TIE+1.78,Vector3(58.,12.,40.)],[TIE+1.96,Vector3(44.,26.,78.)],[TIE+2.14,Vector3(62.,12.,34.)],[SECOND,Vector3(61.,12.,35.)],
    [SECOND+.30,Vector3(-28.,27.,108.),"hit"],[SECOND+.56,Vector3(-33.,29.,112.)],[BIND,Vector3(-6.,22.,82.)]]
static var _braced

static func braced()->Footwork:
    if _braced==null:_braced=Footwork.new(KNEEL,[[TIE,TO_KNOT]],[[0.,0.]],AT_IT,.20)
    return _braced

## A strain that does not hold quite still.
static func strain(s:float)->float:
    var w:=smoothstep(FIRST+.16,FIRST+.30,s)*(1.-smoothstep(FIRST+.44,FIRST+.56,s))*.6+smoothstep(SECOND+.18,SECOND+.34,s)*(1.-smoothstep(SECOND+.56,SECOND+.70,s))
    return w*sin(s*71.)

static func _lash(cast,s:float)->void:
    var step:=braced()
    var yaw:=step.yaw_at(s)
    var bent:Vector3=Keys.at(BACK_BENT,s)+Vector3(.35,.25,.3)*strain(s)
    var hips:Vector3=Keys.at(KNEEL,s)
    Stage.trunk(cast,hips,yaw,Vector3(bent.x*.30,bent.y*.25,-bent.z*.25),bent*.70,bent)
    Stage.head(cast,yaw,Stage.gaze(cast,yaw,[[TIE,Vector3(.60,.62,.66)],[SECOND+.62,Vector3(.60,.62,.66)],[BIND+.1,Vector3(1.10,.98,.88)]],s))
    step.legs(cast,s)
    var arm:Vector3=Keys.at(WORKS,s)
    Stage.loose(cast,arm.x,arm.y,arm.z+.5*strain(s))
    Stage.fingers(cast,0.)

# --- she tries it by the rail ----------------------------------------------------------
const HELD:=BIND+.62
const LET:=BIND+1.88
const PULLS:=[BIND+.86,BIND+1.28]
static func fingers(s:float)->float:
    if s<BIND:return 0.
    if s<BIND+1.5:return Keys.at([[BIND,Yard.SLACK],[BIND+.30,Yard.OPEN],[HELD-.10,Yard.OPEN],[HELD+.04,Yard.HELD]],s)
    return Keys.at([[LET,Yard.HELD],[LET+.16,Yard.OPEN]],s)

## What the frame gives when she draws a turn tight or shakes it: metres
## towards her, and degrees it tips up on that side.
static func give(s:float)->Transform3D:
    var d:=.006*_draw(s,FIRST+.10,.40)+.011*_draw(s,SECOND+.10,.56)
    var out:=Transform3D(Basis.IDENTITY,Stage.facing(TO_KNOT)*Vector3(0.,0.,d))
    var up:=.55*_draw(s,PULLS[0],.24)+.95*_draw(s,PULLS[1],.34)
    var seat:=Yard.seat()
    var far:=seat*Vector3(.45,0.,.5)
    var tip:=Basis(seat.basis.z,-deg_to_rad(up))
    return out*Transform3D(tip,far-tip*far)

static func _draw(s:float,from:float,hold:float)->float:
    return smoothstep(from,from+.12,s)*(1.-smoothstep(from+hold,from+hold+.13,s))+Keys.settle(s,from+hold+.10,.12,.16,.07)

static func seat(s:float)->Transform3D:
    return give(s)*Yard.seat()

static func _try_it(cast,s:float)->void:
    var frame:=seat(s)
    var rail:=frame*Board.BACK_RAIL
    var pull:=_draw(s,PULLS[0],.24)*.7+_draw(s,PULLS[1],.34)
    Stage.trunk(cast,Vector3(.205-.012*pull,.815-.010*pull,1.112+.030*pull),-18.,Vector3(3.-3.*pull,0.,0.),Vector3(9.-6.*pull,-2.*pull,0.),Vector3(14.-9.*pull,-4.-4.*pull,0.))
    Stage.head(cast,-18.,Stage.toward(cast,-18.,Vector3(.60,.60,.78)))
    Stage.legs(cast,Stage.planted(Vector3(-.034,0.,1.000),2.),Stage.planted(Vector3(.390,0.,1.190),-14.))
    var off:Vector3=Keys.at([[BIND,Vector3(-.21,.10,-.02)],[BIND+.30,Vector3(-.10,.075,0.)],[HELD-.10,Vector3(-.012,.012,0.)],[HELD,Vector3.ZERO,"hit"],[LET+.08,Vector3.ZERO],[LET+.26,Vector3(-.004,.040,0.)],[LET+.40,Vector3(.004,.006,0.),"hit"],[BIND+2.6,Vector3(.004,.008,0.)]],s)
    Yard.arm_to(cast,rail,(frame.basis*Board.BACK_AXIS).normalized(),Keys.at([[BIND,22.],[HELD,8.],[PULLS[1]+.1,2.],[LET,8.],[LET+.24,15.],[LET+.40,7.]],s),off,0.,Vector3.ZERO)

static func pose(cast,t:float)->void:
    var s:=clock(t)
    var j:=jolt(s)
    Yard.asleep(cast,j,.8*absf(j.z))
    if s<SEAT:_to_him(cast,s)
    elif s<TIE:_shove(cast,s)
    elif s<BIND:_lash(cast,s)
    else:_try_it(cast,s)
    cast.grip_world=Stage.bone(cast,&"Hand_R").to_global(cast.GRIP)
