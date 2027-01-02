"""クアッド2機の技の連続写真と動画。sheet(型, [run...], 出力.jpg) / frames(型, run, 置き場) / measure(型, [run...])"""
import glob, json, os, shutil, subprocess, tempfile
from concurrent.futures import ThreadPoolExecutor
GODOT = os.environ.get('GODOT', 'godot'); GAME = os.environ.get('SERA_GAME', '.')
SCENE = {'grey': 'res://quad_gate/quad_battle.tscn', 'green': 'res://quad_gate/quad_type2_battle.tscn'}
def take(kind, runs, d, views=('game',), size=(360, 780), timeout=240, head=False, **k):
    h = tempfile.mkdtemp(prefix='qf'); json.dump(dict(scene=SCENE[kind], out=d + '/s', views=list(views), runs=runs, **k), open(h + '/j.json', 'w'))
    env = dict(os.environ, HOME=h, XDG_DATA_HOME=h, XDG_CONFIG_HOME=h, XDG_CACHE_HOME=h)
    cmd = [GODOT, '--path', GAME, '--audio-driver', 'Dummy', '--fixed-fps', '60']
    cmd = cmd + ['--headless'] if head else ['xvfb-run', '-a', '-s', '-screen 0 1600x3200x24'] + cmd + ['--resolution', f'{size[0]}x{size[1]}', '--rendering-driver', 'opengl3']
    r = subprocess.run(cmd + ['-s', 'res://tools/quad_duel/film.gd', '--', h + '/j.json'], capture_output=True, text=True, timeout=timeout, env=env); shutil.rmtree(h, ignore_errors=True)
    s = r.stdout + r.stderr; seen = set()
    for l in s.splitlines():
        if (l.startswith(('RUN', 'M ')) or 'SCRIPT ERROR' in l or 'Parse Error' in l or ('at:' in l and 'quad_' in l)) and l not in seen: seen.add(l); print(l[:6000], flush=True)
    return s
def sheet(kind, runs, out, px=170, jobs=4, views=('game', 'side'), crop=(.10, .72)):
    from PIL import Image, ImageDraw
    d = tempfile.mkdtemp(prefix='qs')
    for i, r in enumerate(runs): r.setdefault('tag', f'{i:02d}')
    with ThreadPoolExecutor(jobs) as e: list(e.map(lambda p: take(kind, p, d, views), [runs[i::jobs] for i in range(jobs) if runs[i::jobs]]))
    rows = []
    for r in runs:
        for v in views: rows.append((r, v, sorted(glob.glob(f"{d}/s_{v}_{r['tag']}_*.jpg"))))
    hs = []
    for r, v, g in rows:
        ims = []
        for f in g:
            im = Image.open(f).convert('RGB'); W, H = im.size
            im = im.crop((0, int(H * crop[0]), W, int(H * crop[1]))) if v == 'game' else im.crop((0, int(H * .30), W, int(H * .66)))
            im = im.resize((px, round(px * im.height / im.width))); ImageDraw.Draw(im).text((3, 2), f.split('_')[-1][:-4], fill='red'); ims.append(im)
        R = Image.new('RGB', (px * len(ims), ims[0].height))
        for i, im in enumerate(ims): R.paste(im, (i * px, 0))
        hs.append(R)
    O = Image.new('RGB', (max(h.width for h in hs), sum(h.height for h in hs))); y = 0
    for h in hs: O.paste(h, (0, y)); y += h.height
    O.save(out, quality=88); shutil.rmtree(d); print(out, O.size)
def measure(kind, runs, jobs=4):
    with ThreadPoolExecutor(jobs) as e: list(e.map(lambda p: take(kind, p, '/tmp', head=True, measure=True), [runs[i::jobs] for i in range(jobs) if runs[i::jobs]]))
