"""pierce.gd の書き出しから、標準機と両手剣の形をまとめる。使い方: shape.py 書き出し.json"""
import sys,json; from hull import *
d,body,sword=load(sys.argv[1]); o=[]
big={}
for b,n,h,q in body:
    if b=='Head' or (b=='Chest' and 'torso' in n): big.setdefault(b,[]).append(q)
body=[x for x in body if not(x[0]=='Head' or (x[0]=='Chest' and 'torso' in x[1]))]+[(b,b,None,np.concatenate(v)) for b,v in big.items()]
for b,n,h,q in body:
    if b.split('_')[0] in ('UpperArm','Forearm','Hand','Foot'): continue
    e=ConvexHull(q); 
    if e.volume<3e-5: continue
    eq=np.unique(np.round(e.equations,3),axis=0); lo,hi=q.min(0),q.max(0); o.append((b,np.round(eq,4).tolist(),((lo+hi)/2).round(4).tolist(),float(np.linalg.norm(hi-lo)/2)))
_,ix=np.unique(np.round(sword/.035),axis=0,return_index=True); json.dump({'body':o,'sword':sword[ix].round(3).tolist()},open('shape.json','w')); print(len(o),'部品',len(ix),'点',{b:sum(x[0]==b for x in o) for b in {x[0] for x in o}})
