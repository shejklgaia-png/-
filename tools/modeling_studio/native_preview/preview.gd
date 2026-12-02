extends Node3D
## Native authoring preview: use SERA's real visible-mesh-ID compositor.
## The imported GLB stays the source; no browser-side triangulation.
const ViewEdges = preload("res://scripts/sera_view_edges.gd")
const IconBackdrop = preload("res://scripts/sera_icon_background.gd")
const TorsoArticulation = preload("res://tools/modeling_studio/native_preview/torso_articulation.gd")
const RetargetTrial = preload("res://tools/modeling_studio/native_preview/retarget_trial.gd")
var trial: RetargetTrial
var trial_state_elapsed: float = 0.0
var articulation: TorsoArticulation
var camera: Camera3D
var orbit: Node3D
var model_root: Node3D
var ink: Node3D
var yaw: float = 160.0
var pitch: float = -18.0
var zoom: float = 1.0
var pan: Vector2 = Vector2.ZERO
var touches: Dictionary = {}
var materials: Dictionary = {}
var flat_materials: Dictionary = {}
var flat_shader: Shader = Shader.new()
var flat_shader_double: Shader = Shader.new()
var flat_shader_front: Shader = Shader.new()
var drag: bool = false
var extent: float = 1.0
var diameter: float = 1.0
var web_callback: JavaScriptObject
var web_window: JavaScriptObject
var demo: bool = false
var demo_time: float = 0.0
var shoulder_demo: bool = false
var shoulder_demo_time: float = 0.0
var grip_player: AnimationPlayer
var grip_clip: StringName = &""
var grip_fraction: float = 0.0
var grip_loop: bool = false
var grip_elapsed: float = 0.0
var grip_hand: Node3D
var grip_focus: bool = false
var elbow_node: Node3D
var elbow_guard_node: Node3D
var elbow_guard_rest: Quaternion = Quaternion.IDENTITY
var elbow_rest: Quaternion = Quaternion.IDENTITY
var elbow_deg: float = 0.0
var elbow_loop: bool = false
var elbow_time: float = 0.0
var elbow_focus: bool = false

