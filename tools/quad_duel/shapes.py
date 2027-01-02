"""隙の姿と待機の影絵を、本編のカメラで並べる。python3 shapes.py grey|green 出力.jpg 技:距離:時刻,時刻 …  最後に待機との重なり(1なら同じ形)を出す"""
import sys, os, tempfile, shutil
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import film
from concurrent.futures import ThreadPoolExecutor
def run(kind, out, items, px=230):
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
    d = tempfile.mkdtemp(prefix='qm'); rs = []
    for i, it in enumerate(items):
        m, dist, ts = it.split(':'); rs.append(dict(move=m, dist=float(dist), mirror=False, late=True, bear=0, times=[0.02] + [float(x) for x in ts.split(',')], tag=f'{i:02d}'))
    with ThreadPoolExecutor(4) as e: list(e.map(lambda r: film.take(kind, [r], d, ('game',), mask=True), rs))
    def shape(tag, t):
        n = f'{tag}_{round(t * 1000):05d}.jpg'; a = Image.open(f'{d}/s_game_{n}').convert('RGB'); b = Image.open(f'{d}/s_mask_{n}').convert('RGB')
        g = ImageChops.difference(a, b).convert('L').point(lambda v: 255 if v > 10 else 0); g.paste(0, (0, 0, g.width, 90)); g = g.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(13)).filter(ImageFilter.MaxFilter(9)); return a, g, g.getbbox()
    def fit(g, box):                              # 幅をそろえて重ねる。遠さの違いは形の違いに数えない
        c = g.crop(box); s = 200 / max(c.width, c.height); c = c.resize((max(1, round(c.width * s)), max(1, round(c.height * s)))); q = Image.new('L', (220, 220)); q.paste(c, ((220 - c.width) // 2, 210 - c.height)); return q
    rows = []
    for r in rs:
        cells = []; base = None
        for t in r['times']:
            a, g, box = shape(r['tag'], t); f = fit(g, box); base = base or f
            A = base.tobytes(); B = f.tobytes(); io = sum(1 for x, y in zip(A, B) if x > 99 and y > 99) / max(1, sum(1 for x, y in zip(A, B) if x > 99 or y > 99))
            k = a.crop((0, 90, a.width, 560)).resize((px, round(px * 470 / a.width))); c = Image.new('RGB', (px, k.height + 222), 'white'); c.paste(k, (0, 0)); c.paste(Image.composite(Image.new('RGB', (220, 220), 'black'), Image.new('RGB', (220, 220), 'white'), f), (5, k.height)); w = ImageDraw.Draw(c); w.text((4, 4), f'{t:.2f}', fill='red'); w.text((4, k.height + 4), f'{io:.2f}', fill='blue'); cells.append(c)
            if t != r['times'][0]: print(r['move'], t, round(io, 2))
        R = Image.new('RGB', (px * len(cells), cells[0].height)); [R.paste(c, (i * px, 0)) for i, c in enumerate(cells)]; rows.append(R)
    O = Image.new('RGB', (max(x.width for x in rows) * 2, rows[0].height * ((len(rows) + 1) // 2)), 'white')
    for i, x in enumerate(rows): O.paste(x, ((i % 2) * O.width // 2, (i // 2) * x.height))
    O.save(out, quality=85); shutil.rmtree(d); print(O.size)
if __name__ == '__main__': run(sys.argv[1], sys.argv[2], sys.argv[3:])
