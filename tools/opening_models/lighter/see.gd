extends "res://tools/opening_models/lighter/stage.gd"
## どの三角形が画面に出るかを、番号の絵で集める。 引数: film|orbit|fight 0..3 枚数
var T := []; var total := 0; var world: SubViewport; var cam: Camera3D
const HEAD := """shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
%s
varying flat vec3 id;
void vertex() { id = floor(COLOR.rgb * 127. + .5) / 127.; %s }
void fragment() { ALBEDO = (id * 127. + 9.) / 136.; }"""
func add(src: MeshInstance3D, mesh: Mesh, kind: String, name: String, weld = null) -> void:
    var made := ArrayMesh.new(); var firsts := []
    for i in mesh.get_surface_count():
        var s := mesh.surface_get_arrays(i); var o := []; o.resize(Mesh.ARRAY_MAX); var idx: PackedInt32Array = s[12]; var n := idx.size()
        var v := PackedVector3Array(); v.resize(n); var c := PackedColorArray(); c.resize(n); var u := PackedVector2Array(); if weld: u.resize(n)
        var per: int = s[Mesh.ARRAY_BONES].size() / s[0].size() if s[Mesh.ARRAY_BONES] else 0
        var b := PackedInt32Array(); b.resize(n * per); var w := PackedFloat32Array(); w.resize(n * per)
        for q in n:
            var a := idx[q]; v[q] = s[0][a]; var t := total + q / 3 + 1
            c[q] = Color((t & 127) / 127., ((t >> 7) & 127) / 127., (t >> 14) / 127.)
            if weld: u[q] = s[5][a]
            for z in per: b[q * per + z] = s[Mesh.ARRAY_BONES][a * per + z]; w[q * per + z] = s[Mesh.ARRAY_WEIGHTS][a * per + z]
        o[0] = v; o[3] = c
        if weld: o[5] = u
        if per: o[Mesh.ARRAY_BONES] = b; o[Mesh.ARRAY_WEIGHTS] = w
        made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
        firsts.append([total, n / 3]); total += n / 3
    var copy := MeshInstance3D.new(); copy.mesh = made; world.add_child(copy)
    var m := ShaderMaterial.new(); m.shader = Shader.new(); var W = load("res://opening/cinema/eater_weld.gd")
    m.shader.code = HEAD % ([W.TABLE, "vec3 way = NORMAL; to_joint(VERTEX, way, UV2);"] if weld else ["", ""])
    copy.material_override = m; copy.extra_cull_margin = 10.
    if src.skin: copy.skin = src.skin; copy.skeleton = copy.get_path_to(src.get_node(src.skeleton))
    T.append({"src": src, "copy": copy, "kind": kind, "name": name, "at": firsts, "weld": weld, "mat": m})
func sync(only: Array) -> void:
    for t in T:
        t.copy.visible = t.kind in only and t.src.is_visible_in_tree(); t.copy.global_transform = t.src.global_transform
        if t.weld: t.mat.set_shader_parameter("joint", t.src.material_override.get_shader_parameter("joint")); t.copy.custom_aabb = t.src.custom_aabb
