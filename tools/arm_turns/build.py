"""大剣と長剣で、手首と前腕を人の範囲に収める回し方の表を作る。使い方は README_ja.md。
python3 tools/arm_turns/build.py 測った物のフォルダ [胸を見る機体[:右の重さ[:左の重さ]] …]
"""
import os
os.environ['OMP_NUM_THREADS'] = '1'
import base64, itertools, json, re, sys
from concurrent.futures import ThreadPoolExecutor
from multiprocessing import Pool
import numpy as np
from chest import Chest, Head, save

A, D, Rd = np.array, np.degrees, np.radians
TILT = Rd(22.)                       # 剣が手から離れている間に使う、柄の傾き
HERE = os.path.dirname(os.path.abspath(__file__))
EACH, SHARED = [os.path.join(HERE, '../../assets', n) for n in ('arm_turns.gd', 'arm_turns_combo.gd')]
# 選べる回し方: 柄まわり、肘の向き、斜めの握り(度)
PS, PH, CH = np.arange(-110, 111, 10.), np.arange(-130, 131, 13.), A([-32, -16, 0, 12.])
S = np.stack(np.meshgrid(PS, PH, CH, indexing='ij'), -1).reshape(-1, 3)


def matrix(q, left):
    """四元数を行列へ。左手は鏡にして、右手と同じ式で扱う"""
    x, y, z, w = q
    if left:
        y, z = -y, -z
    n = np.sqrt(x*x+y*y+z*z+w*w)
    x, y, z, w = x/n, y/n, z/n, w/n
    return A([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def unit(v):
    return v/(np.linalg.norm(v, axis=-1, keepdims=True)+1e-12)


def about(axis, t):
    K = A([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3)+np.sin(t)[..., None, None]*K+(1-np.cos(t))[..., None, None]*(K@K)


def bones(row, left, grip, whole=False):
    """上腕、前腕、手の向きと、上腕と前腕の長さ、手首から見た [手のひらの中心, 柄の向き(離した手は0), 肘を張る向き, (縮めない長さ, 柄に沿ってずらせる端と端)]。whole: 伸び切っていた腕を縮めない連撃"""
    fore, elbow, chest = [matrix(q, left) for q in row[:3]]   # 手/前腕、前腕/上腕、前腕/胸
    U = chest@elbow.T
    return U, chest, chest@fore, *row[5], palm(row[3], row[4], left, grip, whole, U[:, 0]*row[5][0])


def palm(q, p, left, grip, whole, elbow):
    """手のひらの中心、握っている柄の向きと、柄に沿ってずらせる端と端(sera_arm_limits.gd の _seat と同じ)"""
    flip = A([-1, 1, 1]) if left else A([1, 1, 1])
    G, way = A([grip[2*left], grip[2*left+1], 0.]), matrix(q, 0)[:, 2]*flip
    along = (G-A(p)*flip)@way
    gap = np.linalg.norm(A(p)*flip+way*along-G)
    mine = (1-smooth(.075, .13, gap))*(1-smooth(.12, .18, abs(along-np.clip(along, -.34, -.02))))*whole
    return A([G, way*mine, elbow, [0, np.clip(-.40-along, -.12, 0), np.clip(.02-along, 0, .12)]])


def drag(frames):
    """1つの並びを順に見て、ゲームと同じ形にする。腕が伸び切って肘の向きが決まらないコマは、前のコマの向きを使う"""
    out, side = [], None
    for U, F, H, LU, LF, (G, rail, _, (_, low, high)) in frames:
        elbow, wrist = U[:, 0]*LU, U[:, 0]*LU+F[:, 0]*LF
        way = unit(wrist)
        off = elbow-way*(way@elbow)
        sure = smooth(.02, .08, np.linalg.norm(off))
        if side is not None:
            side = unit(side-way*(way@side))
        side = unit(off) if side is None else unit(side*(1-sure)+unit(off)*sure)
        long = np.linalg.norm(wrist)
        out.append((U, F, H, LU, LF, A([G, rail, side, [long*smooth(.86, .95, long/(LU+LF)), low, high]])))
    return out


def hilt(row, left, grip):
    """手から見た柄の軸と、手のひらの中心から柄までの距離 → (軸, 柄を持つ重さ)"""
    B, p = matrix(row[3], 0), A(row[4])
    flip = A([-1, 1, 1]) if left else A([1, 1, 1])
    g = B.T@(A([grip[2*left], grip[2*left+1], 0.])*flip-p)
    weight = float(1-smooth(.08, .22, np.hypot(g[0]-.005, g[1]-np.clip(g[1], 0, .05))))
    axis = B[:, 2]*flip
    axis = axis*(1 if axis[2] > 0 else -1)
    return (axis if axis[2] > .5 and weight > .5 else A([-np.sin(TILT), 0, np.cos(TILT)])), weight


def pose(frame, axis, x):
    """回した後の肘、手首、手の向き、届かない距離"""
    U, F, H, LU, LF, G0 = frame
    x = Rd(x)
    E0 = U[:, 0]*LU
    G0, rail, aim, (least, low, high) = G0      # least: 伸び切っていた腕は、この長さより縮めない
    grip = E0+F[:, 0]*LF+H@G0
    hand = H@about(axis, x[..., 0])@about(A([0, 1, 0]), x[..., 2])
    W = grip-hand@G0
    full = (LU+LF)*np.clip(np.linalg.norm(E0+F[:, 0]*LF)/(LU+LF), .995, .9999)
    mine = np.linalg.norm(rail)
    rail = H@rail/max(mine, 1e-9)
    if mine:                         # 届かない所と、伸び切っていた腕が縮む所は、柄に沿って持ち替える
        near, size = W@rail, (W*W).sum(-1)
        want = np.clip(np.sqrt(size), least, full)
        slide = -near+np.where(near < 0, -1, 1)*np.sqrt(np.maximum(near**2-size+want**2, 0))
        W = W+(np.clip(slide, low, high)*np.minimum(np.abs(near)/.05, 1)*(want**2 != size)*mine)[..., None]*rail
    d = np.linalg.norm(W, axis=-1)
    far, way, d = np.maximum(d-full, 0), W/d[..., None], np.clip(d, min(least, full), full)
    q = (d*d+LU*LU-LF*LF)/(2*d)
    out = unit(aim-way*(way@aim)[..., None])
    side = np.cross(way, out)
    c, s = np.cos(x[..., 1])[..., None], np.sin(x[..., 1])[..., None]
    return way*q[..., None]+(out*c+side*s)*np.sqrt(np.maximum(LU*LU-q*q, 0))[..., None], way*d[..., None], hand, far


def angles(E, W, H):
    """手首の折れ、前腕のねじれ(度)、肘の曲がり(sin)"""
    u, f = unit(E), unit(W-E)
    c = np.clip((f*H[..., :, 0]).sum(-1), -1, 1)
    n = np.cross(u, f)
    s = np.linalg.norm(n, axis=-1)
    n = n/(s[..., None]+1e-9)
    b = H[..., :, 1]
    k = np.cross(H[..., :, 0], f)
    b = b*c[..., None]+np.cross(k, b)+k*(k*b).sum(-1, keepdims=True)/(1+c+1e-3)[..., None]   # 手首を最短で戻した甲
    return D(np.arccos(c)), np.abs(D(np.arctan2((np.cross(n, b)*f).sum(-1), (n*b).sum(-1)))), s


PRIOR = 1.                           # 今の表に近い物を選ぶ強さ
RATE = 60                            # 表の1秒あたりの数
LEAD = .045                          # ゲームは表へ 0.045 秒かけて寄る(sera_arm_limits.gd の FOLLOW)。その分だけ先の値を書く


def price(frames, hilts, chest=None, spots=None, tops=None, head=None, tips=None):
    """コマごと、回し方ごとの悪さ: 手首50度、ねじれ75度を超えた分、届かない分、回す量"""
    cost = np.zeros((len(frames), len(S)))
    for i, (frame, (axis, hold)) in enumerate(zip(frames, hilts)):
        E, W, H, far = pose(frame, axis, S)
        wrist, twist, s = angles(E, W, H)
        lean = D(np.arctan2(axis[0], axis[2]))-S[:, 2]*-1          # 柄が指先の側(マイナス)へ傾く角度
        cost[i] = (np.maximum(wrist-50, 0)**2/200+np.maximum(twist-75, 0)**2/120*smooth(.1, .3, s))*min(1, hold*2)**2+(far*1000)**2/60
        cost[i] += (S[:, 0]/70)**2*.4+(S[:, 1]/90)**2*.5+(S[:, 2]/24)**2*.2+(np.maximum(np.abs(lean+15)-20, 0)/15)**2
        if chest:
            cost[i] += chest.cost(A(spots[i]), E, W)
            if tops is not None:
                cost[i] += chest.over(A(spots[i]), E, tops[i])
        if head:
            cost[i] += head.cost(tips[i], A(spots[i]), E, W, H, frame)
        if hold < .5:
            cost[i] += (S[:, 0]/25)**2+(S[:, 1]/40)**2
    return cost


def solve(cost, pins, stiff=1.):
    """悪さと、1コマの変化が一番小さい並び(ビタビ)。stiff: 大きいほど、ゆっくり回す"""
    for i, pin in enumerate(pins):
        if pin is not None:
            cost[i] = (((S-pin)/A([8, 10, 12.]))**2).sum(1)*40
    n = (len(PS), len(PH), len(CH))
    move = [((a[:, None]-a[None])/w)**2*stiff for a, w in ((PS, 19.), (PH, 19.), (CH, 10.))]
    V, back = cost[0].reshape(n), []
    for i in range(1, len(cost)):
        best = []
        for k in range(3):
            Y = np.moveaxis(V, k, -1)[..., None, :]+move[k]
            j = Y.argmin(-1)
            V = np.moveaxis(np.take_along_axis(Y, j[..., None], -1)[..., 0], -1, k)
            best.append(np.moveaxis(j, -1, k))
        back.append(best)
        V = V+cost[i].reshape(n)
    k = list(np.unravel_index(V.argmin(), n))
    path = [k[:]]
    for best in back[::-1]:
        for q in (2, 1, 0):
            k[q] = int(best[q][tuple(k)])
        path.append(k[:])
    x = A([[PS[a], PH[b], CH[c]] for a, b, c in path[::-1]])
    for _ in range(4):
        P = np.vstack([x[:1], x, x[-1:]])
        x = (P[:-2]+2*P[1:-1]+P[2:])/4
        x = A([x[i] if pins[i] is None else pins[i] for i in range(len(x))])
    return x


def stances(cost):
    """待機、走り、ブーストの回し方。肘は40度まで(それ以上は構えの形が変わる)。3つの間で大きく動かさない"""
    fit = np.where(np.abs(S[:, 1]) <= 40)[0]
    x, cost = S[fit], cost[:, fit]
    apart = (((x[:, None]-x[None])/A([25, 8, 20.]))**2).sum(-1)      # 肘の向きは特に離さない。離れると、走り出しで肘が胸を横切る
    run, boost = cost[1]+apart, cost[2]+apart
    i = (2*cost[0]+run.min(1)+boost.min(1)).argmin()
    return [x[k].astype(int).tolist() for k in (i, run[i].argmin(), boost[i].argmin())]


def label(clip):
    if clip == 'Wait_motion' or clip.startswith(('run', 'Boost')):
        return 'hold'
    return clip.replace('Claw_0_', '').replace('Claw_Return_', '<')


def read(table, t):
    i = np.clip(t*RATE, 0, len(table)-1)
    a = int(i)
    b = min(a+1, len(table)-1)
    return (table[a]+(table[b]-table[a])*(i-a))[:3]


def side(group, left, still, chests, keep=False, stand=None, stiff=1., done={}, whole=False, prior=None, heads=None):
    """片腕の表。group=[(動き, 柄の中心)]。2機より多い時は、どの機体でも悪くならない1つの表にする。still=構えを変えない(ロイヤル)"""
    table, report = {}, []
    lead = group[0][0]

    def lines(k, limit=10**6):
        rows = [seqs[k] for seqs, _ in group]
        n = min(limit, *map(len, rows))
        out = []
        for q, (_, g), chest, head in zip(rows, group, chests, heads or [None]*len(rows)):
            frames, spots, tops = [bones(r[2+left], left, g, whole) for r in q[:n]], [r[4][left] for r in q[:n]], None
            frames = drag(frames) if whole else frames
            if keep:                  # 直す前の、その技でいちばん深い所
                deep = A([float(chest.deep(A(p), f[0][:, 0]*f[3])) for f, p in zip(frames, spots)])
                clip = A([label(r[0]) for r in q[:n]])
                tops = [max(deep[clip == c].max(), 0) for c in clip]
            out.append((frames, [hilt(r[2+left], left, g) for r in q[:n]], chest, spots, tops, head, [r[5] for r in q[:n]] if head else None))
        return out

    def total(parts):
        with ThreadPoolExecutor(2) as pool:
            return np.mean(list(pool.map(lambda part: price(*part), parts)), 0)
    # 構えは、待機と走りとブーストに同じ値を使う
    both = total(lines('hold')).sum(0)+2*total(lines(next(iter(lead)), 1))[0]
    table['hold'] = np.zeros(3) if still else S[both.argmin()] if stand is None else A(stand, float)
    table.update(done)                # 今の表のまま使う技
    own = lambda k: {label(r[0]) for r in lead[k]} & {k, '<'+k} or {label(r[0]) for r in lead[k]}      # ノーマルは「3段」のように、並びの名前が技の名前でない
    todo = [k for k in lead if own(k)-set(table)]
    while todo:                       # 前の技の表ができた物から
        ready = lambda k: all(c in table for c in {label(r[0]) for r in lead[k]}-{k, '<'+k})
        k = next((k for k in todo if ready(k)), todo[0])
        todo.remove(k)
        parts = lines(k)
        rows = lead[k][:len(parts[0][0])]
        names, times = [label(r[0]) for r in rows], [r[1] for r in rows]
        cost = total(parts)
        if prior:                     # 今の表から、要る分だけ離れる。技のつなぎで腕が跳ねない
            for i, (c, t) in enumerate(zip(names, times)):
                if c != 'hold' and c in prior:
                    cost[i] += (((S-read(prior[c], t))/A([45, 40, 25.]))**2).sum(1)*PRIOR
        x = solve(cost, [table['hold'] if c == 'hold' else read(table[c], t) if c in table else None for c, t in zip(names, times)], stiff)
        for name, g in itertools.groupby(range(len(rows)), lambda i: names[i]):
            g = list(g)
            if name in table:
                continue
            T = [times[i] for i in g]
            Y = np.c_[x[g], [parts[0][1][i][1] for i in g]]
            table[name] = A([np.interp(np.arange(int(np.ceil(T[-1]*RATE))+1)/RATE, T, Y[:, j]) for j in range(4)]).T
            for q, (frames, hilts, *_) in enumerate(parts):
                o = []
                for i in g:
                    if hilts[i][1] > .5:
                        U, F, H, LU, LF, _ = frames[i]
                        (a, b, s), (c, d, e) = angles(U[:, 0]*LU, U[:, 0]*LU+F[:, 0]*LF, H), angles(*pose(frames[i], hilts[i][0], x[i])[:3])
                        o.append([a, b*(s > .25), c, d*(e > .25)])
                if o:
                    report.append((name, q, '右左'[left], *A(o).max(0).round().astype(int).tolist()))
    return table, report


def grips(row):
    """その機体で、手首から見た柄の中心(指先, 甲)"""
    out = []
    for left in (0, 1):
        B, p = matrix(row[2+left][3], 0), A(row[2+left][4])
        q = B@A([.005, 0, 0])+p
        q = q-B[:, 2]*(q[2]/B[2, 2])
        out += [round(abs(q[0]), 4), round(q[1], 4)]
    return out


def one(job):
    folder, combo, names, left, weights, before, *own = job      # before: 今の表。own: True はその機体だけの表、'構え' は構えだけ
    group, chests, heads = [], [], []
    for arms in names:
        data = json.load(open(os.path.join(folder, arms+'_'+combo+'.json')))[arms]
        group.append((data['seq'], grips(next(iter(data['seq'].values()))[0])))
        chests.append(Chest(os.path.join(folder, arms+'_chest.npy'), left, weights[left] if weights else .5))
        if combo == 'ROYAL':
            heads.append(Head(os.path.join(folder, arms+'_head.npy'), data['skin'], left))
    seqs, grip = group[0]
    stance = {}
    for k in [k for k in seqs if k.startswith('構え_')]:      # 待機、走り、ブースト
        rows, spots = [r[2+left] for r in seqs[k]], [r[4][left] for r in seqs[k]]
        frames, chest = [bones(r, left, grip) for r in rows], chests[0]      # 飛び飛びのコマなので drag は使わない
        kind = A([1 if r[0].startswith('run') else 2 if r[0].startswith('Boost') else 0 for r in seqs[k]])
        deep = A([max(float(chest.deep(A(p), f[0][:, 0]*f[3])), 0) for f, p in zip(frames, spots)])
        cost = price(frames, [hilt(r, left, grip) for r in rows], chest, spots, [deep[kind == q].max() for q in kind])
        stance[k[3:]] = stances(A([(cost[kind == q].mean(0)+cost[kind == q].max(0))/2 for q in (0, 1, 2)]))      # 1周りの、ならした悪さと一番悪いコマ
    if own == ['構え']:
        return combo, names, left, grip, stance, None, []
    group = [({k: v for k, v in q.items() if not k.startswith('構え_')}, g) for q, g in group]
    return combo, names, left, grip, stance, *side(group, left, combo == 'ROYAL', chests, True, *own[1:], whole=combo == 'ROYAL', prior=before, heads=heads)


def ahead(k, v, lead=LEAD):
    """構えのほかは、回し方を lead 秒だけ先へずらす"""
    if k == 'hold':
        return v
    i = np.arange(len(v))
    return np.c_[A([np.interp(i+lead*RATE, i, v[:, j]) for j in range(3)]).T, v[:, 3]]


def write(table):
    text = lambda v, k: '[%s]' % ', '.join('%g' % (round(x) if j % 4 < 3 or k == 'hold' else round(x, 1)) for j, x in enumerate(np.ravel(v)))
    return '[%s]' % ', '.join('{%s}' % ', '.join('"%s": %s' % (k, text(ahead(k, v), k)) for k, v in t.items()) for t in table)


def pack(own):
    """機体だけの表を、値に130を足した1バイトずつの文字にする（重さは10倍）"""
    byte = lambda v: base64.b64encode(bytes(int(min(max(round(x*(10 if i % 4 == 3 else 1)), -130), 125)+130) for i, x in enumerate(v))).decode()
    return {combo: [{k: byte(np.ravel(v).tolist()) for k, v in side.items()} for side in sides] for combo, sides in own.items()}


def unpack(own):
    row = lambda v: v if isinstance(v, list) else [(x-130)*(.1 if i % 4 == 3 else 1) for i, x in enumerate(base64.b64decode(v))]
    return {combo: [{k: row(v) for k, v in side.items()} for side in sides] for combo, sides in own.items()}


def main():
    folder, near, alone, heavy = sys.argv[1], {}, {}, {}
    for word in sys.argv[2:]:           # 機体/連撃/重さ=技,技… は、その機体だけの表にする技
        if '=' in word:
            a, combo, w = word.split('=')[0].split('/')
            alone[a, combo], heavy[a, combo] = word.split('=')[1].split(','), [float(x) for x in (w+':1').split(':')[:2]]
    near = {a: ([float(x) for x in w] or [1.]) for a, *w in (x.split(':') for x in sys.argv[2:] if '=' not in x and x != '構え')}
    near = {a: [w[0], w[-1]] for a, w in near.items()}
    files = [f[:-5].split('_') for f in sorted(os.listdir(folder)) if f.endswith('.json')]
    turns = dict(re.findall(r'^    "(\w+)": (\[\{.*\}\]),$', open(EACH).read(), re.M))
    # もう表にある機体は、ノーマルの構えを変えない。作り直す時は、その行を先に消す
    jobs = [(folder, 'NORMAL', [a], left, near.get(a), {k: ahead(k, np.reshape(v, (-1, 4)), -LEAD) for k, v in json.loads(turns[a])[left].items() if k != 'hold'} if a in turns else None, True, json.loads(turns[a])[left]['hold'] if a in turns else None) for a, c in files if c == 'NORMAL' for left in (0, 1)]
    for combo in ('FLOW', 'GHEAVY', 'ROYAL'):
        group = [a for a, c in files if c == combo and not alone]
        jobs += [(folder, combo, group, left, None, None) for left in (0, 1) if group]
    each, shared = open(EACH).read(), open(SHARED).read() if os.path.exists(SHARED) else ''
    stands = dict(re.findall(r'^    "(\w+)": (\{.*\}),$', each, re.M))
    combos = dict(re.findall(r'^    "(\w+)": (\[\{.*\}\]),$', shared, re.M))
    owns = {k: unpack(json.loads(v)) for k, v in re.findall(r'^    "(\w+)": (\{".*\}),$', shared.split('const OWN')[-1], re.M)} if 'const OWN' in shared else {}
    if '構え' in sys.argv:
        jobs = [(folder, 'NORMAL', [a], left, None, None, '構え') for a, c in files if c == 'NORMAL' for left in (0, 1)]
    if alone:
        for (a, combo), (w, stiff) in heavy.items():
            for left in (0, 1):
                now = {**json.loads(combos[combo])[left], **owns.get(a, {}).get(combo, [{}, {}])[left]}
                stand = json.loads(stands[a])[combo][left][0] if combo != 'ROYAL' else None
                done = {k: ahead(k, np.reshape(v, (-1, 4)), -LEAD) for k, v in now.items() if k != 'hold' and 'RL'[left]+k not in alone[a, combo]}
                jobs.append((folder, combo, [a], left, [w]*2, None, True, stand, stiff, done))
    spots = dict(re.findall(r'^    "(\w+)": (\[[-0-9., ]+\]),$', each, re.M))
    first, right = {}, {}
    with Pool() as pool:
        pool.map(save, {a: (os.path.join(folder, a+'_'+c+'.json'), a, os.path.join(folder, a+'_chest.npy')) for a, c in files}.values(), 1)
        for combo, names, left, grip, stance, table, report in pool.imap(one, jobs):
            if not left:
                first, right = table, stance
            elif table is None:
                stands[names[0]] = json.dumps({k: [right[k], stance[k]] for k in stance})
            elif alone:
                sides = [{k: v for k, v in t.items() if 'RL'[i]+k in alone[names[0], combo]} for i, t in enumerate((first, table))]
                old = owns.setdefault(names[0], {}).setdefault(combo, [{}, {}])
                for o, new in zip(old, json.loads(write(sides))):
                    o.update(new)
            elif combo == 'NORMAL':
                turns[names[0]], spots[names[0]] = write([first, table]), json.dumps(grip)
                stands[names[0]] = json.dumps({k: [right[k], stance[k]] for k in stance})
            else:
                combos[combo] = write([first, table])
            for name, q, *r in report:
                print('%s %s %s %s 手首%d→%d ねじれ%d→%d' % (names[q], combo, name, r[0], r[1], r[3], r[2], r[4]))
    rows = lambda d: ''.join('    "%s": %s,\n' % kv for kv in sorted(d.items()))
    note = '## [右, 左] → 動きの名前（hold は構え、< は戻り） → 1/60秒ごとの 柄まわり、肘、斜めの握り(度)、柄を持つ重さ\n'
    open(EACH, 'w').write('extends RefCounted\n## 大剣・大斧・長剣のノーマルの連撃で、手首と前腕を人の範囲に収める回し方（tools/arm_turns で作る。手で直さない）\n'
                          + note+'const TURNS := {\n'+rows(turns)+'}\n## 手首から見た柄の中心(m)。右の指先向き、右の甲向き、左の指先向き、左の甲向き\nconst GRIPS := {\n'+rows(spots)
                          +'}\n## ヘヴィとフロウの構え [右, 左] → [待機, 走り, ブースト] の 柄まわり、肘、斜めの握り(度)。技の表の hold の代わりに使う\nconst STANCES := {\n'+rows(stands)+'}\n')
    open(SHARED, 'w').write('extends RefCounted\n## ヘヴィ・フロウ・ロイヤルの回し方。全機で共通（tools/arm_turns で作る。手で直さない）\n'
                            + note+'const TURNS := {\n'+rows(combos)+'}\n## 共通の表だと、肘が前より深く胸へ入る機体と技だけの表。共通の表より先に読む。中身は詰めた文字（sera_arm_limits.gd の _open）\nconst OWN := {\n'+rows({k: json.dumps(pack(v)) for k, v in owns.items()})+'}\n')


if __name__ == '__main__':
    main()
