## 04BB to 04CW, one fixed lens. He has swung his back to her. She takes the
## spare plate off its rest, sets it over the torn vent and leans on it, fetches
## the welder and runs one short bead. Then he swings the loose tread up to her:
## she gives him room, stoops, drives the keeper home with the cold nose, tacks
## it, and puts the tool away. Every move starts from what the hand has hold of.
## Seconds run from the 04BB cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Footwork=preload("res://opening/cinema/footwork.gd")
const Back=preload("res://opening/cinema/back_service.gd")
const Tread=preload("res://opening/cinema/field_repair.gd")
const Weld=preload("res://opening/cinema/mend_weld.gd")
const CUT:=Beats.KIT_CUT
const LAST:=34.237
# The contacts, on the clock of story_beats.gd and field_repair.gd.
const GRAB:=.664             # GET_PLATE_B
const SEATED:=2.190          # LOCK_B
const TOOL:=3.170            # PANEL_TOOL_IN
const BEAD:=4.280            # PANEL_WELD
const BEAD_END:=5.640        # PANEL_END
const NOSE:=7.770            # GRASP
const PUSH:=7.960            # PRESS_START
const HOME:=8.460            # SEAT
const TACK:=9.320            # B_WELD
const TACK_END:=10.860       # B_END
const DOWN:=12.360           # SET_DOWN
const HER_YAW:=-90.

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)-Beats.pace_time(CUT)

# --- him ---------------------------------------------------------------------
const HERE:=Vector3(-.345,0.,-10.760)
const OFFER:=Vector3(-.215,0.,-10.735)
const OFFER_YAW:=-2.
const OFFERED:=7.44          # the tread has stopped beside her
const PIN:=Vector3(-.78995,.40523,-10.41343)
const ROOT:=[[0.,HERE],[5.98,HERE],[6.50,Vector3(-.262,0.,-10.812)],[7.02,Vector3(-.222,0.,-10.832)],[7.40,OFFER,-1.],[11.22,OFFER],[11.86,Vector3(-.212,0.,-10.862)],[12.80,Vector3(-.222,0.,-10.900)]]
const TURN:=[[0.,-40.],[.12,-43.],[.92,-68.6],[1.12,-67.],[5.98,-67.],[6.14,-63.],[6.92,-10.],[7.24,-.4],[7.44,OFFER_YAW],[11.70,OFFER_YAW],[12.74,14.]]
# Where the eye is turned: degrees to his left of straight ahead, and a height.
const SEES:=[[0.,58.],[.50,57.],[1.16,6.],[2.12,1.],[2.34,-5.],[2.80,1.],[4.28,0.],[5.50,0.],[5.84,54.],[6.20,61.],[7.50,61.],[10.94,60.],[11.30,18.],[11.70,-2.],[12.16,14.],[12.74,58.]]
const EYE:=[[0.,1.16],[.50,1.14],[1.16,.80],[2.17,.80],[2.30,1.00],[2.76,.84],[4.26,.82],[4.40,.70],[5.50,.72],[5.84,1.14],[7.04,1.08],[7.60,.98],[HOME,.98],[HOME+.12,1.10],[9.20,.98],[TACK+.14,.92],[10.94,.96],[11.30,.88],[11.62,.56],[12.10,.72],[12.74,1.18]]

