extends RefCounted
## Compact version of LABO's full-size three articulated print robots.
## Coordinates are BASE local metres, before the existing yaw and scale.
## Geometry is submitted to the existing MultiMesh batches; no new render nodes.
const BED := Vector3(0.10,0,1.13)
const MOUNTS := [Vector3(-1.27,0,0.93),Vector3(1.43,0,0.42),Vector3(0.55,0,-0.18)]
const SHOULDER_Y: float = 1.24
const UPPER: float = 0.88
const FORE: float = 0.86
const TOOL: float = 0.22
const GROUPS := ["Yaw","Shoulder","Upper","Elbow","Fore","Wrist","Tool"]
# Each joint barrel is part of the link casting that starts at that joint.
const PARTS := ["Yaw","Upper","Fore","Tool"]

static func feature(index: int, group: String) -> String:
    return "LabPrint%d_%s" % [index,group]

static func features() -> Array:
    var result: Array = []
    for i in range(3):
        for group in PARTS:
            result.append(feature(i,group))
    return result

static func build(g: Variant) -> void:
    for i in range(3):
        var at: Vector3 = MOUNTS[i]
        g.solid("LabPrintMount","rf_print_mount",at)
        g.solid(feature(i,"Yaw"),"rf_print_turret",at)
        g.solid(feature(i,"Upper"),"rf_print_upper",at)
        g.solid(feature(i,"Fore"),"rf_print_fore",at)
        g.solid(feature(i,"Tool"),"rf_print_tool",at)

static func _frame(a: Vector3,b: Vector3,hinge: Vector3) -> Transform3D:
    var y: Vector3 = (b-a).normalized()
    var z: Vector3 = hinge.cross(y).normalized()
    var x: Vector3 = y.cross(z).normalized()
    return Transform3D(Basis(x,y,z),a)

static func poses(index: int, t: float, active: bool) -> Dictionary:
    var root: Vector3 = MOUNTS[index]
    var radial: Vector3 = (root-BED).normalized()
    var tangent: Vector3 = Vector3.UP.cross(radial)
    # Distinct sectors keep the nozzle heads apart. The front remains open
    # for the existing independent SCARA and its continuous workpiece.
    var blend: float = 0.0
    if active:
        blend = smoothstep(0.04+float(index)*0.07,0.55,t)*(1.0-smoothstep(6.0,6.85-float(index)*0.12,t))
    var phase: float = t*TAU/1.15+float(index)*2.094
    var progress: float = clampf((t-0.35)/5.65,0.025,1.0)
    var work: Vector3 = BED+radial*(0.27+0.045*cos(phase))+tangent*(0.085*sin(phase))
    work.y = maxf(0.98,0.86+0.40*progress+0.065)
    var park: Vector3 = root-radial*0.28+Vector3.UP*2.23
    var tip: Vector3 = park.lerp(work,blend)
    var tool_axis: Vector3 = (Vector3.DOWN-radial*0.13*blend).normalized()
    var shoulder: Vector3 = root+Vector3.UP*SHOULDER_Y
    var wrist: Vector3 = tip-tool_axis*TOOL
    var reach: Vector3 = wrist-shoulder
    var d: float = clampf(reach.length(),0.12,UPPER+FORE-0.015)
    var along: Vector3 = reach.normalized()
    wrist = shoulder+along*d
    tip = wrist+tool_axis*TOOL
    var perpendicular: Vector3 = (Vector3.UP-along*along.dot(Vector3.UP)).normalized()
    var projected: float = (UPPER*UPPER-FORE*FORE+d*d)/(2.0*d)
    var rise: float = sqrt(maxf(0.0,UPPER*UPPER-projected*projected))
    var elbow: Vector3 = shoulder+along*projected+perpendicular*rise
    var hinge: Vector3 = along.cross(perpendicular).normalized()
    var a: Transform3D = _frame(shoulder,elbow,hinge)
    var b: Transform3D = _frame(elbow,wrist,hinge)
    var c: Transform3D = _frame(wrist,tip,hinge)
    return {"Yaw":Transform3D(Basis(Vector3.UP,atan2(-along.x,-along.z)),shoulder),
        "Shoulder":a,"Upper":a,"Elbow":b,"Fore":b,"Wrist":c,"Tool":c}

static func apply_pose(rest: Transform3D,index: int,group: Transform3D,body_yaw: float,model_scale: float) -> Transform3D:
    # All authored group offsets are measured relative to their mount. Apply
    # the rigid group transform once, including every bolt, rail and light.
    var body := Basis(Vector3.UP,body_yaw)
    var rotation: Basis = body*group.basis*body.inverse()
    var origin: Vector3 = body*(group.origin*model_scale)
    var mount: Vector3 = body*(MOUNTS[index]*model_scale)
    return Transform3D(rotation*rest.basis,origin+rotation*(rest.origin-mount))
