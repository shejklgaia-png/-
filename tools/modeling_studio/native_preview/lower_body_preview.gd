extends "res://preview.gd"
## Lower-body-only authoring trial: original V116 bank and Standard clips.
## Reuse the parent native game ID renderer; no replacement meshes or locomotion controller.
const LowerRun = preload("res://scripts/sera_v107_locomotion.gd")
const AXIS_ALIGN = Quaternion(Vector3.UP, PI)
const NAMES = ["Waist","Thigh_R","LowerLeg_R","Foot_R","Thigh_L","LowerLeg_L","Foot_L"]
var gait := LowerRun.new()
var target: Dictionary = {}
var bind: Dictionary = {}
var source_ids: Dictionary = {}
var clips: Dictionary = {}
var lower_ok := false
var playing := true
var playback_speed := 1.0
var direction_deg := 0.0
var phase := 0.0
var active_clip := "Wait_motion"
var update_clock := 0.0
var root_scale := 1.0

# Candidate-specific provisional motion envelope, not a clearance certificate.
const RUN_MAX_KNEE := 100.0
const RUN_STRIDE_RATIO := 0.34
const RUN_LIFT_RATIO := 0.15
var source_links: Dictionary = {}
var sole_vertices: Dictionary = {}
var floor_y := 0.0
var gait_ranges: Dictionary = {}
var ranges_angle := -999.0
var last_ik_error := 0.0


func _ready() -> void:
    super._ready()
    if not is_instance_valid(model_root):
        return
    lower_ok = _setup_lower()
    if lower_ok:
        var args := OS.get_cmdline_user_args()
        if args.size()==2 and args[0]=="--audit-lower-run":
            _audit_run(args[1])
            return
        _apply_lower()
    elif OS.get_cmdline_user_args().has("--audit-lower-run"):
        get_tree().quit(2)
        return
    if web_window != null:
        web_window.seraLowerReady(lower_ok, JSON.stringify(clips.keys()))
    elif lower_ok:
        push_warning("Use Web lower-body controls for motion selection")

func _setup_lower() -> bool:
    if not gait.valid():
        push_error("Invalid canonical V116 motion bank")
        return false
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://lower_motion.json"))
    if not raw is Dictionary:
        return false
    var data: Dictionary = raw
    source_ids = data.get("target_source_ids",{})
    source_links = data.get("source_links_m",{})
    for joint_name in NAMES:
        var n := model_root.find_child(joint_name,true,false) as Node3D
        if n == null or not source_ids.has(joint_name) or not gait.has_bone(str(source_ids[joint_name])):
            push_error("Lower-body joint mapping missing: "+joint_name)
            return false
        target[joint_name] = n
        bind[joint_name] = n.transform
    for side in ["R","L"]:
        var hip: Node3D = target["Thigh_"+side]
        var knee: Node3D = target["LowerLeg_"+side]
        var foot: Node3D = target["Foot_"+side]
        if hip.get_parent() != target["Waist"] or knee.get_parent()!=hip or foot.get_parent()!=knee:
            push_error("Unexpected lower-body hierarchy")
            return false
    var knee_bind: Transform3D = bind["LowerLeg_R"]
    var foot_bind: Transform3D = bind["Foot_R"]
    root_scale = (knee_bind.origin.length()+foot_bind.origin.length()) / float(data["source_leg_length_m"])
    for raw_clip in data["animations"]:
        var tracks: Dictionary = {}
        var length: float = float(raw_clip.get("length",0))
        for uid in raw_clip["animators"]:
            var channels: Dictionary = {"rotation":[],"position":[]}
            for key in raw_clip["animators"][uid].get("keyframes",[]):
                var channel: String = str(key.get("channel",""))
                var points: Array = key.get("data_points",[])
                if not channels.has(channel) or points.is_empty():
                    continue
                var p: Dictionary = points[0]
                var value := Vector3(float(p.get("x",0)),float(p.get("y",0)),float(p.get("z",0)))
                var t: float = float(key.get("time",0))
                length=maxf(length,t)
                channels[channel].append({"time":t,"value":_bbq(value) if channel=="rotation" else value*0.065})
            for channel in channels:
                channels[channel].sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a["time"])<float(b["time"]))
            tracks[uid]=channels
        clips[str(raw_clip["name"])]={"length":length,"tracks":tracks}
    if not clips.has("Wait_motion"):
        return false
    for side in ["R","L"]:
        if not source_links.has(side):
            return false
        var foot: Node3D = target["Foot_"+side]
        var points := PackedVector3Array()
        for item in foot.find_children("*","MeshInstance3D",true,false):
            var mesh := item as MeshInstance3D
            if mesh.mesh == null:
                continue
            var relative: Transform3D = foot.global_transform.affine_inverse()*mesh.global_transform
            for surface in range(mesh.mesh.get_surface_count()):
                var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
                for point in vertices:
                    points.append(relative*point)
        if points.is_empty():
            push_error("No actual sole geometry for "+side)
            return false
        sole_vertices[side]=points
    floor_y = _lowest_sole()
    return true

