"""ノーマル3段の実ゲームの記録: 段ごとの右ひじ・速さ・剣の最低・手の飛び"""
import json,sys,numpy as np
from scipy.spatial.transform import Rotation as R
A=lambda a,b:np.degrees(np.arccos(np.clip((a*b).sum(-1)/np.linalg.norm(a,axis=-1)/np.linalg.norm(b,axis=-1),-1,1)))
BO=['Waist','Chest','UpperArm_R','Forearm_R','Hand_R','UpperArm_L','Forearm_L','Hand_L','Thigh_L','Thigh_R','LowerLeg_L','LowerLeg_R']
for f in sys.argv[1:]:
    L=[q for q in json.load(open(f)) if len(q.get('seg',[]))==6 and 'Hand_R' in q]; S=np.array([q['seg'] for q in L]); d=S[:,3:6]-S[:,:3]; w=np.r_[0,A(d[1:],d[:-1])]; y=np.minimum(S[:,1],S[:,4]); X={b:np.array([q[b] for q in L]) for b in BO}
    e=A(X['Forearm_R'][:,:3]-X['UpperArm_R'][:,:3],X['Hand_R'][:,:3]-X['Forearm_R'][:,:3]); jm={b:np.r_[0,np.degrees((R.from_quat(X[b][1:,3:])*R.from_quat(X[b][:-1,3:]).inv()).magnitude())] for b in BO}; C=[]
    for i,q in enumerate(L):
        if not C or C[-1][0]!=q['clip']: C.append([q['clip'],i,i])
        C[-1][2]=i
    print(f)
    for n,a,b in C:
        H=[(i-a,round(float(e[i]),1)) for i in range(a+3,b-1) if w[i-1]>12 and max(w[i:i+3])<5]; HK={'Heavy_01':19,'Heavy_02':33,'Heavy_03':67}.get(n); G_=' 右ひじ(当たりの前後) '+','.join('%.0f'%e[a+k] for k in range(HK-1,HK+3)) if HK and b-a>HK+3 else ''; T=sorted(((int(jm[k][i]),i-a,k) for k in BO for i in range(a,b+1)),reverse=True)[:3]; i=a+int(y[a:b+1].argmin()); print(' %-15s %d〜%d%s 剣の最高速 %.0f@%d 最低 %.2f@%d 速い関節 %s'%(n,a,b,G_,w[a:b+1].max(),w[a:b+1].argmax(),y[i],i-a,T))
