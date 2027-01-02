extends "res://mega/climb.gd"
const Rig = preload("res://mega/neck_rig.gd"); const Bellow = preload("res://mega/bellow.gd")
## 指で動かす試作。操作の判定値は本編 main.gd と同じ。跳ぶのは climb_map の規定の場所だけ。
const G = preload("res://scripts/sera_input_gestures.gd")
const Map = preload("res://mega/climb_map.gd")
const RADIUS := 105.0; const DEAD := 16.875; const FLICK_SEC := 0.24; const FLICK_PX := 78.0; const FLICK_SPEED := 500.0; const TAP_PX := 18.0; const HOLD_SEC := 0.32
const REACH := 9.0
var map := Map.new(); var surf := "ground"; var marks3: Node3D
var touch := false; var org := Vector2.ZERO; var loc := Vector2.ZERO; var t0 := 0.0; var travel := 0.0; var still_pos := Vector2.ZERO; var still_t := 0.0; var wake := {}
var want_flick := Vector2.ZERO; var flick_t := 0.0; var tap_t := 0.0
var at := 0.0; var D := {}; var safe := 0.0; var push := Vector3.ZERO
var foes := {}; var foe := ""; var sg_t := 1.0; var hook := 0; var hook_t := 0.0; var wide := 0.0
var sting := 0.0; var jumps := 0; var hurts := 0; var t_start := 0.0; var over := false; var near := {}; var ready_ := {}; var told := 0
var show: Node; var bot: Node = null; var sound: Node = null; var log_ev: Array = []
const TRACK := Vector3(22.2, 2.5, 36.7)      # 履帯の側面の車輪。ここを斬って壊す
var go_at := Vector3.INF      # 行く場所の印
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
    gen += 1; big = ""; hd = ""; boss.rig.on = false; boss.rig.rings.clear(); still_sec = 0.0; boss.gaze = null; boss.heat("eye", 0.0); boss.s.merge({"neck": boss.DOCK, "t0yaw": 60.0, "sway": 1.0, "watch": 1.0, "free": 0.0, "cowl": 0.0, "jaw": 8.0, "pitch": 0.0, "nyaw": 0.0}, true)
    boss.tweens.clear(); boss.dead.clear(); boss.burning.clear(); boss.s.merge({"tilt": 0.0, "snap": 0.0, "shake": 0.0, "brk": 0.0, "hook": Vector3(23, 20, 28), "hookyaw": 90.0, "hooktop": 31.0, "tipw": 0.0, "swing": 0.0, "t1roll": 0.0, "roll": 0.0, "bar": 0.0}, true); boss.hand.clear(); boss.arms.st.mt_L1.on = true; boss.arms.set_now("mt_L1", 20.0, -6.0); boss.arms.set_now("mt_L0", 50.0, -4.0); boss.arms.st.mt_L1.rate = 80.0
    for i in boss.small_live.size(): if i != 1: boss.small_live[i] = true; boss.burn("sg_%d" % i, 0.0); boss.arms.st["sg_%d" % i].rate = 190.0
    boss.burn("track_L0", 0.0); boss.heat("track_L0", 0.0); boss.snap_was = 0.0; boss.belt_was = INF; boss.burn("mt_L1", 0.0); boss.burn("mt_L1_b", 0.0); boss.advance_z = 0.0; boss.drive = 0.0; boss.zone({"R": false}); boss.apply(0.0)
    map.build(); map.whole(true); surf = "ground"; P = Vector3(24.5, 0, 63.5); on = false; carrier = ""; show_ui = true; cut = true; over = false; face = Vector3.ZERO
    foes = {"track": {"name": "履帯", "hp": 1.0, "surf": "ground", "aim": func(): return boss.W(TRACK), "stand": func(): return Map.xz(boss.W(TRACK)) + Vector2(3.0, 0), "dmg": [0.13, 0.13, 0.26]}, "sg9": {"name": "小砲台", "hp": 1.0, "surf": "deck1_f", "aim": func(): return boss.wat("sg_9", Vector3(0, 1.1, 0)), "stand": func(): return Map.xz(map.rest * Vector3(18.7, 9.5, 36.3)), "dmg": [0.5, 0.5, 0.5]},
        "head": {"name": "顎の関節", "hp": 0.0, "surf": "deck1_m", "aim": func(): return hinge(-1.0), "stand": func(): return Map.xz(hinge(-1.0)) - Map.xz(boss.parts.head.global_basis.x).normalized() * 1.6, "dmg": [0.27, 0.27, 0.46]}}
    foe = "sg9"; hook = 0; sg_t = 1.6; jumps = 0; hurts = 0; safe = 0.0; near = {}; ready_ = {}
    if act != "": quit_act()
    brew_off()
    for q in gouges + pits + held: q.queue_free()
    pits.clear(); held.clear()
    gouges.clear(); mobs.clear(); mobs.set_stage(surf)
    t_start = T; say(); camset(0.01); opening()
func say() -> void:
    match surf:
        "ground" when foes.track.hp > 0.0: scene("", "履帯を壊す", "run,slash")
        "ground", "E", "C", "A": scene("", "崩れた履帯を登る", "flick")
        "deck1_f": scene("", "割れた床を越える", "flick")
        "deck1_m" when hd in ["rise", "hover", "bite", "stuck"]: scene("", "首が襲ってくる", "side,slash")
        "deck1_m" when hd == "done": scene("", "倒れた砲身へ", "flick")
        "deck1_m": scene("", "", "")
        "barrel", "roof": scene("", "砲身を駆け上がる", "")
        "deck2": scene("", "第2甲板", "")
func camset(sec := 0.8) -> void: camto(CAMS["head" if hd in ["rise", "hover", "bite", "stuck", "back"] else surf], sec)
func W() -> Vector3:
    if map.S.has(surf) and map.S[surf].boss: return boss.transform * (map.rest.affine_inverse() * P)
    return P
