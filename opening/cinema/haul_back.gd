## 13BackToPile to 13Join. She leaves the plate where it lies and runs back for
## the tall panel. It is lower than the plate's rail was and it has her bend:
## one heave that only shifts it, one that brings it out, and then backwards
## over the yard with it. At the plate the lower edge stops, she keeps pulling
## and it stands up towards her; she lifts it that last hand's breadth and lets
## it drop on its hooks. The panel goes first; the hand is on its rail and the
## body hangs from the hand. Seconds run from the 13BackToPile cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Yard=preload("res://opening/cinema/haul_set.gd")
const Board=preload("res://opening/cinema/recover_l_board.gd")
const Come=preload("res://opening/cinema/haul_run.gd")
const CUT:=94.271325581
const LAST:=94.278
const HEAP:=1.310            # 13ScrapBack
const DRAG:=4.000            # 13CarryBack
const JOIN:=5.720            # 13Join
const TAKE:=HEAP+.340        # the hand is on the rail
const SHUT:=HEAP+.520        # and round it
const TUG:=HEAP+.800         # a first heave
const HEAVE:=HEAP+1.300      # the one that brings it out
const RISE:=JOIN+.120        # it begins to stand up
const DROP:=JOIN+1.660       # it hangs on its hooks
const LET:=JOIN+1.720        # the fingers open
const LAST_S:=7.870

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Yard.clock(t,CUT)

# --- the panel -----------------------------------------------------------------
const LOW:=20.               # degrees it slopes while it is dragged
const UP:=[[RISE,LOW],[JOIN+.40,29.],[JOIN+.70,42.],[JOIN+1.00,62.],[JOIN+1.25,78.],[JOIN+1.42,87.],[JOIN+1.50,90.]]
const LIFT:=[[JOIN+1.12,0.],[JOIN+1.34,.050],[JOIN+1.50,.104],[JOIN+1.56,.104],[DROP,Yard.HOOKED,"hit"]]
const YAW:=[[HEAVE,34.1],[HEAVE+.55,31.],[DRAG,27.]]
const YAW_ON:=[[DRAG,22.],[DRAG+.8,17.],[DRAG+1.5,12.612]]
static var _out:=[]
static var _on:=[]

## The middle of its rail while it lies.
static func rail(s:float)->Vector3:
    if _out.is_empty():
        var here:Vector3=Yard.back_in_heap()*Board.BACK_RAIL
        var there:Vector3=Yard.raised(LOW)*Board.BACK_RAIL
        _out=[[TUG,here],[TUG+.16,here+Vector3(-.004,.012,.034),"hit"],[HEAVE,here+Vector3(-.004,.012,.034)],
            [HEAVE+.20,here+Vector3(-.012,.026,.236)],[HEAVE+.42,here+Vector3(-.018,.036,.408)],[HEAVE+.64,here+Vector3(-.022,.030,.440)],
            [HEAVE+.88,here+Vector3(-.034,.052,.556)],[HEAVE+1.12,here+Vector3(-.040,.040,.592)],[DRAG,here+Vector3(-.050,.046,.640)]]
        _on=[[DRAG,Vector3(.455,.704,-.950)],[DRAG+.10,Vector3(.452,.706,-.925)],[DRAG+.30,Vector3(.438,.718,-.760)],[DRAG+.56,Vector3(.432,.700,-.728)],
            [DRAG+.80,Vector3(.406,.716,-.540)],[DRAG+1.06,Vector3(.400,.698,-.505)],[DRAG+1.30,Vector3(.356,.712,-.318)],[DRAG+1.50,there],[JOIN,there]]
    return Keys.at(_on if s>=DRAG else _out,s)

static func panel(s:float)->Transform3D:
    var heap:=Yard.back_in_heap()
    if s<=TUG:return heap
    if s>=RISE:return Yard.raised(Keys.at(UP,s),Keys.at(LIFT,s)) if s<DROP else Yard.seat()
    var held:=rail(s)
    var out:=Yard.slid(held,Keys.at(YAW_ON if s>=DRAG else YAW,s))
    # In the heap it lies on scrap, not on its own edge.
    var w:=smoothstep(HEAVE,HEAVE+.55,s)
    if w<1.:
        var turn:=Basis(heap.basis.get_rotation_quaternion().slerp(out.basis.get_rotation_quaternion(),w))
        return Transform3D(turn,held-turn*Board.BACK_RAIL)
    return out

