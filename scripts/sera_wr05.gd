extends RefCounted
const EquipmentAtlas = preload("res://scripts/sera_equipment_atlas.gd")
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
const RELEASED := Vector2(0.15,0.8) # 表で、剣が右手からこれだけ離れていれば(m)、右手は柄を離している
const RETURN_SETTLE := 0.25
const RETURN_IDLE := 0.55 # 戻りのこの割合から、両腕を待機の形へ寄せる
const FLOOR_SETTLE_SECONDS := [0.195, 0.255, 0.266]
# Dedicated neutral recovery; its endpoints are the completed strike and
# the original ready pose. The following strike's rows are never sampled.
# 振り抜いた形のまま止める時間。締めだけ長い。この間も体は降りる
const RECOVERY_HOLD := [0.05, 0.05, 0.17]
const RECOVERY_SECONDS := [0.71, 0.59, 0.91]
# 締めは、操作を受け付ける時刻を変えずに大きく振り抜く。残りの振り抜き(この行数)を、戻りの止めの間に見せる
const FOLLOW_ROWS := [0, 0, 10]
const RECOVERY_EASE_IN := [0.095, 0.115, 0.17]
# 振り抜きの止めの後、腹から上と剣の動きを表から読む段。値は表の中の始まりの行(振り終わりと同じ姿勢)と、そこから進む行の数。終わりの行は構え(行0)と同じ姿勢。0の段は今までどおり計算で戻す。
# 左へ振り抜いた後は左手だけで剣を持っているので、右手から計算すると、剣が体の前を横へ回り、腕が跳ねる
const RETURN_ROW = Data.RETURN_ROW
const RETURN_ROWS = Data.RETURN_ROWS
const LEG_JOINTS := ["Waist", "Thigh_L", "LowerLeg_L", "Foot_L",
    "Thigh_R", "LowerLeg_R", "Foot_R"]
const START = Timing.START
const END = Timing.END
# Third-stage chase starts on release, not during the deliberate windup.
const BOOST := [1, 46, 117]
const HIT = Data.HIT
const TIP := Vector3(0.014756313, -0.046079826, 1.919860059)
const BASE := Vector3(0.003, -0.12, 0.40)
const RIGHT := Vector3(0.110, -0.061, 0.0)
const SLOT := Vector3(0, 0, -0.077051765)
const LEFT := Vector3(-0.110, -0.061, 0)
## 右肩の付け根を前へ出した量の、この割合だけ上へも持ち上げる。左は振りかぶりで前へ出ていて当たりで急に引くので、上げると左腕が跳ねる
const SHOULDER_RISE := 0.7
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
## 戻りの表を読む間の行(-1は使わない)。腰と脚と指は a・b・weight のまま
var _upper := -1.0
var landing_mix := -1.0
var return_progress := -1.0
var neutral_key := ""
var neutral_sword := Transform3D.IDENTITY
var recovery_sword := Transform3D.IDENTITY
var recovery_stage := -1
var front_fit_source := Transform3D.IDENTITY
var _front_release_arms: Array[Transform3D] = []
var _follow_shift: Array[Quaternion] = []
var _idle_right: Array[Quaternion] = [] # 待機の右腕4つと、右手から見た剣の向き
var _return_shift: Array[Quaternion] = [] # 表で作った戻りの間に消していくずれ
var _idle_arms: Array[Transform3D] = []
var _front_offhand_out: Array[Quaternion] = []
var _front_offhand_idle: Array[Quaternion] = []
var _front_offhand_idle_gap := 0.0
var _front_offhand_seconds := 0.0
var neutral_offset_grip := false
var released_offset_grip := false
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
    for id: String in HandRules.GREATBLADES + HandRules.LONGSWORDS:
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
    blade.mesh = EquipmentAtlas.mesh(asset)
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
    tip = AXE_TIP if axe else (BLADE_TIP if set_id in HandRules.GREATBLADES or set_id in HandRules.LONGSWORDS else TIP)
    base = AXE_BASE if axe else BASE

func install_clips(bank: Dictionary) -> void:
    for i in CLIPS.size():
        var seconds: float = Timing.duration(i,playback_fps)
        bank[CLIPS[i]] = {"length":seconds, "last_key_time":seconds,
            "looped":false, "tracks":{}, "heavy_stage":i}

    for i in RETURNS.size():
        var seconds: float = RECOVERY_SECONDS[i]
        bank[RETURNS[i]] = {"length": seconds, "last_key_time": seconds,
            "looped": false, "tracks": {}, "heavy_return": i}


# Separate from the source attack clock. Keep the exact terminal pose first,
# then blend only that pose and the original neutral carry. Keep F19/53/120 as
# the sampled contact/landing source, not the following wind-up's first frame.
func sample_return(stage: int, seconds: float) -> void:
    sample(float(END[stage]) + FOLLOW_ROWS[stage]*clampf(seconds/RECOVERY_HOLD[stage],0.0,1.0))
    weight = smoothstep(RECOVERY_EASE_IN[stage], RECOVERY_SECONDS[stage], seconds)
    if weight > 0.0:
        b = 0
    if RETURN_ROW[stage] > 0 and seconds > RECOVERY_HOLD[stage] and seconds < RECOVERY_SECONDS[stage]-0.000001:
        _upper = lerpf(float(RETURN_ROW[stage]),float(RETURN_ROW[stage]+RETURN_ROWS[stage]),clampf(inverse_lerp(RECOVERY_HOLD[stage],RECOVERY_SECONDS[stage],seconds),0.0,1.0))
    return_progress = clampf(seconds / FLOOR_SETTLE_SECONDS[stage],0.0,1.0)