func goal() -> Vector3:           # カメラが向く先
    match surf:
        "ground" when foes.track.hp > 0.0: return boss.W(Vector3(21.0, 4.6, 35.0))
        "ground": return Vector3(18.0, 5.0, 44.0) if P.z < 58.5 else Vector3(19.5, 4.0, 48.0)
        "E": return Vector3(15.8, 4.5, 44.5)
        "C": return Vector3(18.6, 6.5, 40.5)
        "A": return Vector3(18.2, 9.5, 31.0)
        "deck1_f": return map.rest * Vector3(18.0, 11.5, 8.0)
        "deck1_m" when hd == "back": return map.rest * Vector3(20.6, 17.0, 1.0)      # 倒れてくる中砲台と、ぶつかってくる頭
        "deck1_m" when hd in ["", "rise", "hover", "bite", "stuck"]: return head_goal if hd != "" else map.rest * Vector3(20.0, 14.0, 2.0)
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
    for k in foes: if foes[k].hp > 0.0 and (foes[k].surf == surf or (k == "sg9" and surf in ["ground", "E", "C", "A"])): foe = k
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
    if surf == "deck1_m" and hd == "stuck": var u0 := Map.xz(hd_u).normalized(); return [{"c": Map.xz(hd_c) + u0 * 4.0, "u": u0, "h": Vector2(5.6, 3.7)}]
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
    if surf == "deck1_f" and hook == 0:
        hook = 1; hook_t = 0.0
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
            for q in {"sg9": ["sg_9"], "head": ["head", "jaw"]}[foe]: boss.flash(q)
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
    if k == "sg9": show.kill_small(9); boss.arms.st.sg_9.wy += 34.0; show.boom(boss.wat("sg_9", Vector3(0, 1, 0)), 1.2, 0.4, "wreck")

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
    if hook == 1:
        hook_t += dt
        if hook_t > 0.2: hook = 2; crack()
## 連射: 砲身が向き切ってから、砲身の向きへまっすぐ出る(向き・射線の決まりは spray と同じ)
func volley() -> void: show.spray(9, 5, 0.15, Vector3.ZERO, func(w: Vector3): if foes.sg9.hp > 0.0: blow(w, 0.45))
func crack() -> void:
    var g := gen; var n0: int = show.slams; show.hook_slam(Vector3(20.2, 9.5, 19.4), 2.0, 2.9); await until(func(): return show.slams > n0, 4.0); if g != gen: return
    boss.tw("brk", 1.0, 1.1, "in"); snd("break", 0.9); show.boom(boss.W(Vector3(20, 9, 19.4)), 1.5, 0.9, "wreck"); await until(func(): return boss.s.brk > 0.30, 2.0); if g != gen: return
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
## 見せるだけの映像。操作は取り上げない。もう動いている時は始めず、指が触れるか動き出せば、すぐ普段の画面へ戻る(battle.gd の _begin_drag と、下の unlook)
func look_at_film(k: String, f: Callable, rate := 1.6) -> void:
    if touch or not act in ["", "land"]: return
    peek = k; film(f, rate)
func unlook() -> void: if peek in ["roar", "open", "deck", "bed"] and (touch or not act in ["", "land", "hurt"]) or peek == "rise" and surf != "deck1_m": peek = ""; game_cam(3.2)
## 見上げる絵。セラの後ろの低い所から、こちらを見る顔を上に入れる
func up_shot(back := 7.4) -> Callable:
    return func(t: float):
        var me := W(); var f := face_at(); var d := (f - me) * Vector3(1, 0, 1); d = d.normalized(); var r := d.cross(Vector3.UP)
        return [me - d * (back - minf(t, 3.0) * 0.25) + Vector3.UP * 1.15 + r * 0.9, (me + d * 4.0 + Vector3.UP * 1.6).lerp(f, 0.31), 64.0]
func opening_active() -> bool:
    return peek == "open" and surf == "ground" and foes.track.hp > 0.0
func opening() -> void:
    if opt.get("intro", "1") == "0" or seen.has("open"): game_cam(99.0); peek = ""; return
    var g := gen; seen["open"] = true; peek = "open"; snd("engine", 0.7)      # 無傷の履帯を見せてから、顔。触ればすぐ動ける
    film(func(t): return [Vector3(30.2 - 0.5 * t, 2.7 + 0.35 * t, 62.5 + 0.4 * t), Vector3(18.4, 4.2 - 0.25 * t, 44.0 + 0.6 * t), 60.0], 99.0); await wait(1.8); if g != gen: return
    if peek == "open": film(up_shot(), 2.2)
    await wait(0.5); if g != gen: return
    if not opening_active(): return      # スキップ済みなら後から咆哮を始めない
    await dock_roar(0.7, 1.0, true); if g != gen: return
    boss.tw("jaw", 8.0, 0.5); eyes(0.0, 0.0)
    if peek == "open": peek = ""; still_sec = 0.0; game_cam(1.5)
## 手を離して立ち止まり、弾も来ていない時だけ、顔を見上げる。触ればすぐ戻る
func look_back(dt: float) -> void:
    unlook()
    for q in gouges + pits: q.advance(dt)
    if not brew.is_empty() and is_instance_valid(brew.n) and not brew.n.done:
        var building: Node3D = brew.n
        building.step.emit()
        if building.done: _attach_brew(building, brew.to)
    _held(dt)
    if surf == "ground": var still: bool = boss.s.snap > 0.84; map.spot("束1").on = still; map.spot("束1横").on = still      # 履帯の山が落ち着くまでは、跳び乗れない
    if touch or act != "" or over or not (surf in ["ground", "E", "C", "A"]): still_sec = 0.0
    else: still_sec += dt
    var risk := false; for q in mobs.bul: if q[0].distance_squared_to(W()) < 170.0: risk = true; break
    if peek == "" and still_sec > 1.6 and not risk: peek = "idle"; film(up_shot(), 1.4); note("peek")
    elif peek == "idle" and (still_sec == 0.0 or risk): peek = ""; game_cam(5.0); still_sec = 0.0
