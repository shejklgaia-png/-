extends "res://mega/battle_late.gd"
## ガーディアン戦と、奥の核。
## 体力 100〜60 / 60〜30 / 30〜0 の3段階で、立ち方・速さ・技の組み合わせが変わる(曲の構成が変わる所に合わせてある。切り替わりは phase で知らせる)。
## 40%を切ると、外の大クレーンと大鉤が、壁を破って割り込む。
## いつでも斬れる。前へ出した盾が、刃の道を実際にふさいでいる時だけ弾かれる。技の後の隙は、深く入る。
signal phase(n: int)
const M := preload("res://mega/gmove.gd"); const Cranes := preload("res://mega/cranes.gd"); const Heart := preload("res://mega/heartstone.gd")      # 戦いの途中で初めて読むと、その1コマが止まる
const FLOORS := [0.60, 0.30, 0.0]; const TEMPO := [1.0, 1.07, 1.14]; const WILD := 0.40
const BARE := 0.55            # 隙でない時に斬った時の入り方
const FULL := 62.0            # 1回の隙で、これだけ斬られたら身を起こす
const KIT := [["slap", "toss", "bloom", "snake"], ["slap", "combo", "toss", "dive", "snake", "bloom"], ["combo", "dive", "toss", "snake", "bloom"]]
const FIRST := ["bloom", "snake", "combo"]      # 段階の初めの見せ技
const BLIND := ["cage", "shove", "stamp"]      # 足元と背後に居座る相手へ
const CLOSE := ["slap", "combo"]; const FAR := ["toss", "dive"]; const RUSH := ["bloom", "snake"]
const NEAR := 4.4
const DOOR := Vector3(0.8, 5.0, -33.6)      # 船底の通路の入口。ここから再開する
const HALL := AABB(Vector3(-7.9, 5.3, -9.2), Vector3(15.8, 13.0, 22.4)); const DEEP := AABB(Vector3(-7.45, 5.3, -9.2), Vector3(14.9, 13.0, 41.0))
var gcut: Array = []; var clang_k := -1; var last := ""; var fars := 0; var back_ := false; var deep := 0.0; var cuts := 0; var cranes: Node3D = null; var wild := false; var crane_t := 0.0; var log_t: Array = []

func reset() -> void:
    _counter_from = INF
    _counter_blocked = false
    _blocked_jaw_job = -1
    super.reset(); foes.warden.aim = func(): return show.g.hub_at() if back_ else show.g.chest_at()
    last = ""; fars = 0; linger = 0.0; show.caged = false; wild = false; back_ = false; M.stance = 0; show.tempo = 1.0; show.pinned = cornered; corner_ = false
func hip() -> Vector3: return gl(show.g.parts.hip)
func gl(n: Node3D) -> Vector3: return (show.g.get_parent() as Node3D).global_transform.affine_inverse() * n.global_position
## 狭い奥の通路と核の部屋では、カメラもその形の中に収める
func cam_keep(p: Vector3) -> Vector3:
    if surf != "core" or foes.warden.hp > 0.0 or room.size == Vector3.ZERO: return super.cam_keep(p)
    var q: Vector3 = into(p); var o := me(); q = q.clamp(room.position, room.end); var k := smoothstep(11.0, 13.8, q.z); q.x = clampf(q.x, -lerpf(7.4, 1.30, k), lerpf(7.4, 1.30, k)); var d := Vector2(q.x - o.x, q.z - o.z).length(); var top := lerpf(18.0, 8.6, k)
    if q.z > 21.4: var v := Vector2(q.x, q.z - 27.0); var m_ := maxf(4.4, 1.30 if q.z < 22.2 else 0.0); if v.length() > m_ and q.z > 22.2: v = v.limit_length(m_); q.x = v.x; q.z = v.y + 27.0; top = 10.8
    q.y = minf(o.y + lerpf(3.1, float(cs.h), smoothstep(2.0, 6.0, d)), top); return boss.transform * q
func into(w: Vector3) -> Vector3: return boss.transform.affine_inverse() * w      # 場面の座標 → 機体の座標

# ---- 入る・再開する
func enter_core() -> void:
    var g := gen; save("S10"); freeze(); stand("core", Vector3(-0.2, 5, -5.6)); boss.parts.bed.visible = false
    if Engine.has_meta("mega_wake"): quick_wake()
    else:
        show.later(0.2, func(): if alive(g): stand("core", Vector3(-0.2, 5, -2.4)))
        if cranes == null: cranes = Cranes.new(); cranes.setup(self)
        for i in 9: show.later(0.5 + 0.1 * i, func(): if cranes.made == i: cranes.step())
        await show.wake(); if not alive(g): return
    Engine.set_meta("mega_wake", true); start_duel()
## 2回目からは、降り立った所から始める
func quick_wake() -> void:
    if show.sky.a > 1.5: show.sky = air.background_color
    air.background_color = Color("081218"); boss.parts.bed.visible = false; show.indoors(true); room = HALL; show.seat_guard(true)
    boss.lost = 1.0; boss.limp = true; boss.s.merge({"neck": show.REST_NECK, "pitch": show.REST_PITCH, "jaw": 11.0, "bite": 0.68, "slump": 1.0}, true)
## 負けた後の再開: 船底の通路へ入る瞬間。奥に、降り立ったガーディアンが見えている
func at_corridor() -> void:
    Engine.set_meta("mega_wake", true); quick_wake(); room = AABB(); stand("keel", DOOR); pt = "S10"; bottom()
func start_duel() -> void:
    stone(); hole = ""; clean = false
    if cranes == null: cranes = Cranes.new(); cranes.setup(self)
    cranes.ready_(); cranes.mend()
    camset(0.01); cut = true; game_cam(99.0); release(); say(); fight_guard()

# ---- 段階と、技の選び方
var warden_tempo := 1.0
var warden_rest := 1.0

func fight_guard() -> void:
    show.tempo = TEMPO[0] * warden_tempo
    var g := gen; var n := 0; var st := 0; show.fight_on(); phase.emit(0); await show.stride(Vector3(0, 5, 6.8), 1.0)
    while alive(g) and foes.warden.hp > 0.0:
        await show.settle(); if not alive(g): return
        if st != gstage: st = gstage; n = 0; phase.emit(st); show.tempo = TEMPO[st] * warden_tempo; await show.rally(st); if not alive(g): return
        var k: String = FIRST[st] if n == 0 else pick()
        if not wild and foes.warden.hp <= WILD: wild = true; k = "storm"
        note("move", k); log_t.append(k); fars = fars + 1 if k in FAR else 0; last = k if k != "storm" else "dive"
        _counter_blocked = false
        await call(k); n += 1; if not alive(g): return
        if foes.warden.hp > 0.0: await wait(0.22 * warden_rest / TEMPO[st])