## 戻りに入った時の腕と剣が、表の姿勢からどれだけずれているか(狙いの補正や、機体ごとの合わせの分)
func _measure_follow() -> void:
    _follow_shift.clear()
    _return_shift.clear()
    if recovery_stage < 0:
        return
    var row: int = END[recovery_stage]*Data.STRIDE
    for label in ARM_NAMES:
        _return_shift.append(_quat(row+Data.JOINTS.find(label)*8).inverse()*(joints[label] as Node3D).quaternion)
    if FOLLOW_ROWS[recovery_stage] > 0:
        _follow_shift = _return_shift.duplicate()


## 振り抜きの続き。ずれを保ったまま表を進め、進んだ所を戻りの始まりとして覚え直す
func _present_follow(world_from_rig: Transform3D, amount: float) -> void:
    var at: float = float(END[recovery_stage]) + FOLLOW_ROWS[recovery_stage]*amount
    var first := floori(at)*Data.STRIDE
    var second := mini(first+Data.STRIDE,keys.size()-Data.STRIDE)
    var mix := at-floorf(at)
    for i in ARM_NAMES.size():
        var col: int = Data.JOINTS.find(ARM_NAMES[i])*8
        var joint: Node3D = joints[ARM_NAMES[i]]
        joint.quaternion = _quat(first+col).slerp(_quat(second+col),mix)*_follow_shift[i]
        _front_release_arms[i] = joint.transform
    front_fit_source = world_from_rig.affine_inverse()*sword.global_transform
    recovery_sword = front_fit_source


## 表で作った戻り。振り終わりにあったずれ(狙いの補正や、機体ごとの合わせの分)を消しながら表を追い、左手を剣へ付け直す
func _present_return(seconds: float) -> void:
    var left := 1.0-smoothstep(0.0,RETURN_SETTLE,seconds)
    for i in ARM_NAMES.size():
        var joint: Node3D = joints[ARM_NAMES[i]]
        joint.quaternion = rotation(Data.JOINTS.find(ARM_NAMES[i])*8)*Quaternion.IDENTITY.slerp(_return_shift[i],left)
    sword.quaternion = rotation(Data.JOINTS.find("Sword")*8)
    sword.position = _grasp_sample(0) + (grip - RIGHT)
    fit_grasp(1.0-left)
    # 構えの腕は、機体ごとの合わせで表と違うことがある。終わりに向けて、待機で見えている腕と剣へ寄せる
    var settle := smoothstep(RETURN_IDLE,1.0,inverse_lerp(RECOVERY_HOLD[recovery_stage],RECOVERY_SECONDS[recovery_stage],seconds+RECOVERY_HOLD[recovery_stage]))
    if settle > 0.0 and _idle_arms.size() == 4 and _idle_right.size() == 5:
        for i in range(4,8):
            var arm: Node3D = joints[ARM_NAMES[i]]
            arm.quaternion = arm.quaternion.slerp(_idle_right[i-4],settle)
        sword.quaternion = sword.quaternion.slerp(_idle_right[4],settle)
        for i in range(4):
            var arm: Node3D = joints[ARM_NAMES[i]]
            arm.quaternion = arm.quaternion.slerp(_idle_arms[i].basis.get_rotation_quaternion(),settle)
        fit_grasp(1.0-settle if neutral_offset_grip else 1.0)


# The weapon leads this non-combat return. Independent elbow interpolation
# can cross the grip's inverse-kinematic branch and flip the blade over the head.
func grasp_gap() -> float:
    var left: Node3D = joints.Hand_L
    return left.to_global(_grasp_sample(6) + (left_grip - LEFT)).distance_to(
        sword.to_global(_grasp_sample(12)))


func remember_neutral(world_from_rig: Transform3D, key: String) -> void:
    if neutral_key != key:
        neutral_sword = world_from_rig.affine_inverse() * sword.global_transform
        _front_offhand_idle_gap = grasp_gap()
        _idle_arms.clear()
        for i in range(4):
            _idle_arms.append((joints[ARM_NAMES[i]] as Node3D).transform)
        _idle_right.clear()
        for i in range(4,8):
            _idle_right.append((joints[ARM_NAMES[i]] as Node3D).quaternion)
        _idle_right.append(sword.quaternion)
        neutral_offset_grip = _front_offhand_idle_gap > 0.025
        _front_offhand_idle.clear()
        if neutral_offset_grip or key.begins_with("C/C/"):
            for i in range(4):
                _front_offhand_idle.append((joints[ARM_NAMES[i]] as Node3D).quaternion)
        neutral_key = key


func begin_recovery(world_from_rig: Transform3D, key: String, stage: int, padded_shell: bool) -> void:
    recovery_stage = stage if neutral_key == key else -1
    recovery_sword = world_from_rig.affine_inverse() * sword.global_transform
    var outgoing_gap := grasp_gap()
    released_offset_grip = padded_shell or outgoing_gap > 0.025
    _front_release_arms.clear()
    for label in ARM_NAMES:
        _front_release_arms.append((joints[label] as Node3D).transform)
    _measure_follow()
    _front_offhand_out.clear()
    _front_offhand_seconds = clampf(0.10+0.11*outgoing_gap,0.113,0.19) if outgoing_gap>0.075 else 0.0
    if _front_offhand_seconds > 0.0:
        for label in range(4):
            _front_offhand_out.append((joints[ARM_NAMES[label]] as Node3D).quaternion)


func _roll_about_blade(pose: Basis) -> float:
    var flat := Basis.looking_at(-pose.z, Vector3.UP)
    return atan2(pose.x.dot(flat.y), pose.x.dot(flat.x))


