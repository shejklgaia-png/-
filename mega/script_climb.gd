extends Node
## 登りの台本。座標は機体の座標(前=+z, 左舷=+x)。
signal guard_landed
var c: Node; var b: Node3D; var fx: Node3D
var slams := 0
var order := ["S0", "S1", "S4", "S5", "S6", "S7", "S8", "S9", "S10"]      # 履帯の束〜砲身は、操作版をそのまま撮る
const Guardian := preload("res://mega/guardian.gd")
const GOLD := Color("ffb347"); const HOT := Color("ff6a3c"); const ICE := Color("9fe8ff")

func play(opt: Dictionary) -> void:
    b.snd = c.snd
    var from := order.find(String(opt.start))
    if from > 0: prep(from)
    for i in range(from, order.size()):
        if order[i] == String(opt.until): break
        await call(order[i])
    c.ended = true

func prep(i: int) -> void:
    # 途中から始める時の状態
    b.advance_z = 0.0
    if i >= 1: c.P = Vector3(29, 0, 62); b.advance_z = -20.0; b.drive = 0.9; c.show_ui = true; b.zone({"R": false})
    if i >= 2: b.drive = 0.0; b.advance_z = 0.0; b.s.snap = 1.0; b.s.tilt = 1.0; b.burn("track_L0", 0.8); c.on = true; kill_small(9); b.s.brk = 1.0; b.s.hook = Vector3(23, 24, 27); c.P = Vector3(13.4, 15, -4.2); b.arms.st.mt_L1.on = false; b.s.t1pitch = GUN_DOWN.x; b.s.t1roll = GUN_DOWN.y; b.burn("mt_L1", 0.55); b.burn("mt_L1_b", 0.25); b.dead["t1"] = true
    if i >= 3: c.P = Vector3(14.4, 22.5, -26.5); b.s.jib = 23.6; b.dead["pod_L0"] = 8.0; b.parts.strut.visible = false; b.s.bar = 1.0
    if i >= 4: c.P = Vector3(8.5, 30, -15.5); b.parts.shutter.visible = false; kill_small(2); b.parts.sg_2.visible = false
    if i >= 5: b.zone({"R": true}); c.P = Vector3(1.5, 30, -31.0); b.s.merge({"cowl": 1.0, "sway": 0.0, "free": 1.0, "watch": 0.0, "neck": Vector3(180, 19, 10)}, true); b.break_jaw(2, true); b.arms.set_now("gun", 160.0, -18.0)
    if i >= 6: b.break_jaw(4, true); b.s.neck = Vector3(181, 20, 8); b.burn("gun", 0.0)
    if i >= 7: c.P = Vector3(-3.4, 30, -36.0); ruins()
    if i >= 8: c.P = Vector3(0.0, 5.0, -9.2); indoors(true)
    c.lock = func(): return b.wat("head"); c.cut = true

const GUN_DOWN := Vector2(31.0, 2.5)      # 倒れた中砲台の、砲身の角度と車体の傾き
func kill_small(i: int) -> void:
    b.small_live[i] = false; b.burn("sg_%d" % i); b.hand.erase("sg_%d" % i); var q: Dictionary = b.arms.st["sg_%d" % i]; var l = b.arms.lim("sg_%d" % i, q.y); q.wy = q.y; q.wp = minf(30.0, l[1] - 1.0) if l != null else q.p; q.rate = 60.0      # 力が抜けて、下へ垂れる
## 操作版では、当たった場所と強さを battle_late.gd へ渡す(台本だけの時は何もしない)
func demo() -> bool: return not c.has_method("struck")
func struck(p: Vector3, r: float, dmg: float, heavy := false) -> void: if not demo(): c.struck(p, r, dmg, heavy)
# 通常の衝突は従来通り。撃破は専用音、同時に出る二つ目の火球は映像だけにする。
func boom(p: Vector3, s := 1.5, shake := 0.6, cue := "", gain := 1.0) -> void:
    fx.explode(p, s)
    b.s.shake = maxf(b.s.shake, shake)
    if gain <= 0.0: return
    if cue.is_empty(): cue = "boom" if s >= 1.4 else "pop"
    c.snd(cue, gain * clampf(0.5 + s * 0.2, 0, 1))
    if s >= 1.3: _after(p, s)
## 大きい部材は1回で終わらない。荷重が残りへ移り、少し遅れてきしみ、もう一度裂ける
func _after(p: Vector3, s: float) -> void:
    await c.wait(0.34); fx.spark(p + fx.soft3(s * 0.4), Vector3.UP * 2.0, 10, 6.0); c.snd("creak", 0.6)
    await c.wait(0.30); fx.spark(p + fx.soft3(s * 0.5), Vector3.DOWN, 14, 5.0); fx.add_puff(p, Vector3.UP * 2.0, s * 0.22, 0.3, Color.WHITE, true, 1.4); fx.shards(p, 3, 0.18 * sqrt(s), 3.5); b.s.shake = maxf(b.s.shake, 0.22)
## 部品 k の中の点 a から d の向きへ、油圧の管が裂けて噴く
func burst_pipe(k: String, a: Vector3, d: Vector3, sec := 2.6, r := 1.0) -> void:
    c.snd("steam", 0.46)
    fx.leak(func(): return b.wat(k, a), func(): return b.wat(k, a + d) - b.wat(k, a), sec, r)
## 小砲台の連射。向き切ってから、砲身の向きへまっすぐ。左右の砲身から交互に出る。射線がふさがっていれば撃たない
func spray(i: int, n: int, gap := 0.12, off := Vector3.ZERO, hit := Callable()) -> void:
    var k := "sg_%d" % i; b.hand[k] = true; var t := 0.0; var to := func(e: float) -> Vector3: return me() + b.transform.basis.inverse() * (off + Vector3(fx.rng.randf_range(-e, e), 0.25, fx.rng.randf_range(-e, e)))
    while t < 0.8 and b.small_live[i]:
        t += c.DT; b.arms.aim(k, b.arms.direct(k, to.call(0.0)))
        if t > 0.2 and b.arms.ready(k, 2.0): break
        await c.ticked
    for j in n:
        var q: Vector3 = to.call(1.2); var fit: bool = b.arms.aim(k, b.arms.direct(k, q))
        for w in int(gap / c.DT): await c.ticked
        if not b.small_live[i]: return
        if fit and b.arms.ready(k, 1.2) and b.arms.clear(b.arms.now(k, j)[0], q, k):
            # 小砲台の音は arms.fire が弾を登録できた時と、弾が実際にぶつかった時に鳴らす。
            b.arms.fire(k, 26.0, 0.16, GOLD, func(w: Vector3): fx.strike(w, Vector3.UP); if hit.is_valid(): hit.call(w), j)
    b.hand.erase(k)
## 砲弾: 砲口が焼ける間に砲塔を回し、向き切ってから、山なりに撃つ。at は場面の座標を返す
func shell(k: String, at: Callable, sec: float, r := 2.4, size := 0.34, arcs := [3.0, 5.0, 8.0, 12.0], ring := Callable()) -> void:
    var inv: Transform3D = b.transform.affine_inverse(); var h := -1.0; var t0 := 0.0
    for a in arcs: if b.arms.arc_ok(k, inv * at.call(), a): h = a; break
    if h < 0.0: return      # 通る弾道が無い所へは撃たない
    b.hand[k] = true
    while t0 < 2.5:
        b.arms.aim(k, b.arms.lob(k, b.transform.affine_inverse() * at.call(), h))
        if b.arms.ready(k, 14.0): break
        t0 += c.DT; await c.ticked
    if ring.is_valid(): ring.call(r, sec)
    else: fx.warn(at.call(), r, sec)
    fx.glow(func(): return b.W(b.arms.now(k)[0]), maxf(0.3, sec - sqrt(8.0 * h / 24.0)))
    c.snd("lock", 0.4)
    var fly := sqrt(8.0 * h / 24.0); var t := 0.0
    while t < sec - fly or (not b.arms.ready(k) and t < sec + 0.4): t += c.DT; inv = b.transform.affine_inverse(); b.arms.aim(k, b.arms.lob(k, inv * at.call(), h)); await c.ticked
    b.hand.erase(k); if not b.arms.ready(k, 1.6): return
    var w: Vector3 = at.call(); b.arms.fire_lob(k, w, fly, h, size, HOT, func(): fx.explode(w + Vector3.UP * 0.4, r * 0.5); fx.dust(w, r * 0.7, 9); b.s.shake = maxf(b.s.shake, 0.4); c.snd("pop", 0.8); landed_big(k, w); struck(at.call(), r, 44.0 if k == "gun" else 30.0)); c.snd("cannon", 0.8)
func landed_big(k: String, w: Vector3) -> void:      # 主砲の着弾
    if k == "gun": b.s.shake = maxf(b.s.shake, 0.7); fx.shards(w, 14, 0.4, 10.0); c.snd("boom", 1.0)
## ミサイル: 筒の向きに出て、通れる道だけを飛ぶ。道が無ければ予告も出さない
var tubes := {}
func missile(k: String, at: Vector3, sec: float, r := 1.9, ring := Callable()) -> bool:
    tubes[k] = int(tubes.get(k, 0)) + 1; var road: PackedVector3Array = b.arms.plan(k, tubes[k], b.transform.affine_inverse() * (at + Vector3.UP * 0.2))
    if road.is_empty(): return false
    if ring.is_valid(): ring.call(r, sec)
    else: fx.warn(at, r, sec)
    c.snd("lock", 0.35); _launch(k, road, at, sec, r); return true
func _launch(k: String, road: PackedVector3Array, at: Vector3, sec: float, r: float) -> void:
    var l := 0.0; for i in range(1, road.size()): l += road[i].distance_to(road[i - 1])
    var fly := clampf(l / 34.0, 0.8, sec - 0.1); await c.wait(sec - fly); var w := PackedVector3Array(); for q in road: w.append(b.W(q))
    var d0 := (w[1] - w[0]).normalized(); fx.trace.flash(w[0], 1.1); for i in 7: fx.trace.smoke(w[0] - d0 * 0.2, d0 * (-3.0 - 2.5 * (i % 3)) + fx.r3(1.3), 0.30, 1.6, 1.0 + 0.12 * i, 0.55, fx.Trace.PALE)      # 発射筒の後ろへ、白い噴煙が吹き返す
    c.snd("missile", 0.7); fx.fly_path(w, fly, 0.24, HOT, func(): fx.explode(at + Vector3.UP * 0.4, r * 0.55); fx.dust(at, r * 0.7, 7); b.s.shake = maxf(b.s.shake, 0.35); c.snd("pop", 0.7); struck(at, r, 22.0), [k])
## 大鉤: 真上へ来て、床へ落ちる。腕と綱は boss_show が鉤の動きに合わせる
func hook_slam(at_local: Vector3, sec: float, r := 2.8) -> void:
    fx.warn(b.W(at_local), r, sec, true); fx.falling(func(): return b.W(b.s.hook), b.W(at_local).y, r * 0.62, sec); c.snd("chain", 0.7)
    b.tw("hook", at_local + Vector3(0, 10.5, 0), sec * 0.7)
    await c.wait(sec * 0.78)
    b.tw("hook", at_local + Vector3(0, 4.55, 0), sec * 0.22, "in3"); await c.wait(sec * 0.22); slams += 1
    b.s.shake = maxf(b.s.shake, 0.3); fx.slam(b.W(at_local), r, false); fx.shards(b.W(at_local), 6, 0.3, 9.0); c.snd("slam", 1.0)
func hook_back(sec := 1.6, to := Vector3(23, 21, 28)) -> void:
    c.snd("mob_hoist", 0.72)
    b.tw("hook", Vector3(b.s.hook.x, maxf(b.s.hook.y, to.y), b.s.hook.z).lerp(to, 0.15), sec * 0.45, "in"); b.tw("hook", to, sec * 0.55, "out", sec * 0.45)

# ------------------------------------------------------------ 全景
func S0() -> void:
    b.advance_z = -9.0; b.drive = 1.2; c.P = Vector3(24, 0, 62); c.bodyyaw = PI; c.fade = 1.0; var f := func(): return b.wat("head", Vector3(0, 0.6, 3.5))
    c.aim_lock(f, "", -1, false)
    # 収まっている頭が、足元のセラを見つける
    c.film(func(t): var m: Vector3 = c.W(); var d: Vector3 = ((f.call() - m) * Vector3(1, 0, 1)).normalized(); return [m - d * (6.9 - t * 0.25) + Vector3.UP * 1.1 + d.cross(Vector3.UP) * 1.0, (m + d * 4.0 + Vector3.UP * 1.6).lerp(f.call(), 0.36), 64.0], 99.0)
    c.snd("engine", 0.8)
    for i in 30: c.fade = 1.0 - (i + 1) / 30.0; await c.ticked
    await c.wait(0.7); b.heat("eye", 1.0); b.tw("jaw", 38.0, 0.45); c.snd("roar", 1.0); b.s.shake = 0.5; await c.wait(1.5); b.tw("jaw", 8.0, 0.6); b.heat("eye", 0.0); await c.wait(0.2)
    # 横を尾から頭へ流す
    c.big = "超巨大重機"; c.big2 = "全長90m  幅44m  高さ44m"
    c.film(func(t): var k: float = smoothstep(0.0, 1.0, t / 5.2); return [Vector3(lerpf(66, 46, k), lerpf(34, 13, k), lerpf(-46, 66, k) + b.advance_z), Vector3(lerpf(4, 1, k), lerpf(20, 25, k), lerpf(-22, 30, k) + b.advance_z), 58.0], 99.0)
    await c.wait(2.8); c.big = ""; c.big2 = ""; await c.wait(2.6)
    c.P = Vector3(29, 0, 62); b.advance_z = -20.0; b.drive = 0.9; b.zone({"R": false})

# ------------------------------------------------------------ 1 履帯を壊す
var hub_hp := 1.0
func hub() -> Vector3: return b.W(Vector3(22.0, 3.3, 36.7))
func S1() -> void:
    c.show_ui = true; c.scene("1", "履帯を壊す", "光る車輪が弱点。砲撃と大鉤をかわして近づく")
    c.aim_lock(hub, "起動輪", 1.0); c.camto({"r": 8.4, "h": 2.6, "w": 0.34, "x": 0.8, "up": 2.6, "ahead": 6.0}, 0.01); c.game_cam(99.0)
    c.snd("engine", 0.7)
    spray(9, 9, 0.16); c.mobs.set_stage("ground")
    await c.run([Vector3(28.6, 0, 52.0)], false)
    var g1: Vector3 = c.P + Vector3(-0.4, 0, -4.0); shell("mt_L0", func(): return g1, 1.5, 2.6)
    await c.run([Vector3(28.2, 0, 48.6)], false); await c.wait(0.12)
    await c.step(c.P + Vector3(3.2, 0, -2.4)); await c.wait(0.25)
    var g2: Vector3 = c.P + Vector3(-1.0, 0, -4.4); shell("mt_L0", func(): return g2, 1.35, 2.6)
    await c.run([c.P + Vector3(-0.8, 0, -3.0)], false); await c.wait(0.30)
    await c.step(c.P + Vector3(-3.6, 0, -1.8)); await c.wait(0.35)
    # 車輪のそばは大鉤の届く範囲。真上から落ちてくるのを、外へはじいてかわす
    await c.run([func(): return hub() + Vector3(4.6, -3.3, 8.6)], false)
    hook_slam(Vector3(26.0, 0.9, 40.2), 1.15, 2.8); await c.wait(0.55)
    await c.run([func(): return hub() + Vector3(4.4, -3.3, 6.6)], false); await c.step((hub() + Vector3(8.0, -3.3, 5.2)) * Vector3(1, 0, 1)); await c.wait(0.12); hook_back()
    await c.run([func(): return hub() + Vector3(4.6, -3.3, 1.5)], false)
    c.board(""); c.camto({"r": 7.4, "h": 2.7, "x": 1.6, "w": 0.4, "yaw": 16.0}, 0.8)
    var side := func(): var p: Vector3 = b.transform.affine_inverse() * Vector3(0, 0.0, 0); return Vector3(23.9, 0.9 + p.y * 0.0, 37.1)
    var h := func(_i, k): b.flash("track_L0"); c.lock_hp = maxf(0.0, c.lock_hp - [0.13, 0.13, 0.26][k])
    await c.attack(side, [0, 1, 2], h)
    # 反撃: 車輪が逆回転して蒸気を吹く
    for i in 10: fx.steam(hub(), Vector3(5, 1.5, fx.rng.randf_range(-3, 3)), 0.5)
    c.snd("steam", 0.7); await c.step(Vector3(27.6, 0, 38.6)); c.P.y = 0.0; await c.wait(0.35)
    await c.attack(side, [0, 1, 2], h, 0.0)
    c.lock_hp = 0.0; c.lock_on = false; b.heat("track_L0", 0.0)
    c.mobs.set_stage(""); boom(hub(), 2.4, 1.0, "wreck"); burst_pipe("track_L0", Vector3(2.5, 4.6, 2.0), Vector3(1.0, 0.5, 0.3), 3.4, 1.5); c.snd("break", 1.0); b.drive = 0.0; b.burn("track_L0", 0.75)
    c.film(func(t): return [Vector3(40.0 - t * 0.6, 6.0 + t * 0.5, 66.0) + Vector3(0, 0, b.advance_z), Vector3(17, 5.0, 42) + Vector3(0, 0, b.advance_z), 61.0], 2.6)
    b.tw("snap", 1.0, 3.6, "lin"); b.tw("tilt", 1.0, 1.0, "bounce", 0.55)
    c.board("ground"); c.P.y = 0.0
    c.step(c.W() + Vector3(4.0, 0, 3.0)); await c.wait(0.7)
    boom(b.W(Vector3(19, 6, 30)), 1.8, 0.9, "wreck"); await c.wait(1.6)
    b.burning.append(["track_L0", 0.0, Vector3(1.5, 5.5, 4), 0.9]); b.burning.append(["track_L0", 0.07, Vector3(2.5, 4, -6), 0.7])
    await c.wait(1.3)

# ------------------------------------------------------------ 5 ミサイル箱を重りに
func S4() -> void:
    c.scene("5", "重りを作って、てんびんで上がる", "支柱を斬ってミサイル箱を皿へ落とす")
    var fwd := func(): return b.W(Vector3(c.P.x + 1.5, 18.0, -34.0))
    c.aim_lock(func(): return b.wat("strut", Vector3(0, 1.55, 0)), "支柱の錠", 1.0, true, fwd); c.camto({"r": 7.8, "h": 3.4, "x": 0.0, "w": 0.10, "yaw": 0.0, "up": 2.6}, 0.8); c.mobs.set_stage("deck2")
    missile("pod_L0", b.W(Vector3(14.4, 15, -5.0)), 1.6); later(0.22, func(): missile("pod_L0", b.W(Vector3(12.6, 15, -7.6)), 1.6)); later(0.44, func(): missile("pod_L0", b.W(Vector3(14.6, 15, -9.0)), 1.6))
    await c.wait(0.95); await c.step(Vector3(12.6, 15, -0.9)); await c.wait(0.75)
    await c.wait(0.2); missile("pod_L0", b.W(Vector3(13.6, 15, -6.8)), 1.4)
    await c.run([Vector3(13.5, 15, -6.4)], false)
    await c.wait(0.3); await c.step(Vector3(13.2, 15, -9.9)); await c.wait(0.25)
    await c.attack(Vector3(15.1, 15, -9.9), [0, 1, 2], func(_i, k): b.flash("strut"); c.lock_hp = maxf(0, c.lock_hp - [0.25, 0.25, 0.5][k]), 0.05)
    c.lock_on = false; boom(b.wat("strut", Vector3(0, 1.6, 0)), 1.4, 0.6, "wreck"); b.parts.strut.visible = false; b.tw("bar", 1.0, 0.85, "bounce"); fx.shards(b.wat("strut", Vector3(0, 4, 0)), 16, 0.4, 6.0)
    c.film(func(_t): return [b.W(Vector3(33, 19.4, 3.5)), b.W(Vector3(19.4, 21.4, -11.5)), 58.0], 2.6)
    await c.wait(0.12); b.dead["pod_L0"] = 0.0; c.snd("creak", 0.7); await c.wait(0.72)
    b.s.shake = 0.7; c.snd("slam", 0.9); fx.dust(b.wat("crane_tray"), 1.8, 10); b.tw("jib", -21.6, 0.25, "out"); b.tw("jib", -23.0, 0.4, "io", 0.25); await c.wait(0.95)
    # 台へ乗ってブレーキを外す
    c.aim_lock(func(): return b.wat("crane_hook", Vector3(0, 1.75, -1.2)), "ブレーキ", -1.0); c.camto({"r": 7.6, "h": 3.4, "x": -0.6, "yaw": 10.0, "w": 0.2}, 0.6); c.game_cam(1.6)
    await c.run([Vector3(14.0, 15, -13.0), Vector3(14.2, 15, -21.5), Vector3(17.6, 15, -26.7)], true); c.mobs.set_stage("hoist")
    await c.hop(func(): return b.at("crane_hook", Vector3(-0.5, 0.02, 0.4)), 0.5, 0.42)
    c.board("crane_hook")
    await c.attack(Vector3(0, 0.02, 0.35), [0], func(_i, _k): c.snd("clank", 1.0), 0.0)
    c.lock_on = false; c.snd("winch", 0.9); b.tw("jib", 23.6, 3.6, "io")
    c.film(func(t): return [b.W(Vector3(55, 22.0 + t * 0.6, -14.0 - t * 1.0)), b.W(Vector3(18.0, 20.4, -19.8)), 60.0], 2.4)
    c.aim_lock(func(): return b.W(Vector3(31.5, 24.0, -20.0)), "", -1.0, false, func(): return b.W(Vector3(12.4, 26, 40)))
    await c.wait(0.9); await c.guard(1.7, []); await c.wait(1.0)
    b.s.shake = 0.45; c.snd("clank", 1.0)
    c.board(""); c.mobs.set_stage("deck3")
    c.camto({"r": 7.8, "h": 3.2, "x": 0.6, "yaw": 0.0, "w": 0.05, "up": 2.2}, 0.4); c.game_cam(1.8)
    await c.run([b.at("crane_hook", Vector3(-1.1, 0.02, 0.2))], true)
    await c.step(Vector3(17.0, 22.5, -26.9), 0.3); await c.run([Vector3(14.2, 22.5, -25.6)], false)
