import flow,sys,pickle as pk
from flow import *
sys.path.insert(0,'/home/user/flowwork/view'); import view
F=FT
CAND=dict(
 R1=((-70,-1,4),(.17,.10),(-134,15,12),(.36,.46,-.28),(-116,-10),AIR_R),
 R2=((-72,2,4),(.18,.11),(-138,18,12),(.34,.46,-.28),(-122,-10),FT(-50,-.36,-.54)),
 L1=((70,-1,-4),(.17,.10),(134,15,-12),(-.08,.36,-.32),(116,2),AIR_L),
 L2=((74,2,-4),(.17,.11),(128,16,-14),(.0,.42,-.34),(120,0),FT(50,-.54,-.36)),
 L3=((78,2,-4),(.17,.11),(142,14,-14),(-.04,.40,-.30),(108,4),AIR_L),
 U1=((-72,-44,4),(-.16,-.06),(-134,-34,10),(.30,.06,-.34),(150,-14),LUN),
 U2=((-74,-38,4),(-.12,-.04),(-146,-26,10),(.28,.04,-.36),(166,-18),LUN),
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
    view.sheet(cells,len(cams),'/tmp/claude-0/s/293457622661/scratchpad/cand2.png')
