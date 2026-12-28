extends "res://mega/climb.gd"
## 指で動かす試作。操作の判定値は本編 main.gd と同じ。跳ぶのは climb_map の規定の場所だけ。
const G = preload("res://scripts/sera_input_gestures.gd")
const Map = preload("res://mega/climb_map.gd")
const RADIUS := 105.0; const DEAD := 16.875; const FLICK_SEC := 0.24; const FLICK_PX := 78.0; const FLICK_SPEED := 500.0; const TAP_PX := 18.0; const HOLD_SEC := 0.32
const REACH := 9.0
var map := Map.new(); var surf := "ground"; var marks3: Node3D
var touch := false; var org := Vector2.ZERO; var loc := Vector2.ZERO; var t0 := 0.0; var travel := 0.0; var still_pos := Vector2.ZERO; var still_t := 0.0; var wake := {}
var want_flick := Vector2.ZERO; var flick_t := 0.0; var tap_t := 0.0
var at := 0.0; var D := {}; var safe := 0.0; var push := Vector3.ZERO
var foes := {}; var foe := ""; var gun_t := 1.2; var sg_t := 1.0; var hook := 0; var hook_t := 0.0; var gun_hold := false; var wide := 0.0
var sting := 0.0; var jumps := 0; var hurts := 0; var t_start := 0.0; var over := false; var near := {}; var ready_ := {}; var told := 0
var show: Node; var bot: Node = null; var sound: Node = null; var log_ev: Array = []
const TRACK := Vector3(18.4, 1.9, 40.4)      # 履帯の正面。ここを斬って壊す
var gen := 0; var hd := ""; var hd_c := Vector3.ZERO; var hd_u := Vector3.ZERO; var still_sec := 0.0; var seen := {}; var peek := ""      # 首の場面: ""まだ rise hover bite stuck back done
const CAMS := {"head": {"r": 9.2, "h": 3.2, "x": -0.4, "w": 0.46, "yaw": 0.0, "up": 2.0, "ahead": 5.0},
    "ground": {"r": 8.4, "h": 3.7, "x": 0.3, "w": 0.20, "yaw": 0.0, "up": 2.2, "ahead": 5.0}, "E": {"r": 7.8, "h": 3.9, "x": 0.2, "w": 0.24, "yaw": 0.0, "up": 1.9, "ahead": 5.0},
    "C": {"r": 7.8, "h": 3.9, "x": 0.2, "w": 0.24, "yaw": 0.0, "up": 1.9, "ahead": 5.0}, "A": {"r": 7.8, "h": 3.8, "x": 0.2, "w": 0.24, "yaw": 0.0, "up": 1.8, "ahead": 5.0},
    "deck1_f": {"r": 8.0, "h": 3.4, "x": 0.9, "w": 0.20, "yaw": 0.0, "up": 1.8, "ahead": 5.0}, "deck1_m": {"r": 7.8, "h": 3.4, "x": 0.8, "w": 0.18, "yaw": 0.0, "up": 1.8, "ahead": 5.0},
    "barrel": {"r": 7.4, "h": 3.9, "x": 0.9, "w": 0.14, "yaw": 0.0, "up": 1.7, "ahead": 5.0}, "roof": {"r": 7.4, "h": 3.6, "x": 0.3, "w": 0.14, "yaw": 0.0, "up": 1.6, "ahead": 5.0}, "deck2": {"r": 7.8, "h": 3.2, "x": 0.0, "w": 0.10, "yaw": 0.0, "up": 2.2, "ahead": 5.0}}

func now() -> float: return T if bot != null else Time.get_ticks_msec() / 1000.0
func note(k: String, v = null) -> void: log_ev.append([snappedf(T, 0.01), k, v])

func begin() -> void:
    if lines == null: lines = load("res://mega/lines.gd").new(); lines.b = boss; lines.c = self; lines.edges = get_node("ViewEdges"); lines.name = "Lines"; add_child(lines); lines.setup()
    show = load("res://mega/script_climb.gd").new(); show.c = self; show.b = boss; show.fx = fx; add_child(show); boss.snd = snd
    fx.me = W
    marks3 = load("res://mega/marks.gd").new(); world.add_child(marks3)
    mobs = load("res://mega/mobs.gd").new(); mobs.c = self; mobs.b = boss; mobs.fx = fx; world.add_child(mobs); mobs.setup(); mobs.level = int(opt.get("mobs", "2"))
    hud.set_script(load("res://mega/play_hud.gd")); hud.font = load("res://scripts/sera_labo_round_skin.gd").equipment_font(); hud.c = self
    if ResourceLoader.exists("res://mega/play_sound.gd") and opt.out == "": sound = load("res://mega/play_sound.gd").new(); add_child(sound)
    reset()
    match String(opt.get("cutoff", "")):
        "hud": hud.queue_free(); hud = null
        "rig": rig.process_mode = Node.PROCESS_MODE_DISABLED
        "edges": get_node("ViewEdges").process_mode = Node.PROCESS_MODE_DISABLED
        "stage": stage.process_mode = Node.PROCESS_MODE_DISABLED
        "far": for q in rig.get_children(): if q.get_script() != null and String(q.get_script().resource_path).contains("far_side"): q.process_mode = Node.PROCESS_MODE_DISABLED
    if opt.has("bot"): bot = load("res://mega/play_bot.gd").new(); bot.c = self; add_child(bot); bot.start(opt.bot)

