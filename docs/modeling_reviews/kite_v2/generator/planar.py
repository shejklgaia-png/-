"""装甲の面そろえ。ゲームは実面法線のフラット陰影なので、平らに近い隣の面どうしを本当の一枚の平面へ寄せ、細かい濃淡の割れを無くす。"""
import bmesh, math, heapq, numpy as np
ON, ANG, DEV, MAXD = True, 24.0, 1.15, 1.9      # まとめる角度(度)、平面からのずれの上限(u)、頂点を動かす上限(u)
STAT = {}
def _split(bm, F, a):
    """ねじれの強い四角面は先に三角へ割る"""
    for f in F:
        v = list(f.verts)
        if len(v) != 4: continue
        p = [q.co for q in v]; tn = lambda i, j, k: (p[j] - p[i]).cross(p[k] - p[i])
        A, B = [tn(0, 1, 2), tn(0, 2, 3)], [tn(1, 2, 3), tn(1, 3, 0)]
        if min(x.length for x in A + B) < 1e-9: continue
        if min(math.degrees(A[0].angle(A[1])), math.degrees(B[0].angle(B[1]))) < a: continue
        f.normal_update(); good = lambda t: min(n.dot(f.normal) / (n.length + 1e-12) for n in t); ga, gb = good(A), good(B)
        out = ((p[0] + p[2]) - (p[1] + p[3])).dot(f.normal); i = 1 if ((gb > ga) if min(ga, gb) <= .05 else out < -1e-7) else 0
        bmesh.utils.face_split(f, v[i], v[i + 2])