## The bent lid that lies on it. Its far corner is caught in the heap: it rides
## up on the panel's end, tips back as that passes under its middle, and drops
## flat once the panel is gone. [s, metres to her, metres up, degrees far side up]
const LID:=[[TUG,Vector3.ZERO],[TUG+.16,Vector3(.024,.010,0.)],[TUG+.30,Vector3(.030,.012,0.)],[HEAVE+.02,Vector3(.030,.012,0.)],[HEAVE+.12,Vector3(.030,.036,.7)],[HEAVE+.22,Vector3(.027,.068,2.3)],
    [HEAVE+.42,Vector3(.017,.137,6.6)],[HEAVE+.62,Vector3(.017,.152,7.1)],[HEAVE+.77,Vector3(.019,.200,6.1)],[HEAVE+.87,Vector3(.027,.231,2.3)],[HEAVE+1.02,Vector3(.039,.219,-8.2)],[HEAVE+1.13,Vector3(.033,.204,-18.)],
    [HEAVE+1.28,Vector3(-.011,.160,-34.),"hit"],[HEAVE+1.38,Vector3(-.034,.147,-34.1)],[HEAVE+1.48,Vector3(-.041,.117,-31.1)],[HEAVE+1.98,Vector3(-.016,.067,-25.3)],[HEAVE+2.08,Vector3(-.010,.040,-22.3)],
    [HEAVE+2.18,Vector3(.007,-.055,-12.)],[HEAVE+2.27,Vector3(.015,-.161,-.8),"hit"]]
const LID_AT:=Vector3(1.422,.279,-1.973)
const LID_TURN:=Vector3(1.781,.662,.037)
## Loose pieces of the heap by their number there.
static func lids(s:float)->Dictionary:
    var w:Vector3=Keys.at(LID,s)
    var lid:=Transform3D(Basis(Vector3.RIGHT,deg_to_rad(w.z))*Basis.from_euler(LID_TURN),LID_AT+Vector3(0.,w.y,w.x))
    return {2:lid,3:lid*Transform3D(Basis(Vector3(.94,.34,0.),Vector3(0.,0.,-1.),Vector3(-.34,.94,0.)).orthonormalized(),Vector3(.13,.17,-.092))}

## On the clock of the finger clip.
static func fingers(s:float)->float:
    return Keys.at([[HEAP+.02,Yard.SLACK],[HEAP+.24,Yard.OPEN],[TAKE,Yard.OPEN],[SHUT,Yard.HELD],[LET-.02,Yard.HELD],[LET+.10,Yard.OPEN],[LET+.30,Yard.SLACK]],s)

# --- the run back ----------------------------------------------------------------
const RUN_PATH:=[[-.20,Vector3(.292,.850,1.810)],[0.,Vector3(.285,.858,1.350)],[.30,Vector3(.280,.860,.630)],[.60,Vector3(.290,.858,-.080)],[.82,Vector3(.310,.850,-.520)],
    [1.02,Vector3(.332,.822,-.800)],[1.20,Vector3(.348,.796,-.965)],[HEAP,Vector3(.355,.790,-1.028)],[HEAP+.20,Vector3(.361,.784,-1.078)],[HEAP+.50,Vector3(.363,.776,-1.092)]]
const RUN_TURN:=[[.60,0.],[.90,3.],[1.31,10.],[HEAP+.3,10.]]
const RUN_GAIT:=[[.78,1.],[1.02,0.]]
const LEFT:=Vector3(.128,0.,-1.225)
const RIGHT:=Vector3(.585,0.,-1.020)
const RUN_FEET:=[["R",-.16,.07,{"at":Vector3(.440,0.,1.440)}],["L",.15,.37,{"at":Vector3(.120,0.,.850)}],["R",.45,.67,{"at":Vector3(.440,0.,.130)}],["L",.75,.98,{"at":Vector3(.110,0.,-.490),"yaw":4.}],
    ["R",1.03,9.,{"at":RIGHT,"yaw":2.,"strike":14.}],["L",1.33,9.,{"at":LEFT,"yaw":20.,"strike":8.,"lift":.05,"arc":.06}]]
