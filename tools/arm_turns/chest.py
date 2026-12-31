"""大剣で、肘と腕が胸へ入る量を量る。build.py が、名前を書いた機体にだけ使う。numpy, scipy。README_ja.md を見る。"""
import json, os
import numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
A=np.array; LO=A([-.45,-.36,-.42]); STEP=.02; N=(46,37,37)
ELBOW=.085      # 肘の部品の半径(m)
TOP=A([-.4,-.26,-.5]); M=(41,41,49)      # 頭の表の始まりと数

def field(tri,LO=LO,N=N):
    """部品の面までの距離(m)。中は負"""
    T=A(tri,float).reshape(-1,3,3)/1000; n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); a=np.linalg.norm(n,axis=1); T,a=T[a>1e-9],a[a>1e-9]
    rng=np.random.default_rng(0); k=rng.choice(len(T),60000,p=a/a.sum()); u=rng.random((60000,2)); f=u.sum(1)>1; u[f]=1-u[f]; P=T[k,0]+u[:,:1]*(T[k,1]-T[k,0])+u[:,1:]*(T[k,2]-T[k,0])
    g=np.stack(np.meshgrid(*[LO[i]+STEP*np.arange(N[i]) for i in range(3)],indexing='ij'),-1).reshape(-1,3); d=cKDTree(P).query(g)[0]
    m=np.where(((g>T.min((0,1)))&(g<T.max((0,1)))).all(1))[0]; w=np.zeros(len(m))
    for i in range(0,len(m),400):      # 面が囲む角の合計で、中か外かを決める
        r=(T[None]-g[m[i:i+400],None,None]).astype('f4'); l=np.linalg.norm(r,axis=-1); x,y,z=r[...,0,:],r[...,1,:],r[...,2,:]
        w[i:i+400]=(2*np.arctan2(x[...,0]*(y[...,1]*z[...,2]-y[...,2]*z[...,1])+x[...,1]*(y[...,2]*z[...,0]-y[...,0]*z[...,2])+x[...,2]*(y[...,0]*z[...,1]-y[...,1]*z[...,0]),l[...,0]*l[...,1]*l[...,2]+(x*y).sum(-1)*l[...,2]+(y*z).sum(-1)*l[...,0]+(z*x).sum(-1)*l[...,1])).sum(1)/(4*np.pi)
    d[m[np.abs(w)>.5]]*=-1; return d.reshape(N)

def save(job):
    """測った物の胸と頭を、距離の表にして残す。1機15秒ほど"""
    source,arms,path=job; tmp=path[:-4]+'_.npy'
    if not os.path.exists(path): np.save(tmp,field(json.load(open(source))[arms]['chest'])); os.replace(tmp,path)
    head=path.replace('_chest','_head')
    if not os.path.exists(head):
        d=json.load(open(source))[arms]
        np.save(tmp,field(d['head'],TOP,M) if d.get('head') else np.full(M,.5)); os.replace(tmp,head)      # 胸に付いた頭(S13)は見ない

class Chest:
    def __init__(s,path,left,weight): s.d,s.flip,s.w=np.load(path),A([-1,1,1]) if left else 1,weight
    def far(s,q):
        """胸の面までの距離。q は、左手なら鏡にした胸からの場所"""
        return map_coordinates(s.d,((q*s.flip-LO)/STEP).reshape(-1,3).T,order=1,mode='nearest').reshape(q.shape[:-1])
    def deep(s,shoulder,E): return ELBOW-s.far(shoulder*s.flip+E)
    def over(s,shoulder,E,top):
        """肘が、直す前の深さ(top)より深く入る量"""
        return np.maximum(s.deep(shoulder,E)-top+.01,0)**2/.006**2*max(s.w,1)
    def cost(s,shoulder,E,W):
        """肘、上腕の先、前腕の根元と中ほどが、胸へ入る量。shoulder は胸から見た肩、E と W は肩から見た肘と手首"""
        at=shoulder*s.flip; f=(W-E)/np.linalg.norm(W-E,axis=-1,keepdims=True); e=at+E; o=0
        for q,r,w in((e,ELBOW,1.),(at+E*.7,.05,.6),(e+f*.07,.075,.5),(e+f*.16,.1,.35)): o=o+w*np.maximum(r-s.far(q),0)**2/.02**2
        return s.w*o

