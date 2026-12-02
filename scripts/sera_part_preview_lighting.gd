extends RefCounted
## Shared equipment part preview lighting. Both in-game and native authoring use this source.
const IconBackdrop = preload("res://scripts/sera_icon_background.gd")

static func install(root: Node3D, nexus_brighter_backdrop: bool = false) -> void:
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = (
        Color("#afc4d1") if nexus_brighter_backdrop else IconBackdrop.SOLID_COLOR)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#bbc9e1")
    env.ambient_light_energy = 0.60
    var world := WorldEnvironment.new()
    world.environment = env
    root.add_child(world)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52.0, -24.0, 0.0)
    sun.light_color = Color("#e3ecff")
    sun.light_energy = 1.7
    sun.shadow_enabled = false
    root.add_child(sun)
