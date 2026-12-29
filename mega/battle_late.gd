extends "res://mega/battle_climb.gd"
## 第2甲板から結末まで。敵の動きは台本(script_climb.gd)の技をそのまま使い、ここは進行、急所、当たり判定、カメラ、途中からの再開を持つ。
## 場面: deck2(重りを落とす) → hoist(てんびんで上がる) → deck3(大鉤に扉を破らせる) → conv → bed(頭) → 壊れた頭 → もがく首 → sh0〜3・keel(内部) → core(本体) → pl0・pl1(核)
const SAVE := "mega_point"      # 倒された時に、次の出撃を始める場面
const LATE := ["deck2", "hoist", "deck3", "conv", "bed", "sh0", "sh1", "sh2", "sh3", "keel", "core", "pl0", "pl1"]
const LCAM := {"deck2": {"r": 7.8, "h": 3.4, "x": 0.0, "w": 0.10, "yaw": 0.0, "up": 2.4, "ahead": 5.0}, "hoist": {"r": 7.4, "h": 3.4, "x": 0.0, "w": 0.10, "yaw": 0.0, "up": 2.2, "ahead": 5.0},
    "deck3": {"r": 7.8, "h": 3.2, "x": 0.4, "w": 0.06, "yaw": 0.0, "up": 2.2, "ahead": 5.0}, "door": {"r": 17.0, "h": 6.8, "x": 0.0, "w": 0.0, "yaw": 0.0, "up": 3.6, "ahead": 4.0, "fov": 72.0, "k": 1.4}, "door2": {"r": 7.4, "h": 3.3, "x": 0.0, "w": 0.24, "yaw": 0.0, "up": 2.4, "ahead": 5.0}, "conv": {"r": 7.4, "h": 3.4, "x": 0.0, "w": 0.06, "yaw": 0.0, "up": 3.4, "ahead": 5.0},
    "bed": {"r": 8.6, "h": 3.2, "x": 0.0, "w": 0.18, "yaw": 0.0, "up": 2.8, "ahead": 5.0}, "reap": {"r": 12.4, "h": 3.9, "x": 0.0, "w": 0.18, "yaw": 0.0, "up": 3.4, "ahead": 5.0, "fov": 66.0}, "mad": {"r": 9.4, "h": 4.2, "x": 0.0, "w": 0.16, "yaw": 0.0, "up": 2.6, "ahead": 5.0}, "raw": {"r": 10.4, "h": 3.0, "x": 0.0, "w": 0.16, "yaw": 0.0, "up": 4.6, "ahead": 5.0}, "hole": {"r": 8.0, "h": 4.0, "x": 0.0, "w": 0.20, "yaw": 0.0, "up": 0.6, "ahead": 4.0},
    "shaft": {"r": 5.6, "h": 3.4, "x": 0.0, "w": 0.30, "yaw": 0.0, "up": 0.4, "ahead": 4.0}, "keel": {"r": 5.8, "h": 2.7, "x": 0.0, "w": 0.35, "yaw": 0.0, "up": 1.0, "ahead": 5.0}, "core": {"r": 8.6, "h": 3.5, "x": 0.0, "w": 0.34, "yaw": 0.0, "up": 1.9, "ahead": 4.0, "fov": 66.0},
    "rise": {"r": 7.0, "h": 3.4, "x": 0.0, "w": 0.30, "yaw": 0.0, "up": 2.4, "ahead": 4.0, "fov": 66.0}}
const VENT := [-14.0, -5.0]; const JET := [-27.4, -20.6]
var busy := false; var pt := ""; var lt := 0.0; var mv := Vector3.ZERO; var alarm := Vector2(-9, -9); var was_w := Vector3.ZERO; var scald := 0.0
var sg1_t := 1.6; var sg2_t := 1.2; var pod_t := 1.0; var lifted := false; var dropped := false; var knocked := false

func setup(main: Node3D, args: Dictionary) -> void:
    var k: String = args.get("start", ""); if k != "": args["intro"] = "0"
    super.setup(main, args)
    if k != "": jump(k); m.target_hp = roundi(m.BATTLE_HP * left()); m._refresh_hp_bar(); boss.advance(DT); place(); aims(); cut = true; _camera(DT); view = cam.global_transform; wear_view()