func carry_neutral(world_from_rig: Transform3D) -> void:
    if recovery_stage < 0 or _upper >= 0.0 or weight <= 0.00001 or weight >= 0.99999:
        return
    var start := recovery_sword
    var finish := neutral_sword
    var amount := weight
    var a_yaw := atan2(start.basis.z.x, start.basis.z.z)
    var delta := wrapf(atan2(finish.basis.z.x, finish.basis.z.z)-a_yaw,-PI,PI)
    # Follow the shorter rearward side of the third recovery instead of
    # rotating forward into the feet. The original end key is not changed.
    var yaw := a_yaw + amount*delta
    var outside := sin(PI*amount) if recovery_stage == 2 else 0.0
    var height := clampf(lerpf(start.basis.z.y, finish.basis.z.y, amount)-0.09*outside,-0.98,0.98)
    var flat := sqrt(1.0-height*height)
    var z := Vector3(sin(yaw)*flat,height,cos(yaw)*flat)
    var roll := lerp_angle(_roll_about_blade(start.basis),_roll_about_blade(finish.basis),amount)
    var axis := Basis.looking_at(-z, Vector3.UP)*Basis(Vector3.BACK,roll)
    var origin := start.origin.lerp(finish.origin,amount)
    if recovery_stage == 0:
        # Carry forward and slightly higher through the only passive arc
        # that grazed the right thigh on the padded S04 and D configurations.
        var deep_shell := neutral_key.ends_with("/D") or neutral_key == "S04/S04/S04"
        if deep_shell:
            var arc := sin(PI*amount)
            var withdraw := smoothstep(0.0,0.32,return_progress)*(1.0-smoothstep(0.05,0.41,amount))
            origin.z += 0.48*arc+0.23*withdraw
            origin.y += 0.40*arc+0.13*withdraw
        else:
            origin.z += 0.22*sin(PI*amount)
    elif recovery_stage == 2:
        # First withdraw the grip away from the finishing knee while the
        # original blade angle is still almost unchanged. Then carry it
        # around the outside in reverse, without starting any new attack.
        var withdraw := smoothstep(0.0,0.38,return_progress) \
            * (1.0-smoothstep(0.12,0.47,amount))
        origin.x -= 0.075*withdraw
        origin.z -= 0.50*outside+0.19*withdraw
        origin.y += 0.19*outside
    var wanted := world_from_rig*Transform3D(axis,origin)
    # Some existing equipment starts/ends with a retargeting offset at the
    # left socket. Ease in/out of the recovery-only arm adjustment there;
    # never snap into our grip or rewrite that kit's attack/idle animation.
    var arm_mix := smoothstep(0.0,0.24,weight) if released_offset_grip else 1.0
    if neutral_offset_grip:
        var neutral_begin := 0.88 if recovery_stage==0 and neutral_key=="S04/S04/S04" else 0.70
        arm_mix *= 1.0-smoothstep(neutral_begin,1.0,weight)
    var native_arm: Array[Quaternion] = []
    if arm_mix < 0.99999:
        for key: String in ARM_NAMES:
            native_arm.append((joints[key] as Node3D).quaternion)
    var hand: Node3D = joints.Hand_R
    var shoulder: Node3D = joints.Shoulder_R
    var reach_root := shoulder.get_parent_node_3d()
    _reach("R",reach_root.to_local(wanted.origin-hand.global_basis*sword.position),1.0)
    sword.global_basis = wanted.basis
    fit_grasp(1.0)
    sword.global_basis = wanted.basis
    # Finish the offhand fit with the constrained direction now authoritative.
    fit_grasp(1.0)
    if not native_arm.is_empty():
        for i in ARM_NAMES.size():
            var joint: Node3D = joints[ARM_NAMES[i]]
            joint.quaternion = native_arm[i].slerp(joint.quaternion,arm_mix)


# One passive route for each stage, acting on the rendered weapon only.
# Start on the exact displayed finish. Direction remains shallow when the
# blade crosses the front, and its roll follows one handed basis throughout.
func restore_front_release(world_from_rig: Transform3D) -> void:
    # The exact switch sample is produced inside finish_attack(), before
    # the regular return renderer has had a chance to run.
    if _front_release_arms.size()==ARM_NAMES.size():
        for i in ARM_NAMES.size():
            (joints[ARM_NAMES[i]] as Node3D).transform = _front_release_arms[i]
    sword.global_transform = world_from_rig*front_fit_source