static func sheet(s:float)->Dictionary:
    var see:Vector3=Keys.at(ROOT,s)+C.facing(float(Keys.at(TURN,s))+float(Keys.at(SEES,s)))*Vector3(0.,0.,-1.1)
    see.y=Keys.at(EYE,s)
    return {
        "root":ROOT,"turn":TURN,"look":[[0.,see]],
        "links":Tread.REAR_PHASE*C.LOOP+deg_to_rad(OFFER_YAW)*C.GAUGE-C.rolled(ROOT,8.),
        "lean":[[0.,Vector3(.6,9.,-2.)],[.50,Vector3(1.,9.,-2.4)],[.98,Vector3(3.6,2.,.8)],[1.30,Vector3(3.,0.,0.)],[2.17,Vector3(3.6,0.,0.)],[2.30,Vector3(6.6,-1.5,.8)],[2.52,Vector3(3.4,0.,0.)],[2.72,Vector3(4.,0.,0.)],
            [4.26,Vector3(3.6,0.,0.)],[4.38,Vector3(5.6,0.,0.)],[4.70,Vector3(5.,0.,0.)],[5.62,Vector3(5.,0.,0.)],[5.90,Vector3(1.6,7.,0.)],[6.16,Vector3(.4,8.,1.)],[6.56,Vector3(1.4,6.,3.4)],[7.06,Vector3(2.4,6.,1.4)],[7.30,Vector3(4.,8.,-1.6)],[7.52,Vector3(1.8,9.,-.4)],
            [PUSH,Vector3(2.,9.,-.6)],[HOME,Vector3(2.6,8.,2.6)],[8.66,Vector3(2.2,9.,2.)],[8.86,Vector3(1.8,9.,-.8)],[TACK,Vector3(2.,9.,-.4)],[TACK+.12,Vector3(3.4,8.,1.)],[TACK_END,Vector3(2.8,8.,.6)],[11.18,Vector3(1.,5.,0.)],
            [11.40,Vector3(-2.4,2.,0.)],[11.80,Vector3(3.4,0.,0.)],[12.04,Vector3(1.6,0.,0.)],[12.74,Vector3(.4,8.,2.)]],
        "body":[[0.,Vector3(-.004,0.,0.)],[1.0,Vector3(.004,.004,0.)],[2.17,Vector3(.006,.004,0.)],[2.30,Vector3(.012,.022,0.)],[2.54,Vector3(.006,.0,0.)],[4.26,Vector3(.004,.002,0.)],[4.40,Vector3(.014,.008,0.)],[5.62,Vector3(.012,.006,0.)],[5.90,Vector3(-.004,0.,0.)],
            [7.30,Vector3(.004,.008,0.)],[HOME,Vector3(.004,0.,0.)],[TACK+.12,Vector3(.012,0.,0.)],[TACK_END,Vector3(.010,0.,0.)],[11.20,Vector3(-.004,0.,0.)],[11.90,Vector3(.004,.004,0.)],[12.74,Vector3(-.004,0.,0.)]],
        "face":[[0.,Vector3(0.,0.,-5.)],[1.16,Vector3(0.,0.,0.)],[2.30,Vector3(-2.,0.,2.)],[2.80,Vector3(0.,0.,0.)],[5.90,Vector3(0.,0.,-6.)],[7.10,Vector3(0.,0.,-2.)],[7.70,Vector3(0.,0.,-5.)],[TACK_END,Vector3(0.,0.,-7.)],[11.4,Vector3(0.,0.,0.)],[12.74,Vector3(0.,0.,-6.)]],
        "ears":[[0.,Vector3(-3.,2.,0.)],[.90,Vector3(5.,6.,0.)],[2.17,Vector3(4.,4.,0.)],[2.24,Vector3(17.,16.,0.)],[2.60,Vector3(6.,6.,0.)],[4.27,Vector3(8.,8.,0.)],[4.38,Vector3(24.,23.,0.)],[5.60,Vector3(19.,19.,0.)],[5.88,Vector3(-4.,-2.,0.)],[6.60,Vector3(5.,4.,0.)],
            [NOSE,Vector3(3.,6.,0.)],[HOME-.02,Vector3(6.,9.,0.)],[HOME+.06,Vector3(17.,19.,0.)],[8.9,Vector3(7.,9.,0.)],[TACK,Vector3(8.,11.,0.)],[TACK+.10,Vector3(20.,24.,0.)],[TACK_END,Vector3(15.,19.,0.)],[11.16,Vector3(-3.,-3.,0.)],[11.9,Vector3(3.,3.,0.)],[12.3,Vector3(-6.,-5.,0.)]],
    }

static func _own(point:Vector3,ahead:Vector3,over:Vector3)->Transform3D:
    return Transform3D(C.claw(Vector3(ahead.x,ahead.y,-ahead.z),Vector3(over.x,over.y,-over.z)),Vector3(point.x,point.y,-point.z))

