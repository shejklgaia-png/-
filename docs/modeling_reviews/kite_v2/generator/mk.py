"""技をGLBに足す: python3 mk.py 元.glb 出力.glb [動作名,...]"""
import bpy, sys, json, struct, time
import rig, clips, acts, moves
from mathutils import Vector as V
U = 3.6 / 578
def series(frames):
    D = {}
    for n in rig.ORDER:
        P, Qs, Z, prev = [], [], [], None
        for L in frames:
            p, r = L[n]; r, s = rig.split(r); q = r.to_quaternion(); Z.append(s)
            if prev is not None and q.dot(prev) < 0: q.negate()
            prev = q; P.append(p * U); Qs.append(q)
        D[n] = (P[:1] if all((x - P[0]).length < 1e-6 for x in P) else P, Qs[:1] if all(abs(x.dot(Qs[0])) > 1 - 1e-10 for x in Qs) else Qs, (Z[:1] if all(abs(x - Z[0]) < 1e-7 for x in Z) else Z) if n in rig.SCALED else None)
    return D
def embed(src, dst, items, drop=()):
    """items: [(名前, フレーム, extras)]"""
    b = open(src, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); bin_ = bytearray(b[28 + n:]); ix = {k['name']: i for i, k in enumerate(j['nodes'])}
    def acc(vals, typ, mm=False):
        w = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[typ]
        while len(bin_) % 4: bin_.append(0)
        d = struct.pack('<%df' % len(vals), *vals); j['bufferViews'].append(dict(buffer=0, byteOffset=len(bin_), byteLength=len(d))); bin_.extend(d)
        a = dict(bufferView=len(j['bufferViews']) - 1, componentType=5126, count=len(vals) // w, type=typ)
        if mm: v = struct.unpack('<%df' % len(vals), d); a['min'], a['max'] = [min(v)], [max(v)]
        j['accessors'].append(a); return len(j['accessors']) - 1
    names = {x[0] for x in items}; j['animations'] = [a for a in j.get('animations', []) if a['name'] not in names and a['name'] not in drop]
    for name, fr, ex in items:
        D = series(fr); t = acc([f / 30 for f in range(len(fr))], 'SCALAR', True); t1 = acc([0.], 'SCALAR', True); S_, C = [], []
        for k, (P, Q, Z) in D.items():
            for path, A, typ, f in (('translation', P, 'VEC3', lambda v: (v.x, v.z, -v.y)), ('rotation', Q, 'VEC4', lambda q: (q.x, q.z, -q.y, q.w)), ('scale', Z, 'VEC3', lambda s: (s, s, s))):
                if A is None: continue
                S_.append(dict(input=t if len(A) > 1 else t1, output=acc([x for v in A for x in f(v)], typ), interpolation='LINEAR')); C.append(dict(sampler=len(S_) - 1, target=dict(node=ix[k], path=path)))
        j['animations'].append(dict(name=name, samplers=S_, channels=C, **({'extras': ex} if ex else {})))
    while len(bin_) % 4: bin_.append(0)
    j['buffers'][0]['byteLength'] = len(bin_); J = json.dumps(j, separators=(',', ':'), ensure_ascii=False).encode(); J += b' ' * (-len(J) % 4)
    open(dst, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(J) + len(bin_)) + struct.pack('<I4s', len(J), b'JSON') + J + struct.pack('<I4s', len(bin_), b'BIN\0') + bin_)
def baked(names=None): return [(n, acts.act(n, p), None) for n, p in moves.M.items() if not names or n in names]
def check(items):
    """床へのめり込み・足の届き・1コマの最大の回り"""
    import numpy as np, math
    C = {n: np.array([(v.co.x * (-1 if rig.PART[n][1] else 1), v.co.y, v.co.z) for v in rig.PART[n][0].bm.verts]) for n in rig.ORDER if rig.PART[n]}
    for name, fr, _ in items:
        lo = []
        for i, L in enumerate(fr):
            w = rig.world(L); z = min(((np.array(w[n][1]) @ c.T).T[:, 2].min() + w[n][0].z, n) for n, c in C.items()); lo.append((z[0] * U * 100, z[1], round(i / 30, 2)))
        st = max((2 * math.degrees(math.acos(min(1, abs(a[n][1].normalized().to_quaternion().dot(b[n][1].normalized().to_quaternion()))))), n, round(i / 30, 2)) for i, (a, b) in enumerate(zip(fr, fr[1:])) for n in rig.ORDER)
        e = max((a[0] - b[0]).length + 99 * (1 - abs(a[1].normalized().to_quaternion().dot(b[1].normalized().to_quaternion()))) for a, b in ((fr[0][n], fr[-1][n]) for n in rig.ORDER)); bad = [x for x in lo if x[0] < -2]
        print(f'{name} {(len(fr)-1)/30:.2f}秒 床 {min(lo)[0]:.1f}cm {min(lo)[1:]}  沈むコマ {len(bad)} {bad[:1]}{bad[-1:]}  届かず {clips.MISS.get(name,0)*U*100:.1f}cm  回り {st[0]:.0f}度 {st[1:]}  始終差 {e:.4f}')
if __name__ == '__main__':
    t = time.time(); it = baked(sys.argv[3].split(',') if len(sys.argv) > 3 else None); embed(sys.argv[1], sys.argv[2], it); check(it); print('%.1f秒' % (time.time() - t))
