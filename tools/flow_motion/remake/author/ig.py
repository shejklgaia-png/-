"""実際のゲームの記録から、技ごとに 右ひじ・左ひじ・剣の一番低い所・足・剣先の速さ を出す: ig.py 名前 [技 …]"""
import json,sys,numpy as np
A=lambda a,b:np.degrees(np.arccos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1)))
L=[q for q in json.load(open(f'../out/pg/{sys.argv[1]}.json')) if 'seg' in q and 'Hand_R' in q]; W=sys.argv[2:]; k0={}
C=[]; 
for q in L:
    if not C or C[-1][0]!=q['clip']: C.append((q['clip'],[]))
    C[-1][1].append(q)
for n,Q in C:
    if W and n not in W or len(Q)<20: continue
    e={s:[A(np.array(q['Forearm_'+s][:3])-np.array(q['UpperArm_'+s][:3]),np.array(q['Hand_'+s][:3])-np.array(q['Forearm_'+s][:3])) for q in Q] for s in 'RL'}
    y=[min(q['seg'][1],q['seg'][4]) for q in Q]; T=[np.array(q['seg'][3:6]) if len(q['seg'])>=6 else np.zeros(3) for q in Q]; B=[np.array(q['seg'][:3]) for q in Q]; ch=[np.array(q['Chest'][:3]) for q in Q]; d=[(t-b)/max(np.linalg.norm(t-b),1e-6) for t,b in zip(T,B)]; sp=[0]+[A(a,b) for a,b in zip(d,d[1:])]
    m=int(np.argmin(y)); ft=[min(q['Foot_L'][1],q['Foot_R'][1]) for q in Q]
    print(n,'コマ',len(Q),'| 剣の最低 %.2fm@%d'%(y[m],m),'| 足の最低 %.2fm@%d'%(min(ft),int(np.argmin(ft))),'| 胸の高さ',[round(float(ch[t][1]),2) for t in range(0,len(Q),8)])
    top=int(np.argmax(sp)); print('  剣の速さ(度/コマ)',' '.join('%d:%.0f'%(t,sp[t]) for t in range(max(0,top-12),min(len(Q),top+16)))); print('  右ひじ',' '.join('%d:%.0f'%(t,e['R'][t]) for t in range(max(0,top-3),min(len(Q),top+8))),'| 剣の高さ',' '.join('%d:%.2f'%(t,y[t]) for t in range(max(0,top-12),min(len(Q),top+14),2)))
