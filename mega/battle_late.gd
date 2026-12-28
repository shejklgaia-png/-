extends "res://mega/battle_climb.gd"
## 第2甲板から結末まで。敵の動きは台本(script_climb.gd)の技をそのまま使い、ここは進行、急所、当たり判定、カメラ、途中からの再開を持つ。
## 場面: deck2(重りを落とす) → hoist(てんびんで上がる) → deck3(大鉤に扉を破らせる) → conv → bed(頭) → 壊れた頭 → もがく首 → sh0〜3・keel(内部) → core(本体) → pl0・pl1(核)
const SAVE := "mega_point"      # 倒された時に、次の出撃を始める場面
const LATE := ["deck2", "hoist", "deck3", "conv", "bed", "sh0", "sh1", "sh2", "sh3", "keel", "core", "pl0", "pl1"]
const LCAM := {"deck2": {"r": 7.8, "h": 3.4, "x": 0.0, "w": 0.10, "yaw": 0.0, "up": 2.4, "ahead": 5.0}, "hoist": {"r": 7.4, "h": 3.4, "x": 0.0, "w": 0.10, "yaw": 0.0, "up": 2.2, "ahead": 5.0},
    "deck3": {"r": 7.8, "h": 3.2, "x": 0.4, "w": 0.06, "yaw": 0.0, "up": 2.2, "ahead": 5.0}, "door": {"r": 7.4, "h": 3.3, "x": 0.0, "w": 0.24, "yaw": 0.0, "up": 2.4, "ahead": 5.0}, "conv": {"r": 7.4, "h": 3.4, "x": 0.0, "w": 0.06, "yaw": 0.0, "up": 3.4, "ahead": 5.0},
    "bed": {"r": 8.6, "h": 3.2, "x": 0.0, "w": 0.18, "yaw": 0.0, "up": 2.8, "ahead": 5.0}, "mad": {"r": 9.4, "h": 4.2, "x": 0.0, "w": 0.16, "yaw": 0.0, "up": 2.6, "ahead": 5.0}, "raw": {"r": 10.4, "h": 3.0, "x": 0.0, "w": 0.16, "yaw": 0.0, "up": 4.6, "ahead": 5.0}, "hole": {"r": 8.0, "h": 4.0, "x": 0.0, "w": 0.20, "yaw": 0.0, "up": 0.6, "ahead": 4.0},
    "shaft": {"r": 5.6, "h": 3.4, "x": 0.0, "w": 0.30, "yaw": 0.0, "up": 0.4, "ahead": 4.0}, "keel": {"r": 5.8, "h": 2.7, "x": 0.0, "w": 0.35, "yaw": 0.0, "up": 1.0, "ahead": 5.0}, "core": {"r": 8.6, "h": 3.5, "x": 0.0, "w": 0.34, "yaw": 0.0, "up": 1.9, "ahead": 4.0, "fov": 66.0},
    "rise": {"r": 7.0, "h": 3.4, "x": 0.0, "w": 0.30, "yaw": 0.0, "up": 2.4, "ahead": 4.0, "fov": 66.0}}
const VENT := [-14.0, -5.0]; const JET := [-27.4, -20.6]
var busy := false; var pt := ""; var lt := 0.0; var mv := Vector3.ZERO; var was_w := Vector3.ZERO; var scald := 0.0
var sg1_t := 1.6; var sg2_t := 1.2; var pod_t := 1.0; var lifted := false; var dropped := false; var knocked := false

func setup(main: Node3D, args: Dictionary) -> void:
    var k: String = args.get("start", ""); if k != "": args["intro"] = "0"
    super.setup(main, args)
    if k != "": jump(k); m.target_hp = roundi(m.BATTLE_HP * left()); m._refresh_hp_bar(); boss.advance(DT); place(); aims(); cut = true; _camera(DT); view = cam.global_transform; wear_view()
func reset() -> void:
    super.reset(); map.build_late(boss); busy = false; pt = ""; hole = ""; gstage = 0; lifted = false; dropped = false; knocked = false; carrier = ""; show.mad = false; show.stuck = false
    var add := func(id: String, n: String, s: String, aim: Callable, when := Callable()) -> void: foes[id] = {"name": n, "hp": 1.0, "surf": s, "aim": aim, "when": when}
    add.call("sg1", "小砲台", "deck2", func(): return boss.wat("sg_1")); add.call("strut", "支柱の錠", "deck2", func(): return boss.wat("strut", Vector3(0, 1.55, 0)))
    add.call("brake", "ブレーキ", "hoist", func(): return boss.wat("crane_hook", Vector3(0, 1.75, -1.2)), func(): return dropped and not lifted)
    add.call("sg2", "小砲台", "deck3", func(): return boss.wat("sg_2"))
    add.call("horn", "角", "bed", func(): return boss.wat("horn", Vector3(0, 0, 3.0))); add.call("face", "頭部", "bed", show.face, func(): return foes.horn.hp <= 0.0); add.call("raw", "むき出しの芯", "bed", func(): return boss.wat("head", Vector3(-1.5, 0.5, 3.9)), func(): return foes.face.hp <= 0.0)
    add.call("warden", "ガーディアン", "core", func(): return show.g.hub_at() if hole == "back" else show.g.chest_at(), func(): return warden != null)
    add.call("core", "核", "pl1", func(): return boss.wat("kcore"), func(): return foes.warden.hp <= 0.0); foes.core["see"] = ["core", "pl0"]
## 残りの体力。全部の急所の合計
func left() -> float:
    var a := 0.0; var b := 0.0
    for k in foes: a += HP[k]; b += HP[k] * (1.0 if k == "head" and hd != "done" and foes.head.hp <= 0.0 else float(foes[k].hp))
    return b / a

# ---- 途中からの再開
func save(p: String) -> void:
    if pt == p: return
    var first: bool = pt == "" and opt.start == p; pt = p; note("point", p)
    if not first: var top := float(m.part_stats.get("max_hp", 800.0)); m.player_hp = minf(top, m.player_hp + top * 0.4)      # 区切りごとに、装甲を応急修理する