## 直前と同じ技は出さない。遠い技が2回続いて、まだ離れていれば、必ず突進
func pick() -> String:
    var l: Array = KIT[gstage].filter(func(k): return k != last); var near_ := flat(me(), hip()) < NEAR; var by_ := func(s: Array) -> Array: return l.filter(func(k): return k in s)
    if blind():      # 足元か背後: 遠くへ向ける技は出さない
        l = BLIND.filter(func(k): return k != last and (k != "shove" or back_ and hip().z < 6.4) and (k != "stamp" or back_)); if not back_ or last == "cage": l += KIT[gstage].filter(func(k): return k in CLOSE and k != last)      # 檻ばかり続けず、振り向きざまの払いと連撃を混ぜる
        if l.is_empty(): l = ["cage"]
        return l[randi() % l.size()]
    if near_ and randf() < 0.7 and not by_.call(CLOSE).is_empty(): l = by_.call(CLOSE)
    elif fars >= 2 and not near_: l = by_.call(RUSH)
    elif not near_: l = by_.call(FAR + RUSH)
    return l[randi() % l.size()]
## 足元(体の真下)か、背後にいる
func blind() -> bool: return back_ and flat(me(), hip()) < 6.0 or flat(me(), hip()) < 2.5
var linger := 0.0      # 死角に居続けている秒数
## 相手を壁ぎわへ追い詰めていて、もう前へ出る必要が無い
var corner_ := false
func cornered() -> bool:
    var p := me(); var w := maxf(absf(p.x) - 4.4, -4.9 - p.z); corner_ = flat(p, hip()) < (4.9 if corner_ else 3.8) and w > (-0.8 if corner_ else 0.0); return corner_

# ---- 斬れるか
## セラの刃から急所までの道を、いま前へ出している盾がふさいでいるか
var scr_n := -1; var scr := -1; var half := Vector2.ZERO
func screened() -> int:
    if scr_n == tick_n: return scr
    scr_n = tick_n; scr = -1; var g: Node3D = show.g; var a := me() + Vector3.UP * 1.3; var z: Vector3 = into(foes.warden.aim.call())
    if half == Vector2.ZERO: var bx: AABB = preload("res://mega/mega_kit.gd").hit(g.shields[0].mesh).get_aabb(); half = Vector2(bx.size.x, bx.size.y) * 0.47
    for i in 6:
        var t: Transform3D
        if g.loose.has(i):
            if show.stuck_at.has(i) or show.hooping: continue      # 回る輪の盾は、斬る道をふさがない
            t = g.loose[i]
        elif (g.front_on and g.s.wall > 0.55) or (i == g.one_i and g.s.one > 0.6): t = g.slot(i)
        else: continue
        var iv := t.affine_inverse(); var p := iv * a; var q := iv * z; if p.z * q.z > 0.0: continue
        var h := p.lerp(q, p.z / (p.z - q.z)); if absf(h.x) < half.x and absf(h.y) < half.y: scr = i; return scr
    return scr
func up_high() -> bool: return hip().y > 9.3
func is_open(id: String) -> bool:
    if id != "warden": return super.is_open(id)
    return is_instance_valid(show.g) and not up_high() and screened() < 0
# 重機は部位と本体で同じ耐久を使う。1回の命中で適用するのは片方だけ。
const CounterTuning = preload("res://scripts/bittaran_tuning.gd")
var counter_id := ""
var _counter_back := false
var _counter_mats: Array[ShaderMaterial] = []

var _counter_blocked := false
var _blocked_jaw_job := -1
# 固有の開口演出がない近接技は、最終判定の後から動作終了まで。
# hole を変更すると通常防御や技の中断条件も変わるので分けておく。
var _counter_from := INF

func _warden_opening() -> bool:
    if hole != "":
        return hole != "back" or back_
    return _counter_from < INF and show.clk[0] >= _counter_from

func bite(deep: bool, tell: float) -> void:
    _counter_blocked = false
    await super.bite(deep, tell)

func counter_contact() -> void:
    _counter_blocked = true
    if surf == "bed":
        _blocked_jaw_job = boss.rig.job

func sync_counter() -> void:
    var next := ""
    if live and not over and not busy and foe != "" and foes[foe].hp > 0.0:
        if (foe == "head" and hd == "stuck" and not _counter_blocked) or (foe in HEADS and show.stuck and _blocked_jaw_job != boss.rig.job):
            next = foe
        elif foe == "warden" and not _counter_blocked and _warden_opening() and is_open(foe):
            next = foe
    if next == counter_id and (next != "warden" or _counter_back == back_):
        return
    for mat in _counter_mats:
        thru.counter_light(mat, 0.0)
    _counter_mats.clear()
    counter_id = next
    _counter_back = back_
    if next == "warden":
        for key in (["hub", "vert"] if back_ else ["body"]):
            _counter_mats.append(show.g.mats[key])
    elif next != "":
        for key in (["head", "jaw", "horn"] if next == "horn" else ["head", "jaw"]):
            _counter_mats.append(boss.mats[key])
    for mat in _counter_mats:
        thru.counter_light(mat, 1.0)

func hit(id: String, raw: float) -> bool:
    if counter_id != "" and id == counter_id:
        raw *= CounterTuning.COUNTER_MULTIPLIER
    if id == "core": var gone := super.hit(id, raw); hit_core(); return gone
    if id != "warden": return super.hit(id, raw)
    var was: float = foes.warden.hp; var lo: float = FLOORS[gstage]; if was <= 0.0 or not is_open(id): return false
    if hole == "": raw *= BARE
    var p: Vector3 = foes.warden.aim.call(); fx.shards(p, 5, 0.18, 7.0); boss.s.shake = maxf(boss.s.shake, clampf(raw / 70.0, 0.15, 0.45)); foes.warden.hp = maxf(lo, was - raw / durability[id]); note("hit", [id, snappedf(foes.warden.hp, 0.01)]); cuts += 1; deep += raw
    var u: Vector3 = (show.g.transform.basis.inverse() * ((hip() - me()) * Vector3(1, 0, 1))).normalized(); var k := 1.0 if hole != "" else 0.72; show.g.flinch(Vector3(150 if back_ else -135, 150 * (1 - 2 * (cuts % 2)), 95 * (1 - 2 * (cuts % 2))) * k, u * 3.4 * k)      # 斬られた側へ肩が流れ、頭が遅れて振れる
    if deep >= FULL and not gcut.is_empty(): gcut[-1] = true
    if foes.warden.hp > lo + 0.001: return false
    foes.warden.hp = lo; later.append(broke_part.bind(id)); return lo <= 0.0