func later(sec: float, f: Callable) -> void:
    await c.wait(sec); f.call()

# ------------------------------------------------------------ 6 第3甲板〜コンベア
func S5() -> void:
    c.scene("6", "大鉤に扉を破らせる", "閉じた扉の前へ誘い、当たる直前にかわす")
    var ahead := func(): return b.W(Vector3(c.P.x - 0.6, 26.0, 40.0))
    c.aim_lock(func(): return b.wat("gun", Vector3(0, 2.6, 0)), "", -1.0, false, ahead); c.camto({"r": 7.8, "h": 3.1, "x": 0.7, "w": 0.06, "yaw": 0.0, "up": 2.2}, 0.9)
    b.arms.aim("gun", Vector2(4.0, -9.0)); vents()
    await c.run([Vector3(13.2, 22.5, -21.0), Vector3(12.9, 22.5, -17.5)], false)
    await c.wait(0.25); await c.step(Vector3(12.6, 22.5, -13.2)); c.snd("steam", 0.5)
    await c.run([Vector3(13.4, 22.5, -9.6)], false)
    missile("pod_L1", b.W(Vector3(13.4, 22.5, -4.2)), 1.5, 2.1); later(0.2, func(): missile("pod_L1", b.W(Vector3(11.2, 22.5, -1.8)), 1.5, 2.1))
    await c.run([Vector3(13.4, 22.5, -7.6)], true); await c.wait(0.55)
    await c.step(Vector3(13.4, 22.5, -11.0)); await c.wait(0.45)
    await c.run([Vector3(14.1, 22.5, 2.0)], false)
    c.aim_lock(func(): return b.wat("sg_2"), "小砲台", 1.0, true, ahead); c.camto({"x": -0.5, "yaw": -34.0, "r": 7.0, "h": 2.7}, 1.0)
    await c.run([Vector3(14.5, 22.5, 8.6)], false); c.mobs.set_stage("")
    await c.attack(Vector3(12.7, 22.5, 11.7), [0, 1], func(_i, _k): b.flash("sg_2"); c.lock_hp = maxf(0, c.lock_hp - 0.5), 0.0)
    kill_small(2); boom(b.wat("sg_2"), 1.1, 0.35, "wreck")
    c.aim_lock(func(): return b.wat("hc_hook", Vector3(0, -2, 0)), "大鉤", -1.0, false, func(): return b.W(Vector3(10.0, 25.5, 30.0))); c.camto({"yaw": -30.0, "x": -0.4, "r": 7.0, "h": 2.8, "w": 0.24}, 0.6)
    # 振り子: 外へ大きく引いて、扉の前のセラへ振り込む。腕の先は扉の手前の真上で止まる
    # 腕の先(hooktip)を扉の外の真上に止め、綱の長さ9.1mの円を描いて、横から振り込む
    var pin := Vector3(14.5, 38.35, 9.6); var sw := func(q: float) -> Vector3: return pin + Vector3(9.1 * sin(q), -9.1 * cos(q) - 1.6, 1.8 * sin(q))
    b.s.hooktip = pin; b.tw("tipw", 1.0, 0.9); b.tw("hookyaw", 0.0, 0.8); b.tw("hook", sw.call(0.80), 1.05); c.snd("chain", 0.8)
    await c.run([Vector3(11.2, 22.5, 10.4)], true)
    fx.warn(b.W(Vector3(11.0, 22.5, 10.2)), 2.4, 1.15, true); c.snd("lock", 0.7); await c.wait(0.62)
    c.film(func(t): return [b.W(Vector3(18.6 - t * 0.3, 25.6, 3.4)), b.W(Vector3(12.2, 25.0, 10.4)), 64.0], 3.5)
    later(0.12, func(): await c.step(Vector3(12.9, 22.5, 14.2)))
    c.snd("swing", 1.0); var q := 0.80; var w := 0.0      # 振り子の式のまま落とす
    while q > -0.31: w -= 9.8 * 3.2 / 9.1 * sin(q) * c.DT + 0.9 * c.DT; q += w * c.DT; b.s.hook = sw.call(q); await c.ticked
    b.parts.shutter.visible = false; boom(b.W(Vector3(10.6, 24.4, 7.6)), 2.4, 1.0, "wreck"); fx.shards(b.W(Vector3(10.6, 24.4, 7.6)), 26, 0.5, 10.0); c.snd("break", 1.0); c.snd("slam", 1.0)
    # 跳ね返って、外へ戻る
    later(0.0, func():
        w = 1.1
        for i in 66: w -= 9.8 * 3.2 / 9.1 * sin(q) * c.DT; q += w * c.DT; b.s.hook = sw.call(q); await c.ticked
        b.tw("tipw", 0.0, 1.0); b.tw("hook", Vector3(23, 27, 20), 1.0, "io"); b.tw("hook", Vector3(23, 24, 27), 1.2, "io", 1.0))
    await c.wait(1.15)
    # コンベア
    c.scene("7", "廃品コンベアを駆け上がる", "")
    c.aim_lock(func(): return b.W(Vector3(6, 32, -40)), "", -1.0, true, func(): return b.W(Vector3(c.P.x, 32, -40))); c.camto({"yaw": 0.0, "x": 0.0, "r": 7.4, "h": 3.4, "w": 0.06, "up": 3.4}, 0.7); c.game_cam(1.4)
    await c.run([Vector3(11.7, 22.5, 11.0), Vector3(10.6, 22.6, 8.6)], false)
    var S := Vector3(b.conv.S[0], b.conv.S[1], b.conv.S[2]); var E := Vector3(b.conv.E[0], b.conv.E[1], b.conv.E[2])
    var k := func(f: float): return S.lerp(E, f) + Vector3(0, 0.25, 0)
    await c.run([k.call(0.02), k.call(0.34)], true)
    c.aim_lock(func(): return b.W(Vector3(6, 32, -40)), "", -1.0, false)
    await c.run([k.call(0.95)], false)
    await c.hop(Vector3(9.0, 30.0, -15.2), 1.3, 0.76)
func vents() -> void:
    for r in 5:
        for i in 34:
            if i % 3 == 0: fx.steam(b.W(Vector3(8.9, 23.6, -15.6)), Vector3(9, 0.4, 0), 0.4); fx.steam(b.W(Vector3(8.9, 23.2, -5.0)), Vector3(8, 0.4, 0), 0.34)
            await c.ticked
        c.snd("steam", 0.35); await c.wait(1.0)
func laser() -> MeshInstance3D:
    var m := MeshInstance3D.new(); var y := CylinderMesh.new(); y.top_radius = 1; y.bottom_radius = 1; y.height = 1; y.radial_segments = 6; y.rings = 1; m.mesh = y
    var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_color = Color("ff4a26"); m.material_override = s; m.set_meta("sera_no_view_edges", true); fx.add_child(m); return m
func line_to(m: MeshInstance3D, a: Vector3, e: Vector3, r: float) -> void:
    var y := e - a; var l := y.length(); y /= l; var x := y.cross(Vector3.UP).normalized(); m.transform = Transform3D(Basis(x * r, y * l, x.cross(y) * r), (a + e) * 0.5)

# ------------------------------------------------------------ 8 荷台の頭
func face() -> Vector3: return b.wat("head", Vector3(0, -0.2, 5.5))
func rear() -> Vector3: return b.W(Vector3(me().x * 0.7, 35.0, 8.0))
func me() -> Vector3: return b.transform.affine_inverse() * c.W()
func ahead(sec: float) -> Vector3: return c.ahead(sec) if c.has_method("ahead") else me()      # sec 秒後にいそうな所
func loc(p: Vector3) -> Vector3: return c.boss_at_inv("bed", p) if c.carrier == "bed" else p      # 機体の座標 → 今乗っている床の座標
func pol(w: Vector3) -> Vector3:
    var q: Vector3 = b.polar(w); if q.x < 0.0: q.x += 360.0
    q.y = minf(q.y, 29.5)      # これより遠くへは伸ばさない(腕が荷台の前の壁に当たる)
    return q
const Rig := preload("res://mega/neck_rig.gd"); const BP := 13.0; const BJ := 14.0      # 荷台で噛みついた時の、顔の上下とあごの開き
static func unpol(q: Vector3) -> Vector3: var a := deg_to_rad(q.x); return Vector3(sin(a) * q.y, 30.3 + q.z, 1.5 + cos(a) * q.y)
func within(w: Vector3) -> Vector3: var h := Vector2(w.x, w.z - 1.5).limit_length(29.5); return Vector3(h.x, w.y, h.y + 1.5)      # これより遠くへは伸ばさない(腕が荷台の前の壁に当たる)
func to_face(w: Vector3, lim := 24.0) -> float: var q: Vector3 = w - b.rig.p; return 180.0 + clampf(wrapf(rad_to_deg(atan2(q.x, q.z)) - 180.0, -180.0, 180.0), -lim, lim)
## 首を浮かせて狙う。あごの先が、セラの少し奥の上にいる
func hover(pitch := 16.0) -> void:
    var m := me(); var y := to_face(m); var e := Vector3(y, pitch, 0); b.rig.turn(y, pitch); b.rig.to = within(Rig.wrist(Vector3(clampf(m.x * 0.62 + 1.7 * sin(c.T * 0.9), -6.2, 6.2), m.y + 3.7, m.z + 4.8), e, b.s.jaw))
func roar(jaw := 40.0, k := 0.8) -> void: b.tw("jaw", jaw, 0.3, "out"); c.snd("roar", 1.0); b.s.shake = maxf(b.s.shake, k)
const Bellow := preload("res://mega/bellow.gd")
## 荷台で吠える。頭は、狙う時の高さのまま
func bellow(o: Dictionary) -> bool:
    var at_ := func() -> Vector3: var m := me(); return within(Rig.wrist(Vector3(clampf(m.x * 0.5, -5.0, 5.0), m.y + 4.6, m.z + 5.4), Vector3(to_face(m), 14.0, 0), 11.0))
    var q := {"at": at_, "yaw": func(): return to_face(me()), "pitch": 14.0, "ok": func(): return true}; q.merge(o, true); return await Bellow.bellow(c, b, fx, q)
## 斬られて痛がる。床から抜けた瞬間に出す(食い込んでいない時は、その場で身を振るだけ)
var flinch := {}
func hurt_head(away: Vector3, k := 1.0) -> void:
    if b.rig.rail: flinch = {"away": away, "k": k}
    else: b.rig.kick(away * 13.0 * k, Vector3(60.0 * signf(away.x + 0.001), -140.0, 0) * k); roar(40.0, 0.6)
func floor_at(m: Vector3) -> Transform3D:      # その場所の床の向き。荷台の上なら、荷台の傾き
    if c.carrier != "bed": return Transform3D(Basis(), b.W(m))
    var p := loc(m); var o: Vector3 = b.wat("bed", p); return Transform3D(Basis(b.wat("bed", p + Vector3.RIGHT) - o, b.wat("bed", p + Vector3.UP) - o, b.wat("bed", p + Vector3.BACK) - o), b.W(m))
func warn_bed(p: Vector3, r: float, sec: float, shake := false) -> void:      # 傾く荷台の上の場所
    fx.warn(Vector3.ZERO, r, sec, shake, func(): var o: Vector3 = b.wat("bed", p + Vector3.UP * 0.1); return Transform3D(Basis(b.wat("bed", p + Vector3.RIGHT) - b.wat("bed", p), b.wat("bed", p + Vector3.UP) - b.wat("bed", p), b.wat("bed", p + Vector3.BACK) - b.wat("bed", p)), o))
## 首の食らいつき。deep なら床に食い込んで、しばらく抜けない
var stuck_sec := 9.0; var stuck := false; var hit_c := Vector3.ZERO; var hit_u := Vector3.ZERO; var free_at := 0.0
## 身を引いて口をためて開け、いちばん開いた口で飛び込み、床に触れてから閉じる。床が傾いても、噛んだ場所に付いて動く
var bite_p := Vector3.ZERO
func lunge(tell := 0.9, deep := false, lead := 0.9) -> void:
    var t := 0.0; var rig: RefCounted = b.rig; var j: int = rig.take(); var go := func() -> bool: return rig.job == j
    if not rig.on: rig.begin()
    b.gaze = null; b.tweens = b.tweens.filter(func(q): return not q.k in ["neck", "pitch", "bite"]); b.s.merge({"pitch": 0.0, "watch": 0.0}, true); b.tw("free", 1.0, 0.3); rig.free_(); rig.idle = 1.0; rig.f = 1.25 if mad else 1.05; rig.z = 0.66; b.tw("jaw", 11.0, 0.3); b.tw("bite", 0.0, 0.3)
    while t < lead: t += c.DT; hover(); await c.ticked; if not go.call(): return
    # 1. 狙いを決めて首を縮める。口は後半でじわじわ開く
    var m := me(); hit_c = Vector3(clampf(m.x, -7.0, 7.0), m.y, m.z); var yaw := to_face(hit_c, 15.0); hit_u = -Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw))); bite_p = loc(hit_c); var on_bed_: bool = c.carrier == "bed"
    if not demo(): c.soon(deep, b.parts.bed, yaw, 11.9 - absf(hit_c.x) if deep else 0.0, signf(hit_c.x) if deep and hit_c.x != 0.0 else 1.0)
    if on_bed_: warn_bed(bite_p, 4.0, tell + 0.14, true)
    else: fx.warn(b.W(hit_c), 4.0, tell + 0.14, true)
    rev(tell); c.snd("lock", 0.7); b.heat("eye", 1.0); b.tw("jaw", 20.0, tell * 0.45, "io"); b.tw("jaw", 40.0, tell * 0.40, "out", tell * 0.45); t = 0.0; rig.f = 1.35; rig.z = 0.7
    var from := within(Rig.wrist(Vector3(hit_c.x * 0.8, m.y + 3.7, m.z + 4.8), Vector3(yaw, 14, 0), 11.0))
    while t < tell:
        t += c.DT; var u := smoothstep(0.0, tell * 0.62, t); rig.idle = 1.0 - 0.9 * u; rig.to = from + (hit_u * 3.2 + Vector3(0, 3.0, 0)) * u + Vector3(0.10 * sin(t * 57.0), 0.07 * sin(t * 71.0), 0) * smoothstep(0.5, 1.0, t / tell); rig.turn(yaw, lerpf(14.0, 25.0, u))
        await c.ticked; if not go.call(): return
    # 2. 飛び込む。始めは重く、床に近いほど速い
    var foot := func(dig: float, back := 0.0) -> Vector3: return (b.at("bed", bite_p + Vector3(0, -dig, 0)) if on_bed_ else hit_c - Vector3(0, dig, 0)) + hit_u * back
    var lean := func() -> float:      # 床の傾き。あごが床へまっすぐ入るように、顔も同じだけ傾ける
        if not on_bed_: return 0.0
        var n: Vector3 = b.at("bed", bite_p + Vector3.UP) - b.at("bed", bite_p); return rad_to_deg(atan2(-n.dot(hit_u), n.y))
    var a: Vector3 = rig.p; var e0: Vector3 = rig.e; var dig := 1.5 if deep else 0.45; var dive := 0.17 if mad else 0.19; b.s.bite = 2.4 if deep else 1.0; b.tw("jaw", 47.0, 0.13, "out"); c.snd("swing", 1.0); t = 0.0
    while t < dive:
        t += c.DT; var u := pow(clampf(t / dive, 0, 1), 2.1); var e2 := Vector3(yaw, 4.0 + lean.call(), 0); e2.x = e0.x + wrapf(yaw - e0.x, -180, 180); rig.put(a.lerp(Rig.wrist(foot.call(-0.3, 0.5), e2, 47.0), u) + Vector3(0, 0.8 * sin(PI * u), 0), c.DT); rig.e = e0.lerp(e2, u)
        await c.ticked; if not go.call(): return
    # 3. 下あごがもぐり、上の牙が落ちて、噛み合う
    b.tw("jaw", BJ, 0.11, "in"); b.s.shake = 0.3; c.snd("slam", 1.0); fx.slam(floor_at(hit_c), 3.0); fx.shards(b.W(hit_c) + Vector3.UP * 0.4, 8, 0.30, 9.0); struck(b.W(hit_c), 3.0, 42.0, true)
    if not demo():      # 荷台の床に付ける。荷台は傾くので、床の子にする
        var z: Vector3 = c.boss_at_inv("bed", hit_c)
        if deep: c.crater_at(b.parts.bed, z, yaw, 11.9 - absf(hit_c.x), signf(hit_c.x) if hit_c.x != 0.0 else 1.0)
        else: c.gouge_at(b.parts.bed, z, yaw, false)
    a = rig.p; e0 = rig.e; t = 0.0
    while t < 0.13: t += c.DT; var u := 1.0 - pow(1.0 - clampf(t / 0.13, 0, 1), 2.0); var e3 := Vector3(e0.x, BP + lean.call(), 0); rig.put(a.lerp(Rig.wrist(foot.call(dig), e3, BJ), u), c.DT); rig.e = e0.lerp(e3, u); await c.ticked; if not go.call(): return
    c.snd("clank", 1.0); rig.v = Vector3.ZERO; rig.ev = Vector3.ZERO; rig.clank(1.0 if deep else 0.7); t = 0.0
    if deep:
        if not await _stay(j, foot, lean, dig, BJ, 5): return
    else:      # 床をけずりながら引く
        while t < 0.24: t += c.DT; var e5 := Vector3(e0.x + 2.5 * sin(t * 50.0), BP + lean.call(), 0); rig.put(Rig.wrist(foot.call(dig, 1.2 * smoothstep(0.0, 0.24, t)), e5, BJ), c.DT); rig.e = e5; await c.ticked; if not go.call(): return
    await _lift(j, yaw, deep)
## 抜けない。引いては緩むのをくり返す。続けられなくなったら false
func _stay(j: int, foot: Callable, lean: Callable, dig: float, jaw: float, pulls: int) -> bool:
    var rig: RefCounted = b.rig; var e0: Vector3 = rig.e; var t := 0.0; stuck = true; var k := 0; var pull := 0.0; var u := 0.0; var pit: Node3D = c.pits[-1] if not demo() and not c.pits.is_empty() else null; var at_: Array = [0.20, 0.42, 0.60, 0.76, 0.88] if pulls == 5 else [0.42, 0.74]
    while stuck and t < stuck_sec:
        t += c.DT
        if k < pulls and t > stuck_sec * at_[k]: k += 1; pull = 1.0; c.snd("creak", 0.7); c.snd("drag", 0.4); b.s.shake = maxf(b.s.shake, 0.14); rig.clank(0.35); fx.dust(b.W(foot.call(0.0)), 1.6, 4)
        pull = maxf(0.0, pull - c.DT * 2.4); u = lerpf(u, sin(PI * minf(1.0, pull * 1.3)) if pull > 0.0 else 0.0, 1.0 - exp(-16.0 * c.DT)); var w := 0.5 + 0.13 * k; var sd := 1.0 if k % 2 == 0 else -1.0
        var e4 := Vector3(e0.x, BP + lean.call(), 0); rig.put(Rig.wrist(foot.call(dig), e4, jaw) + (Vector3(0, 0.52, 0) + hit_u * 0.40) * w * u + Vector3(0, 0.05 * sin(t * 2.6), 0), c.DT); rig.e = e4 + Vector3(3.2 * u * sd, -5.5 * u * w + 0.7 * sin(t * 2.6 - 0.5), 1.4 * u * sd); b.s.jaw = jaw + 3.5 * u
        if is_instance_valid(pit): pit.pull = u * w
        await c.ticked; if rig.job != j: return false
    stuck = false
    if is_instance_valid(pit): pit.burst()
    c.snd("break", 0.7); fx.shards(b.W(foot.call(-0.5)), 14, 0.4, 9.0); fx.dust(b.W(foot.call(0.0)), 2.4, 10); b.s.shake = maxf(b.s.shake, 0.35); return true