func _ready() -> void:
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = IconBackdrop.SOLID_COLOR
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#bbc9e1")
    env.ambient_light_energy = 0.60
    var world := WorldEnvironment.new()
    world.environment = env
    add_child(world)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52.0, -24.0, 0.0)
    sun.light_color = Color("#e3ecff")
    sun.light_energy = 1.7
    sun.shadow_enabled = false
    add_child(sun)
    camera = Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.keep_aspect = Camera3D.KEEP_HEIGHT
    camera.near = 0.01
    camera.far = 40.0
    camera.position = Vector3(0, 0, 8)
    add_child(camera)
    camera.make_current()
    orbit = Node3D.new()
    add_child(orbit)
    var packed := load("res://model.glb") as PackedScene
    if packed == null:
        push_error("Missing real Modesta GLB")
        return
    model_root = packed.instantiate() as Node3D
    orbit.add_child(model_root)
    grip_hand = model_root.find_child("Hand_R",true,false) as Node3D
    if model_root.find_child("Elbow_guard_rear_plate",true,false) != null:
        elbow_node = model_root.find_child("Forearm_R",true,false) as Node3D
        if elbow_node != null:
            elbow_rest = elbow_node.quaternion
            elbow_guard_node = model_root.find_child("Elbow_guard_follow_pivot",true,false) as Node3D
            if elbow_guard_node != null:
                elbow_guard_rest = elbow_guard_node.quaternion
    if grip_hand != null:
        for node in model_root.find_children("*","AnimationPlayer",true,false):
            var player := node as AnimationPlayer
            for clip in player.get_animation_list():
                if String(clip).get_file() == "Grip":
                    grip_player = player
                    grip_clip = clip
                    break
            if grip_player != null:
                break
        if grip_player != null:
            _set_grip(0.0)
    flat_shader.code = """shader_type spatial;
render_mode cull_back, depth_draw_opaque;
uniform vec4 tint : source_color = vec4(1.0);
uniform float metal = 0.0;
uniform float rough = 0.5;
uniform float specular_strength = 0.5;
void fragment() {
    vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
    float n2 = dot(face, face);
    if (n2 > 1e-20) {
        vec3 n = face * inversesqrt(n2);
        NORMAL = dot(n, NORMAL) < 0.0 ? -n : n;
    }
    ALBEDO = tint.rgb;
    METALLIC = metal;
    ROUGHNESS = rough;
    SPECULAR = specular_strength;
}
"""
    flat_shader_double.code = flat_shader.code.replace("cull_back", "cull_disabled")
    flat_shader_front.code = flat_shader.code.replace("cull_back", "cull_front")
    var is_torso := model_root.find_child("Frame_Thorax", true, false) != null
    var bounds := AABB()
    var first := true
    for node in model_root.find_children("*", "MeshInstance3D", true, false):
        var mesh := node as MeshInstance3D
        if mesh.mesh == null:
            continue
        var box: AABB = mesh.global_transform * mesh.get_aabb()
        bounds = box if first else bounds.merge(box)
        first = false
        var originals: Array = []
        for i in range(mesh.mesh.get_surface_count()):
            var source_material: Material = mesh.get_active_material(i)
            originals.append(source_material)
            if is_torso and source_material is StandardMaterial3D:
                var flat: Material = _flat_torso_material(source_material as StandardMaterial3D)
                mesh.set_surface_override_material(i, flat)
        materials[mesh] = originals
    if first:
        push_error("No meshes in source GLB")
        return
    if not first:
        diameter = bounds.size.length()
        extent = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
        model_root.position -= bounds.get_center()
    model_root.set_meta("sera_graphics_outline_category", "part")
    var rig := TorsoArticulation.new()
    if is_torso and rig.setup(model_root):
        articulation = rig
    if articulation != null:
        var candidate := RetargetTrial.new()
        if candidate.setup(orbit,model_root,articulation):
            trial = candidate
            trial.root.position = Vector3(0,-1.15,0)
            extent = maxf(2.5,2.5+(trial.size_percent-100.0)*0.007)
            diameter = maxf(2.75,2.75+(trial.size_percent-100.0)*0.007)
            yaw = 180.0
        else:
            if is_instance_valid(candidate.root):
                candidate.root.queue_free()
            push_warning("Optional torso FK trial unavailable; static preview retained")
    if trial == null:
        yaw = 20.0
        pitch = -12.0
    ink = ViewEdges.new()
    orbit.add_child(ink)
    if OS.has_feature("web"):
        web_window = JavaScriptBridge.get_interface("window")
        web_callback = JavaScriptBridge.create_callback(_web_command)
        web_window.seraNativeCommand = web_callback
        web_window.seraNativeReady(articulation != null)
        web_window.seraShoulderReady(articulation != null and articulation.has_shoulders())
        web_window.seraTrialReady(trial != null)
        web_window.seraGripReady(grip_player != null)
        web_window.seraElbowReady(elbow_node != null)
        _web_state()
    else:
        _ui()
    get_viewport().size_changed.connect(_view)
    _view()

func _set_grip(value: float) -> void:
    if grip_player == null:
        return
    grip_fraction = clampf(value,0.0,1.0)
    grip_player.play(grip_clip)
    grip_player.seek(grip_fraction * grip_player.get_animation(grip_clip).length,true)
    grip_player.pause()
    if web_window != null:
        web_window.seraGripState(grip_fraction)

func _set_elbow(value: float) -> void:
    if elbow_node == null:
        return
    elbow_deg = clampf(value,0.0,110.0)
    elbow_node.quaternion = elbow_rest * Quaternion(Vector3.RIGHT,deg_to_rad(-elbow_deg))
    if elbow_guard_node != null:
        elbow_guard_node.quaternion = elbow_guard_rest * Quaternion(Vector3.RIGHT,deg_to_rad(-elbow_deg * 0.5))
    if web_window != null:
        web_window.seraElbowState(elbow_deg)
    if grip_focus:
        _view()

