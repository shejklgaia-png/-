## Packs a high-model yard: road_yard_hi.py / heaps_hi.py arrays, the plain scene's contact shade and the standing water.
## godot --headless -s pack_high.gd -- RAWDIR OUT.scn PREFIX PLAIN.scn
extends SceneTree
func bytes(p:String)->PackedByteArray:return FileAccess.get_file_as_bytes(p)
func _initialize()->void:
    var a:=OS.get_cmdline_user_args()
    var list:Array=JSON.parse_string(FileAccess.get_file_as_string(a[0]+"/index.json"))
    var top:=Node3D.new()
    top.name="Yard"
    var plain:Node=(load(a[3]) as PackedScene).instantiate()
    var shade:Image=(plain.get_meta("yard_ground_occlusion") as Texture2D).get_image()
    top.set_meta("yard_ground_occlusion",ImageTexture.create_from_image(shade))
    var water:=Image.load_from_file(a[0]+"/water.png")
    water.convert(Image.FORMAT_L8)
    water.generate_mipmaps()
    top.set_meta("yard_water",ImageTexture.create_from_image(water))
    for row:Dictionary in list:
        var base:String=a[0]+"/"+row.name
        var ar:=[]
        ar.resize(Mesh.ARRAY_MAX)
        ar[Mesh.ARRAY_VERTEX]=bytes(base+"_v.bin").to_vector3_array()
        ar[Mesh.ARRAY_NORMAL]=bytes(base+"_n.bin").to_vector3_array()
        ar[Mesh.ARRAY_COLOR]=bytes(base+"_c.bin").to_color_array()
        ar[Mesh.ARRAY_TEX_UV]=bytes(base+"_u.bin").to_vector2_array()
        ar[Mesh.ARRAY_TEX_UV2]=bytes(base+"_w.bin").to_vector2_array()
        ar[Mesh.ARRAY_INDEX]=bytes(base+"_i.bin").to_int32_array()
        var mesh:=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
        var n:=MeshInstance3D.new()
        n.name=row.name
        n.mesh=mesh
        n.set_meta("sera_wear_id",a[2]+"_"+row.name)
        n.set_meta("sera_wear_material",0)
        n.set_meta("sera_wear_age",3 if row.name=="Apron" else 4)
        top.add_child(n)
        n.owner=top
        print("PACK ",row.name," ",mesh.get_aabb())
    var s:=PackedScene.new()
    s.pack(top)
    print("SAVE ",ResourceSaver.save(s,a[1],ResourceSaver.FLAG_COMPRESS))
    quit()
