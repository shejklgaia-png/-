"""壊れた後にだけ見せる形を KITE.glb へ足す。形は親の節の座標(X左 Y上 Z前、m)で書く。
 翼の付け根 Stump_L / Stump_R(右は左の鏡)、ちぎれた腰 Stump_W(上体側)と Stump_P(落ちた下半身の側)、胸の炉 Core
python3 tools/kite/stump.py kite_gate/KITE.glb   もうある形は飛ばす"""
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
def ring(y0, y1, r0, r1, n=10, z=0., turn=0.): return [[(r*np.cos(t), y, z+r*np.sin(t)) for t in np.arange(n)*2*np.pi/n+turn] for y, r in ((y0, r0), (y1, r1))]
def shard(a, y, r, wide, long, lean, thick=.022):
    """輪の縁から垂れた、裂けた板。a は向き(度)、先は細く、外へ lean 開く"""
    a = np.radians(a); out = np.array([np.cos(a), 0, np.sin(a)]); side = np.array([-np.sin(a), 0, np.cos(a)]); up = np.sign(long)
    P = lambda s, d, k: out*(r+k+abs(d/long)*lean)+side*s*wide+np.array([0, y+d, 0])
    f = [(-.5, 0), (.5, 0), (.42, .55*long), (.10, .62*long), (-.08, long), (-.36, .48*long)]
    return prism([[P(s, d, 0) for s, d in f], [P(s, d, thick) for s, d in f]], 'ArmorShade')
def hose(pts, r): return [prism(bar(a, b, r, r*.96), 'Frame') for a, b in zip(pts, pts[1:])]
def waist():
    """上体の側。輪(旋回する受け)、折れた芯、押し棒2本、垂れた線3本、裂けた板"""
    o = [prism(ring(-.17, -.255, .195, .205, z=.01), 'FrameMid'), prism(ring(-.255, -.285, .150, .135, z=.01), 'Frame')]
    o += [prism(ring(-.26, -.40, .070, .062, 6, .01), 'FrameMid'), prism(ring(-.40, -.425, .092, .085, 8, .01), 'Frame'), prism([[(x+.02, y, z+.01) for x, y, z in p] for p in ring(-.425, -.52, .05, .03, 6)], 'FrameMid')]
    o += [shard(a, -.235, .185, w, -l, e) for a, w, l, e in ((90, .20, .15, .05), (38, .15, .24, .07), (-20, .17, .12, .06), (-75, .19, .21, .03), (-130, .15, .13, .06), (172, .17, .26, .08), (130, .13, .10, .03))]
    o += [prism(bar((.10, -.22, .06), (.135, -.47, .085), .030, .030), 'Frame'), prism(bar((.135, -.45, .085), (.150, -.60, .10), .018, .016), 'Armor'), prism(bar((-.11, -.22, -.05), (-.13, -.40, -.10), .030, .030), 'Frame'), prism(bar((-.13, -.38, -.10), (-.19, -.50, -.17), .018, .016), 'Armor')]
    o += hose([(.05, -.27, -.09), (.075, -.42, -.15), (.045, -.56, -.13), (.07, -.70, -.09)], .021)+hose([(-.07, -.27, .09), (-.10, -.43, .15), (-.075, -.62, .12)], .021)+hose([(-.02, -.27, -.11), (-.05, -.38, -.18), (-.03, -.50, -.23)], .017); return o
def pelvis():
    """落ちた下半身の側。折れた芯の受け、立った裂けた板、ちぎれた線"""
    o = [prism(ring(.12, .20, .205, .195, z=.01), 'FrameMid'), prism(ring(.20, .235, .12, .10, 8, .01), 'Frame'), prism(bar((-.01, .20, .01), (-.05, .36, .03), .055, .035), 'FrameMid')]
    o += [shard(a, .18, .175, w, l, e) for a, w, l, e in ((70, .18, .13, .04), (10, .16, .20, .06), (-60, .18, .11, .04), (-120, .16, .17, .05), (175, .17, .12, .06))]
    o += hose([(.08, .20, .06), (.12, .33, .10), (.19, .36, .15)], .021)+hose([(-.08, .20, -.06), (-.10, .35, -.10), (-.17, .40, -.16)], .021)+[prism(bar((.09, .18, -.07), (.10, .40, -.09), .024, .020), 'Armor')]; return o
