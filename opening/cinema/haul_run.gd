## 13R, 13Look and 13Pile. She comes back to him at a run and has to throw her
## weight back to stop beside him; she bends to the lowered face, lays her palm
## on his brow and listens. Then she knows what she needs, and she is off to
## the heap. Seconds run from the 13R cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Yard=preload("res://opening/cinema/haul_set.gd")
const CUT:=92.55
const LAST:=94.266875969
const LOOK:=2.280
const PILE:=4.554

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Yard.clock(t,CUT)

# --- 13R ---------------------------------------------------------------------
const RUN_PATH:=[[-.40,Vector3(-4.685,.862,-.145)],[0.,Vector3(-3.354,.862,.404)],[.45,Vector3(-1.857,.862,1.021)],[.86,Vector3(-.493,.858,1.584)],
    [1.00,Vector3(-.082,.838,1.753)],[1.16,Vector3(.255,.794,1.892)],[1.32,Vector3(.450,.768,1.973)],[1.50,Vector3(.510,.784,1.992)],
    [1.90,Vector3(.545,.796,1.962)],[LOOK,Vector3(.578,.780,1.940)]]
const RUN_TURN:=[[.90,-112.4],[1.22,-107.],[1.60,-97.],[2.0,-91.],[LOOK,-90.]]
const RUN_GAIT:=[[.84,1.],[1.10,0.]]
const RUN_FEET:=[["L",-.04,.17],["R",.28,.48],["L",.60,.80],
    ["R",.90,1.36,{"at":Vector3(.000,0.,1.949),"yaw":-116.,"strike":20.,"peel":26.}],
    ["L",1.20,9.,{"at":Vector3(.590,0.,1.744),"yaw":-88.,"strike":16.,"lift":.07}],
    ["R",1.72,9.,{"at":Vector3(.300,0.,2.130),"yaw":-100.,"strike":6.,"lift":.05}]]
static var _run

static func steps()->Footwork:
    if _run==null:_run=Footwork.new(RUN_PATH,RUN_TURN,RUN_GAIT,RUN_FEET,.190)
    return _run

static func _arrive(cast,s:float)->void:
    var step:=steps()
    var yaw:=step.yaw_at(s)
    var ride:=step.carriage(s)
    var bow:Vector3=Keys.at([[.86,Vector3.ZERO],[1.06,Vector3(-4.,0.,0.)],[1.24,Vector3(3.,2.,0.)],[1.50,Vector3(17.,7.,2.)],[1.80,Vector3(30.,12.,4.)],[LOOK,Vector3(39.,16.,5.)]],s)
    Stage.trunk(cast,step.hips(s),yaw,ride[0]+bow*.36,ride[1]+bow*.75,ride[2]+bow)
    Stage.head(cast,yaw,Stage.gaze(cast,yaw,[[0.,FACE]],s))
    step.legs(cast,s)
    # The arm is flung forward by the stop, stays up and goes on to his brow.
    var arm:=step.pump(s).lerp(Keys.at([[1.10,Vector3(24.,29.,70.)],[1.34,Vector3(10.,27.,82.)],[1.70,Vector3(22.,27.,94.)]],s),smoothstep(.92,1.12,s))
    Stage.loose(cast,arm.x,arm.y,arm.z)
    var w:=smoothstep(1.42,2.0,s)
    if w>0.:
        var from:=Stage.arm(cast)
        _on_brow(cast,.30*(1.-smoothstep(1.5,LOOK+.45,s)))
        Stage.ease_arm(cast,from,w)
    Stage.fingers(cast,lerpf(0.,.85,smoothstep(1.7,LOOK,s)))

# --- 13Look ------------------------------------------------------------------
const FACE:=Vector3(1.560,.790,2.350)
const BROW:=Vector3(1.427,.980,2.184)      # where the palm lies on him
const BROW_UP:=Vector3(.100,.780,.620)

## off: metres still between the palm and his brow.
static func _on_brow(cast,off:float)->void:
    var up:=BROW_UP.normalized()
    var fingers:=Vector3(1.,0.,-.40).slide(up).normalized()
    var hand:=Basis(fingers,up,fingers.cross(up))
    Stage.hold(cast,Transform3D(hand,BROW+up*(.066+off*.6)-fingers*(.150+off*.8)))

