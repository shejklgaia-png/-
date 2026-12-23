extends RefCounted
## Rigid frame FK. Spine tongues and hollow guides are fixed-length Blender meshes.
## Move and rotate their parent nodes only: no geometry scaling or browser approximation.
const SplitJoints = preload("res://scripts/sera_split_joints.gd")
const SLIDE_LENGTH: float = 0.046
var root: Node3D
var frames: Array[Node3D] = []
var rest: Array[Basis] = []
var guides: Array[Node3D] = []
var tongues: Array[Node3D] = []
var lower: Array[Node3D] = []
var upper: Array[Node3D] = []
var armor: Array[MeshInstance3D] = []
var inner_covers: Array[MeshInstance3D] = []
var floating_collars: Array[Node3D] = []
var floating_rest: Array[Basis] = []
var pitch_deg: float = 0.0
var side_deg: float = 0.0
var valid: bool = false
var status: Label
var pitch_slider: HSlider
var side_slider: HSlider
var pitch_text: Label
var side_text: Label
var current_joint: int = -1
var overlap_message: String = ""
var shoulder_nodes: Array[Node3D] = []
const CHEST_INNER_FOLLOW: float = 0.35
var chest_inner_pivots: Array[Node3D] = []
var chest_inner_rest: Array[Transform3D] = []
var chest_outer_slides: Array[Node3D] = []
var chest_outer_rest: Array[Vector3] = []
var sternum_slides: Array[Node3D] = []
var sternum_rest: Array[Transform3D] = []
const STERNUM_FOLLOW: float = 0.35
const STERNUM_RIM: Array[Vector3] = [Vector3(-0.042,0.036,0.167),Vector3(-0.042,0.008,0.176),Vector3(-0.042,-0.069,0.183),Vector3(-0.042,-0.169,0.185),Vector3(-0.042,-0.204,0.181),Vector3(-0.033,0.036,0.162),Vector3(-0.014,0.008,0.171),Vector3(-0.007,-0.069,0.178),Vector3(-0.006,-0.169,0.18),Vector3(-0.03,-0.204,0.176),Vector3(-0.04152,0.032532,0.171),Vector3(-0.04152,0.005372,0.18),Vector3(-0.04152,-0.069318,0.187),Vector3(-0.04152,-0.166318,0.189),Vector3(-0.04152,-0.200268,0.185),Vector3(-0.03288,0.032532,0.166),Vector3(-0.01464,0.005372,0.175),Vector3(-0.00792,-0.069318,0.182),Vector3(-0.00696,-0.166318,0.184),Vector3(-0.03,-0.200268,0.18),Vector3(-0.042,0.036,0.159),Vector3(-0.042,0.008,0.168),Vector3(-0.042,-0.069,0.175),Vector3(-0.042,-0.169,0.177),Vector3(-0.042,-0.204,0.173),Vector3(-0.033,0.036,0.154),Vector3(-0.014,0.008,0.163),Vector3(-0.007,-0.069,0.17),Vector3(-0.006,-0.169,0.172),Vector3(-0.03,-0.204,0.168)]
var oblique_split: Array[Node3D] = []
var oblique_split_rest: Array[Basis] = []
const OBLIQUE_FOLLOW: Array[float] = [1.0,0.65,0.30]
var shoulder_rest: Array[Basis] = []
var shoulder_up: Array[float] = [0.0, 0.0]
var shoulder_forward: Array[float] = [0.0, 0.0]
const SHOULDER_CHEST_FOLLOW: float = 0.7
var weights: Array[float] = [0.30, 0.34, 0.36]
var retarget_rotations: Array[Vector3] = []