func reset() -> void:
    boss.near(0); super.reset(); map.build_late(boss); go_at = Vector3.INF; hv_t = 3.0; busy = false; pt = ""; hole = ""; gstage = 0; lifted = false; dropped = false; knocked = false; carrier = ""; show.mad = false; show.stuck = false; show.up_ = false; hint_ham = false
    if show.wave != null: show.wave.clear()
    var add := func(id: String, n: String, s: String, aim: Callable, when := Callable()) -> void: foes[id] = {"name": n, "hp": 1.0, "surf": s, "aim": aim, "when": when}
    add.call("sg1", "小砲台", "deck2", func(): return boss.wat("sg_1")); add.call("strut", "支柱の錠", "deck2", func(): return boss.wat("strut", Vector3(0, 1.55, 0)))
    add.call("brake", "ブレーキ", "hoist", func(): return boss.wat("crane_hook", Vector3(0, 1.75, -1.2)), func(): return dropped and not lifted)
    add.call("sg2", "小砲台", "deck3", func(): return boss.wat("sg_2"))
    add.call("horn", "顎の関節", "bed", mouth); add.call("face", "顎の関節", "bed", mouth, func(): return foes.horn.hp <= 0.0); add.call("raw", "顎の骨格", "bed", mouth, func(): return foes.face.hp <= 0.0)      # 名前は前の版の区切りのまま: horn=1つ目の関節 face=2つ目 raw=骨格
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
        "S7": boss.zone({"R": true}); boss.near(1); map.bed_poly(-38.8, -23.0, -10.8, 10.8); stand("bed", Vector3(2.4, 30, -32.0)); pt = "S6"; enter_mad.call_deferred()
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
        "deck3": return ("door" if boss.parts.shutter.visible else "door2") if foes.sg2.hp <= 0.0 else "deck3"
        "bed": return "raw" if show.stuck and show.mad else "reap" if reaping else {"S7": "mad", "S9": "hole"}.get(pt, "bed")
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
        "deck3" when foes.sg2.hp <= 0.0 and boss.parts.shutter.visible: return boss.W(Vector3(q.x - 18.0, 25.0, q.z - 8.6))      # 大鉤と扉とセラが、1枚に入る向き
        "deck3": return boss.W(Vector3(10.6, 25.0, -4.0)) if foes.sg2.hp <= 0.0 else boss.W(Vector3(q.x - 0.6, 26.0, 40.0))
        "conv": return boss.W(Vector3(q.x, 32.0, -40.0))
        "bed": return boss.W(Vector3(0, 24, -10)) if pt == "S9" else show.rear() + boss.transform.basis * Vector3(lean_x, 0, 0)
        "sh0" when not leap.is_empty(): return boss.W(Vector3(0, 24, -10))
        "sh0", "sh1", "sh2", "sh3": return boss.W(Vector3(0, 12.0, -60.0))
        "keel": return boss.W(Vector3(0, 8.0, 0))
        "core": if foes.warden.hp > 0.0 and warden != null and is_instance_valid(show.g): return show.g.chest_at()
    return boss.wat("kcore")
func tip(t: String) -> void: if hint != t: hint = t; hint_t = 5.0
func say() -> void:
    if not surf in LATE: super.say(); return
    match surf:
        "deck2" when dropped: scene("", "てんびんに乗る", "flick")
        "deck2": scene("", "重りを作る", "slash")
        "hoist": scene("", "第3甲板へ" if lifted else "ブレーキを外す", "flick" if lifted else "slash")
        "deck3" when foes.sg2.hp > 0.0: scene("", "第3甲板を進む", "wait,run")
        "deck3" when boss.parts.shutter.visible: scene("", "大鉤に扉を破らせる", "run,wait,side")
        "deck3": scene("", "廃品コンベアへ", "flick")
        "conv": scene("", "廃品コンベアを駆け上がる", "wait,flick")
        "bed" when pt == "S9": scene("", "開いた穴から、中心部へ", "flick")
        "bed" when pt == "S7": scene("", "壊れた頭が怒り狂う", "side,slash")
        "bed": scene("", "荷台で頭と戦う", "side,slash")
        "sh0", "sh1", "sh2", "sh3": scene("", "船底まで降りる", "flick")
        "keel": scene("", "機体の真ん中へ", "wait,run")
        "core" when foes.warden.hp > 0.0: scene("", "ガーディアン", "side,around,slash")
        "core": scene("", "核を壊す", "flick")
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
    lock_on = foe != "" and not show.up_; lock = foes[foe].aim if foe != "" else goal; cam_at = goal
func can_reach() -> bool:
    if not surf in LATE: return super.can_reach()
    return not busy and foe != "" and foes[foe].surf == surf and is_open(foe)
func can_hit(id: String) -> bool:
    if not surf in LATE: return super.can_hit(id)
    return can_reach() or (not busy and foes.has(id) and foes[id].surf == surf and foes[id].hp > 0.0 and is_open(id))
func is_open(id: String) -> bool:
    if id in HEADS: return show.stuck or jaw_tip().y < W().y + 3.4      # 顎が手の届く高さにある間は、いつでも斬れる
    if id != "warden": return true
    if hole == "" or not is_instance_valid(show.g): return false
    var d: Vector3 = (W() - show.g.hub_at()) * Vector3(1, 0, 1); var z: Vector3 = Vector3(sin(show.g.rotation.y), 0, cos(show.g.rotation.y)); return d.dot(z) < 0.6 if hole == "back" else d.dot(z) > 0.0
const HEADS := ["horn", "face", "raw"]
func jaw_tip() -> Vector3: return boss.wat("jaw", Vector3(0, -1.4, 7.0))
## 荷台の頭を斬る所は、あごの関節。1つ目は近い側、2つ目は残った側。骨格が出たら、光る動力の筒
var js := 1.0
func mouth() -> Vector3:
    var bone: bool = boss.jaw_n >= 2; var d: float = (W() - boss.wat("head")).dot(boss.parts.head.global_basis.x)
    if boss.jaw_n == 1: js = 1.0 if boss.jb[-1.0] else -1.0
    elif boss.jaw_n >= 3: js = boss.jx
    elif absf(d) > 1.0 or not show.stuck: js = 1.0 if d > 0.0 else -1.0      # 正面では、印を左右に行き来させない
    return hinge(js, bone)
