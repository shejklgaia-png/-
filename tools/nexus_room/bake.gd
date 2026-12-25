extends SceneTree
## Bakes the refined NEXUS room. Reads the R6 scene for its atlas, displays,
## keys, leads and node contract; writes assets/nexus/r7/interior.scn.
## godot --headless --path . --script tools/nexus_room/bake.gd
const Sculpt = preload("res://tools/nexus_room/room_sculpt.gd")
const Castings = preload("res://tools/nexus_room/room_castings.gd")
const FROM := "res://assets/nexus/r6/interior.scn"
const TO := "res://assets/nexus/r7/interior.scn"
# node path -> casting
const REPLACE := {
    "Fixed/Pad": "Pad", "Fixed/Clamp": "Clamp", "Fixed/Head": "Head", "Fixed/Lift": "Lift",
    "Fixed/Memory": "Memory", "Fixed/Stairs": "Stairs", "Fixed/Portal": "Portal", "Fixed/Ramp": "Ramp", "Fixed/Floor": "Floor",
    "Fixed/Bus": "Bus", "Fixed/Bulkhead": "Bulkhead", "Fixed/Light": "Light",
    "CeilingDriveRotor/Bearing": "Bearing", "CeilingDriveRotor/Arm0/Tool": "Tool", "CeilingDriveRotor/Arm1/Tool": "Tool", "CeilingDriveRotor/Arm2/Tool": "Tool",
    "LeftRotatingCyanMaintenanceOptics": "Optics", "Scanner": "Scanner",
    "System/Housing": "System", "Training/Housing": "Training", "Training/Mast": "Mast", "Training/Tracker": "Tracker",
    "Archive/Housing": "Archive", "Kiosk/Housing": "Kiosk",
}
const ADD: Array = ["Walls", "Ceiling", "Rail", "Platform", "ArchesOdd", "ArchesEven"]
const DROP: Array = ["Wall", "Surround", "Drain", "Guide", "Socket", "Vent", "Truss", "Optic"]


func _initialize() -> void:
    # Without this the atlas drops its compressed source and saves empty.
    PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
    var room := (load(FROM) as PackedScene).instantiate() as Node3D
    var made: Dictionary = {}
    var total: int = 0
    var fixed := room.get_node("Fixed") as Node3D
    var plain := (fixed.get_node("Pad") as MeshInstance3D).material_override as ShaderMaterial
    var shell := ShaderMaterial.new()
    var code := Shader.new()
    code.code = FileAccess.get_file_as_string("res://tools/nexus_room/room_floor.gdshader")
    shell.shader = code
    shell.set_shader_parameter("albedo_image", plain.get_shader_parameter("albedo_image"))
    shell.set_shader_parameter("brightness", 1.0)
    for path: String in REPLACE:
        var node := room.get_node(path) as MeshInstance3D
        node.mesh = _cast(REPLACE[path], made)
    var pattern := fixed.get_node("Truss") as MeshInstance3D
    for kind: String in ADD:
        var node := pattern.duplicate() as MeshInstance3D
        node.name = kind
        node.mesh = _cast(kind, made)
        node.material_override = plain
        fixed.add_child(node)
        node.owner = room
    for kind: String in DROP:
        var old := fixed.get_node(kind)
        fixed.remove_child(old)
        old.free()
    _repaint_atlas(room, plain.get_shader_parameter("albedo_image"))
    for path in ["Bulkhead", "Floor"]:
        (fixed.get_node(path) as MeshInstance3D).material_override = shell
    # The sensor rides the raised mast.
    (room.get_node("Training/Tracker") as Node3D).position = Vector3(0.80, 2.84, -0.26)
    room.name = "NexusR7"
    for node in room.find_children("*", "MeshInstance3D", true, false):
        total += (node as MeshInstance3D).mesh.surface_get_array_index_len(0) / 3
    var packed := PackedScene.new()
    var error := packed.pack(room)
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO.get_base_dir()))
    if error == OK:
        error = ResourceSaver.save(packed, TO, ResourceSaver.FLAG_COMPRESS)
    print("BAKE ", error_string(error), " meshes=", room.find_children("*", "MeshInstance3D", true, false).size(), " triangles=", total)
    for kind in made:
        print("  ", kind, " ", (made[kind] as Mesh).surface_get_array_index_len(0) / 3, " ", (made[kind] as Mesh).get_aabb())
    room.free()
    quit(0 if error == OK else 1)


func _cast(kind: String, made: Dictionary) -> ArrayMesh:
    if not made.has(kind):
        var b := Sculpt.new()
        if not Castings.build(b, kind):
            push_error("Unknown casting " + kind)
        made[kind] = b.finish()
    return made[kind]


# Same atlas, two edits: the pale cyan and cream housings of the reused key
# panels turn to steel, and pictures no longer used are blanked.
func _repaint_atlas(room: Node3D, atlas: PortableCompressedTexture2D) -> void:
    var image: Image = atlas.get_image()
    image.decompress()
    var mips: bool = image.has_mipmaps()
    image.clear_mipmaps()
    var keep := Image.create(2048, 2048, false, Image.FORMAT_L8)
    # Displays, signs, door art, dial and the white swatch.
    keep.fill_rect(Rect2i(0, 512, 1024, 512), Color.WHITE)
    keep.fill_rect(Rect2i(1024, 0, 1024, 832), Color.WHITE)
    var steel := Image.create(2048, 2048, false, Image.FORMAT_L8)
    for node in room.find_children("*", "MeshInstance3D", true, false):
        var draw := node as MeshInstance3D
        var arrays: Array = draw.mesh.surface_get_arrays(0)
        var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
        var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
        var panel: bool = str(room.get_path_to(draw)) in ["System/Keys", "Training/Stick"]
        for i in range(0, index.size(), 3):
            var area := Rect2(uv[index[i]] * 2048.0, Vector2.ZERO).expand(uv[index[i + 1]] * 2048.0).expand(uv[index[i + 2]] * 2048.0)
            keep.fill_rect(Rect2i(area.grow(16)), Color.WHITE)
            if panel:
                steel.fill_rect(Rect2i(area.grow(4)), Color.WHITE)
    var wiped: int = 0
    var turned: int = 0
    for y in range(2048):
        for x in range(2048):
            if keep.get_pixel(x, y).r < 0.5:
                image.set_pixel(x, y, Color(0.5, 0.5, 0.5))
                wiped += 1
            elif y >= 1024 and steel.get_pixel(x, y).r > 0.5:
                var c: Color = image.get_pixel(x, y)
                var light: float = c.get_luminance()
                var amount: float = smoothstep(0.62, 0.46, c.s) * smoothstep(0.30, 0.46, c.v)
                if amount > 0.0:
                    var to := Color(light * 0.67, light * 0.735, light * 0.785)
                    image.set_pixel(x, y, c.lerp(to, amount))
                    turned += 1
    if mips:
        image.generate_mipmaps()
    # Written into the same resource so every material keeps its reference.
    atlas.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
    print("ATLAS blank=", wiped, " steel=", turned, " mips=", mips)
