extends SceneTree
## Bakes the refined NEXUS room. Reads the R6 scene for its atlas, displays,
## keys, leads and node contract; writes assets/nexus/r7/interior.scn.
## godot --headless --path . --script tools/nexus_room/bake.gd
const Sculpt = preload("res://tools/nexus_room/room_sculpt.gd")
const Castings = preload("res://tools/nexus_room/room_castings.gd")
const FROM := "res://assets/nexus/r6/interior.scn"
const TO := "res://assets/nexus/r7/interior.scn"
# node path -> casting. Each casting receives the original mesh of its node.
const REPLACE := {
    "Fixed/Pad": "Pad", "Fixed/Clamp": "Clamp", "Fixed/Head": "Head", "Fixed/Lift": "Lift", "Fixed/Optic": "Optic",
    "Fixed/Memory": "Memory", "Fixed/Stairs": "Stairs", "Fixed/Portal": "Portal", "Fixed/Surround": "Surround", "Fixed/Ramp": "Ramp",
    "Fixed/Floor": "Floor", "Fixed/Bus": "Bus", "Fixed/Bulkhead": "Bulkhead", "Fixed/Wall": "Wall", "Fixed/Vent": "Vent",
    "Fixed/Truss": "Truss", "Fixed/Light": "Light", "Fixed/Socket": "Socket",
    "CeilingDriveRotor/Bearing": "Bearing", "CeilingDriveRotor/Arm0/Tool": "Tool", "CeilingDriveRotor/Arm1/Tool": "Tool", "CeilingDriveRotor/Arm2/Tool": "Tool",
    "LeftRotatingCyanMaintenanceOptics": "Optics", "Scanner": "Scanner",
    "System/Housing": "System", "System/Keys": "SystemKeys", "System/Fan": "Fan",
    "Training/Housing": "Training", "Training/Stick": "TrainingStick", "Training/Fan": "Fan", "Training/Mast": "Mast", "Training/Tracker": "Tracker",
    "Archive/Housing": "Archive", "Kiosk/Housing": "Kiosk",
}
const DROP: Array = ["Drain", "Guide"]
# Drawn with the backdrop material. The LIGHT slider reaches it through Bulkhead.
const BACKDROP: Array = ["Floor", "Bulkhead", "Wall", "Vent", "Truss"]
# The scan and lift machine hangs among its own lamps.
const CEILING: Array = ["Optic", "Head", "Lift", "Clamp", "Bearing", "Tool", "Optics", "Scanner"]
# Warm grey hall, cold deck. Only the hue counts; brightness stays as painted.
const TINT: Dictionary = {"wall_tint": "#ae9b89", "deck_tint": "#6a87a2", "roof_tint": "#968e84"}


func _initialize() -> void:
    # Without this the atlas drops its compressed source and saves empty.
    PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
    var room := (load(FROM) as PackedScene).instantiate() as Node3D
    var total: int = 0
    var fixed := room.get_node("Fixed") as Node3D
    var plain := (fixed.get_node("Pad") as MeshInstance3D).material_override as ShaderMaterial
    var shell := ShaderMaterial.new()
    var code := Shader.new()
    code.code = FileAccess.get_file_as_string("res://tools/nexus_room/room_backdrop.gdshader")
    shell.shader = code
    shell.set_shader_parameter("albedo_image", plain.get_shader_parameter("albedo_image"))
    shell.set_shader_parameter("brightness", 1.0)
    for zone: String in TINT:
        var c := Color(str(TINT[zone]))
        shell.set_shader_parameter(zone, Vector3(c.r, c.g, c.b) / (0.299 * c.r + 0.587 * c.g + 0.114 * c.b))
    Castings.ramp = (fixed.get_node("Ramp") as MeshInstance3D).mesh
    for path: String in REPLACE:
        var node := room.get_node(path) as MeshInstance3D
        node.mesh = _cast(REPLACE[path], node.mesh)
    for kind: String in DROP:
        var old := fixed.get_node(kind)
        fixed.remove_child(old)
        old.free()
    _repaint_atlas(room, plain.get_shader_parameter("albedo_image"))
    for kind: String in BACKDROP:
        (fixed.get_node(kind) as MeshInstance3D).material_override = shell
    # The deck leads and the gate leaves keep their mesh; navy to steel only.
    for path: String in ["Feeds", "DeploymentSlidingArmor"]:
        for node in room.get_node(path).find_children("*", "MeshInstance3D", true, false):
            (node as MeshInstance3D).mesh = _steeled((node as MeshInstance3D).mesh)
    room.name = "NexusR7"
    for node in room.find_children("*", "MeshInstance3D", true, false):
        total += (node as MeshInstance3D).mesh.surface_get_array_index_len(0) / 3
    var packed := PackedScene.new()
    var error := packed.pack(room)
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO.get_base_dir()))
    if error == OK:
        error = ResourceSaver.save(packed, TO, ResourceSaver.FLAG_COMPRESS)
    print("BAKE ", error_string(error), " meshes=", room.find_children("*", "MeshInstance3D", true, false).size(), " triangles=", total)
    for node in room.find_children("*", "MeshInstance3D", true, false):
        print("  ", room.get_path_to(node), " ", (node as MeshInstance3D).mesh.surface_get_array_index_len(0) / 3, " ", (node as MeshInstance3D).mesh.get_aabb())
    room.free()
    quit(0 if error == OK else 1)


