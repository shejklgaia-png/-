extends SceneTree
## 本物の戦闘画面を撮る。film.py から呼ぶ。描くのは保存するコマだけ(tools/capture_common/shot_clock.gd)。
## job: {scene, view, tuning, level, out, size:[w,h], runs:[{move, dist, bear, z, times:[秒] | every, to, player:"stand"|"left"|..|pilot名, seed, tag}]}
## move: 技の番号 / "entry" 登場から / "fight" 仮想プレイヤーに任せる / "fall" 撃破
const Clock := preload("res://tools/capture_common/shot_clock.gd")
const Pilot := preload("res://tools/battle_bots/pilot.gd")
var job: Dictionary
var w: Node
var clock: RefCounted
var _was := ""
var n := 0

func _initialize() -> void:
    job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
    _run.call_deferred()

func _load(r: Dictionary) -> void:
    seed(int(r.get("seed", 1)))
    if job.get("tuning", "") != "" and ResourceLoader.exists(job.tuning): load(job.tuning).set("force", job.get("level", "normal"))
    if OS.get_environment("KITE_HI") != "": load("res://kite_gate/kite_look.gd").set("fine", true)      # ハイ版で描く
    change_scene_to_file(job.scene); w = null
    for i in 1200:
        await process_frame
        if current_scene != null and current_scene.is_node_ready():
            w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
            if w != null and w.get("_live") == true: break
    if w._moves.get("_rng") != null: w._moves._rng.seed = int(r.get("seed", 1)) * 7 + 1

func _hit(side: String) -> void:
    w.locked_target_part_id = "lower" if side == "b" else "wing_" + side
    w._apply_target_part_damage("melee", 1, 999.0, 0.0, 0.0)

func _break(m: Object, side: String) -> void:
    _hit(side)
    for i in 700:
        await process_frame
        if m.phase == "idle" and i > 60: break
    m._wait = 99.0

func _shot(path: String) -> void:
    clock.draw(); await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_jpg(path, 0.92)
    clock.rest()