func reset() -> void:
    gen += 1; big = ""; hd = ""; still_sec = 0.0; boss.gaze = null; boss.heat("eye", 0.0); boss.s.merge({"neck": boss.DOCK, "t0yaw": 60.0, "sway": 1.0, "watch": 1.0, "free": 0.0, "cowl": 0.0, "jaw": 8.0, "pitch": 0.0, "nyaw": 0.0}, true)
    boss.tweens.clear(); boss.dead.clear(); boss.burning.clear(); boss.s.merge({"tilt": 0.0, "snap": 0.0, "shake": 0.0, "brk": 0.0, "hook": Vector3(23, 20, 28), "hookyaw": 90.0, "hooktop": 31.0, "tipw": 0.0, "t1roll": 0.0, "roll": 0.0}, true); boss.hand.clear(); boss.arms.st.mt_L1.on = true; boss.arms.set_now("mt_L1", 20.0, -6.0); boss.arms.set_now("mt_L0", 50.0, -4.0); gun_hold = false
    for i in boss.small_live.size(): boss.small_live[i] = true; boss.burn("sg_%d" % i, 0.0); boss.arms.st["sg_%d" % i].rate = 190.0
    boss.burn("track_L0", 0.0); boss.heat("track_L0", 0.0); boss.snap_was = 0.0; boss.belt_was = INF; boss.burn("mt_L1", 0.0); boss.burn("mt_L1_b", 0.0); boss.advance_z = 0.0; boss.drive = 0.0; boss.zone({"R": false}); boss.apply(0.0)
    map.build(); map.whole(true); surf = "ground"; P = Vector3(24.5, 0, 63.5); on = false; carrier = ""; show_ui = true; cut = true; over = false; face = Vector3.ZERO
    foes = {"track": {"name": "履帯", "hp": 1.0, "surf": "ground", "aim": func(): return boss.W(TRACK), "stand": func(): return Map.xz(boss.W(TRACK)) + Vector2(0, 3.0), "dmg": [0.13, 0.13, 0.26]}, "sg9": {"name": "小砲台", "hp": 1.0, "surf": "deck1_f", "aim": func(): return boss.wat("sg_9", Vector3(0, 1.1, 0)), "stand": func(): return Map.xz(map.rest * Vector3(18.7, 9.5, 36.3)), "dmg": [0.5, 0.5, 0.5]},
        "gun": {"name": "中砲台", "hp": 1.0, "surf": "deck1_m", "aim": func(): return boss.wat("mt_L1_b", Vector3(0, 0, 11.8)), "stand": gun_stand, "dmg": [0.18, 0.18, 0.30]},
        "head": {"name": "頭部", "hp": 0.0, "surf": "deck1_m", "aim": func(): return boss.wat("head", Vector3(0, 0.3, 8.0)), "stand": func(): return Map.xz(hd_c) - Map.xz(hd_u).normalized() * 2.7, "dmg": [0.27, 0.27, 0.46]}}
    foe = "sg9"; hook = 0; gun_t = 1.4; sg_t = 1.6; jumps = 0; hurts = 0; safe = 0.0; near = {}; ready_ = {}
    if act != "": quit_act()
    for q in gouges: q.queue_free()
    gouges.clear(); mobs.clear(); mobs.set_stage(surf)
    t_start = T; say(); camset(0.01); opening()
func say() -> void:
    match surf:
        "ground" when foes.track.hp > 0.0: scene("", "履帯を壊す", "履帯の正面まで走り、タップで斬る")
        "ground", "E", "C", "A": scene("", "崩れた履帯を登る", "段の前ではじくと、跳び移る")
        "deck1_f": scene("", "割れた床を越える", "溝の前ではじくと、跳び越える")
        "deck1_m" when hd in ["rise", "hover", "bite", "stuck"]: scene("", "首が襲ってくる", "庇の下へはじけば、頭は届かない\n顔が床に食い込んだら斬る")
        "deck1_m": scene("", "砲を壊して足場にする" if foes.gun.hp > 0 else "倒れた砲身へ", "砲口が赤く焼けたら、はじいて逃げる\n砲口はタップで斬る" if foes.gun.hp > 0 else "砲口の前ではじくと、跳び乗る")
        "barrel", "roof": scene("", "砲身を駆け上がる", "")
        "deck2": scene("", "第2甲板", "")
func camset(sec := 0.8) -> void: camto(CAMS["head" if hd in ["rise", "hover", "bite", "stuck"] else surf], sec)
func gun_stand() -> Vector2:
    var m: Vector3 = map.rest * boss.at("mt_L1_b", Vector3(0, 0, 12.5)); var k: Vector3 = map.rest * boss.at("mt_L1_b", Vector3(0, 0, 6)); var u := Map.xz(m - k).normalized(); return Map.xz(m) + u * 1.15 + Vector2(-0.3, 0)

# 機体に乗っている間は、揺れに合わせて動く
func W() -> Vector3:
    if map.S.has(surf) and map.S[surf].boss: return boss.transform * (map.rest.affine_inverse() * P)
    return P
func goal() -> Vector3:           # カメラが向く先
    match surf:
        "ground" when foes.track.hp > 0.0: return Vector3(18.4, 4.2, 38.0)
        "ground": return Vector3(18.0, 5.0, 44.0) if P.z < 58.5 else Vector3(19.5, 4.0, 48.0)
        "E": return Vector3(15.8, 4.5, 44.5)
        "C": return Vector3(18.6, 6.5, 40.5)
        "A": return Vector3(18.2, 9.5, 31.0)
        "deck1_f": return map.rest * Vector3(18.0, 11.5, 8.0)
        "deck1_m" when hd in ["rise", "hover", "bite", "stuck"]: return head_goal
        "deck1_m": var m: Vector3 = map.rest * boss.at("mt_L1_b", Vector3(0, 0, 7)); return m if P.z > m.z + 3.5 else map.rest * Vector3(17.2, 15.0, -1.0)
        "barrel": return map.rest * boss.at("mt_L1", Vector3(-0.6, 4.0, -3.0))
        "roof": return map.rest * Vector3(11.6, 15.5, -5.6)
    return map.rest * Vector3(14.6, 17.0, -30.0)

# ---- 指
func _input(e: InputEvent) -> void:
    if not running or marks3 == null: return
    if e is InputEventScreenTouch and e.index == 0:
        if e.pressed: down(e.position)
        elif touch: move(e.position); up()
    elif e is InputEventScreenDrag and e.index == 0 and touch: move(e.position)
