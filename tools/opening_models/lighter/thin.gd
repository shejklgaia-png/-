extends "res://tools/opening_models/lighter/stage.gd"
const T := preload("res://opening/cinema/thin.gd")
const E := [.0012, .004, .010, .025]
func wt(s: Array) -> Array:
    if s[Mesh.ARRAY_WEIGHTS] == null: return []
    var o := []; var per: int = s[Mesh.ARRAY_WEIGHTS].size() / s[0].size()
    for i in s[0].size(): o.append(Array(s[Mesh.ARRAY_WEIGHTS].slice(i * per, i * per + per)).map(func(w): return roundi(w * 100.)))
    return [o]
func least(v: PackedVector3Array, b, order: PackedInt32Array, e: float, ex: Array = []) -> PackedInt32Array:
    # 同じ場所(と同じ骨)の点を1つにしてから減らし、元の点の番号で返す
    var seen := {}; var pts := PackedVector3Array(); var rep := PackedInt32Array(); var map := PackedInt32Array(); map.resize(v.size()); var per: int = b.size() / v.size() if b else 0
    for i in v.size():
        var q := Vector3i((v[i] * 20000.).round()); var k = q if per == 0 and ex.is_empty() else [q, b.slice(i * per, i * per + per) if per else null] + ex.map(func(z): return z[i])
        if not seen.has(k): seen[k] = pts.size(); pts.append(v[i]); rep.append(i)
        map[i] = seen[k]
    var tri := PackedInt32Array()
    for i in range(0, order.size(), 3):
        var x := map[order[i]]; var y := map[order[i + 1]]; var z := map[order[i + 2]]
        if x != y and y != z and z != x: tri.append_array([x, y, z])
    if tri.is_empty(): return order
    var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[0] = pts; arr[Mesh.ARRAY_INDEX] = tri
    var st := SurfaceTool.new(); st.create_from_arrays(arr); var box := AABB(pts[0], Vector3.ZERO)
    for p in pts: box = box.expand(p)
    var got := st.generate_lod(e / maxf(box.get_longest_axis_size(), .001), 3)
    if got.size() < 12: got = tri
    for i in got.size(): got[i] = rep[got[i]]
    return got
func go(a: PackedStringArray) -> void:
    Cat.high_models_only = true
    var host := Node3D.new(); get_tree().root.add_child(host)
    await get_tree().process_frame
    film = load("res://opening/cinema/director.gd").new(); host.add_child(film)
    film.setup({"muted": true, "screening_only": true})
    var S = load("res://opening/cinema/score.gd"); var worn := {}
    for k in S.SHOTS.size():
        film.seek_cut(k, .5); await get_tree().process_frame
        for m: MeshInstance3D in film.cast.player.find_children("*", "MeshInstance3D", true, false): if m.is_visible_in_tree() and m.layers: worn[m.mesh] = 1
    var rows := {}; var names := []
    for root in [film.cast.player, film.cast.partner, film.art]:
        for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
            var mesh := m.mesh as ArrayMesh
            if mesh == null or (m.skin and m.name != &"CRATE_Shell") or mesh.get_blend_shape_count() or str(root.get_path_to(m)).contains("ViewEdges") or (root == film.cast.player and not worn.has(mesh)): continue
            var n := 0; var ok := true
            for i in mesh.get_surface_count():
                n += mesh.surface_get_array_index_len(i) / 3
                if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES or mesh.surface_get_array_index_len(i) == 0: ok = false
            if not ok or n < (250 if root == film.cast.player else 700): continue
            var key := T.sign_of(mesh); if rows.has(key): continue
            var row := []; var sum := [0, 0, 0, 0, 0]; var k := mesh.get_aabb().get_longest_axis_size()
            for i in mesh.get_surface_count():
                var s := mesh.surface_get_arrays(i); var o := []
                for e in E: o.append(least(s[0], s[Mesh.ARRAY_BONES], s[Mesh.ARRAY_INDEX], e, wt(s)))
                var lods := {}; var last: int = o[0].size()
                for q in [1, 2, 3]: if o[q].size() < last * .8: lods[E[q] * 2.] = o[q]; last = o[q].size()
                var sh: PackedInt32Array = o[2]
                var map := {}; var pick := PackedInt32Array()
                var pack := func(list: PackedInt32Array) -> PackedInt32Array:
                    var to := PackedInt32Array()
                    for v in list:
                        if not map.has(v): map[v] = pick.size(); pick.append(v)
                        to.append(map[v])
                    return to
                var first: PackedInt32Array = pack.call(o[0])
                for e in lods.keys(): lods[e] = pack.call(lods[e])
                row.append([first, lods, pick])
                for q in 4: sum[q] += o[q].size() / 3
                sum[4] += sh.size() / 3
            rows[key] = row; names.append([n, sum, str(root.get_path_to(m)).right(50)])
    names.sort_custom(func(x, y): return x[0] > y[0])
    for q in names.slice(0, 24): print("# ", q)
    var res := Resource.new(); res.set_meta("rows", rows); print("# ", rows.size(), " save ", ResourceSaver.save(res, "res://opening/cinema/clips/ThinMeshes.res", ResourceSaver.FLAG_COMPRESS)); get_tree().quit()
