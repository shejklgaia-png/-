## 04D, 04Pack and 04E. The work is done: he brings himself round to her and
## their eyes meet. He looks over his shoulder, backs up until the two bars of
## the box slide into his claws, sits down into the load, heaves it up behind
## him and lets it down on his hooks. Then they go, side by side.
## Seconds run from the 04D cut; q from 04Pack; e from 04E.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Tread=preload("res://opening/cinema/field_repair.gd")
const CUT:=S.REPACK_ESTABLISH
const LAST:=35.
const PACK:=1.599            # 04Pack
const GO:=5.399              # 04E
const SHUT:=PACK+.98         # the claws have hold of the bars
const HUNG:=PACK+2.30        # the box is on its hooks
const LET:=PACK+2.54

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)-Beats.pace_time(CUT)

# --- the box -----------------------------------------------------------------
const SPOT:=Beats.REPACK_STATION
const YAW:=63.942
const AHEAD:=Vector3(-.89835,0.,-.43928)
const BAR:=Vector3(.639,.459,.331)     # middle of a carry bar, in the box
const DEEP:=.432                       # front to back of its floor

static func _ground()->Transform3D:
    return Transform3D(C.facing(YAW),SPOT)

## The hung box, in the frame of the hull.
static func _hung()->Transform3D:
    return Beats.repack_case(LAST)

## Lift of the near and of the far edge of its floor, and how far it has come.
static func _tipped(near:float,far:float,back:float)->Transform3D:
    var tilt:=Basis(Vector3.RIGHT,asin(clampf((near-far)/DEEP,-1.,1.)))
    var edge:=Vector3(0.,S.FLOOR+far,.847+DEEP*.5+back)
    return Transform3D(tilt*Basis(Vector3.UP,PI),edge-tilt*Vector3(0.,0.,DEEP*.5))

static var _rows:=[]
static func box(cast,s:float)->Transform3D:
    if s>=HUNG:return C.mount(cast.partner)*_hung()
    if _rows.is_empty():
        var here:=sheet(HUNG)
        var body:Vector3=Keys.at(here.body,HUNG)
        var hull:=C.carriage(Keys.at(here.root,HUNG),Keys.at(here.turn,HUNG),Keys.at(here.lean,HUNG),body.x,body.y)
        var mount:=Transform3D(Basis(hull.basis.x,hull.basis.y,-hull.basis.z),hull.origin)
        for row:Array in [[1.32,0.,0.,0.],[1.45,.040,0.,0.],[1.60,.118,.046,-.022],[1.86,.352,.292,-.064],[2.06,.500,.462,-.084],[2.20,.474,.468,-.100]]:
            _rows.append([PACK+row[0],_ground()*_tipped(row[1],row[2],row[3])])
        _rows.append([HUNG,mount*_hung(),"hit"])
    return C.track(_rows,s)

## Its two bars stand out while they carry and spring back once let go.
static func bars(t:float)->Quaternion:
    var s:=clock(t)
    var shut:float=Keys.at([[LET+.05,0.],[LET+.30,1.,"hit"]],s)+Keys.settle(s,LET+.30,-.07,.16,.09)
    return Quaternion(Vector3.UP,PI*.5*shut)

# --- him ---------------------------------------------------------------------
const CLEAR:=Vector3(SPOT.x+AHEAD.x*.20,0.,SPOT.z+AHEAD.z*.20)
const ROOT:=[[0.,Vector3(-.225,0.,-10.915)],[.34,Vector3(-.263,0.,-10.985)],[.56,CLEAR],[PACK+.12,CLEAR],[PACK+.50,Vector3(SPOT.x+AHEAD.x*.108,0.,SPOT.z+AHEAD.z*.108),-1.],[PACK+.88,SPOT,-1.],
    [PACK+1.36,SPOT],[PACK+1.56,Vector3(SPOT.x-AHEAD.x*.010,0.,SPOT.z-AHEAD.z*.010),-1.],[PACK+1.90,SPOT],[GO+1.02,SPOT],[GO+1.50,Vector3(SPOT.x,0.,SPOT.z-.20)],[GO+2.10,Vector3(SPOT.x,0.,SPOT.z-.70)],[GO+4.70,Vector3(SPOT.x-.03,0.,SPOT.z-3.02)]]
