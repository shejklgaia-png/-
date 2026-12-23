extends SceneTree
## ゲームの正規描画経路(apply_imported_character_surfaces + ViewEdges)でGLBを描き、PNGへ保存する。
## 使い方は README_ja.md。GLBはインポートを通さず直接読むので、ゲーム側へ登録しない。
const Cel = preload("res://scripts/sera_fullbody_material_preview.gd")
const Edges = preload("res://scripts/sera_view_edges.gd")
func _initialize() -> void: run.call_deferred()
func run() -> void:
    var jobs: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
    for job in jobs:
        RenderingServer.global_shader_parameter_set("sera_cel_strength", float(job.get("cel", 1.0)))
        var vp := SubViewport.new(); vp.size = Vector2i(job.w, job.h); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
        var world := WorldEnvironment.new(); var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("#70899a")
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("bbc9e1"); env.ambient_light_energy = 0.60; world.environment = env; vp.add_child(world)
        var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -24, 0); sun.light_color = Color("e3ecff"); sun.light_energy = 1.7; vp.add_child(sun)
        var actor := Node3D.new(); actor.name = "Kite"; vp.add_child(actor)
        var doc := GLTFDocument.new(); var st := GLTFState.new(); doc.append_from_file(job.glb, st); var model: Node3D = doc.generate_scene(st, 30, false, false); actor.add_child(model)
        var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
        if ap != null and job.has("clip"):
            for n in ap.get_animation_list():
                if String(n).replace("-loop", "") == job.clip: ap.play(n); ap.seek(minf(job.t, ap.current_animation_length - 0.0001), true); ap.pause()
        var styled := 0
        if not job.get("raw", false):
            for m in model.find_children("*", "MeshInstance3D", true, false): styled += Cel.apply_imported_character_surfaces(m)
        if not job.get("noink", false):
            var ink := Edges.new(); ink.name = "ViewEdges"; model.add_child(ink)
        var cam := Camera3D.new(); vp.add_child(cam); var c := Vector3(job.c[0], job.c[1], job.c[2]); var d := Vector3(job.dir[0], job.dir[1], job.dir[2]).normalized()
        if job.has("fov"): cam.fov = job.fov
        else: cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = job.size
        cam.near = 0.08; cam.far = 200.0; var up := Vector3(0, 1, 0)
        if job.has("up"): up = Vector3(job.up[0], job.up[1], job.up[2])
        cam.look_at_from_position(c + d * float(job.get("dist", 12.0)), c, up); cam.current = true
        for i in 6: await process_frame
        await RenderingServer.frame_post_draw
        var img := vp.get_texture().get_image(); img.save_png(job.out); print("saved ", job.out, " styled ", styled)
        vp.queue_free(); await process_frame
    quit()
