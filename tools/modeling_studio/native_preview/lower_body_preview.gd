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

func _ready() -> void:
    super._ready()
    if not is_instance_valid(model_root):
        return
    lower_ok = _setup_lower()
    if lower_ok:
        _apply_lower()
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
    return clips.has("Wait_motion")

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

func _apply_lower() -> void:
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
