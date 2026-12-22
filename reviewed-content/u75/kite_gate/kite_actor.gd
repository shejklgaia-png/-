extends Node3D
## Exactly one manual mixer for the 12 approved Argent performances.
## +Z is authored forward. The host owns horizontal world motion via root_at().
const MODEL := "res://kite_gate/KITE_Argent.glb"
const BANK := "res://kite_gate/kite_motion_bank.res"
var model: Node3D
var joints := {}
var markers: Array[Node3D] = []
var _parts: Array[Node3D] = []
var _low_arms: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _assembly_binds: Dictionary = {}
var _neutral_guard: Array[Transform3D] = []
var _source_pose: Array[Transform3D] = []
var _player: AnimationPlayer
var _bank: AnimationLibrary
var _infos: Dictionary
var _current := -1
var _frame := -1.0
var _linked_last := false
var _authored_floor := 0.0
var _hover_y := 0.0
var _level_head: Array[Node3D] = []
# Cache the actual articulated GLB pivots; this is pose work, not mesh edits.
var _body: Dictionary = {}
var _air_joints: Dictionary = {}
var _feet: Array[MeshInstance3D] = []
var _sole_points: Dictionary = {}
var _last_floor_adjust := 0.0

func load_model(anchor_height: float) -> bool:
    if model != null:
        return false
    _bank = load(BANK) as AnimationLibrary
    if _bank == null or not _bank.has_meta("clips"):
        push_error("KITE motion bank is missing")
        return false
    _infos = _bank.get_meta("clips")
    var count := _infos.size()
    if count < 12 or count > 14 or count != _bank.get_animation_list().size():
        push_error("KITE motion bank and movement metadata disagree")
        return false
    for candidate_id in range(1,count+1):
        if not _infos.has(candidate_id) or not _bank.has_animation(StringName("%02d" % candidate_id)):
            push_error("KITE motion bank is missing expected clip #" + str(candidate_id))
            return false
    # PCK updates supply the raw canonical GLB. Suppress its previous seven
    # imported animations up front instead of leaving another mixer ticking.
    if FileAccess.file_exists(MODEL):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        state.create_animations = false
        var bytes := FileAccess.get_file_as_bytes(MODEL)
        if parser.append_from_buffer(bytes, MODEL.get_base_dir(), state) == OK:
            model = parser.generate_scene(state) as Node3D
    if model == null and ResourceLoader.exists(MODEL, "PackedScene"):
        var scene := ResourceLoader.load(MODEL, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null:
        push_error("KITE canonical Argent asset is missing")
        return false
    name="KiteAttitude"
    add_child(model)
    for old in model.find_children("*","AnimationPlayer",true,false):
        old.free()
    _authored_floor = -anchor_height
    model.position.y = _authored_floor
    model.scale=Vector3.ONE*float(_bank.get_meta("unit_m"))
    var named:={}
    for n in model.find_children("*","MeshInstance3D",true,false):
        named[String(n.name)]=n
    for source in _bank.get_meta("parts"):
        var key:=String(source).replace(".","_")
        var part:=named.get(key) as Node3D
        if part==null:
            push_error("KITE native rig does not contain "+key)
            return false
        _parts.append(part)
        _neutral_guard.append(part.transform)
    joints={"GrabR":named.Claw1_R,"Chest":named.Pectoral,"Pelvis":named.Pelvis,"Wing_L":named.Wing_L,"Wing_R":named.Wing_R}
    _level_head.assign([named.Helm,named.Wing_L,named.Wing_R,named.Keel,named.Mantle_L,named.Mantle_R])
    _low_arms.assign([named.Humerus_L,named.Humerus_R,named.Ulna_L,named.Ulna_R,named.Carpus_L,named.Carpus_R])
    _shoulders.assign([named.Humerus_L,named.Humerus_R])
    for part in _level_head+_low_arms:
        _assembly_binds[part]=part.transform
    _assembly_binds[named.Pectoral]=named.Pectoral.transform
    for key in ["Spine","Pelvis","Humerus_L","Humerus_R","Ulna_L","Ulna_R",
            "Femur_L","Femur_R","Shank_L","Shank_R","Talon_L","Talon_R","Carpus_L","Carpus_R","Skirt_L","Skirt_R"]:
        _body[key]=named[key]
    _feet.assign([named.Talon_L,named.Talon_R,named.Heel_L,named.Heel_R])
    # Actual extremities instead of GLB-pivot guesses; markers cost no geometry.
    for row: Array in _bank.get_meta("camera_markers"):
        var anchor:=Marker3D.new()
        (named[row[0]] as Node3D).add_child(anchor)
        var p:Array=row[1]
        anchor.position=Vector3(p[0],p[1],p[2]);markers.append(anchor)
    _player=AnimationPlayer.new()
    _player.name="ApprovedMotion"
    _player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    model.add_child(_player)
    _player.root_node=NodePath("..")
    if _player.add_animation_library(&"",_bank)!=OK:
        return false
    # Manual evaluation even while blending; no autonomous _process/_physics_process.
    return true

func clip_count() -> int:
    return _infos.size()

func clip_info(id: int) -> Dictionary:
    return _infos.get(id, {})

func root_at(id: int,framef: float) -> Vector3:
    if not _infos.has(id):
        return Vector3.ZERO
    var roots:PackedVector2Array=_infos[id].roots
    var f:=clampf(framef,0,roots.size()-1)
    var k:=floori(f)
    var v:=roots[k].lerp(roots[mini(k+1,roots.size()-1)],f-k)
    return Vector3(v.x,0,v.y)

func apply_frame(id:int,framef:float) -> void:
    if _player==null or not _infos.has(id):
        return
    var f:=clampf(framef,0,int(_infos[id].frames)-1)
    if _current==id and is_equal_approx(f,_frame) and not _linked_last:
        return
    if _current!=id:
        _player.play(StringName("%02d" % id),0.0)
        _current=id
    # update_only suppresses non-pose tracks; retail bank contains none anyway.
    _player.seek(f/60.0,true,true)
    _frame=f
    _linked_last=false

func capture_link() -> void:
    clear_hover_joints()
    _source_pose.resize(_parts.size())
    for i in _parts.size():
        _source_pose[i]=_parts[i].transform

func apply_frame_linked(id:int,framef:float,alpha:float) -> void:
    apply_frame(id,framef)
    if _source_pose.is_empty() or alpha>=1.0:
        _source_pose.clear()
        return
    var a:=clampf(alpha,0,1)
    for i in _parts.size():
        _parts[i].transform=_source_pose[i].interpolate_with(_parts[i].transform,a)
    _linked_last=true

# Remove last frame's additive pose before evaluating the one approved mixer.
# Restore local transforms, including GLB per-part scale, exactly on commit.
func clear_hover_joints() -> void:
    for part: Node3D in _air_joints:
        part.transform = _air_joints[part]
    _air_joints.clear()

func _hinge(part: Node3D, degrees: Vector3) -> void:
    var raw := part.transform
    if not _air_joints.has(part): _air_joints[part]=raw
    # Rotate in the joint's authored axes, outside its original scale.
    var r:=raw.basis.orthonormalized()
    var rigid:=Basis.from_euler(degrees*(PI/180.0))
    part.transform=Transform3D(r*rigid*r.transposed()*raw.basis,raw.origin)

func apply_hover(lift: float, lean: Vector2, flight: float, drift: Vector2, gaze: float,
        shape:Vector4, tail:Vector2, low_tuck:float, stance:float, forward_keel:float) -> void:
    model.position = Vector3(0.0,_authored_floor+lift,0.0)
    model.rotation = Vector3.ZERO
    _last_floor_adjust = 0.0
    if shape.x <= .00001:
        return
    # Restore the actual bilateral GLB rest pose over the authored pose
    # underneath. Frame 0 of 12 has a staggered hip, opposing arm and a
    # torso yaw, so making only the arms symmetric cannot face SERA.
    if stance>0.0:
        for k in _parts.size():
            var part:=_parts[k]
            _air_joints[part]=part.transform
            part.transform=(_neutral_guard[k] if stance>=.99999 else
                part.transform.interpolate_with(_neutral_guard[k],stance))
    # Frame 0 of #12 deliberately twists its chest -37 degrees before a
    # move. Do not leak that commitment into a frontal stare/strafe. Restore
    # the authentic rigid head assembly before adding the slight directed
    # response. Root XZ, the independent yaw/orbit and the attack bank stay owned.
    if forward_keel>0.0:
        var chest:Node3D=joints.Chest
        var basis_rest:Transform3D=_assembly_binds[chest]
        if not _air_joints.has(chest):_air_joints[chest]=chest.transform
        var to:=Transform3D(basis_rest.basis,chest.position)
        chest.transform=to if forward_keel>=.99999 else chest.transform.interpolate_with(to,forward_keel)
        for part: Node3D in _level_head+_low_arms:
            if not _air_joints.has(part):_air_joints[part]=part.transform
            var t:Transform3D=_assembly_binds[part]
            part.transform=t if forward_keel>=.99999 else part.transform.interpolate_with(t,forward_keel)
    # The large triangle is Keel + shoulder Mantles; the two tall Wing
    # meshes are separate. Keep all six rigidly locked around the real
    # pectoral/neck pivot, or the triangle shears visibly when strafing.
    var yaw := model.global_basis.orthonormalized()
    var wave := Basis.from_euler(Vector3(lean.x*.078,gaze,lean.y*.108))
    var level := yaw*wave*yaw.transposed()
    var upper_rest: Array[Transform3D] = []
    var collar := (joints.Chest as Node3D).global_position
    for part in _level_head:
        if not _air_joints.has(part): _air_joints[part] = part.transform
        var raw := part.global_transform
        upper_rest.append(Transform3D(level*raw.basis,level*(raw.origin-collar)))
    # Five blocked silhouettes: buoyant folded hover -> compact gather ->
    # crescent launch -> long trailing glide -> wide braking check. Bilateral
    # hand keys use the anatomical L (+X) and R (-X), not camera handedness.
    # Idle: one toe hangs lower, the other turns up under the rear quarter.
    # The torso/hips counterrotate, shoulder and bent knee enclose a clear gap.
    var w:=shape.x
    var gather:=shape.y
    var check:=shape.z
    var breathe:=shape.w*(1.-flight)
    var side:=drift.x
    var fore:=drift.y
    var wake:=tail.x
    var bend:=tail.y
    var guard:=clampf(stance/maxf(.0001,w),0.,1.)
    _hinge(_body.Spine,Vector3(-4.0*w+2.0*breathe-5.*gather+7.*check, 6.*side, -4.*side).lerp(Vector3(-1.5*w,0,0),guard))
    _hinge(_body.Pelvis,Vector3(4.*w+5.*gather-7.*check, -13.*side, 7.*side-5.*wake).lerp(Vector3(1.5*w,0,0),guard))
    for i in 2:
        var sign_side:=1. if i==0 else -1.
        var suffix:="_L" if i==0 else "_R"
        var leader:=side*sign_side
        var residue:=wake*sign_side
        # Asymmetry disappears into the authored clip, never changes link length.
        # A strong inside fold + a long low outside blade form the lateral S-line.
        var hip_x := -15.*w-6.*sign_side*w-9.*flight-13.*fore-24.*leader-14.*gather-10.*check
        var knee_x := 29.*w+8.*sign_side*w+22.*flight+10.*fore+23.*residue+18.*gather+11.*check-3.5*breathe
        # Upper body carries the extra angle. Let the hips take up some of
        # the bank so the outside toe trails rather than flicking sideways.
        # Only during the low suspension after loss of both wings:
        # shorten the articulated chain, never stretch the rigid leg, or
        # add a vertical offset to the hit volumes. All additions fade to 0.
        if low_tuck>0.0:
            hip_x -= 16.*low_tuck
            knee_x += 42.*low_tuck
        var hip_z := sign_side*(2.*w+6.*gather+8.*check)-4.8*wake
        _hinge(_body["Femur"+suffix],Vector3(hip_x+2.*breathe, sign_side*(2.*w+5.*check)+7.*side, hip_z).lerp(Vector3(-6.*w+.7*breathe-16.*low_tuck,0,sign_side*1.5*w),guard))
        _hinge(_body["Shank"+suffix],Vector3(lerpf(knee_x,11.*w-1.2*breathe+42.*low_tuck,guard),0,0))
        _hinge(_body["Talon"+suffix],Vector3(lerpf(-10.*w+9.*flight+6.*bend+8.*residue-11.*check,-4.*w,guard),0,0))
        _hinge(_body["Skirt"+suffix],Vector3(-3.*gather,0,sign_side*(3.*w+3.*flight+4.*gather)))
        # Arms brace near the side shell, rather than both swinging or hanging
        # vertical. The elbow closes before the distal wrist/toe finishes.
        _hinge(_body["Humerus"+suffix],Vector3(15.*w+16.*flight+7.*fore-8.*leader-10.*check,
                sign_side*(-4.*w+3.*flight),sign_side*(2.*w+4.*gather+7.*check)-5.*side).lerp(Vector3(7.*w,-2.*sign_side*w,2.*sign_side*w),guard))
        _hinge(_body["Ulna"+suffix],Vector3(lerpf(-37.*w-10.*flight-8.*gather-5.*leader+4.*check,-18.*w,guard),0,0))
        _hinge(_body["Carpus"+suffix],Vector3(4.*w+5.*flight-6.*check,0,0))
    # The shoulder bearing is on the underside of each rigid mantle. Keep
    # that socket on its plate as the body banks, rather than sweeping the
    # arm root through a wing that has remained level. Arms can still brace
    # and trail at their original elbow/wrist hinges.
    var shoulder_rest: Array[Transform3D]=[]
    var shoulder_level := yaw*Basis.from_euler(Vector3(lean.x*.23,gaze,lean.y*.23))*yaw.transposed()
    for part in _shoulders:
        var r:=part.global_transform
        shoulder_rest.append(Transform3D(shoulder_level*r.basis,level*(r.origin-collar)))
    # Pitch about the hips, not the floor, so the chassis does not visibly
    # warp forward each time it accelerates.
    var pose := Basis.from_euler(Vector3(lean.x,0.0,lean.y))
    var pivot := model.to_local((joints.Pelvis as Node3D).global_position)*model.scale
    model.rotation = Vector3(lean.x,0.0,lean.y)
    model.position += pivot-pose*pivot
    var moved_collar := (joints.Chest as Node3D).global_position
    for i in _level_head.size():
        var part := _level_head[i]
        var raw := upper_rest[i]
        part.global_transform = Transform3D(raw.basis,raw.origin+moved_collar)

    var keel:=_level_head[3].global_basis.orthonormalized()
    var chest:Node3D=joints.Chest
    var relative:=keel.transposed()*chest.global_basis.orthonormalized()
    var load_side:=atan2(-relative.y.x,relative.y.y)
    for i in _shoulders.size():
        var part:=_shoulders[i]
        var r:=shoulder_rest[i]
        var carry:=Transform3D(r.basis,r.origin+moved_collar)
        part.global_transform=carry if forward_keel>=.99999 else part.global_transform.interpolate_with(carry,forward_keel)
        var side_sign:=1.0 if i==0 else -1.0
        var brace:=smoothstep(.018,.398,side_sign*load_side)*forward_keel
        if brace>0.0:
            # Keep the wrist below the shoulder. Fold toward the clear front
            # quarter, not upward into the wing or backward through the hip.
            # The shoulder bearing stays between its body and mantle mounts.
            var socket:Transform3D=_assembly_binds[part]
            var g:=part.global_transform
            var angle:=keel*Basis(Vector3.BACK,deg_to_rad(12.)*side_sign*brace)*Basis(Vector3.RIGHT,deg_to_rad(-54.)*brace)*keel.transposed()
            part.global_transform=Transform3D(angle*g.basis,g.origin.lerp(chest.to_global(socket.origin),.5*brace))
    # A bent solid foot sweeps a curve while blending to the original
    # grounded pose. Only the low, BOTH-wings-lost suspension can reach it.
    # No new solver in flight or attacks: use the visible foot geometry just
    # for this landing link and move presentation by the actual shortfall.
    if low_tuck>0.0 and low_tuck<.52999:
        _finish_low_contact()

func _finish_low_contact() -> void:
    var floor_y:=global_position.y+_authored_floor
    var lowest:=floor_y
    for foot in _feet:
        var xf:=foot.global_transform
        # AABB is only an early rejection; do not lift on its empty corners.
        if (xf*foot.get_aabb()).position.y>=lowest: continue
        if not _sole_points.has(foot):
            var unique:={}
            for i in foot.mesh.get_surface_count():
                var arrays:=foot.mesh.surface_get_arrays(i)
                var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
                for v in vertices:unique[v]=true
            _sole_points[foot]=PackedVector3Array(unique.keys())
        var up:=xf.basis.transposed()*Vector3.UP
        var vertices:PackedVector3Array=_sole_points[foot]
        for v in vertices:
            lowest=minf(lowest,xf.origin.y+up.dot(v))
    _last_floor_adjust=maxf(0.0,floor_y-lowest)
    if _last_floor_adjust>0.0:
        model.global_position+=Vector3.UP*_last_floor_adjust

func set_broken_wings(left:bool,right:bool) -> void:
    # Active battle state (not a move preview) owns actual visible modules.
    (joints.Wing_L as Node3D).visible=not left
    (joints.Wing_R as Node3D).visible=not right