## 首が肩の装甲から起き上がり、機体の上を越えて舷側へ下り、進む先からこちらを向いて食らいつく。3回目は床に食い込んで動けない。
## 頭は大きくて、第2甲板の庇の下へは入れない。庇の下へはじけば届かない。通る道と構えは clash/hover.py で当たらない所を選んである
const BITE_X := 20.6
const BITE_YAW := -26.0; const BITE_PITCH := 12.0; const BITE_JAW := 14.0      # 噛みついた時の、顔の左右・上下と、あごの開き
## 首が襲う場面の、手首の置き場所。あごの先が、セラの少し手前の上に来る
func hover_tip() -> Vector3: var q: Vector3 = boss.transform.affine_inverse() * W(); return Vector3(clampf(q.x + 3.2, 21.2, 22.0), 9.5 + 2.7, clampf(q.z - 3.4, 7.0, 10.8))
func gaze_yaw() -> float: var q: Vector3 = boss.transform.affine_inverse() * W() - boss.rig.p; return clampf(rad_to_deg(atan2(q.x, q.z)), -40.0, -20.0)
func hover(pitch := 14.0) -> void: var y := lerpf(-26.0, gaze_yaw(), 0.7); boss.rig.turn(y, pitch); boss.rig.to = Rig.wrist(hover_tip(), Vector3(y, pitch, 0), boss.s.jaw)
## 首の道。[秒, 手首の場所, 顔の左右, 顔の上下]。まず沈み、真上へ鎌首をもたげ、機体の上を越えて、外側から下りてくる。
## 突き抜けないことを、実際の形で全コマ確かめてある(clash/p7.py, clash/live.py)。変えたら測り直す
const RISE := [[0.0, Vector3(0, 28.6, 37.2), 0.0, 8.0], [0.6, Vector3(0, 27.4, 36.2), 0.0, 17.0], [1.6, Vector3(0, 40.0, 31.0), 0.0, -8.0], [2.35, Vector3(5.0, 47.8, 22.0), 0.0, 8.0], [3.0, Vector3(17.5, 47.5, 14.0), -6.0, 22.0], [3.6, Vector3(26.5, 37.5, 8.0), -15.0, 32.0], [4.2, Vector3(27.0, 27.0, 4.6), -26.0, 24.0]]
const LOOM := [[0.0, Vector3(0, 28.6, 37.2), 0.0, 8.0], [0.6, Vector3(0, 27.4, 36.2), 0.0, 17.0], [1.6, Vector3(0, 40.0, 31.0), 0.0, -8.0], [2.35, Vector3(5.0, 47.8, 22.0), 12.0, 8.0], [3.05, Vector3(18.0, 47.5, 14.0), 62.0, 16.0], [3.7, Vector3(27.5, 41.0, 9.0), 116.0, 24.0], [4.4, Vector3(29.5, 33.0, 6.0), 172.0, 28.0], [5.2, Vector3(29.0, 26.4, 4.0), 212.0, 23.0]]      # 外側から第2甲板をのぞき込み、セラと目を合わせる
const HOME := [[0.0, Vector3(27.0, 27.0, 4.6), -26.0, 10.0], [1.0, Vector3(27.5, 37.0, 8.0), -18.0, 0.0], [1.7, Vector3(18.0, 47.5, 14.0), -8.0, 6.0], [2.4, Vector3(5.0, 47.8, 22.0), 0.0, 12.0], [3.2, Vector3(0, 39.5, 31.0), 0.0, 14.0], [4.0, Vector3(0, 28.6, 37.2), 0.0, 8.0]]
## 秒ごとの置き場所を、速さがつながるように結ぶ。両端では止まる。戻り値は [場所, 左右, 上下]
static func way_at(N: Array, t: float) -> Array:
    var n := N.size(); var i := 0; while i < n - 2 and t > N[i + 1][0]: i += 1
    var h: float = N[i + 1][0] - N[i][0]; var u := clampf((t - N[i][0]) / h, 0.0, 1.0); var a := 2.0 * u * u * u - 3.0 * u * u + 1.0; var b := (u * u * u - 2.0 * u * u + u) * h; var d := (u * u * u - u * u) * h; var o := []
    for k in [1, 2, 3]:
        var z = N[0][1] * 0.0 if k == 1 else 0.0; var ta = z if i == 0 else (N[i + 1][k] - N[i - 1][k]) / (N[i + 1][0] - N[i - 1][0]); var tb = z if i + 1 == n - 1 else (N[i + 2][k] - N[i][k]) / (N[i + 2][0] - N[i][0])
        o.append(N[i][k] * a + ta * b + N[i + 1][k] * (1.0 - a) + tb * d)
    return o
static func path(pts: Array, u: float) -> Vector3:
    var n := pts.size() - 1; var x := clampf(u, 0.0, 1.0) * n; var i := mini(int(x), n - 1); return (pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, n)], x - i)
func neck_up() -> void:            # 大砲塔をよけてから、装甲を開いて起き上がる
    boss.arms.aim("gun", Vector2(65.0, -6.0)); snd("winch", 1.0); boss.tweens = boss.tweens.filter(func(q): return not q.k in ["neck", "jaw", "cowl"]); boss.tw("cowl", 1.0, 0.55, "bounce", 0.15); boss.tw("sway", 0.0, 0.4); boss.s.shake = 0.4
## 首を起こして、w まで伸ばし、yaw の向きで見下ろす
func loom(w: Vector3, yaw: float, pitch: float, sec := 2.6) -> void:
    var g := gen; var rig: RefCounted = boss.rig; var j: int = rig.take(); neck_up(); await wait(0.40); if g != gen or j != rig.job: return
    if not await climb_neck(LOOM, func(): return g == gen and j == rig.job): return
    rig.f = 0.85; rig.z = 0.58; rig.idle = 1.0; rig.to = w; rig.turn(yaw, pitch)
## 首を道に沿って動かす。根元が先に動き、頭は遅れて付いてくる。起き始めと下り切りで、機体がきしむ
func climb_neck(N: Array, ok: Callable, each := Callable()) -> bool:
    var rig: RefCounted = boss.rig; rig.begin(); rig.free_(); rig.idle = 0.25; rig.f = 1.7; rig.z = 0.85; boss.tw("free", 1.0, 0.5, "io"); boss.s.watch = 0.0; var K := N.duplicate(); K[0] = [0.0, rig.p, rig.e.x, rig.e.y]; var t := 0.0; var end_: float = N[-1][0]; var said := 0
    for q in [2.2, -2.2]: fx.steam(boss.W(Vector3(q, 33, 26)), Vector3(q, 5, 0), 0.8)
    while t < end_:
        t += DT; var q := way_at(K, t); rig.to = q[0]; rig.turn(q[1], q[2]); boss.s.jaw = lerpf(boss.s.jaw, 9.0 + 5.0 * smoothstep(1.0, 2.4, t), 0.05)
        if said == 0 and t > 0.62: said = 1; snd("clank", 1.0); snd("creak", 1.0); rig.rings.append({"t": 0.0, "k": 0.8, "s": 1.0}); boss.s.shake = maxf(boss.s.shake, 0.4); for i in 6: fx.dust(boss.W(Vector3(-4.0 + i * 1.6, 28.0, 31.0)), 1.1, 3)      # 固定具が外れる
        if said == 1 and t > 0.55 * end_: said = 2; snd("drag", 0.8); snd("creak", 0.7)
        if fmod(t, 0.10) < DT and t > 0.6 and t < 2.6: fx.add_puff(boss.wat("arm", Vector3(randf_range(-1.0, 1.0), -1.3, randf_range(3.0, 15.0))), Vector3(0, -4.0, 0), 0.34, 0.9, Color("8f8578"), false, 1.3)      # 起きる首から、積もった土ぼこりが落ちる
        if each.is_valid(): each.call()
        await ticked; if not ok.call(): return false
    return true