func front_return_pose(world_from_rig: Transform3D, seconds: float) -> void:
    if recovery_stage < 0 or seconds >= RECOVERY_SECONDS[recovery_stage]-0.000001:
        return
    var held: float = RECOVERY_HOLD[recovery_stage]
    if _upper >= 0.0:
        _present_return(seconds-held)
        return
    if not _follow_shift.is_empty():
        _present_follow(world_from_rig,minf(seconds/held,1.0))
        if seconds >= held:
            _follow_shift.clear()
    seconds -= held
    if seconds <= 0.000001:
        restore_front_release(world_from_rig)
        return
    var from := front_fit_source
    var to := neutral_sword
    var phase := clampf(seconds/(RECOVERY_SECONDS[recovery_stage]-held),0.0,1.0)
    # Ease briefly at the boundaries; steady speed across the front arc.
    const RAMP := 0.105
    const SPEED := 1.0/(1.0-RAMP)
    var u := (phase-0.5*RAMP)*SPEED
    if phase < RAMP:
        u = phase*phase*SPEED/(2.0*RAMP)
    elif phase > 1.0-RAMP:
        u = 1.0-(1.0-phase)*(1.0-phase)*SPEED/(2.0*RAMP)
    var a := atan2(from.basis.z.x,from.basis.z.z)
    var b := atan2(to.basis.z.x,to.basis.z.z)
    var change := wrapf(b-a,-PI,PI)
    var arc := sin(PI*u)
    if recovery_stage != 1 and cos(a+change*0.5)>0.0:
        change -= signf(change)*TAU
    var yaw := a+change*u
    if recovery_stage == 1:
        # The cut already ends on the right. Lower the sword around the
        # same side and forward slightly, instead of revolving round the actor.
        yaw += deg_to_rad(32.0)*arc
    var lean := lerpf(from.basis.z.y,to.basis.z.y,u)
    var face := Vector3(sin(yaw),0.0,cos(yaw))
    var side := face.cross(Vector3.UP).normalized()
    var pitch := asin(clampf(lean,-0.9,0.9))
    var amount_z: float = [0.61,0.23,0.36][recovery_stage]
    var amount_y: float = [0.12,0.02,0.08][recovery_stage]
    var grip := from.origin.lerp(to.origin,u)+Vector3(0.0,amount_y,-amount_z)*arc
    # The low F1 hand seat begins closer to its left shin. Lead with the
    # handle before rotating into the front path; leave the attack immutable.
    var early := 0.0
    var escape_pitch := 0.0
    if recovery_stage == 0:
        var wide_d := neutral_key in ["C/C/D","C/WHT/D"]
        var low_hand := neutral_key.get_slice("/",1) == "C"
        if wide_d or low_hand:
            early = smoothstep(0.0,0.048,seconds) * (1.0-smoothstep(0.110,(0.205 if wide_d else 0.225),seconds))
            var rise := 0.18 if wide_d else 0.18
            var forward := 0.10 if wide_d else 0.15
            escape_pitch = 0.22 if wide_d else 0.22
            grip += Vector3(0.0,rise,-forward)*early
    var roll := lerp_angle(_roll_about_blade(from.basis),_roll_about_blade(to.basis),u)
    var target_axis := (Basis(side,pitch+escape_pitch*early)*face).normalized()
    var basis := Basis.looking_at(-target_axis,Vector3.UP)*Basis(Vector3.BACK,roll)
    var goal := world_from_rig*Transform3D(basis,grip)
    if recovery_stage == 1 and neutral_key.begins_with("C/C/"):
        _passive_f1_only(goal)
    else:
        fit_transition(goal)
    # The offhand is still away from the grasp in this released second
    # strike. Ease the right wrist toward the solved carry at that same
    # pickup; otherwise pulling the two arms together can snap that wrist.
    if recovery_stage==1 and _front_offhand_seconds>0.0 and seconds<0.116 \
            and _front_release_arms.size()==ARM_NAMES.size():
        var wrist_mix := smoothstep(0.0,0.116,seconds)
        for i in range(4,8):
            var wrist_joint: Node3D = joints[ARM_NAMES[i]]
            wrist_joint.quaternion = _front_release_arms[i].basis.get_rotation_quaternion().slerp(wrist_joint.quaternion,wrist_mix)
        sword.global_basis = goal.basis
    # Preserve the sword and its right hand. If the exact exit key released
    # the left grip, let that hand travel back to the hilt rather than jump
    # to the solved grasp on the first frame of recovery.
    if seconds < _front_offhand_seconds and _front_offhand_out.size()==4:
        var take_up := smoothstep(0.0,_front_offhand_seconds,seconds)
        for i in range(4):
            var joint: Node3D = joints[ARM_NAMES[i]]
            joint.quaternion = _front_offhand_out[i].slerp(joint.quaternion,take_up)
    _steady_arm(smoothstep(0.0,0.30,u),smoothstep(0.70,1.0,u),smoothstep(0.0,1.0,u))
    # Neutral can intentionally leave an offset in some kits (F1). Arrive
    # at that approved pose without snapping the arm away on the WAIT tick.
    if _front_offhand_idle.size()==4 and (neutral_offset_grip or (recovery_stage==1 and neutral_key.begins_with("C/C/"))):
        var end: float = RECOVERY_SECONDS[recovery_stage]-held
        var depart := smoothstep(end-clampf(0.08+0.18*_front_offhand_idle_gap,0.084,0.158),end,seconds)
        if depart > 0.0:
            for i in range(4):
                var joint: Node3D = joints[ARM_NAMES[i]]
                joint.quaternion = joint.quaternion.slerp(_front_offhand_idle[i],depart)


## 戻りの間の左腕。手が肩の近くを通っても、ひじと腕の向きが裏返らないようにする。
## 手の場所と向きは変えずに、ひじを決まった側へ寄せ、腕の軸まわりの向きは、振り終わりの腕から構えの腕まで少しずつ変える
const ELBOW_FRONT := Vector3(-0.87,0.50,0.0) # tools/flow_motion/remake/author/elbowdir.py で、どの腕でも跳ばない向きを選んだ
func _steady_arm(amount: float, settle: float, mix: float) -> void:
    if _front_release_arms.size() != ARM_NAMES.size() or _idle_arms.size() != 4:
        return
    var shoulder: Node3D = joints.Shoulder_L
    var hand: Node3D = joints.Hand_L
    var u: Transform3D = shoulder.transform * joints.UpperArm_L.transform
    var e: Transform3D = u * joints.Forearm_L.transform
    var h: Transform3D = e * hand.transform
    var n := (h.origin-u.origin).normalized()
    var now := (e.origin-u.origin).slide(n)
    # 振り終わりのひじの側から、決まった側へ。毎コマ近い方へ回すと、途中で回る向きが入れ替わって跳ぶ
    var u0: Transform3D = _front_release_arms[0]*_front_release_arms[1]
    var e0: Transform3D = u0*_front_release_arms[2]
    var h0: Transform3D = e0*_front_release_arms[3]
    var side0 := (e0.origin-u0.origin).slide((h0.origin-u0.origin).normalized()).normalized()
    var u1: Transform3D = _idle_arms[0]*_idle_arms[1]
    var e1: Transform3D = u1*_idle_arms[2]
    var h1: Transform3D = e1*_idle_arms[3]
    var side1 := (e1.origin-u1.origin).slide((h1.origin-u1.origin).normalized()).normalized()
    var want := side0.lerp(ELBOW_FRONT.normalized(),amount).lerp(side1,settle).slide(n)
    if now.length_squared() < 0.000001 or want.length_squared() < 0.000001:
        return
    var elbow := u.origin + Basis(n,now.signed_angle_to(want,n))*(e.origin-u.origin)
    var from := _arm_roll(_front_release_arms)
    var to := _arm_roll(_idle_arms)
    if from.is_empty() or to.is_empty():
        return
    var frames := _arm_frames(u.origin,elbow,h.origin)
    var ub: Basis = frames[0]*Basis((from[0] as Quaternion).slerp(to[0],mix))
    var eb: Basis = frames[1]*Basis((from[1] as Quaternion).slerp(to[1],mix))
    (joints.UpperArm_L as Node3D).quaternion = (shoulder.basis.inverse()*ub).get_rotation_quaternion()
    (joints.Forearm_L as Node3D).quaternion = (ub.inverse()*eb).get_rotation_quaternion()
    hand.quaternion = (eb.inverse()*h.basis).get_rotation_quaternion()