func flash(id: String) -> void:
    if id != "warden": super.flash(id); return
    for q in (["hub", "vert"] if back_ else ["body"]): show.g.flash(q, 0.55 if hole != "" else 0.40)
## 区切りまで削った
func broke_part(id: String) -> void:
    if id != "warden": super.broke_part(id); return
    show.boom(foes.warden.aim.call(), 1.0, 0.5, "", 0.0 if foes.warden.hp <= 0.0 else 1.0); if not gcut.is_empty(): gcut[-1] = true
    if foes.warden.hp <= 0.0: note("die", "warden"); quit_act(); hole = ""; enter_end(); return
    gstage = mini(gstage + 1, 2)
## 盾に弾かれた
func clang() -> void:
    var k := int(m.combat_state) * 10 + int(m.strike_index); if k == clang_k or float(rig.call("get_clip_time")) < 0.14: return
    clang_k = k; var i := screened(); if i < 0 or flat(me(), hip()) > 4.4: return
    var g: Node3D = show.g; var t: Transform3D = g.loose[i] if g.loose.has(i) else g.slot(i); var p: Vector3 = boss.W(t.origin).lerp(W() + Vector3.UP * 1.3, 0.35); snd("guard", 0.9); g.flash("sh%d" % i, 0.9); fx.shards(p, 9, 0.12, 8.0); tip("noslash,around")

# ---- 1コマ
func before(dt: float) -> void:
    super.before(dt)
    if surf == "core" and warden != null and foes.warden.hp > 0.0 and is_instance_valid(show.g):
        var z := Vector3(sin(show.g.rotation.y), 0, cos(show.g.rotation.y)); var d := (me() - hip()).dot(z); back_ = d < (0.35 if back_ else -0.35)      # 後ろへ回ったら、狙いは背骨の継ぎ目へ
        linger = linger + dt if blind() and act != "hurt" else maxf(0.0, linger - dt * 2.0)
        if wild and not busy and cranes != null: butt_in(dt)
## 開発用の数字に出す、今いる所の名前
const PLACE := {"ground": "重機の足元", "deck1_f": "第1甲板 前", "deck1_m": "第1甲板 中", "deck1_r": "第1甲板 後", "roof": "屋根", "deck2": "第2甲板", "deck3": "第3甲板", "bed": "顔との戦い", "sh0": "縦穴", "keel": "船底の通路", "core": "ガーディアン"}
func after(dt: float) -> void:
    super.after(dt); Engine.set_meta("sera_place", str(PLACE.get(surf, surf)) + (" クレーン" if surf == "core" and cranes != null and cranes.made >= 9 and cranes.busy() > 0 else ""))
    if surf == "core" and act == "strike" and warden != null and foes.warden.hp > 0.0: clang()
    if surf == "core" and foes.warden.hp <= 0.0 and live:
        if show.dimmed: show.ember()
        deep_dt(dt); bleed(dt)

# ---- 当たる。盾・拳・体が、実際に触れた時だけ
func arms_now() -> Array:
    var o := [[hip(), 1.15]]; for i in show.g.loose: if not show.stuck_at.has(i): o.append([(show.g.loose[i] as Transform3D).origin, 1.55])
    for k in ["handL", "handR"]: o.append([gl(show.g.parts[k]), 1.05])
    return o
## 今の動きから読んだ、sec 秒後にいる所。読むのは走りだけ。払い(回避)の間は、いまいる所しか狙えない
func ahead(sec: float, deep_ := 5.8) -> Vector3: var q := me() + (mv.limit_length(4.4) if act == "run" else Vector3.ZERO) * clampf(sec, 0.0, 0.6) * 0.92; return Vector3(clampf(q.x, -5.9, 5.9), q.y, clampf(q.z, -6.2, deep_))      # deep_: 部屋の奥(背骨の根元の側)へ、どこまで狙うか
func brush(extra := 0.0) -> bool:
    for q in arms_now(): if q[0].y < 9.6 and flat(me(), q[0]) < q[1] + 0.35 + extra: return true
    return false
func from_hip() -> Vector3: return boss.transform.basis * (me() - hip())
func watch(D: Dictionary, clk: Array, dmg: Array) -> void:
    var g := gen
    for i in D.hits.size():
        while alive(g) and clk[0] < D.hits[i] - 0.10:
            if clk[0] > D.hits[i] - 0.55: alarm = Vector2(T, T + 0.68)
            await ticked
        while alive(g) and clk[0] < D.hits[i] + 0.12:
            if brush(): hurt_by(from_hip(), dmg[i][0], dmg[i][1]); break
            await ticked
## 突進の当たり。技の時計で a から b まで、触れたら1回だけ。体の通る線から見て、セラのいる側(左右の近い方)へ弾き出す。壁が近ければ反対側へ
func rush(a: float, b: float, dmg: float, extra := 0.0) -> void:
    var g := gen; var jb: int = show.job; var k: Array = show.clk; var was := hip(); var go := Vector3.ZERO; await ticked
    while alive(g) and jb == show.job and k[0] < a:
        if k[0] > a - 0.6: alarm = Vector2(T, T + 0.2)
        await ticked
    was = hip()
    while alive(g) and jb == show.job and k[0] < b:
        alarm = Vector2(T, T + 0.1); var h := hip(); go = go.lerp((h - was) * Vector3(1, 0, 1), 0.5); was = h
        if brush(extra): hurt_by(boss.transform.basis * aside(h, go), dmg, true); return
        await ticked
