"""実際のゲームで再生した姿勢(関節の位置)から、剣の一番低い所と足の高さを全コマ出す: ingame.py 名前"""
import json,sys,pickle as pk; from kf import *
L=json.load(open(f'../out/pg/{sys.argv[1]}.json')); r=np.asarray(pk.load(open(f'../out/{sys.argv[1]}.pkl','rb'))['FLOW_1'][0],float); W_=[]
for t in range(len(r)): P,Q,B,g=view.world(r[t]); X=(B*M.SEAT.inv()).apply(M.SWORD)+g+B.apply([0,0,r[t,80]/1000]); W_.append((P,Q,X))
KEY=[np.concatenate([(p['Hand_'+s]-p['Chest'])@q['Chest'].as_matrix() for s in 'RL']+[(p['Head']-p['Waist'])@q['Waist'].as_matrix()]) for p,q,x in W_]; o=[]; last=0
for q in L:
    if 'FLOW_1' not in q['clip']: continue
    P={b:np.array(v[:3]) for b,v in q.items() if isinstance(v,list) and len(v)==7}; Q={b:R.from_quat(v[3:]) for b,v in q.items() if isinstance(v,list) and len(v)==7}
    k=np.concatenate([(P['Hand_'+s]-P['Chest'])@Q['Chest'].as_matrix() for s in 'RL']+[(P['Head']-P['Waist'])@Q['Waist'].as_matrix()]); dd=[np.linalg.norm(k-KEY[t]) for t in range(last,min(len(r),last+6))]; t=last+int(np.argmin(dd)); last=t
    X=(W_[t][2]-W_[t][0]['Chest'])@(Q['Chest'].as_matrix()@W_[t][1]['Chest'].as_matrix().T).T+P['Chest']; foot=min(P['Foot_L'][1],P['Foot_R'][1]); o.append((q['tick'],t,round(min(dd)*100,1),round(float(X[:,1].min()),2),round(foot,2),round(float(P['Chest'][1]-W_[t][0]['Chest'][1]),2)))
print('再生コマ,表のコマ,姿勢の差cm,剣の下端m,低い足の関節の高さm,体の上下のずれm'); print(' '.join(f'{a}:{b}({c}) {d}/{e}/{f}' for a,b,c,d,e,f in o if (b%6==0 or 40<=b<=52))); print('剣の下端の最小',min((x[3],x[1]) for x in o),'足の最小',min((x[4],x[1]) for x in o))
