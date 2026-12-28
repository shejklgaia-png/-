"""実際の形で、剣が体に刺さる深さを測る。部品ごとの凸包に、剣の表面の点が入った深さ(m)"""
import json,sys,numpy as np
from scipy.spatial import ConvexHull
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
def T(a): a=np.array(a,float); return a[:9].reshape(3,3).T,a[9:]
def pieces(v):
    t=v.reshape(-1,3,3); q,ix=np.unique(np.round(v,3),axis=0,return_inverse=True); ix=ix.reshape(-1,3); n=len(q)
    g=coo_matrix((np.ones(len(ix)*2),(np.r_[ix[:,0],ix[:,1]],np.r_[ix[:,1],ix[:,2]])),shape=(n,n)); _,l=connected_components(g,False); return [q[l==i] for i in range(l.max()+1) if (l==i).sum()>=4]
SKIP=('Exhaust','Ribbon','Hand_')
def load(f):
    d=json.load(open(f)); s=d['frames'][0]; body=[]; sword=None
    for k,m in d['mesh'].items():
        if any(x in k.split('/',99)[-1] for x in ()) : continue
        v=np.array(m['v'],float).reshape(-1,3); bone=[b for b in k.split('/') if b in s['j']][-1]; A,a=T(s['t'][k]) if k in s['t'] else (None,None)
        if A is None or 'Exhaust' in k or 'Ribbon' in k: continue
        B,b=T(s['j'][bone]); w=(v@A.T+a-b)@np.linalg.inv(B).T; name=k.split('/')[-1]
        if '/Hand_' in k:
            if name.startswith('WR') or name.startswith('GS') or name.startswith('LS'):
                t=w.reshape(-1,3,3); pts=[t.reshape(-1,3)]
                for u in ((1/3,1/3,1/3),(.5,.5,0),(0,.5,.5),(.5,0,.5),(.6,.2,.2),(.2,.6,.2),(.2,.2,.6)): pts.append(np.einsum('i,nij->nj',u,t))
                p=np.concatenate(pts); L=np.linalg.norm(np.diff(t[:,[0,1,2,0]],axis=1),axis=2).max(1)
                for tt in t[L>.12]:
                    n=int(np.linalg.norm(tt[1]-tt[0])/.04)+2
                    g=np.array([(i/n,j/n) for i in range(n+1) for j in range(n+1-i)]); p=np.r_[p,tt[0]+g[:,:1]*(tt[1]-tt[0])+g[:,1:]*(tt[2]-tt[0])]
                p=np.unique(np.round(p,2),axis=0); sword=p if sword is None else np.r_[sword,p]
            continue
        for q in pieces(w):
            try: h=ConvexHull(q)
            except Exception: continue
            if h.volume>2e-6: body.append((bone,name,h.equations,q))
    return d,body,sword
def depth(P,h):   # 点が中に入った深さ(正=中)
    return -(P@h[:,:3].T+h[:,3]).max(1)
KEY=None
def frame(js,body,sword,t=None):
    global KEY,REF
    A,a=T(js['Hand_R']); S=sword@A.T+a; o={}
    if t is not None:   # 剣は手の中で滑るので、毎コマの剣そのものの位置で測る
        if KEY is None: KEY=[k for k in t if '/Hand_R/' in k and k.split('/')[-1][:2] in ('WR','GS','LS')][0]; W,w=T(t[KEY]); REF=((S-w)@np.linalg.inv(W).T)
        W,w=T(t[KEY]); S=REF@W.T+w
    for bone,name,h,q in body:
        B,b=T(js[bone]); P=(S-b)@np.linalg.inv(B).T; m=((P>q.min(0))&(P<q.max(0))).all(1)
        if m.any():
            x=depth(P[m],h).max(); key='Booster' if 'booster' in name.lower() else bone
            if x>o.get(key,0): o[key]=x
    return o
if __name__=='__main__':
    for f in sys.argv[1:]:
        d,body,sword=load(f); print(f.split('/')[-1],'部品',len(body),'剣の点',len(sword)); last=None; best={}; KEY=None
        for s in d['frames']:
            c,t=s['clip'].split('@'); r=frame(s['j'],body,sword,s['t']); b=best.setdefault(c,{})
            for k,v in r.items():
                if v>.005: b.setdefault(k,[]).append((v,int(t)))
        for c,b in best.items(): print(' ',c,' '.join('%s %.0fcm(%d-%d,%dコマ)'%(k,max(v)[0]*100,v[0][1],v[-1][1],len(v)) for k,v in sorted(b.items(),key=lambda x:-max(x[1])[0])) or 'なし')