static func _listen(cast,s:float)->void:
    var q:=s-LOOK
    var yaw:float=Keys.at([[1.55,-90.],[1.95,-81.],[2.27,-69.,"go"]],q)
    var turn:=smoothstep(1.62,2.27,q)
    var hips:Vector3=Keys.at([[0.,Vector3(.575,.782,1.940)],[.45,Vector3(.590,.768,1.934)],[1.0,Vector3(.594,.764,1.934)],[1.5,Vector3(.590,.768,1.930)],[1.95,Vector3(.550,.796,1.890)],[2.27,Vector3(.500,.800,1.800),"go"]],q)
    var chest:Vector3=Keys.at([[0.,Vector3(37.,15.,5.)],[.46,Vector3(46.,20.,7.)],[.95,Vector3(48.,20.,8.)],[1.45,Vector3(46.,19.,7.)],[1.85,Vector3(33.,17.,2.)],[2.27,Vector3(22.,22.,-3.)]],q)
    chest.x+=1.2*sin(TAU*(q-.5)/1.5)*smoothstep(.4,.8,q)*(1.-smoothstep(1.3,1.6,q))
    Stage.trunk(cast,hips,yaw,chest*.36,chest*.75,chest)
    Stage.head(cast,yaw,Stage.gaze(cast,yaw,[[0.,FACE],[1.50,FACE],[2.05,Vector3(.9,.8,-.6)]],q)+Keys.at([[0.,Vector3.ZERO],[.7,Vector3(0.,0.,9.)],[1.45,Vector3(0.,0.,9.)],[1.9,Vector3.ZERO]],q))
    Stage.legs(cast,Stage.planted(Vector3(.590,0.,1.744),-88.,12.*smoothstep(1.95,2.27,q)),Stage.swivelled(Vector3(.300,0.,2.130),-100.,20.*turn,24.*turn))
    Stage.loose(cast,lerpf(READY.x,-16.,smoothstep(1.62,2.10,q)),READY.y,READY.z)
    var rest:=Stage.arm(cast)
    _on_brow(cast,Keys.at([[0.,.155],[.45,0.,"hit"],[1.34,0.],[1.56,.10],[1.80,.27],[2.05,.40],[2.27,.44]],q))
    var w:=1.-smoothstep(1.72,2.18,q)
    if w<1.:Stage.ease_arm(cast,rest,w)
    Stage.fingers(cast,Keys.at([[0.,.85],[.40,.95],[1.45,.9],[2.0,.1]],q))

# --- 13Pile ------------------------------------------------------------------
const RAIL:=Vector3(1.000,.747,-.566)      # what she has seen in the heap
const READY:=Vector3(12.,31.,88.)           # the arm carried ready in front of her
const OFF_PATH:=[[-.12,Vector3(.520,.800,1.890)],[0.,Vector3(.500,.806,1.800)],[.20,Vector3(.475,.836,1.600)],[.50,Vector3(.452,.858,1.080)],[.80,Vector3(.441,.856,.440)],
    [1.06,Vector3(.432,.830,-.010)],[1.28,Vector3(.425,.792,-.225)],[1.52,Vector3(.420,.788,-.345)],[1.87,Vector3(.420,.785,-.386)]]
const OFF_TURN:=[[0.,-48.],[.12,-38.],[.28,-20.],[.45,-6.],[.62,0.],[.90,0.],[1.08,-7.],[1.30,-21.],[1.54,-34.],[1.87,-40.]]
const OFF_GAIT:=[[-.05,.4],[.16,1.],[.86,1.],[1.08,0.]]
const OFF_FEET:=[["L",-9.,-.12,{"at":Vector3(.590,0.,1.744),"yaw":-74.}],["R",-9.,.13,{"at":Vector3(.400,0.,2.100),"yaw":-62.,"peel":38.,"pivot":14.}],
    ["L",.10,.38,{"at":Vector3(.290,0.,1.545),"yaw":-22.,"pivot":10.}],["R",.46,.68,{"at":Vector3(.640,0.,1.030),"yaw":-1.}],["L",.76,.99,{"at":Vector3(.250,0.,.375),"yaw":0.,"arc":.10}],
    ["R",1.06,9.,{"at":Yard.RIGHT,"yaw":Yard.RIGHT_YAW,"strike":14.,"arc":.04}],
    ["L",1.42,9.,{"at":Yard.LEFT,"yaw":Yard.LEFT_YAW,"strike":8.,"lift":.05,"arc":.18}]]
static var _go

static func departure()->Footwork:
    if _go==null:_go=Footwork.new(OFF_PATH,OFF_TURN,OFF_GAIT,OFF_FEET,.190)
    return _go

static func _off(cast,s:float)->void:
    var q:=s-PILE
    var step:=departure()
    var yaw:=step.yaw_at(q)
    var ride:=step.carriage(q)
    var bow:Vector3=Keys.at([[0.,Vector3(4.,4.,-3.)],[.30,Vector3.ZERO],[1.08,Vector3.ZERO],[1.42,Vector3(12.,4.,0.)],[1.87,Vector3(25.,11.,-1.)]],q)
    Stage.trunk(cast,step.hips(q),yaw,ride[0]+bow*.18,ride[1]+bow*.69,ride[2]+bow)
    Stage.head(cast,yaw,Stage.gaze(cast,yaw,[[0.,Vector3(.9,.8,-.6)],[1.0,RAIL]],q))
    step.legs(cast,q)
    var arm:=READY.lerp(step.pump(q),smoothstep(.02,.34,q)).lerp(READY,smoothstep(.96,1.34,q))
    Stage.loose(cast,arm.x,arm.y,arm.z)
    Stage.fingers(cast,.5*smoothstep(1.3,1.87,q))

static func pose(cast,t:float)->void:
    var s:=clock(t)
    Yard.asleep(cast)
    if s<LOOK:_arrive(cast,s)
    elif s<PILE:_listen(cast,s)
    else:_off(cast,s)
    cast.grip_world=Stage.bone(cast,&"Hand_R").to_global(cast.GRIP)