func _bbq(v: Vector3) -> Quaternion:
    return (Quaternion(Vector3.BACK,deg_to_rad(v.z))*Quaternion(Vector3.UP,deg_to_rad(v.y))*Quaternion(Vector3.RIGHT,deg_to_rad(v.x))).normalized()

func _sample(keys: Array, t: float, rotation_channel: bool) -> Variant:
    if keys.is_empty():
        return Quaternion.IDENTITY if rotation_channel else Vector3.ZERO
    if t <= float(keys[0]["time"]):
        return keys[0]["value"]
    for i in range(1,keys.size()):
        var b: float = float(keys[i]["time"])
        if t <= b:
            var a: float = float(keys[i-1]["time"])
            var w: float = clampf((t-a)/maxf(b-a,0.000001),0,1)
            if rotation_channel:
                return (keys[i-1]["value"] as Quaternion).slerp(keys[i]["value"],w).normalized()
            return (keys[i-1]["value"] as Vector3).lerp(keys[i]["value"],w)
    return keys[-1]["value"]

func _twist(q: Quaternion, axis: Vector3) -> Quaternion:
    var p: Vector3 = axis*Vector3(q.x,q.y,q.z).dot(axis)
    if p.length_squared()+q.w*q.w<1e-12:
        return Quaternion.IDENTITY
    return Quaternion(p.x,p.y,p.z,q.w).normalized()


func _vec(a: Array) -> Vector3:
    return Vector3(float(a[0]),float(a[1]),float(a[2]))

func _aligned(q: Quaternion) -> Quaternion:
    return (AXIS_ALIGN*q*AXIS_ALIGN.inverse()).normalized()

func _lowest_sole() -> float:
    var low := INF
    var inv: Transform3D = model_root.global_transform.affine_inverse()
    for side in ["R","L"]:
        var foot: Node3D = target["Foot_"+side]
        var t: Transform3D = inv*foot.global_transform
        for point in sole_vertices[side]:
            low=minf(low,(t*point).y)
    return low

func _source_run(side: String, angle: float, p: float) -> Dictionary:
    var waist: Quaternion = gait.sample(str(source_ids["Waist"]),angle,p)["rotation"]
    var hip: Quaternion = gait.sample(str(source_ids["Thigh_"+side]),angle,p)["rotation"]
    var knee: Quaternion = gait.sample(str(source_ids["LowerLeg_"+side]),angle,p)["rotation"]
    var foot: Quaternion = gait.sample(str(source_ids["Foot_"+side]),angle,p)["rotation"]
    var links: Array = source_links[side]
    var upper: Vector3 = _vec(links[0])
    var lower: Vector3 = _vec(links[1])
    # Use the source ankle endpoint relative to hip, in the unrotated
    # character frame. Map once into candidate +Z coordinates.
    var endpoint: Vector3 = AXIS_ALIGN*(waist*(hip*(upper+knee*lower)))
    var fw: Quaternion = _aligned(waist*hip*knee*foot)
    return {"endpoint":endpoint,"foot":fw,"waist":_aligned(waist)}

