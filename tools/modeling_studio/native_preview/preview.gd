extends Node3D
## Native authoring preview: use SERA's real visible-mesh-ID compositor.
## The imported GLB stays the source; no browser-side triangulation.
const ViewEdges = preload("res://scripts/sera_view_edges.gd")
const IconBackdrop = preload("res://scripts/sera_icon_background.gd")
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
var drag: bool = false
var extent: float = 1.0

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
            originals.append(mesh.get_active_material(i))
        materials[mesh] = originals
    if not first:
        extent = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
        model_root.position -= bounds.get_center()
    model_root.set_meta("sera_graphics_outline_category", "part")
    ink = ViewEdges.new()
    model_root.add_child(ink)
    _ui()
    _view()

func _view() -> void:
    if not is_instance_valid(camera):
        return
    orbit.rotation_degrees = Vector3(pitch, yaw, 0)
    orbit.position = Vector3(pan.x, pan.y, 0)
    camera.size = maxf(extent, 0.001) * 1.35 / zoom

func _ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    var bar := HBoxContainer.new()
    bar.position = Vector2(12, 12)
    layer.add_child(bar)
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

func _shade(on: bool) -> void:
    for mesh in materials:
        var originals: Array = materials[mesh]
        for i in range(originals.size()):
            var original: Material = originals[i]
            if on:
                mesh.set_surface_override_material(i, original)
            elif original is BaseMaterial3D:
                var neutral := original.duplicate() as BaseMaterial3D
                neutral.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
                mesh.set_surface_override_material(i, neutral)

func _unhandled_input(event: InputEvent) -> void:
    if not is_instance_valid(orbit):
        return
    if event is InputEventScreenTouch:
        if event.pressed:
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
            yaw += event.relative.x * 0.4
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
        yaw += event.relative.x * 0.4
        pitch = clampf(pitch + event.relative.y * 0.4, -89.0, 89.0)
        _view()
