extends Node
## ScrapEater.scn (部品ごと) → まとめた形。入力: work/keep/ScrapEater_parts.scn
const K := 0.86
const E := [.0015, .005, .012, .03, .08]
const VIS := [.006, .016, .04, .1, .3]   # simp.py の誤差の2倍
var note := {}
func group(m: Node, root: Node) -> String:
    var p := str(root.get_path_to(m))
    if p.contains("SE_Yaw_L"): return "ArmL"
    if p.contains("SE_Yaw_R"): return "ArmR"
    if p.contains("SE_Conv") or p.contains("SE_PropA") or not p.contains("SE_Root"): return "Crane"
    return "Core"
static func two(a: int, b: int) -> PackedByteArray:
    var o := PackedByteArray(); o.resize(4); o.encode_half(0, a); o.encode_half(2, b); return o
static func pointwise(points: PackedVector3Array, order: PackedInt32Array) -> Array:
    var seen := {}; var out := PackedVector3Array(); var map := PackedInt32Array(); map.resize(points.size())
    for i in points.size():
        var k := Vector3i((points[i] * 20000.).round())
        if not seen.has(k): seen[k] = out.size(); out.append(points[i])
        map[i] = seen[k]
    var tri := PackedInt32Array()
    for i in range(0, order.size(), 3):
        var a := map[order[i]]; var b := map[order[i + 1]]; var c := map[order[i + 2]]
        if a != b and b != c and c != a: tri.append_array([a, b, c])
    return [out, tri]
static func thin(points: PackedVector3Array, order: PackedInt32Array, error: float) -> PackedInt32Array:
    var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[0] = points; arr[Mesh.ARRAY_INDEX] = order
    var st := SurfaceTool.new(); st.create_from_arrays(arr)
    var box := AABB(points[0], Vector3.ZERO)
    for p in points: box = box.expand(p)
    var got := st.generate_lod(error / maxf(box.get_longest_axis_size(), .001), 3)
    return got if got.size() >= 12 else order
func plain(points: PackedVector3Array, tags: PackedVector2Array, order: PackedInt32Array, lods := {}) -> ArrayMesh:
    var used := {}
    var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[0] = points; arr[Mesh.ARRAY_TEX_UV2] = tags; arr[Mesh.ARRAY_INDEX] = order
    var m := ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
    return m
func _ready() -> void:
    var root: Node3D = load(OS.get_environment("LIGHT") + "/keep/ScrapEater_parts.scn").instantiate()
    var G := {}; var lod := FileAccess.open(OS.get_environment("LIGHT") + "/m/eater.lod", FileAccess.READ)
    for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
        if m.mesh.get_surface_count() != 1 or (m.mesh.surface_get_material(0) as Material).resource_name != "Paint": continue
        var g := group(m, root)
        if not G.has(g): G[g] = {"parts": [], "links": [], "v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "c": PackedColorArray(), "tag": PackedVector2Array(), "i": PackedInt32Array(), "lod": {}, "iv": PackedVector3Array(), "itag": PackedVector2Array(), "ii": {}, "sv": PackedVector3Array(), "stag": PackedVector2Array(), "si": PackedInt32Array()}
        var d: Dictionary = G[g]
        var link := root.get_path_to(m.get_parent()); if not link in d.links: d.links.append(link)
        var part: int = d.parts.size(); var at: int = d.links.find(link); d.parts.append(root.get_path_to(m))
        var a := m.mesh.surface_get_arrays(0); var first: int = d.v.size()
        d.v.append_array(a[0]); d.n.append_array(a[1]); d.c.append_array(a[3]); d.t.append_array(a[2])
        for q in a[0].size(): d.tag.append(Vector2(part, at))
        var row: Array = JSON.parse_string(lod.get_line()); assert(row[0] == g + "/" + str(m.name))
        var made := []
        for n in row[3]: made.append(lod.get_buffer(int(n) * 4).to_int32_array())
        for q: int in made[0]: d.i.append(first + q)
        for z in VIS.size():
            if not d.lod.has(VIS[z]): d.lod[VIS[z]] = PackedInt32Array()
            for q in made[z + 1]: d.lod[VIS[z]].append(first + q)
        var whole := pointwise(a[0], a[12])
        var w := pointwise(a[0], made[0]); var i0: int = d.iv.size(); d.iv.append_array(w[0])
        for q in w[0].size(): d.itag.append(Vector2(part, at))
        for e in E:
            var o := thin(w[0], w[1], e)
            if not d.ii.has(e): d.ii[e] = PackedInt32Array()
            for q in o: d.ii[e].append(i0 + q)
        if m.mesh.get_aabb().get_longest_axis_size() >= 1.8:
            var o := thin(whole[0], whole[1], .03); var s := pointwise(whole[0], o); var s0: int = d.sv.size()
            var keep := {}
            for q: int in s[1]:
                if not keep.has(q): keep[q] = d.sv.size(); d.sv.append(s[0][q]); d.stag.append(Vector2(part, at))
                d.si.append(keep[q])
        # 部品は、箱と名前だけを残す
        var box := m.mesh.get_aabb(); var stub := ArrayMesh.new(); var sa := []; sa.resize(Mesh.ARRAY_MAX)
        sa[0] = PackedVector3Array([box.position, box.end, box.position]); sa[1] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP]); sa[3] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
        stub.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sa); stub.surface_set_material(0, m.mesh.surface_get_material(0))
        m.mesh = stub; m.layers = 0; m.cast_shadow = 0; m.set_meta(&"sera_welded", true)
    for g in G:
        var d: Dictionary = G[g]; var arr := []; arr.resize(Mesh.ARRAY_MAX)
        arr[0] = d.v; arr[1] = d.n; arr[3] = d.c; arr[Mesh.ARRAY_TEX_UV2] = d.tag; arr[Mesh.ARRAY_INDEX] = d.i
        var lods := {}; var last: int = d.i.size()
        for e in VIS: if d.lod[e].size() < last * .8: lods[e] = d.lod[e]; last = d.lod[e].size()
        var m := ArrayMesh.new()
        m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
        var il := {}; for e in E.slice(1): il[e * 2.] = d.ii[e]
        var ids := plain(d.iv, d.itag, d.ii[E[0]], il)
        print("# ", g, " parts ", d.parts.size(), " links ", d.links.size(), " tri ", d.i.size() / 3, " lod ", lods.keys().map(func(k): return [k, lods[k].size() / 3]), " id ", E.map(func(e): return d.ii[e].size() / 3), " shade ", d.si.size() / 3)
        var node := MeshInstance3D.new(); node.name = "SE_Weld" + g; node.mesh = m; node.cast_shadow = 0; root.add_child(node)
        node.set_meta("parts", d.parts); node.set_meta("links", d.links); node.set_meta("ids", ids)
        if d.si.size(): node.set_meta("shade", plain(d.sv, d.stag, d.si))
    for n in root.find_children("*", "", true, false): n.owner = root
    var pack := PackedScene.new(); pack.pack(root)
    print("# save ", ResourceSaver.save(pack, "res://opening/cinema/clips/ScrapEater.scn", ResourceSaver.FLAG_COMPRESS)); get_tree().quit()