## 高い所から見下ろしたままの咆哮
func loom_roar(k := 0.8, hold := 1.3) -> void:
    var g := gen; await Bellow.bellow(self, boss, fx, {"at": func(): return Vector3(29.0, 26.4, 4.0), "yaw": func(): return 212.0, "pitch": 22.0, "ok": func(): return g == gen, "k": k, "hold": hold, "pre": 0.75, "jaw": 42.0})
## 収まったままの咆哮。肩の装甲を逆立て、首を少しだけ起こして吠える
func dock_roar(k := 0.8, hold := 1.3, first := false) -> void:
    var g := gen; var rig: RefCounted = boss.rig; var j: int = rig.take(); boss.tweens = boss.tweens.filter(func(q): return not q.k in ["neck", "cowl", "free", "watch", "sway"]); rig.begin(first); boss.tw("free", 1.0, 0.3); boss.tw("sway", 0.0, 0.3); boss.s.watch = 0.0; boss.tw("cowl", 1.0, 0.5, "bounce", 0.12); snd("clank", 0.7)
    var yw := func() -> float: var q: Vector3 = boss.transform.affine_inverse() * W() - rig.p; return clampf(rad_to_deg(atan2(q.x, q.z)), -30.0, 30.0)
    if not await Bellow.bellow(self, boss, fx, {"at": func(): return Vector3(0, 28.6, 37.2), "yaw": yw, "pitch": 16.0, "ok": func(): return g == gen, "k": k, "hold": hold, "pre": 0.8, "m": 0.7, "jaw": 42.0, "first": first}): return
    rig.end(); boss.tw("neck", boss.DOCK, 0.8, "io"); boss.tw("free", 0.0, 0.8, "io"); boss.tw("watch", 1.0, 0.8, "io"); boss.tw("sway", 1.0, 0.5, "io", 0.8); boss.tw("cowl", 0.0, 0.55, "bounce", 0.6)
func neck_home() -> void:
    var g := gen; var t := 0.0; var rig: RefCounted = boss.rig; var j: int = rig.take(); var K := HOME.duplicate(); K[0] = [0.0, rig.p, rig.e.x, rig.e.y]; if absf(rig.e.x) > 90.0: for i in [1, 2, 3]: K[i] = [K[i][0], K[i][1], [150.0, 70.0, 14.0][i - 1], K[i][3]]
    rig.free_(); rig.idle = 0.3; rig.f = 1.5; rig.z = 0.85; snd("winch", 0.7)
    while t < 4.0: t += DT; var q := way_at(K, t); rig.to = q[0]; rig.turn(q[1], q[2]); await ticked; if g != gen or j != rig.job: return
    rig.clank(0.7); snd("slam", 0.5); fx.dust(boss.W(Vector3(0, 27.6, 31.0)), 2.0, 8); rig.end(); boss.tw("neck", boss.DOCK, 0.7, "io"); boss.tw("free", 0.0, 0.7, "io"); boss.tw("watch", 1.0, 0.7, "io"); boss.tw("sway", 1.0, 0.5, "io", 0.8); boss.tw("cowl", 0.0, 0.6, "bounce", 0.7)
## 食らいついた所から、顔の方へ引きずった溝を残す
var gouges: Array = []
func gouge(z: Vector3, deep: bool) -> void: gouge_at(boss, z, BITE_YAW, deep)
func gouge_at(to: Node3D, z: Vector3, yaw: float, deep: bool) -> void:
    var q: Node3D = brewed("gouge", to, deep, 0.0, 1.0)
    if q == null: q = Gouge.new(); q.fx = fx; to.add_child(q); q.setup(gouges.size() + gen * 5 + jumps, deep, boss.shared, 0.012 + 0.006 * (gouges.size() % 5))
    q.pull = 0.30 if not deep else 0.16; q.position = z; q.rotation.y = deg_to_rad(yaw) + randf_range(-0.10, 0.10); gouges.append(q); snd("drag", 0.8)
    if gouges.size() > 5: gouges[0].queue_free(); gouges.pop_front()
func beast() -> void:
    var g := gen; var rig: RefCounted = boss.rig; hd = "rise"; foes.head.hp = 1.0; head_goal = map.rest * Vector3(21, 16, 3); note("head rise"); say(); camset(0.9); boss.arms.st.mt_L1.on = true; boss.arms.aim("mt_L1", Vector2(150.0, -4.0)); mobs.flee()
    rig.take(); neck_up(); safe = maxf(safe, 1.2); var first := not seen.has("rise"); var t := 0.0
    if first: seen["rise"] = true; peek = "rise"; film(rise_cam, 1.6)      # 引いた絵で、頭が持ち上がって降りてくるまでを必ず見せる。跳んで着いた時は、たいてい指が触れたままなので、触っていても切らない。操作は取り上げず、その間は攻撃しない
    await wait(0.40); if g != gen: return
    # 一度沈んでから、真上へ鎌首をもたげ、機体を越えて外側から下りてくる。顔は最後にこちらを向く
    if not await climb_neck(RISE, func(): return g == gen, func(): _goal(0.12)): return
    # セラの前へ降りてくる。最後はゆっくり、行き過ぎて、戻って止まる
    hd = "hover"; rig.f = 0.85; rig.z = 0.58; rig.idle = 0.6; boss.tw("jaw", 11.0, 0.6); t = 0.0
    while t < 0.95: t += DT; hover(16.0); rig.to.y += 1.3 * smoothstep(0.0, 0.3, t); _goal(0.12); await ticked; if g != gen: return
    if peek == "rise":      # 吠える間は、頭のアップ。動いている人には、普段の画面で見せる
        if surf != "deck1_m" or touch or not act in ["", "land"]: peek = ""; game_cam(1.7)
        else: peek = "roar"; film(face_cam(), 99.0)
    note("head face"); if not await Bellow.bellow(self, boss, fx, {"at": func(): return Rig.wrist(hover_tip() + Vector3(0, 1.5, 0), Vector3(-26.0, 14.0, 0), 11.0), "yaw": func(): return lerpf(-26.0, gaze_yaw(), 0.7), "pitch": 14.0, "ok": func(): return g == gen, "k": 1.0, "hold": 1.5, "each": func(): _goal(0.1)}): return
    if peek == "roar": peek = ""; game_cam(1.7)
    rig.f = 1.05; rig.z = 0.66; rig.idle = 1.0; t = 0.0
    while t < 0.7: t += DT; hover(); _goal(0.1); await ticked; if g != gen: return
    var n := 0
    while foes.head.hp > 0.0:
        n += 1; await bite(n % 2 == 0 or n > 4, 0.95 if n < 3 else 0.85); if g != gen: return
    await topple()
