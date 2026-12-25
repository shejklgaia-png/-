extends RefCounted
## Dedicated life-size OUTDOOR production sets. BASE icons are design references only.
## All dimensions are authored in metres, never scaled BASE meshes.
const Logistics = preload("res://scripts/labo_worksite_logistics.gd")
const IndustrialHorizon = preload("res://scripts/labo_industrial_horizon.gd")
const Castings = preload("res://scripts/sera_worksite_castings.gd")
const WorksiteEffects = preload("res://scripts/sera_worksite_effects.gd")
var industrial_horizon: RefCounted
var atmosphere: RefCounted
const Architecture = preload("res://scripts/sera_base_architecture.gd")
const Monitor = preload("res://scripts/sera_labo_monitor_24fps.gd")
const CONTEXT_SPACING := 4.5
const CONTEXT_MODEL_SCALE := 2.0
const CONTEXT_CLEARANCE := 44.0
var context_root: Node3D
var context_models: Dictionary = {}
var context_poses: Dictionary = {}
const FurnaceFlame = preload("res://scripts/sera_furnace_baked_flame.gd")
const EQUIPMENT_SCALE := 1.30
const WORK_DECK_RISE := 0.32
var fire_layers: Array[Sprite3D] = []
var fire_light: OmniLight3D
const KEYS = ["LABO", "SMELTER", "RECYCLER", "STORAGE"]
var host: Node3D
var yards: Dictionary = {}
var rooms: Dictionary = {}
var targets: Dictionary = {}
var terminals: Dictionary = {}
var inspection: Dictionary = {}
var motion_parts: Dictionary = {}
const PRINT_TRACK_STEPS: int = 512
var print_pose_cache: Dictionary = {}
var screens: Dictionary = {}
var active_key: String = ""
var elapsed: float = 0.0
var cycle_running: bool = false
var mechanism_layouts: Dictionary = {}
var logistics: Dictionary = {}
var idle_seconds: float = 0.0
var print_idle_rng := RandomNumberGenerator.new()

# No coroutine spans a room build. Each step is atomic on the main thread;
# foreground entry can finish a partially built room without racing a worker.
var shared_phase: int = 0
var room_phases: Dictionary = {}
const ROOM_READY: int = 4

func build(stage: Node3D, defer_shared: bool = false) -> void:
    host = stage
    print_idle_rng.randomize()
    if not defer_shared:
        ensure_shared()

func shared_ready() -> bool:
    return shared_phase >= 3

func advance_shared() -> bool:
    match shared_phase:
        0:
            atmosphere.build_ground(host)
        1:
            industrial_horizon = IndustrialHorizon.new()
            industrial_horizon.build(host)
            atmosphere.follow_haze(industrial_horizon.material)
        2:
            context_root = _child(host,"DistantBaseFacilities")
        _:
            return true
    shared_phase += 1
    return shared_ready()

func ensure_shared() -> void:
    while not shared_ready():
        advance_shared()

func room_ready(key: String) -> bool:
    return int(room_phases.get(key, 0)) >= ROOM_READY

func advance_room(key: String) -> bool:
    if not key in KEYS:
        return true
    if not shared_ready():
        advance_shared()
        return false
    var phase: int = int(room_phases.get(key, 0))
    if phase >= ROOM_READY:
        return true
    match phase:
        0:
            var room := Node3D.new()
            room.name = key + "_OutdoorWorksite"
            room.set_meta("sera_id_visibility_group", true)
            room.visible = false
            room.process_mode = Node.PROCESS_MODE_DISABLED
            host.add_child(room)
            rooms[key] = room
            targets[key] = []
            screens[key] = []
            motion_parts[key] = {}
        1:
            match key:
                "LABO": _labo(key)
                "SMELTER": _smelter(key)
                "RECYCLER": _recycler(key)
                "STORAGE": _storage(key)
        2:
            var room := rooms[key] as Node3D
            _expand_equipment(key)
            if key in ["LABO","STORAGE"]:
                room.position.y = WORK_DECK_RISE
            _work_level(key)
            if key == "LABO":
                _lab_rear_wall(key)
            elif key == "STORAGE":
                _storage_shelter(key)
            _yard(key)
        3:
            _capture_mechanism(key)
            _build_logistics(key)
    room_phases[key] = phase + 1
    return room_ready(key)

func _ensure_room(key: String) -> void:
    if not key in KEYS:
        return
    ensure_shared()
    while not room_ready(key):
        advance_room(key)

func _model(key: String, label: String, at: Vector3) -> Node3D:
    var n := Node3D.new()
    n.name = label
    (rooms[key] as Node3D).add_child(n)
    n.position = at
    (targets[key] as Array).append(n)
    return n

func _child(parent: Node3D, label: String, at: Vector3 = Vector3.ZERO) -> Node3D:
    var n := Node3D.new()
    n.name = label
    parent.add_child(n)
    n.position = at
    return n

func _expand_equipment(key: String) -> void:
    # Dedicated industrial models only; never enlarge the BASE icon mesh.
    var room := rooms[key] as Node3D
    for node in targets[key]:
        var model := node as Node3D
        if model.get_parent() != room:
            continue
        if model.name == "OutdoorWorkMarkings":
            continue
        model.position *= EQUIPMENT_SCALE
        if model != terminals.get(key):
            model.scale *= EQUIPMENT_SCALE

