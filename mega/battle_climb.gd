extends "res://mega/play.gd"
## 登り道の進行。指・画面・体力・EN・盾・武器・攻撃は、本編の戦闘(battle.gd → scripts/main.gd)がそのまま受け持つ。
## ここが持つのは、面の高さ、規定の場所での跳び移り、重機と小型機の動き、カメラの構図だけ。
const Guide = preload("res://mega/guide.gd")
const Profile = preload("res://scripts/sera_display_profile.gd")
const HP := {"track": 70.0, "sg9": 24.0, "head": 50.0, "strut": 60.0, "brake": 8.0, "sg2": 24.0, "horn": 50.0, "face": 80.0, "raw": 140.0, "warden": 520.0, "core": 200.0}      # 標準の剣は1連撃で50
## 調整は出撃ごとの複製にだけ適用し、部位ゲージと全体の残量にも同じ値を使う。
var durability := HP.duplicate()
const HURT := {"mob": 8.0, "sg9": 14.0, "head": 48.0}
var m: Node3D; var live := false; var placed := Vector3.ZERO; var leap := {}; var land_t := -1.0; var later: Array = []; var view := Transform3D(); var swept := -1; var hint_t := 0.0; var by := "sg9"; var slow := 0.0

func _ready() -> void: pass
func _physics_process(_d: float) -> void: pass
func _input(_e: InputEvent) -> void: pass
func setup(main: Node3D, args: Dictionary) -> void:
    m = main; opt.merge({"mobs": "2", "sun": "1", "sunres": "640"}, true); opt.merge(args, true); player = m.player; rig = m.rig; cam = m.camera; stage = m.battle_stage; burst = m.hit_burst; trail = m.sword_trail; air = m.air
    shade = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(76, 116); shade.mesh = pm; var sm := ShaderMaterial.new(); sm.shader = load("res://mega/ground_shade.gdshader"); shade.material_override = sm; shade.set_meta("sera_no_view_edges", true); world.add_child(shade)
    # 荷台の材質を作る前に光源の変数を登録する。OFFでは影用カメラも作らない。
    sun_map = load("res://mega/sun.gd").new(int(opt.sunres), main.battle_lighting)
    sun_map.on = main.battle_lighting and opt.sun == "1"
    fx = Fx.new(); boss = Boss.new(); boss.fx = fx; fx.set_meta("sera_no_view_edges", true)
    world.add_child(boss); world.add_child(fx)
    boss.setup(true); boss.arms.solids()
    add_child(sun_map)
    boss.sun = sun_map
    sun_map.cast(boss)
    sun_map.watch(["head", "jaw", "arm", "boom"].map(func(k): return boss.parts.get(k)))
    fx.ground = func(p: Vector3) -> float: var iv: Transform3D = boss.transform.affine_inverse(); var a: Vector3 = iv * p; var h: Dictionary = boss.arms.ray(a, a + Vector3.DOWN * 34.0, ["head", "jaw", "horn", "eye", "arm", "boom"]); return boss.W(h.p).y if not h.is_empty() else maxf(p.y - 34.0, 0.0)
    mark = MeshInstance3D.new(); var mp := PlaneMesh.new(); mp.size = Vector2(2.4, 2.4); mark.mesh = mp; var mm := ShaderMaterial.new(); mm.shader = load("res://mega/ground_shade.gdshader")
    mm.set_shader_parameter("half_size", Vector2(6.2, 6.2)); mm.set_shader_parameter("pad", Vector2(0.4, 0.4)); mm.set_shader_parameter("strength", 0.5); mark.material_override = mm; mark.set_meta("sera_no_view_edges", true); lean.add_child(mark)
    show = load("res://mega/guard_moves.gd").new(); show.c = self; show.b = boss; show.fx = fx; add_child(show); boss.snd = snd
    fx.me = W
    marks3 = load("res://mega/marks.gd").new(); world.add_child(marks3)
    mobs = load("res://mega/mobs.gd").new(); mobs.c = self; mobs.b = boss; mobs.fx = fx; world.add_child(mobs); mobs.setup(); mobs.level = int(opt.mobs)
    sound = load("res://mega/play_sound.gd").new(); add_child(sound)
    lock = func(): return Vector3(18, 5, 44)
    reset(); running = true; boss.advance(DT); place(); aims(); _camera(DT); view = cam.global_transform; wear_view()
    var kit := preload("res://mega/mega_kit.gd"); kit.fetch("res://mega/guardian.glb"); preload("res://mega/heartstone.gd").map(); for i in 6: preload("res://mega/guardian.gd").study(i, kit.early["res://mega/guardian.glb"].parts["shield%d" % i].mesh)
    var jet: Array = ["back_thruster", "back_thruster_trail"].map(func(k): var q := ShaderMaterial.new(); q.shader = load("res://shaders/%s.gdshader" % k); return [q, false])      # 初めて跳んだ瞬間に、噴射の塗りの組み立てで止まらないように
    kit.warm(cam, [preload("res://mega/crater.gd").PITSH, preload("res://mega/sweep.gd").SH, preload("res://mega/quake.gd").SHADE, preload("res://mega/quake.gd").CREST, Fx.DARK], fx.floor_paints() + jet + [[boss.mats.in_arm0, true, boss.parts.u_cable.mesh]], sun_map.cam)
    # 後で出てくる部品(内部、壊れた顔、骨格など)を、戦いが始まる前に1度描いておく
    var later := boss.find_children("*", "GeometryInstance3D", true, false).filter(func(q): return not q.is_visible_in_tree()); var ghost := []
    for k in kit.early: var gm := kit.material("GUARD"); for q in kit.early[k].parts.values(): if q is MeshInstance3D: var e := MeshInstance3D.new(); e.mesh = q.mesh; e.material_override = gm; ghost.append(e)      # ガーディアンは、まだ場面に入っていないので写しで
    kit.peek(cam, later + ghost, sun_map.cam); for e in ghost: e.free()
    # 1コマが長引いた時に、遅れを取り戻そうと計算を8回まで重ねると、その計算でさらに遅れる。3回までにする(毎秒20コマまでは、戦いの速さは変わらない)
    steps_ = Engine.max_physics_steps_per_frame; Engine.max_physics_steps_per_frame = mini(steps_, 3)
