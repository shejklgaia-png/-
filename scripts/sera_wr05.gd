extends RefCounted
## R16 expressed in the existing interchangeable rig. No second character,
## second animation clock, or forward travel on the visual root.
const Data = preload("res://assets/wr05/poses.gd")
const Timing = preload("res://scripts/sera_wr05_timing.gd")
const Digits = preload("res://assets/wr05/fingers.gd")
const Exhaust = preload("res://scripts/back_thruster_fx.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const SRC := "res://models/modular/WR05.glb"
# WR15 shares the axes, grip and clips of WR05. No thrusters; the bit is the contact edge.
const AXE_SRC := "res://models/modular/AXH_Blade.glb"
const AXE_TIP := Vector3(0.0, -0.36, 1.74)
const AXE_BASE := Vector3(0.0, -0.36, 0.40)
const BLADE_TIP := Vector3(0.0, -0.05, 1.84)
const CLIPS := ["Heavy_01", "Heavy_02", "Heavy_03"]
# Frame 0 is the original ready pose. Adjacent attacks share one boundary.
const DEFAULT_FPS := 60.0
var playback_fps := DEFAULT_FPS
const FOLLOW = Timing.END
const RETURNS := ["Heavy_Return_01", "Heavy_Return_02", "Heavy_Return_03"]
const RETURN_SECONDS := [0.78, 0.68, 0.68]
const LEG_JOINTS := ["Waist", "Thigh_L", "LowerLeg_L", "Foot_L",
    "Thigh_R", "LowerLeg_R", "Foot_R"]
const START = Timing.START
const END = Timing.END
# Third-stage chase starts on release, not during the deliberate windup.
const BOOST := [1, 34, 102]
const HIT = Data.HIT
const TIP := Vector3(0.014756313, -0.046079826, 1.919860059)
const BASE := Vector3(0.003, -0.12, 0.40)
const RIGHT := Vector3(0.110, -0.061, 0.0)
const SLOT := Vector3(0, 0, -0.077051765)
const LEFT := Vector3(-0.110, -0.061, 0)
const ARM_NAMES := ["Shoulder_L","UpperArm_L","Forearm_L","Hand_L",
    "Shoulder_R","UpperArm_R","Forearm_R","Hand_R"]
static var keys := PackedByteArray()
static var grasp_keys := PackedByteArray()
static var digit_keys := PackedByteArray()
var columns := {}
var arm_columns := {}
var joints := {}
## The blade in hand. select() swaps it with the equipped set.
var sword: MeshInstance3D
var blades := {}
var tip := TIP
var base := BASE
var a := 0
var b := 0
var weight := 0.0
var frame := 0.0
var landing_mix := -1.0
var return_progress := -1.0
var _legs := {}
var _jets: Node3D
var _flames: Array[ShaderMaterial] = []
var grip := RIGHT
var left_grip := LEFT

static func load_mesh(path := SRC) -> Mesh:
    var source: Node
    if ResourceLoader.exists(path, "PackedScene"):
        var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
        if scene != null:
            source = scene.instantiate()
    if source == null and FileAccess.file_exists(path):
        var doc := GLTFDocument.new()
        var state := GLTFState.new()
        if doc.append_from_file(path, state) == OK:
            source = doc.generate_scene(state)
    if source == null:
        return null
    var piece := source as MeshInstance3D
    if piece == null:
        var meshes := source.find_children("*", "MeshInstance3D", true, false)
        if not meshes.is_empty():
            piece = meshes[0] as MeshInstance3D
    var result: Mesh = piece.mesh if piece != null else null
    source.free()
    return result

func install(bones: Dictionary, register: Callable) -> void:
    for uid in bones:
        var bone: Node3D = bones[uid]
        var label := String(bone.name)
        var col := Data.JOINTS.find(label.trim_prefix("Bird_"))
        if col >= 0 and label.begins_with("Bird_"):
            columns[uid] = col * 8
            continue
        if col < 0 or label == "Sword" or joints.has(label):
            continue
        columns[uid] = col * 8
        joints[label] = bone
        if label in LEG_JOINTS:
            _legs[col * 8] = true
        if label in ARM_NAMES:
            arm_columns[uid] = col * 8
    if not joints.has("Hand_R"):
        return
    var asset := load_mesh()
    if asset == null:
        push_warning("WR05 mesh unavailable")
        return
    if keys.is_empty():
        keys = Marshalls.base64_to_raw(Data.FRAMES)
    if grasp_keys.is_empty():
        grasp_keys = Marshalls.base64_to_raw(Data.GRASPS)
    if digit_keys.is_empty():
        digit_keys = Marshalls.base64_to_raw(Digits.FRAMES)
    _add_blade(HandRules.GREATSWORD, "WR05", asset, register)
    asset = load_mesh(AXE_SRC)
    if asset == null:
        push_warning("WR15 mesh unavailable")
    else:
        _add_blade(HandRules.GREATAXE, "WR15", asset, register)
    for id: String in HandRules.GREATBLADES:
        asset = load_mesh("res://models/modular/" + id + "_Blade.glb")
        if asset == null:
            push_warning(id + " mesh unavailable")
        else:
            _add_blade(id, id + "_Blade", asset, register)
    sword = blades[HandRules.GREATSWORD]
    sample(0.0)
    mount("WHT")


func _add_blade(set_id: String, label: String, asset: Mesh, register: Callable) -> void:
    var blade := MeshInstance3D.new()
    blade.mesh = asset
    blade.name = label
    blade.visible = false
    blade.set_meta("sera_preserve_imported_mesh", true)
    blade.set_meta("sera_equipment_set", set_id)
    blade.set_meta("sera_equipment_slot", "weapon_r")
    blade.set_meta("sera_graphics_outline_category", "part")
    blade.set_meta("sera_paint_region_id", label + ".Sword")
    blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    joints.Hand_R.add_child(blade)
    register.call(set_id, "weapon_r", blade)
    blades[set_id] = blade


## Take over the pose of the blade held until now, so a swap never jumps.
func select(set_id: String) -> void:
    var next: MeshInstance3D = blades.get(set_id)
    if next == null or next == sword:
        return
    stop_jets()
    next.transform = sword.transform
    sword = next
    var axe := set_id == HandRules.GREATAXE
    tip = AXE_TIP if axe else (BLADE_TIP if set_id in HandRules.GREATBLADES else TIP)
    base = AXE_BASE if axe else BASE

func install_clips(bank: Dictionary) -> void:
    for i in CLIPS.size():
        var seconds: float = Timing.duration(i,playback_fps)
        bank[CLIPS[i]] = {"length":seconds, "last_key_time":seconds,
            "looped":false, "tracks":{}, "heavy_stage":i}

    for i in RETURNS.size():
        var seconds: float = Timing.tail_duration(i,playback_fps) + RETURN_SECONDS[i]
        bank[RETURNS[i]] = {"length": seconds, "last_key_time": seconds,
            "looped": false, "tracks": {}, "heavy_return": i}


# Capture the exact terminal frame of a standalone swing. Feet turn toward
# the planted stance first, then the shoulder line and the blade settle.
func sample_return(stage: int, seconds: float) -> void:
    var tail_seconds := Timing.tail_duration(stage,playback_fps)
    if seconds <= tail_seconds:
        sample(float(END[stage]) + seconds*playback_fps)
        return
    sample(Data.END[stage])
    b = 0
    return_progress = clampf((seconds-tail_seconds) / RETURN_SECONDS[stage], 0.0, 1.0)
    landing_mix = smoothstep(0.0, 0.68, return_progress)
    weight = smoothstep(0.0, 1.0, return_progress)


func sample(f: float) -> void:
    return_progress = -1.0
    landing_mix = -1.0
    frame = clampf(f, 0.0, float(Data.END[2]))
    a = floori(frame) * Data.STRIDE
    b = mini(a + Data.STRIDE, keys.size() - Data.STRIDE)
    weight = frame - floorf(frame)

func sample_stage(stage: int, seconds: float) -> void:
    sample(Timing.frame_for_time(stage,seconds,playback_fps))


func _quat(k: int) -> Quaternion:
    return Quaternion(keys.decode_s16(k), keys.decode_s16(k+2),
        keys.decode_s16(k+4), keys.decode_s16(k+6)).normalized()

func rotation(col: int) -> Quaternion:
    var mix := landing_mix if landing_mix >= 0.0 and _legs.has(col) else weight
    return _quat(a+col).slerp(_quat(b+col),mix)

func _delta(k: int) -> Vector3:
    return Vector3(keys.decode_s16(k),keys.decode_s16(k+2),keys.decode_s16(k+4))/32767.0

# The approved editor moves the grip along the shaft and rolls the wrists.
# The actual hand-local sword translation and both grasp points are baked,
# rather than reconstructing the old fixed grip for every pose.
func _grasp_sample(offset: int) -> Vector3:
    var ga := floori(float(a) / Data.STRIDE) * Data.GRASP_STRIDE + offset
    var gb := floori(float(b) / Data.STRIDE) * Data.GRASP_STRIDE + offset
    var first := Vector3(grasp_keys.decode_s16(ga), grasp_keys.decode_s16(ga+2), grasp_keys.decode_s16(ga+4)) / 32767.0
    var second := Vector3(grasp_keys.decode_s16(gb), grasp_keys.decode_s16(gb+2), grasp_keys.decode_s16(gb+4)) / 32767.0
    return first.lerp(second, weight)

# Exact authored hand-local transforms. One interpolation clock with wrist,
# sword, hit and both real grasp sockets; ready uses the original hand.
func _digit_offset(row: int, side: String, digit: int) -> int:
    return row * Digits.STRIDE + (15 if side == "L" else 0) * 14 + digit * 14

func _digit_rotation(at: int) -> Quaternion:
    return Quaternion(digit_keys.decode_s16(at+6), digit_keys.decode_s16(at+8),
        digit_keys.decode_s16(at+10), digit_keys.decode_s16(at+12)).normalized()

func _digit_position(at: int) -> Vector3:
    return Vector3(digit_keys.decode_s16(at), digit_keys.decode_s16(at+2), digit_keys.decode_s16(at+4)) / 32767.0

func finger_pose(side: String, digit: int) -> Transform3D:
    var first := _digit_offset(floori(float(a)/Data.STRIDE), side, digit)
    var second := _digit_offset(floori(float(b)/Data.STRIDE), side, digit)
    return Transform3D(Basis(_digit_rotation(first).slerp(_digit_rotation(second), weight)),
        _digit_position(first).lerp(_digit_position(second), weight))

func _digit_delta_angle(row: int, side: String, digit: int) -> float:
    if row == 0:
        return 0.0 # The target's own closed rest pose is the ready grip.
    var q := _digit_rotation(_digit_offset(row, side, digit))
    var reference := _digit_rotation(_digit_offset(1, side, digit))
    var delta := (q * reference.inverse()).normalized()
    return wrapf(2.0*atan2(delta.z, delta.w), -PI, PI)

func finger_delta_angle(side: String, digit: int) -> float:
    return lerp_angle(_digit_delta_angle(floori(float(a)/Data.STRIDE),side,digit),
        _digit_delta_angle(floori(float(b)/Data.STRIDE),side,digit),weight)

func waist() -> Vector3:
    var mix := landing_mix if landing_mix >= 0.0 else weight
    return _delta(a+Data.STRIDE-6).lerp(_delta(b+Data.STRIDE-6),mix)

func shoulder_offset(bone: Node3D) -> Vector3:
    var offset := Data.STRIDE - 18
    if bone == joints.get("Shoulder_R"):
        offset += 6
    elif bone != joints.get("Shoulder_L"):
        return Vector3.ZERO
    return _delta(a + offset).lerp(_delta(b + offset), weight)

func mount(arms: String) -> void:
    match arms:
        "S04": grip = Vector3(0.139, -0.002, -0.009)
        "NEON": grip = Vector3(0.108, -0.045, 0.0)
        "S01": grip = Vector3(0.112, -0.068, 0.0)
        "S13": grip = Vector3(0.1355, -0.0453, -0.030)
        "FIN": grip = Vector3(0.088, -0.047, 0.0)
        "R07": grip = Vector3(0.1481, -0.0583, 0.013)
        "ORG": grip = Vector3(0.112, -0.040, 0.0)
        "PAK": grip = Vector3(0.121, -0.054, 0.0)
        "AST": grip = Vector3(0.080850, -0.049000, 0.0)
        "IVR": grip = Vector3(0.098, -0.037, 0.0)
        "KRG": grip = Vector3(0.0392, -0.0494, 0.0)
        "TIN": grip = Vector3(0.08706790, -0.05597222, 0.00000000)
        "C": grip = Vector3(0.125, -0.041, -0.015)
        "A", "B": grip = Vector3(0.12969, 0.0, -0.065)
        _: grip = RIGHT
    left_grip = Vector3(-0.13,0,0) if arms in ["A","B"] else Vector3(-grip.x,grip.y,grip.z)
    sword.quaternion = rotation(Data.JOINTS.find("Sword")*8)
    sword.position = _grasp_sample(0) + (grip - RIGHT)

func exhibit(arms: String) -> void:
    sample(0.0)
    for label in ARM_NAMES:
        var joint: Node3D = joints[label]
        joint.quaternion = rotation(Data.JOINTS.find(label)*8)
    mount(arms)
    fit_grasp(1.0)

# In flight the boot follows the shin. Only transfer the world-space
# shoe basis across the constrained solve near the two ground contacts.
func planted_weight() -> float:
    if landing_mix >= 0.0:
        return landing_mix
    return 1.0 if frame > 0.0 else 0.0


func clearance() -> float:
    if landing_mix >= 0.0:
        return float(Data.HEIGHT_MM[roundi(frame)]) * 0.001 * (1.0 - landing_mix)
    var i := floori(frame)
    return lerpf(Data.HEIGHT_MM[i],Data.HEIGHT_MM[mini(i+1,Data.END[2])],weight)*0.001

func segment() -> PackedVector3Array:
    if not is_instance_valid(sword) or not sword.visible:
        return PackedVector3Array()
    return PackedVector3Array([sword.to_global(base), sword.to_global(tip)])

# Rotate around the fitted upper arm and elbow. Never translate a shoulder.
# Work in the chest frame so detached display rigs also work outside a tree.
func _reach(side: String, target: Vector3, amount: float) -> void:
    var shoulder: Node3D = joints["Shoulder_"+side]
    var upper: Node3D = joints["UpperArm_"+side]
    var fore: Node3D = joints["Forearm_"+side]
    var hand: Node3D = joints["Hand_"+side]
    var u := shoulder.transform * upper.transform
    var e := u * fore.transform
    var h := e * hand.transform
    if target.distance_squared_to(h.origin) < 0.000001:
        return
    var axis := target - u.origin
    var l1 := fore.position.length()
    var l2 := hand.position.length()
    var d := clampf(axis.length(),absf(l1-l2)+0.001,l1+l2-0.0002)
    var n := axis.normalized()
    var pole := (e.origin-u.origin).slide(n)
    if pole.length_squared() < 0.0000001 or n.is_zero_approx():
        return
    var x := (d*d+l1*l1-l2*l2)/(2.0*d)
    var elbow := u.origin+n*x+pole.normalized()*sqrt(maxf(0.0,l1*l1-x*x))
    var ub := Basis(Quaternion((e.origin-u.origin).normalized(),(elbow-u.origin).normalized()))*u.basis
    var eb := Basis(Quaternion((h.origin-e.origin).normalized(),(u.origin+n*d-elbow).normalized()))*e.basis
    upper.quaternion = upper.quaternion.slerp((shoulder.basis.inverse()*ub).get_rotation_quaternion(),amount)
    fore.quaternion = fore.quaternion.slerp((ub.inverse()*eb).get_rotation_quaternion(),amount)
    hand.quaternion = hand.quaternion.slerp((eb.inverse()*h.basis).get_rotation_quaternion(),amount)

# The approved LowDeep35 motion retains both contacts throughout.
func offhand_grasp_weight() -> float:
    return 1.0

func offhand_grasp_weight_for_clip(clip_name: String) -> float:
    # Equipment refresh may precede pose sampling after a clip change.
    # Don't inherit an interrupted swing's cached frame in WAIT/NEXUS.
    return offhand_grasp_weight() if clip_name in CLIPS or clip_name in RETURNS else 1.0

func fit_grasp(amount: float) -> void:
    if amount <= 0.0:
        return
    var release := offhand_grasp_weight()
    if release <= 0.0:
        return
    var r: Transform3D = joints.Shoulder_R.transform*joints.UpperArm_R.transform*joints.Forearm_R.transform*joints.Hand_R.transform
    var l: Transform3D = joints.Shoulder_L.transform*joints.UpperArm_L.transform*joints.Forearm_L.transform*joints.Hand_L.transform
    var fitted_left_grasp := _grasp_sample(6) + (left_grip - LEFT)
    var target := (r*sword.transform)*_grasp_sample(12) - l.basis*fitted_left_grasp
    # Different shoulder widths may require sharing the adjustment.
    var lu: Transform3D = joints.Shoulder_L.transform*joints.UpperArm_L.transform
    var limit: float = joints.Forearm_L.position.length()+joints.Hand_L.position.length()
    var correction := (target-lu.origin).limit_length(limit)- (target-lu.origin)
    if correction.length_squared() > 0.000001:
        _reach("R",r.origin+correction,amount*release)
        var now: Transform3D = joints.Shoulder_R.transform*joints.UpperArm_R.transform*joints.Forearm_R.transform*joints.Hand_R.transform
        target += now.origin-r.origin
    _reach("L",target,amount*release)

# WR05 mesh-local socket centres. The two plumes follow the mesh even
# while the hand is turning. Never steer the blade like a back thruster.
func _install_jets() -> void:
    _jets = Node3D.new()
    _jets.name = "WR05Exhaust"
    _jets.set_meta("sera_no_view_edges", true)
    _jets.set_meta("sera_skip_common_id_outline", true)
    _jets.set_meta("FX_NO_OUTLINE", true)
    sword.add_child(_jets)
    for z in [0.7835, 1.3297]:
        var nozzle := Node3D.new()
        nozzle.position = Vector3(0.015, 0.221, z)
        nozzle.basis = Basis(Vector3.RIGHT, -PI * 0.5)
        _jets.add_child(nozzle)
        _flames.append(Exhaust.attach_tube(nozzle, 0.072, 0.74, Color("#ff6811cc"), 0.0))
        _flames.append(Exhaust.attach_tube(nozzle, 0.037, 0.44, Color("#ffb238db"), 2.1))


func stop_jets() -> void:
    if is_instance_valid(_jets):
        _jets.hide()


func present_jets(stage: int) -> void:
    if stage < 0 or sword != blades.get(HandRules.GREATSWORD):
        stop_jets()
        return
    var offset := frame - float(HIT[stage])
    var strength := smoothstep(-8.0, -3.0, offset) * (1.0 - smoothstep(-1.0, 4.0, offset))
    if strength <= 0.0:
        stop_jets()
        return
    if not is_instance_valid(_jets):
        _install_jets()
    _jets.show()
    var extension := (1.22 if stage == 2 else 1.0) * (0.18 + 0.82 * strength)
    for nozzle: Node3D in _jets.get_children():
        nozzle.scale.z = extension
    for flame in _flames:
        flame.set_shader_parameter("strength", strength)
