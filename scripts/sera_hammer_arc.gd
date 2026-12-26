extends "res://scripts/sera_wr05_arc.gd"
## ハンマーの軌跡。打撃面が実際に通った場所だけを、頭の幅の帯で残す。ヒットストップ中は止まる。
const Hits = preload("res://assets/hammer/poses.gd")
# 段ごとの、記録を始めるコマと消え終わるコマ
const BEGIN := [6.0, 9.0, 32.0]
const FINISH := [30.0, 36.0, 60.0]
# 帯の長さの上限(m)、幅(m)、明るさ
const REACH := [5.0, 5.6, 6.6]
const WIDE := [0.86, 0.86, 1.10]
const GAIN := [0.95, 0.95, 1.12]
# 振る面と直角に重ねる帯の、片側の幅(上の幅に対する割合)と明るさ
const ACROSS := [0.36, 0.36, 0.32]
const ACROSS_GAIN := 0.7
const KEEP := 9.0
const SMOOTH := 4

func draw_arc(stage: int, f: float, face: PackedVector3Array) -> void:
    if f < BEGIN[stage] or f >= FINISH[stage] or face.size() != 2:
        if visible or not times.is_empty():
            clear_arc()
        return
    if not times.is_empty() and f <= times[-1] + 0.0001:
        return
    tips.append(face[1])
    inward.append((face[0] - face[1]).normalized())
    times.append(f)
    while times.size() > 2 and times[1] < f - KEEP:
        tips.remove_at(0)
        inward.remove_at(0)
        times.remove_at(0)
    if times.size() < 2:
        return
    var peak := float(Hits.HIT[stage])
    var fade := 1.0 - smoothstep(peak + 4.0, FINISH[stage], f)
    var power: float = GAIN[stage] * smoothstep(BEGIN[stage], peak, f) * fade
    var reach: float = REACH[stage] * (0.6 + 0.4 * fade)
    var memory := maxf(0.001, minf(KEEP, f - BEGIN[stage]))
    # 新しいほうから順に、曲線でつないで帯にする
    var gone := 0.0
    var before: Array = []
    geo.clear_surfaces()
    geo.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
    for i in range(times.size() - 1, -1, -1):
        for k in (SMOOTH if i > 0 else 1):
            var mix := float(k) / SMOOTH
            var place := tips[i]
            var side := inward[i]
            var clock := times[i]
            if k > 0:
                place = tips[i].cubic_interpolate(tips[i - 1], tips[mini(i + 1, tips.size() - 1)], tips[maxi(i - 2, 0)], mix)
                side = inward[i].lerp(inward[i - 1], mix).normalized()
                clock = lerpf(times[i], times[i - 1], mix)
            if not before.is_empty():
                gone += place.distance_to(before[3])
            var u := clampf(1.0 - maxf((f - clock) / memory, gone / reach), 0.0, 1.0)
            var span: float = WIDE[stage] * (0.10 + 0.90 * pow(u, 0.6)) * (0.6 + 0.4 * fade)
            var edge := place - side * 0.16 * span
            var base := place + side * 0.84 * span
            var middle := place + side * 0.34 * span
            var across := Vector3.ZERO
            if not before.is_empty():
                _strip(before[0], before[1], before[2], edge, base, u, power)
                # 真後ろからは上の帯が横向きになって細く見えるので、振る面と直角にも槌の幅で重ねる
                across = side.cross(before[3] - place).normalized() * ACROSS[stage] * span
                var last: Vector3 = before[5] if before[5] != Vector3.ZERO else across
                for turn: float in [-1.0, 1.0]:
                    _strip(before[4] + last * turn, before[4], before[2], middle + across * turn, middle, u, power * ACROSS_GAIN)
            before = [edge, base, u, place, middle, across]
    geo.surface_end()
    visible = true

func _strip(edge_a: Vector3, base_a: Vector3, u_a: float, edge_b: Vector3, base_b: Vector3, u_b: float, power: float) -> void:
    _put(edge_a, u_a, 0.0, power)
    _put(base_a, u_a, 1.0, power)
    _put(edge_b, u_b, 0.0, power)
    _put(edge_b, u_b, 0.0, power)
    _put(base_a, u_a, 1.0, power)
    _put(base_b, u_b, 1.0, power)
