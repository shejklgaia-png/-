"""壊れても形が残るカイトの部品を、KITE.glb の今の部品から切り出す。
 節 X の装甲を、割れる線で2つに分ける。 X = 残る方  X_chip = 割れて飛ぶ方(無傷の間は、合わせて前と同じ見た目)  X_torn = 割れた後だけ見せる、焦げた縁、中の骨組み、垂れた線
python3 tools/kite/broken.py 元のKITE.glb 出す先.glb      ハイ版は tools/kite/hi/broken.gd の書き出しを受けて  python3 tools/kite/broken.py hi 作業場所 元のKITE.glb
線は、節の座標(X は外側が +、Y上、Z前、m)の、横から(zy)か上から(xz)見た多角形で書く。manifold3d が要る"""
import json, struct, sys, os
import numpy as np, manifold3d as mf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import stump as S
RIM = .040          # 焦げた縁の幅
COLORS = {'Scorch': (.150, .130, .128), 'Copper': (.36, .125, .045)}
ARMOR = ('Armor', 'ArmorShade')
# 節 -> (見る向き, [多角形…])。右は x の符号を自分で裏返す
CUTS = {
    'Thigh_L': ('zy', [[(-.40, -.44), (-.21, -.40), (-.16, -.47), (-.08, -.33), (-.03, -.39), (.05, -.22), (.10, -.27), (.17, -.12), (.40, -.10), (.40, -.90), (.06, -.90), (.09, -.66), (.02, -.61), (.03, -.54), (-.08, -.59), (-.12, -.52), (-.40, -.62)]]),
    'Thigh_R': ('zy', [[(-.10, .20), (-.13, -.05), (-.06, -.13), (-.09, -.21), (.01, -.29), (.03, -.24), (.10, -.38), (.17, -.35), (.21, -.44), (.45, -.46), (.45, .20)], [(-.45, -.50), (-.24, -.47), (-.20, -.53), (-.10, -.50), (-.05, -.58), (-.07, -.90), (-.45, -.90)]]),
    'Shin_L': ('zy', [[(-.40, -.24), (-.10, -.26), (-.05, -.33), (.03, -.27), (.09, -.36), (.15, -.29), (.40, -.33), (.40, -.98), (.17, -1.00), (.13, -.93), (.07, -1.01), (.03, -.92), (-.02, -.99), (-.40, -.94)]]),
    'Shin_R': ('zy', [[(-.02, .30), (-.05, -.06), (.02, -.13), (-.01, -.22), (.07, -.31), (.10, -.27), (.15, -.40), (.40, -.42), (.40, .30)], [(.40, -.78), (.12, -.76), (.10, -.85), (.03, -.83), (.05, -.96), (-.01, -1.05), (.06, -1.10), (.04, -1.19), (.13, -1.21), (.17, -1.30), (.40, -1.28)]]),
    'Skirt_R': ('zy', [[(-.60, -.26), (-.33, -.25), (-.28, -.32), (-.20, -.24), (-.14, -.30), (-.06, -.20), (.02, -.24), (.20, -.16), (.20, -.80), (-.60, -.80)]]),
    'Wing_L': ('xz', [[(1.14, -.60), (1.10, -.92), (1.16, -.97), (1.05, -1.02), (1.08, -1.10), (.97, -1.12), (1.00, -1.50), (1.60, -1.50), (1.60, -.60)], [(.36, .10), (.40, -.22), (.46, -.27), (.43, -.36), (.52, -.44), (.55, -.56), (.63, -.53), (.70, -.65), (.77, -.63), (.82, -.80), (.90, -.77), (.96, -.86), (.92, -.40), (.60, .10)]]),
    'Wing_R': ('xz', [[(1.02, -.50), (.98, -.82), (1.04, -.88), (.94, -.93), (.96, -1.02), (.86, -1.04), (.90, -1.50), (1.60, -1.50), (1.60, -.50)], [(.24, .20), (.27, -.10), (.34, -.16), (.31, -.28), (.40, -.36), (.43, -.48), (.51, -.45), (.58, -.58), (.66, -.55), (.71, -.70), (.80, -.66), (.84, -.74), (.82, -.30), (.50, .20)]]),
    'Flap_L': ('xz', [[(1.12, -.20), (1.07, -.42), (1.10, -.45), (1.03, -.47), (1.02, -.80), (1.50, -.80), (1.50, -.20)], [(.22, -.60), (.26, -.27), (.34, -.23), (.36, -.12), (.45, -.19), (.52, -.14), (.60, -.25), (.70, -.27), (.72, -.60)]]),
    'Flap_R': ('xz', [[(.62, -.70), (.60, -.32), (.66, -.27), (.63, -.20), (.72, -.16), (.70, -.02), (.90, .10), (1.50, -.30), (1.50, -.80)], [(-.10, .50), (.10, .16), (.17, .13), (.19, .03), (.29, .07), (.36, -.01), (.44, .03), (.60, .06), (.40, .50)]])}