static var _run

static func run()->Footwork:
    if _run==null:_run=Footwork.new(RUN_PATH,RUN_TURN,RUN_GAIT,RUN_FEET,.190)
    return _run

# --- the haul ----------------------------------------------------------------------
const FACE:=[[HEAP,10.],[HEAVE,9.],[DRAG,6.]]
const FACE_ON:=[[DRAG,3.],[DRAG+.9,-1.],[JOIN,-4.],[JOIN+1.5,-8.],[JOIN+1.74,-10.],[LAST_S,-24.]]
const SEAT:=[[HEAP,Vector3(4.,0.,0.)],[TAKE,Vector3(6.,1.,0.)],[HEAP+.56,Vector3(5.,1.,0.)],[TUG-.04,Vector3(-6.,1.,-1.)],[TUG+.16,Vector3(-9.,0.,-1.)],[TUG+.34,Vector3(-7.,1.,0.)],
    [HEAVE-.04,Vector3(-7.,2.,0.)],[HEAVE+.20,Vector3(-14.,-1.,-1.)],[HEAVE+.40,Vector3(-13.,0.,-1.)],[HEAVE+.62,Vector3(-7.,1.,0.)],[HEAVE+.86,Vector3(-12.,-1.,1.)],[HEAVE+1.10,Vector3(-6.,1.,0.)],[DRAG,Vector3(-10.,0.,-1.)]]
const LEAN:=[[HEAP,Vector3(22.,4.,0.)],[TAKE,Vector3(44.,12.,2.)],[HEAP+.56,Vector3(43.,12.,2.)],[TUG-.04,Vector3(24.,9.,0.)],[TUG+.16,Vector3(17.,6.,-2.)],[TUG+.34,Vector3(20.,9.,0.)],
    [HEAVE-.04,Vector3(26.,13.,0.)],[HEAVE+.20,Vector3(5.,2.,-3.)],[HEAVE+.40,Vector3(4.,4.,-2.)],[HEAVE+.62,Vector3(17.,9.,0.)],[HEAVE+.86,Vector3(5.,3.,2.)],[HEAVE+1.10,Vector3(17.,9.,0.)],[DRAG,Vector3(6.,4.,-2.)]]
const SEAT_ON:=[[DRAG,Vector3(-6.,1.,0.)],[DRAG+.22,Vector3(-12.,-1.,-1.)],[DRAG+.50,Vector3(-6.,1.,0.)],[DRAG+.72,Vector3(-12.,-1.,1.)],[DRAG+1.00,Vector3(-6.,1.,0.)],[DRAG+1.22,Vector3(-11.,-1.,-1.)],[DRAG+1.50,Vector3(-6.,1.,0.)],
    [JOIN+.10,Vector3(-6.,1.,0.)],[JOIN+.40,Vector3(-11.,0.,0.)],[JOIN+.80,Vector3(-9.,0.,0.)],[JOIN+1.20,Vector3(-4.,0.,0.)],[JOIN+1.50,Vector3(-3.,0.,0.)],[LAST_S,Vector3(0.,0.,0.)]]
const LEAN_ON:=[[DRAG,Vector3(18.,8.,0.)],[DRAG+.22,Vector3(4.,1.,-3.)],[DRAG+.50,Vector3(18.,9.,0.)],[DRAG+.72,Vector3(4.,1.,3.)],[DRAG+1.00,Vector3(18.,9.,0.)],[DRAG+1.22,Vector3(5.,2.,-2.)],[DRAG+1.50,Vector3(19.,9.,0.)],
    [JOIN+.10,Vector3(20.,9.,0.)],[JOIN+.40,Vector3(-2.,3.,-2.)],[JOIN+.80,Vector3(-9.,0.,1.)],[JOIN+1.20,Vector3(-3.,2.,0.)],[JOIN+1.50,Vector3(1.,4.,-1.)],[DROP,Vector3(9.,8.,1.)],[LET+.06,Vector3(8.,7.,1.)],[LAST_S,Vector3(4.,-10.,0.)]]
