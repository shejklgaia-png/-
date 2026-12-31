"""盾が割れてから追撃までの動画。python3 tools/battle_bots/shield_chase_film.py --game 写し --boss renso --move 1 --dist 5 --mode dodge --out 出力.mp4
before 秒だけ割れる前から、after 秒後まで。"""
import argparse, glob, json, os, re, shutil, subprocess, tempfile
p = argparse.ArgumentParser(); A = p.add_argument
A('--game', default='.'); A('--boss'); A('--level', default='normal'); A('--move', type=int); A('--dist', type=float, default=4.0); A('--bear', type=float, default=0); A('--seed', type=int, default=1); A('--mode', default='dodge'); A('--out'); A('--before', type=float, default=1.0); A('--after', type=float, default=5.0); A('--fps', type=int, default=30); A('--size', default='540x1170'); A('--furious', action='store_true'); A('--sheet', default=''); A('--debug', action='store_true'); A('--check', action='store_true'); A('--who', default='')
a = p.parse_args(); d = tempfile.mkdtemp(prefix='chase')
json.dump(dict(boss=a.boss, level=a.level, move=a.move, dist=a.dist, bear=a.bear, seed=a.seed, mode=a.mode, out=d+'/s', after=a.after, every=999 if a.check else 1/a.fps, furious=a.furious, debug=a.debug, **({'who': a.who} if a.who else {})), open(d+'/j.json', 'w'))
env = dict(os.environ, HOME=d, XDG_DATA_HOME=d, XDG_CONFIG_HOME=d, XDG_CACHE_HOME=d)
HEAD = ['godot', '--headless'] if a.check else ['xvfb-run', '-a', '-s', '-screen 0 1600x3200x24', 'godot']   # check: 絵を撮らず、出る技と時刻だけを見る
r = subprocess.run(HEAD + [ '--path', a.game, '--audio-driver', 'Dummy', '--fixed-fps', '60', '--resolution', a.size, *([] if a.check else ['--rendering-driver', 'opengl3']), '-s', 'res://tools/battle_bots/shield_chase_film.gd', '--', d+'/j.json'], capture_output=True, text=True, env=env, timeout=900)
s = r.stdout+r.stderr; print(a.boss, a.move, a.mode); [print('  ', l[:200]) for l in s.splitlines() if re.match('(BREAK|DBG|FREE|CHASE|HIT|FRAMES)', l) or 'SCRIPT ERROR' in l or ('at:' in l and 'res://' in l)]
F = sorted(glob.glob(d+'/s_*.jpg')); m = re.search(r'broke ([\d.-]+)', s); k = float(m.group(1)) if m else 0
if F and k > 0:
    F = F[max(0, int(k-a.before*a.fps)):]
    [os.rename(f, f'{d}/{i:05d}.jpg') for i, f in enumerate(F)]
    if a.out: subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(a.fps), '-i', d+'/%05d.jpg', '-c:v', 'libx264', '-crf', '20', '-pix_fmt', 'yuv420p', a.out])
    if a.sheet:                            # 0.33秒ごとの連続写真
        from PIL import Image, ImageDraw
        P = [(i/a.fps-a.before, f'{d}/{i:05d}.jpg') for i in range(0, len(F), a.fps//3)]; w, h = 230, 340; c = 8; W = Image.new('RGB', (w*c, h*-(-len(P)//c)))
        for i, (t, f) in enumerate(P):
            im = Image.open(f); im = im.crop((0, int(im.height*.14), im.width, int(im.height*.14)+int(im.width*h/w))).resize((w, h)); ImageDraw.Draw(im).text((4, 4), f'{t:+.2f}', fill='white'); W.paste(im, ((i%c)*w, i//c*h))
        W.save(a.sheet)
shutil.rmtree(d, ignore_errors=True)
