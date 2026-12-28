"""当たる瞬間の右腕: ひじの曲がり(0=まっすぐ)、前腕の軸と、手から剣先への線の開き、剣先が前腕の軸からどれだけ離れるか。elbow.py pkl"""
import pickle as pk,numpy as np,sys, flow_n as flow
from make import *
D=pk.load(open(sys.argv[1],'rb')); nm=sys.argv[2:] or list(D)
for n in nm:
    rows,i,c=D[n][:3]; o=[]
    for h in flow.CL[n][1]['hits']:
        for t in (h-2,h-1,h,h+1,h+2):
            r=rows[t]; rot={b:R.from_quat(np.array(r[j*4:j*4+4],float)) for j,b in enumerate(J)}; P,Q=fk(rot,np.array(r[76:79])/32767); H,E,S=P['Hand_R'],P['Forearm_R'],P['UpperArm_R']; q=Q['Hand_R']
            d=q.apply(SEAT.apply([0,0,-1.])); tip=q.apply(GR)+H+d*(1.88-r[80]/1000); f=unit(H-E); A=lambda a,b:np.degrees(np.arccos(np.clip(unit(a)@unit(b),-1,1)))
            o.append('%.0f/%.0f/%.0f'%(A(E-S,H-E),A(H-E,tip-H),np.linalg.norm((tip-H)-((tip-H)@f)*f)*100))
        o.append('|')
    if o: print(f'{n:11s}','  '.join(o))