func _moving(key: String, label: String, n: Node3D) -> void:
    motion_parts[key][label] = n

# One merged floor per site, authored in final metres after the 1.30 scaling.
# LABO and STORAGE stand 0.32m above the yard; both refinery lines are flush.
func _work_level(key: String) -> void:
    var platform := _model(key,"FacilityWorkDeck",Vector3.ZERO)
    var draw := _casting(platform,{"LABO":"labo_deck","SMELTER":"sm_deck","RECYCLER":"rc_deck","STORAGE":"st_deck"}[key],key)
    draw.set_meta("sera_outline_occluder_only",true)

func _casting(parent: Node3D,kind: String,key: String,scale_out: float = 1.0,parameters: Variant = null) -> MultiMeshInstance3D:
    var draw: MultiMeshInstance3D = Castings.attach(parent,kind,key,scale_out,parameters)
    atmosphere.follow_haze(draw.material_override)
    return draw

# Middle distance. One silhouette per site closes the empty band between the
# work level and the skyline; hazed and without ink so it stays behind.
func _yard(key: String) -> void:
    var kind: String = {"LABO":"labo_yard","SMELTER":"sm_yard","RECYCLER":"rc_yard","STORAGE":"st_yard"}[key]
    var yard := _child(rooms[key] as Node3D,"WorksiteYard",Vector3(0,-0.35 if key in ["LABO","STORAGE"] else -0.03,-26.0))
    var draw: MultiMeshInstance3D = Castings.attach(yard,kind,key,1.0,null,true)
    draw.set_meta("FX_NO_OUTLINE",true)
    draw.set_meta("sera_no_view_edges",true)
    atmosphere.follow_haze(draw.material_override)
    yards[key] = yard

# The middle distance is scenery for the open front. Once the camera passes
# behind the machines it would stand between them and the lens.
func frame_yard(section: String,eye: Vector3) -> void:
    if yards.has(section):
        (yards[section] as Node3D).visible = eye.z > -14.0

func _storage_shelter(key: String) -> void:
    # Open yard: a single-pitch roof over the rack and two light masts. The
    # stacker rail, crane travel and the entire front stay under open sky.
    var shelter := _model(key,"StorageRackShelter",Vector3.ZERO)
    _casting(shelter,"st_roof",key)
    var masts := _model(key,"StorageLightMasts",Vector3.ZERO)
    _casting(masts,"st_towers",key)

func set_base_context(sources: Dictionary) -> void:
    ensure_shared()
    # Copy render nodes only. No duplicated scripts, lights, particles or UI.
    # Reuse actual BASE mesh resources and current canonical transforms.
    var next_poses: Dictionary = {}
    for key in sources:
        var source := sources[key] as Node3D
        if not is_instance_valid(source):
            continue
        next_poses[key] = {"position":source.global_position,
            "yaw":source.global_rotation.y}
        if context_models.has(key):
            continue
        var body := source.get_node_or_null(
            "NexusArchitecture" if key == "NEXUS" else "IndustrialModel") as Node3D
        if body == null:
            continue
        var proxy := _child(context_root,"Distant_"+str(key))
        proxy.set_meta("sera_outline_role","facility")
        context_models[key] = proxy
        for child in body.get_children():
            if not child is MultiMeshInstance3D:
                continue
            var original := child as MultiMeshInstance3D
            if original.multimesh == null or not original.visible:
                continue
            var draw := MultiMeshInstance3D.new()
            draw.name = original.name
            draw.multimesh = original.multimesh
            draw.material_override = original.material_override
            draw.transform = body.transform * original.transform
            draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            draw.set_meta("sera_preserve_authored_material",true)
            draw.set_meta("FX_NO_OUTLINE",true)
            draw.set_meta("sera_no_view_edges",true)
            proxy.add_child(draw)
    if context_poses != next_poses:
        context_poses = next_poses
        _position_context(active_key)

func _position_context(key: String) -> void:
    if not context_poses.has(key):
        for proxy in context_models.values():
            proxy.visible = false
        industrial_horizon.avoid_base_proxies(context_models)
        return
    var focus: Dictionary = context_poses[key]
    var origin: Vector3 = focus["position"]
    var focus_yaw: float = float(focus["yaw"])+Architecture.facility_yaw_radians(key)
    var inverse := Basis(Vector3.UP,-focus_yaw)
    for id in context_models:
        var proxy: Node3D = context_models[id]
        proxy.visible = id != key and context_poses.has(id)
        if not proxy.visible:
            continue
        var entry: Dictionary = context_poses[id]
        var at: Vector3 = inverse*((entry["position"] as Vector3)-origin)
        at.y = 0.0
        at *= CONTEXT_SPACING
        # Keep every BASE silhouette behind the site's own yard (z=-26).
        if at.length() < CONTEXT_CLEARANCE and at.length() > 0.001:
            at = at.normalized()*CONTEXT_CLEARANCE
        proxy.position = at
        proxy.rotation.y = float(entry["yaw"])-focus_yaw
        proxy.scale = Vector3.ONE*CONTEXT_MODEL_SCALE
    industrial_horizon.avoid_base_proxies(context_models)

