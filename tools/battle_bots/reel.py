"""技ごとの番号つき動画。reel.py 出力先.mp4 [--hi] [--only 1,3] : 1技ずつ撮り、番号、名前、避け方を上に書いて1本につなぐ"""
import glob, os, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw, ImageFont
import film
# 番号, 技, 見せる長さ, 相手までの距離, 自機の動き(stepL 左へ、stepB 後ろへ), いつ, 名前, 説明, ほかの指定
MOVES = [(1, 1, 2.3, 2.6, 'stepB', .60, '翼薙ぎ(左右)', '近い。後ろか横へ避けると背中が空く', {}), (2, 3, 2.7, 5, 'stepL', .84, '杭落とし', '跳んで足から落ちる。横へ避けると大きな隙', {}), (3, 4, 1.9, 2.4, 'stepL', .40, '二段蹴り', '横へ2回。1回で安心しない', {}), (4, 5, 3.9, 9, 'stepL', 1.10, '通過斬り', '引いてから真っすぐ抜ける。抜けた後の背中が隙', {}),
         (5, 6, 4.1, 9, 'stepB', 1.38, '弧斬り(左右)', '曲がりながら片翼で斬る。翼を壊すとその側が消える', {}), (6, 8, 4.4, 9, 'stepL', 1.10, '返し斬り', '抜けて、すぐ折り返す', {}), (7, 9, 4.3, 7, 'stepL', 2.36, '逆落とし', '真上から両手で落ちる。影を見て横へ', {}), (8, 10, 3.4, 3, 'stepL', .82, '天鉤', '盾を崩してつかむ。見て避けると手が床に刺さる', {}),
         (9, 11, 1.8, 2.4, 'stepL', .36, '後ろ蹴り', '背中に居座る相手だけに出す', dict(bear=180)), (10, 12, 2.9, 2.6, 'stepB', .38, '爪の連打', '翼を失うと増える3連打', dict(lost='lr')), (11, 13, 3.0, 8, 'stepL', .68, '低い突進', '翼を失った後、離れても詰めてくる', dict(lost='lr')), (12, 'fury', 2.4, 4, 'stand', 0, '点火', '体力が半分。ここから技がつながる', {}), (13, 'fall', 3.2, 4, 'stand', 0, '撃破', '', {})]
FONT = os.environ.get('FONT') or subprocess.run(['fc-match', '-f', '%{file}', 'Noto Sans CJK JP:bold'], capture_output=True, text=True).stdout
def one(m, size, fps, hi):
    n, mv, sec, dist, act, when, name, text, more = m; d = tempfile.mkdtemp(prefix='reel'); film.take([dict(move=mv, dist=dist, to=sec, every=1/fps, tag='v', player=act, when=when, **more)], d, size=size); L = sorted(glob.glob(d+'/s_v_*.jpg')); w, h = size; big, small = ImageFont.truetype(FONT, w//15), ImageFont.truetype(FONT, w//26)
    for i, f in enumerate(L): im = Image.open(f).convert('RGB'); g = ImageDraw.Draw(im, 'RGBA'); g.rectangle((0, h*.80, w, h*.80+w*.19), fill=(10, 16, 26, 190)); g.text((w*.04, h*.80+w*.02), f'{n}  {name}', font=big, fill='white'); g.text((w*.04, h*.80+w*.115), text, font=small, fill=(190, 225, 240)); im.save(f'{d}/{i:05d}.jpg', quality=93)
    return n, d, len(L)
def reel(out, only=None, size=(720, 1560), fps=30, hi=False, jobs=4):
    if hi: os.environ['KITE_HI'] = '1'
    M = [m for m in MOVES if not only or m[0] in only]
    with ThreadPoolExecutor(jobs) as e: R = sorted(e.map(lambda m: one(m, size, fps, hi), M))
    o = tempfile.mkdtemp(prefix='reelall'); k = 0
    for n, d, c in R:
        for i in range(c): shutil.move(f'{d}/{i:05d}.jpg', f'{o}/{k:05d}.jpg'); k += 1
        shutil.rmtree(d)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(fps), '-i', o+'/%05d.jpg', '-c:v', 'libx264', '-crf', '22', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out]); shutil.rmtree(o); print(out, k, 'コマ', os.path.getsize(out)//1024, 'KB')
if __name__ == '__main__': A = sys.argv; reel(A[1], [int(x) for x in A[A.index('--only')+1].split(',')] if '--only' in A else None, hi='--hi' in A)
