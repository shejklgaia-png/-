"""大きい斬りの鍵を探して KF.json に書く: opt_flow.py 元のarms/poses.gd 型…（A1 A3 C0 C1 C2 D U U2。4並列で約1分）"""
from lean_flow import *; import copy,time,sys
from concurrent.futures import ProcessPoolExecutor
F0,C=arms_table(sys.argv.pop(1)); IA=[J.index(x) for x in ('UpperArm_L','Forearm_L','Hand_L','UpperArm_R','Forearm_R','Hand_R','Torso','Chest')]
REP={'A1':('FLOW_1',0),'A3':('FLOW_A',0),'C0':('GHEAVY_A2',0),'C1':('FLOW_SR_K',0),'C2':('FLOW_SR_K',1),'D':('GHEAVY_A3',0),'U':('FLOW_U_K',0),'U2':('FLOW_SL_K',1)}
SHO={'A1':9,'A3':9,'D':4}; CH={'C0':16,'C1':16,'C2':18}
MORE={'A1':[('GHEAVY_A1',0),('FLOW_SL_K',0)],'U':[('FLOW_U_U',0)],'U2':[('FLOW_SL_SL',1)],'C1':[('FLOW_SR_SR',0)]}
def ctx1(c,i):
    I=dict(C[c]); s=I['start']; F=F0[s:s+I['total']+1].copy(); I['start']=0; return c,i,I,F,jm(F,I)
def ctx(t): return [ctx1(*x) for x in [REP[t]]+MORE.get(t,[])]
def cost(k,t,X): return sum(cost1(k,t,x) for x in X)+sum(((a[0]-b[0])/1.)**2+((a[1]-b[1])/7)**2+((a[2]-b[2])/.02)**2+((a[3]-b[3])/.025)**2 for a,b in zip(k,SEED[t]))*.4
def cost1(k,t,X):
    c,i,I,F,j0=X; h=I['hits'][i]; I2=dict(I); I2['hits']=[h]; K=[(0,0,0,0)]+([(h+k[0][0]-3,0,0,0)] if h+k[0][0]-3>1 else [])+[(h+q[0],*q[1:]) for q in k]; e=(I['hits'][i+1]-12 if i+1<len(I['hits']) else I['cancel']-5); K=[q for q in K if q[0]<e-1]+[(e,0,0,0),(I['total'],0,0,0)]
    G=F.copy(); inf=edit(G,I2,K); m=jm(G,I)
    ex=np.maximum(0,m[:,IA]-np.maximum(j0[:,IA],30)); v=(ex**2).sum()*.02+(np.maximum(0,m[:,IA]-np.maximum(60,j0[:,IA]))**2).sum()*.3
    v+=sum(max(0,q[2]-.8)**2+max(0,q[3]-.1)**2*4 for q in inf)*2
    q=flow_pose(G[h],None); f=G[h]; P,Q=fk(q[0],f[76:79]/32767.,{'L':np.array([0,0,-f[88]/1000]),'R':np.array([0,0,-f[82]/1000])})
    v+=max(0,elbow(P,'R')-7)**2*2
    if t in SHO: v+=max(0,SHO[t]-fore(P))**2*3
    if t in CH: v+=max(0,CH[t]-yaw(Q['Chest']))**2*.3+max(0,.02-f[88]/1000)**2*4e4
    if t in ('U','U2'): v+=max(0,.03-f[82]/1000)**2*1e5
    return v
def run(a):
    t,seed=a; X=ctx(t); g=np.random.default_rng(seed); K=[list(k) for k in SEED[t]]; X=ctx(t); s0=best=cost(K,t,X); t0=time.time(); sg=1.
    while time.time()-t0<50:
        k=[q[:] for q in K]
        for i in g.choice(len(k),size=min(len(k),g.integers(1,4)),replace=False): k[i][0]+=g.normal()*.5*sg; k[i][1]+=g.normal()*4*sg*(t[0]!='U'); k[i][2]=float(np.clip(k[i][2]+g.normal()*.012*sg,-.05,.08)); k[i][3]=float(np.clip(k[i][3]+g.normal()*.015*sg,-.05,.085))
        ts=[q[0] for q in k]
        if any(b-a<1.2 for a,b in zip(ts,ts[1:])) or ts[0]<-12.5: continue
        v=cost(k,t,X)
        if v<best: best,K=v,k
        else: sg=max(.3,sg*.998)
    return t,round(s0,1),round(best,1),[[round(q[0],1),round(q[1],1),round(q[2],3),round(q[3],3)] for q in K]
if __name__=='__main__':
    KF=json.load(open('KF.json')) if os.path.exists('KF.json') else {}
    with ProcessPoolExecutor(4) as ex:
        for t,a,b,K in ex.map(run,[(t,1) for t in sys.argv[1:]]): print(t,a,'→',b); KF[t]=K
    open('KF.json','w').write(json.dumps(KF))
