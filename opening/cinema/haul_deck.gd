## 13Scrap to 13SetDeck. She takes the blue plate by its rail, digs her heels
## in and hauls: once and it only gives a little, twice and it comes. She walks
## backwards with it, a step and a tug at a time, lets its edge down in front
## of Crate and draws it home against his treads. The plate goes first in this
## file; the hand is on its rail and the body hangs from the hand. Seconds run
## from the 13Scrap cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Yard=preload("res://opening/cinema/haul_set.gd")
const Board=preload("res://opening/cinema/recover_l_board.gd")
const Come=preload("res://opening/cinema/haul_run.gd")
const CUT:=94.266875969
const LAST:=94.271325581
const GRIP:=.757             # 13GripDeck
const PULL:=1.310            # 13PullDeck
const CARRY:=3.170           # 13CarryDeck
const SET:=5.380             # 13SetDeck
const SHUT:=1.080            # the fingers are round the rail
const HEAVE:=PULL+.86        # the plate comes out
const DOWN:=SET+.500         # its edge is on the ground
const HOME:=SET+.600         # and against his treads
const LET:=SET+.640          # the fingers open

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Yard.clock(t,CUT)

# --- the plate -----------------------------------------------------------------
const YAW:=[[HEAVE,-26.],[PULL+1.30,-24.],[CARRY,-21.]]
const YAW_ON:=[[CARRY,-10.],[CARRY+.9,0.],[CARRY+1.7,10.],[SET,12.],[DOWN,12.612]]
const TILT:=[[HEAVE,1.],[PULL+1.10,2.6],[PULL+1.40,.6],[CARRY,1.2]]
const TILT_ON:=[[CARRY,.2],[CARRY+.20,1.7],[CARRY+.50,-.2],[CARRY+.70,1.8],[CARRY+1.00,-.2],[CARRY+1.20,1.6],[CARRY+1.50,-.2],[CARRY+1.70,1.3],[SET,.2],[DOWN-.06,0.]]
static var _pull:=[]
static var _on:=[]
## The middle of its rail.
static func rail(s:float)->Vector3:
    if _pull.is_empty():
        var here:Vector3=Yard.deck_in_heap()*Board.DECK_RAIL
        var there:Vector3=Yard.seat()*Board.DECK_RAIL
        _pull=[[PULL+.23,here],[PULL+.41,here+Vector3(-.026,.010,.052),"hit"],[HEAVE,here+Vector3(-.026,.010,.052)],
            [PULL+1.06,here+Vector3(-.082,.006,.166)],[PULL+1.28,here+Vector3(-.142,-.010,.308)],[PULL+1.50,here+Vector3(-.166,-.018,.366)],[CARRY,Vector3(.802,.784,-.088)]]
        _on=[[CARRY,Vector3(.802,.778,.470)],[CARRY+.10,Vector3(.801,.780,.508)],[CARRY+.25,Vector3(.798,.796,.625)],[CARRY+.52,Vector3(.794,.780,.648)],
            [CARRY+.75,Vector3(.790,.794,.838)],[CARRY+1.02,Vector3(.787,.778,.870)],[CARRY+1.25,Vector3(.784,.790,1.062)],[CARRY+1.52,Vector3(.781,.774,1.084)],
            [CARRY+1.75,Vector3(.779,.780,1.254)],[CARRY+2.04,Vector3(.777,.762,1.288)],[SET,Vector3(.777,.748,1.308)],
            [SET+.26,Vector3(there.x,.636,there.z-.112)],[SET+.42,Vector3(there.x,.555,there.z-.088)],[DOWN,Vector3(there.x,there.y,there.z-.052),"hit"],[HOME,there,"hit"]]
    return Keys.at(_on if s>=CARRY else _pull,s)

