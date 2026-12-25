extends RefCounted
## Castings of the starter base: garage, scrap workbench, container store and
## the wreckage around them. One functional body is one mesh. Steel greys and
## one dull brass only; colour belongs to lamps, screens and their reflections.
const Sculpt = preload("res://scripts/sera_worksite_sculpt.gd")
const Paint = preload("res://scrap_yard/world/yard_paint.gdshader")
const Buildings = preload("res://scrap_yard/world/yard_buildings.gd")
const Wrecks = preload("res://scrap_yard/world/yard_wrecks.gd")
static var _cache: Dictionary = {}


static func make(kind: String) -> ArrayMesh:
    if not _cache.has(kind):
        var b := Sculpt.new()
        if not (Buildings.build(b, kind) or Wrecks.build(b, kind)):
            push_error("Unknown starter base casting: " + kind)
            return null
        _cache[kind] = b.finish()
    return _cache[kind] as ArrayMesh


static func material(options: Dictionary = {}) -> ShaderMaterial:
    var mat := ShaderMaterial.new()
    mat.shader = Paint
    for key: String in options:
        mat.set_shader_parameter(key, options[key])
    return mat


static func attach(parent: Node3D, kind: String, mat: Material) -> MeshInstance3D:
    var draw := MeshInstance3D.new()
    draw.name = kind
    draw.mesh = make(kind)
    draw.material_override = mat
    parent.add_child(draw)
    return draw


static func _node(parent: Node3D, label: String, at: Vector3 = Vector3.ZERO) -> Node3D:
    var n := Node3D.new()
    n.name = label
    n.position = at
    parent.add_child(n)
    return n


# Same node names and entry marks as the imported model it replaces: the
# placement store, the pins and the rain shelter all address them by name.
static func facilities() -> Node3D:
    var root := Node3D.new()
    root.name = "ThreeFacilities"
    var garage := _node(root, "SERA_Nexus_Equivalent")
    var warm := Color("#ffbe74")
    var skin := material({"glow_a": Vector4(0.0, 2.35, 0.50, 6.0), "glow_a_tint": warm, "glow_strength": 1.05})
    var shell := _node(garage, "SERA_Scrapyard_Shelter")
    attach(shell, "garage_shell", skin)
    var lean := _node(garage, "SERA_Garage_LeanTo")
    attach(lean, "garage_leanto", skin)
    var bay := _node(garage, "SERA_Repair_Bay")
    attach(bay, "garage_bay", skin)
    var work := _node(garage, "SERA_Repair_Arm")
    attach(work, "garage_arm", skin)
    attach(_node(garage, "SERA_Repair_Subject"), "garage_leg", skin)
    var hoist := _node(garage, "SERA_Hoist_Ring")
    attach(hoist, "garage_hoist", skin)
    _node(bay, "SERA_Repair_Bay_Interaction", Vector3(0.55, 0.64, 0.26))
    _node(garage, "SERA_Nexus_Equivalent_Entry", Vector3(0.0, 0.19, 2.21))

    var labo := _node(root, "SERA_Labo_Equivalent", Vector3(5.9, 0.0, 2.38))
    var bench_skin := material({"glow_a": Vector4(0.45, 2.0, 0.85, 3.0), "glow_a_tint": warm, "glow_strength": 0.95})
    attach(_node(labo, "SERA_Workshop_Frame"), "workshop_frame", bench_skin)
    var processor := _node(labo, "Scrap_Processor")
    attach(processor, "workshop_processor", bench_skin)
    attach(_node(labo, "SERA_Workshop_Bench"), "workshop_bench", bench_skin)
    _node(processor, "SERA_Scrap_Processor_Interaction", Vector3(-0.37, 0.67, 0.32))
    _node(labo, "SERA_Labo_Equivalent_Entry", Vector3(0.0, 0.19, 1.11))

    var store := _node(root, "SERA_Scrap_Storage", Vector3(10.52, 0.0, -0.32))
    var store_skin := material({"glow_a": Vector4(0.0, 1.62, 1.05, 2.6), "glow_a_tint": warm, "glow_strength": 0.90})
    attach(_node(store, "SERA_Container_Shell"), "store_shell", store_skin)
    attach(_node(store, "SERA_Container_Stock"), "store_stock", store_skin)
    attach(_node(store, "SERA_Container_Crates"), "store_crates", store_skin)
    _node(store, "SERA_Scrap_Storage_Interaction", Vector3(0.0, 0.55, 1.23))
    return root