def solid(V, T, P=None):
    """閉じた面の集まり -> Manifold。P は頂点ごとの持ち物"""
    A = np.ascontiguousarray(V if P is None else np.c_[V, P])
    _, first, inv = np.unique(np.round(V, 5), axis=0, return_index=True, return_inverse=True); to = first[inv.ravel()]; k = np.nonzero(to != np.arange(len(V)))[0]
    A = np.asarray(A, np.float32).copy(); A[:, :3] = A[to, :3]; m = mf.Manifold(mf.Mesh(A, np.ascontiguousarray(T, np.uint32), k.astype(np.uint32), to[k].astype(np.uint32)))
    if m.status() != mf.Error.NoError: raise ValueError(m.status())
    return m


def comps(V, T):
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    _, inv = np.unique(np.round(V, 5), axis=0, return_inverse=True); t = inv.ravel()[T]; n = t.max()+1
    _, l = connected_components(coo_matrix((np.ones(len(t)*2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (n, n)), False); own = l[t[:, 0]]
    for c in np.unique(own):
        k = own == c; w = t[k]; w = (w[:, 0] != w[:, 1]) & (w[:, 1] != w[:, 2]) & (w[:, 0] != w[:, 2]); f = T[k][w]
        if len(f): u, i = np.unique(f, return_inverse=True); yield np.nonzero(k)[0][w], u, i.reshape(-1, 3)


def cutter(name, grow=0., props=0):
    """割れる線の柱"""
    view, polys = CUTS[name]; side = -1. if name.endswith('_R') else 1.; whole = None
    for p in polys:
        p = np.array(p, float); a = np.sum(p[:, 0]*np.roll(p[:, 1], -1)-np.roll(p[:, 0], -1)*p[:, 1]); p = p if a > 0 else p[::-1]
        c = mf.CrossSection([p]); c = c.offset(grow, mf.JoinType.Miter, 2.) if grow else c; whole = c if whole is None else whole+c
    m = mf.Manifold.extrude(whole, 4.).translate((0, 0, -2.))                    # (u, v) の面を w へ伸ばす
    R = np.array([[0, 0, 1, 0], [0, 1, 0, 0], [1, 0, 0, 0]], float) if view == 'zy' else np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, 1, 0, 0]], float)
    m = m.transform(R)                                                         # zy: u=z v=y w=x  xz: u=x v=z w=y(どちらも裏返しなので、向きは Manifold が直す)
    return m.mirror((1, 0, 0)) if side < 0 and view == 'xz' else m


def edge(name): return 0. if name == 'Skirt_R' else RIM      # 腰の板は、焦げた縁を持たない(見た目の部品は、灯りと合わせて96まで)


def tri(m):
    q = m.to_mesh(); return np.array(q.vert_properties, float), np.array(q.tri_verts, int)


