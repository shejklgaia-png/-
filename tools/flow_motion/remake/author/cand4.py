"""刀身が自機の手前に横たわる振りかぶりの候補を、1つの姿勢だけで解いて並べる"""
import os,sys; os.environ.setdefault('NECK','115'); os.environ.setdefault('HTURN','125')
import flow
from flow import *
sys.path.insert(0,'/home/user/flowwork/view'); import view
W,w=(-103,-2,3),(.17,.10)
CAND=dict(
 N1=(W,w,(-175,8,6),(.00,.20,-.42),(-100,8),AIR_R),
 M1=(W,w,(-158,10,8),(-.10,.18,-.45),(-92,4),AIR_R),
 M2=(W,w,(-166,9,7),(-.12,.16,-.45),(-90,4),AIR_R),
 M3=(W,w,(-166,14,4),(-.10,.06,-.46),(-92,6),AIR_R),
 M4=(W,(.17,.02),(-172,14,0),(-.12,.10,-.47),(-94,3),AIR_R),
 M5=(W,(.17,.02),(-160,16,0),(-.14,.10,-.47),(-104,2),AIR_R),
)
def one(k):
    p=CAND[k]; e=upedge(p) if os.environ.get('RAW') else None; p=p if e is not None else open_arms(p,upedge); e=upedge(p); r,i=solve(build([P(0,p),P(6,p)],6,e,e,[])); return k,r[3],i[3],p
if __name__=='__main__':
    cams=['game','back','top','right','left']; cells=[]
    for k,r,i,p in pmap(one,list(CAND)):
        print(k,'握り',np.round(p[3],2),'刃先',np.round(p[4]),'手首 %.0f/%.0f ひねり %.0f/%.0f 傾け%.0f'%(i['wR'],i['wL'],i['tR'],i['tL'],i['om'])); cells+=[view.label(view.draw(r,c,250,dist=7.),k+' '+c) for c in cams]
    view.sheet(cells,len(cams)*2,'/tmp/claude-0/s/293457622661/scratchpad/cand4.png')
