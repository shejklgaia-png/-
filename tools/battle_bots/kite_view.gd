extends RefCounted
## カイトの見方。技の表(kite_moves.gd)の当たる時刻だけを使い、避け方の約束はここに書く。実際に避けられるかは、本物の当たり判定が決める。
var b: Node
var m: Object
## 技ごとの避け方。act と、当たる何秒前に始めるか(lead)、向き
var answers := {}
const PLAIN := [{"act": "step", "lead": 0.20, "way": "side"}]

func setup(world: Node) -> void:
    b = world; m = b._moves
    if FileAccess.file_exists("res://tools/battle_bots/kite_answers.json") and m.get_script().get_script_constant_map().has("REV"):
        answers = JSON.parse_string(FileAccess.get_file_as_string("res://tools/battle_bots/kite_answers.json"))

var _nth := 0
var _nth_away := 0
var _last := 0.0
func threat() -> Dictionary:
    # 錐揉み: 画面の外にいる間も、欠片が流れ始めたら、来る側と時が分かる
    if m.phase == "away" and not m._over:
        if m._away_t < float(m.AWAY.gust): return {}
        if _nth_away != m._next_rise_count: _nth_away = m._next_rise_count
        return {"key": "錐揉み/%d" % _nth_away, "eta": float(m.AWAY.dash) - m._away_t + 0.50, "chained": false, "answers": answers.get("錐揉み", PLAIN), "guard": true}
    if m.phase == "attack" and m.id == m.PIERCE and not m._over:
        if m._spent.has(0) or m.clip_time > 0.66: return {}
        return {"key": "錐揉み/%d" % _nth_away, "eta": 0.60 - m.clip_time, "chained": false, "answers": answers.get("錐揉み", PLAIN), "guard": true}
    if m.clip_time < _last or m.phase != "attack": _nth += 1   # 同じ技がまた始まった時も、新しい技として見る
    _last = m.clip_time
    if m.phase != "attack" or m._over: return {}
    var t: float = m.clip_time
    var move: Dictionary = m._m
    if m.clip == m.WHIFF: return {}
    var list: Array = move.hit.duplicate()
    if move.has("grab"): list.append([move.grab[0], move.grab[1]])
    list.sort_custom(func(p, q): return p[0] < q[0])
    for i in list.size():
        if t < float(list[i][1]) and not (i < move.hit.size() and m._spent.has(i)):
            var a: Array = answers.get(move.clip, [])
            return {"key": "%s/%d/%d" % [move.clip, _nth, i], "eta": float(list[i][0]) - t, "ends": float(list[i][1]) - t, "chained": i > 0,
                "answers": (a[mini(i, a.size() - 1)] if not a.is_empty() else PLAIN), "guard": not move.has("grab")}
    return {}

func opening() -> float:
    if b.stagger_remaining > 0.0 or b.part_break_remaining > 0.0 or m.phase in ["hurt"]: return maxf(maxf(b.stagger_remaining, b.part_break_remaining), 0.4)
    if m.phase == "reel": return m._actor.clip_length(m.clip) - m.clip_time      # 攻撃の後のよろけ
    if m.phase == "attack" and threat().is_empty(): return (float(m._m.trip[0]) if m._m.has("trip") and not m.legs else m._actor.clip_length(m.clip)) - m.clip_time + (1.0 if m._m.has("trip") and not m.legs else 0.0)
    return 0.0
func reach() -> float: return 7.0
func hittable() -> bool: return m.lift < 1.6

## 変形後の隙で、真後ろにいると後ろ蹴りが来る。真後ろにいるか(避け方を知っている人は、斜めから近づく)
func shy(me: Vector3) -> bool:
    if m.phase != "attack" or not m.id in m.TAILED or not m._m.has("open") or m.clip_time > float(m._m.open[1]) or m.clip_time < float(m._m.open[0]) - 0.6: return false
    var off := Vector3(me.x - m._root.global_position.x, 0.0, me.z - m._root.global_position.z)
    return off.length() < m.TAIL_REACH + 1.6 and off.normalized().dot(-m._forward()) > m.TAIL_CONE - 0.06