func _console(key: String, at: Vector3, mode: int) -> void:
    var n := _model(key,"CrateOperatorTerminal",at)
    terminals[key] = n
    _casting(n,"terminal",key)
    var panel := Monitor.new()
    panel.name = "OperatorDisplay"
    panel.position = Vector3(0,1.23,0.18)
    panel.configure(Vector2(0.95,0.46),mode)
    n.add_child(panel)
    panel.set_process(false)
    (screens[key] as Array).append(panel)

func _task_light(parent: Node3D, at: Vector3, tint: Color, reach: float, energy: float) -> void:
    var light := OmniLight3D.new()
    light.name = "LocalWorkLight"
    light.position = at
    light.light_color = tint
    light.omni_range = reach
    light.light_energy = energy
    light.shadow_enabled = false
    parent.add_child(light)

# Product dimensions share the print-head and transfer clearance limits.
# True segmented bores are open geometry, not painted black circles.
const PART_HEIGHTS := [1.30,0.90,1.10,1.40]
const PART_WIDTHS := [1.65,1.75,1.90,1.55]
const PART_NAMES := ["HydraulicActuator","ReductionGearbox","JointMountingYoke","CoolantValveBlock"]

# Authored fixed-length links, analytical two-bone IK, independent wrist.
const PRINT_UPPER := 2.65
const PRINT_FORE := 2.55
const PRINT_TOOL := 0.62
const PRINT_SHOULDER := Vector3(0,2.20,0)

func _lab_rear_wall(key: String) -> void:
    # Only the far side is opaque: one dark, calm field behind the arms.
    # Lamp column and resin tanks belong to it and share its placement.
    var wall := _model(key,"LabRearIndustrialServiceWall",Vector3(-0.7,0,-10.1))
    _casting(wall,"labo_wall",key)
    _casting(wall,"labo_tanks",key)
    _casting(wall,"labo_lamp",key)
    WorksiteEffects.lamp_cone(wall,Vector3(2.13,8.06,11.4),1.95,Vector3(2.13,2.45,11.4),3.7)
    _moving(key,"rear_wall",wall)

# Seven moving nodes per arm, one casting each. Axis positions, lengths and
# the solver are unchanged; only the shells are.
func _make_print_arm(mount: Node3D,radial: Vector3) -> Dictionary:
    _casting(mount,"labo_arm_mount","LABO")
    var parts: Dictionary = {}
    for entry in [["swivel","BaseYaw"],["shoulder","ShoulderPitch"],["upper","UpperLink"],["elbow","ElbowPitch"],
            ["fore","Forearm"],["wrist","WristPitch"],["tool","PrintNozzle"]]:
        parts[entry[0]] = _child(mount,entry[1])
        _casting(parts[entry[0]],"labo_arm_"+str(entry[0]),"LABO")
    var swivel: Node3D = parts["swivel"]
    var shoulder: Node3D = parts["shoulder"]
    var upper: Node3D = parts["upper"]
    var elbow: Node3D = parts["elbow"]
    var fore: Node3D = parts["fore"]
    var wrist: Node3D = parts["wrist"]
    var tool: Node3D = parts["tool"]
    return {"radial":radial,"swivel":swivel,"shoulder":shoulder,"upper":upper,"elbow":elbow,"fore":fore,"wrist":wrist,"tool":tool,"idle_time":-print_idle_rng.randf_range(0.1,1.8),"idle_duration":2.0,"idle_kind":0,"idle_sign":1.0}

func _print_link_pose(n: Node3D,a: Vector3,z: Vector3,hinge: Vector3) -> void:
    var y: Vector3 = (z-a).normalized()
    var x: Vector3 = hinge.normalized()
    var depth: Vector3 = x.cross(y).normalized()
    x = y.cross(depth).normalized()
    n.transform = Transform3D(Basis(x,y,depth),a)

func _print_pose_nodes(arm: Dictionary) -> Array[Node3D]:
    var result: Array[Node3D] = []
    for key in ["swivel","shoulder","upper","elbow","fore","wrist","tool"]:
        result.append(arm[key] as Node3D)
    return result

func prepare_print_motion(budget: Variant) -> void:
    if not room_ready("LABO") or not print_pose_cache.is_empty():
        return
    var tracks: Dictionary = {}
    for variant in range(PART_HEIGHTS.size()):
        for i in range(3):
            var arm: Dictionary = motion_parts["LABO"]["print_arms"][i]
            var nodes := _print_pose_nodes(arm)
            var track: Array[Transform3D] = []
            var original: Array[Transform3D] = []
            for node in nodes:
                original.append(node.transform)
            for step in range(PRINT_TRACK_STEPS + 1):
                var t: float = float(step) / float(PRINT_TRACK_STEPS)
                _sample_print_arm(arm, i, t, float(PART_HEIGHTS[variant]), smoothstep(0.10,0.46,t))
                for node in nodes:
                    track.append(node.transform)
                if step % 32 == 31:
                    await budget.checkpoint("printer pose track")
            for j in range(nodes.size()):
                nodes[j].transform = original[j]
            tracks[Vector2i(variant, i)] = track
    print_pose_cache = tracks

