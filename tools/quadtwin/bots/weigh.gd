extends "res://tools/quadtwin/bots/film.gd"
## 決めた場面の重さを測る。1場面につき draw コマ描き、描く回数、三角形、1コマの時間(中央)を出す。weigh.py から呼ぶ。
func _shot(_path: String) -> void:
    var vp := root.get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
    clock.draw(); var ms: Array = []; var calls := 0; var tris := 0
    for i in int(job.get("draw", 6)):
        var a := Time.get_ticks_usec(); await RenderingServer.frame_post_draw; ms.append((Time.get_ticks_usec() - a) / 1000.0)
        calls = maxi(calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
    ms.sort(); clock.rest()
    print("WEIGH ", JSON.stringify({"tag": _path.get_file().get_slice("_", 1), "t": _path.get_file().get_slice("_", 2).trim_suffix(".jpg"), "calls": calls, "tris": tris, "ms": snappedf(ms[ms.size() / 2], 0.1),
        "video_mb": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, 0.1), "ram_mb": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1), "nodes": get_node_count()}))
    if job.get("list", false): _list()
## 何が描かれているかの内訳
func _list() -> void:
    var by := {}
    for v: Node in root.find_children("*", "GeometryInstance3D", true, false):
        var g := v as GeometryInstance3D
        if not g.is_visible_in_tree() or g.layers == 0: continue
        var p: Node = v; var top := ""
        while p != null and p != w: top = str(p.name) + "/" + top; p = p.get_parent()
        var key := "/".join(top.split("/").slice(0, 3)); var s := 0; var t := 0
        if g is MeshInstance3D and g.mesh != null:
            s = g.mesh.get_surface_count()
            for i in s: t += int(g.mesh.surface_get_array_index_len(i) / 3.0) if g.mesh is ArrayMesh else 0
        else: s = 1
        if not by.has(key): by[key] = [0, 0, 0]
        by[key][0] += 1; by[key][1] += s; by[key][2] += t
    var ks := by.keys(); ks.sort_custom(func(a, b): return by[a][1] > by[b][1])
    for k in ks.slice(0, 40): print("LIST ", k, " 節", by[k][0], " 面", by[k][1], " 三角 ", by[k][2])
