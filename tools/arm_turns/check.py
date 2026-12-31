"""表を当てた後の、肘が胸へ入る深さと手首の折れを、技ごとに直す前と比べる。ゲームと同じ遅れを入れる。
python3 tools/arm_turns/check.py 測った物のフォルダ [超えてよい量mm]      # 前より深い技を、build.py に渡す形でも書く
"""
import json, os, re, sys
from multiprocessing import Pool
import numpy as np
import build as B
from chest import Chest, save

PULL = 1-np.exp(-1/60/B.LEAD)


def tables():
    each, shared = open(B.EACH).read(), open(B.SHARED).read()
    row = lambda text: {k: json.loads(v) for k, v in re.findall(r'^    "(\w+)": (.*),$', text, re.M)}
    shared, own = (shared.split('const OWN')+[''])[:2]
    return row(shared), {k: B.unpack(v) for k, v in row(own).items()}, row(each.split('const STANCES')[1]), row(each.split('const GRIPS')[1].split('const STANCES')[0])


def one(job):
    folder, arms, combo, (shared, own, stands, grips) = job
    data = json.load(open(os.path.join(folder, arms+'_'+combo+'.json')))[arms]['seq']
    out = {}
    for left in (0, 1):
        chest = Chest(os.path.join(folder, arms+'_chest.npy'), left, 1.)
        table = {k: np.reshape(v, (-1, 4)) if k != 'hold' else v for k, v in {**shared[combo][left], **own.get(arms, {}).get(combo, [{}, {}])[left]}.items()}
        stand = stands[arms].get(combo)
        for rows in data.values():
            now, frames = None, [B.bones(r[2+left], left, grips[arms], combo == 'ROYAL') for r in rows]
            for r, frame in zip(rows, B.drag(frames) if combo == 'ROYAL' else frames):
                clip = B.label(r[0])
                if clip in table and clip != 'hold':
                    t = table[clip]
                    i = np.clip(r[1]*B.RATE, 0, len(t)-1)
                    goal = t[int(i)]+(t[min(int(i)+1, len(t)-1)]-t[int(i)])*(i-int(i))
                else:
                    goal = np.r_[stand[left][1 if r[0].startswith('run') else 2 if r[0].startswith('Boost') else 0] if stand else table['hold'], 1.]
                now = goal if now is None else now+(goal-now)*PULL
                axis = B.hilt(r[2+left], left, grips[arms])[0]
                E, W, H, _ = B.pose(frame, axis, now[:3])
                E0 = frame[0][:, 0]*frame[3]
                a, b = B.angles(E0, E0+frame[1][:, 0]*frame[4], frame[2])[0], B.angles(E, W, H)[0]
                if now[3] < .5:
                    b = min(b, 50.)
                spot = np.array(r[4][left])
                q = np.array([float(chest.deep(spot, E0))*1000, float(chest.deep(spot, E))*1000, a, b])
                out['RL'[left]+clip] = np.maximum(out.get('RL'[left]+clip, q), q)
    return arms, combo, out


def main():
    folder, spare = sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else 10.
    T = tables()
    files = [f[:-5].split('_') for f in sorted(os.listdir(folder)) if f.endswith('.json') and 'NORMAL' not in f]
    with Pool() as pool:
        pool.map(save, {a: (os.path.join(folder, a+'_'+c+'.json'), a, os.path.join(folder, a+'_chest.npy')) for a, c in files}.values(), 1)
        for arms, combo, out in pool.imap(one, [(folder, a, c, T) for a, c in files]):
            bad = [k for k, v in out.items() if v[1] > max(v[0]+spare, 60) and not k.endswith('hold')]
            for k in bad:
                print('%s/%s %-14s 深さ%4.0f→%4.0fmm  手首%4.0f→%4.0f度' % (arms, combo, k, *out[k]))
            if bad:
                print('＝ %s/%s/1=%s' % (arms, combo, ','.join(bad)))


if __name__ == '__main__':
    main()