func aside(h: Vector3, go: Vector3) -> Vector3:
    var p := me(); if go.length() < 0.001: go = p - h
    go.y = 0.0; go = go.normalized(); var r := Vector3(-go.z, 0, go.x); var d := (p - h).dot(r); var s := signf(d) if absf(d) > 0.05 else (1.0 if (-p).dot(r) > 0.0 else -1.0)
    var gap := func(k: float) -> float: var u: Vector3 = r * k; var x: float = (6.4 - p.x * signf(u.x)) / maxf(absf(u.x), 0.01); var z: float = ((6.0 - p.z) if u.z > 0.0 else (p.z + 6.4)) / maxf(absf(u.z), 0.01); return minf(x, z)
    if gap.call(s) < 2.2 and gap.call(-s) > gap.call(s): s = -s
    return r * s + go * 0.25
func struck_by(u: Vector3, dmg: float) -> void: hurt_by(boss.transform.basis * u, dmg, true)      # クレーンが、動いている向きへ弾く
## 隙。時計が a を過ぎたら、深く斬れる
func expose(a: float, k: String) -> void:
    var g := gen; var jb: int = show.job; await ticked; while alive(g) and jb == show.job and show.clk[0] < a: await ticked
    if alive(g) and jb == show.job and foes.warden.hp > 0.0: hole = k; deep = 0.0; tip("around,slash" if k == "back" else "slash"); vent()
## 隙の間は、背中の輪が開いて、背骨の継ぎ目から熱い蒸気を吐く。斬れる所が、見て分かる
func vent() -> void:
    var g := gen; var h := hole; if not show.g.front_on: show.g.tw("gap", 0.46, 0.35)
    # 開き始めだけ鳴らし、蒸気の描画周期で鳴り直さない。
    if alive(g) and h != "": snd("mob_vent", 0.76)
    while alive(g) and hole == h and hole != "":
        var z: Vector3 = show.g.transform.basis.z; var p: Vector3 = into(show.g.hub_at()) if h == "back" else into(show.g.chest_at()); fx.steam(boss.W(p - z * 0.3), boss.transform.basis * (-z * 1.6 + Vector3(randf_range(-1.6, 1.6), 1.8, 0)), 0.34); await wait(0.16)
## 隙。空く側は、その時に相手がいる側
func open_at(a: float) -> void:
    var g := gen; var jb: int = show.job; await ticked; while alive(g) and jb == show.job and show.clk[0] < a: await ticked
    if alive(g) and jb == show.job: expose(0.0, "back" if back_ else "front")
func shut() -> void:
    if hole != "": snd("mob_shield", 0.54)
    hole = ""; gcut = []; show.g.tw("gap", 0.22, 0.3)
## 隙の終わり: 十分に斬られたか、時間が来たら
func spent(c0: Array, most: float) -> Callable:
    var g := gen; var t0 := [-1.0]; return func() -> bool:
        if t0[0] < 0.0: t0[0] = T
        return c0[0] or T - t0[0] > most or not alive(g)

# ---- 技
func slap() -> void:
    var k := [0.0]
    watch(M.SLAP_, k, [[28.0, false], [50.0, true]])
    _counter_from = float(M.SLAP_.hits[-1]) + 0.12
    await show.technique(M.SLAP_, {}, k)
    _counter_from = INF
## 連撃。途中で背後へ回られたら、振りと振りの間で止まり、背後を薙ぎ払う
func combo() -> void:
    var g := gen; var k := [0.0]; var D: Dictionary = M.COMBO_.duplicate(); var turned := [0.0, false]; tip("around"); watch(M.COMBO_, k, [[24.0, false], [24.0, false], [28.0, false], [28.0, false], [46.0, true]])
    D["raw"] = true; D["quit"] = func(t: float) -> bool:
        turned[0] = turned[0] + DT if back_ and act != "hurt" else 0.0; if turned[0] < 0.14 or t < 0.70 or t > M.COMBO_.hits[-1] - 0.30: return false      # 最後の一撃まで進んだら、そのまま振り切る
        for h in M.COMBO_.hits: if t > h - 0.30 and t < h + 0.12: return false
        turned[1] = true; return true
    _counter_from = float(D.hits[-1]) + 0.12
    await show.technique(D, {}, k)
    _counter_from = INF
    if not alive(g) or foes.warden.hp <= 0.0: return
    if turned[1]: note("move", "reap"); await reap_back()
## 背後への薙ぎ払い。盾が通った向きにいて、届く長さの中なら当たる。飛ばす向きは、外側と、盾の進む向きを合わせた向き
func reap_back() -> void:
    var g := gen; var c0 := [false]; gcut = c0; tip("run"); reap_hit(); open_at(1.76); await show.reap(spent(c0, 1.5)); if not alive(g) or foes.warden.hp <= 0.0: return
    shut(); await leave()
func reap_hit() -> void:
    var g := gen; var jb: int = show.job; await ticked
    while alive(g) and jb == show.job and show.clk[0] < show.REAP_GO:
        if show.clk[0] > show.REAP_GO - 0.45: alarm = Vector2(T, T + 0.2)
        await ticked
    if not alive(g) or jb != show.job: return
    var was: float = show.reap_blade().x
    while alive(g) and jb == show.job and show.clk[0] < 1.80:
        alarm = Vector2(T, T + 0.1); await ticked; if not alive(g) or jb != show.job or show.reap_arm == "": return
        var z: Vector2 = show.reap_blade(); var u := me() - hip(); var turn_ := angle_difference(was, z.x); var p := angle_difference(was, atan2(u.x, u.z)); was = z.x
        if p * turn_ >= 0.0 and absf(p) <= absf(turn_) + 0.05 and Vector2(u.x, u.z).length() < z.y + 0.30: var o := (u * Vector3(1, 0, 1)).normalized(); note("reap", [snappedf(show.clk[0], 0.01), snappedf(Vector2(u.x, u.z).length(), 0.1), snappedf(z.y, 0.1)]); hurt_by(boss.transform.basis * (o * 0.6 + Vector3.UP.cross(o) * signf(turn_)), 50.0, true); return
## 背後の相手を、振り返らずに踏みつける。床の白い衝撃の中にいると当たる。踏んだ後は、しばらく立てない
func stamp() -> void:
    var g := gen; var c0 := [false]; gcut = c0; tip("run"); stamp_hit(); open_at(1.70); await show.stamp(spent(c0, 1.7)); if not alive(g) or foes.warden.hp <= 0.0: return
    shut(); await leave()