func club(d: Vector3) -> void: hurt_by(d, 40.0, true)
func hit(id: String, raw: float) -> bool:
    if id in HEADS and not show.stuck: raw *= 0.5      # 食い込んでいない間は浅い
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
        show.stuck = false; show.boom(foes.raw.aim.call(), 1.4, 0.6); boss.break_jaw(4 if foes.raw.hp <= 0.0 else 3, false, js); fx.shards(foes.raw.aim.call(), 16, 0.4, 9.0)
        if foes.raw.hp <= 0.0: note("die", "raw"); quit_act(); show.mad = false; carrier = ""; show.boom(boss.wat("head", Vector3(-1, 0.4, 3.6)), 2.4, 1.0); snd("break", 1.0); boss.tw("bed", 0.0, 0.6, "in")
        else: show.hurt_head(Vector3(-0.8, 0.5, 0.35), 1.1)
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
            note("die", k); show.stuck = false; var q := joint_at(js); var out: Vector3 = boss.parts.head.global_basis.x.normalized() * js; show.boom(q, 1.8, 0.8); boss.break_jaw(1, false, js); fx.shards(q, 20, 0.45, 9.0); fx.spark(q, out * 5.0 + Vector3.UP * 2.0, 40, 12.0)
            show.burst_pipe("head", Vector3(3.7 * js, -1.9, 2.8), Vector3(js, -0.5, 0.3), 2.6, 0.8); snd("break", 1.0); show.hurt_head((boss.transform.basis.inverse() * -out) * 0.9 + Vector3(0, 0.5, 0.3), 1.0); tip("around,slash")
        "face": note("die", k); show.stuck = false; quit_act(); boss.rig.take(); show.boom(joint_at(js), 1.8, 0.9); fx.shards(joint_at(js), 20, 0.45, 9.0); snd("break", 1.0)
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
var bit := false; var reaping := false; var lean_x := 0.0      # なぎ払いの溜めの間だけ、少し引いて、頭の回り込んだ方へ画面を寄せる。操作はそのまま
func after(dt: float) -> void:
    super.after(dt)
    if surf == "bed": lean_x = lerpf(lean_x, clampf((boss.transform.affine_inverse() * boss.wat("head")).x - me().x, -11.0, 11.0) * 0.95 if reaping else 0.0, 1.0 - exp(-4.5 * dt))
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
            if show.stuck: var u := Map.xz(show.hit_u).normalized(); o.append({"c": at.call(show.hit_c) + u * 4.0, "u": u, "h": Vector2(5.6, 3.7)})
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
        "pl1": tip("slash")

# ---- 敵
func enemies(dt: float) -> void:
    if surf == "ground" and foes.track.hp > 0.0 and peek != "open" and not busy and not over:      # 近づくまでは、上の砲台が足元を狙う
        if flat(W(), boss.W(TRACK)) > 7.0: heavy(dt)
    elif not busy and not over and hd in ["", "done"]: heavy(dt)
    if not surf in LATE: super.enemies(dt); return
    if over or busy: return
    match surf:
        "deck2": e_deck2(dt)
        "deck3": e_deck3(dt)
        "bed": if show.mad: e_rocks()
        "keel": e_keel(dt)
## 重い砲撃。主砲、中砲台、ミサイルが順番に、セラの今いる所を狙う。射線の通らない物は飛ばす
const HEAVY := {"ground": ["mt_L0", "gun", "pod_L0"], "E": ["gun", "mt_L0", "pod_L0"], "C": ["pod_L0", "gun", "mt_L0"], "A": ["gun", "pod_L0", "mt_L0"], "deck1_f": ["pod_L0", "gun"], "deck2": ["gun"], "deck3": ["gun"]}
var hv_t := 3.0; var hv_n := 0
func heavy(dt: float) -> void:
    if not HEAVY.has(surf) or not leap.is_empty() or (surf == "deck3" and foes.sg2.hp <= 0.0): return
    hv_t -= dt; if hv_t > 0.0: return
    hv_t = 4.2; var l: Array = HEAVY[surf]; var at_ := spot_at(Vector2.ZERO); var to: Vector3 = boss.transform.affine_inverse() * at_
    for i in l.size():
        var k: String = l[(hv_n + i) % l.size()]
        if k.begins_with("pod"):
            if show.missile(k, at_, 1.7, 2.0): barrage(k, [Vector2(-2.0, -1.6), Vector2(1.8, 2.2)], 1.8, 2.0); hv_n += i + 1; note("heavy", k); return
        elif [3.0, 5.0, 8.0, 12.0, 16.0].any(func(a): return boss.arms.arc_ok(k, to, a)):
            if k == "gun": show.shell(k, func(): return at_, 2.3, 3.2, 0.62, [3.0, 5.0, 8.0, 12.0, 16.0])
            else: show.shell(k, func(): return at_, 1.6, 2.4, 0.40, [3.0, 5.0, 8.0, 12.0, 16.0])
            hv_n += i + 1; note("heavy", k); return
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
    await back_off(Vector3(26.4, 0, 50.0), 0.62, 1.5); if not alive(g): return
    await wait(0.18); if not alive(g): return
    await back_off(Vector3(24.4, 0, 61.0), 0.62, 1.3); if not alive(g): return
    map.whole(false); await until(func(): return boss.s.snap >= 0.86, 4.0); if not alive(g): return
    film(up_shot(), 2.2); await wait(0.4); if not alive(g): return
    await dock_roar(1.0, 1.05); if not alive(g): return
    boss.tw("jaw", 8.0, 0.5); eyes(0.0); gun_t = 1.4; game_cam(1.8); release(); mobs.set_stage("ground"); say()
## 首が外から見下ろす。触ればすぐ戻る
func glance() -> void:
    var g := gen; loom(Vector3(29.0, 26.4, 4.0), 212.0, 23.0); await wait(3.65); if not alive(g): return      # 首が機体を越えてくるまでは、そのまま動かせる
    # 肩越しに、外から覗き込む顔を見上げる。触れば、すぐ元の画面へ戻る。この間は撃たれない
    var at := me(); if threatened() or foes.sg1.hp <= 0.0: at.y = -1.0
    if at.y > 0.0: peek = "end"; film(func(t): return [boss.W(Vector3(maxf(11.8, at.x - 2.6), 17.7, at.z - 5.6 + minf(t, 4.0) * 0.12)), at_face(at), 62.0], 1.7)
    await wait(1.65); if not alive(g): return
    await loom_roar(0.8, 1.0); if not alive(g): return
    if peek == "end": peek = ""; game_cam(1.6)
    boss.tw("jaw", 8.0, 0.6); eyes(0.0); neck_home(); await wait(5.0); if alive(g): boss.arms.aim("gun", Vector2(0.0, -8.0))
