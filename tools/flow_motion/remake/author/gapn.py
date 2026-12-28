"""ノーマルの戻りで、手のひらと柄の軸の距離(cm)"""
import json,sys,numpy as np
from scipy.spatial.transform import Rotation as R
for f in sys.argv[1:]:
    L=[q for q in json.load(open(f)) if len(q.get('seg',[]))==6 and 'Return' in q['clip']]; o=[]
    for i,q in enumerate(L):
        s=np.array(q['seg']); a,d=s[:3],s[3:]-s[:3]; d/=np.linalg.norm(d); r=[]
        for h,x in (('R',.11),('L',-.11)):
            v=np.array(q['Hand_'+h][:3])+R.from_quat(q['Hand_'+h][3:]).apply([x,-.061,0])-a; z=v@d; r.append((round(float(np.linalg.norm(v-z*d))*100),round(float(z)*100)))
        if i%4==0: o.append('%d右%d,%d 左%d,%d'%(i,*r[0],*r[1]))
    print(f.split('/')[-1],L[0]['clip'],' | '.join(o))