func stamp_hit() -> void:
    var g := gen; var jb: int = show.job; await ticked
    while alive(g) and jb == show.job and show.clk[0] < show.STAMP_HIT:
        if show.clk[0] > show.STAMP_HIT - 0.65: alarm = Vector2(T, T + 0.2)
        await ticked
    if not alive(g) or jb != show.job: return
    var p := gl(show.g.parts["footR" if show.side > 0.0 else "footL"]); var d := flat(me(), p); note("stamp", [snappedf(d, 0.01)]); if d < show.STAMP_R + 0.30: hurt_by(boss.transform.basis * (me() - p), 48.0, true)
## 突進の後は、約半分の確率で、腕で払いながら飛び退る
func leave() -> void:
    var g := gen; var sw := randf() < 0.5 and hip().z < 9.9; if opt.has("sweep"): sw = opt.sweep == "1"      # 奥で払うと、盾が壁に入る
    if sw: note("move", "sweep"); swat()
    if sw:
        _counter_blocked = false
        _counter_from = 0.92
    await show.leave(sw)
    _counter_from = INF
    if alive(g): shut()
func swat() -> void:
    var g := gen; var jb: int = show.job; await ticked
    while alive(g) and jb == show.job and show.clk[0] < 0.62:
        if show.clk[0] > 0.05: alarm = Vector2(T, T + 0.2)
        await ticked
    while alive(g) and jb == show.job and show.clk[0] < 0.92:
        var h := gl(show.g.parts["handR" if show.side > 0.0 else "handL"]); var u := from_hip().normalized()
        if flat(me(), h) < 1.75 or flat(me(), hip()) < 1.7: hurt_by(u + boss.transform.basis * ((h - hip()) * Vector3(1, 0, 1)).normalized() * 0.8, 32.0, true); return
        await ticked
## 盾の花の突進。寄ってくる側の反対へ抜ける。背骨が伸び切ると、背中が空く
func bloom() -> void:
    var g := gen; var c0 := [false]; gcut = c0; tip("wait,side"); rush(1.36, 2.02, 52.0, 0.25); expose(2.15, "back")
    await show.bloom(spent(c0, 2.6)); if not alive(g) or foes.warden.hp <= 0.0: return
    shut(); await leave()
## 鎌首をもたげて、滑り込みながら薙ぐ。横の壁ぎわにいる相手には、盾の面を壁へ叩きつける
func snake() -> void:
    var g := gen; var c0 := [false]; gcut = c0; var p := me(); var w := signf(p.x) if absf(p.x) > 4.3 and p.z > -5.4 else 0.0; if opt.has("wall_"): w = float(opt.wall_)
    if w != 0.0: note("move", "crush")
    tip("wait,side"); if w == 0.0: rush(2.62, 3.05, 48.0, -0.55)
    else: rush(2.70, 3.10, 54.0, 0.10)
    expose(3.45, "back"); await show.snake_(spent(c0, 2.4), w); if not alive(g) or foes.warden.hp <= 0.0: return
    shut(); await leave()
## 盾を4枚続けて投げ、殴り込む。投げた間は、胸が空く
func toss() -> void:
    var g := gen; var k := [0.0]; var D: Dictionary = M.THROW_.duplicate(); var to: Array = []; for i in 4: to.append(Vector3(0, 5, 0))
    var cut_ := [false]; var early := func(t: float) -> bool: cut_[0] = linger > 0.7 and (t > 0.80 and t < 0.84 or t > 1.24 and t < 1.40 or t > 1.82 and t < 1.98 or t > 2.42); return cut_[0]      # 投げと投げの間で切り上げる
    D["quit"] = early
    D["at"] = to; tip("run"); aim_shields(D, show.clk, to); await show.technique(D, {}, k); if not alive(g) or foes.warden.hp <= 0.0: return
    if cut_[0]: note("move", "cage"); last = "cage"; await cage(); return
    var c1 := [0.0, false]; gcut = c1; watch(M.PUNCH_, show.clk, [[44.0, true]]); expose(1.15, "front"); var jb: int = show.job; var t0 := T; show.later(4.2, func(): if jb == show.job and gcut == c1: c1[1] = true)
    await show.technique(M.PUNCH_, {}, c1); if not alive(g) or foes.warden.hp <= 0.0: return
    shut(); await home_()
func aim_shields(D: Dictionary, clk: Array, to: Array) -> void:
    var g := gen; var jb: int = show.job; await ticked
    var n0 := hurts; var sore := -9.0
    for i in 4:
        var lead: bool = i == 2; var fix := 0.26 if lead else 0.08
        while alive(g) and jb == show.job and clk[0] < D.throw[i][4] - fix:
            if hurts != n0: n0 = hurts; sore = T
            var q := ahead(0.60) if lead else me()      # いまいる所へ投げる。走り続ければ外れる。3枚目だけは走る先へ来るが、早めに狙いが止まるので、向きを変えるか払えば外れる
            if T - sore < 0.9: var u := (me() - hip()) * Vector3(1, 0, 1); q = me() + Vector3(-u.z, 0, u.x).normalized() * 1.7 * (1.0 if me().x < 0.0 else -1.0) * signf(-u.z if absf(u.z) > 0.01 else 1.0)      # 当たった直後は、脇へ外す。続けて当て続けない
            q = Vector3(clampf(q.x, -5.9, 5.9), 5.0, clampf(q.z, -6.2, 10.5)); for j in i: if flat(q, to[j]) < 1.0: q += (q - (to[j] as Vector3) + Vector3(0.1, 0, 0.1)).normalized() * 0.8
            to[i] = q; await ticked
        if lead: show.g.flash("sh0", 1.0); snd("lock", 0.7)
        while alive(g) and jb == show.job and clk[0] < D.throw[i][4] - 0.08: await ticked
        if not alive(g) or jb != show.job: return
        show.later(0.38, func(): if alive(g): struck(boss.W(to[i]), show.THROW_R, 26.0))
## 盾の檻: 自分のまわりの床を、6枚の盾で一度に突く。続けて、その盾を輪にして回し、広げていく。盾が全部手元に無いので、終わりまで胸も背中も空く
func cage() -> void:
    var g := gen; gcut = [false]; expose(show.CAGE_HIT + 0.24, "back" if back_ else "front"); var o := hip(); hoop_hit()
    await show.cage(func(): alarm = Vector2(T, T + 0.75), func():
        if alive(g) and flat(me(), o) < show.CAGE_R + show.CAGE_REACH + 0.35: hurt_by(boss.transform.basis * (me() - o), 34.0, true))
    if alive(g): shut(); await until(func(): return show.g.loose.is_empty() or not alive(g), 1.0)
