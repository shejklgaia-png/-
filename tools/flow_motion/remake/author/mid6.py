"""当たり→左下の途中の姿勢を、1コマずつ静止で探す: mid6.py 割合 剣の位相(or方位,仰角) LG の並び"""
import sys; from kf import *
from hit6 import front
W0,C0,w0=np.array([8,-26,-30.]),np.array([-5,-10,-32.]),np.array([.06,-.09]); W1,C1,w1=np.array([47,-34,0.]),np.array([56,-29,-13.]),np.array([.03,-.14])
def st(a):
    u,ph,LG,HR,g,dC,feet=a; W=W0+(W1-W0)*u; C=C0+(C1-C0)*u+np.array(dC); w=w0+(w1-w0)*u; d=PLN(ph,th) if np.isscalar(ph) else ph
    e=carry([PLN(x,th) for x in np.linspace(4,min(ph,3) if np.isscalar(ph) else -45,8)]+[d],eh)
    r,i=one((tuple(W),tuple(w),tuple(C),tuple(g),d,feet),e,HR=HR,SL=TS,line=0.,az=np.radians(205),LG=LG); o=palm.rowinfo(r); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1))); G=gaps(r); D=np.array(i['d']); L,Rr=o['L'],o['R']
    return dict(a=a,r=r,i=i,core=min(G[b] for b in ('Waist','Torso','Chest')),gap=G,cl=max(cross(r,p+'_L') for p in ('Forearm','UpperArm')),cr=max(cross(r,p+'_R') for p in ('Forearm','UpperArm')),bl=L['bend'],fl=A(L['f'],D),wl=A(L['f'],L['x']),br=Rr['bend'],wr=A(Rr['f'],Rr['x']),om=i['om'],sh=i['shift'],sw=i['sw'])
def sc(q): return 4*max(0,3-q['core'])+3*(q['cl'])+(3*q['cr'] if q['a'][3]>.3 else 0)+.6*max(0,q['wl']-80)+200*max(0,q['sh']-.03)+3*max(0,q['om']-3)+2*max(0,3-min(q['gap']['Thigh_L'],q['gap']['Thigh_R']))+(.5*q['br'] if q['a'][3]>.8 else 0)
def pr(q): g=q['gap']; print('%.0f'%sc(q),'握り',np.round(q['a'][4],2).tolist(),'胸+',q['a'][5],'LG',q['a'][2],'| 胴体 %.0f(腰%.0f 腹%.0f 胸%.0f) もも%.0f/%.0f 頭%.0f'%(q['core'],g['Waist'],g['Torso'],g['Chest'],g['Thigh_L'],g['Thigh_R'],g['Head']),'柄 右%d 左%d'%(q['cr'],q['cl']),'右ひじ%.0f 手首%.0f'%(q['br'],q['wr']),'左ひじ%.0f 刃%.0f 手首%.0f'%(q['bl'],q['fl'],q['wl']),'傾け%.0f ずれ%.0fcm'%(q['om'],q['sh']*100),'回り',np.round(q['sw']).tolist())
if __name__=='__main__':
    import itertools; X=eval(sys.argv[1]); Q_=sorted(pmap(st,X),key=sc)
    for q in Q_[:int(sys.argv[2])]: pr(q)
