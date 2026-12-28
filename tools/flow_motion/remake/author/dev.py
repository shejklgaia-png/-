"""当たりの前後で、鍵の面・計算後の面が、当たりの線からどれだけずれるか。dev.py pkl 技 面の傾き"""
import pickle as pk,sys,numpy as np,flow
from make import *
D=pk.load(open(sys.argv[1],'rb'))
for n in sys.argv[2:]:
    r,i,c=D[n][:3]
    for h in flow.CL[n][1]['hits']:
        d=np.array([q['d'] for q in i]); u,s_,v=np.linalg.svd(d[h-5:h+2]); m=v[2]; K_=np.asarray(c['d']); a=lambda x:np.degrees(np.arcsin(np.clip(x@m,-1,1)))
        print(n,h,'面の傾き%.0f'%np.degrees(np.arccos(abs(m[1]))),' '.join(f'{t-h}:{a(d[t]):.0f}(鍵{a(K_[t]):.0f},傾{i[t]["om"]:.0f})' for t in range(h-7,h+9)))