func at_face(from: Vector3) -> Vector3: var h: Vector3 = boss.wat("head", Vector3(0, -0.6, 3.0)); return boss.W(from + Vector3.UP * 2.2).lerp(h, 0.80)
func e_deck2(dt: float) -> void:
    if peek == "end": safe = maxf(safe, 0.3); return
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
    var g := gen; quit_act(); snd("clank", 1.0); snd("winch", 0.9); boss.tw("jib", boss.s.jib + 1.7, 0.20, "in"); boss.tw("jib", 24.5, 3.1, "io", 0.42); boss.tw("jib", 23.6, 0.42, "io", 3.52); boss.tw("swing", 0.20, 0.7); boss.tw("swing", 0.05, 2.4, "io", 0.8); later.append(rise_dust); map.spot("台へ").on = false; lifted = true; safe = 2.4; peek = "ride"
    film(func(t): return [boss.W(Vector3(55, 22.0 + t * 0.6, -14.0 - t * 1.0)), boss.W(Vector3(18.0, 20.4, -19.8)), 60.0], 2.4); await wait(2.5); if not alive(g): return
    if peek == "ride": peek = ""; game_cam(1.6)
    await until(func(): return boss.s.jib > 24.3, 3.0); if not alive(g): return
    # 腕が止め金に当たって止まり、吊られた台だけがしばらく揺れる
    boss.s.shake = 0.45; snd("clank", 1.0); snd("creak", 0.7); boss.tw("swing", 0.30, 0.35); boss.tw("swing", 0.0, 4.5, "io", 0.4); var pv: Vector3 = boss.wat("crane_jib"); fx.spark(pv, Vector3.DOWN * 2.0, 14, 7.0); fx.dust(pv, 1.2, 6); map.spot("第3甲板へ").on = true; say()
## 動き始めのひと滑り。歯止めが外れて落ち、軸から火花とほこりが落ちる
func rise_dust() -> void:
    var g := gen; var pv := func() -> Vector3: return boss.wat("crane_jib")
    fx.spark(pv.call(), Vector3.DOWN * 2.0, 16, 8.0); boss.s.shake = maxf(boss.s.shake, 0.32); fx.dust(boss.wat("crane_tray"), 1.4, 6)
    await wait(0.42); if alive(g): snd("creak", 0.8)
    for i in 8: fx.dust(pv.call() + Vector3(randf_range(-0.6, 0.6), -0.5, 0), 0.5, 1); await wait(0.36); if not alive(g): return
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
    b.s.hooktip = pin; b.tw("tipw", 1.0, 0.9); b.tw("hookyaw", 0.0, 0.8); b.tw("hook", sw.call(0.80), 1.05); snd("chain", 0.8); freeze()
    film(func(t): return [b.W(Vector3(37.0 - t * 0.5, 33.0, 29.0 - t * 0.4)), b.W(Vector3(15.0, 28.0, 9.0)), 74.0], 1.6); await wait(2.6); if not alive(g): return      # 外から来る大鉤と、閉じた扉を引いた絵で見せる
    camset(0.01); game_cam(1.4); release(); say(); go_at = b.W(Vector3(12.0, 22.5, 10.2))
    var t := 0.0
    while alive(g):      # 扉の前へ来るまで、外で揺れて待つ
        var q0 := me(); t += DT; var am := 0.11 * smoothstep(0.0, 1.2, t); b.s.hook = sw.call(0.80 + am * sin(t * 1.55) + 0.018 * sin(t * 4.1)); b.s.hookyaw = 9.0 * smoothstep(0.0, 1.5, t) * sin(t * 0.93); if fmod(t, 4.05) < DT and t > 1.0: snd("chain", 0.35)
        if t > 0.4 and q0.x < 13.6 and q0.z > 8.0 and q0.z < 12.4 and leap.is_empty(): break
        await ticked
    go_at = Vector3.INF; if not alive(g): return
    fx.warn(b.W(Vector3(11.0, 22.5, 10.2)), 2.4, 1.2, true); snd("lock", 0.7); snd("winch", 0.8); snd("creak", 0.6); b.tw("hookyaw", 0.0, 0.5); var q1: float = asin(clampf((b.s.hook.x - pin.x) / 9.1, -1.0, 1.0)); t = 0.0
    while t < 0.62: t += DT; b.s.hook = sw.call(lerpf(q1, 0.94, smoothstep(0.0, 0.56, t))) + Vector3(0.05 * sin(t * 58.0), 0.04 * sin(t * 71.0), 0) * smoothstep(0.3, 0.6, t); await ticked; if not alive(g): return      # 鎖を巻いて、さらに外へ引き上げる
    fx.dust(b.W(b.s.hook), 1.0, 4); snd("chain", 1.0)
    snd("swing", 1.0); var q := 0.94; var w := 0.0; var done := false
    while q > -0.31:
        w -= 9.8 * 3.2 / 9.1 * sin(q) * DT + 0.9 * DT; q += w * DT; b.s.hook = sw.call(q)
        if not done and (me() + Vector3.UP * 1.2).distance_to(b.s.hook - Vector3(0, 3.0, 0)) < 2.1: done = true; hurt_by(Vector3(-1, 0, -0.2), 46.0, true)
        await ticked; if not alive(g): return
    b.parts.shutter.visible = false; show.boom(b.W(Vector3(10.6, 24.4, 7.6)), 2.4, 1.0); fx.shards(b.W(Vector3(10.6, 24.4, 7.6)), 26, 0.5, 10.0); snd("break", 1.0); snd("slam", 1.0); if not done: struck(b.W(Vector3(10.8, 22.5, 9.2)), 1.9, 46.0, true)
    map.spot("コンベアへ").on = true; say(); presses(); later.append(func(): camset(0.9)); w = 1.1
    # 扉を抜けて勢いを失い、ねじれながら振り戻って、外側で止まった所から引き上げられる
    b.tw("hookyaw", -22.0, 0.7, "out"); b.tw("hookyaw", 14.0, 1.3, "io", 0.7); b.tw("hookyaw", 0.0, 1.2, "io", 2.0)
    for i in 150:
        w -= 9.8 * 3.2 / 9.1 * sin(q) * DT; w *= 1.0 - 0.35 * DT; q += w * DT; b.s.hook = sw.call(q); await ticked; if gen != g: return
        if i > 40 and w <= 0.0: break
    snd("winch", 0.5); b.tw("tipw", 0.0, 1.0); b.tw("hook", Vector3(23, 27, 20), 1.0, "io"); b.tw("hook", Vector3(23, 24, 27), 1.2, "io", 1.0)