static func _crate(cast,s:float)->void:
    C.play(cast,sheet(s),s)
    var frame:=C.mount(cast.partner)
    var sway:=.006*sin(TAU*s/2.6)
    var brace:float=Keys.at([[2.17,0.],[2.30,1.],[2.70,0.],[4.26,0.],[4.40,1.],[5.60,.8],[5.90,0.],[TACK,0.],[TACK+.14,.8],[TACK_END,.6],[11.2,0.]],s)
    for side in ["L","R"]:
        var out:=1. if side=="L" else -1.
        C.reach(cast,side,frame*_own(Vector3((.462-.03*brace)*out,.520-.035*brace+sway*out,.268+.02*brace),Vector3(-.18*out,-.08-.20*brace,.98),Vector3(-.15*out,.98,0.)))
        C.pinch(cast,side,.085-.03*brace)

# --- the plate and the tool --------------------------------------------------
static func _seat(cast)->Transform3D:
    return Back.panel_frame(cast.partner)

static func plate(cast,s:float)->Transform3D:
    var rest:=Beats.PANEL_STAND
    var seat:=_seat(cast)
    var out:=seat.basis.z
    # The lower lip goes in first, then she swings the top onto it.
    var tipped:=seat.basis*Basis(Vector3.RIGHT,deg_to_rad(11.))
    return C.track([[GRAB,rest],[GRAB+.06,rest],[.86,Transform3D(rest.basis,rest.origin+Vector3(-.012,.052,-.010))],
        [1.24,Transform3D(rest.basis.slerp(seat.basis,.45),Vector3(-.846,.738,-10.262))],
        [1.66,Transform3D(tipped,seat.origin+out*.074+Vector3(0.,.016,0.))],[1.94,Transform3D(tipped,seat.origin+out*.020)],
        [2.08,Transform3D(tipped,seat.origin+out*.012)],[SEATED,seat,"hit"]],s)

static func _heading(d:Vector3)->Vector3:
    var v:=d.normalized()
    return Vector3(rad_to_deg(atan2(-v.x,-v.z)),rad_to_deg(asin(v.y)),0.)

const SEAM_WAY:=Vector3(-66.,-14.,6.)
const PIN_WAY:=Vector3(-80.,-18.,20.)
static func _way(s:float)->Vector3:
    var rest:=_heading(Beats.B_REST)
    return Keys.at([[TOOL,rest],[TOOL+.05,rest],[3.40,rest+Vector3(3.,5.,1.)],[3.80,Vector3(-76.,-4.,4.)],[4.10,SEAM_WAY+Vector3(-1.,1.6,0.)],[BEAD,SEAM_WAY],[5.0,SEAM_WAY+Vector3(.8,1.2,1.)],[BEAD_END,SEAM_WAY+Vector3(1.4,2.6,1.)],
        [5.86,SEAM_WAY+Vector3(-2.,6.,1.)],[6.36,Vector3(-80.,15.,9.)],[6.86,Vector3(-83.,12.,11.)],[7.40,PIN_WAY+Vector3(-3.,2.,0.)],[NOSE,PIN_WAY],[HOME,PIN_WAY+Vector3(1.,.6,0.)],[8.72,PIN_WAY+Vector3(1.,.6,0.)],
        [8.96,PIN_WAY+Vector3(2.,4.,3.)],[TACK,PIN_WAY+Vector3(1.,1.6,4.)],[TACK_END,PIN_WAY+Vector3(.0,2.8,5.)],[11.08,PIN_WAY+Vector3(-1.,6.,4.)],[11.52,Vector3(-86.,3.,8.)],[11.98,rest+Vector3(1.,3.,2.)],[12.22,rest],[DOWN,rest]],s)

static func _dock()->Transform3D:
    var way:=Weld.aimed(_heading(Beats.B_REST))
    return Transform3D(way,Beats.B_DOCK)

