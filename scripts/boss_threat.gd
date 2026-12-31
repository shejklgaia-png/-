extends RefCounted
## ボスの攻撃が来ているか。どのボスの進行表(*_moves.gd)も、技の間は phase が "attack"、技の行が _m、時刻が clip_time。
## 構え始めから、最後の当たる間の終わりまでと、撃った弾が向かって来る間を true にする。
## 判定に範囲は入れない。聞くのは攻撃の後に歩いた1秒の間だけで、その間の自機はどの技の届く所にもいる。

## 走り抜ける技は、止まる動作(…End)の始めまで当たる。その長さ(秒)
const RUN_OUT := 0.75
## 弾の進む線から、これより離れていれば当たらない(m)
const WIDE := 2.5


static func coming(moves: Object, player_pos: Vector3) -> bool:
    if moves == null:
        return false
    if moves.has_method("menacing"):
        return moves.call("menacing")
    if moves.get("_wave") is float and float(moves.get("_wave")) >= 0.0: # 床を走る割れ
        return true
    return _swinging(moves) or _flying(moves, player_pos)


static func _swinging(moves: Object) -> bool:
    if str(moves.get("phase")) != "attack" or moves.get("_over") == true:
        return false
    var m: Dictionary = moves.get("_m") if moves.get("_m") is Dictionary else {}
    var t := float(moves.get("clip_time"))
    var clip := str(moves.get("clip"))
    var ends := PackedFloat32Array()
    for key: String in ["hits", "hit", "grab", "lit", "burst", "fire", "shots", "press", "beam", "stream"]:
        if m.has(key):
            _ends(m[key], clip, ends)
    if ends.is_empty():
        # 走り抜ける技には時刻の行がない。当てる力がない動き(飛び退きなど)は、攻撃ではない
        return m.has("damage") and not clip.ends_with("Out") and (not clip.ends_with("End") or t < RUN_OUT)
    var left := 0
    var spent: Variant = moves.get("_spent")
    for i in ends.size():
        if t < ends[i] and not (spent is Array or spent is PackedByteArray) or t < ends[i] and not (i < spent.size() and bool(spent[i])):
            left += 1
    # 1つしかない印は、今の当たりの分だけ。後にまだ当たりがあれば、終わっていない
    return left > (1 if spent is bool and spent else 0)


## 当たる間の終わりの時刻を集める。書き方は表ごとに違う(Vector2、{span}、{spans}、{t}、[時刻, …]、時刻だけ)
static func _ends(row: Variant, clip: String, into: PackedFloat32Array) -> void:
    if row is Vector2:
        into.append(row.y)
    elif row is float or row is int:
        into.append(float(row))
    elif row is Dictionary:
        if row.has("spans"):
            # 動作をまたぐ技。まだ始まっていない動作の当たりも残っている
            into.append(row.spans[clip].y if row.spans.has(clip) else INF)
        elif row.has("span"):
            into.append(row.span.y)
        elif row.has("t"):
            into.append(float(row.t))
    elif row is Array:
        if not row.is_empty() and (row[0] is float or row[0] is int):
            into.append(float(row[0]))
        elif row.size() > 1 and row[0] is Vector2 and row[1] is String:
            into.append(row[0].y)
        else:
            for one: Variant in row:
                _ends(one, clip, into)


## 撃たれて、まだ向かって来ている弾
static func _flying(moves: Object, player_pos: Vector3) -> bool:
    var shots: Variant = moves.get("_shots")
    if shots is Object and shots.get("_flying") is Array:
        for s: Dictionary in shots.get("_flying"):
            if Vector2(s.goal.x - player_pos.x, s.goal.z - player_pos.z).length() < float(s.blast) + WIDE:
                return true
    var fire: Variant = moves.get("_fire")
    if fire is Object and fire.get("_bolts") is Array:
        for s: Dictionary in fire.get("_bolts"):
            if s.kind == "missile" or _toward(s.at, s.way, player_pos):
                return true
    var gun: Variant = moves.get("gun")
    if gun is Object and gun.get("pool") is Array:
        for b: Area3D in gun.get("pool"):
            if not bool(b.get("pool_available")) and _toward(b.global_position, b.get("travel_direction"), player_pos):
                return true
    return false


static func _toward(at: Vector3, way: Vector3, player_pos: Vector3) -> bool:
    var gap := Vector2(player_pos.x - at.x, player_pos.z - at.z)
    var ahead := Vector2(way.x, way.z).normalized()
    return gap.dot(ahead) > 0.0 and absf(gap.cross(ahead)) < WIDE