## あごの関節を壊された頭が、痛みで跳ね上がり、振り回した鼻先が、こちらを狙いに回ってきた中砲台の砲身へ激突する。砲塔ごと前へ倒れ、砲身が床へ落ちて、第2甲板への橋になる。操作はずっと手元のまま
const FELL := 14.0      # 倒れた砲身の向き
func topple() -> void:
    var g := gen; var rig: RefCounted = boss.rig; hd = "back"; eyes(0.0); rig.take(); var j: int = rig.job; rig.free_(); var q0 := joint_at(-1.0); show.boom(q0, 1.5, 0.8, "wreck"); boss.burning.append(["head", 0.0, Vector3(-3.6, -1.6, 2.6), 0.5]); note("head back"); say(); camset(0.7)
    var bad := func() -> bool: return g != gen or j != rig.job
    # 1. のけぞって吠える。その間に、砲塔がセラへ向き直る
    boss.arms.st.mt_L1.rate = 165.0; boss.arms.aim("mt_L1", Vector2(FELL, -12.0)); snd("winch", 0.8); snd("roar", 1.0); snd("clank", 0.8); boss.s.shake = maxf(boss.s.shake, 0.6)
    boss.tweens = boss.tweens.filter(func(q): return q.k != "jaw"); rig.f = 1.45; rig.z = 0.5; rig.idle = 0.2; rig.kick(Vector3(11.0, 13.0, 1.5), Vector3(60.0, -170.0, 0)); var t := 0.0; var j0: float = boss.s.jaw
    while t < 0.72:
        t += DT; var x := t / 0.72; var w := sin(TAU * 1.5 * x) * (1.0 - 0.6 * x); rig.to = Vector3(30.1, 25.4 + 2.6 * x, 3.0) + Vector3(0.4, 0, 1.4) * w; rig.turn(-14.0 + 20.0 * w, lerpf(-22.0, -4.0, x), 4.0 * w); boss.s.jaw = lerpf(j0, 44.0, minf(1.0, t / 0.14)) + 2.6 * sin(t * 47.0) * (1.0 - x)
        await ticked; if bad.call(): return
    # 2. 支えを失った首が、行き過ぎて止まり、内側へ倒れ込み始める
    t = 0.0; snd("creak", 1.0); boss.arms.st.mt_L1.on = false; var y0: float = boss.s.t1yaw; var p0: float = boss.s.t1pitch
    while t < 0.42:
        t += DT; var x := smoothstep(0.0, 0.42, t); rig.to = Vector3(28.6, 28.6, 3.6); rig.turn(lerpf(-14.0, 22.0, x), lerpf(-4.0, -14.0, x), 4.0 * x); boss.s.t1yaw = lerp_angle(deg_to_rad(y0), deg_to_rad(FELL), x) * 180.0 / PI; boss.s.t1pitch = lerpf(p0, -12.0, x)
        await ticked; if bad.call(): return
    # 3. 頭の重さごと、鼻先を砲身の上へ叩きつける
    var aim_ := func(over: float) -> Vector3: return boss.at("mt_L1_b", Vector3(0.0, 1.05, 6.4)) + Vector3(0.3, over, 0.0)
    var e1 := Vector3(-66.0, 34.0, -4.0); var a: Vector3 = rig.p; var e0: Vector3 = rig.e; var j1: float = boss.s.jaw; snd("swing", 1.0); t = 0.0; clear_bore()
    while t < 0.30:
        t += DT; var u := pow(clampf(t / 0.30, 0.0, 1.0), 2.0); boss.s.jaw = lerpf(j1, 9.0, u); rig.put(a.lerp(Rig.wrist(aim_.call(0.4), e1, 9.0), u) + Vector3(1.2, 1.6, 0) * sin(PI * u) * (1.0 - u), DT); rig.e = e0.lerp(e1, minf(1.0, u * 1.15))
        await ticked; if bad.call(): return
    # 4. 激突。砲身は鼻先に押されたまま落ち、砲口が床へ食い込んで跳ねる
    var hit_: Vector3 = boss.wat("mt_L1_b", Vector3(0, 1.0, 6.0)); boss.s.shake = 1.0; snd("slam", 1.0); snd("break", 1.0); fx.shards(hit_, 24, 0.42, 11.0); fx.spark(hit_, Vector3(3.0, 5.0, 2.0), 40, 13.0); show.boom(boss.wat("mt_L1", Vector3(0, 2, 0)), 2.4, 1.0, "wreck"); boss.burn("mt_L1", 0.55); boss.burn("mt_L1_b", 0.25); note("topple"); t = 0.0
    while t < 0.17:
        t += DT; var u := pow(clampf(t / 0.17, 0.0, 1.0), 1.5); boss.s.t1pitch = lerpf(-12.0, show.GUN_DOWN.x + 1.6, u); boss.s.t1roll = lerpf(0.0, show.GUN_DOWN.y + 1.6, u); boss.apply(0.0); if u < 0.75: rig.put(Rig.wrist(aim_.call(0.4), e1, 9.0), DT)
        elif rig.rail: bounce_off(rig)
        await ticked; if bad.call(): return
    if rig.rail: bounce_off(rig)
    var end_: Vector3 = boss.wat("mt_L1_b", Vector3(0, -0.8, 12.0)); fx.dust(end_, 2.6, 16); fx.shards(end_ + Vector3.UP * 0.4, 16, 0.36, 9.0); fx.spark(end_, Vector3.UP * 3.0, 26, 11.0); snd("slam", 1.0); snd("boom", 0.6); boss.s.shake = 0.95; boss.burning.append(["mt_L1", 0.0, Vector3(-1.4, 3.2, -1.8), 0.4]); t = 0.0
    while t < 0.62:      # 砲身が跳ね、砲塔の台座が遅れてきしむ
        t += DT; var h := maxf(0.0, sin(PI * clampf(t / 0.26, 0.0, 1.0))); var h2 := maxf(0.0, sin(PI * clampf((t - 0.26) / 0.16, 0.0, 1.0))); boss.s.t1pitch = show.GUN_DOWN.x - 3.4 * h - 0.9 * h2; boss.s.t1roll = show.GUN_DOWN.y + 2.0 * exp(-7.0 * t) * cos(t * 24.0)
        if t - DT < 0.26 and t >= 0.26: snd("clank", 0.9); boss.s.shake = maxf(boss.s.shake, 0.35); fx.dust(end_, 1.4, 6)
        await ticked; if g != gen: return
    # 5. 橋が落ち着いた。砲口へ案内し、頭は来た道を戻って収まる
    boss.s.t1pitch = show.GUN_DOWN.x; boss.s.t1roll = show.GUN_DOWN.y; boss.s.t1yaw = FELL; boss.apply(0.0); map.gun_down(boss); hd = "done"; camset(1.1); say(); go_at = boss.wat("mt_L1_b", Vector3(0, 0, 13.2)); go_at.y = W().y; way_out()
    if j == rig.job: boss.tw("jaw", 8.0, 0.8); neck_home(); await wait(3.4); if g != gen: return
    snd("drag", 0.5); boss.arms.aim("gun", Vector2(0.0, -8.0))