const TURN:=[[0.,20.],[.62,65.6],[.80,YAW],[GO+.46,YAW],[GO+.62,58.],[GO+1.16,4.],[GO+1.34,-1.4],[GO+1.60,0.],[GO+4.70,.6]]
const SEES:=[[0.,66.],[.30,62.],[.66,42.],[PACK-.30,41.],[PACK-.02,66.],[PACK+.12,70.],[PACK+.82,71.],[PACK+1.06,40.],[PACK+1.28,5.],[PACK+2.30,2.],[PACK+2.44,-4.],[PACK+2.58,2.],[PACK+2.84,60.],[PACK+3.10,64.],[PACK+3.42,38.],
    [GO+.36,35.],[GO+.70,14.],[GO+1.10,-8.],[GO+1.50,0.],[GO+2.30,0.],[GO+2.66,46.],[GO+3.30,48.],[GO+3.66,2.],[GO+4.70,0.]]
const EYE:=[[0.,1.20],[.40,1.42],[.90,1.48],[PACK-.30,1.46],[PACK,.96],[PACK+.84,.92],[PACK+1.10,.70],[PACK+1.34,.62],[PACK+1.86,.78],[PACK+2.24,.88],[PACK+2.38,.74],[PACK+2.58,.92],[PACK+2.86,1.04],[PACK+3.12,1.02],[PACK+3.44,1.46],
    [GO+.36,1.46],[GO+.80,1.02],[GO+1.50,.94],[GO+2.30,.94],[GO+2.70,1.40],[GO+3.30,1.40],[GO+3.70,.94]]

static func sheet(s:float)->Dictionary:
    var see:Vector3=Keys.at(ROOT,s)+C.facing(float(Keys.at(TURN,s))+float(Keys.at(SEES,s)))*Vector3(0.,0.,-1.1)
    see.y=Keys.at(EYE,s)
    # A loaded chassis works on its springs over the broken yard.
    var road:=smoothstep(GO+1.1,GO+1.7,s)
    var rock:=Vector3(.9*sin(TAU*s/.62)+.5*sin(TAU*s/.37+1.),0.,1.1*sin(TAU*s/.93+.6))*road
    return {
        "root":ROOT,"turn":TURN,"look":[[0.,see]],
        "links":Tread.REAR_PHASE*C.LOOP+deg_to_rad(YAW)*C.GAUGE-C.rolled(ROOT,PACK+1.2),
        "lean":[[s,_lean(s)+rock]],
        "body":[[0.,Vector3(0.,0.,0.)],[.62,Vector3(.004,.004,0.)],[.80,Vector3(.010,0.,0.)],[1.0,Vector3(-.004,0.,0.)],[PACK,Vector3(-.004,0.,0.)],[PACK+.86,Vector3(.004,-.004,0.)],[PACK+.98,Vector3(.010,-.014,0.)],
            [PACK+1.28,Vector3(.017,-.024,0.)],[PACK+1.40,Vector3(.017,-.020,0.)],[PACK+1.66,Vector3(.008,-.006,0.)],[PACK+2.04,Vector3(-.010,.004,0.)],[PACK+2.24,Vector3(-.004,.004,0.)],[HUNG,Vector3(0.,.004,0.)],[PACK+2.40,Vector3(.018,-.012,0.)],
            [PACK+2.56,Vector3(.004,0.,0.)],[PACK+2.70,Vector3(.012,0.,0.)],[PACK+3.02,Vector3(-.004,0.,0.)],[PACK+3.12,Vector3(.012,0.,0.)],[PACK+3.26,Vector3(.002,0.,0.)],[GO+.4,Vector3(.004,0.,0.)],[GO+1.5,Vector3(.008,0.,0.)],[GO+4.7,Vector3(.008,0.,0.)]],
        "face":[[0.,Vector3(0.,0.,0.)],[.70,Vector3(0.,0.,0.)],[.98,Vector3(0.,0.,-8.)],[PACK-.32,Vector3(0.,0.,-7.)],[PACK,Vector3(0.,0.,3.)],[PACK+.80,Vector3(0.,0.,4.)],[PACK+1.1,Vector3(0.,0.,0.)],[PACK+2.8,Vector3(0.,0.,3.)],[PACK+3.2,Vector3(0.,0.,0.)],[PACK+3.5,Vector3(0.,0.,-6.)],
            [GO+.4,Vector3(0.,0.,-6.)],[GO+.8,Vector3(0.,0.,0.)],[GO+2.3,Vector3(0.,0.,0.)],[GO+2.8,Vector3(0.,0.,-7.)],[GO+3.3,Vector3(0.,0.,-7.)],[GO+3.7,Vector3(0.,0.,0.)]],
        "ears":[[0.,Vector3(6.,6.,0.)],[.56,Vector3(9.,9.,0.)],[.86,Vector3(-9.,-8.,0.)],[1.2,Vector3(-3.,-3.,0.)],[PACK,Vector3(2.,8.,0.)],[PACK+.3,Vector3(12.,18.,0.)],[PACK+.9,Vector3(8.,14.,0.)],[PACK+1.28,Vector3(12.,12.,0.)],[PACK+1.46,Vector3(30.,29.,0.)],
            [PACK+2.0,Vector3(27.,28.,0.)],[PACK+2.26,Vector3(16.,16.,0.)],[PACK+2.38,Vector3(34.,33.,0.)],[PACK+2.62,Vector3(4.,4.,0.)],[PACK+3.0,Vector3(6.,12.,0.)],[PACK+3.46,Vector3(-9.,-8.,0.)],[GO+.4,Vector3(-3.,-3.,0.)],[GO+1.2,Vector3(12.,9.,0.)],
            [GO+2.2,Vector3(7.,7.,0.)],[GO+2.7,Vector3(-6.,-4.,0.)],[GO+3.4,Vector3(-3.,-3.,0.)],[GO+3.9,Vector3(8.,8.,0.)],[GO+4.7,Vector3(7.,7.,0.)]],
    }