def facets(V, T):
    """平らな面ごとの向き"""
    P = V[T]; n = np.cross(P[:, 1]-P[:, 0], P[:, 2]-P[:, 0]); l = np.linalg.norm(n, axis=1); ok = l > 1e-10; P, n = P[ok], n[ok]/l[ok][:, None]; return P.reshape(-1, 3), np.repeat(n, 3, 0), np.arange(len(P)*3).reshape(-1, 3)


def ribs(name, body, cut):
    """割れた所の中の骨組み。元の板を少し痩せさせ、薄い板で刻んだ物。輪郭が残る"""
    out = []; b = np.array(body.bounding_box()); c = (b[:3]+b[3:])/2; side = -1. if name.endswith('_R') else 1.
    if name.startswith('Wing'): a, z, gap = np.array([.10, .05]), np.array([1.41, -1.27]), .165
    else: a, z, gap = np.array([.05, -.04]), np.array([1.24, -.52]), .175
    d = (z-a)/np.linalg.norm(z-a); L = np.linalg.norm(z-a); n = np.array([-d[1], d[0]])
    V, T = tri(body); lift = V[:, 1].copy()                          # 厚みだけを痩せさせる: 上下の面を、それぞれ内へ寄せる
    thin = lean = body                                              # 桁はさらに細くし、前から見ても、割れた所に向こう側が見えるようにする
    for s in (1, -1): thin = thin ^ body.translate((0, s*.014, 0)); lean = lean ^ body.translate((0, s*(.045 if name.startswith('Wing') else .014), 0))
    if name.startswith('Wing'): lean = lean+(thin ^ mf.Manifold.cube((1., 4., 4.), True).translate((side*1.42, 0, 0)))      # 先は薄いので、痩せさせない
    def slab(p, along, long, wide):
        along = along/np.linalg.norm(along)
        m = mf.Manifold.cube((long, 2., wide), True); ang = np.degrees(np.arctan2(-along[1], along[0])); return m.rotate((0, ang, 0)).translate((p[0]*side, 0, p[1])) if side > 0 else m.rotate((0, -ang, 0)).translate((-p[0], 0, p[1]))
    for w in (.10, -.13) if name.startswith('Wing') else (.06, -.14):                # 桁2本。付け根では離れ、先で1点に集まる
        q = a+n*w; e = (z-q)/np.linalg.norm(z-q); out.append(lean ^ slab((q+z)/2, e, np.linalg.norm(z-q)*1.02, .030))
    for k in np.arange(gap*.7, L*.88, gap): out.append(thin ^ slab(a+d*k, n+d*.22, 1.2, .014))
    return [m ^ cut for m in out]


def wires(name):
    """垂れた線と、曲がった押し棒。元の形の外へ大きく出さない(変形で畳んだ時に刺さらない)"""
    m = -1. if name.endswith('_R') else 1.
    H = {'Thigh_L': [[(.12, -.24, .12), (.17, -.36, .17), (.13, -.50, .20), (.15, -.60, .23)]], 'Thigh_R': [[(-.02, -.08, .14), (-.05, -.20, .20), (.00, -.33, .20), (-.03, -.38, .24)]],
         'Shin_L': [[(.09, -.34, .10), (.13, -.50, .14), (.08, -.66, .11), (.12, -.78, .17)], [(-.06, -.36, .12), (-.09, -.48, .13), (-.05, -.58, .11), (-.08, -.66, .15)]], 'Shin_R': [[(.10, -.10, .08), (.14, -.22, .14), (.09, -.34, .15)], [(-.05, -.82, .10), (-.08, -.94, .16), (-.04, -1.06, .17), (-.07, -1.14, .22)]],
         'Wing_L': [[(.38, -.10, -.16), (.50, -.19, -.26), (.62, -.13, -.44), (.74, -.17, -.54), (.92, -.04, -.76)]], 'Wing_R': [[(.26, -.10, -.02), (.38, -.20, -.14), (.50, -.14, -.32), (.62, -.19, -.42), (.80, -.05, -.64)]]}
    B = {'Thigh_L': [((-.02, -.30, .16), (.03, -.56, .20), .016)], 'Thigh_R': [((.05, -.06, .15), (.08, -.38, .19), .016)], 'Shin_L': [((-.04, -.36, .13), (-.05, -.94, .12), .015), ((.06, -.36, .13), (.05, -.70, .14), .015)], 'Shin_R': [((-.02, -.84, .13), (.00, -1.20, .19), .015)]}
    o = [q for k, pts in enumerate(H.get(name, [])) for q in tube(pts, .013, 'Copper' if k == 0 else 'Frame')]+[S.prism(S.bar(a, b, r, r), 'FrameMid') for a, b, r in B.get(name, [])]
    return [(v*np.array([m, 1, 1.]), [f[::-1] for f in F] if m < 0 else F, mat) for v, F, mat in o]


