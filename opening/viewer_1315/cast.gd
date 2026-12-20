## A sampled still uses the same D02 hierarchy, gear visibility, authored forward
## gait bank and CRATE R2 control rig as playback. Never save a preview loadout.
extends RefCounted
const Pursuit=preload("res://opening/cinema/chase_motion.gd")
const Middle=preload("res://opening/cinema/middle_performance.gd")
const TrackWork=preload("res://opening/cinema/field_repair.gd")
const Stops = preload("res://opening/cinema/joint_limits.gd")
const Beats = preload("res://opening/cinema/story_beats.gd")
const S = preload("res://opening/cinema/score.gd")
const B = preload("res://opening/viewer_1315/blocking.gd")
const Rig = preload("res://opening/cinema/opening_rig.gd")
const Crate = preload("res://scripts/sera_crate_model.gd")
const Edges = preload("res://scripts/sera_view_edges.gd")
const ReclaimerSurface = preload("res://scripts/opening/reclaimer_surface.gd")
const CrusherMotion = preload("res://scripts/opening/crusher_motion.gd")
const Rescue = preload("res://opening/viewer_1315/rescue.gd")
const Scrap = preload("res://scripts/opening/scrap_finish.gd")

const HandIslands=preload("res://opening/cinema/d02_hand_islands.gd")
const CRATE_SCALE := Rescue.CRATE_OPENING_SCALE
# Resource tracks use the real D02 node paths. They can be opened in a
# normal AnimationPlayer without the movie camera, enemy or procedural pose.
# Freestanding breath in SCREEN seconds. The palm and shoulder follow
# one keyed arc, not an additive lift that would pull the hand off the deck.
const BREATH_CLIP:Animation=preload("res://opening/cinema/clips/D02_Breath.tres")
const DECISION:Animation=preload("res://opening/cinema/clips/D02_Decision.tres")
const DOOR_HOLD:Animation=preload("res://opening/cinema/clips/D02_DoorHold.tres")
const DOOR_HOLD_START:=71.172
const DOOR_HOLD_END:=71.357
const AIR:Animation=preload("res://opening/cinema/clips/D02_Air.tres")
const CANOPY:Animation=preload("res://opening/cinema/clips/D02_Canopy.tres")

static func shade_pose(path:String,at:float)->Basis:
    var key:=CANOPY.find_track(NodePath("R2/"+path),Animation.TYPE_ROTATION_3D)
    return Basis(CANOPY.rotation_track_interpolate(key,at-35.))

const SHELTER:Animation=preload("res://opening/cinema/clips/D02_Shelter.tres")
const SHELTER_EXIT:Animation=preload("res://opening/cinema/clips/D02_ShelterExit.tres")
const SHELTER_EXIT_START:=14.84
const DIVE:Animation=preload("res://opening/cinema/clips/D02_Dive.tres")
const RESOLVE:Animation=preload("res://opening/cinema/clips/D02_Resolve.tres")
const REFUGE:Animation=preload("res://opening/cinema/clips/D02_Refuge.tres")
const DRIVE_CLIP:Animation=preload("res://opening/cinema/clips/D02_Sprint.tres")


const RECOVERY_DROP:Animation=preload("res://opening/cinema/clips/D02_BleedDown.tres")
const BLADE_GRIP := Vector3(0,.26,1.04)
var player: Node3D
var rig: Node3D
var partner: Node3D
var rest_mesh:Mesh
var fist_mesh:Array[Mesh]=[]
var palm_open:Array[Mesh]=[]
# The index/middle seat on the flat cap; the outer digits wrap past it.
# Keep the wrist/thumbnail contact take. Each visible phalanx has a real hinge.
const DOOR_FINGER_ANGLES := [
    Vector3(14.41341, 27.60545, 11.01613),
    Vector3(13.99777, 33.90427, 11.33614),
    Vector3(14.62524, 24.13035, 9.00044),
    Vector3(13.30018, 24.10019, 9.00002),
]
var door_grips:Array[Mesh]=[]
var pickup_grips:Array[Mesh]=[]
var norm_mesh:Mesh
var kneel_hand:MeshInstance3D
# Film-only, rigid fingertip plates in D02 bind space. Never change the
# source mesh or surface material, and never apply the variant in battle.
func _relax_plate(d:float)->void:
    if not is_instance_valid(kneel_hand):
        if (d<34.018 or d>=34.31) and (d<35. or d>=43.) and (d<70.94 or d>=89.2) and (d<92.30 or d>92.95):return
        var bone:Node3D=bones.Hand_R
        for shape:MeshInstance3D in bone.find_children("*Hand_R__Ceramic_and_Frame","MeshInstance3D",false,false):
            if shape.visible and shape.name.begins_with("D02_arms__") and shape.mesh.get_surface_count()==1:
                var data:Array=shape.mesh.surface_get_arrays(0)
                var islands:=HandIslands.identify(shape.mesh)
                if islands.is_empty():continue
                kneel_hand=shape
                norm_mesh=shape.mesh
                var space:Transform3D=shape.transform
                var inverse:=space.affine_inverse()
                # Separate the film grip from the other plate poses. Rebuild
                # each variant from the original, never the previous frame.
                var poses:Array[float]=[1.,.65,.33,0.,-.38,-.9]
                for index in 15:
                    var carrying:=index>=poses.size()
                    var open:=float(index-poses.size())/8. if carrying else poses[index]
                    data=norm_mesh.surface_get_arrays(0)
                    var verts:PackedVector3Array=data[0]
                    var norms:PackedVector3Array=data[1]
                    # Each part is the actual disconnected shell on its pin.
                    # The established carrier support stays fixed while the
                    # unused fist variant changes only its opposition.
                    for cut in [[0,0],[1,0],[2,0],[7,1],[10,1],[8,2],[11,2],[4,3],[13,3],[5,4],[14,4]]:
                        var island:int=cut[0]
                        var h:int=cut[1]
                        var pin:=Vector3(.039,-.008,-.061) if h==0 else Vector3(.178 if h>2 else .186,-.008,0.)
                        var rest:=_palm_pivot(pin,Vector3.BACK,17.*open)
                        if h==0:
                            rest=HandIslands.thumb_fist(island,open)
                            if carrying:
                                var bend:=Basis(Vector3.BACK,deg_to_rad(-7.243))*Basis(Vector3.UP,deg_to_rad(36.256))*Basis(Vector3.RIGHT,deg_to_rad(32.747))
                                rest=Transform3D(bend,pin-bend*pin+Vector3(.016,.012386,-.019052))
                        elif h==2 or h==4:
                            var p:=Vector3(.205 if h==4 else .218,-.030,0.)
                            rest=rest*_palm_pivot(p,Vector3.BACK,34.*open)
                        rest=inverse*rest*space
                        for j:int in islands[island]:
                            verts[j]=rest*verts[j]
                            norms[j]=(rest.basis*norms[j]).normalized()
                    data[0]=verts
                    data[1]=norms
                    var result:=ArrayMesh.new()
                    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
                    result.surface_set_material(0,norm_mesh.surface_get_material(0))
                    if carrying:pickup_grips.append(result)
                    else:fist_mesh.append(result)
                # The hand is the production D02 skin. Extend existing
                # rigid phalanges about their own pins, including the
                # opposed thumb; do not attach a pad to fake contact.
                for ordinal in range(1,33):
                    var clasp:=ordinal>16
                    var closure:=float(ordinal-16)/16. if clasp else 0.
                    var openness:=float(ordinal)/16. if not clasp else 1.
                    var thumb:=lerpf(1.,0.47114045,closure) if clasp else openness
                    data=norm_mesh.surface_get_arrays(0)
                    var xyz:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
                    var normal:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
                    for island in islands.size():
                        var fold:=Transform3D.IDENTITY
                        if island<3:
                            fold=HandIslands.thumb_open(island,thumb)
                        else:
                            var order:=island-3
                            var digit:=int(order/3)
                            var phalanx:=order%3
                            var outside:=digit==0 or digit==3
                            var angles:=Vector3(16.,29.,41.)*openness
                            if clasp:
                                angles=angles.lerp(DOOR_FINGER_ANGLES[digit],closure)
                            fold=_palm_pivot(Vector3(.128,-.01,0.),Vector3.BACK,angles.x)
                            if phalanx>=1:
                                fold=fold*_palm_pivot(Vector3(.178 if outside else .186,-.008,0.),Vector3.BACK,angles.y)
                            if phalanx>=2:
                                fold=fold*_palm_pivot(Vector3(.205 if outside else .218,-.030,0.),Vector3.BACK,angles.z)
                        var relative:=inverse*fold*space
                        for j:int in islands[island]:
                            xyz[j]=relative*xyz[j]
                            normal[j]=(relative.basis*normal[j]).normalized()
                    data[Mesh.ARRAY_VERTEX]=xyz
                    data[Mesh.ARRAY_NORMAL]=normal
                    var flat:=ArrayMesh.new()
                    flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
                    flat.surface_set_material(0,norm_mesh.surface_get_material(0))
                    if clasp:door_grips.append(flat)
                    else:palm_open.append(flat)
                rest_mesh=fist_mesh[0]
                break
    if is_instance_valid(kneel_hand):
        var chosen:Mesh=rest_mesh if d>=35. and d<42.691 else norm_mesh
        if d>=70.94 and d<71.84:
            var amount:=roundi(16.*S.hold(d,70.966,71.179,71.408,71.791))
            if amount>0:chosen=palm_open[amount-1]
            # Spread the palm against the bare end cap through the
            # instant of departure. Do not curl around a missing handle.
        if d>=72.133 and d<89.15:
            var aperture:=smoothstep(72.133,72.157,d)*(1.-smoothstep(72.179,72.195,d))
            chosen=pickup_grips[roundi(8.*aperture)]
        if d>92.30 and d<92.95:
            # Open only this film mesh's segmented finger plates when the
            # grip comes loose; the encounter's hand and tools are untouched.
            chosen=fist_mesh[roundi(3.*(1.-S.hold(d,92.331,92.406,92.586,92.915)))]
        if d>=34.018 and d<34.31:
            chosen=fist_mesh[roundi(3.*(1.-S.hold(d,34.042,34.095,34.207,34.299)))]
        if kneel_hand.mesh!=chosen:kneel_hand.mesh=chosen

static func _palm_pivot(pin:Vector3,axis:Vector3,degrees:float)->Transform3D:
    var turn:=Basis(axis,deg_to_rad(degrees))
    return Transform3D(turn,pin-turn*pin)

var pickup_hand: MeshInstance3D

# The rigid hand variants deliberately have no morph track.
func _has_pickup_morph() -> bool:
    return is_instance_valid(pickup_hand) and pickup_hand.mesh != null and pickup_hand.get_blend_shape_count() > 0

var salvage: Node3D
var repair: Node3D
var plate: Node3D
var straps:Array[MeshInstance3D]=[]
var sensor: MeshInstance3D
var sensor_joint := -1
var sensor_local := Vector3.ZERO
var sensor_power: Material
var sensor_off: StandardMaterial3D
var tool: Node3D
var bones := {}
var defaults := {}
var sole_offset := {}
var wait_frame := {}
var wait_height:=0.
var return_feet:={}
var joints := {}
var reclaimer_base := {}
var partner_treads: AnimationPlayer
var starboard: Node3D
var port: Node3D
var brow: Node3D
var grip_world := Vector3.ZERO
var shin_target := Vector3.ZERO
var claw_world := Vector3.ZERO
var tracked_grip := Vector3.ZERO
var initial_gear_count := 0
var _parked:=false
const ServiceHand = preload("res://opening/cinema/bench_service.gd")
var _box_iron_active:=false
var _repack_active:=false
var broken := false
var chase_drive=preload("res://opening/cinema/chase_drive.gd").new()
var collector:=CrusherMotion.new()
var new_collector:=false
var rescue:=Rescue.new()
var exit_pose:Dictionary={}
var exit_origin:=Transform3D.IDENTITY
var exit_dir:=Vector3(0.,0.,-1.)
var exit_travel:=0.
var exit_clock:=0.
var exit_arc:=0.

static func model(source: String) -> Node3D:
    var doc := GLTFDocument.new()
    var state := GLTFState.new()
    if not FileAccess.file_exists(source): return null
    var data := FileAccess.get_file_as_bytes(source)
    if doc.append_from_buffer(data,source.get_base_dir()+"/",state) != OK: return null
    var result := doc.generate_scene(state) as Node3D
    if result != null:
        ReclaimerSurface.style(result)
    return result

static func _edges(actor: Node3D) -> void:
    if actor.find_child("ViewEdges",true,false) != null: return
    var edge := Edges.new()
    edge.name = "ViewEdges"
    actor.add_child(edge)

var setup_error := ""
func _setup_failure(reason: String) -> bool:
    setup_error = reason
    push_error("Opening cast: " + reason)
    return false

func setup(scene: Node3D, options: Dictionary) -> bool:
    setup_error = "セラの機体を準備中"
    player = options.get("sera") as Node3D
    if player == null:
        var body := CharacterBody3D.new()
        body.collision_layer=0
        body.collision_mask=0
        player = body
        player.name = "OpeningSera"
    if player.get_parent() == null: scene.add_child(player)
    rig = options.get("rig") as Node3D
    var owns_rig := rig == null
    # Playback and the optional battle rehearsal share the original movie
    # prop. Scope this to our disposable rig inside the screening scene.
    const SCREENING_SCENE := "res://scenes/opening/opening_screening.tscn"
    const REHEARSAL := "res://scripts/opening/sera_opening_sequence.gd"
    var host: Node = scene.get_parent()
    var rehearsal: bool = host != null and host.get_parent() != null and (
        host.get_parent().scene_file_path == SCREENING_SCENE and host.get_script() != null
        and host.get_script().resource_path == REHEARSAL)
    var screening_prop: bool = owns_rig and bool(options.get("screening_only", false)) and (
        host != null and (host.scene_file_path == SCREENING_SCENE or rehearsal))
    if owns_rig:
        setup_error = "セラの機体スクリプトを準備中"
        var rig_script: Script = Rig
        if not rig_script.can_instantiate():
            return _setup_failure("セラの機体スクリプトを起動できません（opening_rig.gd）")
        rig = rig_script.new() as Node3D
        if not is_instance_valid(rig):
            return _setup_failure("セラの機体を生成できません（opening_rig.gd）")
        rig.name = "SeraRig"
        if bool(options.get("screening_only", false)):
            rig.set_meta("sera_screening_only", true)
            rig.set_meta("sera_screening_d02_source", "res://opening/cinema/assets/d02_screening.glb")
    setup_error = "セラの機体とモーションを初期化中"
    if rig.get_parent() == null: player.add_child(rig)
    rig.set_process(false)
    rig.set_physics_process(false)
    if not rig.loading_ok or rig.equipment_handler == null:
        return _setup_failure("セラの機体または基本モーションを読み込めません")
    setup_error = "セラの装備を取り付け中"
    var eq = rig.equipment_handler
    var look: Dictionary = Rig.OPENING_LOOK.duplicate()
    if screening_prop:
        var pivot: Node3D = rig.get("sword_bone")
        if not is_instance_valid(pivot):
            return _setup_failure("映画専用の廃材の取付軸を読み込めません")
        var authored := {}
        for child in pivot.get_children():
            if child is MeshInstance3D:
                var index: int = Scrap._index(child)
                if index >= 0 and not authored.has(index):
                    authored[index] = child
        if authored.size() != 3:
            return _setup_failure("映画専用の廃材を読み込めません")
        # These three original meshes are film props, not equipment. Remove
        # only their local registration from this disposable screening rig.
        # Keep meshes, pivots, local offsets and animation tracks unchanged.
        var retired: Dictionary = eq.available.get("A", {})
        var weapon_meshes: Array = retired.get("weapon_r", [])
        for piece: MeshInstance3D in authored.values():
            weapon_meshes.erase(piece)
            piece.set_meta("opening_film_scrap_prop", true)
            piece.visible = true
        if weapon_meshes.is_empty():
            retired.erase("weapon_r")
        # Only the isolated battle rehearsal still needs A as the existing
        # handoff and guard/motion classification. Its meshes are no longer
        # in the local gear table; the retired catalog is not modified.
        eq.selected["weapon_r"] = "A" if rehearsal else "NONE"
        eq.call("_apply_part_visibility")
        look.erase("weapon_r")
    for slot in look:
        var set_id: String = look[slot]
        if not eq.select_part(slot,set_id,false) or eq.current_for(slot) != set_id:
            return _setup_failure("セラの装備を読み込めません（%s / %s）" % [slot, set_id])
    if eq.current_for("weapon_l") != "NONE":
        return _setup_failure("破損した左腕の装備が映画と一致しません")
    setup_error = "セラの姿勢と修理用モデルを準備中"
    rig.clip_time=0.
    rig.current_clip="Wait_motion"
    rig._apply_animation(0.0)
    eq.snap_grounded_sole_to_floor()
    if rig.v107 == null: rig.enable_v107_locomotion()
    rig.v107.run176.select_legs("D02",S.FLOOR-rig.v107_floor_y)
    for uid in rig.bones:
        var bone: Node3D=rig.bones[uid]
        bones[str(bone.name)] = bone
        defaults[uid] = bone.transform
    sole_offset = eq.get_active_flat_sole_offsets()
    # Derive the armed footprints from this very rig, not rounded constants.
    _ground_wait()
    wait_height=rig.position.y
    for side in ["L","R"]:
        var frame:Transform3D=player.global_transform.affine_inverse()*bones["Foot_"+side].global_transform
        frame.origin.y=0.
        wait_frame[side]=frame
    tool = bones["Sword"]
    initial_gear_count = Scrap.apply_to_sword(tool)
    if screening_prop and initial_gear_count != 3:
        return _setup_failure("映画専用の廃材の仕上げを読み込めません")
    if initial_gear_count != 3: push_warning("Opening: incomplete scrap colour pass (%d/3)."%initial_gear_count)
    var left_shin := bones["LowerLeg_L"] as Node3D
    repair = left_shin.get_node_or_null("OpeningRepair") as Node3D
    if not repair:
        repair = model("res://assets/opening/repair_d02.bin")
    if repair != null:
        if repair.get_parent() == null: left_shin.add_child(repair)
        repair.name = "OpeningRepair"
        _split_face_plate()
    else:
        push_warning("Opening: D02 field-repair mesh missing.")
    setup_error = "クレートの機体を準備中"
    partner = options.get("crate") as Node3D
    if partner == null:
        partner = Crate.create_model()
        if partner == null:
            return _setup_failure("クレートの機体を生成できません")
        partner.name = "Crate"
    if partner.get_parent() == null: scene.add_child(partner)
    if not partner.has_meta("sera_crate_rig"):
        if not FileAccess.file_exists("res://assets/crate/crate_r2.bin"):
            return _setup_failure("クレートのデータがありません（crate_r2.bin）")
        return _setup_failure("クレートのモデルを読み込めません（crate_r2.bin）")
    # Opening only. Keep the standard BASE/LABO model, root transform and
    # rig untouched. Set an absolute value so retries cannot compound scale.
    var authored := partner.get_node_or_null("AuthoredVisual") as Node3D
    if authored == null:
        return _setup_failure("クレートの外装を読み込めません")
    authored.scale=Vector3.ONE*Crate.R2_SCALE*CRATE_SCALE
    authored.position.y=S.FLOOR
    brow = partner.get_node("HeadPivot") as Node3D
    port = partner.get_node("LeftArmPivot") as Node3D
    starboard = partner.get_node("RightArmPivot") as Node3D
    sensor = partner.find_child("LightBar",true,false) as MeshInstance3D
    if sensor:
        sensor_power=sensor.material_override
        # The R2 strip is a rigidly weighted skin. Its MeshInstance never
        # moves relative to the skeleton, even when the head has slumped.
        var shell_rig:=partner.get_meta("sera_crate_rig") as Skeleton3D
        if sensor.skin and sensor.mesh and sensor.mesh.get_surface_count()>0:
            var surface:=sensor.mesh.surface_get_arrays(0)
            var indices:PackedInt32Array=surface[Mesh.ARRAY_BONES]
            var weights:PackedFloat32Array=surface[Mesh.ARRAY_WEIGHTS]
            for i in indices.size():
                if weights[i]<.999:continue
                var bind:=indices[i]
                sensor_joint=sensor.skin.get_bind_bone(bind)
                if sensor_joint<0:sensor_joint=shell_rig.find_bone(sensor.skin.get_bind_name(bind))
                sensor_local=sensor.skin.get_bind_pose(bind)*sensor.mesh.get_aabb().get_center()
                break
        sensor_off=StandardMaterial3D.new()
        sensor_off.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        sensor_off.albedo_color=Color("121f28")
        sensor_off.resource_name="CRATE_FrontSensor_Emergency"
    partner_treads=partner.get_meta("sera_crate_tread_player", null) as AnimationPlayer
    if partner_treads == null:
        return _setup_failure("クレートの履帯アニメーションを読み込めません")
    partner_treads.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    partner_treads.play(&"Drive")
    chase_drive.mount(self)
    setup_error = "重機のモデルを準備中"
    salvage = options.get("salvage") as Node3D
    if salvage == null:
        const SOURCE := "res://assets/opening/reclaimer_r01.bin"
        if not FileAccess.file_exists(SOURCE):
            return _setup_failure("重機のデータがありません（reclaimer_r01.bin）")
        salvage = model(SOURCE)
        if salvage == null:
            return _setup_failure("重機のモデルを読み込めません（reclaimer_r01.bin）")
        salvage.name = "Reclaimer"
    # Finish the rigid draw buffers before outlines, motion and combat bind.
    const Links = preload("res://scripts/opening/reclaimer_links.gd")
    Links.install(salvage)
    if salvage.get_parent() == null: scene.add_child(salvage)
    for id in ["House","WingL","WingR","Platen","Optic","AmberLamp","ScanOrigin"]:
        var joint := salvage.find_child(id,true,false) as Node3D
        if joint == null:
            return _setup_failure("重機の関節が見つかりません（%s）" % id)
        joints[id] = joint
        reclaimer_base[id] = joint.transform
    new_collector=collector.bind(salvage)
    if new_collector:rescue.bind(salvage)
    _edges(partner)
    _edges(salvage)
    setup_error = ""
    return true

func _restore_wait(motion: Vector2, span:Array) -> void:
    rig.position.y = 0.0
    var run = rig.v107
    var phase:=motion.x*float(span[3])/float(span[2]) if not span.is_empty() else 0.
    var transfer:=motion.y*float(span[5]) if not span.is_empty() else 0.
    for uid in defaults:
        var bone: Node3D = rig.bones[uid]
        var pose: Transform3D = defaults[uid]
        if transfer > 0. and run.has_bone(uid):
            var sample: Dictionary = run.sample(uid,0.,phase)
            var q: Quaternion = sample.rotation
            var offset: Vector3 = sample.position
            pose = pose.interpolate_with(Transform3D(Basis(q),rig.bind_positions[uid]+offset), transfer)
        bone.transform = pose
    rig._enforce_leg_hinge_constraints()

func _ground_wait()->void:
    # Same WAIT floor solve as the main game, not a single lowest-sole snap.
    rig.equipment_handler.restore_grounding_baseline()
    rig.equipment_handler.restore_run_contact_foot_positions()
    rig._enforce_leg_hinge_constraints()
    rig._lock_standard_locomotion_ankles()
    rig.equipment_handler.clear_run_contact_height()
    rig._align_standard_idle_baseline()
    rig._enforce_leg_hinge_constraints()
    rig._apply_standard_ankle_contact_pose(true)

# Use the same fixed-length thigh and hinged knee as gameplay. Load the pelvis
# before a long support stretch, instead of shortening the world-space step.
# By the container, the authored boot frames are already plausible.
# Fit directly to them instead of letting generic travel and grounding
# each re-fit the same ankle and shift the pelvis twice.
func _plant_entry(t:float)->void:
    var d:=S.remap(t,true)
    rig.position.y=0.
    var goals:={}
    var lo:=-.1
    var hi:=.1
    var support:=0.
    for side in ["L","R"]:
        var goal:=B.entry_foot(d,side=="L",wait_frame[side]) if d<64.51 else B.turn_mark(d,side=="L")
        var lift:=goal.origin.y
        goal.origin.y+=S.FLOOR-float(sole_offset[side])
        goals[side]=goal
        var hip:Node3D=bones["Thigh_"+side]
        var delta:=hip.global_position-goal.origin
        var h2:=delta.x*delta.x+delta.z*delta.z
        var attached:=1.-smoothstep(.003,.095,lift)
        support=maxf(support,attached)
        var kneel:=S.hold(d,62.46,62.83,64.35,65.2)
        var radius:=lerpf(.609,.590,kneel)
        var min_y:=sqrt(maxf(.08,radius*radius-h2))
        var max_y:=sqrt(maxf(.12,.765*.765-h2))
        lo=maxf(lo,(min_y-delta.y)*attached-.11*(1.-attached))
        hi=minf(hi,(max_y-delta.y)*attached+.13*(1.-attached))
    bones.Waist.position.y+=clampf(maxf(lo,minf(0.,hi)),-.13,.16)
    for chain:Array in rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        var thigh:Node3D=chain[0]
        var knee:Node3D=chain[1]
        var boot:Node3D=chain[5]
        var side:="L" if boot.name==&"Foot_L" else "R"
        var hinge_goal:Transform3D=goals[side]
        if d>=62.131 and d<63.:
            # Do not let a free foot request a reach shorter than the
            # rigid folded links. Move the target, never stretch a link.
            var diff:=hinge_goal.origin-thigh.global_position
            if diff.length()<.457:hinge_goal.origin=thigh.global_position+diff.normalized()*.457
        rig._fit_hinge_ankle_goal(chain,hinge_goal,Quaternion.IDENTITY,Quaternion(Vector3.RIGHT,-1.))
        Stops.leg(thigh,knee)
        boot.global_basis=(goals[side] as Transform3D).basis
        Stops.euler(boot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)
        if d>=B.RUN_START and d<62.344:
            var phase:=fposmod(B.flee_time(d)-(0. if side=="L" else B.CYCLE*.5),B.CYCLE)
            var lift:=S.hold(phase,.156,.211,.488,.565)*S.hold(d,B.RUN_START,51.026,62.113,62.231)
            # Re-enter the original high-knee shape at a touchdown,
            # while its envelope is already zero. Do not cross-fade
            # between two incompatible knee branches mid-swing.
            var flights:=5 if side=="L" else 6
            if B.flee_time(d)<B.first_escape_contact()+float(flights)*B.CYCLE*.5:lift=0.
            if lift>0.:
                var guide:=B.FLEE.position_track_interpolate(B.FLEE.find_track(NodePath("HighKnee"),Animation.TYPE_POSITION_3D),phase)
                thigh.quaternion=thigh.quaternion.slerp(Quaternion(Vector3.RIGHT,deg_to_rad(guide.x)),lift)
                knee.quaternion=knee.quaternion.slerp(Quaternion(Vector3.RIGHT,deg_to_rad(guide.y)),lift)
                boot.quaternion=boot.quaternion.slerp(Quaternion(Vector3.RIGHT,deg_to_rad(guide.z)),lift)
                Stops.leg(thigh,knee)
                Stops.euler(boot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)
    if support>.28 or (d>=50.638 and d<62.99):
        var soles:Dictionary=rig.equipment_handler.get_active_foot_heights()
        if soles.has("L") and soles.has("R"):
            var gap:float=minf(float(soles.L),float(soles.R))+rig.global_position.y-S.FLOOR
            # During take-off the long toe can dip under grade while the boot
            # rolls, even if neither sole is weighted. Only clear below-grade
            # samples then; never pull an airborne stride back to the ground.
            var weight:=1. if d>=50.638 and d<62.99 and gap<0. else smoothstep(.27,.93,support)
            rig.position.y-=clampf(gap,-.145,.07)*weight

