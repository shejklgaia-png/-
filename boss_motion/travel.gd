extends RefCounted
## ボスの動作が決める移動。踏み込みや跳躍で機体がどれだけ進むかを、動作と同じGLBの中に書いてある。
## animations[].extras.travel = [[秒, 左, 上, 前(m), 左回り(度)], …]。モーションスタジオの travel と同じ並び。
## 足の置き場はこの道筋に合わせて作ってあるので、戦闘側がこの通りに進めれば足は滑らない。
const FPS := 60.0


static func read(state: GLTFState) -> Dictionary:
    var paths := {}
    for entry: Dictionary in state.json.get("animations", []):
        var rows: Array = entry.get("extras", {}).get("travel", [])
        if rows.size() < 2:
            continue
        var path := PackedFloat32Array()
        for row: Array in rows:
            path.append_array(PackedFloat32Array([row[0], row[1], row[3], deg_to_rad(row[4])]))
        paths[String(entry.name).trim_suffix("-loop")] = path
    return paths


## 動作の中のその時刻までに進んだ量。x 左、y 左回り(ラジアン)、z 前。
static func at(path: PackedFloat32Array, time: float) -> Vector3:
    var last := path.size() / 4 - 1
    if last < 0:
        return Vector3.ZERO
    if time <= path[0]:
        return Vector3(path[1], path[3], path[2])
    for i in range(1, last + 1):
        if time < path[i * 4]:
            var a := (i - 1) * 4
            var b := i * 4
            var u := (time - path[a]) / (path[b] - path[a])
            return Vector3(lerpf(path[a + 1], path[b + 1], u), lerpf(path[a + 3], path[b + 3], u), lerpf(path[a + 2], path[b + 2], u))
    return Vector3(path[last * 4 + 1], path[last * 4 + 3], path[last * 4 + 2])