func down(p: Vector2) -> void:
    var k: String = hud.button_at(p)
    if k == "mobs": mobs.level = (mobs.level + 2) % 3; note("mobs", mobs.level); return
    if k == "lines": lines.set_mode([2, 0, 1][lines.mode]); note("lines", lines.mode); return      # なし → 見える範囲 → 全部
    if k == "reset": reset(); note("reset"); return
    if peek != "" and not over: peek = ""; game_cam(5.0)
    touch = true; org = p; loc = p; t0 = now(); travel = 0.0; still_pos = p; still_t = t0
func move(p: Vector2) -> void:
    loc = p; travel = maxf(travel, p.distance_to(org))
    if p.distance_to(still_pos) > TAP_PX: still_pos = p; still_t = now()
func up() -> void:
    touch = false; var sec := now() - t0; var d := loc - org
    if act == "guard": return
    var f := G.step_flick(d, sec, FLICK_SEC, FLICK_PX, FLICK_SPEED, travel)
    if f != Vector2.ZERO: want_flick = f; flick_t = 0.45 if act == "hurt" else 0.30; wake = {"a": org, "b": loc, "t": 0.0}
    elif travel <= TAP_PX and sec <= HOLD_SEC: tap_t = 0.30; wake = {"p": org, "t": 0.0}
func to_world(s: Vector2) -> Vector3: var f := Vector3(sin(cyaw), 0, cos(cyaw)); return f.cross(Vector3.UP) * s.x - f * s.y
func stick() -> Vector2: return G.analog_stick_direction(loc - org, DEAD, RADIUS) if touch else Vector2.ZERO

# ---- 1コマの判断
func control(dt: float) -> void:
    if tick_n % 30 == 0 and opt.out == "": draws = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME); prims = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
    at += dt; safe = maxf(0.0, safe - dt); sting = maxf(0.0, sting - dt); flick_t = maxf(0.0, flick_t - dt); tap_t = maxf(0.0, tap_t - dt)
    if wake.has("t"): wake.t += dt; if wake.t > 0.35: wake = {}
    foe = ""
    look_back(dt)
    for k in foes: if foes[k].hp > 0.0 and not (k == "gun" and foes.head.hp > 0.0) and (foes[k].surf == surf or (k == "sg9" and surf in ["ground", "E", "C", "A"])): foe = k
    if foe != "" and (foes[foe].aim.call() - W()).dot(Vector3(sin(cyaw), 0, cos(cyaw))) < -1.5: foe = ""      # 後ろへ過ぎた砲台は狙い続けない
    lock_on = foe != ""; lock_name = foes[foe].name if foe != "" else ""; lock_hp = foes[foe].hp if foe != "" else -1.0
    lock = foes[foe].aim if foe != "" else goal; cam_at = goal
    slope = map.slope(surf) if map.S.has(surf) else Vector2.ZERO
    if hd in ["hover", "bite", "stuck"]:      # 庇の下へ入ったら、引いて外側へ回り、セラと顔の両方を入れる
        var k := smoothstep(17.4, 15.2, (boss.transform.affine_inverse() * W()).x); wide = lerpf(wide, k, 1.0 - exp(-3.0 * dt)); cs.r = lerpf(9.2, 13.4, wide); cs.h = lerpf(3.2, 3.6, wide); cs.fov = lerpf(61.0, 66.0, wide)
    elif wide > 0.0: wide = maxf(0.0, wide - dt * 1.5); cs.fov = lerpf(61.0, 66.0, wide)
    if act in ["", "run"]: idle(dt)
    else: call("on_" + act, dt)
    if not over and not (act in ["leap", "dash"]): stay()
    near = map.find(surf, Map.xz(P), Vector2.ZERO, 9.0) if act != "leap" else {}; ready_ = near if not near.is_empty() and near.dist <= Map.DEPTH else {}
    if act in ["hurt", "strike", "dash"] or over: ready_ = {}
    marks3.advance(dt, near, ready_, P, map, surf)
    enemies(dt); mobs.hold = over or hd in ["rise", "hover", "bite", "stuck"]; mobs.advance(dt)
    if act == "dash": mobs.sweep(P + Vector3.UP, 1.1)
## 面から出さず、足を面に付ける
func stay() -> void:
    var q: Vector2 = map.fit(surf, Map.xz(P), blocks()); var d := q - Map.xz(P)
    if d.length() > 0.12: q = Map.xz(P) + d.normalized() * maxf(0.12, d.length() * 0.25)      # 物に押された時は、滑らせて出す
    P = Vector3(q.x, map.height(surf, q), q.y)
func blocks() -> Array:                # 下がっている砲身は通れない
    if surf == "deck1_m" and hd == "stuck": var u0 := Map.xz(hd_u).normalized(); return [{"c": Map.xz(hd_c) + u0 * 3.9, "u": u0, "h": Vector2(5.2, 2.7)}]
    if surf != "deck1_m" or boss.s.t1pitch < 12.0: return []
    var a: Vector2 = Map.xz(map.rest * boss.at("mt_L1_b", Vector3(0, 0, 7.6))); var b: Vector2 = Map.xz(map.rest * boss.at("mt_L1_b", Vector3(0, 0, 12.6))); var u := (b - a).normalized()
    return [{"c": (a + b) * 0.5, "u": u, "h": Vector2(a.distance_to(b) * 0.5 + 0.3, 1.25 + 0.3)}]
func idle(dt: float) -> void:
    P += Vector3(vel.x, 0, vel.z) * dt
    var s := stick()
    if touch and act == "" and now() - still_t >= HOLD_SEC and travel <= TAP_PX and not over: go("guard"); rig.call("start_guard"); return
    if s != Vector2.ZERO:
        var u := to_world(s); var r := slope.x * u.x + slope.y * u.z; way = u / sqrt(1.0 + r * r); act = "run"
    else: act = ""
    if over: way = Vector3.ZERO; act = ""; return
    if flick_t > 0.0: flick()
    elif tap_t > 0.0: tap()
