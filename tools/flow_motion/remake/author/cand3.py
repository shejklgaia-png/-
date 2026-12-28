import flow,sys,pickle as pk
from flow import *
sys.path.insert(0,'/home/user/flowwork/view'); import view
F=FT
CAND=dict(
 R1=((-70,-1,4),(.17,.10),(-134,15,12),(.29,.37,-.28),(-145,10),AIR_R),
 R2=((-70,-1,4),(.17,.10),(-134,15,12),(.27,.36,-.31),(-155,14),AIR_R),
 R3=((-70,-1,4),(.17,.10),(-134,15,12),(.24,.34,-.35),(-165,14),AIR_R),
 R4=((-74,-1,4),(.17,.10),(-142,15,12),(.27,.38,-.31),(-158,20),AIR_R),
 L2=((70,-1,-4),(.17,.10),(134,15,-12),(-.05,.36,-.32),(155,14),AIR_L),
 L3=((70,-1,-4),(.17,.10),(134,15,-12),(-.02,.34,-.36),(165,14),AIR_L),
)
def one(k):
    p=CAND[k]; sg=1. if k[0]!='L' else 1.
    if k[0]=='U': p=open_arms(p); e=rest(p)
    else: p=open_arms(p,upedge); e=upedge(p)
    r,i=solve(build([P(0,p),P(6,p)],6,e,e,[])); return k,r[3],i[3],p
if __name__=='__main__':
    R_=pmap(one,list(CAND)); cams=['back','qbl','qb','left','right','qf','front']
    cells=[]
    for k,r,i,p in R_:
        print(k,'握り',np.round(p[3],2),'刃先',np.round(p[4]),'手首 %.0f/%.0f ひねり %.0f/%.0f 傾け%.0f'%(i['wR'],i['wL'],i['tR'],i['tL'],i['om'])); cells+=[view.label(view.draw(r,c,280,dist=7.),k+' '+c) for c in cams]
    view.sheet(cells,len(cams),'/tmp/claude-0/s/293457622661/scratchpad/cand3.png')