func _plant_retreat(t:float)->void:
    var hip:=bones.Waist as Node3D
    var d:=S.remap(t,true)
    var turning:=d>=B.ESCAPE_CUE
    var e:=B.turn_clock(d)
    var first:=B.turn_first_contact()
    var into_run:=S.edge(e,first+1.17,first+1.44)
    var seat:=lerpf(.546,.609,S.edge(d,50.41,50.638))
    var pins:Dictionary={}
    var desired:Dictionary={}
    var hi:=.13
    var lo:=-.12
    for side:String in ["L","R"]:
        var pin:=B.flight_step(d,side=="L") if turning else B.backstep(t,side=="L")
        var ankle:=pin.origin.y
        desired[side]=ankle+S.FLOOR
        pin.origin.y+=S.FLOOR-float(sole_offset[side])
        pins[side]=pin
        var shin:=bones["LowerLeg_"+side] as Node3D
        var boot:=bones["Foot_"+side] as Node3D
        var offset:Vector3=(bones["Thigh_"+side] as Node3D).global_position-pin.origin
        var planar:=offset.x*offset.x+offset.z*offset.z
        # Both commanded lengths stay inside the same fixed-leg IK budget.
        # A swing yields before dragging the planted thigh to full reach.
        var support:=1.-S.edge(ankle,.008,.078)
        var long:=shin.position.length()+boot.position.length()-.056
        hi=minf(hi,sqrt(maxf(.095,long*long-planar))-offset.y+.04*(1.-support))
        var folded:=sqrt(maxf(.078,seat*seat-planar))-offset.y
        lo=maxf(lo,folded if not turning else folded*support-.10*(1.-support))
    # The loaded leg sets the height. Never raise the pelvis just because
    # the other boot asked for a high or short placement during its swing.
    hip.position.y+=clampf(maxf(lo,minf(0.,hi)),-.13,.11)
    var corrections:=4 if turning else 2
    for pass_id:int in corrections+1:
        for chain:Array in rig.get("_leg_hinge_constraints"):
            if bool(chain[6]):continue
            var boot:Node3D=chain[5]
            var side:="L" if boot.name==&"Foot_L" else "R"
            var pin:Transform3D=pins[side]
            if turning and float(desired[side])-S.FLOOR>.018:
                # Keep a short free-boot request away from the folded
                # D02 thigh singularity; don't alter a grounded contact.
                var joint:Vector3=(chain[0] as Node3D).global_position
                var delta:=joint-pin.origin
                var planar:=delta.x*delta.x+delta.z*delta.z
                var radius:=lerpf(.534,.585,S.edge(e,.661,.75))
                radius=lerpf(radius,.364,into_run)
                var depth:=sqrt(maxf(.078,radius*radius-planar))
                pin.origin.y=minf(pin.origin.y,joint.y-depth)
            rig._fit_hinge_ankle_goal(chain,pin,Quaternion.IDENTITY,Quaternion(Vector3.RIGHT,-1.))
            Stops.leg(chain[0],chain[1])
            boot.global_basis=pin.basis
            Stops.euler(boot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)
        if pass_id<corrections:
            var visible_sole:Dictionary=rig.equipment_handler.get_active_foot_heights()
            for side:String in pins:
                var pin:Transform3D=pins[side]
                var target:float=desired[side]
                var error:float=target-float(visible_sole.get(side,target))-rig.global_position.y
                var limit:=.071 if turning else .031
                # Same vertical correction at a settled support, but let
                # the airborne edge already use the chase solver's lift.
                var share:=1.-into_run*S.edge(target-S.FLOOR,.012,.055)
                pin.origin.y+=clampf(error,-limit,limit)*share
                pins[side]=pin

# D02 chase. Blender-authored toe arc and load transfer baked onto the
# original world contacts. This take already contains the sole clearance.
const D02_CHASE_FK:Animation=preload("res://opening/cinema/clips/D02_07C_GroundedTransfer.tres")
func _plant(t:float,metres:float,span:Array,route:RefCounted)->void:
    if route==null and t>=S.remap(50.638836508) and t<S.remap(59.84):
        rig.position.y=0.
        _play_keys(D02_CHASE_FK,Beats.performance_time(S.remap(t,true))-112.1,1.)
        return
    if route==null and t>=S.remap(47.095) and B.turn_clock(S.remap(t,true))<B.turn_first_contact()+B.CYCLE*2.53:
        _plant_retreat(t)
        return
    if route==null and B.entry_time(t):
        _plant_entry(t)
        return
    var goals:={}
    var in_jump:=t>S.JUMP_START and t<S.JUMP_END
    var airborne:=span.size()>6 or in_jump
    rig.position.y=wait_height*S.hold(t,82.22,82.84,89.05,89.68)
    bones.Waist.position.y-=B.preload_step(t)
    var drop:=0.
    for side in ["L","R"]:
        var left:bool=side=="L"
        var stance:Transform3D=return_feet.get(side,wait_frame[side]) if route else wait_frame[side]
        var goal:Transform3D=B.rest_frame(t,left,route,stance) if span.is_empty() else B.foot_frame(span,metres,left,route,stance)
        goal.origin.y+=S.FLOOR-float(sole_offset[side])
        # The shoe passes low beside the planted one while the left hip
        # shares the crouch. Preserve the original planted markers.
        if left and 71.21<t and t<71.39:
            var open_lift:=maxf(0.,goal.origin.y+float(sole_offset[side])-S.FLOOR)
            goal.origin.y-=minf(.027*S.hold(t,71.21,71.272,71.326,71.386),open_lift)
        goals[side]=goal
        var hip:=bones["Thigh_"+side] as Node3D
        var knee:=bones["LowerLeg_"+side] as Node3D
        var foot:=bones["Foot_"+side] as Node3D
        var reach:=knee.position.length()+foot.position.length()-.059
        var delta:=hip.global_position-goal.origin
        var limit:=sqrt(maxf(.06,reach*reach-delta.x*delta.x-delta.z*delta.z))
        var excess:=delta.y-limit
        # Swing clearance is not a second support constraint. Let the
        # locomotion solver fold the airborne leg within its length.
        var lift:=goal.origin.y+float(sole_offset[side])-S.FLOOR
        if span.size()>6 and lift>.000001:
            # The shin is longer than the thigh. Avoid folding through the
            # hinge's short-reach singularity on a low dive or the scoop.
            var ceiling:=maxf(.025,delta.y+lift-.388)
            var cap:=minf(ceiling*.46,.055)
            if lift>ceiling-cap:
                var limited:=ceiling-cap+cap*tanh((lift-ceiling+cap)/cap)
                goal.origin.y+=limited-lift
                goals[side]=goal
                lift=limited
        if lift<=.000001:airborne=false
        # The loaded pelvis must unload across the push-off, not snap up
        # when the rear contact passes the regular 12 mm gait cutoff.
        var unload:=S.hold(t,S.JUMP_START,S.JUMP_START+.024,S.JUMP_START+.09,S.JUMP_START+.15)
        var support_depth:=lerpf(.012,.095,unload)
        if excess>-.018 and lift<support_depth:
            var correction:=excess if excess>=.018 else pow(excess+.018,2.)/.072
            drop=maxf(drop,correction*(1.-smoothstep(0.,support_depth,lift)))
    if drop>0.:bones.Waist.position.y-=drop
    # A fixed foot must be reachable without reversing the thigh. When
    # a low movie pelvis draws it inside the knee's folding limit, raise
    # the pelvis over the contact; never drag the planted foot to it.
    var support_raise:=0.
    for side in ["L","R"]:
        var goal:Transform3D=goals[side]
        var hip:Node3D=bones["Thigh_"+side]
        var delta:=hip.global_position-goal.origin
        var lift:=goal.origin.y+float(sole_offset[side])-S.FLOOR
        var display_time:=S.remap(t,true)
        var clear_fold:=S.hold(display_time,61.43,61.67,70.42,70.78)
        var brace:=S.hold(display_time,62.82,63.04,64.04,64.33)
        var reach_floor:=lerpf(.55-.056*S.hold(t,9.5,10.46,14.22,14.85),.71-.094*brace,clear_fold)
        var work:=_keeper_bend(t)
        reach_floor=lerpf(reach_floor,.435,work)
        var min_depth:=maxf(lerpf(.34,.295,work),sqrt(maxf(0.,reach_floor*reach_floor-delta.x*delta.x-delta.z*delta.z)))
        var raise:=maxf(0.,min_depth-delta.y)
        support_raise=maxf(support_raise,raise*(1.-smoothstep(.004,.125,lift)))
    if support_raise>0.:bones.Waist.position.y+=support_raise
    for side in ["L","R"]:
        var goal:Transform3D=goals[side]
        var hip:Node3D=bones["Thigh_"+side]
        var delta:=hip.global_position-goal.origin
        var lift:=goal.origin.y+float(sole_offset[side])-S.FLOOR
        if lift>.001:
            var planar:=delta.x*delta.x+delta.z*delta.z
            var lower:=maxf(.28,sqrt(maxf(0.,.485*.485-planar)))
            var missing:=maxf(0.,lower-delta.y)*smoothstep(.001,.05,lift)
            goal.origin.y-=minf(lift,missing)
            goals[side]=goal
        rig._solve_v107_standard_foot(bones["Foot_"+side],goals[side])
        Stops.leg(bones["Thigh_"+side],bones["LowerLeg_"+side])
    rig._apply_standard_ankle_contact_pose(false)
    for side in ["L","R"]:
        # The shared sole solver can re-fit the thigh after the first
        # pass. The cinematic limits remain the last writer of the hinge.
        Stops.leg(bones["Thigh_"+side],bones["LowerLeg_"+side])
        var foot:=bones["Foot_"+side] as Node3D
        var goal:Transform3D=goals[side]
        var swing:=smoothstep(.004,.214,goal.origin.y+float(sole_offset[side])-S.FLOOR)
        foot.global_basis=goal.basis.orthonormalized() if in_jump else goal.basis.slerp(foot.global_basis.orthonormalized(),swing*.52)
        Stops.euler(foot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)
    # A running flight is not a grounding error. Resume the usual solve
    # on the first frame one of the two support windows closes.
    if not airborne:
        rig.equipment_handler.snap_grounded_sole_to_floor()
    elif in_jump and t<S.JUMP_START+.085:
        # The toe may still be on the wet deck as the ankle rolls off.
        # Correct only a measured undershoot, never force an aerial pin.
        var soles:Dictionary=rig.equipment_handler.get_active_foot_heights()
        if soles.has("L") and soles.has("R"):
            var gap:=minf(float(soles.L),float(soles.R))+rig.global_position.y-S.FLOOR
            rig.position.y+=maxf(-gap,0.)

func _play_keys(clip:Animation,time:float,weight:float)->void:
    for i in clip.get_track_count():
        if not clip.track_is_enabled(i):continue
        var path:=clip.track_get_path(i)
        var joint:=bones.get(str(path.get_name(path.get_name_count()-1))) as Node3D
        if not joint:continue
        if clip.track_get_type(i)==Animation.TYPE_POSITION_3D:
            joint.position=joint.position.lerp(clip.position_track_interpolate(i,time),weight)
        elif clip.track_get_type(i)==Animation.TYPE_ROTATION_3D:
            joint.quaternion=joint.quaternion.slerp(clip.rotation_track_interpolate(i,time),weight)

# Rescue exit only. Source cuts and Travel are deliberately still supplied
# by Blocking. These two local clips use projected seconds, so the long
# restart insert and the short boost are sampled on one continuous stride.
const RESCUE_DRIVE:Animation=preload("res://opening/cinema/clips/D02_RescueDrive.tres")
const PICK_THROUGH:Animation=preload("res://opening/viewer_1315/clips/D02_GirderSeizeDraw.tres")
const GIRDER_DRIVE_ACTING:Animation=preload("res://opening/viewer_1315/clips/D02_GirderDriveActing.tres")
const GIRDER_DRIVE_IN:=72.289
const GIRDER_DRIVE_OUT:=75.7352543
const SPRINT_BODY:Animation=preload("res://opening/cinema/clips/D02_RescueSprintBody.tres")
const SPRINT_LEGS:Animation=preload("res://opening/cinema/clips/D02_RescueSprintLegs.tres")
const STRIDE=preload("res://opening/cinema/rescue_stride.gd")
const LONG_STRIDE:Animation=preload("res://opening/cinema/clips/D02_RescueLongStride.tres")
const SPRINT_IN:=71.659828114365
# R313.1 baked these offsets against its screening tempo. Keep the take
# clock fixed: changing the edit must not move a boot relative to its root.
const SPRINT_TAKE_CLOCK:=[
    [71.51,71.72,.226], [71.72,71.94,.184], [71.94,72.03,.091],
    [72.03,72.13,.3650512820512479], [72.13,72.55,2.899615384615424],
    [72.55,S.RESCUE_PUSH_VIEW,1.321*(S.RESCUE_PUSH_VIEW-72.55)/(S.JUMP_START-72.55)],
]
static func _sprint_take_time(t:float)->float:
    var result:=t-SPRINT_IN
    for row in SPRINT_TAKE_CLOCK:
        var a:float=row[0]
        var b:float=row[1]
        result+=(float(row[2])-(b-a))*(clampf(inverse_lerp(a,b,t),0.,1.)-clampf(inverse_lerp(a,b,SPRINT_IN),0.,1.))
    return result

const SPRINT_SEAT:=74.293922+1.4413323 # ArcFlight F16, incoming left plant

const NOTICE_DAMAGE:Animation=preload("res://opening/cinema/clips/D02_NoticeDamage.tres")

static func _damage_study(t:float)->float:
    # Start in the reverse insert, finish underneath the nudge approach.
    # The two hand contacts and the following repair take remain untouched.
    return S.hold(t,31.345,31.363,31.435,31.451)

static func _vent_read(t:float)->float:
    return S.hold(t,31.365,31.384,31.430,31.447)

# The former reaction cut is gone. Only the approach to the two
# existing taps is eased; it follows a close-up of the loose cable.
# x/y are scene/actor offsets, z tangents in scene seconds. The catch-up
# keys distribute the existing hand/arm travel rather than accelerating
# a long idle prefix through the reach. Both actual taps remain on the old clock.
const NOTICE_REACH_CLOCK := [
    Vector3(0.00000000,0.00000000,0.0000000),
    Vector3(0.00100000,0.00304784,4.3499294),
    Vector3(0.00200000,0.01064224,8.7124116),
    Vector3(0.00300000,0.02085866,5.0118574),
    Vector3(0.00400000,0.02417902,2.9225913),
    Vector3(0.00500000,0.02678895,2.5857804),
    Vector3(0.00600000,0.02935103,2.3106902),
    Vector3(0.00700000,0.03145525,2.1775381),
    Vector3(0.00800000,0.03371139,2.2777325),
    Vector3(0.00900000,0.03601114,2.0670852),
    Vector3(0.01000000,0.03788831,1.7179670),
    Vector3(0.01100000,0.03947197,1.6024091),
    Vector3(0.01200000,0.04109358,1.6460394),
    Vector3(0.01300000,0.04276479,1.7021034),
    Vector3(0.01400000,0.04449895,1.8790500),
    Vector3(0.01500000,0.04654931,2.4045749),
    Vector3(0.01600000,0.04945605,2.0949789),
    Vector3(0.01700000,0.05109369,1.4816415),
    Vector3(0.01800000,0.05244647,1.4306092),
    Vector3(0.01900000,0.05396441,2.0238563),
    Vector3(0.02000000,0.05700000,1.0000000),
]

static func _notice_actor_clock(t:float)->float:
    if t<=31.390 or t>=31.451:return t
    if t<31.398:
        var u:=(t-31.390)/.008
        # Integral of a decreasing cubic: slope 1 at entry and 0 at hold.
        return 31.390+.008*(u-u*u*u+.5*u*u*u*u)
    if t<=31.431:return 31.394
    var local:=t-31.431
    for i in range(1,NOTICE_REACH_CLOCK.size()):
        var b:Vector3=NOTICE_REACH_CLOCK[i]
        if local>b.x:continue
        var a:Vector3=NOTICE_REACH_CLOCK[i-1]
        var d:=b.x-a.x
        var z:=clampf((local-a.x)/d,0.,1.)
        var z2:=z*z
        var z3:=z2*z
        return 31.394+(2.*z3-3.*z2+1.)*a.y+(z3-2.*z2+z)*d*a.z+(-2.*z3+3.*z2)*b.y+(z3-z2)*d*b.z
    return t

const SCRAP_APPROACH:Animation=preload("res://opening/cinema/clips/D02_ScrapApproach.tres")