const PATH:=[[HEAP,Vector3(.355,.790,-1.028)],[HEAP+.20,Vector3(.361,.784,-1.078)],[TAKE,Vector3(.363,.778,-1.092)],[HEAP+.56,Vector3(.362,.774,-1.090)],[TUG-.04,Vector3(.350,.730,-1.082)],[TUG+.16,Vector3(.340,.702,-1.074)],[TUG+.34,Vector3(.344,.722,-1.072)],
    [HEAVE-.04,Vector3(.342,.712,-1.088)],[HEAVE+.20,Vector3(.300,.708,-.960)],[HEAVE+.42,Vector3(.248,.722,-.834)],[HEAVE+.64,Vector3(.218,.750,-.770)],[HEAVE+.88,Vector3(.186,.738,-.684)],[HEAVE+1.12,Vector3(.166,.756,-.630)],[DRAG,Vector3(.150,.750,-.556)]]
const PATH_ON:=[[DRAG,Vector3(.056,.762,-.645)],[DRAG+.10,Vector3(.053,.756,-.609)],[DRAG+.24,Vector3(.044,.748,-.532)],[DRAG+.50,Vector3(.032,.764,-.440)],[DRAG+.72,Vector3(.014,.750,-.330)],[DRAG+1.00,Vector3(-.004,.764,-.240)],[DRAG+1.22,Vector3(-.036,.752,-.166)],[DRAG+1.50,Vector3(-.066,.762,-.064)],[JOIN,Vector3(-.070,.762,-.044)],
    [JOIN+.12,Vector3(-.068,.758,-.036)],[JOIN+.40,Vector3(-.036,.750,.080)],[JOIN+.70,Vector3(.030,.760,.400)],[JOIN+1.00,Vector3(.098,.774,.710)],[JOIN+1.25,Vector3(.146,.788,.920)],[JOIN+1.50,Vector3(.172,.802,1.030)],[DROP,Vector3(.180,.790,1.042)],[LET+.06,Vector3(.184,.796,1.046)],[LAST_S,Vector3(.202,.824,1.110)]]
const BACK:={"peel":-8.,"strike":-10.,"lift":.040}
static var _tug
static var _walk

static func _foot(x:float,z:float,yaw:float,more:={})->Dictionary:
    return {"at":Vector3(x,0.,z),"yaw":yaw}.merged(BACK).merged(more,true)

static func tug()->Footwork:
    if _tug==null:
        _tug=Footwork.new(PATH,FACE,[[0.,0.]],[["L",-9.,HEAVE+.44,_foot(LEFT.x,LEFT.z,20.)],["R",-9.,HEAP+.60,_foot(RIGHT.x,RIGHT.z,2.)],
            ["R",HEAP+.80,HEAVE+.88,_foot(.490,-.740,2.)],["L",HEAVE+.68,9.,_foot(-.010,-.620,10.)],["R",HEAVE+1.14,9.,_foot(.380,-.430,2.)]],.194)
        _tug.bob=0.
        _tug.sway=.6
    return _tug

static func walk()->Footwork:
    if _walk==null:
        _walk=Footwork.new(PATH_ON,FACE_ON,[[0.,0.]],[["R",-9.,DRAG+.22,_foot(.262,-.665,1.)],["L",-9.,DRAG-.24,_foot(-.160,-.845,8.)],
            ["L",DRAG+.02,DRAG+.72,_foot(-.178,-.455,8.)],["R",DRAG+.50,DRAG+1.22,_foot(.222,-.262,-2.)],
            ["L",DRAG+1.00,JOIN+.36,_foot(-.244,-.060,4.)],["R",DRAG+1.50,JOIN+.68,_foot(.150,.140,-4.)],
            ["L",JOIN+.62,JOIN+1.00,_foot(-.168,.470,2.)],["R",JOIN+.94,JOIN+1.32,_foot(.312,.870,-8.)],
            ["L",JOIN+1.26,9.,_foot(-.034,1.000,2.)],["R",JOIN+1.56,9.,_foot(.390,1.190,-14.)]],.194)
        _walk.bob=0.
        _walk.sway=.6
    return _walk

