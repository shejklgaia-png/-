"""1戦を4つに分けて同時に録り、つなぐ。python3 rec.py grey middle hard 5 169.5 出力.mp4"""
import subprocess, sys, os, re, tempfile
from concurrent.futures import ThreadPoolExecutor
G, GAME = os.environ['GODOT'], os.environ['SERA_GAME']
kind, who, lv, seed, end, out = sys.argv[1:7]; end = float(end); N = int(sys.argv[7]) if len(sys.argv) > 7 else 4; W = os.path.abspath(out) + '_parts'; os.makedirs(W, exist_ok=True)
cut = [round((end + .2) * i / N, 2) for i in range(N + 1)]
def go(i):
    d = tempfile.mkdtemp(prefix='mv'); f = f'{W}/{i}.avi'; env = dict(os.environ, HOME=d, XDG_DATA_HOME=d, XDG_CONFIG_HOME=d, XDG_CACHE_HOME=d)
    r = subprocess.run(['xvfb-run', '-a', '-s', '-screen 0 540x1170x24', G, '--rendering-driver', 'opengl3', '--audio-driver', 'Dummy', '--resolution', '540x1170', '--fixed-fps', '30', '--path', GAME, '--write-movie', f, '-s', 'res://tools/quad_duel/movie.gd', '--', kind, who, lv, seed, str(cut[i]), str(cut[i + 1] if i < N - 1 else 999)], capture_output=True, text=True, env=env)
    open(f'{W}/{i}.txt', 'w').write(r.stdout + r.stderr); return re.findall(r'(START|CUT|END|LOST) (\S+)', r.stdout)
if __name__ == '__main__':
    only = [int(x) for x in sys.argv[8].split(',')] if len(sys.argv) > 8 else range(N)
    with ThreadPoolExecutor(4) as e: R = list(e.map(go, only))
    print(cut, R)
