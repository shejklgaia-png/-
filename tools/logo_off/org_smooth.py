"""オレンジの前腕の外側の面をなめらかにする(面の波と、光の境目の波)。 python org_smooth.py 元.glb 出力.glb"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from rm2 import *
def put(j,B,i,X):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; assert a['componentType']==5126; o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',12); d=X.astype('<f4')
    for k in range(len(d)): B[o+k*st:o+k*st+12]=d[k].tobytes()
    if 'min' in a: a['min']=d.min(0).tolist(); a['max']=d.max(0).tolist()
def normals(P,T):
    f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); return f
src,out=sys.argv[1:3]; LIM=float(sys.argv[3]) if len(sys.argv)>3 else 32; j,B=load(src)
for i,n,k,p,A,I,W in prims(j,B):
    if n not in('arms__Forearm_L__Armor','arms__Forearm_R__Armor'): continue
    P0=A['POSITION'].astype(float); _,first,v=np.unique(np.round(P0,4),axis=0,return_index=True,return_inverse=True); v=v.ravel(); X=P0[first].copy(); T=v[I]
    f=normals(X,T); ar=np.linalg.norm(f,axis=1)+1e-12; u=f/ar[:,None]; E={}
    for t,tr in enumerate(T):
        for a,b in((0,1),(1,2),(2,0)): E.setdefault((min(tr[a],tr[b]),max(tr[a],tr[b])),[]).append(t)
    # 折れの浅い辺でつながる三角形を1つの面とする
    g=list(range(len(T)))
    def r(x):
        while g[x]!=x: g[x]=g[g[x]]; x=g[x]
        return x
    soft={}
    for e,ts in E.items():
        s=len(ts)==2 and u[ts[0]]@u[ts[1]]>np.cos(np.radians(LIM)); soft[e]=s
        if s: g[r(ts[0])]=r(ts[1])
    G=np.array([r(x) for x in range(len(T))]); area={x:ar[G==x].sum() for x in np.unique(G)}; top=sorted(area,key=area.get,reverse=True)[:6]; R=G==top[0]
    print(n,'面の三角形',[(int((G==x).sum()),round(area[x]/2,4)) for x in top])
    # 縁(浅くない辺)にある点は動かさない
    fixed=np.zeros(len(X),bool)
    for e,s in soft.items():
        if not s: fixed[list(e)]=True
    inR=np.zeros(len(X),bool); inR[T[R].ravel()]=True; free=inR&~fixed; nb={}
    for (a,b),s in soft.items():
        if s and any(R[t] for t in E[(a,b)]): nb.setdefault(a,set()).add(b); nb.setdefault(b,set()).add(a)
    F=[q for q in np.where(free)[0] if q in nb]; Y=X.copy()
    for it in range(60):     # 向きを求めるためのならした形。実際の形は動かさない
        for lam in(.5,-.53) if it<40 else (.35,-.36):
            Z=Y.copy()
            for q in F: Z[q]=Y[q]+lam*(Y[list(nb[q])].mean(0)-Y[q])
            Y=Z
    d=np.linalg.norm(Y-X,axis=1)*1000; print('  動いた点',len(F),'最大',d.max().round(2),'mm 平均',d[F].mean().round(2))
    # 面の向き: 面積で重み付けし、面の中で何度かならす
    f=normals(Y,T); V=np.zeros_like(Y)
    for t in np.where(R)[0]: V[T[t]]+=f[t]
    q=np.where(inR)[0]; O=np.zeros_like(Y); fo=normals(X,T)
    for t in np.where(R)[0]: O[T[t]]+=fo[t]
    O[q]/=np.linalg.norm(O[q],axis=1)[:,None]+1e-12; V[q]/=np.linalg.norm(V[q],axis=1)[:,None]+1e-12
    for it in range(int(sys.argv[4]) if len(sys.argv)>4 else 40):
        Z=V.copy()
        for a in q:
            if a in nb: Z[a]=V[a]+.6*(V[list(nb[a])].mean(0)-V[a])*(1 if free[a] else .5)
        Z[q]/=np.linalg.norm(Z[q],axis=1)[:,None]+1e-12; V=Z
        for a in q:
            if not free[a]: V[a]=.7*V[a]+.3*O[a]
    PN=X[v]; NN=A['NORMAL'].astype(float).copy(); only=np.zeros(len(PN),int); other=np.zeros(len(PN),int); np.add.at(only,I[R].ravel(),1); np.add.at(other,I[~R].ravel(),1); m=(only>0)&(other==0); print('  面だけの点',m.sum(),'ほかの面と共用',((only>0)&(other>0)).sum()); 
    big=np.zeros(len(X)); np.maximum.at(big,T[R].ravel(),np.repeat(ar[R],3)); thin=[a for a in q if big[a]<4e-5]; ok=np.array([a for a in q if big[a]>=4e-5]); print('  細い所の点',len(thin))
    for a in thin: V[a]=V[ok[np.argmin(((X[ok]-X[a])**2).sum(1))]]
    NN[m]=V[v[m]]
    put(j,B,p['attributes']['NORMAL'],NN)
save(j,B,out)