func presses() -> void:
    var g := gen
    while alive(g) and surf in ["deck3", "conv"]:
        boss.tw("press", -0.07, 0.24, "out"); await wait(0.25); if not alive(g): return      # 少し持ち上がってから落ちる
        boss.tw("press", 1.0, 0.2, "in3"); await wait(0.2); if not alive(g): return
        boss.tw("press", 0.965, 0.07, "out"); boss.tw("press", 1.0, 0.10, "in", 0.07); if surf == "conv": fx.spark(boss.W(Vector3(9.4, 28.75, -2.25)), Vector3(-2, 1.5, 1), 7, 8.0); fx.spark(boss.W(Vector3(11.8, 28.75, -2.25)), Vector3(2, 1.5, 1), 7, 8.0)
        if surf == "conv": snd("slam", 0.55); boss.s.shake = maxf(boss.s.shake, 0.22)
        if surf == "conv": fx.slam(boss.W(Vector3(10.6, 28.55, -2.25)), 1.5)
        struck(boss.W(Vector3(10.6, 28.55, -2.25)), 1.5, 42.0, true); await wait(0.45); boss.tw("press", 0.0, 0.5); if surf == "conv": fx.steam(boss.W(Vector3(12.6, 31.0, -2.25)), Vector3(4.0, 1.5, 0), 0.5)
        await wait(1.50)      # 上がり切ってから走っても、くぐり抜けられる長さ

# ---- 荷台の頭
## 首が荷台へ回り込む道。[秒, (向き, 半径, 高さ), 顔の左右, 顔の上下]
const ROUND := [[0.0, Vector3(0, 35.7, -1.7), 0.0, 8.0], [0.55, Vector3(0, 34.8, -2.9), 0.0, 17.0], [1.55, Vector3(2, 29.5, 15.0), 0.0, -8.0], [2.3, Vector3(18, 26.5, 23.0), 16.0, 4.0], [3.05, Vector3(85, 24.0, 21.0), 85.0, 14.0], [3.8, Vector3(150, 21.5, 15.5), 150.0, 22.0], [4.4, Vector3(178, 22.0, 9.0), 178.0, 20.0]]
func enter_bed() -> void:
    var g := gen; var b := boss; save("S6"); freeze(); mobs.set_stage(""); b.zone({"R": true}); b.parts.shutter.visible = false; key = Vector3(-0.66, 0.62, -0.43); map.bed_poly(-38.8, -23.0, -10.8, 10.8); stand("bed", Vector3(2.4, 30, -29.0))
    film(func(t): var f: Vector3 = show.face(); return [b.W(Vector3(-4.5 + t * 0.5, 32.4, -41.0)), b.W(Vector3(3.0, 33.5, -14.0)).lerp(f, 0.42), 70.0], 99.0); b.near(2)
    b.arms.aim("gun", Vector2(120.0, -10.0)); snd("winch", 1.0); b.tw("cowl", 1.0, 0.55, "bounce", 0.12); b.tw("sway", 0.0, 0.4); b.s.shake = 0.5; var rig: RefCounted = b.rig; rig.take(); var t := 0.0; var seen := Engine.has_meta("mega_bed"); Engine.set_meta("mega_bed", true)
    if not seen: await wait(0.12); if not alive(g): return
    # 沈んで、真上へ起き上がり、機体を大きく回り込んで、目の前へ下りてくる。2回目からは、越えてくる所から見せる
    rig.begin(); rig.idle = 0.25; rig.f = 1.6; rig.z = 0.85; b.tw("free", 1.0, 0.6, "io"); b.s.watch = 0.0; var a := ROUND.duplicate(); a[0] = [0.0, b.polar(rig.p), rig.e.x, rig.e.y]; var said := 0; var from := 0.0
    if not seen: t = 0.35
    if seen: a[0] = ROUND[0]; t = 2.3; from = 2.3; var q0 := way_at(a, t); rig.p = show.unpol(q0[0]); rig.to = rig.p; rig.e = Vector3(q0[1], q0[2], 0); rig.look = rig.e; b.s.free = 1.0; b.s.cowl = 1.0; said = 1
    while t < 4.4:
        t += DT; var q := way_at(a, t); rig.to = show.unpol(q[0]); rig.turn(q[1], q[2]); b.s.jaw = lerpf(b.s.jaw, 9.0 + 5.0 * smoothstep(1.0, 2.4, t), 0.05)
        if said == 0 and t > 0.6: said = 1; snd("clank", 1.0); snd("creak", 1.0); rig.rings.append({"t": 0.0, "k": 0.8, "s": 1.0}); b.s.shake = maxf(b.s.shake, 0.4)
        if said == 1 and t > 2.6: said = 2; snd("drag", 0.8); snd("creak", 0.7)
        if fmod(t, 0.12) < DT and t > maxf(0.6, from) and t < 4.0: fx.add_puff(b.wat("arm", Vector3(randf_range(-1.0, 1.0), -1.3, randf_range(3.0, 15.0))), Vector3(0, -4.0, 0), 0.34, 0.9, Color("8f8578"), false, 1.3)
        await ticked; if not alive(g): return
    rig.f = 0.85; rig.z = 0.58; rig.idle = 0.6; t = 0.0
    while t < 0.6: t += DT; show.hover(20.0); await ticked; if not alive(g): return      # 目の前へ下りて、行き過ぎて、止まる
    if not await show.bellow({"k": 1.0, "pre": 0.8, "hold": 0.9 if seen else 1.35}): return
    if not alive(g): return
    b.near(1); camset(0.01); game_cam(1.8); release(); say(); fight_head()