func keep_point() -> void: if pt != "": Engine.set_meta(SAVE, pt)
func stand(k: String, v: Vector3) -> void: surf = k; P = map.rest * v; P.y = map.height(k, Map.xz(P)); leap = {}; land_t = -1.0; keep(); place(); was_w = W()
func jump(k: String) -> void:
    show.prep({"S4": 2, "S5": 3, "S6": 4, "S7": 5, "S9": 7, "S10": 8, "S13": 8}.get(k, 2)); on = false; show_ui = false; boss.advance_z = 0.0; boss.drive = 0.0; hd = "done"; hook = 2; peek = ""; boss.apply(0.0); map.spot("床の溝").on = true; map.gun_down(boss)
    for q in {"S4": ["sg9", "gun"], "S5": ["sg9", "gun", "sg1", "strut", "brake"], "S6": ["sg9", "gun", "sg1", "strut", "brake", "sg2"]}.get(k, ["sg9", "gun", "sg1", "strut", "brake", "sg2", "horn", "face"]): foes[q].hp = 0.0
    foes.track.hp = 0.0; map.whole(false)
    if k in ["S9", "S10", "S13"]: foes.raw.hp = 0.0
    mobs.clear(); game_cam(99.0)
    match k:
        "S4": stand("deck2", Vector3(13.4, 15, -4.6)); landed.call_deferred()
        "S5": lifted = true; dropped = true; stand("deck3", Vector3(13.6, 22.5, -26.5)); landed.call_deferred()
        "S6": stand("bed", Vector3(2.4, 30, -29.0)); landed.call_deferred()
        "S7": boss.zone({"R": true}); map.bed_poly(-38.8, -23.0, -10.8, 10.8); stand("bed", Vector3(2.4, 30, -32.0)); pt = "S6"; enter_mad.call_deferred()
        "S9": boss.zone({"R": true}); map.bed_poly(-38.8, -31.2, -4.2, 10.6); pt = "S9"; stand("bed", Vector3(3.2, 30, -36.0)); open_way()
        "S10", "S13": stand("core", Vector3(-0.2, 5, -5.6)); quick_wake(); pt = "S10"; stand("core", Vector3(-0.2, 5, -5.6)); (start_duel if k == "S10" else skip_duel).call_deferred()
    camset(0.01); say()
func skip_duel() -> void: foes.warden.hp = 0.0; enter_end()

# ---- 演出の間は、手を離して、敵も弾も止める
func freeze() -> void: busy = true; peek = ""; quit_act(); m.hands_off(); mobs.flee()
func release() -> void: busy = false; m.hands_on(); boss.gaze = null
func alive(g: int) -> bool: return g == gen and not over
func quiet() -> bool: return busy
func blow(p: Vector3, r: float) -> void: if not busy: super.blow(p, r)
func graze(p: Vector3) -> bool: return false if busy else super.graze(p)

# ---- 面・カメラ・見出し
func W() -> Vector3: return map.skin(surf) * P if map.S.has(surf) and map.S[surf].has("part") else super.W()
func _to_p(w: Vector3) -> Vector3: return map.skin(surf).affine_inverse() * w if map.S[surf].has("part") else super._to_p(w)
func me() -> Vector3: return boss.transform.affine_inverse() * W()
func camkey() -> String:
    match surf:
        "deck3": return "door" if foes.sg2.hp <= 0.0 else "deck3"
        "bed": return "raw" if show.stuck and show.mad else {"S7": "mad", "S9": "hole"}.get(pt, "bed")
        "sh0", "sh1", "sh2", "sh3": return "shaft"
        "pl0", "pl1": return "rise"
    return surf
func camset(sec := 0.8) -> void:
    if not surf in LATE: super.camset(sec); return
    var q := {"fov": 61.0, "k": 4.0}; q.merge(LCAM[camkey()], true); camto(q, sec)
func goal() -> Vector3:
    if not surf in LATE: return super.goal()
    var q := me()
    match surf:
        "deck2": return boss.W(Vector3(q.x + 1.5 + (9.0 * smoothstep(-19.0, -26.0, q.z) if dropped else 0.0), 18.0, -36.0))
        "hoist": return boss.W(Vector3(12.4, 26.0, 40.0)) if lifted else boss.W(Vector3(20.6, 18.0, -52.0))
        "deck3": return boss.W(Vector3(10.6, 25.0, -4.0)) if foes.sg2.hp <= 0.0 else boss.W(Vector3(q.x - 0.6, 26.0, 40.0))
        "conv": return boss.W(Vector3(q.x, 32.0, -40.0))
        "bed": return boss.W(Vector3(0, 24, -10)) if pt == "S9" else show.rear()
        "sh0" when not leap.is_empty(): return boss.W(Vector3(0, 24, -10))
        "sh0", "sh1", "sh2", "sh3": return boss.W(Vector3(0, 12.0, -60.0))
        "keel": return boss.W(Vector3(0, 8.0, 0))
        "core": if foes.warden.hp > 0.0 and warden != null and is_instance_valid(show.g): return show.g.chest_at()
    return boss.wat("kcore")
func tip(t: String) -> void: if hint != t: hint = t; hint_t = 5.0
func say() -> void:
    if not surf in LATE: super.say(); return
    match surf:
        "deck2" when dropped: scene("", "てんびんに乗る", "つり台の前ではじくと、跳び乗る")
        "deck2": scene("", "重りを作る", "支柱の錠を斬って、ミサイル箱を皿へ落とす")
        "hoist": scene("", "第3甲板へ" if lifted else "ブレーキを外す", "甲板へ向けてはじく" if lifted else "台の柱を斬ると、重りで引き上がる")
        "deck3" when foes.sg2.hp > 0.0: scene("", "第3甲板を進む", "噴き出す蒸気は、止んだ間に抜ける")
        "deck3" when boss.parts.shutter.visible: scene("", "大鉤に扉を破らせる", "閉じた扉の前へ誘い、当たる直前にかわす")
        "deck3": scene("", "廃品コンベアへ", "破れた扉の前ではじくと、跳び乗る")
        "conv": scene("", "廃品コンベアを駆け上がる", "押しつぶし機は、上がった瞬間にはじいて抜ける")
        "bed" when pt == "S9": scene("", "開いた穴から、中心部へ", "穴の縁ではじくと、中へ降りる")
        "bed" when pt == "S7": scene("", "壊れた頭が怒り狂う", "食い込んだら、むき出しの芯を斬る")
        "bed": scene("", "荷台で頭と戦う", "首を引いて口を開けたら、はじく\n食い込んで抜けない間が、攻める時")
        "sh0", "sh1", "sh2", "sh3": scene("", "船底まで降りる", "縁ではじくと、下の棚へ降りる")
        "keel": scene("", "機体の真ん中へ", "蒸気は、止んだ間に抜ける")
        "core" when foes.warden.hp > 0.0: scene("", "ガーディアン", "前の盾は斬れない\n背骨が伸び切るまで引きつける")
        "core": scene("", "核を壊す", "倒れた本体の盾へ、はじいて登る")
        _: scene("", "核を壊す", "")
    hint_t = 8.0

## 核の部屋は壁が近い。壁に詰まって寄った分だけ、カメラを低くして、足元から相手の頭までを入れる
func cam_keep(p: Vector3) -> Vector3:
    if not surf in ["core", "keel"] or room.size == Vector3.ZERO: return super.cam_keep(p)
    var q: Vector3 = boss.transform.affine_inverse() * p; q = q.clamp(room.position, room.end); var o := me(); var d := Vector2(q.x - o.x, q.z - o.z).length()
    q.y = o.y + lerpf(1.7, float(cs.h), smoothstep(2.0, 7.4, d)); return boss.transform * q