static func _lean(s:float)->Vector3:
    return Keys.at([[0.,Vector3(1.4,5.,2.)],[.40,Vector3(2.4,4.,2.4)],[.64,Vector3(3.6,1.,1.)],[.82,Vector3(-2.2,0.,-1.4)],[1.02,Vector3(-.4,0.,0.)],[PACK-.32,Vector3(-1.4,1.,0.)],[PACK-.02,Vector3(.4,8.,-1.)],
        [PACK+.16,Vector3(2.6,9.,-1.)],[PACK+.40,Vector3(2.2,9.,-1.)],[PACK+.78,Vector3(.4,8.,-1.)],[PACK+.94,Vector3(-4.6,4.,0.)],[PACK+1.12,Vector3(-3.6,0.,0.)],[PACK+1.33,Vector3(-7.2,0.,0.)],[PACK+1.52,Vector3(2.0,0.,0.)],[PACK+1.84,Vector3(7.4,0.,0.)],
        [PACK+2.06,Vector3(6.6,0.,0.)],[HUNG,Vector3(4.4,0.,0.)],[PACK+2.41,Vector3(-3.4,0.,0.)],[PACK+2.60,Vector3(2.6,2.,0.)],[PACK+2.78,Vector3(-.4,6.,0.)],[PACK+2.98,Vector3(.8,7.,-3.8)],[PACK+3.10,Vector3(1.2,6.,3.2)],[PACK+3.24,Vector3(.4,4.,-1.4)],[PACK+3.42,Vector3(-1.2,2.,0.)],
        [GO+.40,Vector3(-1.,2.,0.)],[GO+.62,Vector3(1.6,-5.,-1.6)],[GO+1.10,Vector3(1.4,-4.,-2.2)],[GO+1.36,Vector3(-3.4,1.,1.4)],[GO+1.62,Vector3(-2.2,0.,0.)],[GO+2.1,Vector3(1.2,0.,0.)],[GO+4.7,Vector3(.8,0.,0.)]],s)

## A claw that swings down past the tread and back, like an arm finding the
## shafts of a barrow. swing: 0 points ahead, 90 at the ground, 180 behind.
static func _claw(side:String,point:Vector3,swing:float,inward:=0.)->Transform3D:
    var out:=1. if side=="L" else -1.
    var a:=deg_to_rad(swing)
    return Transform3D(C.claw(Vector3(-inward*out,-sin(a),-cos(a)),Vector3(0.,cos(a),-sin(a))),Vector3(point.x*out,point.y,-point.z))

