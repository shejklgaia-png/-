extends RefCounted
## Opening D02 uses rigid, zero-rotation bind pivots. This is a movie pose
## contract, not a change to the shared game controller or equipment data.
## X is the D02 knee axis; Y is the right elbow axis (links along +X).
const LEG_AXIS := Vector3(0.,-.98994949,.14142136)
const ELBOW_MAX := 130.
const UPPER_ROLL := 112.
const KNEE_MAX := 125.
const WRIST_SWING := 46.
const WRIST_ROLL := 14.
const WRIST_SIDE := 27.
const HIP_SWING := 110.
const HIP_SIDE := 34.
const ANKLE_MIN := Vector3(-50.,-24.,-20.)
const ANKLE_MAX := Vector3(55.,24.,20.)
const HEAD_MIN := Vector3(-10.,-58.,-18.)
const HEAD_MAX := Vector3(57.,58.,18.)

static func _twist(q:Quaternion,axis:Vector3)->Quaternion:
    var along:=axis*Vector3(q.x,q.y,q.z).dot(axis)
    var v:=Quaternion(along.x,along.y,along.z,q.w)
    return v.normalized() if v.length_squared()>.00000001 else Quaternion.IDENTITY

static func _angle(q:Quaternion,axis:Vector3)->float:
    return wrapf(2.*atan2(Vector3(q.x,q.y,q.z).dot(axis),q.w),-PI,PI)

static func euler(limit:Node3D,lo:Vector3,hi:Vector3)->void:
    var a:=limit.rotation_degrees
    limit.rotation_degrees=a.clamp(lo,hi)

static func arm(bones:Dictionary,allowed_roll:float=WRIST_ROLL)->void:
    var upper:=bones.UpperArm_R as Node3D
    var arm_q:=upper.quaternion.normalized()
    var axial:=_twist(arm_q,Vector3.RIGHT)
    var roll_angle:=_angle(axial,Vector3.RIGHT)
    var max_roll:=deg_to_rad(UPPER_ROLL)
    if absf(roll_angle)>max_roll:
        # Retreat to the centre of the legal travel instead of jumping
        # from one stop to the other when an authored pose wraps at 180.
        var blend:=smoothstep(max_roll,PI,absf(roll_angle))
        var safe:=signf(roll_angle)*max_roll*(1.-blend)
        var swing:Quaternion=(arm_q*axial.inverse()).normalized()
        upper.quaternion=(swing*Quaternion(Vector3.RIGHT,safe)).normalized()
    var elbow:=bones.Forearm_R as Node3D
    var hand:=bones.Hand_R as Node3D
    var pose:=hand.global_basis.orthonormalized()
    var elbow_y:=_angle(_twist(elbow.quaternion,Vector3.UP),Vector3.UP)
    elbow.quaternion=Quaternion(Vector3.UP,clampf(elbow_y,0.,deg_to_rad(ELBOW_MAX)))
    hand.global_basis=pose
    var q:=hand.quaternion.normalized()
    var roll:=_twist(q,Vector3.RIGHT)
    var target:=q*Vector3.RIGHT
    var panel:=deg_to_rad(WRIST_SIDE)
    var pitch_limit:=deg_to_rad(WRIST_SWING)
    var pitch:=atan2(target.z,target.x)
    var side:=asin(clampf(target.y,-1.,1.))
    # Elliptical travel, not a pair of independent gimbal stops. The
    # palm cannot exceed the swing limit or roll around the arm shaft.
    var delta:=Vector2(clampf(pitch,-PI*.5,PI*.5)/pitch_limit,side/panel).limit_length()
    pitch=delta.x*pitch_limit
    side=delta.y*panel
    var direction:=Vector3(cos(pitch)*cos(side),sin(side),sin(pitch)*cos(side))
    var roll_limit:=deg_to_rad(allowed_roll)
    var real_roll:=clampf(_angle(roll,Vector3.RIGHT),-roll_limit,roll_limit)
    hand.quaternion=(Quaternion(Vector3.RIGHT,direction)*Quaternion(Vector3.RIGHT,real_roll)).normalized()

## give: degrees over which a raised thigh comes to its stop.
static func leg(thigh:Node3D,knee:Node3D,give:=0.)->bool:
    var incoming:=knee.quaternion.normalized()
    var flex:=_angle(_twist(incoming,Vector3.RIGHT),Vector3.RIGHT)
    var limited:=clampf(flex,-deg_to_rad(KNEE_MAX),0.)
    knee.quaternion=Quaternion(Vector3.RIGHT,limited)
    var d:=thigh.quaternion.normalized()*LEG_AXIS
    var spread:=asin(clampf(d.x,-1.,1.))
    var sagittal:=Vector2(d.y,d.z).normalized()
    if sagittal.length_squared()<.001:sagittal=Vector2(-1.,0.)
    var h:=deg_to_rad(HIP_SIDE)
    var s:=clampf(spread,-h,h)
    d=Vector3(sin(s),sagittal.x*cos(s),sagittal.y*cos(s))
    var angle:=LEG_AXIS.angle_to(d)
    var max_swing:=deg_to_rad(HIP_SWING)
    var soft:=deg_to_rad(give)
    if give>0. and absf(angle-max_swing)<soft:max_swing=angle-pow(angle-max_swing+soft,2.)/(4.*soft)
    if angle>max_swing:
        var tangent:=d.slide(LEG_AXIS).normalized()
        if tangent.length_squared()<.001:tangent=Vector3.BACK.slide(LEG_AXIS).normalized()
        d=(LEG_AXIS*cos(max_swing)+tangent*sin(max_swing)).normalized()
    thigh.quaternion=Quaternion(LEG_AXIS,d)
    return absf(limited-flex)>.0001 or absf(s-spread)>.0001 or angle>max_swing
