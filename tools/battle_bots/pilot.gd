extends RefCounted
## 仮想プレイヤーの指。戦闘の入力の受け口だけを使い、指1本の決まりを自分で守る(走る、払う、叩く、構えるは同時にしない)。
## 相手の事は view(ボスごとの見方)に聞く。技の中身は、構えを見てから react 秒たつまで使わない。
const Players := preload("res://tools/battle_bots/players.gd")
var b: Node            # 戦場(main.gd を継いだ物)
var view: RefCounted
var skill: Dictionary
var habit: Dictionary
var dice := RandomNumberGenerator.new()
var now := 0.0
var trick: Object = null  # 裏をかく役。decide(pilot) が true を返すと、ふだんの考えを飛ばす
var circle := 1.0
var _swap := 0.0
var _seen := ""
var _seen_at := 0.0
var _plan := {}
var _next_tap := 0.0
var _wary := {}
var _mood := true
var _mood_until := 0.0
var _guard_until := -1.0
var _run_until := -1.0
var _run_way := Vector3.ZERO
var steps := 0
var starved := 0
var taps := 0
var front := 0.0
var back := 0.0

func setup(world: Node, boss_view: RefCounted, who: String, how: String, seed_: int) -> void:
    b = world; view = boss_view; skill = Players.LIST[who]; habit = Players.HABITS[how]; dice.seed = seed_
    circle = 1.0 if dice.randf() < 0.5 else -1.0

func flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
func me() -> Vector3: return flat(b.player.global_position)
func boss() -> Vector3: return flat(b.target.global_position)
func gap() -> float: return b._distance_to_cube_surface(b.player.global_position)
func screen(world: Vector3) -> Vector2:
    var c: Basis = b.camera.global_transform.basis
    var r := flat(c.x).normalized(); var f := flat(-c.z).normalized()
    return Vector2(world.dot(r), -world.dot(f)).normalized()

func run(way: Vector3) -> void:
    if b.guard_active: _release_guard()
    b.gesture_active = true; b.gesture_max_travel = 300.0
    b.direction_input = screen(way.normalized())
    b.pointer_origin = Vector2(200, 900); b.pointer_location = b.pointer_origin + b.direction_input * 90.0   # 指は倒したまま。止めると盾になる
func still() -> void:
    b.gesture_active = false; b.gesture_max_travel = 0.0; b.direction_input = Vector2.ZERO
func step(way: Vector3) -> bool:
    if b.guard_active: _release_guard()
    var en: float = b.energy
    if en < b._step_energy_cost(): starved += 1; return false
    still()
    var ok: bool = b._start_omni_step(screen(way.normalized()))
    if ok: steps += 1
    return ok
var spare := float(OS.get_environment("SERA_SPARE")) if OS.get_environment("SERA_SPARE") != "" else 0.0      # 0 なら、ENを気にせず振る(いつもの4人)
var careful := OS.get_environment("SERA_CAREFUL") != ""
var swing := maxf(1.0, float(OS.get_environment("SERA_SWING")) if OS.get_environment("SERA_SWING") != "" else 1.0)
func tap() -> void:
    if b.guard_active: return
    if b.gesture_active: still()
    if b._start_attack(): taps += 1
func guard(seconds: float) -> void:
    still(); b.keyboard_guard_held = true; _guard_until = now + seconds
func _release_guard() -> void:
    b.keyboard_guard_held = false; b._set_guard(false); _guard_until = -1.0

func tick(dt: float) -> void:
    now += dt
    var out := (me() - boss()).normalized()
    var ahead := flat(b.target.global_transform.basis.z).normalized()
    var facing := out.dot(ahead)
    if facing > 0.5: front += dt
    elif facing < -0.3: back += dt
    if _guard_until > 0.0 and now >= _guard_until: _release_guard()
    if trick != null and trick.decide(self, dt): return
    if now >= _swap:
        _swap = now + dice.randf_range(1.5, 4.0)
        if habit.circle == 0: circle = 1.0 if dice.randf() < 0.5 else -1.0
        else: circle = habit.circle
    if _guard_until > 0.0: return
    # 何が来ているかを見る
    var threat: Dictionary = view.threat()
    if not threat.is_empty() and threat.key != _seen:
        _seen = threat.key; _seen_at = now; _plan = _decide(threat, out)
    elif threat.is_empty() and _plan.is_empty() == false and _plan.get("done", false): _plan = {}
    if skill.react < 5.0 and not _plan.is_empty() and not _plan.get("done", false) and threat.get("key", "") == _seen:
        var knows: bool = now >= _seen_at + float(_plan.react) or threat.get("chained", false) and now >= _seen_at + float(_plan.react) * 0.6
        if knows and float(threat.eta) <= float(_plan.lead): _act(threat, out); return
        if knows and float(threat.eta) > float(_plan.lead): _plan["known"] = true
    if now < _run_until: run(_run_way); return
    _fight(threat, out, ahead, facing)

