extends SceneTree
## Step 3 of the starter-yard bake (after export_parts.gd and cull.py):
## the original facilities in held-back paint, the working parts that were
## missing from them, and the wreck field. Writes scrap_yard/world/*.scn.
## Needs a display: texture arrays are not kept by the headless renderer.
## The field is written to FIELD_*.tri first; run cull.py on it and bake again.
##   PARTS=<folder> godot --script tools/starter_yard/bake.gd
const Parts = preload("res://tools/starter_yard/parts.gd")
const Sculpt = preload("res://tools/starter_yard/scrap_sculpt.gd")
const Extras = preload("res://tools/starter_yard/extras.gd")
const Field = preload("res://tools/starter_yard/field.gd")
const Paint = preload("res://scrap_yard/world/yard_paint.gdshader")
const OUT := "res://scrap_yard/world/"
const TILE := 256
# Per layer: saturation, brightness, saturation of the rust on it. Order of
# brightness between the paints is that of the original yard.
const GRADES: Array = [
    [0.82, 0.84, 0.58], [0.80, 0.96, 0.58], [0.58, 0.88, 0.60], [0.74, 0.92, 0.56], [0.80, 0.76, 0.58], [0.85, 0.98, 0.56],
    [0.62, 0.72, 1.0], [0.62, 0.74, 1.0], [0.70, 0.90, 1.0], [0.90, 1.05, 1.0], [0.90, 0.95, 1.0]]
var _paints: Texture2DArray


func _initialize() -> void:
    var source: Node3D = (load(Parts.SOURCE) as PackedScene).instantiate()
    _paints = _mix_paints(source)
    ResourceSaver.save(_paints, OUT + "yard_paints.res", ResourceSaver.FLAG_COMPRESS)
    _paints = load(OUT + "yard_paints.res")
    _facilities(source)
    _field()
    source.free()
    quit()


# ---- paint -----------------------------------------------------------------
func _mix_paints(source: Node3D) -> Texture2DArray:
    var found: Dictionary = {}
    for id: String in Parts.BUILDINGS:
        for row: Dictionary in Parts.soup(source.find_child(Parts.BUILDINGS[id], true, false)):
            if row.texture != null:
                found[Parts.LAYERS[row.code]] = row.texture
    var images: Array[Image] = []
    for layer in range(12):
        var image: Image
        if found.has(layer):
            image = (found[layer] as Texture2D).get_image()
            image.decompress()
            image.clear_mipmaps()
            image.convert(Image.FORMAT_RGB8)
            image.resize(TILE, TILE, Image.INTERPOLATE_CUBIC)
            var grade: Array = GRADES[layer]
            for y in range(TILE):
                for x in range(TILE):
                    var c: Color = image.get_pixel(x, y)
                    var red: float = 1.0 if c.h < 0.10 or c.h > 0.94 else 0.0
                    var rust: float = red * smoothstep(0.30, 0.42, c.s)
                    if layer == 2:
                        rust = smoothstep(0.50, 0.40, c.v)
                    elif layer == 3:
                        rust = smoothstep(0.52, 0.62, c.v)
                    elif layer > 5:
                        rust = 0.0
                    image.set_pixel(x, y, Color.from_hsv(c.h, c.s * lerpf(grade[0], grade[2], rust), minf(c.v * lerpf(grade[1], 0.94, rust), 1.0)))
        else:
            image = Image.create(TILE, TILE, false, Image.FORMAT_RGB8)
            image.fill(Color.WHITE)
        image.generate_mipmaps()
        images.append(image)
    var pack := Texture2DArray.new()
    pack.create_from_images(images)
    return pack


func _skin(options: Dictionary) -> ShaderMaterial:
    var m := ShaderMaterial.new()
    m.shader = Paint
    m.set_shader_parameter("paints", _paints)
    for key: String in options:
        m.set_shader_parameter(key, options[key])
    return m


func _node(parent: Node3D, label: String, at: Vector3 = Vector3.ZERO) -> Node3D:
    var n := Node3D.new()
    n.name = label
    n.position = at
    parent.add_child(n)
    return n


func _draw(parent: Node3D, label: String, b: RefCounted, skin: Material) -> MeshInstance3D:
    var draw := MeshInstance3D.new()
    draw.name = label
    draw.mesh = b.finish()
    draw.mesh.remove_meta("rf_boxes")
    draw.material_override = skin
    parent.add_child(draw)
    print("BAKE ", label, " ", b.triangles, " ", draw.mesh.get_aabb())
    return draw


# Original parts chosen by pick(row), as one mesh.
func _original(id: String, building: Node3D, pick: Callable, move: Callable = Callable()) -> RefCounted:
    var keep: PackedByteArray = FileAccess.get_file_as_bytes("%s/%s.keep" % [OS.get_environment("PARTS"), id])
    var b := Sculpt.new()
    var first: int = 0
    for row: Dictionary in Parts.soup(building):
        if pick.call(row):
            b.adopt(row, Parts.LAYERS[row.code], keep, first, move)
        first += (row.points as PackedVector3Array).size() / 3
    assert(first == keep.size())
    return b