def tube(pts, r, mat):
    """なめらかな線。鍵の点を曲線でつなぐ"""
    P = np.array(pts, float); t = np.linspace(0, len(P)-1, 3*(len(P)-1)+1); Q = []
    for x in t:
        i = min(int(x), len(P)-2); u = x-i; p0, p1, p2, p3 = P[max(i-1, 0)], P[i], P[i+1], P[min(i+2, len(P)-1)]; Q.append(.5*(2*p1+(p2-p0)*u+(2*p0-5*p1+4*p2-p3)*u*u+(3*p1-p0-3*p2+p3)*u**3))
    return [S.prism(S.bar(a, b, r, r), mat) for a, b in zip(Q, Q[1:])]


class Glb:
    def __init__(s, path):
        d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; s.j = json.loads(d[20:20+n]); s.B = bytearray(d[28+n:]); s.N = s.j['nodes']; s.mats = [m['name'] for m in s.j['materials']]
    def at(s, name): return next(i for i, x in enumerate(s.N) if x['name'] == name)
    def acc(s, i):
        a = s.j['accessors'][i]; v = s.j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0)+a.get('byteOffset', 0); c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; t = np.dtype({5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']]); w = v.get('byteStride', t.itemsize*c)
        return np.concatenate([np.frombuffer(s.B, t, c, o+k*w) for k in range(a['count'])]).reshape(-1, c) if w != t.itemsize*c else np.frombuffer(s.B, t, a['count']*c, o).reshape(-1, c)
    def faces(s, name): return {s.mats[p['material']]: (s.acc(p['attributes']['POSITION']).astype(float), s.acc(p['attributes']['NORMAL']).astype(float), s.acc(p['indices']).reshape(-1, 3).astype(int)) for p in s.j['meshes'][s.N[s.at(name)]['mesh']]['primitives']}
    def put(s, a, ct, ty, mm=False):
        s.B.extend(b'\0'*(-len(s.B) % 4)); s.j['bufferViews'].append(dict(buffer=0, byteOffset=len(s.B), byteLength=a.nbytes)); s.B.extend(a.tobytes()); x = dict(bufferView=len(s.j['bufferViews'])-1, componentType=ct, count=a.size if ty == 'SCALAR' else len(a), type=ty)
        if mm: x.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        s.j['accessors'].append(x); return len(s.j['accessors'])-1
    def mesh(s, name, F):
        pr = [dict(material=s.mats.index(m), mode=4, attributes=dict(POSITION=s.put(np.asarray(v, '<f4'), 5126, 'VEC3', True), NORMAL=s.put(np.asarray(n, '<f4'), 5126, 'VEC3')), indices=s.put(np.asarray(t, '<u4').reshape(-1), 5125, 'SCALAR')) for m, (v, n, t) in F.items() if len(t)]
        s.j['meshes'].append(dict(name=name, primitives=pr)); return len(s.j['meshes'])-1
    def save(s, path):
        """使わなくなった形を捨てて書く"""
        live = sorted({x['mesh'] for x in s.N if 'mesh' in x}); s.j['meshes'] = [s.j['meshes'][i] for i in live]; k = {a: b for b, a in enumerate(live)}
        for x in s.N:
            if 'mesh' in x: x['mesh'] = k[x['mesh']]
        used = sorted({i for m in s.j['meshes'] for p in m['primitives'] for i in [p['indices'], *p['attributes'].values()]}|{i for a in s.j.get('animations', []) for q in a['samplers'] for i in (q['input'], q['output'])}); A = []; V = []; B = bytearray(); m = {}; vm = {}
        for i in used:
            a = dict(s.j['accessors'][i]); v = a['bufferView']
            if v not in vm:
                w = dict(s.j['bufferViews'][v]); o = w.get('byteOffset', 0); B.extend(b'\0'*(-len(B) % 4)); w['byteOffset'] = len(B); B.extend(s.B[o:o+w['byteLength']]); vm[v] = len(V); V.append(w)
            a['bufferView'] = vm[v]; m[i] = len(A); A.append(a)
        for q in s.j['meshes']:
            for p in q['primitives']: p['indices'] = m[p['indices']]; p['attributes'] = {n: m[i] for n, i in p['attributes'].items()}
        for a in s.j.get('animations', []):
            for q in a['samplers']: q['input'], q['output'] = m[q['input']], m[q['output']]
        s.j['accessors'], s.j['bufferViews'] = A, V; B.extend(b'\0'*(-len(B) % 4)); s.j['buffers'] = [dict(byteLength=len(B))]; J = json.dumps(s.j, separators=(',', ':'), ensure_ascii=False).encode(); J += b' '*(-len(J) % 4)
        open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28+len(J)+len(B))+struct.pack('<I4s', len(J), b'JSON')+J+struct.pack('<I4s', len(B), b'BIN\0')+bytes(B)); return len(J)+len(B)


