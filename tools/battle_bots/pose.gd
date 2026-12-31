extends SceneTree
## 要の姿勢を、本物の戦闘画面(実戦のカメラ)で1枚ずつ撮る。機体を消した絵も撮り、差から影絵を作る。pose.py から呼ぶ。
## job: {out, size, lost, dist, shots:[{clip, t, tag, dist?, yaw?, side?}]}
const Clock := preload("res://tools/capture_common/shot_clock.gd")
var job: Dictionary

func _initialize() -> void:
    job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
    _run.call_deferred()

func _run() -> void:
    var clock: RefCounted = Clock.new(60.0); seed(1)
    if OS.get_environment("KITE_HI") != "": load("res://kite_gate/kite_look.gd").set("fine", true)
    change_scene_to_file("res://kite_gate/kite_battle.tscn")
    var w: Node = null
    for i in 1200:
        await process_frame
        if current_scene != null and current_scene.is_node_ready():
            w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
            if w != null and w.get("_live") == true: break
    var m: Object = w._moves; clock.pause()
    var button: Node = w.find_child("KiteDebugToggle", true, false)
    if button != null: button.visible = false
    for i in 420:
        await process_frame
        if m.phase == "idle": break
    w.target.position = Vector3(0, w.target.position.y, -8.0); w.target.rotation.y = 0
    w.player.global_position = Vector3(0, 0, -8.0 + float(job.dist))
    for side in ["l", "r"]:
        if side in str(job.get("lost", "")):
            w.locked_target_part_id = "wing_" + side; w._apply_target_part_damage("melee", 1, 999.0, 0.0, 0.0)
    for i in 420:
        await process_frame
        if m.phase == "idle" and i > 5: break
    m._wait = 99.0; m.automatic = false; w.touch_ui.visible = false
    for s: Dictionary in job.shots:
        m._begin(12); m._stall = 9999.0; m._show(s.clip, float(s.t)); m.link = 1.0
        var at := Vector3(w.player.global_position.x + float(s.get("side", 0.0)), w.target.position.y, w.player.global_position.z - float(s.get("dist", job.dist)))
        w.target.position = at; w.target.rotation.y = deg_to_rad(float(s.get("yaw", 0.0)))
        for i in 70:
            # slide: 踏み込みで横へ外れてから当てる技は、カメラが追い付く前の画面で撮る(最後の slide コマだけ横にいる)
            var ahead := Vector3(w.player.global_position.x, at.y, at.z)
            m.clip_time = float(s.t); m.dirty = true; m.link = 1.0; w.target.position = ahead if s.has("slide") and i < 70 - int(s.slide) else at; w.target.rotation.y = deg_to_rad(float(s.get("yaw", 0.0)))
            await process_frame
        for ghost in 2:
            m._actor.model.visible = ghost == 0
            clock.draw(); await process_frame; clock.draw(); await RenderingServer.frame_post_draw
            root.get_texture().get_image().save_png("%s/%s_%d.png" % [job.out, s.tag, ghost]); clock.rest()
        m._actor.model.visible = true
        if s.has("top"):
            await _top_view(w, clock, s)
    print("POSES ", job.shots.size()); quit()


## 真上から見た1枚。胸の向き、腕、相手の位置の関係を見る
func _top_view(w: Node, clock: RefCounted, s: Dictionary) -> void:
    var was: Camera3D = w.get_viewport().get_camera_3d()
    var eye := Camera3D.new(); eye.projection = Camera3D.PROJECTION_ORTHOGONAL; eye.size = float(s.top); eye.near = 0.1; eye.far = 40.0
    w.add_child(eye)
    var mid: Vector3 = (w.player.global_position + w.target.global_position) * 0.5
    eye.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), Vector3(mid.x, 9.0, mid.z)); eye.current = true
    clock.draw(); await process_frame; clock.draw(); await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("%s/%s_top.png" % [job.out, s.tag]); clock.rest()
    if s.has("from"):   # 横からの1枚。from は二人の真ん中から見た目の位置
        var spot := mid + Vector3(0.0, 1.35, 0.0)
        eye.size = float(s.get("wide", 6.0)); eye.global_position = spot + Vector3(s["from"][0], s["from"][1], s["from"][2]); eye.look_at(spot)
        clock.draw(); await process_frame; clock.draw(); await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("%s/%s_side.png" % [job.out, s.tag]); clock.rest()
    was.current = true; eye.queue_free()