func bounce_off(rig: RefCounted) -> void: rig.free_(); rig.f = 0.95; rig.z = 0.5; rig.idle = 0.3; rig.to = Vector3(29.0, 25.5, 4.6); rig.kick(Vector3(9.0, 9.0, 1.0), Vector3(40.0, -90.0, 30.0)); rig.turn(-34.0, 16.0); rig.clank(1.0)
func way_out() -> void: var g := gen; await until(func(): return surf != "deck1_m", 9999.0); if g == gen: go_at = Vector3.INF
## 砲身の落ちる所にいる時だけ、寸前に横へ跳びのく。ダメージは無い
func clear_bore() -> void:
    var o: Vector3 = boss.at("mt_L1_b"); var f := Basis(Vector3.UP, deg_to_rad(FELL)) * Basis(Vector3.RIGHT, deg_to_rad(show.GUN_DOWN.x)) * Vector3.BACK; var a := Map.xz(boss.W(o + f * 6.4)); var e := Map.xz(boss.W(o + f * 13.4)); var p := Map.xz(W()); var c := Geometry2D.get_closest_point_to_segment(p, a, e)
    if surf != "deck1_m" or p.distance_to(c) > 2.1: return
    var x := (e - a).normalized().orthogonal(); var s := signf((p - c).dot(x)); if s == 0.0: s = 1.0
    if not map.inside("deck1_m", c + x * s * 2.3): s = -s
    quit_act(); step_go(Vector3(x.x, 0, x.y) * s)
## 吠える頭のアップ。通路の低い所から見上げ、カメラはほぼ動かさず、頭の動きの大きさを画面いっぱいに見せる
func face_cam() -> Callable:
    var iv: Transform3D = boss.transform.affine_inverse(); var h0: Vector3 = iv * boss.wat("head", Vector3(0, -0.6, 3.6)); var st := [h0]
    return func(t: float):
        var h: Vector3 = boss.transform.affine_inverse() * boss.wat("head", Vector3(0, -0.6, 3.6)); st[0] = (st[0] as Vector3).lerp(h, 0.12); var u := smoothstep(0.0, 3.2, t)
        return [boss.W(Vector3(lerpf(20.4, 20.0, u), 11.3, h0.z + lerpf(17.6, 15.6, u))), boss.W((st[0] as Vector3) + Vector3(-0.4, -0.9, 0)), 52.0]
func rise_cam(t: float) -> Array:
    var w := W(); var u := smoothstep(2.9, 4.9, t); var h: Vector3 = boss.wat("head", Vector3(0, 0, 3)); return [boss.W(Vector3(46.0 - t, 23, 58.0 - t)).lerp(w + boss.transform.basis * Vector3(9.5, 5.5, 17.0), u), h.lerp(boss.W(Vector3(5, 30, 20)), 0.26).lerp(w.lerp(h, 0.56), u), lerpf(60.0, 66.0, u)]
## あごの関節の、いまの場所。s=-1 は頭の右、1 は左
func joint_at(s_: float, out_ := 3.9) -> Vector3: return boss.wat("head", Vector3(out_ * s_, -1.6, 2.6))
## 斬る所。あごの関節の下の縁。前にいる時は、関節からあごの横を通って前の角までの間で、セラに近い所
func hinge(s_: float, bone := false) -> Vector3:
    var a: Vector3 = boss.wat("jaw", Vector3(3.3 * s_, -1.02, 2.45)) if bone else boss.wat("head", Vector3(3.8 * s_, -2.3, 2.7)); var e: Vector3 = boss.wat("jaw", Vector3(3.1 * s_, -1.2, 6.2)); var w := W(); var q := Geometry2D.get_closest_point_to_segment(Map.xz(w), Map.xz(a), Map.xz(e)); var l := Map.xz(a).distance_to(Map.xz(e))
    return Vector3(q.x, clampf(lerpf(a.y, e.y, q.distance_to(Map.xz(a)) / maxf(l, 0.01)), w.y + 0.9, w.y + 2.6), q.y)