var steps_ := 8
func _exit_tree() -> void: preload("res://mega/mega_kit.gd").drop(); Engine.max_physics_steps_per_frame = steps_; Engine.remove_meta("sera_place")
func say() -> void: super.say(); hint_t = 7.0
const TRAVEL_SPEED := 0.9
func reset() -> void:
    boss.ground_travel = 0.0
    stage.ground_scroll = 0.0
    if sound != null: sound.reset_actions()
    super.reset()
    if opening_active(): mobs.draw_all()

func snd(n: String, v := 1.0, delay := 0.0) -> void:
    if n.begins_with("mob_") and delay <= 0.0 and sound != null:
        sound.queue_action(n, v)
        return
    if log_snd.size() < 60: super.snd(n, v, delay)

# ---- 本編の状態を、台本や敵が見る言葉へ写す
func read_act() -> void:
    touch = m.gesture_active; loc = m.pointer_location; org = m.pointer_origin
    if not leap.is_empty(): act = "leap"
    elif land_t >= 0.0: act = "land"
    elif m.damage_reaction_active: act = "hurt"
    elif m.guard_active: act = "guard"
    elif m.step_active: act = "step"
    elif m.combat_state == m.CombatState.STRIKE or m.combat_state == m.CombatState.BASH or m.back_somersault_active: act = "strike"
    elif m.combat_state != m.CombatState.IDLE: act = "dash"
    else: act = "run" if m.direction_input.length_squared() > 0.000001 else ""
func quit_act() -> void: if m != null: m.stop_attack()
func step_go(u: Vector3) -> void: m.plain_step(to_screen(u))
func to_screen(u: Vector3) -> Vector2: var z := -cam.global_basis.z; var f := (z * Vector3(1, 0, 1)).normalized(); return Vector2(u.dot(f.cross(Vector3.UP)), -u.dot(f)).normalized()
func on_boss() -> bool: return map.S[surf].boss

# ---- 1コマ。before → 本編の1コマ → after
func place() -> void:
    var w := W(); world.position.y = -w.y; height = w.y; player.position = Vector3(w.x, player.position.y, w.z); placed = player.position