func _sample_print_arm(arm: Dictionary,index: int,t: float,height: float,grow: float) -> void:
    var variant: int = PART_HEIGHTS.find(height)
    var key := Vector2i(variant,index)
    if print_pose_cache.has(key) and is_equal_approx(grow,smoothstep(0.10,0.46,t)):
        var track: Array = print_pose_cache[key]
        var frame: float = clampf(t,0.0,1.0)*float(PRINT_TRACK_STEPS)
        var lo: int = mini(floori(frame),PRINT_TRACK_STEPS)
        var hi: int = mini(lo+1,PRINT_TRACK_STEPS)
        var alpha: float = frame-float(lo)
        var nodes := _print_pose_nodes(arm)
        for j in range(nodes.size()):
            var first: Transform3D = track[lo*7+j]
            var second: Transform3D = track[hi*7+j]
            nodes[j].transform = first.interpolate_with(second,alpha)
        return
    var radial: Vector3 = arm["radial"]
    var tangent: Vector3 = Vector3.UP.cross(radial)
    var blend: float = smoothstep(0.015+float(index)*0.018,0.10,t)*(1.0-smoothstep(0.46,0.56-float(index)*0.014,t))
    var wave: float = sin(t*TAU*8.0+float(index)*2.094)
    var nominal_radius: float = 0.64 if index==2 else 0.73
    var scan_radius: float = nominal_radius+0.06*cos(t*TAU*6.0+float(index)*2.094)
    # Local mount coordinates; radial sectors never cross the bed center.
    var work: Vector3 = radial*(scan_radius-4.35)+tangent*(0.16*wave)
    work.y = 2.12+height*grow+0.20
    var park: Vector3 = -radial*1.20+Vector3.UP*4.45
    var tip: Vector3 = park.lerp(work,blend)
    var tool_axis: Vector3 = (Vector3.DOWN-radial*0.16*blend).normalized()
    _pose_print_arm(arm,tip,tool_axis,0.0)

func _pose_print_arm(arm: Dictionary,tip: Vector3,tool_axis: Vector3,roll: float) -> void:
    var wrist_pos: Vector3 = tip-tool_axis*PRINT_TOOL
    var delta: Vector3 = wrist_pos-PRINT_SHOULDER
    var d: float = clampf(delta.length(),0.18,PRINT_UPPER+PRINT_FORE-0.025)
    var along: Vector3 = delta.normalized()
    wrist_pos = PRINT_SHOULDER+along*d
    tip = wrist_pos+tool_axis*PRINT_TOOL
    var perpendicular: Vector3 = (Vector3.UP-along*along.dot(Vector3.UP)).normalized()
    var projected: float = (PRINT_UPPER*PRINT_UPPER-PRINT_FORE*PRINT_FORE+d*d)/(2.0*d)
    var rise: float = sqrt(maxf(0.0,PRINT_UPPER*PRINT_UPPER-projected*projected))
    var elbow_pos: Vector3 = PRINT_SHOULDER+along*projected+perpendicular*rise
    var hinge: Vector3 = along.cross(perpendicular).normalized()
    var swivel: Node3D = arm["swivel"]
    swivel.rotation.y = atan2(-along.x,-along.z)
    _print_link_pose(arm["shoulder"],PRINT_SHOULDER,elbow_pos,hinge)
    _print_link_pose(arm["upper"],PRINT_SHOULDER,elbow_pos,hinge)
    _print_link_pose(arm["elbow"],elbow_pos,wrist_pos,hinge)
    _print_link_pose(arm["fore"],elbow_pos,wrist_pos,hinge)
    _print_link_pose(arm["wrist"],wrist_pos,tip,hinge)
    _print_link_pose(arm["tool"],wrist_pos,tip,hinge)
    (arm["tool"] as Node3D).rotate_object_local(Vector3.UP,roll)

func _animate_print_idle(delta: float) -> void:
    # The idle envelope returns the heads to their authored neutral position
    # before printing begins or the scene is switched. No movement near stock.
    var weight: float = 1.0
    if cycle_running:
        var t: float = elapsed/maxf(0.01,float(logistics["LABO"].duration()))
        if t<0.29:
            weight = 1.0-smoothstep(0.23,0.29,t)
        elif t<0.72:
            var machine_t: float = (t-0.29)/0.43
            weight = smoothstep(0.56,0.64,machine_t)
        else:
            weight = 1.0
    if weight<=0.001:
        return
    var arms: Array = motion_parts["LABO"]["print_arms"]
    for arm in arms:
        var age: float = float(arm["idle_time"])+delta
        var span: float = float(arm["idle_duration"])
        if age>=span:
            age = -print_idle_rng.randf_range(0.6,2.8)
            arm["idle_kind"] = print_idle_rng.randi_range(0,4)
            arm["idle_duration"] = print_idle_rng.randf_range(1.4,3.1)
            arm["idle_sign"] = -1.0 if print_idle_rng.randf()<0.5 else 1.0
            span = float(arm["idle_duration"])
        arm["idle_time"] = age
        var u: float = clampf(age/span,0.0,1.0)
        var e: float = sin(PI*u)*weight
        var radial: Vector3 = arm["radial"]
        var tangent: Vector3 = Vector3.UP.cross(radial)
        var tip: Vector3 = -radial*1.20+Vector3.UP*4.45
        var axis: Vector3 = Vector3.DOWN
        var roll: float = 0.0
        var sign_value: float = float(arm["idle_sign"])
        match int(arm["idle_kind"]):
            0: roll = sign_value*TAU*e
            1: tip.y += 0.40*e
            2: axis = (Vector3.DOWN+tangent*(0.24*sin(TAU*u)*e)).normalized()
            3:
                tip += radial*0.28*e
                roll = sign_value*0.65*sin(TAU*u)*e
            4:
                tip.y += 0.23*e
                tip += tangent*(0.16*sin(TAU*u)*e)
        _pose_print_arm(arm,tip,axis,roll)