static func _tip(cast,t:float,s:float)->Vector3:
    var him:Node3D=cast.partner
    var axis:=Weld.aimed(_way(s)).x
    if t>=Beats.PANEL_WELD and t<Beats.PANEL_END:return Back.point(t,him)-axis*Back.NOSE_CLEAR
    if t>=Beats.B_WELD and t<Beats.B_END:return Tread.tack_point(t,him)-axis*Tread.NOSE_CLEAR
    if t>=Tread.GRASP and s<8.70:return Tread.handle_point(t,him)-axis*Tread.KNUCKLE_CLEAR
    var dock:=_dock()
    var rest:=dock*Vector3(Beats.TOOL_LENGTH,0.,0.)
    var up:=Vector3.UP
    if s<BEAD:
        var on:=Back.point(Beats.PANEL_WELD,him)-axis*Back.NOSE_CLEAR
        return Keys.at([[TOOL,rest],[TOOL+.05,rest],[3.38,rest+up*.046+Vector3(.004,0.,-.010)],[3.76,Vector3(-.700,.690,-10.190)],[4.06,on-axis*.040+up*.012],[4.18,on-axis*.012+up*.003],[BEAD,on]],s)
    if s<NOSE:
        var off:=Back.point(Beats.PANEL_END,him)-axis*Back.NOSE_CLEAR
        # Until the tread has come round she aims for where it is going to stop.
        var pin:=(Tread.handle_point(Tread.GRASP,him) if s>=OFFERED else PIN)-axis*Tread.KNUCKLE_CLEAR
        return Keys.at([[BEAD_END,off],[BEAD_END+.03,off-axis*.001],[5.80,off-axis*.034+up*.008],[5.94,off-axis*.044+up*.018],[6.36,Vector3(-.800,.965,-10.350)],[6.80,Vector3(-.815,.925,-10.335)],
            [7.10,Vector3(-.860,.700,-10.325)],[7.30,pin-axis*.090+up*.054+Vector3(0.,0.,.022)],[7.50,pin-axis*.036+up*.012],[7.64,pin-axis*.012+up*.002],[NOSE,pin]],s)
    if s<TACK:
        var in_at:=Tread.handle_point(Tread.RELEASE,him)-axis*Tread.KNUCKLE_CLEAR
        var seam:=Tread.tack_point(Beats.B_WELD,him)-axis*Tread.NOSE_CLEAR
        return Keys.at([[8.70,in_at],[8.80,in_at-axis*.016+up*.004],[8.95,seam-axis*.024+up*.016],[9.11,seam-axis*.0045],[TACK,seam]],s)
    var last:=Tread.tack_point(Beats.B_END,him)-axis*Tread.NOSE_CLEAR
    return Keys.at([[TACK_END,last],[TACK_END+.03,last-axis*.001],[11.02,last-axis*.030+up*.018+Vector3(0.,0.,.012)],[11.14,last-axis*.034+up*.040+Vector3(0.,0.,.030)],[11.56,Vector3(-.830,.715,-10.230)],[11.98,rest+up*.050+Vector3(-.004,0.,-.014)],[12.14,rest+up*.030],[DOWN,rest,"hit"]],s)

static func iron(cast,t:float)->Transform3D:
    var s:=clock(t)
    if s<TOOL or s>=DOWN:return _dock()
    var way:=Weld.aimed(_way(s))
    return Transform3D(way,_tip(cast,t,s)-way.x*Beats.TOOL_LENGTH)

