"""動きのがたつき: 部品ごとの、向きの変わる速さの急な変化(度/コマ^2)と、速さの山の数"""
import pickle as pk,numpy as np,sys,flow
from make import *
from scipy.signal import find_peaks
def tracks(r):
    P0=[];S=[];Q0=[]
    for t in range(len(r)):
        q=r[t,:76].reshape(19,4)/32767.; rot={b:R.from_quat(q[i]) for i,b in enumerate(J)}; P,Q=fk(rot,r[t,76:79]/32767.); B,g=swordpose(r[t],P,Q); P0.append(P);Q0.append(Q);S.append((-B.as_matrix()[:,2],g))
    d=np.array([s[0] for s in S]); g=np.array([s[1] for s in S]); C=[q['Chest'] for q in Q0]
    o={'剣向き':(d,'deg'),'握り(胸)':(np.array([c.inv().apply(x-p['Chest']) for c,x,p in zip(C,g,P0)]),'cm')}
    for s in 'RL':
        o['肘'+s]=(np.array([c.inv().apply(p['Forearm_'+s]-p['Chest']) for c,p in zip(C,P0)]),'cm'); o['手'+s]=(np.array([c.inv().apply(p['Hand_'+s]-p['Chest']) for c,p in zip(C,P0)]),'cm')
        o['足'+s]=(np.array([p['Foot_'+s] for p in P0]),'cm')
    o['胸']=(np.array([c.apply([0,0,-1.]) for c in C]),'deg'); o['腰']=(np.array([p['Waist'] for p in P0]),'cm'); o['頭']=(np.array([q['Head'].apply([0,0,-1.]) for q in Q0]),'deg')
    return o
def rep(D,names):
    for n in names:
        r=D[n][0]; info=flow.CL[n][1]; L=info['length']; o=tracks(r[:L+20]); print(n,info['hits'],'c',info['cancel'])
        for k,(x,u) in o.items():
            v=np.diff(x,axis=0)*(57.3 if u=='deg' else 100); a=np.linalg.norm(np.diff(v,axis=0),axis=1); sp=np.linalg.norm(v,axis=1); j=np.linalg.norm(np.diff(v,2,axis=0),axis=1)
            pk_=find_peaks(sp,prominence=max(.8,sp.max()*.08))[0]; big=np.argsort(-j)[:4]
            print(f'   {k}: 最高{sp.max():5.1f} 山{[(int(t),round(float(sp[t]),1)) for t in pk_]} 急{[(int(t),round(float(j[t]),1)) for t in sorted(big)]}')
if __name__=='__main__': rep(pk.load(open(sys.argv[1],'rb')),sys.argv[2:])