func _run() -> void:
    clock = Clock.new(60.0)
    for r: Dictionary in job.runs:
        await _load(r)
        var m: Object = w._moves; var kind: String = str(r.move); var pilot: RefCounted = null; var t := 0.0; var k := 0
        clock.pause(); var button: Node = w.find_child("KiteDebugToggle", true, false)
        if button != null: button.visible = false          # 遊ぶ人に見えない所は撮らない
        if is_instance_valid(w.get("walk_trial")): w.walk_trial.show_buttons(false)
        if kind != "entry" and kind != "fight":
            for i in 420:
                await process_frame
                if m.phase == "idle": break
            var z: float = float(r.get("z", -8.0)); w.target.position = Vector3(0, w.target.position.y, z); w.target.rotation.y = 0
            var bear := deg_to_rad(float(r.get("bear", 0.0))); w.player.global_position = Vector3(sin(bear), 0, cos(bear)) * float(r.get("dist", 3.0)) + Vector3(0, 0, z)
            if str(r.get("lost", "")) != "":          # 先に壊しておく部位。b 下半身、l r 左右の翼
                for side in ["b", "l", "r"]:
                    if side in str(r.lost):
                        await _break(m, side)
                w.player.global_position = w.target.global_position * Vector3(1, 0, 1) + (w.target.global_basis.z * cos(bear) + w.target.global_basis.x * sin(bear)) * float(r.get("dist", 3.0))
            m._wait = 99.0; m.automatic = false
            for i in 50: await process_frame          # カメラが落ち着くまで
            if kind == "fall": w.target_hp = 1; w.locked_target_part_id = ""; w._apply_target_part_damage("melee", 50, 0.0, 0.0, 0.0)
            elif kind.begins_with("tear"): _hit(kind.right(1))          # tear:b など。壊れる瞬間から撮る
            elif kind.begins_with("wear"): w.locked_target_part_id = "lower"; w._apply_target_part_damage("melee", 1, float(kind.substr(4)), 0.0, 0.0)          # wear200 など。下半身をその分だけ傷める
            elif kind == "idle": pass
            else:
                if r.has("fury"): m.furious = true
                if r.has("shield"): w.shield = float(r.shield); w.shield_recovery_pause = 9.0; m.automatic = true          # 割れかけの盾で受け、その後の追撃まで撮る
                m._begin(int(r.move))
        if kind == "fight":
            var view: RefCounted = load(job.view).new(); view.setup(w); pilot = Pilot.new(); pilot.setup(w, view, r.get("who", "expert"), r.get("habit", "free"), int(r.get("seed", 1)))
        var times: Array = r.get("times", [])
        if times.is_empty():
            var s := float(r.get("from", 0.0))
            while s <= float(r.to): times.append(s); s += float(r.every)
        var go := {"left": Vector2(-1, 0), "right": Vector2(1, 0), "back": Vector2(0, 1), "fore": Vector2(0, -1)}
        var done_at := INF          # 決着してから5秒で撮り終える(その後は基地へ戻り、戦場が消える)
        while k < times.size() and is_instance_valid(w) and t < done_at:
            if kind == "fight" and done_at == INF and w._finished: done_at = t + 5.0
            if t >= float(times[k]) - 0.0001:
                if r.has("solo"): _look(r)          # 横からの絵だけを撮る。2枚撮る時のように時間を止めないので、走る自機もずれない
                await _shot("%s_%s_%05d.jpg" % [job.out, r.get("tag", kind), k] if times.size() > 60 else "%s_%s_%05.2f.jpg" % [job.out, r.get("tag", kind), times[k]])
                if r.has("aside"): await _aside("%s_%s_%05d_side.jpg" % [job.out, r.get("tag", kind), k], r)
                k += 1; n += 1
            await process_frame                       # 撮ったコマでも時間を1コマ進める(進めないと動画が遅くなる)
            t += 1.0 / 60.0
            if r.has("side") and is_instance_valid(w) and m.phase == "away": m._side = float(r.side)          # 錐揉みの来る側を決めて撮る
            if r.has("trace") and is_instance_valid(w):          # 機体の道筋(世界の場所と、機首の向き)を1コマずつ書き出す
                var hull: Node3D = m._actor.joints["Shell"]; var ahead := hull.global_basis.z.normalized(); var over := hull.global_basis.y.normalized()
                print("AT %.3f %s %.3f %s %s %s %s" % [t, m.clip, m.clip_time, str(hull.global_position), str(ahead), str(over), str(w.player.global_position)])
            for h: float in r.get("hit", []):             # 隙に斬り返す所も見せる時の、攻撃を押す秒
                if absf(t - h) < 0.0084 and w.has_method("_start_attack"): w._start_attack()
            for q: Array in r.get("walk", []):            # [[始め, 終わり], ...] その間だけ、ボスの真後ろへ走る
                var legs := Pilot.new(); legs.b = w
                var spot: Vector3 = legs.boss() - legs.flat(w.target.global_basis.z).normalized() * 2.0 - legs.me()
                if t >= float(q[0]) and t < float(q[1]) and spot.length() > 0.3: legs.run(spot)
                elif absf(t - float(q[1])) < 0.0084 or t >= float(q[0]) and t < float(q[1]): legs.still()
            for d: Array in r.get("does", []):             # [[技の始め, 終わり, "guard"|"flee"|"walk"|"step"|"tap", 向き], ...] 技の中の時刻で、受ける、歩いて下がる、避ける、斬る
                if m.phase != "attack" and str(d[2]) != "flee": continue
                var hand := Pilot.new(); hand.b = w; var c: float = m.clip_time if m.phase == "attack" else 99.0
                var inside: bool = c >= float(d[0]) and c < float(d[1])
                var out_: Vector3 = (hand.me() - hand.boss()).normalized()
                match str(d[2]):
                    "guard":
                        if inside and not (m.get("chase") != null and m.chase.live): hand.guard(1.0)
                        elif (w.guard_active or w.guard_break_remaining > 0.0) and c >= float(d[1]): hand._release_guard()
                    "flee":
                        if inside: hand.run(out_)
                        elif c >= float(d[1]) and c < float(d[1]) + 0.05: hand.still()
                    "walk":
                        if inside: hand.run(hand.way_of(str(d[3]), out_))
                        elif c >= float(d[1]) and c < float(d[1]) + 0.05: hand.still()
                    "step":
                        if inside and d.size() == 4: hand.step(hand.way_of(str(d[3]), out_)); d.append(1)
                    "tap":
                        if inside: hand.tap()
            if kind == "fight" and is_instance_valid(w) and w.get("_sockets") != null:          # 通しの動画に字を入れるための、段の変わり目
                var now := "%d%d%d %s %s" % [w._sockets.stage(), int(w._sockets.is_intact("wing_l")), int(w._sockets.is_intact("wing_r")), m.title(), "倒した" if w._finished and w.target_hp <= 0 else ""]
                if now != _was: _was = now; print("STAGE %.2f %s" % [t, now])
            if pilot != null and not w._finished: pilot.tick(1.0 / 60.0)
            elif go.has(r.get("player", "stand")): w.gesture_active = true; w.gesture_max_travel = 300.0; w.direction_input = go[r.player]; w.pointer_origin = Vector2(200, 900); w.pointer_location = w.pointer_origin + go[r.player] * 90.0
            elif r.has("steps"):              # [[秒, "L"|"R"|"B"|"F"], ...] 決めた時に決めた向きへ避ける
                for s: Array in r.steps:
                    if absf(t - float(s[0])) < 0.0084: w._start_omni_step({"L": Vector2(-1, 0), "R": Vector2(1, 0), "B": Vector2(0, 1), "F": Vector2(0, -1)}[s[1]])
            elif str(r.get("player", "")).begins_with("step") and (t >= float(r.get("when", 0.5)) and not r.has("done") or r.has("twice") and absf(t - float(r.twice)) < 0.0084): r["done"] = true; w._start_omni_step({"L": Vector2(-1, 0), "R": Vector2(1, 0), "B": Vector2(0, 1), "F": Vector2(0, -1)}[str(r.then if r.has("then") and r.has("twice") and t >= float(r.twice) - 0.0084 else r.player).right(1)])
        print("RUN ", kind, " t ", snappedf(t, 0.01), " hp ", w.player_hp if is_instance_valid(w) else -1, " boss ", w.target_hp if is_instance_valid(w) else -1)
        RenderingServer.render_loop_enabled = true
    print("SHOTS ", n); quit()