## 回る盾の輪。盾の板に実際に触れた時だけ、1回だけ当たる。輪の外と、開いた間から入った内側は当たらない。飛ばす向きは、外側と、盾の回る向きを合わせた向き
func hoop_hit() -> void:
    var g := gen; var jb: int = show.job; await ticked
    while alive(g) and jb == show.job and show.clk[0] < show.HOOP_UP: await ticked
    if alive(g) and jb == show.job: tip("run")
    while alive(g) and jb == show.job and show.clk[0] < show.HOOP_END + 0.10:
        if deep >= FULL and hole != "": snd("mob_shield", 0.54); hole = ""; show.g.tw("gap", 0.22, 0.3)      # 輪の中に入られ続けても、削られるのはここまで
        var r := flat(me(), hip()); if show.clk[0] < show.HOOP_GO and r < 3.4 or show.hooping and r < show.HOOP_R1 + 1.0 and r > show.hoop_r(show.clk[0]) - 0.6: alarm = Vector2(T, T + 0.15)
        if show.hooping:
            for i in 6:
                if not show.g.loose.has(i): continue
                var z: Transform3D = show.g.loose[i]; var d := me() - z.origin; var x := Vector3(z.basis.x.x, 0, z.basis.x.z).normalized(); var u := absf(d.dot(x)); var v := absf(d.dot(x.cross(Vector3.UP)))
                if Vector2(maxf(0.0, u - 1.28), maxf(0.0, v - 0.18)).length() < 0.40:
                    var out := ((me() - hip()) * Vector3(1, 0, 1)).normalized(); hurt_by(boss.transform.basis * (out + Vector3.UP.cross(out) * show.side), 30.0, true); note("hoop", [snappedf(show.clk[0], 0.01), snappedf(r, 0.1)]); return
        await ticked
## 背後の相手ごと、背骨に引かれて壁ぎわまで飛び退る
func shove() -> void:
    var g := gen
    swat()
    rush(0.64, 1.45, 30.0)
    _counter_from = 1.45
    await show.leave(true)
    _counter_from = INF
    if alive(g): shut()
## 檻の盾は、柵にしない。中に残された時も、そのまま歩いて出られる
func blocks() -> Array:
    if surf != "core" or not show.caged: return super.blocks()
    var s: Dictionary = show.stuck_at; show.stuck_at = {}; var o: Array = super.blocks(); show.stuck_at = s; return o
## 壁際へ戻りながら、投げた盾を呼び戻す
func home_() -> void:
    var g := gen; var back := [false]; (func(): await show.pull_back(); back[0] = true).call(); var k := 0
    for i in [1, 5, 0, 2]: if show.stuck_at.has(i) and show.g.loose.has(i): show.later(1.10 + 0.09 * k, func(): if alive(g) and foes.warden.hp > 0.0: show.recall(i, 0.50)); k += 1
    await until(func(): return back[0] or not alive(g), 5.0); await until(func(): return show.g.loose.is_empty() or not alive(g), 2.0); show.stuck_at.clear()
## 上からの花。食い込むと、背中が空く
func dive(up_ := Callable()) -> void:
    var g := gen; var S := hip(); var ex := clampf((Vector2(S.x, S.z - 9.4).length() - 2.5) * 0.07, 0.0, 0.7); var c0 := [false]; gcut = c0; tip("wait,side"); rush(2.56 + ex, 2.90 + ex, 56.0, 0.1); expose(3.05 + ex, "back"); shadow(2.0 + ex)
    await show.dive_(spent(c0, 2.8), up_); if not alive(g) or foes.warden.hp <= 0.0: return
    shut(); show.g.tw("crouch", M.CR[M.stance], 0.3); await show.settle(); if alive(g): await home_()
func shadow(a: float) -> void:
    var g := gen; var jb: int = show.job; await ticked; while alive(g) and jb == show.job and show.clk[0] < a: await ticked
    if alive(g) and jb == show.job: fx.warn(boss.W(Vector3(clampf(me().x, -4.2, 4.2), 5, me().z)), 2.4, 0.66, true)
## 40%を切った瞬間: 吊り上がったガーディアンが見下ろす下で、クレーンが続けて襲い、最後に本体が落ちてくる
func storm() -> void:
    var g := gen; var go := [false]; crane_t = 99.0; tip("run")
    (func():
        await wait(0.9); if not alive(g): return
        snd("roar", 1.0); snd("alarm", 1.0); await wait(0.5)
        for i in 5:
            if not alive(g) or foes.warden.hp <= 0.0: return
            cranes.strike(1.25 if i < 2 else 1.05); await wait(1.15 if i < 2 else 0.95)
        await until(func(): return cranes.busy() < 2 or not alive(g), 2.0); go[0] = true).call()
    await dive(func(): return go[0]); crane_t = 2.0
## 割り込み: ガーディアンが離れている間だけ。隙や、殴り合いの最中には出さない
func butt_in(dt: float) -> void:
    crane_t -= dt; if crane_t > 0.0 or hole != "" or last in CLOSE or flat(me(), hip()) < 5.0: return
    crane_t = [4.2, 4.2, 3.1][gstage] + randf() * 1.2; cranes.strike(1.25)
    if gstage == 2: show.later(0.55, func(): if not busy and foes.warden.hp > 0.0 and hole == "": cranes.strike(1.25))

# ---- 最期と、奥の核
var heart: RefCounted = null; var red := 0.0; var red_to := 0.0; var siren_t := 0.0; var beams: Array = []; var gate_open := false
func enter_end() -> void:
    gen += 1; var g := gen; freeze(); siren_t = 0.0; hole = ""; gcut = []; wild = false; back_ = false; if cranes != null: cranes.stop()
    stone(); await show.last_stand(); if not alive(g): return
    # 奥の門が開き、核の光が通路へ漏れる
    var z0 := clampf(hip().z + 2.4, 4.6, 8.2); film(func(t): return [boss.W(Vector3(1.3 - 0.15 * t, 7.0 + 0.1 * t, z0 + 0.5 * t)), boss.W(Vector3(0.0, 8.3, 15.6)), 60.0], 99.0)
    await wait(0.35); snd("winch", 1.0); snd("steam", 1.0); boss.s.shake = maxf(boss.s.shake, 0.5); boss.tw("gate", 1.0, 1.5, "io"); map.open_heart(); gate_open = true; for i in 4: fx.steam(boss.W(Vector3([1.9, -1.9][i % 2], 6.0 + 2.2 * (i / 2), 14.2)), boss.transform.basis * Vector3([-1.6, 1.6][i % 2], 0.4, -1.6), 0.5)
    await wait(1.55); snd("slam", 0.9); boss.s.shake = maxf(boss.s.shake, 0.35); await wait(0.55); if not alive(g): return
    room = DEEP; go_at = boss.W(Vector3(0, 5, 21.0)); camset(0.01); cut = true; game_cam(99.0); release(); say()