## 抜けて跳ね上がり、頭を振って、かけらを払う
func _lift(j: int, yaw: float, deep: bool) -> void:
    if not flinch.is_empty():
        var q := flinch; flinch = {}; b.rig.free_(); b.tw("bite", 0.0, 0.35); b.heat("eye", 1.0); var m0 := me(); await Bellow.agony(c, b, fx, {"at": func(): var m := me(); return within(Rig.wrist(Vector3(clampf(m.x * 0.5, -5.0, 5.0), m.y + 4.4, m0.z + 5.6), Vector3(to_face(m), 14.0, 0), 11.0)), "yaw": func(): return to_face(me()), "away": q.away, "k": q.k, "sec": 0.85 if mad else 1.0, "ok": func(): return b.rig.job == j}); b.heat("eye", 0.35 if mad else 0.0); return
    var rig: RefCounted = b.rig; rig.free_(); rig.idle = 0.5; rig.f = 1.3 if mad else 1.15; rig.z = 0.52; rig.kick(Vector3(0, 14.0 if deep else 9.0, 0) + hit_u * 6.0, Vector3(0, -120.0 if deep else -70.0, 0)); b.tw("jaw", 24.0 if deep else 18.0, 0.12, "out"); b.tw("jaw", 11.0, 0.4, "io", 0.25); b.tw("bite", 0.0, 0.4); b.heat("eye", 0.35 if mad else 0.0); var t := 0.0
    var rest_ := (0.30 if deep else 0.16) if mad else (0.62 if deep else 0.34)
    while t < rest_: t += c.DT; hover(9.0); rig.turn(yaw + 13.0 * sin(t * 15.0) * (1.0 - t), 9.0); await c.ticked; if rig.job != j: return
## 頭を真上へ振り上げて画面の外へ消える。床に落ちた影がセラを追って広がり、止まった所へ頭が落ちて、床を衝撃波が走る
## 影が止まってから落ちるまで約0.8秒、波が端(5.7m)へ着くまで約0.5秒。走り続けるかステップで離れるか、盾で受ける
const Quake := preload("res://mega/quake.gd"); var wave: Node3D; var up_ := false
func hammer(air := 1.35, hold := 1.6, lead := 0.4) -> void:
    var t := 0.0; var rig: RefCounted = b.rig; var j: int = rig.take(); var go := func() -> bool: return rig.job == j
    var bed: Node3D = b.parts.bed
    if not rig.on: rig.begin()
    if wave == null: wave = Quake.new(); wave.fx = fx; bed.add_child(wave); c.ticked.connect(func(): wave.advance(c.DT))
    b.gaze = null; b.tweens = b.tweens.filter(func(q): return not q.k in ["neck", "pitch", "bite"]); b.s.merge({"pitch": 0.0, "watch": 0.0}, true); b.tw("free", 1.0, 0.3); rig.free_(); rig.idle = 1.0; rig.f = 1.25 if mad else 1.05; rig.z = 0.66; b.tw("jaw", 11.0, 0.3); b.tw("bite", 0.0, 0.3)
    while t < lead: t += c.DT; hover(); await c.ticked; if not go.call(): return
    # 1. 沈んで、ためる
    var yaw := to_face(me(), 12.0); var from: Vector3 = rig.p; rev(0.5); b.heat("eye", 1.0); b.tw("jaw", 3.0, 0.18, "in"); c.snd("clank", 0.6); rig.f = 1.7; rig.z = 0.85; rig.idle = 0.2; t = 0.0
    while t < 0.44: t += c.DT; var u := smoothstep(0.0, 0.34, t); rig.to = from + Vector3(0, -1.9, 0.9) * u; rig.turn(yaw, lerpf(14.0, 28.0, u)); await c.ticked; if not go.call(): return
    # 2. 一気に振り上げて、画面の上へ抜ける。床のほこりが巻き上がる
    var spot := func() -> Vector3: var m := me(); return Vector3(clampf(m.x, -7.4, 7.4), m.y, clampf(m.z, -35.2, -26.0))
    var p: Vector3 = spot.call(); from = rig.p; c.snd("swing", 1.0); c.snd("creak", 0.7); fx.dust(b.W(Vector3(from.x, me().y, from.z - 6.0)), 2.6, 12); b.tw("jaw", 15.0, 0.25, "out"); b.tw("jaw", 2.0, 0.5, "io", 0.5); up_ = true; t = 0.0
    var fall := 0.23; var lock_t := air * 0.48; var e0: Vector3 = rig.e; var warned := false; var on_bed_: bool = c.carrier == "bed"
    while t < 0.55 + air:
        t += c.DT; var u := clampf(t / 0.62, 0.0, 1.0); var k := t - 0.55; u = u * u * (3.0 - 2.0 * u); rig.put(from.lerp(within(Vector3(p.x * 0.8, 51.5, p.z + 5.0)), u) + Vector3(0.12 * sin(t * 47.0), 0.10 * sin(t * 61.0), 0) * smoothstep(0.55, 1.0, t), c.DT)
        rig.e = Vector3(lerpf(e0.x, yaw, u), lerpf(lerpf(e0.y, -34.0, smoothstep(0.0, 0.5, t)), 30.0, smoothstep(0.7, 1.3, t)), 0)
        if k < lock_t: p = p.lerp(spot.call(), 1.0 - exp(-6.5 * c.DT)); yaw = 180.0 + clampf(rad_to_deg(atan2(p.x * 0.35, 28.0)), -10.0, 10.0)      # 影はセラを少し遅れて追う
        elif not warned:      # 止まった。ここへ落ちる。床が鳴り始める
            warned = true; c.snd("lock", 0.8); bite_p = loc(p)
            var x_: float = p.x + sin(deg_to_rad(yaw)) * 3.2; c.soon(true, bed, yaw, 11.9 - absf(x_), signf(x_) if x_ != 0.0 else 1.0)
            if on_bed_: warn_bed(bite_p, 4.0, air - lock_t + fall, true)
            else: fx.warn(b.W(p), 4.0, air - lock_t + fall, true)
        if k > 0.0: wave.put(c.boss_at_inv("bed", b.at("bed", bite_p) if warned and on_bed_ else p), deg_to_rad(yaw + 180.0)); wave.shade(0.86 * clampf(k / air, 0.0, 1.0))
        await c.ticked; if not go.call(): up_ = false; wave.clear(); return
    # 3. 落ちる。首が伸びきったところから、頭の重さごと
    hit_u = -Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw))); var mid := bite_p; hit_c = p - hit_u * 3.2; bite_p = loc(hit_c)
    var foot := func(dig: float, back := 0.0) -> Vector3: return (b.at("bed", bite_p + Vector3(0, -dig, 0)) if on_bed_ else hit_c - Vector3(0, dig, 0)) + hit_u * back
    var lean := func() -> float:
        if not on_bed_: return 0.0
        var n: Vector3 = b.at("bed", bite_p + Vector3.UP) - b.at("bed", bite_p); return rad_to_deg(atan2(-n.dot(hit_u), n.y))
    var a: Vector3 = rig.p; e0 = rig.e; b.s.bite = 2.4; b.s.jaw = 2.0; c.snd("swing", 1.0); t = 0.0
    while t < fall: t += c.DT; var u := pow(clampf(t / fall, 0, 1), 1.9); var e2 := Vector3(yaw, 5.0 + lean.call(), 0); rig.put(a.lerp(Rig.wrist(foot.call(0.0), e2, 2.0), u), c.DT); rig.e = e0.lerp(e2, u); wave.shade(lerpf(0.86, 1.0, u)); await c.ticked; if not go.call(): up_ = false; wave.clear(); return
    # 4. あごごと床へめり込み、波が走る
    up_ = false; wave.burst(); fx.slam(floor_at(p), 3.6, false); b.s.shake = 0.5; c.snd("slam", 1.0); c.snd("boom", 1.0); fx.shards(b.W(p) + Vector3.UP * 0.4, 18, 0.42, 11.0)
    var z: Vector3 = c.boss_at_inv("bed", hit_c); c.crater_at(bed, z, yaw, 11.9 - absf(hit_c.x), signf(hit_c.x) if hit_c.x != 0.0 else 1.0)
    var q := loc(me()); var h0 := mid - hit_u * 1.2; var h1 := mid + hit_u * 4.6; var near := Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.z), Vector2(h0.x, h0.z), Vector2(h1.x, h1.z)); var out := Vector2(q.x, q.z) - near; var got := out.length() < 3.2
    if got: c.hurt_by(b.transform.basis * (Vector3(out.x, 0, out.y) if out.length() > 0.3 else -hit_u), 50.0, true)
    shock(mid, got); a = rig.p; e0 = rig.e; t = 0.0
    while t < 0.10: t += c.DT; var u := 1.0 - pow(1.0 - clampf(t / 0.10, 0, 1), 2.0); var e3 := Vector3(yaw, BP + lean.call(), 0); rig.put(a.lerp(Rig.wrist(foot.call(1.2), e3, 2.0), u), c.DT); rig.e = e0.lerp(e3, u); await c.ticked; if not go.call(): return
    c.snd("clank", 1.0); rig.v = Vector3.ZERO; rig.ev = Vector3.ZERO; rig.clank(1.0); var keep := stuck_sec; stuck_sec = hold; var ok: bool = await _stay(j, foot, lean, 1.2, 2.0, 2); stuck_sec = keep
    if ok: await _lift(j, yaw, true)
## 床を走る波。前の縁が足もとを通る時に1度だけ当たる
func shock(mid: Vector3, got: bool) -> void:
    while wave.running and not got:
        var q := loc(me()) - mid; var d := Vector2(q.x, q.z).length()
        if absf(d - wave.front) < 0.45 and c.leap.is_empty(): got = true; c.hurt_by(b.transform.basis * Vector3(q.x, 0, q.z), 24.0)
        await c.ticked
## 頭が力をためる: 排気管が黒煙を噴き、あごの軸から蒸気が漏れる
func rev(sec: float) -> void:
    var t := 0.0; var n := 0
    while t < sec:
        t += c.DT; n += 1
        if n % 4 == 0:
            for q in [Vector3(2.08, 4.2, 1.9), Vector3(2.85, 4.4, 2.6)]:
                for sx in ([-b.face] if b.wrecked else [1.0, -1.0]): fx.add_puff(b.wat("head", Vector3(q.x * sx, q.y, q.z)), Vector3(0, 7.0, 0), lerpf(0.22, 0.46, t / sec), 0.55, Color("35302f"), false, 2.4)
        if n % 9 == 0: for sx in [1.0, -1.0]: fx.steam(b.wat("head", Vector3(3.7 * sx, -1.6, 2.6)), Vector3(0, 1.5, 0), 0.24)
        await c.ticked
## 本体が力をためる: 両肩と背中から蒸気を噴く
func vent(sec: float) -> void:
    var t := 0.0; var n := 0
    while t < sec and is_instance_valid(g):
        t += c.DT; n += 1
        if n % 5 == 0: for sx in [1.0, -1.0]: fx.steam(g.out(g.parts.torso.global_transform * Vector3(0.62 * sx, 0.95, -0.35)), Vector3(sx * 2.2, 1.6, -0.6), 0.20)
        await c.ticked
## 食い込んだ顔の正面へ寄って斬る
func punish(name_: String, aim: Callable, hp0: float, hp1: float, parts: Array, sets := 2, back := Callable()) -> void:
    c.aim_lock(aim, name_, hp0, true, back if back.is_valid() else rear); var st := func(): var u := Vector3(hit_u.x, 0, hit_u.z).normalized(); var q := loc(hit_c - u * 3.35); return Vector3(q.x, 1.6 if c.carrier == "bed" else 30.0, q.z)
    var n := sets * 3; var i0 := [0]
    var h := func(_i, _k):
        i0[0] += 1; c.lock_hp = lerpf(hp0, hp1, float(i0[0]) / n)
        for q in parts: b.flash(q)
    # 顔の横にいる時は、先に正面へ回り込む(あごを突き抜けない)
    var g0: Vector3 = st.call(); var hc := loc(hit_c); var flat := Vector3(hit_u.x, 0, hit_u.z).normalized(); var sd := flat.cross(Vector3.UP); var off: float = (c.P - hc).dot(sd)
    if absf(off) > 1.2 and (c.P - hc).dot(-flat) < 2.9: await c.step(Vector3(g0.x, g0.y, g0.z) + sd * signf(off) * 3.1 - flat * 1.0)
    for k in sets: await c.attack(st, [0, 1, 2], h, 0.03)

func S6() -> void:
    c.key = Vector3(-0.66, 0.62, -0.43)
    c.scene("8", "荷台で頭と戦う", "首を引いて口を開けたら、はじく。食い込んだら斬る")
    b.zone({"R": true}); b.parts.shutter.visible = false
    c.aim_lock(face, "頭部", 1.0, false, rear)
    c.film(func(t): var f := face(); return [b.W(Vector3(-4.5 + t * 0.5, 32.4, -41.0)), b.W(Vector3(3.0, 33.5, -14.0)).lerp(f, 0.42), 70.0], 1.5)
    b.arms.aim("gun", Vector2(120.0, -10.0)); c.snd("winch", 1.0); b.tw("cowl", 1.0, 0.45, "out"); b.tw("sway", 0.0, 0.4); b.tw("neck", Vector3(4, 27.0, 23.0), 0.75, "io", 0.38); b.tw("neck", Vector3(146, 21.0, 15.0), 2.0, "io", 1.13); b.tw("free", 1.0, 1.2, "io", 1.0)
    b.s.shake = 0.5; await c.run([Vector3(5.0, 30, -21.0), Vector3(2.4, 30, -28.0)], true)
    b.rig.begin(); for i in 48: hover(); await c.ticked
    b.s.watch = 0.0; b.heat("eye", 1.0); roar(42.0); await c.wait(0.95)
    c.lock_on = true; c.camto({"r": 8.6, "h": 3.2, "x": 0.0, "yaw": 0.0, "w": 0.18, "up": 2.8, "ahead": 5.0}, 0.01); c.game_cam(1.8)
    # 1回目: かわす。2回目: 食い込む → 角を折る
    later(1.42, func(): await c.step(Vector3(-2.4, 30, -30.6))); await lunge(0.8, false, 0.75)
    b.tw("jaw", 12.0, 0.3)
    lunge(0.8, true, 0.65); await c.wait(1.30); await c.step(Vector3(1.8, 30, -30.2)); await c.until(func(): return stuck, 3.0); await c.wait(0.15); c.hint = "食い込んで抜けない間が、攻める時"
    await punish("角", func(): return b.wat("horn", Vector3(0, 0, 3.0)), 1.0, 0.45, ["horn", "head"], 1)
    boom(b.wat("horn", Vector3(0, 0, 4)), 1.8, 0.8, "wreck"); fx.shards(b.wat("horn", Vector3(0, 0, 3)), 22, 0.6, 9.0); b.parts.horn.visible = false; fx.spark(b.wat("horn", Vector3(0, 0, 1)), Vector3.UP * 4.0, 40, 12.0); burst_pipe("head", Vector3(-1.2, 3.4, 5.6), Vector3(-0.4, 1.0, 0.4), 2.2, 0.8); c.snd("break", 1.0); stuck = false
    c.aim_lock(face, "頭部", 0.45, true, rear); roar(44.0, 0.9); await c.wait(0.35)
    # なぎ払い → 後ろへはじく
    c.hint = "なぎ払いは後ろへはじく"; b.tw("free", 0.25, 0.4); b.s.pitch = 0.0; b.tw("neck", Vector3(150, 23.0, 5.6), 0.7); b.tw("pitch", 14.0, 0.6); b.tw("jaw", 26.0, 0.5)
    for i in 3: fx.warn(b.W(Vector3(-6.4 + i * 6.0, 30, -26.0)), 3.4, 1.15, true)
    rev(1.1)
    c.snd("lock", 0.7); await c.step(Vector3(0.6, 30, -29.0)); await c.wait(0.72)
    b.tw("neck", Vector3(208, 23.4, 5.4), 0.55, "io"); c.snd("swing", 1.0); c.snd("drag", 1.0)
    later(0.05, func(): for i in 8: fx.dust(b.wat("jaw", Vector3(0, -1.4, 7)), 1.6, 5); await c.wait(0.06))
    await c.wait(0.06); await c.step(Vector3(1.2, 30, -33.4)); await c.wait(0.4)
    b.tw("free", 1.0, 0.4); b.tw("pitch", 0.0, 0.4)
    lunge(0.75, true, 0.7); await c.wait(1.30); await c.step(Vector3(-3.6, 30, -32.9)); await c.until(func(): return stuck, 3.0); await c.wait(0.1)
    await punish("頭部", face, 0.45, 0.0, ["head", "jaw"], 1)
    c.lock_on = false; b.arms.aim("gun", Vector2(172, -46))

# ------------------------------------------------------------ 9 壊れた頭が怒り狂う
var mad := false
func S7() -> void:
    await crack_head(); c.camto({"r": 9.4, "h": 4.2, "w": 0.16, "up": 2.6}, 0.3); c.game_cam(2.4)
    c.board("bed"); quake(); slides(); cannon(); missiles(); c.mobs.set_stage("bed")
    var phase := func() -> void:
        for q in [[0.55, 0.35], [0.55, 0.25], [0.6, 0.3]]: await lunge(q[0], false, q[1])
        await lunge(0.7, true, 0.35)
    phase.call(); await survive(func(): return stuck)
    c.hint = "食い込んだ。芯を斬る"; await punish("むき出しの芯", func(): return b.wat("head", Vector3(-1.5, 0.5, 3.9)), 1.0, 0.5, ["head", "jaw"], 1); stuck = false; b.gaze = null; roar(46.0, 1.0)
    var again := func() -> void:
        for q in [[0.5, 0.45], [0.5, 0.2]]: await lunge(q[0], false, q[1])
        await lunge(0.65, true, 0.3)
    again.call(); await c.step(c.P + Vector3(3.2 if c.P.x < 0.0 else -3.2, 0, -1.0)); await survive(func(): return stuck)
    await punish("むき出しの芯", func(): return b.wat("head", Vector3(-1.5, 0.5, 3.9)), 0.5, 0.0, ["head", "jaw"], 2)
    mad = false; stuck = false; c.lock_on = false; boom(b.wat("head", Vector3(-1, 0.4, 3.6)), 2.4, 1.0, "wreck"); c.snd("break", 1.0); b.tw("bed", 0.0, 0.6, "in"); await c.wait(0.1)
func crack_head() -> void:      # 頭の半分が砕ける。いま斬っていた側(mx の反対)が欠けるので、場面もカメラも左右を合わせる
    var mx: float = -b.face
    if demo(): c.board("")
    var h := func(p: Vector3) -> Vector3: return b.wat("head", p)
    var rig: RefCounted = b.rig; rig.take(); rig.begin(); b.s.free = 1.0; b.s.bite = 0.0; stuck = false; b.gaze = null; rig.free_(); rig.idle = 0.4; rig.f = 1.2; rig.z = 0.55; rig.to = unpol(Vector3(180.0 + 3.0 * mx, 20.0, 9.5)); rig.turn(180.0 + 3.0 * mx, 6.0); rig.kick(Vector3(0, 13, 5), Vector3(40 * mx, -150, 0)); b.tw("jaw", 30.0, 0.25)
    c.film(func(t): var f: Vector3 = h.call(Vector3(-0.6 * mx, -1.7, 4.6)); return [b.W(Vector3((6.0 - t * 0.24) * mx, 31.2, -34.6)), f, 58.0], 6.0); await c.wait(0.12)
    boom(h.call(Vector3(-1.5 * mx, 1.0, 5.0)), 2.6, 1.0, "wreck"); c.snd("break", 1.0); b.break_jaw(2, false, b.face); burst_pipe("head", Vector3(-3.3 * mx, -0.9, 4.6), Vector3(-0.7 * mx, -0.5, 0.8), 4.2, 1.5); later(0.7, func(): burst_pipe("head", Vector3(-2.1 * mx, 1.7, 5.1), Vector3(-0.6 * mx, 1.0, 0.2), 3.0, 1.0)); fx.shards(h.call(Vector3(-1.6 * mx, 0.8, 5)), 30, 0.7, 10.0); fx.shards(h.call(Vector3(0, 2.6, 4)), 18, 0.5, 9.0)
    # 痛みで跳ね上がって頭を振り、力が抜けて一度うなだれる
    var at_ := func() -> Vector3: return unpol(Vector3(180.0 + 3.0 * mx, 20.0, 9.5))
    later(0.55, func(): boom(h.call(Vector3(-2.2 * mx, 0.2, 3.4)), 1.4, 0.5, "wreck")); await Bellow.agony(c, b, fx, {"at": at_, "yaw": func(): return 180.0 + 2.0 * mx, "away": Vector3(0.7 * mx, 0.4, 0.4), "k": 1.15, "sec": 1.0, "ok": func(): return true})
    c.scene("9", "壊れた頭が怒り狂う", "床の傾き・廃品・砲撃・ミサイルと同時に来る")
    # 顔を上げ、残った口を裂けるほど開けて怒る。壊れた所から蒸気が噴き続ける
    mad = true; var n := [0]
    await Bellow.bellow(c, b, fx, {"at": at_, "yaw": func(): return 180.0, "pitch": 12.0, "ok": func(): return true, "k": 1.4, "pre": 0.75, "hold": 1.6, "jaw": 49.0, "each": func():
        n[0] += 1; if n[0] % 7 == 0: fx.steam(b.wat("head", Vector3(-1.4 * mx, 0.5, 3.5)), Vector3(fx.rng.randf_range(-6, 6), 5, fx.rng.randf_range(-5, 2)), 0.6)})
    c.aim_lock(func(): return b.wat("head", Vector3(-1.5 * mx, 0.5, 4.1)), "むき出しの芯", 1.0, true, rear)
