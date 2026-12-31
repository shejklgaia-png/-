"""オレンジの前腕の溝を、同じ幅でつながった線に引き直す(原画: 肘のくぼみの縁から、外側の角を通り、手首側を横切って内側へ戻る1枚の板)。 python org_line.py 元.glb 出力.glb"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from rm2 import *; from cast import make
from collections import defaultdict
MAIN=20.5   # mm。本編の sera_groove_width.gd がそろえる幅と同じ
PATH=[('主',MAIN,1.4,[(46,62),(88,62),(117,71),(160,58),(180,36),(180,6),(140,-5),(106,-7),(88,-6),(50,0)]),
      ('段',7.,.8,[(148,52),(147,1)])]      # 主の線の縁の下へ潜らせる
OLD=((66,-10,186,80),(84,-32,165,42),(64,-15,93,-4))   # 外す3本の範囲(x0,y0,x1,y1)、向きは -Z 側
src,out=sys.argv[1:3]; j,B=load(src); u=lambda v:v/(np.linalg.norm(v)+1e-12)
def add(j,B,X,comp,typ):
    B+=b'\0'*(-len(B)%4); o=len(B); d=X.tobytes(); B+=d; j['bufferViews'].append({'buffer':0,'byteOffset':o,'byteLength':len(d)}); a={'bufferView':len(j['bufferViews'])-1,'componentType':comp,'count':len(X) if typ!='SCALAR' else X.size,'type':typ}
    if typ=='VEC3': a['min'],a['max']=X.min(0).tolist(),X.max(0).tolist()
    j['accessors'].append(a); return len(j['accessors'])-1
for i,n,k,p,A,I,W in prims(j,B):
    if n not in('arms__Forearm_L__Armor','arms__Forearm_R__Armor'): continue
    sg=1. if n=='arms__Forearm_R__Armor' else -1.; P=A['POSITION'].astype(float)*1000; N=A['NORMAL'].astype(float); U0=A['TEXCOORD_0'].astype(float); U1=A['TEXCOORD_1'].astype(float).copy()
    # 前の帯を、つながった線ごとにまとめる
    b=(U1[I][:,:,1]>.9).all(1); f=list(range(len(P))); key={}
    def r(x):
        while f[x]!=x: f[x]=f[f[x]]; x=f[x]
        return x
    for t in I[b]:
        for a in t: f[r(a)]=r(key.setdefault(tuple(np.round(P[a]).astype(int)),a))
        f[r(t[0])]=r(t[1]); f[r(t[1])]=r(t[2])
    g=defaultdict(set)
    for t in I[b]:
        for a in t: g[r(t[0])].add(a)
    off=0; gone=np.zeros(0,int)
    for vs in g.values():
        vs=np.array(sorted(vs)); q=P[vs]*[sg,1,1]; lo,hi=q.min(0),q.max(0)
        if hi[2]<-40 and any(abs(lo[0]-o[0])<3 and abs(lo[1]-o[1])<3 and abs(hi[0]-o[2])<3 and abs(hi[1]-o[3])<3 for o in OLD): off+=1; gone=np.r_[gone,vs]
    assert off==3,off
    # 帯は板の上に0.7mm浮かせて置いた物なので、その三角形だけを捨てる。下の板に穴がないことも見る
    gs=np.zeros(len(P),bool); gs[gone]=True; dead=gs[I].all(1); assert (dead&~b).sum()==0; C=P[I[dead]].mean(1); I=I[~dead]
    f_=make(P,I,np.ones(len(I),bool),(0,0,1)); gap=[(c-h[0])[2] if (h:=f_((c[0],c[1],0))) else 99 for c in C]; print('  捨てた三角形',dead.sum(),'下の板までの差(mm)',np.min(gap).round(2),np.max(gap).round(2)); assert max(np.abs(gap))<4
    f_=make(P,I,np.ones(len(I),bool),(0,0,1))
    def hit(x,y):
        h=f_((sg*x,y,0))
        if h is None or h[0][2]>-15: return None
        t=I[h[1]]; return h[0],u(h[2]@N[t]),h[2]@U0[t]
    V=[];NN=[];Q0=[];Q1=[];T=[]; AC=np.linspace(1,-1,5)     # 横に5点、縦は5mmごとに面へ落とし、なくても0.2mm以内の段は減らす
    for name,w,lift,path in PATH:
        c=[np.array(x,float) for x in path]; L=[]      # 角はどれも130度前後に折って、面取りの形にしてある
        for q,(a_,b_) in enumerate(zip(c,c[1:])): m=max(round(np.linalg.norm(b_-a_)/5),1); L+=[(a_+(b_-a_)*s_/m,q if s_ else -1) for s_ in range(m)]
        L.append((c[-1],-1)); L=[x for x in L if hit(*x[0])]; row=[]
        for s_,(x,kind) in enumerate(L):
            d0=u(x-L[s_-1][0]) if s_ else u(L[1][0]-x); d1=u(L[s_+1][0]-x) if s_<len(L)-1 else d0; t=u(d0+d1); nr=np.array([-t[1],t[0]]); h0=hit(*x); e=[]
            z=np.array([sg*nr[0],nr[1],0]); sl=z-h0[1]*(z@h0[1]); sl/=np.linalg.norm(sl); hh=w/2*abs(sl@z)/max(d0@t,.6)
            for v_ in AC:
                h=None; k_=v_
                while h is None and abs(k_)>=0: h=hit(*(x+nr*hh*k_)); k_*=.9
                e.append((h[0]+h[1]*lift,h[1],h[2]))
            row.append((e,kind))
        G=lambda r_:np.array([z[0] for z in r_[0]]); keep_=[0]; s_=0
        while s_<len(row)-1:
            nx=s_+1
            for q in range(s_+2,len(row)):
                if row[q-1][1]<0 or any(np.linalg.norm(np.cross(G(row[m])-G(row[s_]),G(row[q])-G(row[s_])),axis=1).max()/np.linalg.norm(G(row[q])-G(row[s_]),axis=1).min()>.2 for m in range(s_+1,q)): break
                nx=q
            keep_.append(nx); s_=nx
        n0=len(T)
        for ra,rb in zip(keep_,keep_[1:]):
            A_,B_=row[ra][0],row[rb][0]
            for q in range(4):
                g_=[A_[q],A_[q+1],B_[q+1],B_[q]]; uv=np.array([z[2] for z in g_]); uv=uv if np.ptp(uv,0).max()<.03 else np.repeat(uv[:1],4,0); o=len(P)+len(V)
                for z,m_,q_ in zip(g_,(q,q+1,q+1,q),uv): V.append(z[0]); NN.append(z[1]); Q0.append(q_); Q1.append((1.,1.004+.992*m_/4))
                for x,y,z in((0,1,2),(0,2,3)):
                    k_=np.cross(V[o+y-len(P)]-V[o+x-len(P)],V[o+z-len(P)]-V[o+x-len(P)]); T.append([o+x,o+y,o+z] if k_@NN[o-len(P)]>0 else [o+x,o+z,o+y])
        print(n[6:15],name,'段',len(keep_),'三角形',len(T)-n0)
    X=np.array(V)[np.array(T)-len(P)]; Y=np.array(Q1)[np.array(T)-len(P)][:,:,1]; e,f1=X[:,1]-X[:,0],X[:,2]-X[:,0]; ee,ef,ff=(e*e).sum(1),(e*f1).sum(1),(f1*f1).sum(1); d_=ee*ff-ef*ef; a1,a2=Y[:,1]-Y[:,0],Y[:,2]-Y[:,0]; wd=1/np.maximum(np.linalg.norm((e*(ff*a1-ef*a2)[:,None]+f1*(ee*a2-ef*a1)[:,None])/d_[:,None],axis=1),1e-3); print('  帯の幅(面の上) 最小',wd.min().round(1),'5%',np.percentile(wd,5).round(1),'95%',np.percentile(wd,95).round(1),'20.1未満',(wd<20.1).sum())
    P2=np.concatenate([P,np.array(V)])/1000; at=p['attributes']; F=np.float32
    at['POSITION']=add(j,B,P2.astype(F),5126,'VEC3'); at['NORMAL']=add(j,B,np.concatenate([N,np.array(NN)]).astype(F),5126,'VEC3'); at['TEXCOORD_0']=add(j,B,np.concatenate([U0,np.array(Q0)]).astype(F),5126,'VEC2'); at['TEXCOORD_1']=add(j,B,np.concatenate([U1,np.array(Q1)]).astype(F),5126,'VEC2')
    p['indices']=add(j,B,np.concatenate([I.reshape(-1),np.array(T).reshape(-1)]).astype(np.uint16),5123,'SCALAR'); print('  足した三角形',len(T))
j,B=pack(j,B); save(j,B,out)
