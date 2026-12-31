extends SceneTree
## 本物の戦闘画面を撮る。film.py から呼ぶ。描くのは保存するコマだけ(tools/capture_common/shot_clock.gd)。
## job: {scene, view, tuning, level, out, size:[w,h], runs:[{move, dist, bear, z, times:[秒] | every, to, player:"stand"|"left"|..|pilot名, seed, tag}]}
## move: 技の番号 / "entry" 登場から / "fight" 仮想プレイヤーに任せる / "fall" 撃破
const Clock := preload("res://tools/capture_common/shot_clock.gd")
const Pilot := preload("res://tools/quadtwin/bots/pilot.gd")
var job: Dictionary
var w: Node
var clock: RefCounted
var n := 0

func _initialize() -> void:
    job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
    _run.call_deferred()

func _load(r: Dictionary) -> void:
    seed(int(r.get("seed", 1)))
    if job.get("tuning", "") != "" and ResourceLoader.exists(job.tuning): load(job.tuning).set("force", job.get("level", "normal"))
    change_scene_to_file(job.scene); w = null
    for i in 1200:
        await process_frame
        if current_scene != null and current_scene.is_node_ready():
            w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
            if w != null and w.get("_live") == true: break
    w._moves.seed_with(int(r.get("seed", 1)) * 7 + 1)
    for x: String in job.get("put", {}): load(job.tuning).set(x, job.put[x])
    if job.get("clean", true): w.set("show_dev", false)
    if job.get("shade", false):            # 影絵。ボスの形だけを、白い背景で撮る(film.py の shoot が黒く塗る)
        w.battle_stage.visible = false; w.player.visible = false
        for v: Node in root.find_children("*", "CanvasLayer", true, false): v.visible = false
        for v: Node in root.find_children("*", "WorldEnvironment", true, false): v.environment.background_mode = Environment.BG_COLOR; v.environment.background_color = Color.WHITE; v.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR; v.environment.adjustment_enabled = false

## 横からの絵(job.side)。機体と自機の真ん中を、機体の左から見る。技の間は向きを変えない
var _eye := Transform3D.IDENTITY
var _mid := Vector3.INF
var _spare: Camera3D
var _far := 1.0
func _shot(path: String) -> void:
    var side: bool = job.get("side", false)
    if side: _from_side()
    clock.draw(); await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_jpg(path, 0.92)
    clock.rest()
    if side: w.camera.make_current()

func _from_side() -> void:
    if not is_instance_valid(_spare):
        _spare = w.camera.duplicate(0); _spare.top_level = true; w.camera.get_parent().add_child(_spare); _spare.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
        _spare.fov = float(job.get("fov", 34.0)); _spare.keep_aspect = Camera3D.KEEP_HEIGHT; _spare.h_offset = 0.0; _spare.v_offset = 0.0
    var a: Vector3 = w.target.global_position * Vector3(1, 0, 1); var b: Vector3 = w.player.global_position * Vector3(1, 0, 1); var goal := a.lerp(b, 0.42)
    if not _mid.is_finite():
        var way := (b - a).normalized(); _mid = goal; _eye.origin = Vector3.UP.cross(way) * float(job.get("away", 21.0)) + way * 3.0 + Vector3.UP * 5.0
    _mid = _mid.lerp(goal, 0.15)
    _far = lerpf(_far, clampf(a.distance_to(b) / 11.0, 1.0, 1.6), 0.08)
    _spare.global_transform = Transform3D(Basis.IDENTITY, _mid + _eye.origin * _far).looking_at(_mid + Vector3.UP * 2.3)
    _spare.make_current()