static func _on_bar(cast,side:String,s:float,swing:float,back:=0.)->Transform3D:
    var out:=-1. if side=="L" else 1.
    var bar:=box(cast,s)*Vector3(BAR.x*out,BAR.y,BAR.z)
    var a:=deg_to_rad(swing)
    var way:=_ground().basis
    var ahead:=way*Vector3(0.,-sin(a),-cos(a))
    return Transform3D(C.claw(ahead,way*Vector3(0.,cos(a),-sin(a))),bar-ahead*(C.PADS+back))

const GRIP_WAY:=162.
static func _arms(cast,s:float)->void:
    var frame:=C.mount(cast.partner)
    var sway:=.006*sin(TAU*s/2.7)
    var wide:float=Keys.at([[0.,.090],[PACK+.30,.090],[PACK+.62,.205],[SHUT-.13,.205],[SHUT,.097,"hit"],[LET,.097],[LET+.12,.200],[LET+.55,.120],[GO,.090]],s)
    for side in ["L","R"]:
        var out:=1. if side=="L" else -1.
        # Folded in front, down beside the tread, back: and the same way home.
        var lag:=.03 if side=="L" else 0.
        var rest:=_claw(side,Vector3(.462,.530+sway*out,.268),4.,.16)
        var goal:Transform3D
        if s<SHUT-.10 or s>=LET+.05:
            var g:=s-lag
            var ready:=_claw(side,Vector3(.639,.426+sin(deg_to_rad(GRIP_WAY))*C.PADS,-.516-cos(deg_to_rad(GRIP_WAY))*C.PADS),GRIP_WAY)
            var at:=HUNG+.25
            if s<HUNG:
                goal=frame*C.track([[PACK+.08,rest],[PACK+.27,_claw(side,Vector3(.622,.520,.200),30.,-.10)],[PACK+.44,_claw(side,Vector3(.672,.478,.040),88.)],[PACK+.60,_claw(side,Vector3(.668,.505,-.110),132.)],[PACK+.76,ready.translated_local(Vector3(0.,0.,-.045))]],g)
                # The bar has the last word on where the closing claw is.
                var w:=smoothstep(PACK+.70,SHUT-.10,s)
                if w>0.:
                    var held:=_on_bar(cast,side,s,GRIP_WAY)
                    goal=Transform3D(Basis(goal.basis.get_rotation_quaternion().slerp(held.basis.get_rotation_quaternion(),w)),goal.origin.lerp(held.origin,w))
            else:
                var hung:=_ground().affine_inverse()*_on_bar(cast,side,at,_swing(at))
                goal=frame*C.track([[LET+.05,hung],[LET+.16,hung.translated_local(Vector3(0.,-.010,-.048))],[LET+.32,_claw(side,Vector3(.690,.560,-.180),150.)],[LET+.46,_claw(side,Vector3(.690,.480,.020),96.)],[LET+.64,_claw(side,Vector3(.640,.505,.190),40.,-.08)],[LET+.92,rest]],g)
        else:goal=_on_bar(cast,side,s,_swing(s))
        C.reach(cast,side,goal)
        C.pinch(cast,side,wide)

## The claw turns up under the load as it rises.
static func _swing(s:float)->float:
    return Keys.at([[SHUT,GRIP_WAY],[PACK+1.30,154.],[PACK+1.60,168.],[PACK+2.04,205.],[HUNG,201.]],s)

# --- her ---------------------------------------------------------------------
const LEFT:=Vector3(-1.405,0.,-10.930)
const RIGHT:=Vector3(-1.500,0.,-10.535)
const HIPS:=[[0.,Vector3(-1.470,.826,-10.690)],[.52,Vector3(-1.450,.872,-10.712)],[1.0,Vector3(-1.444,.869,-10.722)],[PACK,Vector3(-1.444,.867,-10.722)],
    [GO,Vector3(-1.444,.869,-10.722)],[GO+.36,Vector3(-1.450,.870,-10.700)],[GO+.70,Vector3(-1.454,.862,-10.786)],[GO+1.10,Vector3(-1.452,.866,-11.010)],[GO+1.60,Vector3(-1.444,.868,-11.420)],[GO+2.10,Vector3(-1.438,.868,-11.860)],[GO+4.70,Vector3(-1.438,.868,-14.150)]]
