"""今のゲームの各技で、腰と胸がどちらへ何度回るか。+は左回り"""
import sys; sys.path.insert(0,"/home/user/flowwork/view"); import view,numpy as np
from scipy.spatial.transform import Rotation as R
from rig import J
F,C=view.table(sys.argv[1] if len(sys.argv)>1 else '../out/poses_before.gd')
def yaw(q): f=q.apply([0,0,-1.]); return np.degrees(np.arctan2(-f[:,0],-f[:,2]))
for n in C:
    if not (n.startswith('FLOW') or n.startswith('GHEAVY')): continue
    c=C[n]; r=F[c['start']:c['start']+c['total']+1].astype(float); q=lambda b:R.from_quat(r[:,J.index(b)*4:J.index(b)*4+4]+1e-9)
    W=q('Waist'); T=W*q('Torso')*q('Chest'); w=np.degrees(np.unwrap(np.radians(yaw(W)))); t=np.degrees(np.unwrap(np.radians(yaw(T)))); m=sorted(set([0]+[max(0,h-9) for h in c['hits']]+c['hits']+[c['cancel'],min(c['length'],len(r)-1)]))
    print('%-10s h%s c%d L%d'%(n,c['hits'],c['cancel'],c['length']),'| 腰',' '.join('%d:%.0f'%(k,w[k]) for k in m if k<len(w)),'| 胸',' '.join('%d:%.0f'%(k,t[k]) for k in m if k<len(t)))
