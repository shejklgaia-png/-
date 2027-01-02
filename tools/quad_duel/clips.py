"""技の動画。1技ずつ、本編の画面と横からの画面を撮って、番号、名前、予備と当たりと隙の帯を付けてつなぐ。python3 clips.py shoot|join grey|green 置き場 [技,…]"""
import sys, os, glob, subprocess, shutil, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import film
from concurrent.futures import ThreadPoolExecutor
# 名前, 距離, 長さ, 当たりの帯[(始め,終わり)], 隙(始め,終わり), 避け方
MOVES = {'grey': [('横殴り', 4.6, 3.75, [(1.30, 1.47)], (1.60, 3.05), '砲を引いた側を見て、横か後ろへ'), ('叩きつけ', 5, 4.3, [(1.80, 1.98)], (1.95, 3.25), '振り下ろす直前に、横か後ろへ'), ('突き撃ち', 8, 4.5, [(1.18, 1.46), (1.90, 2.1)], (2.05, 3.75), '横か後ろへ。砲が止まった側には居ない'),
  ('挟み潰し', 4.4, 3.5, [(1.14, 1.34)], (1.42, 2.80), '後ろへ下がるか、懐へ飛び込む'), ('腹落とし', 4.2, 4.4, [(1.22, 1.42)], (1.34, 3.05), '立ち上がったら、輪の外へ走る'), ('横滑り当て', 9, 4.0, [(0.96, 1.85)], (1.95, 3.55), '進む線から横へ出る'),
  ('地走り弾', 13, 4.2, [(1.50, 2.75)], (1.65, 3.35), '床の割れを横へかわして走り込む'), ('顎機銃', 10, 3.4, [(0.80, 2.45)], (2.55, 3.25), '横へ走り続ければ当たらない'), ('回し殴り', 4.6, 5.1, [(1.30, 1.47), (2.34, 2.56)], (2.72, 4.45), '後半だけ。後ろへ離れ、2回目の後に斬る')],
 'green': [('挟み掃射', 9, 4.1, [(0.95, 2.65)], (2.70, 3.80), '左右の弾が閉じる前に、前へ詰める'), ('回り込み撃ち', 8, 4.0, [(0.88, 2.30)], (2.35, 3.75), '相手が回って行く側へ走ると、弾が遅れる'), ('稲妻砲', 10, 4.3, [(1.02, 1.15), (1.77, 1.9), (2.54, 2.7)], (2.62, 3.95), '同じ向きへ走り続ける'), ('すれ違い払い', 10, 3.7, [(1.00, 1.85)], (2.10, 3.45), '脚を上げた側の、脚が届かない外へ抜ける'),
  ('砲塔回し撃ち', 6, 5.1, [(1.10, 3.85)], (3.95, 4.90), '懐か、後ろへ。まん中の距離が危ない'), ('三点砲', 14, 4.4, [(1.45, 1.7), (2.10, 2.3), (2.84, 3.05)], (2.95, 4.15), '左右に外す2発は動かず、3発目で横へ'), ('突き放し', 4, 3.35, [(1.05, 1.23)], (1.55, 2.85), '張り付きすぎない。立ち上がったら横へステップ'), ('排熱', 4.2, 5.5, [(1.15, 1.35)], (1.35, 4.75), '熱風だけ離れてよけ、ふたが閉じるまで斬る'), ('過熱乱れ撃ち', 11, 4.5, [(0.85, 3.95)], (4.4, 4.5), '後半だけ。横へ走り続ければ当たらない')]}
# 避けて見せる時の動き。避けると、隙の間に共通のカウンター(橙色)が付く
DODGE = {'叩きつけ': ('stepB', 1.6), '突き撃ち': ('stepL', .98), '腹落とし': ('stepB', .9), '地走り弾': ('stepR', 1.8), '顎機銃': ('left', .45, 2.5), '回し殴り': ('stepB', 1.08), '挟み掃射': ('fore', .45, 2.7), '稲妻砲': ('left', .45, 2.7), '三点砲': ('stepL', 2.68), '過熱乱れ撃ち': ('left', .45, 4.0)}
def shoot(kind, d, only=None, dodge=False):
    d = os.path.abspath(d)
    jobs = []
    for i, (m, dist, t, *_ ) in enumerate(MOVES[kind]):
        if only and m not in only: continue
        os.makedirs(d, exist_ok=True); [os.remove(f) for f in glob.glob(f'{d}/s_*_{kind}{i+1}_*')]
        n = round(t * 60) + 12; jobs.append((t, dict(move=m, dist=dist, mirror=False, times=[round(k / 60, 4) for k in range(n)], tag=f'{kind}{i+1}', late=m in ('回し殴り', '過熱乱れ撃ち'), **(dict(zip(('player', 'when', 'until'), DODGE[m])) if dodge else {}))))
    jobs.sort(key=lambda x: -x[0]); s = time.time()
    with ThreadPoolExecutor(4) as e: list(e.map(lambda r: film.take(kind, [r[1]], d, ('game', 'side'), (540, 1170), 1500, swap=True), jobs))
    print(kind, round(time.time() - s), '秒')
