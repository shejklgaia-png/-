"""武器の柄を、握る所だけ細くする。 python3 tools/hand_shapes/thin_grip.py 入力.glb 出力.glb 記号。結果をもう一度通すと二重に細くなるので、入力は細くする前の版（v880まで）から取る"""
import json,struct,sys,numpy as np
S=1.62; CX,CY=.128,-.055
# 記号: 全部細くする範囲(手前a〜b)と、元の太さへ戻す長さ(刃の側、柄頭の側)、目標の太さ(前後、左右)
Z={'AMB':(-.15,.15,.02,.02),'AX':(-.06,.055,.16,.075),'AXI':(-.40,.09,.03,.05),'DKO':(-.055,.05,.15,.13),'RKO':(-.055,.05,.15,.13),'SW':(-.06,.055,.05,.05),
   'KN':(-.16,.09,.03,.03),'KND':(-.14,.08,.04,.03),'KNE':(-.12,.055,.05,.04),'LN':(-.12,.085,.03,.02),'RPA':(-.12,.07,.03,.03),'RPC':(-.15,.09,.04,.03),'GSC':(-.405,.035,.02,.025),'HMA':(-.395,.06,.025,.03)}
TWO=('GSC','HMA') # 両手で持つ物。柄は z の向き、中心は原点
OVAL={'GSC':(.062,.062),'HMA':(.062,.062),'DKO':(.068,.053),'RKO':(.068,.053),'AXA':(.062,.052),'AXB':(.066,.052),'AXC':(.060,.052),'AXD':(.060,.052),'AXE':(.060,.052),'AXI':(.066,.052),'AXG':(.060,.052)}
def zone(w): return Z.get(w) or Z[w[:2]]
def load(p):
    b=open(p,'rb').read(); n=struct.unpack_from('<I',b,12)[0]; j=json.loads(b[20:20+n]); o=20+n; m=struct.unpack_from('<I',b,o)[0]
    return j,bytearray(b[o+8:o+8+m])
def save(p,j,b):
    t=json.dumps(j,ensure_ascii=False,separators=(',',':')).encode(); t+=b' '*(-len(t)%4); b=bytes(b)+b'\0'*(-len(b)%4)
    open(p,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(t)+len(b))+struct.pack('<I4s',len(t),b'JSON')+t+struct.pack('<I4s',len(b),b'BIN\0')+b)
def acc(j,b,i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]
    T={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]; k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
    s=np.dtype(T).itemsize; off=v.get('byteOffset',0)+a.get('byteOffset',0)
    return np.ndarray((a['count'],k),T,b,off,(v.get('byteStride') or s*k,s))
def turn(x): return x if S==1 else np.stack([x[:,0],-x[:,2],x[:,1]],1)
def back(x): return x if S==1 else np.stack([x[:,0],x[:,2],-x[:,1]],1)
def to_hand(p): return turn(p)*S+[CX,CY,0]
def to_mesh(h): return back((h-[CX,CY,0])/S)
def loops(t,z):
    s=t[:,:,2]-z; seg=[]
    for i in np.where((s.min(1)<0)&(s.max(1)>0))[0]:
        e=[]
        for a,b in((0,1),(1,2),(2,0)):
            if s[i,a]*s[i,b]<0: e.append(t[i,a,:2]+(t[i,b,:2]-t[i,a,:2])*(s[i,a]/(s[i,a]-s[i,b])))
        if len(e)==2: seg.append(e)
    return np.array(seg)
def core(t,z):
    """柄の芯の外枠。芯の軸の近くの線から、5mm以内でつながる線を集める"""
    s=loops(t,z+1e-6)
    if not len(s): return None
    key={};par=list(range(len(s)))
    def f(a):
        while par[a]!=a: par[a]=par[par[a]];a=par[a]
        return a
    for i,(a,b) in enumerate(s):
        for q in(a,b):
            k=tuple(np.round(q*5e3).astype(int))
            for dx in(-1,0,1):
                for dy in(-1,0,1):
                    o=key.get((k[0]+dx,k[1]+dy))
                    if o is not None: par[f(i)]=f(o)
            key[k]=i
    g={}
    for i in range(len(s)): g.setdefault(f(i),[]).append(i)
    B=[(s[v].min((0,1)),s[v].max((0,1))) for v in g.values()]
    c=np.array([CX,CY]); lo,hi=min(B,key=lambda q:np.linalg.norm(np.maximum(0,np.maximum(q[0]-c,c-q[1])))-.1*min(q[1]-q[0]))
    for _ in range(5):
        for a,b in B:
            if np.all(a<hi+.004) and np.all(b>lo-.004): lo,hi=np.minimum(lo,a),np.maximum(hi,b)
    return *lo,*hi
