from lean import *; import lean, copy, time, sys
from concurrent.futures import ProcessPoolExecutor
SRC=sys.argv[1]
base=Normal(SRC)
def jm(F):
    a=F[:-1,:76].reshape(-1,19,4); b=F[1:,:76].reshape(-1,19,4); return np.degrees(2*np.arccos(np.clip(np.abs((a*b).sum(2))/np.linalg.norm(a,axis=2)/np.linalg.norm(b,axis=2),0,1)))
J0=jm(base.F); IA=[J.index(x) for x in ('UpperArm_L','Forearm_L','Hand_L','UpperArm_R','Forearm_R','Hand_R','Torso','Chest')]
def cost(K):
    N=copy.copy(base); N.F=base.F.copy(); N.G=base.G.copy(); inf=apply(N,sorted(K),LEFT,FREE); m=jm(N.F)
    ex=np.maximum(0,m[:,IA]-np.maximum(J0[:,IA],30)); c=(ex**2).sum()*.02+(np.maximum(0,m[:,IA]-58)**2).sum()*.3
    c+=sum(max(0,q[2]-1)**2 for q in inf)*2
    for i,t in ((19,1),(20,6.5),(21,14),(22,22),(23,27),(133,3),(134,10),(135,18),(136,25)):
        P=N.pose(i)[2]; c+=max(0,t-(P['UpperArm_R']-P['Chest'])@np.array([0,0,-100.]))**2*1.5
    for i,t in ((60,8),(61,20),(62,34),(64,55)):
        c+=max(0,t-yaw(N.pose(i)[3]['Chest']))**2*.05
    return c
def run(seed):
    g=np.random.default_rng(seed); K=[list(k) for k in lean.K]; best=cost(K); t0=time.time(); sg=1.
    mv=[i for i,k in enumerate(K) if 13<=k[0]<=30 or 54<=k[0]<=69 or 127<=k[0]<=143]
    while time.time()-t0<55:
        C=[k[:] for k in K]
        for i in g.choice(mv,size=g.integers(1,4),replace=False): C[i][0]+=g.normal()*.5*sg; C[i][1]+=g.normal()*4*sg; C[i][2]=np.clip(C[i][2]+g.normal()*.012*sg,-.05,.08); C[i][3]=np.clip(C[i][3]+g.normal()*.015*sg,-.05,.085)
        ts=[k[0] for k in C]
        if any(b-a<1.2 for a,b in zip(ts,ts[1:])): continue
        c=cost(C)
        if c<best: best,K=c,C
        else: sg=max(.3,sg*.998)
    return best,K
if __name__=='__main__':
    print('始め',cost([list(k) for k in lean.K]))
    with ProcessPoolExecutor(4) as ex: r=sorted(ex.map(run,range(4)),key=lambda x:x[0])
    print([round(x[0],1) for x in r]); K=[(round(k[0],1),round(k[1],1),round(k[2],3),round(k[3],3)) for k in r[0][1]]; print(K); open('K.json','w').write(json.dumps(K))
