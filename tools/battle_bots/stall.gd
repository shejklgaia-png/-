extends SceneTree
## 間合いごとに、敵が技を出す数と、手を出さない最長の時間を測る。自機は走りだけで間合いを保ち、斬らない。体力は減らない。
## -- 翼(""/"l"/"lr") 秒 furious(0/1) 間合い,間合い,...
const Pilot := preload("res://tools/battle_bots/pilot.gd")
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
    var A := OS.get_cmdline_user_args(); var lose := A[0].replace("-", ""); var secs := float(A[1]); var fury := A[2] == "1"; var tap := A.size() > 4
    seed(5); load("res://kite_gate/kite_tuning.gd").set("force", "hard"); change_scene_to_file("res://kite_gate/kite_battle.tscn")
    var w: Node = null
    for i in 1200:
        await process_frame
        if current_scene != null and current_scene.is_node_ready():
            w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
            if w != null and w.get("_live") == true: break
    var m: Object = w._moves
    for i in 500:
        await physics_frame
        if m.phase == "idle": break
    var view: RefCounted = load("res://tools/battle_bots/kite_view.gd").new(); view.setup(w)
    var p := Pilot.new(); p.setup(w, view, "expert", "free", 1)
    w.player_hp = 1.0e7; w.part_stats["max_hp"] = 1.0e7
    for side in lose:
        w.locked_target_part_id = "wing_" + side; w._apply_target_part_damage("melee", 1, 999.0, 0.0, 0.0)
        for i in 90: await physics_frame
    m.furious = fury; m._lit = fury; m.health = 1.0
    for d_text in A[3].split(","):
        var d := float(d_text); var n := 0; var quiet := 0.0; var most := 0.0; var used := {}; var last := 0; var lc := 0.0; var sum := 0.0; var got := 0; var frames := int(secs * 60)
        var hp: float = w.player_hp; var hits := 0; var hp0 := 0; var dealt := 0
        for i in frames:
            await physics_frame
            if m.phase == "attack":      # 全部避けた事にする(当たりだけを消す)
                for k in m._m.hit.size(): m._spent[k] = true
                m._spent["wave"] = true
                if m._m.has("grab") and not m._missed and m.clip_time >= 0.96: m._missed = true; m._show(m.WHIFF, m.clip_time)
            w.target_hp = 2600; w.energy = 100.0; w.shield = 100.0
            var out: Vector3 = (p.me() - p.boss()).normalized(); var far: float = (p.me() - p.boss()).length()
            p.now += 1.0 / 60.0
            if tap and far <= d + 0.4 and i % 10 == 0: p.tap()
            elif tap and w.combat_state != 0: pass
            elif far < d - 0.15: p.run(out)
            elif far > d + 0.15: p.run(-out)
            else: p.still()
            if w.player_hp < hp - 0.01: hits += 1
            hp = w.player_hp
            if m.phase == "attack":
                if last != m.id or m.clip_time < lc: n += 1; used[m.name_of(m.id)] = int(used.get(m.name_of(m.id), 0)) + 1
                quiet = 0.0
            else: quiet += 1.0 / 60.0; most = maxf(most, quiet); sum += 1.0 / 60.0
            last = m.id if m.phase == "attack" else 0; lc = m.clip_time
        print("S 翼なし=%s 点火=%s 間合い%.1fm%s: %.0f秒に技%d回 手を出さない割合%d%% 最長%.1f秒 最後に連続%.1f秒 当たり%d回 %s" % [lose, fury, d, " 斬り続け" if tap else "", secs, n, 100 * sum / secs, most, quiet, hits, used])
    quit()