func _process(delta: float) -> void:
    if elbow_loop and elbow_node != null:
        elbow_time += delta
        var e := fmod(elbow_time,4.0)
        _set_elbow(110.0 * (e/2.0 if e <= 2.0 else (4.0-e)/2.0))
    if grip_loop and grip_player != null:
        grip_elapsed += delta
        var t := fmod(grip_elapsed,4.0)
        _set_grip(t/2.0 if t <= 2.0 else (4.0-t)/2.0)
    if trial != null:
        trial.tick(delta)
        trial_state_elapsed += delta
        if trial_state_elapsed >= 0.12:
            trial_state_elapsed = 0.0
            if web_window != null:
                web_window.seraTrialState(trial.metrics)
        return
    if demo and articulation != null:
        demo_time += delta
        var t: float = fmod(demo_time, 12.0) / 12.0 * TAU
        articulation._set_pose(sin(t)*24.0, sin(t*2.0)*20.0)
        _web_state()
    if shoulder_demo and articulation != null and articulation.has_shoulders():
        shoulder_demo_time += delta
        var t: float = fmod(shoulder_demo_time,8.0)/8.0*TAU
        articulation.set_shoulder(0,10.0*sin(t),12.0*cos(t))
        articulation.set_shoulder(1,10.0*sin(t+PI*0.65),12.0*cos(t+PI*0.65))
        _web_state()

func _web_state() -> void:
    if web_window != null and articulation != null:
        web_window.seraNativeState(articulation.pitch_deg, articulation.side_deg, articulation.overlap_message)
        if articulation.has_shoulders():
            web_window.seraShoulderState(articulation.shoulder_up[0],articulation.shoulder_forward[0],articulation.shoulder_up[1],articulation.shoulder_forward[1])

func _web_command(args: Array) -> void:
    if args.is_empty():
        return
    var op: String = str(args[0])
    match op:
        "elbow":
            if elbow_node != null and args.size() == 2:
                elbow_loop = false
                _set_elbow(float(args[1]))
        "elbow_loop":
            if elbow_node != null and args.size() == 2:
                elbow_loop = bool(args[1])
                elbow_time = elbow_deg / 55.0
        "elbow_focus":
            if elbow_node != null and args.size() == 2:
                elbow_focus = bool(args[1])
                grip_focus = false
                zoom = 2.4 if elbow_focus else 1.0
                pan = Vector2.ZERO
                _view()
        "grip":
            if grip_player != null and args.size() == 2:
                grip_loop = false
                _set_grip(float(args[1]))
        "grip_loop":
            if grip_player != null and args.size() == 2:
                grip_loop = bool(args[1])
                grip_elapsed = grip_fraction * 2.0
        "grip_focus":
            if grip_hand != null and args.size() == 2:
                grip_focus = bool(args[1])
                elbow_focus = false
                zoom = 2.8 if grip_focus else 1.0
                pan = Vector2.ZERO
                _view()
        "clip":
            if trial != null and args.size() == 2:
                trial.set_clip(str(args[1]))
        "linked":
            if trial != null and args.size() == 2:
                trial.linked = bool(args[1])
        "play":
            if trial != null and args.size() == 2:
                trial.playing = bool(args[1])
        "size":
            if trial != null and args.size() == 2:
                trial.set_size_percent(float(args[1]))
                extent = maxf(2.5,2.5+(trial.size_percent-100.0)*0.007)
                diameter = maxf(2.75,2.75+(trial.size_percent-100.0)*0.007)
                _view()
        "neck_depth":
            if trial != null and args.size() == 2:
                trial.set_neck_depth_percent(float(args[1]))
        "speed":
            if trial != null and args.size() == 2:
                trial.speed = clampf(float(args[1]),0.1,2.0)
        "pose":
            if articulation != null and args.size() == 3:
                demo = false
                articulation._set_pose(clampf(float(args[1]),-24.0,30.0),clampf(float(args[2]),-24.0,24.0))
        "joint":
            if articulation != null and args.size() == 2:
                demo = false
                articulation.current_joint = clampi(int(args[1]),-1,2)
                articulation._set_pose(0,0)
        "shoulder":
            if articulation != null and args.size() == 4:
                shoulder_demo = false
                articulation.set_shoulder(clampi(int(args[1]),-1,1),float(args[2]),float(args[3]))
        "shoulder_demo":
            if articulation != null and args.size() == 2:
                shoulder_demo = bool(args[1])
                shoulder_demo_time = 0.0
        "interior":
            if articulation != null and args.size() == 2:
                for mesh in articulation.armor:
                    mesh.visible = not bool(args[1])
        "cover":
            if articulation != null and args.size() == 2:
                for mesh in articulation.inner_covers:
                    mesh.visible = bool(args[1])
        "outline":
            if args.size() == 2:
                ink.set_contour_enabled(bool(args[1]))
        "shade":
            if args.size() == 2:
                _shade(bool(args[1]))
        "view":
            if args.size() == 3:
                yaw = float(args[1])
                pitch = float(args[2])
                pan = Vector2.ZERO
                _view()
        "reset":
            grip_loop = false
            grip_focus = false
            elbow_loop = false
            elbow_focus = false
            _set_elbow(0.0)
            _set_grip(0.0)
            demo = false
            shoulder_demo = false
            yaw = 160.0 if trial != null else 20.0
            pitch = -18.0 if trial != null else -12.0
            zoom = 1.0
            pan = Vector2.ZERO
            if trial != null:
                trial.elapsed = 0.0
                trial.set_neck_depth_percent(RetargetTrial.DEFAULT_NECK_DEPTH_PERCENT)
                trial.set_size_percent(RetargetTrial.DEFAULT_SIZE_PERCENT)
                extent = maxf(2.5,2.5+(trial.size_percent-100.0)*0.007)
                diameter = maxf(2.75,2.75+(trial.size_percent-100.0)*0.007)
            elif articulation != null:
                articulation._set_pose(0,0)
                articulation.set_shoulder(-1,0,0)
            _view()
        "demo":
            if articulation != null and args.size() == 2:
                demo = bool(args[1])
                demo_time = 0.0
    _web_state()

