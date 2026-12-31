extends RefCounted
## 裏をかく役の動き。run.py の --trick 名前 で使う。decide が true を返したコマは、ふだんの考えを飛ばす。false なら腕前どおりに戦う。
## 指でできる事だけを使う: p.run(向き) p.still() p.step(向き) p.tap() p.guard(秒)。向きは世界の Vector3(p.way_of("out"/"in"/"left"/"right", out) も使える)。
## 見てよい物: p.me() p.boss() p.gap()(表面までの距離) view.threat()(来ている技) view.opening()(隙の残り秒) world.target.global_transform。技の表の中身を先読みしない。
var world: Node
var view: RefCounted
var name := ""
var clock := 0.0
var next_tap := 0.0

func setup(w: Node, v: RefCounted, n: String) -> void:
    world = w; view = v; name = n

func decide(p: RefCounted, dt: float) -> bool:
    var shielded: Array = preload("res://tools/battle_bots/shield_habits.gd").decide(p, world, view, name)
    if shielded[0]: return shielded[1]
    clock += dt
    var out: Vector3 = (p.me() - p.boss()).normalized()
    match name:
        "密着": # いつも体のそばに居て斬り続ける。危ない時だけ腕前どおりに避ける
            if not view.threat().is_empty(): return false
            if p.gap() > 0.6: p.run(-out)
            _tap(p, 0.2); return true
        "履帯狙い": # 近い方の、切れていない車輪の外側に居て斬る
            if not view.threat().is_empty(): return false
            var l: bool = world.target_parts.is_intact("track_l"); var r: bool = world.target_parts.is_intact("track_r")
            if not l and not r: return false
            var on := 1.0 if (_bear(p) >= 0.0 and l) or not r else -1.0
            if absf(_bear(p) - 90.0 * on) > 25.0 or p.gap() > 2.2: _go_polar(p, 90.0 * on, 1.0); return true
            _tap(p, 0.2); return true
        "車軸": # 横に居座り、弱い車軸を斬り続ける
            if not view.threat().is_empty(): return false
            var s := 1.0 if _bear(p) >= 0.0 else -1.0
            if absf(_bear(p) - 90.0 * s) > 30.0 or p.gap() > 2.2: _go_polar(p, 90.0 * s, 1.0); return true
            _tap(p, 0.2); return true
        "後ろ粘り": # 横から後ろなら、どこでも斬り続ける。前へ回られた時だけ、また後ろへ走る
            if not view.threat().is_empty(): return false
            var c := _bear(p)
            if absf(c) < 75.0: _moving = true
            elif absf(c) > 125.0: _moving = false
            if _moving and view.opening() < 0.3: _go_polar(p, (150.0 if c >= 0.0 else -150.0), 1.7); return true
            _tap(p, 0.2); return true
        "懐": # 正面のまん中、砲の真下に貼り付く
            if not view.threat().is_empty(): return false
            if absf(_bear(p)) > 14.0 or p.gap() > 1.4: _go_polar(p, 0.0, 0.7); return true
            _tap(p, 0.2); return true
        "遠誘い": # 9m離れて砲を撃たせ、撃った後の長い隙だけ飛び込んで斬り、また離れる
            if not view.threat().is_empty(): return false
            if view.opening() > (0.9 if p.gap() > 3.0 else 0.3): _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            if p.gap() < 9.0: p.run(out)
            elif p.gap() > 11.0: p.run(-out)
            else: p.run(Vector3.UP.cross(out) * p.circle)
            return true
        "逃げ": # ずっと遠くへ走る。斬らない
            if not view.threat().is_empty(): return false
            p.run(out); return true
        "盾番": # 貼り付いて斬り続け、構えを見て0.34秒たったら盾だけで受ける。よけない
            var g: Dictionary = view.threat()
            if g.get("key", "") != _key: _key = g.get("key", ""); _key_at = clock
            if not g.is_empty() and clock - _key_at > 0.34 and float(g.eta) < 0.6: p.guard(0.2); return true
            if world.guard_active: return true
            _tap(p, 0.2); return true
        "回り隙": # 3mの距離で同じ向きへ走って回り続け、大きな隙だけ斬る
            if not view.threat().is_empty(): return false
            if view.opening() > 0.4: _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            var w: Vector3 = Vector3.UP.cross(out)
            p.run(w - out * 0.5 if p.gap() > 3.4 else (w + out * 0.5 if p.gap() < 2.6 else w)); return true
        "待ち隙": # 少し離れて待ち、隙の時だけ斬る。それ以外は斬らない
            if not view.threat().is_empty(): return false
            if view.opening() > 0.3: _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            if p.gap() > 4.0: p.run(-out)
            else: p.still()
            return true
        "杭横取り": # 砲の間合い(前40度以内、中心から7m)で撃たせ、杭を打って動けない間に真横へ回って斬り続ける
            var h: Dictionary = view.threat(); _watch(h)
            var shell: bool = str(h.get("key", "")).contains("杭撃ち")
            if shell and clock - _key_at > 0.34: _nailed = clock + 2.6
            if clock < _nailed and (h.is_empty() or shell):
                var e := 1.0 if _bear(p) >= 0.0 else -1.0
                if absf(_bear(p) - 85.0 * e) > 35.0 or p.gap() > 2.0: _go_polar(p, 85.0 * e, 0.8)
                else: _tap(p, 0.2)
                return true
            if not h.is_empty(): return false
            if view.opening() > 0.3: _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            if absf(_bear(p)) > 40.0: _go_polar(p, 0.0, 4.6)
            elif p.gap() < 4.2: p.run(out)
            elif p.gap() > 6.0: p.run(-out)
            else: p.run(Vector3.UP.cross(out) * p.circle)
            return true
        "亀攻め": # 見極めない。構えが見えたら消えるまで盾を出しっぱなし、見えない間は貼り付いて斬る。避けない
            if not view.threat().is_empty(): p.guard(0.2); return true
            if world.guard_active: p._release_guard()
            if p.gap() > 2.0 and world.combat_state == 0: p.run(-out); return true
            _tap(p, 0.2); return true
        "履帯亀": # 亀攻めの、切れていない履帯の横に居る版
            if not view.threat().is_empty(): p.guard(0.2); return true
            if world.guard_active: p._release_guard()
            var tl: bool = world.target_parts.is_intact("track_l"); var tr2: bool = world.target_parts.is_intact("track_r")
            var on2 := 1.0 if (_bear(p) >= 0.0 and tl) or not tr2 else -1.0
            if (tl or tr2) and absf(_bear(p) - 90.0 * on2) > 25.0 and view.opening() < 0.5 or p.gap() > 2.2: _go_polar(p, 90.0 * on2, 1.0); return true
            _tap(p, 0.2); return true
        "亀攻め遅": # 亀攻めを、人の指の速さにした版。構えが見えて0.5秒(気づき0.34+指を止めて盾になる0.16)たってから盾、下ろすのも0.25秒遅れ
            var q: Dictionary = view.threat()
            if q.is_empty(): _calm += dt
            else:
                if _calm > 0.3: _key_at = clock
                _calm = 0.0
            if (not q.is_empty() and clock - _key_at > 0.5) or (world.guard_active and _calm < 0.25): p.guard(0.2); return true
            if world.guard_active: p._release_guard()
            if p.gap() > 2.0 and world.combat_state == 0: p.run(-out); return true
            _tap(p, 0.2); return true
        "円走り": # 避けない。盾も使わない。3mで同じ向きへ走り続けるだけで、隙だけ斬る
            if view.opening() > 0.35: _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            var w2: Vector3 = Vector3.UP.cross(out)
            p.run(w2 - out * 0.5 if p.gap() > 3.6 else (w2 + out * 0.5 if p.gap() < 2.4 else w2)); return true
        "尻追い": # 避けない。いつも真後ろへ回り込んで走り、着いたら斬る。前に居る時は斬らない
            var c2 := _bear(p)
            if absf(c2) > 115.0 and p.gap() < 2.6 or view.opening() > 0.5: _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            _go_polar(p, 165.0 if c2 >= 0.0 else -165.0, 1.0); return true
        "亀": # 隙の時だけ斬り、それ以外はずっと盾。避けない
            if view.opening() > 0.3:
                if world.guard_active: p._release_guard()
                _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            if view.threat().is_empty() and p.gap() > 3.0: p.run(-out); return true
            p.guard(0.25); return true
        "横中間": # 胴から4.3m、機体の横から後ろ。杭撃ちも杭踏みも選ばれず、ロケットだけになる所で待つ。隙だけ斬る
            if not view.threat().is_empty(): return false
            if view.opening() > 0.4: _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            var c3 := _bear(p)
            _go_polar(p, 110.0 if c3 >= 0.0 else -110.0, 4.3); return true
        "超遠": # 中心から24m以上へ逃げ、突撃が手前で止まった所の隙だけ斬る。避けない
            if view.opening() > 0.5 and p.gap() < 6.0 or p.gap() < 1.6 and view.opening() > 0.15: _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            if p.gap() < 23.0: p.run((out + Vector3.UP.cross(out) * 0.35).normalized())
            else: p.run(Vector3.UP.cross(out) * p.circle)
            return true
        "片履帯": # 先に片方の履帯を切る。その後は8m離れて突撃を誘い、膝を突く長い隙だけ斬る
            if not view.threat().is_empty(): return false
            var ll: bool = world.target_parts.is_intact("track_l"); var rr: bool = world.target_parts.is_intact("track_r")
            if view.opening() > 0.4: _tap(p, 0.2); return true
            if ll and rr:
                var o := 1.0 if _bear(p) >= 0.0 else -1.0
                if absf(_bear(p) - 90.0 * o) > 30.0 or p.gap() > 2.2: _go_polar(p, 90.0 * o, 1.0); return true
                _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            _go_polar(p, 80.0 if _bear(p) >= 0.0 else -80.0, 5.5); return true
        "転がり": # 読まない。1.55秒ごとに横へ払い続け、間は斬る(ENが尽きない間隔)
            if clock >= _roll_at and world.energy >= world._step_energy_cost():
                _roll_at = clock + 1.55; p.step((Vector3.UP.cross(out) * p.circle - out * (0.5 if p.gap() > 1.5 else 0.0)).normalized()); return true
            if p.gap() > 2.5 and world.combat_state == 0 and not world.step_active: p.run(-out); return true
            _tap(p, 0.2); return true
    return false

var _nailed := -1.0
var _roll_at := 5.0
var _calm := 9.0
func _watch(g: Dictionary) -> void:
    if str(g.get("key", "")) != _key: _key = str(g.get("key", "")); _key_at = clock

var _moving := false
var _key := ""
var _key_at := 0.0

## 機体の前から見た、自分のいる角度(度)。左が+
func _bear(p: RefCounted) -> float:
    var g: Transform3D = world.target.global_transform
    var off: Vector3 = g.basis.inverse() * (p.me() - p.boss())
    return rad_to_deg(atan2(off.x, off.z))

## 体を回り込んで、決めた角度と、胴からの距離へ走る
func _go_polar(p: RefCounted, degrees: float, far: float) -> void:
    var out: Vector3 = (p.me() - p.boss()).normalized()
    var left := wrapf(degrees - _bear(p), -180.0, 180.0)
    var way: Vector3 = Vector3.UP.cross(out) * clampf(left / 12.0, -1.0, 1.0) + out * clampf((far - p.gap()) * 1.2, -1.0, 1.0)
    if way.length() > 0.1: p.run(way)
    else: p.still()

func _tap(p: RefCounted, every: float) -> void:
    if clock >= next_tap: next_tap = clock + every; p.tap()