func setup(model: Node3D) -> bool:
    root = model
    for n in ["Frame_Pelvis", "Frame_Lower", "Frame_Middle", "Frame_Thorax"]:
        var frame := root.find_child(n, true, false) as Node3D
        if frame == null:
            return false
        frames.append(frame)
        rest.append(frame.basis)
    for i in range(3):
        var suffix := str(i)
        var a := root.find_child("Spine_Anchor_Lower_"+suffix, true, false) as Node3D
        var b := root.find_child("Spine_Anchor_Upper_"+suffix, true, false) as Node3D
        var g := root.find_child("Spine_Guide_"+suffix, true, false) as Node3D
        var t := root.find_child("Spine_Slide_"+suffix, true, false) as Node3D
        if a == null or b == null or g == null or t == null:
            return false
        lower.append(a)
        upper.append(b)
        guides.append(g)
        tongues.append(t)
    for i in range(3):
        var floating := root.find_child("Collar_Float_"+str(i),true,false) as Node3D
        if floating != null:
            floating_collars.append(floating)
            floating_rest.append(floating.basis)
    if not floating_collars.is_empty() and floating_collars.size() != 3:
        return false
    for suffix in ["R","L"]:
        for kind in ["Girdle","Chest"]:
            var node := root.find_child("Shoulder_"+kind+"_"+suffix,true,false) as Node3D
            if node != null:
                shoulder_nodes.append(node)
                shoulder_rest.append(node.basis)
    if not shoulder_nodes.is_empty() and shoulder_nodes.size() != 4:
        return false
    for suffix in ["R","L"]:
        for kind in ["Front","Middle","Rear"]:
            var part := root.find_child("Oblique_Upper_"+kind+"_"+suffix,true,false) as Node3D
            if part != null:
                oblique_split.append(part)
                oblique_split_rest.append(part.basis)
    if not oblique_split.is_empty() and oblique_split.size() != 6:
        return false
    for suffix in ["R","L"]:
        var slide := root.find_child("Sternum_Slide_"+suffix,true,false) as Node3D
        if slide != null:
            sternum_slides.append(slide)
            sternum_rest.append(slide.transform)
    if not sternum_slides.is_empty() and sternum_slides.size() != 2:
        return false
    for suffix in ["R","L"]:
        var outer := root.find_child("Chest_Outer_Slide_"+suffix,true,false) as Node3D
        if outer != null:
            chest_outer_slides.append(outer)
            chest_outer_rest.append(outer.position)
    if not chest_outer_slides.is_empty() and chest_outer_slides.size() != 2:
        return false
    if root.find_child("Chest_Differential_Follow",true,false) != null:
        for suffix in ["R","L"]:
            var medial := root.find_child("Chest_Inner_Pivot_"+suffix,true,false) as Node3D
            if medial == null:
                return false
            chest_inner_pivots.append(medial)
            chest_inner_rest.append(medial.transform)
        if chest_outer_slides.size() != 2:
            return false
    for n in root.find_children("*", "MeshInstance3D", true, false):
        var mesh := n as MeshInstance3D
        var label := String(mesh.name)
        if label.begins_with("Core_Collar_") or label.begins_with("Core_Liner_"):
            inner_covers.append(mesh)
        if not label.begins_with("Core_") and not label.begins_with("Spine_") and not label.begins_with("Guide_") and not label.begins_with("Slide_"):
            armor.append(mesh)
    valid = true
    apply()
    return true

