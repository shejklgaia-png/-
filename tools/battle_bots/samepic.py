"""python3 samepic.py 前の写し 今の写し 出力.png : 同じ種、同じ場面の絵を2つの版で撮り、違う画素を数える。右端は違いを10倍にした絵"""
import sys, tempfile, glob, os, film, numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
RUNS = [dict(move='idle', dist=3, times=[.3]), dict(move=1, dist=2.6, times=[.95]), dict(move=5, dist=8, times=[1.4, 2.6]), dict(move=9, dist=5, times=[2.75]), dict(move=11, dist=2, bear=180, times=[.68]), dict(move='idle', dist=3, lost='l', times=[.3]), dict(move='fall', dist=3, times=[.06, 1.5]), dict(move='entry', times=[1.2])]
def go(a, b, out, runs=RUNS, size=(720, 1560)):
    D = []
    def one(g, i):
        d = tempfile.mkdtemp(prefix='same'); film.GAME = g; r = [dict(x, tag=f'{k:02d}m{x["move"]}') for k, x in enumerate(runs)][i::1]; return d, r
    def run(g):
        d = tempfile.mkdtemp(prefix='same'); h = tempfile.mkdtemp(prefix='film'); import json, subprocess
        json.dump({**film.BASE, 'runs': [dict(x, tag=f'{k:02d}m{x["move"]}') for k, x in enumerate(runs)], 'out': d+'/s'}, open(h+'/j.json', 'w')); env = dict(os.environ, HOME=h, XDG_DATA_HOME=h, XDG_CONFIG_HOME=h, XDG_CACHE_HOME=h)
        s = subprocess.run(['xvfb-run', '-a', '-s', '-screen 0 1600x3200x24', film.GODOT, '--path', g, '--audio-driver', 'Dummy', '--fixed-fps', '60', '--resolution', f'{size[0]}x{size[1]}', '--rendering-driver', 'opengl3', '-s', 'res://tools/battle_bots/film.gd', '--', h+'/j.json'], capture_output=True, text=True, env=env); s = s.stdout+s.stderr
        [print(g[-3:], l[:200]) for l in s.splitlines() if 'SCRIPT ERROR' in l or 'SHADER ERROR' in l]; return d
    with ThreadPoolExecutor(2) as e: A, B = e.map(run, (a, b))
    rows = []
    for f in sorted(glob.glob(A+'/*.jpg')):
        g = B+'/'+os.path.basename(f)
        if not os.path.exists(g): print('無い', g); continue
        x, y = (np.asarray(Image.open(p).convert('RGB')).astype(int) for p in (f, g)); d = abs(x-y).max(2); print(os.path.basename(f), '10段以上', int((d > 10).sum()), '30段以上', int((d > 30).sum()), '最大', int(d.max()), '箱', None if not (d > 30).any() else (np.argwhere(d > 30).min(0).tolist(), np.argwhere(d > 30).max(0).tolist()))
        rows.append(np.concatenate([x, y, np.repeat(np.clip(d*10, 0, 255)[..., None], 3, 2)], 1)[::2, ::2])
    n = len(rows); c = 5; h, w = rows[0].shape[:2]; W = np.zeros(((n+c-1)//c*h, c*w, 3), np.uint8)
    for i, r in enumerate(rows): W[i//c*h:i//c*h+h, i%c*w:i%c*w+w] = r
    Image.fromarray(W).resize((W.shape[1]//2, W.shape[0]//2)).save(out)
if __name__ == '__main__': go(*sys.argv[1:4])
