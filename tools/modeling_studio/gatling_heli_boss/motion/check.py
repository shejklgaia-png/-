"""動作の数値検査。可動域・複合の制限(kin.py)・床・始めと終わりのつながり・速さ・照準。python3 check.py ゲーム用.glb"""
import sys,os,numpy as np
sys.path[:0]=[os.path.dirname(os.path.abspath(__file__)),os.path.dirname(os.path.dirname(os.path.abspath(__file__)))]
import bake,moves,kin
from bake import *
j,d=load(sys.argv[1]);rig=Rig(j);moves.prepare(rig,d);P=rig.points(d);par={c:n['name'] for n in j['nodes'] for c in n.get('children',[])};H0=moves.H0
LIM={'sz':(0,30),'sx':(-45,30),'ex':(0,30),'gx':(-28,30),'gy':(-14,21)}
for c in moves.CLIPS:
    F=[c['at'](f/30) for f in range(round(c['T']*30)+1)];bad=[]
    for n,(a,b) in LIM.items():
        for k in 'LR':
            v=[x[n+k] for x in F]
            if min(v)<a-1e-6 or max(v)>b+1e-6: bad.append((n+k,round(min(v),1),round(max(v),1)))
    kc=[]
    for f,x in enumerate(F):
        for k in 'LR':
            e,p,q,H,t=kin.pose(x['sx'+k],x['sz'+k],x['ex'+k],x['gx'+k],x['gy'+k]);kc.append((p[:,1].max(),min(p[:,0].min(),q[0]-.21),kin.bearing(q,H,t),f,k))
    A=np.array([z[:3] for z in kc]);ang=[k for k in F[0] if k not in('main','tail','spinL','spinR') and k not in moves.STOW]
    V=np.array([[x[k] for k in ang] for x in F]);vel=np.abs(np.diff(V,axis=0))*30;acc_=np.abs(np.diff(V,2,axis=0))*900
    low=[];mz=[]
    for f in range(0,len(F),2):
        W=rig.world(rig.frame(F[f]));mn=min((( rotv(W[i][1],P[i])[:,1].min()+W[i][0][1]),par[i]) for i in P);low.append((round(float(mn[0]),3),f/30,mn[1]))
        t,q=W['Muzzle_L'];t2,q2=W['Muzzle_R'];v=qv(q,np.array([0,0,1.]));v2=qv(q2,np.array([0,0,1.]));mz.append((f/30,np.degrees(np.arctan2(v[0],v[2])),np.degrees(np.arctan2(v2[0],v2[2])),np.degrees(np.arcsin(v[1])),np.degrees(np.arcsin(v2[1])),t[1]))
    print('==',c['name'],'可動域超え',bad,'上端',A[:,0].max().round(3),'(<=.85) 内端',A[:,1].min().round(3),'(>=.72) 軸受け',A[:,2].min().round(3),'最低点',min(low))
    e=lambda x,y:max((abs(x[k]-y[k]),k) for k in ang)
    print('  始め-浮遊',e(F[0],H0),'終わり-浮遊',e(F[-1],H0),'車輪',F[0]['gL'],'→',F[-1]['gL'])
    i=np.unravel_index(vel.argmax(),vel.shape);print('  最速',ang[i[1]],round(vel[i],0),'度/秒 at',round(i[0]/30,2))
    if 'Sweep' in c['name']:
        E=[]
        for f,x in enumerate(F):
            if moves.S0<=f/30<=moves.S1:
                psi=np.radians(moves.AIM(f/30));G=np.array([moves.RANGE*np.sin(psi),moves.AIMY,moves.RANGE*np.cos(psi)])
                for k in 'LR': t,v=moves.muzzle(x,k);E.append((np.linalg.norm(np.cross(v,G-t)),f/30,k,x['gx'+k],x['gy'+k]))
        E=np.array([(e[0],e[1],e[3],e[4]) for e in E]);print('  狙いのずれ 最大%.2fm(t%.2f) 平均%.2fm'%(E[:,0].max(),E[E[:,0].argmax(),1],E[:,0].mean()),'砲の上下',E[:,2].min().round(1),E[:,2].max().round(1),'左右',E[:,3].min().round(1),E[:,3].max().round(1))