## 攻撃の来る場所と廃品を見て、いちばん空いている方へはじく
func survive(done: Callable) -> void:
    var t := 0.0; var way_ := 1.0
    while not done.call() and t < 14.0:
        t += c.DT; var p := Vector2(c.P.x, c.P.z); var th := []; var alarm := false
        for q in fx.get_tree().get_nodes_in_group("mega_warn"):
            var l: Vector3 = c.boss_at_inv("bed", b.transform.affine_inverse() * q.position); var left: float = float(q.get_meta("sec")) - float(q.get_meta("t")); var e := [Vector2(l.x, l.z), float(q.get_meta("r")) + 0.5]; th.append(e)
            if left < 0.42 and p.distance_to(e[0]) < e[1]: alarm = true
        for n in rocks:
            if not is_instance_valid(n): continue
            for k in 3: th.append([Vector2(n.position.x, n.position.z - 2.6 * k), 1.7])
            if absf(n.position.x - p.x) < 1.5 and n.position.z > p.y and n.position.z - p.y < 4.6: alarm = true
        if alarm:
            var best := -99.0; var to := p
            var jw := loc(b.at("jaw", Vector3(0, -1.0, 4.5))); var jv := Vector2(jw.x, jw.z)      # 降りている顔の中は通らない
            for i in 12:
                var q := p + Vector2.UP.rotated(TAU * i / 12.0) * 4.0
                if absf(q.x) > 8.8 or q.y < 3.6 or q.y > 15.2: continue
                var s := 0.0 if absf(q.x) < 6.0 else -0.6
                for e in th: s += minf(0.0, q.distance_to(e[0]) - e[1]) * 2.0 - (0.4 if Geometry2D.get_closest_point_to_segment(e[0], p, q).distance_to(e[0]) < 1.0 else 0.0)
                s -= 0.05 * q.distance_to(Vector2(0, 8.5)) + (4.0 if Geometry2D.get_closest_point_to_segment(jv, p, q).distance_to(jv) < 3.6 and q.distance_to(jv) < p.distance_to(jv) + 2.0 else 0.0)
                if s > best: best = s; to = q
            await c.step(Vector3(to.x, 1.6, to.y)); t += 0.35
        else:
            c.slope = Vector2(0, tan(deg_to_rad(b.s.bed))); if absf(c.P.x) > 5.5: way_ = -signf(c.P.x)
            var jl := loc(b.at("jaw", Vector3(0, -1.0, 4.5))); if Vector2(jl.x - c.P.x, jl.z - c.P.z).length() < 4.6: way_ = 1.0 if c.P.x > jl.x else -1.0      # 顔から離れる側へ
            c.act = "run"; c.way = Vector3(way_, 0, clampf((8.5 - c.P.z) * 0.4, -0.7, 0.7)).normalized(); var v: Vector3 = c.vel * c.DT; c.P = Vector3(c.P.x + v.x, 1.6, c.P.z + v.z); await c.ticked
    c.act = ""
func quake() -> void:
    var Q := [[8.5, 1.1], [3.0, 0.9], [10.5, 1.2], [4.0, 1.0], [9.0, 1.1], [2.0, 1.0], [8.0, 1.2]]
    for i in (Q.size() if demo() else 9999):
        var q: Array = Q[i % Q.size()]; if not mad: return
        b.tw("bed", q[0], q[1]); c.snd("winch", 0.5); await c.wait(q[1] + 0.35)
## 傾く床の上の点(荷台の座標)に貼り付く輪
func on_bed(p: Vector3) -> Callable: return func(r: float, sec: float): warn_bed(p, r, sec)
## 食い込んで抜けない間は、撃つ側も味方の頭を避けて撃たない(反撃の間)
func clear_shot() -> void:
    while mad and stuck and not demo(): await c.ticked
func cannon() -> void:      # 背後の大砲台。砲身を高く上げ、前の壁と首を越えて落とす
    while mad:
        await clear_shot(); if not mad: return
        var p: Vector3 = loc(me()) + Vector3(fx.rng.randf_range(-2.6, 2.6), 0, fx.rng.randf_range(-1.0, 2.6)); p.x = clampf(p.x, -5.5, 9); p.z = clampf(p.z, 3.0, 17.0); p.y = 1.6
        await shell("gun", func(): return b.wat("bed", p), 1.75, 2.6, 0.42, [7.0, 9.0, 12.0, 15.0], on_bed(p)); await c.wait(0.45 if demo() else 1.1)
func missiles() -> void:
    await c.wait(0.7); var n := 0
    while mad:
        await clear_shot()
        for k in (3 if demo() else 2):
            if not mad: return
            var o := loc(me()); var p := Vector3(clampf(o.x + fx.rng.randf_range(-6.5, 6.5), -10.0, 10.0), 1.6, clampf(o.z + fx.rng.randf_range(-3.5, 5.0), 3.2, 17.0)); n += 1; missile(["pod_R0", "pod_L1", "pod_R1", "pod_L2"][n % 4], b.wat("bed", p), 2.0, 1.8, on_bed(p)); await c.wait(0.16)
        await c.wait(1.25 if demo() else 1.9)

# ------------------------------------------------------------ 10 もがく首が、背中を叩き抜く
## 首の片側の油圧が吹き飛び、伸びきった腕が、おもりのように振り回される。狙って打つ動きは無い。
## 首は「ばね・重さ・噴き出しの反動」で動き、通り道にあった物へ触れた時だけ、その時の速さと向きで物が飛び、首も跳ね返る。
var nv := Vector3.ZERO; var roll_ := Vector2.ZERO; var chew := 0.0; var ph := 0.0; var broke := {}
const NECK := ["slew", "boom", "arm", "head", "jaw", "eye", "horn", "crown", "mill", "cowl_L", "cowl_R"]
const LOOSE := ["stack", "bridge", "radar", "bw_R2", "bw_R1", "bw_R0", "bw_L2", "bw_L1", "bw_L0", "cowl_L", "cowl_R"]
## 首が触れた物を払いのける。was は1コマ前の骨の場所。触れて首が跳ね返った分は、nv の変化として残る
func sweep_by(was: Array) -> Array:
    b.apply(0.0); var e: Vector3 = b.at("arm"); var w: Vector3 = b.at("head"); var h: Vector3 = b.at("head", Vector3(0, 0, 6.5)); var rod := [[b.at("boom", Vector3(0, 0, 5)), e, 1.5], [e, w, 1.6], [b.at("head", Vector3(0, 0, 1.0)), h, 2.2], [b.at("jaw", Vector3(0, -0.8, 0.8)), b.at("jaw", Vector3(0, -1.0, 6.6)), 1.4]]
    for i in 4:
        for q in b.arms.touch(rod[i][0], rod[i][1], rod[i][2], NECK):
            if not q in LOOSE or broke.has(q) and not (b.flung.has(q) or b.toppled.has(q)): continue
            var m: Vector3 = b.xf(q) * (b.parts[q].mesh.get_aabb() as AABB).get_center(); var on_ := Geometry3D.get_closest_point_to_segment(m, rod[i][0], rod[i][1]); var v := Vector3.ZERO
            if not was.is_empty(): var f: float = on_.distance_to(rod[i][0]) / maxf(rod[i][0].distance_to(rod[i][1]), 0.1); v = (on_ - (was[i][0] as Vector3).lerp(was[i][1], f)) / c.DT
            if b.toppled.has(q): b.toppled[q].w = clampf(maxf(b.toppled[q].w, v.length() / 5.0), 0.0, 3.4)
            elif b.flung.has(q):      # まだ首に押されている間は、首と同じ速さで運ばれ、押し出される
                var fl: Dictionary = b.flung[q]; var away := m - on_; away = (away.normalized() if away.length() > 0.2 else Vector3.UP) + v.normalized() * 0.5; fl.v = v * 1.05 + away * 9.0 + Vector3.UP * 2.0; fl.p += away * 0.18; fl["push"] = float(fl.get("push", 0.0)) + c.DT
            elif v.length() > 5.0: knock(q, on_.lerp(m, 0.4), v)
    if not b.bump.is_empty():      # 壁は、頭が当たったその瞬間の速さで壊れる
        var k: String = b.bump[0]; var v: Vector3 = (rod[2][1] - was[2][1]) / c.DT if not was.is_empty() else Vector3.ZERO
        if not broke.has(k) and v.length() > 5.0: knock(k, b.bump[1], v)
        b.bump = []
    return rod
## 振り乱す首。ばね(k)と重さ(d)で goal を追い、そこへ速さの変わる2つの波(wr)を重ねる
func thrash(sec: float, goal: Callable, k := Vector3(7.0, 9.0, 10.0), d := Vector3(1.1, 2.6, 2.4), wr := 1.0) -> void:
    var t := 0.0; var was := []; var lag: float = b.s.nyaw; var lv := 0.0
    while t < sec:
        t += c.DT; var g: Vector3 = goal.call(t); var n: Vector3 = b.s.neck; var old := nv.x
        # 振り乱す力。速さの変わる2つの波を重ね、上下を大きく、左右を少し遅らせて打つ。同じ形は2度来ない
        ph += c.DT * (6.6 + 2.0 * sin(c.T * 1.9)); var up_ := sin(ph) + 0.55 * sin(ph * 1.71 + 1.1); var oz := nv.z
        nv += (k * (g - n) - d * nv + wr * Vector3(230.0 * sin(ph * 0.83 + 0.6), 0, 135.0 * up_)) * c.DT; if absf(n.y * sin(deg_to_rad(n.x))) < 20.0 and n.z < 5.5: nv.z += ((5.5 - n.z) * 150.0 - nv.z * 7.0) * c.DT      # 荷台の上では、床へ深く沈まない
        n += nv * c.DT; n.y = clampf(n.y, 8.0, 36.4)
        if n.x > 327.0: n.x = 327.0; nv.x = -0.2 * absf(nv.x)      # 旋回の止め
        b.s.neck = n
        # 頭とあごは、首の加速に遅れてついてくる
        lv += (-(nv.x - old) / c.DT * 0.030 - lag * 46.0 / 9.0 - lv * 2.2) * c.DT * 9.0; lag = clampf(lag + lv * c.DT, -52.0, 52.0); b.s.nyaw = lag; b.s.pitch = lerpf(b.s.pitch, clampf(-nv.z * 2.2 - 6.0, -40.0, 38.0), 0.12)
        # 首が左右へ切り返すたびに、重い頭が軸まわりに振れ残り、ばねで行き過ぎて戻る。あごは、頭が跳ね上がる時に取り残されて開き、落ちる時に閉じる
        roll_.y += (clampf(-(nv.x - old) / c.DT * 1.7, -2200.0, 2200.0) + wr * 900.0 * sin(ph * 0.5 + 2.0) - roll_.x * 58.0 - signf(roll_.x) * maxf(absf(roll_.x) - 34.0, 0.0) * 190.0 - roll_.y * 3.6) * c.DT; roll_.x = clampf(roll_.x + roll_.y * c.DT, -56.0, 56.0); b.s.nroll = roll_.x
        chew += ((20.0 + absf(nv.x) * 0.07 - b.s.jaw) * 95.0 + clampf((nv.z - oz) / c.DT, -260.0, 260.0) * 9.0 - chew * 5.5) * c.DT; b.s.jaw = clampf(b.s.jaw + chew * c.DT, 5.0, 50.0); b.s.jawroll = lerpf(b.s.jawroll, (16.0 * b.droop) + lv * 0.08 - roll_.y * 0.05, 0.14)
        was = sweep_by(was); await c.ticked
## 当たった物が、当たった速さと向きで飛ぶ
func knock(q: String, at_: Vector3, v: Vector3) -> void:
    broke[q] = true; var u := v.limit_length(26.0); print("KNOCK ", snappedf(c.T, 0.01), " ", q, " ", u.snapped(Vector3.ONE * 0.1))
    boom(b.W(at_), 1.7, 0.9); fx.shards(b.W(at_), 18, 0.5, 9.0); c.snd("slam", 0.9); c.snd("clank", 0.8); nv *= Vector3(-0.2 if q == "bridge" else 0.80, 0.6, 0.5); nv.z += 3.2
    if q == "radar": b.parts.radar.visible = false; return
    if q == "bridge": broke["radar"] = true
    if q == "bw_R1":      # 伸びきった頭の角が真正面から入る壁。飛ばずに、その場で裂けて散る
        b.parts.bw_R1.visible = false; for z_ in [-3.6, 0.0, 3.6]: var p_: Vector3 = b.W(at_ + Vector3(0, 0.6, z_)); fx.shards(p_, 14, 1.0, 12.0); fx.dust(p_, 2.2, 6); fx.spark(p_, b.transform.basis * (u * 0.4 + Vector3.UP * 3.0), 12, 7.0)
        return
    if q in ["stack", "bridge"]: b.topple(q, u, clampf(u.length() / 8.0, 0.5, 2.0)); return
    var side := -1.0 if at_.x < 0.0 else 1.0; if q.begins_with("bw_") and u.x * side < 0.0: u.x *= -0.4      # 壁は必ず外へ倒れて飛ぶ
    var o := Vector3(u.x * 1.12 + side * (10.0 if q.begins_with("bw_") else 3.0), 8.0 + maxf(u.y, 0.0) * 0.4, minf(u.z, 3.0)); b.fling(q, o, Vector3(o.z, 0.0, -o.x).normalized() * 1.15 + Vector3(0, 0.3, 0))
func snap_pipe(k: String, a: Vector3, d: Vector3) -> void: boom(b.wat(k, a), 1.3, 0.5); burst_pipe(k, a, d, 3.2, 1.3)
func S8() -> void:
    c.scene("10", "もがく首が、背中を壊していく", "振り回される首から離れる。床が抜けて、道が開く")
    if demo(): c.board(""); c.P.y = 30.0
    c.mobs.set_stage(""); c.aim_lock(func(): return b.W(Vector3(0, 32, -14)), "", -1.0, false, rear); broke.clear(); nv = Vector3.ZERO; roll_ = Vector2.ZERO; chew = 0.0; ph = 0.0; b.hand.clear()
    b.rig.take(); b.rig.end(); b.s.bite = 0.0; b.tw("free", 0.0, 0.25); b.s.watch = 0.0; roar(50.0, 1.0); Bellow.breath(c, b, fx, 1.2, 1.5, func(): return true); b.tweens = b.tweens.filter(func(q): return not q.k in ["neck", "jaw", "pitch"])
    var eye_ := [b.at("head", Vector3(0, 0, 3)), 0.0]; c.film(func(t):      # 暴れる顔を近くから見せ、首が伸びて壁へ向かう所で、全体の見える高さへ引く。首が機体の外まで回ったら、そちらへ寄って追う
        var u := smoothstep(2.1, 3.3, t); var h: Vector3 = b.at("head"); eye_[1] = lerpf(eye_[1], smoothstep(12.0, 26.0, absf(h.x)), 0.05); eye_[0] = (eye_[0] as Vector3).lerp(Vector3(-1.0, 35.0, -4.0).lerp(h, lerpf(lerpf(0.80, 0.46, u), 0.80, eye_[1])), lerpf(0.10, 0.045 + 0.03 * eye_[1], u)); return [b.W(Vector3(8.5 * -b.face, 37.5, -50.0).lerp(Vector3(13.0, 60.0, -56.0), u)), b.W(eye_[0]), lerpf(lerpf(64.0, 72.0, u), 47.0, eye_[1])], 3.0 if demo() else 99.0)
    if demo(): later(0.2, func(): await c.step(Vector3(3.8, 30, -35.4)); await c.run([Vector3(9.4, 30, -38.0)], true))
    b.soft = true; b.bump = []; b.fit_was = Vector3.ZERO
    # 痛みで跳ね上がる
    nv = Vector3(-10, -16, 30); await thrash(0.45, func(_t): return Vector3(172, 17, 19))
    # 首を暴れさせる。左右へ打ち返しながら、上下にも大きく波打ち、顔は遅れて軸まわりに振れる
    var wn := [0.0, 0.0]; await thrash(2.0, func(t):
        var e := smoothstep(0.0, 0.25, t) * (1.0 - 0.35 * smoothstep(1.4, 2.0, t)); var side_ := sin(t * 8.4 + 0.35 * sin(t * 5.1)); if t - wn[0] > 0.36: wn[0] = t; c.snd("creak" if fmod(t, 0.8) < 0.4 else "clank", 0.7); fx.steam(b.wat("head", Vector3(1.6 * b.face, 0.5, 3.5)), Vector3(4.0 * signf(side_), 4, 0), 0.5)
        return Vector3(180.0 + 21.0 * e * side_, 17.0 + 2.5 * sin(t * 6.1 + 1.0), 13.0 + e * (6.5 * sin(t * 11.3 + 0.8) * (0.65 + 0.35 * sin(t * 3.7)) + 2.5 * sin(t * 5.3))), Vector3(62, 20, 105), Vector3(4.2, 4.0, 5.0), 0.35)
    # 支えていた油圧が抜けて、首が重さで伸びて垂れる
    snap_pipe("boom", Vector3(-1.9, -1.2, 9.0), Vector3(-1, 0.4, 0)); c.snd("creak", 0.9); nv = Vector3(nv.x * 0.3, nv.y * 0.5 + 26.0, clampf(nv.z, -6.0, 8.0) - 12.0); await thrash(0.55, func(_t): return Vector3(174, 31.5, 9.0), Vector3(3, 10, 9), Vector3(2, 4.0, 3.0))
    # 反対側の噴き出しに押されて、伸びきったまま右へ流れる
    snap_pipe("arm", Vector3(1.4, 0.0, 7.0), Vector3(1, 0.3, 0)); snap_pipe("boom", Vector3(1.9, -1.2, 9.0), Vector3(1, 0.3, 0)); nv.x += 62.0; b.s.wild = 1.0
    await thrash(2.0, func(t): return Vector3(326, 32.8, 9.0 if b.s.neck.x < 234.0 else 0.6), Vector3(0.75, 9, 8), Vector3(0.12, 3.0, 3.0))
    # 引っかかって止まり、残った油圧に引き戻されて、反対へ行き過ぎる
    c.snd("creak", 0.9); await thrash(1.9, func(_t): return Vector3(172, 28.0, 11.0), Vector3(3.4, 5.0, 5.0), Vector3(1.1, 2.6, 2.6))
    # 引き戻された勢いのまま、画面の左上へ振り上がる。カメラは少し引いて、落ちて転がり終わるまでを1つの画に収める
    var look_ := [Vector3(6.0, 43.0, -21.0)]; c.film(func(_t):
        var h: Vector3 = b.at("head", Vector3(0, -1.0, 2.5)); look_[0] = (look_[0] as Vector3).lerp(Vector3(h.x * (0.72 if h.x > 0.0 else 0.62), lerpf(33.5, h.y, 0.52), -23.0), 0.085); return [b.W(Vector3(3.2, 43.5, -59.0)), b.W(look_[0]), 68.0], 6.0)
    c.snd("winch", 0.8); await thrash(0.80, func(_t): return Vector3(146, 26.0, 23.0), Vector3(16, 9, 14), Vector3(4.2, 4.0, 4.2), 0.45)
    await go_limp(); b.soft = false
    b.tweens = b.tweens.filter(func(q): return not q.k in ["neck", "pitch", "jaw", "nyaw", "nroll"]); b.gaze = null; b.heat("eye", 0.0); b.burning.append(["arm", 0.05, Vector3(0, 1.4, 5), 0.7])
    # 倒れた後は、少しの間まったく動かない。それから引きつけが始まる
    await c.wait(0.45); down_cam(-6.5 * b.face, 15.5, 0.0); await c.wait(0.35); b.fit_t = b.T; b.tw("agony", 1.0, 0.05); await c.wait(1.9)      # 動けなくなっても、目はついたまま、体だけが引きつける
