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
        "密着": # いつも体の下に居て斬り続ける。危ない時だけ腕前どおりに避ける
            if not view.threat().is_empty(): return false
            if p.gap() > 0.6: p.run(-out)
            _tap(p, 0.2); return true
        "鋤狙い": # 近い方の、折れていない鋤のそばに居て斬る。危ない時と隙でない時は、ふだんどおり
            if not view.threat().is_empty(): return false
            var best := Vector3.INF
            for id: String in ["spade_l", "spade_r"]:
                if not world.target_parts.is_intact(id): continue
                var c: Vector3 = world.target_parts.get_part_center(id); c.y = 0
                if best == Vector3.INF or c.distance_to(p.me()) < best.distance_to(p.me()): best = c
            if best == Vector3.INF: return false
            var stand: Vector3 = best + (best - p.boss()).normalized() * 0.4 + Vector3.UP.cross((best - p.boss()).normalized()) * (1.3 if (best - p.boss()).cross(world.target.global_basis.z).y < 0.0 else -1.3)
            if p.me().distance_to(stand) > 0.8: p.run(stand - p.me()); return true
            _tap(p, 0.2); return true
        "前脚狙い": # 近い方の、壊れていない前脚のそばに居て斬る。危ない時は腕前どおりに避け、両方壊れたらふだんどおり
            if not view.threat().is_empty(): return false
            var leg := Vector3.INF
            for id: String in ["leg_l", "leg_r"]:
                if not world.target_parts.is_intact(id): continue
                var c: Vector3 = world.target_parts.get_part_center(id); c.y = 0
                if leg == Vector3.INF or c.distance_to(p.me()) < leg.distance_to(p.me()): leg = c
            if leg == Vector3.INF or world._moves.clip == "膝つき": return false      # 膝をついた隙は、近い所を力いっぱい斬る
            var by: Vector3 = leg + ((leg - p.boss()).normalized() + world.target.global_transform.basis.z * 0.8).normalized() * 1.4
            if p.me().distance_to(by) > 0.45 and not world.locked_target_part_id.begins_with("leg_"): p.run(by - p.me()); return true
            _tap(p, 0.2); return true
        "死角": # 正面から斜め40〜62度、胴から1.4〜2.0m。踏み潰ししか選べない帯に居続けて斬る
            if not view.threat().is_empty(): return false
            var b := _bear(p); var a := absf(b); var side := 1.0 if b >= 0.0 else -1.0
            if a < 44.0: _moving = true
            elif a > 56.0: _moving = false
            if a > 66.0 or p.gap() > 2.4 or p.gap() < 1.1 or _moving: _go_polar(p, side * 58.0, 1.7); return true
            _tap(p, 0.2); return true
        "肩裏": # 鋤の付け根の真後ろ(払いが届かない2.5m以内)に居続けて斬る
            if not view.threat().is_empty(): return false
            _stay_behind(p, 1.0 if _bear(p) >= 0.0 else -1.0); return true
        "折れ裏": # 鋤を1本折るまでは鋤を狙い、折れたら、その側の後ろに居続けて斬る
            if not view.threat().is_empty(): return false
            var gone := 0.0
            if not world.target_parts.is_intact("spade_l"): gone = 1.0
            elif not world.target_parts.is_intact("spade_r"): gone = -1.0
            if gone == 0.0:
                name = "鋤狙い"; var done := decide(p, 0.0); name = "折れ裏"; return done
            _stay_behind(p, gone); return true
        "懐": # 正面のまん中、2本の砲の間で胴に貼り付く。砲と機銃と反動後退は、よけずに斬り続ける
            var t: Dictionary = view.threat()
            if not t.is_empty():
                var skip := false
                for k: String in ["伏せ撃ち", "交互射撃", "反動後退", "機銃掃射"]: skip = skip or str(t.key).begins_with(k)
                if not skip: return false
            if absf(_bear(p)) > 10.0 or p.gap() > 1.0: _go_polar(p, 0.0, 0.5); return true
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
        "盾混ぜ": # 貼り付いて斬り続け、本体の技は盾、子機と曲射だけ腕前どおりに避ける
            var h: Dictionary = view.threat()
            if h.get("key", "") != _key: _key = h.get("key", ""); _key_at = clock
            if not h.is_empty():
                for k: String in ["突き立て", "追い撃ち", "櫛", "曲射"]:
                    if str(h.key).begins_with(k): return false
                if clock - _key_at > 0.34 and float(h.eta) < 0.6: p.guard(0.2); return true
            if world.guard_active: return true
            _tap(p, 0.2); return true
        "後ろ粘り": # 横から後ろ(75度より後ろ)なら、どこでも斬り続ける。前へ回られた時だけ、また後ろへ走る
            if not view.threat().is_empty(): return false
            var c := _bear(p)
            if absf(c) < 75.0: _moving = true
            elif absf(c) > 125.0: _moving = false
            if _moving and view.opening() < 0.3: _go_polar(p, (150.0 if c >= 0.0 else -150.0), 1.7); return true
            _tap(p, 0.2); return true
        "後ろ盾": # 後ろ粘りに、本体の技だけ盾で受ける動きを足した物。子機と曲射は腕前どおりに避ける
            var e: Dictionary = view.threat()
            if e.get("key", "") != _key: _key = e.get("key", ""); _key_at = clock
            if not e.is_empty():
                for k: String in ["突き立て", "追い撃ち", "櫛", "曲射"]:
                    if str(e.key).begins_with(k): return false
                if clock - _key_at > 0.34 and float(e.eta) < 0.6: p.guard(0.2); return true
            if world.guard_active: return true
            var r := _bear(p)
            if absf(r) < 75.0: _moving = true
            elif absf(r) > 125.0: _moving = false
            if _moving and view.opening() < 0.3 and e.is_empty(): _go_polar(p, (150.0 if r >= 0.0 else -150.0), 1.7); return true
            _tap(p, 0.2); return true
        "折れ粘り": # 鋤を1本折ったら、その側の後ろ(払いも落としも出ない所)で、どこでも斬り続ける。それまでは後ろ粘り
            if not view.threat().is_empty(): return false
            var l: bool = not world.target_parts.is_intact("spade_l"); var q: bool = not world.target_parts.is_intact("spade_r")
            var u := _bear(p); var on := 1.0 if u >= 0.0 else -1.0
            if l != q: on = 1.0 if l else -1.0
            var deep := u * on
            var low := 102.0 if l or q else 75.0
            if deep < low: _moving = true
            elif deep > 135.0: _moving = false
            if _moving and view.opening() < 0.3: _go_polar(p, 160.0 * on, 1.8); return true
            _tap(p, 0.2); return true
        "折れ固め": # 折れ粘りに、近づきすぎたら1.4〜1.95mへ戻る動きを足した物(放熱も曲射も選べない帯に居る)
            if not view.threat().is_empty(): return false
            var ll: bool = not world.target_parts.is_intact("spade_l"); var rr: bool = not world.target_parts.is_intact("spade_r")
            if not ll and not rr:
                name = "後ろ粘り"; var y := decide(p, 0.0); name = "折れ固め"; return y
            var v := _bear(p); var o := 1.0 if v >= 0.0 else -1.0
            if ll != rr: o = 1.0 if ll else -1.0
            var dp := v * o + (360.0 if v * o < -150.0 else 0.0)   # 真後ろを少し越えても、後ろに居ると数える
            if dp < 106.0: _moving = true
            elif dp > 135.0: _moving = false
            if view.opening() < 0.3 and (_moving or world.combat_state == 0 and (p.gap() < 1.4 or p.gap() > 1.98)): _go_polar(p, 160.0 * o, 1.75); return true
            _tap(p, 0.2); return true
        "記録折れ": # 調べ物用。折れ粘りをしながら、攻撃が空いた訳を書く
            _note(p, dt); name = "折れ固め"; var z := decide(p, 0.0); name = "記録折れ"
            if _quiet > 20.0 and int(clock * 60.0) % 180 == 0: _line("固まり %.0f秒 時刻%.0f 角度%.0f 距離%.2f 自機%s 機体%s 向き%.0f 回り%.2f 斬り状態%d EN%.0f 体力%d 移動中%s 直前%s 休み残り%.2f 足%s" % [_quiet, clock, _bear(p), p.gap(), p.me(), p.boss(), rad_to_deg(world.target.rotation.y), world._moves._spin, world.combat_state, world.energy, world.target_hp, _moving, world._moves._recent, world._moves._wait, world._moves._swinging()])
            return z
        "記録": # 調べ物用。腕前どおりに戦わせ、攻撃が4秒より長く空いた時の訳を /tmp/hole_quiet.log へ書く
            _note(p, dt); return false
        "回り隙": # 3mの距離で同じ向きへ走って回り続け、大きな隙だけ斬る
            if not view.threat().is_empty(): return false
            if view.opening() > 0.4: _tap(p, 0.2); return true
            if world.combat_state != 0: return true
            var w: Vector3 = Vector3.UP.cross(out)
            p.run(w - out * 0.5 if p.gap() > 3.4 else (w + out * 0.5 if p.gap() < 2.6 else w)); return true
    return false

