"""KITE造形用の小さなメッシュキット。単位u = 原画(人型シート)の1px。
座標: x=機体の左(+), y=後ろ(+), z=上(+)。正面は -Y (GLBでは +Z)。"""
import bmesh, bpy, math, planar
from mathutils import Vector as V, Matrix as M
from mathutils.bvhtree import BVHTree

MATS = ['Armor', 'ArmorShade', 'Frame', 'FrameMid', 'Photon', 'Halo', 'Line']
SEAMS = False                    # ゲームの線は部品の境目だけ。面に貼る細線はゲーム解像度で途切れるので使わない
S0 = 105.0                       # 原画側面図の s=0(機首)から胴中心まで

def W(l, s, z):                  # (横, 前からの距離, 高さ) -> 機体座標
    return V((l, s - S0, z))

class Part:
    def __init__(self, name, origin=(0, 0, 0)):
        self.name, self.o = name, V(origin)
        self.bm = bmesh.new()
    # ---- 基本
    def _v(self, p): return self.bm.verts.new(V(p) - self.o)
    def _f(self, vs, mat):
        u = []
        for v in vs:
            if v not in u: u.append(v)
        if len(u) < 3: return None
        try: f = self.bm.faces.new(u)
        except ValueError: return None
        f.material_index = MATS.index(mat); f.smooth = False
        return f
    # ---- 折れ板の面網 (rows x cols)。外面+厚み+縁の面取り
    def net(self, P, mat='Armor', th=4, cyc=False, skip=(), ref=None, dirv=None, bevel=.9, inner='Frame', recess=()):
        bm = self.bm; R, C = len(P), len(P[0]); cc = C if cyc else C - 1
        cells = {(i, j) for i in range(R - 1) for j in range(cc)} - set(skip)
        pts = {}
        for i in range(R):
            for j in range(C):
                if P[i][j] is not None: pts[i, j] = V(P[i][j]) - self.o
        def quad(i, j): return [k for k in ((i, j), (i, (j + 1) % C), (i + 1, (j + 1) % C), (i + 1, j)) if k in pts]
        cells = {c for c in cells if len(quad(*c)) > 2}       # 点が一つ欠けた升は三角面、二つ以上なら面を張らない
        def fn(q):
            if len(q) == 3: a, b, c = (pts[k] for k in q); return (b - a).cross(c - a)
            a, b, c, d = (pts[k] for k in q); return (c - a).cross(d - b)
        score = 0
        for c in cells:
            q = quad(*c); n = fn(q); m = sum((pts[k] for k in q), V()) / len(q)
            score += n.dot((m - (V(ref) - self.o)) if ref is not None else V(dirv))
        flip = score < 0
        nrm = {}
        for c in cells:
            q = quad(*c); n = fn(q) * (-1 if flip else 1)
            for k in q: nrm[k] = nrm.get(k, V()) + n
        # 同一点の頂点は法線を共有させ、尖端で割れないようにする
        key = lambda p: (round(p.x, 2), round(p.y, 2), round(p.z, 2))
        acc = {}
        for k in nrm: acc[key(pts[k])] = acc.get(key(pts[k]), V()) + nrm[k]
        ov, iv = {}, {}
        span = [0 if cyc else max([(pts[i, j] - pts[i, m]).length for j in range(C) for m in range(j) if (i, j) in pts and (i, m) in pts] or [0]) for i in range(R)]
        for k in nrm:
            tk = th if cyc else min(th, .3 * span[k[0]] + .05)     # 尖った先端では板厚を絞る
            h = key(pts[k])
            if h not in ov:
                n = acc[h].normalized() if acc[h].length > 1e-6 else V((0, 0, 1))
                ov[h] = bm.verts.new(pts[k]); iv[h] = bm.verts.new(pts[k] - n * tk)
        vo = {k: ov[key(pts[k])] for k in nrm}; vi = {k: iv[key(pts[k])] for k in nrm}
        cnt, out = {}, {}
        for c in cells:
            q = quad(*c); q = q[::-1] if flip else q
            f = self._f([vo[k] for k in q], mat); out[c] = f
            self._f([vi[k] for k in q[::-1]], inner)
            for a, b in zip(q, q[1:] + q[:1]):
                va, vb = vo[a], vo[b]
                if va is vb: continue
                cnt.setdefault(frozenset((va, vb)), []).append((a, b))
        rim = []
        for e, l in cnt.items():
            if len(l) == 1:
                a, b = l[0]
                self._f([vo[b], vo[a], vi[a], vi[b]], mat)
                rim.append(bm.edges.get((vo[a], vo[b])))
        for cs, w, d, m2 in recess:
            self.recess([out[c] for c in cs if out.get(c)], w, d, m2)
        rim = [e for e in rim if e and e.is_valid]
        if bevel and rim:
            bmesh.ops.bevel(bm, geom=rim, offset=bevel, segments=1, affect='EDGES', profile=.5, clamp_overlap=True, material=-1)
        return out
    # ---- くぼみ。中に発光面を置ける
    def recess(self, faces, w=2, d=3, mat='Frame', light=None):
        bm = self.bm; faces = [f for f in faces if f and f.is_valid]
        if not faces: return
        bmesh.ops.inset_region(bm, faces=faces, thickness=w, depth=0, use_even_offset=True, use_boundary=True)
        r = bmesh.ops.inset_region(bm, faces=faces, thickness=.25, depth=-d, use_even_offset=True, use_boundary=True)
        for f in r['faces'] + faces: f.material_index = MATS.index(mat)
        if light:
            bmesh.ops.inset_region(bm, faces=faces, thickness=light, depth=0, use_even_offset=True, use_boundary=True)
            bmesh.ops.inset_region(bm, faces=faces, thickness=.05, depth=min(d * .5, 1.5), use_even_offset=True, use_boundary=True)
            for f in faces: f.material_index = MATS.index('Photon')
    # ---- 断面を連ねた立体
    def loft(self, rings, mat='Frame', caps=(True, True), mats=None, bevel=0, ngon=False):
        bm = self.bm; n = len(rings[0])
        vs = [[self._v(p) for p in r] for r in rings]
        ctr = [sum((V(p) for p in r), V()) / n - self.o for r in rings]
        out = {}
        score = 0
        for i in range(len(rings) - 1):
            for j in range(n):
                a, b, c, d = (vs[i][j].co, vs[i][(j + 1) % n].co, vs[i + 1][(j + 1) % n].co, vs[i + 1][j].co)
                score += (c - a).cross(d - b).dot((a + b + c + d) / 4 - (ctr[i] + ctr[i + 1]) / 2)
        fl = score < 0
        for i in range(len(rings) - 1):
            for j in range(n):
                q = [vs[i][j], vs[i][(j + 1) % n], vs[i + 1][(j + 1) % n], vs[i + 1][j]]
                m = mats[i] if mats and isinstance(mats[i], str) else (mats[i][j] if mats and mats[i] else mat)
                out[i, j] = self._f(q[::-1] if fl else q, m)
        for e, k in ((0, caps[0]), (-1, caps[1])):
            if not k: continue
            r = vs[e]; m = mat if k is True else k
            rev = (e == 0) != fl
            if ngon:                      # くぼみのある断面は、三角形に割って塞ぐ
                f = self._f(r[::-1] if rev else r, m); f.normal_update(); bmesh.ops.triangulate(bm, faces=[f], ngon_method='EAR_CLIP'); continue
            for a in range((n - 1) // 2):
                q = [r[a], r[a + 1], r[n - 2 - a], r[n - 1 - a]] if a + 1 < n - 2 - a else [r[a], r[a + 1], r[n - 1 - a]]
                self._f(q[::-1] if rev else q, m)
        return out
    def box(self, c, s, mat='Frame', top=1.0, R=None):
        c = V(c); x, y, z = (k / 2 for k in s); R = R or M.Identity(3)
        r = lambda k, h: [c + R @ V((a * x * k, b * y * k, h)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.loft([r(1, -z), r(top, z)], mat)
    def cyl(self, c, axis, r, h, mat='Frame', n=12, prof=None):
        """prof: [(軸方向-1..1, 半径倍率, 材質)...]"""
        c, a = V(c), V(axis).normalized()
        u = a.orthogonal().normalized(); w = a.cross(u)
        prof = prof or [(-1, .86, mat), (-.8, 1, mat), (.8, 1, mat), (1, .86, mat)]
        rings = [[c + a * (t * h) + (u * math.cos(2 * math.pi * (k + .5) / n) + w * math.sin(2 * math.pi * (k + .5) / n)) * r * q for k in range(n)] for t, q, _ in prof]
        self.loft(rings, mat, mats=[p[2] for p in prof[1:]], caps=(prof[0][2], prof[-1][2]))
    # ---- 継ぎ目の細線。原画の線だけを、向きdへ投影して外板に貼る
    def seam(self, pts, d, w=.55, lift=.13):
        if not SEAMS: return
        bm = self.bm; bm.normal_update(); bm.faces.ensure_lookup_table(); B = BVHTree.FromBMesh(bm); d = V(d).normalized()
        P = [V(p) - self.o for p in pts]; hit = lambda q: B.ray_cast(q - d * 300, d)
        out = []
        for a, b in zip(P, P[1:]):
            n = max(2, int((b - a).length / 3)); last = None
            for i in range(n + 1):
                q = a.lerp(b, i / n); h = hit(q)
                if last and h[0] is not None and last[1][0] is not None and h[2] != last[1][2]:      # 面が変わる所を二分法で探し、折れ目の両側に点を置く
                    u, v = last[0], q; hu, hv = last[1], h
                    for _ in range(14):
                        c = (u + v) / 2; hc = hit(c)
                        if hc[0] is None: break
                        if hc[2] == hu[2]: u, hu = c, hc
                        else: v, hv = c, hc
                    out += [hu, hv]
                out.append(h); last = (q, h)
        run = []
        def flush():
            r = [x for i, x in enumerate(run) if i == 0 or (x[0] - run[i - 1][0]).length > .06]
            if len(r) > 1:
                L = []
                for i, h in enumerate(r):
                    t = (r[min(i + 1, len(r) - 1)][0] - r[max(i - 1, 0)][0]).normalized(); s = h[1].cross(t).normalized() * w / 2; o = h[0] + h[1] * lift; L.append((bm.verts.new(o + s), bm.verts.new(o - s), h[1]))
                for (a, b, n), (c, e, _) in zip(L, L[1:]):
                    f = self._f([a, b, e, c], 'Line')
                    if f:
                        f.normal_update()
                        if f.normal.dot(n) < 0: f.normal_flip()
            run.clear()
        for h in out:
            if h[0] is None or (run and (h[0] - run[-1][0]).length > 7): flush()
            if h[0] is not None: run.append(h)
        flush()
    # ---- 仕上げ
    def obj(self, scale, mirror=False):
        me = bpy.data.meshes.new(self.name)
        bm = self.bm.copy()
        L = MATS.index('Line'); body = [v for v in bm.verts if not v.link_faces or v.link_faces[0].material_index != L]
        bmesh.ops.remove_doubles(bm, verts=body, dist=.02)
        bmesh.ops.dissolve_degenerate(bm, edges=[e for e in bm.edges if not e.link_faces or e.link_faces[0].material_index != L], dist=.01)
        planar.flatten(bm, self.name, (MATS.index('Armor'), MATS.index('ArmorShade')))
        for v in bm.verts:
            if mirror: v.co.x = -v.co.x
            v.co *= scale
        if mirror: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        # ねじれた四角面は外へ膨らむ側の対角線で割る(左右で同じ割れ方になる)
        bm.normal_update(); bm.verts.index_update(); F, mi = [], []
        for f in bm.faces:
            v = list(f.verts)
            if len(v) == 4:
                p = [q.co for q in v]; tn = lambda i, j, k: (p[j] - p[i]).cross(p[k] - p[i])
                A, B = [tn(0, 1, 2), tn(0, 2, 3)], [tn(1, 2, 3), tn(1, 3, 0)]
                good = lambda t: min(n.dot(f.normal) / (n.length + 1e-12) for n in t)      # 裏返る割り方を避ける
                out_ = ((p[0] + p[2]) - (p[1] + p[3])).dot(f.normal)
                ga, gb = good(A), good(B)
                if (gb > ga) if min(ga, gb) <= .05 else (out_ < -1e-7): v = v[1:] + v[:1]
            F.append([q.index for q in v]); mi.append(f.material_index)
        me.from_pydata([v.co[:] for v in bm.verts], [], F); me.polygons.foreach_set('material_index', mi)
        me.polygons.foreach_set('use_smooth', [False] * len(F)); me.update(); bm.free()
        for m in MATS: me.materials.append(bpy.data.materials[m])
        return me

def half(cols):                  # [中心, ..., 外] -> 左右対称の列
    return [V((-p[0], p[1], p[2])) for p in cols[:0:-1]] + [V(p) for p in cols]
def lerp(a, b, t): return a + (b - a) * t
def poly(x, pts):
    if x <= pts[0][0]: return pts[0][1]
    for (a, b), (c, d) in zip(pts, pts[1:]):
        if x <= c: return lerp(b, d, (x - a) / (c - a))
    return pts[-1][1]
def basis(d, x=V((1, 0, 0))):    # -Z が d を向く肢の座標系
    z = -V(d).normalized(); x = (x - z * x.dot(z)).normalized()
    return M((x, z.cross(x), z)).transposed()
