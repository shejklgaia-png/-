"""python3 probe.py [level] [番号,番号] : 技×距離×動き の当たり表。. は当たらない、数字は当たった回数"""
import json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
GODOT = os.environ.get('GODOT', '/home/claude/tools/godot/Godot_v4.7.2-stable_linux.x86_64'); GAME = os.environ.get('SERA_GAME', '/home/claude/g')
D = {1: [1.6, 3, 4.6], 2: [1.6, 3, 4.6], 3: [2, 5, 8.5], 4: [1.6, 2.6, 3.6], 5: [6, 10, 16], 6: [5, 8, 12], 7: [5, 8, 12], 8: [6, 10, 15], 9: [2, 6, 12], 10: [1.6, 3, 4.6], 11: [1.6, 2.4, 3.2], 12: [1.6, 2.8, 4.2], 13: [3.5, 7, 12], 15: [3, 9], 18: [1.6, 2.8, 4.2], 19: [1.6, 3.4, 6], 20: [1.6, 3, 4.2], 21: [1.6, 3.4, 6], 22: [3.5, 7, 12], 23: [2, 5, 9]}
L = [.06, .12, .18, .24, .30, .38]
A = [['立', 'stand', 'x'], ['走左', 'run', 'left'], ['走右', 'run', 'right'], ['走外', 'run', 'out'], ['走内', 'run', 'in'], ['歩左', 'step', 'left', *L], ['歩右', 'step', 'right', *L], ['歩外', 'step', 'out', *L], ['歩内', 'step', 'in', *L], ['盾', 'guard', 'x', .3]]
M = [-.12, -.06, .0, .06, .12, .18, .24]
if os.environ.get('GO'):       # 横へ回りながら避ける時の表(仮想プレイヤーの普段の足)。回+ と 回- は回る向き
    A = [[f'回{c}{n}', 'go'+c, w, *M] for c in '+-' for n, w in (('立', 'stand'), ('左', 'left'), ('右', 'right'), ('外', 'out'))]; L = M
def one(ms, lost, level):
    d = tempfile.mkdtemp(prefix='probe'); json.dump(dict(scene='res://kite_gate/kite_battle.tscn', tuning='res://kite_gate/kite_tuning.gd', view='res://tools/battle_bots/kite_view.gd', level=level, moves=ms, dists={str(m): D[m] for m in ms}, acts=A, lost=lost), open(d+'/j.json', 'w')); env = dict(os.environ, HOME=d, XDG_DATA_HOME=d, XDG_CONFIG_HOME=d, XDG_CACHE_HOME=d)
    s = subprocess.run([GODOT, '--headless', '--fixed-fps', '60', '--audio-driver', 'Dummy', '--path', GAME, '-s', 'res://tools/battle_bots/probe.gd', '--', d+'/j.json'], capture_output=True, text=True, env=env).stdout; return [l[2:] for l in s.splitlines() if l.startswith('P ') or 'SCRIPT ERROR' in l]
if __name__ == '__main__':
    level = sys.argv[1] if len(sys.argv) > 1 else 'normal'; ms = [int(x) for x in sys.argv[2].split(',')] if len(sys.argv) > 2 else sorted(D)
    lost = os.environ.get('LOST'); J = [([m], lost if lost is not None else 'blr' if m in (13, 20, 21, 22, 23) else 'b' if m in (18, 19) else '', level) for m in ms]      # b 下半身、l r 翼。壊した後の技を試す時; print('向きは、ボスから見た左右と、ボスから離れる外・近づく内。歩=ステップ(当たる何秒前か ', L, ')')
    with ThreadPoolExecutor(4) as e: [print('\n'.join(r)) for r in e.map(lambda j: one(*j), J)]
