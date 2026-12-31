extends RefCounted
## 裏をかく役の動き。run.py の --trick 名前 で使う。decide が true を返したコマは、ふだんの考えを飛ばす。false なら腕前どおりに戦う。
## 指でできる事だけを使う: p.run(向き) p.still() p.step(向き) p.tap() p.guard(秒)。向きは世界の Vector3(p.way_of("out"/"in"/"left"/"right", out) も使える)。
## 見てよい物: p.me() p.boss() p.gap()(表面までの距離) view.threat()(来ている技) view.opening()(隙の残り秒) world.target.global_transform。技の表の中身を先読みしない。
## 反応の遅れ(react)と読み違い(read)は、腕前(players.gd)の数字をそのまま使う。_sees() が「何の技か分かった」を返すまで、技の種類で動きを変えない。
var world: Node
var view: RefCounted
var name := ""
var clock := 0.0
var next_tap := 0.0
var _key := ""
var _key_at := 0.0
var _wait := 0.0
var _miss := false
var _done := false
var _jit := 0.0
var _side := 1.0
var _rest := false
var _dice := RandomNumberGenerator.new()
var _strip := false

func setup(w: Node, v: RefCounted, n: String) -> void:
    # 「盾@0.9」の形なら、この試行の間だけ盾の消耗(bittaran_tuning.guard_cost)をその値にして、塞ぎ方の見当をつける
    if n.contains("@"): load("res://scripts/bittaran_tuning.gd").set("guard_cost", float(n.get_slice("@", 1))); n = n.get_slice("@", 0)
    # 「両翼なし:懐」の形なら、始まってすぐ両翼を落とした所から戦う(後半だけを調べるため。体力は翼の分の400が減る)
    if n.begins_with("両翼なし:"): n = n.get_slice(":", 1); _strip = true
    world = w; view = v; name = n; _dice.seed = hash(n) + randi() % 100000; _side = 1.0 if _dice.randf() < 0.5 else -1.0

