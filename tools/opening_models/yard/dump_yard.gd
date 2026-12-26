## Writes the arrays of the old yard for comps.py: godot --headless -s dump_yard.gd -- RAWDIR
extends SceneTree
func _initialize()->void:
    var out:=OS.get_cmdline_user_args()[0]
    for piece in load("res://opening/environment/yard_shell.scn").instantiate().get_children():
        var mesh:=(piece as MeshInstance3D).mesh as ArrayMesh
        for i in mesh.get_surface_count():
            var arrays:=mesh.surface_get_arrays(i)
            for k in arrays.size():
                if arrays[k]==null:continue
                var f:=FileAccess.open(out+"/%s_%d_%d_t%d.bin"%[piece.name,i,k,typeof(arrays[k])],FileAccess.WRITE)
                f.store_buffer(arrays[k].to_byte_array())
    quit()