func go(a: String) -> void: act = a; at = 0.0; D = {}
func quit_act() -> void:
    match act:
        "step": rig.call("finish_side_step", false)
        "leap", "land": rig.call("finish_jump", false, false)
        "dash", "strike": trail_live = false; trail.call("stop_swing"); rig.call("finish_attack", false, false, false)
        "guard": rig.call("finish_guard")
        "hurt": rig.call("finish_damage", false)
    act = ""; face = Vector3.ZERO

# ---- はじく: 規定の場所なら跳ぶ。違えば普通のステップ
func flick() -> void:
    var s := want_flick; flick_t = 0.0; var u := to_world(s).normalized(); var f: Dictionary = map.find(surf, Map.xz(P), Map.xz(u))
    if f.is_empty():               # 段差は画面では上に見えるので、画面の向きでも確かめる
        var g: Dictionary = map.find(surf, Map.xz(P)); if not g.is_empty():
            var up_ := Vector3.UP * world.position.y; var a := cam.unproject_position(P + up_); var b := cam.unproject_position(g.land + up_)
            if rad_to_deg(absf(s.angle_to(b - a))) <= 40.0: f = g
    if f.is_empty(): step_go(u)
    else: leap_go(f, u)
func step_go(u: Vector3) -> void:
    go("step"); D = {"u": u, "n": 0.0}; snd("step", 0.8); var aim := Vector3(sin(bodyyaw), 0, cos(bodyyaw)); note("step", surf)
    rig.call("start_omni_step", DIRS.local_run_direction(u, aim, aim)); rig.call("spawn_step_launch_flare", u, 0.05)
func on_step(dt: float) -> void:
    var n := 4.0 / 15.0 + 5.0 * DT; var a := clampf((at - dt) / n, 0, 1); var b := clampf(at / n, 0, 1)
    P += D.u * 4.0 * (pow(1.0 - a, 1.9) - pow(1.0 - b, 1.9))
    if at >= n: quit_act()
func leap_go(f: Dictionary, _u: Vector3) -> void:
    go("leap"); D = {"a": W(), "b": f.land, "to": f.spot.to, "k": Map.arc(P, f.land, f.spot.h)}; face = (f.land - P) * Vector3(1, 0, 1); face = face.normalized(); jumps += 1; ghost = 0.16; note("leap", f.spot.name)
    snd("step", 0.9); rig.call("start_jump"); rig.call("spawn_step_launch_flare", face, 0.05)
    var w: Vector3 = W(); surf = D.to; P = _to_p(w); D.a = P     # 乗り換え先の座標で弧を描く
func _to_p(w: Vector3) -> Vector3: return map.rest * (boss.transform.affine_inverse() * w) if map.S[surf].boss else w
func on_leap(_dt: float) -> void:
    var f := clampf(at / D.k.sec, 0, 1); slope = map.slope(surf) * smoothstep(0.7, 1.0, f)
    P = Map.on_arc(D.a, D.b, D.k.h, f); rig.call("set_jump_progress", f)
    if f >= 1.0:
        P = D.b; go("land"); rig.call("start_landing"); snd("foot", 0.9); fx.dust(P, 0.9, 6); face = Vector3.ZERO; note("on", surf); landed()
func on_land(_dt: float) -> void:
    rig.call("set_landing_progress", clampf(at / 0.14, 0, 1))
    if flick_t > 0.0 and at > 0.03: quit_act(); flick(); return
    if at >= 0.14 or (at > 0.05 and stick() != Vector2.ZERO): quit_act()
func landed() -> void:
    camset(); say(); mobs.set_stage(surf); mobs.sweep(W() + Vector3.UP * 0.8, 1.4)
    if surf == "deck1_f" and hook == 0: hook = 1; hook_t = 0.0
    if surf == "deck1_m" and hd == "": beast()
    if surf == "deck2" and not over: over = true; ending(); note("goal", {"sec": snappedf(T - t_start, 0.1), "jumps": jumps, "hurts": hurts});

# ---- タップ: 寄って斬る
const CLIP := ["melee1", "Melee2", "Melee3"]; const HIT := [0.17, 0.17, 0.35]; const OUT := [0.31, 0.31, 0.64]; const OFF := [0.012, 0.012, 0.18]
func tap() -> void:
    tap_t = 0.0; var ok := false; var to := Map.xz(P)
    if foe != "" and foes[foe].surf == surf: to = map.fit(surf, foes[foe].stand.call(), blocks()); ok = to.distance_to(Map.xz(P)) <= REACH and (foe != "head" or hd == "stuck")
    if ok and to.distance_to(Map.xz(P)) > 0.5:
        go("dash"); D = {"a": P, "b": Vector3(to.x, map.height(surf, to), to.y), "ok": true}; rig.call("start_melee_approach"); snd("boost", 0.7)
    else: go("strike"); D["ok"] = ok; swing(0)
func on_dash(_dt: float) -> void:
    var n: float = maxf(D.a.distance_to(D.b) / 11.5, 0.07); P = D.a.lerp(D.b, clampf(at / n, 0, 1))
    if at >= n: var ok: bool = D.ok; go("strike"); D["ok"] = ok; swing(0)
func swing(k: int) -> void:
    at = 0.0; D["k"] = k; D["done"] = false; tap_t = 0.0; rig.call("start_strike", CLIP[k]); trail.call("begin_swing", OFF[k]); trail_live = true; snd("swing", 0.5)
