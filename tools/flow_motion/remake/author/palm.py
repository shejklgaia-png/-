"""左右の手のひらの向き、刃から見た握りの角度(180=刃の進む向きに正しく構えた左手)、前腕と刃の開き、手首の曲がり"""
import sys,pickle as pk,numpy as np
from make import *
def rowinfo(r):
    rot={b:R.from_quat(np.array(r[j*4:j*4+4],float)) for j,b in enumerate(J)}; P,Q=fk(rot,np.array(r[76:79])/32767); o={}
    for s,k in (('R',1),('L',-1)):
        f=P['Hand_'+s]-P['Forearm_'+s]; f=f/np.linalg.norm(f); u=P['Forearm_'+s]-P['UpperArm_'+s]; u=u/np.linalg.norm(u); o[s]=dict(palm=Q['Hand_'+s].apply([0,-1.,0]),f=f,bend=np.degrees(np.arccos(np.clip(u@f,-1,1))),x=Q['Hand_'+s].apply([k,0,0.]))
    o['chest']=Q['Chest']; return o
if __name__=='__main__':
    r,i,c=pk.load(open(sys.argv[1],'rb'))[sys.argv[2]][:3]; T=eval(sys.argv[3]); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1)))
    print('コマ|左:握り 手のひら(右,上,後ろ) 前腕と刃 ひじ 手首|右:手のひら 前腕と刃 ひじ 手首')
    for t in T:
        o=rowinfo(r[t]); d=np.array(i[t]['d']); e=np.array(i[t]['e']); L,Rr=o['L'],o['R']; print('%3d| %4d %s %3d %3d %3d | %s %3d %3d %3d'%(t,(r[t,87]/1000*57.2958+0)%360,L['palm'].round(1),A(L['f'],d),L['bend'],A(L['f'],L['x']),Rr['palm'].round(1),A(Rr['f'],d),Rr['bend'],A(Rr['f'],Rr['x'])))
