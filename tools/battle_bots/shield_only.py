"""盾を出し続けるだけの役(shield_only.gd)で、全ボスの勝率を測る。
python3 tools/battle_bots/shield_only.py --game 写し [--only kite,renso] [--n 8] [--seed 1] [--spill] [--level hard] [--put '{"power":1.2}'] [--save 結果.json]
--spill: 「盾が割れたら、受け切れなかった威力が体に入る」を全ボスの決まりにした場合。写しの scripts/main.gd に試し用の spill_test を足した時だけ効く(本編には無い)。"""
import argparse, json, os, re, subprocess, tempfile, shutil, statistics as st
from concurrent.futures import ThreadPoolExecutor
LEVELS = {'bittaran_battle': 'res://scripts/bittaran_tuning.gd', 'kite_battle': 'res://kite_gate/kite_tuning.gd', 'renso_battle': 'res://renso_gate/renso_tuning.gd', 'downburst_battle': 'res://downburst_gate/downburst_tuning.gd', 'quadtwin_battle': 'res://quadtwin_gate/quadtwin_tuning.gd'}
def run(a, k, fights):
    d = tempfile.mkdtemp(prefix='shield'); job = {'fights': fights, 'limit': a.limit, **({'spill': True} if a.spill else {})}; json.dump(job, open(d+'/job.json', 'w'))
    env = dict(os.environ, HOME=d, XDG_DATA_HOME=d, XDG_CONFIG_HOME=d, XDG_CACHE_HOME=d)
    try: s = subprocess.run(['godot', '--headless', '--fixed-fps', '60', '--audio-driver', 'Dummy', '--path', a.game, '-s', 'res://tools/battle_bots/shield_only.gd', '--', d+'/job.json'], capture_output=True, text=True, env=env, timeout=a.timeout); s = s.stdout + s.stderr
    except subprocess.TimeoutExpired as e: s = (e.stdout or b'').decode(); print('!! 時間切れ', k)
    shutil.rmtree(d, ignore_errors=True)
    if s.count('FIGHT ') < len(fights): print('!! 途中で止まった', k, s[-1200:])
    if 'SCRIPT ERROR' in s: print('!!', k, set(re.findall(r'SCRIPT ERROR.*', s)))
    return [dict(json.loads(l[6:]), name=k) for l in s.splitlines() if l.startswith('FIGHT ')]
p = argparse.ArgumentParser(); A = p.add_argument
A('--game', default='.'); A('--only', default=''); A('--n', type=int, default=8); A('--seed', type=int, default=1); A('--spill', action='store_true'); A('--save', default=''); A('--limit', type=float, default=420); A('--timeout', type=int, default=3000); A('--jobs', type=int, default=4); A('--level', default=''); A('--put', default='')
a = p.parse_args(); src = open(a.game+'/scripts/command_nexus.gd').read()
scenes = [s for s in re.findall(r'"name": "([^"]+)", "scene": (?:"([^"]+)"|BITTARAN_SCENE)', src)]
L = [(n.split('  /')[0], s or 'res://scenes/bittaran_battle.tscn') for n, s in scenes]
if os.path.exists(a.game+'/downburst_gate/downburst_battle.tscn') and not any('downburst' in s for _, s in L): L.append(('ダウンバースト', 'res://downburst_gate/downburst_battle.tscn'))
J = []
for n, s in L:
    stem = os.path.basename(s)[:-5]
    if any(x in stem for x in ('works_', 'kite_fine')) or a.only and not any(x in s for x in a.only.split(',')): continue
    for lv in ([a.level] if a.level else ['normal', 'hard'] if stem in LEVELS else ['']):
        F = [{'scene': s, 'seed': a.seed+i, 'level': lv, 'tuning': LEVELS.get(stem, ''), **({'put': json.loads(a.put)} if a.put else {}), **({'meta': ['mega_point', 'S10'], 'near': 2.2} if stem == 'mega_battle' else {})} for i in range(a.n)]
        J += [(n+(' ガーディアン' if stem == 'mega_battle' else '')+(' ノーマル' if lv == 'normal' else ' ハード' if lv else ''), F[i:i+4]) for i in range(0, a.n, 4)]
R = []
with ThreadPoolExecutor(a.jobs) as e:
    for r in e.map(lambda x: run(a, *x), J): R += r
if a.save: json.dump(R, open(a.save, 'w'), ensure_ascii=False)
for k in dict.fromkeys(r['name'] for r in R):
    G = [r for r in R if r['name'] == k]; B = [r for r in G if 'bad' in r]; G = [r for r in G if 'bad' not in r]
    if not G: print(k, B[0]['bad']); continue
    W = [r for r in G if r['win']]
    print(f"{k}: 勝率 {100*len(W)/len(G):.0f}% ({len(W)}/{len(G)}) 勝った時 {st.mean(r['time'] for r in W) if W else 0:.0f}秒 残り体力 {100*st.mean(r['left'] for r in W) if W else 0:.0f}% ボス残り {100*st.mean(r['boss'] for r in G):.0f}% 盾の時間 {100*st.mean(r['held'] for r in G):.0f}% 攻撃が来ている時間 {100*st.mean(r['warned'] for r in G):.0f}% 盾割れ {st.mean(r['breaks'] for r in G):.1f} 被弾 {st.mean(r['hits'] for r in G):.1f} 時間切れ {sum(r['timeout'] for r in G)}")