static func deck(s:float)->Transform3D:
    var heap:=Yard.deck_in_heap()
    if s<=PULL+.23:return heap
    if s>=HOME:return Yard.seat()
    var held:=rail(s)
    var out:=Yard.dragged(held,Keys.at(YAW_ON if s>=CARRY else YAW,s),Keys.at(TILT_ON if s>=CARRY else TILT,s))
    # In the heap it lies on scrap, not on its own tail.
    var w:=smoothstep(HEAVE,PULL+1.34,s)
    if w<1.:
        var turn:=Basis(heap.basis.get_rotation_quaternion().slerp(out.basis.get_rotation_quaternion(),w))
        return Transform3D(turn,held-turn*Board.DECK_RAIL)
    return out

## Scrap that slides off it, on the clock of the heap.
static func heap(s:float)->float:
    return Keys.at([[PULL+.22,3.590],[PULL+.46,3.690],[HEAVE,3.700],[PULL+1.10,3.840],[PULL+1.70,4.200]],s)

## On the clock of the finger clip.
static func fingers(s:float)->float:
    return Keys.at([[.30,Yard.SLACK],[.68,Yard.OPEN],[.900,Yard.OPEN],[SHUT,Yard.HELD],[LET-.02,Yard.HELD],[LET+.10,Yard.OPEN],[LET+.30,Yard.SLACK]],s)

# --- the body --------------------------------------------------------------------
# Facing, pelvis lean and chest lean, all from the ground; the pelvis lies back
# with the pull and stays nearly level in a bow.
const BODY:=[[0.,Vector3(.420,.785,-.386)],[.45,Vector3(.416,.772,-.392)],[GRIP,Vector3(.412,.768,-.392)],[PULL-.10,Vector3(.406,.764,-.392)]]
const HAUL:=[[PULL,Vector3(.398,.772,-.378)],[PULL+.26,Vector3(.364,.724,-.352)],[PULL+.43,Vector3(.356,.706,-.362)],[PULL+.60,Vector3(.364,.718,-.368)],
    [HEAVE-.04,Vector3(.368,.706,-.386)],[PULL+1.06,Vector3(.336,.702,-.292)],[PULL+1.28,Vector3(.284,.714,-.146)],[PULL+1.52,Vector3(.262,.718,-.040)],[CARRY,Vector3(.258,.722,.052)]]
const FACE:=[[0.,-40.],[PULL,-38.],[HEAVE,-37.],[CARRY,-35.]]
const FACE_ON:=[[CARRY,-20.],[CARRY+.9,-15.],[CARRY+1.7,-10.],[SET,-8.],[SET+1.03,-4.]]
const SEAT:=[[0.,Vector3(4.,4.,0.)],[.42,Vector3(6.,6.,-1.)],[PULL-.10,Vector3(5.,6.,-1.)],[PULL,Vector3(2.,6.,-1.)],[PULL+.26,Vector3(-7.,5.,-1.)],[PULL+.43,Vector3(-13.,3.,-1.)],[PULL+.60,Vector3(-9.,5.,-1.)],
    [HEAVE-.04,Vector3(-9.,7.,-1.)],[PULL+1.06,Vector3(-16.,2.,-1.)],[PULL+1.28,Vector3(-15.,3.,-1.)],[PULL+1.52,Vector3(-9.,4.,-1.)],[CARRY,Vector3(-8.,4.,-1.)]]
const LEAN:=[[0.,Vector3(25.,11.,-1.)],[.42,Vector3(33.,17.,-2.)],[GRIP,Vector3(35.,18.,-2.)],[PULL-.10,Vector3(33.,18.,-2.)],
    [PULL,Vector3(21.,18.,-2.)],[PULL+.26,Vector3(3.,17.,-2.)],[PULL+.43,Vector3(-11.,11.,-3.)],[PULL+.60,Vector3(-3.,16.,-2.)],
    [HEAVE-.04,Vector3(7.,21.,-2.)],[PULL+1.06,Vector3(-16.,8.,-3.)],[PULL+1.28,Vector3(-17.,10.,-2.)],[PULL+1.52,Vector3(-8.,14.,-2.)],[CARRY,Vector3(-11.,13.,-2.)]]