## 左上で力が抜け、首ごと落ちてくる。床で弾み、その拍子に床が抜ける。落ちてきた勢いのまま横へ流れ、穴の横で二度目に小さく弾み、少し滑って止まる
## 高さは重さだけで決まる(G)。横と前後の速さは、床に触れるたびに減る。頭は首に遅れて振られ、床に触れた所で向きが返る
const G := 27.0; const HIT_AT := Vector3(178.5, 24.6, 10.3)      # 床に触れる時の手首
func go_limp() -> void:
    snap_pipe("boom", Vector3(1.9, -1.2, 9.0), Vector3(1, 0.3, 0)); c.snd("creak", 1.0); c.snd("steam", 0.9); b.s.wild = 0.0; b.s.bite = 5.0      # 深さは、ここから先は首の高さで決める
    var p: Vector3 = b.s.neck; var v := Vector3(clampf(nv.x, -30.0, 30.0), clampf(nv.y, -8.0, 8.0), clampf(nv.z, -3.0, 5.0)); var q := Vector3(b.s.pitch, b.s.nyaw, b.s.nroll); var j0: float = b.s.jaw; var t := 0.0
    var fall: float = (v.z + sqrt(v.z * v.z + 2.0 * G * maxf(p.z - HIT_AT.z, 0.5))) / G; var ve := Vector2(31.0, 6.0); later(fall * 0.45, func(): c.snd("swing", 0.9))
    b.tw("jawroll", 16.0 * b.droop, 0.6)
    while t < fall:
        t += c.DT; var u := minf(t / fall, 1.0); var h := Vector4(2.0 * u * u * u - 3.0 * u * u + 1.0, (u * u * u - 2.0 * u * u + u) * fall, 3.0 * u * u - 2.0 * u * u * u, (u * u * u - u * u) * fall); var s: float = minf(t, fall)
        b.s.neck = Vector3(p.x * h.x + v.x * h.y + HIT_AT.x * h.z + ve.x * h.w, p.y * h.x + v.y * h.y + HIT_AT.y * h.z + ve.y * h.w, p.z + v.z * s - 0.5 * G * s * s)
        # 力の抜けた頭は、まずうなだれ、首が落ち始めると置いていかれて鼻先が上がり、最後に重い鼻先から落ちる
        b.s.pitch = lerpf(q.x, 24.0, smoothstep(0.0, 0.30, u)) - 30.0 * smoothstep(0.22, 0.62, u) + 34.0 * smoothstep(0.62, 1.0, u); b.s.nyaw = lerpf(q.y, -16.0, smoothstep(0.0, 0.7, u)); b.s.nroll = lerpf(q.z, 12.0, smoothstep(0.0, 0.8, u)); b.s.jaw = lerpf(j0, 30.0, smoothstep(0.0, 0.4, u)) + 10.0 * sin(u * 9.0) * u; await c.ticked
    # 床に触れる。頭の重さで床がたわむ間だけ沈み、押し返される時に床が抜ける
    c.snd("slam", 1.0); b.s.shake = 1.3; fx.dust(b.W(Vector3(0, 30, -26.5)), 4.0, 12); var n: Vector3 = b.s.neck; q = Vector3(b.s.pitch, b.s.nyaw, b.s.nroll); t = 0.0; const PUSH := 0.09
    while t < PUSH: t += c.DT; var u := minf(t / PUSH, 1.0); b.s.neck = n + Vector3(1.6 * u, 0.4 * u, -1.0 * sin(u * PI * 0.5)); b.s.jaw = lerpf(b.s.jaw, 6.0, 0.4); b.s.pitch = q.x + 5.0 * u; await c.ticked
    b.open_hole(); hitp(Vector3(0, 30.5, -26.5), 3.0); fx.dust(b.W(Vector3(0, 30, -26.5)), 5.0, 22); fx.shards(b.W(Vector3(0, 30, -26)), 30, 0.8, 9.0); c.snd("break", 1.0); c.snd("boom", 0.9); b.s.shake = 1.8
    # 弾む。1回目は高く、2回目は低く。横の勢いは残ったまま
    await hop_(13.0, 194.4, 30.4, 9.95, Vector3(18.0, 9.0, -13.0), Vector3(-14.0, 0, 0), 5.0)
    c.snd("slam", 0.95); b.s.shake = 1.0; fx.dust(b.wat("head", Vector3(0, -2, 5)), 3.6, 14); fx.shards(b.wat("head", Vector3(0, -2, 5)), 8, 0.4, 6.0)
    await hop_(5.2, 197.3, 31.3, 10.0, Vector3(HELD_PITCH + 2.0, -3.0, 4.0), Vector3(-5.0, 0, 0), 0.50)
    c.snd("clank", 0.9); c.snd("creak", 0.5); b.s.shake = maxf(b.s.shake, 0.45); fx.dust(b.wat("head", Vector3(0, -2, 4)), 2.4, 8); n = b.s.neck; q = Vector3(b.s.pitch, b.s.nyaw, b.s.nroll); t = 0.0; j0 = b.s.jaw
    # 床をこすって止まる。頭が最後に1度だけ、ゆっくり傾き直す
    while t < 0.55: t += c.DT; var e := 1.0 - exp(-t * 8.0); var r := exp(-t * 7.0) * sin(t * 21.0); b.s.neck = Vector3(lerpf(n.x, HELD_NECK.x, e), lerpf(n.y, HELD_NECK.y, e), 10.0); b.s.pitch = lerpf(q.x, HELD_PITCH, e) + 1.6 * r; b.s.nyaw = lerpf(q.y, 0.0, e); b.s.nroll = lerpf(q.z, 0.0, e) + 2.0 * r; b.s.jaw = lerpf(j0, 24.0, e) + 5.0 * r; await c.ticked
    b.s.neck = HELD_NECK; b.s.pitch = HELD_PITCH; b.s.nyaw = 0.0; b.s.nroll = 0.0; b.s.jaw = 24.0      # 床に載った形は同じ。ここからは床が支える
## 床から1回弾む。up=弾む速さ, yaw/out/z=次に床へ触れる時の手首, att=その時の頭の向き(前傾, 左右, 傾き), top=いちばん高い所での向きの足し分, bite=床の支え(大きいほど効かない)
func hop_(up: float, yaw: float, out: float, z: float, att: Vector3, top: Vector3, bite: float) -> void:
    var a: Vector3 = b.s.neck; var q := Vector3(b.s.pitch, b.s.nyaw, b.s.nroll); var j0: float = b.s.jaw; var t := 0.0; var sec: float = (up + sqrt(maxf(up * up + 2.0 * G * (a.z - z), 0.0))) / G; b.s.bite = bite
    while t < sec:
        t += c.DT; var s := minf(t, sec); var u := s / sec; var w := u * (1.14 - 0.14 * u); b.s.neck = Vector3(lerpf(a.x, yaw, w), lerpf(a.y, out, w), a.z + up * s - 0.5 * G * s * s); var k := smoothstep(0.0, 1.0, u)
        b.s.pitch = lerpf(q.x, att.x, k) + top.x * sin(PI * pow(u, 0.8)); b.s.nyaw = lerpf(q.y, att.y, k); b.s.nroll = lerpf(q.z, att.z, k); b.s.jaw = lerpf(j0, 12.0, k) + 26.0 * sin(PI * pow(u, 0.7)) * minf(up / 8.0, 1.0); await c.ticked
const REST_NECK := Vector3(198, 31.5, 3.4); const REST_PITCH := 22.0; const HELD_NECK := Vector3(198, 31.5, 4.1); const HELD_PITCH := 17.0      # HELD=残った油圧で、少しだけ持ち上がっている
func hitp(p: Vector3, s := 2.2) -> void: boom(b.W(p), s, 1.1); fx.shards(b.W(p), 20, 0.6, 11.0); c.snd("slam", 1.0); c.snd("clank", 0.8)
func ruins() -> void:
    for q in ["stack", "bridge", "bw_R0", "bw_R1"]: b.parts[q].visible = false; broke[q] = true
    b.open_hole(true); b.s.merge({"free": 0.0, "watch": 0.0, "neck": HELD_NECK, "pitch": HELD_PITCH, "jaw": 24.0, "bite": 0.50, "agony": 1.0}, true)
    for i in 3: b.apply(0.0)

# ------------------------------------------------------------ 11 内部
var sky := Color(0, 0, 0, 2)
func indoors(v: bool) -> void:
    if not v and sky.a < 1.5: c.air.background_color = sky
    c.key = Vector3(-0.45, 0.65, 0.70); b.inside(v); c.stage.visible = not v; c.shade.visible = not v; fx.smoke_col = Color("a3a4a8") if v else Color("6d5f5c"); fx.tint = Color(0.70, 0.71, 0.73) if v else Color.WHITE
    fx.dust_col = Color("a9a7a6") if v else Color("a48a72"); fx.chip_cs = [Color("8f8e90"), Color("75747b"), Color("5e5c63"), Color("7d6456")] if v else [Color("c58a28"), Color("75747b"), Color("5b5961"), Color("7a4c30")]      # 体の中は灰色の鋼と、くすんだ銅
func S9() -> void:
    c.scene("11", "開いた穴から、中心部へ", "砕けた床を伝って、船底まで降りる")
    c.aim_lock(func(): return b.W(Vector3(0, 24, -10)), "", -1.0, false); c.camto({"r": 8.0, "h": 4.0, "x": 0.0, "w": 0.2, "yaw": 0.0, "up": 0.6, "ahead": 4.0}, 0.01); c.game_cam(2.0)
    await c.run([Vector3(3.4, 29.98, -33.6), Vector3(-1.2, 29.72, -31.3)], false)
    c.hop(Vector3(-0.4, 22.4, -25.6), 1.9, 0.92, 0.2); await c.wait(0.34)
    indoors(true); c.film(func(_t): return [b.W(Vector3(3.5, 23.9, -22.0)), b.W(Vector3(-1.1, 25.6, -28.4)), 76.0], 99.0); await c.wait(0.52); fx.dust(b.W(Vector3(-0.4, 22.4, -25.6)), 1.6, 9); b.s.shake = 0.3; await c.wait(0.30)
    # 機関室の奥で床が途切れ、下まで抜けている
    c.aim_lock(func(): return b.W(Vector3(0, 12.0, -40)), "", -1.0, false); c.camto({"r": 5.6, "h": 3.4, "w": 0.3, "up": 0.4, "ahead": 4.0}, 0.01); c.game_cam(99.0)
    await c.run([Vector3(-1.4, 22.4, -30.9)], false)
    # 真上から: 層を3つ抜けて、船底まで17m
    c.film(func(t): return [b.W(Vector3(1.4, 27.2 - t * 1.6, -32.4)), b.W(Vector3(0.0, 8.0, -37.0)), 78.0], 99.0)
    await drop(Vector3(-3.4, 18.2, -36.4), 0.72); await c.run([Vector3(-2.7, 18.2, -36.8)], false); await drop(Vector3(3.3, 14.0, -36.6), 0.72)
    # 底から見上げる: 入ってきた穴が遠い
    c.film(func(t): return [b.W(Vector3(0.6, 5.9, -32.0)), b.W(Vector3(-0.3, 15.5 - t * 2.6, -37.4)), 82.0], 99.0)
    await c.run([Vector3(2.7, 14.0, -36.8)], false); await drop(Vector3(-3.2, 9.6, -36.8), 0.72); await c.run([Vector3(-2.2, 9.6, -36.0)], false); await c.hop(Vector3(0.8, 5.0, -34.4), 1.5, 0.70, 0.10); fx.dust(b.W(c.P), 1.0, 6); b.s.shake = 0.25
    # 船底の通路。履帯を回す大歯車の間を、中心へ向かって走る
    if sky.a > 1.5: sky = c.air.background_color
    c.air.background_color = Color("081218"); b.parts.bed.visible = false; c.hint = "大歯車の間を、機体の真ん中へ"; c.aim_lock(func(): return b.W(Vector3(0, 8.0, 0)), "", -1.0, false); c.camto({"r": 5.8, "h": 2.7, "w": 0.35, "up": 1.0, "ahead": 5.0}, 0.01); c.game_cam(99.0); jets()
    await c.run([Vector3(0.3, 5.0, -29.6)], false); await c.wait(0.02); await c.step(Vector3(-0.5, 5.0, -25.4)); await c.run([Vector3(-0.2, 5.0, -22.6)], false); await c.step(Vector3(0.4, 5.0, -18.4))
    # 厚さ2.6mの防護扉を抜けると、核の部屋
    c.film(func(t): return [b.W(Vector3(0.9, 7.4 - t * 0.35, -21.4 + t * 3.1)), b.W(Vector3(0, 8.4 + smoothstep(1.0, 2.8, t) * 3.4, 2.0)), 70.0 + 6.0 * smoothstep(1.2, 2.8, t)], 1.4)
    await c.run([Vector3(0.0, 5.0, -6.4)], false)
func drop(to: Vector3, sec: float) -> void: await c.hop(to, 0.9, sec, 0.10); fx.dust(b.W(to), 1.0, 6); b.s.shake = maxf(b.s.shake, 0.22)
## 通路を横切る蒸気。吹き終わりにはじいて抜ける
func jets() -> void:
    for z in [-27.4, -20.6]: jet(z)
func jet(z: float) -> void:
    var t := 0.0
    while t < 9.0 and b.within and absf(me().z - z) > 1.2:
        t += c.DT; var on: bool = me().z < z - 2.6
        if on and fmod(t, 0.10) < c.DT: for sx in [-1.0, 1.0]: fx.steam(b.W(Vector3(sx * 2.3, 5.5, z)), Vector3(-sx * 8.0, 0.8, 0), 0.20)
        if fmod(t, 0.5) < c.DT and on: c.snd("steam", 0.35)
        await c.ticked

# ------------------------------------------------------------ 12 ガーディアン → 13 核
## 外の、倒れた頭。引きつけていた目がふっと消え、支えていた最後の力が抜けて、頭・あご・裂けた装甲が沈む。重機の意識が、中の本体へ移る
func down_cam(side: float, far: float, sink: float) -> void:
    b.apply(0.0); var f: Transform3D = b.xf("eye"); var z := f.basis.z; z.y = 0.0; z = z.normalized(); var x := Vector3.UP.cross(z); var e: Vector3 = f * Vector3(0.0, 0.8, 7.1)
    c.film(func(t): return [b.W(e + z * (far - t * 0.35) + x * (side - t * 0.2) + Vector3.UP * 3.4), b.W(e + Vector3.DOWN * (1.5 + sink * smoothstep(0.9, 1.7, t)) - z), 50.0], 99.0)
func head_dies() -> void:
    var room: AABB = c.room; c.room = AABB(); indoors(false); b.parts.bed.visible = true; c.key = Vector3(-0.66, 0.62, -0.43); var ui: bool = c.show_ui; c.show_ui = false; c.player.visible = false; g.get_parent().visible = false; b.s.slump = 0.0; b.s.agony = 1.0; b.lost = 0.0
    down_cam(-5.0 * b.face, 15.0, 0.0); await c.wait(0.80)
    b.tw("agony", 0.0, 0.10); c.snd("steam", 0.5)
    for v in [0.75, 0.35, 0.90, 1.0]: b.lost = v; await c.wait(0.07)
    await c.wait(0.16)
    b.tw("neck", REST_NECK, 0.62, "in"); b.tw("pitch", REST_PITCH, 0.66, "in"); b.tw("jaw", 11.0, 0.72, "in"); b.tw("bite", 0.68, 0.72, "in"); b.tw("slump", 1.0, 0.95, "in"); c.snd("creak", 0.9); await c.wait(0.62)
    c.snd("slam", 0.7); fx.dust(b.wat("head", Vector3(0, -2.4, 5)), 2.2, 9); await c.wait(0.34); c.snd("clank", 0.5); fx.shards(b.wat("jaw", Vector3(0, -0.8, 4.5)), 4, 0.16, 2.0); await c.wait(0.42)
    c.room = room; indoors(true); b.parts.bed.visible = false; c.show_ui = ui; c.player.visible = true; g.get_parent().visible = true; c.air.background_color = Color("081218")
var g: Node3D
## 廊下から見えるように、部屋へ入る前から窪みに置いておく。2回目からは、降り立った姿で待つ
func seat_guard(again: bool) -> void:
    if g == null or not is_instance_valid(g) or c.warden != g: call_guard()
    if again: g.position = Vector3(0, 5, 8.6); g.pose("calm", 100.0); g.s.merge({"clamp": 0.0, "power": 1.0, "chest": 1.0, "visor": 1.0, "slack": 0.3}, true)
    else: g.position = g.DOCK; g.pose("dock", 100.0); g.s.merge({"clamp": 1.0, "power": 0.0, "chest": 0.0, "visor": 0.0, "slack": 0.3}, true)
    g.yaw = PI; g.rotation.y = PI; g.plant()
func call_guard() -> void:
    var hold := Node3D.new(); hold.name = "GuardianHold"; c.world.add_child(hold); hold.transform = b.transform; g = Guardian.new(); hold.add_child(g); g.setup(); g.wire(); c.warden = g; c.sun_map.cast(hold)
    if c.opt.get("seen", "0") == "1": load("res://mega/mega_kit.gd").only_seen(g.parts, "res://mega/guardian_seen.glb")
    for k in g.mats: for q in [["haze_color", Color("#171e23")], ["haze_range", Vector2(14, 60)], ["haze_max", 0.16], ["dim", 0.60], ["lamp", Vector4(b.wat("kcore").x, b.wat("kcore").y, b.wat("kcore").z, 40.0)]]: g.mats[k].set_shader_parameter(q[0], q[1])
func gface(p: Vector3, sec := 0.4) -> void:      # 体を p へ向ける
    var a: float = g.yaw; var z := atan2(p.x - g.position.x, p.z - g.position.z); var n := maxi(1, int(sec / c.DT))
    for i in n: g.yaw = lerp_angle(a, z, smoothstep(0.0, 1.0, float(i + 1) / n)); await c.ticked
func glide(to: Vector3, sec: float, pw := 1.0) -> void:   # 肩のタービンで滑る
    var a: Vector3 = g.position; var n := int(sec / c.DT); g.tw("glide", 1.0, 0.12); c.snd("boost", 1.0); var u := (to - a).normalized()
    for i in n:
        var f := pow(float(i + 1) / n, pw); f = f if pw != 1.0 else smoothstep(0.0, 1.0, f); var q := a.lerp(to, f); g.vel = (q - g.position) / c.DT; g.position = q
        if i % 4 == 0: for sx in [-1.0, 1.0]: fx.add_puff(b.W(g.transform * Vector3(sx * 1.2, 3.9, -0.6)), -u * 7.0, 0.30, 0.28, Color("bfe9f5"), true, 1.6)
        if i % 5 == 0: fx.dust(b.W(g.position), 1.3, 3)
        await c.ticked
    g.vel = Vector3.ZERO; g.tw("glide", 0.0, 0.18); g.plant()
func stomp(k := 0.35) -> void: b.s.shake = maxf(b.s.shake, k); c.snd("clank", 0.7)
## 盾を1枚飛ばす。縦の刃のように回って、床へ突き刺さる
var stuck_at := {}
func hurl(i: int, at: Vector3, tell := 0.62) -> void:
    fx.warn(b.W(at), 1.7, tell + 0.22); c.snd("lock", 0.6); g.flash("sh%d" % i, 0.7); g.let_go(i, g.grip(i)); var a: Transform3D = g.loose[i]; var out: Vector3 = (a.origin - g.transform * Vector3(0, 4.0, -1.1)).normalized()
    var u := (at - a.origin); u.y = 0.0; u = u.normalized(); var side := Vector3.UP.cross(u); var up: Basis = Basis(u, Vector3.UP, u.cross(Vector3.UP))      # 盾の面の法線が横を向く
    var q0 := a.basis.get_rotation_quaternion(); var t := 0.0
    while t < tell: t += c.DT; var f := smoothstep(0.0, tell, t); var o := a.origin + (out * 2.1 + Vector3(0, 1.0 if i < 2 else 0.0, 0)) * f; g.loose[i] = Transform3D(Basis(q0.slerp((up * Basis(Vector3.BACK, -TAU * 1.5 * f * f * f)).get_rotation_quaternion(), smoothstep(0.12, 0.70, f))), o); await c.ticked
    var s0: Vector3 = g.loose[i].origin; var e := Vector3(at.x, 5.62, at.z); c.snd("swing", 1.0); t = 0.0
    while t < 0.22: t += c.DT; var f := clampf(t / 0.22, 0.0, 1.0); g.loose[i] = Transform3D(up * Basis(Vector3.BACK, -PI * 3.0 - TAU * f + 0.42 * f), s0.lerp(e, f)); await c.ticked
    b.s.shake = maxf(b.s.shake, 0.6); c.snd("slam", 0.9); c.snd("clank", 0.8); fx.dust(b.W(at), 1.6, 9); fx.shards(b.W(at) + Vector3.UP * 0.3, 9, 0.28, 8.0); stuck_at[i] = g.loose[i]
    t = 0.0
    while t < 0.3 and g.loose.has(i) and stuck_at.has(i): t += c.DT; g.loose[i] = Transform3D((stuck_at[i] as Transform3D).basis * Basis(Vector3.BACK, 0.07 * sin(t * 60.0) * (1.0 - t / 0.3)), (stuck_at[i] as Transform3D).origin); await c.ticked
## 呼び戻す
func recall(i: int, sec: float) -> void:
    c.snd("swing", 0.45)
    var a: Transform3D = g.loose[i]; var n := int(sec / c.DT); fx.shards(b.W(a.origin - Vector3(0, 0.5, 0)), 6, 0.24, 6.0)
    for k in n:
        var f := smoothstep(0.0, 1.0, float(k + 1) / n); var z: Transform3D = g.grip(i); var q := a.interpolate_with(z, f); var v: Vector3 = z.origin + (z.origin - g.transform * Vector3(0, 4.0, -1.1)).normalized() * 2.2; q.origin = a.origin.lerp(v, smoothstep(0.0, 0.72, f)).lerp(z.origin, smoothstep(0.62, 1.0, f));      # 体の外側を回って戻る
        q.basis = Basis(a.basis.get_rotation_quaternion().slerp(z.basis.get_rotation_quaternion(), smoothstep(0.0, 0.50, f))) * Basis(Vector3.BACK, TAU * (1.0 - smoothstep(0.0, 0.48, f))); g.loose[i] = q; await c.ticked
    g.loose.erase(i); g.flash("sh%d" % i, 1.0); c.snd("mob_shield", 0.64)