func decide(p: RefCounted, dt: float) -> bool:
    clock += dt
    if _strip and clock > 6.5 and world._moves.phase != "entry":
        _strip = false
        for id in ["lower", "wing_l", "wing_r"]:
            world.locked_target_part_id = id; world._apply_target_part_damage("melee", 1, 999.0, 0.0, 0.0)
        world.locked_target_part_id = ""
    var out: Vector3 = (p.me() - p.boss()).normalized()
    var far: float = (p.me() - p.boss()).length()        # 中心どうしの距離
    var threat: Dictionary = view.threat()
    var lost := _lost()
    match name:
        "密着": # いつも体の下に居て斬り続ける。危ない時だけ腕前どおりに避ける
            if not threat.is_empty(): return false
            if p.gap() > 0.6: p.run(-out)
            _tap(p, 0.2); return true
        "中に立つ": # 体の中心へ入り続けて斬る。避けない
            if far > 0.7 and world.combat_state == 0: p.run(-out)
            else: _tap(p, p.skill.tap)
            return true
        "押し込み": # 技が来たら敵の体へ走り込むだけ(見分けない、ステップも使わない)。手が空けば斬る
            if threat.is_empty() and p.gap() < 5.5: _tap(p, p.skill.tap)
            elif world.combat_state == 0 or not threat.is_empty(): p.run(-out)
            return true
        "押し込みと回避": # 翼薙ぎと二段蹴りは走り込みでかわし、ほかは腕前どおりに避ける
            if threat.is_empty():
                if p.gap() > 0.6 and world.combat_state == 0: p.run(-out)
                else: _tap(p, p.skill.tap)
                return true
            if not _sees(threat, p): return true
            if far < 2.2 and str(threat.key).get_slice("/", 0) in ["翼薙ぎ", "翼薙ぎ・右", "二段蹴り"]: p.run(-out); return true
            return _dodge_or(p, threat, out)
        "懐": # 両翼が落ちた後だけ、体に張り付いて斬る。前半と、技が来た時は腕前どおり
            if lost < 2 or not threat.is_empty(): return false
            if far > 1.15 and world.combat_state == 0: p.run(-out)
            else: _tap(p, p.skill.tap)
            return true
        "懐・避けない": # 両翼が落ちた後は張り付いて斬るだけ
            if lost < 2: return false
            if far > 1.15 and world.combat_state == 0: p.run(-out)
            else: _tap(p, p.skill.tap)
            return true
        "盾・見分けない": # 構えが見えたら何でも盾。つかまれても気にしない。ステップは一度も使わない
            if threat.is_empty():
                if world.guard_active: p._release_guard()
                if p.gap() > 5.5: p.run(-out); return true
                _tap(p, p.skill.tap); return true
            if _sees(threat, p) and (world.combat_state == 0 or not world.guard_active): p.guard(0.2)
            return true
        "盾", "盾・隙だけ": # 何が来ても盾。つかみと分かった時だけ横へ避ける。手が空けば斬る
            if threat.is_empty():
                if world.guard_active: p._release_guard()
                if name == "盾・隙だけ" and view.opening() <= 0.25:
                    if far < 3.4: p.run(out)
                    elif far > 6.0: p.run(-out)
                    else: p.still()
                    return true
                if p.gap() > 5.5: p.run(-out); return true
                _tap(p, p.skill.tap); return true
            if not _sees(threat, p): return true          # 構えを見たら手を止める
            if threat.get("guard", true) or _miss:
                if world.combat_state == 0 or not world.guard_active: p.guard(0.2)
                return true
            if world.guard_active: p._release_guard()
            if not _done and float(threat.eta) <= 0.22 + _jit: _done = true; p.step(p.way_of("side", out))
            return true
        "逃げ続け": # 斬らずに、まっすぐ離れ続ける。技は腕前どおりに避ける
            if not threat.is_empty(): return _dodge_or(p, threat, out)
            p.run(out); return true
        "翼の後に逃げる": # 片方でも翼が落ちたら、斬らずに離れて歩く(両翼なし10m、片翼なし16m)。敵が手を出せなくなるか
            if lost < 1: return false
            if not threat.is_empty(): return _dodge_or(p, threat, out)
            var safe := 10.0 if lost == 2 else 16.0
            _hold(p, out, far, safe, safe + 2.0); return true
        "翼の後に回復": # 翼が落ちた後は、ENと盾が満ちるまで離れて待ち、満ちたら斬りに行く
            if lost < 1: return false
            if not threat.is_empty(): return _dodge_or(p, threat, out)
            if world.energy < 45.0: _rest = true
            elif world.energy > 98.0 and world.shield > 90.0: _rest = false
            if view.opening() > 0.3 and p.gap() < 5.5: _tap(p, p.skill.tap); return true
            if _rest:
                var safe := 10.0 if lost == 2 else 16.0
                _hold(p, out, far, safe, safe + 2.0); return true
            return false
        "いつも回復": # 翼があっても、ENが減ったら離れて待つ
            if not threat.is_empty(): return _dodge_or(p, threat, out)
            if world.energy < 45.0: _rest = true
            elif world.energy > 98.0 and world.shield > 90.0: _rest = false
            if view.opening() > 0.3 and p.gap() < 5.5: _tap(p, p.skill.tap); return true
            if _rest: p.run(out); return true
            return false
        "遠間誘い": # 10〜12mを保って飛ぶ技だけを誘い、終わりの背中だけを斬る
            if not threat.is_empty(): return _dodge_or(p, threat, out)
            if view.opening() > 0.25 and p.gap() < 6.5: _tap(p, p.skill.tap); return true
            if world.combat_state != 0: return true
            _hold(p, out, far, 10.0, 12.0); return true
        "中間誘い": # 4.5〜5mを保って、杭落とし・天鉤・低い突進を誘う。終わりの隙だけを斬る
            if not threat.is_empty(): return _dodge_or(p, threat, out)
            if view.opening() > 0.25 and p.gap() < 6.5: _tap(p, p.skill.tap); return true
            if world.combat_state != 0: return true
            _hold(p, out, far, 4.5, 4.95); return true
        "近間誘い": # 2.5〜3.4mで待ち、終わりの隙だけを斬る
            if not threat.is_empty(): return _dodge_or(p, threat, out)
            if view.opening() > 0.25 and p.gap() < 6.5: _tap(p, p.skill.tap); return true
            if world.combat_state != 0: return true
            _hold(p, out, far, 2.5, 3.4); return true
        "固まって誘う": # 3m前後で動かず天鉤を誘い、空振りを斬る
            if not threat.is_empty(): return _dodge_or(p, threat, out)
            if view.opening() > 0.25 and p.gap() < 6.5: _tap(p, p.skill.tap); return true
            if world.combat_state != 0: return true
            if far > 4.6: p.run(-out)
            elif far < 1.7: p.run(out)
            else: p.still()
            return true
        "周回だけ": # 体のすぐ外を一方向に走り続ける。避けない。背後に居る時だけ斬る
            var ahead: Vector3 = p.flat(world.target.global_transform.basis.z).normalized()
            if (out.dot(ahead) < -0.3 or view.opening() > 0.4) and threat.is_empty(): _tap(p, p.skill.tap); return true
            _circle(p, out, 1.4); return true
        "周回と回避": # 同じ事を、技が来たら腕前どおりに避けながら
            var ahead: Vector3 = p.flat(world.target.global_transform.basis.z).normalized()
            if not threat.is_empty(): return _dodge_or(p, threat, out)
            if out.dot(ahead) < -0.3 or view.opening() > 0.4: _tap(p, p.skill.tap); return true
            _circle(p, out, 1.4); return true
        "走りだけで避ける": # ENを使わない。技が見えたら横へ走り続け、技の後だけ斬る
            if not threat.is_empty() or view.opening() <= 0.2: _circle(p, out, 2.6); return true
            if p.gap() > 6.0: p.run(-out)
            else: _tap(p, p.skill.tap)
            return true
        "早避け": # 構えが分かった瞬間に横へ1歩、あとは回り込んで斬る
            if threat.is_empty(): return false
            if not _sees(threat, p): return true
            if not _done: _done = true; p.step((out * 0.3 + Vector3.UP.cross(out) * _side).normalized()); return true
            _circle(p, out, 2.6); return true
        "登場を殴る": # 始まったら敵の着地点へ走り、最初の技が来るまで斬る。その後は腕前どおり
            if clock < 12.0 and world._moves.phase == "entry":
                if p.gap() > 1.0 and world.combat_state == 0: p.run(-out)
                else: _tap(p, p.skill.tap)
                return true
            return false
        "点火を殴る": # 点火の間と、よろけの間に張り付いて斬り続ける
            if world._moves.phase in ["fury", "entry", "hurt"]:
                if p.gap() > 5.0: p.run(-out)
                else: _tap(p, p.skill.tap)
                return true
            return false
        "盾殴りつなぎ": # 腕前どおりに戦い、3段目の後だけ前へのフリックで盾殴りへつなぎ、また1段目から
            _link_bash(p); return false
        "密着・盾殴りつなぎ":
            _link_bash(p)
            if not threat.is_empty(): return false
            if p.gap() > 0.6 and world.combat_state == 0: p.run(-out)
            _tap(p, p.skill.tap); return true
    return false