func _run() -> void:
    clock = Clock.new(60.0)
    for r: Dictionary in job.runs:
        await _load(r)
        _mid = Vector3.INF; _far = 1.0
        if job.get("side", false):
            for v: Node in root.find_children("*", "CanvasLayer", true, false): v.visible = false
        var m: Object = w._moves; var kind: String = str(r.move); var pilot: RefCounted = null; var t := 0.0; var k := 0
        clock.pause()
        if kind != "entry" and kind != "fight":
            for i in 420:
                await process_frame
                if m.phase == "idle": break
            var z: float = float(r.get("z", -8.0)); w.target.position = Vector3(0, w.target.position.y, z); w.target.rotation.y = 0
            m._root.global_position.y = w.target.position.y
            for q in m._foot: m._plant(q)
            var bear := deg_to_rad(float(r.get("bear", 0.0))); w.player.global_position = Vector3(sin(bear), 0, cos(bear)) * float(r.get("dist", 3.0)) + Vector3(0, 0, z)
            for side in ["l", "r"]:
                if side in str(r.get("lost", "")):
                    w.locked_target_part_id = "track_" + side; w._apply_target_part_damage("melee", 1, 999.0, 0.0, 0.0)
            if str(r.get("lost", "")) != "":
                for i in 420:
                    await process_frame
                    if m.phase == "idle": break
                w.player.global_position = w.target.global_position * Vector3(1, 0, 1) + (w.target.global_basis.z * cos(bear) + w.target.global_basis.x * sin(bear)) * float(r.get("dist", 3.0))
            m._wait = 99.0; m.automatic = false
            if bear != 0.0: m.phase = "stopped"          # 向き直らせずに待つ
            for i in 50: await process_frame          # カメラが落ち着くまで
            if m.phase == "stopped": m.phase = "idle"
            if r.has("wheel"): m.mode = "wheel"; m._fold.u = 1.0; m._val.high = 2.322; m._gait = false
            if kind == "fall": w.target_hp = 1; w.locked_target_part_id = ""; w._apply_target_part_damage("melee", 50, 0.0, 0.0, 0.0)
            elif kind == "hurt": w.stagger_value = 0.0; m.interrupt(true, true)
            elif kind == "idle": pass
            else:
                m.furious = bool(r.get("furious", false)); m._begin(int(r.move), str(r.get("side", "")))
        if kind == "fight":
            var view: RefCounted = load(job.view).new(); view.setup(w); pilot = Pilot.new(); pilot.setup(w, view, r.get("who", "expert"), r.get("habit", "free"), int(r.get("seed", 1)))
        var times: Array = r.get("times", [])
        if times.is_empty():
            var s := float(r.get("from", 0.0))
            while s <= float(r.to): times.append(s); s += float(r.every)
        var go := {"left": Vector2(-1, 0), "right": Vector2(1, 0), "back": Vector2(0, 1), "fore": Vector2(0, -1)}
        while k < times.size() and is_instance_valid(w):
            if t >= float(times[k]) - 0.0001:
                await _shot("%s_%s_%05d.jpg" % [job.out, r.get("tag", kind), k] if times.size() > 60 else "%s_%s_%05.2f.jpg" % [job.out, r.get("tag", kind), times[k]])
                k += 1; n += 1
            await process_frame                       # 撮ったコマの後も、必ず1コマ進める(進めないと、動画が遅く写る)
            t += 1.0 / 60.0
            if pilot != null and not w._finished: pilot.tick(1.0 / 60.0)
            if r.has("chain"):                    # 決まってつながる技まで、続けて撮る
                if m._chain > 0: m._chain = int(r.chain); m.automatic = true
                elif m.id == int(r.chain): m.automatic = false
            if pilot != null: pass
            elif go.has(r.get("player", "stand")): w.gesture_active = true; w.gesture_max_travel = 300.0; w.direction_input = go[r.player]; w.pointer_origin = Vector2(200, 900); w.pointer_location = w.pointer_origin + go[r.player] * 90.0
            elif str(r.get("player", "")).begins_with("step") and t >= float(r.get("when", 0.5)) and not r.has("done"): r["done"] = true; w._start_omni_step({"L": Vector2(-1, 0), "R": Vector2(1, 0), "B": Vector2(0, 1), "F": Vector2(0, -1)}[str(r.player).right(1)])
        print("RUN ", kind, " t ", snappedf(t, 0.01), " hp ", w.player_hp if is_instance_valid(w) else -1, " boss ", w.target_hp if is_instance_valid(w) else -1)
        RenderingServer.render_loop_enabled = true
    print("SHOTS ", n); quit()