# 上腕と前腕の、ひじの曲がる面から見た基準の向き
func _arm_frames(root: Vector3, elbow: Vector3, wrist: Vector3) -> Array[Basis]:
    var hinge := (elbow-root).cross(wrist-elbow).normalized()
    var frames: Array[Basis] = []
    for way: Vector3 in [(elbow-root).normalized(),(wrist-elbow).normalized()]:
        frames.append(Basis(hinge,way,hinge.cross(way)))
    return frames


func _arm_roll(arm: Array[Transform3D]) -> Array:
    var u := arm[0]*arm[1]
    var e := u*arm[2]
    var h := e*arm[3]
    if (e.origin-u.origin).cross(h.origin-e.origin).length_squared() < 0.0000001:
        return []
    var frames := _arm_frames(u.origin,e.origin,h.origin)
    return [(frames[0].inverse()*u.basis).get_rotation_quaternion(),(frames[1].inverse()*e.basis).get_rotation_quaternion()]


## 3段目を左へ振り抜いた後、すぐ1段目へつなぐ時の持ち替え。
## 体が回る間に、左手が持ったままの剣を顔の前で立て、右手が柄を迎えに行き、そのまま背中側へ担いで1段目を振り出す。
## 腕は、肩から手首までを毎コマ解き直す。関節の向きを混ぜるだけだと、ひじが裏返り、前腕が1コマで一周する。
## 形と、頭・胸とのすき間は tools/flow_motion/remake/shoulder/pickup.py で決めた
const PICKUP_SECONDS := 0.24
const PICKUP_AIM := 0.2167 # この間は、1段目の振り出しの形(この時刻の姿勢)を目標にする。前半の振りかぶりは通らない
const PICKUP_LATE := 0.53 # 3段目の戻りがここまで進んだら、剣はもう両手の前にあるので、今までのつなぎを使う
const PICKUP_BLADE := Vector3(0.25, 0.93, 0.10) # 途中で剣を立てた時の、刃の向き(胸から見て。上へ、少し右)
const PICKUP_BACK := Vector3(0.30, -0.10, 0.95) # その時の、剣のY軸の向き。左手の手のひらが前を向く
const PICKUP_WRIST := Vector3(-0.12, 0.34, -0.32) # その時の、左の手首の場所(胸から見た m)
const PICKUP_BOW := Vector3(0.05, 0.02, -0.17) # 右手は胸の前をふくらんで通る。まっすぐ運ぶと、ひじが畳まれる
const PICKUP_ELBOW := {"L": Vector3(-0.75, -0.25, -0.6), "R": Vector3(0.75, -0.25, -0.6)} # 腕を前へ上げている間、ひじが張り出す向き
var _pick := {}
var jet_frame := -1.0 # 噴射の時計。姿勢を先の行から読む間も、噴射は本当の時刻で出す(-1は姿勢と同じ)
var _pick_shown := false # このコマの腕と剣は、持ち替えで置いた。後の処理で握り直さない

func _arm_in_chest(side: String) -> Array[Transform3D]:
    var out: Array[Transform3D] = [joints["Shoulder_"+side].transform]
    for part: String in ["UpperArm_", "Forearm_", "Hand_"]:
        out.append(joints[part+side].transform)
    return out

func _wrist(arm: Array[Transform3D]) -> Transform3D:
    return arm[0]*arm[1]*arm[2]*arm[3]

## つなぎの始まり。見えている腕と剣を覚える
func begin_pickup() -> void:
    var chest: Transform3D = joints.Shoulder_R.get_parent_node_3d().global_transform
    _pick = {"L": _arm_in_chest("L"), "R": _arm_in_chest("R"),
        "sword": chest.affine_inverse()*sword.global_transform}

## 目標(1段目の姿勢)の腕と剣を、体を混ぜる前に覚える
func aim_pickup() -> void:
    var chest: Transform3D = joints.Shoulder_R.get_parent_node_3d().global_transform
    _pick["L1"] = _arm_in_chest("L")
    _pick["R1"] = _arm_in_chest("R")
    _pick["sword1"] = chest.affine_inverse()*sword.global_transform

## 2つの向きの間。w は0より前や1より先へも伸ばせる
static func _turn_between(a: Quaternion, b: Quaternion, w: float) -> Quaternion:
    var q := (a.inverse()*b).normalized()
    if q.w < 0.0:
        q = -q
    return a if absf(q.w) > 0.999999 else a*Quaternion(q.get_axis(),q.get_angle()*w)

## 始め、途中、終わりの3つを、止まらずに通る割合。x は前半の線の上、y は後半の線の上、z は後半へ移った割合
static func _pickup_shares(u: float) -> Vector3:
    var w := clampf((u-0.22)/0.56,0.0,1.0)
    return Vector3(u*2.0,u*2.0-1.0,w*w*w*(w*(6.0*w-15.0)+10.0))