## 背中の輪と背骨の継ぎ目を斬る。背骨の真下を避けて、横から入る(sd=-1で左、1で右)
func back_hit(hp0: float, hp1: float, seq: Array, sd := 1.0) -> void:
    c.aim_lock(g.hub_at, "背骨の継ぎ目", hp0, true); var n := seq.size(); var h := func(i, _k): c.lock_hp = lerpf(hp0, hp1, float(i + 1) / n); g.flash("hub", 1.0); g.flash("vert", 0.8); g.flash("body", 0.5); fx.add_puff(g.hub_at(), Vector3.UP, 0.5, 0.16, Color("fff0b8"), true); g.kick(Vector3(150, 40 * (1 - 2 * (i % 2)), 0))
    await c.attack(func(): var q: Vector3 = g.hub_in(); return Vector3(q.x + sd * 1.75, 7.2, q.z + 1.0), seq, h, 0.02)
## 歩く。足が着くたびに床が鳴る
func fight_on() -> void: g.springy = true; g.stance = [Vector3(0, 0, 0.25), Vector3(0, 0, -0.24)]; g.tw("life", 1.0, 0.8); g.pose("ready", 7.0); g.tw("crouch", M.CR[0], 0.9); g.tw("turn", -12.0, 0.9)
func stride(to: Vector3, sec: float) -> void:
    var a: Vector3 = g.position; var n := int(sec / c.DT)
    for i in n:
        var q := a.lerp(to, float(i + 1) / n); g.vel = (q - g.position) / c.DT; g.position = q
        for f in g.feet:
            if f.get("land", false): f.land = false; stomp(0.4); fx.dust(b.W(f.p - Vector3(0, 0.45, 0)), 1.2, 6)
        await c.ticked
    g.vel = Vector3.ZERO
## 背骨と太い線に吊られ、仁王立ちのまま浮いて、仁王立ちのまま降り立つ。手足は動かさず、線の張りと揺れだけで重さを見せる
## 高いくぼみから、まず前へ離れ、それからゆっくり降りる。カット: 斜め横で浮く → セラの背中越しに見上げる → 正面へ降りて迫る → 足元で着地 → 全身の煽り
func descend(to: Vector3) -> void:
    var a: Vector3 = g.position; g.pose("nioh", 3.0); g.tw("taut", 0.7, 0.9, "in"); g.tw("arch", 0.5, 1.8); g.tw("slack", 0.0, 0.8); c.snd("winch", 1.0)
    c.film(func(t): return [b.W(Vector3(-6.3, 12.1 + 0.10 * t, 8.4 - 0.18 * t)), b.W(Vector3(0.0, 14.3 - 0.05 * t, 13.9 - 0.36 * t)), 62.0], 99.0); await c.wait(1.0); g.tw("taut", 0.10, 1.2)
    c.snd("clank", 0.7); fx.dust(b.W(a), 1.0, 6); var T_ := 9.8; var n := int(T_ / c.DT); var G0: Dictionary = g.goal.duplicate()
    for i in n:
        var t := float(i + 1) / n; var fall := 1.0 - 0.235 / T_
        var p := Vector3(lerpf(a.x, to.x, t), lerpf(a.y + 0.30 * smoothstep(0.0, 0.13, t), to.y + 0.27, smoothstep(0.24, 0.93, t)) if t < fall else to.y + 0.27 * (1.0 - pow((t - fall) / (1.0 - fall), 2.0)), lerpf(a.z, to.z, smoothstep(0.03, 0.66, t)))      # 床の27cm上で一度止まり、線がゆるんで重さで落ちる
        var h := minf(maxf(p.y - a.y, clampf((13.3 - p.z) * 1.2, 0.0, 1.0)), p.y - to.y); var s_ := t * T_; var w := smoothstep(0.05, 0.6, h)      # h: 足の下の空き(始めは張り出し、離れたら床) w: 離れているほど、揺らぎが出る
        var hum := sin(s_ * 71.0) * 0.6 + sin(s_ * 97.0 + 1.3) * 0.4; p += Vector3(0.045 * sin(s_ * 1.7), 0.030 * sin(s_ * 2.3 + 0.8) + 0.007 * hum, 0.0) * w      # ゆっくりした揺れと、線を伝わる細かい震え
        g.vel = (p - g.position) / c.DT; g.position = p; g.plant(); g.sway(g.vel, c.DT); for k in 2: g.feet[k].p += g.hang(k, w)
        g.tilt_body(1.8 * sin(PI * smoothstep(0.05, 0.95, t)) * signf(0.5 - t) * absf(cos(PI * t)) + 0.10 * hum * w); g.rotation.z = deg_to_rad(0.8 * sin(s_ * 1.7 - 0.7) + 0.08 * hum) * w
        for k in G0: var e: float = {"torso": 1.0, "head": 1.4}.get(k, 1.8 if String(k).begins_with("arm") else (2.2 if String(k).begins_with("fore") else 0.0)); if e > 0.0: g.goal[k] = (G0[k] as Vector3) + Vector3(sin(s_ * 2.3 - e), 0.4 * sin(s_ * 1.7 - e), 0.6 * sin(s_ * 2.0 - 1.5 * e)) * e * w
        for k in 2: g.limp[k] = Vector3(minf(deg_to_rad(24.0 + 3.0 * sin(s_ * 2.5 - 1.0 - 0.9 * k)), asin(clampf((h - 0.03) / 0.95, 0.0, 0.9))), 0.0, deg_to_rad(2.5 * sin(s_ * 1.9 + k)) * w)      # つま先が重さで垂れる。床が近づけば自然に平らへ戻る
        await c.ticked
        if i == int(n * 0.27): c.snd("creak", 0.6); c.film(func(t): return [b.W(Vector3(0.85 - 0.06 * t, 6.0, -7.6 + 0.12 * t)), b.W(Vector3(0.0, 11.4 - 0.55 * t, 11.0)), 62.0], 99.0)      # セラの背中越し: 核の向こうを、巨体が降りてくる
        if i == int(n * 0.51): c.snd("winch", 0.8); c.film(func(t): return [b.W(Vector3(-1.5 + 0.12 * t, 6.5 + 0.06 * t, 1.2 - 0.10 * t)), b.W(Vector3(0.0, g.position.y + 2.95, g.position.z - 0.4)), 54.0], 99.0)      # 正面: 胸と顔が、見上げる高さから降りて迫ってくる
        if i == int(n * 0.775): c.snd("creak", 0.7); c.film(func(t): return [b.W(Vector3(-2.5 + 0.05 * t, 5.50, 5.5)), b.W(Vector3(0.0, 5.95 - 0.14 * smoothstep(0.4, 2.0, t), 8.5)), 46.0], 99.0)      # 足元: つま先から降りてくる
    g.trail = [Vector3.ZERO, Vector3.ZERO]; g.trail_v = [Vector3.ZERO, Vector3.ZERO]
    g.vel = Vector3.ZERO; g.position = to; g.tilt_body(0.0); g.rotation.z = 0.0; g.limp = [Vector3.ZERO, Vector3.ZERO]; for k in G0: g.goal[k] = G0[k]
    guard_landed.emit()
    g.plant(); g.tw("crouch", 0.18, 0.05, "out"); stomp(0.42); c.snd("land", 0.97); c.snd("clank", 0.48); for i in 2: fx.dust(b.W(g.feet[i].p - Vector3(0, 0.42, 0)), 0.8, 5)
    fx.shards(b.W(to), 10, 0.14, 5.0); g.tw("arch", 0.0, 1.4, "io"); g.tw("taut", 0.0, 0.5); g.tw("slack", 0.5, 0.9)
    await c.wait(0.12); g.tw("crouch", 0.0, 0.7); await c.wait(1.0); g.tw("slack", 0.3, 0.8)
    # 全身の煽り: 足元の高さから見上げたまま、ゆっくり引く
    c.film(func(t): var q := 1.0 - pow(1.0 - clampf(t / 5.6, 0.0, 1.0), 1.7); return [b.W(Vector3(-1.35 + 0.35 * q, 5.30, 4.1 - 3.1 * q)), b.W(Vector3(0.0, 8.80 - 0.95 * q, 8.8)), 62.0], 99.0)
    await c.wait(5.0)
## 背骨に引かれて、宙を戻る
func yank(to: Vector3, sec: float, h: float) -> void:
    var a: Vector3 = g.position; var n := int(sec / c.DT); g.tw("glide", 1.0, 0.08); g.tw("taut", 1.0, 0.05); c.snd("winch", 1.0)
    for i in n: var f := smoothstep(0.0, 1.0, float(i + 1) / n); var q := a.lerp(to, f) + Vector3(0, 4.0 * h * f * (1.0 - f), 0); g.vel = (q - g.position) / c.DT; g.position = q; await c.ticked
    g.vel = Vector3.ZERO; g.tw("glide", 0.0, 0.14); g.tw("taut", 0.0, 0.3); g.plant(); stomp(0.9); c.snd("slam", 0.7); fx.dust(b.W(to), 2.4, 12)

func S10() -> void:
    await wake(); await duel(); await fell()
    c.scene("13", "核を壊す", "倒れた本体と盾を足場に、宙づりの核へ登る"); c.aim_lock(func(): return b.wat("kcore"), "核", 1.0, true); shell_off(); await c.wait(0.2)
    await c.run([Vector3(1.1, 5.0, 4.9)], false); await c.hop(Vector3(-0.05, 5.85, 1.6), 0.7, 0.42); c.film(func(t): return [b.W(Vector3(2.2 - t * 0.2, 11.0 + t * 0.1, -6.8)), b.W(Vector3(0.0, 10.2, 1.0)), 62.0], 99.0); await c.run([Vector3(-0.05, 7.15, 0.35)], false); await c.hop(Vector3(0.0, 8.84, -0.85), 0.62, 0.42); await c.wait(0.12)
    var hp := func(_i, k): b.flash("kcore"); b.s.lamp = 52.0; b.tw("lamp", 40.0, 0.25); c.lock_hp = maxf(0.0, c.lock_hp - [0.12, 0.12, 0.26][k])
    await c.attack(Vector3(0.1, 10.2, -1.0), [0, 1, 2], hp, 0.0); await c.attack(Vector3(-0.2, 10.4, -0.95), [0, 1, 2], hp, 0.0)
    await collapse()
## 壁の一部だった本体が目を覚まし、降りてくる
func wake() -> void:
    if sky.a > 1.5: sky = c.air.background_color
    c.air.background_color = Color("081218")      # 壁の隙間から、外の空の色を見せない
    indoors(true); c.room = AABB(Vector3(-7.9, 5.3, -9.2), Vector3(15.8, 13.0, 22.4)); seat_guard(false)
    c.scene("12", "壁が、目を覚ます", "")
    # 奥の壁に組み込まれた人型。核の光が床を走って、壁へ流れ込む
    c.aim_lock(g.chest_at, "", 1.0, false); c.film(func(t): return [b.W(Vector3(1.9 - t * 0.10, 6.1 + t * 0.03, -6.6 + t * 0.45)), b.W(Vector3(0.0, 11.2 + 0.25 * t, 14.0)), 58.0], 99.0)
    if demo(): c.run([Vector3(-0.35, 5.0, -7.0), Vector3(-0.2, 5.0, -2.4)], true)
    await c.wait(1.0)
    c.clean = true; await head_dies()
    # 胸のライト。電球が温まるように、にじんでから強く
    c.film(func(t): return [b.W(Vector3(1.5 - t * 0.10, 14.0 + t * 0.10, 9.3 + t * 0.12)), b.W(Vector3(0.0, 15.25 + 0.12 * smoothstep(1.0, 2.6, t), 13.4)), 44.0], 99.0); await c.wait(0.45)
    c.snd("charge", 0.7); g.tw("chest", 0.30, 0.16, "out"); await c.wait(0.22); g.tw("chest", 0.12, 0.10); await c.wait(0.16); g.tw("chest", 1.0, 1.1, "in"); b.flash("kcore"); await c.wait(1.5)
    # 遅れて、バイザーがゆっくりともり、うつむいていた顔が上がる
    g.tw("visor", 1.0, 2.0, "io"); await c.wait(1.2); g.pose("calm", 1.5); c.snd("creak", 0.8); await c.wait(1.8)
    # 盾の明かりが順にともり、輪が回り出す
    g.tw("power", 1.0, 0.7, "in"); g.tw("hub", 0.5, 0.6)
    for i in 6: later(0.06 * i, func(): g.flash("sh%d" % i, 0.7); c.snd("clank", 0.3))
    # 留め具が順に外れ、背骨を壁から引き出しながら歩み出る
    c.film(func(t): return [b.W(Vector3(-3.6 + 0.10 * t, 6.1, 4.6)), b.W(Vector3(0.0, 13.6, 13.6)), 58.0], 99.0); g.tw("clamp", 0.0, 0.85)
    for i in 6: later(0.11 * i, func(): c.snd("clank", 0.6); fx.steam(b.W((g.clamps[i] as Node3D).transform.origin + Vector3(0, 0, -0.5)), Vector3(0, 0.3, -1.0), 0.5))
    await c.wait(1.9); await descend(Vector3(0, 5, 8.6))
    g.tw("hub", 0.0, 0.5); c.clean = false
func duel() -> void:
    # 1回目: 斬りかかっても、盾1枚で止められる。構えもしない
    c.scene("12", "重機の本体", "前の盾は斬れない。背骨が伸び切るまで引きつける"); c.aim_lock(g.chest_at, "ガーディアン", 1.0, true); c.camto({"r": 7.6, "h": 3.2, "x": 0.0, "yaw": 0.0, "w": 0.34, "up": 1.9, "ahead": 4.0, "fov": 66.0}, 0.01); c.game_cam(1.8)
    fight_on(); stride(Vector3(0, 5, 6.8), 1.0); await c.run([Vector3(0.4, 5.0, 0.0)], false); g.one_i = 1; g.springy = true; g.pose("guard", 11.0); g.tw("crouch", 0.30, 0.34); g.tw("turn", -20.0, 0.34); g.tw("one", 1.0, 0.34, "io"); c.snd("drag", 0.7)
    await c.attack(func(): return Vector3(g.position.x + 0.2, 5.4, g.position.z - 3.74), [0], func(_i, _k): g.flash("sh1", 1.0); c.snd("guard", 1.0); fx.shards(c.W() + Vector3(0, 1.5, 1.1), 10, 0.12, 9.0), 0.0)
    # 懐に残っていると、殴りから、盾をつかんだビンタ。構えたまま弾き飛ばされる
    g.tw("one", 0.0, 0.30); g.pose("ready", 8.0); g.tw("crouch", M.CR[0], 0.3); g.tw("turn", -12.0, 0.3); c.hint = "重い一撃は、構えて受けても弾き飛ばされる"; await c.wait(0.28); var k1 := [0.0]; await settle(); slapped(k1); await technique(M.SLAP_, {}, k1); await c.wait(0.10); c.hint = "背骨が伸び切るまで引きつける"
    # 盾の花の突進。背骨が伸び切るまで引きつけて横へ抜け、背中を斬る
    var cut := [false]; await settle(); bloom_dodge(cut); await bloom(func(): return cut[0]); c.game_cam(2.4)
    # 鎌首をもたげ、盾を構えて狙いを定め、滑り込みながら薙いでくる
    g.tw("slack", 0.3, 0.4); c.hint = "滑り込みは、狙いが決まってから横へ"; c.aim_lock(g.chest_at, "ガーディアン", 0.68, true); gface(Vector3(0, 5, 0), 0.25)
    var dodge := func(): await c.step(Vector3(2.4, 5.0, -0.4)); await c.wait(0.53); await c.step(Vector3(-1.8, 5.0, 0.6)); await c.wait(SNAKE_DODGE); await c.step(me() + Vector3(4.9, 0, 0.5))
    await settle(); dodge.call(); await snake(); await c.wait(0.15)
    # 2回目: 左右の手で、盾を4枚続けて投げる。刺さった盾の間を縫って、がら空きの胸へ
    c.hint = "盾を投げた間は、正面ががら空き"; await c.step(Vector3(1.6, 5.0, -1.2)); await settle(); var k3 := [0.0]; throw_dodge(k3); var D3: Dictionary = M.THROW_.duplicate(); D3["at"] = [Vector3(1.6, 5, -1.2), Vector3(-1.6, 5, -1.4), Vector3(-3.8, 5, 1.7), Vector3(-1.2, 5, 0.6)]; await technique(D3, {}, k3)
    # 拳をかわして胸を斬る
    var k4 := [0.0, false]; punch_dodge(k4); await technique(M.PUNCH_, {}, k4)
    # 3回目: 盾を呼び戻し、背骨が体を吊り上げる。輪を回して上から突っ込んでくる
    c.hint = "連撃は、振り抜いた側へ回り込む"; var back := [false]; (func(): await pull_back(); back[0] = true).call(); for i in 4: later(1.10 + 0.09 * i, func(): recall([1, 5, 0, 2][i], 0.50))
    await c.wait(0.70); await c.run([Vector3(0.0, 5.0, 2.6)], true); await c.until(func(): return back[0], 4.0)
    while not g.loose.is_empty(): await c.ticked
    # 両手に盾を取り、踏み込みながらの5連撃
    var k2 := [0.0]; await settle(); weave(k2); await technique(M.COMBO_, {}, k2); c.hint = "回る盾は、床へ食い込むまで引きつける"
    var cut2 := [false]; dive_dodge(cut2); await dive(func(): return cut2[0]); c.lock_on = false; c.hint = ""
## 継ぎ目を断たれた本体が、核の下で崩れ落ちる
func fell() -> void:
    # 継ぎ目が断たれ、背骨がはね飛ぶ。力の元を失った本体が、核の下で崩れ落ちる
    g.cut_spine(Vector3(1.6, 7.0, 13.0)); fx.spark(g.hub_at(), Vector3(0, 3, 0), 60, 13.0); fx.leak(func(): return g.hub_at(), func(): return Vector3(0.3, 0.6, 1.0), 1.8, 0.8); g.s.taut = 0.0; g.tw("power", 0.0, 1.6)
    var kp := Vector3(0, 5, -0.2)
    c.film(func(t): return [b.W(Vector3(5.6 - t * 0.5, 7.0 + t * 0.3, 6.6)), b.W(Vector3(0.0, 8.2, 0.4)), 68.0], 99.0); if demo(): c.step(Vector3(2.4, 5.0, 6.0))
    boom(g.hub_at(), 1.35, 1.1, "wreck"); fx.shards(g.hub_at(), 26, 0.4, 10.0); g.tw("burn", 0.22, 0.5); g.pose("dead", 4.2); g.tw("kneel", 0.22, 0.30, "out"); later(0.42, func(): g.tw("kneel", 1.0, 0.48, "in"); g.tw("crouch", 0.0, 0.48)); g.tw("hub", 0.0, 0.2)
    for i in 6: fall(i, [0.10, 0.42, 0.0, 0.26, 0.05, 0.32][i])
    await c.wait(0.9); stomp(0.9); fx.dust(b.W(kp), 3.0, 18); await c.wait(0.55)
func shell_off() -> void: pass
## 核が砕け、機体が内側から崩れる
func collapse() -> void:
    c.lock_hp = 0.0; c.lock_on = false; c.snd("break", 1.0); boom(b.wat("kcore"), 3.0, 1.4, "wreck_core"); b.tw("lamp", 90.0, 0.3, "out"); await c.wait(0.16); b.parts.kcore.visible = false; fx.shards(b.wat("kcore"), 40, 0.6, 12.0); b.tw("lamp", 0.01, 0.7, "out")
    for i in 4: boom(b.W(Vector3([6, -7, 3, -2][i], 9.0 + i, [8, 4, 12, -4][i])), 2.0, 0.8); await c.wait(0.14)
    await c.wait(0.2); c.warden = null; g.get_parent().queue_free(); c.room = AABB()
    # 外から: 連鎖して崩れる
    indoors(false); b.near(0); c.show_ui = false; c.title = ""; c.title_no = ""; c.hint = ""
    c.film(func(t): var q: float = smoothstep(0.2, 4.4, t); var a: float = lerpf(1.2, 0.52, q); var r: float = lerpf(58.0, 97.0, q); return [b.W(Vector3(sin(a) * r + 4.0, lerpf(52.0, 88.0, q), cos(a) * r - 10.0 * (1.0 - q))), b.W(Vector3(lerpf(1.0, 4.0, q), lerpf(24.0, 10.0, q), lerpf(-8.0, 8.0, q))), 60.0], 99.0)
    var pts := [Vector3(0, 30, -26), Vector3(12, 17, 14), Vector3(-10, 14, 24), Vector3(4, 29, 24), Vector3(10, 24, -6), Vector3(-8, 24, -18), Vector3(16, 13, -24), Vector3(0, 28, 6), Vector3(0, 14, 40)]
    for i in pts.size():
        boom(b.W(pts[i]), 4.0 + (i % 3) * 0.8, 0.7, "wreck", 0.66); await c.wait(0.33)
    b.shared.set_shader_parameter("burn", 0.28); b.tw("tilt", 1.7, 1.2, "bounce")
    if demo(): route()
    c.big = ""; await c.wait(3.6)
    for i in 40: c.fade = (i + 1) / 40.0; await c.ticked