class Head:
    """腕が頭へ入る深さ。腕の外側の点を、頭の距離の表で読む。左手は鏡"""
    def __init__(s,path,skin,left):
        s.d=np.load(path).astype('f4'); s.flip=A([-1,1,1]) if left else 1; s.skin={k:A(v) for k,v in skin.items()}
        u=s.skin['UpperArm']; s.skin['UpperArm']=u[u[:,0]>.1]      # 肩の側は、回し方で変わらない
    def deep(s,tip,shoulder,E,W,H,frame):
        """一番深い点の深さ(m)。tip: 胸から見た頭"""
        (x,y,z,w),o=tip; R=A([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
        at=shoulder*s.flip; wide=E.shape[:-1]
        i=np.clip(np.rint(((np.stack([E,(E+W)/2,W],-2)+at)*s.flip-A(o))@R/STEP-TOP/STEP).astype(int),0,A(M)-1)      # 頭から離れた回し方は、細かく見ない
        near=(s.d[i[...,0],i[...,1],i[...,2]]<.2).any(-1); worst=np.full(wide,-1.,'f4')
        if not near.any(): return worst
        n,v=int(near.sum()),np.full(int(near.sum()),-1.,'f4'); top=A(M,'f4')[:,None]-1; turn=np.diag(1/STEP*np.ones(3))@R.T@np.diag(s.flip*np.ones(3))
        for B,b,skin in s.bones(at,E[near],W[near],H[near],frame):      # 点を、まとめて頭の表の升目へ移す
            q=((turn@B).reshape(-1,3).astype('f4')@skin).reshape(n,3,-1)+((b@turn.T)-(A(o)@R+TOP)/STEP+.5)[...,None].astype('f4')
            ok=((q>=0)&(q<=top)).all(1); q=np.clip(q,0,top).astype('i4'); v=np.maximum(v,np.where(ok,-s.d.ravel()[(q[:,0]*M[1]+q[:,1])*M[2]+q[:,2]],-1).max(-1))
        worst[near]=v; return worst
    def points(s,*x): return np.concatenate([np.moveaxis(B@skin,-1,-2)+b[...,None,:] for B,b,skin in s.bones(*x)],-2)      # 胸から見た、腕の外側の点(左手は鏡)
    def bones(s,at,E,W,H,frame):
        """胸から見た、上腕、前腕、手の向きと場所と、外側の点。骨の向きは sera_arm_limits.gd の _turn と同じ決め方"""
        U0,F0,H0=frame[:3]
        f=W-E; f/=np.linalg.norm(f,axis=-1,keepdims=True); u=E/np.linalg.norm(E,axis=-1,keepdims=True)
        L=lean(H0[:,0],F0[:,0])@H0; k=np.arctan2(np.cross(L[:,1],F0[:,1])@F0[:,0],L[:,1]@F0[:,1])      # 動きが持つ、手首の側のひねり
        B=lean(H[...,:,0],f)@H; c,q=np.cos(k),np.sin(k); B=np.stack([B[...,:,0],B[...,:,1]*c+B[...,:,2]*q,B[...,:,2]*c-B[...,:,1]*q],-1)
        A0=lean(U0[:,0],u)@U0; n0,n1=np.cross(np.broadcast_to(U0[:,0],u.shape),F0[:,0]),np.cross(u,f)
        t=(lean(U0[:,0],u)@n0[...,None])[...,0]; r=np.arctan2((np.cross(t,n1)*u).sum(-1),(t*n1).sum(-1))      # 上腕は、曲げる軸を肘の曲がる向きへ
        c,q=np.cos(r)[...,None],np.sin(r)[...,None]; A0=np.stack([A0[...,:,0],A0[...,:,1]*c+A0[...,:,2]*q,A0[...,:,2]*c-A0[...,:,1]*q],-1)
        return [(B,at+b,s.skin[part].T.astype('f4')) for part,B,b in(('UpperArm',A0,np.zeros(3)),('Forearm',B,E),('Hand',H,W))]
    def cost(s,tip,shoulder,E,W,H,frame): return WEIGHT*np.maximum(s.deep(tip,shoulder,E,W,H,frame)+.01,0)**2/.02**2
WEIGHT=5.
def lean(a,b):
    """a を b へ向ける、一番短い回し"""
    a=np.broadcast_to(a,b.shape); v=np.cross(a,b); c=(a*b).sum(-1)[...,None,None]; O=np.zeros(v.shape[:-1]); K=np.stack([np.stack([O,-v[...,2],v[...,1]],-1),np.stack([v[...,2],O,-v[...,0]],-1),np.stack([-v[...,1],v[...,0],O],-1)],-2)
    return np.eye(3)+K+K@K/(1+c+1e-6)
