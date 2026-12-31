import sys; sys.path.insert(0,"")
import numpy as np, json, meshoptimizer as mo
import ctypes as C
_l=mo.simplifier.lib; P_=C.c_void_p; S_=C.c_size_t
_f=_l.meshopt_simplifyWithAttributes; _f.restype=S_; _f.argtypes=[P_,P_,S_,P_,S_,S_,P_,S_,P_,S_,P_,S_,C.c_float,C.c_uint,P_]
OPT=mo.simplifier.SIMPLIFY_ERROR_ABSOLUTE|mo.simplifier.SIMPLIFY_PRUNE
def read(p):
    f=open(p,'rb'); out=[]
    while True:
        l=f.readline()
        if not l: break
        name,n,k,per,uv,uv2,col=json.loads(l); n,k,per=int(n),int(k),int(per); g=lambda c,t:np.frombuffer(f.read(c*4),t)
        d=dict(name=name,v=g(n*3,'f4').reshape(-1,3),n=g(n*3,'f4').reshape(-1,3),i=g(k,'i4').astype('u4'))
        if uv: d['uv']=g(n*2,'f4').reshape(-1,2)
        if uv2: d['uv2']=g(n*2,'f4').reshape(-1,2)
        if col: d['c']=g(n*4,'f4').reshape(-1,4)
        if per: d['b']=g(n*per,'i4').reshape(-1,per); d['w']=g(n*per,'f4').reshape(-1,per)
        out.append(d)
    return out
def simp(d,errs,wn=.004,wc=.05):
    v=d['v'];cols=[v,np.round(d['n'],3)];at=[d['n']];wt=[wn]*3
    if 'uv' in d:
        t=d['i'].reshape(-1,3);a=np.linalg.norm(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),axis=1)
        u=d['uv'];e=u[t[:,1]]-u[t[:,0]];g=u[t[:,2]]-u[t[:,0]];b=np.abs(e[:,0]*g[:,1]-e[:,1]*g[:,0]);L=float(np.sqrt(a.sum()/max(b.sum(),1e-9)))
        cols.append(u);at.append(u);wt+=[L]*2;print('  m/uv',round(L,3))
    if 'uv2' in d: cols.append(np.round(d['uv2'],3))
    if 'c' in d: cols.append(np.round(d['c'],2));at.append(d['c'][:,:3]);wt+=[wc]*3
    lock=None
    if 'b' in d:
        cols+=[d['b'].astype('f4'),np.round(d['w'],2)]
        dom=np.where(d['w'].max(1)>.999,d['b'][np.arange(len(v)),d['w'].argmax(1)],-1)
    key=np.ascontiguousarray(np.concatenate([c.astype('f4') for c in cols],1)+0.)
    _,rep,inv=np.unique(key.view([('',key.dtype)]*key.shape[1]).ravel(),return_index=True,return_inverse=True); inv=inv.ravel()
    idx=inv[d['i']].astype('u4');P=v[rep].astype('f4').copy();A=np.concatenate(at,1)[rep].astype('f4').copy()
    lock=np.zeros(len(rep),'u1')
    if 'b' in d: lock[dom[rep]<0]=1
    out=[]
    for e in errs:
        dst=np.zeros(len(idx),'u4');r=np.zeros(1,'f4')
        W=np.array(wt,'f4'); k=_f(dst.ctypes.data,idx.ctypes.data,len(idx),P.ctypes.data,len(P),12,A.ctypes.data,A.shape[1]*4,W.ctypes.data,len(W),lock.ctypes.data,3,e,OPT,r.ctypes.data)
        out.append(rep[dst[:k]].astype('i4'))
    return out
def seen(k):
    import glob
    return sum(z[k] for p in glob.glob('m/seen_*.npz') for z in [np.load(p)] if k in z.files)>0
if __name__=='__main__':
    which=sys.argv[1];errs=[float(x) for x in sys.argv[2].split(',')];tot=np.zeros(len(errs)+2,int);f=open(f'm/{which}.lod','wb');at={}
    for d in read(f'm/{which}.raw'):
        full=len(d['i'])
        if which=='eater':
            g=d['name'].split('/')[0]
            if g not in at: at[g]=[seen('eater|SE_Weld'+g),0]
            n=full//3;b=at[g][0][at[g][1]:at[g][1]+n];at[g][1]+=n
            if not b.any(): b=b|True
            d['i']=d['i'].reshape(-1,3)[b].ravel()
        base=d['i'];o=simp(d,errs,.5 if which=='crate' else .004);tot[:len(o)+1]+=[full//3]+[len(x)//3 for x in o]
        f.write((json.dumps([d['name'],len(d['v']),full,[len(x) for x in o]])+'\n').encode())
        for x in o:f.write(x.tobytes())
    print(which,tot,{g:(len(x[0]),x[1]) for g,x in at.items()})