func on_strike(_dt: float) -> void:
    var k: int = D.k
    if not D.done and at >= HIT[k]:
        D.done = true; mobs.sweep(W() + Vector3(sin(bodyyaw), 0.9, cos(bodyyaw)) * Vector3(1.1, 1, 1.1), 2.2)
        if D.ok and foe != "":
            var p: Vector3 = lock.call(); burst.call("start_burst", p, Vector3.RIGHT); fx.shards(p, 4, 0.16, 6.0); snd("hit%d" % (k + 1), 1.0); boss.s.shake = maxf(boss.s.shake, 0.18 if k < 2 else 0.38)
            for q in {"sg9": ["sg_9"], "gun": ["mt_L1_b", "mt_L1"], "head": ["head", "jaw"]}[foe]: boss.flash(q)
            foes[foe].hp = maxf(0.0, foes[foe].hp - foes[foe].dmg[k]); note("hit", [foe, snappedf(foes[foe].hp, 0.01)])
            if foes[foe].hp < 0.01: foes[foe].hp = 0.0; die(foe); return
    if D.done and flick_t > 0.0 and act == "strike": quit_act(); flick(); return
    if at >= OUT[k]:
        trail.call("finish_swing"); trail_live = false
        if tap_t > 0.0 and k < 2 and D.ok: swing(k + 1); return
        if at >= OUT[k] + 0.10 or stick() != Vector2.ZERO: quit_act()
func die(k: String) -> void:
    note("die", k)
    if k == "head": quit_act(); return
    if k == "sg9": show.kill_small(9); boss.arms.st.sg_9.wy += 34.0; show.boom(boss.wat("sg_9", Vector3(0, 1, 0)), 1.2, 0.4); return
    boss.burn("mt_L1", 0.55); boss.burn("mt_L1_b", 0.25); show.boom(boss.wat("mt_L1", Vector3(0, 2, 0)), 2.4, 1.0); snd("break", 1.0); boss.arms.st.mt_L1.on = false; boss.tw("t1pitch", 21.0, 0.25, "out"); boss.tw("t1yaw", 14.0, 0.3); boss.tw("t1roll", show.GUN_DOWN.y, 0.8)
    quit_act(); var u := gun_stand() - Map.xz(map.rest * boss.at("mt_L1_b", Vector3(0, 0, 6))); step_go(Vector3(u.x * 0.6 - 1.0, 0, u.y).normalized()); fall()
func fall() -> void:
    var g := gen; await wait(0.5); if g != gen: return
    show.boom(boss.wat("mt_L1_b", Vector3(0, 0, 1)), 1.3, 0.6); boss.tw("t1pitch", show.GUN_DOWN.x, 0.55, "bounce"); await wait(0.5); if g != gen: return
    fx.dust(boss.wat("mt_L1_b", Vector3(0, -0.8, 12)), 1.8, 10); snd("slam", 0.9); boss.s.shake = 0.8; boss.burning.append(["mt_L1", 0.0, Vector3(-1.4, 3.2, -1.8), 0.4]); await wait(0.25); if g != gen: return
    if foes.gun.hp <= 0.0 and not map.S.has("barrel"): boss.s.t1pitch = show.GUN_DOWN.x; boss.s.t1roll = show.GUN_DOWN.y; boss.s.t1yaw = 14.0; boss.apply(0.0); map.gun_down(boss); say()

# ---- 長押し: 防ぐ
func on_guard(_dt: float) -> void:
    if not touch: quit_act()
func on_hurt(dt: float) -> void:
    P += push * dt * maxf(0.0, 1.0 - at / 0.3)
    if at >= 0.36: quit_act()
## 弾が着いた所にいたら当たる
func blow(p: Vector3, r: float) -> void:
    if r > 1.0: mobs.sweep(p, r)
    if over or safe > 0.0 or act in ["leap", "hurt"]: return
    var d := W() - p; d.y *= 0.5
    if d.length() > r + 0.35: return
    if act == "guard": rig.call("trigger_guard_reaction"); var f := Vector3(sin(bodyyaw), 0, cos(bodyyaw)); burst.call("start_burst", W() + f * 0.6 + Vector3.UP * 1.2, Vector3.UP); snd("guard", 0.9); note("guard"); return
    quit_act(); go("hurt"); hurts += 1; safe = 1.1; d.y = 0; push = (d.normalized() if d.length() > 0.1 else -Vector3(sin(bodyyaw), 0, cos(bodyyaw))) * 5.0; rig.call("start_damage"); snd("hit1", 0.8); note("hurt", surf)

## 小型の敵の弾が体に触れた。防いでいれば弾く。true を返すと弾が消える
func graze(p: Vector3) -> bool:
    if over or safe > 0.0 or act in ["leap", "hurt"]: return false
    if act == "guard": blow(p - Vector3.UP * 0.6, 0.9); return true
    # 小型の弾は動きを止めない。跳ぶ前に固められて進めなくなるのを防ぐ
    hurts += 1; safe = 0.6; sting = 0.22; burst.call("start_burst", p, Vector3.UP); snd("sting", 0.7); note("sting", surf); return true

# ---- 敵
func enemies(dt: float) -> void:
    if over: return
    if foes.sg9.hp > 0.0 and surf in ["E", "C", "A", "deck1_f"]:
        sg_t -= dt
        if sg_t <= 0.0:                    # 懐に入られると、砲身が長くて狙えない
            if (lock.call() - W()).length() < 5.5 and foe == "sg9": sg_t = 0.6
            else: sg_t = 2.8; volley()
    if surf == "deck1_m" and foes.gun.hp > 0.0 and hd == "done":
        gun_t -= dt
        if gun_set() and gun_t <= 0.0: gun_t = 2.7; cannon()
    if hook == 1:
        hook_t += dt
        if hook_t > 0.2: hook = 2; crack()
## 連射: 砲身が向き切ってから、砲身の向きへまっすぐ出る(向き・射線の決まりは spray と同じ)
func volley() -> void: show.spray(9, 5, 0.15, Vector3.ZERO, func(w: Vector3): if foes.sg9.hp > 0.0: blow(w, 0.45))
## 中砲台を、甲板の先を狙う構えへ下ろす。第2甲板の縁をよけて、外側から下ろす
func gun_set() -> bool:
    var a = boss.arms; var q: Dictionary = a.st.mt_L1
    if q.on:
        a.aim("mt_L1", Vector2(15.0, 27.0))
        if a.ready("mt_L1"): q.on = false; boss.tw("t1yaw", 14.0, 0.4); boss.tw("t1pitch", 29.0, 0.5)
        return false
    return not gun_hold and absf(boss.s.t1pitch - 29.0) < 0.2 and absf(boss.s.t1yaw - 14.0) < 0.2