func apply() -> void:
    if not valid:
        return
    for i in range(1,4):
        var w: float = weights[i-1] if current_joint == -1 else (1.0 if current_joint == i-1 else 0.0)
        frames[i].basis = rest[i] * Basis.from_euler(Vector3(deg_to_rad(pitch_deg*w),0,deg_to_rad(-side_deg*w)))
        if retarget_rotations.size() == 3:
            frames[i].basis = rest[i] * Basis.from_euler(retarget_rotations[i-1],EULER_ORDER_ZYX)
    # The middle shell rotates by half of the adjacent frame's local bend.
    # All three shells remain rigid and concentric at the shared joint pivot.
    if floating_collars.size() == 3:
        for i in range(3):
            var relative: Basis = rest[i+1].inverse() * frames[i+1].basis
            var half := Quaternion.IDENTITY.slerp(relative.get_rotation_quaternion(),0.5)
            floating_collars[i].basis = floating_rest[i] * Basis(half)
    var overlaps: PackedStringArray = []
    var root_inv: Transform3D = root.global_transform.affine_inverse()
    for i in range(3):
        var a: Vector3 = root_inv * lower[i].global_position
        var b: Vector3 = root_inv * upper[i].global_position
        var gap: float = a.distance_to(b)
        if gap < 0.00001:
            continue
        var y: Vector3 = (b-a)/gap
        var x: Vector3 = (root_inv.basis * lower[i].global_basis.x).normalized()
        x = (x-y*x.dot(y)).normalized()
        if x.length_squared()<0.01:
            x = (root_inv.basis * lower[i].global_basis.z).cross(y).normalized()
        var z: Vector3 = x.cross(y).normalized()
        var orient := Basis(x,y,z)
        guides[i].global_transform = root.global_transform * Transform3D(orient,a)
        tongues[i].global_transform = root.global_transform * Transform3D(orient,b)
        var overlap: float = maxf(0.0, minf(SLIDE_LENGTH, gap)-maxf(0.0,gap-SLIDE_LENGTH))
        var state: String = "" if gap >= SLIDE_LENGTH and overlap >= 0.008 else " !"
        overlaps.append("%d: %.1f mm%s" % [i+1,overlap*1000.0,state])
    overlap_message = " / ".join(overlaps)
    if is_instance_valid(status):
        status.text = "スライド重なり  "+overlap_message+"  (⚠:端部余裕不足)"
    if is_instance_valid(pitch_text):
        pitch_text.text = "前後 %+.0f°" % pitch_deg
    if is_instance_valid(side_text):
        side_text.text = "左右 %+.0f°" % side_deg

func add_controls(rows: VBoxContainer) -> void:
    var title := Label.new()
    title.text = "胴体屈曲 / 3関節"
    rows.add_child(title)
    var controls := HBoxContainer.new()
    rows.add_child(controls)
    var select := OptionButton.new()
    for label in ["全関節", "腰-下腹", "下腹-上腹", "上腹-胸郭"]:
        select.add_item(label)
    select.item_selected.connect(func(i: int):
        current_joint = i-1
        _set_pose(0,0))
    controls.add_child(select)
    var interior := CheckButton.new()
    interior.text = "内部のみ"
    interior.toggled.connect(func(on: bool):
        for mesh in armor:
            mesh.visible = not on)
    controls.add_child(interior)
    if not inner_covers.is_empty():
        var cover_toggle := CheckButton.new()
        cover_toggle.text = "内装カバー"
        cover_toggle.button_pressed = true
        cover_toggle.toggled.connect(func(on: bool):
            for mesh in inner_covers:
                mesh.visible = on)
        controls.add_child(cover_toggle)
    var row := HBoxContainer.new()
    rows.add_child(row)
    _pose_button(row,"前屈",30,0)
    _pose_button(row,"後屈",-24,0)
    _pose_button(row,"左屈",0,-24)
    _pose_button(row,"右屈",0,24)
    _pose_button(row,"直立",0,0)
    pitch_text = Label.new()
    rows.add_child(pitch_text)
    pitch_slider = HSlider.new()
    pitch_slider.min_value = -24
    pitch_slider.max_value = 30
    pitch_slider.step = 1
    pitch_slider.custom_minimum_size = Vector2(340,32)
    pitch_slider.value_changed.connect(func(v: float):
        pitch_deg = v
        apply())
    rows.add_child(pitch_slider)
    side_text = Label.new()
    rows.add_child(side_text)
    side_slider = HSlider.new()
    side_slider.min_value = -24
    side_slider.max_value = 24
    side_slider.step = 1
    side_slider.custom_minimum_size = Vector2(340,32)
    side_slider.value_changed.connect(func(v: float):
        side_deg = v
        apply())
    rows.add_child(side_slider)
    status = Label.new()
    status.add_theme_font_size_override("font_size",14)
    rows.add_child(status)
    apply()

func _pose_button(row: HBoxContainer, label: String, p: float, r: float) -> void:
    var button := Button.new()
    button.text = label
    button.pressed.connect(func(): _set_pose(p,r))
    row.add_child(button)

func _set_pose(p: float, r: float) -> void:
    pitch_deg = p
    side_deg = r
    if is_instance_valid(pitch_slider):
        pitch_slider.set_value_no_signal(p)
    if is_instance_valid(side_slider):
        side_slider.set_value_no_signal(r)
    apply()