def core():
    """胸の炉。襟の装甲が飛んだ後に、胸の前で光る。丸いレンズを太い枠と4本の爪が抱える"""
    disc = lambda z0, z1, r0, r1, n=16: [[(r*np.cos(t), r*np.sin(t), z) for t in np.arange(n)*2*np.pi/n] for z, r in ((z0, r0), (z1, r1))]
    o = [prism(disc(-.06, .035, .245, .235), 'Frame'), prism(disc(.030, .062, .205, .190), 'FrameMid'), prism([*disc(.050, .085, .160, .150), *disc(.118, .130, .105, .045)], 'Photon')]
    for k in range(4):
        a = np.pi/4+k*np.pi/2; u = np.array([np.cos(a), np.sin(a), 0]); v = np.array([-np.sin(a), np.cos(a), 0]); Z = np.array([0, 0, 1.])
        o.append(prism([[u*r+v*w+Z*z for w, z in ((-h, z0), (h, z0), (h, z1), (-h, z1))] for r, h, z0, z1 in ((.265, .050, -.05, .085), (.195, .042, .03, .120), (.128, .022, .085, .135))], 'Armor'))
    return o
MORE = {'Stump_W': ('Waist_B', (0, 0, 0), waist), 'Stump_P': ('Pelvis', (0, 0, 0), pelvis), 'Core': ('Shell', (0, -.255, .285), core)}
def tris(side, make=solids):
    """材質 -> (頂点, 向き, 三角)。平らな面ごとに頂点を分ける"""
    out = {}
    for v, f, mat in make():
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
    def acc(a, ct, ty, mm=False):
        B.extend(b'\0'*(-len(B) % 4)); j['bufferViews'].append(dict(buffer=0, byteOffset=len(B), byteLength=a.nbytes)); B.extend(a.tobytes()); x = dict(bufferView=len(j['bufferViews'])-1, componentType=ct, count=len(a) if ty != 'SCALAR' else a.size, type=ty)
        if mm: x.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        j['accessors'].append(x); return len(j['accessors'])-1
    def add(name, parent, t, faces):
        if name in at: return print(name, 'もうある')
        j['meshes'].append(dict(name=name, primitives=[dict(material=mats[m], mode=4, attributes=dict(POSITION=acc(v, 5126, 'VEC3', True), NORMAL=acc(nn, 5126, 'VEC3')), indices=acc(q.reshape(-1), 5125, 'SCALAR')) for m, (v, nn, q) in faces.items()]))
        N.append(dict(name=name, mesh=len(j['meshes'])-1, translation=[float(x) for x in t])); N[parent].setdefault('children', []).append(len(N)-1); print(name, sum(len(q) for _, _, q in faces.values()), '三角')
    for s, k in ((1, 'L'), (-1, 'R')): add('Stump_'+k, next(i for i, x in enumerate(N) if at['Wing_'+k] in x.get('children', [])), N[at['Wing_'+k]]['translation'], tris(s))
    for name, (parent, t, make) in MORE.items(): add(name, at[parent], t, tris(1, make))
    B.extend(b'\0'*(-len(B) % 4)); j['buffers'][0]['byteLength'] = len(B); J = json.dumps(j, separators=(',', ':'), ensure_ascii=False).encode(); J += b' '*(-len(J) % 4)
    open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28+len(J)+len(B))+struct.pack('<I4s', len(J), b'JSON')+J+struct.pack('<I4s', len(B), b'BIN\0')+bytes(B)); print(len(B)//1024, 'KB')
if __name__ == '__main__': patch(sys.argv[1])
