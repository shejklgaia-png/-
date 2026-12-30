"""翼が折れた後に肩を支えて見せる「翼の付け根」(Stump_L / Stump_R)を KITE.glb へ足す。何度実行しても同じ結果になる。
python3 tools/kite/stump.py kite_gate/KITE.glb   形は翼の節の座標(X左 Y上 Z前、m)で書く。右は左の鏡"""
import json, struct, sys
import numpy as np
def prism(rings, mat):
    """同じ数の点の輪を順につないだ、閉じた立体。輪は進む向きから見て左回り"""
    n = len(rings[0]); v = np.array([p for r in rings for p in r], float); f = [list(range(n))[::-1], list(range((len(rings)-1)*n, len(rings)*n))]
    for k in range(len(rings)-1): f += [[k*n+i, k*n+(i+1) % n, (k+1)*n+(i+1) % n, (k+1)*n+i] for i in range(n)]
    c = v.mean(0); vol = sum(np.dot(v[q[0]], np.cross(v[q[i]], v[q[i+1]])) for q in f for i in range(1, len(q)-1)); f = f if vol > 0 else [q[::-1] for q in f]; return v, f, mat
def box8(x, y0, y1, z0, z1, c): return [(x, y0+c, z0), (x, y0, z0+c), (x, y0, z1-c), (x, y0+c, z1), (x, y1-c, z1), (x, y1, z1-c), (x, y1, z0+c), (x, y1-c, z0)]
def bar(a, b, r0, r1):
    a, b = np.array(a, float), np.array(b, float); d = b-a; d /= np.linalg.norm(d); u = np.cross(d, [0, 1, 0]); u /= np.linalg.norm(u); w = np.cross(d, u); return [[p+r*(np.cos(t)*u+np.sin(t)*w) for t in np.arange(6)*np.pi/3] for p, r in ((a, r0), (b, r1))]
def solids():
    top = [(-.04, .16), (.20, .17), (.33, .12), (.40, .135), (.47, .05), (.43, -.03), (.52, -.10), (.40, -.17), (.44, -.27), (.24, -.33), (-.04, -.34)]
    face = [(-.04, .07), (.22, .06), (.31, .02), (.25, -.03), (.32, -.09), (.12, -.16), (-.04, -.15)]
    th = np.arange(12)*np.pi/6
    return [prism([box8(-.05, -.15, .06, -.27, .11, .04), box8(.30, -.14, .045, -.23, .07, .035), box8(.45, -.11, .015, -.18, .02, .03)], 'FrameMid'),
        prism([[(x, .062-.06*max(x, 0), z) for x, z in top], [(x, .098-.075*max(x, 0), z) for x, z in top]], 'Armor'),
        prism([[(x, y, .118-.13*max(x, 0)) for x, y in face], [(x, y, .150-.13*max(x, 0)) for x, y in face]], 'Armor'),
        prism([box8(.27, -.23, -.10, -.18, .08, .03), box8(.44, -.23, -.10, -.18, .08, .03)], 'Frame'),
        prism([[(x, -.205+.105*np.cos(t), -.05+.105*np.sin(t)) for t in th] for x in (.245, .465)], 'FrameMid'),
        prism(bar((.40, -.02, -.02), (.63, .045, .0), .024, .014), 'Frame'), prism(bar((.40, -.07, -.14), (.60, -.10, -.20), .020, .010), 'Frame'), prism(bar((.41, -.03, -.10), (.55, .0, -.16), .012, .007), 'Frame')]
def tris(side):
    """材質 -> (頂点, 向き, 三角)。平らな面ごとに頂点を分ける"""
    out = {}
    for v, f, mat in solids():
        v = v*np.array([side, 1, 1.]); V, N, T = out.setdefault(mat, ([], [], []))
        for q in f:
            q = q if side > 0 else q[::-1]; P = v[q]; n = sum(np.cross(P[i]-P[0], P[i+1]-P[0]) for i in range(1, len(q)-1)); n /= np.linalg.norm(n); k = len(V); V += list(P); N += [n]*len(q); T += [[k+a for a in t] for t in ears(P, n)]
    return {m: (np.array(V, '<f4'), np.array(N, '<f4'), np.array(T, '<u4')) for m, (V, N, T) in out.items()}
def ears(P, n):
    """へこみのある多角形の三角分け"""
    u = P[1]-P[0]; u /= np.linalg.norm(u); w = np.cross(n, u); Q = np.c_[P@u, P@w]; I = list(range(len(P))); o = []; cr = lambda a, b, c: (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
    while len(I) > 3:
        for k in range(len(I)):
            a, b, c = I[k-1], I[k], I[(k+1) % len(I)]
            if cr(Q[a], Q[b], Q[c]) > 1e-9 and not any(cr(Q[a], Q[b], Q[p]) >= 0 and cr(Q[b], Q[c], Q[p]) >= 0 and cr(Q[c], Q[a], Q[p]) >= 0 for p in I if p not in (a, b, c)): o.append([a, b, c]); I.pop(k); break
        else: o += [[I[0], I[i], I[i+1]] for i in range(1, len(I)-1)]; return o
    return o+[I]
def patch(path):
    d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20+n]); B = bytearray(d[28+n:]); N = j['nodes']; at = {x['name']: i for i, x in enumerate(N)}; mats = {m['name']: i for i, m in enumerate(j['materials'])}
    if 'Stump_L' in at: raise SystemExit('もう入っている。作り直す時は git の前の版の KITE.glb から')
    def acc(a, ct, ty, mm=False):
        B.extend(b'\0'*(-len(B) % 4)); j['bufferViews'].append(dict(buffer=0, byteOffset=len(B), byteLength=a.nbytes)); B.extend(a.tobytes()); x = dict(bufferView=len(j['bufferViews'])-1, componentType=ct, count=len(a) if ty != 'SCALAR' else a.size, type=ty)
        if mm: x.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        j['accessors'].append(x); return len(j['accessors'])-1
    for s, k in ((1, 'L'), (-1, 'R')):
        j['meshes'].append(dict(name='Stump_'+k, primitives=[dict(material=mats[m], mode=4, attributes=dict(POSITION=acc(v, 5126, 'VEC3', True), NORMAL=acc(nn, 5126, 'VEC3')), indices=acc(t.reshape(-1), 5125, 'SCALAR')) for m, (v, nn, t) in tris(s).items()]))
        w = N[at['Wing_'+k]]; N.append(dict(name='Stump_'+k, mesh=len(j['meshes'])-1, translation=w['translation'])); par = next(x for x in N if at['Wing_'+k] in x.get('children', [])); par['children'].append(len(N)-1)
    B.extend(b'\0'*(-len(B) % 4)); j['buffers'][0]['byteLength'] = len(B); J = json.dumps(j, separators=(',', ':'), ensure_ascii=False).encode(); J += b' '*(-len(J) % 4)
    open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28+len(J)+len(B))+struct.pack('<I4s', len(J), b'JSON')+J+struct.pack('<I4s', len(B), b'BIN\0')+bytes(B)); print('Stump', sum(len(t) for _, _, t in tris(1).values()), '三角 x2', len(B)//1024, 'KB')
if __name__ == '__main__': patch(sys.argv[1])