func go(a: PackedStringArray) -> void:
    Cat.high_models_only = true
    var host := Node3D.new(); get_tree().root.add_child(host)
    await get_tree().process_frame
    film = load("res://opening/cinema/director.gd").new(); host.add_child(film)
    film.setup({"muted": true, "screening_only": true})
    world = SubViewport.new(); world.own_world_3d = true; world.size = Vector2i(864, 1536); world.render_target_update_mode = SubViewport.UPDATE_ALWAYS; get_tree().root.add_child(world)
    var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color.BLACK; world.add_child(e)
    cam = Camera3D.new(); world.add_child(cam); cam.current = true
    var film_on: bool = a[0] in ["film", "sun"]
    if a[0] != "orbit" :
        for place in ["Extractors", "Heaps"]:
            for m: MeshInstance3D in film.stage.get_node(place).find_children("*", "MeshInstance3D", true, false):
                if m.mesh and m.mesh.get_faces().size() > 3000: add(m, m.mesh, "yard", place + "/" + str(film.stage.get_node(place).get_path_to(m)))
    if a[0] != "fight":
        for g in film.cast.scrap_eater._weld._groups: add(g.node, g.node.mesh, "eater", str(g.node.name), g)
        var sh = film.cast.partner.find_child("CRATE_Shell", true, false); add(sh, film.art.r2_shell.source_states[0], "crate", "crate")
    if film_on:
        var lib: MeshLibrary = load("res://opening/cinema/clips/HighProps.res"); var known := {}
        for id in lib.get_item_list(): if lib.get_item_mesh(id): known[lib.get_item_mesh(id)] = str(id)
        for m: MeshInstance3D in film.art.find_children("*", "MeshInstance3D", true, false):
            if known.has(m.mesh) and m.skin == null and m.mesh.get_faces().size() > 2400 and not film.art.refuge.is_ancestor_of(m) and not film.cast.rescue.door.is_ancestor_of(m) and not film.art.shelter.root.is_ancestor_of(m): add(m, m.mesh, "prop", str(known[m.mesh]))
    print("# targets ", T.size(), " tri ", total, " ", T.map(func(t): return [t.name, t.at[0][1]]) if a[1] == "0" else "")
    if a[1] == "0":
        var j := FileAccess.open(OS.get_environment("LIGHT") + "/m/see_%s.json" % a[0], FileAccess.WRITE); j.store_string(JSON.stringify(T.map(func(t): return [t.kind, t.name, t.at])))
    get_tree().root.disable_3d = true
    var seen := PackedByteArray(); var count := int(a[2]); var rng := RandomNumberGenerator.new(); rng.seed = 7 + int(a[1])
    var S = load("res://opening/cinema/score.gd"); var f := FileAccess.open("/dev/shm/see_%s_%s.raw" % [a[0], a[1]], FileAccess.WRITE); var t0 := Time.get_ticks_msec()
    var n: int = S.SHOTS.size()
    for i in count:
        var k := (i * 4 + int(a[1]))
        if film_on:
            var beats: GDScript = load("res://opening/cinema/story_beats.gd"); film.seek_to(beats.screen_source((k * 5 + int(a[3])) / 24.)); film.camera.force_update_transform()
            var c: Camera3D = film.camera; sync(["yard", "eater", "crate", "prop"]); cam.global_transform = c.global_transform; cam.fov = c.fov; cam.near = c.near; cam.keep_aspect = c.keep_aspect
            if a[0] == "sun":
                sync(["yard", "prop"]); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = [14., 30., 60.][i % 3]; cam.near = .05; cam.far = 160.
                cam.global_basis = film.art.key.global_basis.orthonormalized(); cam.global_position = c.global_position - c.global_basis.z * [4., 9., 14.][i % 3] + cam.global_basis.z * 70.
        elif a[0] == "orbit":
            
            if i % 5 == 0:
                var names := ["06A2", "07B", "07C", "08C", "08D", "09A", "10A", "10B", "10D", "11A", "11B", "12A"]; var x := rng.randi() % names.size()
                for q in n: if S.SHOTS[q][2] == names[x]: film.seek_cut(q, rng.randf_range(.02, .98))
            var who: String = "crate" if i % 5 == 4 else "eater"; sync([who]); var at := Vector3.ZERO; var src: Node3D
            for t in T: if t.kind == who: src = t.src; t.copy.visible = true; break
            for t in T: if t.kind == who: t.copy.visible = true
            at = src.global_position + (Vector3.UP * rng.randf_range(.5, 3.2) if who == "eater" else Vector3.UP * .5)
            var yaw := rng.randf() * TAU; var r := rng.randf_range(4.5, 11.) if who == "eater" else rng.randf_range(1., 3.)
            var y := rng.randf_range(.15, 5.) if who == "eater" else rng.randf_range(.1, 2.2)
            cam.global_position = src.global_position + Vector3(sin(yaw) * r, y, cos(yaw) * r); cam.look_at(at + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * (1. if who == "eater" else .2)); cam.fov = 55.; cam.near = .05
        else:
            sync(["yard"]); var yaw := rng.randf() * TAU; var r := rng.randf_range(0., 17.)
            cam.global_position = Vector3(sin(yaw) * r, rng.randf_range(.5, 5.), -5. + cos(yaw) * r); var look := rng.randf() * TAU
            cam.look_at(cam.global_position + Vector3(sin(look), rng.randf_range(-.45, .35), cos(look))); cam.fov = 60.; cam.near = .05
        await RenderingServer.frame_post_draw
        var im := world.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); f.store_buffer(im.get_data())
        if i == 6 and a[1] == "0": im.save_png(OS.get_environment("LIGHT") + "/m/see_%s.png" % a[0])
    print("# done ", count, " ", Time.get_ticks_msec() - t0); get_tree().quit()
