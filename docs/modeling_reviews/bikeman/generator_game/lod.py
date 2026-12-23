"""ゲーム用の組み直し。原本の形状関数を呼ぶ所はそのままに、角数と面取りの段数だけを下げる。"""
import math, lib
_t, _l, _a, _f, _s = lib.tube, lib.lathe, lib.add, lib.loft, lib.sring; _b = lib.ball
def tube_flat(name, pts, rad, mat, bone=None, side='C', n=8, m=8, wfn=None, flat=1.0, bevel=0, straight=False, **k):
    """rad: 数値 or f(t)。両端は丸めて閉じる。"""
    path = pts if straight else lib.catmull(pts, m)
    L = len(path); rf = rad if callable(rad) else (lambda t: rad)
    vs = []; fs = []; rows = []
    t0 = (path[1] - path[0]).normalized(); _, x, y = lib.basis(t0)
    for i, p in enumerate(path):
        t = (path[min(i + 1, L - 1)] - path[max(i - 1, 0)]).normalized()
        q = t0.rotation_difference(t); x = q @ x; y = q @ y; t0 = t
        r = rf(i / (L - 1)); row = []
        for j in range(n):
            a = 2 * math.pi * j / n; row.append(len(vs)); vs.append(p + (x * math.cos(a) + y * math.sin(a) * flat) * r)
        rows.append(row)
    for p, q in zip(rows, rows[1:]):
        for i in range(n): j = (i + 1) % n; fs.append((p[i], q[i], q[j], p[j]))
    for row, p, d in ((rows[0], path[0], path[0] - path[1]), (rows[-1], path[-1], path[-1] - path[-2])):
        fs.append(tuple(row))
    k.setdefault('smooth', 64); return lib.add(name, vs, fs, mat, bone, side, bevel=bevel, wfn=wfn, **k)

def tube(name, pts, rad, mat, bone=None, side='C', n=8, m=8, **k):
    r = max(rad(t / 8) for t in range(9)) if callable(rad) else rad
    thin = r < .045
    return tube_flat(name, pts, rad, mat, bone, side, n=4 if thin or k.get('wfn') else 5, m=m if k.get('straight') else min(m, len(pts) if thin else max(len(pts) - 1, 3) if k.get('wfn') else max(len(pts), 4)), **k)
def lathe(name, c, axis, prof, mat, bone, side='C', n=24, bevel=0, **k):
    r = max(p[0] for p in prof)
    if r < .07 and prof[0][0] < 1e-6 and prof[-1][0] < 1e-6: prof = [(0, prof[0][1]), (r, prof[0][1]), (r, prof[-1][1]), (0, prof[-1][1])]
    q = 16 if r > .35 else 12 if r > .22 else 10 if r > .13 else 8 if r > .06 else 6
    return _l(name, c, axis, prof, mat, bone, side, n=min(n, q), bevel=0, **k)
def add(name, verts, faces, mat, bone, side='C', bevel=0.012, seg=2, **k):
    vs = [tuple(v) for v in verts]; d = max(max(v[i] for v in vs) - min(v[i] for v in vs) for i in range(3))
    return _a(name, verts, faces, mat, bone, side, bevel=0 if d < BEVEL_MIN else bevel, seg=1, **k)
def ball(name, c, r, mat, bone, side='C', n=16, m=8, **k):
    return _b(name, c, r, mat, bone, side, n=8 if r < .12 else 10, m=4 if r < .12 else 6, **k)
def sring(c, ax, ay, a, b, n=16, p=2.0, rot=0):
    q = 10 if n >= 14 else 8 if n >= 10 else 6
    return _s(c, ax, ay, a, b, min(n, q), p, math.pi / 6 if q == 6 and rot else rot)
BEVEL_MIN = 9
def install():
    lib.tube, lib.lathe, lib.add, lib.ball, lib.sring = tube, lathe, add, ball, sring
    for f in (_t, _l, _f, lib.prism, lib.box, _b, lib.cyl): f.__globals__.update(tube=tube, lathe=lathe, add=add)