## 砲弾は砲身の軸が床に当たる所へ落ちる。撃つ前に砲口が焼けて煙が漏れる。砲口の裏へ回れば当たらない
func cannon() -> void:
    var g := gen; var q: Array = boss.arms.now("mt_L1"); var h: Dictionary = boss.arms.ray(q[0], q[0] + q[1] * 40.0, ["mt_L1", "mt_L1_b"]); if h.is_empty(): return
    gun_hold = true; fx.warn(boss.W(h.p), 2.3, 1.05); fx.glow(func(): return boss.W(boss.arms.now("mt_L1")[0]), 0.92, 0.42); snd("lock", 0.4); await wait(0.92); gun_hold = false
    if g != gen or foes.gun.hp <= 0.0: return
    boss.arms.fire("mt_L1", (h.p as Vector3).distance_to(q[0]) / 0.10, 0.34, Color("ff6a3c"), func(w: Vector3): fx.explode(w + Vector3.UP * 0.4, 1.15); fx.dust(w, 1.6, 9); boss.s.shake = maxf(boss.s.shake, 0.4); snd("pop", 0.8); blow(w, 2.3), 0, true)
    snd("cannon", 0.8); fx.add_puff(boss.W(q[0]), Vector3.ZERO, 1.0, 0.14, Color.WHITE, true); boss.tw("t1pitch", 26.0, 0.07, "out"); boss.tw("t1pitch", 29.0, 0.5, "io", 0.08)      # 反動
func crack() -> void:
    var g := gen; var n0: int = show.slams; show.hook_slam(Vector3(20.2, 9.5, 19.4), 2.0, 2.9); await until(func(): return show.slams > n0, 4.0); if g != gen: return
    boss.tw("brk", 1.0, 1.1, "in"); snd("break", 0.9); show.boom(boss.W(Vector3(20, 9, 19.4)), 1.5, 0.9); await until(func(): return boss.s.brk > 0.30, 2.0); if g != gen: return
    for q in [15.0, 17.6, 20.4]: fx.shards(boss.W(Vector3(q, 8.4, 19.4)), 12, 0.6, 7.0); fx.dust(boss.W(Vector3(q, 8.6, 19.4)), 1.8, 6)
    snd("slam", 0.8)
    show.hook_back(1.8, Vector3(23, 24, 27)); map.spot("床の溝").on = true; note("floor open")

# ---- 首と頭
var head_goal := Vector3.ZERO
func show_face() -> Vector3: return boss.wat("head", Vector3(0, 0.6, 4.5)) if surf == "deck1_m" and hd in ["hover", "bite", "stuck"] else Vector3.ZERO
func face_at() -> Vector3: return boss.wat("head", Vector3(0, 0.4, 6.5))
func eyes(on_: float, sec := 0.0) -> void:
    if sec <= 0.0: boss.heat("eye", on_); return
    var g := gen; var n := int(sec / DT); for i in n: if g != gen: return
    else: boss.heat("eye", on_ * (i + 1.0) / n); await ticked
func roar(jaw := 36.0, shake := 0.6) -> void: boss.tw("jaw", jaw, 0.22, "out"); boss.s.shake = maxf(boss.s.shake, shake); snd("roar", 1.0)
## 見上げる絵。セラの後ろの低い所から、こちらを見る顔を上に入れる
func up_shot(back := 7.4) -> Callable:
    return func(t: float):
        var me := W(); var f := face_at(); var d := (f - me) * Vector3(1, 0, 1); d = d.normalized(); var r := d.cross(Vector3.UP)
        return [me - d * (back - minf(t, 3.0) * 0.25) + Vector3.UP * 1.15 + r * 0.9, (me + d * 4.0 + Vector3.UP * 1.6).lerp(f, 0.31), 64.0]
func opening() -> void:
    if opt.get("intro", "1") == "0" or seen.has("open"): game_cam(99.0); peek = ""; return
    var g := gen; seen["open"] = true; peek = "open"; snd("engine", 0.7)      # 無傷の履帯を見せてから、顔。触ればすぐ動ける
    film(func(t): return [Vector3(30.2 - 0.5 * t, 2.7 + 0.35 * t, 62.5 + 0.4 * t), Vector3(18.4, 4.2 - 0.25 * t, 44.0 + 0.6 * t), 60.0], 99.0); await wait(1.8); if g != gen: return
    if peek == "open": film(up_shot(), 2.2)
    await wait(0.5); if g != gen: return
    eyes(1.0, 0.25); roar(32.0, 0.35); await wait(1.0); if g != gen: return
    boss.tw("jaw", 8.0, 0.5); eyes(0.0); await wait(0.5); if g != gen: return
    if peek == "open": peek = ""; game_cam(1.5)
## 手を離して立ち止まり、弾も来ていない時だけ、顔を見上げる。触ればすぐ戻る
func look_back(dt: float) -> void:
    for q in gouges: q.advance(dt)
    if surf == "ground": var still: bool = boss.s.snap > 0.84; map.spot("束1").on = still; map.spot("束1横").on = still      # 履帯の山が落ち着くまでは、跳び乗れない
    if touch or act != "" or over or not (surf in ["ground", "E", "C", "A"]): still_sec = 0.0
    else: still_sec += dt
    var risk := false; for q in mobs.bul: if q[0].distance_squared_to(W()) < 170.0: risk = true; break
    if peek == "" and still_sec > 1.6 and not risk: peek = "idle"; film(up_shot(), 1.4); note("peek")
    elif peek == "idle" and (still_sec == 0.0 or risk): peek = ""; game_cam(5.0); still_sec = 0.0
