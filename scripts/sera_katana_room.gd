extends RefCounted
## 納刀の間、刀と鞘が頭と胴に、鞘が左脚に入らないように、線をどちらへどれだけ離すかを決める。
## 装備した部品の実際の形から測るので、新しい機体にもそのまま効く。ノードに触れないので、裏の処理でも動かせる。
const CELL := 0.035
const STEPS := 16
## 刀と鞘の太さ。鯉口の座標(刀の軸は AXIS を通り、手前が正)での [始まり, 終わり, 半径, 始まりに抜いた長さを足すか, 終わりに足すか]
const AXIS := Vector2(0.117, 0.013)
const SHEATH := [[-1.8, -0.2, 0.09, false, false]]
const SWORD := [[-1.8, -0.2, 0.09, false, false], [-0.2, -0.55, 0.045, false, true], [-0.55, -0.2, 0.08, true, true], [-0.22, -0.12, 0.142, true, true], [-0.12, 0.37, 0.065, true, true]]

## 面を細かい点に直す。面の配列は部品の座標、turn はその部品から骨への変換
static func points(pieces: Array) -> PackedVector3Array:
    var cells := {}
    for piece: Array in pieces:
        var faces: PackedVector3Array = piece[1]
        var turn: Transform3D = piece[0]
        for i in range(0, faces.size() - 2, 3):
            var a := turn * faces[i]
            var b := turn * faces[i + 1]
            var c := turn * faces[i + 2]
            var parts := clampi(ceili(sqrt(maxf(maxf(a.distance_squared_to(b), b.distance_squared_to(c)), a.distance_squared_to(c))) / CELL), 1, 24)
            for j in parts + 1:
                for k in parts + 1 - j:
                    var p := a + (b - a) * (float(j) / parts) + (c - a) * (float(k) / parts)
                    cells[Vector3i((p / CELL).round())] = p
    return PackedVector3Array(cells.values())

## 要所ごとの線(鯉口の座標)と、抜いた長さ
class Line:
    var at: Transform3D
    var gap: float
    func _init(place: Transform3D, pulled: float) -> void:
        at = place
        gap = pulled

## 要所ごとの [離す量, 向き, 鯉口からの距離, もとの鯉口, もとの線の向き]。離すところが無ければ空。
## parts は一緒に避ける部位の [細かい点, 要所ごとの骨から胸への変換]。変換は、足場の違いがあれば複数並べる
static func clear(parts: Array, lines: Array, spans: Array) -> Array:
    var clouds := parts.map(func(part: Array) -> PackedVector3Array: return part[0])
    var needs := []
    var levers := PackedFloat64Array()
    var touched := false
    for key in lines.size():
        var line: Line = lines[key]
        var lever := 0.0
        var need := PackedFloat64Array()
        need.resize(STEPS)
        for stance in (parts[0][1][key] as Array).size():
            var frames := parts.map(func(part: Array) -> Transform3D: return part[1][key][stance])
            var here := _needs(clouds, frames, line, spans)
            for i in here.size() - 1:
                need[i] = maxf(need[i], here[i])
            if not here.is_empty():
                lever = here[STEPS]
                touched = true
        needs.append(need)
        levers.append(lever)
    if not touched:
        return []
    var way := _path(needs)
    var out := []
    for key in lines.size():
        var turn: Basis = (lines[key] as Line).at.basis
        var angle: float = way[key] * TAU / STEPS
        out.append([needs[key][way[key]], turn.x * cos(angle) + turn.y * sin(angle), levers[key], (lines[key] as Line).at.origin, turn.z])
    return out

## 向きごとの離す量と、当たっている所の鯉口からの距離。当たっていなければ空
static func _needs(clouds: Array, frames: Array, line: Line, spans: Array) -> PackedFloat64Array:
    var middle := 0.0
    var near := PackedVector3Array()
    var ranges := spans.map(func(span: Array) -> Vector3:
        return Vector3(span[0] + (line.gap if span[3] else 0.0), span[1] + (line.gap if span[4] else 0.0), span[2]))
    for i in clouds.size():
        var into: Transform3D = line.at.affine_inverse() * frames[i]
        for p: Vector3 in clouds[i]:
            var q := into * p
            for part: Vector3 in ranges:
                if q.z > part.x and q.z < part.y:
                    middle += q.z
                    near.append(Vector3(q.x - AXIS.x, q.y - AXIS.y, part.z))
    var out := PackedFloat64Array()
    for step in STEPS:
        var angle := step * TAU / STEPS
        var along := Vector2(cos(angle), sin(angle))
        var across := along.orthogonal()
        var low := INF
        var high := -INF
        for q in near:
            var b := absf(q.x * across.x + q.y * across.y)
            if b < q.z:
                var a := q.x * along.x + q.y * along.y
                var half := sqrt(q.z * q.z - b * b)
                low = minf(low, a - half)
                high = maxf(high, a + half)
        if low > 0.0 or high < 0.0:
            return PackedFloat64Array() # どこかの向きで当たっていなければ、外にいる
        out.append(high)
    out.append(middle / near.size())
    return out

## 要所ごとの向きを、離す量が小さく、前後の要所と食い違わないように選ぶ
static func _path(needs: Array) -> PackedInt32Array:
    var costs := []
    var from := []
    for key in needs.size():
        var cost := PackedFloat64Array()
        var back := PackedInt32Array()
        for i in STEPS:
            var here: float = needs[key][i]
            var best := 0.0
            var by := i
            if key > 0:
                best = INF
                for j in STEPS:
                    var there: float = needs[key - 1][j]
                    var turn := TAU * (i - j) / STEPS
                    var moved := here * here + there * there - 2.0 * here * there * cos(turn)
                    var c: float = costs[key - 1][j] + moved * 4.0 + (1.0 - cos(turn)) * 1e-4
                    if c < best:
                        best = c
                        by = j
            cost.append(best + here * here)
            back.append(by)
        costs.append(cost)
        from.append(back)
    var way := PackedInt32Array()
    way.resize(needs.size())
    var last := needs.size() - 1
    for i in STEPS:
        if costs[last][i] < costs[last][way[last]]:
            way[last] = i
    for key in range(last, 0, -1):
        way[key - 1] = from[key][way[key]]
    return way
