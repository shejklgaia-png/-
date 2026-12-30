"""同じ種の戦闘を、ローとハイで撮って並べる。または1戦を通しで撮る。
fight_film.py 出力先.mp4 [--who expert] [--seed 3] [--from 0] [--to 40] [--level hard] [--hi | --both] [--size 540x1170]"""
import glob, os, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import film
def opt(k, d): return sys.argv[sys.argv.index(k)+1] if k in sys.argv else d
def shoot(hi, size, a, b, fps=30):
    d = tempfile.mkdtemp(prefix='fight'); env = dict(os.environ); run = film.subprocess.run
    if hi: env['KITE_HI'] = '1'
    code = f"import film; print(film.take([dict(move='fight', who={opt('--who', 'expert')!r}, seed={int(opt('--seed', 3))}, times=[{a}+i/{fps} for i in range(int(({b}-{a})*{fps}))], tag='v')], {d!r}, timeout=7200, size={size!r}, level={opt('--level', 'hard')!r})[-300:])"
    r = run([sys.executable, '-c', code], env=env, capture_output=True, text=True); print('ハイ' if hi else 'ロー', r.stdout[-200:], r.stderr[-300:], flush=True); L = sorted(glob.glob(d+'/s_v_*.jpg'))
    for i, f in enumerate(L): os.rename(f, f'{d}/{i:05d}.jpg')
    return d
if __name__ == '__main__':
    out = sys.argv[1]; size = tuple(int(x) for x in opt('--size', '540x1170').split('x')); a, b = float(opt('--from', 0)), float(opt('--to', 40)); K = [False, True] if '--both' in sys.argv else ['--hi' in sys.argv]
    with ThreadPoolExecutor(2) as e: D = list(e.map(lambda h: shoot(h, size, a, b), K))
    ins = sum([['-framerate', '30', '-i', d+'/%05d.jpg'] for d in D], []); mix = ['-filter_complex', '[0][1]hstack'] if len(D) > 1 else []
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', *ins, *mix, '-c:v', 'libx264', '-crf', '23', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out]); [shutil.rmtree(d) for d in D]; print(out, os.path.getsize(out)//1024, 'KB')