func _labo(key: String) -> void:
    # Three articulated print arms around one bright bed, left feedstock,
    # right extraction, straight guided output shuttle towards the crane.
    var frame := _model(key,"OpenFabricationCell",Vector3(0,0,-1.0))
    _casting(frame,"labo_cell",key)
    inspection[key] = {"root":frame,"stand":Vector3(-2.0,0,8.15),"focus":Vector3(1.1,2.5,2.0)}
    var arm_data: Array[Dictionary] = []
    # Three sectors: left, right and rear. The entire front stays open for
    # the existing shuttle, receiving rollers and CRATE.
    for i in range(3):
        var radial: Vector3 = [Vector3.LEFT,Vector3.RIGHT,Vector3(0,0,-1)][i]
        var mount := _child(frame,"ArticulatedPrinterMount%d"%(i+1),Vector3(1.10,0,2.0)+radial*4.35)
        (targets[key] as Array).append(mount)
        var arm: Dictionary = _make_print_arm(mount,radial)
        _sample_print_arm(arm,i,0.0,1.30,0.0)
        arm_data.append(arm)
        _moving(key,"arm_mount%d"%i,mount)
    motion_parts[key]["print_arms"] = arm_data
    # The four stationary stations are authored in final metres.
    var rack := _model(key,"FeedstockRacks",Vector3(-8.72,0,-3.0))
    _casting(rack,"labo_rack",key,EQUIPMENT_SCALE)
    _casting(rack,"labo_spools",key,EQUIPMENT_SCALE)
    var supply := _model(key,"ReceivingHopperAndFeed",Vector3(-9.0,0,2.8))
    _moving(key,"supply",supply)
    _casting(supply,"labo_hopper",key,EQUIPMENT_SCALE)
    var extraction := _model(key,"RearExtractionAndCoolant",Vector3(8.25,0,-4.5))
    _casting(extraction,"labo_scrubber",key,EQUIPMENT_SCALE)
    # Independent straight shuttle: no rotating arm crossing printer columns.
    # The rails, shuttle, and product use one frame-local coordinate system.
    var rail := _child(frame,"PrintTransferRails",Vector3(1.10,0,2.0))
    (targets[key] as Array).append(rail)
    _casting(rail,"labo_rail",key)
    var tray := _child(rail,"FinishedStockReceiver",Vector3(0,0,3.7))
    (targets[key] as Array).append(tray)
    _casting(tray,"labo_tray",key)
    var shuttle := _child(rail,"PrintTransferShuttle")
    _casting(shuttle,"labo_shuttle",key)
    _moving(key,"shuttle",shuttle)
    _moving(key,"rail",rail)
    _moving(key,"print_frame",frame)
    _moving(key,"tray",tray)
    var product_root := _child(shuttle,"FabricatedWorkpieces",Vector3(0,2.12,0))
    # Product is physically parented to its carrier, never interpolated independently.
    for i in range(4):
        var piece := _child(product_root,PART_NAMES[i])
        _casting(piece,"labo_product%d"%i,key)
        piece.visible = false
    _moving(key,"products",product_root)
    motion_parts[key]["variant"] = -1
    var utility := _model(key,"LabPowerAndTaskLighting",Vector3(7.7,0,2.5))
    _casting(utility,"labo_power",key,EQUIPMENT_SCALE)
    _task_light(utility,Vector3(-1.9,5.52,-0.4),Color("#ffe0b2"),8.0,1.4)
    _console(key,Vector3(3.2,0,7.15),0)

func _smelter(key: String) -> void:
    var furnace := _model(key,"RefractorySmeltingFurnace",Vector3(0,0,-2.0))
    for kind in ["sm_furnace","sm_band","sm_mouth","sm_bottles"]:
        _casting(furnace,kind,key,EQUIPMENT_SCALE)
    inspection[key] = {"root":furnace,"stand":Vector3(0.8,0,6.5),"focus":Vector3(0,3.0,4.1)}
    var hot := _child(furnace,"RecessedFire",Vector3(0,3.0,3.80))
    (targets[key] as Array).append(hot)
    # Three small fixed-depth alpha sheets, not billboarded to the camera.
    # The baked advection carries real coherent shapes instead of scrolling noise.
    var spans := [Vector2(4.38,3.80),Vector2(4.22,3.58),Vector2(3.95,3.45)]
    var phases := [0,31,67]
    var opacity := [1.0,0.72,0.48]
    for i in range(3):
        var sheet: Sprite3D = FurnaceFlame.make_sheet("CombustionLayer"+str(i),
            spans[i],Vector3(float(i-1)*0.08,-0.04-0.5*(3.80-spans[i].y),0.065+float(i)*0.20),
            opacity[i],phases[i])
        if sheet == null:
            continue
        hot.add_child(sheet)
        fire_layers.append(sheet)
    fire_light = OmniLight3D.new()
    fire_light.name = "LocalizedFurnaceRadiance"
    fire_light.position = Vector3(0,2.0,4.50)
    fire_light.light_color = Color("#ff9b54")
    fire_light.light_energy = 1.5
    fire_light.omni_range = 5.2
    fire_light.shadow_enabled = false
    furnace.add_child(fire_light)
    for i in range(2):
        var stack := _model(key,"ExhaustStack"+str(i),Vector3(-2.1+i*4.2,0,-4.7))
        _casting(stack,"sm_stack"+str(i),key,EQUIPMENT_SCALE)
    var smoke := _child(rooms[key] as Node3D,"RefineryExhaustSmoke")
    WorksiteEffects.smoke(smoke,[Vector3(-2.73,18.4,-6.11),Vector3(2.73,13.5,-6.11),Vector3(19.0,14.6,-28.0),Vector3(28.0,14.6,-28.0)])
    var feed := _model(key,"SideChargeHopper",Vector3(-6.6,0,-0.6))
    _casting(feed,"sm_hopper",key,EQUIPMENT_SCALE)
    _moving(key,"hopper",feed)
    _moving(key,"furnace",furnace)
    var ladle := _model(key,"TappingLadle",Vector3(4.0,0,4.3)/EQUIPMENT_SCALE)
    _casting(ladle,"sm_ladle",key,EQUIPMENT_SCALE)
    _console(key,Vector3(-3.3,0,6.7),2)

