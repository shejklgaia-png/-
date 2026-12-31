"""大剣で、肘と腕が胸へ入る量を量る。build.py が、名前を書いた機体にだけ使う。numpy, scipy。README_ja.md を見る。"""
import json, os
import numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
A=np.array; LO=A([-.45,-.36,-.42]); STEP=.02; N=(46,37,37)
ELBOW=.085      # 肘の部品の半径(m)

def field(tri):
    """胸の面までの距離(m)。中は負"""
    T=A(tri,float).reshape(-1,3,3)/1000; n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); a=np.linalg.norm(n,axis=1); T,a=T[a>1e-9],a[a>1e-9]
    rng=np.random.default_rng(0); k=rng.choice(len(T),60000,p=a/a.sum()); u=rng.random((60000,2)); f=u.sum(1)>1; u[f]=1-u[f]; P=T[k,0]+u[:,:1]*(T[k,1]-T[k,0])+u[:,1:]*(T[k,2]-T[k,0])
    g=np.stack(np.meshgrid(*[LO[i]+STEP*np.arange(N[i]) for i in range(3)],indexing='ij'),-1).reshape(-1,3); d=cKDTree(P).query(g)[0]
    m=np.where(((g>T.min((0,1)))&(g<T.max((0,1)))).all(1))[0]; w=np.zeros(len(m))
    for i in range(0,len(m),400):      # 面が囲む角の合計で、中か外かを決める
        r=(T[None]-g[m[i:i+400],None,None]).astype('f4'); l=np.linalg.norm(r,axis=-1); x,y,z=r[...,0,:],r[...,1,:],r[...,2,:]
        w[i:i+400]=(2*np.arctan2(x[...,0]*(y[...,1]*z[...,2]-y[...,2]*z[...,1])+x[...,1]*(y[...,2]*z[...,0]-y[...,0]*z[...,2])+x[...,2]*(y[...,0]*z[...,1]-y[...,1]*z[...,0]),l[...,0]*l[...,1]*l[...,2]+(x*y).sum(-1)*l[...,2]+(y*z).sum(-1)*l[...,0]+(z*x).sum(-1)*l[...,1])).sum(1)/(4*np.pi)
    d[m[np.abs(w)>.5]]*=-1; return d.reshape(N)

def save(job):
    """測った物の胸を、距離の表にして残す。1機15秒ほど"""
    source,arms,path=job; tmp=path[:-4]+'_.npy'
    if not os.path.exists(path): np.save(tmp,field(json.load(open(source))[arms]['chest'])); os.replace(tmp,path)

class Chest:
    def __init__(s,path,left,weight): s.d,s.flip,s.w=np.load(path),A([-1,1,1]) if left else 1,weight
    def far(s,q):
        """胸の面までの距離。q は、左手なら鏡にした胸からの場所"""
        return map_coordinates(s.d,((q*s.flip-LO)/STEP).reshape(-1,3).T,order=1,mode='nearest').reshape(q.shape[:-1])
    def deep(s,shoulder,E): return ELBOW-s.far(shoulder*s.flip+E)
    def over(s,shoulder,E,top):
        """肘が、直す前の深さ(top)より深く入る量"""
        return np.maximum(s.deep(shoulder,E)-top+.01,0)**2/.006**2
    def cost(s,shoulder,E,W):
        """肘、上腕の先、前腕の根元と中ほどが、胸へ入る量。shoulder は胸から見た肩、E と W は肩から見た肘と手首"""
        at=shoulder*s.flip; f=(W-E)/np.linalg.norm(W-E,axis=-1,keepdims=True); e=at+E; o=0
        for q,r,w in((e,ELBOW,1.),(at+E*.7,.05,.6),(e+f*.07,.075,.5),(e+f*.16,.1,.35)): o=o+w*np.maximum(r-s.far(q),0)**2/.02**2
        return s.w*o