## 技を見た時に、避け方を1回だけ決める
func _decide(threat: Dictionary, out: Vector3) -> Dictionary:
    var good: Array = threat.answers
    var a: Dictionary = good[dice.randi() % good.size()].duplicate()
    a["react"] = float(skill.react) * dice.randf_range(0.85, 1.15)
    a["lead"] = float(a.lead) + dice.randfn(0.0, float(skill.jitter))
    if dice.randf() < float(skill.guard) and threat.get("guard", true): a = {"act": "guard", "lead": 0.42 + dice.randfn(0.0, float(skill.jitter)), "react": a.react, "hold": 0.5}
    if dice.randf() >= float(skill.read):
        match dice.randi() % 3:
            0: a["bad"] = "late"; a["lead"] = float(a.lead) - dice.randf_range(0.14, 0.32)   # 遅れる
            1: a["bad"] = "way"; a["way"] = ["out", "in", "left", "right"][dice.randi() % 4]; a["act"] = "step"  # 向きを間違える
            2: a["bad"] = "none"; a["act"] = "none"
    return a

func way_of(name: String, out: Vector3) -> Vector3:
    var side := Vector3.UP.cross(out)          # 自分から見て、相手を軸に回る向き
    match name:
        "out": return out
        "in": return -out
        "left": return flat(b.target.global_transform.basis.x)    # ボスの左
        "right": return -flat(b.target.global_transform.basis.x)
        "past": return (-out + side * circle * 0.75).normalized()
        "slip": return (out * 0.55 + side * circle).normalized()
    return side * circle

func _act(threat: Dictionary, out: Vector3) -> void:
    _plan["done"] = true
    var way := way_of(str(_plan.get("way", "side")), out)
    match str(_plan.act):
        "step":
            if not step(way): _plan["dry"] = b.energy < b._step_energy_cost(); _run_way = way; _run_until = now + 0.35; run(way)
        "run": _run_way = way; _run_until = now + float(_plan.get("for", 0.6)); run(way)
        "guard": guard(maxf(float(_plan.get("hold", 0.6)), float(threat.get("ends", 0.0)) + 0.05))      # 通り過ぎるまでは、盾を下ろさない

func _fight(threat: Dictionary, out: Vector3, ahead: Vector3, facing: float) -> void:
    var d := gap()
    if skill.react > 5.0:                      # 連打だけ
        if now >= _next_tap: _next_tap = now + float(skill.tap); tap()
        return
    if now >= _mood_until: _mood_until = now + dice.randf_range(0.6, 1.4); _mood = dice.randf() < float(skill.patience)
    # 居てはいけない場所を知っている人は、そこを外れてから近づく。気づくかどうかは、技1回ごとに read で決まる
    if view.has_method("shy"):
        if view.shy(me()):
            if not _wary.get("on", false): _wary = {"on": true, "yes": dice.randf() < float(skill.read)}
            if _wary.yes and b.combat_state == 0: run(flat(b.target.global_transform.basis.x) * (1.0 if (me() - boss()).dot(flat(b.target.global_transform.basis.x)) >= 0.0 else -1.0) + (-out if d > 2.2 else Vector3.ZERO) * 0.6); return
        else: _wary = {}
    var known: bool = _plan.get("known", false) and not _plan.get("done", false)
    var room := float(threat.get("eta", 9.0)) - float(_plan.get("lead", 0.0)) if known else 9.0
    var swinging: bool = b.combat_state != 0
    var opening: bool = view.opening() > 0.25
    var chance := _mood or opening
    if threat.has("eta") and not known and not opening and not swinging: chance = false   # 構えたのは見えるが、何かはまだ分からない
    var need := (0.42 if swinging else 0.55 + maxf(0.0, d - 1.0) * 0.09) * swing      # swing 片手剣を1とした、一振りの長さ。重い武器では、次の技までもっと空いている時だけ振る
    if habit.side == -1 and not opening and not swinging and facing > 0.0: chance = false  # 背後を取るまで待つ
    if habit.side == 1 and not swinging and facing < 0.3: chance = false
    if spare > 0.0 and b.energy < b._step_energy_cost() * spare: chance = false      # 避ける分のENを残す人。重い武器を試す時だけ使う
    if careful and float(b.part_stats.get("attack_energy", [0.0])[0]) > 0.0 and b.energy < b._step_energy_cost() * (1.27 if opening else 2.0): chance = false      # ENを使う武器の扱い方を知っている人: 避け1回分が必ず残る時だけ振る。隙でない時は、もう1回分の余裕がある時だけ
    if chance and d < view.reach() and view.hittable():
        if now >= _next_tap:
            _next_tap = now + float(skill.tap) * dice.randf_range(0.9, 1.3)
            if room > need or dice.randf() < float(skill.greed): tap()
            elif swinging: pass
        if swinging or b.combat_state != 0 or room > need: return
    if swinging and room > 0.15: return
    # 様子を見ながら回る
    var side := Vector3.UP.cross(out) * circle
    var want := side
    var keep := float(skill.keep)
    if habit.side == -1: want = side * 1.0 + (-out if d > 1.6 else Vector3.ZERO) * 0.7
    elif habit.side == 1:
        var goal := boss() + ahead * (keep + 0.9) - me()
        want = goal if goal.length() > 0.5 else Vector3.ZERO
    elif d > keep + 0.8: want = side * 0.5 - out
    elif d < keep - 0.8: want = side + out * 0.8
    if want.length() > 0.05: run(want)
    else: still()