func before(dt: float) -> void:
    lean.transform = Transform3D.IDENTITY; read_act()
    if live and m.hit_stop_remaining <= 0.0:
        T += dt; tick_n += 1; at += dt; ticked.emit()
        for q in ctw:
            q.t += dt
            if q.a == null: q.a = cs[q.k]
            cs[q.k] = lerp(q.a, q.b, smoothstep(0.0, 1.0, clampf(q.t / q.d, 0, 1)))
        ctw = ctw.filter(func(q): return q.t < q.d)
        # 履帯と地面と自機に同じ移動量を使う。破壊時の退避先と登り口は重機基準のまま。
        if surf == "ground" and foes.track.hp > 0.0 and not over and not quiet():
            var distance := TRAVEL_SPEED * dt
            boss.ground_travel += distance
            stage.ground_scroll = fposmod(boss.ground_travel, stage.TILE)
            P.z -= distance
        boss.aim_at = W() + Vector3.UP; boss.advance(dt)
    place()
func after(dt: float) -> void:
    var d := player.position - placed; d.y = 0.0; read_act(); var go_on: bool = live and m.hit_stop_remaining <= 0.0
    if not leap.is_empty(): leap_on(dt)
    else:
        slope = map.slope(surf)
        if act == "run" and d.length() > 0.0001: var u := d.normalized(); var r := slope.x * u.x + slope.y * u.z; d /= sqrt(1.0 + r * r)
        P += d; keep()
    if land_t >= 0.0: land_t += dt
    place(); aims(); turn(dt)
    if go_on:
        for f in later: f.call()
        later.clear(); hint_t = maxf(0.0, hint_t - dt); title_t += dt
        look_back(dt); frame_head(dt); near = map.find(surf, Map.xz(P), Vector2.ZERO, 9.0) if leap.is_empty() else {}; ready_ = near if not near.is_empty() and near.dist <= Map.DEPTH else {}
        if quiet() or surf == "conv": near = {}      # ベルトの上縁は、近づけば自動で飛び込む
        if act in ["hurt", "strike", "dash"] or over or quiet(): ready_ = {}
        if not near.is_empty(): marks3.ta = map.skin(surf); marks3.tb = map.skin(near.spot.to)
        marks3.advance(dt, near, ready_, P, map, surf)
        # 開幕は出現・射撃タイマーも進めない。タップで peek が外れたフレームから通常進行。
        if not opening_active():
            enemies(dt)
            mobs.hold = over or quiet() or peek in ["end", "over"] or hd in ["rise", "hover", "bite", "stuck"]
            mobs.advance(dt)
            cut_mobs()
        fx.advance(dt)
        shade.position = Vector3(boss.position.x, 0.03, boss.position.z)
    if go_on or not live: _camera(dt); view = cam.global_transform
    boss.deck_focus(live and surf == "deck1_m" and leap.is_empty() and hd in ["rise", "hover", "bite", "stuck"])
    boss.unseen(surf if live and leap.is_empty() and shot_w <= 0.0 and Profile.get_battle_fov() <= Profile.BATTLE_FOV_DEFAULT else "")      # 映らない部品の一覧は標準の視野角で調べた物。広げている時は全部描く
    wear_view()
func quiet() -> bool: return false      # 演出の間。敵も目印も止める
func foot_line() -> float: return FOOT - 0.03 * Profile.get_battle_rise()      # 左上の「上下」で選んだ高さ
func wear_view() -> void: cam.fov = Profile.vertical_fov(shot_fov(), cam.get_viewport().get_visible_rect().size)
func shot_fov() -> float: var e: float = Profile.battle_fov_for(cs.fov); return lerpf(e, shot.call.call(T - float(shot.t))[2], smoothstep(0.0, 1.0, shot_w)) if shot_w > 0.0 and not shot.is_empty() else e
## 面から出さない。置いてある物と縁は硬く止め、動く物(砲身・頭)に押された時だけ滑らせて出す
func keep() -> void:
    var a := Map.xz(P); var q: Vector2 = map.fit(surf, a); var e: Vector2 = map.fit(surf, q, blocks()); var d := e - q
    if d.length() > 0.12: e = q + d.normalized() * maxf(0.12, d.length() * 0.25)
    P = Vector3(e.x, map.height(surf, e), e.y)