func has_shoulders() -> bool:
    return shoulder_nodes.size() == 4

func set_shoulder(side: int, up: float, forward: float) -> void:
    if not has_shoulders():
        return
    for i in range(2):
        if side != -1 and side != i:
            continue
        shoulder_up[i] = clampf(up,-10.0,10.0)
        shoulder_forward[i] = clampf(forward,-12.0,12.0)
        var sign_x: float = 1.0 if i == 0 else -1.0
        for k in range(2):
            var w: float = 1.0 if k == 0 else SHOULDER_CHEST_FOLLOW
            var q := Basis(Vector3.UP,deg_to_rad(-sign_x*shoulder_forward[i]*w)) * Basis(Vector3.BACK,deg_to_rad(sign_x*shoulder_up[i]*w))
            var j: int = i*2+k
            shoulder_nodes[j].basis = shoulder_rest[j]*q
        if oblique_split.size() == 6:
            for k in range(3):
                var w: float = OBLIQUE_FOLLOW[k]
                var q := Basis(Vector3.UP,deg_to_rad(-sign_x*shoulder_forward[i]*w)) * Basis(Vector3.BACK,deg_to_rad(sign_x*shoulder_up[i]*0.7))
                var j: int = i*3+k
                oblique_split[j].basis = oblique_split_rest[j]*q

        if chest_inner_pivots.size() == 2:
            var travel: float = shoulder_forward[i]/12.0
            var q := Basis(Vector3.UP,deg_to_rad(-sign_x*shoulder_forward[i]*CHEST_INNER_FOLLOW)) * Basis(Vector3.BACK,deg_to_rad(sign_x*shoulder_up[i]*CHEST_INNER_FOLLOW))
            var base: Transform3D = chest_inner_rest[i]
            chest_inner_pivots[i].transform = Transform3D(base.basis*q,base.origin+Vector3(-sign_x*0.003*travel,0,-0.0015*travel))
        if chest_outer_slides.size() == 2:
            var travel: float = shoulder_forward[i]/12.0
            chest_outer_slides[i].position = chest_outer_rest[i] + Vector3(-sign_x*0.008*travel,0,-0.004*travel)
        if sternum_slides.size() == 2:
            var q := Basis(Vector3.UP,deg_to_rad(-sign_x*shoulder_forward[i]*STERNUM_FOLLOW)) * Basis(Vector3.BACK,deg_to_rad(sign_x*shoulder_up[i]*STERNUM_FOLLOW))
            var base: Transform3D = sternum_rest[i]
            var basis: Basis = base.basis*q
            var min_x: float = INF
            for sample in STERNUM_RIM:
                var local: Vector3 = Vector3(sample.x*sign_x,sample.y,sample.z)
                min_x = minf(min_x,sign_x*(base.origin+basis*local).x)
            var target: float = 0.006-0.004*shoulder_forward[i]/12.0
            var pos: Vector3 = base.origin + Vector3(sign_x*(target-min_x),0,0)
            sternum_slides[i].transform = Transform3D(basis,pos)

# Source local angle changes, expressed in the aligned bind axes.
# Preserve independently authored torso and chest. Constrain combined magnitudes,
# not just the signed sum (opposite bends may otherwise exceed clearance).
func set_retarget_pose(ab: Vector3, ch: Vector3) -> void:
    var px: float = absf(ab.x)+absf(ch.x)
    var pmax: float = deg_to_rad(30.0 if ab.x+ch.x >= 0.0 else 24.0)
    var pscale: float = minf(1.0,pmax/maxf(px,0.000001))
    var rs: float = minf(1.0,deg_to_rad(24.0)/maxf(absf(ab.z)+absf(ch.z),0.000001))
    var a := Vector3(ab.x*pscale,0.0,ab.z*rs)
    var c := Vector3(ch.x*pscale,0.0,ch.z*rs)
    retarget_rotations = SplitJoints.abdomen_angles(SplitJoints.ABDOMEN_R24,a,c)
    pitch_deg = rad_to_deg(a.x+c.x)
    side_deg = -rad_to_deg(a.z+c.z)
    current_joint = -1
    apply()