## 首が肩の装甲から起き上がり、機体の上を越えて舷側へ下り、進む先からこちらを向いて食らいつく。3回目は床に食い込んで動けない。
## 頭は大きくて、第2甲板の庇の下へは入れない。庇の下へはじけば届かない。通る道と構えは clash/hover.py で当たらない所を選んである
const BITE := Vector3(24.3, 17.9, -7.0); const BITE_YAW := 14.0; const BITE_DIP := 20.0      # 手首の場所(zは輪の中心から)と、顔の向き
func reach(to: Vector3, k: float) -> void: boss.s.neck = boss.s.neck.lerp(boss.polar(to), k)      # to は機体の座標
func hover_at() -> Vector3: var q: Vector3 = boss.transform.affine_inverse() * W(); return Vector3(25.0, 21.0 + 0.3 * sin(T * 1.7), clampf(q.z - 10.0, 2.2, 6.0))
func neck_up(roll := -20.0, up := 0.0) -> void:            # 大砲塔をよけてから、装甲を開いて起き上がる
    boss.arms.aim("gun", Vector2(65.0, -6.0)); snd("winch", 1.0); boss.tweens = boss.tweens.filter(func(q): return not q.k in ["neck", "jaw", "cowl"]); boss.tw("cowl", 1.0, 0.45, "out", 0.5); boss.tw("sway", 0.0, 0.5); boss.s.shake = 0.4
    boss.tw("neck", Vector3(4, 27, 23 + up), 0.75, "io", 0.75); boss.tw("neck", Vector3(86, 22, 14 + up), 1.0, "io", 1.5); boss.tw("free", 1.0, 1.0, "io", 1.1); boss.tw("roll", roll, 0.8, "io", 1.6)      # 首をかしげて、腕が頭の飾りに当たらない向きに
func neck_home() -> void:
    boss.tw("neck", Vector3(86, 23.5, 15.0), 0.8, "io"); boss.tw("neck", Vector3(4, 28.8, 24.6), 0.9, "io", 0.8); boss.tw("free", 0.0, 0.9, "io", 1.1); boss.tw("roll", 0.0, 0.8, "io", 0.8); boss.tw("neck", boss.DOCK, 0.8, "io", 1.7); boss.tw("sway", 1.0, 0.5, "io", 2.5); boss.tw("cowl", 0.0, 0.5, "in", 2.6)
## 食らいついた所から、顔の方へ引きずった溝を残す
var gouges: Array = []
func gouge(z: Vector3, deep: bool) -> void:
    var q: Node3D = load("res://mega/gouge.gd").new(); q.fx = fx; boss.add_child(q); q.setup(gouges.size() + gen * 5 + jumps, deep, boss.shared, 0.012 + 0.006 * (gouges.size() % 5)); q.pull = 0.30 if not deep else 0.16; q.position = z; q.rotation.y = deg_to_rad(-BITE_YAW) + randf_range(-0.10, 0.10); gouges.append(q); snd("drag", 0.8)
    if gouges.size() > 5: gouges[0].queue_free(); gouges.pop_front()
