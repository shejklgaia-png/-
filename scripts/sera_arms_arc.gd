extends "res://scripts/sera_claw_arc.gd"
## コンボセットの武器の軌跡。命中のコマの前後だけ、武器の先が通った場所へ帯を残す。
## 1つの動きに何度も命中があるので、命中ごとに新しい帯を始める。
const LEAD := 4.5
const TAIL := 6.0
# 腕の長刃は振りが大きいので、弧を長く引く
const SABRE_LEAD := 7.0
const SABRE_TAIL := 9.0
# 刃は標的の中を通る。弧が標的に隠れないように、見た目の位置は変えず、この長さだけカメラへ寄せる
const SABRE_FRONT := 1.2
# 帯の幅(m)：ツインブレード・ナックル・ポール・両手剣・刀・クロー・腕に作り付けの武器・腕の長刃
const SPAN := {"TWIN": 0.30, "FIST": 0.20, "POLE": 0.26, "GREAT": 0.52, "KATANA": 0.36, "CLAW": 0.12, "BUILT": 0.34, "SABRE": 0.80}
# 格闘腕：動きの名前の頭 → 帯の幅、命中の何コマ前から何コマ後まで引くか、色（芯・中・縁）
const PUNCH := {
    "BUD": [0.20, 3.5, 3.5, Color(1, 0.9, 0.97), Color(1, 0.35, 0.72), Color(0.95, 0.05, 0.45)],
    "CASK": [0.56, 8.0, 9.0, Color(0.92, 1, 0.99), Color(0.2, 0.86, 0.9), Color(1, 0.25, 0.62)],
    "PETAL": [0.46, 8.0, 10.0, Color(1, 0.92, 1), Color(0.78, 0.42, 1), Color(0.95, 0.2, 0.7)]}
var punch: Array = []
var clip := ""
var front := 0.0
var eye := Vector3.ZERO

func clear_arc() -> void:
    super.clear_arc()
    clip = ""

# sides：R・L・RL=左右、H=刃先、T=突き、E=両端、S=鞘、P=柄(帯なし)。lines は tip_lines() の[根元, 先端]の並び
func draw_edges(label: String, info: Dictionary, style: String, f: float, lines: Dictionary) -> void:
    if label != clip:
        # 続けて出した前の動きの帯は、残りの寿命だけ見せる
        for key: String in tracks.keys():
            var kept: Array = tracks[key]
            tracks.erase(key)
            if key.begins_with("-") or last < 0.0:
                continue
            for row: Array in kept:
                row[2] = float(row[2]) - last
            tracks["-" + key] = kept
        clip = label
        last = -1.0
    if f <= last + 0.0001:
        return
    last = f
    if label.trim_prefix("Claw_0_").begins_with("SCYTHE"):
        style = "SABRE"
    _tint(PUNCH.get(label.trim_prefix("Claw_0_").get_slice("_", 0), []))
    front = SABRE_FRONT if style == "SABRE" else 0.0
    var camera := get_viewport().get_camera_3d()
    if camera != null:
        eye = camera.global_position
    for i in (info.hits as Array).size():
        var hit := float(info.hits[i])
        var sides := str(info.sides[i])
        # 突きは、伸びる所だけを引く
        # 高速の連打では、同じ手の前後の振りとの真ん中で帯を区切る（振り返しの角を引かない）
        var lead := 2.0 if sides == "T" else SABRE_LEAD if style == "SABRE" else LEAD
        var tail := 3.0 if sides == "T" else SABRE_TAIL if style == "SABRE" else TAIL
        if not punch.is_empty():
            lead = punch[1]
            tail = punch[2]
        for j in (info.hits as Array).size():
            if j != i and (str(info.sides[j]).contains(sides) or sides.contains(str(info.sides[j]))):
                var gap := float(info.hits[j]) - hit
                if gap < 0.0:
                    lead = minf(lead, -gap * 0.5)
                elif gap > 0.0:
                    tail = minf(tail, gap * 0.5)
        if f < hit - lead or f > hit + tail:
            continue
        for side: String in ["R", "L"]:
            var points: PackedVector3Array = lines.get(side, PackedVector3Array())
            if points.size() < 2 or (sides in ["R", "L"] and side != sides):
                continue
            if sides == "P":
                continue
            for k in range(2 if sides == "S" else 0, 2 if sides in ["H", "T"] else points.size() - 1, 2):
                var key := "%s%d_%d" % [side, k, i]
                if not tracks.has(key):
                    tracks[key] = []
                tracks[key].append([points[k + 1], (points[k] - points[k + 1]).normalized(), f])
    var drawn := false
    geo.clear_surfaces()
    for key: String in tracks.keys():
        var track: Array = tracks[key]
        while not track.is_empty() and float(track[0][2]) < f - LIFE:
            track.pop_front()
        if track.is_empty():
            tracks.erase(key)
            continue
        if track.size() < 2:
            continue
        if not drawn:
            geo.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
            drawn = true
        var fade := 1.0 - smoothstep(0.0, LIFE, f - float(track[-1][2]))
        _ribbon(track, f, float(SPAN[style] if punch.is_empty() else punch[0]) * (0.55 + 0.45 * fade), 0.95 * fade)
    if drawn:
        geo.surface_end()
    visible = drawn

# 格闘腕だけ、帯の色を機体の色にする
func _tint(row: Array) -> void:
    if row == punch:
        return
    punch = row
    material.shader = preload("res://assets/wr05/trail.gdshader") if row.is_empty() else preload("res://assets/arms/energy_trail.gdshader")
    if not row.is_empty():
        for i in 3:
            material.set_shader_parameter(["core", "mid", "rim"][i], row[3 + i])

func _put(p: Vector3, u: float, v: float, power: float) -> void:
    super._put(p + (eye - p).limit_length(front) if front > 0.0 else p, u, v, power)
