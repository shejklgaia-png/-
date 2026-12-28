"""剣(柄から刃先まで)と胴体(腰・腹・胸・首・頭・もも)の、実際の形どうしのすき間(cm)。重なっていれば負"""
from hit4 import *
import json
from scipy.spatial import cKDTree
BODY=('Waist','Torso','Chest','Neck','Head','Thigh_L','Thigh_R')
def dense(T,n=5):
    a=[]; 
    for i in range(n+1):
        for j in range(n+1-i): u,v=i/n,j/n; a.append(T[:,0]*(1-u-v)+T[:,1]*u+T[:,2]*v)
    return np.unique(np.concatenate(a).round(3),axis=0)
PB={b:dense(np.concatenate([t for q,t,c in view.MESH if q==b])) for b in BODY if any(q==b for q,t,c in view.MESH)}
SWM=dense(np.concatenate([t for q,t,c in view.MESH if q=='SWORD']),3)
def gaps(row):
    row=np.asarray(row,float); P,Q,B,g=view.world(row); sq=B*M.SEAT.inv(); X=sq.apply(SWM-M.GR)+g+B.apply([0,0,row[80]/1000]); T=cKDTree(X); bd=body(row); o={}
    for b,v in PB.items(): o[b]=round(float(T.query(Q[b].apply(v)+P[b])[0].min()*100),1)
    for b,v in bd.items(): o[b]=-v
    return o
if __name__=='__main__':
    for k in ('wind','hit','mid','A'): print(k,gaps(json.load(open(f'../out/kf/{k}.json'))[0]['row']) if 'json' in globals() else '')
