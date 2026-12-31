extends Node
## 引数: 出力先 high(0/1) 幅 高さ t1,t2,...  (tは話の秒。c番号:割合 も可) / 動画は film.gd
const Cat = preload("res://scripts/sera_prototype_catalog.gd")
var film: Node
func _ready() -> void: go.call_deferred(OS.get_cmdline_user_args())
func go(a: PackedStringArray) -> void:
    Cat.high_models_only = a[1] == "1"
    get_tree().root.size = Vector2i(int(a[2]), int(a[3]))
    var host := Node3D.new(); get_tree().root.add_child(host)
    await get_tree().process_frame
    film = load("res://opening/cinema/director.gd").new(); host.add_child(film)
    var t0 := Time.get_ticks_msec()
    if not film.setup({"muted": true, "screening_only": true}):
        print("始められない: ", film.setup_error); get_tree().quit(1); return
    print("setup ms ", Time.get_ticks_msec() - t0)
    var S = load("res://opening/cinema/score.gd")
    if has_method("prepared"): call("prepared")
    for w in a[4].split(","):
        if w.begins_with("c"):
            var id := w.substr(1).get_slice(":", 0); var i := 0
            for k in S.SHOTS.size():
                if S.SHOTS[k][2] == id: i = k
            film.seek_cut(i, float(w.get_slice(":", 1)))
        elif w.begins_with("s"): film.seek_to(load("res://opening/cinema/story_beats.gd").screen_source(float(w.substr(1))))
        else: film.seek_to(float(w))
        for k in 3: await get_tree().process_frame
        await RenderingServer.frame_post_draw
        var im := get_tree().root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
        for b in ["Hand_R", "Shoulder_R", "Head", "LowerLeg_L", "Foot_R", "Waist"]:
            var at: Vector3 = film.cast.bones[b].global_position
            var c: Camera3D = film.camera; var z: float = im.get_width() / get_viewport().get_visible_rect().size.x; var q := c.unproject_position(at) * z
            print("@", w.replace(":", "_"), " ", b, " ", int(q.x), " ", int(q.y), " ", snappedf(c.global_position.distance_to(at), 0.01), " ", int((c.unproject_position(at + c.global_basis.x * 0.2) * z - q).length()))
        im.save_png("%s/%s_%s.png" % [a[0], w.replace(":", "_"), "hi" if a[1] == "1" else "lo"])
    get_tree().quit()
