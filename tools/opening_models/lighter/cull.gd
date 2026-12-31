extends Node
## 見えない三角形を省いて書き直す。 m/keep.json = {名前: ファイル(1バイト=1三角形)}
static var D := OS.get_environment("LIGHT") + "/m/"
func trim(m: ArrayMesh, keep: Array) -> ArrayMesh:
    var out := ArrayMesh.new()
    for i in m.get_surface_count():
        var s := m.surface_get_arrays(i); var o := []; o.resize(Mesh.ARRAY_MAX); var idx: PackedInt32Array = s[12]; var bits: PackedByteArray = keep[i]
        var n: int = s[0].size(); var map := PackedInt32Array(); map.resize(n); map.fill(-1); var list := PackedInt32Array(); var kept := PackedInt32Array()
        var put := func(v: int) -> void: if map[v] < 0: map[v] = list.size(); list.append(v)
        for ax in 3: # 外形の箱は変えない(汚れの模様の基準)
            var lo := 0; var hi := 0
            for v in n:
                if s[0][v][ax] < s[0][lo][ax]: lo = v
                if s[0][v][ax] > s[0][hi][ax]: hi = v
            if map[lo] < 0: map[lo] = list.size(); list.append(lo)
            if map[hi] < 0: map[hi] = list.size(); list.append(hi)
        for t in bits.size():
            if bits[t] == 0: continue
            for c in 3:
                var v := idx[t * 3 + c]
                if map[v] < 0: map[v] = list.size(); list.append(v)
                kept.append(map[v])
        for k in Mesh.ARRAY_MAX:
            if s[k] == null or k == 12: continue
            var per: int = s[k].size() / n; var a = s[k].duplicate(); a.resize(list.size() * per)
            for q in list.size(): for z in per: a[q * per + z] = s[k][list[q] * per + z]
            o[k] = a
        o[12] = kept
        var f := m.surface_get_format(i); var im := ImporterMesh.new()
        im.add_surface(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, m.surface_get_material(i), m.surface_get_name(i), f & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
        if get_meta("lod", false): im.generate_lods(25., 60., [])
        var lods := {}; for l in im.get_surface_lod_count(0): lods[im.get_surface_lod_size(0, l)] = im.get_surface_lod_indices(0, l)
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], lods, f & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
        out.surface_set_material(i, m.surface_get_material(i)); out.surface_set_name(i, m.surface_get_name(i))
    out.resource_name = m.resource_name
    for k in m.get_meta_list(): out.set_meta(k, m.get_meta(k))
    return out
func bits(name: String, m: Mesh) -> Array:
    var f := FileAccess.get_file_as_bytes(D + "keep/" + name.replace("/", "_").replace("|", "_")); var o := []; var at := 0
    if f.is_empty(): return []
    for i in m.get_surface_count(): var n := (m as ArrayMesh).surface_get_array_index_len(i) / 3; o.append(f.slice(at, at + n)); at += n
    assert(at == f.size()); return o
func _ready() -> void:
    for row in [["Extractors", "yard_road_high"], ["Heaps", "yard_shell_high"]]:
        var root = load(OS.get_environment("LIGHT") + "/keep/%s.scn" % row[1]).instantiate(); var a := 0; var b := 0
        for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
            if m.mesh == null: continue
            var k := bits("yard|" + row[0] + "/" + str(root.get_path_to(m)), m.mesh); a += m.mesh.get_faces().size() / 3
            if k.size(): var old := m.mesh.get_aabb(); m.mesh = trim(m.mesh, k); if not old.is_equal_approx(m.mesh.get_aabb()): print("# box ", m.name, old, m.mesh.get_aabb())
            b += m.mesh.get_faces().size() / 3
        var p := PackedScene.new(); p.pack(root); print("# ", row[1], " ", a, " -> ", b, " ", ResourceSaver.save(p, "res://opening/environment/%s.scn" % row[1], ResourceSaver.FLAG_COMPRESS))
    var lib: MeshLibrary = load(OS.get_environment("LIGHT") + "/keep/HighProps_full.res"); var a := 0; var b := 0; set_meta("lod", true)
    for id in lib.get_item_list():
        var m := lib.get_item_mesh(id) as ArrayMesh; if m == null: continue
        a += m.get_faces().size() / 3; var k := bits("prop|%d" % id, m)
        if k.size(): lib.set_item_mesh(id, trim(m, k))
        b += lib.get_item_mesh(id).get_faces().size() / 3
    print("# props ", a, " -> ", b, " ", ResourceSaver.save(lib, "res://opening/cinema/clips/HighProps.res", ResourceSaver.FLAG_COMPRESS)); get_tree().quit()