## The hand, from what it holds or is about to.
static func _grip(cast,t:float,s:float)->Transform3D:
    var off_plate:=Beats.PANEL_GRASP.affine_inverse()
    var off_iron:Transform3D=cast.seated_iron().affine_inverse()
    if s<GRAB:
        var on:=Beats.PANEL_STAND*off_plate
        return C.track([[0.,Transform3D(on.basis,on.origin+Vector3(-.062,.150,-.040))],[.44,Transform3D(on.basis,on.origin+Vector3(-.030,.030,.004))],[.58,Transform3D(on.basis,on.origin+Vector3(-.008,.006,0.))],[GRAB,on]],s)
    if s<SEATED+.34:return plate(cast,minf(s,SEATED))*off_plate
    if s<TOOL:
        var left:=_seat(cast)*off_plate
        var take:=_dock()*off_iron
        var out:=_seat(cast).basis.z
        return C.track([[SEATED+.34,left],[SEATED+.38,left],[2.72,Transform3D(left.basis,left.origin+out*.050+Vector3(-.020,.030,0.))],
            [2.98,Transform3D(left.basis.slerp(take.basis,.86),take.origin+Vector3(.026,.074,-.020))],[3.11,Transform3D(take.basis,take.origin+Vector3(.002,.012,-.002))],[TOOL,take]],s)
    if s<DOWN:return iron(cast,t)*off_iron
    var done:=_dock()*off_iron
    return C.track([[DOWN,done],[DOWN+.08,done],[DOWN+.22,Transform3D(done.basis,done.origin+Vector3(-.004,.026,-.012))],[12.80,Transform3D(done.basis,done.origin+Vector3(-.030,.120,-.070))]],s)

# --- her ---------------------------------------------------------------------
const HIPS:=[[0.,Vector3(-1.430,.782,-10.722)],[.44,Vector3(-1.398,.756,-10.730)],[GRAB,Vector3(-1.386,.748,-10.734)],[1.00,Vector3(-1.368,.774,-10.732)],[1.60,Vector3(-1.342,.764,-10.742)],
    [2.06,Vector3(-1.334,.758,-10.750)],[SEATED,Vector3(-1.322,.750,-10.752)],[2.42,Vector3(-1.292,.740,-10.754)],[2.64,Vector3(-1.324,.758,-10.742)],[TOOL,Vector3(-1.338,.782,-10.668)],[3.46,Vector3(-1.342,.791,-10.672)],
    [BEAD,Vector3(-1.312,.764,-10.704)],[5.0,Vector3(-1.310,.762,-10.706)],[BEAD_END,Vector3(-1.308,.763,-10.708)],[5.92,Vector3(-1.330,.776,-10.700)],[6.36,Vector3(-1.428,.816,-10.712)],[6.86,Vector3(-1.440,.794,-10.716)],
    [7.40,Vector3(-1.382,.726,-10.700)],[NOSE,Vector3(-1.376,.720,-10.700)],[PUSH,Vector3(-1.394,.724,-10.700)],[HOME,Vector3(-1.336,.706,-10.700)],[8.66,Vector3(-1.342,.710,-10.700)],[8.90,Vector3(-1.376,.728,-10.700)],
    [TACK,Vector3(-1.358,.722,-10.703)],[10.1,Vector3(-1.352,.720,-10.704)],[TACK_END,Vector3(-1.354,.722,-10.704)],[11.20,Vector3(-1.372,.742,-10.700)],[11.72,Vector3(-1.362,.780,-10.676)],[DOWN,Vector3(-1.332,.764,-10.654)],[12.80,Vector3(-1.348,.790,-10.668)]]
const LEAN:=[[0.,Vector3(19.,-6.,4.)],[.44,Vector3(26.,-9.,6.)],[GRAB,Vector3(28.,-10.,6.)],[1.00,Vector3(22.,-3.,3.)],[1.60,Vector3(29.,6.,2.)],
    [2.06,Vector3(33.,9.,2.)],[SEATED,Vector3(34.,10.,2.)],[2.42,Vector3(37.,13.,2.)],[2.64,Vector3(31.,7.,3.)],[TOOL,Vector3(26.,-13.,10.)],[3.46,Vector3(24.,-10.,7.)],
    [BEAD,Vector3(36.,8.,4.)],[BEAD_END,Vector3(37.,9.,3.)],[5.92,Vector3(36.,9.,5.)],[6.36,Vector3(17.,1.,1.)],[6.86,Vector3(23.,-2.,1.)],
    [7.40,Vector3(45.,-2.,3.)],[NOSE,Vector3(47.,-1.,3.)],[PUSH,Vector3(45.,-3.,3.)],[HOME,Vector3(48.,3.,3.)],[8.66,Vector3(47.,2.,3.)],[8.90,Vector3(43.,-2.,3.)],
    [TACK,Vector3(46.,-2.,2.)],[TACK_END,Vector3(47.,-2.,3.)],[11.20,Vector3(41.,-5.,4.)],[11.72,Vector3(28.,-14.,7.)],[DOWN,Vector3(28.,-20.,9.)],[12.80,Vector3(20.,-12.,6.)]]
