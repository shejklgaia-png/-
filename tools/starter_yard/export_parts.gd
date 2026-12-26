extends SceneTree
## Step 1 of the starter-yard bake. Writes every triangle of the original
## three facilities to a flat file for cull.py. Run in a project that still
## holds the imported origin_3_facilities.glb.
##   PARTS=<folder> godot --headless --script tools/starter_yard/export_parts.gd
const Parts = preload("res://tools/starter_yard/parts.gd")


func _initialize() -> void:
    var folder: String = OS.get_environment("PARTS")
    var root: Node3D = (load(Parts.SOURCE) as PackedScene).instantiate()
    for id: String in Parts.BUILDINGS:
        var out := FileAccess.open("%s/%s.tri" % [folder, id], FileAccess.WRITE)
        var count: int = 0
        for row: Dictionary in Parts.soup(root.find_child(Parts.BUILDINGS[id], true, false)):
            out.store_buffer((row.points as PackedVector3Array).to_byte_array())
            count += (row.points as PackedVector3Array).size() / 3
        print("PARTS ", id, " ", count)
    root.free()
    quit()
