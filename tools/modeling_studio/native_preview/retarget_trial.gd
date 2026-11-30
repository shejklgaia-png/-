extends RefCounted
## Isolated authoring trial. Standard.bbmodel's own FK keys; no gameplay writes.
const UNIT: float = 0.065
const PALETTE = preload("res://assets/sera_godot_shading_texture.png")
const SourceCulling = preload("res://scripts/sera_face_culling.gd")
var root: Node3D
var torso: Node3D
var solver
var bones: Dictionary = {}
var by_name: Dictionary = {}
var rest_pos: Dictionary = {}
var rest_rot: Dictionary = {}
var clips: Dictionary = {}
var sockets: Array[Node3D] = []
var neck_socket: Node3D
const BASE_FIT_SCALE: float = 0.8125
const DEFAULT_SIZE_PERCENT: float = 143.0
# Standard.bbmodel: chest rim y=24, neck pivot y=23, UNIT=0.065.
const STANDARD_NECK_PIVOT_FROM_RIM: float = -1.0 * UNIT
const DEFAULT_NECK_DEPTH_PERCENT: float = 120.0
const MIN_NECK_DEPTH_PERCENT: float = -100.0
const MAX_NECK_DEPTH_PERCENT: float = 300.0
var neck_depth_percent: float = DEFAULT_NECK_DEPTH_PERCENT
var size_percent: float = DEFAULT_SIZE_PERCENT
var fit_scale: float = BASE_FIT_SCALE * DEFAULT_SIZE_PERCENT / 100.0
# Modesta chest faces +Z; the original Standard's feet/front face -Z.
var axis_alignment: Basis = Basis(Vector3.UP,PI)
var current: String = "Wait_motion"
var elapsed: float = 0.0
var playing: bool = true
var linked: bool = true
var speed: float = 1.0
var metrics: String = ""
var original_parts: Array[MeshInstance3D] = []
var body_parts: Array[MeshInstance3D] = []
var material: StandardMaterial3D
var arm_anchors: Array[Vector3] = [Vector3(0.249,-0.020,-0.010),Vector3(-0.249,-0.020,-0.010)]
var neck_rim_y: float = 0.0

func setup(host: Node3D, model: Node3D, articulation) -> bool:
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://models/core/Standard.bbmodel"))
    if not data is Dictionary:
        return false
    root = Node3D.new()
    root.name = "SourceFK"
    host.add_child(root)
    torso = model
    solver = articulation
    material = StandardMaterial3D.new()
    material.albedo_texture = PALETTE
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    var groups: Dictionary = {}
    var elements: Dictionary = {}
    for g in data.get("groups", []):
        groups[str(g.uuid)] = g
    for e in data.get("elements", []):
        elements[str(e.uuid)] = e
    for entry in data.get("outliner", []):
        _add(entry,root,Vector3.ZERO,groups,elements)
    for n in ["Waist","Torso","Chest","Shoulder_R","Shoulder_L","UpperArm_R","UpperArm_L","Neck"]:
        if not by_name.has(n):
            return false
    for n in ["Shoulder_Socket_R","Shoulder_Socket_L"]:
        var s := torso.find_child(n,true,false) as Node3D
        if s == null:
            return false
        sockets.append(s)
    neck_socket = torso.find_child("Neck_Collar",true,false) as Node3D
    if neck_socket == null:
        return false
    if not _measure_neck_rim():
        return false
    _build_animations(data)
    if not clips.has(current):
        return false
    # Parent under the original moving pelvis; use a fixed uniform fit.
    torso.reparent(by_name["Waist"],false)
    torso.transform = Transform3D(axis_alignment.scaled(Vector3.ONE*fit_scale),Vector3.ZERO)
    for mesh in body_parts:
        mesh.hide()
    apply(0.0)
    return true