var _moving := false
var _key := ""
var _key_at := 0.0

var _quiet := 0.0
var _why := {}
func _line(t: String) -> void:
    var f := FileAccess.open("/tmp/hole_quiet.log", FileAccess.READ_WRITE)
    if f != null: f.seek_end(); f.store_line(t); f.close()

func _note(p: RefCounted, dt: float) -> void:
    var m: Object = world._moves
    if m.phase == "attack" or m.phase == "entry" or world._finished:
        if _quiet > 4.0:
            var f := FileAccess.open("/tmp/hole_quiet.log", FileAccess.READ_WRITE if FileAccess.file_exists("/tmp/hole_quiet.log") else FileAccess.WRITE)
            if f != null: f.seek_end(); f.store_line("%.1f 秒 時刻%.0f 後半%s 鋤折%d 訳%s" % [_quiet, clock, m.furious, m._lost(), JSON.stringify(_why)]); f.close()
        _quiet = 0.0; _why = {}
        return
    _quiet += dt
    var k := "その他"
    if world.hit_stop_remaining > 0.0: k = "ヒットストップ"
    elif m.phase == "hurt": k = m.clip
    elif m._wait > 0.0 and m.drones.working() and not m.furious: k = "子機が仕事中"
    elif m.phase == "idle":
        var bag: Array = m._choices()
        var ids: Array = bag.map(func(c: Array) -> int: return c[0])
        var fresh: Array = ids.filter(func(i: int) -> bool: return m._recent.is_empty() or m._recent[0] != i)
        k = "選べる技なし 角度%d 距離%.0f 直前%s 候補%s" % [int(absf(_bear(p)) / 20.0) * 20, p.gap(), m._recent[0] if not m._recent.is_empty() else 0, ids] if fresh.is_empty() else "休み"
        if fresh.is_empty(): k += " 子機%s/%s 冷え%.0f" % [m.drones.squads.L.state, m.drones.squads.R.state, m.drones.cool]
    _why[k] = snappedf(float(_why.get(k, 0.0)) + dt, 0.01)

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

func _stay_behind(p: RefCounted, side: float) -> void:
    var g: Transform3D = world.target.global_transform
    var spot: Vector3 = p.boss() + g.basis.orthonormalized() * Vector3(2.0 * side, 0.0, -5.0)
    var a := absf(_bear(p)); var d: float = p.me().distance_to(spot)
    if a < 118.0: _moving = true
    elif d < 0.6: _moving = false
    if a < 120.0: _go_polar(p, 158.0 * side, 1.9)
    elif _moving or d > 1.8: p.run(spot - p.me())
    else: _tap(p, 0.2)

func _tap(p: RefCounted, every: float) -> void:
    if clock >= next_tap: next_tap = clock + every; p.tap()
