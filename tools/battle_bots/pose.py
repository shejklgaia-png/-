"""要の姿勢を実戦の画角で撮り、影絵も作る。shoot(shots, dir, lost, dist)"""
import json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
GODOT = os.environ.get('GODOT', '/home/claude/tools/godot/Godot_v4.7.2-stable_linux.x86_64'); GAME = os.environ.get('SERA_GAME', '/home/claude/p')
def shoot(shots, out, lost='lr', dist=2.6, size=(540, 1170), jobs=4):
    os.makedirs(out, exist_ok=True); parts = [shots[i::jobs] for i in range(jobs) if shots[i::jobs]]
    def go(p):
        d = tempfile.mkdtemp(prefix='pose'); json.dump(dict(out=out, lost=lost, dist=dist, shots=p), open(d+'/j.json', 'w')); env = dict(os.environ, HOME=d, XDG_DATA_HOME=d, XDG_CONFIG_HOME=d, XDG_CACHE_HOME=d)
        r = subprocess.run(['xvfb-run', '-a', GODOT, '--path', GAME, '--audio-driver', 'Dummy', '--rendering-driver', 'opengl3', '--resolution', f'{size[0]}x{size[1]}', '--fixed-fps', '60', '-s', 'res://tools/battle_bots/pose.gd', '--', d+'/j.json'], capture_output=True, text=True, env=env); return [l for l in (r.stdout+r.stderr).splitlines() if 'POSES' in l or 'SCRIPT ERROR' in l][:4]
    with ThreadPoolExecutor(jobs) as e: return list(e.map(go, parts))