func _facilities(source: Node3D) -> void:
    var root := Node3D.new()
    root.name = "ThreeFacilities"
    var warm := Color("#ffbe74")
    var from: Node3D = source.find_child("SERA_Nexus_Equivalent", true, false)
    var garage := _node(root, "SERA_Nexus_Equivalent")
    var skin := _skin({"glow_a": Vector4(Extras.BULB.x, Extras.BULB.y - 0.1, Extras.BULB.z, 3.6), "glow_a_tint": warm, "glow_strength": 1.15, "exposure": 0.84})
    var cloth := func(row: Dictionary) -> bool: return row.code == "17" or row.code == "18"
    var shell: RefCounted = _original("NEXUS", from, func(row: Dictionary) -> bool: return row.part == "SERA_Scrapyard_Shelter" and not cloth.call(row))
    Extras.garage_roof(shell)
    _draw(_node(garage, "SERA_Scrapyard_Shelter"), "garage_shell", shell, skin)
    _draw(_node(garage, "SERA_Garage_Awning"), "garage_awning", _original("NEXUS", from, cloth), skin)
    var bay := _node(garage, "SERA_Repair_Bay")
    _draw(bay, "garage_arm", _original("NEXUS", from, func(row: Dictionary) -> bool: return row.part == "SERA_Repair_Bay"), skin)
    _node(bay, "SERA_Repair_Bay_Interaction", Vector3(0.55, 0.64, 0.26))
    for part: String in ["garage_leg", "garage_hoist"]:
        var b := Sculpt.new()
        Extras.new().call(part, b)
        _draw(_node(garage, {"garage_leg": "SERA_Repair_Subject", "garage_hoist": "SERA_Hoist"}[part]), part, b, skin)
    var heap := Sculpt.new()
    Extras.garage_rubble(heap)
    var pile := _draw(_node(garage, "SERA_Garage_Rubble"), "garage_rubble", heap, _skin({"exposure": 0.66}))
    pile.set_meta("yard_no_contour", true)
    _node(garage, "SERA_Nexus_Equivalent_Entry", Vector3(0.0, 0.19, 2.21))

    from = source.find_child("SERA_Labo_Equivalent", true, false)
    var labo := _node(root, "SERA_Labo_Equivalent", Vector3(5.9, 0.0, 2.38))
    skin = _skin({"glow_a": Vector4(0.0, 1.95, 0.80, 2.4), "glow_a_tint": warm, "glow_strength": 0.95, "exposure": 0.86})
    _draw(_node(labo, "SERA_Workshop_Frame"), "workshop_frame", _original("LABO", from, func(row: Dictionary) -> bool: return row.part == "SERA_Labo_Equivalent"), skin)
    var processor := _node(labo, "Scrap_Processor")
    _draw(processor, "workshop_processor", _original("LABO", from, func(row: Dictionary) -> bool: return row.part == "Scrap_Processor"), skin)
    _node(processor, "SERA_Scrap_Processor_Interaction", Vector3(-0.37, 0.67, 0.32))
    var feed := Sculpt.new()
    Extras.workshop_hopper(feed)
    _draw(_node(labo, "SERA_Workshop_Hopper"), "workshop_hopper", feed, skin)
    _node(labo, "SERA_Labo_Equivalent_Entry", Vector3(0.0, 0.19, 1.11))

    from = source.find_child("SERA_Scrap_Storage", true, false)
    var store := _node(root, "SERA_Scrap_Storage", Vector3(10.52, 0.0, -0.32))
    skin = _skin({"glow_a": Vector4(0.30, 1.30, 0.80, 2.2), "glow_a_tint": warm, "glow_strength": 0.95, "exposure": 0.86})
    var box: RefCounted = _original("STORAGE", from, func(_row: Dictionary) -> bool: return true)
    Extras.store_roof(box)
    _draw(_node(store, "SERA_Container_Shell"), "store_shell", box, skin)
    var stock := Sculpt.new()
    Extras.store_stock(stock)
    _draw(_node(store, "SERA_Container_Stock"), "store_stock", stock, skin)
    _node(store, "SERA_Scrap_Storage_Interaction", Vector3(0.0, 0.55, 1.23))
    _keep(root, OUT + "starter_facilities.scn")


func _field() -> void:
    var root := Node3D.new()
    root.name = "WreckField"
    var far := _skin({"exposure": 0.46})
    for part: String in ["belt", "islands"]:
        var b := Sculpt.new()
        Field.new().call(part, b)
        b = _seen(b, "FIELD_" + part)
        _draw(root, part, b, far)
    var exit := _node(root, "SERA_Wasteland_Exit", Field.GATE)
    exit.rotation.y = Field.GATE_YAW
    var source: Node3D = (load(Parts.SOURCE) as PackedScene).instantiate()
    # The two marker posts stood 6 m apart; here they flank the way out.
    var posts: RefCounted = _original("EXIT", source.find_child("SERA_Wasteland_Exit", true, false), func(_row: Dictionary) -> bool: return true,
        func(p: Vector3) -> Variant: return null if absf(p.x) < 2.0 else Vector3(1.35 if p.x < 0.0 else -1.35, 0, 0))
    source.free()
    Extras.exit_ground(posts)
    _draw(exit, "exit_posts", posts, _skin({"exposure": 0.78}))
    var offcuts := Sculpt.new()
    Extras.offcuts(offcuts)
    _draw(root, "WorkshopStock", offcuts, _skin({"exposure": 0.72}))
    _keep(root, OUT + "starter_field.scn")


# Drops the triangles cull.py found hidden; without its answer, writes the
# question and keeps all.
func _seen(b: RefCounted, label: String) -> RefCounted:
    var folder: String = OS.get_environment("PARTS")
    FileAccess.open("%s/%s.tri" % [folder, label], FileAccess.WRITE).store_buffer(b.soup())
    var keep: PackedByteArray = FileAccess.get_file_as_bytes("%s/%s.keep" % [folder, label])
    if keep.size() != b.triangles:
        print("BAKE ", label, " not culled")
        return b
    return b.sifted(keep)


func _keep(root: Node3D, path: String) -> void:
    for n in root.find_children("*", "", true, false):
        n.owner = root
    var pack := PackedScene.new()
    pack.pack(root)
    var err: int = ResourceSaver.save(pack, path, ResourceSaver.FLAG_COMPRESS)
    print("BAKE OK " if err == OK else "BAKE FAILED ", path)
    root.free()
