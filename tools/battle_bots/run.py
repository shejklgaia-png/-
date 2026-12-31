"""仮想プレイヤーの試行。4つ並べて走らせ、表にする。
python3 tools/battle_bots/run.py --game 写しのフォルダ --scene res://kite_gate/kite_battle.tscn --view res://tools/battle_bots/kite_view.gd [--who novice,middle] [--habit free] [--trick 名前] [--n 20] [--level hard] [--put '{"power":1.2}'] [--save 結果.json]"""
import argparse, json, os, subprocess, tempfile, collections, statistics as st, sys, shutil
from concurrent.futures import ThreadPoolExecutor
NAMES = {'novice': '初心者', 'middle': '中級', 'expert': '上級', 'masher': '連打だけ'}
def one(a, fights, k):
    d = tempfile.mkdtemp(prefix='bots'); job = {'scene': a.scene, 'view': a.view, 'fights': fights, 'limit': a.limit}
    if a.level: job.update(level=a.level, tuning=a.tuning)
    json.dump(job, open(d+'/job.json', 'w')); env = dict(os.environ, HOME=d, XDG_DATA_HOME=d, XDG_CONFIG_HOME=d, XDG_CACHE_HOME=d, **({'SERA_GEAR': a.gear} if a.gear else {}))
    p = subprocess.Popen([a.godot, '--headless', '--fixed-fps', '60', '--audio-driver', 'Dummy', '--path', a.game, '-s', 'res://tools/battle_bots/run.gd', '--', d+'/job.json'], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, env=env); L = []; got = []
    for l in p.stdout:      # 1戦終わるごとに --live のファイルへ足す。途中でも様子が見える
        L.append(l.rstrip('\n'))
        if l.startswith('FIGHT '):
            got.append(json.loads(l[6:]))
            if a.live: open(a.live, 'a').write(f"{got[-1]['who']} {got[-1]['trick']} {int(got[-1]['win'])} {got[-1]['time']} {got[-1]['boss']}\n")
    p.wait(); s = '\n'.join(L); shutil.rmtree(d, ignore_errors=True)
    bad = [l for l in s.splitlines() if 'SCRIPT ERROR' in l or 'Parse Error' in l or '          at:' in l and 'res://' in l]
    if len(got) < len(fights): print('!! 途中で止まった', k, len(got), '/', len(fights), s[-1500:])
    if bad: print('!!', collections.Counter(bad).most_common(4))
    return got
def table(R):
    L = []; key = lambda r: (r['who'], r['habit'], r['trick'])
    for k in sorted({key(r) for r in R}, key=lambda k: (list(NAMES).index(k[0]), k)):
        G = [r for r in R if key(r) == k]; W = [r for r in G if r['win']]; hurt = collections.Counter(); use = collections.Counter()
        for r in G: hurt.update(r['hurt']); use.update(r['used'])
        tot = sum(hurt.values()) or 1; tm = st.mean(r['time'] for r in W) if W else 0
        L.append(f"{NAMES[k[0]]}{'/'+k[1] if k[1] != 'free' else ''}{'/'+k[2] if k[2] else ''}: 勝率 {100*len(W)/len(G):.0f}% ({len(W)}/{len(G)}) 勝った時 {tm:.0f}秒 残り体力 {100*st.mean(r['left'] for r in W) if W else 0:.0f}% 負けた時のボス残り {100*st.mean(r['boss']/r['boss_full'] for r in G if not r['win']) if len(W) < len(G) else 0:.0f}% 被弾 {st.mean(r['hits'] for r in G):.1f}回 時間切れ {sum(r['timeout'] for r in G)} 攻撃の空き最長 {max(r['quiet'] for r in G):.1f}秒 背後の与ダメ {100*sum(r['dealt']['back'] for r in G)/max(1, sum(r['dealt']['open']+r['dealt']['other'] for r in G)):.0f}%")
        L.append('   受けたダメージ: '+' '.join(f'{n} {100*v/tot:.0f}%' for n, v in hurt.most_common(12)))
        cs = collections.Counter(); [cs.update(r.get('causes', {})) for r in G]; L.append(f"   当たった訳(1戦あたり) EN不足で避けられず {st.mean(r['starved'] for r in G):.1f}回 避けた {st.mean(r['steps'] for r in G):.0f}回: "+' '.join(f'{n} {v/len(G):.1f}' for n, v in cs.most_common(9)))
        if 'span' in G[0]: L.append('   間合い: 近 {:.0f}% 中 {:.0f}% 遠 {:.0f}%'.format(*[100*st.mean(r['span'][i] for r in G) for i in range(3)])+f"  行き来 {st.mean(r['swaps'] for r in G):.1f}回")
        L.append('   出した回数: '+' '.join(f'{n} {v/len(G):.1f}' for n, v in use.most_common(16)))
    return '\n'.join(L)
if __name__ == '__main__':
    p = argparse.ArgumentParser(); A = p.add_argument
    A('--game', default='.'); A('--godot', default='godot'); A('--scene', default='res://kite_gate/kite_battle.tscn'); A('--view', default='res://tools/battle_bots/kite_view.gd'); A('--who', default='novice,middle,expert,masher'); A('--habit', default='free'); A('--trick', default=''); A('--n', type=int, default=20); A('--level', default=''); A('--tuning', default='res://kite_gate/kite_tuning.gd'); A('--put', default=''); A('--save', default=''); A('--limit', type=float, default=420); A('--timeout', type=int, default=3000); A('--jobs', type=int, default=4); A('--seed', type=int, default=100); A('--gear', default=''); A('--live', default='')
    a = p.parse_args(); F = [{'who': w, 'habit': h, 'seed': a.seed+i, **({'trick': t} if t else {}), **({'put': json.loads(a.put)} if a.put else {})} for t in a.trick.split(',') for h in a.habit.split(',') for w in a.who.split(',') for i in range(a.n)]
    parts = [F[i::a.jobs] for i in range(a.jobs)]
    with ThreadPoolExecutor(a.jobs) as e: R = [r for g in e.map(lambda x: one(a, *x), [(q, k) for k, q in enumerate(parts) if q]) for r in g]
    if a.save: json.dump(R, open(a.save, 'w'), ensure_ascii=False)
    print(table(R))