func _range_update(angle: float) -> void:
    if is_equal_approx(ranges_angle,angle):
        return
    ranges_angle=angle
    gait_ranges.clear()
    # Actual source key samples define the lift envelope; no synthetic gait.
    for side in ["R","L"]:
        var lo := INF
        var hi := -INF
        for i in range(32):
            var p: Vector3 = _source_run(side,angle,float(i)/32.0)["endpoint"]
            lo=minf(lo,p.y)
            hi=maxf(hi,p.y)
        gait_ranges[side]=Vector2(lo,hi)

func _solve_run_leg(side: String, goal: Vector3, sole_basis: Basis) -> void:
    var hip: Node3D = target["Thigh_"+side]
    var knee: Node3D = target["LowerLeg_"+side]
    var foot: Node3D = target["Foot_"+side]
    var waist: Node3D = target["Waist"]
    var h: Transform3D = bind["Thigh_"+side]
    var k: Transform3D = bind["LowerLeg_"+side]
    var f: Transform3D = bind["Foot_"+side]
    var upper: Vector3 = k.origin
    var lower: Vector3 = f.origin
    var wanted: Vector3 = waist.basis.inverse()*goal
    var axis: Vector3 = upper.normalized()
    var parallel: Vector3 = Vector3.RIGHT*lower.x
    var radial: Vector3 = lower-parallel
    var c: float = upper.dot(radial)
    var d: float = upper.dot(Vector3.RIGHT.cross(radial))
    var amp: float = sqrt(c*c+d*d)
    var fixed: float = upper.length_squared()+lower.length_squared()+2.0*upper.dot(parallel)
    if amp<1e-9 or wanted.length_squared()<1e-9:
        return
    var arc: float = acos(clampf((wanted.length_squared()-fixed)/(2.0*amp),-1.0,1.0))
    var base_angle: float = atan2(d,c)
    # Positive X flexion is the candidate's backward knee bend (+Z front).
    var a: float = wrapf(base_angle+arc,-PI,PI)
    var b: float = wrapf(base_angle-arc,-PI,PI)
    var bend: float = a if a>=0 else b
    bend=clampf(bend,0.0,deg_to_rad(RUN_MAX_KNEE))
    var hinge := Quaternion(Vector3.RIGHT,bend)
    var endpoint: Vector3 = upper+hinge*lower
    var direction: Vector3 = wanted.normalized()
    var q0 := Quaternion(endpoint.normalized(),direction)
    # Same no-added-twist solution circle as the game hinge fitter.
    var q1: Quaternion = Quaternion(direction.x,direction.y,direction.z,0.0)*q0
    var u: float = Vector3(q0.x,q0.y,q0.z).dot(axis)
    var v: float = Vector3(q1.x,q1.y,q1.z).dot(axis)
    var swing: Quaternion = q0
    if u*u+v*v>1e-12:
        swing=Quaternion(q0.x*v-q1.x*u,q0.y*v-q1.y*u,q0.z*v-q1.z*u,q0.w*v-q1.w*u).normalized()
    swing=(swing*_twist(swing,axis).inverse()).normalized()
    hip.transform=Transform3D(h.basis*Basis(swing),h.origin)
    knee.transform=Transform3D(k.basis*Basis(hinge),k.origin)
    # Foot orientation in the unrotated candidate frame, never camera space.
    foot.transform=Transform3D((waist.basis*hip.basis*knee.basis).inverse()*sole_basis,f.origin)
    last_ik_error=maxf(last_ik_error,(swing*endpoint-wanted).length())