func _measure_neck_rim() -> bool:
    # Measure the actual collar geometry in socket coordinates, not a scaled guessed anchor.
    var candidates: Array[Node] = neck_socket.find_children("*","MeshInstance3D",true,false)
    if neck_socket is MeshInstance3D:
        candidates.append(neck_socket)
    var top: float = -INF
    for candidate in candidates:
        var mesh := candidate as MeshInstance3D
        if mesh == null or mesh.mesh == null:
            continue
        var local_box: AABB = neck_socket.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
        top = maxf(top, local_box.end.y)
    if is_inf(top):
        push_error("R24 neck collar has no measurable mesh")
        return false
    neck_rim_y = top
    return true

func _add(entry: Variant, parent: Node3D, parent_origin: Vector3, groups: Dictionary, elements: Dictionary) -> void:
    if entry is Dictionary:
        var uid: String = str(entry.get("uuid",""))
        if not groups.has(uid):
            return
        var g: Dictionary = groups[uid]
        var origin: Vector3 = _to_v3(g.get("origin",[0,0,0]))
        var node := Node3D.new()
        node.name = str(g.get("name","Bone"))
        node.position = (origin-parent_origin)*UNIT
        node.quaternion = _blockbench_rotation(_to_v3(g.get("rotation",[0,0,0])))
        parent.add_child(node)
        bones[uid] = node
        by_name[String(node.name)] = node
        rest_pos[uid] = node.position
        rest_rot[uid] = node.quaternion
        for child in entry.get("children",[]):
            _add(child,node,origin,groups,elements)
    elif entry is String and elements.has(entry):
        var e: Dictionary = elements[entry]
        var name: String = str(e.get("name","Mesh"))
        # Sword (standard) only; never render the alternate katana or effect boards.
        if String(parent.name).begins_with("Katana") or name == "Swordeffect":
            return
        var mesh := _mesh(e)
        if mesh == null:
            return
        mesh.name = name
        mesh.position = (_to_v3(e.get("origin",[0,0,0]))-parent_origin)*UNIT
        parent.add_child(mesh)
        original_parts.append(mesh)
        if name in ["Torso_Mesh","Chest_Mesh"]:
            body_parts.append(mesh)

func _mesh(e: Dictionary) -> MeshInstance3D:
    var verts: Dictionary = e.get("vertices",{})
    var faces: Dictionary = e.get("faces",{})
    if verts.is_empty() or faces.is_empty():
        return null
    var winding: Dictionary = SourceCulling.inspect_element(e)
    var reverse: Dictionary = winding["reverse_faces"]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var count: int = 0
    for id in faces:
        var face: Dictionary = faces[id]
        var pts: Array[Vector3] = []
        var uv: Array[Vector2] = []
        for k in face.get("vertices",[]):
            if not verts.has(k):
                continue
            pts.append(_to_v3(verts[k])*UNIT)
            var xy: Array = face.get("uv",{}).get(k,[0,0])
            uv.append(Vector2(float(xy[0])/96.0,float(xy[1])/32.0))
        if pts.size() < 3:
            continue
        if bool(reverse.get(id,false)):
            pts.reverse()
            uv.reverse()
        var normal := Vector3.ZERO
        for i in range(1,pts.size()-1):
            normal += (pts[i]-pts[0]).cross(pts[i+1]-pts[0])
        if normal.length_squared() < 0.000000001:
            continue
        normal = normal.normalized()
        for i in range(1,pts.size()-1):
            if (pts[i]-pts[0]).cross(pts[i+1]-pts[0]).length_squared() < 0.000000001:
                continue
            for k in [0,i,i+1]:
                st.set_normal(normal)
                st.set_uv(uv[k])
                st.add_vertex(pts[k])
            count += 1
    if count == 0:
        return null
    var mesh := MeshInstance3D.new()
    mesh.mesh = st.commit()
    mesh.material_override = material
    mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return mesh