## 盾が1枚ずつ外れて落ちる。上の2枚は頭を越えて跳ね上がり、背中と肩に載って、核への足場になる
const FALLEN := [[Vector3(-0.16, 6.12, 1.24), Vector3(-43, 0, 90)], [Vector3(0.0, 8.66, -0.58), Vector3(-82, 0, 2)], [Vector3(-4.2, 5.20, -5.3), Vector3(88, 40, 0)], [Vector3(-1.9, 5.20, -3.3), Vector3(88, -12, 0)], [Vector3(2.0, 5.20, -5.7), Vector3(88, 24, 0)], [Vector3(4.4, 5.20, -3.0), Vector3(88, -35, 0)]]
func fall(i: int, delay: float) -> void:
    await c.wait(delay); var a: Transform3D = g.slot(i); var z := Transform3D(Basis.from_euler(FALLEN[i][1] * PI / 180.0), FALLEN[i][0]); var sec: float = 1.05 + 0.1 * i if i < 2 else 0.50 + 0.04 * i; var n := int(sec / c.DT)
    for k in n: var f := float(k + 1) / n; var q := a.interpolate_with(z, smoothstep(0.0, 1.0, f)); q.origin.y = lerpf(a.origin.y, z.origin.y, f * f) + (4.2 if i < 2 else 1.1) * sin(f * PI) * (1.0 - 0.6 * f); g.let_go(i, q); await c.ticked
    stomp(0.4); fx.dust(b.W(z.origin - Vector3(0, 0.4, 0)), 1.2, 6)
## 登った道筋を線で見せる
func route() -> void:
    var pts := PackedVector3Array([Vector3(24, 0.8, 61), Vector3(20.6, 2.6, 54.5), Vector3(16.6, 5.4, 49.5), Vector3(18.4, 9.0, 43.0), Vector3(18.2, 10.3, 36), Vector3(18.0, 10.3, 14.5), Vector3(20.0, 11.6, 13.6), Vector3(16.2, 18.8, 1.6), Vector3(13.6, 15.8, -3.4), Vector3(14.4, 15.8, -21), Vector3(19.4, 16.0, -27), Vector3(19.4, 23.2, -27), Vector3(14.6, 23.3, -26), Vector3(14, 23.3, 9), Vector3(10.6, 23.6, 10), Vector3(10.6, 34.2, -10.8), Vector3(3, 30.9, -26), Vector3(-1.6, 30.9, -32.6), Vector3(-0.6, 23, -27), Vector3(-1.4, 22.8, -31), Vector3(0, 14, -36.6), Vector3(0.4, 5.6, -34.4), Vector3(0, 5.8, -10), Vector3(0, 6.2, -1.0), Vector3(0, 14.6, 2.0)])
    var no := {0: "1", 4: "2", 5: "3", 6: "4", 8: "5", 12: "6", 14: "7", 16: "8", 18: "11", 23: "12"}
    for i in pts.size() - 1:
        var m: MeshInstance3D = laser(); (m.material_override as StandardMaterial3D).albedo_color = Color("5fe7ff"); (m.material_override as StandardMaterial3D).no_depth_test = true
        line_to(m, b.W(pts[i]), b.W(pts[i + 1]), 0.28)
        if no.has(i): c.tags.append([b.W(pts[i]) + Vector3(0, 1.6, 0), no[i]])
        await c.wait(0.08)
    c.tags.append([b.W(pts[pts.size() - 1]) + Vector3(0, 2.0, 0), "13"])
## 傾いた荷台を滑り落ちる廃品
var rocks := []
func slides() -> void:
    rocks.clear()
    for k in (22 if demo() else 9999):
        rocks = rocks.filter(func(q): return is_instance_valid(q)); if not mad: return
        var n := MeshInstance3D.new(); n.mesh = b.parts["scrap%d" % (k % 3)].mesh; n.material_override = b.shared; n.set_meta("sera_no_view_edges", true); b.parts.bed.add_child(n)
        n.scale = Vector3.ONE * 1.25; n.position = Vector3([-1.6, 3.8, -7.0, 1.2, 6.5, -4.4, 3.0, -9.0, 8.5][k % 9], 7.4, 27.0); rocks.append(n)
        roll(n, 7.5 + (k % 3)); await c.wait(0.42 if demo() else 1.0)
func roll(n: Node3D, sp: float) -> void:
    var half: float = ((n as MeshInstance3D).mesh.get_aabb().size * 0.5).length() * n.scale.x * 0.86; var vy := 0.0
    while not c.ended:      # 奥の壁の上からこぼれ落ち、床で一度はねて、滑ってくる。前の壁かセラに当たったら砕ける
        if not is_instance_valid(n) or n.is_queued_for_deletion(): return
        n.position.z -= sp * c.DT; n.rotation.x -= 3.0 * c.DT; vy -= 26.0 * c.DT; n.position.y += vy * c.DT
        if n.position.y < 2.7: n.position.y = 2.7; vy = -vy * 0.28 if vy < -4.0 else 0.0
        if n.position.z < half - 1.0: shatter(n); return
        if fmod(c.T, 0.14) < c.DT: fx.add_puff(b.transform * (b.at("bed", n.position + Vector3(0, -0.9, 0))), Vector3.UP * 0.6, 0.4, 0.5, Color("a98d74"))
        await c.ticked
    if is_instance_valid(n): n.queue_free()
func shatter(n: Node3D) -> void:
    if n.is_queued_for_deletion(): return
    var p: Vector3 = b.wat("bed", n.position); fx.shards(p, 9, 0.34, 6.5); fx.shards(p, 8, 0.16, 8.0); fx.dust(p + Vector3.DOWN * 0.9, 1.1, 7); fx.spark(p, Vector3.UP * 2.0, 6, 6.0); c.snd("clank", 0.5); rocks.erase(n); n.queue_free()

# ---- ガーディアンの技(盾を握って振る)
const M = preload("res://mega/gmove.gd")
const Sweep = preload("res://mega/sweep.gd")
var sweep: MeshInstance3D
func grab(i: int, sd: String, f: float, bow := 0.0) -> void: g.wide[0 if i == 2 else 1] = f; var h: Transform3D = g.hold_at(sd); var q := h if f >= 1.0 else ((g.slot(i) if g.s.rig > 0.0 else g.grip(i)) as Transform3D).interpolate_with(h, f); q.origin += bow * sin(PI * pow(minf(f, 1.0), 0.6)) * (g.transform.basis * (Vector3(-0.5 if sd == "R" else 0.5, -2.1, 0.9) if i > 1 else Vector3(-1.5 if sd == "R" else 1.5, 0.5, -0.9))); g.let_go(i, q); (g.shields[i] as Node3D).transform = g.transform.affine_inverse() * q * Transform3D(Basis.IDENTITY, -g.MID)
## 振った盾の動線を足す
func blade(on: bool, hold: Array) -> void:
    if sweep == null: sweep = Sweep.new(); g.get_parent().add_child(sweep)
    if on: for v in hold: var pt: MeshInstance3D = g.shields[v[0]]; var iv: Transform3D = sweep.global_transform.affine_inverse(); sweep.feed("sh%d" % v[0], pt, iv * pt.global_transform, iv * (g.parts["hand" + v[1]] as Node3D).global_position, iv * (g.parts["arm" + v[1]] as Node3D).global_position)
    sweep.step(c.DT)
## 技へ入る前に、前の動きの残り(前へかざした盾、浮き、前傾)を戻し切る
func settle() -> void:
    var far := 0.0
    for k in ["wall", "one", "spin", "glide", "lean", "gap", "tilt", "kneel"]:
        if absf(g.s[k]) > 0.01: far = 0.42; g.tw(k, 0.0, 0.40)
        else: g.s[k] = 0.0; g.tws.erase(k)
    if far > 0.0: await c.wait(far)
## 技の入り: 直前の体の形から、0.25秒かけて技の形へ移る
func ease_in(a0: Dictionary, t: float) -> void:
    if t >= 0.25: return
    var f := smoothstep(0.0, 0.25, t)
    for k in a0: var q := Quaternion.from_euler((a0[k] as Vector3) * PI / 180.0).slerp(Quaternion.from_euler((g.ang[k] as Vector3) * PI / 180.0), f); g.ang[k] = q.get_euler() * 180.0 / PI; g.goal[k] = g.ang[k]
    g.bend()
## 連撃とビンタ。D=技の設定(gmove.gd), clk[0]=今の時刻
func technique(D: Dictionary, st: Dictionary, clk: Array) -> void:
    var a0: Dictionary = g.ang.duplicate(); var cr0: float = g.s.crouch; var tu0: float = g.s.turn
    var K: Array = D.K; var T_: float = K[-1][0]; var k := 0; var hi := 0; var nh := 0; blade(false, []); sweep.clear(); sweep.loc.clear(); g.grips.clear(); g.wide = [0.0, 0.0]
    while k * c.DT < T_:
        if D.has("hold") and k * c.DT >= D.hold and clk.size() > 1 and not clk[1]: k -= 1      # 隙: 斬られるまで、この形のまま息をつく
        var t: float = k * c.DT; clk[0] = t; while nh < D.hits.size() - 1 and t >= D.hits[nh]: nh += 1
        var q: Dictionary = M.chase(D, t, c.DT, g, ahead(D.hits[nh] - t) if t < D.hits[nh] else me(), st); q["was"] = q.cr; q.cr = lerpf(cr0, M.up(q.cr), smoothstep(0.0, 0.25, t)); q["raw"] = true; q.tk *= D.get("tk", 1.0); q.turn = lerpf(tu0, q.turn, smoothstep(0.0, 0.25, t)); var m: String = M.put_swing(g, q); ease_in(a0, t); var hold := []
        for v in D.grab:
            var f := smoothstep(v[2], v[3], t) * (1.0 - smoothstep(v[4], v[5], t))
            if f > 0.0: grab(v[0], v[1], f, 0.35 if t > v[4] and v[0] == 5 else v[6])
            else: g.loose.erase(v[0]); g.wide[0 if v[0] == 2 else 1] = 0.0
            if f >= 1.0: hold.append([v[0], v[1]])
        for v in D.get("throw", []):
            if t >= v[2] and t < v[4]:
                var f := smoothstep(v[2], v[3], t); grab(v[0], v[1], f, 0.6)
                if f >= 1.0: hold.append([v[0], v[1]])
            elif t >= v[4] and t - c.DT < v[4]: fling(v[0], D.get("at")[D.throw.find(v)])
        blade(true, hold)
        if hi < D.hits.size() and t >= D.hits[hi]: stomp(D.shake[hi]); c.snd("swing", 1.0); var hz: float = M.hip_at(K, D.hits[hi]); fx.dust(b.W(g.transform * Vector3(0, 0, hz + 0.8)), 1.0, 5); hi += 1
        if c.opt.has("talk") and k % 2 == 0: print("K %.2f %s 向き%.0f 相手%.0f 間%.1f" % [t, m, rad_to_deg(g.rotation.y), rad_to_deg(atan2(me().x - st.H.x, me().z - st.H.z)), Vector2(me().x - st.H.x, me().z - st.H.z).length()])
        k += 1; await c.ticked
    sweep.clear(); M.done(g, K[-1][2]); for v in D.grab: g.loose.erase(v[0])
    g.plant()
## 連撃を回り込みながら避ける。溜めの間に横へ動いても、相手は向き直ってくる
const SNAKE_DODGE := 1.36
func weave(clk: Array) -> void:
    for q in [[0.62, Vector3(-2.8, 5.0, 3.9)], [1.62, Vector3(-3.4, 5.0, 1.7)], [2.62, Vector3(-1.0, 5.0, -0.2)], [3.66, Vector3(3.0, 5.0, -1.5)], [4.82, Vector3(4.2, 5.0, -3.6)]]:
        while clk[0] < q[0]: await c.ticked
        await c.step(q[1])
var t_fly := [0.0]
func bloom_dodge(cut: Array) -> void:
    await c.step(Vector3(0.2, 5.0, -3.6)); await c.wait(1.02); await c.step(Vector3(4.6, 5.0, -3.0)); await c.wait(0.30); await c.step(Vector3(4.0, 5.0, -0.9)); await back_hit(1.0, 0.68, [0, 1, 2], 1.0); cut[0] = true; boom(g.hub_at(), 1.0, 0.5); await c.wait(0.25)
    # 壁へ引き戻される間は、セラと本体の両方が入る向きへ、横から後ろへ回り込む
    c.film(func(t):
        var q := smoothstep(0.0, 1.0, t); var m := Vector3(6.0, 5.0, -1.8); var a: Vector3 = g.position.lerp(m, lerpf(0.62, 0.5, q)); a.y = lerpf(6.8, 7.4, q)
        return [b.W(Vector3(8.5, 8.6, -5.8).lerp(Vector3(6.1, 8.4, -8.9), q)), b.W(a), lerpf(74.0, 66.0, q)], 4.5)
    await c.step(Vector3(6.0, 5.0, -1.8))
func throw_dodge(clk: Array) -> void:
    while clk[0] < 0.84: await c.ticked
    await c.step(Vector3(-2.7, 5.0, -2.4)); await c.run([Vector3(-4.2, 5.0, -1.4)], false)
    while clk[0] < 1.86: await c.ticked
    await c.step(Vector3(-5.6, 5.0, 2.0)); await c.run([Vector3(-3.6, 5.0, 4.0)], true)
func punch_dodge(clk: Array) -> void:
    while clk[0] < 0.58: await c.ticked
    await c.step(Vector3(1.7, 5.0, 1.5)); while clk[0] < 1.50: await c.ticked
    var h2 := func(i, _k): c.lock_hp = lerpf(0.68, 0.34, (i + 1) / 3.0); g.flash("body", 0.9); g.kick(Vector3(-120, 50 * (1 - 2 * (i % 2)), 0))
    await c.attack(func(): var h := hipw(); var F := Vector3(sin(g.yaw), 0, cos(g.yaw)); return Vector3(h.x, 6.0, h.z) + F * 2.5 + Vector3(F.z, 0, -F.x) * 0.9, [0, 1, 2], h2, 0.02); clk[1] = true; boom(g.chest_at(), 0.9, 0.5); await c.wait(0.1); await c.step(Vector3(0.1, 5.0, 1.5))
func dive_dodge(cut: Array) -> void:
    await c.wait(0.9); await c.step(Vector3(0.5, 5.0, -3.8)); await c.wait(1.12); await c.step(Vector3(-4.6, 5.0, -2.8)); await c.wait(0.25); await c.step(Vector3(-4.2, 5.0, 2.2)); await c.wait(0.2); await back_hit(0.34, 0.0, [0, 1, 2], -1.0); cut[0] = true
## 殴りを受け止め、続くビンタで、構えたまま弾き飛ばされる
func slapped(clk: Array) -> void:
    while clk[0] < 0.46: await c.ticked
    c.guard(1.95, [0.32, 1.30]); while clk[0] < 0.79: await c.ticked
    await shove(0.55, 0.16, 0.0)
    while clk[0] < 1.76: await c.ticked
    c.snd("hit2", 1.0); fx.shards(c.W() + Vector3(0, 1.4, 0.6), 14, 0.14, 11.0); b.s.shake = maxf(b.s.shake, 0.9); await shove(5.0, 0.50, 0.55)
func shove(d: float, sec: float, lift: float) -> void:      # 押された向きへ下がる。最後は足で滑って止まる
    var a: Vector3 = c.P; var u := Vector3(a.x - g.position.x, 0, a.z - g.position.z); if g.manual: u = Vector3(sin(g.yaw), 0, cos(g.yaw))
    var z: Vector3 = a + u.normalized() * d; z.x = clampf(z.x, -6.2, 6.2); z.z = clampf(z.z, -6.6, 11.0); var n := int(sec / c.DT)
    for i in n:
        var f := float(i + 1) / n; var q := a.lerp(z, 1.0 - pow(1.0 - f, 2.2)); q.y = a.y + lift * maxf(0.0, sin(PI * minf(f / 0.62, 1.0))); c.P = q
        if i % 3 == 0 and f > 0.55: fx.dust(c.W(), 0.6, 2)
        await c.ticked
## 投げた盾。手を離れた形のまま伸び、回りながら縦の刃に起き上がって、床へ突き刺さる
func fling(i: int, at: Vector3) -> void:
    var a: Transform3D = g.loose[i]; g.flash("sh%d" % i, 0.8); c.snd("swing", 1.0); var u := at - a.origin; u.y = 0.0; u = u.normalized(); var up := Basis(u, Vector3.UP, u.cross(Vector3.UP)); var e := Vector3(at.x, 5.62, at.z); var q0 := a.basis.get_rotation_quaternion(); var t := 0.0
    while t < 0.30:
        t += c.DT; var f := clampf(t / 0.30, 0.0, 1.0); var o := a.origin.lerp(e, f) + Vector3(0, 0.7 * sin(PI * f), 0); g.loose[i] = Transform3D((Basis(q0.slerp((up * Basis(Vector3.BACK, 0.42)).get_rotation_quaternion(), smoothstep(0.0, 0.75, f))) * Basis(Vector3.BACK, TAU * (1.0 - f) * smoothstep(0.0, 0.3, f))), o); await c.ticked
    b.s.shake = maxf(b.s.shake, 0.15); c.snd("slam", 0.8); c.snd("clank", 0.8); fx.slam(b.W(Vector3(at.x, 5.0, at.z)), 1.45); fx.shards(b.W(at) + Vector3.UP * 0.3, 4, 0.26, 8.0); stuck_at[i] = g.loose[i]; t = 0.0
    while t < 0.3 and g.loose.has(i) and stuck_at.has(i): t += c.DT; g.loose[i] = Transform3D((stuck_at[i] as Transform3D).basis * Basis(Vector3.BACK, 0.07 * sin(t * 60.0) * (1.0 - t / 0.3)), (stuck_at[i] as Transform3D).origin); await c.ticked
func hipw() -> Vector3: g.bend(); return (g.get_parent() as Node3D).global_transform.affine_inverse() * (g.parts.hip as Node3D).global_position
## 鍵をつないだ動きを再生する。build(P)=鍵の列。lock 秒までは、相手の場所に合わせて鍵を作り直す。ev=[[秒, すること]…]、gate=[[秒, 待つ条件]…]
## hit: 当たる時刻。固定した後も、そこまでは相手を追って狙いを寄せる。走る向きを変えても付いてくるが、払いの速さには付いてこない
const HOME := 1.8
func fly(build: Callable, lock: float, ev: Array, gate: Array, keep := false, hit := 0.0) -> void:
    var mark := ahead(0.4); var K: Array = build.call(mark); var t := 0.0; var n := 0; var yaw := g.rotation.y; var was: Vector3 = K[0].H; var a0: Dictionary = g.ang.duplicate(); var gi := 0; g.trail = [Vector3.ZERO, Vector3.ZERO]; g.trail_v = [Vector3.ZERO, Vector3.ZERO]; g.grips.clear(); var o := {}
    while t < K[-1].t:
        if t < lock: mark = mark.lerp(ahead(hit - t), 1.0 - exp(-12.0 * c.DT)); K = build.call(mark)
        elif t < hit - 0.06: mark = mark.move_toward(ahead(hit - t), HOME * c.DT); K = steer(K, build.call(mark), t)
        var hold: bool = gi < gate.size() and t >= gate[gi][0] and not gate[gi][1].call(); if gi < gate.size() and t >= gate[gi][0] and not hold: gi += 1
        var to := me(); var H_: Vector3 = o.get("H", was); if t < lock: yaw = lerp_angle(yaw, PI + clampf(angle_difference(PI, atan2(to.x - H_.x, to.z - H_.z)), -0.7, 0.7), 1.0 - exp(-6.0 * c.DT))
        elif t > K[-1].t - 0.9: yaw = lerp_angle(yaw, PI, 1.0 - exp(-7.0 * c.DT))
        for k in K: if k.get("gr", 0.0) >= 0.99 and k.t <= t and not k.has("ay"): k["ay"] = yaw      # 着いた足は、その向きのまま
        o = M.fly_put(g, K, t, yaw); ease_in(a0, t); g.sway((o.H - was) / c.DT, c.DT, 0.06 * (1.0 - clampf(o.gr, 0, 1)), 0.35); was = o.H
        for e in ev: if t >= e[0] and t - c.DT < e[0] and not hold: e[1].call()
        if c.opt.has("talk") and n % 3 == 0: print("F %.2f %s 腰%s" % [t, o.msg, o.H.snappedf(0.1)])
        n += 1; if not hold: t += c.DT
        await c.ticked
    if keep:      # 膝をつく動きへ、形を変えずに渡す
        var h0 := hipw(); g.manual = false; g.limp = [Vector3.ZERO, Vector3.ZERO]; g.rotation = Vector3(0, g.yaw, 0); g.s.crouch = clampf((8.12 - M.rise(o.H.y)) / 0.62, 0.0, 2.0); g.bend(); var d: Vector3 = h0 - hipw(); d.y = 0.0; g.position += d; g.position.y = 5.0; g.tw("rig", 0.0, 0.5); g.tw("turn", 0.0, 0.5)
    else: g.rotation = Vector3(0, PI, 0); g.yaw = PI; g.limp = [Vector3.ZERO, Vector3.ZERO]; g.position = Vector3(o.H.x, 5, o.H.z); M.done(g, 0.0); g.s.wall = 0.0; g.s.bloom = 0.0; g.s.spin = 0.0; g.front_on = false; g.plant()
