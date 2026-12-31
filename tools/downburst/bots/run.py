"""仮想プレイヤーの試行。4つ並べて走らせ、表にする。
python3 tools/downburst/bots/run.py --game 写しのフォルダ --scene res://downburst_gate/downburst_battle.tscn --view res://tools/downburst/bots/downburst_view.gd [--who novice,middle] [--habit free] [--trick 名前] [--n 20] [--level hard] [--put '{"power":1.2}'] [--save 結果.json]"""
import argparse, json, os, subprocess, tempfile, collections, statistics as st, sys, shutil
from concurrent.futures import ThreadPoolExecutor
NAMES = {'novice': '初心者', 'middle': '中級', 'expert': '上級', 'masher': '連打だけ'}
def one(a, fights, k, again=False):
    d = tempfile.mkdtemp(prefix='bots'); job = {'scene': a.scene, 'view': a.view, 'fights': fights, 'limit': a.limit}
    if a.level: job.update(level=a.level, tuning=a.tuning)
    json.dump(job, open(d+'/job.json', 'w')); env = dict(os.environ, HOME=d, XDG_DATA_HOME=d, XDG_CONFIG_HOME=d, XDG_CACHE_HOME=d, **({'SERA_GEAR': a.gear} if a.gear else {}))
    r = subprocess.run([a.godot, '--headless', '--fixed-fps', '60', '--audio-driver', 'Dummy', '--path', a.game, '-s', 'res://tools/downburst/bots/run.gd', '--', d+'/job.json'], capture_output=True, text=True, env=env, timeout=a.timeout); shutil.rmtree(d, ignore_errors=True)
    s = r.stdout+r.stderr; got = [json.loads(l[6:]) for l in s.splitlines() if l.startswith('FIGHT ')]
    bad = [l for l in s.splitlines() if 'SCRIPT ERROR' in l or 'Parse Error' in l or '          at:' in l and 'res://' in l]
    if len(got) < len(fights):             # Godot 自体が場面の切り替えで落ちる事がまれにある。残りをもう一度だけ走らせる
        print('!! 途中で止まった', k, len(got), '/', len(fights), 'Godotの異常終了' if 'handle_crash' in s else s[-3000:])
        if not again: got += one(a, fights[len(got):], k, True)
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
        ni = {}
        for r in G:
            for k, v in r.get('near_in', {}).items(): ni[k] = ni.get(k, 0) + v / len(G)
        L.append('   2m未満に居た秒(1戦): '+' '.join(f"{k} {v:.0f}" for k, v in sorted(ni.items(), key=lambda x: -x[1])[:12]))
        rm = {k: sum(r['room'][k] for r in G) for k in ('near', 'mid', 'far')}; L.append('   間合いの時間: '+' '.join(f"{n} {100*rm[k]/max(1, sum(rm.values())):.0f}%" for k, n in (('near', '2m未満'), ('mid', '2〜5m'), ('far', '5m以上'))))
        ls = {k: st.mean(r['lost'][k] for r in G) for k in ('boss', 'me', 'gun')}; L.append(f"   画面の外(1戦の秒) 胴 {ls['boss']:.2f} 自機 {ls['me']:.2f} 機体の端 {ls['gun']:.1f} / 最も離れた {max(r['lost']['far'] for r in G):.0f}m / 跳び落ち {st.mean(r['leaps'] for r in G):.1f}回、間は最短 {min(r['leap_min'] for r in G):.1f}秒")
        L.append('   出した回数: '+' '.join(f'{n} {v/len(G):.1f}' for n, v in use.most_common(16)))
    return '\n'.join(L)
if __name__ == '__main__':
    p = argparse.ArgumentParser(); A = p.add_argument
    A('--game', default='.'); A('--godot', default='godot'); A('--scene', default='res://downburst_gate/downburst_battle.tscn'); A('--view', default='res://tools/downburst/bots/downburst_view.gd'); A('--who', default='novice,middle,expert,masher'); A('--habit', default='free'); A('--trick', default=''); A('--n', type=int, default=20); A('--level', default=''); A('--tuning', default='res://downburst_gate/downburst_tuning.gd'); A('--put', default=''); A('--save', default=''); A('--limit', type=float, default=420); A('--timeout', type=int, default=3000); A('--jobs', type=int, default=4); A('--seed', type=int, default=100); A('--gear', default='')
    a = p.parse_args(); F = [{'who': w, 'habit': h, 'seed': a.seed+i, **({'trick': t} if t else {}), **({'put': json.loads(a.put)} if a.put else {})} for t in a.trick.split(',') for h in a.habit.split(',') for w in a.who.split(',') for i in range(a.n)]
    parts = [F[i::a.jobs] for i in range(a.jobs)]
    with ThreadPoolExecutor(a.jobs) as e: R = [r for g in e.map(lambda x: one(a, *x), [(q, k) for k, q in enumerate(parts) if q]) for r in g]
    if a.save: json.dump(R, open(a.save, 'w'), ensure_ascii=False)
    print(table(R))
