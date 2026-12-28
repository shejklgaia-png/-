import flow,sys,pickle as pk
from flow import *
sys.path.insert(0,'/home/user/flowwork/view'); import view
CAND=dict(
 TOP=None,
 A=((-68,-2,4),(.16,.10),(-128,14,12),(.36,.42,-.30),(-104,-6),FT(-46,-.42,-.52)),
 B=((-70,-2,4),(.16,.10),(-140,12,12),(.36,.44,-.26),(-110,4),FT(-46,-.42,-.52)),
 C=((-70,-2,4),(.16,.10),(-150,12,12),(.34,.42,-.26),(-118,6),FT(-46,-.42,-.52)),
 D=((-68,0,4),(.18,.10),(-128,16,12),(.36,.47,-.27),(-118,-14),FT(-46,-.42,-.52)))
def one(k):
    p=TOP if CAND[k] is None else open_arms(CAND[k],upedge); e=upedge(p); r,i=solve(build([P(0,p),P(6,p)],6,e,e,[])); return k,r[3],i[3],p
if __name__=='__main__':
    R_=pmap(one,list(CAND)); u=pk.load(open('/tmp/claude-0/s/293457622661/scratchpad/an/row13.pkl','rb')); cams=['back','qbl','qb','left','right','qf']
    cells=[view.label(view.draw(u['user'],c,330,dist=7.5),'#13 '+c) for c in cams]
    for k,r,i,p in R_:
        print(k,'握り',np.round(p[3],2),'刃先',np.round(p[4]),'手首 %.0f/%.0f ひねり %.0f/%.0f 傾け%.0f'%(i['wR'],i['wL'],i['tR'],i['tL'],i['om'])); cells+=[view.label(view.draw(r,c,330,dist=7.5),k+' '+c) for c in cams]
    view.sheet(cells,len(cams),'/tmp/claude-0/s/293457622661/scratchpad/cand.png')
