"""鍵どおりに持った時、剣がどの部品に刺さるか(避ける計算を切って測る)。why.py 技"""
import os,sys; os.environ['SOLID']='0'; os.environ['DRAFT']='1'
import flow,numpy as np
from make import *
from resid import *
def one(k):
    n,r,i,c=flow.run(k); L=flow.CL[k][1]['cancel']; o=[]
    for t in range(0,L+1):
        row=r[t]; rot={b:R.from_quat(np.array(row[j*4:j*4+4],float)) for j,b in enumerate(J)}; P,Q=fk(rot,np.array(row[76:79])/32767); X=swordpts(row,P,Q); m={}
        for b,n_,of,ce,rad in HULL:
            Y=Q[b].inv().apply(X-P[b]); q=np.abs(Y-ce).max(1)<rad+.02
            if q.any():
                e=-(Y[q]@n_.T+of); k_=e.min(1); a=k_.argmax()
                if k_[a]>-.0: 
                    if k_[a]>m.get(b,(0,))[0]: nn=Q[b].apply(n_[e[a].argmin()]); m[b]=(k_[a],np.round(nn,1).tolist(),round(float((X[q][a]-i[t]['g'])@i[t]['d']),2))
        o.append((t,m,i[t]['om']))
    return k,o
for k,o in flow.pmap(one,sys.argv[1].split(',')):
    print(k); 
    print('   傾け',[(t,round(om)) for t,m,om in o if t%3==0 and om>5])
    for t,m,om in o:
        if m: print('  ',t,' '.join(f'{b} {v[0]*100:.0f}cm 押す向き{v[1]} 剣の{v[2]}m' for b,v in m.items()))