func puff_run(z: float) -> void: fx.dust(b.W(Vector3(g.position.x, 5, z)), 1.4, 5)
## 盾の花の突進。沈んで盾を前へ集め、つぼみのまま引いて狙い、背骨に押し出されて低く飛ぶ。背骨が伸び切ると、体だけが前へ流れて花が反り返る
## 飛んでいる途中で道を引き直す。足の着いた印は、前の道から受け継ぐ
func steer(old: Array, K: Array, t: float) -> Array:
    for i in K.size(): if old[i].has("ay"): K[i]["ay"] = old[i]["ay"]
    return K
func bloom(done_: Callable) -> void:
    var S: Vector3 = hipw(); var hit := {"T": 0.0}
    var build := func(P: Vector3) -> Array:
        var E := Vector3(clampf(P.x * 0.92, -3.2, 3.2), 7.45, clampf(P.z - 0.6, -4.8, 5.4)); var D := (Vector3(S.x, 0, S.z) - Vector3(E.x, 0, E.z)).normalized(); var at := func(d: float, y: float) -> Vector3: return Vector3(E.x, y, E.z) + D * d
        var L := Vector2(S.x - E.x, S.z - E.z).length()
        return [{"t": 0.0, "H": S, "q": "idle", "gr": 1.0, "a": S}, {"t": 0.50, "H": at.call(L + 0.35, 7.55), "q": "b0", "gr": 1.0, "a": S, "p": 6.0, "wall": 0.55, "bloom": 10.0}, {"t": 0.86, "H": at.call(L + 0.85, 7.35), "q": "b0", "gr": 1.0, "a": S, "p": 4.0, "wall": 1.0, "bloom": -14.0, "spin": -14.0}, {"t": 1.12, "H": at.call(L + 1.0, 7.25), "q": "b0", "gr": 1.0, "a": S, "p": 2.0, "wall": 1.0, "bloom": -16.0, "spin": -20.0, "stop": true},
            {"t": 1.30, "H": at.call(L - 1.6, 7.45), "q": "b1", "gr": 0.0, "l": "trail", "toe": 34.0, "p": 26.0, "wall": 1.0, "bloom": -8.0, "spin": 40.0}, {"t": 1.60, "H": at.call(0.7, 7.40), "q": "b1", "l": "trail", "toe": 34.0, "p": 34.0, "wall": 1.0, "bloom": 20.0, "spin": 290.0},
            {"t": 1.70, "H": at.call(-0.15, 7.45), "q": "b2", "l": "hang", "toe": 20.0, "p": 22.0, "wall": 1.0, "bloom": -16.0, "spin": 350.0, "fast": true}, {"t": 1.92, "H": at.call(0.10, 7.62), "q": "b2", "l": "fwd", "p": -8.0, "wall": 1.0, "bloom": -16.0, "spin": 360.0, "gr": 0.2}, {"t": 2.20, "H": at.call(0.0, 7.18), "q": "b3", "gr": 1.0, "p": 10.0, "wall": 1.0, "bloom": 12.0, "spin": 360.0}, {"t": 2.50, "H": at.call(0.0, 7.45), "q": "b3", "gr": 1.0, "p": 8.0, "wall": 1.0, "bloom": 5.0, "spin": 360.0}, {"t": 2.64, "H": at.call(0.0, 7.42), "q": "b3", "gr": 1.0, "p": 8.0, "wall": 1.0, "bloom": 5.0, "spin": 360.0},
            {"t": 2.86, "H": at.call(-0.25, 7.55), "q": "b3", "gr": 1.0, "p": 16.0, "wall": 1.0, "bloom": 18.0, "spin": 360.0}, {"t": 3.10, "H": at.call(0.9, 7.75), "q": "u2", "gr": 0.0, "l": "fwd", "p": 26.0, "wall": 0.92, "bloom": 18.0, "spin": 360.0}, {"t": 3.62, "H": at.call(L * 0.72, 8.75), "q": "u2", "l": "fwd", "p": 16.0, "wall": 0.55, "bloom": 16.0, "spin": 360.0}, {"t": 3.98, "H": Vector3(0, 7.50, 8.6), "q": "b3", "gr": 1.0, "p": 6.0, "wall": 0.22, "spin": 360.0}, {"t": 4.45, "H": Vector3(0, 7.655, 8.6), "q": "idle", "gr": 1.0, "wall": 0.0, "spin": 360.0}, {"t": 4.60, "H": Vector3(0, 7.655, 8.6), "q": "idle", "gr": 1.0, "wall": 0.0, "spin": 360.0}]
    var ev := [[0.02, func(): g.tw("slack", 0.9, 0.5); c.snd("charge", 0.8)], [0.60, func(): c.snd("clank", 0.6)], [0.95, func(): c.snd("lock", 0.7); for i in 6: g.flash("sh%d" % i, 0.5)], [1.14, func(): c.snd("boost", 1.0); g.tw("slack", 0.0, 0.25); fx.dust(b.W(Vector3(S.x, 5, S.z)), 1.8, 9)], [1.36, func(): puff_run(g.position.z)], [1.48, func(): puff_run(g.position.z)],
        [1.66, func(): g.s.taut = 1.0; g.tw("taut", 0.0, 1.0, "out"); stomp(0.8); c.snd("clank", 1.0); c.snd("slam", 0.8); fx.dust(b.W(Vector3(hipw().x, 5, hipw().z)), 2.2, 10)], [2.14, func(): stomp(0.4); fx.dust(b.W(Vector3(hipw().x, 5, hipw().z)), 1.0, 5); g.tw("hub", 1.0, 0.25)], [2.70, func(): g.tw("hub", 0.0, 0.3); g.tw("taut", 1.0, 0.1); c.snd("winch", 1.0)], [3.92, func(): stomp(0.6); g.tw("taut", 0.0, 0.3); g.tw("slack", 0.3, 0.6); c.snd("slam", 0.7); fx.dust(b.W(Vector3(0, 5, 8.6)), 1.6, 8)]]
    await fly(build, 1.12, ev, [[2.56, done_]], false, 1.60)
## 背骨に引かれて、低く跳んで壁際へ戻る。体が先、手足は前へ残る
func pull_back() -> void:
    var S: Vector3 = hipw(); var far := clampf(absf(S.z - 8.6) * 0.05, 0.0, 0.5)
    var build := func(_P: Vector3) -> Array: return [{"t": 0.0, "H": S, "q": "idle", "gr": 1.0, "a": S}, {"t": 0.26, "H": S + Vector3(0, -0.40, -0.10), "q": "b3", "gr": 1.0, "a": S, "p": 8.0}, {"t": 0.62 + far * 0.6, "H": Vector3(S.x * 0.45, 8.75, lerpf(S.z, 8.6, 0.6)), "q": "u1", "l": "fwd", "p": 14.0, "toe": 8.0}, {"t": 0.95 + far, "H": Vector3(0, 7.55, 8.6), "q": "b3", "gr": 1.0, "p": 6.0}, {"t": 1.40 + far, "H": Vector3(0, 7.655, 8.6), "q": "idle", "gr": 1.0}, {"t": 1.55 + far, "H": Vector3(0, 7.655, 8.6), "q": "idle", "gr": 1.0}]
    await fly(build, 0.0, [[0.02, func(): c.snd("winch", 1.0); g.tw("taut", 0.9, 0.2)], [0.90 + far, func(): stomp(0.5); g.tw("taut", 0.0, 0.3); c.snd("slam", 0.6); fx.dust(b.W(Vector3(0, 5, 8.6)), 1.4, 7)]], [])
## 上からの花。背骨に吊り上げられ、盾を1枚ずつ前へ開いて回し、狙いを決めてから、弧を描いて落ちてくる
func dive(done_: Callable, near := false) -> void:
    var S: Vector3 = hipw(); g.s.rear = 0.0; var ex := clampf((Vector2(S.x, S.z - 9.4).length() - 2.5) * 0.07, 0.0, 0.7)
    var build := func(P_: Vector3) -> Array:
        var E := Vector3(0.05, 7.55, -0.38) if not near else Vector3(clampf(P_.x, -4.2, 4.2), 7.55, clampf(P_.z + 2.2, -3.6, 5.0)); var U := Vector3(0, 11.2, 9.4)
        return [{"t": 0.0, "H": S, "q": "idle", "gr": 1.0, "a": S}, {"t": 0.32, "H": S + Vector3(0, -0.45, 0.10), "q": "b3", "gr": 1.0, "a": S, "p": 8.0}, {"t": 0.72 + ex, "H": Vector3(lerpf(S.x, U.x, 0.7), 9.0, lerpf(S.z, U.z, 0.72)), "q": "u1", "l": "fwd", "p": 9.0, "toe": 10.0, "wall": 0.0}, {"t": 1.25 + ex, "H": U, "q": "u0", "l": "hang", "p": -8.0, "toe": 32.0, "wall": 0.35, "bloom": 10.0, "spin": 0.0, "fa": 0.0}, {"t": 1.75 + ex, "H": U + Vector3(0, 0.15, 0.15), "q": "b0", "l": "hang", "p": 8.0, "toe": 34.0, "wall": 1.0, "bloom": 6.0, "spin": 60.0, "fa": 22.0}, {"t": 2.25 + ex, "H": U + Vector3(0, 0.45, 0.75), "q": "b0", "l": "hang", "p": 2.0, "toe": 34.0, "wall": 1.0, "bloom": -14.0, "spin": 300.0, "fa": 28.0, "stop": true},
            {"t": 2.50 + ex, "H": U.lerp(E, 0.42) + Vector3(0, 0.55, 0), "q": "b1", "l": "trail", "toe": 36.0, "p": 34.0, "wall": 1.0, "bloom": 8.0, "spin": 560.0, "fa": 34.0}, {"t": 2.68 + ex, "H": E, "q": "b1", "l": "trail", "toe": 34.0, "p": 34.0, "wall": 1.0, "bloom": 20.0, "spin": 716.0, "fa": 30.0}, {"t": 2.78 + ex, "H": E + Vector3(0, -0.10, -0.35), "q": "b2", "l": "hang", "toe": 24.0, "p": 26.0, "wall": 1.0, "bloom": 2.0, "spin": 720.0, "fa": 20.0, "fast": true}, {"t": 3.00 + ex, "H": E + Vector3(0, 0.25, 0.05), "q": "b2", "l": "fwd", "p": -2.0, "gr": 0.3, "wall": 1.0, "bloom": -10.0, "spin": 720.0, "fa": 6.0}, {"t": 3.28 + ex, "H": E + Vector3(0, -0.40, 0), "q": "b3", "gr": 1.0, "p": 12.0, "wall": 1.0, "bloom": 10.0, "spin": 720.0}, {"t": 3.60 + ex, "H": E + Vector3(0, -0.12, 0), "q": "b3", "gr": 1.0, "p": 9.2, "wall": 1.0, "bloom": 4.0, "spin": 720.0}, {"t": 3.75 + ex, "H": E + Vector3(0, -0.14, 0), "q": "b3", "gr": 1.0, "p": 9.2, "wall": 1.0, "bloom": 4.0, "spin": 720.0}]
    var ev := [[0.02, func(): g.tw("slack", -0.6, 0.5); c.snd("winch", 1.0)], [0.36, func(): c.snd("boost", 0.8); fx.dust(b.W(Vector3(S.x, 5, S.z)), 1.4, 7)], [1.20 + ex, func(): c.snd("roar", 0.8)], [1.70 + ex, func(): c.snd("charge", 1.0)], [2.18 + ex, func(): c.snd("lock", 0.8); for i in 6: g.flash("sh%d" % i, 0.7)], [2.30 + ex, func(): g.tw("slack", 0.0, 0.3); c.snd("boost", 1.0)],
        [2.68 + ex, func(): var h := hipw(); g.s.taut = 1.0; g.tw("taut", 0.0, 1.2, "out"); stomp(1.0); c.snd("slam", 1.0); c.snd("break", 0.6); fx.slam(b.W(Vector3(h.x, 5, h.z - 2.4)), 2.4, false); fx.shards(b.W(Vector3(h.x, 5.4, h.z - 2.6)), 9, 0.36, 10.0)], [3.22 + ex, func(): stomp(0.4); fx.dust(b.W(Vector3(hipw().x, 5, hipw().z)), 1.0, 5); g.tw("hub", 1.0, 0.2)]]
    await fly(build, 2.25 + ex, ev, [[3.66 + ex, done_]], true, 2.68 + ex)
## 蛇の突進。背骨で鎌首をもたげ、盾を構えてじっと狙い、低く滑り込んで横薙ぎしながら脇を通り過ぎる
func snake() -> void:
    const RISE := 1.15; const AIM := 0.80; const PULL := 0.42; const PASS := 0.52; const OVER := 0.46; const REEL := 1.75
    var H0: Vector3 = g.position + Vector3(0, 3.12 - 0.62 * 0.75, 0); var yaw := g.rotation.y; var sg := 1.0; var S0 := H0; var A := H0; var E := H0; var C := H0; var T1 := RISE + AIM; var T0 := T1 + PULL; var Tend: float = T0 + PASS + OVER + REEL; var k := 0; var pyaw := yaw; var said := 0; var H := H0; var old := H0; var aim := {}; var was := H0; var a0: Dictionary = g.ang.duplicate(); var mark := me(); g.trail = [Vector3.ZERO, Vector3.ZERO]; g.trail_v = [Vector3.ZERO, Vector3.ZERO]
    aim["rear"] = [2.6, 1.2]; c.snd("winch", 1.0)
    while k * c.DT < Tend:
        var t: float = k * c.DT; var P: Vector3 = me(); var q: Dictionary; var pitch := 0.0; var roll := 0.0; var legs: Array; var toe := 30.0
        if t < T0:      # もたげる → 盾を構えて狙う → 引いて溜める
            var r := smoothstep(0.10, 1.0, t / RISE); var lo := smoothstep(RISE * 0.45, RISE, t); var back := smoothstep(T1, T0 - 0.06, t)
            H = H0.lerp(Vector3(0, 11.5, 9.2), r) + Vector3(0, 0.45 * back, 1.1 * back); pitch = lerpf(0.0, -9.0, sin(PI * clampf(t / RISE, 0, 1))) + 22.0 * lo - 12.0 * back
            var pw := PI + clampf(angle_difference(PI, atan2(P.x - H.x, P.z - H.z)), -1.1, 1.1); yaw = lerp_angle(yaw, pw, 1.0 - exp(-8.0 * c.DT)); if t < RISE * 0.4: sg = 1.0 if P.x - 2.0 > -4.9 else -1.0      # 右腕で薙げる側を抜ける。壁が近ければ左腕で
            q = M.mixb("n0", "ng", smoothstep(0.35, RISE + 0.05, t), sg) if t < T1 else M.mixb("ng", "n1", back, sg); legs = [Vector3(0.52, 0.55, -0.15 - 0.2 * lo), Vector3(-0.50, 0.74, -0.50 - 0.2 * lo)]; toe = 34.0 * smoothstep(0.1, 0.5, t)
            S0 = H; pyaw = yaw
            if t > RISE + 0.1 and said == 0: said = 1; g.flash("body", 0.5); c.snd("lock", 0.8)
            if t > T1 and said == 1: said = 2; g.flash("sh5" if sg > 0 else "sh2", 1.0); c.snd("creak", 0.7); aim["rear"] = [0.0, 0.55]; aim["taut"] = [0.8, 0.2]
        elif t < T0 + PASS + OVER:
            var u := (t - T0) / PASS
            if u < 0.86:
                var P2 := ahead((1.0 - u) * PASS); mark = P2 if u < 0.10 else mark.move_toward(P2, HOME * c.DT); A = Vector3(mark.x - sg * 2.2, 6.75, mark.z); var dr := Vector3(A.x - S0.x, 0, A.z - S0.z).normalized(); E = A + dr * 5.6 + Vector3(0, 0.9, 0); E.z = maxf(E.z, -6.6); E.x = clampf(E.x, -5.0, 5.0); C = Vector3(lerpf(S0.x, A.x, 0.40), 6.7, lerpf(S0.z, A.z, 0.42))      # ここまでは追う。以後は曲がらない
            if u < 1.0: var f := pow(u, 1.55); H = S0.lerp(C, f).lerp(C.lerp(A, f), f)
            else: var f := (t - T0 - PASS) / OVER; H = A.lerp(E, 1.0 - pow(1.0 - f, 2.1))
            if said == 2: said = 3; c.camto({"r": 9.8, "h": 3.4, "x": 0.0, "yaw": 0.0, "w": 0.60, "up": 1.2, "ahead": 3.0, "fov": 76.0, "k": 9.0}, 0.30); c.snd("boost", 1.0); aim["taut"] = [0.0, 0.3]
            if said == 3 and u > 0.93: said = 4; c.snd("swing", 1.0); fx.dust(b.W(Vector3(H.x, 5, H.z)), 1.0, 7)
            var go := Vector3(A.x - S0.x, 0, A.z - S0.z); yaw = lerp_angle(pyaw, atan2(go.x, go.z), smoothstep(0.0, 0.5, u)); pitch = lerpf(10.0, 62.0, smoothstep(0.0, 0.45, u)) - 26.0 * smoothstep(1.15, 1.85, u); roll = -sg * 12.0 * sin(PI * clampf(u, 0, 1)) + sg * 10.0 * smoothstep(0.9, 1.5, u)
            q = M.mixb("n1", "n2", pow(smoothstep(0.62, 1.0, u), 1.2), sg) if u < 1.0 else M.mixb("n2", "n3", 1.0 - pow(1.0 - clampf((u - 1.0) / 0.42, 0, 1), 1.8), sg)
            var tr := smoothstep(0.0, 0.8, u); legs = [Vector3(0.52, 0.55, -0.35).lerp(Vector3(0.45, 0.50, -0.70), tr), Vector3(-0.50, 0.74, -0.70).lerp(Vector3(-0.45, 0.85, -0.95), tr)]; toe = 36.0; old = H; pyaw = yaw
        else:      # 背骨に巻き取られ、後ろ向きに宙を戻って降り立つ
            var f := smoothstep(0.0, 1.0, (t - T0 - PASS - OVER) / REEL); var top := Vector3(signf(old.x + 0.01) * maxf(absf(old.x), 4.6), 9.6, 2.6); H = old.lerp(top, f).lerp(top.lerp(H0, f), f); var land := smoothstep(0.62, 0.97, f)
            var pw := PI + clampf(angle_difference(PI, atan2(P.x - H.x, P.z - H.z)), -0.7, 0.7) if H.z > P.z + 2.0 else PI; yaw = lerp_angle(yaw, lerp_angle(pw, PI, land), 1.0 - exp(-5.0 * c.DT)); pitch = lerpf(36.0, -8.0, smoothstep(0.0, 0.4, f)) + 8.0 * land; roll = lerpf(sg * 10.0, 0.0, smoothstep(0.0, 0.3, f))
            q = M.mixb("n3", "n0", smoothstep(0.05, 0.55, f), sg)
            legs = [Vector3(0.45, 0.50, -0.70).lerp(Vector3(0.74, 0.42, 0.40), smoothstep(0.1, 0.95, f)), Vector3(-0.45, 0.85, -0.95).lerp(Vector3(-0.74, 0.42, -0.35), smoothstep(0.1, 0.95, f))]; toe = 36.0 * (1.0 - smoothstep(0.7, 0.98, f))
            if said == 4: said = 5; c.camto({"r": 7.6, "h": 3.2, "x": 0.0, "yaw": 0.0, "w": 0.34, "up": 1.9, "ahead": 4.0, "fov": 66.0, "k": 4.0}, 1.2); c.snd("winch", 1.0); aim["rear"] = [1.2, 0.5]
            if said == 5 and f > 0.6: said = 6; aim["rear"] = [0.0, 0.6]
        var gone := maxf(1.0 - smoothstep(0.0, 0.40, t), smoothstep(Tend - 0.55, Tend, t)); q = M.mixq(q, M.B.idle, gone); q.tk *= smoothstep(0.30, 0.60, t) * (1.0 - smoothstep(Tend - 0.70, Tend - 0.45, t))
        for z in aim: g.s[z] = lerpf(g.s[z], aim[z][0], 1.0 - exp(-3.2 * c.DT / aim[z][1]))
        if k > 0: g.sway((H - was) / c.DT, c.DT, 0.10 * (1.0 - gone), 0.40)
        was = H
        var m: String = M.put_air(g, q, H, yaw, pitch, roll, legs, toe); ease_in(a0, t); var gr := smoothstep(0.35, 0.70, t) * (1.0 - smoothstep(Tend - 0.95, Tend - 0.62, t))
        if gr > 0.0: grab(5, "R", gr, 0.5); grab(2, "L", gr, 0.5)
        else: g.loose.clear()
        blade(gr >= 1.0, [[5, "R"], [2, "L"]])
        if c.opt.has("talk") and k % 4 == 0: print("N %.2f %s 腰%s 間%.1f" % [t, m, H.snappedf(0.1), Vector2(P.x - H.x, P.z - H.z).length()])
        k += 1; await c.ticked
    g.rotation = Vector3(0, PI, 0); g.yaw = PI; g.limp = [Vector3.ZERO, Vector3.ZERO]; g.position = Vector3(H0.x, 5.0, H0.z); M.done(g, 0.0); g.s.rear = 0.0; sweep.clear(); g.loose.clear(); g.plant(); stomp(0.4); c.snd("slam", 0.8); fx.dust(b.W(g.position), 1.0, 7)