func _joint_pose(t: float, moving: Vector2, weight: float, span:Array, route:RefCounted) -> void:
    if route==null and t>SPRINT_IN and t<SPRINT_SEAT:
        var sprint_at:=_sprint_take_time(t)
        player.rotation=Vector3.ZERO
        rig.position=Vector3.ZERO
        # From F0 the whole upper body, including the grip, belongs to
        # ArcFlight. Only the leg tracks bridge its first two steps.
        if t<74.293922:_play_keys(SPRINT_BODY,sprint_at,1.)
        else:_play_keys(B.FLIGHT,t-74.293922,1.)
        _play_keys(SPRINT_LEGS,sprint_at,1.)
        return
    if route==null and t>=74.293922 and t<77.21667:
        player.rotation=Vector3.ZERO
        rig.position=Vector3.ZERO
        _play_keys(B.FLIGHT,t-74.293922,1.)
        return
    if route==null and t>=71.087456 and t<72.141334:
        player.rotation=Vector3.ZERO
        rig.position=Vector3.ZERO
        _play_keys(B.OUTRUN,t-71.087456,1.)
        return
    if route==null and t>=72.03 and t<S.JUMP_START:
        # The authored absolute route is parallel to -Z. All changes in
        # bearing (including the last stride) are inside its pelvis track.
        player.rotation=Vector3.ZERO
        rig.position=Vector3.ZERO
        _play_keys(B.RETURN,t-72.03,1.)
        return
    if route==null and t>66. and t<69.:
        var rise_clock:=S.remap(t,true)-64.3116666667
        if rise_clock>=0. and rise_clock<.95:
            # One support transfer: no procedural foot chaser or pose overlay.
            var frame:=NodePath("Transfer")
            var at:=RESOLVE.position_track_interpolate(RESOLVE.find_track(frame,Animation.TYPE_POSITION_3D),rise_clock)
            var yaw:=RESOLVE.rotation_track_interpolate(RESOLVE.find_track(frame,Animation.TYPE_ROTATION_3D),rise_clock)
            player.global_transform=Transform3D(Basis(yaw),at)
            rig.position.y=0.
            _play_keys(RESOLVE,rise_clock,1.)
            for leg in ["L","R"]:
                Stops.leg(bones["Thigh_"+leg],bones["LowerLeg_"+leg])
                Stops.euler(bones["Foot_"+leg],Stops.ANKLE_MIN,Stops.ANKLE_MAX)
            return
    # A single editable performance owns the last push, flight, catch and
    # compression. Do not fit a second pair of feet underneath the keys.
    if route==null and t>64.7 and t<65.87:
        var pass_at:=S.remap(t,true)-62.13
        if pass_at>=0. and pass_at<=.932:
            var root_path:=NodePath("Crossing")
            var lift_stage:=DIVE.position_track_interpolate(DIVE.find_track(root_path,Animation.TYPE_POSITION_3D),pass_at)
            var turn_stage:=DIVE.rotation_track_interpolate(DIVE.find_track(root_path,Animation.TYPE_ROTATION_3D),pass_at)
            player.global_transform=Transform3D(Basis(turn_stage),lift_stage)
            rig.position.y=0.
            _play_keys(DIVE,pass_at,1.)
            for leg in ["L","R"]:
                Stops.leg(bones["Thigh_"+leg],bones["LowerLeg_"+leg])
                Stops.euler(bones["Foot_"+leg],Stops.ANKLE_MIN,Stops.ANKLE_MAX)
            return
    var settle := S.hold(t,4.02,5.68,7.43,8.48)
    var lower:=Beats.refuge_key(0,t)
    var focus_key:=Beats.refuge_key(1,t)
    var duck:=clampf(lower.x/.38,0.,1.)
    var cover:=S.hold(t,8.55,8.92,14.80,15.55)
    var meet:=0.
    var track_bend:=_keeper_bend(t)
    var service := S.hold(t,31.11,32.19,34.99,35.24) if not Beats.among_scraps(t) else 0.
    var rest := S.hold(t,35.,36.96,42.8,44.7)
    var cycle:=moving.x*float(span[3])/float(span[2]) if not span.is_empty() else 0.
    var limp := (1.0-S.edge(t,29.49,30.83))*(.35+.65*moving.y)*(.5+.5*sin(cycle*TAU))
    var fear := S.hold(t,43.13,45.29,52.74,54.71)
    var display:=S.remap(t,true)
    if 16.5<=t and t<30.9:limp=0.0
    var repair_return := .559*S.edge(t,93.071,94.14)
    var lean := settle*.8+meet+service+.83*repair_return
    var crouch := lower.x+.14*rest+.12*fear+.29*lean+.036*limp
    var gait := moving.y
    var waist := bones["Waist"] as Node3D
    var chest := bones["Chest"] as Node3D
    var neck := bones["Head"] as Node3D
    var upper := bones["UpperArm_R"] as Node3D
    var fore := bones["Forearm_R"] as Node3D
    var hand := bones["Hand_R"] as Node3D
    waist.rotation.y += deg_to_rad(13.)*weight*(1.-gait)
    waist.position += Vector3(.05*lean-.026*limp,-crouch+.049*(1.-gait),-.11*lean+lower.z)*weight
    chest.rotation.x -= deg_to_rad(44.*lean+19.*duck+4.*fear+6.*limp+2.7*rest)*weight
    chest.rotation.y += deg_to_rad(17.-10.*gait-6.*service)*weight
    chest.rotation.z += deg_to_rad(5.*limp+2.*duck)*weight
    if track_bend>0.:
        var dip:=Vector3(-.248,-.243,-.398)
        # A little more room at the hip for the same hand with the iron.
        dip+=Vector3(-.055,0.,.055)*S.hold(t,32.99,33.069,TrackWork.TACK_OUT,33.793)
        waist.position+=player.global_basis.orthonormalized().inverse()*dip*track_bend
        var trunk:=bones.Torso as Node3D
        var b:=trunk.global_basis.orthonormalized()
        var lean_up:=Vector3(.15,.558,-.816).normalized()
        var leaned:=Basis(Quaternion(b.y,lean_up))*b
        trunk.global_basis=b.slerp(leaned,track_bend)
        if route==null:
            # Counter the knee-side load through the abdomen, preserving
            # connected hip/rib pivots and the two floor marks.
            var hold_load:=S.hold(t,32.415,32.455,32.772,32.802)
            var swinging:=1.-S.hold(t,32.498,32.533,32.709,32.741)
            var rib:=Vector3(1.2,10.8,9.0).lerp(Vector3(20.0,42.0,2.0),swinging)*deg_to_rad(hold_load)
            trunk.global_basis=Basis(Vector3.BACK,rib.x)*Basis(Vector3.UP,rib.y)*Basis(Vector3.RIGHT,rib.z)*trunk.global_basis
        var shoulder_right:=Vector3(.84,-.352,.409).normalized()
        var rib_up:=Vector3(.22,.435,-.874).slide(shoulder_right).normalized()
        var rib_bend:=Basis(shoulder_right,rib_up,shoulder_right.cross(rib_up))
        chest.global_basis=chest.global_basis.orthonormalized().slerp(rib_bend,track_bend)
        if route==null and KeeperHand.weight_transfer(t)>0.:
            # Shift the loaded shoulder into the push instead of rotating
            # the wrist around the sleeve. The existing shoe marks stay pinned.
            var pressure:=KeeperHand.weight_transfer(t)
            waist.position+=player.global_basis.orthonormalized().inverse()*KeeperHand.HIP_LOAD*pressure
            var tilt:=KeeperHand.CHEST_LOAD*deg_to_rad(pressure)
            chest.global_basis=Basis(Vector3.BACK,tilt.x)*Basis(Vector3.UP,tilt.y)*Basis(Vector3.RIGHT,tilt.z)*chest.global_basis

    # Seat the shoulder over the table before the small push. Keep both
    # soles planted by feeding the load through the existing leg solve.
    var pass_weight:=0.
    if pass_weight>0.:
        waist.position+=Vector3(.008,0.,-.016)*pass_weight
        chest.global_basis=Basis(Vector3.BACK,-.298*pass_weight)*Basis(Vector3.RIGHT,-.115*pass_weight)*chest.global_basis
    var study := S.hold(t,.0,1.82,7.49,8.39)+S.hold(t,18.38,19.66,22.4,23.64)
    var glance := -21.*S.hold(t,1.03,2.8,3.14,4.88)+21.*S.hold(t,7.59,8.32,9.37,10.49)
    glance += lerpf(-33.,31.,S.edge(t,10.45,14.32))*duck
    glance += -19.*S.hold(t,16.54,17.27,18.44,19.52)-23.*S.hold(t,35.,37.,39.4,41.74)
    neck.rotation.y += deg_to_rad(glance-24.*(1.-gait))*weight
    neck.rotation.x += deg_to_rad(-21.*study+7.*lean+16.*fear+9.*duck-14.*rest)*weight
    if t>=95.25:
        var ease:=S.edge(t,95.25,95.73)
        var shoulder:=bones.Shoulder_R as Node3D
        shoulder.rotation.z-=deg_to_rad(8.)*ease
        waist.position.y-=.024*ease
        chest.rotation.z+=deg_to_rad(3.6)*ease
        neck.rotation.x+=deg_to_rad(5.)*ease
    if t>=7.72 and t<9.06:
        # Read the disturbance once, body still, before turning to take cover.
        var see:=S.hold(t,7.94,8.43,8.67,9.06)
        var source:=B.salvage(maxf(8.12,t))
        var direction:=source-neck.global_position
        direction.y=2.1
        var glance_down:=Basis.looking_at(Vector3(.13,-.66,-1.))
        var source_gaze:=glance_down.slerp(Basis.looking_at(direction),see)
        var isolate:=S.hold(t,7.72,8.0,8.66,9.08)
        neck.global_basis=neck.global_basis.orthonormalized().slerp(source_gaze,isolate)
    # Lead with the torso a little so the optics can stay level.
    if t>4.3 and t<9.36:
        var study_table:=S.hold(t,4.31,4.87,8.47,9.35)
        var search:=S.hold(t,6.47,7.17,7.65,8.42)
        var scan_yaw:=-5.*S.edge(t,6.69,7.11)+11.*S.edge(t,7.20,7.72)-22.*S.edge(t,7.73,8.17)+16.*S.edge(t,8.40,8.75)
        var upright:=chest.global_basis.orthonormalized().get_euler()
        upright.z*=1.-study_table
        upright.x+=deg_to_rad(31.*search)
        upright.y+=deg_to_rad(scan_yaw)
        chest.global_basis=Basis.from_euler(upright)
    if cover>0.:
        var heading:=player.global_basis.get_euler().y
        var torso_dir:=Basis.from_euler(Vector3(deg_to_rad(focus_key.x),heading+deg_to_rad(focus_key.y),0.))
        chest.global_basis=chest.global_basis.orthonormalized().slerp(torso_dir,cover)
        var shadow:=S.hold(t,9.75,10.58,14.20,14.82)
        waist.rotation.y=lerp_angle(waist.rotation.y,0.,cover)
        waist.position.z=lerpf(waist.position.z,.169,shadow)
        waist.position.y=lerpf(waist.position.y,.665,shadow)
        bones.Torso.rotation.x-=deg_to_rad(38.)*shadow
        torso_dir=Basis.from_euler(Vector3(deg_to_rad(focus_key.x-14.*shadow),heading+deg_to_rad(focus_key.y),0.))
        # Re-apply the chest direction after the counter-rotation of the pelvis.
        chest.global_basis=chest.global_basis.orthonormalized().slerp(torso_dir,cover)
    var arm_mix := weight*(1.-.72*gait)
    var sway := sin(cycle*TAU)*gait
    var reach_angle:=11.+34.*lean+11.*duck+16.*fear
    var shoulder_q := Basis.from_euler(Vector3(deg_to_rad(reach_angle+25.*sway),0.,-1.36))
    var fore_q := Basis.from_euler(Vector3(deg_to_rad(16.+29.*service+14.*sway),0.,-1.39))
    upper.global_basis = upper.global_basis.slerp(player.global_basis*shoulder_q,arm_mix)
    fore.global_basis = fore.global_basis.slerp(player.global_basis*fore_q,arm_mix)
    hand.quaternion = hand.quaternion.slerp(Quaternion.IDENTITY,arm_mix*.73)
    if (t>=7.08 and t<10.7) or (t>=16.50 and t<25.) or (t>=41.6 and t<56.1):
        var away:=S.edge(t,16.50,17.09) if t<25. and t>=16.5 else S.hold(t,7.08,7.66,9.4,10.7)+S.hold(t,41.6,42.35,54.36,56.1)
        upper.global_basis=Basis(player.global_basis.z,.32*away)*upper.global_basis
        fore.global_basis=Basis(player.global_basis.z,.19*away)*fore.global_basis
    if t>9.72 and t<14.88:
        var brace_weight:=S.hold(t,9.72,10.58,14.157,14.88)
        var knuckle:=player.to_global(Vector3(.477,.639,-.181))
        _wrist(knuckle,hand.global_basis,player.global_basis*Vector3(.67,-.74,.63),brace_weight,.97)
    if route==null and 47.022<=display and display<50.57:
        # Load transfer remains on the measured support foot. The named
        # upper-body take supplies the acting over these planted contacts.
        var load:=B.retreat_weight(display)
        waist.position+=Vector3(.017*load.x,-.015*load.y,.025*load.z)
        waist.rotation_degrees.y-=5.8*load.x
    if t>=94.15:
        # Her aid has already stopped. The half-failed light doesn't
        # reassure her; her shoulders only drop when it stays lit.
        var wait_light:=S.hold(t,94.32,94.54,95.13,95.64)
        var realise:=S.hold(t,95.18,95.55,96.17,96.81)
        neck.rotation_degrees.x+=-8.*wait_light+9.*realise
        chest.rotation_degrees.x+=7.*realise
        upper.rotation_degrees.z-=7.*realise
    # The keyed sequence owns the rig on stage. Only evaluate incoming
    # and outgoing poses for the short cross-fades at the cut boundaries.
    var rescue_mix:=S.hold(display,74.50,74.81,77.38,77.55)
    if rescue_mix<1. and display>=70.94 and display<78.48:_rescue_body(display,cycle,gait)
    if rescue_mix>0.:
        if rescue_mix<1.:_draw_cut(display)
        _play_keys(B.RESCUE_CLIP,display-B.RESCUE_START,rescue_mix)
    if display>71.91 and display<73.43:
        var gaze:=neck.global_basis.orthonormalized()
        var drive:=S.hold(display,71.91,72.090,72.95,73.43)
        _play_keys(DRIVE_CLIP,fposmod(cycle,1.)*DRIVE_CLIP.length,drive)
        neck.global_basis=gaze
    if t>=52.43 and t<58.:
        var e:=B.turn_clock(display)
        # Keep the existing support and running phase continuous. The
        # primary head, chest and arm timing at the pivot is now keyed.
        var take_weight:=S.hold(e,.004,.145,.253,.351)
        var push:=S.hold(e,.297,.475,.655,.932)
        var flight:=S.hold(display,50.703,50.84,54.2,55.4)
        waist.position+=Vector3(.011*take_weight,-.029*take_weight-.009*push-.05*flight,.022*push)
    # Two quick contacts before the reaction, then return to the existing
    # close-up pose without changing its lens or dwell.
    if B.hurry_at(display):_play_keys(B.HURRY,display-B.HURRY_START,1.)
    elif display>=RESPONSE_BODY_IN and display<RESPONSE_BODY_END:_play_keys(RESPONSE_BODY,display-RESPONSE_BODY_IN,1.)
    if display>=61.29 and display<70.94:
        _play_keys(B.COVER,display-61.29,1.)
        if display>63.03 and display<63.88:
            var take_time:=Beats.performance_time(display)-Beats.performance_time(63.03)
            _play_keys(BREATH_CLIP,take_time,S.hold(display,63.03,63.092,63.827,63.88))
    if display>=B.RUN_START and display<=62.49:
        var take:=S.hold(display,B.RUN_START,50.84,62.124,62.49)
        var running_clock:=B.flee_time(display)
        _play_keys(B.FLEE,fposmod(running_clock,B.CYCLE),take)
        var drive_key:=B.FLEE.find_track(NodePath("LaunchLoad"),Animation.TYPE_POSITION_3D)
        var thrust:=B.FLEE.position_track_interpolate(drive_key,clampf(running_clock-B.flee_launch(),0.,B.CYCLE))*take
        bones.Torso.rotation.x+=deg_to_rad(thrust.x)*.97
        bones.Waist.rotation.x+=deg_to_rad(thrust.x)*.03
        bones.Neck.rotation.x-=.61*deg_to_rad(thrust.x)
        bones.Waist.position+=Vector3(0.,thrust.y*.38,thrust.z)
    if 70.65<=display and display<70.94:
        # Pick up the release pose before the reverse cut. Preserve the
        # actual neck spacing instead of bending the visor into the collar.
        var prep:=S.edge(display,70.65,70.878)
        for path:NodePath in [NodePath("Waist/Torso/Chest/Neck"),NodePath("Waist/Torso/Chest/Neck/Head")]:
            var node:=bones[str(path.get_name(path.get_name_count()-1))] as Node3D
            var id:=Rescue.OPEN_CLIP.find_track(path,Animation.TYPE_ROTATION_3D)
            node.quaternion=node.quaternion.slerp(Rescue.OPEN_CLIP.rotation_track_interpolate(id,0.),prep)
    if 70.94<=display and display<=72.074:
        var read:=1.-S.edge(display,72.008,72.064)
        _play_keys(Rescue.OPEN_CLIP,display-70.94,read)
    if 17.1<=t and t<28.1:
        _play_keys(Beats.EXCHANGE,t,S.hold(t,17.1,17.305,27.56,28.10))
    if Beats.among_scraps(t):
        var incline:=Beats.signal_key(0,t)
        var shin_seek:=S.edge(t,31.381,31.427)
        var bridge:=S.hold(t,31.408,31.450,31.476,31.514)
        waist.position=Vector3(incline.y,.928+incline.x-.029*bridge,-.031*shin_seek-.087*bridge)
        waist.rotation=Vector3(0.,-.018*shin_seek+.115*bridge,0.)
        bones.Torso.rotation=Vector3(deg_to_rad(incline.z*.45),.0,.0)
        chest.rotation=Vector3(deg_to_rad(incline.z*.55-4.5*bridge),-.023-.060*shin_seek+.245*bridge,0.)
        var read:=_damage_study(t) if route==null else 0.
        if read>0.:
            var lean_at:=t-31.345
            var pelvis_key:=NOTICE_DAMAGE.position_track_interpolate(0,lean_at)
            var articulation:=NOTICE_DAMAGE.position_track_interpolate(1,lean_at)
            # 'Damage' is a brief head-led read, not a new approach.
            # Leave both floor marks and the actor root to their existing owner.
            waist.position=waist.position.lerp(pelvis_key,read)
            waist.rotation.y=lerp_angle(waist.rotation.y,deg_to_rad(articulation.y),read)
            bones.Torso.rotation.x=lerp_angle(bones.Torso.rotation.x,deg_to_rad(articulation.x*.45),read)
            chest.rotation.x=lerp_angle(chest.rotation.x,deg_to_rad(articulation.x*.55),read)
            chest.rotation.y=lerp_angle(chest.rotation.y,deg_to_rad(articulation.z),read)
            # Angle the chest with the look rather than forcing the mask
            # down into the collar. Keep the original two neck sockets.
            var vent:=_vent_read(t)
            chest.basis=chest.basis*Basis.from_euler(Vector3(-.2007,-.1047,-.0873)*vent)
        # Ease the arm into its own space before the nudge.
        upper.global_basis=player.global_basis*Basis.from_euler(Vector3(.21,.03,-1.293))
        fore.basis=Basis(Vector3.UP,.386)
        hand.basis=Basis.IDENTITY
        # Keep the resting forearm outside the hip shell. The shoulder
        # opens only until the pre-existing hand reach takes ownership.
        if route==null and t>=31.16 and t<31.55:
            var elbow_room:=1.-S.hold(t,31.414,31.425,31.516,31.53)
            upper.global_basis=Basis(player.global_basis.z.normalized(),deg_to_rad(4.05)*elbow_room)*upper.global_basis
    if t>=Beats.RELEASE and t<35.:
        # The floor owns the iron already. Blend out the crouch instead of
        # snapping the shoulder up while the fingers are still nearby.
        _play_keys(B.LEAVE,Beats.spent_time(t),S.edge(t,Beats.RELEASE,34.222))
    if route==null and t<4.8:
        # The authored take owns the visible approach. Keep the same
        # ground pins, then hand off to the original table join; do not
        # skip the later per-frame hand reset on a backward seek.
        _play_keys(SCRAP_APPROACH,t,1.-S.edge(t,4.42,4.80))
    if route==null and t>=82.84 and t<=89.05:
        _ground_wait()
    elif route==null or t>S.END:
        _plant(t,moving.x,span,route)
    if route==null and display>76.12 and display<77.06:
        _play_keys(AIR,display-76.12,1.-S.edge(display,76.81,77.06))
        for side in ["L","R"]:
            Stops.leg(bones["Thigh_"+side],bones["LowerLeg_"+side])
            Stops.euler(bones["Foot_"+side],Stops.ANKLE_MIN,Stops.ANKLE_MAX)
    _relax_plate(display)
    if route==null and display>=35. and display<43.341:
        var sitting:=1.-S.edge(display,43.011,43.341)
        _play_keys(CANOPY,display-35.,sitting)
        rig.position.y*=1.-sitting
        for side in ["L","R"]:
            Stops.leg(bones["Thigh_"+side],bones["LowerLeg_"+side])
            Stops.euler(bones["Foot_"+side],Stops.ANKLE_MIN,Stops.ANKLE_MAX)
        if display>42.252:
            var soles:Dictionary=rig.equipment_handler.get_active_foot_heights()
            if soles.has("L") and soles.has("R"):
                var gap:float=minf(float(soles.L),float(soles.R))+rig.global_position.y-S.FLOOR
                rig.position.y-=gap
    if route==null and display>=62.63 and display<64.71:
        # A single three-point support take owns the pelvis, legs AND planted
        # hand. Do not ground it a second time to the support foot alone.
        var land:=S.hold(display,62.63,63.015,64.434,64.71)
        _play_keys(REFUGE,display-62.63,land)
        rig.position.y*=1.-land
        for side in ["L","R"]:
            Stops.leg(bones["Thigh_"+side],bones["LowerLeg_"+side])
            Stops.euler(bones["Foot_"+side],Stops.ANKLE_MIN,Stops.ANKLE_MAX)
        if land<.9999:
            var mark:=B.entry_foot(display,true,wait_frame.L)
            if display>=64.434:
                var axis:=smoothstep(64.523,64.705,display)
                mark=mark.interpolate_with(B.turn_mark(display,true),axis)
                mark.origin.y+=.042*pow(maxf(0.,sin(PI*axis)),1.1)
            mark.origin.y+=S.FLOOR-float(sole_offset.L)
            var reach_dir:=mark.origin-(bones.Thigh_L as Node3D).global_position
            if display<63. and reach_dir.length()<.457:
                mark.origin=(bones.Thigh_L as Node3D).global_position+reach_dir.normalized()*.457
            for chain:Array in rig.get("_leg_hinge_constraints"):
                var boot:=chain[5] as Node3D
                if boot.name!=&"Foot_L" or bool(chain[6]):continue
                rig._fit_hinge_ankle_goal(chain,mark,Quaternion.IDENTITY,Quaternion(Vector3.RIGHT,-1.35))
                Stops.leg(chain[0],chain[1])
                boot.global_basis=mark.basis
                Stops.euler(boot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)
            var soles:Dictionary=rig.equipment_handler.get_active_foot_heights()
            if soles.has("L") and soles.has("R"):
                var gap:float=minf(float(soles.L),float(soles.R))+rig.global_position.y-S.FLOOR
                rig.position.y-=clampf(gap,-.205 if display<63.01 else -.14,.027)
    # Match the raised sill, deck and the two heavier threshold plates.
    if display>62.068 and display<72.038:
        rig.position.y+=.0046*S.hold(display,62.068,62.153,71.992,72.038)
        rig.position.y+=.00735*S.hold(display,62.114,62.151,62.311,62.398)
        rig.position.y+=.00035*S.hold(display,62.53,62.62,65.20,65.31)
        rig.position.y+=.00255*S.hold(display,70.979,71.013,71.979,72.024)
    if not B.hurry_at(display) and rescue_mix<=0. and display>=73.34 and display<82.96:_draw_cut(display)
    # Aim the fingers along the tabletop towards the part, not vertically
    # into the bench. Sera holds the reach until the scrap has fallen.
    if not is_instance_valid(pickup_hand):
        for piece: MeshInstance3D in hand.find_children("*","MeshInstance3D",false,false):
            if piece.visible and piece.get_blend_shape_count()>0:
                pickup_hand=piece
                pickup_hand.set_meta("sera_outline_sync_morph",true)
                break
    if _has_pickup_morph():
        var let_go:=S.hold(t,34.051,34.099,34.252,34.657)
        pickup_hand.set_blend_shape_value(0,S.hold(t,4.88,5.41,7.06,7.78)+let_go)
    if t>=4.99 and t<8.0:
        # Reflex first, then purposeful searching. Solve the hand last so
        # the reflex does not become a hand-withdrawal.
        var tick:=S.hold(t,5.045,5.095,5.12,5.28)
        chest.rotation.x+=deg_to_rad(4.4*tick)

    if route==null:EarlyAct.chest(t,chest)
    if t>=4.82 and (t<=EarlyAct.RELEASE_IN if route==null else t<7.94):
        var attempt:=S.hold(t,4.82,5.12,7.06,7.78)
        var forward:=Vector3(.10,-.29,-.952).normalized()
        var dorsal:=Vector3.UP.slide(forward).normalized()
        var palm:=Basis(forward,dorsal,forward.cross(dorsal))
        _wrist(Beats.hand_goal(t)+Vector3(.067,0.,0.)*S.edge(t,6.38,6.69),palm,Vector3(.85,.05,.47),attempt)
    if route==null:EarlyAct.retract(t,upper,fore,hand)
    if Beats.among_scraps(t):
        var beat:=Beats.signal_key(2,t)
        var high:=Vector3(.024+.257*S.hold(t,31.418,31.433,31.440,31.451)+.293*S.edge(t,31.474,31.489),1.207+beat.y,-11.083)
        high.x+=beat.z*.23
        var facing:=Vector3(-1.,-.04,.041).normalized()
        var top:=Vector3.UP.slide(facing).normalized()
        var fingers:=Basis(facing,top,facing.cross(top))
        _wrist(high,fingers,Vector3(.046,-.385,-.92),beat.x)
        if _has_pickup_morph():pickup_hand.set_blend_shape_value(0,beat.x*.815)
    elif 31.55<=t and t<34.646:
        var touch:=Beats.SHOP_HAND
        var aim:=Basis(touch.rotation_track_interpolate(1,t))
        var palm:=touch.position_track_interpolate(0,t)
        # Line up below the torn upper lip before pressing the plate home.
        # Read the real grab offset and keep the final keyed wrist and elbow.
        if t>32.13 and t<Beats.LOCK_B:
            var seat_y:=Beats.CRATE_SEAT.y-(aim*Beats.PANEL_GRASP.origin).y
            palm.y=lerpf(palm.y,seat_y,S.edge(t,32.13,32.286))
        # Close the fingers around the tool without moving the welded seam.
        var close:=S.hold(t,32.69,Beats.GET_B,Beats.SET_DOWN,34.211)
        palm+=aim*(Beats.IRON_GRASP.origin-seated_iron().origin)*close
        _wrist(palm,aim,touch.position_track_interpolate(2,t),1.-S.edge(t,34.541,34.646))

    shin_target = (bones["LowerLeg_L"] as Node3D).to_global(Vector3(0,-.324,-.17))
    grip_world = hand.to_global(GRIP)

# SC09B–11A2. Work in display seconds; use the original D02 joints and
# the same world-space sole locks as the rest of the film. The upper body
# chooses the support geometry first, the arm solves after the feet.
const GRIP := Vector3(.134,-.10925,.04)
const PICK_IRON := Vector3(0.45513447,0.22650000,15.48436025)
const IMPACT_LIP_IN_HAND := Vector3(.264,-.10925,-.880)
const TAKE := 72.18
const HIT := 76.55
const PALM_X := .24776

func _rescue_body(d:float,cycle:float,gait:float)->void:
    var w:=S.hold(d,61.29,61.59,77.78,78.48)
    if w<=0.:return
    var dive:=S.hold(d,61.31,61.775,62.35,62.99)
    var bound:=S.hold(d,61.59,62.,62.19,62.53)
    var dip:=S.hold(d,63.02,63.49,63.68,63.94)
    var launch:=S.hold(d,71.53,71.92,72.005,72.082)
    var brace_hand:=S.hold(d,62.68,63.02,64.05,64.36)
    var take_hand:=S.hold(d,73.58,73.90,73.965,74.23)
    var plant:=S.edge(d,62.29,63.02)*(1.-.72*S.edge(d,63.88,64.17)-.28*S.edge(d,64.44,64.83))
    var startle:=S.hold(d,63.88,64.17,64.44,64.83)
    var pivot:=S.hold(d,64.50,64.75,64.89,65.34)
    var peer:=S.hold(d,64.48,64.93,70.16,71.15)
    var push:=S.hold(d,70.94,71.23,71.56,71.98)
    var rush:=S.hold(d,71.49,71.9,74.70,75.22)
    var scoop:=S.hold(d,73.43,73.9,73.923,74.36)
    var wind:=S.hold(d,74.83,75.76,75.90,76.52)
    var blow:=S.hold(d,76.07,76.55,76.62,77.13)
    var watch:=S.hold(d,76.78,77.3,77.58,78.3)
    var check:=S.edge(d,65.54,66.09)-S.edge(d,66.23,66.94)
    var find:=S.hold(d,66.23,66.94,70.68,71.19)
    var lift:=S.hold(d,68.86,70.61,70.78,71.38)
    var pulse:=gait*sin(TAU*cycle)
    var rise:=gait*cos(2.*TAU*cycle)
    var lean:=plant+scoop
    var sprint:=gait*(S.hold(d,61.29,61.49,62.30,62.84)+S.hold(d,71.51,72.03,74.70,75.02))
    var waist:=bones.Waist as Node3D
    var torso:=bones.Torso as Node3D
    var chest:=bones.Chest as Node3D
    var head:=bones.Head as Node3D
    var hd:=player.global_basis.orthonormalized()
    var pos:=Vector3(.021*pulse,.847-.023*rise,-.04*gait)
    pos+=Vector3(.009,-.175,-.08)*dive+Vector3(0.,-.125,-.015)*peer
    pos.z-=.13*bound
    pos.y+=sprint*(.045-.061*rise) + .113*S.hold(d,61.52,62.08,62.48,62.83)
    pos.z-=.056*sprint
    pos+=Vector3(0.,-.097,-.202)*launch
    pos+=Vector3(.053,-.044,-.019)*push+Vector3(0.,-.045,-.023)*rush
    pos+=Vector3(-.038,-.086,.027)*wind+Vector3(.067,.016,.061)*blow
    pos=pos.lerp(Vector3(.036,.644,-.058) if d>70. else Vector3(.011,.54-.01*dip,-.032),lean)
    var base_pitch:=lerpf(-6.-8.*gait-25.*dive-11.*launch-5.*peer-8.*rush-6.*sprint,-42.,lean)
    var mid_pitch:=lerpf(-13.-9.*gait-36.*dive-15.*launch-10.*peer-11.*rush-8.*sprint,-63.,lean)
    var tilt:=lerpf(-19.-12.*gait-39.*dive-16.*launch-6.*peer-14.*rush-7.*sprint-9.*wind+11.*blow,-75.,lean)
    var race:=S.hold(d,71.93,72.07,72.53,73.22)
    pos.y-=.023*race
    pos.y+=.023*rise*race
    pos.z+=.051*race
    base_pitch+=13.*race
    mid_pitch+=20.*race
    tilt+=24.*race
    var rush_out:=S.hold(d,72.54,72.95,73.42,73.83)
    base_pitch+=10.*rush_out
    mid_pitch+=10.*rush_out
    # Widen the seam between stomach armour and the loaded right shank
    # during the low pickup; do not move the floor marker or arm pivots.
    var scoop_room:=S.hold(d,73.40,73.67,74.31,74.69)
    base_pitch+=7.*scoop_room
    mid_pitch+=16.*scoop_room
    var yaw:=lerpf((6.+6.*sprint)*pulse-9.*dive+20.*pivot-9.*find+6.*push-36.*wind+22.*blow,0.,lean)
    var bank:=lerpf(2.*pulse-11.*dive+6.*pivot-7.*push-8.*wind+13.*blow,-27.,lean)
    # Load into a low plant, uncoil from the hips, then absorb the landing.
    var load_leg:=S.hold(d,75.76,76.025,76.09,S.JUMP_START+.12)
    var coil_air:=S.hold(d,75.57,76.14,76.22,76.57)
    var drive_air:=S.hold(d,76.21,76.56,76.77,77.14)
    var shock:=S.hold(d,S.JUMP_END,77.15,77.19,77.40)
    var shake:=S.hold(d,63.17,63.40,63.78,63.98)
    var shake_phase:=sin((d-63.17)*30.4)
    pos.x+=.057*take_hand+.008*shake*shake_phase
    bank+=2.2*shake*shake_phase
    tilt+=1.4*shake*sin((d-63.17)*32.6+.56)
    pos.z+=.030*take_hand
    base_pitch-=34.*brace_hand
    mid_pitch-=28.*brace_hand
    tilt-=32.*brace_hand+14.*take_hand
    pos.y-=.099*load_leg+.115*shock
    pos.z-=.082*drive_air
    tilt+=8.*coil_air-19.*drive_air-11.*shock
    mid_pitch+=5.*coil_air-10.*drive_air
    yaw+=-12.*coil_air+25.*drive_air
    bank+=-3.*coil_air-2.*drive_air
    var run_in:=S.hold(d,61.285,61.39,62.52,62.925)
    if run_in>0.:
        var footfall:=B.entry_stride(d)
        var brake:=S.edge(d,62.38,62.88)
        var landing:=S.hold(d,62.395,62.46,62.49,62.61)
        var run_pos:=Vector3(.020*footfall,.833-.111*brake-.058*landing+.020*absf(footfall),-.102+.064*brake)
        pos=pos.lerp(run_pos,run_in)
        base_pitch=lerpf(base_pitch,-17.-8.*brake,run_in)
        mid_pitch=lerpf(mid_pitch,-32.-8.*brake,run_in)
        tilt=lerpf(tilt,-40.-8.*brake,run_in)
        bank=lerpf(bank,4.8*footfall-4.*brake,run_in)
        yaw=lerpf(yaw,7.*footfall,run_in)
    var bat_mix:=S.hold(d,74.88,75.72,76.79,77.635)
    var bat:=_bat_turn(d)
    var hip_yaw:=lerpf(.19*yaw,bat.x+22.,bat_mix)
    hip_yaw*=1.-.62*S.hold(d,76.79,77.04,77.27,77.65)
    var abdomen_yaw:=lerpf(.5*yaw,bat.y+22.,bat_mix)
    var high_line:=S.hold(d,75.18,75.86,76.23,76.49)
    var chest_yaw:=lerpf(yaw,bat.z+22.,bat_mix)+23.*high_line
    abdomen_yaw+=11.*high_line
    # Ease the abdomen between the hip and shoulder instead of driving
    # the remains of the twist only into the lumbar joint on landing.
    abdomen_yaw=lerpf(abdomen_yaw,lerpf(hip_yaw,chest_yaw,.51),S.hold(d,76.62,76.94,77.18,77.46))
    var hip_basis:=Basis.from_euler(Vector3(deg_to_rad(base_pitch),deg_to_rad(hip_yaw),0.))
    var mid_basis:=Basis.from_euler(Vector3(deg_to_rad(mid_pitch),deg_to_rad(abdomen_yaw),0.))
    var top_basis:=Basis(Vector3.UP,deg_to_rad(chest_yaw))*Basis(Vector3.BACK,deg_to_rad(bank))*Basis(Vector3.RIGHT,deg_to_rad(tilt))
    waist.position=waist.position.lerp(pos,w)
    waist.basis=waist.basis.orthonormalized().slerp(hip_basis,w)
    torso.basis=torso.basis.orthonormalized().slerp(hip_basis.inverse()*mid_basis,w)
    chest.basis=chest.basis.orthonormalized().slerp(mid_basis.inverse()*top_basis,w)
    # The visor finds the missing companion first. The chest and supporting
    # feet are deliberately late; no reverse glance until after landing.
    var look:=71.*S.hold(d,64.44,64.69,64.76,65.34)+23.*check-10.*find-29.*wind-29.*blow-25.*watch
    var down:=-9.-27.*dive-13.*launch-7.*check-4.*find+13.*lift-16.*watch+7.*blow
    down=lerpf(down,-64. if d>70. else -82.,lean)
    down+=26.*startle-5.5*dip
    var gaze:=Basis.from_euler(Vector3(deg_to_rad(down),deg_to_rad(look),deg_to_rad(.26*bank)))
    head.global_basis=head.global_basis.orthonormalized().slerp(hd*gaze,w)

# 11A3–11B: the earlier two-step approach remains owned by HURRY.
# These separate takes lock the listening hold, then lead into the guard.
const RESPONSE_APPROACH_LOOK_IN := 77.72
const RESPONSE_LOOK_IN := 78.42
const RESPONSE_BODY_IN := B.HURRY_END
# End of the existing BleedDown right-arm take (77.21667 + 2.0806629).
const RESPONSE_GRIP_IN := 79.2973329
const RESPONSE_BODY_END := 82.75
const RESPONSE_END := 82.96
const RESPONSE_BODY:Animation=preload("res://opening/cinema/clips/D02_RescueResponseBody.tres")
const RESPONSE_APPROACH_LOOK:Animation=preload("res://opening/cinema/clips/D02_RescueApproachLook.tres")
const RESPONSE_LOOK:Animation=preload("res://opening/cinema/clips/D02_RescueResponseLook.tres")
const RESPONSE_GRIP:Animation=preload("res://opening/cinema/clips/D02_RescueResponseGrip.tres")

func _look_after_crate(t:float)->void:
    if t<77.72 or t>=82.90 or not is_instance_valid(sensor):return
    var head:=bones.Head as Node3D
    var sk:=partner.get_meta("sera_crate_rig") as Skeleton3D
    var lit:=sensor.to_global(sensor.mesh.get_aabb().get_center())
    if sensor_joint>=0:lit=sk.to_global(sk.get_bone_global_pose(sensor_joint)*sensor_local)
    # Sightline starts at the centre of D02's visor, not the neck pivot.
    var sight:=lit-head.global_position
    var live:=B.salvage(t)+Vector3.UP*2.22-head.global_position
    var read:=Basis.looking_at(sight,Vector3.UP)*Basis(Vector3.RIGHT,-asin(clampf(.120/sight.length(),0.,.85)))
    var look:=Basis.looking_at(live,Vector3.UP)*Basis(Vector3.RIGHT,-asin(clampf(.120/live.length(),0.,.85)))
    var notice:=S.edge(t,80.14,80.89)
    var target:=read.slerp(look,notice)
    var blend:=S.hold(t,77.72,78.42,82.17,82.90)
    var local:=head.get_parent_node_3d().global_basis.orthonormalized().inverse()*target
    head.quaternion=head.quaternion.slerp(local.get_rotation_quaternion(),blend)

# Articulated shell clearance, not a neck stretch or new game constraint.
# The original D02 neck seat remains 36.4 mm. Clamping in joint space
# alone lets the chin enter the collar during a turn under deep flexion.
# A rigid visor communicates attention through a level edge, not a
# human quizzical cant. Solve the final film-space look after reseating.
const EarlyAct=preload("res://opening/cinema/early_acting.gd")

func _survey(t:float)->void:
    var engage:=S.hold(t,4.29,4.85,8.57,9.36)
    if 8.57<=t and t<=16.5:
        var mark:=Beats.refuge_key(1,t)
        var angle:Vector3=bones.Chest.global_rotation
        var pitch0:=minf(angle.x+deg_to_rad(29.),deg_to_rad(mark.z-9.*S.hold(t,9.75,10.58,14.20,14.82)))
        var start:=1.-S.edge(t,8.57,8.87)
        var aim0:=angle.y+deg_to_rad(-14.*start)
        bones.Head.global_basis=Basis.from_euler(Vector3(lerpf(pitch0,angle.x+deg_to_rad(8.8),start),aim0,0.))
        return
    if engage<=.00001:return
    var face:=bones.Head as Node3D
    var thorax:=(bones.Chest as Node3D).global_basis.orthonormalized().get_euler()
    var yaw:=thorax.y
    var pitch:=thorax.x
    var tick:=S.hold(t,5.044,5.11,5.13,5.30)
    var lift:=S.edge(t,6.39,6.97)
    yaw+=deg_to_rad(4.-16.*S.edge(t,6.62,7.03)+22.*S.edge(t,7.19,7.64)-24.*S.edge(t,7.79,8.39))
    pitch+=deg_to_rad(2.+2.6*tick+6.8*lift)
    var level:=Basis.from_euler(Vector3(pitch,yaw,0.))
    face.global_basis=face.global_basis.orthonormalized().slerp(level,engage)