## 体を混ぜた後に、剣と両腕を置く。u は0から1
func present_pickup(u: float) -> void:
    var chest: Transform3D = joints.Shoulder_R.get_parent_node_3d().global_transform
    var from: Transform3D = _pick.sword
    var to: Transform3D = _pick.sword1
    var way := _pickup_shares(u)
    var blade := PICKUP_BLADE.normalized()
    var back := PICKUP_BACK.slide(blade).normalized()
    var q0 := from.basis.get_rotation_quaternion()
    var q1 := Basis(back.cross(blade),back,blade).get_rotation_quaternion()
    var q2 := to.basis.get_rotation_quaternion()
    var turn := _turn_between(_turn_between(q0,q1,way.x),_turn_between(q1,q2,way.y),way.z)
    # 左手はずっと柄を持ち、握る所だけ少しずつ柄頭の側へ滑る。左の手首の道から、剣の場所を決める
    var hold := (from.affine_inverse()*_wrist(_pick.L)).interpolate_with(to.affine_inverse()*_wrist(_pick.L1),smoothstep(0.15,0.95,u))
    var a := _wrist(_pick.L).origin
    var b := _wrist(_pick.L1).origin
    var wrist := a.lerp(PICKUP_WRIST,way.x).lerp(PICKUP_WRIST.lerp(b,way.y),way.z)
    # 腕の短い機体では、届く所まで寄せる
    var root: Vector3 = (joints.Shoulder_L.transform*(_pick.L[1] as Transform3D)).origin
    wrist = root+(wrist-root).limit_length(joints.Forearm_L.position.length()+joints.Hand_L.position.length()-0.002)
    var goal := Transform3D(Basis(turn),wrist-Basis(turn)*hold.origin)
    # 右手は、体が回る間に柄へ寄っていく
    var near := smoothstep(0.0,0.72,u)
    var right := goal*(to.affine_inverse()*_wrist(_pick.R1))
    right.origin = _wrist(_pick.R).origin.lerp(right.origin,near)+PICKUP_BOW*sin(PI*near)
    _pose_arm("L",goal*hold,u,1.0)
    _pose_arm("R",right,u,near)
    sword.global_transform = Transform3D(chest.basis.orthonormalized()*goal.basis,chest*goal.origin)
    _pick_shown = true

func _elbow_side(arm: Array[Transform3D]) -> Vector3:
    var a := arm[0]*arm[1]
    var b := a*arm[2]
    var c := b*arm[3]
    return (b.origin-a.origin).slide((c.origin-a.origin).normalized()).normalized()

## held は、手が柄を握っている割合。握る前の手は、前腕に対する向きを保つ
func _pose_arm(side: String, wrist: Transform3D, u: float, held: float) -> void:
    var shoulder: Node3D = joints["Shoulder_"+side]
    var arm: Node3D = joints["UpperArm_"+side]
    var fore: Node3D = joints["Forearm_"+side]
    var hand: Node3D = joints["Hand_"+side]
    var old: Array[Transform3D] = _pick[side]
    var new: Array[Transform3D] = _pick[side+"1"]
    var root := (shoulder.transform*arm.transform).origin
    var l1 := fore.position.length()
    var l2 := hand.position.length()
    var axis := wrist.origin-root
    var d := clampf(axis.length(),absf(l1-l2)+0.001,l1+l2-0.0005)
    var n := axis.normalized()
    var pole := _elbow_side(old).lerp((PICKUP_ELBOW[side] as Vector3).normalized(),smoothstep(0.0,0.35,u)).lerp(_elbow_side(new),smoothstep(0.6,1.0,u)).slide(n)
    if pole.length_squared() < 0.0001:
        pole = _elbow_side(new).slide(n)
    var x := (d*d+l1*l1-l2*l2)/(2.0*d)
    var elbow := root+n*x+pole.normalized()*sqrt(maxf(0.0,l1*l1-x*x))
    var a := _arm_roll(old)
    var b := _arm_roll(new)
    if a.is_empty() or b.is_empty():
        return
    var frames := _arm_frames(root,elbow,root+n*d)
    var ub: Basis = frames[0]*Basis((a[0] as Quaternion).slerp(b[0],u))
    var eb: Basis = frames[1]*Basis((a[1] as Quaternion).slerp(b[1],u))
    arm.quaternion = (shoulder.basis.orthonormalized().inverse()*ub).get_rotation_quaternion()
    fore.quaternion = (ub.inverse()*eb).get_rotation_quaternion()
    var grasp := (eb.inverse()*wrist.basis.orthonormalized()).get_rotation_quaternion()
    # 目標の向きは動き続ける。前のコマの続きの側を回り、途中で反対側へ入れ替えない
    var free := old[3].basis.get_rotation_quaternion()
    if grasp.dot(_pick.get("grasp"+side,free)) < 0.0:
        grasp = -grasp
    _pick["grasp"+side] = grasp
    hand.quaternion = free.slerpni(grasp,held).normalized() if held < 0.9999 else grasp


# Recover the rendered blade in parent space, not its raw thrust/roll keys.
# The hand stays its parent. Fitting only intervenes before the authored hit.
func fit_transition(goal: Transform3D) -> void:
    var shoulder: Node3D = joints.Shoulder_R
    var hand: Node3D = joints.Hand_R
    var attach := shoulder.get_parent_node_3d()
    _reach("R",attach.to_local(goal.origin-hand.global_basis*sword.position),1.0)
    sword.global_basis = goal.basis
    fit_grasp(1.0)
    sword.global_basis = goal.basis
    fit_grasp(1.0)


func sample(f: float) -> void:
    _pick_shown = false
    jet_frame = -1.0
    return_progress = -1.0
    landing_mix = -1.0
    _upper = -1.0
    frame = clampf(f, 0.0, float(Data.END[2]))
    a = floori(frame) * Data.STRIDE
    b = mini(a + Data.STRIDE, keys.size() - Data.STRIDE)
    weight = frame - floorf(frame)

func sample_stage(stage: int, seconds: float) -> void:
    sample(Timing.frame_for_time(stage,seconds,playback_fps))


func _quat(k: int) -> Quaternion:
    return Quaternion(keys.decode_s16(k), keys.decode_s16(k+2),
        keys.decode_s16(k+4), keys.decode_s16(k+6)).normalized()

func _next_row(row: int) -> int:
    return mini(row+1,Data.OFFHAND.size()-1)


