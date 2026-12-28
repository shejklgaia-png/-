"""撮影の記録から、右腕の長さ・ひじ・肩と手の間・剣の一番低い所: rarm.py 記録.json"""
import json,sys,numpy as np
for f in sys.argv[1:]:
    L=[q for q in json.load(open(f)) if q['clip']=='FLOW_1' and 'seg' in q]; o=[]
    for q in L:
        S,F,H=[np.array(q[b][:3]) for b in ('UpperArm_R','Forearm_R','Hand_R')]; u,v=F-S,H-F; o.append((q['tick'],np.degrees(np.arccos(np.clip(u@v/np.linalg.norm(u)/np.linalg.norm(v),-1,1))),np.linalg.norm(H-S),min(q['seg'][1],q['seg'][4])))
    print(f.split('/')[-1],'上腕+前腕 %.3f+%.3f'%(np.linalg.norm(u),np.linalg.norm(v)),'ひじ',[(t,round(e)) for t,e,d,y in o if t in (40,48,50,52,53,54,58,62,63,64)],'肩-手 %.3f'%[d for t,e,d,y in o if t==56][0],'最低',min((round(y,2),t) for t,e,d,y in o))