func _clear_visor(t:float)->void:
    if (t<16.5 or t>=25.) and (t<71.02 or t>=81.79):return
    var head:=bones.Head as Node3D
    var chest:=bones.Chest as Node3D
    var frame:=chest.global_basis.orthonormalized()
    var rel:=(frame.inverse()*head.global_basis.orthonormalized()).get_euler()
    var steady:=S.hold(t,78.52,78.76,80.17,80.36)
    var limit:=Vector3(.176+.03*steady,.82,.051+.097*steady)
    # R2's rising light bar changes the look target in this cue only.
    # Keep the visor behind the tested collar clearance, without
    # moving the neck socket or carrying the lookup into the next cut.
    limit.x+=.126*S.hold(t,78.82,79.13,79.735,80.01)
    var swing:=rel.clamp(Vector3(-.119 if t<=20.85 else -.02,-limit.y,-limit.z),limit)
    var wt:=S.edge(t,16.5,17.09) if t<25. else S.hold(t,71.02,71.55,81.37,81.79)
    if t>=77.32:wt*=S.edge(t,77.32,77.44)
    head.global_basis=head.global_basis.orthonormalized().slerp(frame*Basis.from_euler(swing),wt)


# Shoulder and forearm are local +X links. Bend in the elbow plane, never
# scale the mesh or displace a joint. World pin and pole are deterministic
# even on the first frame after a backwards seek.
func _split_face_plate()->void:
    # Carry the actual irregular ochre face clipped out of the D02 repair
    # kit. No crossfade, resizing, or replacement on the fastening frame.
    plate=repair.get_node_or_null("HandCarried") as Node3D
    if plate:
        for n:Node3D in repair.find_children("*","MeshInstance3D",true,false):
            if not plate.is_ancestor_of(n):straps.append(n)
        return
    var sources:=repair.find_children("*","MeshInstance3D",true,false)
    plate=Node3D.new()
    plate.name="HandCarried"
    repair.add_child(plate)
    for part:MeshInstance3D in sources:
        if not part.mesh or part.mesh.get_surface_count()!=1:continue
        var data:=part.mesh.surface_get_arrays(0)
        var vs:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
        var ids:PackedInt32Array=data[Mesh.ARRAY_INDEX]
        var face:=PackedInt32Array()
        var rim:=PackedInt32Array()
        var local:=repair.global_transform.affine_inverse()*part.global_transform
        if ids.is_empty():
            for i in vs.size():ids.append(i)
        for i in range(0,ids.size(),3):
            var a:=local*vs[ids[i]]
            var b:=local*vs[ids[i+1]]
            var c:=local*vs[ids[i+2]]
            var front:=maxf(a.z,maxf(b.z,c.z))<-.13
            var take:=face if front else rim
            for j in 3:take.append(ids[i+j])
        var mat:=part.mesh.surface_get_material(0)
        if not face.is_empty():
            var moving:=MeshInstance3D.new()
            moving.name=str(part.name)+"_Carried"
            moving.material_override=part.material_override
            var layer:=ArrayMesh.new()
            data[Mesh.ARRAY_INDEX]=face
            layer.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
            layer.surface_set_material(0,mat)
            moving.mesh=layer
            plate.add_child(moving)
            moving.transform=local
        if rim.is_empty():
            part.visible=false
            part.mesh=null
        else:
            var stay:=ArrayMesh.new()
            data[Mesh.ARRAY_INDEX]=rim
            stay.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
            stay.surface_set_material(0,mat)
            part.mesh=stay
            straps.append(part)

# Solve the elbow to the centre of the grip, including the fixed fist offset.
# Never twist the wrist to compensate for a tool crossing the lens.
# Film only: lateral roller door and the first strides, sampled from the same clock.
# Keep both link lengths and use a shared hinge plane. The wrist follows the
# forearm instead of a camera-facing hand orientation.
func _door_arm(goal:Vector3,pole:Vector3,blend:float,palm:float)->void:
    if blend<.0001:return
    var u:Node3D=bones.UpperArm_R
    var e:Node3D=bones.Forearm_R
    var h:Node3D=bones.Hand_R
    var ub:=u.global_basis.orthonormalized()
    var eb:=e.global_basis.orthonormalized()
    var hb:=h.global_basis.orthonormalized()
    var axis:Vector3=(goal-u.global_position).normalized()
    var a:=e.position.length()
    var b:=h.position.length()
    var dst:=clampf(goal.distance_to(u.global_position),.19,a+b-.019)
    var adj:=(a*a-b*b+dst*dst)/(2.*dst)
    var elbow:=axis*adj+pole.slide(axis).normalized()*sqrt(maxf(.00001,a*a-adj*adj))
    var ray:=elbow.normalized()
    var fore:Vector3=(axis*dst-elbow).normalized()
    var hinge:=ray.cross(fore).normalized()
    # Stable anatomical branch: positive cross is the original D02 right elbow hinge.
    var useg:=Basis(ray,hinge,ray.cross(hinge))
    var eseg:=Basis(fore,hinge,fore.cross(hinge))
    # Digits follow the extension of the forearm, never hang vertically
    # from a sideways shoulder. Only a small bend brings the palm to the lip.
    var into:=Vector3(.19,.05,-.981).normalized()
    var arc:=acos(clampf(fore.dot(into),-1.,1.))
    var digits:=fore.slerp(into,minf(1.,deg_to_rad(12.)/maxf(.001,arc))*palm).normalized()
    var dorsal:=Vector3(-1.,.18,.0).slide(digits).normalized()
    # Never spin the hand to put its palm at the mark; bring the ulnar edge
    # of the existing gauntlet up against the lip. Distribute limited twist.
    var base_n:=eseg.y.slide(digits).normalized()
    var twist:=.31*palm
    var n:=base_n.rotated(digits,twist).normalized()
    u.global_basis=ub.slerp(useg,blend)
    e.global_basis=eb.slerp(eseg,blend)
    h.global_basis=hb.slerp(Basis(digits,n,digits.cross(n)),blend)

# Cache only actual hull support vertices of this pose's D02 hand shell.
# This is film-local and never touches the imported model or battle rig.
var _door_shell_cache:Dictionary={}
func _door_shell()->PackedVector3Array:
    if not is_instance_valid(kneel_hand) or kneel_hand.mesh==null:return PackedVector3Array()
    var id:=kneel_hand.mesh.get_instance_id()
    if _door_shell_cache.has(id):return _door_shell_cache[id]
    var src:PackedVector3Array=kneel_hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    var points:=PackedVector3Array()
    var unique:Dictionary={}
    for p:Vector3 in src:unique[(kneel_hand.transform*p).snapped(Vector3.ONE*.000025)]=true
    var raw:=PackedVector3Array(unique.keys())
    for ix in range(-2,3):
        for iy in range(-2,3):
            for iz in range(-2,3):
                if maxi(absi(ix),maxi(absi(iy),absi(iz)))!=2:continue
                var v:=Vector3(ix,iy,iz)
                var high:float=-1e5
                var w:=Vector3.ZERO
                for q:Vector3 in raw:
                    var pr:=q.dot(v)
                    if pr>high:
                        high=pr
                        w=q
                if not points.has(w):points.append(w)
    _door_shell_cache[id]=points
    return points

func _edge_sample(g:Vector3,p:Vector3,verts:PackedVector3Array)->Vector2:
    _door_arm(g,p,1.,1.)
    var xf:Transform3D=bones.Hand_R.global_transform
    var high:float=-100.
    for pt:Vector3 in verts:high=maxf(high,(xf*pt).x)
    var z:=0.
    var mass:=0.
    for pt:Vector3 in verts:
        var w:=xf*pt
        var weight:=exp((w.x-high)*170.)
        z+=w.z*weight
        mass+=weight
    return Vector2(high,z/maxf(mass,.00001))

func _contact_goal(g:Vector3,p:Vector3,lip:Vector2)->Vector3:
    var verts:=_door_shell()
    if not verts.size():return g
    for _i in 5:
        var base:=_edge_sample(g,p,verts)
        var err:=lip-base
        if err.length()<.00045:break
        var jx:=(_edge_sample(g+Vector3(.002,0.,0.),p,verts)-base)/.002
        var jz:=(_edge_sample(g+Vector3(.0,0.,.002),p,verts)-base)/.002
        var det:=jx.cross(jz)
        var delta:=Vector2(err.cross(jz)/det,jx.cross(err)/det) if absf(det)>.10 else err
        delta=delta.limit_length(.07)
        g+=Vector3(delta.x,0.,delta.y)*.93
    return g

# A single head-on exit stride, keyed in SCREEN seconds. Boot placements are
# in set space; the traveller's moving root may not drag a loaded sole.
func _exit_path(time:float,marks:Array)->Vector3:
    for i:int in range(marks.size()-1):
        var a:Vector4=marks[i]
        var b:Vector4=marks[i+1]
        if time>b.x:continue
        var p0:Vector4=marks[maxi(0,i-1)]
        var p3:Vector4=marks[mini(marks.size()-1,i+2)]
        var pa:=Vector3(a.y,a.z,a.w)
        var pb:=Vector3(b.y,b.z,b.w)
        var ma:=(pb-Vector3(p0.y,p0.z,p0.w))*(b.x-a.x)/maxf(.001,b.x-p0.x)
        var mb:=(Vector3(p3.y,p3.z,p3.w)-pa)*(b.x-a.x)/maxf(.001,p3.x-a.x)
        var u:=clampf((time-a.x)/(b.x-a.x),0.,1.)
        return pa*(2.*u*u*u-3.*u*u+1.)+ma*(u*u*u-2.*u*u+u)+pb*(-2.*u*u*u+3.*u*u)+mb*(u*u*u-u*u)
    var last:Vector4=marks.back()
    return Vector3(last.y,last.z,last.w)

func _exit_launch(t:float)->void:
    if t<=71.4322 or t>=72.133:return
    var s:=Beats.performance_time(t)
    var w:=S.hold(s,132.492,132.65,133.46,133.81)
    if w<=.00001:return
    var waist:Node3D=bones.Waist
    var torso:Node3D=bones.Chest
    var feet:Dictionary={"R":bones.Foot_R.global_transform,"L":bones.Foot_L.global_transform}
    var runup:=[Vector4(132.49,.071,.845,18.419),Vector4(132.60,.053,.836,18.300),Vector4(132.76,.020,.852,18.092),Vector4(132.92,-.008,.880,17.824),Vector4(133.06,-.015,.859,17.592),Vector4(133.22,.004,.867,17.292),Vector4(133.38,.031,.886,16.979),Vector4(133.53,.041,.889,16.735),Vector4(133.81,.038,.846,16.51)]
    waist.global_position=waist.global_position.lerp(_exit_path(s,runup),w)
    # Load the support foot, then carry the pelvis beyond it. These are
    # local performance keys, not a faster clock or a different root path.
    var drive_keys:=[Vector4(132.505,0.,0.,0.),Vector4(132.600,-.022,-.034,.13),
        Vector4(132.708,-.038,-.083,.31),Vector4(132.824,-.027,-.102,.35),
        Vector4(132.942,-.021,-.096,.33),Vector4(133.043,-.049,-.082,.31),
        Vector4(133.130,-.041,-.075,.28),Vector4(133.253,-.026,-.058,.22),
        Vector4(133.352,-.011,-.033,.10),Vector4(133.431,0.,0.,0.)]
    var driven:=_exit_path(s,drive_keys)
    waist.global_position+=Vector3(0.,driven.x,driven.y)
    var lean:=S.hold(s,132.50,132.73,133.14,133.75)
    # Forward from the pelvis, out through the opening, not a side tilt.
    var cb:=torso.global_basis.orthonormalized()
    var q:=cb.get_rotation_quaternion()
    var angles:=cb.get_euler()
    # A runner counter-rotates the shoulders a little over the planted
    # foot. The previous take carried too much of the door-facing yaw.
    # Keep the chest pitch and ground forces, not the broad side turn.
    var counter:=[Vector4(132.49,-.07,0.,0.),Vector4(132.61,-.14,0.,0.),
        Vector4(132.75,-.238,0.,0.),Vector4(132.87,-.183,0.,0.),
        Vector4(133.00,-.035,0.,0.),Vector4(133.16,.084,0.,0.),
        Vector4(133.28,.035,0.,0.),Vector4(133.47,-.12,0.,0.),
        Vector4(133.65,-.087,0.,0.),Vector4(133.81,0.,0.,0.)]
    var weight:=.72*S.hold(s,132.535,132.70,133.52,133.80)
    var natural_yaw:=lerp_angle(angles.y,_exit_path(s,counter).x,weight)
    var run_pose:=(Basis(Vector3.RIGHT,-.20)*Basis(Vector3.UP,angles.y)).get_rotation_quaternion()
    var tilted:=Basis(q.slerp(run_pose,.72*lean))
    torso.global_basis=Basis(Vector3.UP,natural_yaw-angles.y)*tilted
    # Move the ribcage through its spine, not only the torso mesh angle.
    # Eyes continue scanning the line of travel rather than nodding with the hull.
    if driven.z>0.:
        var visor:Node3D=bones.Head
        var gaze:=visor.global_basis
        var spine:Node3D=bones.Torso
        spine.global_basis=Basis(Vector3.RIGHT,-driven.z)*spine.global_basis
        torso.global_basis=Basis(Vector3.RIGHT,-driven.z*.14)*torso.global_basis
        visor.global_basis=gaze
    for chain:Array in rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        var boot:Node3D=chain[5]
        var right:=boot.name==&"Foot_R"
        var side:="R" if right else "L"
        var old:Transform3D=feet[side]
        var z:=0.
        var y:=0.
        var lift:float
        var footx:float
        var rest_y:=S.FLOOR-float(sole_offset[side])
        if right:
            var u:=clampf((s-132.59)/(133.008-132.59),0.,1.)
            var mix:=smoothstep(0.,1.,u)
            z=lerpf(18.58,17.38,mix)
            footx=lerpf(old.origin.x,runup[0].y+.20,mix*.7)
            lift=.167*pow(sin(PI*u),1.38)
            var toe:=S.edge(s,133.32,133.53)
            z-=.155*toe
            lift+=.140*toe
        else:
            var u:=clampf((s-132.92)/(133.398-132.92),0.,1.)
            var mix:=smoothstep(0.,1.,u)
            z=lerpf(17.98,16.66,mix)
            footx=lerpf(old.origin.x,-.15,mix*.45)
            lift=.187*pow(sin(PI*u),1.20)
        y=rest_y+lift
        var goal:=old
        goal.origin=old.origin.lerp(Vector3(footx,y,z),w)
        var flat:=Basis(Vector3.UP,old.basis.get_euler().y*.42).get_rotation_quaternion()
        goal.basis=Basis(old.basis.orthonormalized().get_rotation_quaternion().slerp(flat,.78*w))
        rig._fit_hinge_ankle_goal(chain,goal,Quaternion.IDENTITY,Quaternion(Vector3.RIGHT,-1.))
        boot.global_basis=goal.basis
        Stops.leg(chain[0],chain[1])
        Stops.euler(boot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)

    _exit_arm_recovery(s)

# Palm contact is authored separately. As the fingers leave the edge, the
# elbow leads a quick recovery into the plane of travel; the fist follows.
# There is no prolonged arm-out pose during acceleration.
func _exit_arm_recovery(s:float)->void:
    var u:Node3D=bones.UpperArm_R
    var e:Node3D=bones.Forearm_R
    var h:Node3D=bones.Hand_R
    # For the first rear drive, keep the elbow open just enough for the
    # shoulder shell without asking the wrist to clear the body by twisting.
    var marks:=[Vector4(132.478,.98,1.65,.111),Vector4(132.586,1.12,1.66,.109),
        Vector4(132.687,1.208,1.721,.104),Vector4(132.790,.961,1.746,.111),
        Vector4(132.916,.432,1.80,.123),Vector4(133.034,-.32,1.64,.119),
        Vector4(133.144,-.61,1.49,.108),Vector4(133.254,-.48,1.59,.11),
        Vector4(133.420,.32,1.85,.115),Vector4(133.535,.74,1.97,.115),
        Vector4(133.625,.72,1.86,.118),Vector4(133.722,.37,1.68,.121),
        Vector4(133.81,.03,1.53,.121)]
    var k:=_exit_path(s,marks)
    # Keep the forceful door push and rear elbow drive. On the first
    # return stride the hand passes by the hip instead of pumping to the chest.
    var compact:=S.hold(s,132.865,133.106,133.190,133.480)
    k.x+=.35*compact
    k.y-=.53*compact
    var aa:=u.global_basis.orthonormalized()
    var ab:=e.global_basis.orthonormalized()
    var ah:=h.global_basis.orthonormalized()
    # Anchor at the measured last frame of physical palm contact. Blend
    # elbow and wrist locally so they cannot counter-turn independently.
    if s<132.685:
        aa=Basis(Vector3(.9649,-.2582,.0478),Vector3(.2412,.9436,.2269),Vector3(-.1037,-.2074,.9727)).orthonormalized()
        ab=Basis(Vector3(.8783,-.1128,-.4646),Vector3(.2412,.9436,.2269),Vector3(.4128,-.3114,.8559)).orthonormalized()
        ah=Basis(Vector3(.7662,-.0788,-.6378),Vector3(.4331,.7965,.4219),Vector3(.4747,-.5995,.6444)).orthonormalized()
    var spread:=k.z+.041*S.hold(s,132.645,132.705,132.757,132.875)
    var radius:=sqrt(maxf(.001,e.position.length_squared()-spread*spread))
    var dir:=Vector3(spread,-radius*cos(k.x),radius*sin(k.x)).normalized()
    var flex:=k.x-k.y
    var fore:=Vector3(.08,-cos(flex),sin(flex)).normalized()
    var pin:=dir.cross(fore).normalized()
    var front_u:=Basis(dir,pin,dir.cross(pin)).orthonormalized()
    var front_e:=Basis(fore,pin,fore.cross(pin)).orthonormalized()
    var front_h:=front_e*Basis(Vector3.RIGHT,.16)
    # Preserve the impulse at the moving door, not at the elbow after the
    # hand leaves. Ramp the recovery through toe-off; no hard acceleration
    # step at the first free frame. Match the original before the pickup.
    var recover:=S.edge(s,132.481,132.685)
    var w:=recover*(1.-S.edge(s,133.60,133.81))
    if s<132.685:
        # Lead with the elbow as a point on the arm sphere. A full-basis
        # interpolation swings the hinge with it and momentarily drops it.
        var from:=Vector2(aa.x.x,aa.x.z).normalized()
        var to:=Vector2(dir.x,dir.z).normalized()
        var horizontal:=from.slerp(to,w).normalized()
        var lift:=lerpf(aa.x.y,dir.y,w)+.075*sin(PI*w)
        var norm:=sqrt(maxf(.001,1.-lift*lift))
        var ru:=Vector3(horizontal.x*norm,lift,horizontal.y*norm).normalized()
        var re:=ab.x.slerp(fore,w).normalized()
        var ax:=ru.cross(re).normalized()
        u.global_basis=Basis(ru,ax,ru.cross(ax)).orthonormalized()
        e.global_basis=Basis(re,ax,re.cross(ax)).orthonormalized()
        h.global_basis=e.global_basis*(ab.inverse()*ah).slerp(front_e.inverse()*front_h,w)
    else:
        u.global_basis=aa.slerp(front_u,w)
        e.global_basis=u.global_basis*(aa.inverse()*ab).slerp(front_u.inverse()*front_e,w)
        h.global_basis=e.global_basis*(ab.inverse()*ah).slerp(front_e.inverse()*front_h,w)

func _door_and_first_steps(t:float)->void:
    if t<=70.94 or t>=72.64:return
    var contact:=S.hold(t,70.96,71.082,71.4322,71.73)
    var running:=S.hold(t,71.45,71.56,71.989,72.119)
    var side_step:=S.hold(t,70.94,71.172,71.415,71.807)
    var waist:Node3D=bones.Waist
    var upper:Node3D=bones.Chest
    var rboot:Node3D=bones.Foot_R
    var lboot:Node3D=bones.Foot_L
    var feet={"R":rboot.global_transform,"L":lboot.global_transform}
    var set_press:=S.hold(t,71.14,71.247,71.265,71.395)
    var impulse:=S.hold(t,71.265,71.427,71.435,71.70)
    player.position.x-=.083*side_step-.028*impulse
    player.position.z+=.244*side_step*(1.-S.edge(t,71.30,71.40))-.030*set_press
    player.position.y-=.042*impulse
    var lower:=S.hold(t,71.56,71.81,72.54,72.64)
    if contact>.0 or running>.0:
        # Square the shoulder with the edge before the weight leaves
        # the rear foot. Waist shift is subtle enough not to shift a planted shoe.
        upper.rotate_object_local(Vector3.UP,.20*contact)
        upper.rotate_object_local(Vector3.RIGHT,-.09*running)
        upper.rotate_object_local(Vector3.BACK,-.035*contact-.078*impulse)
        var g:=Vector3(Rescue.door_x(minf(t,71.4322))-.040,.985+.052*impulse,18.218)
        var prep:=1.-S.edge(t,71.09,71.21)
        g+=Vector3(.10,-.05,.135)*prep
        var pole:=Vector3(.77,-.75,2.30)
        var release:=S.edge(t,71.4322,71.73)
        if t<=71.4322 and (t<71.19 or t>71.35):
            _relax_plate(t)
            var ou:Basis=bones.UpperArm_R.global_basis
            var oe:Basis=bones.Forearm_R.global_basis
            var oh:Basis=bones.Hand_R.global_basis
            var lip:=Vector2(Rescue.door_x(minf(t,71.4322))-.002-.065*prep,18.11+.162*prep)
            g=_contact_goal(g-Vector3(.09,.0,.0),pole,lip)
            bones.UpperArm_R.global_basis=ou
            bones.Forearm_R.global_basis=oe
            bones.Hand_R.global_basis=oh
        var clav:Node3D=bones.UpperArm_R
        var phase:=clampf((lboot.global_position.z-rboot.global_position.z)*2.4,-1.,1.)
        var pump:=clav.global_position+Vector3(.225,-.204,.120*phase-.09)
        _door_arm(g.lerp(pump,release),pole.lerp(Vector3(.66,-.82,.44),release),S.hold(t,70.96,71.082,71.989,72.119),1.-release)
        # Once released, the shoulder must no longer try to pin its wrist behind
        # a departing torso. Follow the authored takeoff with a continuous release.
        # These orthonormal anchor frames are from the actually fitted final contact.
        if t>71.4322 and t<71.745:
            var alpha:=S.edge(t,71.4322,71.725)
            var rr:Node3D=bones.UpperArm_R
            var re:Node3D=bones.Forearm_R
            var rh:Node3D=bones.Hand_R
            _door_arm(pump,Vector3(.66,-.82,.44),1.,0.)
            var ug:=rr.global_basis.orthonormalized()
            var eg:=re.global_basis.orthonormalized()
            var hg:=rh.global_basis.orthonormalized()
            var ua:Basis=Basis(Vector3(0.9649,-0.2582,0.0478),Vector3(0.2412,0.9436,0.2269),Vector3(-0.1037,-0.2074,0.9727)).orthonormalized()
            var ea:Basis=Basis(Vector3(0.8783,-0.1128,-0.4646),Vector3(0.2412,0.9436,0.2269),Vector3(0.4128,-0.3114,0.8559)).orthonormalized()
            var ha:Basis=Basis(Vector3(0.7662,-0.0788,-0.6378),Vector3(0.4331,0.7965,0.4219),Vector3(0.4747,-0.5995,0.6444)).orthonormalized()
            rr.global_basis=ua.slerp(ug,alpha)
            re.global_basis=rr.global_basis*(ua.inverse()*ea).slerp(ug.inverse()*eg,alpha)
            rh.global_basis=re.global_basis*(ea.inverse()*ha).slerp(eg.inverse()*hg,alpha)
    if lower<=.0 and side_step<=.00001:return
    # Keep every original support foot in place. Only the moving boot follows
    # a lower arc; do not shorten the route or change the tool pickup.
    for chain:Array in rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        var boot:Node3D=chain[5]
        var side:="L" if boot.name==&"Foot_L" else "R"
        var goal:Transform3D=feet[side]
        var rise:=maxf(0.,goal.origin.y-(S.FLOOR-float(sole_offset[side])))
        var w:=smoothstep(.12,.32,rise)*lower
        if w<.0001 and side_step<.0001:continue
        goal.origin.y-=minf(.225,.46*rise)*w
        var oldq:=goal.basis.orthonormalized().get_rotation_quaternion()
        var forward:=Basis(Vector3.UP,goal.basis.get_euler().y*.40)
        goal.basis=Basis(oldq.slerp(forward.get_rotation_quaternion(),.44*w))
        rig._fit_hinge_ankle_goal(chain,goal,Quaternion.IDENTITY,Quaternion(Vector3.RIGHT,-1.))
        boot.global_basis=goal.basis
        Stops.leg(chain[0],chain[1])
        Stops.euler(boot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)

func _wrist(goal:Vector3,attitude:Basis,pole:Vector3,w:float,free:float=0.)->void:
    if w<=0.:return
    var upper:=bones.UpperArm_R as Node3D
    var fore:=bones.Forearm_R as Node3D
    var hand:=bones.Hand_R as Node3D
    var prior_arm:=upper.global_basis.orthonormalized()
    var prior_fore:=fore.global_basis.orthonormalized()
    var prior_hand:=hand.global_basis.orthonormalized()
    var v:=goal-upper.global_position
    var axis:=v.normalized()
    var l1:=fore.position.length()
    var l2:=hand.position.length()
    var reach:=clampf(v.length(),absf(l1-l2)+.001,l1+l2-.0008)
    var along:=(l1*l1-l2*l2+reach*reach)/(2.*reach)
    var outward:=pole.slide(axis).normalized()
    var elbow:=axis*along+outward*sqrt(maxf(.00001,l1*l1-along*along))
    var a:=elbow.normalized()
    var b:=(axis*reach-elbow).normalized()
    var hinge:=a.cross(b).normalized()
    var upper_basis:=Basis(a,hinge,a.cross(hinge))
    var fore_basis:=Basis(b,hinge,b.cross(hinge))
    upper.global_basis=prior_arm.slerp(upper_basis,w)
    fore.global_basis=prior_fore.slerp(fore_basis,w)
    hand.global_basis=prior_hand.slerp(attitude.slerp(fore_basis,free),w)

# Hip and abdomen lead; the arm follows the thorax around an open arc.
static func _bat_turn(t:float)->Vector3:
    var wind:=S.edge(t,75.14,75.99)
    var hips:=S.stride(t,76.07,76.61,.46)
    var abdomen:=S.stride(t,76.15,76.70,.45)
    var chest:=S.stride(t,76.20,76.76,.42)
    return Vector3(-23.*wind+61.*hips,-38.*wind+97.*abdomen,-55.*wind+126.*chest)

