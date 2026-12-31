import sys,os,glob,subprocess,shutil,json
sys.path.insert(0,'/home/claude/g/tools/quadtwin/bots'); os.environ['SERA_GAME']='/home/claude/g'
import film
from concurrent.futures import ThreadPoolExecutor
D='/home/claude/clips'
M=[(1,'轢き突撃',dict(dist=8,to=4.6)),(2,'折り返し突撃',dict(dist=8,to=7.4)),(3,'独楽回り',dict(dist=4,to=3.6)),(4,'後進轢き',dict(dist=4,bear=180,z=-2,to=3.0)),(5,'追い掃射',dict(dist=7,to=4.8)),(6,'杭撃ち',dict(dist=10,to=5.0)),(7,'二連杭撃ち',dict(dist=10,to=6.8)),(8,'杭踏み',dict(dist=4,to=2.9)),(9,'六連ロケット',dict(dist=9,to=3.9)),(10,'跳び杭',dict(dist=9,z=-9,to=5.0)),(11,'反動跳び',dict(dist=4,to=7.6,chain=5)),('entry','登場',dict(**{'from':0.2},to=4.0)),('fall','撃破',dict(dist=6,to=5.0))]
def go(j):
    n,side=j; m,name,o=M[n]; d=f'{D}/{n:02d}_{"s" if side else "g"}'; shutil.rmtree(d,ignore_errors=True); os.makedirs(d)
    r={'move':m,'z':-6,'every':1/30,'tag':'v',**o}
    film.take([r],d,size=(960,540) if side else (540,1170),timeout=900,side=side)
    print(n,side,len(os.listdir(d)),flush=True)
if __name__=='__main__':
    want=[int(x) for x in sys.argv[1].split(',')] if len(sys.argv)>1 else range(len(M))
    with ThreadPoolExecutor(4) as e: list(e.map(go,[(n,s) for n in want for s in (False,True)]))
