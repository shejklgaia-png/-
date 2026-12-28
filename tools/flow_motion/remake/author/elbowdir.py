"""戻りの間の左ひじの寄せ先(ELBOW_FRONT)を、記録した手の道すじで全数調べる"""
import json,numpy as np,itertools,glob,re
from scipy.spatial.transform import Rotation as R
src=open('../game/scripts/sera_wr05.gd').read(); g=lambda k:[float(x) for x in re.search(k+r'[^=]*=\s*\[([^\]]+)\]',src)[1].split(',')]
SEC,HOLD=g('const RECOVERY_SECONDS'),g('const RECOVERY_HOLD'); print(SEC,HOLD); P=[]
for f in sorted(glob.glob('../out/pg/ta_NORMAL_*_1*.json')):
    L=[q for q in json.load(open(f)) if 'Hand_L' in q and 'Return' in q['clip']]
    if not L or 'LSA' in f: continue
    st=int(L[0]['clip'][-1])-1; C=[R.from_quat(q['Chest'][3:]).inv() for q in L]; S=lambda b:np.array([c.apply(np.array(q[b][:3])-q['UpperArm_L'][:3]) for c,q in zip(C,L)])
    H,E=S('Hand_L'),S('Forearm_L'); D=np.linalg.norm(H,axis=1); N=H/D[:,None]; k0=max(0,round(HOLD[st]*60)); s=np.arange(len(L))/60-HOLD[st]; ph=np.clip(s/(SEC[st]-HOLD[st]),0,1); r=.105; sp=1/(1-r); u=np.where(ph<r,ph**2*sp/(2*r),np.where(ph>1-r,1-(1-ph)**2*sp/(2*r),(ph-.5*r)*sp))
    a,b=np.linalg.norm(E[0]),np.linalg.norm((H-E)[0]); al=(a*a-b*b+D**2)/(2*D); h=np.sqrt(np.maximum(a*a-al**2,0)); e0=E[k0]-N[k0]*(E[k0]@N[k0]); P.append((f.split('NORMAL_')[1][:-5],N,al,h,e0/np.linalg.norm(e0),u,k0,(lambda x:x/np.linalg.norm(x))(E[-1]-N[-1]*(E[-1]@N[-1]))))
def run(v,w,q=.5):
    v=np.array(v)/np.linalg.norm(v); o=[]
    for n,N,al,h,e0,u,k,e1 in P:
        t=np.clip(u/w,0,1); t=t*t*(3-2*t); W=e0*(1-t[:,None])+v*t[:,None]; t2=np.clip((u-q)/(1-q),0,1); t2=(t2*t2*(3-2*t2))[:,None]; W=W*(1-t2)+e1*t2; W=W-N*(W*N).sum(1)[:,None]; W/=np.linalg.norm(W,axis=1)[:,None]; E=N*al[:,None]+W*h[:,None]; X=E/np.linalg.norm(E,axis=1)[:,None]; Q=np.degrees(np.arccos(np.clip((X[k+1:]*X[k:-1]).sum(1),-1,1))); Z=np.degrees(np.arccos(np.clip((W[k+1:]*W[k:-1]).sum(1),-1,1))); o.append((max(Q.max(),Z.max()*.7),int(Z.argmax())+k,n))
    return max(o),o
c=[]
for th in range(180,361,15):
    for ph in range(-45,46,15):
        for w in (.2,.3,.45,.6):
            for q in (.4,.55,.7):
                v=(np.cos(np.radians(ph))*np.sin(np.radians(th)),np.sin(np.radians(ph)),np.cos(np.radians(ph))*np.cos(np.radians(th))); c.append((run(v,w,q)[0],np.round(v,2).tolist(),w,q))
c.sort(key=lambda x:x[0][0])
for x in c[:12]: print(x)
print('構えのひじ',[(p[0],p[-1].round(2).tolist()) for p in P])