func fight_head() -> void:
    var g := gen; var n := 0; show.stuck_sec = 4.2
    while alive(g) and foes.horn.hp > 0.0:
        if n % 2 == 1: await hammer(1.45, 1.8)      # 食らいつきを2回見せた後に、振り下ろしを混ぜる
        else: await show.lunge(0.85, false, 0.75 if n == 0 else 0.4)
        if not alive(g): return
        boss.tw("jaw", 12.0, 0.3); await show.lunge(0.85, true, 0.6); n += 1
    while alive(g) and foes.face.hp > 0.0:
        await wait(0.35); await reap(); if not alive(g): return
        await show.lunge(0.8, true, 0.7); if alive(g) and foes.face.hp > 0.0: await hammer(1.35, 1.6)
    if alive(g): enter_mad()
func hammer(air: float, hold: float) -> void:
    if not hint_ham: hint_ham = true; tip("away")
    await show.hammer(air, hold)
var hint_ham := false
## あごを床すれすれへ下ろし、床の前半分をなぎ払う。体をねじって溜め、重く出て、後半で速くなる。最後は反対の壁へぶつかって、はね返る
func reap() -> void:
    reaping = true; camset(0.5); await _reap(); reaping = false; if surf == "bed": camset(0.9)
func _reap() -> void:
    var g := gen; var b := boss; var rig: RefCounted = b.rig; rig.take(); rig.free_(); rig.idle = 0.3; rig.f = 1.1; rig.z = 0.75; b.tw("jaw", 14.0, 0.3); b.heat("eye", 1.0); var sd := 1.0 if me().x < 0.0 else -1.0; var t := 0.0; var said := false
    for i in 3: fx.warn(b.W(Vector3(-6.4 + i * 6.0, 30, -26.0)), 3.4, 1.2, true)
    show.rev(1.1); snd("lock", 0.7); snd("creak", 0.6); var at_ := func(x: float, y: float, yaw: float) -> Vector3: return show.within(Rig.wrist(Vector3(x, 30.0 + y, -29.0), Vector3(yaw, 10, 0), 26.0))
    while t < 1.2:      # 横へ回って沈み、顔をそむけるように引いて溜める。あごは床に触れて震える
        t += DT; var u := smoothstep(0.0, 0.62, t); var w := smoothstep(0.55, 1.12, t); var tr := smoothstep(0.7, 1.15, t); if w > 0.5: rig.f = 1.6
        rig.to = at_.call((6.2 + 1.2 * w) * sd, lerpf(3.4, 0.35, u) + 0.5 * w, 180.0 + 8.0 * sd) + Vector3(0.07 * sin(t * 61.0), 0.06 * sin(t * 73.0), 2.4 * smoothstep(0.0, 0.7, t)) * Vector3(tr, tr, 1.0); rig.turn(180.0 + (8.0 + 17.0 * w) * sd, 9.0 + 5.0 * w, 4.0 * sd * w)
        if not said and t > 0.6: said = true; b.tw("jaw", 34.0, 0.5, "io"); snd("clank", 0.6); fx.steam(b.wat("head", Vector3(3.6 * sd, -0.6, 1.4)), Vector3(4.0 * sd, 3.5, 2.0), 0.8)
        await ticked; if not alive(g): return
    snd("swing", 1.0); snd("drag", 1.0); var done := false; var a: Vector3 = rig.p; var e0: Vector3 = rig.e; b.s.bite = 0.5; t = 0.0; var i := 0
    while t < 0.58:
        t += DT; i += 1; var x := clampf(t / 0.58, 0.0, 1.0); var u := lerpf(x * x, smoothstep(0.0, 1.0, x), 0.45); var yaw := lerpf(180.0 + 22.0 * sd * (1.0 - smoothstep(0.10, 0.55, x)), 180.0 - 16.0 * sd, smoothstep(0.55, 1.0, x))      # 鼻先は遅れて付いてきて、後半で追い越す
        rig.put(a.lerp(at_.call(-7.6 * sd, 0.15, 180.0 + 6.0 * sd * sin(PI * x)), u) + Vector3(0, -0.4 * sin(PI * u), 0), DT); rig.e = Vector3(lerpf(e0.x, e0.x + wrapf(yaw - e0.x, -180, 180), minf(1.0, t / 0.12)), lerpf(e0.y, 10.0, minf(1.0, t / 0.15)), lerpf(4.0 * sd, -3.5 * sd, x))
        var h := Map.xz(b.at("head", Vector3(0, 0, 0.5))); var e := Map.xz(b.at("jaw", Vector3(0, -1.4, 7.0))); var q := Map.xz(me())
        if i % 3 == 0: fx.dust(b.wat("jaw", Vector3(0, -1.4, 7)), 1.7, 5); fx.spark(b.wat("jaw", Vector3(fx.rng.randf_range(-2.6, 2.6), -1.7, 6.6)), b.transform.basis * Vector3(3.0 * sd, 2.4, -1.0), 5, 9.0)      # あごの刃が床をこする
        if not done and Geometry2D.get_closest_point_to_segment(q, h, e).distance_to(q) < 2.3: done = true; hurt_by(b.transform.basis * Vector3(-0.8 * sd, 0, -0.6), 44.0, true)
        await ticked; if not alive(g): return
    # 反対の壁へぶつかり、はね返って、首だけが行き過ぎる
    var hit_: Vector3 = b.wat("head", Vector3((3.9 if b.at("head", Vector3(3.9, -1.6, 2.6)).x * -sd > b.at("head", Vector3(-3.9, -1.6, 2.6)).x * -sd else -3.9), -1.6, 2.8)); snd("slam", 0.9); b.s.shake = maxf(b.s.shake, 0.34)
    fx.spark(hit_, b.transform.basis * Vector3(3.0 * sd, 3.0, 0.0), 22, 12.0); fx.shards(hit_, 9, 0.28, 8.0); fx.dust(b.W(Vector3(-11.4 * sd, 30.2, (b.transform.affine_inverse() * hit_).z)), 1.8, 7)
    rig.free_(); rig.f = 1.0; rig.z = 0.42; rig.v = Vector3(5.5 * sd, 2.2, 0.0); rig.ev = Vector3(-46.0 * sd, 30.0, 0.0); rig.clank(1.0); b.tw("bite", 0.0, 0.3); b.tw("jaw", 16.0, 0.5, "bounce"); b.heat("eye", 0.0); t = 0.0
    while t < 0.4: t += DT; rig.to = at_.call(-6.0 * sd, 1.5, 180.0); rig.turn(180.0 - 4.0 * sd, 12.0); await ticked; if not alive(g): return