const ROW_1 := [
    [74.5500000,0.0172203,-0.1615632,-0.3402008,0.9262096,0.6800000,-0.3300001,-0.0000000,0.0000000],
    [74.7000000,0.0545905,-0.0788790,-0.2121539,0.9725167,0.6249712,-0.1761998,0.1158696,0.0191149],
    [74.8600000,0.0373825,-0.1566530,-0.0796617,0.9837258,0.5265969,-0.1537166,0.0965581,0.0465277],
    [75.0250000,-0.1520608,-0.1792310,0.1186258,0.9647184,0.5573805,-0.0194564,0.1351857,-0.0123452],
    [75.1666667,-0.2593527,-0.2507410,0.3495954,0.8646665,0.5204875,-0.2596451,-0.0445904,0.0359100],
    [75.2333333,-0.3307927,-0.2058186,0.4027478,0.8282567,0.4214971,-0.1975859,-0.0397718,-0.0016482],
    [75.3000000,-0.3959122,-0.1712598,0.4415860,0.7867181,0.3395150,-0.1411074,-0.0336763,-0.0289053],
    [75.3666667,-0.4414597,-0.1417451,0.4679048,0.7523874,0.2944050,-0.0860203,-0.0208694,-0.0389445],
    [75.4333333,-0.4620324,-0.1211933,0.4882514,0.7303758,0.2984320,-0.0231703,-0.0041078,-0.0352926],
    [75.5000000,-0.4692588,-0.1076846,0.5108043,0.7122353,0.3438598,0.0538319,0.0025884,-0.0317441],
    [75.5666667,-0.4735332,-0.0962297,0.5303542,0.6965850,0.4015864,0.1461628,-0.0053231,-0.0393880],
    [75.6333333,-0.4798916,-0.0887246,0.5401689,0.6856016,0.4576638,0.2549628,-0.0145462,-0.0627831],
    [75.7000000,-0.4890957,-0.0871732,0.5417827,0.6779806,0.5133240,0.3743722,-0.0128564,-0.0981325],
    [75.7666667,-0.5014371,-0.0930139,0.5414380,0.6683966,0.5710624,0.4880372,0.0020069,-0.1339149],
    [75.8333333,-0.5181384,-0.1092295,0.5382973,0.6556200,0.6245869,0.5793383,0.0292055,-0.1560216],
    [75.9000000,-0.5206535,-0.1196245,0.5429562,0.6479263,0.6794950,0.6629855,0.0699450,-0.1613724],
    [75.9666667,-0.5109875,-0.0997046,0.5530227,0.6504742,0.7086435,0.7126735,0.1224732,-0.1596989],
    [76.0333333,-0.4984200,-0.0580987,0.5577103,0.6611818,0.7031814,0.7050000,0.1734612,-0.1600000],
    [76.1000000,-0.4835242,-0.0374723,0.5592927,0.6723034,0.7105824,0.6886847,0.2000256,-0.1598151],
    [76.1666667,-0.5014817,0.0236738,0.5700794,0.6503577,0.6908530,0.7032590,0.2001902,-0.1609412],
    [76.2333333,-0.5517940,0.1011831,0.5845710,0.5861417,0.6087627,0.6886242,0.1906513,-0.1567739],
    [76.3000000,-0.6040159,0.1283098,0.5907351,0.5193586,0.5018388,0.5759667,0.1554866,-0.1219565],
    [76.3666667,-0.6354198,0.0877460,0.5837282,0.4977988,0.4394591,0.3908568,0.0686181,-0.0436935],
    [76.4333333,-0.6785698,-0.0044949,0.5132137,0.5254851,0.3797366,0.2370611,0.0137579,0.0148856],
    [76.4666667,-0.6978582,-0.0623160,0.4616599,0.5440411,0.3462429,0.1745330,0.0000001,0.0349066],
]
const ROW_2 := [
    [76.8700000,-0.7326096,-0.1269294,0.3736513,0.5545780,0.2327868,0.1745331,0.0000000,0.0349066],
    [76.9333333,-0.7268069,-0.1518842,0.3588923,0.5655787,0.2418053,0.2081359,0.0003190,0.0257805],
    [77.0000000,-0.7084680,-0.1633421,0.3416950,0.5955141,0.2263999,0.2848447,0.0008030,0.0129485],
    [77.0666667,-0.6719809,-0.1379571,0.3349865,0.6459052,0.1759411,0.3768272,-0.0019348,0.0112521],
    [77.1333333,-0.5849228,-0.1366612,0.3391011,0.7240162,0.1673089,0.4692405,-0.0145467,0.0234492],
    [77.2000000,-0.4740566,-0.1225260,0.3803734,0.7845851,0.1819020,0.5526809,-0.0357245,0.0351496],
    [77.2666667,-0.3995311,-0.0388721,0.4430662,0.8015960,0.1640425,0.6211247,-0.0586753,0.0310125],
    [77.3333333,-0.3287481,0.0617979,0.4897540,0.8051377,0.1461029,0.6711838,-0.0749508,0.0268015],
    [77.4000000,-0.2417253,0.1462163,0.4974373,0.8202108,0.1486121,0.7007175,-0.0825358,0.0311512],
    [77.4666667,-0.1546962,0.2104835,0.4705616,0.8428152,0.1511732,0.7093261,-0.0877963,0.0345127],
    [77.5333333,-0.0773889,0.2592975,0.4133059,0.8694562,0.1499202,0.7044029,-0.0898890,0.0350037],
    [77.6000000,-0.0137749,0.2980434,0.3279626,0.8963375,0.1497901,0.6937152,-0.0856882,0.0350139],
    [77.6666667,0.0402802,0.3277971,0.2339615,0.9144335,0.1500501,0.6730319,-0.0783036,0.0349879],
    [77.7333333,0.0852970,0.3549718,0.1463612,0.9194008,0.1499874,0.6394846,-0.0707260,0.0349881],
    [77.8000000,0.1176647,0.3809679,0.0701996,0.9143798,0.1501616,0.5949781,-0.0642564,0.0348554],
    [77.8666667,0.1381233,0.4064636,0.0091408,0.9031200,0.1499084,0.5430097,-0.0599889,0.0324994],
    [77.9333333,0.1488512,0.4316261,-0.0355524,0.8889760,0.1492461,0.4876034,-0.0583135,0.0261539],
    [78.0000000,0.1495971,0.4564060,-0.0681842,0.8744514,0.1517206,0.4324885,-0.0577413,0.0176574],
    [78.0666667,0.1461689,0.4802498,-0.0938441,0.8597605,0.1552496,0.3820289,-0.0557763,0.0096171],
    [78.1333333,0.1449994,0.5019440,-0.1185464,0.8443779,0.1569225,0.3399268,-0.0487955,0.0044036],
    [78.2000000,0.1096902,0.5185997,-0.1512868,0.8343469,0.1975189,0.2996652,-0.0304561,0.0016329],
    [78.2666667,0.0356845,0.5285608,-0.1867469,0.8273305,0.2820716,0.2630858,-0.0050038,0.0001945],
    [78.3000000,0.0201079,0.5300821,-0.1932709,0.8253817,0.3000000,0.2566536,-0.0000000,0.0000000],
]

# Rotation keys are local to the existing arm segments, not world prop
# overrides. Slerp the shoulder and keep the actual single-hinge elbow.
static func _key_cut(t:float,upper:Node3D,fore:Node3D,hand:Node3D,track:Array)->bool:
    if track.is_empty() or t<track[0][0] or t>track[-1][0]:return false
    for i in range(1,track.size()):
        var a:Array=track[i-1]
        var b:Array=track[i]
        if t>b[0]:continue
        var u:=inverse_lerp(a[0],b[0],t)
        var q:=Quaternion(a[1],a[2],a[3],a[4]).normalized()
        var next:=Quaternion(b[1],b[2],b[3],b[4]).normalized()
        upper.quaternion=q.slerp(next,u)
        var bend:=lerpf(a[5],b[5],u)
        fore.quaternion=Quaternion(Vector3.UP,bend)
        var pitch:=lerpf(a[6],b[6],u)
        var side:=lerpf(a[7],b[7],u)
        var roll:=lerpf(a[8],b[8],u)
        var target:=Vector3(cos(pitch)*cos(side),sin(side),sin(pitch)*cos(side))
        hand.quaternion=Quaternion(Vector3.RIGHT,target)*Quaternion(Vector3.RIGHT,roll)
        return true
    return false

# Rigid carry: the upper arm drops beside the hip; a single hinge and
# one stable wrist angle replace the old rolling series of wrist poses.
# This layer is only a set of authored upper-chain keys, never a travel
# controller: the original hips, toe pins and forward step clock still own
# every footfall. The optic and the grip keep their original world frames.
func _play_girder_drive(source_time:float)->void:
    var t:=source_time-GIRDER_DRIVE_IN
    var root_basis:=player.global_basis.orthonormalized()
    var inverse:=root_basis.inverse()
    var optic:=bones.Head as Node3D
    var retained:=bones.Hand_R as Node3D
    var optics_frame:=optic.global_basis.orthonormalized()
    var grip_frame:=retained.global_basis.orthonormalized()
    for i in GIRDER_DRIVE_ACTING.get_track_count():
        var path:=GIRDER_DRIVE_ACTING.track_get_path(i)
        var part:=bones.get(str(path.get_name(path.get_name_count()-1))) as Node3D
        if not is_instance_valid(part):continue
        var q:=GIRDER_DRIVE_ACTING.rotation_track_interpolate(i,t)
        if i==4:part.quaternion=(part.quaternion*q).normalized()
        else:part.global_basis=root_basis*Basis(q)*inverse*part.global_basis
    optic.global_basis=optics_frame
    retained.global_basis=grip_frame

func _carry_after(t:float,upper:Node3D,fore:Node3D,hand:Node3D)->void:
    if t>=RESPONSE_GRIP_IN:
        _play_keys(RESPONSE_GRIP,t-RESPONSE_GRIP_IN,1.)
        return
    var end_upper:=upper.quaternion
    var end_fore:=fore.quaternion
    var end_hand:=hand.quaternion
    var guard:=S.edge(t,81.81,82.96)
    var sink:=S.hold(t,78.30,78.85,80.51,81.30)
    var reach:=.67+.19*(1.-S.edge(t,78.30,78.80))-.03*S.hold(t,78.30,78.96,80.29,81.44)-.043*S.hold(t,80.33,80.68,80.91,81.32)
    var hold_axis:=Vector3(.034-.052*sink,-.253-.035*sink,-.97).normalized()
    var along:=Vector3(reach-.006*sink,-.825,-.068+.324*sink).normalized()
    var rear:=-hold_axis.slide(along).normalized()
    var joint:=Basis(along,rear.cross(along),rear)
    var flex:=.30
    var socket:=upper.get_parent_node_3d().global_basis.orthonormalized()
    var raised:=socket.inverse()*joint*Basis(Vector3.UP,-flex)
    var rest_u:=raised.get_rotation_quaternion()
    var rest_f:=Quaternion(Vector3.UP,flex)
    var rest_h:=Quaternion(Vector3.UP,-asin(hold_axis.dot(along)))
    upper.quaternion=rest_u.slerp(end_upper,guard)
    fore.quaternion=rest_f.slerp(end_fore,guard)
    hand.quaternion=rest_h.slerp(end_hand,guard)

func _draw_cut(d:float)->void:
    var upper:=bones.UpperArm_R as Node3D
    var fore:=bones.Forearm_R as Node3D
    var hand:=bones.Hand_R as Node3D
    if d>78.30:
        _carry_after(d,upper,fore,hand)
        return
    if _key_cut(d,upper,fore,hand,ROW_1) or _key_cut(d,upper,fore,hand,ROW_2):return
    var idle_upper:=upper.quaternion
    var idle_fore:=fore.quaternion
    var idle_hand:=hand.quaternion
    var pick:=_pick_basis()
    var first:=S.edge(d,73.34,TAKE)
    var take_up:=S.edge(d,73.91,74.48)
    var ready:=S.edge(d,74.62,75.95)
    var relax:=S.edge(d,82.43,82.96)

    # The blade is carried in an ordinary loose arm, not pointed at the
    # claw. Using local poses here avoids the old near-antipodal pole flip.
    var flare:=.31*S.hold(d,74.04,74.48,74.79,75.22)
    var carry_u:=(Basis(Vector3.BACK,flare)*Basis.from_euler(Vector3(-.17,-.28,-.99))).get_rotation_quaternion()
    var carry_e:=Quaternion(Vector3.UP,.68)
    var carry_h:=Quaternion(Vector3.UP,.19+.14*S.hold(d,74.14,74.43,74.61,75.12))
    if take_up<1.:
        var carry_axis:Vector3=(upper.get_parent_node_3d().global_basis*Basis(carry_u)).x
        var carry_point:Vector3=upper.global_position+carry_axis*.425
        var pick_point:Vector3=PICK_IRON-pick*GRIP
        # Deliberate placement through TAKE; use the fixed grip until it
        # leaves the ground, then feather into the physically posed carry.
        var palm:=pick
        var aim:Vector3=(pick_point-upper.global_position).normalized()
        _wrist(pick_point.lerp(carry_point,take_up),palm,aim.cross(palm.y.slide(aim).normalized()),first)
        upper.quaternion=upper.quaternion.slerp(carry_u,take_up)
        fore.quaternion=fore.quaternion.slerp(carry_e,take_up)
        hand.quaternion=hand.quaternion.slerp(carry_h,take_up)
        return

    var settle:=S.edge(d,76.79,77.40)
    var torsion:=_bat_turn(d)
    var drive:=S.stride(d,76.19,76.57,.54)
    var follow:=S.edge(d,76.76,77.30)
    var phase:=deg_to_rad(torsion.z-25.*drive-9.*follow+113.*settle)
    var lead:=Basis(Vector3.UP,phase)
    var axis:Vector3=lead*Vector3(.55,.08+.29*drive-.79*settle,-.84).normalized()
    var tilt:=lerpf(-.12,.20,drive)
    var pad:Vector3=(Vector3.DOWN.slide(axis).normalized())
    var planar:=Basis(axis,pad,axis.cross(pad))
    var wrist_flex:=Quaternion(Vector3.UP,deg_to_rad(-10.))
    var hand_basis:=planar*Basis(wrist_flex)*Basis(Vector3.RIGHT,tilt)
    var bend:=deg_to_rad(lerpf(65.,12.,drive)+22.*follow)
    var upper_basis:=planar*Basis(Vector3.UP,-bend)
    var fore_basis:=planar
    var parent:=upper.get_parent_node_3d().global_basis.orthonormalized()
    var loaded:Quaternion=(parent.inverse()*upper_basis).get_rotation_quaternion()
    var flex:Quaternion=(fore_basis.inverse()*hand_basis).get_rotation_quaternion()
    upper.quaternion=carry_u.slerp(loaded,ready).slerp(idle_upper,relax)
    fore.quaternion=carry_e.slerp(Quaternion(Vector3.UP,bend),ready).slerp(idle_fore,relax)
    hand.quaternion=carry_h.slerp(flex,ready).slerp(idle_hand,relax)

# Native A, parked with two real floor contacts (tip and guard). After
# pickup the default local transform under Hand_R needs no override at all.
static func _pick_basis()->Basis:
    # Rest the broad iron on its guard edge. The wrist reaches down to
    # the upright grip instead of reversing to get under a flat blade.
    return Basis(Vector3.DOWN,Vector3(.995,0.,-.1).normalized(),Vector3(.1,0.,.995).normalized())

func _blade(t:float,route:RefCounted=null)->void:
    tool.visible=t>=70.94
    if not tool.visible:
        tracked_grip=Vector3.ZERO
        return
    var actual:=tool.global_transform
    if t>=TAKE and t<89.01:
        tracked_grip=actual*BLADE_GRIP
        return
    var basis:=_pick_basis()
    var grip:=PICK_IRON+Vector3.UP*.002
    if t>=89.:
        var lower:=S.edge(t,89.15,90.18)
        basis=actual.basis.orthonormalized().slerp(Basis(Vector3.UP,.56),lower)
        var resting:Vector3=route.dropped if route else Vector3(-.15,.055,.42)
        grip=(actual*BLADE_GRIP).lerp(resting,lower)
    tool.global_transform=Transform3D(basis,grip-basis*BLADE_GRIP)
    tracked_grip=grip


# SC09 insert. Use the actual R2 skinned links, not another model or playback
# clock. Seven shoes peel off the near idler; two attempts turn its bare hub.
# R2 Drive keys the positions and rotations below. Its seek restores them
# before every sample or skip. Do not set scale: Drive has no scale tracks.
func _shed_tread(skel:Skeleton3D,t:float,detached_only:bool=false)->void:
    chase_drive.shed(skel,t,detached_only)

func _joint_local(rigged:Skeleton3D,bn:String,axis:Vector3,angle:float)->void:
    var ix:=rigged.find_bone(bn)
    if ix<0:return
    var rest:=rigged.get_bone_rest(ix).basis.get_rotation_quaternion()
    rigged.set_bone_pose_rotation(ix,rest*Quaternion(axis,deg_to_rad(angle)))

func _stage_joint(skel:Skeleton3D,id:int,w:Basis)->void:
    var parent_pose:=skel.global_basis.orthonormalized()*skel.get_bone_global_pose(skel.get_bone_parent(id)).basis.orthonormalized()
    skel.set_bone_pose_rotation(id,(parent_pose.inverse()*w).orthonormalized().get_rotation_quaternion())

func _hand_fit(t:float,skel:Skeleton3D)->void:
    var actor:=Beats.trim_base()
    partner.global_transform=actor
    var blank:=Beats.trim_plate(t)
    var arc:=Beats.nip(1,t)
    var action:=Beats.nip(2,t)
    var up:Vector3=-blank.basis.z
    var fix:=blank*Vector3(.067,.019,.0)
    var bite:=blank.origin+actor.basis*Vector3(-.088-.026*action.y-arc.z,.0006-.0012*action.y+.07*arc.z,.011-.032*action.y+.19*arc.z)
    var stock:=actor.basis*Basis(Vector3.UP,PI)
    _joint_local(skel,"NeckPitch",Vector3.RIGHT,-10.+.65*action.x)
    _joint_local(skel,"NeckYaw",Vector3.UP,2.8+2.3*action.y-11.2*S.edge(t,27.57,27.94))
    for limb:String in ["L","R"]:
        var primary:=limb=="L"
        var side:=1. if primary else -1.
        var aim:=fix if primary else bite
        var shoulder:=skel.find_bone("ShoulderJoint"+limb)
        var elbow:=skel.find_bone("ElbowJoint"+limb)
        var hand:=skel.find_bone("WristJoint"+limb)
        var pivot:Vector3=skel.global_transform*skel.get_bone_global_pose(shoulder).origin
        var reach:=aim-pivot
        var z:=reach.slide(up).normalized()
        # Meet the blank with both elbows in front of the shell; preserve the mechanical link lengths.
        var low:=.13
        var high:=.565
        for iteration in 9:
            var middle:float=(low+high)*.5
            var tested:=z.slerp(-side*actor.basis.x,middle).slide(up).normalized()
            var tested_y:=tested.cross(up.cross(tested)).normalized()
            var extent:float=(reach-.305*tested+.0012*tested_y).length()
            if extent<.359:low=middle
            else:high=middle
        var curl:float=(low+high)*.5
        z=z.slerp(-side*actor.basis.x,curl).slide(up).normalized()
        var x:=up.cross(z).normalized()
        var grip:=Basis(x,z.cross(x).normalized(),z)
        var end:=aim-grip*Vector3(0.,-.0012,.305)
        var ray:=end-pivot
        var span:=clampf(ray.length(),.05,.3662)
        var axis:=ray.normalized()
        var elbow_pole:=actor.basis*Vector3(side,.15,.05)
        var upper:=Vector3(0.,-.060359,.160957)
        var along:=(upper.length_squared()-.19449*.19449+span*span)/(2.*span)
        var offset:=sqrt(maxf(.0,upper.length_squared()-along*along))
        var bend:=axis*along+elbow_pole.slide(axis).normalized()*offset
        var first:=Basis(Quaternion((stock*upper).normalized(),bend.normalized()))*stock
        var next:=Basis(Quaternion(first.z.normalized(),(ray-bend).normalized()))*first
        _stage_joint(skel,shoulder,first)
        _stage_joint(skel,elbow,next)
        _stage_joint(skel,hand,grip)
        var pinch:=1. if primary else action.x
        for digit in ["ClawUpperA","ClawUpperB"]:_joint_local(skel,digit+limb,Vector3.RIGHT,lerpf(-5.5,6.67,pinch))
        var stop:float=-11.22 if primary else -10.23
        _joint_local(skel,"ClawLower"+limb,Vector3.RIGHT,lerpf(.3,stop,pinch))

# Film-only R2 contact take. Keep the actual jaw pads on either side of
# the grip or the folded seam, not the old single point inside the lower digit.
func retained_grip(t:float,iron:Transform3D,blank:Transform3D)->void:
    var skel:=partner.get_meta("sera_crate_rig") as Skeleton3D
    if t>=28.915:
        var reach:=S.hold(t,29.395,29.766,30.25,30.776)
        partner.rotation.y=2.335+.05*reach
        partner.global_position=Vector3(-.266,0.,-12.084).lerp(Vector3(-.371,0.,-11.436)+Beats.SERVICE_SPACE,reach)
        partner_treads.seek(.636*reach*partner_treads.current_animation_length,true,true)
    elif t>=28.:
        var place:=S.edge(t,28.014,28.70)
        partner.rotation.y=2.237+.134*place
        partner.global_position=Vector3(-.265,.0,-11.596).lerp(Vector3(-.569,.0,-11.290),place)+Beats.SERVICE_SPACE
        partner_treads.seek(.344*place*partner_treads.current_animation_length,true,true)
    else:
        var give:=S.edge(t,25.689,26.313)
        partner.rotation.y=1.646+.483*give
        partner.global_position=Vector3(-.296,.0,-11.348+.077*give)
        partner_treads.seek(.082*give*partner_treads.current_animation_length,true,true)
    var shoulder:=skel.find_bone("ShoulderJointL")
    var elbow:=skel.find_bone("ElbowJointL")
    var hand:=skel.find_bone("WristJointL")
    var pivot:Vector3=skel.global_transform*skel.get_bone_global_pose(shoulder).origin
    var actor:=partner.global_basis.orthonormalized()
    var stock:=actor*Basis(Vector3.UP,PI)
    var grasp:Vector3
    var target:Vector3
    var grip:Basis
    var upper_pad:float
    var lower_pad:float
    if t>=28. and t<28.915:
        var let_go:=S.edge(t,28.723,28.911)
        grip=blank.basis*Basis(Vector3.RIGHT,deg_to_rad(-16.))
        target=blank*Vector3(.0,-.092,-.33422-.134*let_go)
        upper_pad=5.-5.*let_go
        lower_pad=-4.+3.*let_go
    elif t>=28.915:
        var release:=1.-S.edge(t,29.137,29.266)
        var apart:=1.-S.edge(t,28.934,29.145)
        grasp=iron*Vector3(-.065,0.,0.)
        var x:=-iron.basis.x
        var z:=(grasp-pivot).slide(x).normalized()
        grip=Basis(x,z.cross(x).normalized(),z)
        target=grasp-grip*Vector3(.0,.002,.265+.084*apart)
        upper_pad=-4.98-15.*release
        lower_pad=-6.17+22.*release
    else:
        var slide:=S.edge(t,24.9,25.365)
        var pinch:=S.edge(t,25.365,25.426)
        grasp=blank*Vector3(.067,.035,0.)
        var up:=-blank.basis.z
        var z:=(grasp-pivot).slide(up).normalized()
        var x:=up.cross(z).normalized()
        grip=Basis(x,z.cross(x).normalized(),z)
        target=grasp-grip*Vector3(.0,-.0012,.305+.086*(1.-slide))+Vector3.UP*.097*(1.-slide)
        upper_pad=lerpf(-2.,6.63,pinch)
        lower_pad=lerpf(1.,-11.51,pinch)
    var ray:=target-pivot
    var flat:=ray.slide(Vector3.UP)
    var available:=sqrt(maxf(.0,.359*.359-ray.y*ray.y))
    var travel:=flat.normalized()*maxf(.0,flat.length()-available)
    partner.global_position+=travel
    ray-=travel
    var span:=clampf(ray.length(),.05,.3662)
    var axis:=ray.normalized()
    var pole:=actor*Vector3(1.,.15,.05)
    var upper:=Vector3(0.,-.060359,.160957)
    var along:=(upper.length_squared()-.19449*.19449+span*span)/(2.*span)
    var offset:=sqrt(maxf(.0,upper.length_squared()-along*along))
    var bend:=axis*along+pole.slide(axis).normalized()*offset
    var first:=Basis(Quaternion((stock*upper).normalized(),bend.normalized()))*stock
    var next:=Basis(Quaternion(first.z.normalized(),(ray-bend).normalized()))*first
    _stage_joint(skel,shoulder,first)
    _stage_joint(skel,elbow,next)
    _stage_joint(skel,hand,grip)
    for digit in ["ClawUpperAL","ClawUpperBL"]:_joint_local(skel,digit,Vector3.RIGHT,upper_pad)
    _joint_local(skel,"ClawLowerL",Vector3.RIGHT,lower_pad)

func _turn_after_nudge(t:float,skel:Skeleton3D)->void:
    var pose:=Beats.signal_key(3,t)
    _joint_local(skel,"NeckPitch",Vector3.RIGHT,pose.x)
    _joint_local(skel,"NeckYaw",Vector3.UP,pose.y)
    var gather:=1.-S.edge(t,31.341,31.408)
    _joint_local(skel,"ShoulderJointR",Vector3.RIGHT,6.)
    _joint_local(skel,"ElbowJointR",Vector3.RIGHT,-4.)
    _joint_local(skel,"WristJointR",Vector3.BACK,-5.)
    for finger in ["ClawUpperAR","ClawUpperBR"]:_joint_local(skel,finger,Vector3.RIGHT,2.)
    # This empty hand settles before the head looks up. Do not move the two treads to fit the loose chips.
    if gather<=.0001:return
    var stock:=partner.global_basis*Basis(Vector3.UP,PI)
    var shoulder:=skel.find_bone("ShoulderJointL")
    var elbow:=skel.find_bone("ElbowJointL")
    var hand:=skel.find_bone("WristJointL")
    var pivot:Vector3=skel.global_transform*skel.get_bone_global_pose(shoulder).origin
    var rest_grip:=skel.global_transform*skel.get_bone_global_pose(hand)
    var anchor:=Beats.tool_dock(false)*Beats.tray_wrist(t)
    var orient:=rest_grip.basis.orthonormalized().slerp(anchor.basis,gather)
    var wrist:=rest_grip.origin.lerp(anchor.origin,gather)
    var ray:=wrist-pivot
    var length:=maxf(.05,ray.length())
    var along:=(.17191*.17191-.19449*.19449+length*length)/(2.*length)
    var lift:=sqrt(maxf(.0,.17191*.17191-along*along))
    var bend:=ray.normalized()*along+Vector3(.03,-.17,-1.).slide(ray.normalized()).normalized()*lift
    var origin:=Vector3(0.,-.060359,.160957)
    var first:=Basis(Quaternion((stock*origin).normalized(),bend.normalized()))*stock
    var second:=Basis(Quaternion(first.z.normalized(),(ray-bend).normalized()))*first
    _stage_joint(skel,shoulder,first)
    _stage_joint(skel,elbow,second)
    _stage_joint(skel,hand,orient)
    var pads:=Beats.GATHER_KEYS.position_track_interpolate(2,clampf(t-31.16,.0,.205))
    # Take both real offcuts between the pads before lifting this stack.
    var pinch:=S.hold(t,31.218,31.224,31.29485,31.2975)
    pads+=Vector3(1.76,-1.24,.0)*pinch
    for finger in ["ClawUpperAL","ClawUpperBL"]:_joint_local(skel,finger,Vector3.RIGHT,pads.x)
    _joint_local(skel,"ClawLowerL",Vector3.RIGHT,pads.y)