## 同じ足場で目標の横をかすめた時だけ、背後でも近ければ狙える。
## 少し離れるまでは保持する。次の足場に見えている砲台は従来どおり。
func _past_lock_point(id: String, offset: Vector3, forward: Vector3, previous: String) -> bool:
    if offset.dot(forward) >= -1.5:
        return false
    var radius := 2.65 if id == previous else 2.35
    return foes[id].surf != surf or offset.length_squared() > radius * radius

## 狙う所と、カメラが向く所
func aims() -> void:
    var previous := foe
    foe = ""
    for k in foes: if foes[k].hp > 0.0 and not (k == "sg9" and foes.track.hp > 0.0) and (foes[k].surf == surf or (k == "sg9" and surf in ["ground", "E", "C", "A"])): foe = k
    if foe != "":
        var offset: Vector3 = foes[foe].aim.call() - W()
        if _past_lock_point(foe, offset.slide(Vector3.UP), Vector3(sin(cyaw), 0, cos(cyaw)), previous):
            foe = ""
    lock_on = foe != ""; lock = foes[foe].aim if foe != "" else goal; cam_at = goal
func can_hit(id: String) -> bool: return can_reach() or (id != "" and foes.has(id) and foes[id].surf == surf and (id != "head" or hd == "stuck"))
func can_reach() -> bool: return foe != "" and foes[foe].surf == surf and (foe != "head" or hd == "stuck")
func frame_head(dt: float) -> void:
    if hd == "back": wide = lerpf(wide, 0.7, 1.0 - exp(-3.0 * dt)); cs.r = lerpf(9.2, 13.4, wide); cs.h = lerpf(3.2, 3.6, wide); cs.fov = lerpf(61.0, 66.0, wide)
    elif hd in ["hover", "bite", "stuck"]: var k := smoothstep(17.4, 15.2, (boss.transform.affine_inverse() * W()).x); wide = lerpf(wide, k, 1.0 - exp(-3.0 * dt)); cs.r = lerpf(9.2, 13.4, wide); cs.h = lerpf(3.2, 3.6, wide); cs.fov = lerpf(61.0, 66.0, wide)
    elif wide > 0.0: wide = maxf(0.0, wide - dt * 1.5); cs.fov = lerpf(61.0, 66.0, wide)
## 狙いが替わった時に、体の向きが1コマで跳ばないようにする
func turn(dt: float) -> void:
    var z := -player.global_basis.z; var to := atan2(z.x, z.z); var k := 12.0
    if not leap.is_empty(): to = atan2(face.x, face.z); k = 26.0
    elif act in ["strike", "dash"]: k = 30.0
    bodyyaw = lerp_angle(bodyyaw, to, 1.0 - exp(-k * dt)); player.global_basis = Basis.looking_at(Vector3(sin(bodyyaw), 0, cos(bodyyaw)), Vector3.UP)

# ---- 規定の場所での跳び移り
func leap_for(s: Vector2, u: Vector3) -> Dictionary:
    if over or not live: return {}
    var f: Dictionary = map.find(surf, Map.xz(P), Map.xz(u))
    if f.is_empty():               # 段差は画面では上に見えるので、画面の向きでも確かめる
        var g: Dictionary = map.find(surf, Map.xz(P)); if not g.is_empty():
            var up_ := Vector3.UP * world.position.y; var a := cam.unproject_position(W() + up_); var b := cam.unproject_position(map.skin(g.spot.to) * (g.land as Vector3) + up_)
            if rad_to_deg(absf(s.angle_to(b - a))) <= 40.0: f = g
    return f
func leap_begin(f: Dictionary) -> void:
    face = ((f.land - P) * Vector3(1, 0, 1)).normalized(); jumps += 1; Guide.flicked(); note("leap", f.spot.name); snd("step", 0.9)
    var w := W(); surf = f.spot.to; P = _to_p(w); leap = {"a": P, "b": f.land, "k": Map.arc(P, f.land, f.spot.h), "t": 0.0}; land_t = -1.0; if f.spot.sec > 0.0: leap.k.sec = f.spot.sec; leap.k.h = f.spot.h
