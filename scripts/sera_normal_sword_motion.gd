extends RefCounted
## Local pose adapter for the Standard/NORMAL sword family on standard
## legs. No movement, attack requests, hit ranges/frames, or state changes.
const CORE=preload("res://assets/sera_normal_sword_combo.gd")
const BRANCH=preload("res://assets/sera_normal_sword_branches.gd")
const KICK=preload("res://scripts/sera_normal_sword_kick_pose.gd")
const CLIPS: Array[String]=["meleeboost","melee1","Melee2","Melee3","ComboRecovery1","ComboRecovery2","ComboRecovery3","Bash","Kick_l","Kick_r","Kick_b"]
const LEAN := 40.
const TWIST := 30.
const CURVES := {"meleeboost":[[0,0,0],[0.05,0.22,-0.12],[0.11,0.77,-0.59],[0.15,0.92,-0.78],[0.5,0.92,-0.78]],"melee1":[[0,0.92,-0.78],[0.07917,0.78,-1.0],[0.13,0.92,-0.54],[0.16667,1.0,0],[0.20833,0.98,0.76],[0.235,0.94,0.93],[0.29167,0.85,0.76],[0.3,0.85,0.76],[0.4,0.66,0.51],[0.5,0.45,0.24]],"Melee2":[[0,0.85,0.76],[0.08333,0.78,1.0],[0.13,0.91,0.61],[0.16667,1.0,0],[0.21,0.98,-0.77],[0.23333,0.95,-1.0],[0.29167,0.83,-0.74],[0.3,0.83,-0.74],[0.4,0.63,-0.49],[0.5,0.45,-0.27]],"Melee3":[[0,0.83,-0.74],[0.042,0.78,-0.7],[0.125,0.55,-0.37],[0.2,0.22,0],[0.24,0.28,0.08],[0.28,0.5,0.24],[0.30833,0.82,0.14],[0.33333,1.0,0],[0.375,0.99,-0.61],[0.44,0.95,-1.0],[0.55,0.87,-0.85],[0.675,0.76,-0.67],[0.68333,0.76,-0.67],[0.765,0.64,-0.52],[0.83333,0.48,-0.3]],"ComboRecovery1":[[0,0.45,0.24],[0.105,0.32,0.16],[0.25,0.05,0.02],[0.34,0,0]],"ComboRecovery2":[[0,0.45,-0.27],[0.12,0.32,-0.18],[0.28,0.06,-0.03],[0.38,0,0]],"ComboRecovery3":[[0,0.48,-0.3],[0.13,0.36,-0.22],[0.265,0.14,-0.07],[0.4,0,0],[0.48,0,0]],"Bash":[[0,0.76,-0.67],[0.0625,0.7,0.02],[0.16667,0.78,0.8],[0.21,0.9,0.21],[0.25,1.0,-0.54],[0.292,0.97,-0.73],[0.355,0.79,-0.57],[0.44,0.29,-0.26],[0.5,0,0]],"Kick_l":[[0,0.76,-0.67],[0.078,0.68,0.03],[0.14583,0.62,0.5],[0.192,0.7,0.03],[0.25,0.78,-0.72],[0.313,0.65,-0.83],[0.405,0.47,-0.52],[0.49,0.61,0.15],[0.58333,0.78,-0.54],[0.67,0.69,-0.61],[0.8,0.46,-0.26],[0.94,0.11,-0.06],[1.0,0,0]],"Kick_r":[[0,0.76,-0.67],[0.078,0.68,-0.54],[0.14583,0.62,-0.5],[0.192,0.7,-0.03],[0.25,0.78,0.72],[0.313,0.65,0.83],[0.405,0.47,-0.32],[0.49,0.61,0.05],[0.58333,0.78,0.66],[0.67,0.69,0.61],[0.8,0.46,0.26],[0.94,0.11,0.06],[1.0,0,0]],"Kick_b":[[0,0.76,-0.67],[0.05,0.66,-0.32],[0.10417,0.42,-0.17],[0.185,0,0],[0.79167,0,0]]}

