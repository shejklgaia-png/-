#!/usr/bin/env python3
"""指の形の表 assets/hand_shapes.gd を作る。使い方は README_ja.md。
python3 tools/hand_shapes/build.py 柄.json [LPS RNG ...]   名前を書いた機体だけ作り直し、ほかの行は残す"""
import base64, json, re, struct, sys
from pathlib import Path
import numpy as np
from scipy.optimize import minimize
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import ConvexHull
A = np.array
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT/'assets/hand_shapes.gd'
POSES = ('bare', 'sword', 'great', 'great_l', 'haft', 'fist')


# ---- 回し方
def rot(axis, angle):
    k = axis/np.linalg.norm(axis)
    K = A([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    return np.eye(3)+np.sin(angle)*K+(1-np.cos(angle))*K@K


def turn(v):
    t = np.linalg.norm(v)
    return np.eye(3) if t < 1e-9 else rot(v, t)


def hinge(P):
    """正の角で手のひら側へ曲がる軸"""
    d = P[1]-P[0]
    d = A([d[0], 0, d[2]])/np.hypot(d[0], d[2])
    return -np.cross(d, [0, 1, 0])


def bend(P, angles):
    axis, R, Q = hinge(P), np.eye(3), [P[0]]
    for n in range(3):
        R = R@rot(axis, np.radians(angles[n]))
        Q.append(Q[-1]+R@(P[n+1]-P[n]))
    return A(Q)


def along(Q, n=7):
    return np.concatenate([np.linspace(a, b, n) for a, b in zip(Q, Q[1:])])


# ---- 柄の輪切り
class Hilt:
    def __init__(self, tri):
        self.tri, self.cache = tri, {}

    def slices(self, heights):
        t, pts = self.tri, []
        for h in heights:
            for a, b in ((0, 1), (1, 2), (2, 0)):
                u, v = t[:, a], t[:, b]
                m = (u[:, 2]-h)*(v[:, 2]-h) < 0
                s = (h-u[m, 2])/(v[m, 2]-u[m, 2])
                pts.append((u[m]+s[:, None]*(v[m]-u[m]))[:, :2])
        return np.concatenate(pts)

    def cut(self, z):
        k = round(float(z)/.01)
        if k not in self.cache:
            p = self.slices((k*.01-.014, k*.01, k*.01+.014))
            self.cache[k] = ConvexHull(p).equations if len(p) > 3 else None
        return self.cache[k]

    def gap(self, q, r):
        """柄の面から指の面まで(m)。負は食い込み"""
        out = []
        for p in q:
            e = self.cut(p[2])
            out.append(.05 if e is None else (e[:, :2]@p[:2]+e[:, 2]).max())
        return A(out)-r

    def box(self):
        t = self.slices((-.045, -.02, .001, .02, .045))
        return *np.percentile(t[:, 0], [0, 100]), *np.percentile(t[:, 1], [0, 100])


def finger_grip(digits, hilt, slant=False, open_=(25, 0, 0)):
    """4本の指を、節がどこも柄に触れて食い込まない角度へ。slant=柄が斜めに通る両手の持ち方。open_=その時に、伸ばした形から反らせてよい角度"""
    out = []
    for P, r in digits[:4]:
        lo, hi, before = 0-A(open_ if slant else (0, 0, 0), float), A([75, 90, 60.]), out[-1] if out else None

        def cost(x):
            y = np.clip(x, lo, hi)
            s = hilt.gap(along(bend(P, y)), r+.001)
            w = np.r_[np.full(7, .15), np.full(7, .8), np.full(7, 1.)]
            c = (w*np.maximum(s, 0)**2).sum()*1e4+(np.minimum(s, 0)**2).sum()*6e5
            c += ((y[2]-.6*y[1])/90)**2*.6+(min(y[0], 0)/40)**2+((x-y)**2).sum()*.01
            return c if before is None else c+((y-before)**2).sum()*1.5e-3
        starts = [[5, 40, 20], [20, 60, 30], [40, 40, 30], [55, 25, 20]]
        if before is not None:
            starts = [before]+starts[1:3]+([[-15, 30, 20], [-20, 70, 40]] if slant else [])
        best = min((minimize(cost, s, method='Nelder-Mead', options=dict(maxiter=260, xatol=.3, fatol=1e-5)) for s in starts), key=lambda m: m.fun)
        y = np.clip(best.x, lo, hi)
        if before is not None and abs(y.sum()-sum(before)) > 70 and (not slant or cost(A(before)) < best.fun+4):  # 1本だけ裏返る答えは使わず、隣の指に合わせる。柄に食い込む時は裏返す
            y = A(before)
        out.append([round(float(v), 1) for v in y])
    return out


def thumb_to(P, r, goals, hilt=None, fingers=(), sink=.92):
    """親指の3つの点を行き先へ近づけ、節ごとの回転ベクトルにする。fingers=よける指の[点, 太さ]"""
    L, goals = np.linalg.norm(np.diff(P, axis=0), axis=1), A(goals, float)

    def chain(x):
        Q = [P[0]]
        for n in range(3):
            d = x[n*3:n*3+3]
            Q.append(Q[-1]+d/np.linalg.norm(d)*L[n])
        return A(Q)

    def cost(x):
        Q = chain(x)
        c = ((Q[1:]-goals)**2).sum()*3e3
        if hilt is not None:
            s = hilt.gap(along(Q, 8)[8:], r*sink)
            c += (np.minimum(s, 0)**2).sum()*4e5+(np.maximum(s[5:], 0)**2).sum()*5e3
        for q, size in walls:
            far = np.linalg.norm(along(Q, 8)[4:, None]-q[None], axis=2)-r*.95-size*.95
            c += (np.minimum(far.min(1), 0)**2).sum()*4e5
        return c
    walls = [(along(q, 8), size) for q, size in fingers]
    starts = [goals]+([goals+A(d) for d in ([0, -.05, 0], [0, -.03, -.05], [-.03, -.05, -.03])] if walls else [])
    tries = [minimize(cost, np.diff(np.vstack([P[0], g]), axis=0).ravel()/.05, method='Powell', options=dict(maxiter=4000, xtol=1e-3, ftol=1e-5)) for g in starts]
    Q = chain(min(tries, key=lambda m: m.fun).x)
    R, out = np.eye(3), []
    for n in range(3):
        a, b = R@(P[n+1]-P[n]), Q[n+1]-Q[n]
        a, b = a/np.linalg.norm(a), b/np.linalg.norm(b)
        v = np.cross(a, b)
        s = np.linalg.norm(v)
        w = v*0 if s < 1e-9 else v/s*np.arctan2(s, a@b)
        out += [round(float(x), 4) for x in R.T@w]
        R = turn(w)@R
    return out


def around(P, r, x0, y0, z):
    """細く長い親指を柄に巻く行き先: 手前の面を下り、下の面へ腹を当てる"""
    L, T = np.linalg.norm(np.diff(P, axis=0), axis=1), P[0]
    x = x0-r*.9
    a = A([x, max(T[1]-np.sqrt(max(L[0]**2-(x-T[0])**2-(z-T[2])**2, 1e-6)), y0-r*.4), z])
    y = y0-r*.95
    b = A([a[0]+np.sqrt(max(L[1]**2-(a[1]-y)**2, 1e-6)), y, z])
    return [a, b, b+A([L[2], 0, L[2]*.15])]


def shapes(hand, sword, great, great_l, haft):
    digits = [(A(d['line'], float), d['r']) for d in hand['digits']]
    k = digits[4][1]/.0162                       # 親指の太さに合わせた倍率
    T, r = digits[4]
    z = digits[0][0][0][2]                       # 人差し指の付け根
    knuckle = np.mean([P[0][0] for P, _ in digits[:3]])
    out = dict(bare=[x for f in hand.get('bare', [[0, 0, 0]]*4) for x in f]+(thumb_to(T, r, hand['bare_thumb']) if 'bare_thumb' in hand else [0.]*9))
    # 片手剣: 柄の前の面を指の付け根に、上の面を手のひらに合わせて寄せる
    # "thumb_clear" と書いた機体は、親指が曲げた指へ食い込まない所を通る
    clear = lambda f: [(bend(P, A(x)), w) for (P, w), x in zip(digits, f)] if hand.get('thumb_clear') or hand.get('thumb_wrap') else []
    x0, x1, y0, y1 = Hilt(sword).box()
    seat = A(hand['seat']) if 'seat' in hand else np.round([min(0., knuckle+.001-x1), np.clip(hand['palm']+.001-y1, -.03, .012), 0], 3)
    h = Hilt(sword+seat)
    x0, y0, y1 = x0+seat[0], y0+seat[1], y1+seat[1]
    c = (y0+y1)/2
    grip = finger_grip(digits, h)
    wrap = around(T, r, x0, y0, T[0][2]-.02) if hand.get('thumb_wrap') else None
    out['sword'] = [a for f in grip for a in f]+thumb_to(T, r, wrap or [(x0-.017*k, c+.013*k, z-.018*k), (x0-.017*k, c-.038*k, z), (x0+.029*k, y0-.017*k, z+.012*k)], h, clear(grip), 1.04 if wrap else .92)
    # 大剣。柄は右手と左手で逆に傾くので、左手は左手の形にする。槌は柄がほぼまっすぐ通るので、両手とも haft
    for pose, tri in (('great', great), ('great_l', great_l), ('haft', haft)):
        h = Hilt(tri)
        x0, x1, y0, y1 = h.box()
        fingers = finger_grip(digits, h, True, hand.get('open', (25, 0, 0)))
        wrap = around(T, r, x0, y0, T[0][2]-.02) if hand.get('thumb_wrap') else None
        out[pose] = [a for f in fingers for a in f]+thumb_to(T, r, wrap or [(x0-.041*k, (y0+y1)/2+.010*k, z-.026*k), (x0-.021*k, y0-.004*k, z-.016*k), ((x0+x1)/2-.011*k, y0-.030*k, z-.024*k)], h, clear(fingers), 1.04 if wrap else .92)
        gaps = [h.gap(along(bend(P, A(f))), w) for (P, w), f in zip(digits, fingers)]
        print('  ', pose, '食い込みmm', [round(float(-min(g.min(), 0))*1000) for g in gaps], '指先の隙間mm', [round(float(g[-1])*1000) for g in gaps])
    # 握りこぶし: 節の合計が、伸ばした指から見て約270度になるまで曲げ、親指を中指の前に渡す
    fold = hand.get('fist', [[62, 62, 20], [64, 62, 20], [66, 62, 20], [68, 60, 20]])
    i, m = bend(digits[0][0], fold[0]), bend(digits[1][0], fold[1])
    a, b = i[2]+A([-.001, -.026, -.024])*k, m[1]+A([-.018, -.035, -.001])*k
    goals = [(T[0]+a)/2+A([-.006, 0, -.018])*k, a, b]
    if hand.get('thumb_clear'):  # 太い指: 曲げた人差し指の外を回り、人差し指と中指の節の上で閉じる
        lift = A([0, -(r+digits[0][1]), 0])
        tip = (i[1]+i[2]+m[1]+m[2]*3)/6+lift
        over = tip+A([-.70, .02, -.71])*np.linalg.norm(T[3]-T[2])
        goals = [T[0]+A([.18, -.96, -.16])*np.linalg.norm(T[1]-T[0]), over, tip]
    beside = []
    if 'fist_thumb' in hand:  # 親指が中指まで届かない手: 曲げた人差し指の横に沿わせる
        goals, beside = A(hand['fist_thumb']), [(bend(P, A(x)), w) for (P, w), x in zip(digits, fold)]
    out['fist'] = [x for f in fold for x in f]+thumb_to(T, r, goals, None, beside or clear(fold))
    return seat, {p: [round(float(x), 4) for x in out[p]] for p in POSES}


# ---- 頂点がどの節に付くか
def hand_meshes(path):
    d = path.read_bytes()
    n = struct.unpack_from('<I', d, 12)[0]
    j, b = json.loads(d[20:20+n]), d[28+n:]

    def read(i):
        a = j['accessors'][i]
        v = j['bufferViews'][a['bufferView']]
        t = {5126: '<f4', 5123: '<u2', 5125: '<u4'}[a['componentType']]
        c = {'SCALAR': 1, 'VEC3': 3}[a['type']]
        o, s, w = v.get('byteOffset', 0)+a.get('byteOffset', 0), v.get('byteStride', 0), np.dtype(t).itemsize*c
        if s and s != w:
            return np.stack([np.frombuffer(b, t, c, o+s*k) for k in range(a['count'])])
        return np.frombuffer(b, t, a['count']*c, o).reshape(-1, c)
    for node in j['nodes']:
        if 'mesh' in node and '__Hand_R__' in node['name']:
            for p in j['meshes'][node['mesh']]['primitives']:
                P = read(p['attributes']['POSITION']).astype(float)
                I = read(p['indices']).ravel().astype(int) if 'indices' in p else np.arange(len(P))
                yield node['name'].split('__')[2], P, I.reshape(-1, 3)


def follow(hand):
    digits = [(A(d['line'], float), d['r']) for d in hand['digits']]
    fixed = [A(p, float) for p in hand.get('fixed', [])]
    points, count = {}, [0]*6
    for name, P, I in hand_meshes(ROOT/'models/modular'/hand['glb']):
        u, inv = np.unique(np.round(P/1e-4).astype(int), axis=0, return_inverse=True)
        T = inv.ravel()[I]
        _, lab = connected_components(coo_matrix((np.ones(len(T)*2), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (len(u),)*2), False)
        lab, blob, seen = lab[inv.ravel()], bytearray(), set()
        for q in range(lab.max()+1):
            p = P[lab == q]
            near = [np.linalg.norm(p[:, None]-along(Q)[None], axis=2).min(1).mean()/r for Q, r in digits]
            d = int(np.argmin(near))
            still = near[d] > 1.7 or np.ptp(p[:, 2]) > 4.6*digits[d][1] or any(np.linalg.norm(p.mean(0)-f) < .012 for f in fixed)
            count[5 if still else d] += 1
            Q = digits[d][0]
            for v in p:
                bone, mix = 255, 0
                if not still:
                    ds = []
                    for n in range(3):
                        t = (v-Q[n])@(Q[n+1]-Q[n])/((Q[n+1]-Q[n])@(Q[n+1]-Q[n]))
                        ds.append((np.linalg.norm(v-Q[n]-np.clip(t, 0, 1)*(Q[n+1]-Q[n])), n, t))
                    _, n, t = min(ds)
                    long = np.linalg.norm(Q[n+1]-Q[n])
                    root = hand.get('thumb_clear') and d == 4 and n == 0 and t < .5  # 太い親指の付け根は手のひらに残す
                    if d == 4 and n == 0:
                        t = .5
                    if n < 2 and (1-t)*long < .004:
                        mix = int(np.clip(.5*(1-(1-t)*long/.004), 0, .5)*255)
                    if n > 0 and t*long < .004:
                        n -= 1
                        mix = int(np.clip(.5+.5*t*long/.004, .5, 1)*255)
                    bone, mix = (255, 0) if root else (d*3+n, mix)
                key = tuple(int(x) for x in np.round(v*5000))
                if key not in seen:
                    seen.add(key)
                    blob += struct.pack('<hhhBB', *key, bone, mix)
        points[name] = base64.b64encode(bytes(blob)).decode()
    return points, count


def vec(v):
    return 'Vector3(%.5f, %.5f, %.5f)' % tuple(v)


def main():
    hilts = json.load(open(sys.argv[1]))
    hands = json.load(open(HERE/'hands.json'))
    rows = dict(re.findall(r'^    "(\w+)": (\{.*\}),$', OUT.read_text(), re.M)) if OUT.exists() else {}
    rows = {k: v for k, v in rows.items() if k in hands}
    for name in sys.argv[2:] or hands:
        hand = hands[name]
        tri = {w: A(hilts[name][w], float).reshape(-1, 3, 3) for w in ('AMB', 'GS', 'GS_L', 'HMA')}
        seat, poses = shapes(hand, tri['AMB'], tri['GS'], tri['GS_L'], tri['HMA'])
        points, count = follow(hand)
        lines = [A(d['line'], float) for d in hand['digits']]
        rows[name] = '{"seat": %s, "pins": [%s], "axes": [%s], "poses": %s, "points": %s}' % (
            vec(seat), ', '.join(vec(P[n]) for P in lines for n in range(3)), ', '.join(vec(hinge(P)) for P in lines[:4]), json.dumps(poses), json.dumps(points))
        print(name, '寄せる量(mm)', (np.asarray(seat)*1000).round().astype(int).tolist(), '部品の数 人差し指から親指', count[:5], '動かない部品', count[5])
        for p in POSES:
            print('  ', p, '指の曲げの合計', [round(sum(poses[p][i*3:i*3+3])) for i in range(4)])
    OUT.write_text('extends RefCounted\n## 指の節の置き場所、曲がる軸、形ごとの曲げ角（tools/hand_shapes で作る。手で直さない）\n'
                   '## pins=人差し指・中指・薬指・小指・親指の、付け根から3つずつ。seat=片手剣の柄を寄せる量\n'
                   '## poses=4本は同じ並びの角度(正で手のひら側へ曲がる)、親指は節ごとの回転ベクトル(向き×ラジアン)\n'
                   'const HANDS := {\n'+''.join('    "%s": %s,\n' % kv for kv in sorted(rows.items()))+'}\n')


if __name__ == '__main__':
    main()