func leap_on(dt: float) -> void:
    leap.t += dt; var f := clampf(leap.t / leap.k.sec, 0, 1); slope = map.slope(surf) * smoothstep(0.7, 1.0, f); P = Map.on_arc(leap.a, leap.b, leap.k.h, f)
    if f >= 1.0: P = leap.b; leap = {}; land_t = 0.0; snd("foot", 0.9); fx.dust(P, 0.9, 6); face = Vector3.ZERO; note("on", surf); m.leap_done(); landed()
func leap_f() -> float: return clampf(leap.t / leap.k.sec, 0, 1) if not leap.is_empty() else 1.0

# ---- 当てる・当たる
## 刃が通る時に、まわりの小型機も壊れる
func cut_mobs() -> void:
    var on_: bool = act == "strike" and float(rig.call("get_clip_time")) > 0.12
    var key_: int = int(m.combat_state) * 10 + int(m.strike_index) if on_ else -1
    if on_ and key_ != swept: var z := -player.global_basis.z; mobs.sweep(W() + Vector3(z.x, 0.9, z.z) * Vector3(1.1, 1, 1.1), 2.2)
    swept = key_
func hit(id: String, raw: float) -> bool:
    var p: Vector3 = foes[id].aim.call(); fx.shards(p, 4, 0.16, 6.0); boss.s.shake = maxf(boss.s.shake, clampf(raw / 70.0, 0.15, 0.45)); var was: float = foes[id].hp; foes[id].hp = maxf(0.0, was - raw / durability[id]); note("hit", [id, snappedf(foes[id].hp, 0.01)])
    if was > 0.0 and foes[id].hp < 0.01: foes[id].hp = 0.0; later.append(die.bind(id)); return true
    return false
func flash(id: String) -> void: for q in {"track": ["track_L0"], "sg9": ["sg_9"], "head": ["head", "jaw"], "sg2": ["sg_2"], "strut": ["strut", "gate"], "brake": ["crane_hook"], "horn": ["horn", "head"], "face": ["head", "jaw"], "raw": ["head", "jaw"], "core": ["kcore"]}.get(id, []): boss.flash(q)
func volley() -> void: show.spray(9, 5, 0.15, Vector3.ZERO, func(w: Vector3): if foes.sg9.hp > 0.0: by = "sg9"; blow(w, 0.45))
func blow(p: Vector3, r: float) -> void:
    if r > 1.0: mobs.sweep(p, r)
    if over or not live: return
    var d := W() - p; d.y *= 0.5
    if d.length() > r + 0.35: return
    var who := "sg9" if r < 1.0 else "head"; d.y = 0.0; var n0: float = m.player_hp
    m.take(HURT[who], d.normalized() if d.length() > 0.1 else player.global_basis.z, who == "sg9", not leap.is_empty())
    if m.player_hp < n0: hurts += 1
    note("guard" if act == "guard" else "hurt", surf)
func graze(p: Vector3) -> bool:
    if over or not live: return false
    m.take(HURT.mob, (W() + Vector3.UP - p) * Vector3(1, 0, 1), true, true); burst.call("start_burst", p + Vector3.UP * world.position.y, Vector3.UP); snd("sting", 0.7); note("sting", surf); return true
func ending() -> void:
    var g := gen; peek = "end"; m.hands_off(); loom(Vector3(29.0, 26.4, 4.0), 212.0, 23.0); await wait(0.5); if g != gen: return
    await wait(1.9); if g != gen: return
    film(func(t): return [boss.W(Vector3(11.75, 17.4, -11.0 + minf(t, 4.0) * 0.2)), boss.W(Vector3(16.3, 18.3 + 3.0 * (1.0 - smoothstep(1.2, 2.8, t)), -2.4)), 64.0], 1.3); await wait(3.0); if g != gen: return
    note("end face"); await loom_roar(0.8); if g != gen: return
    boss.tw("jaw", 14.0, 0.6); await wait(0.6); if g != gen: return
    m.goal_reached()
