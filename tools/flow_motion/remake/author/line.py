import pickle as pk,numpy as np,flow,sys
from make import *
D=pk.load(open('../out/r24s.pkl','rb'))
for n,(rows,i,c) in D.items():
    o=[]
    for h in flow.CL[n][1]['hits']:
        for t in (h-1,h,h+1):
            r=rows[t]; rot={b:R.from_quat(np.array(r[j*4:j*4+4],float)) for j,b in enumerate(J)}; P,Q=fk(rot,np.array(r[76:79])/32767); H=P['Hand_R']; q=Q['Hand_R']
            g=q.apply(GR)+H; d=q.apply(SEAT.apply([0,0,-1.])); tip=g+d*(1.88-r[80]/1000); s=P['UpperArm_R'] if 'UpperArm_R' in P else 0; a=unit(H-s); b=unit(tip-H); o.append('%.0f'%np.degrees(np.arccos(a@b)))
        o.append('床%.2f|'%min((lambda r:0)(0),0))
    if o: print(n,' '.join(o).replace('床0.00',''))
