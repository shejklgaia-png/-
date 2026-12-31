"""腕が顔へ入る技で、頭を少し引く量を決め、腕の動きの表(assets/arms/poses.gd)の首へ足す。
python3 tools/arm_turns/head.py 測った物のフォルダ 連撃      # 例: ROYAL。numpy, scipy
今の腕の表を当てた形で決める。先に build.py で腕の表を作り、その後に測り直して、もう一度 build.py を回す。
"""
import base64, gzip, json, os, re, sys
from multiprocessing import Pool
import numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial.transform import Rotation as R
import build as B
import check
from chest import Head, TOP, STEP

A = np.array
POSES = os.path.join(B.HERE, '../../assets/arms/poses.gd')
TURN = np.stack(np.meshgrid(np.arange(-14, 15, 3.5), A([-10, 0, 10.]), np.arange(-14, 15, 3.5), indexing='ij'), -1).reshape(-1, 3)      # 選べる回し方(回転ベクトル、度。胸から見て)
TURN = TURN[np.linalg.norm(TURN, axis=1) < 14.1]      # 14度より引くと、首を引っこめて見える
MARGIN, SIZE = 8., 16.               # あけたいすき間(mm)、回す量の目安(度)


def bank():
    text = open(POSES).read()
    return text, {m[1]: json.loads(m[2]) for m in re.finditer(r'^    "(\w+)": (\{"start".*\}),?$', text, re.M)}


def one(job):
    """1機: 技ごとに、コマ×回し方の悪さ(入る深さの2乗)"""
    folder, arms, combo, clips, (shared, own, _, grips) = job
    data = json.load(open(os.path.join(folder, arms+'_'+combo+'.json')))[arms]
    if not data.get('head'):
        return {}
    out, tips = {}, []
    for left in (0, 1):
        head = Head(os.path.join(folder, arms+'_head.npy'), data['skin'], left)
        head.skin = {k: A(v) for k, v in data['skin'].items()}
        table = {k: np.reshape(v, (-1, 4)) if k != 'hold' else A(v, float) for k, v in {**shared[combo][left], **own.get(arms, {}).get(combo, [{}, {}])[left]}.items()}
        for k, rows in data['seq'].items():
            if k == 'hold':
                continue
            now, best = None, out.setdefault(k, np.zeros((clips[k]['total']+1, len(TURN))))
            for r, frame in zip(rows, B.drag([B.bones(r[2+left], left, grips[arms], True) for r in rows])):
                c = B.label(r[0])
                goal = B.read(table[c], r[1]) if c in table and c != 'hold' else table['hold'][:3]
                now = goal if now is None else now+(goal-now)*check.PULL
                n = int(round(r[1]*60))+(clips[k]['length'] if c[0] == '<' else 0)
                if c not in (k, '<'+k) or n >= len(best) or n % 2:
                    continue
                E, W, H, _ = B.pose(frame, B.hilt(r[2+left], left, grips[arms])[0], now[None])
                P = head.points(A(r[4][left])*head.flip, E[0], W[0], H[0], frame)*head.flip
                base, o = R.from_quat(r[5][0]).as_matrix(), A(r[5][1])
                far = lambda x: map_coordinates(head.d, ((x-TOP)/STEP).reshape(-1, 3).T, order=1, mode='nearest').reshape(x.shape[:-1])*1000
                P = P[far((P-o)@base) < 130]
                if len(P):               # 首の付け根のまわりに頭を回す = 点を逆へ回す
                    x = np.einsum('cji,nj->cni', R.from_rotvec(TURN, degrees=True).as_matrix(), P-A(data['neck']))+A(data['neck'])
                    best[n] = np.maximum(best[n], np.maximum(MARGIN-far((x-o)@base).min(1), 0)**2)
    for v in out.values():
        i = np.arange(1, len(v)-1, 2)
        v[i] = (v[i-1]+v[i+1])/2
    return out


def choose(cost, start, length):
    """悪さと、1コマの変化が一番小さい並び。start から始めて、技の終わりで元の姿勢へ戻す"""
    apart, size = ((TURN[:, None]-TURN[None])**2).sum(-1), (TURN**2).sum(1)
    cost = cost/12**2+size/SIZE**2*.6+(TURN[:, 1]/15)**2*.2
    cost[0] += ((TURN-start)**2).sum(1)*5
    cost[length:] += size*5
    move, V, back = apart/3.5**2*.5+np.maximum(np.sqrt(apart)-7.5, 0)**2, cost[0], []
    for c in cost[1:]:
        m = V[None]+move
        back.append(m.argmin(1))
        V = m.min(1)+c
    path = [int(V.argmin())]
    for j in back[::-1]:
        path.append(int(j[path[-1]]))
    x = TURN[path[::-1]].copy()
    for _ in range(10):
        x[1:-1] = (x[:-2]+2*x[1:-1]+x[2:])/4
        x[0], x[-1] = start, 0
    return x


def main():
    folder, combo = sys.argv[1:3]
    text, clips = bank()
    names = [f[:-len(combo)-6] for f in sorted(os.listdir(folder)) if f.endswith('_'+combo+'.json')]
    with Pool() as pool:
        X = [x for x in pool.map(one, [(folder, a, combo, clips, check.tables()) for a in names], 1) if x]
    rows = np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"', text)[1])), '<i2').reshape(-1, 96).copy()
    done, todo = {}, list(X[0])
    while todo:                       # 前の技の途中からつながる技は、前の技が決まってから
        k = next(k for k in todo if not [p for p in clips[k]['from'] if p in todo])
        todo.remove(k)
        ahead = [p for p in clips[k]['from'] if p in done]
        x = done[k] = choose(np.mean([v[k] for v in X], 0), done[ahead[0]][clips[ahead[0]]['cancel']] if ahead else np.zeros(3), clips[k]['length'])
        at = slice(clips[k]['start'], clips[k]['start']+len(x))
        q = rows[at, 12:16]/32767.
        new = (R.from_rotvec(x, degrees=True)*R.from_quat(q)).as_quat()
        new *= np.where((new*q).sum(1) < 0, -1, 1)[:, None]
        rows[at, 12:16] = np.where(np.linalg.norm(x, axis=1)[:, None] > .05, np.round(new*32767), rows[at, 12:16])
        print('%-9s 頭を引く量 最大%.0f度 1コマ%.1f度' % (k, np.linalg.norm(x, axis=1).max(), np.linalg.norm(np.diff(x, axis=0), axis=1).max()))
    text = re.sub(r'const FRAMES = "[^"]+"', lambda m: 'const FRAMES = "'+base64.b64encode(gzip.compress(rows.astype('<i2').tobytes(), 9, mtime=0)).decode()+'"', text)
    open(POSES, 'w').write(text)


if __name__ == '__main__':
    main()