# Gameplay uses the author's original NORMAL chain, with only the four
# separately approved branch attacks in the override bank. The experimental
# chain remains available to existing preview callers without altering masters.
static func make_tracks(rig:Node3D, include_experimental_combo: bool = true)->Dictionary:
    var active:Dictionary=rig.get("animations")
    var detached:Dictionary={}
    for label in CLIPS:
        if not include_experimental_combo and label in CORE.CLIPS:
            continue
        if active.has(label):detached[label]=(active[label] as Dictionary).duplicate(true)
    rig.set("animations",detached)
    if include_experimental_combo:
        CORE.install(rig)
    BRANCH.install(rig)
    rig.set("animations",active)
    return detached

static func _curve(label:String,t:float)->Vector2:
    var rows:Array=CURVES.get(label,[])
    if rows.is_empty():return Vector2.ZERO
    for i in range(1,rows.size()):
        var a:Array=rows[i-1]
        var b:Array=rows[i]
        if t>float(b[0]):continue
        var u:=smoothstep(float(a[0]),float(b[0]),t)
        return Vector2(lerpf(a[1],b[1],u),lerpf(a[2],b[2],u))
    var final:Array=rows.back()
    return Vector2(final[1],final[2])

static func present(rig:Node3D,nodes:Dictionary,chains:Array,delta:float)->void:
    var label:=str(rig.get("current_clip"))
    var t:=float(rig.get("clip_time"))
    var alpha:=smoothstep(0.,1.,clampf(float(rig.get("blending_for")) / maxf(.001,float(rig.get("blend_duration"))),0.,1.))
    var curve:=_curve(label,t)
    var l:=deg_to_rad(LEAN*curve.x*alpha)
    var z:=deg_to_rad(TWIST*curve.y*alpha)
    var hip:=nodes.get("Waist") as Node3D
    var abdomen:=nodes.get("Torso") as Node3D
    var chest:=nodes.get("Chest") as Node3D
    var head:=nodes.get("Head") as Node3D
    var neck:=nodes.get("Neck") as Node3D
    var arm:=nodes.get("UpperArm_R") as Node3D
    if not (hip and abdomen and chest and head and neck and arm):return
    var face:=head.global_basis.orthonormalized()
    hip.rotate_object_local(Vector3.RIGHT,-.34*l)
    abdomen.rotate_object_local(Vector3.RIGHT,-.38*l)
    abdomen.rotate_object_local(Vector3.UP,.33*z)
    chest.rotate_object_local(Vector3.RIGHT,-.28*l)
    chest.rotate_object_local(Vector3.UP,.67*z)
    var load:=smoothstep(.016,.11,t)*(1.-smoothstep(.17,.33,t)) if label=="melee1" else (
        smoothstep(0.,.09,t) if label=="meleeboost" else 0.)
    chest.rotate_object_local(Vector3.BACK,deg_to_rad(17.5)*load*alpha)
    if label in ["meleeboost","melee1","Melee2","Melee3"]:
        arm.global_basis=Basis(Vector3.RIGHT,.60*l)*arm.global_basis.orthonormalized()
    var from_up:=neck.global_basis.y.normalized()
    var torso_up:=chest.global_basis.y.normalized()
    var aim:Vector3=Basis(chest.global_basis.x.normalized(),-.13*l)*torso_up
    var align:=Quaternion(from_up,aim.normalized())
    var w:=minf(.76,deg_to_rad(34.)/maxf(.001,align.get_angle()))
    neck.global_basis=Basis(Quaternion.IDENTITY.slerp(align,w*alpha))*neck.global_basis.orthonormalized()
    head.global_basis=face
    KICK.align(rig,nodes,chains)
    CORE.settle(rig,delta)

static func clear_grounding_latch(rig:Node3D,delta:float)->void:
    CORE.settle(rig,delta)