## 噛みつき。身を引いて口を開け、いちばん開いた口で飛び込み、床に触れてから閉じる
func bite(deep: bool, tell: float) -> void:
    var g := gen; var rig: RefCounted = boss.rig; var t := 0.0; hd = "hover"; eyes(0.0); boss.tw("jaw", 11.0, 0.35); rig.free_(); rig.f = 1.05; rig.z = 0.66; rig.idle = 1.0
    # 穴の縁は甲板の横幅だけで決まる。狙いを決める前の待ち時間も組み立てに使う。
    soon(deep, boss, BITE_YAW, 21.0 - BITE_X if deep else 0.0)
    while t < 0.55: t += DT; hover(); _goal(0.1); await ticked; if g != gen: return
    # 1. 狙いを決めて、首を縮める。顔はセラを見たまま、口は後半でじわじわ開く
    var iv: Transform3D = boss.transform.affine_inverse(); var me: Vector3 = iv * W(); var z := Vector3(BITE_X, 9.5, clampf(me.z, 10.8, 14.0)); hd_c = map.rest * z; hd_u = Vector3(sin(deg_to_rad(-BITE_YAW)), 0, -cos(deg_to_rad(BITE_YAW)))
    fx.warn(boss.W(z), 3.4, tell + 0.16, true); show.rev(tell); snd("lock", 0.7); eyes(1.0); note("bite"); t = 0.0; rig.f = 1.15; rig.z = 0.7; var from: Vector3 = Rig.wrist(hover_tip(), Vector3(BITE_YAW, 14, 0), 11.0); boss.tw("jaw", 20.0, tell * 0.45, "io"); boss.tw("jaw", 40.0, tell * 0.40, "out", tell * 0.45)
    while t < tell:
        # 溜めで引き切っただけの減速は衝撃に数えない。着弾時の反動は別に出す。
        rig.peak = 0.0
        t += DT; var u := smoothstep(0.0, tell * 0.62, t); rig.idle = 1.0 - 0.9 * u; rig.to = from + Vector3(1.8, 4.6, maxf(-3.0, 0.2 - from.z)) * u + Vector3(0.10 * sin(t * 57.0), 0.07 * sin(t * 71.0), 0) * smoothstep(0.5, 1.0, t / tell); rig.turn(BITE_YAW, lerpf(14.0, 25.0, u)); _goal(0.06)
        await ticked; if g != gen: return
    # 2. 飛び込む。始めは重く、床に近いほど速い。口は触れる直前がいちばん大きい
    hd = "bite"; snd("swing", 1.0); var a: Vector3 = rig.p; var e0: Vector3 = rig.e; var dig := 1.55 if deep else 0.5; var e1 := Vector3(BITE_YAW, BITE_PITCH, 0); var to := Rig.wrist(z - Vector3(0, dig, 0), e1, BITE_JAW); boss.tw("jaw", 47.0, 0.14, "out")
    var open_face := Vector3(BITE_YAW, 4.0, 0)
    var over := Rig.wrist(z + Vector3(0, 0.3, -0.5), open_face, 47.0)
    # 60Hzで従来どおり13コマ後に着弾。最後の2コマが同じ位置にならないよう全区間に配分する。
    var dive_steps := maxi(1, roundi(13.0 * STEP / DT))
    for i in range(1, dive_steps + 1):
        var u := pow(float(i) / dive_steps, 2.1)
        rig.put_pose(a.lerp(over, u) + Vector3(0, 0.9 * sin(PI * u), 0), e0.lerp(open_face, u), DT)
        await ticked; if g != gen: return
    # 3. 下あごが床へもぐり、上の牙が落ちて、噛み合う
    boss.s.shake = 0.45; snd("slam", 1.0); fx.slam(hd_c, 3.4); fx.shards(hd_c + Vector3.UP * 0.4, 10, 0.32, 10.0); blow(hd_c, 3.4); boss.tw("jaw", BITE_JAW, 0.11, "in"); a = rig.p; t = 0.0
    if deep: crater(z)
    else: gouge(z, false)
    while t < 0.13:
        t += DT
        var u := 1.0 - pow(1.0 - clampf(t / 0.13, 0, 1), 2.0)
        rig.put_pose(a.lerp(to, u), open_face.lerp(e1, u), DT)
        await ticked; if g != gen: return
    snd("clank", 1.0); rig.v = Vector3.ZERO; rig.ev = Vector3.ZERO; rig.clank(1.0 if deep else 0.7)
    if deep: await stuck_in(to, e1); return
    # 浅い時: 床板をくわえて引きはがし、首を振って放り投げる
    t = 0.0; snd("drag", 0.8)
    while t < 0.32: t += DT; rig.put(to + Vector3(0.34, 0.05, -0.94) * 1.3 * smoothstep(0.0, 0.32, t), DT); rig.e = e1 + Vector3(2.5 * sin(t * 50.0), 0, 0); await ticked; if g != gen: return
    hd = "hover"; rig.free_(); rig.idle = 0.5; rig.f = 1.2; rig.z = 0.55; rig.kick(Vector3(0, 9, -5), Vector3(0, -70, 0)); var pl := bitten(); t = 0.0
    while t < 0.62:
        t += DT; hover(8.0); rig.turn(-12.0 + 17.0 * sin(t * 13.0), 6.0); if t > 0.34 and pl != null and pl.get_meta("held"): pl.set_meta("held", false); pl.set_meta("v", boss.transform.basis * Vector3(9, 5, 1.5))
        if t > 0.34: boss.s.jaw = move_toward(boss.s.jaw, 30.0, DT * 160.0)
        await ticked; if g != gen: return
## 食い込んで抜けない。引いては緩むのをくり返し、最後に床ごと引き抜く
func stuck_in(to: Vector3, e1: Vector3) -> void:
    var g := gen; var rig: RefCounted = boss.rig; var t := 0.0; hd = "stuck"; note("stuck"); say(); camset(0.5); var pulls := [0.75, 1.55, 2.25, 2.85, 3.3]; var k := 0; var u := 0.0; var pull := 0.0
    while t < 3.7 and foes.head.hp > 0.0:
        t += DT
        if k < pulls.size() and t > pulls[k]: k += 1; pull = 1.0; snd("creak", 0.7); snd("drag", 0.5); boss.s.shake = maxf(boss.s.shake, 0.16); rig.clank(0.35); fx.dust(hd_c, 1.6, 4)
        pull = maxf(0.0, pull - DT * 2.4); u = lerpf(u, sin(PI * minf(1.0, pull * 1.3)) if pull > 0.0 else 0.0, 1.0 - exp(-16.0 * DT)); var deepk := 0.5 + 0.13 * k
        rig.put(to + Vector3(0.10, 0.52 * deepk, -0.40 * deepk) * u + Vector3(0, 0.05 * sin(t * 2.6), 0), DT); rig.e = e1 + Vector3(3.2 * u * (1 if k % 2 == 0 else -1), -5.5 * u * deepk + 0.7 * sin(t * 2.6 - 0.5), 1.4 * u * (1 if k % 2 == 0 else -1)); boss.s.jaw = BITE_JAW + 3.5 * u
        if not pits.is_empty(): pits[-1].pull = u * deepk
        _goal(0.05); await ticked; if g != gen: return
    if act == "strike" and foes.head.hp > 0.0: await until(func(): return act != "strike", 0.8); if g != gen: return
    # 抜ける。床板を跳ね上げ、勢いで行き過ぎる
    if not pits.is_empty(): pits[-1].burst()
    snd("break", 0.7); fx.shards(hd_c + Vector3.UP * 0.5, 14, 0.4, 9.0); fx.dust(hd_c, 2.4, 10); boss.s.shake = maxf(boss.s.shake, 0.4); rig.free_(); rig.idle = 0.5; rig.f = 1.1; rig.z = 0.5; rig.kick(Vector3(1.0, 15.0, -7.0), Vector3(0, -120, 0)); boss.tw("jaw", 26.0, 0.12, "out"); boss.tw("jaw", 11.0, 0.5, "io", 0.3); hd = "hover"; camset(0.7); t = 0.0
    while t < 0.7 and foes.head.hp > 0.0: t += DT; hover(8.0); rig.turn(-12.0 + 13.0 * sin(t * 15.0) * (1.0 - t), 8.0); await ticked; if g != gen: return      # 頭を振って、かけらを払う