PER = {'Collar': (18, .5, .5), 'Shin_L': (28, 1.5), 'Flap_L': (30, 2.2), 'Thigh_L': (30, 1.7), 'Hood': (26, 1.5), 'Skirt_L': (28, 1.6), 'Forearm_L': (28, 1.4)}      # 部品ごとの (角度, ずれ, 頂点の移動上限)
def flatten(bm, name, mats):
    ang, dev, maxd = (PER.get(name, (ANG, DEV)) + (MAXD,))[:3]
    if not ON: return
    _split(bm, [f for f in bm.faces if f.material_index in mats], 16.)
    bm.normal_update(); bm.verts.index_update(); bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()
    P0 = np.array([v.co[:] for v in bm.verts]); F = [f for f in bm.faces if f.material_index in mats]
    if not F: return
    bm.faces.index_update(); ix = {f.index: i for i, f in enumerate(F)}
    vs = [[v.index for v in f.verts] for f in F]; ar = np.array([f.calc_area() for f in F]); nn = np.array([f.normal[:] for f in F]); cx = np.array([f.calc_center_median()[:] for f in F])
    key = lambda p: tuple(np.round(p / .02).astype(int))
    # 左右対称の部品は、片側で決めた面の分け方を反対側へ写す
    g = {}
    for i, p in enumerate(P0): g.setdefault(key(p), i)
    def find(p):
        k = key(p)
        for a in (0, -1, 1):
            for b in (0, -1, 1):
                for c in (0, -1, 1):
                    j = g.get((k[0] + a, k[1] + b, k[2] + c))
                    if j is not None and np.abs(P0[j] - p).max() < .03: return j
    mv = [find(p * (-1, 1, 1)) for p in P0]; sym = sum(m is None for m in mv) == 0
    mf = None
    if sym:
        fk = {frozenset(v): i for i, v in enumerate(vs)}; mf = [fk.get(frozenset(mv[x] for x in v)) for v in vs]; sym = all(m is not None for m in mf)
    side = [(not sym) or cx[i][0] >= -1e-4 for i in range(len(F))]
    R = {i: dict(f=[i], n=nn[i] * ar[i], v=set(vs[i])) for i in range(len(F)) if side[i]}; own = {i: i for i in R}; adj = {i: set() for i in R}
    for f in F:
        i = ix[f.index]
        for e in f.edges:
            for h in e.link_faces:
                j = ix.get(h.index)
                if j is not None and j != i and i in R and j in R and h.material_index == f.material_index: adj[i].add(j); adj[j].add(i)
    def cost(a, b):
        A, B = R[a], R[b]; na, nb = A['n'], B['n']; la, lb = np.linalg.norm(na), np.linalg.norm(nb)
        if la < 1e-9 or lb < 1e-9: return 0.
        an = math.degrees(math.acos(max(-1, min(1, na @ nb / la / lb))))
        if an > ang: return None
        n = na + nb; n = n / np.linalg.norm(n); fs = A['f'] + B['f']
        if any(nn[k] @ n < math.cos(math.radians(ang)) for k in fs if ar[k] > .5): return None
        d = P0[list(A['v'] | B['v'])] @ n; w = (d.max() - d.min()) / 2
        return None if w > dev else an / ang + w / dev
    H = []; ver = {i: 0 for i in R}
    def push(a, b):
        c = cost(a, b)
        if c is not None: heapq.heappush(H, (c, min(a, b), max(a, b), ver[a] if a < b else ver[b], ver[b] if a < b else ver[a]))
    for a in adj:
        for b in adj[a]:
            if a < b: push(a, b)
    while H:
        c, a, b, va, vb = heapq.heappop(H)
        if a not in R or b not in R or ver[a] != va or ver[b] != vb: continue
        R[a]['f'] += R[b]['f']; R[a]['n'] = R[a]['n'] + R[b]['n']; R[a]['v'] |= R[b]['v']; del R[b]; ver[a] += 1
        nb = (adj.pop(b) | adj[a]) - {a, b}
        for x in nb: adj[x].discard(b); adj[x].add(a)
        adj[a] = nb
        for x in nb: push(a, x)
    regs = [r['f'] for r in R.values()]
    if sym:
        out = []
        for r in regs:
            m = [mf[i] for i in r]; n = sum(nn[i] * ar[i] for i in r); n = n / (np.linalg.norm(n) + 1e-12); touch = set(x for i in r for x in vs[i]) & set(x for i in m for x in vs[i])
            if set(m) == set(r): out.append(r)
            elif len(touch) > 1 and math.degrees(2 * math.asin(min(1, abs(n[0])))) < 9: out.append(sorted(set(r) | set(m)))
            else: out += [r, m]
        regs = out
    # 各頂点を、属する平面すべてに乗る位置へ寄せる
    regs = [(np.array(sorted({x for i in r for x in vs[i]})), sum(ar[i] for i in r), r) for r in regs]
    P = P0.copy(); mu = .004
    def normal(poly): 
        q = P[poly]; n = np.zeros(3)
        for i in range(1, len(q) - 1): n += np.cross(q[i] - q[0], q[i + 1] - q[0])
        return n
    allf = []; S_ = np.ones(len(P))
    for f in bm.faces:
        poly = [v.index for v in f.verts]; n = normal(poly); l = np.linalg.norm(n)
        if l > 1e-6: allf.append((poly, n / l, .72 if f.material_index in mats else .5))
    for it in range(60):
        A = np.tile(np.eye(3) * mu, (len(P), 1, 1)); b = P0 * mu
        for v, w, r in regs:
            n = sum(normal(vs[i]) for i in r); l = np.linalg.norm(n)
            if l < 1e-9: continue
            n = n / l; k = min(1., .15 + w / 60); d = (P[v] @ n).mean() if it else (P0[v] @ n).mean(); A[v] += np.outer(n, n) * k; b[v] += n * (d * k)
        Q = np.linalg.solve(A, b[..., None])[..., 0]; D = Q - P0; L = np.linalg.norm(D, axis=1); D *= (np.minimum(1, maxd / np.maximum(L, 1e-9)) * S_)[:, None]
        if sym: D = (D + D[mv] * (-1, 1, 1)) / 2
        if it % 5 == 4 or it == 59:                    # 向きが大きく変わる面の頂点は、動かす量を減らして裏返りを防ぐ
            for _ in range(12):
                P = P0 + D; hot = set()
                for poly, n0, lim in allf:
                    n = normal(poly); l = np.linalg.norm(n)
                    if l < 1e-6 or n @ n0 < lim * l: hot.update(poly)
                if not hot: break
                if sym: hot |= {mv[x] for x in hot}
                h = list(hot); D[h] *= .6; S_[h] *= .6
            D *= 1
        P = P0 + D
    e = 0.; bad = 0
    for v, w, r in regs:
        n = sum(normal(vs[i]) for i in r); n = n / (np.linalg.norm(n) + 1e-12)
        for i in r:
            m = normal(vs[i]); l = np.linalg.norm(m)
            if l > 2: a = math.degrees(math.acos(max(-1, min(1, m @ n / l)))); e = max(e, a); bad += a > 4
    used = {x for v in vs for x in v}
    for v in bm.verts:
        if v.index in used: v.co = P[v.index]
    bm.normal_update()
    STAT[name] = dict(faces=len(F), planes=len(regs), move=round(float(np.linalg.norm(P - P0, axis=1).max()), 2), resid=round(e, 1), bad=bad, sym=sym)
