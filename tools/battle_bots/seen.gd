extends "res://tools/battle_bots/film.gd"
## ハイ版のために、カイトの部品ごとに「実際に画面で見える大きさ」を測る。輪郭線用の番号の絵を読み、見えている部品だけを数える。
## 出力: 部品ごとに [一番近い時の 1m あたりの画素(幅1440), 一番大きく見えた時の画素数(幅1440), 見えたコマの割合, その場面]
var best := {}; var frames := 0; var inv := PackedInt32Array(); var pts := {}
func _shot(path: String) -> void:
    if inv.is_empty():
        inv.resize(4096)
        for i in 4096: inv[(i * 1733) % 4096] = i
        for p: MeshInstance3D in w._actor.model.find_children("*", "MeshInstance3D", true, false):
            if p.has_meta(&"sera_welded") and not str(p.name).begins_with("View"):
                var v := PackedVector3Array()
                for s in p.mesh.get_surface_count(): v.append_array(p.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
                var few := PackedVector3Array(); var step := maxi(1, v.size() / 40)
                for i in range(0, v.size(), step): few.append(v[i])
                pts[p.name] = few
    clock.draw(); await RenderingServer.frame_post_draw
    var look: Node = w._actor.look
    var outline: Node = root.find_child("SeraIDOutlineControl", true, false)
    var img: Image = outline.id_viewport.get_texture().get_image(); clock.rest(); img.convert(Image.FORMAT_RGB8)
    var base := int(look._paint.get_shader_parameter("mesh_id_base")); var data := img.get_data(); var n: int = look.get_meta(&"sera_id_parts"); var count := PackedInt32Array(); count.resize(n)
    for i in range(0, data.size(), 3):
        var g := data[i + 1]
        if g == 0: continue
        var idx := int(round(data[i] / 255.0 * 63.0)) + 64 * int(round(data[i + 2] / 255.0 * 63.0)); var k := inv[idx & 4095] - base
        if k >= 0 and k < n: count[k] += 1
    var cam: Camera3D = w.camera; var size := Vector2(root.size); var f := 1440.0 * 0.5 / tan(deg_to_rad(cam.fov) * 0.5) if cam.keep_aspect == Camera3D.KEEP_WIDTH else 1440.0 * size.y / size.x * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)
    var share := pow(1440.0 / img.get_width(), 2.0); frames += 1; var back := cam.global_transform.affine_inverse()
    for k in n:
        if count[k] < 3: continue
        var p: Node3D = look._parts[k]; var near := 1e9; var to := back * p.global_transform
        for v in pts[p.name]:
            var q: Vector3 = to * v
            if -q.z > 0.1 and absf(q.x / -q.z) * f < 720.0: near = minf(near, -q.z)
        var row: Array = best.get(p.name, [0.0, 0.0, 0, "", ""]); var ppm := f / near
        if ppm > row[0] and near < 1e8: row[0] = ppm; row[3] = path.get_file().get_slice("_", 1) + "@" + path.get_file().get_slice("_", 2)
        if count[k] * share > row[1]: row[1] = count[k] * share; row[4] = path.get_file().get_slice("_", 1) + "@" + path.get_file().get_slice("_", 2)
        row[2] += 1; best[p.name] = row
func _run() -> void:
    await super._run()
func _finalize() -> void:
    for k in best: print("SEEN ", JSON.stringify([k, snappedf(best[k][0], 0.1), int(best[k][1]), snappedf(best[k][2] / float(frames), 0.01), best[k][3], best[k][4]]))
    print("SEENF ", frames)