func _view() -> void:
    if not is_instance_valid(camera) or not is_instance_valid(model_root):
        return
    orbit.rotation_degrees = Vector3(pitch, yaw, 0)
    orbit.position = Vector3(pan.x, pan.y, 0)
    if elbow_focus and elbow_node != null:
        var elbow_center := orbit.to_local(elbow_node.global_position)
        var elbow_displacement := orbit.basis * elbow_center
        orbit.position -= Vector3(elbow_displacement.x,elbow_displacement.y,0)
    elif grip_focus and grip_hand != null:
        var center := orbit.to_local(grip_hand.global_position) + Vector3(0,-0.065,0)
        var displacement := orbit.basis * center
        orbit.position -= Vector3(displacement.x,displacement.y,0)
    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    var aspect: float = viewport_size.x / maxf(viewport_size.y, 1.0)
    camera.size = maxf(extent * 1.35, diameter * 1.08 / maxf(0.1, minf(aspect, 1.0))) / zoom
    camera.v_offset = -camera.size * 0.15 if OS.has_feature("web") else 0.0

func _ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    var rows := VBoxContainer.new()
    rows.position = Vector2(12, 12)
    layer.add_child(rows)
    var bar := HBoxContainer.new()
    rows.add_child(bar)
    var outline := CheckButton.new()
    outline.text = "ゲーム枠線"
    outline.button_pressed = true
    outline.toggled.connect(func(on: bool): ink.set_contour_enabled(on))
    bar.add_child(outline)
    var shade := CheckButton.new()
    shade.text = "材質・照明"
    shade.button_pressed = true
    shade.toggled.connect(_shade)
    bar.add_child(shade)
    var reset := Button.new()
    reset.text = "リセット"
    reset.pressed.connect(func():
        yaw = 160.0
        pitch = -18.0
        zoom = 1.0
        pan = Vector2.ZERO
        _view())
    bar.add_child(reset)
    var views := HBoxContainer.new()
    rows.add_child(views)
    _view_button(views, "正面", 0.0, 0.0)
    _view_button(views, "右", -90.0, 0.0)
    _view_button(views, "背面", 180.0, 0.0)
    _view_button(views, "左", 90.0, 0.0)
    _view_button(views, "上", 0.0, 90.0)
    _view_button(views, "下", 0.0, -90.0)
    _view_button(views, "斜め", -35.0, 18.0)
    if articulation != null:
        articulation.add_controls(rows)

