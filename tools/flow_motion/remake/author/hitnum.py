"""実ゲームの記録から、当たりの右ひじ（当たりの止めの間）・剣の一番低い所・刀と胴体の最短: hitnum.py 名前 技:当たりのコマ,… """
import json,sys,numpy as np
A=lambda a,b:np.degrees(np.arccos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1)))
for f in sys.argv[1:]:
    L=[q for q in json.load(open(f'../out/pg/{f}.json')) if 'seg' in q and 'Hand_R' in q]; C=[]
    for q in L:
        if not C or C[-1][0]!=q['clip']: C.append((q['clip'],[]))
        C[-1][1].append(q)
    for n,Q in C:
        if len(Q)<20 or n in ('FLOW_V_K','FLOW_H') or n=='FLOW_1': continue
        e=[A(np.array(q['Forearm_R'][:3])-np.array(q['UpperArm_R'][:3]),np.array(q['Hand_R'][:3])-np.array(q['Forearm_R'][:3])) for q in Q]
        d=[np.array(q['seg'][3:6])-np.array(q['seg'][:3]) for q in Q]; s=[0]+[A(a,b) for a,b in zip(d,d[1:])]; y=[min(q['seg'][1],q['seg'][4]) for q in Q]
        # 当たりの止め: 速く動いた直後に、2コマ以上ほとんど止まる所
        H=[i for i in range(6,len(Q)-3) if s[i-1]>15 and max(s[i:i+3])<4]; o=[]
        for i in H: o.append((i,round(e[i],1),round(max(s[max(0,i-6):i]))))
        print(f,n,'当たり(コマ,右ひじ,最高の速さ)',o,'剣の最低 %.2f'%min(y))