const PLANTS:=[["R",-9.,6.00,{"at":Vector3(-1.290,0.,-10.468),"yaw":-96.,"peel":16.}],["L",-9.,6.58,{"at":Vector3(-1.450,0.,-10.965),"yaw":-81.,"peel":24.}],
    ["R",6.40,99.,{"at":Vector3(-1.555,0.,-10.505),"yaw":-101.,"lift":.045}],["L",7.02,99.,{"at":Vector3(-1.245,0.,-10.900),"yaw":-85.,"strike":6.,"lift":.050}]]
static var _steps
static func steps()->Footwork:
    if _steps==null:
        _steps=Footwork.new(HIPS,[[0.,HER_YAW]],[[0.,0.]],PLANTS)
        _steps.bob=0.
        _steps.sway=0.
    return _steps

static func _see(cast,s:float)->Vector3:
    # Angles, in the frame she stands in.
    var him:=C.mount(cast.partner)
    var wound:=_seat(cast).origin
    var seam:=Back.point(Beats.PANEL_END,cast.partner)
    var pin:=Tread.handle_point(Tread.SEAT,cast.partner)
    var face:=him*Vector3(0.,.93,0.)
    var rest:=Beats.PANEL_STAND.origin
    var dock:=Beats.B_DOCK+Vector3(.08,0.,0.)
    return Stage.gaze(cast,HER_YAW,[[0.,rest],[GRAB+.10,rest],[1.06,wound],[2.46,wound],[2.80,dock],[TOOL+.06,dock],[3.50,seam],[5.96,seam],[6.26,face],[6.80,face],[7.08,pin],[11.10,pin],[11.44,dock],[12.08,dock],[12.74,face]],s)
const TILT:=[[0.,Vector3(0.,0.,0.)],[1.30,Vector3(-2.,0.,-3.)],[2.50,Vector3(-3.,0.,-4.)],[TOOL,Vector3(0.,0.,0.)],[BEAD,Vector3(-5.,0.,-5.)],[BEAD_END,Vector3(-6.,0.,-7.)],[5.90,Vector3(-5.,0.,-13.)],[6.40,Vector3(0.,0.,0.)],[NOSE,Vector3(-9.,0.,-5.)],[HOME,Vector3(-9.,0.,-4.)],[8.86,Vector3(-7.,0.,-11.)],[TACK,Vector3(-9.,0.,-5.)],[TACK_END,Vector3(-9.,0.,-7.)],[11.14,Vector3(-7.,0.,-13.)],[11.6,Vector3(0.,0.,0.)]]

static func _sera(cast,t:float,s:float)->void:
    var breath:=.7*sin(TAU*s/3.2)
    var step:=steps()
    # The hips start a move and the ribs finish it.
    var lean:=func(at:float,share:float)->Vector3:return (Keys.at(LEAN,at) as Vector3)*share
    Stage.trunk(cast,step.hips(s),HER_YAW,lean.call(s+.05,.44),lean.call(s,.80),lean.call(s-.05,1.)+Vector3(breath,0.,0.))
    Stage.head(cast,HER_YAW,_see(cast,s)+(Keys.at(TILT,s) as Vector3))
    step.legs(cast,s)
    Stage.hold(cast,_grip(cast,t,s))

const OPEN:=[[0.,.55],[.46,.60],[GRAB-.02,0.],[SEATED+.34,0.],[2.66,.50],[3.00,.55],[TOOL-.02,0.],[DOWN+.05,0.],[DOWN+.18,.50]]
static func _fingers(cast,s:float)->void:
    if s>=TOOL-.001 and s<DOWN:return
    Stage.fingers(cast,Keys.at(OPEN,s))

static func pose(cast,t:float)->void:
    var s:=clock(t)
    _crate(cast,s)
    _sera(cast,t,s)
    _fingers(cast,s)
