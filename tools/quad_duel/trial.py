"""クアッド2機の試行。python3 trial.py grey|green --level normal,hard --who novice,middle,expert,masher,初見,盾だけ,回るだけ --n 8 [--habit free] [--put '{"power":1.7}'] [--save 結果.json]"""
import argparse, collections, json, os, subprocess, sys, tempfile, shutil, time, statistics as st
from concurrent.futures import ThreadPoolExecutor
GODOT = os.environ.get('GODOT', 'godot'); GAME = os.environ.get('SERA_GAME', '.')
SCENE = {'grey': 'res://quad_gate/quad_battle.tscn', 'green': 'res://quad_gate/quad_type2_battle.tscn'}
NAMES = {'novice': '初心者', 'middle': '中級', 'expert': '上級', 'masher': '連打だけ', '初見': '初見', '盾だけ': '盾だけ', '回るだけ': '回るだけ'}
def one(kind, fights, put, limit, bare=True):
    d = tempfile.mkdtemp(prefix='qt'); json.dump(dict(scene=SCENE[kind], fights=fights, put=put, limit=limit, bare=bare), open(d + '/job.json', 'w'))
    env = dict(os.environ, HOME=d, XDG_DATA_HOME=d, XDG_CONFIG_HOME=d, XDG_CACHE_HOME=d)
    r = subprocess.run([GODOT, '--headless', '--fixed-fps', '60', '--audio-driver', 'Dummy', '--path', GAME, '-s', 'res://tools/quad_duel/trial.gd', '--', d + '/job.json'], capture_output=True, text=True, env=env, timeout=3000); shutil.rmtree(d, ignore_errors=True)
    s = r.stdout + r.stderr; bad = collections.Counter(l for l in s.splitlines() if 'SCRIPT ERROR' in l or 'Parse Error' in l)
    if bad: print('!!', bad.most_common(3), flush=True)
    return [dict(json.loads(l[6:]), kind=kind) for l in s.splitlines() if l.startswith('FIGHT ')]
def run(kind, whos, levels, n, habit='free', put={}, limit=300, seed=100, jobs=4):
    F = [dict(who=w, level=l, habit=habit, seed=seed + i) for l in levels for w in whos for i in range(n)]
    with ThreadPoolExecutor(jobs) as e: return [r for g in e.map(lambda i: one(kind, F[i::jobs], put, limit), range(jobs)) for r in g]
def table(R):
    L = []
    for k in sorted({(r['kind'], r['level'], list(NAMES).index(r['who']), r['habit']) for r in R}, key=lambda k: (k[0] != 'grey', k[1] != 'hard', k[2], k[3])):
        G = [r for r in R if (r['kind'], r['level'], list(NAMES).index(r['who']), r['habit']) == k]; W = [r for r in G if r['win']]; X = [r for r in G if not r['win']]
        h = collections.Counter(); u = collections.Counter(); [h.update(r['hurt']) for r in G]; [u.update(r['used']) for r in G]; tot = sum(h.values()) or 1; m = lambda q: st.mean(q) if q else 0
        L.append(f"{k[0]} {k[1]} {list(NAMES.values())[k[2]]}{'' if k[3] == 'free' else '/' + k[3]}: {100 * len(W) / len(G):.0f}% ({len(W)}/{len(G)}) 勝{m([r['time'] for r in W]):.0f}秒 残{100 * m([r['left'] for r in W]):.0f}% 負けた時の相手{100 * m([r['boss'] for r in X]):.0f}% 時切{sum(r['timeout'] for r in G)} 隙{m([r['open'] for r in G]):.0f}秒 橙{m([r['lit'] for r in G]):.0f}秒/狙えた{m([r['aimed'] for r in G]):.0f} 空き{max(r['quiet'] for r in G)} | " + ' '.join(f'{a}{100 * b / tot:.0f}' for a, b in h.most_common(6)) + ' | 回数 ' + ' '.join(f'{a}{b / len(G):.1f}' for a, b in u.most_common(9)))
    return '\n'.join(L)
if __name__ == '__main__':
    p = argparse.ArgumentParser(); A = p.add_argument; A('kind'); A('--who', default=','.join(NAMES)); A('--level', default='normal,hard'); A('--n', type=int, default=8); A('--habit', default='free'); A('--put', default='{}'); A('--save', default=''); A('--limit', type=float, default=300); A('--seed', type=int, default=100)
    a = p.parse_args(); s = time.time(); R = [r for k in a.kind.split(',') for r in run(k, a.who.split(','), a.level.split(','), a.n, a.habit, json.loads(a.put), a.limit, a.seed)]
    if a.save: json.dump(R, open(a.save, 'w'), ensure_ascii=False)
    print(table(R)); print(len(R), '戦', round(time.time() - s), '秒')