## 壁際や吹き飛ばされた時も、セラが画面の端に切れないように向きを寄せる
func cam_aim(pos: Vector3, me_: Vector3, aim: Vector3) -> Vector3:
    if not surf in ["core", "pl0", "pl1"]: return super.cam_aim(pos, me_, aim)
    var o := cpos if not cut and cpos.distance_to(pos) < 6.0 else pos; var a := aim - o; var b := me_ + Vector3.UP * 1.1 - o; var l := Vector2(a.x, a.z).length()
    var ya := atan2(a.x, a.z); var yb := atan2(b.x, b.z); var dy := wrapf(yb - ya, -PI, PI); var lim := deg_to_rad(11.5); ya += dy - clampf(dy, -lim, lim)
    var pa := atan2(a.y, l); var pb := atan2(b.y, Vector2(b.x, b.z).length()); pa = maxf(minf(pa, pb + deg_to_rad(25.0)), minf(pa, deg_to_rad(-11.0)))
    return o + Vector3(sin(ya) * l, tan(pa) * l, cos(ya) * l)

# ---- 狙い
func aims() -> void:
    if not surf in LATE: super.aims(); return
    var was := foe; var best := INF; foe = ""; var f := Vector3(sin(cyaw), 0, cos(cyaw))
    if not busy:
        for k in foes:
            var q: Dictionary = foes[k]
            if q.hp <= 0.0 or not (q.surf == surf or surf in q.get("see", [])) or (q.has("when") and q.when.is_valid() and not q.when.call()): continue
            var d: Vector3 = (q.aim.call() - W()) * Vector3(1, 0, 1); if d.dot(f) < -1.5 and k != "warden": continue
            var l := d.length() - (1.5 if k == was else 0.0); if l < best: best = l; foe = k
    lock_on = foe != ""; lock = foes[foe].aim if foe != "" else goal; cam_at = goal
func can_reach() -> bool:
    if not surf in LATE: return super.can_reach()
    return not busy and foe != "" and foes[foe].surf == surf and is_open(foe)
func can_hit(id: String) -> bool:
    if not surf in LATE: return super.can_hit(id)
    return can_reach() or (not busy and foes.has(id) and foes[id].surf == surf and foes[id].hp > 0.0 and is_open(id))
func is_open(id: String) -> bool:
    if id in ["horn", "face", "raw"]: return show.stuck
    if id != "warden": return true
    if hole == "" or not is_instance_valid(show.g): return false
    var d: Vector3 = (W() - show.g.hub_at()) * Vector3(1, 0, 1); var z: Vector3 = Vector3(sin(show.g.rotation.y), 0, cos(show.g.rotation.y)); return d.dot(z) < 0.6 if hole == "back" else d.dot(z) > 0.0
func hit(id: String, raw: float) -> bool:
    if id == "warden" or id == "raw":
        var lo: float = FLOORS[gstage] if id == "warden" else (0.5 if foes.raw.hp > 0.5 else 0.0); var was: float = foes[id].hp; var p: Vector3 = foes[id].aim.call()
        if was <= 0.0 or not is_open(id): return false
        fx.shards(p, 5, 0.18, 7.0); boss.s.shake = maxf(boss.s.shake, clampf(raw / 70.0, 0.15, 0.45)); foes[id].hp = maxf(lo, was - raw / HP[id]); note("hit", [id, snappedf(foes[id].hp, 0.01)])
        if id == "warden": show.g.kick(Vector3(150 if hole == "back" else -120, 40 * (1 - 2 * (hits_n % 2)), 0)); hits_n += 1
        if foes[id].hp > lo + 0.001: return false
        foes[id].hp = lo; later.append(broke_part.bind(id)); return lo <= 0.0
    var gone := super.hit(id, raw)
    if id == "track": boss.heat("track_L0", 0.55 * (1.0 - float(foes.track.hp))); snd("clank", 0.8); fx.spark(boss.W(TRACK), Vector3(0, 0.8, 0.8), 14, 9.0)
    return gone
var hits_n := 0
func flash(id: String) -> void:
    if id != "warden": super.flash(id); return
    for q in (["hub", "vert"] if hole == "back" else ["body"]): show.g.flash(q, 0.9)
## 区切りまで削った
func broke_part(id: String) -> void:
    if id == "raw":
        show.stuck = false; show.boom(foes.raw.aim.call(), 1.4, 0.6)
        if foes.raw.hp <= 0.0: note("die", "raw"); quit_act(); show.mad = false; carrier = ""; show.boom(boss.wat("head", Vector3(-1, 0.4, 3.6)), 2.4, 1.0); snd("break", 1.0); boss.tw("bed", 0.0, 0.6, "in")
        else: show.roar(46.0, 1.0)
        return
    show.boom(foes.warden.aim.call(), 1.0, 0.5); hole = ""; gstage = mini(gstage + 1, 2)
    if gcut.size() > 0: gcut[-1] = true
    if foes.warden.hp <= 0.0: note("die", "warden"); quit_act()

func die(k: String) -> void:
    match k:
        "track": note("die", k); snap_track()
        "sg1", "sg2": note("die", k); var i := int(k.right(1)); show.kill_small(i); show.boom(boss.wat("sg_%d" % i), 1.1, 0.35); if i == 2: camset(1.0); say(); door()
        "strut": note("die", k); drop()
        "brake": note("die", k); ride()
        "horn":
            note("die", k); show.stuck = false; var h := func(z: float) -> Vector3: return boss.wat("horn", Vector3(0, 0, z))
            show.boom(h.call(4.0), 1.8, 0.8); fx.shards(h.call(3.0), 22, 0.6, 9.0); boss.parts.horn.visible = false; fx.spark(h.call(1.0), Vector3.UP * 4.0, 40, 12.0)
            show.burst_pipe("head", Vector3(-1.2, 3.4, 5.6), Vector3(-0.4, 1.0, 0.4), 2.2, 0.8); snd("break", 1.0); show.roar(44.0, 0.9); tip("なぎ払いは、後ろへはじく")
        "face": note("die", k); show.stuck = false; quit_act()
        "core": note("die", k); finale()
        _: super.die(k)

## 細い柱や相手の足元へ真っすぐ走り込んだ時は、空いている側へ滑って抜ける
var kept := Vector2.ZERO
func keep() -> void:
    var a := Map.xz(P); var go := a - kept; super.keep(); var e := Map.xz(P); kept = e; var push := e - a
    if not surf in LATE or act != "run" or push.length() < 0.01 or go.length() > 0.5: return
    var side := push.normalized().orthogonal(); if absf(go.dot(side)) > go.length() * 0.45: return      # 斜めなら、そのまま滑る
    for o in map.S[surf].obst + blocks():
        var c0: Vector2 = o.c; var h: float = maxf(o.h.x, o.h.y); if minf(o.h.x, o.h.y) > 1.5 or (a - c0).length() > (o.h as Vector2).length() + 0.1: continue
        var k := signf((e - c0).dot(side)); if k == 0.0: k = 1.0
        if not map.inside(surf, c0 + side * k * (h + 0.2)): k = -k
        P += Vector3(side.x, 0, side.y) * k * minf(push.length(), 0.08); super.keep(); kept = Map.xz(P); return