func _cast(kind: String, original: Mesh) -> ArrayMesh:
    var b := Sculpt.new()
    b.lamps = kind == "Light"
    if kind == "Stairs":
        b.navy_from = 0.40
        b.steel_share = 1.45
    if kind in CEILING:
        b.calm = 1.25
    if not Castings.build(b, kind, original):
        push_error("Unknown casting " + kind)
    return b.finish()


func _steeled(from: Mesh) -> ArrayMesh:
    var to := ArrayMesh.new()
    for i in range(from.get_surface_count()):
        var arrays: Array = from.surface_get_arrays(i)
        var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
        for k in range(paint.size()):
            paint[k] = Sculpt.temper(paint[k])
        arrays[Mesh.ARRAY_COLOR] = paint
        to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        to.surface_set_material(i, from.surface_get_material(i))
    for key in from.get_meta_list():
        to.set_meta(key, from.get_meta(key))
    return to


# The stamped plates and housings stay as drawn; only their colour is held
# back. Displays, signs, key lamps and light strips are not touched.
func _repaint_atlas(_room: Node3D, atlas: PortableCompressedTexture2D) -> void:
    var image: Image = atlas.get_image()
    image.decompress()
    var mips: bool = image.has_mipmaps()
    image.clear_mipmaps()
    # Navy deck, hatch and duct plates; door leaves; stand dial.
    for row: Array in [[Rect2i(0, 0, 512, 512), 1.0, 0.92], [Rect2i(0, 1536, 1024, 512), 1.0, 0.92], [Rect2i(1024, 1600, 512, 80), 1.0, 0.92],
            [Rect2i(1024, 816, 512, 208), 1.0, 0.92], [Rect2i(1536, 816, 512, 208), 1.0, 0.90]]:
        var part: Image = image.get_region(row[0])
        part.adjust_bcs(row[1], 1.0, row[2])
        image.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), (row[0] as Rect2i).position)
    var turned: int = 0
    for y in range(1024, 1536):
        for x in range(2048):
            var c: Color = image.get_pixel(x, y)
            var lamp: float = smoothstep(0.50, 0.62, c.s) * smoothstep(0.55, 0.70, c.v)
            if c.v < 0.03 or lamp > 0.98:
                continue
            # Pale cyan and cream housings: worn paint on iron.
            var pale: float = smoothstep(0.55, 0.85, c.v)
            var navy: bool = c.h > 0.545 and c.h < 0.66 and c.v < 0.60
            var to := Color.from_hsv(c.h, c.s * (0.92 if navy else 0.52), c.v * lerpf(0.98, 0.84, pale))
            image.set_pixel(x, y, to.lerp(c, lamp))
            turned += 1
    # Navy plates to steel. Displays and signs keep their own ground.
    for y in range(2048):
        for x in range(2048):
            if y >= 512 and y < 1024 and x < 512 or y < 306 and x >= 1024:
                continue
            var c: Color = image.get_pixel(x, y)
            var to: Color = Sculpt.temper(c, 1.75 if y >= 816 and y < 1024 and x >= 1024 else 1.0)
            if to != c:
                image.set_pixel(x, y, to)
    if mips:
        image.generate_mipmaps()
    # Written into the same resource so every material keeps its reference.
    atlas.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
    print("ATLAS muted=", turned, " mips=", mips)