const SEAT_ON:=[[CARRY,Vector3(-7.,2.,0.)],[CARRY+.24,Vector3(-11.,0.,-1.)],[CARRY+.50,Vector3(-6.,3.,0.)],[CARRY+.74,Vector3(-11.,0.,1.)],[CARRY+1.00,Vector3(-6.,3.,0.)],
    [CARRY+1.24,Vector3(-10.,0.,-1.)],[CARRY+1.50,Vector3(-6.,3.,0.)],[CARRY+1.74,Vector3(-9.,0.,1.)],[CARRY+2.04,Vector3(-5.,2.,0.)],[SET,Vector3(-3.,2.,0.)],[SET+.26,Vector3(2.,3.,0.)],[DOWN,Vector3(4.,3.,1.)],[LET+.02,Vector3(4.,3.,1.)],[SET+.86,Vector3(4.,2.,0.)],[SET+1.03,Vector3(5.,0.,0.)]]
const LEAN_ON:=[[CARRY,Vector3(-7.,1.,0.)],[CARRY+.24,Vector3(-15.,-3.,-3.)],[CARRY+.50,Vector3(-3.,5.,0.)],[CARRY+.74,Vector3(-14.,-2.,3.)],[CARRY+1.00,Vector3(-3.,6.,0.)],
    [CARRY+1.24,Vector3(-13.,0.,-3.)],[CARRY+1.50,Vector3(-2.,7.,0.)],[CARRY+1.74,Vector3(-11.,1.,2.)],[CARRY+2.04,Vector3(-1.,6.,0.)],[SET,Vector3(5.,7.,0.)],
    [SET+.26,Vector3(27.,10.,2.)],[DOWN,Vector3(43.,12.,4.)],[LET+.02,Vector3(43.,12.,4.)],[SET+.86,Vector3(33.,5.,1.)],[SET+1.03,Vector3(26.,-2.,0.)]]
const PULL_FEET:=[["L",-9.,PULL+1.20,{"at":Vector3(.390,0.,-.690),"yaw":-26.,"peel":-9.}],["R",-9.,PULL+1.60,{"at":Vector3(.360,0.,.060),"yaw":-44.,"peel":-7.}],
    ["L",PULL+1.52,9.,{"at":Vector3(.110,0.,-.285),"yaw":-30.,"strike":-9.,"lift":.055}],["R",PULL+1.92,9.,{"at":Vector3(.400,0.,.340),"yaw":-38.,"strike":-9.,"lift":.055}]]
const CARRY_PATH:=[[CARRY-.10,Vector3(.326,.762,.664)],[CARRY,Vector3(.328,.764,.700)],[CARRY+.10,Vector3(.330,.762,.724)],[CARRY+.24,Vector3(.335,.756,.806)],[CARRY+.50,Vector3(.342,.768,.922)],
    [CARRY+.74,Vector3(.347,.756,1.072)],[CARRY+1.00,Vector3(.349,.768,1.174)],[CARRY+1.24,Vector3(.346,.756,1.310)],[CARRY+1.50,Vector3(.340,.768,1.408)],[CARRY+1.74,Vector3(.334,.758,1.530)],[CARRY+2.04,Vector3(.330,.766,1.622)],
    [SET,Vector3(.329,.766,1.640)],[SET+.26,Vector3(.330,.752,1.640)],[DOWN,Vector3(.332,.730,1.620)],[LET+.02,Vector3(.332,.732,1.616)],[SET+.86,Vector3(.322,.766,1.590)],[SET+1.03,Vector3(.302,.792,1.530)]]
const BACK:={"peel":-8.,"strike":-10.,"lift":.040}
static var _tug
static var _walk

static func _foot(x:float,z:float,yaw:float,more:={})->Dictionary:
    return {"at":Vector3(x,0.,z),"yaw":yaw}.merged(BACK).merged(more,true)

static func tug()->Footwork:
    if _tug==null:
        _tug=Footwork.new(HAUL,FACE,[[0.,0.]],PULL_FEET,.190)
        _tug.bob=0.
        _tug.sway=0.
    return _tug