# ---- 1コマ
func before(dt: float) -> void:
    super.before(dt)
    if live and m.hit_stop_remaining <= 0.0:
        safe = maxf(0.0, safe - dt); lt += dt; scald = maxf(0.0, scald - dt)
        if warden != null and is_instance_valid(warden): (warden.get_parent() as Node3D).transform = boss.transform; warden.advance(dt)
        if leap.is_empty() and not busy: drift(dt)
        place(); var w := W(); mv = mv.lerp((w - was_w) / maxf(dt, 0.001) * Vector3(1, 0, 1), 0.15); was_w = w
## 流れる床、傾く床
func drift(dt: float) -> void:
    if surf == "conv": P.z += 1.05 * dt; keep()
    elif surf == "bed" and absf(boss.s.bed) > 1.0 and act in ["", "run", "guard"]: P.z -= sin(deg_to_rad(boss.s.bed)) * 4.5 * dt; keep()
var bit := false
func after(dt: float) -> void:
    super.after(dt)
    if surf == "bed" and show.mad and bit != show.stuck: bit = show.stuck; camset(0.4)      # 食い込んだ頭は、傷口まで見上げる
    if surf == "core" and act == "strike" and hole == "" and warden != null and foes.warden.hp > 0.0: clang()
func leap_on(dt: float) -> void:
    if surf == "sh0" and leap.t > 0.34 and not boss.within: go_in()
    super.leap_on(dt)
func blocks() -> Array:
    if not surf in LATE: return super.blocks()
    var o := []; var at := func(v: Vector3) -> Vector2: return Map.xz(map.rest * v)
    match surf:
        "bed":
            if show.stuck: var u := Map.xz(show.hit_u).normalized(); o.append({"c": at.call(show.hit_c) + u * 4.2, "u": u, "h": Vector2(5.4, 2.7)})
        "conv": if boss.s.press > 0.3: o.append({"c": at.call(Vector3(10.6, 28.5, -2.25)), "u": Vector2(1, 0), "h": Vector2(2.4, 1.3)})
        "core":
            if warden != null and is_instance_valid(show.g):
                var h := hip(); if h.y < 9.2: o.append({"c": at.call(h), "u": Vector2(1, 0), "h": Vector2(1.35, 1.25)})
                for i in show.stuck_at: if show.g.loose.has(i): o.append({"c": at.call(show.stuck_at[i].origin), "u": Vector2(1, 0), "h": Vector2(0.75, 0.75)})
    return o

# ---- 当たる
func struck(p: Vector3, r: float, dmg: float, heavy := false) -> void:
    if r > 1.0: mobs.sweep(p, r)
    if over or not live or busy: return
    var d := W() - p; d.y *= 0.5
    if d.length() <= r + 0.35: hurt_by(d, dmg, heavy)
func hurt_by(d: Vector3, dmg: float, heavy := false, light := false) -> void:
    if over or not live or busy: return
    d.y = 0.0; var n0: float = m.player_hp; m.incoming_blow = heavy; m.take(dmg, d.normalized() if d.length() > 0.1 else player.global_basis.z, false, light or not leap.is_empty()); m.incoming_blow = false
    if m.player_hp < n0: hurts += 1
    note("guard" if act == "guard" else "hurt", [surf, dmg])
func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
func landed() -> void:
    if not surf in LATE: super.landed(); return
    camset(); say(); mobs.sweep(W() + Vector3.UP * 0.8, 1.4)
    match surf:
        "deck2": if pt == "": save("S4"); mobs.set_stage("deck2"); glance()
        "hoist": mobs.set_stage("hoist")
        "deck3": if pt != "S5": save("S5"); mobs.set_stage("deck3"); boss.arms.aim("gun", Vector2(4.0, -9.0))
        "conv": mobs.set_stage("")
        "bed": enter_bed()
        "sh0": fx.dust(W(), 1.6, 9); boss.s.shake = 0.3; after_fall()
        "sh1", "sh2", "sh3": fx.dust(W(), 1.0, 6); boss.s.shake = maxf(boss.s.shake, 0.22)
        "keel": fx.dust(W(), 1.0, 6); boss.s.shake = 0.25; bottom()
        "pl1": tip("核を斬る")

# ---- 敵
func enemies(dt: float) -> void:
    if surf == "ground" and foes.track.hp > 0.0 and peek != "open" and not busy and not over:      # 近づくまでは、上の砲台が足元を狙う
        gun_t -= dt
        if gun_t <= 0.0: gun_t = 3.6; if flat(W(), boss.W(TRACK)) > 7.0: var at_ := spot_at(Vector2.ZERO); show.shell("mt_L0", func(): return at_, 1.5, 2.4)
    if not surf in LATE: super.enemies(dt); return
    if over or busy: return
    match surf:
        "deck2": e_deck2(dt)
        "deck3": e_deck3(dt)
        "bed": if show.mad: e_rocks()
        "keel": e_keel(dt)
func spot_at(off: Vector2) -> Vector3: var q: Vector2 = map.fit(surf, Map.xz(P) + off); return map.skin(surf) * Vector3(q.x, map.height(surf, q), q.y)
func barrage(k: String, offs: Array, sec: float, r: float) -> void:
    var g := gen
    for i in offs.size(): show.later(0.22 * i, func(): if alive(g) and not busy: show.missile(k, spot_at(offs[i]), sec, r))
func shots(id: String, i: int, n: int) -> void: show.spray(i, n, 0.14, Vector3.ZERO, func(w: Vector3): if foes[id].hp > 0.0: blow(w, 0.45))
## 斬った所から履帯が切れる。セラは2回飛び退き、その目の前へ、上から崩れて折り重なる
func back_off(to: Vector3, sec: float, h: float) -> void:
    var g := gen; leap = {"a": P, "b": to, "k": {"sec": sec, "h": h}, "t": 0.0}; land_t = -1.0; face = ((P - to) * Vector3(1, 0, 1)).normalized(); snd("boost", 0.7); m.leap_show()
    await until(func(): return leap.is_empty(), sec + 0.6); if not alive(g): return
    face = Vector3.ZERO
