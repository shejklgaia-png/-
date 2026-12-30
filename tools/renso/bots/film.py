"""戦闘画面の連続写真と動画。film.shoot([...runs], 出力先.png) / film.movie(run, 出力先.mp4)"""
import glob, json, os, shutil, subprocess, tempfile
from concurrent.futures import ThreadPoolExecutor
GODOT = os.environ.get('GODOT', '/home/claude/tools/godot/Godot_v4.7.2-stable_linux.x86_64'); GAME = os.environ.get('SERA_GAME', '/home/claude/g')
BASE = dict(scene='res://renso_gate/renso_battle.tscn', view='res://tools/renso/bots/renso_view.gd', tuning='res://renso_gate/renso_tuning.gd', level='normal')
def take(runs, d, size=(360, 780), timeout=600, **k):
    h = tempfile.mkdtemp(prefix='film'); json.dump({**BASE, **k, 'runs': runs, 'out': d+'/s'}, open(h+'/j.json', 'w')); env = dict(os.environ, HOME=h, XDG_DATA_HOME=h, XDG_CONFIG_HOME=h, XDG_CACHE_HOME=h)
    r = subprocess.run(['xvfb-run', '-a', '-s', '-screen 0 1600x3200x24', GODOT, '--path', GAME, '--audio-driver', 'Dummy', '--fixed-fps', '60', '--resolution', f'{size[0]}x{size[1]}', '--rendering-driver', 'opengl3', '-s', 'res://tools/renso/bots/film.gd', '--', h+'/j.json'], capture_output=True, text=True, timeout=timeout, env=env)
    s = r.stdout+r.stderr; shutil.rmtree(h, ignore_errors=True); [print(l[:240]) for l in s.splitlines() if l.startswith(('RUN','X ')) or 'SCRIPT ERROR' in l or 'Parse Error' in l or ('at:' in l and 'res://' in l and 'renso' in l)]
    return s
def shoot(runs, out, cols=8, px=200, crop=(.08, .80), jobs=4, **k):
    from PIL import Image, ImageDraw
    d = tempfile.mkdtemp(prefix='shots'); parts = [runs[i::jobs] for i in range(jobs) if runs[i::jobs]]
    for i, r in enumerate(runs): r.setdefault('tag', f'{i:02d}m{r["move"]}')
    with ThreadPoolExecutor(jobs) as e: list(e.map(lambda p: take(p, d, **k), parts))
    fs = sorted(glob.glob(d+'/s_*.jpg')); rows = {}
    for f in fs: rows.setdefault(os.path.basename(f).split('_')[1], []).append(f)
    ims = []
    for tag, g in rows.items():
        while g: ims.append((tag, g[:cols])); g = g[cols:]
    a = Image.open(fs[0]); h = round((crop[1]-crop[0])*a.height*px/a.width); W = Image.new('RGB', (cols*px, len(ims)*h)); dr = ImageDraw.Draw(W)
    for y, (tag, g) in enumerate(ims):
        for x, f in enumerate(g):
            im = Image.open(f).convert('RGB'); im = im.crop((0, int(im.height*crop[0]), im.width, int(im.height*crop[1]))).resize((px, h)); W.paste(im, (x*px, y*h)); dr.text((x*px+3, y*h+2), tag+' '+os.path.basename(f).split('_')[2][:-4], fill='white')
    W.save(out); shutil.rmtree(d); print(out, W.size)
def movie(run, out, fps=30, size=(540, 1170), **k):
    d = tempfile.mkdtemp(prefix='mov'); run = {**run, 'every': 1/fps, 'tag': 'v'}; take([run], d, size=size, **k)
    fs = sorted(glob.glob(d+'/s_v_*.jpg')); [os.rename(f, f'{d}/{i:05d}.jpg') for i, f in enumerate(fs)]
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(fps), '-i', d+'/%05d.jpg', '-c:v', 'libx264', '-crf', '21', '-pix_fmt', 'yuv420p', out]); shutil.rmtree(d); print(out, len(fs))
