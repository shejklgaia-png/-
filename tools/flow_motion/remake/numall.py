"""実ゲームの記録から、技ごとの 当たりの右ひじ・前腕と剣の開き・最高速・剣の最低・刀と床・関節の1コマの最大・つなぎ目の剣の跳び。 numall.py 記録…  表は game/ の hits を使う"""
import json,sys,re,numpy as np
from scipy.spatial.transform import Rotation as R
J={m[1]:json.loads(m[2]) for m in re.finditer(r'^    "(\w+)": (\{"start".*\}),?$',open('../game/assets/arms/poses.gd').read(),re.M)}
A=lambda a,b:np.degrees(np.arccos(np.clip((a*b).sum(-1)/np.linalg.norm(a,axis=-1)/np.linalg.norm(b,axis=-1),-1,1)))
BO=['Waist','Torso','Chest','UpperArm_R','Forearm_R','Hand_R','UpperArm_L','Forearm_L','Hand_L','Thigh_L','Thigh_R','LowerLeg_L','LowerLeg_R']; seen={}
for f in sys.argv[1:]:
    L=[q for q in json.load(open(f)) if 'seg' in q and 'Hand_R' in q]; C=[]
    for i,q in enumerate(L):
        if not C or C[-1][0]!=q['clip']: C.append((q['clip'],[]))
        C[-1][1].append(i)
    X={b:np.array([q[b] for q in L]) for b in BO}; S=np.array([q['seg'] for q in L]); d=S[:,3:6]-S[:,:3]; w=np.r_[0,A(d[1:],d[:-1])]
    e=A(X['Forearm_R'][:,:3]-X['UpperArm_R'][:,:3],X['Hand_R'][:,:3]-X['Forearm_R'][:,:3]); y=np.minimum(S[:,1],S[:,4])
    jm={b:np.r_[0,np.degrees((R.from_quat(X[b][1:,3:])*R.from_quat(X[b][:-1,3:]).inv()).magnitude())] for b in BO}
    for k,(n,I) in enumerate(C):
        if n not in J or len(I)<8: continue
        a,b=I[0],I[-1]; tip=A(X['Hand_R'][a:b+1,:3]-X['Forearm_R'][a:b+1,:3],d[a:b+1]); H=[i for i in range(a+4,b-2) if w[i-1]>12 and max(w[i:i+3])<5]
        s='%-10s 当たり %s 最高 %.0f 剣の最低 %.2f つなぎ目の剣 %.0f 世界での1コマ最大 %s'%(n,[(i-a,round(e[i],1)) for i in H],w[a:b+1].max(),y[a:b+1].min(),w[a],max((round(jm[b_][a:b+1].max()),b_,int(jm[b_][a:b+1].argmax())) for b_ in BO))
        if seen.get(n)!=s: seen[n]=s; print(s)