def smooth(x): x=np.clip(x,0,1); return x*x*(3-2*x)
class Thin:
    def __init__(s,t,w,tx,ty):
        a,b,ra,rb=zone(w); s.a,s.b,s.ra,s.rb=a,b,ra,rb
        zs=np.arange(a-ra,b+rb+.0025,.005); c=[(z,core(t,z)) for z in zs]; c=[(z,q) for z,q in c if q]
        s.z=np.array([z for z,_ in c]); q=np.array([q for _,q in c])
        if w[:2]!='AX' and w not in('DKO','RKO'): # 護拳や籠が芯につながって見える所は、外枠に数えない
            h=q[:,2:]-q[:,:2]; m=np.sort(h[abs(s.z)<.09],0)[len(h[abs(s.z)<.09])//4]; e=(q[:,:2]+q[:,2:])/2; g=np.all(h<m*1.3,1)&(np.abs(e-np.median(e[g0],0) if (g0:=np.all(h<m*1.3,1)).any() else 0).max(1)<.012)
            s.z,q=s.z[g],q[g]
        k=np.ones(5)/5
        q=np.stack([np.convolve(np.pad(np.median(np.stack([np.pad(v,1,'edge')[:-2],v,np.pad(v,1,'edge')[2:]]),0),2,'edge'),k,'valid') for v in q.T],1)
        s.c=(q[:,:2]+q[:,2:])/2; s.h=(q[:,2:]-q[:,:2])/2
        s.k=np.minimum(1,np.array([tx,ty])/2/np.median(s.h[abs(s.z)<.045] if (abs(s.z)<.045).any() else s.h,0)) # 割合は1つ。もとの膨らみや段は残る
    def __call__(s,p):
        z=p[:,2]; f=lambda v:np.stack([np.interp(z,s.z,v[:,0]),np.interp(z,s.z,v[:,1])],1)
        c,h,k=f(s.c),f(s.h),s.k[None]
        w=smooth(1-np.maximum((s.a-z)/s.ra,(z-s.b)/s.rb))
        d=p[:,:2]-c; n=np.abs(d/h).max(1); w=w*(1-smooth((n-1.3)/.6))
        o=p.copy(); o[:,:2]=c+d*(1-(1-k)*w[:,None]); return o
def cut(j,b,q,T,planes):
    """平面で辺を割る。芯の近くを通る辺だけ。割る所は辺の両端だけで決まるので、隣の面と必ずそろう"""
    A=q['attributes']; D={k:np.array(acc(j,b,i)) for k,i in A.items()}; I=acc(j,b,q['indices'])[:,0].astype(int).reshape(-1,3); n0=len(I)
    for pz in planes:
        H=to_hand(D['POSITION'].astype(float)); c=np.array([np.interp(pz,T.z,T.c[:,k]) for k in(0,1)]); h=np.array([np.interp(pz,T.z,T.h[:,k]) for k in(0,1)])
        new={}; add={k:[] for k in D}; out=[]
        s=H[:,2]-pz
        def mid(a,b_):
            if s[a]*s[b_]>=0 or min(abs(s[a]),abs(s[b_]))<.004: return None
            if (H[a]>H[b_]).tolist()>(H[b_]>H[a]).tolist(): a,b_=b_,a
            u=s[a]/(s[a]-s[b_]); m=H[a]+(H[b_]-H[a])*u
            if np.abs((m[:2]-c)/h).max()>1.95: return None
            if (a,b_) not in new:
                new[(a,b_)]=len(H)+len(new)
                for k,v in D.items():
                    x=v[a].astype(float)*(1-u)+v[b_].astype(float)*u
                    if k in('NORMAL','TANGENT'): x[:3]/=max(np.linalg.norm(x[:3]),1e-9)
                    if k=='TANGENT': x[3]=v[a][3]
                    add[k].append(x if v.dtype.kind=='f' else np.round(x))
            return new[(a,b_)]
        for t in I:
            e=[mid(t[k],t[(k+1)%3]) for k in range(3)]; c_=sum(x is not None for x in e)
            if c_==0: out.append(t); continue
            k=next(k for k in range(3) if e[k] is not None and (c_==1 or e[(k+1)%3] is not None)); x,y,z=t[k],t[(k+1)%3],t[(k+2)%3]
            if c_==1: out+= [(x,e[k],z),(e[k],y,z)]
            else: out+=[(e[k],y,e[(k+1)%3]),(x,e[k],e[(k+1)%3]),(x,e[(k+1)%3],z)]
        I=np.array(out,int).reshape(-1,3)
        for k in D:
            if add[k]: D[k]=np.concatenate([D[k],np.array(add[k]).astype(D[k].dtype)])
    if len(I)==n0: return 0
    def put(x,like,typ,comp,target):
        b.extend(b'\0'*(-len(b)%4)); j['bufferViews'].append({'buffer':0,'byteOffset':len(b),'byteLength':x.nbytes,'target':target}); b.extend(x.tobytes())
        a={k:v for k,v in like.items() if k=='normalized'}; a.update(bufferView=len(j['bufferViews'])-1,componentType=comp,count=len(x) if target==34962 else x.size,type=typ); j['accessors'].append(a); return len(j['accessors'])-1
    for k,i in list(A.items()): l=j['accessors'][i]; A[k]=put(D[k],l,l['type'],l['componentType'],34962)
    q['indices']=put(I.astype('<u4').ravel(),{},'SCALAR',5125,34963)
    return len(I)-n0
def pack(j,b):
    """使わなくなった所を詰める"""
    use=sorted({i for m in j['meshes'] for q in m['primitives'] for i in[*q['attributes'].values(),q['indices']]}); im={v['bufferView'] for v in j.get('images',[]) if 'bufferView' in v}
    out=bytearray(); BV=[]; bm={}
    for v in sorted({j['accessors'][i]['bufferView'] for i in use}|im):
        o=j['bufferViews'][v]; out.extend(b'\0'*(-len(out)%4)); bm[v]=len(BV); x=dict(o,byteOffset=len(out)); out.extend(b[o.get('byteOffset',0):o.get('byteOffset',0)+o['byteLength']]); BV.append(x)
    am={i:k for k,i in enumerate(use)}; j['accessors']=[dict(j['accessors'][i],bufferView=bm[j['accessors'][i]['bufferView']]) for i in use]
    for m in j['meshes']:
        for q in m['primitives']: q['attributes']={k:am[i] for k,i in q['attributes'].items()}; q['indices']=am[q['indices']]
    for v in j.get('images',[]):
        if 'bufferView' in v: v['bufferView']=bm[v['bufferView']]
    j['bufferViews']=BV; j['buffers'][0]['byteLength']=len(out); return out
class Rails(Thin):
    """雷鋼: 2本の棒の間を詰め、まっすぐなまま柄の全部を細くする"""
    def __init__(s,*_):
        s.a,s.b,s.ra,s.rb=-.385,.105,.075,.06; s.z=np.array([-.46,.17]); s.c=np.array([[.128,-.055]]*2); s.h=np.array([[.054,.0385]]*2); s.k=np.array([.56,.66])
    def __call__(s,p):
        z=p[:,2]; d=p[:,:2]-s.c[0]; w=smooth(1-np.maximum((s.a-z)/s.ra,(z-s.b)/s.rb))*(1-smooth((abs(d[:,0])-.075)/.035))
        x=np.sign(d[:,0])*(np.maximum(abs(d[:,0])-.007,0)*.62+.0008); m=abs(d[:,0])<.007; x[m]=d[m,0]*.0008/.007
        o=p.copy(); o[:,0]+=(x-d[:,0])*w; o[:,1]+=d[:,1]*(.66-1)*w; return o
def run(src,dst,w,tx=.056,ty=.054):
    global S,CX,CY
    S,CX,CY=(1,0,0) if w in TWO else (1.62,.128,-.055)
    tx,ty=OVAL.get(w,(tx,ty))
    j,b=load(src); done={}; tri=[]; more=0
    nod=[n for n in j['nodes'] if 'mesh' in n]
    assert len(nod)==1 and not any(k in nod[0] for k in('matrix','translation','rotation','scale')),nod
    P=j['meshes'][nod[0]['mesh']]['primitives']
    for q in P:
        p=to_hand(np.array(acc(j,b,q['attributes']['POSITION']),float)); i=acc(j,b,q['indices'])[:,0].astype(int); tri.append(p[i].reshape(-1,3,3))
    T=(Rails if w=='AXA' else Thin)(np.concatenate(tri),w,tx,ty); mv=0;n_=0
    if w[:2] in('AX','SW','AM','DK','RK') or w in TWO:
        a,e,r,q_=T.a,T.b,T.ra,T.rb
        for q in P: more+=cut(j,b,q,T,[*(a-r*np.linspace(1,0,max(4,round(r/.022)))),0,*(e+q_*np.linspace(0,1,max(4,round(q_/.022))))])
    for q in P:
        A=q['attributes']; i=A['POSITION']
        if i in done: continue
        done[i]=1; v=acc(j,b,i); p=to_hand(np.array(v,float)); o=T(p); m=np.linalg.norm(o-p,axis=1)>1e-6
        J=np.stack([(T(p+np.eye(3)[k]*1e-5)-T(p-np.eye(3)[k]*1e-5))/2e-5 for k in range(3)],2)
        if 'NORMAL' in A:
            N=acc(j,b,A['NORMAL']); x=turn(np.array(N,float)); y=np.linalg.solve(np.swapaxes(J,1,2),x[...,None])[...,0]; y/=np.linalg.norm(y,axis=1,keepdims=True)
            N[m]=back(y)[m]
        if 'TANGENT' in A:
            N=acc(j,b,A['TANGENT']); x=turn(np.array(N[:,:3],float)); y=(J@x[...,None])[...,0]; y/=np.maximum(np.linalg.norm(y,axis=1,keepdims=True),1e-9); N[m,:3]=back(y)[m]
        v[m]=to_mesh(o)[m]; a=j['accessors'][i]; a['min']=[float(x) for x in np.array(v).min(0)]; a['max']=[float(x) for x in np.array(v).max(0)]
        mv+=m.sum(); n_+=len(m)
    b=pack(j,b); save(dst,j,b)
    i=np.argmin(abs(T.z)); return '%s 前 %.0f×%.0f → %.0f×%.0f mm  動いた頂点 %d/%d 三角形+%d'%(w,*(T.h[i]*2000),*(T.h[i]*T.k*2000),mv,n_,more)
if __name__=='__main__': print(run(*sys.argv[1:4]))