func snap_track() -> void:
    var g := gen; freeze(); boss.heat("track_L0", 0.0); boss.burn("track_L0", 0.8); show.boom(boss.W(Vector3(20.5, 3.0, 38.5)), 1.9, 0.9); snd("break", 1.0)
    boss.tw("snap", 1.0, 3.6, "lin"); boss.tw("tilt", 1.0, 1.0, "bounce", 0.45); boss.burning.append(["track_L0", 0.0, Vector3(1.5, 5.5, 4), 0.9])
    film(func(t): return [Vector3(28.6 - 0.3 * t, 4.0 + 0.3 * t, 69.0 + 0.3 * t), Vector3(20.8, 3.4, 48.0), 62.0], 3.0)
    await back_off(Vector3(23.6, 0, 52.0), 0.62, 1.5); if not alive(g): return
    await wait(0.18); if not alive(g): return
    await back_off(Vector3(24.4, 0, 61.0), 0.62, 1.3); if not alive(g): return
    map.whole(false); await until(func(): return boss.s.snap >= 0.86, 4.0); if not alive(g): return
    film(up_shot(), 2.2); await wait(0.4); if not alive(g): return
    eyes(1.0, 0.25); roar(32.0, 0.35); await wait(0.9); if not alive(g): return
    boss.tw("jaw", 8.0, 0.5); eyes(0.0); gun_t = 1.4; game_cam(1.8); release(); mobs.set_stage("ground"); say()
## 首が外から見下ろす。触ればすぐ戻る
func glance() -> void:
    var g := gen; peek = "end"; neck_up(35.0, 2.2); boss.tw("neck", boss.polar(Vector3(26.6, 26.2, 4.0)), 0.9, "out", 2.5); await wait(0.5); if not alive(g): return
    if peek == "end": film(func(t): return [boss.W(Vector3(11.75, 17.4, -11.0 + minf(t, 4.0) * 0.2)), boss.W(Vector3(16.3, 18.3 + 2.0 * (1.0 - smoothstep(1.2, 2.6, t)), -2.4)), 64.0], 1.3)
    await wait(2.75); if not alive(g): return
    eyes(1.0, 0.2); roar(38.0, 0.5); await wait(1.4); if not alive(g): return
    if peek == "end": peek = ""; game_cam(1.6)
    boss.tw("jaw", 8.0, 0.6); eyes(0.0); neck_home(); await wait(3.2); if alive(g): boss.arms.aim("gun", Vector2(0.0, -8.0))
func e_deck2(dt: float) -> void:
    if peek == "end": return
    if foes.sg1.hp > 0.0:
        sg1_t -= dt; if sg1_t <= 0.0: sg1_t = 2.8; if flat(W(), foes.sg1.aim.call()) > 4.5: shots("sg1", 1, 6)
    if foes.strut.hp > 0.0:
        pod_t -= dt; if pod_t <= 0.0: pod_t = 3.8; barrage("pod_L0", [Vector2.ZERO, Vector2(-1.6, -2.6), Vector2(1.2, -4.8)], 1.6, 1.9)
## 支柱が折れて、ミサイル箱が皿へ落ちる
func drop() -> void:
    var g := gen; quit_act(); safe = 2.2; show.boom(boss.wat("strut", Vector3(0, 1.6, 0)), 1.4, 0.6); boss.parts.strut.visible = false; map.unblock("deck2", "strut"); fx.shards(boss.wat("strut", Vector3(0, 4, 0)), 16, 0.4, 6.0)
    peek = "drop"; film(func(_t): return [boss.W(Vector3(33, 19.4, 3.5)), boss.W(Vector3(19.4, 21.4, -11.5)), 58.0], 3.4)
    await wait(0.12); boss.dead["pod_L0"] = 0.0; snd("creak", 0.7); await wait(0.72); if not alive(g): return
    boss.s.shake = 0.7; snd("slam", 0.9); fx.dust(boss.wat("crane_tray"), 1.8, 10); boss.tw("jib", -21.6, 0.25, "out"); boss.tw("jib", -23.0, 0.4, "io", 0.25); await wait(0.95); if not alive(g): return
    dropped = true; map.spot("台へ").on = true; if peek == "drop": peek = ""; game_cam(1.6)
    say()
## 重りで、つり台ごと引き上がる
func ride() -> void:
    var g := gen; quit_act(); snd("clank", 1.0); snd("winch", 0.9); boss.tw("jib", 23.6, 3.8, "io"); map.spot("台へ").on = false; lifted = true; safe = 2.4; peek = "ride"
    film(func(t): return [boss.W(Vector3(55, 22.0 + t * 0.6, -14.0 - t * 1.0)), boss.W(Vector3(18.0, 20.4, -19.8)), 60.0], 2.4); await wait(2.5); if not alive(g): return
    if peek == "ride": peek = ""; game_cam(1.6)
    await until(func(): return boss.s.jib > 23.5, 3.0); if not alive(g): return
    boss.s.shake = 0.45; snd("clank", 1.0); map.spot("第3甲板へ").on = true; say()
func puffs(on_: bool, f: float, dt: float, z: float, from: Vector3, v: Vector3, size: float) -> void:
    if on_ and tick_n % 3 == 0: fx.steam(boss.W(from), v, size)
    if on_ and f <= dt: snd("steam", 0.35)
    if on_ and f > 0.12 and scald <= 0.0 and leap.is_empty() and absf(me().z - z) < 0.95: scald = 0.5; hurt_by(Vector3(0, 0, signf(me().z - z)), 12.0, false, true)
func e_deck3(dt: float) -> void:
    var z := me().z
    if foes.sg2.hp > 0.0:
        for i in 2: var f := fmod(lt + 1.3 * i, 2.7); puffs(f < 1.15, f, dt, VENT[i], Vector3(8.9, 23.6 - 0.4 * i, VENT[i]), Vector3(9, 0.4, 0), 0.4)
        sg2_t -= dt; if sg2_t <= 0.0: sg2_t = 2.8; if z > -9.0 and flat(W(), foes.sg2.aim.call()) > 4.5: shots("sg2", 2, 6)
        pod_t -= dt; if pod_t <= 0.0: pod_t = 3.6; if z < 4.0: barrage("pod_L1", [Vector2.ZERO, Vector2(-1.8, 3.0)], 1.5, 2.0)