func _build_animations(data: Dictionary) -> void:
    for raw_clip in data.get("animations", []):
        var clip_name: String = str(raw_clip.get("name", ""))
        var tracks: Dictionary = {}
        var last_key_time: float = 0.0
        var raw_animators: Dictionary = raw_clip.get("animators", {})
        for uid_variant in raw_animators.keys():
            var uid: String = str(uid_variant)
            if not bones.has(uid):
                continue
            var animator: Dictionary = raw_animators[uid_variant]
            var channels: Dictionary = {"rotation": [], "position": [], "scale": []}
            for frame_value in animator.get("keyframes", []):
                var frame: Dictionary = frame_value
                var channel: String = str(frame.get("channel", ""))
                if channel != "rotation" and channel != "position" and channel != "scale":
                    continue
                var points: Array = frame.get("data_points", [])
                if points.is_empty():
                    continue
                var raw_point: Dictionary = points[0]
                var point := Vector3(
                    float(raw_point.get("x", 0)),
                    float(raw_point.get("y", 0)),
                    float(raw_point.get("z", 0))
                )
                var key_time: float = float(frame.get("time", 0))
                last_key_time = maxf(last_key_time, key_time)
                channels[channel].append({"time": key_time, "value": point})
            for channel in ["rotation", "position", "scale"]:
                var channel_frames: Array = channels[channel]
                channel_frames.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] < b["time"])
                if channel == "rotation":
                    for frame in channel_frames:
                        frame["quaternion"] = _blockbench_rotation(frame["value"])
                channels[channel] = channel_frames
            tracks[uid] = channels
        clips[clip_name] = {
            "length": float(raw_clip.get("length", 1.0)),
            "looped": str(raw_clip.get("loop", "loop")) != "once",
            "last_key_time": last_key_time,
            "tracks": tracks
        }

# v293: Read the new user-authored second slash from the latest Blockbench
# working model. This imports ONLY the animation and does not replace the A
# rig, equipment geometry, other clips, or the generated embedded source.
# Both Katana1 and Katana2 come from the same authored weapon file.
# The Standard base's Katana1 track is only a backward-compatible fallback.
func _blockbench_rotation(angles: Vector3) -> Quaternion:
    var x: float = deg_to_rad(wrapf(angles.x, -180.0, 180.0))
    var y: float = deg_to_rad(wrapf(angles.y, -180.0, 180.0))
    var z: float = deg_to_rad(wrapf(angles.z, -180.0, 180.0))
    return (Quaternion(Vector3.BACK, z) \
        * Quaternion(Vector3.UP, y) \
        * Quaternion(Vector3.RIGHT, x)).normalized()

func _rotation_at(keys: Array, t: float) -> Quaternion:
    if keys.is_empty():
        return Quaternion.IDENTITY
    if t <= float(keys[0]["time"]):
        return keys[0]["quaternion"]
    for i in range(1, keys.size()):
        var end_t: float = float(keys[i]["time"])
        if t <= end_t:
            var start_t: float = float(keys[i - 1]["time"])
            var factor: float = clampf((t - start_t) / maxf(end_t - start_t, 0.000001), 0.0, 1.0)
            var a: Quaternion = keys[i - 1]["quaternion"]
            var b: Quaternion = keys[i]["quaternion"]
            return a.slerp(b, factor).normalized()
    return keys[keys.size() - 1]["quaternion"]
func _value_at(keys: Array, t: float) -> Vector3:
    if keys.is_empty():
        return Vector3.ZERO
    if t <= float(keys[0]["time"]):
        return keys[0]["value"]
    for i in range(1, keys.size()):
        var end_t: float = float(keys[i]["time"])
        if t <= end_t:
            var start_t: float = float(keys[i - 1]["time"])
            var factor: float = clampf((t - start_t) / maxf(end_t - start_t, 0.000001), 0.0, 1.0)
            return (keys[i - 1]["value"] as Vector3).lerp(keys[i]["value"], factor)
    return keys[keys.size() - 1]["value"]
func _to_v3(value: Variant) -> Vector3:
    if value is Array and value.size() >= 3:
        return Vector3(float(value[0]), float(value[1]), float(value[2]))
    return Vector3.ZERO

func set_clip(name: String) -> void:
    if clips.has(name):
        current = name
        elapsed = 0.0
        apply(0.0)

func tick(delta: float) -> void:
    if playing:
        elapsed += delta*speed
    apply(elapsed)