def join(kind, d, out):
    from PIL import Image, ImageDraw, ImageFont
    F = os.environ.get('SERA_GAME', '.') + '/assets/fonts/UDEVGothic-Bold.ttf'; big, mid = ImageFont.truetype(F, 40), ImageFont.truetype(F, 24)
    p = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '720x1280', '-r', '30', '-i', '-', '-c:v', 'libx264', '-crf', '24', '-preset', 'medium', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out], stdin=subprocess.PIPE); total = 0
    for i, (m, dist, t, hits, slack, tip) in enumerate(MOVES[kind]):
        g = sorted(glob.glob(f'{d}/s_game_{kind}{i+1}_*.jpg')); s = sorted(glob.glob(f'{d}/s_side_{kind}{i+1}_*.jpg'))
        head = Image.new('RGB', (720, 126), (18, 24, 30)); w = ImageDraw.Draw(head); w.text((20, 6), f'{i+1}  {m}', font=big, fill=(255, 255, 255)); w.text((20, 56), tip, font=mid, fill=(240, 201, 138))
        X = lambda a: 20 + 680 * a / t
        w.rectangle((20, 96, 700, 116), fill=(58, 70, 82)); w.rectangle((X(slack[0]), 96, X(slack[1]), 116), fill=(86, 176, 120))
        for a, b in hits: w.rectangle((X(a), 96, X(b), 116), fill=(222, 92, 80))
        for k in range(min(len(g), len(s))):
            H = head.copy(); c = ImageDraw.Draw(H); now = min(k / 30, t); c.rectangle((X(now) - 2, 90, X(now) + 2, 122), fill=(255, 255, 255))
            ph = '当たり' if any(a <= now <= b for a, b in hits) else '隙' if slack[0] <= now <= slack[1] else '予備' if now < hits[0][0] else ''
            c.text((610, 14), ph, font=mid, fill={'当たり': (255, 130, 115), '隙': (130, 220, 160)}.get(ph, (200, 208, 216)))
            W = Image.new('RGB', (720, 1280)); W.paste(H, (0, 0)); W.paste(Image.open(g[k]).convert('RGB').crop((0, 100, 540, 665)).resize((720, 753)), (0, 126)); a = Image.open(s[k]).convert('RGB'); W.paste(a.crop((0, 425, 540, 726)).resize((720, 401)), (0, 879)); p.stdin.write(W.tobytes()); total += 1
    p.stdin.close(); p.wait(); print(out, round(total / 30, 1), '秒', round(os.path.getsize(out) / 1e6, 1), 'MB')
def pair(old, new, out, items):
    from PIL import Image, ImageDraw, ImageFont
    F = os.environ.get('SERA_GAME', '.') + '/assets/fonts/UDEVGothic-Bold.ttf'; big, mid = ImageFont.truetype(F, 38), ImageFont.truetype(F, 23)
    p = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '1080x1358', '-r', '30', '-i', '-', '-c:v', 'libx264', '-crf', '24', '-preset', 'medium', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out], stdin=subprocess.PIPE); total = 0
    for it in items:
        kind, n = it.split(':'); i = int(n) - 1; m, dist, t, hits, slack, tip = MOVES[kind][i]; who = '灰' if kind == 'grey' else '緑'
        L = [[sorted(glob.glob(f'{d}/s_{v}_{kind}{n}_*.jpg')) for v in ('game', 'side')] for d in (old, new)]
        head = Image.new('RGB', (720, 156), (18, 24, 30)); w = ImageDraw.Draw(head); w.text((16, 4), f'{who}{n}  {m}', font=big, fill=(255, 255, 255)); w.text((16, 52), tip, font=mid, fill=(240, 201, 138)); w.text((16, 122), '前(棒立ち)', font=mid, fill=(200, 208, 216)); w.text((376, 122), '今(避けた時)', font=mid, fill=(255, 255, 255))
        X = lambda a: 20 + 680 * a / t
        w.rectangle((20, 90, 700, 110), fill=(58, 70, 82)); w.rectangle((X(slack[0]), 90, X(slack[1]), 110), fill=(86, 176, 120))
        for a, b in hits: w.rectangle((X(a), 90, X(b), 110), fill=(222, 92, 80))
        for k in range(len(L[1][0])):
            H = head.copy(); now = min(k / 30, t); ImageDraw.Draw(H).rectangle((X(now) - 2, 84, X(now) + 2, 116), fill=(255, 255, 255)); W = Image.new('RGB', (1080, 1358)); W.paste(H.resize((1080, 234)), (0, 0))
            for c in (0, 1):
                g, s = (x[min(k, len(x) - 1)] for x in L[c]); W.paste(Image.open(g).convert('RGB').crop((0, 60, 538, 880)), (c * 542, 234)); W.paste(Image.open(s).convert('RGB').crop((0, 425, 538, 726)), (c * 542, 1057))
            p.stdin.write(W.tobytes()); total += 1
    p.stdin.close(); p.wait(); print(out, round(total / 30, 1), '秒', round(os.path.getsize(out) / 1e6, 1), 'MB')
if __name__ == '__main__':
    a = sys.argv
    if a[1] in ('shoot', 'dodge'): shoot(a[2], a[3], a[4].split(',') if len(a) > 4 else None, a[1] == 'dodge')
    elif a[1] == 'pair': pair(a[2], a[3], a[4], a[5:])
    else: join(a[2], a[3], a[4])
