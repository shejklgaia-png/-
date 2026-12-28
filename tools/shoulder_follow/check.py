"""battle.gd / film.gd の記録から、肩が上腕に従っているか、1コマの跳ねが無いかを一覧にする。
使い方: python3 check.py 記録.json [前の版の記録.json]   （numpy が要る）
ずれ = 腕を下げた時の肩当ての向きが上腕の振れに付いていった先と、実際の上腕の向きの差(度)。
跳ね = 動きの速さが1コマだけ変わって戻る量(cm)。逃げ = 腕の動きの1.5倍を超えて肩当てだけが動いた量(cm/コマ)。"""
import json, sys
import numpy as np

HANG = np.array([0.34, -0.94, 0.0]) / np.hypot(0.34, 0.94)
LEVER = np.array([[0.12, 0.1, 0], [0.12, -0.15, 0], [0, 0.1, 0.12], [0, 0.1, -0.12]])


def turn(q):
    x, y, z, w = np.moveaxis(q, -1, 0)
    return np.stack([np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], -1),
                     np.stack([2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], -1),
                     np.stack([2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1)], -2)


def points(rows, at):
    return (rows[:, None, at:at + 3] + np.einsum("tij,kj->tki", turn(rows[:, at + 3:at + 7]), LEVER)) * 100


def hop(p):
    """速さが1コマで変わり、次のコマで戻る量"""
    out = np.zeros(len(p))
    a = p[2:] - 2 * p[1:-1] + p[:-2]
    if len(a) > 1:
        n = np.linalg.norm(a, axis=-1)
        back = (a[:-1] * a[1:]).sum(-1) < -0.3 * n[:-1] * n[1:]
        out[1:len(a)] = np.where(back, np.minimum(n[:-1], n[1:]), 0).max(1)
    return out


def speed(p):
    return np.r_[0, np.linalg.norm(np.diff(p, axis=0), axis=-1).max(1)] if len(p) > 1 else np.zeros(len(p))


def read(path):
    data = json.load(open(path))
    world = data.pop("_world", {})
    table = {}
    for kit, log in data.items():
        for clip, rows in log.items():
            rows = np.array(rows, float)
            for side, at, out in (("左", 7, -1.0), ("右", 21, 1.0)):
                if kit == "film" and side == "左":
                    continue
                hang = HANG * [out, 1, 1]
                arm = turn(rows[:, at + 10:at + 14])[:, :, 0] * out
                pad = turn(rows[:, at + 3:at + 7]) @ hang
                miss = np.degrees(np.arccos(np.clip((arm * pad).sum(1), -1, 1)))
                p, u = points(rows, at), points(rows, at + 7)
                away = np.maximum(0, speed(p) - 1.5 * speed(u))
                table[(kit, clip, side)] = (np.median(miss), miss.max(), max(0, (hop(p) - hop(u)).max()), away.max())
    return table, world


def main():
    table, world = read(sys.argv[1])
    before = read(sys.argv[2])[0] if len(sys.argv) > 2 else {}
    print("組 / 動き / 側: ずれ中央 最大(度) | 跳ね 逃げ(cm)" + ("  ← 前の版" if before else ""))
    for key, row in sorted(table.items(), key=lambda x: -x[1][1]):
        old = "   ← %.0f %.0f | %.1f %.1f" % before[key] if key in before else ""
        print(" / ".join(key), ": %.0f %.0f | %.1f %.1f" % row, old)
    hits = []
    for cut, w in world.items():
        rows = np.array(w["rows"], float)
        for i, name in enumerate(w["names"]):
            h = hop(points(rows, i * 7))
            hits += [(h[t], w["start"] + t / 60, cut, name) for t in np.flatnonzero(h > 1.5)]
    if world:
        print("\n1コマの跳ね 1.5cm超（走りの着地、ぶつかる瞬間、落ちた物は、止め絵で見て分ける）")
        for size, at, cut, name in sorted(hits, reverse=True)[:60]:
            print("%7.2f秒 %s %s %.1fcm" % (at, cut, name, size))


main()