static func walk()->Footwork:
    if _walk==null:
        _walk=Footwork.new(CARRY_PATH,FACE_ON,[[0.,0.]],[["R",-9.,CARRY-.26,_foot(.600,.530,-18.)],["L",-9.,CARRY+.24,_foot(.150,.705,-17.)],
            ["R",CARRY+.05,CARRY+.74,_foot(.600,.875,-17.)],["L",CARRY+.54,CARRY+1.24,_foot(.148,1.110,-12.)],
            ["R",CARRY+1.04,CARRY+1.74,_foot(.588,1.345,-13.)],["L",CARRY+1.54,9.,_foot(.112,1.575,-7.)],
            ["R",CARRY+2.04,SET+1.12,_foot(.554,1.790,-12.,{"peel":34.})]],.194)
        _walk.bob=0.
        _walk.sway=.8
    return _walk

static func step(s:float)->Footwork:
    return walk() if s>=CARRY else tug()

## [hips, facing, pelvis lean, chest lean]
static func body(s:float)->Array:
    var on:=s>=CARRY
    return [Keys.at(BODY,s) if s<PULL else step(s).hips(s),step(s).yaw_at(s),Keys.at(SEAT_ON if on else SEAT,s),Keys.at(LEAN_ON if on else LEAN,s)]

## [middle of the rail, along it from the thumb to the little finger]
static func grip(s:float)->Array:
    var board:=deck(s)
    return [board*Board.DECK_RAIL,(board.basis*Board.DECK_AXIS).normalized()]

static func pose(cast,t:float)->void:
    var s:=clock(t)
    Yard.asleep(cast)
    var on:=s>=CARRY
    var b:=body(s)
    var yaw:float=b[1]
    Stage.sit(cast,b[0],yaw,b[2],b[3])
    var rod:=grip(s)
    var point:Vector3=rod[0]
    var way:Vector3=rod[1]
    if s>=.90 and s<LET+.05:Yard.leash(cast,Yard.on_rail(cast,point,way).origin)
    Stage.head(cast,yaw,Stage.gaze(cast,yaw,[[0.,point],[PULL+.9,point],[PULL+1.5,point+Vector3(.35,-.3,-.1)],[CARRY,point+Vector3(.35,-.3,-.1)]] if not on else
        [[CARRY+.20,point+Vector3(.25,-.4,-.3)],[CARRY+.56,Vector3(1.75,.55,.62)],[CARRY+.98,Vector3(1.75,.55,.85)],[CARRY+1.32,point+Vector3(.2,-.4,-.3)],[SET+.5,point+Vector3(-.02,-.35,-.42)],[HOME+.04,point+Vector3(-.02,-.35,-.42)],[SET+.94,Vector3(.5,.7,-1.6)]],s))
    if s<PULL:Stage.legs(cast,Stage.planted(Yard.LEFT,Yard.LEFT_YAW),Stage.planted(Yard.RIGHT,Yard.RIGHT_YAW))
    else:step(s).legs(cast,s)
    _arm(cast,s,point,way)
    cast.grip_world=Stage.bone(cast,&"Hand_R").to_global(cast.GRIP)

# Metres the open hand still is from its grip: back along the fingers and above.
const COME:=[[0.,Vector3(-.16,.22,0.)],[.50,Vector3(-.050,.105,0.)],[GRIP,Vector3(-.026,.070,0.)],[.90,Vector3.ZERO,"hit"],[LET,Vector3.ZERO],[LET+.13,Vector3(-.016,.080,0.)],[LET+.38,Vector3(-.10,.20,0.)]]
static func _arm(cast,s:float,point:Vector3,way:Vector3)->void:
    Stage.fingers(cast,0.)
    var off:Vector3=Keys.at(COME,s)
    var raise:float=Keys.at([[0.,20.],[GRIP,14.],[PULL,6.],[SET,6.],[DOWN,16.],[LET+.4,24.]],s)
    var free:=1.-smoothstep(.02,.56,s) if s<GRIP else smoothstep(LET+.10,LET+.38,s)
    Yard.arm_to(cast,point,way,raise,off,free,Come.READY if s<GRIP else Vector3(12.,31.,56.))
