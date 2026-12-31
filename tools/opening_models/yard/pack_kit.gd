## Packs the high-model film kit: the arrays of heaps_hi.py kit, by piece name.
## godot --headless -s pack_kit.gd -- RAWDIR OUT.res
extends SceneTree
func bytes(p:String)->PackedByteArray:return FileAccess.get_file_as_bytes(p)
func _initialize()->void:
    var a:=OS.get_cmdline_user_args()
    var kit:=MeshLibrary.new()
    for part:String in ["yard","pod","shutter"]:
        for row:Dictionary in JSON.parse_string(FileAccess.get_file_as_string("%s/%s/index.json"%[a[0],part])):
            var base:="%s/%s/%s"%[a[0],part,row.name]
            var ar:=[]
            ar.resize(Mesh.ARRAY_MAX)
            ar[Mesh.ARRAY_VERTEX]=bytes(base+"_v.bin").to_vector3_array()
            ar[Mesh.ARRAY_NORMAL]=bytes(base+"_n.bin").to_vector3_array()
            ar[Mesh.ARRAY_COLOR]=bytes(base+"_c.bin").to_color_array()
            ar[Mesh.ARRAY_INDEX]=bytes(base+"_i.bin").to_int32_array()
            var mesh:=ArrayMesh.new()
            mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
            var id:=kit.get_item_list().size()
            kit.create_item(id)
            kit.set_item_name(id,row.name)
            kit.set_item_mesh(id,mesh)
    print("SAVE ",ResourceSaver.save(kit,a[1],ResourceSaver.FLAG_COMPRESS))
    quit()