## 大鉤の振り子。扉の前にいるセラへ振り込み、扉を破る
func door() -> void:
    var g := gen; var b := boss; mobs.set_stage(""); var pin := Vector3(14.5, 38.35, 9.6); var sw := func(q: float) -> Vector3: return pin + Vector3(9.1 * sin(q), -9.1 * cos(q) - 1.6, 1.8 * sin(q))
    b.s.hooktip = pin; b.tw("tipw", 1.0, 0.9); b.tw("hookyaw", 0.0, 0.8); b.tw("hook", sw.call(0.80), 1.05); snd("chain", 0.8); await wait(1.3); if not alive(g): return
    var t := 0.0
    while alive(g):      # 扉の前へ来るまで、外で揺れて待つ
        var q0 := me(); t += DT; b.s.hook = sw.call(0.80 + 0.05 * sin(t * 1.6)); if t > 0.4 and q0.x < 13.6 and q0.z > 8.0 and q0.z < 12.4 and leap.is_empty(): break
        await ticked
    if not alive(g): return
    fx.warn(b.W(Vector3(11.0, 22.5, 10.2)), 2.4, 1.2, true); snd("lock", 0.7); b.tw("hook", sw.call(0.88), 0.6); await wait(0.62); if not alive(g): return
    snd("swing", 1.0); var q := 0.88; var w := 0.0; var done := false
    while q > -0.31:
        w -= 9.8 * 3.2 / 9.1 * sin(q) * DT + 0.9 * DT; q += w * DT; b.s.hook = sw.call(q)
        if not done and (me() + Vector3.UP * 1.2).distance_to(b.s.hook - Vector3(0, 3.0, 0)) < 2.1: done = true; hurt_by(Vector3(-1, 0, -0.2), 46.0, true)
        await ticked; if not alive(g): return
    b.parts.shutter.visible = false; show.boom(b.W(Vector3(10.6, 24.4, 7.6)), 2.4, 1.0); fx.shards(b.W(Vector3(10.6, 24.4, 7.6)), 26, 0.5, 10.0); snd("break", 1.0); snd("slam", 1.0); if not done: struck(b.W(Vector3(10.8, 22.5, 9.2)), 1.9, 46.0, true)
    map.spot("コンベアへ").on = true; say(); presses(); w = 1.1
    for i in 66: w -= 9.8 * 3.2 / 9.1 * sin(q) * DT; q += w * DT; b.s.hook = sw.call(q); await ticked
    b.tw("tipw", 0.0, 1.0); b.tw("hook", Vector3(23, 27, 20), 1.0, "io"); b.tw("hook", Vector3(23, 24, 27), 1.2, "io", 1.0)
func presses() -> void:
    var g := gen
    while alive(g) and surf in ["deck3", "conv"]:
        boss.tw("press", 1.0, 0.2, "in3"); await wait(0.2); if not alive(g): return
        if surf == "conv": snd("slam", 0.55); boss.s.shake = maxf(boss.s.shake, 0.22)
        if surf == "conv": fx.slam(boss.W(Vector3(10.6, 28.55, -2.25)), 1.5)
        struck(boss.W(Vector3(10.6, 28.55, -2.25)), 1.5, 42.0, true); await wait(0.45); boss.tw("press", 0.0, 0.5); await wait(1.3)

# ---- 荷台の頭
func enter_bed() -> void:
    var g := gen; var b := boss; save("S6"); freeze(); mobs.set_stage(""); b.zone({"R": true}); b.parts.shutter.visible = false; key = Vector3(-0.66, 0.62, -0.43); map.bed_poly(-38.8, -23.0, -10.8, 10.8); stand("bed", Vector3(2.4, 30, -29.0))
    film(func(t): var f: Vector3 = show.face(); return [b.W(Vector3(-4.5 + t * 0.5, 32.4, -41.0)), b.W(Vector3(3.0, 33.5, -14.0)).lerp(f, 0.42), 70.0], 99.0)
    b.arms.aim("gun", Vector2(120.0, -10.0)); snd("winch", 1.0); b.tw("cowl", 1.0, 0.45, "out"); b.tw("sway", 0.0, 0.4); b.tw("neck", Vector3(4, 27.0, 23.0), 0.75, "io", 0.38); b.tw("neck", Vector3(146, 21.0, 15.0), 2.0, "io", 1.13); b.tw("free", 1.0, 1.2, "io", 1.0); b.s.shake = 0.5
    await wait(3.25); if not alive(g): return
    b.tweens = b.tweens.filter(func(q): return q.k != "neck")
    for i in 48: b.s.neck = b.s.neck.lerp(show.pol(show.hover()), 1.0 - exp(-4.5 * DT)); await ticked
    if not alive(g): return
    b.s.watch = 0.0; b.heat("eye", 1.0); show.roar(42.0); await wait(0.95); if not alive(g): return
    camset(0.01); game_cam(1.8); release(); say(); fight_head()
func fight_head() -> void:
    var g := gen; var n := 0; show.stuck_sec = 3.4
    while alive(g) and foes.horn.hp > 0.0:
        await show.lunge(0.85, false, 0.75 if n == 0 else 0.4); if not alive(g): return
        boss.tw("jaw", 12.0, 0.3); await show.lunge(0.85, true, 0.6); n += 1
    while alive(g) and foes.face.hp > 0.0:
        await wait(0.35); await reap(); if not alive(g): return
        await show.lunge(0.8, true, 0.7); if alive(g) and foes.face.hp > 0.0: await show.lunge(0.75, false, 0.5)
    if alive(g): enter_mad()
## 首を伸ばして、床の前半分をなぎ払う
func reap() -> void:
    var g := gen; var b := boss; b.tw("free", 0.25, 0.4); b.s.pitch = 0.0; b.tw("neck", Vector3(150, 23.0, 5.6), 0.7); b.tw("pitch", 14.0, 0.6); b.tw("jaw", 26.0, 0.5); b.heat("eye", 1.0)
    for i in 3: fx.warn(b.W(Vector3(-6.4 + i * 6.0, 30, -26.0)), 3.4, 1.2, true)
    show.rev(1.1); snd("lock", 0.7); await wait(1.2); if not alive(g): return
    b.tw("neck", Vector3(208, 23.4, 5.4), 0.55, "io"); snd("swing", 1.0); snd("drag", 1.0); var done := false
    for i in 35:
        var a := Map.xz(b.at("head", Vector3(0, 0, 0.5))); var e := Map.xz(b.at("jaw", Vector3(0, -1.4, 7.0))); var q := Map.xz(me())
        if i % 4 == 0: fx.dust(b.wat("jaw", Vector3(0, -1.4, 7)), 1.6, 5)
        if not done and Geometry2D.get_closest_point_to_segment(q, a, e).distance_to(q) < 2.3: done = true; hurt_by(b.transform.basis * Vector3(-0.8, 0, -0.6), 44.0, true)
        await ticked; if not alive(g): return
    b.tw("free", 1.0, 0.4); b.tw("pitch", 0.0, 0.4); b.heat("eye", 0.0); await wait(0.35)
## 頭の半分が砕けて、怒り狂う
func enter_mad() -> void:
    var g := gen; freeze(); save("S7"); show.stuck = false; key = Vector3(-0.66, 0.62, -0.43); stand.call_deferred("bed", Vector3(2.4, 30, -33.0)); await show.crack_head(); if not alive(g): return
    carrier = "bed"; show.quake(); show.slides(); show.cannon(); show.missiles(); camset(0.3); game_cam(2.4); release(); say(); mobs.set_stage("bed"); show.stuck_sec = 3.6; var n := 0
    while alive(g) and foes.raw.hp > 0.0:
        for q in ([[0.60, 0.40], [0.60, 0.30], [0.65, 0.35]] if n == 0 else [[0.55, 0.45], [0.55, 0.30]]): await show.lunge(q[0], false, q[1]); if not alive(g): return
        await show.lunge(0.72, true, 0.35); n += 1
    if alive(g): enter_thrash()
