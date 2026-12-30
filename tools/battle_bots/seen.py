"""python3 seen.py 写し 出力.json : 部品ごとの見える大きさを、全部の技、登場、点火、翼なし、撃破、通しの戦闘で測る"""
import json, sys, film, numpy as np
from concurrent.futures import ThreadPoolExecutor
def R(a, b, s=.12): return [round(float(x), 2) for x in np.arange(a, b, s)]
RUNS = [dict(move=m, dist=d, times=R(.1, t, .15), tag=f'技{m}', **k) for m, d, t, k in [(1, 2.6, 2, {}), (2, 2.6, 2, {}), (3, 4, 2.6, {}), (4, 2.6, 2, {}), (5, 8, 4, {}), (6, 8, 4.4, {}), (7, 8, 4.4, {}), (8, 8, 5.4, {}), (9, 4, 4.2, {}), (10, 2.6, 3.4, {}), (11, 2, 1.8, dict(bear=180)), (12, 2.6, 2.6, dict(lost='lr')), (13, 6, 3, dict(lost='lr')), (14, 2.4, 1.4, {})]] \
 + [dict(move='entry', times=R(.05, 5, .15), tag='登場'), dict(move='fury', dist=2.6, times=R(.1, 2.4, .15), tag='点火'), dict(move='fall', dist=2.6, times=R(.05, 4.6, .15), tag='撃破'), dict(move='fight', who='middle', seed=3, times=R(6, 60, .5), tag='戦闘')]
def go(game, out, jobs=2):
    film.GAME = game; old = film.subprocess.run
    film.subprocess.run = lambda cmd, **kw: old([c.replace('film.gd', 'seen.gd') if isinstance(c, str) else c for c in cmd], **kw)
    with ThreadPoolExecutor(jobs) as e: S = list(e.map(lambda r: film.take(r, '/tmp/seen', size=(720, 1560), level='hard', timeout=900), [RUNS[i::jobs*3] for i in range(jobs*3)]))
    B = {}; n = 0
    for s in S:
        f = sum(int(l.split()[1]) for l in s.splitlines() if l.startswith('SEENF')); n += f
        for l in s.splitlines():
            if l.startswith('SEEN '):
                k, p, c, q, a, b = json.loads(l[5:]); o = B.setdefault(k, [0, 0, 0, '', ''])
                if p > o[0]: o[0], o[3] = p, a
                if c > o[1]: o[1], o[4] = c, b
                o[2] += q*f
    for o in B.values(): o[2] = round(o[2]/max(n, 1), 2)
    json.dump(dict(frames=n, parts=B), open(out, 'w'), ensure_ascii=False, indent=0); print(n)
    for k, o in sorted(B.items(), key=lambda x: -x[1][1]): print(f'{k:22s} 1mあたり{o[0]:7.0f}画素 {o[3]:12s} 最大{o[1]:7d}画素 {o[4]:12s} 見えた割合{o[2]}')
if __name__ == '__main__': go(*sys.argv[1:3])