## 核の結晶を、かけらに分けておく
func stone() -> void:
    if heart != null: return
    heart = Heart.new(self); heart.hull()      # かけらへ割るのは、最初に斬られてから(hit_core)
## 外からの引きの画になったら、警報を止める。鳴りかけの音も、すっと消す
func siren_off() -> void:
    siren_t = INF
    if sound != null: sound.hush("siren", 0.25)
## 部屋の色を赤へ。壁の灯りが回る
func redden(k: float) -> void: red_to = k
func deep_dt(dt: float) -> void:
    if red == 0.0 and red_to == 0.0: return
    red = move_toward(red, red_to, dt / 0.8); var a := Vector2(red, fmod(T * 3.9, TAU)); for k in boss.LIT + boss.CRANE: boss.mats[k].set_shader_parameter("alert", a)
    if is_instance_valid(show.g) and warden != null: for k in show.g.mats: (show.g.mats[k] as ShaderMaterial).set_shader_parameter("alert", a)
    if heart != null: heart.put("alert", red)
    siren_t -= dt
    if red_to > 0.3 and siren_t <= 0.0 and pace > 0.9: siren_t = TAU / 3.9; snd("siren", 0.55 + 0.35 * red)
## 斬るたびに、ひびが広がる。明滅が荒くなり、漏れる光が伸び、部屋の明かりも揺れる
var hurt_k := 0.0; var split_k := 0.0; var gape_ := 0.0; var blink_ := 1.0; var wound := Vector3(0, 0, -1.5)
const HOT := 0.55      # 刃の跡が冷めるまで(秒)
var bursting := false; var cuts_ := []; var chip_n := 0; var chip_t := [-1.0, -1.0]; var chip_at := [Vector3.BACK, Vector3.BACK]; var pop_t := [-1.0, -1.0]
func bleed(dt: float) -> void:
    if heart == null or not heart.ready or foes.core.hp >= 1.0 or over or bursting: return
    var k: float = 1.0 - foes.core.hp; hurt_k = lerpf(hurt_k, k, 1.0 - exp(-9.0 * dt)); var q := sin(T * 7.0) + 0.7 * sin(T * 17.3 + 1.0) + 0.5 * sin(T * 31.0); var dip := smoothstep(1.1 - 0.9 * k, 1.6 - 0.6 * k, q)
    blink_ = lerpf(blink_, 1.0 - (0.35 + 0.35 * k) * dip + 0.18 * k, 1.0 - exp(-26.0 * dt)); heart.put("live", clampf(blink_, 0.0, 1.3)); veins(k, dt); boss.s.lamp = 40.0 * lerpf(1.0, clampf(blink_, 0.3, 1.25), 0.65); rays()
## ひびは斬られた瞬間に走り、その後じわじわ伸びる。半分を割ると、小さなかけらが抜け落ち、かけらの間が開き始める
func veins(k: float, dt: float) -> void:
    split_k = maxf(split_k, lerpf(split_k, k, 1.0 - exp(-26.0 * dt))); heart.put("crack", 0.95 * split_k); var w := (0.006 + 0.030 * smoothstep(0.45, 0.95, k)) * smoothstep(0.40, 0.55, k) if heart.whole else 0.0; gape_ = lerpf(gape_, w, 1.0 - exp(-18.0 * dt)); heart.put("gape", gape_); heart.put("shiver", 0.004 * smoothstep(0.70, 0.95, k))
    for i in 2: if heart.whole and pop_t[i] < 0.0 and k >= [0.49, 0.74][i]: pop_t[i] = 0.0
    wane(dt)
## 刃の跡、欠片、抜けたかけらの時計
func wane(dt: float) -> void:
    for i in 2:
        if pop_t[i] >= 0.0: pop_t[i] += dt
        if chip_t[i] >= 0.0: chip_t[i] += dt
    heart.put("pop", Vector2(pop_t[0], pop_t[1])); for i in 2: var a: Vector3 = chip_at[i]; heart.put(["chip_a", "chip_b"][i], Vector4(a.x, a.y, a.z, chip_t[i] if heart.whole else -1.0))
    for i in cuts_.size(): var q: Array = cuts_[i]; q[2] = maxf(0.0, q[2] - dt / HOT); heart.put("c%d" % i, Vector4(q[0].x, q[0].y, q[0].z, q[3])); heart.put("t%d" % i, Vector4(q[1].x, q[1].y, q[1].z, q[2] * q[2]))
## 刃が結晶に触れた所と、走った向き(結晶の座標)
func blade_cut() -> Array:
    var X: Transform3D = (boss.parts.kcore as Node3D).global_transform.affine_inverse(); var s: PackedVector3Array = rig.call("get_blade_world_segment"); var o: PackedVector3Array = m.strike_prev_blade; var f: Vector3 = X * (m.player.global_position + Vector3.UP * 1.9); var u := f.normalized(); var t := Vector3.ZERO
    if s.size() == 2 and int(m.combat_state) == 3: var p := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, X * s[0], X * s[1]); if p.length() > 0.05 and p.length() < 3.2: u = (u * 0.9 + p.normalized()).normalized()
    if s.size() == 2 and o.size() == 2: t = X.basis * (s[1] - o[1])
    t -= u * t.dot(u); if t.length() < 0.02: t = Vector3.UP.cross(u) * [1.0, -1.0, 0.5][chip_n % 3] + Vector3(0, [0.45, 0.6, -1.0][chip_n % 3], 0); t -= u * t.dot(u)
    return [u, t.normalized()]
