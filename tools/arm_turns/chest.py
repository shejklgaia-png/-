"""大剣の表の、指定した機体の行を、肘と腕が胸へ入らないように選び直す。build.py の後に使う。README_ja.md を見る。
python3 tools/arm_turns/chest.py 測った物のフォルダ 記号[:右の重さ[:左の重さ]] …      # numpy, scipy
"""
import json,os,re,sys
import numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
import build as B
A=np.array; LO=A([-.45,-.36,-.42]); STEP=.02; N=(46,37,37)
LEAD=.05        # ゲームは表へ 0.045 秒かけて寄るので、その分だけ先の値を書く
ELBOW=.085      # 肘の部品の半径(m)

def field(tri):
    """胸の面までの距離(m)。中は負"""
    T=A(tri,float).reshape(-1,3,3)/1000; n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); a=np.linalg.norm(n,axis=1); T,a=T[a>1e-9],a[a>1e-9]
    rng=np.random.default_rng(0); k=rng.choice(len(T),60000,p=a/a.sum()); u=rng.random((60000,2)); f=u.sum(1)>1; u[f]=1-u[f]; P=T[k,0]+u[:,:1]*(T[k,1]-T[k,0])+u[:,1:]*(T[k,2]-T[k,0])
    g=np.stack(np.meshgrid(*[LO[i]+STEP*np.arange(N[i]) for i in range(3)],indexing='ij'),-1).reshape(-1,3); d=cKDTree(P).query(g,workers=-1)[0]
    m=np.where(((g>T.min((0,1)))&(g<T.max((0,1)))).all(1))[0]; w=np.zeros(len(m))
    for i in range(0,len(m),400):      # 面が囲む角の合計で、中か外かを決める
        r=(T[None]-g[m[i:i+400],None,None]).astype('f4'); l=np.linalg.norm(r,axis=-1); x,y,z=r[...,0,:],r[...,1,:],r[...,2,:]
        w[i:i+400]=(2*np.arctan2(x[...,0]*(y[...,1]*z[...,2]-y[...,2]*z[...,1])+x[...,1]*(y[...,2]*z[...,0]-y[...,0]*z[...,2])+x[...,2]*(y[...,0]*z[...,1]-y[...,1]*z[...,0]),l[...,0]*l[...,1]*l[...,2]+(x*y).sum(-1)*l[...,2]+(y*z).sum(-1)*l[...,0]+(z*x).sum(-1)*l[...,1])).sum(1)/(4*np.pi)
    d[m[np.abs(w)>.5]]*=-1; return d.reshape(N)

class Arm:
    def __init__(s,depth,left,size,weight): s.d,s.left,s.size,s.w,s.at=depth,left,size,weight,None
    def sd(s,q): return map_coordinates(s.d,((q*(A([-1,1,1]) if s.left else 1)-LO)/STEP).reshape(-1,3).T,order=1,mode='nearest').reshape(q.shape[:-1])
    def cost(s,i,E,W):
        """肘、上腕の先、前腕の根元と中ほどが、胸へ入る量"""
        u=E/B.LU*s.size[0]; f=(W-E)/B.LF; e=s.at[i]+u; o=0
        for q,r,w in((e,ELBOW,1.),(s.at[i]+u*.7,.05,.6),(e+f*.07,.075,.5),(e+f*.16,.1,.35)): o=o+w*np.maximum(r-s.sd(q),0)**2/.02**2
        return s.w*o
plain=B.pose
def solve(name,d,wr,wl):
    g=B.grips(d); D=field(d['chest']); out=[]; C=d['seq']['combo']
    for l,weight in((0,wr),(1,wl)):
        B.G0=A([g[l][0],g[l][1],0.]); arm=Arm(D,l,C[0][2+l][5],weight); n=[0]
        def pose(U,F,H,x,hold=1.):
            E,W,H2,far=plain(U,F,H,x)
            if np.ndim(x)==2:      # run() が全部の候補を見る時だけ。届かない量に、胸へ入る量を足す
                far=np.sqrt(far**2+arm.cost(n[0],E,W)*60/1e6); n[0]+=1
            return E,W,H2,far
        B.pose=pose; side=lambda R:A([r[4][l] for r in R])*A([-1,1,1] if l else [1,1,1]); T={}
        arm.at=side(C[:1]); n[0]=0; T['hold']=B.run([B.bases(C[0][2+l],l)],[1.])[0]
        for k in('combo','ret1','ret2'): R=d['seq'][k][::2]; arm.at=side(R); n[0]=0; B.seq(R,l,T)
        B.pose=plain
        for k,v in T.items():
            if k!='hold': T[k]=np.stack([np.r_[B.at(v,min(i/30+LEAD,(len(v)-1)/30)),v[min(i+1,len(v)-1),3]] for i in range(len(v))])
        out.append({k:np.round(np.asarray(v,float),1).ravel().tolist() for k,v in T.items()})
    return out
def main():
    text=open(B.OUT).read(); f=lambda a:'['+', '.join('%g'%x for x in a)+']'
    for a in sys.argv[2:]:
        k,*w=a.split(':'); w=[float(x) for x in w] or [1.]; o=solve(k,json.load(open(os.path.join(sys.argv[1],k+'.json')))[k],w[0],w[-1])
        row='    "%s": {"GS": [%s]},'%(k,', '.join('{%s}'%', '.join('"%s": %s'%(c,f(v)) for c,v in t.items()) for t in o))
        text,n=re.subn(r'^    "%s": \{"GS": .*\},$'%k,lambda _:row,text,flags=re.M); assert n==1,k+' の行がない。先に build.py'; print(k,'書いた')
    open(B.OUT,'w').write(text)
if __name__=='__main__': main()