var pits: Array = []
func crater(z: Vector3) -> void: crater_at(boss, z, BITE_YAW, 21.0 - z.x, 1.0)
func crater_at(to: Node3D, z: Vector3, yaw: float, edge: float, sx: float) -> void:
    var q: Node3D = brewed("crater", to, true, edge, sx)
    if q == null: q = Crater.new(); q.fx = fx; to.add_child(q); q.dig(gen * 5 + jumps + pits.size() + int(T * 3.0), boss.shared, edge, deg_to_rad(yaw), 1.0, sx, to == boss.parts.bed)
    q.position = z; q.rotation.y = deg_to_rad(yaw); pits.append(q); q.add_to_group("mega_pit")
    if pits.size() > 2: pits[0].queue_free(); pits.pop_front()
## 組み立て中は輪郭と透過の監視対象から外す。完成した一式だけを重機に付け、着弾まで隠す。
const Crater := preload("res://mega/crater.gd"); const Gouge := preload("res://mega/gouge.gd")
var brew := {}
var ready_plate: Node3D
func brew_off() -> void:
    if not brew.is_empty() and is_instance_valid(brew.n): brew.n.queue_free()
    if is_instance_valid(ready_plate): ready_plate.queue_free()
    ready_plate = null
    brew = {}
func soon(deep: bool, to: Node3D, yaw := 0.0, edge := 0.0, sx := 1.0) -> void:
    brew_off(); var q: Node3D = (Crater if deep else Gouge).new(); q.fx = fx; q.slow = true; q.visible = false; fx.add_child(q); brew = {"n": q, "k": "crater" if deep else "gouge", "to": to, "deep": deep, "edge": edge, "sx": sx}
    if deep: q.dig(gen * 5 + jumps + pits.size() + int(T * 3.0), boss.shared, edge, deg_to_rad(yaw), 1.0, sx, to == boss.parts.bed)
    else: q.setup(gouges.size() + gen * 5 + jumps, false, boss.shared, 0.012 + 0.006 * (gouges.size() % 5))
    if not deep and to == boss:
        ready_plate = Crater.plate(boss.shared)
        ready_plate.visible = false
        fx.add_child(ready_plate)
func _attach_brew(q: Node3D, to: Node3D) -> void:
    q.reparent(to, false)
    if is_instance_valid(ready_plate): ready_plate.reparent(boss.parts.jaw, false)
func brewed(k: String, to: Node3D, deep: bool, edge: float, sx: float) -> Node3D:
    if brew.is_empty() or not is_instance_valid(brew.n) or brew.k != k or brew.to != to or brew.deep != deep or absf(brew.edge - edge) > 0.05 or brew.sx != sx: return null
    var q: Node3D = brew.n; brew = {}
    if not q.done: q.slow = false; q.step.emit()      # 間に合わなかった分は、ここで作りきる
    if q.get_parent() != to: _attach_brew(q, to)
    q.visible = true; return q
## くわえて引きはがした床板
func bitten() -> Node3D:
    var q := ready_plate
    ready_plate = null
    if not is_instance_valid(q):
        q = Crater.plate(boss.shared)
        boss.parts.jaw.add_child(q)
    q.visible = true
    q.position = Vector3(0.6, 0.0, 6.6); q.rotation = Vector3(-0.35, 0.3, 0.2); q.set_meta("held", true); q.set_meta("t", 0.0); held.append(q); return q
var held: Array = []
func _held(dt: float) -> void:
    for q in held:
        if q.get_meta("held"): continue
        if q.get_parent() != fx: var x: Transform3D = q.global_transform; q.get_parent().remove_child(q); fx.add_child(q); q.global_transform = x
        var v: Vector3 = q.get_meta("v") + Vector3.DOWN * 16.0 * dt; q.set_meta("v", v); q.position += v * dt; q.rotate(Vector3(0.4, 0.3, 0.85).normalized(), 7.0 * dt); q.set_meta("t", q.get_meta("t") + dt)
        if q.get_meta("t") > 2.2: q.queue_free()
    held = held.filter(func(q): return not q.is_queued_for_deletion())
func _goal(k: float) -> void: head_goal = head_goal.lerp(boss.wat("head", Vector3(0, 0, 4.0)), k)
func cam_keep(p: Vector3) -> Vector3:
    if surf != "deck1_m" or not hd in ["rise", "hover", "bite", "stuck", "back"]: return p
    var q: Vector3 = boss.transform.affine_inverse() * p; q.x = maxf(q.x, lerpf(17.3, 18.6, wide)); q.z = lerpf(q.z, (boss.transform.affine_inverse() * W()).z + 13.0, wide); return boss.transform * q
## 首の場面: セラの足元を画面の下端近くに必ず残し、余った分を顔へ振る
func cam_aim(p: Vector3, me: Vector3, a: Vector3) -> Vector3:
    if surf == "deck1_m" and hd == "back":      # セラを画面の下に残したまま見上げて、砲塔が倒れてくるまでを入れる
        var u := me - p; var w: Vector3 = goal() - p; var yb := atan2(u.x, u.z); yb += clampf(wrapf(atan2(w.x, w.z) - yb, -PI, PI) * 0.8, -0.27, 0.27); var pb := atan2(u.y, Vector2(u.x, u.z).length()) + deg_to_rad(25.0)
        return p + Vector3(sin(yb) * cos(pb), sin(pb), cos(yb) * cos(pb)) * 12.0
    if surf != "deck1_m" or not hd in ["rise", "hover", "bite", "stuck"]: return a
    var d := me - p; var h := head_goal - p; var y0 := atan2(d.x, d.z); var off := clampf(wrapf(atan2(h.x, h.z) - y0, -PI, PI) * lerpf(0.5, 0.40, wide), -0.19 - 0.12 * wide, 0.19 + 0.12 * wide); var y := y0 + off; var pit := atan2(d.y, Vector2(d.x, d.z).length()) + deg_to_rad(23.5 + 4.5 * wide)
    return p + Vector3(sin(y) * cos(pit), sin(pit), cos(y) * cos(pit)) * 12.0
## 登り切った所を、外から首が見下ろす
func ending() -> void:
    var g := gen; peek = "end"; var sec := T - t_start; loom(Vector3(29.0, 26.4, 4.0), 212.0, 23.0); await wait(0.5); if g != gen: return
    await wait(1.9); if g != gen: return
    film(func(t): return [boss.W(Vector3(11.75, 17.4, -11.0 + minf(t, 4.0) * 0.2)), boss.W(Vector3(16.3, 18.3 + 3.0 * (1.0 - smoothstep(1.2, 2.8, t)), -2.4)), 64.0], 1.3); await wait(3.0); if g != gen: return
    note("end face"); await loom_roar(0.8); if g != gen: return
    boss.tw("jaw", 14.0, 0.6); big = "ここまで登れた"; big2 = ""; at = 0.0; hud.result = [sec, jumps, hurts, mobs.kills]
