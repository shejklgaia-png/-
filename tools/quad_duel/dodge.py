"""技ごとに、棒立ち、8通りの避け方、盾で受けた時の結果を表にする。python3 dodge.py grey|green"""
import json, sys, os, subprocess, tempfile, shutil
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import film
from concurrent.futures import ThreadPoolExecutor
# 技: (距離, 長さ, 当たる時刻)
MOVES = {'grey': {'横殴り': (4.6, 3.75, 1.3), '叩きつけ': (5, 4.3, 1.84), '突き撃ち': (8, 4.2, 1.2), '挟み潰し': (4.4, 3.5, 1.25), '腹落とし': (4.2, 4.4, 1.22), '横滑り当て': (9, 4.0, 1.35), '地走り弾': (13, 4.0, 2.0), '顎機銃': (10, 3.4, .9), '回し殴り': (4.6, 5.1, 1.3)},
 'green': {'挟み掃射': (9, 3.9, 1.9), '回り込み撃ち': (8, 4.0, .9), '稲妻砲': (10, 3.95, 1.02), 'すれ違い払い': (10, 3.7, 1.35), '砲塔回し撃ち': (6, 5.1, 2.6), '三点砲': (14, 4.2, 2.9), '突き放し': (4, 3.35, 1.1), '排熱': (4.2, 5.5, 1.2), '過熱乱れ撃ち': (11, 4.5, .75)}}
def table(kind, only=None, jobs=4):
    runs = []
    for m, (d, t, hit) in MOVES[kind].items():
        if only and m not in only: continue
        o = dict(move=m, dist=d, mirror=False, every=t + .4, to=t + .5, late=True)
        runs += [dict(o, tag='棒立ち'), dict(o, tag='盾', guard=True)]
        runs += [dict(o, tag='走' + n, player=p, when=.45) for n, p in (('左', 'left'), ('右', 'right'), ('後', 'back'), ('前', 'fore'))]
        runs += [dict(o, tag='ス' + n, player='step' + p, when=max(.3, hit - .22)) for n, p in (('左', 'L'), ('右', 'R'), ('後', 'B'), ('前', 'F'))]
    out = {}
    def go(p):
        s = film.take(kind, p, '/tmp', head=True, table=True)
        return [json.loads(l[2:]) for l in s.splitlines() if l.startswith('T {')]
    with ThreadPoolExecutor(jobs) as e:
        for rows in e.map(go, [runs[i::jobs] for i in range(jobs)]):
            for r in rows: out.setdefault(r['move'], {})[r['tag']] = r
    return out
if __name__ == '__main__':
    o = table(sys.argv[1], sys.argv[2].split(',') if len(sys.argv) > 2 else None)
    for m, r in o.items(): print(m, ' '.join(f"{k}:{v['sum']}" + (f"(盾{v['shield']:.0f})" if k == '盾' else '') for k, v in r.items()))
