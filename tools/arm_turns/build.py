"""大剣で、手首と前腕を人の範囲に収める回し方の表を作る。使い方は README_ja.md。
python3 tools/arm_turns/build.py 測った物のフォルダ [記号…]
"""
import itertools,json,os,re,sys
from multiprocessing import Pool
import numpy as np
A=np.array; D=np.degrees; Rd=np.radians
LU,LF=.283,.328             # 上腕と前腕の長さ(m)
G0=A([.131,-.052,0.])       # 手首から見た、柄の中心
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/arm_turns.gd')

def M(q,l):
    x,y,z,w=q; 
    if l: y,z=-y,-z
    n=np.sqrt(x*x+y*y+z*z+w*w); x,y,z,w=x/n,y/n,z/n,w/n
    return A([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def unit(v): return v/(np.linalg.norm(v)+1e-12)
def rot(ax,t): ax=ax/np.linalg.norm(ax); K=A([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+np.sin(t)*K+(1-np.cos(t))*K@K
def st(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def bases(r,l): Rf,Ru,Rc=[M(q,l) for q in r[:3]]; return Rc@Ru.T,Rc,Rc@Rf
PS=np.arange(-80,81,8.); PH=np.arange(-120,121,10.); CH=A([-24,-12,0,12,24.]); S_=np.stack(np.meshgrid(PS,PH,CH,indexing='ij'),-1).reshape(-1,3)
def Rz(t): c,s=np.cos(t),np.sin(t); o=np.zeros((*t.shape,3,3)); o[...,0,0]=c; o[...,0,1]=-s; o[...,1,0]=s; o[...,1,1]=c; o[...,2,2]=1; return o
def Ry(t): c,s=np.cos(t),np.sin(t); o=np.zeros((*t.shape,3,3)); o[...,0,0]=c; o[...,0,2]=s; o[...,2,0]=-s; o[...,2,2]=c; o[...,1,1]=1; return o
un=lambda v:v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
def pose(U,F,H,x,hold=1.):
    """x: (...,3) 度"""
    x=np.radians(x); E0=U[:,0]*LU; W0=E0+F[:,0]*LF; g=W0+H@G0; H2=H@Rz(x[...,0])@Ry(x[...,2]); W=g-H2@G0; d=np.linalg.norm(W,axis=-1); far=np.maximum(d-(LU+LF)*.995,0); ax=W/d[...,None]; W=ax*np.minimum(d,(LU+LF)*.995)[...,None]; d=np.minimum(d,(LU+LF)*.995)
    q=(d*d+LU*LU-LF*LF)/(2*d); h=np.sqrt(np.maximum(LU*LU-q*q,0)); v=un(E0-ax*(ax@E0)[...,None]); w=np.cross(ax,v); E=ax*q[...,None]+(v*np.cos(x[...,1])[...,None]+w*np.sin(x[...,1])[...,None])*h[...,None]; return E,W,H2,far
def angles(E,W,H):
    u,f=un(E),un(W-E); c=np.clip((f*H[...,:,0]).sum(-1),-1,1); wr=D(np.arccos(c)); n=np.cross(u,f); s=np.linalg.norm(n,axis=-1); n=n/(s[...,None]+1e-9)
    h=H[...,:,0]; b=H[...,:,1]; k=np.cross(h,f); b2=b*c[...,None]+np.cross(k,b)+k*(k*b).sum(-1,keepdims=True)/(1+c+1e-3)[...,None]   # 手首を最短で戻した甲
    p=np.abs(D(np.arctan2((np.cross(n,b2)*f).sum(-1),(n*b2).sum(-1)))); return wr,p,s
def run(fr,hold,pin=None):
    N=len(fr); K=len(S_); C=np.zeros((N,K)); 
    for i,(U,F,H) in enumerate(fr):
        E,W,H2,far=pose(U,F,H,S_); wr,p,s=angles(E,W,H2); bw=st(.1,.3,s)
        C[i]=np.maximum(wr-55,0)**2/250*hold[i]+np.maximum(p-80,0)**2/300*bw+(far*1000)**2/60+(S_[:,0]/60)**2*.5+(S_[:,1]/90)**2*.4+(S_[:,2]/24)**2*.4
        if hold[i]<.5: C[i]+=(S_[:,0]/30)**2
        if pin is not None and pin[i] is not None: C[i]=(((S_-pin[i])/A([8,10,12.]))**2).sum(1)*40
    n=(len(PS),len(PH),len(CH)); g=lambda a,w:((a[:,None]-a[None])/w)**2
    T=[g(PS,30.),g(PH,34.),g(CH,18.)]; V=C[0].reshape(n); B=[]
    for i in range(1,N):
        X=V; arg=[]
        for ax in range(3): Y=np.moveaxis(X,ax,-1)[...,None,:]+T[ax]; j=Y.argmin(-1); X=np.moveaxis(np.take_along_axis(Y,j[...,None],-1)[...,0],-1,ax); arg.append(np.moveaxis(j,-1,ax))
        B.append(arg); V=X+C[i].reshape(n)
    k=list(np.unravel_index(V.argmin(),n)); out=[k[:]]
    for arg in B[::-1]:
        for ax in(2,1,0): k[ax]=int(arg[ax][tuple(k)])
        out.append(k[:])
    o=A([[PS[a],PH[b],CH[c]] for a,b,c in out[::-1]])
    if N>4:
        P=np.vstack([o[:1],o,o[-1:]]); o=(P[:-2]+2*P[1:-1]+P[2:])/4
        for _ in range(1): P=np.vstack([o[:1],o,o[-1:]]); o=(P[:-2]+2*P[1:-1]+P[2:])/4
        if pin is not None: o=A([o[i] if pin[i] is None else pin[i] for i in range(N)])
    return o
def holds(rows,l):
    h=[]
    for r in rows:
        B=M(r[l][3],0); p=A(r[l][4]); g=B.T@(G0*([-1,1,1] if l else 1)-p); h.append(float(1-st(.08,.22,np.hypot(g[0]-.005,g[1]-np.clip(g[1],0,.05)))))
    return h
def clampw(E,W,H,lim=50.):
    f=unit(W-E); a=D(np.arccos(np.clip(f@H[:,0],-1,1))); return rot(np.cross(H[:,0],f),Rd(a-lim))@H if a>lim else H
def clipname(c): return 'hold' if c=='Wait_motion' or c.startswith('run') or c.startswith('Boost') else c
def seq(rows,l,table,rep=None):
    R=[r[2+l] for r in rows]; fr=[bases(r,l) for r in R]; h=holds([[r[2],r[3]] for r in rows],l); c=[clipname(r[0]) for r in rows]; t=[r[1] for r in rows]
    pin=[]
    for a,b in zip(c,t): pin.append(table[a] if a=='hold' and a in table else (at(table[a],b) if a in table else None))
    x=run(fr,h,pin); o=[]
    for (U,F,H),q,k in zip(fr,x,h):
        E0=U[:,0]*LU; a=angles(E0,E0+F[:,0]*LF,H); E,W,H2,far=pose(U,F,H,q); H2=clampw(E,W,H2) if k<.5 else H2; b=angles(E,W,H2); o.append([a[0],a[1]*(a[2]>.14),b[0],b[1]*(b[2]>.14),far*1000])
    o=A(o)
    for cl,g in itertools.groupby(range(len(c)),lambda i:c[i]):
        g=list(g)
        if cl in table: continue
        T=A([t[i] for i in g]); Y=np.c_[x[g],A(h)[g]]
        n=int(np.ceil(T[-1]*30))+1; tt=np.arange(n)/30; table[cl]=A([np.interp(tt,T,Y[:,j]) for j in range(4)]).T
        if rep is not None: ng=lambda i:100*((o[g,i]>75)|(o[g,i+1]>100)).mean(); rep.append((cl,'右左'[l],o[g,0].max(),o[g,1].max(),ng(0),o[g,2].max(),o[g,3].max(),ng(2),o[g,4].max(),np.abs(np.diff(x[g],axis=0)).max(0).round(1).tolist()))
def at(tb,t): i=np.clip(t*30,0,len(tb)-1); a=int(i); b=min(a+1,len(tb)-1); return (tb[a]+(tb[b]-tb[a])*(i-a))[:3]
def grips(d):
    r=d['seq']['combo'][0]; o=[]
    for l in(0,1):
        B=M(r[2+l][3],0); p=A(r[2+l][4]); q=B@A([.005,0,0])+p; q=q-B[:,2]*(q[2]/B[2,2]); o.append([abs(q[0]),q[1]])
    return o
def one(s):
    try:
        d=json.load(open(os.path.join(sys.argv[1],s+'.json')))[s]; g=grips(d); out=[]; rep=[]
        for l in(0,1):
            G=A([g[l][0],g[l][1],0.])
            globals()['G0']=G
            T={}; w=d['seq']['combo'][0]; x=run([bases(w[2+l],l)],[1.]); T['hold']=x[0]
            U,F,H=bases(w[2+l],l); E0=U[:,0]*LU; a=angles(E0,E0+F[:,0]*LF,H); E,W,H2,far=pose(U,F,H,x[0]); b=angles(E,W,H2)
            rep.append(['構え','右左'[l],float(a[0]),float(a[1]),0,float(b[0]),float(b[1]),0,float(far*1000)])
            for k in('combo','ret1','ret2'): seq(d['seq'][k][::2],l,T,rep)
            out.append({k:np.round(np.asarray(v,float),1).ravel().tolist() for k,v in T.items()})
        return s,g,out,[list(map(lambda v:v if isinstance(v,(str,list)) else float(v),r)) for r in rep]
    except Exception as e:
        import traceback; return s,None,traceback.format_exc()[-600:],None

def main():
    names=sys.argv[2:] or sorted(f[:-5] for f in os.listdir(sys.argv[1]) if f.endswith('.json'))
    text=open(OUT).read(); turns=dict(re.findall(r'^    "(\w+)": (\{"GS": .*\}),$',text,re.M)); spots=dict(re.findall(r'^    "(\w+)": (\[[-0-9., ]+\]),$',text,re.M))
    f=lambda a:'['+', '.join('%g'%x for x in a)+']'
    with Pool() as p: R=p.map(one,names,chunksize=1)
    for s,g,o,rep in R:
        if g is None: print(s,o); continue
        turns[s]='{"GS": [%s]}'%', '.join('{%s}'%', '.join('"%s": %s'%(k,f(v)) for k,v in t.items()) for t in o); spots[s]=f([round(x,4) for q in g for x in q])
        print(s,'構えの右 手首%.0f→%.0f ねじれ%.0f→%.0f'%(rep[0][2],rep[0][5],rep[0][3],rep[0][6]),'攻撃の最大 手首%.0f→%.0f'%(max(r[2] for r in rep),max(r[5] for r in rep)))
    head=text[:text.index('const TURNS')]; mid=text[text.index('## 手首から見た'):text.index('const GRIPS')]
    open(OUT,'w').write(head+'const TURNS := {\n'+''.join('    "%s": %s,\n'%kv for kv in sorted(turns.items()))+'}\n'+mid+'const GRIPS := {\n'+''.join('    "%s": %s,\n'%kv for kv in sorted(spots.items()))+'}\n')

if __name__=='__main__': main()