func _recycler(key: String) -> void:
    var base := _model(key,"TwinShaftCrusherHousing",Vector3(0,0,-1.7))
    for kind in ["rc_housing","rc_hopper","rc_chute","rc_drive","rc_cyclone"]:
        _casting(base,kind,key)
    inspection[key] = {"root":base,"stand":Vector3(-4.7,0,6.8),"focus":Vector3(0,3.4,0)}
    for i in range(2):
        var shaft_root := _model(key,"CutterShaftV2_"+str(i),Vector3(0,3.6,-2.85+i*2.30))
        var shaft := _child(shaft_root,"Rotor")
        _casting(shaft,"rc_rotor"+str(i),key)
        _moving(key,"shaft"+str(i),shaft)
        _moving(key,"shaft_root"+str(i),shaft_root)
    var feed := _model(key,"ScrapFeedLineV2",Vector3(0,0,-12.2))
    _casting(feed,"rc_line_in",key)
    var feed_mount := _child(feed,"ScrapBatchPlacement",Vector3(0,1.1,0))
    (targets[key] as Array).append(feed_mount)
    var raw := _child(feed_mount,"ScrapBatch",Vector3(0,0,-1.8))
    _casting(raw,"rc_scrap",key)
    _moving(key,"feed",raw)
    _moving(key,"crusher",base)
    _moving(key,"feed_conveyor",feed)
    _moving(key,"scrap_mount",feed_mount)
    # Rollers from the ground conveyor to the rear gravity chute.
    var ramp := _child(base,"ElevatedFeedRamp")
    (targets[key] as Array).append(ramp)
    _casting(ramp,"rc_ramp",key)
    var output := _model(key,"SortedMaterialLine",Vector3(0,0,4.6))
    _casting(output,"rc_line_out",key)
    var bin_mount := _child(output,"SortedBatchPlacement",Vector3(0,1.1,0))
    (targets[key] as Array).append(bin_mount)
    var bin := _child(bin_mount,"SortedBatch",Vector3(0,0,-1.7))
    _casting(bin,"rc_sorted",key)
    _moving(key,"output",bin)
    _moving(key,"ramp",ramp)
    _moving(key,"sorted_line",output)
    _moving(key,"sorted_mount",bin_mount)
    _console(key,Vector3(4.7,0,4.0),3)

func _storage(key: String) -> void:
    # Full-size warehouse is built by the shared logistics module after scaling.
    var anchor := _model(key,"WarehouseInspectionAnchor",Vector3(0,0,0))
    inspection[key] = {"root":anchor,"stand":Vector3(0,0,4.5),"focus":Vector3(0,3,-4.0)}
    _moving(key,"storage_anchor",anchor)
    _console(key,Vector3(0,0,7.5),4)

func _build_logistics(key: String) -> void:
    var m: Dictionary = motion_parts[key]
    var room: Node3D = rooms[key]
    var source := Vector3.ZERO
    var destination := Vector3.ZERO
    if key=="LABO":
        var supply := room.get_node("ReceivingHopperAndFeed") as Node3D
        source = room.to_local(supply.to_global(Vector3(0,3.75,0)))
        m["variant"] = 0
        _sample_machine(key,1.0)
        var product: Node3D = (m["products"] as Node3D).get_child(0) as Node3D
        destination = room.to_local(product.global_position)
        m["variant"] = -1
        _sample_machine(key,0.0)
    elif key=="SMELTER":
        var hopper: Node3D = m["hopper"]
        # The box front lower lip is directly above the real hopper opening.
        source = room.to_local(hopper.to_global(Vector3(0,5.85,0)))+Vector3(0,0.85,1.75)
        destination = Vector3(9.6,1.25,7.5)
    elif key!="STORAGE":
        _sample_machine(key,0.0)
        source = room.to_local((m["feed"] as Node3D).global_position)
        _sample_machine(key,1.0)
        destination = room.to_local((m["output"] as Node3D).global_position)
        _sample_machine(key,0.0)
        (m["feed"] as Node3D).visible = false
        (m["output"] as Node3D).visible = false
    var flow := Logistics.new()
    flow.haze = atmosphere
    flow.build(room,key,source,destination)
    logistics[key] = flow
    # The complete connected logistics assembly is a single editable model.
    (targets[key] as Array).append(flow.root)