func e_rocks() -> void:
    var q: Vector3 = show.loc(me())
    for n in show.rocks: if scald <= 0.0 and is_instance_valid(n) and leap.is_empty() and Vector2(n.position.x - q.x, n.position.z - q.z).length() < 1.35: scald = 0.9; hurt_by(Vector3(0, 0, -1), 14.0, false, true)
## もがく首が、背中を壊して道を開ける
func enter_thrash() -> void:
    var g := gen; freeze(); show.mad = false; carrier = ""; mobs.set_stage(""); map.bed_poly(-38.8, -31.2, -4.2, 10.6); stand("bed", Vector3(8.6, 30, -37.4)); await show.S8(); if not alive(g): return
    save("S9"); stand("bed", Vector3(3.2, 30, -36.0)); open_way(); release(); say()
func open_way() -> void: map.spot("穴へ").on = true; camset(0.01); cut = true; game_cam(99.0)

# ---- 内部
func go_in() -> void: show.indoors(true); if show.sky.a > 1.5: show.sky = air.background_color
func after_fall() -> void:
    var g := gen; film(func(_t): return [boss.W(Vector3(3.5, 23.9, -22.0)), boss.W(Vector3(-1.1, 24.2, -27.4)), 76.0], 99.0); await wait(0.75); if not alive(g): return
    air.background_color = Color("081218"); camset(0.01); shaft_view(99.0)
## 縦穴は、降りる先の棚がいつも画面に入る、上からの構図
func shaft_view(rate: float) -> void:
    film(func(_t):
        var q := me(); var hi: bool = surf == "sh0" or (surf == "sh1" and not leap.is_empty() and leap.t < 0.34)
        if hi: return [boss.W(Vector3(q.x * 0.5, q.y + 4.0, minf(q.z + 5.4, -23.4))), boss.W(Vector3(lerpf(q.x, -1.6, 0.4), q.y - 1.6, q.z - 3.6)), 70.0]
        return [boss.W(Vector3(q.x * 0.36, minf(q.y + 7.4, 26.6), -32.7)), boss.W(Vector3(q.x * 0.30, q.y - 1.6, -36.9)), 76.0], rate)
func bottom() -> void: air.background_color = Color("081218"); boss.parts.bed.visible = false; camset(0.01); cyaw = 0.0; cut = true; game_cam(99.0)
func e_keel(dt: float) -> void:
    for i in 2:
        var f := fmod(lt + 1.2 * i, 2.5); var on_ := f < 1.15; var z: float = JET[i]
        if on_ and tick_n % 6 == 0: fx.steam(boss.W(Vector3(-2.3, 5.5, z)), Vector3(8.0, 0.8, 0), 0.20)
        puffs(on_, f, dt, z, Vector3(2.3, 5.5, z), Vector3(-8.0, 0.8, 0), 0.22)
    if me().z > -9.2 and leap.is_empty(): enter_core()

# ---- ガーディアン
const M := preload("res://mega/gmove.gd")
const FLOORS := [0.68, 0.34, 0.0]
var hole := ""; var gstage := 0; var gcut: Array = []; var clang_k := -1      # hole: 空いている急所("back"背骨の継ぎ目 / "front"胸)
func hip() -> Vector3: return gl(show.g.parts.hip)
func gl(n: Node3D) -> Vector3: return (show.g.get_parent() as Node3D).global_transform.affine_inverse() * n.global_position
func enter_core() -> void:
    var g := gen; save("S10"); freeze(); stand("core", Vector3(-0.2, 5, -5.6)); boss.parts.bed.visible = false
    if Engine.has_meta("mega_wake"): quick_wake()
    else:
        show.later(1.0, func(): if alive(g): stand("core", Vector3(-0.2, 5, -2.4)))
        await show.wake(); if not alive(g): return
    Engine.set_meta("mega_wake", true); start_duel()
## 2回目からは、降り立った所から始める
func quick_wake() -> void:
    if show.sky.a > 1.5: show.sky = air.background_color
    air.background_color = Color("081218"); boss.parts.bed.visible = false; show.indoors(true); room = AABB(Vector3(-7.9, 5.3, -9.2), Vector3(15.8, 13.0, 22.4)); show.call_guard(); var q: Node3D = show.g; q.position = Vector3(0, 5, 8.6); q.yaw = PI; q.rotation.y = PI; q.pose("calm", 100.0); q.s.merge({"clamp": 0.0, "power": 1.0, "chest": 1.0, "visor": 1.0, "slack": 0.3}, true); q.plant()
    boss.lost = 1.0; boss.s.merge({"agony": 0.0, "neck": show.REST_NECK, "pitch": show.REST_PITCH, "jaw": 11.0, "bite": 0.68, "slump": 1.0}, true)
func start_duel() -> void: hole = ""; clean = false; camset(0.01); cut = true; game_cam(99.0); release(); say(); fight_guard()
## 段階ごとに、見せ技 → 隙のある技 の順で必ず出す。近くに張り付かれたら、間に盾のビンタを挟む
func fight_guard() -> void:
    var g := gen; var n := 0; var st := 0; show.fight_on(); await show.stride(Vector3(0, 5, 6.8), 1.0)
    while alive(g) and foes.warden.hp > 0.0:
        await show.settle(); if not alive(g): return
        if st != gstage: st = gstage; n = 0
        var near_ := flat(me(), hip()) < 4.4
        match gstage:
            0:
                if near_ and n % 2 == 1: await slap()
                else: await bloom()
            1:
                if n % 3 == 0: await snake()
                elif n % 3 == 2 and near_: await slap()
                else: await toss()
            2:
                if n % 3 == 2: await snake()
                else: await combo()
                if alive(g): await dive()
        n += 1; if not alive(g): return
        if foes.warden.hp > 0.0: await wait(0.25)
    if alive(g): enter_end()
## 盾・拳・体が、実際に触れた時だけ当たる
func arms_now() -> Array:
    var o := [[hip(), 1.15]]; for i in show.g.loose: if not show.stuck_at.has(i): o.append([(show.g.loose[i] as Transform3D).origin, 1.55])
    for k in ["handL", "handR"]: o.append([gl(show.g.parts[k]), 1.05])
    return o
func brush(extra := 0.0) -> bool:
    for q in arms_now(): if q[0].y < 9.6 and flat(me(), q[0]) < q[1] + 0.35 + extra: return true
    return false