func _crate(t: float, after: bool) -> void:
    if _box_iron_active and not Beats.box_take(t):
        # Seeking past the handoff must also release elbow and antenna keys.
        var prior_rig:=partner.get_meta("sera_crate_rig") as Skeleton3D
        for channel in range(4,Beats.WELDER.get_track_count()):
            var bone:=prior_rig.find_bone(Beats.WELDER.track_get_path(channel).get_subname(0))
            if bone>=0:prior_rig.reset_bone_pose(bone)
        _box_iron_active=false
    if _repack_active and (t<S.REPACK_CUT or t>=Beats.WALK_IN):
        # Clear only channels owned by this insert, before the next take.
        var previous:=partner.get_meta("sera_crate_rig") as Skeleton3D
        var body:=previous.find_bone("BodyRoot")
        if body>=0:previous.reset_bone_pose(body)
        for track_id in range(2,Beats.REPACK.get_track_count()):
            var held_bone:=previous.find_bone(Beats.REPACK.track_get_path(track_id).get_subname(0))
            if held_bone>=0:previous.reset_bone_pose(held_bone)
        _repack_active=false
    partner.visible = t >= 16.5
    # CRATE is absent from the opening shot. Park the invisible skinned actor
    # at the exact checkpoint pose, so loading a battle or skipping on frame
    # zero cannot retain the first GPU skin transform at an unrelated origin.
    if not partner.visible and _parked:return
    _parked=not partner.visible
    if _parked:t=S.END
    partner.global_transform = Transform3D(Basis(Vector3.UP,B.crate_heading(t)),B.crate(t))
    # On their first meeting Crate keeps the part and gives Sera room.
    # It only rolls back up once she has stopped advancing.
    var wariness:=S.hold(t,17.28,17.74,18.34,19.61)*1.28+.99*S.edge(t,18.34,19.61)
    if t>=20.85:wariness=0.
    var nudge:=.061*S.hold(t,16.604,17.146,17.239,17.552)
    partner.position.z+=nudge-.15*wariness
    # The original in-shot roll is now driven by the gripper, below.
    broken = t >= Pursuit.HIT and t < 95.14
    var damaged := S.hold(t,Pursuit.HIT,62.824,95.,95.71)
    var tremor := S.hold(t,Pursuit.HIT,62.596,62.624,62.783)
    var patch := S.hold(t,27.55,27.99,31.16,31.305)
    # R2's working pincer is offset from its eye. Roll the tread into
    # the station instead of pulling a loose part through empty air.
    var offer:=0.
    var receive:=0.
    var lower:=0.
    var pass_ring:=0.
    var dock:=0.
    if not Beats.among_scraps(t):partner.rotation.y-=.35*S.hold(t,28.82,29.17,29.48,29.78)+.35*S.hold(t,30.28,30.77,31.16,31.27)
    # The scan can see the rear quarter, but the head is already tracking.
    # A brief pincer reflex follows the box; the chassis turns separately.
    var flinch:=S.hold(Pursuit.scan_clock(S.remap(t,true)),Pursuit.CRATE_RESULT_END+.064,3.43,3.59,4.152)
    partner.position.z+=dock
    var distance := dock+nudge-.15*wariness+.342*S.edge(t,16.46,17.24)+3.13*S.stride(t,25.,27.83,.36)+.32*S.stride(t,34.25,34.93,.12)+-2.701*S.stride(t,48.474,51.736,.27)-.315*S.stride(t,52.756,53.28,.28)+12.46*S.stride(t,54.05,62.87,.16)
    if S.BACK_CASE_CUT<=t and t<S.BOX_CUT:
        distance=Beats.case_drive(t).x
    elif Beats.box_take(t):
        distance=0.
    elif S.BOX_END<=t and t<28.:
        distance=.107+.81*S.stride(t,23.43,24.90,.19)
    if t>=Beats.RELEASE and t<35.:
        if t>=S.REPACK_CUT and t<Beats.WALK_IN:
            # The treads stay planted. Only the upper carriage drops.
            partner.rotation.y=Beats.REPACK_YAW
            partner.position=Beats.REPACK_STATION
        elif t<Beats.WALK_IN:
            var turn_pair:=Beats.LOOK_UP.position_track_interpolate(0,t)
            partner.rotation.y=lerp_angle(partner.rotation.y,1.116,turn_pair.x)
            partner.position=partner.position.lerp(Vector3(-.093,0.,-10.917),turn_pair.z)
        else:
            # Carry the final glance mark into a single outgoing lane.
            # Reapplying LOOK_UP over the walking clip made R2 reverse.
            var lane:=partner.position
            lane.x=lerpf(-.093,.060,S.edge(t,Beats.WALK_IN,34.794))-.101*S.edge(t,34.88,35.)
            var start:=B.spent_sample(NodePath("CrateRoot"),Beats.WALK_IN).origin.z
            lane.z+=(-10.917-start)*(1.-S.edge(t,34.81,34.99))
            partner.position=lane
            partner.rotation.y=lerp_angle(Beats.REPACK_YAW,partner.rotation.y,S.edge(t,Beats.WALK_IN,34.817))
        distance=3.13+Beats.back_root().distance_to(partner.global_position)
    if t>=S.remap(B.RUN_START) and t<62.88:
        var run_d:=S.remap(t,true)
        var quarter:=.36*S.hold(run_d,50.647,50.692,50.776,50.85)
        # Ground translation and tread phase come from the same world path.
        distance=B.crate_origin_before_escape().distance_to(partner.global_position)-2.701+quarter
    var phase := fposmod(distance/(Crate.R2_TREAD_LOOP_METERS*Crate.R2_SCALE*CRATE_SCALE),1.)
    if 31.16<=t and t<Beats.RELEASE:phase=TrackWork.REAR_PHASE
    if Beats.RELEASE<=t and t<35.:
        phase=fposmod(TrackWork.REAR_PHASE+Beats.back_root().distance_to(partner.global_position)/(Crate.R2_TREAD_LOOP_METERS*Crate.R2_SCALE*CRATE_SCALE),1.)
    phase=chase_drive.phase_for(self,t,phase)
    partner.set_meta("sera_crate_tread_phase",phase)
    if not chase_drive.seek_before_launch(self,S.remap(t,true),phase):
        partner_treads.seek(phase*partner_treads.current_animation_length,true,true)
    partner.rotation.z = -.069*damaged+sin(t*57.)*.065*tremor
    partner.position.y = .042*CRATE_SCALE*damaged
    rescue.pose_crate(partner,S.remap(t,true))
    var rescue_time:=S.remap(t,true)
    # The damaged tread is already tilted; the added landing rock changes
    # its supporting corner. Compensate the measured skin penetration.
    var support_key:=Rescue.impact_clock(rescue_time)
    var settle_support:=S.hold(support_key,Rescue.LAND_KEY,77.51,77.54,77.65)
    var tread_support:=.006*damaged*(1.-S.hold(support_key,68.25,68.81,77.36,77.425))+.014*settle_support
    partner.position.y+=tread_support*Rescue.CRATE_VISUAL_RATIO
    partner.position.y+=.00072*S.hold(support_key,77.386,77.408,77.584,77.66)
    var look := lerpf(-24.,23.,S.edge(t,16.85,18.31))*S.hold(t,16.5,16.64,18.49,19.68)
    look += 18.*S.hold(t,28.,28.55,30.18,31.12)+19.*S.hold(t,35.,37.,39.67,42.25)
    look += 22.*S.hold(t,58.,59.13,60.36,61.38)-25.*S.hold(t,64.,65.88,67.19,69.92)
    look += -15.*S.hold(t,93.,94.54,95.1,96.28)
    brow.rotation_degrees = Vector3(-8.*(patch+damaged+pass_ring)+7.*S.hold(t,43.6,44.5,51.84,53.85),look,0.)
    port.rotation_degrees.x = -6.*patch+7.*pass_ring+7.*damaged-5.*S.hold(t,25.,25.14,27.5,27.83)
    starboard.rotation_degrees.x = 8.*pass_ring-8.*patch+9.*damaged-6.*S.hold(t,25.,25.14,27.5,27.83)
    port.get_node("WristPivot").rotation_degrees.z = 29.*patch+9.*damaged
    starboard.get_node("WristPivot").rotation_degrees.z = -28.*patch-32.*pass_ring
    var offer_notice:=S.hold(t,17.31,17.71,18.53,19.19)
    var follow:=S.hold(t,42.90,43.22,43.48,44.47)
    brow.rotation_degrees.y+=-14.*offer_notice+20.*follow-41.*flinch
    brow.rotation_degrees.x+=13.*follow-8.8*offer_notice-8.*lower
    brow.rotation_degrees.y-=29.*(offer+receive)
    var calm_work:=S.hold(t,38.01,38.55,40.21,41.03)
    brow.rotation_degrees.x+=-6.7*calm_work
    port.rotation_degrees.x+=23.*calm_work
    starboard.rotation_degrees.x+=9.*calm_work
    var recoil_up:=.376*S.hold(t,48.5,49.16,52.42,52.65)+S.hold(t,52.45,52.66,53.22,53.77)
    var escape:=S.hold(t,53.67,54.15,61.81,62.47)
    brow.rotation_degrees.x+=24.*recoil_up+13.*escape
    partner.rotation.x+=deg_to_rad(5.0*recoil_up-4.6*escape)
    port.rotation_degrees.z+=12.*recoil_up+17.*escape
    starboard.rotation_degrees.z-=12.*recoil_up+17.*escape
    if 16.5<=t and t<28.08:
        var wt:=1.-S.edge(t,27.776,28.08)
        brow.basis=brow.basis.slerp(Beats.tilt(NodePath("R2Focus"),t),wt)
        var rise:=Beats.tilt(NodePath("R2Lift"),t).get_euler()
        port.rotation.x=lerpf(port.rotation.x,rise.x,wt)
        starboard.rotation.x=lerpf(starboard.rotation.x,rise.x,wt)
        port.rotation.z=rise.z*wt
        starboard.rotation.z=-rise.z*wt
    if S.BACK_CASE_CUT<=t and t<S.BOX_CUT:
        var look_at_bin:=Beats.case_drive(t)
        brow.rotation_degrees=Vector3(look_at_bin.y,look_at_bin.z,0.)
    if t>31.148 and t<31.433:
        brow.rotation_degrees.x-=15.*S.hold(t,31.149,31.196,31.319,31.416)
        brow.rotation_degrees.y+=22.*S.hold(t,31.144,31.180,31.315,31.383)
    if t>=16.50 and t<17.696:
        port.rotation_degrees.x+=Beats.prop(NodePath("SalvageReach"),t).x
    if t>=Beats.RELEASE and t<35.:
        brow.basis=B.spent_sample(NodePath("CrateRoot/Brow"),t).basis
        port.basis=B.spent_sample(NodePath("CrateRoot/Port"),t).basis
        starboard.basis=B.spent_sample(NodePath("CrateRoot/Starboard"),t).basis
    if t>=35. and t<44.68:
        var wt:=1.-S.edge(t,44.06,44.68)
        # Last canopy pose matches the incoming rig take through its blend.
        if t<=39.1:
            brow.basis=Basis(Beats.FIELD_DIRECTION.rotation_track_interpolate(3,t))
        else:
            brow.basis=brow.basis.slerp(shade_pose("Focus",t),wt)
        port.basis=port.basis.slerp(shade_pose("IdleA",t),wt)
        starboard.basis=starboard.basis.slerp(shade_pose("IdleB",t),wt)
        for path in ["IdleA","IdleB"]:
            var swivel:Node3D=(port if path=="IdleA" else starboard).get_node("WristPivot")
            swivel.basis=swivel.basis.slerp(shade_pose(path+"W",t),wt)
    port.rotation_degrees.x+=12.*flinch
    port.get_node("WristPivot").rotation_degrees.z-=26.*flinch
    brow.rotation_degrees.y-=26.*flinch
    if rescue_time>=39.015 and rescue_time<50.78:
        # The established scan geometry uses the level chassis; do not
        # reintroduce the drive lean before the scan finishes.
        partner.rotation.x*=1.-S.hold(rescue_time,39.015,39.26,50.644,50.795)
    if rescue_time>50.63 and rescue_time<68.25:
        # Pitch and roll are around the low running edge, rather than
        # through the slab. The leading and trailing overhangs differ.
        var side:=partner.basis.x.y
        var front:=partner.basis.z.y
        var reach:=(.277 if front>0. else .417)
        var at_floor:=.500*absf(side)+reach*absf(front)
        partner.position.y=maxf(partner.position.y,at_floor)
    Crate.apply_work_pose(partner)
    Rescue.rest_after_impact(partner,S.remap(t,true))
    if is_instance_valid(sensor):
        # Preserve the distant distress signal until the failed look.
        var front_material:Material=sensor_power
        if broken:
            var film:=Beats.performance_time(S.remap(t,true))
            var c:=.32+.32*sin(11.*film+1.2*sin(3.1*film))+.16*cos(19.*film)
            var reach:=S.hold(t,78.617,78.842,78.979,79.223)
            var lift:=S.hold(t,78.71,78.84,78.91,79.13)
            var steady:=1.-S.edge(t,79.108,79.362)
            c=clampf((c+.44*reach+.258*cos(49.5*film)*lift)*steady,0.,1.)
            if rescue_time>=68.745 and rescue_time<70.93:
                var chatter:=S.hold(rescue_time,68.745,68.77,70.23,70.82)
                var clicks:=S.hold(rescue_time,68.773,68.806,68.855,68.889)+S.hold(rescue_time,68.921,68.966,69.04,69.096)+S.hold(rescue_time,69.267,69.299,69.389,69.46)+S.hold(rescue_time,69.58,69.634,69.677,69.78)
                c=lerpf(c,clampf(.034+.935*clicks+.118*cos(17.*rescue_time),0.,1.),chatter)
            sensor_off.albedo_color=Color("45919c").lerp(Color("89faff"),c)
            sensor_off.emission_enabled=true
            sensor_off.emission=Color("30c0d6")*c
            sensor_off.emission_energy_multiplier=.61
            front_material=sensor_off
        if t>=Rescue.R2_SHUTDOWN_START:
            var power:=Rescue.shutdown_level(t)
            sensor_off.albedo_color=Color("101920").lerp(Color("89faff"),power)
            sensor_off.emission_enabled=true
            sensor_off.emission=Color("30c0d6")
            sensor_off.emission_energy_multiplier=.61*power
            front_material=sensor_off
        if sensor.material_override!=front_material:sensor.material_override=front_material
    var skeleton := partner.get_meta("sera_crate_rig") as Skeleton3D
    if t>=34.145 and t<34.760:
        var lift_pair:=Beats.LOOK_UP.position_track_interpolate(0,t)
        var basis_pitch:=skeleton.find_bone("NeckPitch")
        var basis_yaw:=skeleton.find_bone("NeckYaw")
        var neck_pos:=skeleton.get_bone_pose_rotation(basis_pitch)
        var neck_turn:=skeleton.get_bone_pose_rotation(basis_yaw)
        _joint_local(skeleton,"NeckPitch",Vector3.RIGHT,-19.7)
        _joint_local(skeleton,"NeckYaw",Vector3.UP,38.2)
        skeleton.set_bone_pose_rotation(basis_pitch,neck_pos.slerp(skeleton.get_bone_pose_rotation(basis_pitch),lift_pair.y))
        skeleton.set_bone_pose_rotation(basis_yaw,neck_turn.slerp(skeleton.get_bone_pose_rotation(basis_yaw),lift_pair.y))
    if 16.5<=t and t<35.:
        for jaw in ["L","R"]:
            _joint_local(skeleton,"ClawLower"+jaw,Vector3.RIGHT,-3.48)
            for cap in ["ClawUpperA","ClawUpperB"]:_joint_local(skeleton,cap+jaw,Vector3.RIGHT,2.)
    if t>=16.5 and t<17.696:
        # The hand stops short of the loose edge when the boot enters frame.
        # Only this private take uses the forearm travel below the idle grip.
        var reach:=Beats.prop(NodePath("SalvageReach"),t)
        var wrist_index:=skeleton.find_bone("WristJointR")
        var wrist_pose:=skeleton.get_bone_pose_rotation(wrist_index)
        skeleton.set_bone_pose_rotation(wrist_index,wrist_pose*Quaternion(Vector3.RIGHT,deg_to_rad(1.7*S.hold(t,16.72,17.142,17.239,17.545))))
        var id:=skeleton.find_bone("ElbowJointR")
        var rest:=skeleton.get_bone_rest(id).basis.get_rotation_quaternion()
        skeleton.set_bone_pose_rotation(id,rest*Quaternion(Vector3.RIGHT,deg_to_rad(-9.+reach.y)))
        for label in ["ClawUpperAR","ClawUpperBR"]:
            var digit:=skeleton.find_bone(label)
            var rest_tip:=skeleton.get_bone_rest(digit).basis.get_rotation_quaternion()
            skeleton.set_bone_pose_rotation(digit,rest_tip*Quaternion(Vector3.RIGHT,deg_to_rad(3.+reach.z)))
    # The three authored R2 digits bracket the object. Open the upper
    # jaws after the plate has caught, and again after putting the pen down.
    # Write the neutral angle outside this cue, including on backwards seeks.
    var release:=S.hold(t,24.311,24.433,24.792,24.935)+S.hold(t,28.7,28.84,29.19,29.27)+S.hold(t,31.16,31.181,31.221,31.227)+S.hold(t,31.309,31.315,31.55,31.73)
    var grasp:=S.hold(t,25.29,25.41,28.7,28.81)+S.hold(t,29.21,29.27,31.16,31.18)+S.hold(t,31.221,31.227,31.309,31.315)
    for tip:String in ["ClawUpperAL","ClawUpperBL"]:
        var digit:=skeleton.find_bone(tip)
        if digit<0:continue
        var rest_pose:=skeleton.get_bone_rest(digit).basis.get_rotation_quaternion()
        skeleton.set_bone_pose_rotation(digit,rest_pose*Quaternion(Vector3.RIGHT,deg_to_rad(3.-9.*release+3.*grasp-8.*S.hold(t,24.332,24.49,24.8,24.922)+11.*S.hold(t,24.507,24.562,24.748,24.796))))
    # A lit sensor is not a rebuilt tread. Drive/seek resets the shared R2
    # first; restore the torn run in every later cut, including the battle
    # checkpoint and the return. The seven loose shoes stay in world space.
    for vane in ["AntennaHingeR","AntennaHingeL"]:
        var vane_pitch:=42.*S.hold(t,31.521,31.589,34.702,34.779)
        _joint_local(skeleton,vane,Vector3.RIGHT,vane_pitch)
    chase_drive.set_damage(t)
    if t>=Pursuit.HIT:_shed_tread(skeleton,t)
    Middle.crate(skeleton,rescue_time)
    if support_key>65.88 and support_key<77.401:
        chase_drive.struggle(skeleton,support_key)
    Rescue.loose_run(skeleton,support_key)
    Rescue.play_lift_performance(skeleton,rescue_time)
    if Beats.box_take(t):
        # The keyed left wrist, not the iron pivot or an IK reach, owns
        # this world-space contact. No procedural gripper pass follows it.
        var take:Animation=Beats.WELDER
        var seconds:=Beats.box_seconds(t)
        for channel in range(4,take.get_track_count()):
            var joint:=skeleton.find_bone(take.track_get_path(channel).get_subname(0))
            if joint<0:continue
            var bind:=skeleton.get_bone_rest(joint).basis.get_rotation_quaternion()
            skeleton.set_bone_pose_rotation(joint,bind*take.rotation_track_interpolate(channel,seconds))
        ServiceHand.search(t,skeleton)
        _box_iron_active=true
        var hand_pose:=skeleton.global_transform*skeleton.get_bone_global_pose(skeleton.find_bone("WristJointL"))
        claw_world=hand_pose.orthonormalized()*Vector3(0.,.002,.265)
        return
    _repack_pose(t,skeleton)
    # Contact on the inner leading edge, measured from R2 skinned vertices.
    # The authored ClawLowerL bone is on the camera-facing work arm.
    var idx := skeleton.find_bone("ClawLowerL")
    claw_world = skeleton.global_transform*skeleton.get_bone_global_pose(idx)*Vector3(0,-.0155,.1467)
    if Beats.among_scraps(t):
        _turn_after_nudge(t,skeleton)
        ServiceHand.tidy(t,skeleton)
        var center:=skeleton.global_transform*skeleton.get_bone_global_pose(skeleton.find_bone("WristJointL"))
        claw_world=center.origin+center.basis.z.normalized()*.303
    elif 26.147<=t and t<28.:
        _hand_fit(t,skeleton)
        claw_world=skeleton.global_transform*skeleton.get_bone_global_pose(idx)*Vector3(0,-.0155,.1467)
    elif 24.453<=t and t<24.9:
        ServiceHand.splice(self,skeleton,t)
    elif t>=24.9 and t<31.415:
        var weight:=S.hold(t,23.224,23.43,31.328,31.415)
        var wanted:=Beats.jaw_path(t,(bones.LowerLeg_L as Node3D).global_transform)
        var pivot:Vector3=skeleton.global_transform*skeleton.get_bone_global_pose(skeleton.find_bone("ShoulderJointL")).origin
        var ray:=claw_world-pivot
        # Invert the servo pitch; keep the R2 hinge and track heights stock.
        var side:=partner.global_basis.x.dot(ray)
        var radius:=sqrt(maxf(.001,ray.length_squared()-side*side))
        var correction:=asin(clampf((wanted.y-pivot.y)/radius,-.95,.95))-asin(clampf(ray.y/radius,-.95,.95))
        starboard.rotation_degrees.x+=rad_to_deg(correction)*weight
        Crate.apply_work_pose(partner)
        claw_world=skeleton.global_transform*skeleton.get_bone_global_pose(idx)*Vector3(0,-.0155,.1467)
        var shift:=weight*Vector3(wanted.x-claw_world.x,0.,wanted.z-claw_world.z)
        partner.global_position+=shift
        claw_world+=shift
        var spin:float=(distance-shift.x)/(Crate.R2_TREAD_LOOP_METERS*Crate.R2_SCALE*CRATE_SCALE)
        partner_treads.seek(fposmod(spin,1.)*partner_treads.current_animation_length,true,true)

# Restoring translation is necessary when the viewer leaves 04Pack midway.
# All arm/finger rotations have already been reset above by the shared R2 rig.
func _repack_pose(t:float,rig:Skeleton3D)->void:
    if t<S.REPACK_CUT or t>=Beats.WALK_IN:return
    var trunk:=rig.find_bone("BodyRoot")
    if trunk<0:return
    var slide:=Beats.repack_slide(t)/(Crate.R2_SCALE*CRATE_SCALE)
    rig.set_bone_pose_position(trunk,rig.get_bone_rest(trunk).origin+slide)
    _repack_active=true
    var clip:Animation=Beats.REPACK
    var seconds:=Beats.repack_seconds(t)
    for channel in range(2,clip.get_track_count()):
        var joint:=rig.find_bone(clip.track_get_path(channel).get_subname(0))
        if joint<0:continue
        var rest:=rig.get_bone_rest(joint).basis.get_rotation_quaternion()
        rig.set_bone_pose_rotation(joint,rest*clip.rotation_track_interpolate(channel,seconds))

const OPTIC_PREPARE:Animation=preload("res://opening/cinema/clips/R05_OpticPrepare.tres")
const OPTIC_COMMIT:Animation=preload("res://opening/cinema/clips/R05_OpticCommit.tres")
const OPTIC_YIELD:Animation=preload("res://opening/cinema/clips/R05_OpticYield.tres")

func _optic_take(clip:Animation,time:float)->void:
    var optic:Node3D=joints.Optic
    optic.rotation+=clip.rotation_track_interpolate(0,time).get_euler()

func _machine(t: float) -> void:
    rescue.reset_crane()
    salvage.visible = (t >= 8. and t < 16.5) or t >= 42.
    salvage.global_transform = Transform3D(Basis(Vector3.UP,PI*.5 if t < 16.5 else PI),B.salvage(t))
    for name in joints: (joints[name] as Node3D).transform = reclaimer_base[name]
    if not salvage.visible: return
    var scanning := S.hold(t,47.97,48.79,52.7,53.8)
    var active := S.hold(t,8.,8.95,14.04,15.56)+S.hold(t,42.,46.,71.37,76.8)
    var shut := .18*S.hold(t,8.,9.,14.,15.2)+.73*S.hold(t,52.21,53.08,53.5,54.56)
    var lift := .96*S.hold(t,52.59,53.37,53.61,54.81)
    var reclaim:=S.hold(t,67.89,69.42,70.25,72.69)
    shut+=.33*reclaim
    lift+=.71*reclaim
    joints.House.position.y+=.023*sin(t*13.)*active-.12*reclaim
    joints.Optic.rotation.x-=.18*reclaim
    joints.WingL.rotation.y -= shut
    joints.WingR.rotation.y += shut
    joints.Platen.position.y -= lift
    var display:=S.remap(t,true)
    if display>=46.10 and display<47.58:
        _optic_take(OPTIC_PREPARE,display-46.10)
    elif display>=47.58 and display<50.63:
        # Preserve the calibrated scan-origin motion under the subjective
        # scanner camera. The visible optics outside the POV use takes.
        joints.Optic.rotation.y += (.32*cos((t-48.4)*2.12))*scanning
        joints.Optic.rotation.x -= .24*scanning
    elif display>=50.63 and display<=51.189:
        _optic_take(OPTIC_COMMIT,display-50.63)
    joints.AmberLamp.rotation.y += TAU*27.*S.stride(t,44.2,82.89,.61)
    if new_collector:
        # Separate shots: continue past the shelter until clear of the frame;
        # the return from -27 to -10 contributes exactly 17 m, never dt.
        var km:=(37.8*S.stride(t,8.12,16.5,.36) if t<16.5 else 20.)+8.*S.stride(t,41.22,52.45,.36)
        if t>=52.45:km+=maxf(0.,B.salvage(t).z-B.ROOF_RUN_FAR)
        collector.sample(minf(t,S.END),km,shut/.73,lift/1.1)
        # This beat only: a still pair of rollers until the diagnosis, then
        # an uneven, accelerating intake. Finish at the unmodified travel phase.
        var intake_d:=S.remap(t,true)
        if t>=42. and intake_d<55.8:
            var turn_speed:=S.stride(intake_d,50.644,55.8,.429)
            var spin:=.392+turn_speed*(1.84*t+.35*km+.73*clampf(lift/1.1,0.,1.)-TAU*14.-.392)
            for j in 2:
                var roller:=salvage.find_child("Roller%d"%j,true,false) as Node3D
                if roller!=null:roller.rotation.x=spin*(1.-float(j)*2.)
        var mark:=S.remap(t,true)
        if mark>50.641 and mark<56.74:
            # The idle hook rises with its own mast before the protagonists turn.
            # Never enter the grab or advance parts of the later rescue track.
            rescue.hoist(62.66+1.69*S.hold(mark,50.641,51.211,54.33,56.74))
        else:rescue.hoist(mark)

# The end of the real encounter supplies the exact pose and tread phase.
# Stand down, retract the press, turn on the spot, and leave on an ordinary
# work traverse. No defeat sprint, explosion, or persistent combat AI.
func prime_departure(start:Transform3D,actor:Vector3)->void:
    exit_origin=start.orthonormalized()
    exit_travel=float(salvage.get_meta(CrusherMotion.TRAVEL,37.))
    exit_clock=float(salvage.get_meta(CrusherMotion.CLOCK,89.))
    exit_pose.clear()
    for k in joints:exit_pose[k]=joints[k].transform
    var chosen:float=-INF
    for candidate:Vector3 in [Vector3(-.58,0.,-.815),Vector3(-.24,0.,-.971),Vector3(0.,0.,-1.),Vector3(.29,0.,-.958),Vector3(.58,0.,-.815)]:
        var far:Vector3=start.origin+candidate.normalized()*8.
        var score:=.70*far.distance_to(S.HOME)+.3*far.distance_to(actor)-.28*absf(far.x)
        if score>chosen:
            chosen=score
            exit_dir=candidate.normalized()
    var a:Vector3=-exit_origin.basis.z
    exit_arc=wrapf(atan2(a.z*exit_dir.x-a.x*exit_dir.z,a.dot(exit_dir)),-PI,PI)

func _departure(t:float,live:bool)->void:
    if not live:
        _machine(S.END)
        set_shutdown(true)
        prime_departure(salvage.global_transform,B.IDLE)
    if exit_pose.is_empty():return
    var unload:=S.edge(t,89.672,90.044)
    var turn:=S.stride(t,89.898,90.657,.52)
    var leave:=clampf(t-90.629,0.,1.798)
    var meters:=13.47*(leave-.113*S.edge(leave,0.,.262))*S.edge(leave,0.,.168)
    var move:=S.edge(t,90.645,90.883)
    var basis:=Basis(Vector3.UP,exit_arc*turn)*exit_origin.basis
    salvage.global_transform=Transform3D(basis.orthonormalized(),exit_origin.origin+exit_dir*meters)
    var stopped:Transform3D=exit_pose.House
    var idle:Transform3D=reclaimer_base.House
    joints.House.transform=stopped.interpolate_with(idle,unload)
    joints.House.position.y+=.010*sin(meters*6.2)*move
    for label:String in ["WingL","WingR","Platen","Optic"]:
        var old:Transform3D=exit_pose[label]
        var rest:Transform3D=reclaimer_base[label]
        (joints[label] as Node3D).transform=old.interpolate_with(rest,unload)
    _optic_take(OPTIC_YIELD,t-89.)
    joints.AmberLamp.visible=true
    if new_collector:
        collector.sample(exit_clock + .25*unload + .28*meters,exit_travel+meters,
            lerpf(.12,.04,unload),lerpf(.10,.02,unload),0.,-exit_arc*turn*1.52)

func set_shutdown(stopped:bool)->void:
    # Standalone monitor or checkpoint only. Live recovery keeps the exact
    # damaged assembly and pose from the game's ReclaimerMotion STOP.
    joints.AmberLamp.visible=not stopped
    if not stopped:return
    joints.WingL.rotation.y=-.73*.12
    joints.WingR.rotation.y=.73*.12
    joints.House.position.y=1.34
    joints.House.rotation.x=-.024
    joints.Platen.position.y=1.23-1.1*.1
    joints.Optic.rotation.x=-.066
    if new_collector:collector.sample(S.END,37.,.12,.1)

func remember_reunion_feet()->void:
    for side in ["L","R"]:
        var frame:Transform3D=player.global_transform.affine_inverse()*bones["Foot_"+side].global_transform
        frame.origin.y=0.
        return_feet[side]=frame

func prepare_reunion()->void:
    # Snapshot was taken before retiring the last combat action. Wake only
    # the movie pose sampler (not a second game/physics update).
    rig.current_clip="Wait_motion"
    rig.clip_time=0.
    for flag in ["combat_playback","step_playback","jump_playback","damage_playback","guard_playback"]:
        rig.set(flag,false)
    rig.equipment_handler.restore_grounding_baseline()
    rig.equipment_handler.restore_run_contact_foot_positions()

