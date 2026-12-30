"""python3 weigh.py 写しの場所 [場所2 ...] [--list] [--size 720x1600] : 決めた場面の重さを、版ごとに並べる。時間はほかの計算が動いていない時だけ信じる"""
import json, os, sys, film
SC = [dict(move='idle', dist=5, times=[.3], tag='近くで構える'), dict(move='idle', dist=12, times=[.3], tag='離れて見る'), dict(move=1, dist=9, side='L', times=[1.50], tag='伏せ撃ちの瞬間'), dict(move=4, dist=8, side='L', plan=['stab'], times=[3.55], tag='子機が刺さる'),
      dict(move='fury', dist=9, times=[4.6], tag='子機12基'), dict(move=10, dist=9, furious=True, times=[1.9], tag='両砲斉射'), dict(move='entry', times=[1.2], tag='登場'), dict(move='fall', dist=6, times=[2.1], tag='撃破')]
def weigh(game, size=(720, 1600), draw=6, sc=SC, **k):
    film.GAME = game; old = film.subprocess.run
    def run(cmd, **kw): return old([c.replace('film.gd', 'weigh.gd') if isinstance(c, str) else c for c in cmd], **kw)
    film.subprocess.run = run
    try: s = film.take([dict(x) for x in sc], '/tmp', size=size, draw=draw, **k)
    finally: film.subprocess.run = old
    return [json.loads(l[6:]) for l in s.splitlines() if l.startswith('WEIGH')], [l for l in s.splitlines() if l.startswith('LIST')]
if __name__ == '__main__':
    A = sys.argv[1:]; ls = '--list' in A; size = tuple(int(x) for x in A[A.index('--size')+1].split('x')) if '--size' in A else (720, 1600); G = [a for a in A if a.startswith('/')]; T = {}
    for g in G:
        r, l = weigh(g, size, sc=SC[:1] if ls or os.environ.get('ONE') else SC, list=ls); T[g] = r; print(g); [print('  ', x) for x in l]
        for x in r: print('  ', x)