## 頭の半分が砕けて、怒り狂う
func enter_mad() -> void:
    var g := gen; freeze(); save("S7"); show.stuck = false; key = Vector3(-0.66, 0.62, -0.43); stand.call_deferred("bed", Vector3(2.4, 30, -33.0)); await show.crack_head(); if not alive(g): return
    carrier = "bed"; show.quake(); show.slides(); show.cannon(); show.missiles(); camset(0.3); game_cam(2.4); release(); say(); mobs.set_stage("bed"); show.stuck_sec = 3.6; var n := 0
    while alive(g) and foes.raw.hp > 0.0:
        for q in ([[0.60, 0.40], [0.60, 0.30], [0.65, 0.35]] if n == 0 else [[0.55, 0.45], [0.55, 0.30]]): await show.lunge(q[0], false, q[1]); if not alive(g): return
        await show.lunge(0.72, true, 0.35); if not alive(g) or foes.raw.hp <= 0.0: break
        await hammer(1.15, 1.3); n += 1
    if alive(g): enter_thrash()
func e_rocks() -> void:
    var q: Vector3 = show.loc(me())
    for n in show.rocks: if scald <= 0.0 and is_instance_valid(n) and leap.is_empty() and Vector2(n.position.x - q.x, n.position.z - q.z).length() < 1.35: scald = 0.9; hurt_by(Vector3(0, 0, -1), 14.0, false, true)
## もがく首が、背中を壊して道を開ける
func enter_thrash() -> void:
    var g := gen; freeze(); show.mad = false; carrier = ""; mobs.set_stage(""); map.bed_poly(-38.8, -31.2, -4.2, 10.6); for q in gouges + pits: q.queue_free()
    gouges.clear(); pits.clear(); stand("bed", Vector3(8.6, 30, -37.4)); boss.near(2); await show.S8(); if not alive(g): return
    save("S9"); stand("bed", Vector3(3.2, 30, -36.0)); open_way(); release(); say()
func open_way() -> void: map.spot("穴へ").on = true; boss.near(1); camset(0.01); cut = true; game_cam(99.0)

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
func bottom() -> void: air.background_color = Color("081218"); boss.parts.bed.visible = false; show.seat_guard(Engine.has_meta("mega_wake")); camset(0.01); cyaw = 0.0; cut = true; game_cam(99.0)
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
    air.background_color = Color("081218"); boss.parts.bed.visible = false; show.indoors(true); room = AABB(Vector3(-7.9, 5.3, -9.2), Vector3(15.8, 13.0, 22.4)); show.seat_guard(true)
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
## 今の動きから読んだ、sec 秒後にいる所。読むのは走る速さまで。払い(回避)の伸びは読まないので、引きつけて払えば外れる
func ahead(sec: float) -> Vector3: var q := me() + mv.limit_length(4.4) * clampf(sec, 0.0, 0.6) * 0.92; return Vector3(clampf(q.x, -5.9, 5.9), q.y, clampf(q.z, -6.2, 5.8))
## 目の前の攻撃が当たりに来ている間か(払いを必ず回避にするため)
func threatened() -> bool:
    if T > alarm.x and T < alarm.y: return true
    var w := W()
    for q in get_tree().get_nodes_in_group("mega_warn"): if absf(w.y - q.position.y) < 3.0 and Vector2(w.x - q.position.x, w.z - q.position.z).length() < float(q.get_meta("r")) + 1.2: return true
    return false