func logistics_reservations(key: String) -> Array[AABB]:
    var flow = logistics.get(key)
    if flow==null:
        return []
    var result: Array[AABB] = []
    for bounds in flow.reserves:
        result.append(flow.root.transform*bounds)
    return result

func placement_models(key: String) -> Array[Node3D]:
    var result: Array[Node3D] = []
    for model in targets.get(key,[]):
        result.append(model as Node3D)
    return result

func select(key: String) -> void:
    _ensure_room(key)
    active_key = key
    _position_context(key)
    for id in rooms:
        var room := rooms[id] as Node3D
        var selected: bool = id == key and room_ready(id)
        room.visible = selected
        room.process_mode = Node.PROCESS_MODE_INHERIT if selected else Node.PROCESS_MODE_DISABLED
    elapsed = 0.0
    cycle_running = false
    idle_seconds = 0.0
    if logistics.has(key):
        logistics[key].reset()
        var lanes: Array = logistics[key].road_lanes()
        atmosphere.set_lanes(lanes[0],lanes[1])
    if key not in ["STORAGE","SMELTER"]:
        _sample_machine(key,0.0)
        _hide_machine_payloads(key)

func work_point(key: String, inspect: bool) -> Vector3:
    if inspect:
        var data: Dictionary = inspection[key]
        return (data["root"] as Node3D).to_global(data["stand"])
    return (terminals[key] as Node3D).to_global(Vector3(0,0,2.05))

func focus_point(key: String, inspect: bool) -> Vector3:
    if inspect:
        var data: Dictionary = inspection[key]
        return (data["root"] as Node3D).to_global(data["focus"])
    return (terminals[key] as Node3D).to_global(Vector3(0,1.05,0.34))

func start_cycle(key: String,prefer_inbound: bool = false) -> void:
    if key != active_key or cycle_running or not _mechanism_aligned(key):
        return
    elapsed = 0.0
    cycle_running = true
    if key == "LABO":
        motion_parts[key]["variant"] = (int(motion_parts[key]["variant"])+1)%4
    idle_seconds = 0.0
    logistics[key].begin(prefer_inbound)
    _sample(key,0.0)

func cycle_complete() -> bool:
    return not cycle_running

func logistics_carrier(key: String,inbound: bool) -> Node3D:
    var flow = logistics.get(key)
    if flow==null:
        return null
    return flow.truck_in if inbound else flow.truck_out

func animate(delta: float, time: float, key: String) -> void:
    if key != active_key:
        return
    industrial_horizon.animate(delta)
    for panel in screens.get(key,[]):
        panel.call("_process",delta)
    if key == "SMELTER":
        for layer in fire_layers:
            FurnaceFlame.sample(layer,time)
        if is_instance_valid(fire_light):
            var energy: float = 0.50*FurnaceFlame.radiance(time)+0.32*FurnaceFlame.radiance(time,31)+0.18*FurnaceFlame.radiance(time,67)
            fire_light.light_energy = 1.46*energy
    if cycle_running:
        if not _mechanism_aligned(key):
            cycle_running = false
            logistics[key].reset()
            return
        var duration: float = logistics[key].duration()
        # Do not skip a reserved stock handoff after a long app/frame pause.
        var advance: float = minf(delta,0.10)
        elapsed = minf(duration,elapsed+advance)
        _sample(key,elapsed/duration)
        cycle_running = elapsed < duration
    else:
        idle_seconds += delta
        if idle_seconds>=5.0:
            idle_seconds = 0.0
            start_cycle(key)
    if key=="LABO":
        _animate_print_idle(delta)

func _sample_machine(key: String, t: float, update_printer_arms: bool = true) -> void:
    var m: Dictionary = motion_parts[key]
    match key:
        "LABO":
            var shuttle: Node3D = m["shuttle"]
            var product: Node3D = m["products"]
            var variant: int = int(m["variant"])
            var product_height: float = float(PART_HEIGHTS[maxi(0,variant)])
            var grow: float = smoothstep(0.10,0.46,t)
            # All three heads work from independent radial sectors and retract
            # before the shuttle starts its forward travel at t=0.60.
            if update_printer_arms:
                for i in range(3):
                    _sample_print_arm(m["print_arms"][i],i,t,product_height,grow)
            shuttle.position.z = 3.7*smoothstep(0.60,0.76,t)
            # Roll the completed product onto the fixed outfeed before the shuttle returns.
            if t>=0.91:
                shuttle.position.z = 3.7*(1.0-smoothstep(0.91,1.0,t))
            for i in range(product.get_child_count()):
                var p := product.get_child(i) as Node3D
                p.visible = i==variant and t>0.10
                p.scale.y = maxf(0.03,grow)
                p.position = Vector3.ZERO
                if t>=0.76:
                    p.position.z = 3.7+2.50*smoothstep(0.76,0.91,t)-shuttle.position.z
        "RECYCLER":
            var feed: Node3D = m["feed"]
            var output: Node3D = m["output"]
            var crusher: Node3D = m["crusher"]
            var parent := feed.get_parent() as Node3D
            var incoming: Vector3 = parent.to_local((m["feed_conveyor"] as Node3D).to_global(Vector3(0,1.08,-1.0)))
            var start: Vector3 = parent.to_local(crusher.to_global(Vector3(0,1.10,-8.4)))
            var top: Vector3 = parent.to_local(crusher.to_global(Vector3(0,6.22,-3.1)))
            var chute_end: Vector3 = parent.to_local(crusher.to_global(Vector3(0,5.20,-1.52)))
            feed.scale = Vector3.ONE
            feed.rotation.x = 0.0
            feed.visible = t<0.52
            if t<0.16:
                feed.position = incoming.lerp(start,smoothstep(0.0,0.16,t))
            elif t<0.36:
                feed.position = start.lerp(top,smoothstep(0.16,0.36,t))
                feed.position.y += 0.44*smoothstep(0.16,0.20,t)-0.24*smoothstep(0.20,0.24,t)
                feed.rotation.x = -0.767*smoothstep(0.16,0.20,t)*(1.0-smoothstep(0.32,0.36,t))
            else:
                feed.position = top.lerp(chute_end,smoothstep(0.36,0.52,t))
                feed.position.y += lerpf(0.20,0.18,smoothstep(0.36,0.40,t))
                feed.rotation.x = 0.60*smoothstep(0.36,0.40,t)
                # Raw scrap is consumed above the cutter tips, not pushed through metal.
                feed.scale = Vector3.ONE*(1.0-0.92*smoothstep(0.44,0.52,t))
            (m["shaft0"] as Node3D).rotation.x = t*TAU*4.0
            (m["shaft1"] as Node3D).rotation.x = -t*TAU*4.0
            output.visible = t>0.60
            output.position.z = -1.7+3.4*smoothstep(0.60,1.0,t)
