extends RefCounted
## Shared numeric contract. Motion Lab reads the literal RATE_POINTS and REFERENCE_SPEED.
## REFERENCE_SPEED は走りの動きを作った時の速さ。今の標準の速さ(4.875、sera_part_stats.gd)はその1.2倍。
const REFERENCE_SPEED: float = 4.0625
const RATE_POINTS = [[0.5, 0.75], [0.8, 0.9], [1.0, 1.0], [1.2, 1.08], [1.4, 1.16], [1.6, 1.24]]

static func ratio_for(speed: float) -> float:
    return clampf(speed / REFERENCE_SPEED, 0.5, 1.6)

static func cadence(ratio: float) -> float:
    var r: float = clampf(ratio, 0.5, 1.6)
    for i in range(1, RATE_POINTS.size()):
        var a: Array = RATE_POINTS[i - 1]
        var b: Array = RATE_POINTS[i]
        if r <= float(b[0]):
            return lerpf(float(a[1]), float(b[1]), (r - float(a[0])) / (float(b[0]) - float(a[0])))
    return float(RATE_POINTS[-1][1])

static func stride(ratio: float) -> float:
    return clampf(ratio, 0.5, 1.6) / cadence(ratio)
