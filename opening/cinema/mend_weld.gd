## 04BR. He takes the welder off its ledge, rolls up beside the shin with it,
## runs a short bead down the rim of the patch, and backs up to put it away. The
## tip has one path and the claw is wherever the grip is. Seconds run from the
## cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const Patient=preload("res://opening/cinema/sera_stage.gd")
const Box=preload("res://opening/cinema/mend_box.gd")
const CUT:=28.915
const LAST:=Beats.A_RELEASE
const TAKE:=.40
const FREE:=.56              # the jaws of the ledge have let go
const TOUCH:=2.019           # Beats.A_WELD
const DONE:=3.039            # Beats.A_END
const HOME:=4.16
const LET_GO:=4.36
const BY_BOX:=Vector3(-.10,0.,-12.10)
const BY_SHIN:=Vector3(-.15,0.,-11.75)
const YAW:=170.

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)-Beats.pace_time(CUT)

## The tool by where it points: heading, rise and roll in degrees.
static func aimed(turn:Vector3)->Basis:
    var b:=Basis(Vector3.UP,deg_to_rad(turn.x))*Basis(Vector3.RIGHT,deg_to_rad(turn.y))
    return Basis(-b.z,b.y,b.x)*Basis(Vector3.RIGHT,deg_to_rad(turn.z))

static func _heading(d:Vector3)->Vector3:
    var v:=d.normalized()
    return Vector3(rad_to_deg(atan2(-v.x,-v.z)),rad_to_deg(asin(v.y)),0.)

static func _turned(s:float)->Vector3:
    var rest:=_heading(Beats.A_REST)
    var work:=_heading(Beats.A_SLIDE)
    # The nose is the heavy end: it dips as the grip comes up and trails the turn.
    return Keys.at([[0.,rest],[FREE,rest],[.74,rest+Vector3(.4,-2.6,0.)],[1.08,Vector3(86.,-22.,3.)],[1.52,Vector3(101.,-11.,4.)],[1.80,work+Vector3(1.4,1.4,.6)],[TOUCH,work],
        [2.50,work+Vector3(-.8,1.8,-1.)],[DONE,work+Vector3(-1.8,3.2,0.)],[3.22,work+Vector3(-2.4,6.,0.)],[3.44,work+Vector3(-4.,4.4,0.)],[3.78,Vector3(90.,-19.,-3.)],[4.02,rest+Vector3(.4,1.2,0.)],[HOME,rest]],s)

static func _tip(cast,t:float,s:float)->Vector3:
    var shin:Transform3D=cast.shin_frame()
    if t>=Beats.A_WELD and t<Beats.A_END:return Beats.patch_a(t,shin)
    var dock:=Box.docked()
    var up:=dock.basis.y
    var rest:=dock*Vector3(Beats.TOOL_LENGTH,0.,0.)
    if s<TOUCH:
        var seam:=Beats.patch_a(Beats.A_WELD,shin)
        var back:=-aimed(_heading(Beats.A_SLIDE)).x
        return Keys.at([[0.,rest],[FREE,rest],[.66,rest+up*.009],[.86,rest+up*.040+Vector3(.022,.036,.014)],[1.12,Vector3(-1.222,.532,-11.900)],[1.44,Vector3(-1.176,.548,-11.500)],
            [1.72,seam+back*.040+Vector3(0.,.024,0.)],[1.84,seam+back*.024+Vector3(0.,.012,0.)],[TOUCH,seam]],s)
    var end:=Beats.patch_a(Beats.A_END,shin)
    var out:=-aimed(_turned(DONE)).x
    return Keys.at([[DONE,end],[3.06,end+out*.001],[3.20,end+out*.034+Vector3(0.,.014,0.)],[3.34,end+out*.036+Vector3(0.,.026,0.)],[3.70,Vector3(-1.196,.556,-11.570)],
        [3.95,rest+up*.040+Vector3(.026,.042,.016)],[4.05,rest+up*.040],[HOME,rest,"hit"]],s)

static func iron(cast,t:float)->Transform3D:
    var s:=clock(t)
    if s>=HOME or s<FREE:return Box.docked()
    var way:=aimed(_turned(s))
    return Transform3D(way,_tip(cast,t,s)-way.x*Beats.TOOL_LENGTH)