func rotation(col: int) -> Quaternion:
    if _upper >= 0.0 and not _legs.has(col):
        var row := floori(_upper)
        return _quat(row*Data.STRIDE+col).slerp(_quat(_next_row(row)*Data.STRIDE+col),_upper-float(row))
    var mix := landing_mix if landing_mix >= 0.0 and _legs.has(col) else weight
    return _quat(a+col).slerp(_quat(b+col),mix)

func _delta(k: int) -> Vector3:
    return Vector3(keys.decode_s16(k),keys.decode_s16(k+2),keys.decode_s16(k+4))/32767.0

# The approved editor moves the grip along the shaft and rolls the wrists.
# The actual hand-local sword translation and both grasp points are baked,
# rather than reconstructing the old fixed grip for every pose.
func _grasp_sample(offset: int) -> Vector3:
    var first_row := floori(float(a) / Data.STRIDE)
    var second_row := floori(float(b) / Data.STRIDE)
    var mix := weight
    if _upper >= 0.0:
        first_row = floori(_upper)
        second_row = _next_row(first_row)
        mix = _upper-float(first_row)
    var ga := first_row * Data.GRASP_STRIDE + offset
    var gb := second_row * Data.GRASP_STRIDE + offset
    var first := Vector3(grasp_keys.decode_s16(ga), grasp_keys.decode_s16(ga+2), grasp_keys.decode_s16(ga+4)) / Data.GRASP_ONE
    var second := Vector3(grasp_keys.decode_s16(gb), grasp_keys.decode_s16(gb+2), grasp_keys.decode_s16(gb+4)) / Data.GRASP_ONE
    return first.lerp(second, mix)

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
    var at: Vector3
    if _upper >= 0.0:
        var row := floori(_upper)
        at = _delta(row*Data.STRIDE + offset).lerp(_delta(_next_row(row)*Data.STRIDE + offset), _upper-float(row))
    else:
        at = _delta(a + offset).lerp(_delta(b + offset), weight)
    return at + Vector3.UP * maxf(0.0, -at.z) * SHOULDER_RISE if bone == joints.get("Shoulder_R") else at

const ScrapFit = preload("res://scripts/sera_scrap_fit.gd")
const BodyShape = preload("res://scripts/sera_body_shape.gd")

func mount(arms: String) -> void:
    match arms:
        "S04": grip = Vector3(0.139, -0.002, -0.009)
        "NEON": grip = Vector3(0.108, -0.045, 0.0)
        "S01": grip = Vector3(0.112, -0.068, 0.0)
        "S13": grip = Vector3(0.1155, -0.0480, -0.030)
        "FIN": grip = Vector3(0.088, -0.047, 0.0)
        "R07": grip = Vector3(0.1460, -0.0660, 0.0)
        "ORG": grip = Vector3(0.112, -0.040, 0.0)
        "PAK": grip = Vector3(0.121, -0.054, 0.0)
        "AST": grip = Vector3(0.080850, -0.049000, 0.0)
        "SUI": grip = Vector3(0.098, -0.037, 0.0)
        "MAR": grip = Vector3(0.098, -0.037, 0.0)
        "TWN": grip = Vector3(0.098, -0.037, 0.0)
        "HWK": grip = Vector3(0.0882, -0.0381, -0.0528)
        "DOM": grip = Vector3(0.1147, -0.0376, -0.0392)
        "GRN": grip = Vector3(0.1147, -0.0376, -0.0392)
        "RIN": grip = Vector3(0.1386, 0.0012, 0.0063)
        "VAL": grip = Vector3(0.0904, -0.0711, -0.0352)
        "OBS": grip = Vector3(0.097, -0.0469, -0.0382)
        "SND": grip = Vector3(0.0989, -0.0407, -0.0408)
        "SWF": grip = Vector3(0.0975, -0.0558, -0.0454)
        "RNG": grip = Vector3(0.094311, -0.035073, 0.0)
        "MNO": grip = Vector3(0.090211, -0.036885, 0.0)
        "SPK": grip = Vector3(0.102512, -0.035073, 0.0)
        "TAL": grip = Vector3(0.087916, -0.035073, 0.0)
        "BLD": grip = Vector3(0.098412, -0.033262, 0.0)
        "WHL": grip = Vector3(0.08201, -0.035979, 0.0)
        "IVR": grip = Vector3(0.098, -0.037, 0.0)
        "DME": grip = Vector3(0.1387, -0.016, -0.0538)
        "SOH": grip = Vector3(0.1387, -0.0176, -0.0547)
        "RBA": grip = Vector3(0.098, -0.037, 0.0)
        "RBC": grip = Vector3(0.098, -0.037, 0.0)
        "RBG": grip = Vector3(0.098, -0.037, 0.0)
        "RBH": grip = Vector3(0.098, -0.037, 0.0)
        "LPS": grip = Vector3(0.128, -0.055, 0.0)
        "LNX": grip = Vector3(0.1052, -0.0526, 0.0)
        "SHR": grip = Vector3(0.10212, -0.05966, 0.02311)
        "FLR": grip = Vector3(0.064, -0.0625, 0.0)
        "RAI": grip = Vector3(0.098, -0.037, 0.0)
        "TAR": grip = Vector3(0.098, -0.037, 0.0)
        "FUJ": grip = Vector3(0.098, -0.037, 0.0)
        "HKG": grip = Vector3(0.112, -0.056, 0.0)
        "GAI", "KAM", "BEN", "BAN", "MAK": grip = ScrapFit.GRIP[arms]
        "KRG", "CRW": grip = Vector3(0.0392, -0.0494, 0.0)
        "TIN": grip = Vector3(0.08706790, -0.05597222, 0.00000000)
        "C": grip = Vector3(0.125, -0.041, -0.015)
        "A", "B": grip = Vector3(0.12969, 0.0, -0.065)
        _: grip = RIGHT
    grip *= BodyShape.hand(arms)
    left_grip = Vector3(-0.13,0,0) if arms in ["A","B"] else ScrapFit.LEFT_GRIP.get(arms, Vector3(-grip.x,grip.y,grip.z))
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
    if return_progress >= 0.0:
        return float(Data.HEIGHT_MM[roundi(frame)]) * 0.001 \
            * (1.0 - smoothstep(0.0,1.0,return_progress))
    if landing_mix >= 0.0:
        return float(Data.HEIGHT_MM[roundi(frame)]) * 0.001 * (1.0 - landing_mix)
    var i := floori(frame)
    return lerpf(Data.HEIGHT_MM[i],Data.HEIGHT_MM[mini(i+1,Data.END[2])],weight)*0.001