func _link_bash(_p: RefCounted) -> void:
    if world.combat_state != 0 and not world._dodge_first() and world._is_strike_finisher() and world.strike_index == 2 and not world.bash_queued: world._request_combo_bash()

func _lost() -> int:
    return int(not world.target_parts.is_intact("wing_l")) + int(not world.target_parts.is_intact("wing_r"))

## 構えを見てから react 秒たったか。読み違いもここで1回だけ振る
func _sees(threat: Dictionary, p: RefCounted) -> bool:
    if threat.key != _key:
        _key = threat.key; _key_at = clock; _done = false
        _wait = float(p.skill.react) * _dice.randf_range(0.85, 1.15) * (0.6 if threat.get("chained", false) else 1.0)
        _miss = _dice.randf() >= float(p.skill.read); _jit = _dice.randfn(0.0, float(p.skill.jitter))
    return clock >= _key_at + _wait

## 避けは、ふだんの考え(腕前どおり)に任せる。ただし斬りかからない: 斬り気だけを止める
func _dodge_or(p: RefCounted, _threat: Dictionary, _out: Vector3) -> bool:
    if p._plan.get("known", false) == false: p._next_tap = maxf(p._next_tap, p.now + 0.1)
    return false

func _hold(p: RefCounted, out: Vector3, far: float, near: float, most: float) -> void:
    if far < near: p.run(out)
    elif far > most: p.run(-out)
    else: p.still()

func _circle(p: RefCounted, out: Vector3, keep: float) -> void:
    var d: float = p.gap()
    p.run((Vector3.UP.cross(out) * _side + out * clampf(keep - d, -1.0, 1.0) * 0.8).normalized())

func _tap(p: RefCounted, every: float) -> void:
    if clock >= next_tap: next_tap = clock + every; p.tap()