const FACING:=[[0.,-90.],[GO+.20,-90.],[GO+.52,-83.],[GO+.74,-73.],[GO+1.00,-49.],[GO+1.44,-14.],[GO+1.80,0.],[GO+4.70,1.]]
static var _steps
static func steps()->Footwork:
    if _steps==null:
        var rows:=[["L",-9.,GO+.46,{"at":LEFT,"yaw":-84.,"peel":20.}],["R",-9.,GO+1.00,{"at":RIGHT,"yaw":-98.,"peel":30.,"pivot":36.}],
            ["L",GO+.86,GO+1.55,{"at":Vector3(-1.722,0.,-11.160),"yaw":-22.,"strike":6.,"lift":.050,"pivot":14.}],["R",GO+1.44,GO+2.09,{"at":Vector3(-1.244,0.,-11.690),"yaw":-6.}]]
        var ahead:=1.98
        var z:=-12.150
        for i in 5:
            var left:=i%2==0
            rows.append(["L" if left else "R",GO+ahead,GO+ahead+.65,{"at":Vector3(-1.632 if left else -1.244,0.,z),"yaw":4. if left else -4.}])
            ahead+=.54
            z-=.475
        _steps=Footwork.new(HIPS,FACING,[[0.,0.]],rows,.194)
    return _steps

static func _see(cast,yaw:float,s:float)->Vector3:
    var face:=C.mount(cast.partner)*Vector3(0.,.93,-.10)
    var road:=Vector3(-1.45,1.05,-17.)
    return Stage.gaze(cast,yaw,[[0.,Vector3(-.90,.62,-10.70)],[.40,face],[GO+.10,face],[GO+.52,Vector3(-1.10,1.12,-12.6)],[GO+.95,road],[GO+2.30,road],[GO+2.82,face],[GO+3.26,face],[GO+3.80,road]],s)

static func _sera(cast,s:float)->void:
    var step:=steps()
    var yaw:=step.yaw_at(s)
    var go:=smoothstep(GO+.50,GO+1.30,s)
    var breath:=.8*sin(TAU*s/3.4)
    var lean:Vector3=Keys.at([[0.,Vector3(20.,-6.,3.)],[.52,Vector3(9.,1.,0.)],[.96,Vector3(12.,3.,0.)],[1.30,Vector3(10.,2.,-1.)],[GO,Vector3(11.,3.,0.)],[GO+.44,Vector3(5.,8.,-2.)],[GO+1.0,Vector3(3.,6.,0.)],[GO+1.6,Vector3(1.,0.,0.)]],s)
    var ride:=step.carriage(s)
    Stage.trunk(cast,step.hips(s),yaw,lean*.36+ride[0]*go,lean*.75+ride[1]*go,lean+ride[2]*go+Vector3(breath,0.,0.))
    var tilt:Vector3=Keys.at([[.86,Vector3.ZERO],[1.14,Vector3(3.,0.,-6.)],[1.50,Vector3(1.,0.,-5.)],[GO,Vector3(0.,0.,-4.)],[GO+.4,Vector3.ZERO],[GO+2.5,Vector3.ZERO],[GO+2.9,Vector3(0.,0.,4.)],[GO+3.3,Vector3(0.,0.,4.)],[GO+3.7,Vector3.ZERO]],s)
    Stage.head(cast,yaw,_see(cast,yaw,s)+tilt)
    step.legs(cast,s)
    var hang:Vector3=Keys.at([[0.,Vector3(34.,22.,46.)],[.30,Vector3(20.,24.,34.)],[.66,Vector3(3.,22.,17.)],[.86,Vector3(6.,21.,20.)],[GO,Vector3(6.,21.,19.)]],s)
    var walk:=step.pump(s)+Vector3(0.,4.5,0.)
    var arm:=hang.lerp(walk,go)
    Stage.loose(cast,arm.x,arm.y,arm.z,-8.)
    Stage.fingers(cast,.30)

static func pose(cast,t:float)->void:
    var s:=clock(t)
    C.play(cast,sheet(s),s)
    _arms(cast,s)
    _sera(cast,s)