# 振る高さの直し。大剣は作った動きのまま振る
func aim_goal(_rig: Node3D, _hand: Transform3D) -> float:
    return NAN

# 空中の体の高さ。大剣は足の裏から決めた高さのまま使う
func ease_height(_last: float, target: float, _ground: float, _delta: float) -> float:
    return target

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

func _swing_from_shoulder() -> bool:
    return frame > 0.0 and return_progress < 0.0

# 横なぎは右手で流すので、当たりの後は左手を剣へ寄せない。戻りでは表の先頭(構え)へ向けて握り直す
func offhand_grasp_weight() -> float:
    if _upper >= 0.0:
        return Data.OFFHAND[floori(_upper)]
    return lerpf(Data.OFFHAND[floori(float(a)/Data.STRIDE)],Data.OFFHAND[floori(float(b)/Data.STRIDE)],weight)

func offhand_grasp_weight_for_clip(clip_name: String) -> float:
    # Equipment refresh may precede pose sampling after a clip change.
    # Don't inherit an interrupted swing's cached frame in WAIT/NEXUS.
    return offhand_grasp_weight() if clip_name in CLIPS or clip_name in RETURNS else 1.0

## 大剣は、振りを制御する右腕の伸びを変えない。右肩から手までの長さを保ったまま腕を内へ回し、左手が届く一番近い所へ右手を置く。
## near は、右手がそこから limit 以内にあれば左手が柄に届く点
func _swing_in(from: Vector3, near: Vector3, limit: float) -> Vector3:
    var center: Vector3 = (joints.Shoulder_R.transform * joints.UpperArm_R.transform).origin
    var arm := from.distance_to(center)
    var line := near - center
    var gap := line.length()
    var way := line / maxf(gap, 0.0001)
    # 2つの球(右腕の長さ・左手の届く範囲)が交わる円の、今の右手に一番近い点
    var along := (gap * gap + arm * arm - limit * limit) / maxf(2.0 * gap, 0.0001)
    if along >= arm: # 腕を回すだけでは届かない。足りない分だけ寄せる
        return near + (from - near).limit_length(limit)
    var side := (from - center).slide(way)
    if along <= -arm or side.length_squared() < 0.000001:
        return near + (from - near).limit_length(limit)
    return center + way * along + side.normalized() * sqrt(arm * arm - along * along)

## 右手が柄を離している強さ(0は握っている、1は左手だけで持っている)
func right_released() -> float:
    return smoothstep(RELEASED.x,RELEASED.y,_grasp_sample(0).distance_to(RIGHT))

func fit_grasp(amount: float) -> void:
    if amount <= 0.0 or _pick_shown:
        return
    var release := offhand_grasp_weight()
    if release <= 0.0:
        return
    var r: Transform3D = joints.Shoulder_R.transform*joints.UpperArm_R.transform*joints.Forearm_R.transform*joints.Hand_R.transform
    var l: Transform3D = joints.Shoulder_L.transform*joints.UpperArm_L.transform*joints.Forearm_L.transform*joints.Hand_L.transform
    var fitted_left_grasp := _grasp_sample(6) + (left_grip - LEFT)
    var target := (r*sword.transform)*_grasp_sample(12) - l.basis*fitted_left_grasp
    # 右手が柄を離している間は、左手が剣を支えている。腕の長さが違う機体でも左腕は表の形のままにして、剣のほうを左手へ合わせる
    # (右手から測った場所へ左手を寄せると、ひじが裏返る)
    var free := right_released()*amount*release
    if free > 0.0:
        var shift := (l.origin-target)*free
        sword.position += r.basis.orthonormalized().inverse()*shift
        target += shift
    # Different shoulder widths may require sharing the adjustment.
    var lu: Transform3D = joints.Shoulder_L.transform*joints.UpperArm_L.transform
    var limit: float = joints.Forearm_L.position.length()+joints.Hand_L.position.length()
    var correction := (target-lu.origin).limit_length(limit)- (target-lu.origin)
    if correction.length_squared() > 0.000001:
        var wanted := r.origin+correction
        if _swing_from_shoulder(): # 振る間は、右ひじを曲げずに腕ごと内へ回す
            wanted = _swing_in(r.origin,r.origin+lu.origin-target,limit)
        _reach("R",wanted,amount*release)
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
    var offset := (jet_frame if jet_frame >= 0.0 else frame) - float(HIT[stage])
    var strength := smoothstep(-8.0, -3.0, offset) * (1.0 - smoothstep(-1.0, 4.0, offset))
    if strength <= 0.0:
        stop_jets()
        return
    show_jets(strength, 1.22 if stage == 2 else 1.0)

func show_jets(strength: float, length: float) -> void:
    if strength <= 0.0:
        stop_jets()
        return
    if not is_instance_valid(_jets):
        _install_jets()
    _jets.show()
    var extension := length * (0.18 + 0.82 * strength)
    for nozzle: Node3D in _jets.get_children():
        nozzle.scale.z = extension
    for flame in _flames:
        flame.set_shader_parameter("strength", strength)


func _passive_f1_only(goal: Transform3D) -> void:
    var shoulder: Node3D = joints.Shoulder_R
    var hand: Node3D = joints.Hand_R
    _reach("R",shoulder.get_parent_node_3d().to_local(goal.origin-hand.global_basis*sword.position),1.0)
    sword.global_basis = goal.basis
    sword.global_basis = goal.basis
