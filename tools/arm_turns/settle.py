"""機体だけの表の仕上げ。作り方の違う表をいくつか渡し、技ごとに、肘の深さ、手首、肘の速さが前より悪くならない物を選ぶ。
python3 tools/arm_turns/settle.py 測った物のフォルダ 前の表.gd 比べる表.gd…      # 今の表も候補。弱めた物(半分、0)も試す
"""
import json, os, sys
from multiprocessing import Pool
import numpy as np
import build as B
import check as K
from chest import Chest


def ready(rows, left, grip):
    """コマごとに変わらない物を先に出す"""
    return [(B.label(r[0]), r[1]*B.RATE, 1 if r[0].startswith('run') else 2 if r[0].startswith('Boost') else 0,
             B.bones(r[2+left], left, grip), *B.hilt(r[2+left], left, grip), np.array(r[4][left])) for r in rows]


def walk(rows, T, stand, chest):
    """1つの並びを、ゲームと同じ遅れで動かす → 技ごとの [深さ, 手首, ねじれ, 肘の速さ] の一番悪い所。T が無ければ回さない"""
    now, last, out = None, None, {}
    for clip, i, way, frame, axis, hold, spot in rows:
        if T is None:
            goal = np.array([0, 0, 0, 1.])
        elif clip in T:
            t = T[clip]
            i = min(max(i, 0), len(t)-1)
            goal = t[int(i)]+(t[min(int(i)+1, len(t)-1)]-t[int(i)])*(i-int(i))
        else:
            goal = stand[way]
        now = goal if now is None else now+(goal-now)*K.PULL
        E, W, H, _ = B.pose(frame, axis, now[:3])
        a, b, s = B.angles(E, W, H)
        v = 0. if last is None else np.linalg.norm(E+spot-last)*60
        last = E+spot
        q = np.array([float(chest.deep(spot, E))*1000, a if hold > .5 else 0, b if hold > .5 and s > .25 else 0, v])
        out[clip] = np.maximum(out.get(clip, q), q)
    return out


def bad(new, old, was):
    """new=今、old=直す前、was=前の表。0なら、どれも悪くなっていない"""
    room = lambda x, top, step: max(x-top, 0)/step
    return room(new[0], max(old[0], 50)+5, 10)+room(new[1], max(min(old[1], 95), was[1], 85)+2, 5)+room(new[2], max(old[2], was[2], 110)+5, 20)+room(new[3], max(old[3], was[3], 8)*1.15, 2)


def one(job):
    folder, arms, combo, books = job
    seqs = json.load(open(os.path.join(folder, arms+'_'+combo+'.json')))[arms]['seq']
    picks, notes = [{}, {}], []
    for left in (0, 1):
        chest = Chest(os.path.join(folder, arms+'_chest.npy'), left, 1.)
        grip = books[0][3][arms]
        full = lambda t: {k: np.reshape(v, (-1, 4)) for k, v in t.items() if k != 'hold'}
        data = {k: ready(q, left, grip) for k, q in seqs.items()}
        shared = [full(b[0][combo][left]) for b in books]
        own = [full(b[1].get(arms, {}).get(combo, [{}, {}])[left]) for b in books]
        stand = [b[2][arms][combo][left] if combo in b[2][arms] else [b[0][combo][left]['hold']]*3 for b in books]
        stand = [[np.r_[x, 1.] for x in q] for q in stand]
        T = {**shared[0], **own[0]}
        tour = lambda t, n, only=None: {k: walk(q, t, stand[n], chest) for k, q in data.items() if only is None or any(r[0] == only for r in q)}
        worst = lambda runs, clip: np.max([o[clip] for o in runs.values() if clip in o], 0)
        old, was, runs = tour(None, 0), tour({**shared[1], **own[1]}, 1), tour(T, 0)
        clips = [c for c in T if any(c in o for o in runs.values())]
        near = lambda runs, clip: sum(bad(worst(runs, c), worst(old, c), worst(was, c))*(1 if c == clip else .5) for c in clips if any(c in o for o in runs.values()))
        mine = set(own[0])
        for _ in range(2):
            for c in clips:
                now = {k: o for k, o in runs.items() if c in o}
                score = near(now, c)
                if c not in mine and bad(worst(now, c), worst(old, c), worst(was, c)) == 0:
                    continue
                tries = [shared[0][c]] if c in mine else []
                if score > 0:
                    more = [t[c] for t in own+shared if c in t and len(t[c]) == len(T[c])]
                    tries += more+[m*[.5, .5, .5, 1] for m in more]+[T[c]*[0, 0, 0, 1]]
                for n, row in enumerate(tries):
                    new = tour({**T, c: row}, 0, c)
                    s = near(new, c)
                    if s < score-.05 or (n == 0 and c in mine and s <= score):
                        score, T[c] = s, row
                        runs.update(new)
                        mine = mine-{c} if n == 0 and c in mine else mine|{c}
        for c in sorted(mine):
            picks[left][c] = T[c]
        for c in clips:
            s = bad(worst(runs, c), worst(old, c), worst(was, c))
            if s > .5:
                notes.append('%s %s %s%s 悪さ%.1f 直す前%s 前の表%s 今%s' % (arms, combo, 'RL'[left], c, s, *(np.round(worst(x, c)).astype(int).tolist() for x in (old, was, runs))))
    return arms, combo, picks, notes


def main():
    folder, *others = sys.argv[1:]
    books = [K.tables()]
    for path in others:
        B.SHARED = path
        B.EACH = os.path.join(os.path.dirname(path), 'arm_turns.gd')
        books.append(K.tables())
    B.EACH, B.SHARED = [os.path.join(B.HERE, '../../assets', n) for n in ('arm_turns.gd', 'arm_turns_combo.gd')]
    only = os.environ.get('ARMS', '').split()
    jobs = [(folder, *f[:-5].split('_'), books) for f in sorted(os.listdir(folder)) if f.endswith('.json') and 'NORMAL' not in f and (not only or f.split('_')[0] in only)]
    owns = dict(books[0][1]) if only else {}
    with Pool() as pool:
        for arms, combo, picks, notes in pool.imap(one, jobs):
            owns.setdefault(arms, {}).pop(combo, None)
            if picks[0] or picks[1]:
                owns[arms][combo] = [{k: np.ravel(v).tolist() for k, v in p.items()} for p in picks]
            for n in notes:
                print(n, flush=True)
    text = open(B.SHARED).read().split('const OWN')[0]
    text += 'const OWN := {\n'+''.join('    "%s": %s,\n' % (k, json.dumps(B.pack(v))) for k, v in sorted(owns.items()) if v)+'}\n'
    open(B.SHARED, 'w').write(text)


if __name__ == '__main__':
    main()