static func step(s:float)->Footwork:
    return walk() if s>=DRAG else tug()

## [hips, facing, pelvis lean, chest lean] of the haul.
static func body(s:float)->Array:
    var on:=s>=DRAG
    var way:=step(s)
    return [way.hips(s),way.yaw_at(s),Keys.at(SEAT_ON if on else SEAT,s),Keys.at(LEAN_ON if on else LEAN,s)]

## [middle of the rail, along it from the thumb to the little finger]
static func grip(s:float)->Array:
    var it:=panel(s)
    return [it*Board.BACK_RAIL,(it.basis*Board.BACK_AXIS).normalized()]

static func pose(cast,t:float)->void:
    var s:=clock(t)
    Yard.asleep(cast)
    Stage.fingers(cast,0.)
    var rod:=grip(s)
    if s<HEAP:_return(cast,s,rod[0])
    else:_haul(cast,s,rod[0],rod[1])
    cast.grip_world=Stage.bone(cast,&"Hand_R").to_global(cast.GRIP)

static func _return(cast,s:float,point:Vector3)->void:
    var way:=run()
    var yaw:=way.yaw_at(s)
    var ride:=way.carriage(s)
    var bow:Vector3=Keys.at([[.92,Vector3.ZERO],[1.14,Vector3(6.,1.,0.)],[HEAP,Vector3(17.,3.,0.)]],s)
    Stage.trunk(cast,way.hips(s),yaw,ride[0]+bow*.18,ride[1]+bow*.69,ride[2]+bow)
    Stage.head(cast,yaw,Stage.gaze(cast,yaw,[[0.,Vector3(.60,.75,-1.7)],[1.,point]],s))
    way.legs(cast,s)
    var arm:=way.pump(s).lerp(Come.READY,smoothstep(.88,1.24,s))
    Stage.loose(cast,arm.x,arm.y,arm.z)

# Metres the open hand still is from its grip: back along the fingers and above.
const COME:=[[HEAP,Vector3(-.15,.24,0.)],[HEAP+.22,Vector3(-.050,.110,0.)],[TAKE,Vector3.ZERO,"hit"],[LET,Vector3.ZERO],[LET+.14,Vector3(-.020,.080,0.)],[LET+.42,Vector3(-.12,.20,0.)]]
static func _haul(cast,s:float,point:Vector3,way:Vector3)->void:
    var b:=body(s)
    Stage.sit(cast,b[0],b[1],b[2],b[3])
    if s>=TAKE and s<LET+.05:Yard.leash(cast,Yard.on_rail(cast,point,way).origin)
    var ahead:=point+Vector3(.05,-.15,-.35)
    Stage.head(cast,b[1],Stage.gaze(cast,b[1],[[HEAP,point],[HEAVE+.1,point],[HEAVE+.6,ahead],[DRAG,ahead],[JOIN+.2,ahead],[JOIN+.9,point+Vector3(.2,.10,-.35)],[JOIN+1.42,point+Vector3(.28,-.30,-.2)],[DROP+.06,point+Vector3(.28,-.30,-.2)],[LAST_S,Vector3(1.45,.70,1.9)]],s))
    step(s).legs(cast,s)
    var off:Vector3=Keys.at(COME,s)
    var raise:float=Keys.at([[HEAP,22.],[TAKE,12.],[TUG,6.],[JOIN,6.],[JOIN+.8,10.],[LET,14.],[LET+.4,24.]],s)
    var free:=1.-smoothstep(HEAP-.02,HEAP+.28,s) if s<TUG else smoothstep(LET+.10,LET+.40,s)
    Yard.arm_to(cast,point,way,raise,off,free,Come.READY)