## 横からの絵。aside は [左右, 高さ, 前後]。二人の真ん中を、なめらかに追う
var _eye: Camera3D
var _mid := Vector3.INF
func _aside(path: String, r: Dictionary) -> void:
    var was: Camera3D = w.get_viewport().get_camera_3d()
    _look(r)
    var ui: Variant = w.get("touch_ui"); var shown: bool = ui != null and ui.visible
    if ui != null: ui.visible = false
    var pace := Engine.time_scale; Engine.time_scale = 0.0          # もう1枚描く間、戦闘の時間を止める
    await process_frame; _eye.current = true; await _shot(path); was.current = true; Engine.time_scale = pace
    if ui != null: ui.visible = shown

func _look(r: Dictionary) -> void:
    var at: Array = r.solo if r.has("solo") else r.aside
    if _eye == null or not is_instance_valid(_eye):
        _eye = Camera3D.new(); _eye.projection = Camera3D.PROJECTION_ORTHOGONAL; _eye.near = 0.1; _eye.far = 60.0; _eye.size = float(r.get("wide", 9.0)); w.add_child(_eye); _mid = Vector3.INF
    var boss: Vector3 = w.target.global_position
    var goal: Vector3 = (w.player.global_position + boss) * 0.5 * Vector3(1, 0, 1) + Vector3.UP * 1.5
    var high: float = maxf(0.0, float(w._moves.lift)) if w.get("_moves") != null else 0.0      # 空へ上がる技は、上まで入れる
    if w.get("_moves") != null and w._moves.has_method("hidden") and (w._moves.hidden() or high - w.player.global_position.y > 7.0):      # 画面の外にいる間は、自機と床だけ
        boss = w.player.global_position + Vector3(0, 0, 3); high = 0.0
        goal = w.player.global_position * Vector3(1, 0, 1) + Vector3.UP * 1.5
    var foot: float = maxf(0.0, w.player.global_position.y)
    goal += Vector3.UP * (high + foot) * 0.5
    high = absf(high - foot)
    var apart: float = Vector2(boss.x - w.player.global_position.x, boss.z - w.player.global_position.z).length()
    _mid = goal if _mid == Vector3.INF else _mid.lerp(goal, 0.35)
    _eye.size = lerpf(_eye.size, maxf(float(r.get("wide", 9.0)), apart * 2.2 + 6.0) + high * 1.1, 0.3); _eye.global_position = _mid + Vector3(at[0], at[1], at[2]) * maxf(1.0, _eye.size / 7.0); _eye.look_at(_mid)
    if r.has("solo"): _eye.current = true