func apply(t: float) -> void:
    if not clips.has(current):
        return
    var clip: Dictionary = clips[current]
    var length: float = float(clip["length"])
    var sample: float = fposmod(t,length+(0.0 if bool(clip["looped"]) else 0.35)) if length > 0.0 else 0.0
    sample = minf(sample,length)
    var tracks: Dictionary = clip["tracks"]
    # Reconstruct authored pose from bind each frame, not the previous corrected pose.
    for uid in bones:
        var bone: Node3D = bones[uid]
        var channels: Dictionary = tracks.get(uid,{})
        var rk: Array = channels.get("rotation",[])
        var sk: Array = channels.get("scale",[])
        bone.quaternion = _rotation_at(rk,sample) if not rk.is_empty() else rest_rot[uid]
        bone.position = (rest_pos[uid] as Vector3)+_value_at(channels.get("position",[]),sample)*UNIT
        bone.scale = _value_at(sk,sample) if not sk.is_empty() else Vector3.ONE
    torso.visible = linked
    for mesh in body_parts:
        mesh.visible = not linked
    if not linked:
        metrics = current + " | 元モデル"
        return
    var abdomen := axis_alignment.inverse()*_relative("Torso")*axis_alignment
    var chest := axis_alignment.inverse()*_relative("Chest")*axis_alignment
    # Read source block angles in their parent coordinate systems; pitch/roll only.
    # 60/40 split for original Torso; source Chest owns the third joint.
    var ab := abdomen.get_euler(EULER_ORDER_ZYX)
    var ch := chest.get_euler(EULER_ORDER_ZYX)
    solver.set_retarget_pose(ab,ch)
    for i in range(2):
        # With the 180-degree axis alignment, the source +X side
        # corresponds to the target -X socket. Match spatial side, not label.
        var suffix: String = "L" if i == 0 else "R"
        var sign_x: float = 1.0 if i == 0 else -1.0
        var shoulder := (axis_alignment.inverse()*_relative("Shoulder_"+suffix)*axis_alignment).get_euler(EULER_ORDER_YXZ)
        solver.set_shoulder(i,rad_to_deg(shoulder.z)*sign_x,-rad_to_deg(shoulder.y)*sign_x)
        # Preserve the source shoulder-pad and arm alignment together.
        # Translate their common parent until the upper-arm pivot meets the socket.
        var arm: Node3D = by_name["UpperArm_"+suffix]
        var shoulder_group: Node3D = by_name["Shoulder_"+suffix]
        shoulder_group.global_position += sockets[i].to_global(arm_anchors[i])-arm.global_position
    var neck: Node3D = by_name["Neck"]
    neck.global_position = neck_socket.to_global(Vector3(0,neck_rim_y,0)) + neck_socket.global_basis.y.normalized() * (STANDARD_NECK_PIVOT_FROM_RIM * neck_depth_percent / 100.0)
    metrics = "%s %.2fs | 腹部 %.1f° / %.1f° | 胸部 %.1f° / %.1f° | R %.1f° / %.1f° L %.1f° / %.1f°" % [current,sample,rad_to_deg(ab.x),rad_to_deg(ab.z),rad_to_deg(ch.x),rad_to_deg(ch.z),solver.shoulder_up[1],solver.shoulder_forward[1],solver.shoulder_up[0],solver.shoulder_forward[0]]

func _relative(name: String) -> Basis:
    var node: Node3D = by_name[name]
    for uid in bones:
        if bones[uid] == node:
            return Basis(rest_rot[uid]).inverse()*Basis(node.quaternion)
    return Basis.IDENTITY

func set_size_percent(value: float) -> void:
    size_percent = clampf(value,100.0,200.0)
    fit_scale = BASE_FIT_SCALE * size_percent / 100.0
    torso.transform = Transform3D(axis_alignment.scaled(Vector3.ONE*fit_scale),Vector3.ZERO)
    apply(elapsed)

func set_neck_depth_percent(value: float) -> void:
    neck_depth_percent = clampf(value,MIN_NECK_DEPTH_PERCENT,MAX_NECK_DEPTH_PERCENT)
    apply(elapsed)