func rays() -> void:      # ひびから漏れる光の筋
    if beams.is_empty():
        for i in 7:
            var n := MeshInstance3D.new(); var q := CylinderMesh.new(); q.top_radius = 0.05; q.bottom_radius = 0.55; q.height = 1.0; q.cap_top = false; q.cap_bottom = false; q.radial_segments = 14; q.rings = 0; n.mesh = q
            var mt := ShaderMaterial.new(); mt.shader = load("res://mega/beam.gdshader"); mt.set_shader_parameter("cone", 1.0); mt.render_priority = 4; n.material_override = mt; n.set_meta("sera_no_view_edges", true); boss.parts.kcore.get_parent().add_child(n); beams.append(n)
    var o: Vector3 = boss.parts.kcore.position; var bs: Basis = boss.parts.kcore.transform.basis; var F: Basis = heart.face
    for i in 7:
        var on := smoothstep(0.10 + 0.11 * i, 0.24 + 0.11 * i, hurt_k); var n: MeshInstance3D = beams[i]; n.visible = on > 0.01 and heart.mat.get_shader_parameter("fly") == null or on > 0.01 and float(heart.mat.get_shader_parameter("fly")) < 0.0; if not n.visible: continue
        var a := i * 2.399 + 0.5; var th := 0.95 + 0.16 * (i % 4); var l: Vector3 = F * Vector3(sin(th) * cos(a), sin(th) * sin(a), cos(th)); var d := (bs * l).normalized(); var len := (1.6 + 2.6 * hurt_k) * (0.8 + 0.2 * sin(T * 3.0 + i)); var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized(); var w := 0.30 + 0.35 * hurt_k      # 斬られた面の縁から横へ漏れる。見ている側へは向けない
        n.transform = Transform3D(Basis(x * w, -d * len, x.cross(-d).normalized() * w), o + d * (0.8 + len * 0.5)); (n.material_override as ShaderMaterial).set_shader_parameter("power", on * blink_ * (2.2 + 1.6 * hurt_k)); (n.material_override as ShaderMaterial).set_shader_parameter("tint", Color(0.55, 0.95, 1.0).lerp(Color(1.0, 0.86, 0.78), red))
func hit_core() -> void:
    if heart == null or not heart.ready: return
    var K: Transform3D = boss.transform * (boss.global_transform.affine_inverse() * boss.parts.kcore.global_transform); var iv := K.affine_inverse()      # 場面の座標で見た核
    var q := blade_cut()
    if cuts_.is_empty(): wound = ((iv * (W() + Vector3.UP * 3.0)).normalized() + 0.35 * (q[0] as Vector3)).normalized() * 1.5; heart.aim(wound); heart.build()
    cuts_.append([q[0], q[1], 1.0, 0.62 if foes.core.hp > 0.0 and int(m.strike_index) < 2 else 0.95]); if cuts_.size() > 5: cuts_.pop_front()
    chip_at[chip_n % 2] = q[0]; chip_t[chip_n % 2] = 0.0; chip_n += 1
    var p: Vector3 = K * ((q[0] as Vector3) * 1.5); if foes.core.hp > 0.0: fx.spark(p, (W() - p).normalized() * 3.0 + Vector3.UP * 2.0, 10, 7.0)      # とどめの直後は寄りの絵になり、火花が目の前で大きく見えるので出さない
    boss.s.shake = maxf(boss.s.shake, 0.35); if foes.core.hp < 0.95: redden(1.0)
    if boss.s.gem_spin > 0.9: boss.tw("gem_spin", 0.0, 0.35, "out")
    snd("crack", 0.77 if foes.core.hp > 0.5 else 0.96)
    heart.put("flash", 0.12); show.later(0.05, func(): if heart != null: heart.put("flash", 0.0))
func finale() -> void:
    gen += 1; var g := gen; freeze(); go_at = Vector3.INF; if heart != null and not heart.whole: (heart.aim(wound) if cuts_.is_empty() else null); heart.build(false)
    var C: Vector3 = boss.rest.kcore.origin; var p := me(); var u := ((C - p) * Vector3(1, 0, 1)).normalized(); var r := Vector3(-u.z, 0, u.x); boss.s.gem = 2.0; bursting = true
    # セラの背中ごしに、ひびが裏まで走り、膨らみ、一瞬だけ縮んで止まる
    film(func(t): return [boss.W(Vector3(p.x, 5, p.z) - u * (2.3 - 0.10 * t) + r * 0.95 + Vector3(0, 1.75, 0)), boss.W(C + Vector3(0, -0.45, 0)), 66.0], 99.0)
    snd("coil", 1.0); var t := 0.0; var k0 := gape_; var c0 := split_k
    while t < 0.55 and alive(g):
        t += DT; var on := smoothstep(0.0, 0.36, t); var hush := smoothstep(0.38, 0.47, t); heart.put("crack", lerpf(0.95 * c0, 1.25, minf(1.0, t / 0.16))); heart.put("live", 1.0 + 1.2 * t); heart.put("gape", lerpf(k0, 0.09, on * on) * (1.0 - 0.72 * hush)); heart.put("shiver", 0.016 * on * (1.0 - hush)); heart.put("kern", 0.55 + 0.35 * on); wane(DT); for n in beams: (n.material_override as ShaderMaterial).set_shader_parameter("power", 3.8 + 5.0 * on)
        boss.s.lamp = 40.0 * (1.0 + 0.5 * t); boss.s.shake = maxf(boss.s.shake, (0.2 + t) * (1.0 - 0.7 * hush)); await ticked
    var K: Transform3D = boss.transform * (boss.global_transform.affine_inverse() * boss.parts.kcore.global_transform); heart.put("shy", (K.affine_inverse() * boss.W(Vector3(p.x, 7.0, p.z) - u * 2.3)).normalized())
    # 砕ける。時間そのものを遅くして、かけらが飛び散る間を見せる
    for n in beams: n.visible = false
    snd("wreck_core", 0.97); snd("shatter", 0.76); boss.s.shake = 1.2; fx.spark(boss.W(C), Vector3.ZERO, 24, 12.0)
    boss.tw("lamp", 6.0, 0.5, "out"); var f := 0.0
    while f < 1.9 and alive(g):
        f += DT; heart.put("fly", f); heart.put("flash", 1.0 - smoothstep(0.012, 0.045, f)); heart.put("live", 1.0); heart.put("kern", 1.15 * (1.0 - smoothstep(0.035, 0.085, f))); wane(DT)
        pace = 1.0 if f < 0.05 else lerpf(0.09, 1.0, smoothstep(0.34, 0.75, f)); await ticked
    pace = 1.0; boss.s.gem = 0.0; if not alive(g): pace = 1.0; return
    await show.lights_out(); show.collapse(); await wait(6.0); if not over: m.goal_reached()
