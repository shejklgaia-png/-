import sys,pickle as pk,numpy as np; from make import *
r,i,c=pk.load(open(f'../out/{sys.argv[1]}.pkl','rb'))['FLOW_1'][:3]; q=r[:,:76].reshape(len(r),19,4)/32767.; dq=np.degrees(2*np.arccos(np.clip(np.abs((q[1:]*q[:-1]).sum(-1)),0,1)))
for t in range(int(sys.argv[2]),int(sys.argv[3])):
    o=sorted(((round(float(dq[t,k])),b) for k,b in enumerate(J)),reverse=True)[:6]; print(f'{t}->{t+1}',o,'左ひじの回り',round(np.degrees(i[t]['sw'][1])) if abs(i[t]['sw'][1])<7 else round(float(i[t]['sw'][1])))