static func _claw(cast,t:float)->Transform3D:
    var s:=clock(t)
    var hold:=iron(cast,t)*Box.HOLD
    if s<TAKE:
        return C.track([[0.,Transform3D(hold.basis,hold.origin-hold.basis.z*.060+Vector3(0.,.006,0.))],[.10,Transform3D(hold.basis,hold.origin-hold.basis.z*.052)],[.34,hold],[TAKE,hold]],s)
    if s>=LET_GO:
        return C.track([[LET_GO,hold],[LET_GO+.08,hold],[4.729,Transform3D(hold.basis,hold.origin-hold.basis.z*.090+Vector3(0.,.020,0.))]],s)
    return hold

static func sheet(cast,t:float)->Dictionary:
    var seam:=Beats.patch_a(t,cast.shin_frame())+Vector3(0.,.20,0.)
    var dock:=Beats.A_DOCK+Vector3(0.,.20,0.)
    return {
        "root":[[0.,BY_BOX],[.62,BY_BOX],[1.74,BY_SHIN],[3.26,BY_SHIN],[4.06,BY_BOX,-1.]],
        "turn":[[0.,YAW]],
        "lean":[[0.,Vector3(4.,-11.,2.6)],[TAKE,Vector3(4.6,-12.,3.)],[FREE,Vector3(4.4,-12.,3.2)],[.84,Vector3(2.6,-13.,3.4)],[1.10,Vector3(1.6,-9.,2.4)],[1.44,Vector3(2.4,2.,1.)],[1.84,Vector3(4.,10.,1.6)],[TOUCH,Vector3(4.8,11.,2.)],
            [DONE,Vector3(6.,12.,2.6)],[3.24,Vector3(5.,11.,3.4)],[3.42,Vector3(4.,9.,3.4)],[3.74,Vector3(2.6,-3.,3.)],[4.02,Vector3(3.4,-13.,3.4)],[HOME,Vector3(4.8,-12.,3.2)],[4.729,Vector3(3.,-10.,2.)]],
        "body":[[0.,Vector3(.004,.020,0.)],[FREE,Vector3(.006,.022,0.)],[.80,Vector3(-.002,.010,0.)],[1.76,Vector3(.004,.026,0.)],[DONE,Vector3(.012,.032,0.)],[3.40,Vector3(.002,.014,0.)],[HOME,Vector3(.008,.022,0.)]],
        "look":[[0.,dock],[.86,dock],[1.20,seam],[3.36,seam],[3.70,dock]],
        "face":[[0.,Vector3(0.,0.,2.)],[TOUCH,Vector3(0.,0.,5.)],[DONE,Vector3(1.,0.,6.)],[3.30,Vector3(-2.,0.,2.)],[HOME,Vector3(0.,0.,3.)]],
        "ears":[[0.,Vector3(5.,6.,0.)],[1.20,Vector3(-2.,-2.,0.)],[TOUCH,Vector3(6.,8.,0.)],[TOUCH+.12,Vector3(16.,17.,0.)],[DONE,Vector3(12.,13.,0.)],[3.28,Vector3(-4.,-4.,0.)],[4.3,Vector3(4.,4.,0.)]],
    }

static func pose(cast,t:float)->void:
    var s:=clock(t)
    C.play(cast,sheet(cast,t),s)
    C.reach(cast,"L",_claw(cast,t))
    C.pinch(cast,"L",Keys.at([[0.,.140],[.34,.126],[TAKE,Box.HOLD_GAP,"hit"],[LET_GO,Box.HOLD_GAP],[LET_GO+.14,.150]],s))
    var sway:=.006*sin(TAU*s/2.4)
    C.reach(cast,"R",Transform3D(C.claw(C.way(cast,Vector3(.16,-.10,.98)),C.way(cast,Vector3(-.15,.98,0.))),C.spot(cast,Vector3(-.455,.510+sway,.270))))
    C.pinch(cast,"R",.085)
    # Each strike of the arc goes through her leg.
    var jolt:=0.
    for strike in [29.77,29.94,30.10]:
        var since:=s-clock(strike)-.05
        if since>0.:jolt=maxf(jolt,minf(1.,since/.05)*exp(-since/.22))
    Patient.patient(cast,s,8.,jolt)