func _view_button(row: HBoxContainer, title: String, angle: float, elevation: float) -> void:
    var button := Button.new()
    button.text = title
    button.pressed.connect(func():
        yaw = angle
        pitch = elevation
        pan = Vector2.ZERO
        _view())
    row.add_child(button)

func _input(event: InputEvent) -> void:
    # A release over a UI control must not leave a viewport drag captured.
    if event is InputEventScreenTouch and not event.pressed:
        touches.erase(event.index)
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
        drag = false

func _flat_torso_material(source: StandardMaterial3D) -> Material:
    # R20 materials are opaque solid colors. Do not replace texture/effect materials.
    if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or source.albedo_texture != null or source.normal_enabled or source.emission_enabled or source.metallic_texture != null or source.roughness_texture != null or source.vertex_color_use_as_albedo:
        return source
    if flat_materials.has(source):
        return flat_materials[source]
    var mat := ShaderMaterial.new()
    mat.shader = flat_shader
    if source.cull_mode == BaseMaterial3D.CULL_DISABLED:
        mat.shader = flat_shader_double
    elif source.cull_mode == BaseMaterial3D.CULL_FRONT:
        mat.shader = flat_shader_front
    mat.set_shader_parameter("tint", source.albedo_color)
    mat.set_shader_parameter("metal", source.metallic)
    mat.set_shader_parameter("rough", source.roughness)
    mat.set_shader_parameter("specular_strength", source.metallic_specular)
    flat_materials[source] = mat
    return mat

func _shade(on: bool) -> void:
    for mesh in materials:
        var originals: Array = materials[mesh]
        for i in range(originals.size()):
            var original: Material = originals[i]
            if on:
                mesh.set_surface_override_material(i, flat_materials.get(original, original))
            elif original is BaseMaterial3D:
                var neutral := original.duplicate() as BaseMaterial3D
                neutral.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
                mesh.set_surface_override_material(i, neutral)

func _unhandled_input(event: InputEvent) -> void:
    if not is_instance_valid(orbit) or not is_instance_valid(model_root):
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            if touches.size() < 2:
                touches[event.index] = event.position
        else:
            touches.erase(event.index)
    elif event is InputEventScreenDrag and touches.has(event.index):
        var old: Vector2 = touches[event.index]
        if touches.size() == 2:
            var other: Vector2 = Vector2.ZERO
            for key in touches:
                if key != event.index:
                    other = touches[key]
            var before := old.distance_to(other)
            if before > 1.0:
                zoom = clampf(zoom * event.position.distance_to(other) / before, 0.25, 4.0)
            var delta: Vector2 = event.position - old
            pan += Vector2(delta.x, -delta.y) * camera.size / maxf(1.0, get_viewport().get_visible_rect().size.y) * 0.5
        else:
            yaw = fposmod(yaw + event.relative.x * 0.4, 360.0)
            pitch = clampf(pitch + event.relative.y * 0.4, -89.0, 89.0)
        touches[event.index] = event.position
        _view()
    elif event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            drag = event.pressed
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
            zoom = clampf(zoom * 1.1, 0.25, 4.0)
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            zoom = clampf(zoom / 1.1, 0.25, 4.0)
        _view()
    elif event is InputEventMouseMotion and drag:
        yaw = fposmod(yaw + event.relative.x * 0.4, 360.0)
        pitch = clampf(pitch + event.relative.y * 0.4, -89.0, 89.0)
        _view()
