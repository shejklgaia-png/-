## Fixed opening equipment: do not allocate per-instance wear slots for the
## hundreds of unequipped inventory alternatives (GLES3 global UBO is finite).
## Keep the real SeraRig, clips, pivots, hand rules and afterimage controller.
extends "res://scripts/sera_rig.gd"

# B07 remains mounted throughout the film and tutorial; never save this look.
const OPENING_BOOSTER := "D02"
const ScreeningArmor := preload("res://scripts/sera_modular_armor.gd")
const OPENING_LOOK := {"head":"D02","torso":"D02","arms":"D02","legs":"D02","booster":OPENING_BOOSTER,"weapon_r":"A"}
# D02 original full GLB, bind_translation and local X swing under Chest.
const D02_CHEST_TO_NECK := Vector3(0.0,0.2405970097,0.0316574983)
# The game's taller neck (sera_body_shape.gd) is not added here: the film holds her
# more upright and looks down more, and the bare neck read as far too long.
const D02_NECK_TO_HEAD := Vector3(0.0,0.0364061296,0.0)
const D02_NECK_ANGLE := -0.4537856055

static func seat_d02_head(body:Node3D) -> void:
    var neck:=body.get_node_or_null("Waist/Torso/Chest/Neck") as Node3D
    if neck==null:return
    var head:=neck.get_node_or_null("Head") as Node3D
    if head==null:return
    # Native 130 mm motion-bank socket offsets do not fit the original D02.
    # Reseat at the 36.4 mm authoring offset, without replacing the neckline
    # mesh, and keep this frame's lens direction (including shoulder checks).
    var gaze:=head.global_basis
    neck.position=D02_CHEST_TO_NECK
    neck.quaternion=Quaternion(Vector3.RIGHT,D02_NECK_ANGLE)
    head.position=D02_NECK_TO_HEAD
    head.global_basis=gaze

func _apply_animation(delta:float,defer_r24_fit:bool=false) -> void:
    super._apply_animation(delta,defer_r24_fit)
    if equipment_handler!=null and equipment_handler.current_for("head")=="D02" and equipment_handler.current_for("torso")=="D02":
        seat_d02_head(self)

func _initialize_equipment_display() -> void:
    set_meta("equipment_init_stage","fixed opening look")
    equipment_handler = EQUIPMENT_SCRIPT.new()
    if equipment_handler == null:return
    # 映像の肩は、見て決めた形のまま。ハイモデル版の大きな肩当てだけは、上腕に従う(cast.gd の seat_high_cover)
    equipment_handler.set("cover_follow",ScreeningArmor.is_high("D02"))
    equipment_handler.call("setup",self,true)
    if bool(get_meta("sera_screening_only", false)) and not equipment_handler.options_for("booster").has(OPENING_BOOSTER):
        _install_screening_booster()
    equipment_display_ready=not bones.is_empty()
    var all:Dictionary = equipment_handler.get("available")
    var shown:Dictionary={}
    for slot in OPENING_LOOK:
        var key:String=OPENING_LOOK[slot]
        if not equipment_handler.call("select_part",slot,key,false):
            equipment_display_ready=false
            push_error("Opening: unavailable fixed part %s / %s"%[slot,key])
            continue
        if not shown.has(key):shown[key]={}
        shown[key][slot]=all.get(key,{}).get(slot,[])
    # Only filter the material pass. All maps are restored before any later rig
    # sampler, equipment validator or shared combat controller can run.
    equipment_handler.set("available",shown)
    var applied:=MaterialShading.apply_to_rig(self)
    EquipmentPaint.apply_to_rig(self)
    equipment_handler.set("available",all)
    set_meta("opening_material_count",applied.total)
    set_meta("equipment_init_stage","complete")

# Use the same B07 mesh as the catalog work, but until that rollout this
# registers only on this one isolated rig, never in the player's inventory.
func _install_screening_booster() -> void:
    var chest := get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    # Do not compile against the editor's cached GLB import. Use the same
    # canonical GLB and raw-source fallback as the regular equipment loader.
    var rear := ScreeningArmor._load_scene(ScreeningArmor.D02_BOOSTER_PATH)
    if rear == null:
        return
    var mesh := rear.get_node_or_null("booster__Chest__D02_Worn") as MeshInstance3D
    if mesh == null or rear.get_node_or_null("D02_Nozzle_L") == null or rear.get_node_or_null("D02_Nozzle_R") == null:
        rear.free()
        return
    rear.name = "BOOSTER_D02"
    rear.position = ScreeningArmor.BACK_SOCKET
    mesh.name = "D02_booster__Chest__D02_Worn"
    mesh.set_meta("sera_equipment_slot", "booster")
    mesh.set_meta("sera_equipment_set", OPENING_BOOSTER)
    mesh.set_meta("sera_graphics_outline_category", "part")
    mesh.set_meta("sera_paint_region_id", str(mesh.name))
    mesh.set_meta("sera_paint_material_id", "native")
    mesh.material_override = mesh.get_active_material(0)
    mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mesh.visible = false
    chest.add_child(rear)
    equipment_handler.call("_add_mesh", OPENING_BOOSTER, "booster", mesh)

func _exit_tree() -> void:
    super._exit_tree()
    # Registration creates a RefCounted two-way link to the preview arm adapter.
    # The opening rig is disposable and stays under the same parent in combat.
    if equipment_handler == null:return
    var controller:RefCounted=equipment_handler.call("get_f1_arm_controller")
    if controller and controller.get("equipment")==equipment_handler:
        controller.set("equipment",null)
        equipment_handler.set("preview_arm_adapter",null)