func _apply_run() -> void:
    var angle: float = deg_to_rad(direction_deg)
    _range_update(angle)
    var waist: Node3D = target["Waist"]
    var rest: Transform3D = bind["Waist"]
    var q: Quaternion = _source_run("R",angle,phase)["waist"]
    var e: Vector3 = Basis(q).get_euler(EULER_ORDER_YXZ)
    # Preserve source facing; avoid raw pelvis bank from a different body.
    var yaw_basis := Basis(Vector3.UP,e.y)
    var lean := Basis.from_euler(Vector3(clampf(e.x,-0.21,0.21),e.y,clampf(e.z,-0.14,0.14)),EULER_ORDER_YXZ)
    waist.transform=Transform3D(rest.basis*lean,rest.origin)
    last_ik_error=0.0
    for side in ["R","L"]:
        var k: Transform3D = bind["LowerLeg_"+side]
        var f: Transform3D = bind["Foot_"+side]
        var length: float = k.origin.length()+f.origin.length()
        var src: Dictionary = _source_run(side,angle,phase)
        var ep: Vector3 = src["endpoint"]
        var range_y: Vector2 = gait_ranges[side]
        var lift: float = clampf((ep.y-range_y.x)/maxf(range_y.y-range_y.x,0.001),0.0,1.0)
        # Retarget source foot trajectory to the current rigid link dimensions.
        # Bound upward and horizontal excursions; retain source phase/timing.
        var flat: Vector3 = Vector3(ep.x,0,ep.z)*root_scale
        flat=flat.limit_length(length*RUN_STRIDE_RATIO)
        var local_flat: Vector3 = yaw_basis.inverse()*flat
        local_flat.x=clampf(local_flat.x,-length*0.14,length*0.14)
        # Never allow the ankle to cross the center line in the pelvis frame.
        var hip_bind: Transform3D = bind["Thigh_"+side]
        if side=="R":
            local_flat.x=maxf(local_flat.x,-hip_bind.origin.x+length*0.045)
        else:
            local_flat.x=minf(local_flat.x,-hip_bind.origin.x-length*0.045)
        flat=yaw_basis*local_flat
        var goal: Vector3 = flat+Vector3(0,-length*(0.90-RUN_LIFT_RATIO*lift),0)
        var fq: Quaternion = src["foot"]
        var fe: Vector3 = (yaw_basis.inverse()*Basis(fq)).get_euler(EULER_ORDER_YXZ)
        # During support, keep sole level. Preserve bounded source toe pitch
        # during the actual swing instead of copying extreme ankle twists.
        var sole_basis: Basis = yaw_basis*Basis.from_euler(Vector3(
            clampf(fe.x,-0.44,0.44)*lift,clampf(fe.y,-0.22,0.22),clampf(fe.z,-0.12,0.12)*lift),EULER_ORDER_YXZ)
        _solve_run_leg(side,goal,sole_basis)
    # Ground by actual posed foot vertices, independent of the view camera.
    waist.position.y+=floor_y-_lowest_sole()


func _apply_lower() -> void:
    if active_clip == "RUN_V116":
        _apply_run()
        return
    for joint_name in NAMES:
        var n: Node3D = target[joint_name]
        var rest: Transform3D = bind[joint_name]
        var q := Quaternion.IDENTITY
        var offset := Vector3.ZERO
        if active_clip == "RUN_V116":
            var sample: Dictionary = gait.sample(str(source_ids[joint_name]),deg_to_rad(direction_deg),phase)
            q = sample["rotation"]
            offset = sample["position"]
        elif active_clip != "REST":
            var clip: Dictionary = clips[active_clip]
            var channels: Dictionary = clip["tracks"].get(source_ids[joint_name],{})
            q = _sample(channels.get("rotation",[]),phase*float(clip["length"]),true)
            offset = _sample(channels.get("position",[]),phase*float(clip["length"]),false)
        # Canonical source faces -Z, candidate +Z. Source side mapping was
        # checked against bind coordinates when staging. Keep rest link lengths.
        q=(AXIS_ALIGN*q*AXIS_ALIGN.inverse()).normalized()
        if joint_name.begins_with("LowerLeg_"):
            q=_twist(q,Vector3.RIGHT)
        elif joint_name.begins_with("Thigh_"):
            var child_bind: Transform3D = bind[joint_name.replace("Thigh_","LowerLeg_")]
            q=(q*_twist(q,child_bind.origin.normalized()).inverse()).normalized()
        n.transform=Transform3D(rest.basis*Basis(q),rest.origin)
        if joint_name=="Waist":
            # Vertical authored bob only: in-place part review, not gameplay travel.
            n.position.y+=offset.y*root_scale