const FIND_DAMAGE:Animation=preload("res://opening/cinema/clips/D02_FindShinDamage.tres")
const READABLE_CUES:Animation=preload("res://opening/cinema/clips/D02_ReadableCues.tres")

# Film-only acting accents. Do not change treads, shoulder sockets, the plate
# grip solve or the period in which the two shell models actually touch.
func _shared_attention(t:float)->void:
    if not ((17.176<=t and t<19.64) or (26.147<=t and t<26.385)):return
    var key:=READABLE_CUES.position_track_interpolate(0,t)
    var skel:=partner.get_meta("sera_crate_rig") as Skeleton3D
    var pitch:=skel.find_bone("NeckPitch")
    var yaw:=skel.find_bone("NeckYaw")
    if pitch>=0:skel.set_bone_pose_rotation(pitch,skel.get_bone_pose_rotation(pitch)*Quaternion(Vector3.RIGHT,deg_to_rad(key.y)))
    if yaw>=0:skel.set_bone_pose_rotation(yaw,skel.get_bone_pose_rotation(yaw)*Quaternion(Vector3.UP,deg_to_rad(key.z)))
    var face:=bones.Head as Node3D
    if t<19.64:
        # 03A/B: carry the attention from Crate's face down to the shin.
        # The identity boundary keys leave the approach/departure untouched.
        face.quaternion=face.quaternion*FIND_DAMAGE.rotation_track_interpolate(0,t-17.176)
        return
    var at:=Beats.trim_plate(t).origin
    var look:=at-face.global_position
    if look.length_squared()>.06:
        face.global_basis=face.global_basis.orthonormalized().slerp(Basis.looking_at(look,Vector3.UP),clampf(key.x,0.,.41))

# The same offset on opposite sides of the hand/tool joint. Only the
# 04C/D grip is refit; the tool stays rigid, including the ceramic nose.
func seated_iron()->Transform3D:
    return Beats.IRON_GRASP.translated_local(Vector3(0.,0.,.0036))

# 04BB-C-D: look to the next contact before reaching it. The docked nose
# and matching edge are stationary landmarks, not a moving-hand tracker.
func _bench_attention(t:float)->void:
    var follow:=S.hold(t,31.550,31.681,34.474,34.589)
    if follow<=.00001:return
    var head:=bones.Head as Node3D
    var lean:Vector3=(bones.Chest as Node3D).global_basis.y.normalized()
    var plate:=Beats.PANEL_STAND.origin
    var edge:=Beats.CRATE_SEAT
    var lead:=S.edge(t,31.792,32.065)
    var dock:=Beats.B_DOCK+Beats.B_REST.normalized()*Beats.TOOL_LENGTH
    var take:=S.hold(t,32.372,32.665,32.875,33.066)
    # The tool leaves the seam below the frame; the visor follows R2.
    var aim:=plate.lerp(edge,lead)
    aim=aim.lerp(TrackWork.tack_point(t,partner),S.hold(t,32.998,33.096,33.57,33.803)*.55)
    aim=aim.lerp(dock,take)
    var up:=Vector3.UP.lerp(lean,.4).normalized()
    var look:=Basis.looking_at(aim-head.global_position,up)
    var answer:=S.edge(t,33.54,33.765)
    if answer>0.:
        var partner_eye:=partner.global_position+Vector3(.0,.897,.0)
        look=look.slerp(Basis.looking_at(partner_eye-head.global_position,Vector3.UP),answer)
    head.global_basis=head.global_basis.orthonormalized().slerp(look,follow)
    Stops.euler(head,Stops.HEAD_MIN,Stops.HEAD_MAX)

# D02's leading knuckle, on the actual fingertip plate, not inside the fist.
const KEEPER_GRIP:=Vector3(.24540,-.07214,-.07108)
const KeeperHand=preload("res://opening/cinema/keeper_hand.gd")
var keeper_hand:=KeeperHand.new()

func keeper_press_point()->Vector3:
    var hand:Node3D=bones.Hand_R
    return hand.to_global(KeeperHand.MID if is_instance_valid(keeper_hand.mesh_node) else KEEPER_GRIP)

static func _keeper_bend(t:float)->float:
    return S.hold(t,Beats.PANEL_TOOL_OUT,32.493,TrackWork.TAKE_OUT,TrackWork.REACH_OUT) + S.hold(t,32.99,33.069,TrackWork.TACK_OUT,33.793)

func _seat_keeper(t:float)->void:
    var work:=_keeper_bend(t)
    if work<=0.:return
    var hand:=bones.Hand_R as Node3D
    _give_keeper_elbow_room(t)
    var in_view:=t>=TrackWork.TAKE_IN and t<=TrackWork.TAKE_OUT
    var hold:=1. if in_view else S.hold(t,TrackWork.REACH_IN,TrackWork.TAKE_IN,32.755,TrackWork.REACH_OUT)
    var end:=TrackWork.handle_point(t,partner)
    var shoe:=TrackWork.shoe_frame(partner)
    var axis:=shoe.basis.x
    var paired:=keeper_hand.prepare(hand)
    if paired:keeper_hand.present(t)
    # The visible approach and withdrawal use the same constrained solve
    # as the pressure stroke. Do not swap between two wrist solutions.
    var search:=(axis*.064+Vector3(.085,.081,-.031))*(1.-S.edge(t,TrackWork.TAKE_IN,TrackWork.GRASP))
    # Break pressure normal to the face first; only then take the arm
    # around the guide ear toward the next tool pickup.
    search+=axis*.016*S.edge(t,TrackWork.RELEASE,TrackWork.RELEASE+.006)
    search+=(axis*.032+Vector3(.091,.111,-.041))*S.edge(t,TrackWork.RELEASE+.007,TrackWork.TAKE_OUT)
    search+=Vector3(.056,.099,-.124)*S.edge(t,32.732,32.781)
    search+=Vector3(.138,.110,-.076)*S.hold(t,32.406,32.428,32.442,32.478)
    search+=Vector3(.019,.127,-.112)*S.hold(t,32.753,32.773,32.800,32.838)
    var goal:=end+search+axis*TrackWork.KNUCKLE_CLEAR
    var forward:=Vector3(.48,-.15,.72)
    var pole:=Vector3(-.42,.23,-.91)
    forward=forward.normalized()
    var across:=Vector3.RIGHT.slide(forward).normalized()
    var aim:=Basis(forward,across.cross(forward),across)
    var pads:=KEEPER_GRIP
    if paired:
        aim=KeeperHand.wrist_attitude(shoe.basis)
        pole=KeeperHand.elbow_plane(t)
        pads=KeeperHand.MID
    var wrist:=goal-aim*pads
    _wrist(wrist,aim,pole,hold)
    Stops.arm(bones)
    if hold>=.999:
        # Match both distal pads to the real guide face after joint limits.
        # Do not push on it with the palm or allow the slide to twist.
        for k in 15:
            var error:=goal-hand.to_global(pads)
            if error.length_squared()<.0000000009:break
            wrist+=error*.53
            _wrist(wrist,aim,pole,1.)
            Stops.arm(bones)
    _keeper_look(end,work)
    _seat_work_helmet(t)

func _give_keeper_elbow_room(t:float)->void:
    var spread:=KeeperHand.knee_room(t)
    if absf(spread)<.000001:return
    var thigh:Node3D=bones.Thigh_L
    var boot:Node3D=bones.Foot_L
    var ankle:=boot.global_basis
    var support_axis:Vector3=(boot.global_position-thigh.global_position).normalized()
    thigh.global_basis=Basis(support_axis,spread)*thigh.global_basis
    boot.global_basis=ankle

func _keeper_look(end:Vector3,work:float)->void:
    var visor:=bones.Head as Node3D
    var look:=Basis.looking_at(end-visor.global_position,Vector3.UP)
    visor.global_basis=visor.global_basis.orthonormalized().slerp(look,work*.60)
    Stops.euler(visor,Stops.HEAD_MIN,Stops.HEAD_MAX)

const BackService=preload("res://opening/cinema/back_service.gd")
var stylus_grip:=preload("res://opening/cinema/stylus_grip.gd").new()

func _tack_back_panel(t:float)->void:
    var hand:=bones.Hand_R as Node3D
    var aim:=BackService.torch(t,partner)
    var end:=BackService.point(t,partner)
    var reach:=aim.origin.distance_to(end)
    var grip:=seated_iron()
    var mark:=aim*grip.inverse()
    var wrist:=mark.origin
    var pole:=Vector3(-.55,-.12,.83)
    for iteration in 20:
        _wrist(wrist,mark.basis,pole,1.)
        Stops.arm(bones)
        var tip:=hand.global_transform.orthonormalized()*grip*Vector3(reach,0.,0.)
        var error:=end-tip
        if error.length_squared()<.000000003:break
        wrist+=error*.52
    _keeper_look(end,1.)

func _tack_keeper(t:float)->void:
    var weight:=S.hold(t,33.015,TrackWork.TACK_START,TrackWork.TACK_OUT,33.79)
    if weight<=0.:return
    var hand:=bones.Hand_R as Node3D
    var aim:=TrackWork.tack_torch(t,partner)
    var end:=TrackWork.tack_point(t,partner)
    var reach:=aim.origin.distance_to(end)
    var pole:=Vector3(.25,-.34,-.86)
    var grip:=seated_iron()
    var mark:=aim*grip.inverse()
    var wrist:=mark.origin
    _wrist(wrist,mark.basis,pole,weight)
    Stops.arm(bones)
    if weight>=.999:
        # Solve the real rigid tool's ceramic tip after joint limits.
        # The grip and tool never move independently.
        for k in 20:
            var nose:=hand.global_transform.orthonormalized()*grip*Vector3(reach,0.,0.)
            var error:=end-nose
            if error.length_squared()<.000000004:break
            wrist+=error*.47
            _wrist(wrist,mark.basis,pole,1.)
            Stops.arm(bones)
    _keeper_look(TrackWork.tack_point(t,partner),weight)

# One anchored lower-body pose throughout the two service points.
# Wrist and torch contacts are baked in Blender at the D02 bone pivots.
const CROWN_SIGNAL:Animation=preload("res://opening/cinema/clips/D02_CrownSignal.res")
const DOUBLE_TACK:Animation=preload("res://opening/cinema/clips/D02_DoubleTack.res")
func _service_performance(t:float)->void:
    rig.position=Vector3.ZERO
    Rig.seat_d02_head(rig)
    _crate(t,false)
    stylus_grip.sample(-1.,bones.Hand_R,false)
    if is_instance_valid(kneel_hand) and norm_mesh!=null:kneel_hand.mesh=norm_mesh
    if t<31.55:
        _play_keys(CROWN_SIGNAL,Beats.performance_time(t)-Beats.performance_time(S.REAR_VIEW_END),1.)
    else:
        var elapsed:=Beats.performance_time(t)-Beats.performance_time(31.55)
        _play_keys(DOUBLE_TACK,elapsed,1.)
        partner.position+=DOUBLE_TACK.position_track_interpolate(0,elapsed)
        partner.quaternion=DOUBLE_TACK.rotation_track_interpolate(1,elapsed)*partner.quaternion
        if t>=Beats.PANEL_TOOL_IN and t<Beats.SET_DOWN:
            stylus_grip.sample(Beats.PANEL_WELD,bones.Hand_R,true)
    shin_target=(bones.LowerLeg_L as Node3D).to_global(Vector3(0.,-.324,-.17))
    grip_world=(bones.Hand_R as Node3D).to_global(GRIP)
    _blade(t,null)
    if is_instance_valid(repair):
        repair.visible=true
        repair.transform=Transform3D.IDENTITY
        if plate:
            plate.visible=false
            for band in straps:band.visible=t>=31.55
    _machine(t)
    set_shutdown(false)

var film_from:RefCounted
func sample(t: float, after: bool, keep_defeated: bool = false, route:RefCounted=null,out_time:float=-1.) -> void:
    t=S.remap(t)
    keeper_hand.restore()
    film_from=route
    var movement:=B.pairing(t)
    if route!=null:
        player.global_transform=route.transform_at(t)
    else:
        player.global_transform=Transform3D(Basis(Vector3.UP,B.heading(t)),B.player(t))
    var travel:=B.span(t)
    _restore_wait(movement,travel)
    if route==null and t>=S.REAR_VIEW_END and t<S.REPACK_ESTABLISH:
        _service_performance(t)
        return
    var notice_actor_t:=_notice_actor_clock(t) if route==null else t
    _joint_pose(notice_actor_t,movement,1.-S.edge(t,79.6,82.84)+S.edge(t,89.06,90.37),travel,route)
    # 09C: keep both short D02 socket offsets but don't freeze the keyed neck
    # hinge. Head travel is still limited individually below, as on every shot.
    var brace_time:=S.remap(t,true)
    if brace_time>51.78 and brace_time<70.04 and route==null:
        bones.Neck.position=Rig.D02_CHEST_TO_NECK
        bones.Head.position=Rig.D02_NECK_TO_HEAD
    else:
        Rig.seat_d02_head(rig)
    # The two mobile actors approach the exposed shin from the free side.
    # Both work surfaces keep their existing marks, beyond elbow reach.
    if t>=28. and t<31.16:
        player.global_position+=Beats.SERVICE_SPACE
    _crate(t,after)
    var response_time:=S.remap(t,true)
    var response_live:=route==null and response_time>=RESPONSE_LOOK_IN and response_time<RESPONSE_END
    if route==null and RESPONSE_APPROACH_LOOK_IN<=response_time and response_time<RESPONSE_LOOK_IN:
        # 11A2R: the visor catches Crate during the approach.
        # The final key matches the first authored 11A3 head pose.
        _play_keys(RESPONSE_APPROACH_LOOK,response_time-RESPONSE_APPROACH_LOOK_IN,1.)
    elif not response_live:_look_after_crate(response_time)
    # The 11A clip explicitly keys the eyes alongside the chest. The
    # generic posture helper must not pull her gaze away from the load.
    # The sprint track already keys the head across the old 72.03 seam.
    if (t<=72.03 and (route!=null or t<=SPRINT_IN)) or (t>=77.32 and not response_live):_clear_visor(response_time)
    if response_live:_play_keys(RESPONSE_LOOK,response_time-RESPONSE_LOOK_IN,1.)
    _survey(t)
    if route==null:
        EarlyAct.head(t,bones.Head)
        Middle.sera(self,brace_time)
    if Beats.among_scraps(t):
        var notice:=Beats.signal_key(1,notice_actor_t)
        var look_to:=partner.global_transform.orthonormalized()*Beats.BACK_CENTRE
        var face_mark:=partner.global_position+Vector3(.0,.976,.014)
        var study:=_damage_study(notice_actor_t) if route==null else 0.
        var eye:=NOTICE_DAMAGE.position_track_interpolate(2,notice_actor_t-31.345) if study>0. else notice
        if study>0.:
            var cue_neck:=NOTICE_DAMAGE.position_track_interpolate(3,notice_actor_t-31.345)
            var collar:=bones.Neck as Node3D
            # Carry the small vertical glance across both existing hinges.
            # The actual head basis below still aims at the torn vent.
            collar.rotation.x+=study*deg_to_rad(cue_neck.x)
            collar.rotation.z+=study*deg_to_rad(cue_neck.z)
        # Find the torn vent, hold, then follow the original reach cue.
        var look:=notice.lerp(eye,study)
        # Upper lip of the same torn opening (within the photographed
        # damage) leaves clearance for the hard lower edge of the visor.
        if study>0.:look_to.y+=.088*_vent_read(notice_actor_t)
        var point:Vector3=face_mark.lerp(look_to,maxf(.0,look.y))
        var down:=Basis.looking_at(point-bones.Head.global_position,Vector3.UP)
        var shelf:=Basis.from_euler(Vector3(-.508,1.123,.0))
        bones.Head.global_basis=shelf.slerp(down,look.x)
    elif 31.55<=t and t<34.697:
        var filling:float=S.hold(t,31.921,32.212,33.677,33.962)
        var final_q:Basis=bones.Head.global_basis
        var close:=1.-S.edge(t,34.283,34.697)
        var pitch:=lerpf(-48.5,-51.2,filling)
        var vision:=lerpf(-144.,-128.8,filling)
        var follow:=Basis.from_euler(Vector3(deg_to_rad(-59.6),deg_to_rad(.52*vision-54.),0.))
        var eye:=Basis.from_euler(Vector3(deg_to_rad(pitch),deg_to_rad(vision),.0))
        bones.Neck.global_basis=bones.Neck.global_basis.slerp(follow,close)
        bones.Head.global_basis=final_q.slerp(eye,close)
    _shared_attention(t)
    Stops.euler(bones.Head,Stops.HEAD_MIN,Stops.HEAD_MAX)
    var lock_roll:=S.hold(t,76.28,76.39,78.30,78.76)
    Stops.arm(bones,lerpf(Stops.WRIST_ROLL,2.,lock_roll))
    if route==null and 33.35<t and t<34.749:
        var answer:=Beats.LOOK_UP.position_track_interpolate(1,t)
        var joint:Node3D=bones.Neck
        var face:Node3D=bones.Head
        var was:=face.global_basis
        var tie:=Basis.from_euler(Vector3(deg_to_rad(-65.+23.5*answer.z),deg_to_rad(-122.+29.*answer.z),0.))
        joint.global_basis=joint.global_basis.slerp(tie,answer.x)
        var held:=Basis.from_euler(Vector3(deg_to_rad(-54.7),deg_to_rad(-149.),0.))
        var back:=Basis.looking_at(partner.global_position+Vector3(.0,.897,.0)-face.global_position,Vector3.UP)
        face.global_basis=was.slerp(held.slerp(back,answer.y),answer.x)
    if route==null and 31.55<=t and t<34.70:_bench_attention(t)
    # Shelter: lower onto the right knee, keep the load on the left foot,
    # look past the departing crane, stand and resume an ordinary walk.
    if route==null and t>=9.72 and t<16.5:
        var covered:=t-9.72
        player.global_transform=Transform3D(Basis(SHELTER.rotation_track_interpolate(1,covered)),SHELTER.position_track_interpolate(0,covered))
        rig.position=Vector3.ZERO
        _play_keys(SHELTER,covered,1.)
        # Straighten over the original planted feet, without changing the
        # check from cover, the path past the sheet, or the next reach.
        if t>=SHELTER_EXIT_START:
            _play_keys(SHELTER_EXIT,t-SHELTER_EXIT_START,1.)
    # Film only: the owner-edited F36..47 interval is protected, including
    # its hit key. Restore authored rotations through both new handles.
    # Formerly the generic arm correction snapped back at F57, before
    # the recovery had completed. F16/F62 are unchanged exit anchors.
    if route==null and t>=74.293922+1.4413323 and t<=74.293922+2.889415:
        var clip:=B.FLIGHT
        var local_time:=t-74.293922
        for k in clip.get_track_count():
            if clip.track_get_type(k)!=Animation.TYPE_ROTATION_3D:continue
            var path:=clip.track_get_path(k)
            var part:=bones.get(str(path.get_name(path.get_name_count()-1))) as Node3D
            if part:part.quaternion=clip.rotation_track_interpolate(k,local_time)
    # One forward prop motion. Only the upper chain changes outside
    # the approved sequence, with no resting grip inserted at the cut.
    if route==null and t>=74.293922 and t<77.21667:
        if t<74.293922+1.4413323 or t>74.293922+2.889415:
            for i in B.FLIGHT.get_track_count():
                var path2:=B.FLIGHT.track_get_path(i)
                var name2:=String(path2.get_name(path2.get_name_count()-1))
                if name2 in ["Shoulder_R","UpperArm_R","Forearm_R","Hand_R"]:
                    (bones[name2] as Node3D).quaternion=B.FLIGHT.rotation_track_interpolate(i,t-74.293922)
    elif route==null and t>=77.21667 and t<77.21667+RECOVERY_DROP.length:
        _play_keys(RECOVERY_DROP,t-77.21667,1.)
    # Film-only clearance after landing and outside the protected flight.
    # Swing the retained grip a few degrees on its two shorter axes.
    # The arm remains where it was, the prop stays under its hand.
    if route==null and 77.97<t and t<RESPONSE_GRIP_IN:
        var quiet_carry:=smoothstep(77.97,78.17,t)*(1.-smoothstep(80.86,81.43,t))
        var wrist:Node3D=bones.Hand_R
        var pin:=Vector3.RIGHT.rotated(Vector3.UP,deg_to_rad(3.)*quiet_carry).rotated(Vector3.BACK,deg_to_rad(-9.)*quiet_carry)
        wrist.quaternion=(wrist.quaternion*Quaternion(Vector3.RIGHT,pin)).normalized()
    # 10CG / 10C. The open palm, leg contacts and door edge were fitted
    # together. These keys include the original rig's vertical clearance.
    if route==null and t>=70.94 and t<72.03:
        rig.position=Vector3.ZERO
        _play_keys(Rescue.PALM_EXIT,t-70.94,1.)
    if route==null and response_time>=S.RESCUE_DECIDE and response_time<S.RESCUE_DOOR_INSERT:
        _play_keys(DECISION,response_time-S.RESCUE_DECIDE,1.)
    if route==null and t>=DOOR_HOLD_START and t<DOOR_HOLD_END:
        _play_keys(DOOR_HOLD,t-DOOR_HOLD_START,1.)
    # The right arm arrives from the side before its fingers fold.
    # Hip, knee and toe keys counter the reach; no detached wrist offset.
    if route==null and t>=72.116111111 and t<=72.239722222:
        rig.position=Vector3.ZERO
        _play_keys(PICK_THROUGH,t-72.116111111,1.)
    # Fire builds through the fourth sputter. Maintain the drive until
    # the planting foot takes the load, then return to ArcFlight.
    if route==null and t>=72.244 and t<=76.238:
        rig.position=Vector3.ZERO
        _play_keys(RESCUE_DRIVE,t-72.244,1.)
    if route==null and t>=STRIDE.START and t<=STRIDE.FINISH:
        # The pelvis and both hinged legs were authored against the enlarged
        # sole marks. The original fitted grip, lean and jump stay in place.
        _play_keys(LONG_STRIDE,t-STRIDE.START,1.)
    # Keep both short neck offsets. Calibrate only the visor pitch/yaw
    # through the collision windows, not the hand, the arc or float pose.
    if route==null and t>76.238 and t<77.072:
        var visor:=bones.Head as Node3D
        if t<76.442:
            var load:=S.edge(t,76.333,76.435)
            var read:=Vector3(17.+4.*load,-21.-7.*load,-11.235-4.45*load)
            visor.quaternion=Quaternion.from_euler(read*(PI/180.)).slerp(visor.quaternion,S.edge(t,76.392,76.442))
        elif t>76.475:
            var lift:=S.hold(t,76.475,76.54,76.559,76.61)
            visor.rotation_degrees.x+=6.72*lift
            var release:=S.hold(t,76.602,76.648,76.855,77.069)
            visor.quaternion=visor.quaternion.slerp(Quaternion.from_euler(Vector3(15.8,-49.5,-13.1)*(PI/180.)),release)
    if route==null and t>77.018 and t<77.208:
        rig.position.y+=.0022*S.hold(t,77.018,77.076,77.149,77.208)
    if route==null and t>77.16 and t<82.94:
        rig.position.y+=.000085*S.hold(t,77.16,77.19,82.74,82.94)
    if route==null:
        _door_and_first_steps(t)
        _exit_launch(t)
    stylus_grip.sample(-1.,bones.Hand_R,false)
    # All early-return pose tracks must select a hand even on direct seeks.
    if route==null and t>=70.94 and t<89.15:_relax_plate(t)
    elif is_instance_valid(kneel_hand) and (kneel_hand.mesh in palm_open or kneel_hand.mesh in pickup_grips or kneel_hand.mesh in door_grips):
        _relax_plate(t)
    # The 11A shoulder give is in ArcFlight. Keep the grip in its original local axes.
    # Parent the prop on the final hand, after the private pose track.
    if t>=33.64 and t<34.684:_lower_iron(t)
    if t>=31.16 and t<34.79:_seat_work_helmet(t)
    if route==null and 34.216<=t and t<S.REPACK_CUT:
        # 04D: meet Crate’s look before he reaches for his box, without a nod.
        # Use the edited head pose after collar seating; never move the arm.
        var answer_weight:=S.hold(t,34.216,S.REPACK_ESTABLISH,34.553,S.REPACK_CUT)
        var face:=bones.Head as Node3D
        face.quaternion=face.quaternion.slerp(Beats.LOOK_UP.rotation_track_interpolate(2,t),answer_weight)
    if route==null and t>=Beats.PANEL_TOOL_IN and t<Beats.PANEL_TOOL_OUT:_tack_back_panel(t)
    if route==null and t>Beats.PANEL_TOOL_OUT and t<TrackWork.REACH_OUT:_seat_keeper(t)
    if route==null and t>33.015 and t<33.79:_tack_keeper(t)
    stylus_grip.sample(t,bones.Hand_R,route==null)
    # 04CW: replay the original held weld mark and the authored outgoing arm.
    # The final wrist already determines the separate rigid prop transform.
    if route==null and t>=33.639 and t<=33.796:
        _play_keys(WELD_TO_RISE,t-33.639,1.)
    if route==null and GIRDER_DRIVE_IN<t and t<GIRDER_DRIVE_OUT:_play_girder_drive(t)
    lab_camera_delta=0.
    lab_crane_delta=0.
    lab_sole_pose=false
    if route==null and not after:
        # The rescued cast rejoins the untouched original epilogue.
        var pace:=Beats.performance_time(t)
        _lab_scene_onset(t,pace)
        _sprint_lab(t)
        _lab_jump_kick(t)
        if ONSET<pace and pace<EXIT_END:lab_sole_pose=true
    grip_world=(bones.Hand_R as Node3D).to_global(GRIP)
    _blade(t,route)
    if route==null and tool.visible and t<TAKE and t>=71.374:
        tool.global_position.z+=LAB_IRON_MARK_SHIFT
        tracked_grip.z+=LAB_IRON_MARK_SHIFT
    if route==null and lab_crane_delta!=0.:
        partner.global_position.z+=lab_crane_delta
    if is_instance_valid(repair):
        repair.visible=t>=Beats.SHIN_LOCK
        var shin:=bones.LowerLeg_L as Node3D
        repair.transform=Transform3D.IDENTITY
        if plate:
            # The original facing is replaced by the one physical carried plate.
            plate.visible=false
            for band in straps:band.visible=t>=31.55
    if after:_departure(out_time if out_time>=S.END else t,keep_defeated)
    else:
        _machine(t)
        set_shutdown(false)
    if route==null and lab_crane_delta!=0.:
        salvage.global_position.z+=lab_crane_delta

# D02 bends toward the right hip before extending the elbow. This solved
# pose puts the actual nozzle on the floor before release, with both
# original feet fixed. The deposited rigid tool is no longer on the dock.
const FLOOR_REACH:={
    "Torso":Quaternion(-0.2392733090,0.0189786174,-0.3737384544,0.8959395423),
    "Chest":Quaternion(-.43768028,.12918704,.00688903,.88977482),
    "UpperArm_R":Quaternion(0.3896183713, 0.1491936863, -0.1436171121, 0.8973922742),
    "Forearm_R":Quaternion(0.0000000000,0.1839318635,0.0000000000,0.9829389959),
    "Hand_R":Quaternion(0.1164695507,-0.2981429724,0.0581045589,0.9456053469)
}
const WELD_TO_RISE:Animation=preload("res://opening/cinema/clips/D04_WeldToRise.tres")

func _lower_iron(t:float)->void:
    var f:=S.hold(t,33.62,34.053,34.091,34.462)
    var tip:=bones.Head as Node3D
    var collar:=bones.Neck as Node3D
    var keep:=tip.global_basis
    for key in FLOOR_REACH:
        var bone:=bones[key] as Node3D
        bone.quaternion=bone.quaternion.slerp(FLOOR_REACH[key],f)
    # Roll the ribcage about its actual shoulder socket, not about the
    # neck. The wrist, elbow, two short neck offsets and both feet remain
    # seated. The visor tracks R2 without folding through the torn flank.
    var open:=S.hold(t,33.545,33.731,34.488,34.684)
    var chest:=bones.Chest as Node3D
    var socket:=bones.Shoulder_R as Node3D
    var upper:=bones.UpperArm_R as Node3D
    var arm:=upper.global_basis
    chest.basis=chest.basis*Basis(socket.position.normalized(),deg_to_rad(35.)*open)
    upper.global_basis=arm
    collar.quaternion=collar.quaternion.slerp(Quaternion.IDENTITY,open)
    var sight:=partner.global_position+Vector3(.0,.931,.0)-tip.global_position
    var look:=Basis.looking_at(sight,chest.global_basis.y.normalized())
    tip.global_basis=keep.orthonormalized().slerp(look,open)
    Stops.euler(tip,Stops.HEAD_MIN,Stops.HEAD_MAX)
    Stops.arm(bones)