def split(name, V, T, P=None, cap=None):
    """1つの閉じた立体を、割れる線で (残る方, 飛ぶ方) に分ける。cap = 断面の持ち物"""
    body = solid(V, T, P); knife = cutter(name, edge(name))
    if P is not None: v, t = tri(knife); knife = solid(v[:, :3], t, np.tile(np.asarray(cap, float), (len(v), 1)))
    return body-knife, body ^ knife


def low(src, out):
    g = Glb(src); base = {x['name']: dict(x) for x in g.N}
    for old in ('Stump_L', 'Stump_R', 'Stump_W', 'Stump_P'):          # もげた断面は、もう使わない。節は残さない
        i = g.at(old)
        for x in g.N:
            if i in x.get('children', []): x['children'].remove(i)
        del g.N[i]['mesh']; g.N[i]['name'] = '_'+old
    for n, c in COLORS.items(): g.j['materials'].append(dict(name=n, pbrMetallicRoughness=dict(baseColorFactor=[*c, 1], metallicFactor=0., roughnessFactor=.8))); g.mats.append(n)
    for name in CUTS:
        keep, chip, torn = {}, {}, {}; cut, wide = cutter(name), cutter(name, edge(name))
        F = g.faces(name); V = np.concatenate([v for v, _, _ in F.values()]); N = np.concatenate([n for _, n, _ in F.values()]); k = np.cumsum([0]+[len(v) for v, _, _ in F.values()]); T = np.concatenate([t+a for (_, _, t), a in zip(F.values(), k)]); ink = np.concatenate([np.full(len(v), g.mats.index(m)) for m, (v, _, _) in F.items()])
        def add(D, m, one=None):
            """材質は、頂点の持ち物に入れてある番号から戻す"""
            v, t = tri(m); own = np.round(v[t[:, 0], 3]).astype(int) if one is None else np.full(len(t), g.mats.index(one))
            for q in np.unique(own): D.setdefault(g.mats[q], []).append(facets(v[:, :3], t[own == q]))
        burnt = g.mats.index('Scorch')
        for _, u, f in comps(V, T):
            if not set(ink[u]) & {g.mats.index(m) for m in ARMOR}:
                for q in np.unique(ink[u]): w, i = np.unique(f[ink[u][f[:, 0]] == q], return_inverse=True); keep.setdefault(g.mats[q], []).append((V[u][w], N[u][w], i.reshape(-1, 3)))
                continue
            a, b = split(name, V[u], f, ink[u][:, None], [burnt]); body = solid(V[u], f)
            for D, m in ((keep, a), (chip, b)):
                if m.num_tri(): add(D, m)
            rim = (body ^ wide)-cut
            if rim.num_tri(): add(torn, rim, 'Scorch')
            if name[:4] in ('Wing', 'Flap') and body.volume() > 1e-3:
                for r in ribs(name, body, cut):
                    if r.num_tri(): add(torn, r, 'FrameMid')
        for v, F, mat in wires(name):
            for q in F: P = v[q]; n = sum(np.cross(P[i]-P[0], P[i+1]-P[0]) for i in range(1, len(q)-1)); n = n/np.linalg.norm(n); torn.setdefault(mat, []).append((P, np.repeat(n[None], len(q), 0), np.array(S.ears(P, n))))
        def join(D):
            o = {}
            for m, L in D.items():
                k = np.cumsum([0]+[len(v) for v, _, _ in L]); o[m] = (np.concatenate([v for v, _, _ in L]), np.concatenate([n for _, n, _ in L]), np.concatenate([t+a for (_, _, t), a in zip(L, k)]))
            return o
        i = g.at(name); g.N[i]['mesh'] = g.mesh(name, join(keep)); size = {}
        for tag, D in (('_chip', chip), ('_torn', torn)):
            F = join(D)
            if not F: size[tag] = 0; continue
            size[tag] = sum(len(t) for _, _, t in F.values()); g.N.append(dict(name=name+tag, mesh=g.mesh(name+tag, F))); g.N[i].setdefault('children', []).append(len(g.N)-1)
        print(name, '残る', sum(len(t) for _, _, t in join(keep).values()), '飛ぶ', size['_chip'], '割れた後', size['_torn'])
    print(g.save(out)//1024, 'KB')


def mend(V, T):
    """ごく小さな穴(面の縁が数本)を、扇で塞ぐ"""
    _, inv = np.unique(np.round(V, 5), axis=0, return_inverse=True); g = inv.ravel()[T]; back = {}
    for f, h in zip(T, g):
        for a in range(3): back.setdefault((h[a], h[(a+1) % 3]), []).append((f[a], f[(a+1) % 3]))
    way = {k[1]: (k[0], v[0]) for k, v in back.items() if len(v) > len(back.get(k[::-1], []))}; add = []
    while way:
        at, (to, e) = way.popitem(); loop = [e[1], e[0]]
        while to in way and len(loop) < 20: to, e = way.pop(to); loop.append(e[0])
        add += [(loop[0], loop[i], loop[i+1]) for i in range(1, len(loop)-1)]
    return np.concatenate([T, np.array(add, int).reshape(-1, 3)])


def tagged(V, T):
    """solid と同じ。割った後に、どの面から来たかを引ける"""
    _, first, inv = np.unique(np.round(V, 5), axis=0, return_index=True, return_inverse=True); to = first[inv.ravel()]; k = np.nonzero(to != np.arange(len(V)))[0]
    m = mf.Manifold(mf.Mesh(np.ascontiguousarray(V[to], np.float32), np.ascontiguousarray(T, np.uint32), k.astype(np.uint32), to[k].astype(np.uint32), run_index=np.array([0, len(T)*3], np.uint32), run_original_id=np.array([mf.Manifold.reserve_ids(1)], np.uint32), face_id=np.arange(len(T), dtype=np.uint32)))
    if m.status() != mf.Error.NoError: raise ValueError(m.status())
    return m


def near(V, T, n=6000):
    """面の上に散らした点"""
    from scipy.spatial import cKDTree
    P = V[T]; a = np.linalg.norm(np.cross(P[:, 1]-P[:, 0], P[:, 2]-P[:, 0]), axis=1); r = np.random.default_rng(1); k = r.choice(len(P), n, p=a/a.sum()); u = r.random((n, 2)); u = np.where(u.sum(1, keepdims=True) > 1, 1-u, u); return cKDTree(P[k, 0]+(P[k, 1]-P[k, 0])*u[:, :1]+(P[k, 2]-P[k, 0])*u[:, 1:])


def fine(d):
    old, now, path = json.load(open(d+'/names.json')); g = Glb(path); src = Glb(sys.argv[3])                # 割る前のロー版。中の機械と装甲を見分けるのに使う
    def bin(p, ink):
        b = open(p, 'rb').read(); nv, ni = struct.unpack('<II', b[:8]); o = [8]
        def take(t, c, n): a = np.frombuffer(b, t, n*c, o[0]).reshape(-1, c); o[0] += a.nbytes; return a
        V = take('<f4', 3, nv).astype(float); A = take('<f4', 2, nv) if ink else np.c_[take('<f4', 3, nv), take('u1', 4, nv)].astype(float); return V, A, take('<i4', 3, ni//3).astype(int)
    srgb = lambda c: [255*(12.92*x if x <= .0031308 else 1.055*x**(1/2.4)-.055) for x in c]
    burnt = srgb(COLORS['Scorch']); out = {0: [], 1: []}; lamps = {m['name'] for m in g.j['materials'] if any(m.get('emissiveFactor', [0]))}
    for ink in (0, 1):
        V, A, T = bin(f'{d}/hi{ink}.bin', ink); own = (A[:, 0]+.5).astype(int) if ink else A[:, 6].astype(int)
        def put(v, n, c, t, row, line):
            u, i = np.unique(t, return_inverse=True); v = v[u]; t = i.reshape(-1, 3); n, c = (None, None) if ink else (n[u], c[u]); out[ink].append((v, np.tile([line, row], (len(v), 1)) if ink else np.c_[n, c, np.full(len(v), row)], t))
        for k, name in enumerate(old):
            t = T[own[T[:, 0]] == k]
            if name not in now or not len(t): continue
            u, i = np.unique(t, return_inverse=True); v, a, t = V[u], A[u], i.reshape(-1, 3); row = now.index(name)
            if name not in CUTS: put(v, a[:, :3], a[:, 3:6], t, row, row); continue
            F = src.faces(name); at = {s: near(np.concatenate([F[m][0] for m in ms]), np.concatenate([F[m][2]+o for m, o in zip(ms, np.cumsum([0]+[len(F[m][0]) for m in ms]))])) for s, ms in ((0, [m for m in F if m in ARMOR]), (1, [m for m in F if m not in ARMOR])) if ms}
            chip = now.index(name+'_chip'); knife = cutter(name, edge(name)); n = dict(残る=0, 飛ぶ=0, 割れない=0)
            for _, w, f in comps(v, t):
                X = v[w]; way = [at[s].query(X)[0].mean() if s in at else 9. for s in (0, 1)]
                if way[1] < way[0]: put(X, a[w][:, :3], a[w][:, 3:6], f, row, row); n['残る'] += len(f); continue
                P = np.c_[np.zeros((len(w), 6))] if ink else a[w][:, :6]; full = mend(X, f)
                try: body = tagged(X, full)
                except ValueError:
                    n['割れない'] += len(f); inside = not (mf.Manifold.sphere(.002, 8).translate(tuple(X.mean(0))) ^ knife).is_empty(); put(X, P[:, :3], P[:, 3:6], f, chip if inside else row, row); continue
                for m, r, q in ((body-knife, row, '残る'), (body ^ knife, chip, '飛ぶ')):
                    if not m.num_tri(): continue
                    o = m.to_mesh(); x = np.array(o.vert_properties, float)[:, :3]; z = np.array(o.tri_verts, int); src_id = np.repeat(np.array(o.run_original_id), np.diff(np.array(o.run_index))//3); mine = src_id == np.array(body.to_mesh().run_original_id)[0]; face = np.array(o.face_id, int); c = x[z]
                    E = np.cross(c[:, 1]-c[:, 0], c[:, 2]-c[:, 0]); l = np.linalg.norm(E, axis=1); have = np.bincount(face[mine], l[mine], len(full)); O = X[full]; whole = np.linalg.norm(np.cross(O[:, 1]-O[:, 0], O[:, 2]-O[:, 0]), axis=1); safe = have > whole*.9995-1e-12      # 切れていない面は、元の面のまま使う
                    take = full[safe]; put(X, P[:, :3], P[:, 3:6], take, r, row); n[q] += len(take); ok = l > 1e-11; e = E/np.maximum(l, 1e-12)[:, None]
                    k = ok & mine & ~safe[np.where(mine, face, 0)]
                    if k.any():
                        t0, t1, t2 = (X[full[face[k], h]] for h in range(3)); pc = c[k]; d1, d2 = t1-t0, t2-t0; g11, g12, g22 = (d1*d1).sum(1), (d1*d2).sum(1), (d2*d2).sum(1); det = np.maximum(g11*g22-g12*g12, 1e-18)
                        w1, w2 = ((pc-t0[:, None])*d1[:, None]).sum(2), ((pc-t0[:, None])*d2[:, None]).sum(2); b1 = np.clip((g22[:, None]*w1-g12[:, None]*w2)/det[:, None], 0, 1); b2 = np.clip((g11[:, None]*w2-g12[:, None]*w1)/det[:, None], 0, 1)
                        F3 = P[full[face[k]]]; mix = F3[:, None, 0]*(1-b1-b2)[..., None]+F3[:, None, 1]*b1[..., None]+F3[:, None, 2]*b2[..., None]; h = mix[..., :3]/np.maximum(np.linalg.norm(mix[..., :3], axis=2), 1e-9)[..., None]
                        put(pc.reshape(-1, 3), h.reshape(-1, 3), mix[..., 3:].reshape(-1, 3), np.arange(k.sum()*3).reshape(-1, 3), r, row); n[q] += int(k.sum())
                    k = ok & ~mine
                    if k.any(): put(c[k].reshape(-1, 3), np.repeat(e[k], 3, 0), np.tile(burnt, (k.sum()*3, 1)), np.arange(k.sum()*3).reshape(-1, 3), r, row); n[q] += int(k.sum())
            print(name, '輪郭線' if ink else '装甲', n)
        for name in now:
            if name in old or name.endswith('_chip'): continue
            for m, (v, nn, t) in g.faces(name).items():
                if ink or m not in lamps: put(v, nn, np.tile(srgb(g.j['materials'][g.mats.index(m)]['pbrMetallicRoughness']['baseColorFactor'][:3]), (len(v), 1)), t, now.index(name), now.index(name))
        k = np.cumsum([0]+[len(v) for v, _, _ in out[ink]]); V = np.concatenate([v for v, _, _ in out[ink]]); A = np.concatenate([a for _, a, _ in out[ink]]); T = np.concatenate([t+a for (_, _, t), a in zip(out[ink], k)])
        _, first, inv = np.unique(np.round(np.c_[V, A], 5), axis=0, return_index=True, return_inverse=True); V, A, T = V[first], A[first], inv.ravel()[T]      # 同じ頂点は1つに
        with open(f'{d}/new{ink}.bin', 'wb') as o:
            o.write(struct.pack('<II', len(V), T.size)+V.astype('<f4').tobytes())
            o.write(A.astype('<f4').tobytes() if ink else A[:, :3].astype('<f4').tobytes()+np.clip(np.round(A[:, 3:7]), 0, 255).astype('u1').tobytes()); o.write(T.astype('<i4').tobytes())
        print('輪郭線' if ink else '装甲', '三角形', len(T), '頂点', len(V))


if __name__ == '__main__': fine(sys.argv[2]) if sys.argv[1] == 'hi' else low(sys.argv[1], sys.argv[2])