func brush(extra := 0.0) -> bool:
    for q in arms_now(): if q[0].y < 9.6 and flat(me(), q[0]) < q[1] + 0.35 + extra: return true
    return false
func watch(D: Dictionary, clk: Array, dmg: Array) -> void:
    var g := gen
    for i in D.hits.size():
        while alive(g) and clk[0] < D.hits[i] - 0.10:
            if clk[0] > D.hits[i] - 0.55: alarm = Vector2(T, T + 0.68)
            await ticked
        while alive(g) and clk[0] < D.hits[i] + 0.12:
            if brush(): hurt_by(boss.transform.basis * (me() - hip()), dmg[i][0], dmg[i][1]); break
            await ticked
func slap() -> void: var clk := [0.0]; watch(M.SLAP_, clk, [[28.0, false], [50.0, true]]); await show.technique(M.SLAP_, {}, clk)
func combo() -> void: var clk := [0.0]; tip("around"); watch(M.COMBO_, clk, [[24.0, false], [24.0, false], [28.0, false], [28.0, false], [46.0, true]]); await show.technique(M.COMBO_, {}, clk)
## 時刻 a から b まで、触れたら1回だけ当てる
func rush(t0: float, a: float, b: float, dmg: float, extra := 0.0) -> void:
    var g := gen; alarm = Vector2(t0 + a - 0.55, t0 + b); while alive(g) and T - t0 < a: await ticked
    while alive(g) and T - t0 < b:
        if brush(extra): hurt_by(boss.transform.basis * (me() - hip()), dmg, true); return
        await ticked
func expose(t0: float, a: float, k: String, t: String) -> void:
    var g := gen; while alive(g) and T - t0 < a: await ticked
    if alive(g) and foes.warden.hp > 0.0: hole = k; tip(t)
## 盾の花の突進。背骨が伸び切ると、背中が空く
func bloom() -> void:
    var g := gen; var t0 := T; var c0 := [false]; gcut = c0; rush(t0, 1.14, 1.80, 52.0, 0.25); expose(t0, 1.95, "back", "背骨が伸び切った。背中の継ぎ目を斬る")
    await show.bloom(func(): return c0[0] or T - t0 > 5.8 or not alive(g)); hole = ""; gcut = []
## 鎌首をもたげて、滑り込みながら薙ぐ
func snake() -> void: tip("wait,side"); rush(T, 2.62, 3.05, 48.0, -0.55); await show.snake()
## 盾を4枚続けて投げ、殴り込む。投げた間は、胸が空く
func toss() -> void:
    var g := gen; var clk := [0.0]; var D: Dictionary = M.THROW_.duplicate(); var to: Array = []; for i in 4: to.append(Vector3(0, 5, 0))
    D["at"] = to; tip("slash"); aim_shields(D, clk, to); await show.technique(D, {}, clk); if not alive(g): return
    var c1 := [0.0, false]; var t0 := T; gcut = c1; watch(M.PUNCH_, c1, [[44.0, true]]); expose(t0, 1.15, "front", "がら空きの胸を斬る"); show.later(4.9, func(): if gcut == c1: c1[1] = true; hole = "")
    await show.technique(M.PUNCH_, {}, c1); hole = ""; gcut = []; if alive(g): await home_()
func aim_shields(D: Dictionary, clk: Array, to: Array) -> void:
    var g := gen
    for i in 4:
        while alive(g) and clk[0] < D.throw[i][4] - 0.08:
            var q := ahead(0.44); q = Vector3(clampf(q.x, -5.6, 5.6), 5.0, clampf(q.z, -5.8, 5.4)); for j in i: if flat(q, to[j]) < 1.7: q += (q - (to[j] as Vector3) + Vector3(0.1, 0, 0.1)).normalized() * 1.7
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
    var g := gen; var S := hip(); var ex := clampf((Vector2(S.x, S.z - 9.4).length() - 2.5) * 0.07, 0.0, 0.7); var t0 := T; var c0 := [false]; gcut = c0; tip("wait,side")
    rush(t0, 2.56 + ex, 2.90 + ex, 56.0, 0.1); expose(t0, 3.05 + ex, "back", "盾が食い込んだ。背中の継ぎ目を斬る"); show.later(2.0 + ex, func(): if alive(g): fx.warn(boss.W(Vector3(clampf(me().x, -4.2, 4.2), 5, me().z)), 2.4, 0.66, true))
    await show.dive(func(): return c0[0] or T - t0 > 6.8 + ex or not alive(g), true); hole = ""; gcut = []
    if alive(g) and foes.warden.hp > 0.0: show.g.tw("crouch", 0.75, 0.3); await show.settle(); if alive(g): await home_()
## 空いていない所を斬ると、盾に弾かれる
func clang() -> void:
    var k := int(m.combat_state) * 10 + int(m.strike_index); if k == clang_k or float(rig.call("get_clip_time")) < 0.14: return
    clang_k = k; if flat(me(), hip()) > 3.9: return
    snd("guard", 0.9); show.g.flash("sh1", 0.9); var p := W().lerp(show.g.hub_at(), 0.45); p.y = W().y + 1.4; fx.shards(p, 9, 0.12, 8.0); tip("noslash,around")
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
