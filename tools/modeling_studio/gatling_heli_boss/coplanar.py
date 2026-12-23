"""同じ向き・同じ位置に重なる面(ちらつきの原因)を部品間で探す"""
import numpy as np, sys, generate as g
from measure import V
P=[]
for b,n,m in V:
    if b.endswith('_R') or n.endswith('_R'): continue
    v=np.array(m.v);f=np.array(m.f);q=v[f];N=np.cross(q[:,2]-q[:,0],q[:,3]-q[:,1]);l=np.linalg.norm(N,axis=1,keepdims=True);N=N/np.maximum(l,1e-12)
    P.append((n,q,N,q.mean(1),l[:,0]/2,v.min(0),v.max(0)))
W=np.array([[1,1,1,1],[5,1,1,1],[1,5,1,1],[1,1,5,1],[1,1,1,5]],float);W/=W.sum(1,keepdims=True);out=[]
for i,A in enumerate(P):
    for j,B in enumerate(P):
        if i==j or (A[5]>B[6]+.002).any() or (B[5]>A[6]+.002).any(): continue
        pt=np.einsum('sk,fkd->fsd',W,A[1])                       # 面,点,xyz
        same=(A[2]@B[2].T)>.9995; ia,ib=np.nonzero(same)
        if not len(ia): continue
        d=np.einsum('psd,pd->ps',pt[ia]-B[3][ib][:,None],B[2][ib]);ok=np.abs(d)<.0012
        Q=B[1][ib];ins=np.ones_like(ok)
        for k in range(4):
            e=Q[:,(k+1)%4]-Q[:,k];c=np.cross(e[:,None],pt[ia]-Q[:,k][:,None]);ins&=np.einsum('psd,pd->ps',c,B[2][ib])>1e-7
        h=(ok&ins).sum(1);a=(h/5*A[4][ia]).sum()
        if a>2e-5: out.append((round(a*1e4,2),A[0],B[0],A[3][ia][h>0].mean(0).round(2).tolist()))
seen=set()
for a,x,y,c in sorted(out,reverse=True):
    if (y,x) not in seen: seen.add((x,y));print(a,x,y,c)