# The D02 helmet has a lower rear lip next to the exposed left socket.
# Keep both authored neck lengths, carry rotation on the hinged mask and
# use only the free cone measured against the collar and shoulder.
func _seat_work_helmet(t:float)->void:
    var weight:=1.-S.edge(t,34.738,34.79)
    var neck:=bones.Neck as Node3D
    var visor:=bones.Head as Node3D
    var chest:=bones.Chest as Node3D
    var direction:=chest.global_basis.orthonormalized().inverse()*(-visor.global_basis.z.normalized())
    var tilt:=clampf(asin(clampf(direction.y,-1.,1.)),.0122,.291)
    var yaw:=clampf(atan2(-direction.x,-direction.z),-.94,.94)
    var look:=Basis.from_euler(Vector3(tilt,yaw,.0)).get_rotation_quaternion()
    neck.quaternion=neck.quaternion.slerp(Quaternion.IDENTITY,weight)
    visor.quaternion=visor.quaternion.slerp(look,weight)

# SKETCH ONLY. The mark freezes forward root motion; limbs are composed first.
# Right and left use one alternating locked-root cycle in a side-screen dailies.
# Key time domain is not playback rate. Godot set units and metres are 1:1.
const LAB_DURATION:=.620
const LAB_VIEW_START:=132.651
const LAB_WAIST_MARK:=Vector3(-.015,0.,17.280)
const DRIVE_CONTACT:=132.925
const ONSET:=132.465
const EXIT_END:=133.425
# The -4.5027 m/s displacement cancels the measured +4.5027 m/s
# from the actual sole in the locked-root animation. Only after release.
const MATCHED_PACE:=4.502688172

func _lab_arm(right:bool, shoulder_pitch:float, flex:float, release:float)->void:
    var s:float=1. if right else -1.
    var side:String="R" if right else "L"
    var upper:Node3D=bones["UpperArm_"+side]
    var elbow:Node3D=bones["Forearm_"+side]
    var hand:Node3D=bones["Hand_"+side]
    var shoulder_line:=Vector3(.51*s,-cos(shoulder_pitch),sin(shoulder_pitch)).normalized()
    var fore_line:=Vector3(.23*s,-cos(shoulder_pitch-flex),sin(shoulder_pitch-flex)).normalized()
    var pole:=shoulder_line.cross(fore_line).normalized()
    var a:=shoulder_line*s
    var b:=fore_line*s
    upper.global_basis=Basis(a,pole,a.cross(pole)).orthonormalized()
    elbow.global_basis=Basis(b,pole,b.cross(pole)).orthonormalized()
    hand.global_basis=elbow.global_basis*Basis(Vector3.RIGHT,s*release)

func _lab_ankle(chain:Array, x:float, z:float, peak:Vector3)->void:
    var foot:Node3D=chain[5]
    var goal:=Transform3D(Basis(Vector3.RIGHT,peak.z),Vector3(x,peak.y,z+peak.x))
    # Rig preserves lengths, hinges, and natural sagittal knee rather than scaling.
    rig._fit_hinge_ankle_goal(chain,goal,Quaternion.IDENTITY,Quaternion(Vector3.RIGHT,-1.))
    foot.global_basis=goal.basis

func _lab_stride(phase:float)->Vector3:
    # Ankle travel, boot elevation, roll. Stance has a deliberate linear speed.
    if phase<=.24:return Vector3(lerpf(-.355,.315,phase/.24),.201,0.)
    return _exit_path(phase,[
        Vector4(.24,.315,.201,0.),Vector4(.305,.486,.238,-.43),
        Vector4(.365,.606,.426,-.59),Vector4(.425,.642,.638,-.68),
        Vector4(.49,.529,.742,-.55),Vector4(.59,.260,.656,-.34),
        Vector4(.68,-.128,.554,-.07),Vector4(.76,-.398,.454,.11),
        Vector4(.84,-.481,.336,.12),Vector4(.92,-.448,.254,.06),
        Vector4(1.,-.355,.201,0.)
    ])

func _sprint_lab(t:float)->void:
    var s:=Beats.performance_time(t)
    if ONSET<s and s<DRIVE_CONTACT:
        _sprint_takeoff(s)
        return
    if s<DRIVE_CONTACT or s>EXIT_END:return
    var phase:=fposmod((s-DRIVE_CONTACT+.000002)/LAB_DURATION,1.)
    var step:=fposmod(phase*2.,1.)
    var hips:Node3D=bones.Waist
    var torso:Node3D=bones.Torso
    var chest:Node3D=bones.Chest
    var head:Node3D=bones.Head
    var bounce:=_exit_path(step,[Vector4(0.,.841,0.,0.),Vector4(.19,.786,0.,0.),Vector4(.42,.823,0.,0.),Vector4(.66,.911,0.,0.),Vector4(.81,.904,0.,0.),Vector4(1.,.841,0.,0.)]).x
    var delta:=sin((phase-.06)*TAU)
    var bend:=deg_to_rad(43.+4.5*sin((step+.19)*TAU))
    var origin:=LAB_WAIST_MARK+Vector3(delta*.019,bounce,-(s-DRIVE_CONTACT)*MATCHED_PACE)
    player.global_position.z+=origin.z-hips.global_position.z
    hips.global_position=origin
    hips.global_basis=Basis(Vector3.UP,-delta*.17)*Basis(Vector3.RIGHT,-bend*.47)
    torso.global_basis=Basis(Vector3.UP,delta*.17)*Basis(Vector3.RIGHT,-bend)
    chest.global_basis=Basis(Vector3.UP,delta*.26)*Basis(Vector3.RIGHT,-bend*1.02)
    head.global_basis=Basis(Vector3.UP,-.02)*Basis(Vector3.RIGHT,-.12)
    for chain:Array in rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        var right:bool=chain[5].name==&"Foot_R"
        var u:=fposmod(phase+(0. if right else .5),1.)
        _lab_ankle(chain,LAB_WAIST_MARK.x+(.192 if right else -.192),origin.z,_lab_stride(u))
    var arm_phase:=_exit_path(phase,[Vector4(0.,1.18,0.,0.),Vector4(.11,.91,0.,0.),Vector4(.25,.39,0.,0.),Vector4(.38,-.31,0.,0.),Vector4(.5,-.40,0.,0.),Vector4(.58,-.36,0.,0.),Vector4(.71,.18,0.,0.),Vector4(.84,.86,0.,0.),Vector4(1.,1.18,0.,0.)]).x
    var op_phase:=fposmod(phase+.5,1.)
    var other:=_exit_path(op_phase,[Vector4(0.,1.18,0.,0.),Vector4(.11,.91,0.,0.),Vector4(.25,.39,0.,0.),Vector4(.38,-.31,0.,0.),Vector4(.5,-.40,0.,0.),Vector4(.58,-.36,0.,0.),Vector4(.71,.18,0.,0.),Vector4(.84,.86,0.,0.),Vector4(1.,1.18,0.,0.)]).x
    _lab_arm(true,arm_phase,1.09+.51*maxf(0.,arm_phase),.17)
    _lab_arm(false,other,1.09+.51*maxf(0.,other),.17)


func _sprint_takeoff(sec:float)->void:
    var hips:Node3D=bones.Waist
    var torso:Node3D=bones.Torso
    var chest:Node3D=bones.Chest
    var head:Node3D=bones.Head
    var upperR:Node3D=bones.UpperArm_R
    var elbowR:Node3D=bones.Forearm_R
    var wristR:Node3D=bones.Hand_R
    var upperL:Node3D=bones.UpperArm_L
    var elbowL:Node3D=bones.Forearm_L
    var wristL:Node3D=bones.Hand_L
    var oldr:Basis=upperR.global_basis
    var oldfr:Basis=elbowR.global_basis
    var oldwr:Basis=wristR.global_basis
    var oldl:Basis=upperL.global_basis
    var oldfl:Basis=elbowL.global_basis
    var oldwl:Basis=wristL.global_basis
    var a:=sec-ONSET
    var w:=S.edge(sec,ONSET,132.635)
    # Left boot already lands on the sill, no fresh small corrective step.
    var drive:=_exit_path(a,[
        Vector4(0.,.853,18.432,.38),Vector4(.055,.827,18.382,.43),
        Vector4(.13,.786,18.249,.56),Vector4(.20,.763,18.067,.78),
        Vector4(.247,.787,17.921,.86),Vector4(.310,.869,17.801,.95),
        Vector4(.367,.913,17.674,.86),Vector4(.404,.906,17.530,.84),
        Vector4(.460,.841,17.280,.80)])
    var origin:=Vector3(lerpf(.060,LAB_WAIST_MARK.x,a/.460),drive.x,drive.y)
    var blended:=hips.global_position.lerp(origin,w)
    player.global_position.z+=blended.z-hips.global_position.z
    hips.global_position=blended
    hips.global_basis=hips.global_basis.orthonormalized().slerp(Basis(Vector3.RIGHT,-drive.z*.47),w)
    torso.global_basis=torso.global_basis.orthonormalized().slerp(Basis(Vector3.RIGHT,-drive.z),w)
    chest.global_basis=chest.global_basis.orthonormalized().slerp(Basis(Vector3.RIGHT,-drive.z),w)
    head.global_basis=head.global_basis.orthonormalized().slerp(Basis(Vector3.RIGHT,-.12)*Basis(Vector3.UP,-.02),w)
    var r:=_exit_path(a,[
        Vector4(0.,18.578,.209,0.),Vector4(.115,18.578,.204,0.),
        Vector4(.18,18.575,.282,-.12),Vector4(.236,18.536,.467,-.35),
        Vector4(.295,18.350,.521,-.42),Vector4(.340,17.994,.47,-.20),
        Vector4(.388,17.543,.382,.02),Vector4(.430,17.095,.292,.04),
        Vector4(.460,16.925,.201,0.)])
    var l:=_exit_path(a,[
        Vector4(0.,17.982,.201,0.),Vector4(.23,17.982,.201,0.),
        Vector4(.28,18.02,.234,-.11),Vector4(.334,18.035,.284,-.42),
        Vector4(.382,18.010,.444,-.60),Vector4(.415,17.989,.621,-.66),
        Vector4(.460,17.831,.739,-.53)])
    for chain:Array in rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        var right:bool=chain[5].name==&"Foot_R"
        var boot:Node3D=chain[5]
        var x:=lerpf(.311,LAB_WAIST_MARK.x+.192,S.edge(a,.15,.44)) if right else -.205
        var goal:=Vector3(x,r.y,r.x) if right else Vector3(x,l.y,l.x)
        var pitch:float=r.z if right else l.z
        _lab_ankle(chain,lerpf(boot.global_position.x,goal.x,w),0.,Vector3(lerpf(boot.global_position.z,goal.z,w),lerpf(boot.global_position.y,goal.y,w),pitch*w))
    # Contact hand releases first, elbow beats aft and joins the swing. It
    # does not hang out by the door while an extra step runs under the hips.
    var q:=S.edge(sec,132.545,132.716)
    var arm_act:=_exit_path(a,[Vector4(0.,.1,.2,0.),Vector4(.20,.65,.15,0.),
      Vector4(.27,1.30,-.05,0.),Vector4(.34,1.00,-.30,0.),Vector4(.460,1.18,-.40,0.)])
    _lab_arm(true,arm_act.x,1.09+.51*maxf(0.,arm_act.x),.17)
    var newr:=upperR.global_basis
    var newfr:=elbowR.global_basis
    var newwr:=wristR.global_basis
    upperR.global_basis=oldr.orthonormalized().slerp(newr,q)
    elbowR.global_basis=oldfr.orthonormalized().slerp(newfr,q)
    wristR.global_basis=oldwr.orthonormalized().slerp(newwr,q)
    _lab_arm(false,arm_act.y,1.09+.51*maxf(0.,arm_act.y),.17)
    var newl:=upperL.global_basis
    var newfl:=elbowL.global_basis
    var newwl:=wristL.global_basis
    upperL.global_basis=oldl.orthonormalized().slerp(newl,q)
    elbowL.global_basis=oldfl.orthonormalized().slerp(newfl,q)
    wristL.global_basis=oldwl.orthonormalized().slerp(newwl,q)

# Film staging applied as one rig-relative transform per continuous shot.
# Approaching the newly measured stride never drags a ground contact.
const LAB_IRON_MARK_SHIFT:=-1.79
const LAB_RUN_ON:=134.940
const LAB_ACCEL_TIME:=.200
const LAB_RUN_Z:=12.699
const LAB_ENTRY_RATE:=2.18
const LAB_CONTACT_PHASE:=.133
# At nominal ignition, the new uninterrupted run is already this far on.
const LAB_OLD_RESTART:=137.83
const LAB_OLD_RESTART_Z:=11.50
const LAB_NEW_RESTART_Z:=LAB_RUN_Z-LAB_ACCEL_TIME*(LAB_ENTRY_RATE+MATCHED_PACE)*.5-(LAB_OLD_RESTART-LAB_RUN_ON-LAB_ACCEL_TIME)*MATCHED_PACE
const LAB_CRANE_EXTEND:=-5.46+(LAB_NEW_RESTART_Z-LAB_OLD_RESTART_Z)
const LAB_LAST_CLEAN_STRIKE:=140.37
const LAB_JUMP_MATCH:=140.577
var lab_camera_delta:float=0.
var lab_crane_delta:float=0.
var lab_sole_pose:bool=false

func _lab_scene_onset(t:float,s:float)->void:
    lab_camera_delta=0.
    lab_crane_delta=0.
    lab_sole_pose=false
    # The last view of the real yard is 10B. The display clock differs
    # from the retimed actor clock by up to 2.66 s. Move the full crane
    # group only on the reverse angle into the container, never during 09A.
    if t<S.remap(S.RESCUE_DECIDE):return
    var crane_mark:=lab_boost_crane_offset() if t>=S.BOOST_RUN_CUT else LAB_CRANE_EXTEND
    lab_crane_delta=crane_mark
    # Retain the original prop draw and its grip-space contact throughout
    # the pick. In 10CR only the position on the unchanged physical floor changes.
    if s<133.421:return
    # The original grasp and the step under the load complete together.
    # The next already-planted right foot drives out; no stop for the starter.
    if LAB_RUN_ON<=s and s<LAB_JUMP_MATCH:
        _lab_armed_run(s)
        return
    var mark:=LAB_IRON_MARK_SHIFT if s<LAB_RUN_ON else lab_boost_crane_offset()
    player.global_position.z+=mark
    lab_camera_delta=mark

static func _lab_armed_forward(s:float)->float:
    var dt:=maxf(0.,s-LAB_RUN_ON)
    var a:=minf(dt,LAB_ACCEL_TIME)
    return LAB_ENTRY_RATE*a+(MATCHED_PACE-LAB_ENTRY_RATE)*a*a/(2.*LAB_ACCEL_TIME)+maxf(0.,dt-LAB_ACCEL_TIME)*MATCHED_PACE+lab_boost_gain(s)

const LAB_BOOST_RATE:=6.90
const LAB_BOOST_RAMP:=.34

static func lab_boost_burn(s:float)->float:
    return s-Beats.performance_time(S.BOOST_LIGHT)

static func lab_boost_gain(s:float)->float:
    # Integrated ease of genuine speed. The sole phase and world rail use the
    # same arc length; no frame advance, filtering, or simulated scrolling.
    var burn:=maxf(0.,lab_boost_burn(s))
    var u:=clampf(burn/LAB_BOOST_RAMP,0.,1.)
    return (LAB_BOOST_RATE-MATCHED_PACE)*(LAB_BOOST_RAMP*(u*u*u-.5*u*u*u*u)+maxf(0.,burn-LAB_BOOST_RAMP))

static func lab_boost_crane_offset()->float:
    # Match the cumulative extra distance right at the original jump join.
    return LAB_CRANE_EXTEND-lab_boost_gain(LAB_JUMP_MATCH)

static func lab_armed_visual_z(s:float)->float:
    return LAB_RUN_Z-_lab_armed_forward(s)

func _lab_boost_stride(u:float)->Vector3:
    if u<=.24:return _lab_stride(u)
    # Same planted portion; push farther behind right at toe-off, recover
    # under the hip before reaching next contact, not both knees folded.
    return _exit_path(u,[
        Vector4(.24,.315,.201,0.),Vector4(.292,.535,.223,-.52),
        Vector4(.347,.659,.302,-.71),Vector4(.407,.701,.523,-.72),
        Vector4(.476,.608,.710,-.64),Vector4(.557,.336,.723,-.41),
        Vector4(.626,.031,.657,-.21),Vector4(.712,-.290,.505,.025),
        Vector4(.798,-.475,.385,.137),Vector4(.887,-.461,.289,.082),
        Vector4(.950,-.402,.235,.043),Vector4(1.,-.355,.201,0.)
    ])

func _lab_armed_run(s:float)->void:
    var hips:Node3D=bones.Waist
    var trunk:Node3D=bones.Torso
    var chest:Node3D=bones.Chest
    var head:Node3D=bones.Head
    var old:=hips.global_position
    var progress:=_lab_armed_forward(s)
    var turn:=LAB_CONTACT_PHASE+progress/(LAB_DURATION*MATCHED_PACE)
    var phase:=fposmod(turn,1.)
    var step:=fposmod(phase*2.,1.)
    var b:=_exit_path(step,[Vector4(0.,.841,0.,0.),Vector4(.19,.786,0.,0.),Vector4(.42,.823,0.,0.),Vector4(.66,.911,0.,0.),Vector4(.81,.904,0.,0.),Vector4(1.,.841,0.,0.)]).x
    var body_z:=LAB_RUN_Z-progress
    var weight:=S.edge(s,LAB_RUN_ON,LAB_RUN_ON+.113)*(1.-S.edge(s,LAB_LAST_CLEAN_STRIKE,LAB_JUMP_MATCH))
    # Distinct rail transform follows the world travel, not screen space.
    # A short same-world blend occurs only at the known takeoff mark.
    body_z=lerpf(body_z,old.z+lab_boost_crane_offset(),S.edge(s,LAB_LAST_CLEAN_STRIKE,LAB_JUMP_MATCH))
    var shift:=body_z-old.z
    player.global_position.z+=shift
    lab_camera_delta=shift
    # Preserve the established iron direction through all original axial
    # beats. Only the free arm gets sprint pump; maintain two distinct jobs.
    var hand:Node3D=bones.Hand_R
    var arm:Node3D=bones.UpperArm_R
    var fore:Node3D=bones.Forearm_R
    var ra:=arm.global_basis
    var rf:=fore.global_basis
    var rw:=hand.global_basis
    var hr:=head.global_basis
    var burn:=lab_boost_burn(s)
    var shove:=S.edge(burn,.012,.265)
    var kick:=S.edge(burn,.035,.328)
    var motion:=sin((phase-.06)*TAU)
    b=lerpf(b,.822+(b-.845)*.80,shove)
    var bend:=deg_to_rad(43.+4.5*sin((step+.19)*TAU)+13.5*shove)
    hips.global_position.y=lerpf(hips.global_position.y,b,weight)
    hips.global_basis=hips.global_basis.orthonormalized().slerp(Basis(Vector3.UP,-motion*.17)*Basis(Vector3.RIGHT,-bend*lerpf(.47,.59,shove)),weight)
    trunk.global_basis=trunk.global_basis.orthonormalized().slerp(Basis(Vector3.UP,motion*.16)*Basis(Vector3.RIGHT,-bend),weight)
    chest.global_basis=chest.global_basis.orthonormalized().slerp(Basis(Vector3.UP,motion*.20)*Basis(Vector3.RIGHT,-bend),weight)
    head.global_basis=Basis(Vector3.RIGHT,-deg_to_rad(5.5)*shove*weight)*hr
    arm.global_basis=ra
    fore.global_basis=rf
    hand.global_basis=rw
    for chain:Array in rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        var right:bool=chain[5].name==&"Foot_R"
        var turn_foot:=turn+(0. if right else .5)
        var u:=fposmod(turn_foot,1.)
        var boot:Node3D=chain[5]
        var v:=_lab_stride(u).lerp(_lab_boost_stride(u),kick)
        var lane_in:=.193 if right else -.231
        var lane_run:=-.188 if right else -.519
        var support:=floorf(turn_foot)
        var x_prev:=lerpf(lane_in,lane_run,clampf(support/4.,0.,1.))
        var x_next:=lerpf(lane_in,lane_run,clampf((support+1.)/4.,0.,1.))
        var x:=lerpf(x_prev,x_next,S.edge(u,.25,.90))
        _lab_ankle(chain,lerpf(boot.global_position.x,x,weight),0.,Vector3(lerpf(boot.global_position.z,body_z+v.x,weight),lerpf(boot.global_position.y,v.y,weight),lerpf(boot.global_basis.get_euler().x,v.z,weight)))
    var larm:=_exit_path(fposmod(phase+.5,1.),[Vector4(0.,1.18,0.,0.),Vector4(.11,.91,0.,0.),Vector4(.25,.39,0.,0.),Vector4(.38,-.31,0.,0.),Vector4(.5,-.40,0.,0.),Vector4(.58,-.36,0.,0.),Vector4(.71,.18,0.,0.),Vector4(.84,.86,0.,0.),Vector4(1.,1.18,0.,0.)]).x
    var u:Node3D=bones.UpperArm_L
    var e:Node3D=bones.Forearm_L
    var wr:Node3D=bones.Hand_L
    var a:=u.global_basis
    var c:=e.global_basis
    var d:=wr.global_basis
    _lab_arm(false,larm,1.09+.51*maxf(0.,larm),.17)
    var at:=u.global_basis
    var ct:=e.global_basis
    var dt:=wr.global_basis
    u.global_basis=a.orthonormalized().slerp(at,weight)
    e.global_basis=c.orthonormalized().slerp(ct,weight)
    wr.global_basis=d.orthonormalized().slerp(dt,weight)
    _lab_side_brace(s)
    lab_sole_pose=true

# Preserve the loaded shoulder/elbow/wrist and the opposite braced elbow
# as an authored chest-relative pose. The grasped girder remains a child
# of Hand_R. Prop rotation is never faked or detached to freeze it.
const LAB_BRACED_MARQUE:={
    &"UpperArm_R":Quaternion(-0.1045972407,-0.2768641710,-0.2320411056,0.9265865088),
    &"Forearm_R":Quaternion(-0.0311398022,0.0101415655,-0.2526142895,0.9670127034),
    &"Hand_R":Quaternion(0.1645307839,0.1980886012,-0.2295112461,0.9386240840),
    &"UpperArm_L":Quaternion(0.8703601956,0.4636225402,0.0972515792,-0.1344225109),
    &"Forearm_L":Quaternion(0.6232182384,0.2808176875,0.6152917147,-0.3926278353),
    &"Hand_L":Quaternion(0.6543014050,0.2275671065,0.6369110346,-0.3383005559)
}

func _lab_side_brace(s:float)->void:
    var thrust:=lab_boost_burn(s)
    var cut:=Beats.performance_time(S.BOOST_RUN_CUT)
    # Hold through the last frame of this shot. The next angle gets only
    # a very short existing-pose settle, not a new stop.
    var settle:=S.edge(thrust,.028,.162)*(1.-S.edge(s,cut,cut+.118))
    if settle<=0.:return
    var chest:Node3D=bones.Chest
    var shoulder_frame:=chest.global_basis.orthonormalized()
    for limb:StringName in LAB_BRACED_MARQUE:
        var part:Node3D=bones[limb]
        var before:=part.global_basis.orthonormalized()
        var aim:=shoulder_frame*Basis(LAB_BRACED_MARQUE[limb])
        part.global_basis=before.slerp(aim,settle)


# One loaded step and release. These offsets act on the real skeleton only
# after the last running stride. No source-clock change is made; the iron
# remains attached and we return to the untouched aerial ArcFlight.
const LAB_LAUNCH_BEGIN:=75.850
const LAB_LAUNCH_JOIN:=76.315
const LAB_LAUNCH_DECK_TOE:=Vector3(-.506,.066,-19.180)
const LAB_LAUNCH_TOE_SAMPLE:=Vector3(0.,-.143,-.292)

func _lab_jump_kick(t:float)->void:
    if t<=LAB_LAUNCH_BEGIN or t>=LAB_LAUNCH_JOIN:return
    var waist:Node3D=bones.Waist
    var left:Node3D=bones.Foot_L
    var right:Node3D=bones.Foot_R
    var l0:=left.global_transform
    var r0:=right.global_transform
    var brace:=_exit_path(t,[
        Vector4(75.826,0.,0.,0.),Vector4(75.850,0.,0.,0.),
        Vector4(75.904,-.055,-.018,0.),Vector4(75.953,-.095,-.036,0.),
        Vector4(75.992,-.105,-.054,.025),Vector4(76.022,-.091,-.072,.08),
        Vector4(76.056,-.042,-.092,.24),Vector4(76.087,.028,-.111,.49),
        Vector4(76.119,.103,-.133,.79),Vector4(76.156,.166,-.167,1.),
        Vector4(76.190,.153,-.179,.85),Vector4(76.232,.092,-.141,.50),
        Vector4(76.280,.017,-.049,.15),Vector4(76.315,0.,0.,0.),
        Vector4(76.330,0.,0.,0.)
    ])
    # Check centre of mass passes over the planted forefoot before release.
    brace*=1.-S.edge(t,76.281,LAB_LAUNCH_JOIN)
    var crouch:=Vector3(0.,brace.x,brace.y)
    waist.global_position+=crouch
    var toe_pin:=S.edge(t,75.850,75.896)*(1.-S.edge(t,76.109,76.164))
    var kick:=maxf(0.,brace.z)
    var toe_roll:=S.hold(t,76.020,76.094,76.116,76.204)
    var l_rot:=Basis(Vector3.RIGHT,-.12*toe_roll)*l0.basis.orthonormalized()
    var natural_toe:=l0*LAB_LAUNCH_TOE_SAMPLE+Vector3(0.,brace.x*.92,brace.y*.64+.055*kick)
    var set_toe:=natural_toe.lerp(LAB_LAUNCH_DECK_TOE,toe_pin)
    var l_pos:=set_toe-l_rot*LAB_LAUNCH_TOE_SAMPLE
    # Opposite knee and raised boot drive through while the back toe clears.
    var r_pos:=r0.origin+Vector3(0.,brace.x*.73+.104*kick,brace.y*.76-.148*kick)
    var r_rot:=Basis(Vector3.RIGHT,.067*kick)*r0.basis.orthonormalized()
    for chain:Array in rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        var item:Node3D=chain[5]
        var thigh:Node3D=chain[0]
        var shin:Node3D=chain[1]
        var thigh0:=thigh.global_basis.orthonormalized()
        var shin0:=shin.global_basis.orthonormalized()
        var foot0:=item.global_basis.orthonormalized()
        var q1:Quaternion=(chain[2] as Quaternion).inverse()*thigh.quaternion
        var q2:Quaternion=(chain[3] as Quaternion).inverse()*shin.quaternion
        var goal:=Transform3D(l_rot,l_pos) if item==left else Transform3D(r_rot,r_pos)
        rig._fit_hinge_ankle_goal(chain,goal,q1,q2)
        item.global_basis=goal.basis
        # Toe calibration uses the actual boot mesh's current bottom rather
        # than an invisible ankle joint. Leave the other foot in the air.
        if item==left and toe_pin>.92:
            var low:Dictionary=rig.equipment_handler.get_active_foot_heights()
            if low.has("L"):
                var lift:=float(low.L)+rig.global_position.y
                var adjust:=clampf(S.FLOOR+.002-lift,-.031,.045)
                if absf(adjust)>.0009:
                    goal.origin.y+=adjust*S.edge(toe_pin,.92,1.)
                    rig._fit_hinge_ankle_goal(chain,goal,q1,q2)
                    item.global_basis=goal.basis
        # The last stored change happens completely after push-off. Fade
        # the IK solve itself, not just the goal, so original knee twist
        # is reached continuously rather than popping to authored keys.
        var fit_thigh:=thigh.global_basis.orthonormalized()
        var fit_shin:=shin.global_basis.orthonormalized()
        var fit_foot:=item.global_basis.orthonormalized()
        var mix:=S.edge(t,LAB_LAUNCH_BEGIN,75.892)*(1.-S.edge(t,76.235,LAB_LAUNCH_JOIN))
        thigh.global_basis=thigh0.slerp(fit_thigh,mix)
        shin.global_basis=shin0.slerp(fit_shin,mix)
        item.global_basis=foot0.slerp(fit_foot,mix)