func beast() -> void:
    var g := gen; hd = "rise"; foes.head.hp = 1.0; head_goal = map.rest * Vector3(21, 16, 3); note("head rise"); say(); camset(0.9); boss.arms.st.mt_L1.on = true; boss.arms.aim("mt_L1", Vector2(110.0, -10.0)); mobs.flee()
    neck_up(); safe = maxf(safe, 1.2)
    if not seen.has("rise"): seen["rise"] = true; peek = "rise"; film(func(t): return [boss.W(Vector3(40.0 - t, 21.0, 46.0 - t)), boss.W(Vector3(12.0, 30.0, 16.0)).lerp(face_at(), 0.45), 70.0], 4.0)
    await wait(0.75); if g != gen: return
    for q in [2.2, -2.2]: fx.steam(boss.W(Vector3(q, 33, 26)), Vector3(q, 5, 0), 0.8)
    await wait(0.6); if g != gen: return
    roar(30.0, 0.5); await wait(1.15); if g != gen: return
    boss.tw("jaw", 12.0, 0.4); boss.tweens = boss.tweens.filter(func(q): return q.k != "neck"); snd("drag", 0.7)
    var t := 0.0; hd = "hover"
    while t < 0.95:
        t += DT; reach(hover_at(), 1.0 - exp(-5.0 * DT)); _goal(0.12)
        if t > 0.35 and peek == "rise": peek = ""; game_cam(3.0)
        await ticked; if g != gen: return
    eyes(1.0, 0.2); roar(); note("head face"); t = 0.0
    while t < 0.9: t += DT; reach(hover_at(), 1.0 - exp(-5.0 * DT)); _goal(0.1); await ticked; if g != gen: return
    var n := 0; var iv: Transform3D; var f := Vector3(-sin(deg_to_rad(BITE_YAW)) * cos(deg_to_rad(BITE_DIP)), -sin(deg_to_rad(BITE_DIP)), cos(deg_to_rad(BITE_YAW)) * cos(deg_to_rad(BITE_DIP)))
    while foes.head.hp > 0.0:
        n += 1; var deep := n % 3 == 0 or (n > 3 and n % 2 == 1); hd = "hover"; eyes(0.0); boss.gaze = null; boss.tw("jaw", 12.0, 0.3); t = 0.0
        while t < 0.55: t += DT; reach(hover_at(), 1.0 - exp(-5.0 * DT)); _goal(0.1); await ticked; if g != gen: return
        # 目が光り、口を開け、少し引いてから来る。輪は、頭が届く帯の中で、セラのいる所に出る
        iv = boss.transform.affine_inverse(); var me: Vector3 = iv * W(); var z: Vector3 = Vector3(19.8, 9.5, clampf(me.z, 10.2, 14.0)); hd_c = map.rest * z; hd_u = Vector3(sin(deg_to_rad(BITE_YAW)), 0, -cos(deg_to_rad(BITE_YAW)))
        var to := Vector3(BITE.x, BITE.y, z.z + BITE.z); var hv := hover_at(); var tell := 0.95 if n < 3 else 0.85; fx.warn(boss.W(z), 3.0, tell + 0.12, true); show.rev(tell); snd("lock", 0.7); eyes(1.0); boss.tw("jaw", 36.0, 0.4, "out"); t = 0.0; note("bite")
        while t < tell: t += DT; reach(hv + Vector3(0.6, 0.6, -1.2) * smoothstep(0.3, tell, t), 1.0 - exp(-8.0 * DT)); boss.gaze = boss.W(boss.at("head") + ((iv * W() + Vector3.UP * 1.4 - boss.at("head")).normalized().lerp(f, smoothstep(0.2, tell - 0.15, t))).normalized() * 20.0); _goal(0.06); await ticked; if g != gen: return
        hd = "bite"; snd("swing", 1.0); var a: Vector3 = boss.s.neck; var e: Vector3 = boss.polar(to); t = 0.0
        while t < 0.17: t += DT; boss.s.neck = a.lerp(e, pow(clampf(t / 0.17, 0, 1), 2.0)); boss.gaze = boss.W(boss.at("head") + f * 20.0); await ticked; if g != gen: return
        boss.tw("jaw", 16.0, 0.10); boss.s.shake = 0.3; snd("slam", 1.0); fx.slam(hd_c, 3.0); fx.shards(hd_c + Vector3.UP * 0.4, 7, 0.28, 9.0); blow(hd_c, 3.0); gouge(z, deep)
        if deep:
            hd = "stuck"; note("stuck"); say(); t = 0.0
            while t < 2.9 and foes.head.hp > 0.0: t += DT; boss.s.neck = e + Vector3(0.12 * sin(t * 23.0), 0, 0.08 * sin(t * 31.0)) * smoothstep(0.6, 2.6, t); _goal(0.05); if fmod(t, 0.5) < DT: fx.dust(hd_c - hd_u * 1.0, 0.9, 3)
            else: await ticked; if g != gen: return
            if act == "strike" and foes.head.hp > 0.0: await until(func(): return act != "strike", 0.8); if g != gen: return
        else:      # 食いしばったまま引きずって、溝を掘りながら離れる
            t = 0.0
            while t < 0.30: t += DT; boss.s.neck = e.lerp(boss.polar(to + Vector3(0.24, 0.04, -0.97) * 1.1), smoothstep(0.0, 0.30, t)); await ticked; if g != gen: return
    # 追い返す。痛みで跳ね上がり、来た道を戻って収まる
    hd = "back"; eyes(0.0); boss.gaze = null; show.boom(boss.wat("head", Vector3(0, 1.0, 6.5)), 1.5, 0.8); roar(44.0, 0.9); boss.burning.append(["head", 0.0, Vector3(1.6, 1.6, 4.0), 0.5]); note("head back"); say(); camset(1.0)
    boss.tw("neck", boss.polar(Vector3(25.6, 24.0, 2.0)), 0.45, "out"); await wait(0.45); if g != gen: return
    boss.tw("jaw", 8.0, 0.8); neck_home(); gun_t = 2.6; await wait(0.8); if g != gen: return
    boss.arms.aim("mt_L1", Vector2(15.0, 27.0)); hd = "done"; say(); await wait(2.4); if g != gen: return
    snd("drag", 0.5); boss.arms.aim("gun", Vector2(0.0, -8.0))
func _goal(k: float) -> void: head_goal = head_goal.lerp(boss.wat("head", Vector3(0, 0, 4.0)), k)
func cam_keep(p: Vector3) -> Vector3:
    if surf != "deck1_m" or not hd in ["rise", "hover", "bite", "stuck"]: return p
    var q: Vector3 = boss.transform.affine_inverse() * p; q.x = maxf(q.x, lerpf(17.3, 18.6, wide)); q.z = lerpf(q.z, (boss.transform.affine_inverse() * W()).z + 13.0, wide); return boss.transform * q
## 首の場面: セラの足元を画面の下端近くに必ず残し、余った分を顔へ振る
func cam_aim(p: Vector3, me: Vector3, a: Vector3) -> Vector3:
    if surf != "deck1_m" or not hd in ["rise", "hover", "bite", "stuck"]: return a
    var d := me - p; var h := head_goal - p; var y0 := atan2(d.x, d.z); var off := clampf(wrapf(atan2(h.x, h.z) - y0, -PI, PI) * lerpf(0.5, 0.40, wide), -0.19 - 0.12 * wide, 0.19 + 0.12 * wide); var y := y0 + off; var pit := atan2(d.y, Vector2(d.x, d.z).length()) + deg_to_rad(23.5 + 4.5 * wide)
    return p + Vector3(sin(y) * cos(pit), sin(pit), cos(y) * cos(pit)) * 12.0
## 登り切った所を、外から首が見下ろす
func ending() -> void:
    var g := gen; peek = "end"; var sec := T - t_start; neck_up(35.0, 2.2); boss.tw("neck", boss.polar(Vector3(26.6, 26.2, 4.0)), 0.9, "out", 2.5); await wait(0.5); if g != gen: return
    film(func(t): return [boss.W(Vector3(11.75, 17.4, -11.0 + minf(t, 4.0) * 0.2)), boss.W(Vector3(16.3, 18.3 + 2.0 * (1.0 - smoothstep(1.2, 2.6, t)), -2.4)), 64.0], 1.3); await wait(2.75); if g != gen: return
    eyes(1.0, 0.2); roar(38.0, 0.5); note("end face"); await wait(1.0); if g != gen: return
    boss.tw("jaw", 14.0, 0.6); big = "ここまで登れた"; big2 = ""; at = 0.0; hud.result = [sec, jumps, hurts, mobs.kills]
