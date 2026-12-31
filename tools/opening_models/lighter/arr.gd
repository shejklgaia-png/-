extends "res://tools/opening_models/lighter/stage.gd"
## 形を生のまま書き出す: crate / eater
func put(f: FileAccess, s: Array, name: String) -> void:
    var n: int = s[0].size(); var per: int = s[Mesh.ARRAY_BONES].size() / n if s[Mesh.ARRAY_BONES] else 0
    f.store_line(JSON.stringify([name, n, s[12].size(), per, s[4] != null, s[5] != null, s[3] != null]))
    f.store_buffer(s[0].to_byte_array()); f.store_buffer(s[1].to_byte_array()); f.store_buffer(s[12].to_byte_array())
    if s[4]: f.store_buffer(s[4].to_byte_array())
    if s[5]: f.store_buffer(s[5].to_byte_array())
    if s[3]: f.store_buffer(s[3].to_byte_array())
    if per: f.store_buffer(s[Mesh.ARRAY_BONES].to_byte_array()); f.store_buffer(s[Mesh.ARRAY_WEIGHTS].to_byte_array())
func go(a: PackedStringArray) -> void:
    Cat.high_models_only = true
    var host := Node3D.new(); get_tree().root.add_child(host)
    await get_tree().process_frame
    film = load("res://opening/cinema/director.gd").new(); host.add_child(film)
    film.setup({"muted": true, "screening_only": true})
    var m: ArrayMesh = film.art.r2_shell.source_states[0]
    var f := FileAccess.open(OS.get_environment("LIGHT") + "/m/crate.raw", FileAccess.WRITE)
    for i in m.get_surface_count(): put(f, m.surface_get_arrays(i), "crate%d" % i)
    f.close(); f = FileAccess.open(OS.get_environment("LIGHT") + "/m/eater.raw", FileAccess.WRITE)
    var r = load(OS.get_environment("LIGHT") + "/keep/ScrapEater_parts.scn").instantiate()
    for p in r.find_children("*", "MeshInstance3D", true, false):
        if p.mesh.get_surface_count() == 1: 
            if (p.mesh.surface_get_material(0) as Material).resource_name != "Paint": continue
            var q := str(r.get_path_to(p)); var g := "ArmL" if q.contains("SE_Yaw_L") else ("ArmR" if q.contains("SE_Yaw_R") else ("Crane" if q.contains("SE_Conv") or q.contains("SE_PropA") or not q.contains("SE_Root") else "Core"))
            put(f, p.mesh.surface_get_arrays(0), g + "/" + str(p.name))
    f.close(); print("# ok"); get_tree().quit()
