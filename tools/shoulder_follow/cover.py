"""close.tscn の log= の記録から、元の形のセラホワイトの肩当ての口が上腕を向いているかを見る: cover.py 記録.json …
横向きのずれ=上から見た口と上腕の角度(度、腕が下がっている分は小さく数える)。1コマの回り=(技, コマ, 肩当て, 上腕)"""
import json
import numpy as np
from scipy.spatial.transform import Rotation as R
def load(p):
    d=json.load(open(p)); return d['poses'] if isinstance(d,dict) and 'poses' in d else d
import sys
def an(a,b): return np.degrees((a.inv()*b).magnitude())
def run(p,verbose=0):
    rows=load(p); out={}
    for s in 'RL':
        sd=1 if s=='R' else -1; pa=pc=None; seq=[]
        for r in rows:
            c=R.from_quat(r['Chest'][3:]).inv(); arm=(c*R.from_quat(r['UpperArm_'+s][3:])).apply([sd,0,0]); cv=c*R.from_quat(r['Cover_'+s][3:]); m=cv.apply([sd,0,0])
            haz=lambda v:np.degrees(np.arctan2(-v[2],v[0]*sd)); d=(haz(arm)-haz(m)+180)%360-180
            seq.append((r['clip'],abs(d)*np.hypot(arm[0],arm[2]),np.degrees(np.arccos(np.clip(arm@m,-1,1))),0 if pc is None else an(pc,cv),0 if pa is None else np.degrees(np.arccos(np.clip(arm@pa,-1,1))),np.degrees(np.arcsin(m[1])))); pa,pc=arm,cv
        out[s]=seq
    return out
if __name__=='__main__':
    for p in sys.argv[1:]:
        o=run(p); print(p)
        for s in 'RL':
            q=o[s]; a=np.array([x[1:] for x in q]); w=np.argsort(a[:,2])[::-1][:6]
            print(' ',s,'横向きのずれ 中央%.0f 上位1割%.0f'%(np.median(a[:,0]),np.percentile(a[:,0],90)),'口との角 中央%.0f 最大%.0f'%(np.median(a[:,1]),a[:,1].max()),'1コマの回り',[(q[i][0][-9:],int(i),int(a[i,2]),int(a[i,3])) for i in w])
