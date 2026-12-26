## 10CX-10D. The iron in her right hand while she runs. It is as long as she is
## tall, so it rides low and outside her knees: a nearly straight arm, a short
## give with every arm beat, a pull behind her when the jets catch. After the
## pick-up it sinks into the carry over one step. Two steps before the leap she
## draws it back and lets it dip; the upswing takes it on.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const IN:=135.129             # 10CX, in Beats.performance_time
const SWING:=140.31           # the iron starts forward again
const OUT:=140.57             # from here the arm is the upswing's own
const LEVEL:=.872             # a load this heavy only half follows her bob

# Her hand from the pelvis: right, over LEVEL, back.
const AT:=[[IN,Vector3(.640,.200,-.060)],[IN+.25,Vector3(.535,.050,-.050)],[IN+.45,Vector3(.535,.060,-.050)],[137.70,Vector3(.535,.055,-.060)],[137.90,Vector3(.540,.070,.040)],[138.30,Vector3(.535,.055,-.050)],
    [139.82,Vector3(.535,.055,-.055)],[140.12,Vector3(.545,.080,.030)],[SWING,Vector3(.555,.095,.035)],[OUT,Vector3(.640,.260,-.180)]]
# Where its far end points, and how the fist lies across it.
const ALONG:=[[IN,Vector3(-.32,-.19,-.93)],[IN+.27,Vector3(.05,-.21,-.98)],[IN+.50,Vector3(.05,-.17,-.98)],[137.70,Vector3(.05,-.19,-.98)],[137.92,Vector3(.07,-.10,-.98)],[138.30,Vector3(.05,-.20,-.97)],
    [139.82,Vector3(.05,-.20,-.97)],[140.14,Vector3(.08,-.29,-.95)],[SWING,Vector3(.07,-.29,-.95)],[OUT,Vector3(-.10,.02,-.99)]]
const FINGERS:=[[IN,Vector3(.68,-.70,-.08)],[IN+.25,Vector3(.55,-.83,.02)],[SWING,Vector3(.57,-.82,.02)],[OUT,Vector3(.86,-.45,-.10)]]

static func carries(s:float)->bool:
    return s>=IN and s<OUT

## track: the run she is on. Called with the old arm already in place.
static func hold(cast,track,s:float)->void:
    if not carries(s):return
    var upswing:=Stage.arm(cast)
    var phase:float=fposmod(track.turn(s),1.)
    var beat:=(1.-S.edge(s,139.80,140.10))
    # It goes forward with the left boot, a little behind the arm that takes it.
    var swing:=-cos((phase-.05)*TAU)*beat
    var late:=-cos((phase-.16)*TAU)*beat
    var way:=Basis(Vector3.UP,track.yaw(s))
    var hips:Vector3=(cast.bones.Waist as Node3D).global_position
    var spot:=(Keys.at(AT,s) as Vector3)+Vector3(0.,.010*absf(swing),-.050*swing)
    var along:=(Keys.at(ALONG,s) as Vector3)+Vector3(-.018*late,.026*late,0.)
    var z:=-(way*along).normalized()
    var x:=(way*(Keys.at(FINGERS,s) as Vector3)).slide(z).normalized()
    Stage.hold(cast,Transform3D(Basis(x,z.cross(x),z),Vector3(hips.x,lerpf(LEVEL,hips.y,.6),hips.z)+way*spot))
    if s>SWING:Stage.ease_arm(cast,upswing,1.-S.edge(s,SWING+.05,OUT))