func _hide_machine_payloads(key: String) -> void:
    var m: Dictionary = motion_parts[key]
    if key=="LABO":
        for p in (m["products"] as Node3D).get_children():
            (p as Node3D).visible = false
    elif key not in ["STORAGE","SMELTER"]:
        (m["feed"] as Node3D).visible = false
        (m["output"] as Node3D).visible = false

func _sample(key: String,t: float) -> void:
    var flow = logistics[key]
    if key=="STORAGE":
        flow.sample_storage(t)
        return
    if key=="SMELTER":
        flow.sample_refinery(t)
        return
    var m: Dictionary = motion_parts[key]
    if t<0.29:
        # Idle poses belong to the independent printer idle animator.
        _sample_machine(key,0.0,false)
        _hide_machine_payloads(key)
        var input: Node3D = null if key=="LABO" else m["feed"] as Node3D
        flow.sample_in(t,input)
        return
    flow.truck_in.visible = false
    flow.raw.visible = false
    flow.sample_in_return(t)
    if t<0.72:
        _sample_machine(key,clampf((t-0.29)/0.43,0.0,1.0))
        return
    _sample_machine(key,1.0,false)
    var output: Node3D
    var payload_height: float = 0.90
    var payload_width: float = 1.0
    if key=="LABO":
        var variant: int = int(m["variant"])
        output = (m["products"] as Node3D).get_child(variant) as Node3D
        payload_height = float(PART_HEIGHTS[variant])*EQUIPMENT_SCALE
        payload_width = float(PART_WIDTHS[variant])*EQUIPMENT_SCALE+0.12
    else:
        output = m["output"] as Node3D
        payload_height = 0.55
        payload_width = 1.7
    flow.sample_out(t,output,payload_height,payload_width)

# Linked machinery must retain its relative alignment. The entire room or a
# complete mechanism may move; independent unsafe placement stops animation.
func _mechanism_nodes(key: String) -> Array[Node3D]:
    var m: Dictionary = motion_parts[key]
    var result: Array[Node3D] = []
    var names: Array = []
    match key:
        "LABO": names = ["print_frame","rail","tray","arm_mount0","arm_mount1","arm_mount2","supply","rear_wall"]
        "SMELTER": names = ["hopper","furnace"]
        "RECYCLER": names = ["crusher","feed_conveyor","scrap_mount","shaft_root0","shaft_root1","ramp","sorted_line","sorted_mount"]
        "STORAGE": names = ["storage_anchor"]
    for label in names:
        result.append(m[label] as Node3D)
    return result

func _mechanism_pose(nodes: Array[Node3D], i: int) -> Transform3D:
    if i==0:
        return (nodes[0].get_parent() as Node3D).global_transform.affine_inverse()*nodes[0].global_transform
    return nodes[0].global_transform.affine_inverse()*nodes[i].global_transform

func _capture_mechanism(key: String) -> void:
    var nodes := _mechanism_nodes(key)
    var poses: Array[Transform3D] = []
    for i in range(nodes.size()):
        poses.append(_mechanism_pose(nodes,i))
    mechanism_layouts[key] = poses

func _mechanism_aligned(key: String) -> bool:
    var nodes := _mechanism_nodes(key)
    var poses: Array = mechanism_layouts.get(key,[])
    if poses.size()!=nodes.size():
        return false
    if logistics.has(key) and not (logistics[key].root as Node3D).transform.is_equal_approx(Transform3D.IDENTITY):
        return false
    for i in range(nodes.size()):
        var original: Transform3D = poses[i]
        var current: Transform3D = _mechanism_pose(nodes,i)
        if not current.is_equal_approx(original):
            return false
    return true

func navigation_room(key: String) -> Node3D:
    return rooms[key] as Node3D

func terminal_node(key: String) -> Node3D:
    return terminals[key] as Node3D