func _process(delta: float) -> void:
    if not lower_ok:
        return
    if playing:
        var hz: float = 1.875 if active_clip=="RUN_V116" else 1.0
        if active_clip not in ["RUN_V116","REST"]:
            hz=1.0/maxf(float(clips[active_clip]["length"]),0.001)
        if active_clip=="RUN_V116" or (active_clip!="REST" and float(clips[active_clip]["length"])>0):
            phase=fposmod(phase+delta*playback_speed*hz,1.0)
        _apply_lower()
    update_clock+=delta
    if update_clock>=0.12 and web_window!=null:
        update_clock=0
        web_window.seraLowerState(phase,active_clip)

func _web_command(args: Array) -> void:
    if args.is_empty():
        return
    var op: String = str(args[0])
    if not lower_ok or not op.begins_with("lower_"):
        super._web_command(args)
        return
    if args.size()!=2:
        return
    match op:
        "lower_clip":
            var name: String=str(args[1])
            if name in ["REST","RUN_V116"] or clips.has(name):
                active_clip=name
                phase=0
        "lower_play": playing=bool(args[1])
        "lower_speed": playback_speed=clampf(float(args[1]),0.1,2.0)
        "lower_direction": direction_deg=fposmod(float(args[1]),360.0)
        "lower_phase":
            playing=false
            phase=clampf(float(args[1]),0,1)
    _apply_lower()


func _audit_run(path: String) -> void:
    var max_knee := 0.0
    var min_knee := 180.0
    var max_twist := 0.0
    var max_ground := 0.0
    var max_link_error := 0.0
    var max_ik := 0.0
    var min_separation := INF
    var rows: Array = []
    active_clip="RUN_V116"
    playing=false
    for direction in range(24):
        direction_deg=float(direction)*15.0
        for frame in range(32):
            phase=float(frame)/32.0
            _apply_run()
            var low: float = _lowest_sole()
            max_ground=maxf(max_ground,absf(low-floor_y))
            max_ik=maxf(max_ik,last_ik_error)
            var r: Node3D = target["Foot_R"]
            var l: Node3D = target["Foot_L"]
            var waist: Node3D = target["Waist"]
            var inv: Transform3D = waist.global_transform.affine_inverse()
            min_separation=minf(min_separation,(inv*r.global_position).x-(inv*l.global_position).x)
            for side in ["R","L"]:
                var hip: Node3D = target["Thigh_"+side]
                var knee: Node3D = target["LowerLeg_"+side]
                var foot: Node3D = target["Foot_"+side]
                var k: Transform3D = bind["LowerLeg_"+side]
                var f: Transform3D = bind["Foot_"+side]
                var a: float = rad_to_deg(wrapf(2.0*atan2(knee.quaternion.x,knee.quaternion.w),-PI,PI))
                max_knee=maxf(max_knee,a)
                min_knee=minf(min_knee,a)
                var tw: Quaternion = _twist(hip.quaternion,k.origin.normalized())
                max_twist=maxf(max_twist,rad_to_deg(2.0*acos(clampf(absf(tw.w),0.0,1.0))))
                max_link_error=maxf(max_link_error,absf(knee.position.length()-k.origin.length()))
                max_link_error=maxf(max_link_error,absf(foot.position.length()-f.origin.length()))
            if frame%8==0:
                rows.append({"direction_deg":direction_deg,"phase":phase,"ik_error_m":last_ik_error,"ground_error_m":absf(low-floor_y)})
    var passed: bool = min_knee>=-0.01 and max_knee<=RUN_MAX_KNEE+0.01 and max_twist<0.1 and max_ground<0.001 and max_link_error<0.00001 and min_separation>0.0
    var result := {"samples":768,"min_knee_deg":min_knee,"max_knee_deg":max_knee,"max_thigh_twist_deg":max_twist,"max_floor_error_m":max_ground,"max_link_length_error_m":max_link_error,"max_goal_error_m":max_ik,"min_ankle_separation_m":min_separation,"passed":passed,"samples_excerpt":rows,"limits":"Discrete native pose geometry audit; not mesh collision or actual game contact IK / browser visual approval."}
    var out := FileAccess.open(path,FileAccess.WRITE)
    if out==null:
        get_tree().quit(2)
        return
    out.store_string(JSON.stringify(result,"  "))
    out.close()
    print("LOWER_RUN_AUDIT ",JSON.stringify(result))
    get_tree().quit(0 if passed else 2)