func watch(D: Dictionary, clk: Array, dmg: Array) -> void:
    var g := gen
    for i in D.hits.size():
        while alive(g) and clk[0] < D.hits[i] - 0.10: await ticked
        while alive(g) and clk[0] < D.hits[i] + 0.12:
            if brush(): hurt_by(boss.transform.basis * (me() - hip()), dmg[i][0], dmg[i][1]); break
            await ticked
func slap() -> void: var clk := [0.0]; watch(M.SLAP_, clk, [[28.0, false], [50.0, true]]); await show.technique(M.SLAP_, {}, clk)
func combo() -> void: var clk := [0.0]; tip("連撃は、振り抜いた側へ回り込む"); watch(M.COMBO_, clk, [[24.0, false], [24.0, false], [28.0, false], [28.0, false], [46.0, true]]); await show.technique(M.COMBO_, {}, clk)
## 時刻 a から b まで、触れたら1回だけ当てる
func rush(t0: float, a: float, b: float, dmg: float, extra := 0.0) -> void:
    var g := gen; while alive(g) and T - t0 < a: await ticked
    while alive(g) and T - t0 < b:
        if brush(extra): hurt_by(boss.transform.basis * (me() - hip()), dmg, true); return
        await ticked
func expose(t0: float, a: float, k: String, t: String) -> void:
    var g := gen; while alive(g) and T - t0 < a: await ticked
    if alive(g) and foes.warden.hp > 0.0: hole = k; tip(t)
## 盾の花の突進。背骨が伸び切ると、背中が空く
func bloom() -> void:
    var g := gen; var t0 := T; var c0 := [false]; gcut = c0; rush(t0, 1.14, 1.80, 52.0, 0.5); expose(t0, 1.95, "back", "背骨が伸び切った。背中の継ぎ目を斬る")
    await show.bloom(func(): return c0[0] or T - t0 > 5.8 or not alive(g)); hole = ""; gcut = []
## 鎌首をもたげて、滑り込みながら薙ぐ
func snake() -> void: tip("滑り込みは、狙いが決まってから横へ"); rush(T, 2.62, 3.05, 48.0); await show.snake()
## 盾を4枚続けて投げ、殴り込む。投げた間は、胸が空く
func toss() -> void:
    var g := gen; var clk := [0.0]; var D: Dictionary = M.THROW_.duplicate(); var to: Array = []; for i in 4: to.append(Vector3(0, 5, 0))
    D["at"] = to; tip("盾を投げた後は、正面ががら空き"); aim_shields(D, clk, to); await show.technique(D, {}, clk); if not alive(g): return
    var c1 := [0.0, false]; var t0 := T; gcut = c1; watch(M.PUNCH_, c1, [[44.0, true]]); expose(t0, 1.15, "front", "がら空きの胸を斬る"); show.later(4.9, func(): if gcut == c1: c1[1] = true; hole = "")
    await show.technique(M.PUNCH_, {}, c1); hole = ""; gcut = []; if alive(g): await home_()
func aim_shields(D: Dictionary, clk: Array, to: Array) -> void:
    var g := gen
    for i in 4:
        while alive(g) and clk[0] < D.throw[i][4] - 0.08:
            var q := me() + mv * 0.28; q = Vector3(clampf(q.x, -5.6, 5.6), 5.0, clampf(q.z, -5.8, 5.4)); for j in i: if flat(q, to[j]) < 1.7: q += (q - (to[j] as Vector3) + Vector3(0.1, 0, 0.1)).normalized() * 1.7
            to[i] = q; await ticked
        if not alive(g): return
        show.later(0.38, func(): if alive(g): struck(boss.W(to[i]), 1.45, 26.0))
## 壁際へ戻りながら、投げた盾を呼び戻す
func home_() -> void:
    var g := gen; var back := [false]; (func(): await show.pull_back(); back[0] = true).call(); var k := 0
    for i in [1, 5, 0, 2]: if show.stuck_at.has(i) and show.g.loose.has(i): show.later(1.10 + 0.09 * k, func(): if alive(g): show.recall(i, 0.50)); k += 1
    await until(func(): return back[0] or not alive(g), 5.0); await until(func(): return show.g.loose.is_empty() or not alive(g), 2.0); show.stuck_at.clear()
## 上からの花。食い込むと、背中が空く
func dive() -> void:
    var g := gen; var S := hip(); var ex := clampf((Vector2(S.x, S.z - 9.4).length() - 2.5) * 0.07, 0.0, 0.7); var t0 := T; var c0 := [false]; gcut = c0; tip("回る盾は、床へ食い込むまで引きつける")
    rush(t0, 2.56 + ex, 2.90 + ex, 56.0, 1.1); expose(t0, 3.05 + ex, "back", "盾が食い込んだ。背中の継ぎ目を斬る"); show.later(2.0 + ex, func(): if alive(g): fx.warn(boss.W(Vector3(clampf(me().x, -4.2, 4.2), 5, me().z)), 2.4, 0.66, true))
    await show.dive(func(): return c0[0] or T - t0 > 6.8 + ex or not alive(g), true); hole = ""; gcut = []
    if alive(g) and foes.warden.hp > 0.0: show.g.tw("crouch", 0.75, 0.3); await show.settle(); if alive(g): await home_()
## 空いていない所を斬ると、盾に弾かれる
func clang() -> void:
    var k := int(m.combat_state) * 10 + int(m.strike_index); if k == clang_k or float(rig.call("get_clip_time")) < 0.14: return
    clang_k = k; if flat(me(), hip()) > 3.9: return
    snd("guard", 0.9); show.g.flash("sh1", 0.9); var p := W().lerp(show.g.hub_at(), 0.45); p.y = W().y + 1.4; fx.shards(p, 9, 0.12, 8.0); tip("前の盾は斬れない")
## 継ぎ目を断たれて、本体が崩れ落ちる。核の殻が開く
func enter_end() -> void:
    var g := gen; freeze(); hole = ""; var q: Node3D = show.g; stand("core", Vector3(2.8, 5, 6.4)); if show.sweep != null: show.sweep.clear()
    q.manual = false; q.loose.clear(); show.stuck_at.clear(); q.limp = [Vector3.ZERO, Vector3.ZERO]; q.position = Vector3(0, 5, -0.2); q.yaw = PI; q.rotation = Vector3(0, PI, 0); q.s.merge({"wall": 0.0, "bloom": 0.0, "spin": 0.0, "lean": 0.0, "glide": 0.0, "rear": 0.0}, true); q.plant(); q.advance(0.0)
    await show.fell(); if not alive(g): return
    show.shell_off(); await wait(0.9); if not alive(g): return
    for n in ["盾へ", "肩へ"]: map.spot(n).on = true
    camset(0.01); cut = true; game_cam(99.0); release(); say()
func finale() -> void:
    freeze(); show.collapse(); await wait(6.0); if not over: m.goal_reached()
