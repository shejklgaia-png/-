#!/usr/bin/env python3
"""measure.gd の書き出しから、盾と杭打ち機を下ろす量を求めて scripts/sera_carry_seat.gd の表を書く。
使い方: python3 build.py 書き出しのフォルダ [--check]
"""
import glob, json, os, re, struct, sys
from multiprocessing import Pool
import numpy as np
from scipy.spatial import cKDTree
OK = 3.0        # すき間がこのmm以下なら、触れて見える
KEEP = 5.0      # これ以下のすき間は、もとから直さない
POKE = 2.0      # 腕が盾の表へ突き抜けて見える所が、この広さ(cm2)より増えない所で止める
MOST = 64       # 下ろす量の上限(mm)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../scripts/sera_carry_seat.gd')

def samples(t, step=.004):
    """三角形を細かい点にする"""
    rng = np.random.default_rng(1)
    area = np.linalg.norm(np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0]), axis=1)/2
    n = np.minimum(np.ceil(area/step**2*1.5).astype(int)+1, 6000); i = np.repeat(np.arange(len(t)), n)
    u = rng.random((len(i), 2)); f = u.sum(1) > 1; u[f] = 1-u[f]
    p = np.concatenate([t[i, 0]+u[:, :1]*(t[i, 1]-t[i, 0])+u[:, 1:]*(t[i, 2]-t[i, 0]), t.reshape(-1, 3)])
    return p[np.unique(np.floor(p/.003).astype(int), axis=0, return_index=True)[1]] # 3mmの升に1点だけ残す

def touch(trees, w, down, near):
    """near mm より近い所があるか。上限を小さくすると、探す時間が大きく減る"""
    q = w-down
    return any(np.isfinite(t.query(q, distance_upper_bound=near/1000)[0]).any() for t in trees)

def gap(trees, w, down):
    for near in (3, 6, 12, 25, 50, 100):
        q = w-down; m = min(t.query(q, distance_upper_bound=near/1000)[0].min() for t in trees)
        if np.isfinite(m): return 1000*m
    return 100.

def crop(t, a, m=.09):
    lo = a.min(0)-m; hi = a.max(0)+m
    return t[((t.min(1) < hi) & (t.max(1) > lo)).all(1)]

def drop(cases, axis, w):
    """cases: 姿勢ごとの相手の点の木の組。全部の姿勢で OK 以下になる、いちばん小さい量と、前後のすき間"""
    off = [c for c in cases if not touch(c, w, axis*0, KEEP)]
    if not off: return 0, KEEP, KEEP
    first = max(gap(c, w, axis*0) for c in off)
    for d in range(2, MOST+1, 2):
        if all(touch(c, w, axis*d/1000, OK) for c in cases):
            return d, first, OK
    return None, first, None

def poke(w, a, m, down, g=.006):
    """盾を正面から見て、腕が盾の表より前に出ている広さ(cm2)。m は手から見た盾の置き場所"""
    r = np.array(m[:9]).reshape(3, 3); w = (w-m[9:12])@r.T; a = (a-m[9:12])@r.T+[0, 0, down/1000]
    lo = a[:, :2].min(0)-g; n = np.ceil((a[:, :2].max(0)-lo)/g).astype(int)+1
    def top(p):
        k = np.floor((p[:, :2]-lo)/g).astype(int); ok = ((k >= 0) & (k < n)).all(1); t = np.full(n, -9.)
        np.maximum.at(t, (k[ok, 0], k[ok, 1]), p[ok, 2]); return t
    ta, tw = top(a), top(w)
    return ((ta > tw+.002) & (tw > -8) & (ta > -8)).sum()*(g*100)**2

def now(name):
    return json.loads(re.search(r'const %s := (\{.*\})' % name, open(OUT).read())[1])

def arm(f):
    d = open(f, 'rb').read(); n = struct.unpack_from('<I', d)[0]; h = json.loads(d[4:4+n]); o = 4+n; S = {}; rows = []; had = [now('SHIELD').get(h['arms'], {}), now('PILE').get(h['arms'], {})]
    for kind, i, k, more in h['items']:
        S[kind, i] = (np.frombuffer(d, '<f4', k*3, o).reshape(-1, 3, 3).astype(float), more); o += k*12
    if h['wrist']:
        hand = samples(S['hand', ''][0]); fore = samples(S['fore_l', ''][0]); th = cKDTree(hand); C = {}; near = {}; body = {}
        for held, poses in h['wrist'].items():
            C[held] = []; pts = [hand]
            rots = []
            for what, r in poses: # 向きがほぼ同じ姿勢は、1つだけ使う
                if any(np.abs(np.array(r)-q).max() < .012 for q in rots): continue
                rots.append(np.array(r))
            for r in rots:
                p = fore@r[:9].reshape(3, 3)+r[9:]; pts.append(p); C[held].append([th, cKDTree(p)])
            near[held] = np.concatenate(pts); body[held] = [np.concatenate([hand, p]) for p in pts[1:]]
    for (kind, i), (t, more) in S.items():
        if kind in ('shield', 'lance'):
            held = 'AMB' if kind == 'shield' else 'LNC'
            if held not in h['wrist']: continue
            up = np.array(more[6:9]); t = t+up*had[0].get('LANCE' if kind == 'lance' else i, 0)/1000 # 今の表の分を戻す
            t = crop(t, near[held], .15)
            if not len(t): rows.append((h['arms'], kind, i, None, 999, None, '')); continue
            w = samples(t); d, first, last = drop(C[held], up, w)
            if d:
                base = [poke(w, a, more, 0) for a in body[held]]
                while d > 0 and any(poke(w, a, more, d) > b+POKE for a, b in zip(body[held], base)): d -= 2; last = None
                if last is None: last = max(gap(c, w, up*d/1000) for c in C[held])
            rows.append((h['arms'], kind, i, d, first, last, ''))
        elif kind == 'pile':
            fr = samples(S['fore_r', ''][0]); t = crop(t+[0, had[1].get(i, 0)/1000, 0], fr, .15)
            rows.append((h['arms'], kind, i, *(drop([[cKDTree(fr)]], np.array([0, 1., 0]), samples(t)) if len(t) else (None, 999, None)), ''))
    return rows

if __name__ == '__main__':
    with Pool() as pool:
        R = [r for q in pool.map(arm, sorted(glob.glob(sys.argv[1]+'/*.bin')), 1) for r in q]
    json.dump(R, open(sys.argv[1]+'/rows.json', 'w'), default=float)
    old = body = open(OUT).read()
    for name, kinds in (('SHIELD', ('shield', 'lance')), ('PILE', ('pile',))):
        table = {}
        for a, kind, i, d, first, last, _ in R:
            if kind in kinds and d: table.setdefault(a, {})['LANCE' if kind == 'lance' else i] = d
            if kind in kinds and (last is None or last > KEEP): print('残る', a, i, '%.0f -> %s mm' % (first, last and round(last)))
        body = re.sub(r'const %s := .*' % name, lambda m: 'const %s := %s' % (name, json.dumps(table)), body)
    if '--check' in sys.argv: # 点の取り方で2mmは揺れる
        flat = lambda t: {(a, i): v for a, r in t.items() for i, v in r.items()}
        far = [(n, k) for n in ('SHIELD', 'PILE') for x, y in [(flat(now(n)), flat(json.loads(re.search(r'const %s := (\{.*\})' % n, body)[1])))]
               for k in {*x, *y} if abs(x.get(k, 0)-y.get(k, 0)) > 4]
        print('同じ' if not far else '変わる: %s' % far); sys.exit(bool(far))
    open(OUT, 'w').write(body)
