"""ゲームを起動せず、1つの動きに残る刺さりを測る(ひじから先は除く)"""
import flow,make,sys,numpy as np
from make import *
def resid(name,rows,info,c):
    o={}
    for t in range(flow.CL[name][1]['length']):
        row=rows[t]; rot={b:R.from_quat(np.array(row[j*4:j*4+4],float)) for j,b in enumerate(J)}; P,Q=fk(rot,np.array(row[76:79])/32767); X=swordpts(row,P,Q)
        for b,n,of,ce,rad in HULL:
            Y=Q[b].inv().apply(X-P[b]); m=np.abs(Y-ce).max(1)<rad
            if m.any():
                d=-(Y[m]@n.T+of).max(1).min() if False else (-(Y[m]@n.T+of)).min(1).max()
                if d>.005: o.setdefault(b,{})[t]=max(d,o.get(b,{}).get(t,0))
    return ' '.join('%s %.0fcm(%d-%d,%d)'%(b,max(v.values())*100,min(v),max(v),len(v)) for b,v in o.items()) or 'なし'
if __name__=='__main__':
    def one(k): n,r,i,c=flow.run('FLOW_'+k); return n,r,i,c
    res=flow.pmap(one,sys.argv[1].split(','))
    for n,r,i,c in res: print(n,'傾け%.0f'%max(x['om'] for x in i),resid(n,r,i,c))
    flow.report({n:(r,i,c) for n,r,i,c in res})
